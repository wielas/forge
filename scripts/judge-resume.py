#!/usr/bin/env python3
"""Watchdog recovery for judge holds. Snapshots in, Hermes CLI writes only."""
import argparse
from contextlib import closing
import fcntl
import json
import os
from pathlib import Path
import re
import shutil
import sqlite3
import subprocess
import sys
import tempfile

PREFIX = "env: judge-unavailable"


def resolve_hermes():
    return shutil.which("hermes") or shutil.which(str(Path.home() / ".local/bin/hermes"))


def filesystem_board_databases():
    # HERMES_KANBAN_HOME is the Hermes root, rather than its kanban subdirectory.
    root = Path(os.environ.get("HERMES_KANBAN_HOME", "").strip() or
                os.environ.get("HERMES_HOME", "").strip() or str(Path.home() / ".hermes")).expanduser()
    boards = [("default", root / "kanban.db")] if (root / "kanban.db").is_file() else []
    for db in sorted((root / "kanban/boards").glob("*/kanban.db")):
        board = db.parent.name
        if board != "default" and re.fullmatch(r"[a-z0-9][a-z0-9_-]{0,63}", board):
            boards.append((board, db))
    return boards


def hermes_board_databases():
    # Reuse Hermes' metadata-only enumeration and path resolver. In particular,
    # HERMES_KANBAN_HOME is a Hermes root, and default lives at root/kanban.db.
    # No board is opened here; database reads below still use board-snapshot.sh.
    scripts = Path(__file__).parent
    source = Path(os.environ.get("HERMES_AGENT_DIR", Path.home() / ".hermes/hermes-agent")).expanduser().resolve()
    if not (source / "hermes_cli/kanban_db.py").is_file():
        raise ImportError("Hermes source is not installed")
    # launchd may find macOS' Python 3.9 before Homebrew's Python. Hermes' PM
    # selector needs a newer bootstrap; try the available PATH interpreters.
    bootstraps = dict.fromkeys([sys.executable] + [str(Path(directory) / "python3")
                                                for directory in os.get_exec_path()])
    selection_error = None
    for bootstrap in bootstraps:
        if not shutil.which(bootstrap):
            continue
        try:
            selected = subprocess.run([bootstrap, str(scripts / "hermes-python.py")],
                                      capture_output=True, text=True, check=True, timeout=30)
            break
        except subprocess.CalledProcessError as error:
            selection_error = error
    else:
        raise selection_error or OSError("cannot resolve Hermes interpreter")
    inventory = subprocess.run([selected.stdout.strip(), "-c", """
import json, sys
sys.dont_write_bytecode = True
sys.path.insert(0, sys.argv[1])
from hermes_cli import kanban_db as kb
print(json.dumps(kb.list_boards(include_archived=False)))
""", str(source)], capture_output=True, text=True, check=True, timeout=30)
    return [(entry["slug"], Path(entry["db_path"])) for entry in json.loads(inventory.stdout)]


def board_databases():
    try:
        return hermes_board_databases()
    except (ImportError, OSError, ValueError, KeyError, subprocess.SubprocessError):
        # CI and hosts without an importable Hermes still have the same on-disk
        # layout. Enumerate paths only; every actual read remains a snapshot.
        return filesystem_board_databases()


def save(path, data):
    tmp = path.with_suffix(".tmp")
    with tmp.open("w") as stream:
        json.dump(data, stream)
        stream.flush()
        os.fsync(stream.fileno())
    tmp.replace(path)


def recover(state, now, claude_ok, claude_at):
    state.mkdir(parents=True, exist_ok=True)
    lock = (state / "lock").open("a")
    try:
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except BlockingIOError:
        lock.close()
        print("warn judge recovery already running")
        return
    try:
        path = state / "cards.json"
        try:
            records = json.loads(path.read_text())
            if not isinstance(records, dict):
                raise ValueError("not an object")
            for record in records.values():
                if (not isinstance(record, dict) or
                        any(type(record.get(k)) is not int or record[k] < 0
                            for k in ("count", "last", "since"))):
                    raise ValueError("invalid resume record")
        except FileNotFoundError:
            records = {}
        except (ValueError, OSError):
            print("operator judge recovery state unreadable; repair judge-resumes/cards.json")
            return
        codex_login = None
        for board, db in board_databases():
            if not db.is_file():
                continue
            if board.startswith("_") or not re.fullmatch(r"[a-zA-Z0-9][a-zA-Z0-9_-]*", board):
                continue
            with tempfile.TemporaryDirectory(prefix="forge-judge-resume-") as scratch:
                snap = subprocess.run([str(Path(__file__).with_name("board-snapshot.sh")),
                                       str(db), scratch], capture_output=True, text=True)
                if snap.returncode or not snap.stdout.strip():
                    print(f"warn {board}: judge recovery could not snapshot board")
                    continue
                with closing(sqlite3.connect(snap.stdout.strip())) as conn:
                    tasks = conn.execute("SELECT id, status FROM tasks").fetchall()
                    events = conn.execute("SELECT id, task_id, kind, payload, created_at FROM task_events "
                                          "ORDER BY created_at, id").fetchall()
                event_times = {row[0]: row[4] for row in events}
                for card, status in tasks:
                    history = [(eid, kind, json.loads(payload or "{}"))
                               for eid, task, kind, payload, at in events if task == card]
                    holds = [(eid, payload.get("reason", "") or "") for eid, kind, payload in history
                             if kind in ("blocked", "block_loop_detected", "gave_up")]
                    if not holds:
                        continue
                    eid, reason = holds[-1]
                    key = board + "/" + card
                    if key not in records and (status != "blocked" or not reason.startswith(PREFIX)):
                        continue
                    record = records.get(key, {"count": 0, "last": 0, "since": 0})
                    # Running/review between refusals is still the same outage. A verdict,
                    # another hold, or a bounce ends the sequence, even between host ticks.
                    if any(event > record["since"] and
                           (kind in ("completed", "changes_requested") or
                            (kind in ("blocked", "block_loop_detected", "gave_up") and
                             not (payload.get("reason", "") or "").startswith(PREFIX)))
                           for event, kind, payload in history):
                        record = {"count": 0, "last": record["last"], "since": eid}
                        records[key] = record
                    if status != "blocked" or not reason.startswith(PREFIX):
                        continue
                    if record["count"] >= 3:
                        print(f"operator {board}/{card}: no judge engine available after 3 resumes; needs the operator")
                        continue
                    resets = [int(t) for t in re.findall(r"\[codex-reset-at=(\d+)\]", reason)]
                    codex_ok = (bool(resets) and now >= max(resets) + 60 and
                                shutil.which(os.environ.get("FORGE_CODEX_BIN", "codex")) is not None)
                    login_required = bool(re.search(r"codex: (CLI missing|not logged in)", reason))
                    if re.search(r"codex: (401|403) auth refused", reason):
                        # A stale local login cannot disprove a provider refusal. Require
                        # renewed credentials before trusting the local status command.
                        auth = Path(os.environ.get("CODEX_HOME", str(Path.home() / ".codex"))) / "auth.json"
                        login_required = auth.is_file() and auth.stat().st_mtime > event_times[eid]
                    if login_required:
                        if codex_login is None:
                            binary = shutil.which(os.environ.get("FORGE_CODEX_BIN", "codex"))
                            codex_login = False
                            if binary:
                                try:
                                    codex_login = subprocess.run([binary, "login", "status"],
                                                                capture_output=True, timeout=10).returncode == 0
                                except (OSError, subprocess.TimeoutExpired):
                                    pass
                        codex_ok = codex_ok or codex_login
                    # An OK cached before this refusal is not evidence of recovery.
                    claude_returned = claude_ok and "claude:" in reason and claude_at >= event_times[eid]
                    if not (claude_returned or codex_ok):
                        continue
                    if record["last"] and now - record["last"] < 1800:
                        continue
                    hermes_binary = resolve_hermes()
                    if hermes_binary is None:
                        print(f"warn {board}/{card}: judge recovery cannot find hermes on PATH or in ~/.local/bin; no attempts consumed")
                        continue
                    # Reserve durably BEFORE the CLI: a crash or ambiguous CLI failure
                    # must not send another unblock on the next ten-minute tick.
                    record = {"count": record["count"] + 1, "last": now, "since": eid}
                    records[key] = record
                    save(path, records)
                    result = subprocess.run([hermes_binary, "kanban", "--board", board, "unblock", card],
                                            capture_output=True, text=True, timeout=30)
                    if result.returncode:
                        print(f"warn {board}/{card}: judge unblock failed; attempt recorded")
                    else:
                        print(f"ok {board}/{card}: judge returned; resumed once ({record['count']}/3)")
        save(path, records)
    finally:
        lock.close()  # flock releases on exit/crash; no stale lock can strand recovery.


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--state", type=Path, required=True)
    parser.add_argument("--now", type=int, required=True)
    parser.add_argument("--claude-ok", action="store_true")
    parser.add_argument("--claude-at", type=int, default=0)
    args = parser.parse_args()
    try:
        recover(args.state, args.now, args.claude_ok, args.claude_at)
    except (OSError, ValueError, KeyError, sqlite3.Error, subprocess.SubprocessError) as error:
        print(f"warn judge recovery could not run: {type(error).__name__}")
