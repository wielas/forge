#!/usr/bin/env python3
"""Whole-board evidence report. Only the board-snapshot copy is opened by SQLite."""
import argparse
import importlib
import json
import math
import os
import re
from pathlib import Path
import sqlite3
import subprocess
import sys
import tempfile
import time

usage_reader = importlib.import_module("lane-usage")


def read_json(path):
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return None


def obj(value):
    if isinstance(value, dict):
        return value
    try:
        parsed = json.loads(value or "{}")
        return parsed if isinstance(parsed, dict) else {}
    except (ValueError, TypeError):
        return {}


def number(value):
    return value if type(value) in (int, float) and math.isfinite(value) and value >= 0 else None


def measured(values):
    known = [v for v in values if v is not None]
    unknown = len(values) - len(known)
    return dict(known=sum(known) if known or not values else None, unknown=unknown,
                status="UNKNOWN-partial" if unknown else "KNOWN")


def combine(parts):
    result = measured([p["known"] for p in parts])
    result["unknown"] = sum(p["unknown"] for p in parts)
    result["status"] = "UNKNOWN-partial" if result["unknown"] else "KNOWN"
    return result


def lane_usage(root, sessions, board, task):
    latest = {}
    path = root / "lane-usage" / f"{board}-{task}.jsonl"
    try:
        for line in path.read_text(encoding="utf-8").splitlines():
            record = obj(line)
            if (record.get("schema") == "forge.lane-usage.v1" and
                    record.get("board") == board and record.get("task") == task and
                    record.get("codex_session")):
                latest[record["codex_session"]] = record.get("total_token_usage")
    except OSError:
        pass
    # A retained record wins even after Codex removes the original rollout.
    try:
        session = (sessions / f"{board}-{task}").read_text().split("\t")[0].strip()
        if session and session not in latest:
            try:
                latest[session] = usage_reader.rollout_usage(session)
            except (OSError, ValueError):
                latest[session] = None
    except OSError:
        pass
    values = list(latest.values()) or [None]
    values = [v if usage_reader.valid_usage(v) else None for v in values]
    return {k: measured([v[k] if v else None for v in values]) for k in usage_reader.FIELDS}


def judge_rounds(verdicts, history, board, task, bounces, done):
    records = [r for r in history if r.get("board") == board and r.get("chunk") == task]
    records.sort(key=lambda r: r.get("recorded_at", ""))
    rounds = [dict(source="archive", action=r.get("action"), payload=r["payload"])
              for r in records if isinstance(r.get("payload"), dict)]
    latest = read_json(verdicts / f"{board}-{task}.json")
    # Latest is only one final round, never a replacement for overwritten bounces.
    if isinstance(latest, dict) and not any(r["payload"] == latest for r in rounds):
        rounds.append(dict(source="latest-final-only", action=latest.get("verdict"), payload=latest))
    missing_bounces = max(0, bounces - sum(r["payload"].get("verdict") == "bounce" for r in rounds))
    missing_final = int(done and not any(r["payload"].get("verdict") in ("approve", "approve-with-nits") for r in rounds))
    missing = missing_bounces + missing_final
    result = []
    for r in rounds:
        p = r["payload"]
        cost = obj(p.get("cost"))
        engine = p.get("judge_engine")
        subscription = engine == "codex" or cost.get("cost_basis") == "subscription"
        tokens = number(p.get("tokens_estimate"))
        if tokens is None and all(number(cost.get(k)) is not None for k in ("input_tokens", "output_tokens")):
            tokens = cost["input_tokens"] + cost["output_tokens"] + (number(cost.get("cache_creation_input_tokens")) or 0)
        result.append(dict(source=r["source"], engine=engine, model=p.get("judge_model"),
                           verdict=p.get("verdict"), tokens=tokens, token_usage={k: v for k, v in cost.items() if k.endswith("_tokens")},
                           cost_basis="subscription" if subscription else cost.get("cost_basis", "billed"),
                           total_cost_usd=None if subscription else number(cost.get("total_cost_usd"))))
    billed = [r["total_cost_usd"] for r in result if r["cost_basis"] != "subscription"]
    dollars = measured(billed + [None] * missing) if billed or missing else measured([0])
    subscription = [r["tokens"] for r in result if r["cost_basis"] == "subscription"]
    return dict(rounds=result, unrecorded_rounds=missing, cost_usd=dollars,
                tokens=measured([r["tokens"] for r in result] + [None] * missing),
                subscription_tokens=measured((subscription or [0]) + [None] * missing))


def operator_touch(event, profiles):
    # Event-derived proxy: unblocked/promoted_manual, plus explicit status/manual
    # transitions, count unless actor/profile/author/by or the event's run profile
    # identifies a forge-* worker. Actorless unblocks/manual promotions count as
    # operator touches (Hermes omits their actor); automatic ancestor status resets
    # do not. Comments, assignments, review bounces and normal completions do not count.
    payload = obj(event.get("payload"))
    actors = [payload.get(k) for k in ("actor", "profile", "author", "by")]
    actors.append(profiles.get(event.get("run_id")))
    if any(isinstance(a, str) and a.startswith("forge-") for a in actors):
        return False
    kind = event["kind"]
    return (kind in ("unblocked", "promoted_manual", "manual_transition") or
            (kind == "status" and payload.get("reason") != "ancestor_reopened"))


def duration(start, end):
    if number(start) is None or number(end) is None or end < start:
        return None
    return end - start


def report(db, board, root, sessions, verdicts, now):
    with sqlite3.connect(db) as connection:
        connection.row_factory = sqlite3.Row
        tasks = [dict(r) for r in connection.execute("SELECT * FROM tasks ORDER BY created_at, id")]
        runs = [dict(r) for r in connection.execute("SELECT * FROM task_runs")]
        events = [dict(r) for r in connection.execute("SELECT * FROM task_events")]
    history = [r for p in sorted((verdicts / "history").glob("*.json"))
               if isinstance((r := read_json(p)), dict) and r.get("schema") == "forge.review-evidence.v1"]
    profiles = {r["id"]: r.get("profile") for r in runs}
    chunks = []
    windows = []
    for task in tasks:
        task_runs = [r for r in runs if r["task_id"] == task["id"]]
        if not (task["title"].startswith("CHUNK-") or
                any(r.get("profile") == "forge-codex-lane" for r in task_runs)):
            continue
        task_events = [e for e in events if e["task_id"] == task["id"]]
        start = task.get("started_at")
        if start is None:
            start = min((r["started_at"] for r in task_runs), default=None)
        end = task.get("completed_at") if task["status"] in ("done", "archived") else now
        windows.append((start, end) if duration(start, end) is not None else None)
        active = {}
        for role, names in (("lane", ("forge-codex-lane",)), ("verifier", ("forge-verifier", "forge-prejudge"))):
            role_runs = [r for r in task_runs if r.get("profile") in names]
            values = [duration(r.get("started_at"), r.get("ended_at") if r.get("ended_at") is not None
                               else now if r.get("status") == "running" else None) for r in role_runs]
            # No retained runs for a role means its historical active time is unknown.
            active[role] = measured(values or [None])
        bounces = sum(e["kind"] in ("changes_requested", "review_reopened") for e in task_events)
        judge = judge_rounds(verdicts, history, board, task["id"], bounces, task["status"] == "done")
        chunks.append(dict(task=task["id"], title=task["title"], status=task["status"],
                           elapsed_seconds=measured([duration(start, end)]), active_seconds=active,
                           bounces=bounces, holds=sum(e["kind"] == "blocked" for e in task_events),
                           operator_touches=sum(operator_touch(e, profiles) for e in task_events),
                           lane_tokens=lane_usage(root, sessions, board, task["id"]), judge=judge))
    totals = {k: sum(c[k] for c in chunks) for k in ("bounces", "holds", "operator_touches")}
    known_windows = [w for w in windows if w is not None]
    span = duration(min(w[0] for w in known_windows), max(w[1] for w in known_windows)) if known_windows else None
    totals["elapsed_seconds"] = measured(([span] if known_windows else []) + [None] * windows.count(None))
    totals["active_seconds"] = {k: combine([c["active_seconds"][k] for c in chunks]) for k in ("lane", "verifier")}
    totals["lane_tokens"] = {k: combine([c["lane_tokens"][k] for c in chunks]) for k in usage_reader.FIELDS}
    totals["judge"] = dict(rounds=sum(len(c["judge"]["rounds"]) for c in chunks),
                           unrecorded_rounds=sum(c["judge"]["unrecorded_rounds"] for c in chunks),
                           cost_usd=combine([c["judge"]["cost_usd"] for c in chunks]),
                           tokens=combine([c["judge"]["tokens"] for c in chunks]),
                           subscription_tokens=combine([c["judge"]["subscription_tokens"] for c in chunks]))
    return dict(schema="forge.run-report.v1", board=board, as_of=now, chunks=chunks, totals=totals)


def display(value, unit=""):
    known = value["known"]
    text = "UNKNOWN" if known is None else f"{known}{unit} known"
    if value["unknown"]:
        text += f" + {value['unknown']} UNKNOWN"
    return text


def cost_text(judge):
    cost = judge["cost_usd"]
    text = "UNKNOWN" if cost["known"] is None else f"${cost['known']:.2f} known"
    missing = judge["unrecorded_rounds"]
    if missing:
        text += f" + {missing} unrecorded rounds"
    other = cost["unknown"] - missing
    if other:
        text += f" + {other} UNKNOWN cost rounds"
    if cost["unknown"]:
        text += " (UNKNOWN-partial)"
    return text


def print_text(result):
    print(f"Forge run report: {result['board']} (seconds; TOTAL elapsed spans the run)")
    print("Chunk | Elapsed | Active lane / verifier | Bounces | Holds | Operator touches | Lane tokens | Judge rounds | Judge tokens | Judge dollars | Subscription tokens")
    for c in result["chunks"] + [dict(result["totals"], title="TOTAL")]:
        j = c["judge"]
        rounds = len(j["rounds"]) if isinstance(j["rounds"], list) else j["rounds"]
        print(" | ".join([c["title"], display(c["elapsed_seconds"], "s"),
                          display(c["active_seconds"]["lane"], "s") + " / " + display(c["active_seconds"]["verifier"], "s"),
                          str(c["bounces"]), str(c["holds"]), str(c["operator_touches"]),
                          display(c["lane_tokens"]["total_tokens"]), f"{rounds} recorded + {j['unrecorded_rounds']} unrecorded",
                          display(j["tokens"]), cost_text(j), display(j["subscription_tokens"])]))
        if isinstance(j["rounds"], list):
            for i, r in enumerate(j["rounds"], 1):
                cost = "subscription usage" if r["cost_basis"] == "subscription" else (
                    "UNKNOWN dollars" if r["total_cost_usd"] is None else f"${r['total_cost_usd']:.2f}")
                print(f"  round {i}: {r['engine'] or 'UNKNOWN engine'} / {r['model'] or 'UNKNOWN model'}; "
                      f"{r['tokens'] if r['tokens'] is not None else 'UNKNOWN'} tokens; {cost} ({r['source']})")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("board")
    parser.add_argument("--json", action="store_true")
    for name in ("state-root", "session-root", "verdict-root"):
        parser.add_argument("--" + name, required=True)
    args = parser.parse_args()
    if not re.fullmatch(r"[a-z0-9][a-z0-9_-]{0,63}", args.board):
        parser.error("invalid board slug")
    hermes = Path(os.environ.get("HERMES_HOME", str(Path.home() / ".hermes")))
    kanban = Path(os.environ.get("HERMES_KANBAN_HOME", str(hermes / "kanban")))
    source = hermes / "kanban.db" if args.board == "default" else kanban / "boards" / args.board / "kanban.db"
    with tempfile.TemporaryDirectory(prefix="forge-report-") as temp:
        snapshot = subprocess.run([str(Path(__file__).with_name("board-snapshot.sh")), str(source), temp + "/board"],
                                  check=True, text=True, stdout=subprocess.PIPE).stdout.strip()
        if not snapshot:
            raise ValueError("board snapshot returned no path")
        result = report(snapshot, args.board, Path(args.state_root), Path(args.session_root), Path(args.verdict_root),
                        int(os.environ.get("FORGE_REPORT_NOW", time.time())))
    if args.json:
        print(json.dumps(result, indent=2, allow_nan=False))
    else:
        print_text(result)


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, sqlite3.Error, subprocess.CalledProcessError) as exc:
        print(f"forge report: {exc}", file=sys.stderr)
        sys.exit(2)
