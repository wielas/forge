#!/usr/bin/env python3
"""Codex cumulative usage, shared by the best-effort producer and run report."""
import datetime
import json
import os
from pathlib import Path
import re
import sys

FIELDS = ("input_tokens", "cached_input_tokens", "output_tokens",
          "reasoning_output_tokens", "total_tokens")


def valid_usage(value):
    return (isinstance(value, dict) and
            all(type(value.get(k)) is int and value[k] >= 0 for k in FIELDS))


def rollout_lines(path):
    """Text lines of a rollout, plain or zstd-compressed."""
    if path.suffix != ".zst":
        with path.open(encoding="utf-8") as stream:
            yield from stream
        return
    try:
        from compression import zstd  # Python 3.14+
        with zstd.open(path, "rt", encoding="utf-8") as stream:
            yield from stream
        return
    except ImportError:
        pass
    import subprocess
    out = subprocess.run(["zstd", "-dc", str(path)], capture_output=True, timeout=60, check=True)
    yield from out.stdout.decode("utf-8", "replace").splitlines()


def rollout_usage(session):
    if not re.fullmatch(r"[A-Za-z0-9_-]+", session or ""):
        raise ValueError("missing or invalid Codex session id")
    base = Path(os.environ.get("CODEX_HOME") or Path.home() / ".codex") / "sessions"
    # Codex compresses finished rollouts to .jsonl.zst; a plain .jsonl is one still open.
    paths = sorted(base.glob(f"*/*/*/rollout-*-{session}.jsonl")) or \
        sorted(base.glob(f"*/*/*/rollout-*-{session}.jsonl.zst"))
    if not paths:
        raise ValueError(f"rollout missing for {session}")
    last = None
    for line in rollout_lines(paths[-1]):
        if True:
            try:
                event = json.loads(line)
            except ValueError:
                continue  # An interrupted final write does not erase earlier evidence.
            payload = event.get("payload") or {}
            if event.get("type") == "event_msg" and payload.get("type") == "token_count":
                last = (payload.get("info") or {}).get("total_token_usage")
    if not valid_usage(last):
        raise ValueError(f"last token_count has no complete usage for {session}")
    return {k: last[k] for k in FIELDS}


def main():
    root, board, task, attempt, session = sys.argv[1:]
    if not all(re.fullmatch(r"[A-Za-z0-9_-]+", v or "") for v in (board, task)):
        raise ValueError("missing or invalid board/task")
    # Read and validate before creating anything: missing telemetry writes nothing.
    usage = rollout_usage(session)
    record = dict(schema="forge.lane-usage.v1", board=board, task=task,
                  attempt=attempt, codex_session=session,
                  recorded_at=datetime.datetime.now(datetime.timezone.utc).isoformat(),
                  total_token_usage=usage)
    directory = Path(root) / "lane-usage"
    directory.mkdir(parents=True, exist_ok=True)
    data = (json.dumps(record, separators=(",", ":")) + "\n").encode()
    fd = os.open(directory / f"{board}-{task}.jsonl", os.O_WRONLY | os.O_CREAT | os.O_APPEND, 0o600)
    try:
        os.write(fd, data)
    finally:
        os.close(fd)


if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        print(f"lane usage: {exc} (continuing)", file=sys.stderr)
        # Usage collection must never turn a paid lane attempt into a failed lane.
        sys.exit(0)
