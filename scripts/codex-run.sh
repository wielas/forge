#!/usr/bin/env bash
# Drive one chunk through `codex exec`, parking through usage-limit windows.
#
# Codex quota is a rolling window, not a flat allowance. A lane that treats
# exhaustion as a failure throws away a run whose comprehension has already
# been paid for -- the expensive part of a chunk is Codex reading itself into
# the problem, and that is precisely what is lost by starting over. So this
# waits instead: it parks, sleeps until the provider's own stated reset, and
# resumes the SAME session.
#
# Sleeping happens INSIDE one lane run, which is why it does not collide with
# the single-use guards in lane-setup.sh and lane-blast-radius.sh. A park is
# not a retry: the run never terminates, the run id is never reused, and the
# blast-radius capture taken before Codex started still governs the whole run.
#
# THE TWO BOUNDS. Hermes runs ONE worker at a time for the whole host, and the
# worker's own tool calls keep its claim fresh, so nothing else ever frees the
# slot of a run that is merely waiting: a hung `codex exec` held it forever, and
# so did a weekly quota window (FORGE_QUOTA_MAX_WAIT used to default to 0).
# Every board stopped and nothing said so. Both now end in the same place -- an
# `env:` line as this script's LAST line, which lane.sh turns into the card's
# block reason, with the slot freed and the Codex session kept for the unblock.
#   - One attempt is bounded by FORGE_CODEX_MAX_RUN_MIN of wall clock, counted
#     only while a codex process is alive. The attempt's whole process tree is
#     ended (TERM, FORGE_CODEX_KILL_GRACE, KILL): macOS has no timeout(1) and no
#     setsid, and a process group would miss whatever Codex put in its own.
#   - A park is bounded by FORGE_QUOTA_MAX_WAIT, and a reset that Codex states
#     beyond what is left of it is given up AT ONCE: sleeping to the end of the
#     allowance first would reach the same block hours later and hold the slot
#     for them.
# The way back is a successor run with a new run id and so an empty scratch
# directory, which finds the session through a record keyed by TASK under
# FORGE_LANE_PARK_ROOT: the park record (<task>.json) a quota wait leaves, or
# <task>.resume, which a timed-out attempt leaves. They are different files on
# purpose: scripts/run-watch.sh and digest.sh read every <task>.json as "parked
# for quota until", which a timeout is not.
#
# Usage: codex-run.sh <workspace> <run-id> <task-id>
#        codex-run.sh --resume-record <workspace> <task-id>
#            exit 0 and the path of a live task-keyed record (a timed-out attempt's
#            <task>.resume, or a quota park record) when there is one, else exit 1.
#            lane.sh asks it before lane-setup.sh. No codex call.
#        codex-run.sh --print-sandbox-roots <workspace>
#            prints, one per line, the directories the runner grants Codex's
#            sandbox beyond the workspace, and exits. No codex call. preflight.sh
#            probes exactly these (see resolve_sandbox_roots below).
#
# Requires FORGE_LANE_RUNTIME in the environment -- the value lane-setup.sh
# printed as its last line. Recomputing it would invent a second scratch dir.
#
# Writes $FORGE_LANE_RUNTIME/codex-model on the way out: KEY=VALUE lines naming
# the model Codex's own session rollout says ran, its reasoning effort, and
# FORGE_CODEX_MODEL_SOURCE=rollout|requested. forge-lane §7 copies those into
# the chunk envelope. Read the block above record_codex_model() for why the
# source marker is the load-bearing half (audit F22).
#
# THE MODEL PIN IS PASSED, NEVER INHERITED. `~/.codex/config.toml` does not
# resolve the model for an unattended run: the pin is sourced out of
# scripts/model-pins.sh (ADR-0018) and restated on EVERY attempt, so the Codex
# desktop app may rewrite that file freely -- as it did on 2026-09-08 at
# 10:08:47, swapping the model under a running lane with no human edit, after
# which a chunk was authored and approved with nothing naming the model (F22).
#
# The mechanism is -m/-c and NOT a profile, because those two are the only
# model-affecting flags accepted on BOTH branches. Measured, codex-cli 0.153.4:
#
#     flag                 codex exec    codex exec resume
#     -m/--model           yes           yes
#     -c/--config          yes           yes
#     -p/--profile         yes           NO
#     -s, -C, --add-dir    yes           NO
#
# Everything below the second row silently drops the pin on resume -- and
# resume is not an edge case, it is what every park comes back through. That
# table is executed by cli/codex-run-flags-exist against the live `--help`;
# quota/codex-pin-is-passed-not-inherited executes the argv itself.
#
# The -c value is TOML-quoted (`model_reasoning_effort="xhigh"`) for the same
# reason `sandbox_mode="workspace-write"` below is: codex parses the value
# portion as TOML and only falls back to a raw literal, so a quoted string is
# the one shape whose meaning cannot change under it.
#
# Exit: 0  Codex finished of its own accord
#       2  usage
#       3  substrate — no codex, no pin file, no runtime dir, no contract
#       4  env — Codex failed for a reason that is not a usage limit, or one attempt
#          ran past FORGE_CODEX_MAX_RUN_MIN and was ended (its session is kept)
#       5  env — the accumulated wait passed FORGE_QUOTA_MAX_WAIT, or a stated
#          reset lies further off than the wait still allows (given up at once)
#
# Exit 1 remains unused, matching ADR-0010's driver convention, so a caller
# under `set -e` cannot read a park or a block as a crash.
#
# Knobs (all optional):
#   FORGE_QUOTA_PARK_PCT   used_percent at or above which a window parks  [95]
#   FORGE_QUOTA_PAD        seconds added past resets_at before waking     [90]
#   FORGE_QUOTA_MAX_WAIT   total seconds of waiting allowed; 0 = forever  [21600]
#   FORGE_CODEX_MAX_RUN_MIN  minutes ONE `codex exec` attempt may stay alive;
#                          0 = no limit. Time spent parked does not count  [120]
#   FORGE_CODEX_MAX_RUN_SEC  the same bound in seconds; when set it wins. A seam
#                          for the verify cases, not something to tune       [unset]
#   FORGE_CODEX_KILL_GRACE seconds between TERM and KILL when an attempt is ended [5]
#   FORGE_QUOTA_POLL       floor between attempts, and the wait when the
#                          provider gave no resets_at                     [300]
#   FORGE_QUOTA_TICK       sleep granularity, so a park stays responsive   [60]
#   FORGE_LANE_PARK_ROOT   where park records live      [~/.forge/lane-parks]
#   FORGE_CODEX_BIN        the codex binary                            [codex]
#   FORGE_CODEX_MODEL      overrides the checked-in -m pin
#                                                   [FORGE_PIN_CODEX_MODEL]
#   FORGE_CODEX_EFFORT     overrides the checked-in reasoning effort
#                                                  [FORGE_PIN_CODEX_EFFORT]
set -uo pipefail

# THE SANDBOX GRANT -- which directories `workspace-write` may write beyond the
# workspace itself. Resolved once, here, and consumed by BOTH argv branches and
# by `--print-sandbox-roots` (scripts/preflight.sh asks it, so the probe cannot
# test a hand-copied grant that has drifted from the real one).
#
# A linked worktree's Git state lives in two places: the shared common dir
# (objects, refs, config) and the worktree's OWN gitdir, `<common>/worktrees/
# <name>/` (index, HEAD, config.worktree, locks). codex-cli 0.157.1 let a grant
# on the common dir cover the second as a subdirectory. codex-cli 0.164.0 does
# not: with only the common dir granted, `git add` dies on
# `<common>/worktrees/<name>/index.lock: Operation not permitted`. Measured with
# `codex sandbox`, writable_roots=[common] fails, [common, gitdir] succeeds,
# [gitdir] alone passes the lock but cannot write objects -- so BOTH are
# granted. In a main checkout the two are the same directory and are granted
# once; a duplicate root is not an error today but it is not worth the bet.
#
# Until this was fixed the lane only committed because ~/.codex/config.toml
# carried `approvals_reviewer = "auto_review"`, which approved an escalated
# retry (rehearsals 1-6). That file is rewritten by the Codex desktop app, so
# an unattended run may not depend on it; the sandbox alone must suffice.
resolve_sandbox_roots() { # run inside the workspace; sets GIT_COMMON, GIT_DIR_ABS, SANDBOX_ROOTS
  local raw
  raw="$(git rev-parse --git-common-dir 2>/dev/null)" || {
    echo "env: workspace $WS is not a git checkout"
    return 3
  }
  GIT_COMMON="$(cd "$raw" && pwd -P)" || {
    echo "env: the shared git directory cannot be resolved"
    return 3
  }
  raw="$(git rev-parse --absolute-git-dir 2>/dev/null)" \
    && GIT_DIR_ABS="$(cd "$raw" && pwd -P)" || {
    echo "env: the worktree's own git directory cannot be resolved"
    return 3
  }
  SANDBOX_ROOTS=("$GIT_COMMON")
  if [ "$GIT_DIR_ABS" != "$GIT_COMMON" ]; then
    SANDBOX_ROOTS=("${SANDBOX_ROOTS[@]}" "$GIT_DIR_ABS")
  fi
}

# How long a task-keyed record (park record or <task>.resume) may be adopted for. Adoption exists for a supervisor
# killed DURING a park, and that successor arrives inside the window it was
# waiting on. A record still on disk a week later is debris from a run nobody
# resumed; adopting it sends "a usage limit interrupted you, continue where you
# stopped" into a session that was abandoned, against a contract that has had a
# week to change. Not a knob: no operator should have to reason about this.
PARK_TTL=604800

PARK_ROOT="${FORGE_LANE_PARK_ROOT:-$HOME/.forge/lane-parks}"
now() { date +%s; }

# One numeric or string field out of a task-keyed record, first occurrence only.
park_field() { # file key pattern
  sed -n "s/.*\"$2\":[[:space:]]*$3.*/\\1/p" "$1" 2>/dev/null | head -1
}

# THE ONE READER of the task-keyed records. Both the adoption below and `--resume-record`
# (which scripts/lane.sh asks) go through it, so "this run continues a stopped attempt" is
# decided by the same rules in both places and cannot drift. Returns 0 when the record is
# LIVE -- it names this workspace and is inside the adoption window -- 1 when it is refused
# (REC_WHY says why), 2 when there is no such record. REC_SESSION is the session it names,
# which is empty for a record left by an attempt that never got one.
record_check() { # <file>
  local file="$1" parked_ws parked_at age=-1
  REC_SESSION=""; REC_WHY=""
  [ -s "$file" ] || return 2
  parked_ws="$(park_field "$file" workspace '"\([^"]*\)"')"
  REC_SESSION="$(park_field "$file" codex_session_id '"\([^"]*\)"')"
  parked_at="$(park_field "$file" parked_at '\([0-9][0-9]*\)')"
  [ -n "$parked_at" ] && age=$(( $(now) - parked_at ))
  if [ "$parked_ws" != "$WS" ]; then
    REC_WHY="it names workspace $parked_ws, not $WS"; return 1
  elif [ "$age" -lt 0 ]; then
    # No readable parked_at means no way to tell a live park from debris, and
    # the safe direction is to pay comprehension once more rather than resume
    # into a session that may be arbitrarily old.
    REC_WHY="it carries no readable parked_at"; return 1
  elif [ "$age" -gt "$PARK_TTL" ]; then
    REC_WHY="parked ${age}s ago, past the ${PARK_TTL}s adoption window"; return 1
  fi
  return 0
}

# codex-run.sh --resume-record <workspace> <task-id>
#   exit 0 and the record's path on stdout when a LIVE record exists for the task -- the
#   <task>.resume a timed-out attempt left, or the park record a quota wait left. That is
#   what makes the next run of the card the CONTINUATION of a stopped attempt, whose worktree
#   may hold its unfinished edits and a red check: lane.sh asks, and tells lane-setup.sh.
#   exit 1 when there is none, 2 on usage. Reads nothing else and runs no codex.
if [ "${1:-}" = --resume-record ]; then
  [ "$#" -eq 3 ] || { echo "usage: codex-run.sh --resume-record <workspace> <task-id>" >&2; exit 2; }
  WS="$2"; TASK_ID="$3"
  case "$TASK_ID" in ""|.|..|*[!A-Za-z0-9._-]*) echo "usage: codex-run.sh --resume-record <workspace> <safe-task-id>" >&2; exit 2;; esac
  for rec in "$PARK_ROOT/$TASK_ID.resume" "$PARK_ROOT/$TASK_ID.json"; do
    record_check "$rec" && { printf '%s\n' "$rec"; exit 0; }
  done
  exit 1
fi

if [ "${1:-}" = --print-sandbox-roots ]; then
  [ "$#" -eq 2 ] || {
    echo "usage: codex-run.sh --print-sandbox-roots <workspace>" >&2
    exit 2
  }
  WS="$2"
  # Diagnostics go to stderr here, unlike the run path: a caller reads stdout as
  # the list of roots, and an `env:` line must never be mistaken for one.
  cd "$WS" 2>/dev/null || { echo "env: workspace $WS does not exist" >&2; exit 3; }
  resolve_sandbox_roots >&2 || exit 3
  printf '%s\n' "${SANDBOX_ROOTS[@]}"
  exit 0
fi

[ "$#" -eq 3 ] || {
  echo "usage: codex-run.sh <workspace> <run-id> <task-id>" >&2
  echo "       codex-run.sh --print-sandbox-roots <workspace>" >&2
  exit 2
}
WS="$1" RUN_ID="$2" TASK_ID="$3"
for id in "$RUN_ID" "$TASK_ID"; do
  case "$id" in
    ""|.|..|*[!A-Za-z0-9._-]*)
      echo "usage: codex-run.sh <workspace> <safe-run-id> <safe-task-id>" >&2
      exit 2
      ;;
  esac
done

PARK_PCT="${FORGE_QUOTA_PARK_PCT:-95}"
PAD="${FORGE_QUOTA_PAD:-90}"
# 21600 s = 6 h: long enough for a five-hour window, short enough that a weekly one is
# handed back to a person instead of holding the host's only worker slot for days.
MAX_WAIT="${FORGE_QUOTA_MAX_WAIT:-21600}"
MAX_RUN_MIN="${FORGE_CODEX_MAX_RUN_MIN:-120}"
KILL_GRACE="${FORGE_CODEX_KILL_GRACE:-5}"
POLL="${FORGE_QUOTA_POLL:-300}"
TICK="${FORGE_QUOTA_TICK:-60}"
CODEX_BIN="${FORGE_CODEX_BIN:-codex}"

# The horizon a single park may cover, matching quota-window.py's own. Every
# wake target is clamped to it, so the worst a corrupt `resets_at` can cost is
# one long sleep and a re-probe rather than a run that never returns.
WAKE_HORIZON=34560000

# Every knob is validated here, once, at startup. A knob that reads as garbage
# must not degrade quietly, and both ways it can are measured:
#
#   FORGE_QUOTA_MAX_WAIT=4h -- the obvious thing to type, and what the operator
#   guide's own paragraph invites -- makes each `[ "$MAX_WAIT" -gt 0 ]` fail
#   with `integer expression expected`, which `&&` short-circuits to false. The
#   only bound on the wait silently stops existing.
#
#   FORGE_QUOTA_PARK_PCT=high reaches `--threshold high`, argparse exits 2, the
#   verdict comes back empty, and every quota block turns into a hard env:
#   failure whose printed reason is an empty pair of parentheses.
#
# Both are usage errors, so both are answered as usage errors, by name.
_int_knob() { # name value floor [unit, default seconds]
  case "$2" in
    ""|*[!0-9]*)
      echo "usage: $1 must be a whole number of ${4:-seconds}, got '$2'" >&2
      exit 2;;
  esac
  [ "$2" -ge "$3" ] || {
    echo "usage: $1 must be at least $3, got '$2'" >&2
    exit 2
  }
}
_int_knob FORGE_QUOTA_PAD "$PAD" 0
_int_knob FORGE_QUOTA_MAX_WAIT "$MAX_WAIT" 0
# POLL and TICK floor at 1 second, not 0: TICK=0 is a `sleep 0` hot loop in
# which TOTAL_WAITED never advances, so MAX_WAIT never fires either and the
# only escape from an unbounded park is a kill.
_int_knob FORGE_QUOTA_POLL "$POLL" 1
_int_knob FORGE_QUOTA_TICK "$TICK" 1
# A bound that reads as garbage must not quietly become no bound (the 4h case above).
# 0 means no limit, and is accepted. MAX_RUN_SEC is what the code uses; the minutes knob
# is only how an operator says it. A value too long to be a number of minutes is garbage.
_int_knob FORGE_CODEX_MAX_RUN_MIN "$MAX_RUN_MIN" 0 minutes
_int_knob FORGE_CODEX_KILL_GRACE "$KILL_GRACE" 0
[ "${#MAX_RUN_MIN}" -le 9 ] && [ "${#KILL_GRACE}" -le 9 ] || {
  echo "usage: FORGE_CODEX_MAX_RUN_MIN and FORGE_CODEX_KILL_GRACE must each be at most 9 digits" >&2
  exit 2
}
MAX_RUN_SEC=$(( 10#$MAX_RUN_MIN * 60 ))
if [ -n "${FORGE_CODEX_MAX_RUN_SEC:-}" ]; then
  _int_knob FORGE_CODEX_MAX_RUN_SEC "$FORGE_CODEX_MAX_RUN_SEC" 0
  [ "${#FORGE_CODEX_MAX_RUN_SEC}" -le 9 ] || {
    echo "usage: FORGE_CODEX_MAX_RUN_SEC must be at most 9 digits" >&2
    exit 2
  }
  MAX_RUN_SEC=$(( 10#$FORGE_CODEX_MAX_RUN_SEC ))
fi
# The tree of an attempt is found with pgrep; a bound that cannot be enforced must not
# degrade to no bound without saying so.
if [ "$MAX_RUN_SEC" -gt 0 ] && ! command -v pgrep >/dev/null 2>&1; then
  echo "env: pgrep is not on PATH — FORGE_CODEX_MAX_RUN_MIN cannot be enforced"
  exit 3
fi
awk -v v="$PARK_PCT" 'BEGIN { exit !(v + 0 > 0 && v + 0 <= 100) }' 2>/dev/null || {
  echo "usage: FORGE_QUOTA_PARK_PCT must be a number in (0,100], got '$PARK_PCT'" >&2
  exit 2
}

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" 2>/dev/null && pwd -P)" || {
  echo "env: lane script directory cannot be resolved"
  exit 3
}
QUOTA_WINDOW="$SCRIPT_DIR/quota-window.py"
PROGRESS="$SCRIPT_DIR/codex-progress.py"
for helper in "$QUOTA_WINDOW" "$PROGRESS"; do
  [ -x "$helper" ] || { echo "env: $helper is missing or not executable"; exit 3; }
done

# ---------------------------------------------------------------------------
# THE PIN, resolved before anything can want it. Beside this script, because
# this script is invoked as ~/.forge/repo/scripts/codex-run.sh and SCRIPT_DIR
# is already `pwd -P`, which resolves that symlink.
#
# SOURCED, never parsed (ADR-0018 D18.2) -- and sourced INSIDE a command
# substitution, so this script's own environment is never mutated by the file
# it is reading. That matters more here than in verify.sh: this environment is
# the one `codex` inherits. The two names are unset first so a FORGE_PIN_*
# value leaking in from the environment cannot mask a pin the file failed to
# define.
#
# EVERY KEY IS THEN VALIDATED BY NAME, and this is the load-bearing half. The
# script runs `set -uo pipefail`; a bare "$FORGE_PIN_CODEX_MODEL" against a pin
# file that lost the key exits **127** -- a code absent from the table above,
# and worse than the exit 1 ADR-0010 deliberately leaves unused so a caller
# under `set -e` cannot misread a park as a crash. A pin with no source, or no
# value, is substrate, and it says which key is missing. Same shape as the
# _int_knob handling above: a value that reads as garbage never degrades
# quietly. Without this the design would have replaced one silent-inheritance
# path with a new one.
#
# The effort is deliberately NOT validated against models_cache.json here: that
# would put a substrate dependency on the lane's hot path. Validation belongs
# at the authoring boundary, in set-model.sh.
# ---------------------------------------------------------------------------
PIN_FILE="$SCRIPT_DIR/model-pins.sh"
[ -r "$PIN_FILE" ] || {
  echo "env: $PIN_FILE is missing or unreadable — the model pin has no source (ADR-0018)"
  exit 3
}
PIN_LINES="$(
  unset FORGE_PIN_CODEX_MODEL FORGE_PIN_CODEX_EFFORT
  # shellcheck disable=SC1090
  . "$PIN_FILE" >/dev/null 2>&1 || exit 1
  printf '%s\n%s\n' "${FORGE_PIN_CODEX_MODEL:-}" "${FORGE_PIN_CODEX_EFFORT:-}"
)" || {
  echo "env: $PIN_FILE could not be sourced — the model pin has no source (ADR-0018)"
  exit 3
}
PIN_CODEX_MODEL="$(printf '%s\n' "$PIN_LINES" | sed -n 1p)"
PIN_CODEX_EFFORT="$(printf '%s\n' "$PIN_LINES" | sed -n 2p)"
[ -n "$PIN_CODEX_MODEL" ] || {
  echo "env: $PIN_FILE defines no FORGE_PIN_CODEX_MODEL — the model pin has no value"
  exit 3
}
[ -n "$PIN_CODEX_EFFORT" ] || {
  echo "env: $PIN_FILE defines no FORGE_PIN_CODEX_EFFORT — the reasoning-effort pin has no value"
  exit 3
}
# The per-card overrides still win, unchanged in shape (ADR-0018 D18.4).
MODEL="${FORGE_CODEX_MODEL:-$PIN_CODEX_MODEL}"
EFFORT="${FORGE_CODEX_EFFORT:-$PIN_CODEX_EFFORT}"

command -v "$CODEX_BIN" >/dev/null 2>&1 || {
  echo "env: $CODEX_BIN is not on PATH — the implementation lane cannot run"
  exit 3
}

RUNTIME="${FORGE_LANE_RUNTIME:-}"
[ -n "$RUNTIME" ] && [ -d "$RUNTIME" ] || {
  echo "env: FORGE_LANE_RUNTIME is unset or not a directory — run lane-setup.sh first"
  exit 3
}
CONTRACT="$RUNTIME/contract.md"
[ -s "$CONTRACT" ] || { echo "env: $CONTRACT is missing or empty"; exit 3; }

# TWO logs, and the split is load-bearing. `codex-events.jsonl` is the whole
# run, append-only, for the operator and the audit trail. `codex-events.current`
# holds ONLY the attempt in flight, and it is what the quota checks read.
#
# Measured, not theorised: reading the append-only log parks forever. The
# exhausted token_count from the failed attempt stays in the file after the
# window resets, so every post-wake check re-reads "100% used", parks again,
# and the run never retries. An append-only log cannot answer a question about
# *now*.
EVENTS="$RUNTIME/codex-events.jsonl"
CURRENT="$RUNTIME/codex-events.current.jsonl"
SESSION_FILE="$RUNTIME/codex-session-id"
MODEL_FILE="$RUNTIME/codex-model"
LAST_MESSAGE="$RUNTIME/codex-last.md"
# One attempt's exit code, carried out of the subshell it runs in, and the mark the watcher
# leaves when it fires. Both are per attempt and cleared before each.
ATTEMPT_RC="$RUNTIME/codex-attempt.rc"
ATTEMPT_FLAG="$RUNTIME/codex-attempt.timeout"
ATTEMPT_TIMED_OUT=no

cd "$WS" 2>/dev/null || { echo "env: workspace $WS does not exist"; exit 3; }
resolve_sandbox_roots || exit 3

mkdir -p "$PARK_ROOT" 2>/dev/null || {
  echo "env: park records cannot be written under $PARK_ROOT"
  exit 3
}

say() { printf '%s codex-run: %s\n' "$(date -u +%H:%M:%SZ)" "$*"; }

# BSD and GNU date spell "format this epoch" differently, and on the wrong one
# `-r` means "read this file's mtime" -- so a Linux host would print the raw
# integer for the one line an operator actually reads at 3am. Try both.
fmt_epoch() {
  date -u -r "$1" +%Y-%m-%dT%H:%M:%SZ 2>/dev/null \
    || date -u -d "@$1" +%Y-%m-%dT%H:%M:%SZ 2>/dev/null \
    || printf '%s' "$1"
}

# The same epoch as the reason a person reads on the board: minutes, and the zone said.
fmt_utc() {
  date -u -r "$1" '+%Y-%m-%d %H:%M UTC' 2>/dev/null \
    || date -u -d "@$1" '+%Y-%m-%d %H:%M UTC' 2>/dev/null \
    || printf '%s' "$1"
}

# JSON-escape one interpolated value. The park record declares a schema and a
# successor parses it: a `codex --version` carrying a quote, or a branch name
# carrying a backslash, must not be able to make the only route back into a
# half-finished session unreadable.
jesc() {
  printf '%s' "${1:-}" | tr -d '[:cntrl:]' | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g'
}

# ---------------------------------------------------------------------------
# WHICH MODEL ACTUALLY RAN (audit F22, third recurrence).
#
# The Codex desktop app rewrites ~/.codex/config.toml under a running lane. It
# did so on 2026-09-08 at 10:08:47, swapping the pin; the chunk authored three
# hours later recorded only a worker_session_id, and it was reviewed and
# approved with nothing on the card naming the model that wrote the diff.
# scripts/metrics.sh cannot fill that gap -- its model column comes from Hermes
# `sessions`/`session_model_usage`, which is the cheap DRIVER's model, never
# Codex's. The rollout Codex writes for its own session is the only place on
# this machine where the fact exists, so this is where it gets read.
#
# $MODEL -- the resolved pin, per-card override or not -- is what was ASKED
# for. It is intent, not evidence: the whole finding is that the request and
# the run can differ mid-flight. So the request is recorded only as a
# FALLBACK, and the fallback SAYS SO -- provenance quietly degrading to intent
# is F22 wearing the fix's clothes, and FORGE_CODEX_MODEL_SOURCE is the only
# thing that tells the two apart.
#
# Deliberately NOT fatal. By the time this runs the chunk is already paid for;
# losing the provenance must not lose the diff. It is not silent either.
#
# python3, not jq: quota-window.py and codex-progress.py are both python3 and
# both asserted executable above, so a lane run already cannot proceed without
# python3, while jq is optional in every script in this repo and this is the
# lane's hot path. The line also cannot be scraped safely -- a turn_context
# carries `"model"` TWICE, once at payload level and once nested under
# `collaboration_mode.settings`, so a greedy sed reads the wrong one the day
# they disagree, which is precisely the day this matters.
# ---------------------------------------------------------------------------
CODEX_MODEL=""
CODEX_EFFORT=""
CODEX_MODEL_SOURCE=""

rollout_model() { # <rollout path> -> "<model>\n<effort>", or nothing
  python3 - "$1" <<'PY' 2>/dev/null
import json
import sys

last_root = last_any = None
try:
    with open(sys.argv[1], "r", errors="replace") as handle:
        for line in handle:
            if '"turn_context"' not in line:
                continue
            try:
                payload = json.loads(line).get("payload") or {}
            except ValueError:
                continue
            model = payload.get("model")
            if not isinstance(model, str) or not model:
                continue
            effort = payload.get("effort")
            candidate = (model, effort if isinstance(effort, str) else "")
            # A ROOT turn wins over any sub-turn. Codex's own auto-review runs
            # as a sub-turn under a different, cheaper model (`codex-auto-review
            # low`, measured 2026-09-08), and recording THAT as the author is
            # F22 with a new hat. Today those land in a sibling rollout whose
            # filename carries the sub-turn's id, so matching the filename on
            # the session id already separates them; this survives a future
            # codex writing both into one file.
            if payload.get("turn_id") == payload.get("root_turn_id"):
                last_root = candidate
            last_any = candidate
except OSError:
    pass
chosen = last_root or last_any
if chosen:
    print(chosen[0])
    print(chosen[1])
PY
}

record_codex_model() {
  local rollout="" parsed
  # $MODEL, not ${FORGE_CODEX_MODEL:-}: since PR #65 the thing actually
  # requested is the RESOLVED PIN -- ${FORGE_CODEX_MODEL:-$PIN_CODEX_MODEL},
  # set once above and always non-empty by the time this runs. When #63 added
  # this fallback, FORGE_CODEX_MODEL was the only request signal that existed;
  # #65 gave the pin its own resolved value without updating this function, so
  # on the default path -- no per-card override, which is every production
  # run -- the fallback silently reverted to "unset" instead of naming the pin
  # actually asked for (F22, 2026-09-08 incident shape). $EFFORT is resolved
  # the same way at the line above (${FORGE_CODEX_EFFORT:-$PIN_CODEX_EFFORT}),
  # and just as non-empty here, so it gets the identical baseline: a requested
  # model with no requested effort beside it is the same gap in a smaller hat.
  CODEX_MODEL="$MODEL"
  CODEX_EFFORT="$EFFORT"
  CODEX_MODEL_SOURCE=requested
  # Matched on the FILENAME, which ends in the session id. `sort | tail -1` for
  # the same reason quota_verdict() sorts: the layout is
  # <YYYY>/<MM>/<DD>/rollout-<ISO-8601>-<uuid>.jsonl, so lexicographic order is
  # chronological, and `ls -t` past ARG_MAX silently sorts batch by batch.
  [ -n "${SESSION_ID:-}" ] && rollout="$(find "${CODEX_HOME:-$HOME/.codex}/sessions" \
      -name "*-$SESSION_ID.jsonl" -type f 2>/dev/null | sort | tail -1)"
  if [ -n "$rollout" ]; then
    parsed="$(rollout_model "$rollout")"
    if [ -n "$parsed" ]; then
      CODEX_MODEL="$(printf '%s\n' "$parsed" | sed -n 1p | tr -d '[:cntrl:]')"
      CODEX_EFFORT="$(printf '%s\n' "$parsed" | sed -n 2p | tr -d '[:cntrl:]')"
      CODEX_MODEL_SOURCE=rollout
    fi
  fi
  if [ "$CODEX_MODEL_SOURCE" = requested ]; then
    say "WARNING: no readable turn_context for session '${SESSION_ID:-none}';" \
        "recording the REQUESTED model '${CODEX_MODEL:-unset}' as" \
        "FORGE_CODEX_MODEL_SOURCE=requested" >&2
  fi
  # KEY=VALUE lines beside codex-session-id, and deliberately NOT re-declaring
  # FORGE_CODEX_MODEL: this file is a sourceable shape, and a file that sets the
  # input knob turns one `source` into "what ran" becoming "what to run next".
  {
    printf 'FORGE_CODEX_MODEL_RAN=%s\n' "$CODEX_MODEL"
    printf 'FORGE_CODEX_REASONING_EFFORT=%s\n' "$CODEX_EFFORT"
    printf 'FORGE_CODEX_MODEL_SOURCE=%s\n' "$CODEX_MODEL_SOURCE"
    if [ -n "$MODEL" ] && [ "$MODEL" != "$CODEX_MODEL" ]; then
      printf 'FORGE_CODEX_MODEL_REQUESTED=%s\n' "$MODEL"
    fi
  } > "$MODEL_FILE" || say "WARNING: $MODEL_FILE could not be written" >&2
  return 0
}

TOTAL_WAITED=0
PARKS=0

# ---------------------------------------------------------------------------
# What the provider last said about its windows.
#
# In practice this runs once, before the first attempt: every path that loops
# has just parked, and a park skips the gate because it already waited out the
# window that snapshot describes. The $CURRENT branch is kept because it is the
# correct precedence if a future caller re-gates mid-run, not because it fires
# today. Before the first attempt there is no stream, so the source is the
# newest session rollout on this machine -- the last thing Codex told anybody
# here. Tail it: rollouts reach megabytes and only the
# newest token_count matters. No source at all is `unknown`, and unknown lets
# the run start: a machine that has never run Codex has no snapshot, and
# refusing to start there would be a deadlock, not a safeguard. The reactive
# path below is what catches a limit we could not see coming.
# ---------------------------------------------------------------------------
quota_verdict() {
  local verdict
  if [ -s "$CURRENT" ]; then
    verdict="$("$QUOTA_WINDOW" --threshold "$PARK_PCT" "$CURRENT" 2>/dev/null)"
    [ -n "$verdict" ] && { printf '%s\n' "$verdict"; return 0; }
  fi
  local newest
  # Rollouts are stored as <YYYY>/<MM>/<DD>/rollout-<ISO-8601>-<uuid>.jsonl,
  # so lexicographic order IS chronological order. `xargs ls -t` was wrong
  # here: past ARG_MAX it sorts each batch separately and returns the newest
  # of the first batch, silently, once the session count grows.
  newest="$(find "${CODEX_HOME:-$HOME/.codex}/sessions" -name '*.jsonl' -type f \
              2>/dev/null | sort | tail -1)"
  if [ -n "$newest" ]; then
    verdict="$(tail -n 400 "$newest" 2>/dev/null \
                 | "$QUOTA_WINDOW" --threshold "$PARK_PCT" - 2>/dev/null)"
    [ -n "$verdict" ] && { printf '%s\n' "$verdict"; return 0; }
  fi
  printf 'unknown no-snapshot\n'
}

# Sleep until `wake_at` (+pad), or for POLL seconds when the provider gave no
# reset. Sleeps in TICK slices so a kill lands promptly and the log shows the
# park is alive rather than hung. Returns 5 if MAX_WAIT is exceeded.
park_until() {
  local wake="$1" windows="$2" target remaining
  PARKS=$((PARKS + 1))

  if [ "$wake" = unknown ]; then
    target=$(( $(now) + POLL ))
    say "PARKED on $windows; provider gave no reset time, re-probing in ${POLL}s"
  else
    target=$(( wake + PAD ))
    say "PARKED on $windows until $(fmt_epoch "$target")"
  fi
  # Never spin: a reset already in the past, or a clock ahead of the server's,
  # would otherwise re-attempt in a tight loop against a provider still saying no.
  local floor=$(( $(now) + POLL ))
  [ "$target" -lt "$floor" ] && target="$floor"
  # And never disappear. quota-window.py refuses to report an incredible reset,
  # but it is not the only thing that can put one here, and a park that outlasts
  # the operator is indistinguishable from a hang. Clamped, this costs one long
  # sleep and a re-probe; unclamped it costs the run.
  local ceiling=$(( $(now) + WAKE_HORIZON ))
  if [ "$target" -gt "$ceiling" ]; then
    say "capping an implausible wake time ($target) at $(fmt_epoch "$ceiling")"
    target="$ceiling"
  fi

  write_park_record "$wake" "$windows" "$target"
  # THE ALLOWANCE IS SPENT BEFORE THE SLEEP, NOT AFTER IT. A reset Codex states beyond what
  # is left of FORGE_QUOTA_MAX_WAIT ends in the same block however long this sleeps, and the
  # sleep is spent holding the host's only worker slot. So say it now: the record above is
  # already on disk (its session is what the unblock resumes), and nothing below was entered.
  # Only a STATED reset can be judged this way; with none, the loop below bounds the polling.
  GIVEUP_RESET=""
  if [ "$wake" != unknown ] && [ "$MAX_WAIT" -gt 0 ] \
     && [ $(( TOTAL_WAITED + target - $(now) )) -gt "$MAX_WAIT" ]; then
    GIVEUP_RESET="$wake"
    say "giving up at once: the window resets at $(fmt_utc "$wake")," \
        "more than FORGE_QUOTA_MAX_WAIT=${MAX_WAIT}s allows after ${TOTAL_WAITED}s already waited"
    return 5
  fi
  say "PARK-COMMENT env: codex usage limit on $windows;" \
      "waiting until $target (epoch), session=${SESSION_ID:-none}," \
      "park=$PARK_ROOT/$TASK_ID.json"

  while :; do
    remaining=$(( target - $(now) ))
    [ "$remaining" -le 0 ] && break
    if [ "$MAX_WAIT" -gt 0 ] && [ "$TOTAL_WAITED" -ge "$MAX_WAIT" ]; then
      say "giving up: waited ${TOTAL_WAITED}s, over FORGE_QUOTA_MAX_WAIT=${MAX_WAIT}s"
      return 5
    fi
    [ "$remaining" -gt "$TICK" ] && remaining="$TICK"
    sleep "$remaining"
    TOTAL_WAITED=$(( TOTAL_WAITED + remaining ))
    [ $(( TOTAL_WAITED % 300 )) -lt "$TICK" ] &&
      say "still parked; $(( target - $(now) ))s to go, ${TOTAL_WAITED}s waited"
  done
  say "window reset reached; resuming"
  return 0
}

# The block reason for a park that gave up -- the script's last line, which lane.sh's
# reason_from reads. It keeps `env: codex usage limit on <windows>` as its opening, which
# the operator guide, the staged-run guide and the quota cases all name.
quota_give_up() { # <windows>
  if [ -n "${GIVEUP_RESET:-}" ]; then
    local kept="unblock the card after that time to run it again"
    [ -z "${SESSION_ID:-}" ] || kept="the session and the worktree's unfinished edits are kept — unblock the card after that time to resume them"
    echo "env: codex usage limit on $1; the quota resets at $(fmt_utc "$GIVEUP_RESET")," \
         "longer than FORGE_QUOTA_MAX_WAIT=${MAX_WAIT}s allows; $kept;" \
         "park record at $PARK_ROOT/$TASK_ID.json"
  else
    echo "env: codex usage limit on $1; waited ${TOTAL_WAITED}s," \
         "over FORGE_QUOTA_MAX_WAIT=${MAX_WAIT}s; park record at" \
         "$PARK_ROOT/$TASK_ID.json"
  fi
}

write_park_record() {
  local wake="$1" windows="$2" target="$3"
  # Refreshed here, not merely carried: a park is precisely the window in which
  # the operator's Codex desktop app rewrites the pin, and the record is what a
  # successor resumes from. It already carries codex_version for the same
  # reason (F22).
  record_codex_model
  # Keyed by TASK, not run id: a run that dies during a multi-hour park is
  # exactly the case this record exists for, and its successor has a new run
  # id. Kept outside the worktree and outside $TMPDIR for the same reason the
  # blast-radius baseline is: Codex can write both.
  #
  # Written to a sibling and renamed, never in place. `cat >` truncates first,
  # so a kill landing between the truncate and the write leaves an EMPTY record
  # -- and a supervisor killed mid-park is the precise scenario this file exists
  # to survive. rename(2) is atomic within a directory: a reader sees the whole
  # old record or the whole new one.
  local tmp="$PARK_ROOT/.$TASK_ID.json.$$"
  cat > "$tmp" << JSON
{
  "schema": "forge.park.v1",
  "task_id": "$(jesc "$TASK_ID")",
  "run_id": "$(jesc "$RUN_ID")",
  "workspace": "$(jesc "$WS")",
  "branch": "$(jesc "$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo unknown)")",
  "codex_session_id": "$(jesc "${SESSION_ID:-}")",
  "codex_version": "$(jesc "$("$CODEX_BIN" --version 2>/dev/null | head -1)")",
  "codex_model": "$(jesc "$CODEX_MODEL")",
  "codex_reasoning_effort": "$(jesc "$CODEX_EFFORT")",
  "codex_model_source": "$(jesc "$CODEX_MODEL_SOURCE")",
  "blocked_windows": "$(jesc "$windows")",
  "resets_at": "$(jesc "$wake")",
  "wake_at": $target,
  "parked_at": $(now),
  "parks": $PARKS,
  "seconds_waited": $TOTAL_WAITED
}
JSON
  mv -f "$tmp" "$PARK_ROOT/$TASK_ID.json" 2>/dev/null || {
    rm -f "$tmp"
    say "WARNING: the park record could not be written to $PARK_ROOT"
  }
}

read_session_id() {
  [ -s "$SESSION_FILE" ] && SESSION_ID="$(head -1 "$SESSION_FILE" | tr -d '[:space:]')"
}

# ---------------------------------------------------------------------------
# One attempt. First attempt hands over the contract; later ones resume the
# same session, because the whole point of waiting is to keep the context.
#
# `codex exec resume` takes neither -s, -C nor --add-dir (measured against
# codex-cli 0.148 --help), so the sandbox grant that lets Codex commit inside a
# worktree cannot be restated the way §4 states it. It is passed as the
# equivalent -c overrides instead rather than trusting that a resumed session
# inherits them -- an assumption whose failure mode is a silent loss of write
# access to the shared .git, which is the defect that cost this repo a rung.
# ---------------------------------------------------------------------------
build_argv() {
  # Built as one always-non-empty array. macOS ships bash 3.2, where expanding
  # an EMPTY array under `set -u` is an unbound-variable error -- so an
  # `opts=()` holding a maybe-absent -m would abort the script on the default
  # path, where FORGE_CODEX_MODEL is unset. Never expand a possibly-empty array.
  ARGV=("$CODEX_BIN" exec)
  if [ -n "${SESSION_ID:-}" ]; then
    ARGV=("${ARGV[@]}" resume "$SESSION_ID")
  fi
  ARGV=("${ARGV[@]}" --json)
  # THE PIN. On the common path so it reaches BOTH branches, and unconditional
  # so ~/.codex/config.toml never gets to resolve the model. -m and -c are the
  # only model-affecting flags `codex exec resume` accepts; see the table in
  # the header. quota/codex-pin-on-the-{fresh,resume}-branch-mutation-is-caught
  # drive a copy of this file with this line made conditional on each branch in
  # turn, so "the flag is somewhere in the file" cannot pass for "it reaches
  # both invocations".
  ARGV=("${ARGV[@]}" -m "$MODEL" -c "model_reasoning_effort=\"$EFFORT\"")
  # THE APPROVAL PIN, for the same reason and on the same common path. Left
  # unstated, the lane inherits Codex's default plus whatever ~/.codex/config.toml
  # holds -- and the desktop app rewrites that file. With `approvals_reviewer =
  # "auto_review"` there, rehearsals 1-6 escalated `git add` / `git commit` out
  # of the sandbox and had them approved. Under `never` a command the sandbox
  # refuses is a plain failure returned to the model, not an unsandboxed retry.
  # `codex exec` has no -a flag (codex-cli 0.164.0), only -c, which it shares
  # with `exec resume`. quota/codex-run-pins-approval-never-on-both-branches.
  ARGV=("${ARGV[@]}" -c 'approval_policy="never"')

  if [ -n "${SESSION_ID:-}" ]; then
    # `codex exec resume` accepts neither -s, -C nor --add-dir (measured
    # against codex-cli 0.148 `--help`), so §4's sandbox grant cannot be
    # restated the way §4 states it. Pass the equivalent -c overrides rather
    # than trusting a resumed session to inherit them: the failure mode of that
    # assumption is silent loss of write access to the shared .git, which is
    # the defect that cost this repo a rung to find the first time.
    local prompt="$RESUME_PROMPT"
    if [ "$BOUNCE_DELIVERED" = no ] && [ -s "$BOUNCE_PROMPT_FILE" ]; then
      prompt="$(cat "$BOUNCE_PROMPT_FILE")"
    fi
    local roots_toml="" rroot
    for rroot in "${SANDBOX_ROOTS[@]}"; do
      roots_toml="${roots_toml:+$roots_toml,}\"$rroot\""
    done
    ARGV=("${ARGV[@]}"
          -c 'sandbox_mode="workspace-write"'
          -c "sandbox_workspace_write.writable_roots=[$roots_toml]"
          --output-last-message "$LAST_MESSAGE"
          "$prompt")
  else
    ARGV=("${ARGV[@]}" -C "$WS" -s workspace-write)
    local froot
    for froot in "${SANDBOX_ROOTS[@]}"; do
      ARGV=("${ARGV[@]}" --add-dir "$froot")
    done
    ARGV=("${ARGV[@]}"
          --output-last-message "$LAST_MESSAGE"
          "$(cat "$CONTRACT")")
  fi
}

# A bounce re-entry (epic FL3) resumes the implementer's OWN session with the
# reviewer's reasons instead of the park prompt below: lane.sh seeds
# $SESSION_FILE with the session that wrote the branch and writes the reasons
# to $BOUNCE_PROMPT_FILE. They are delivered once, on the first resumed
# attempt; a park after that resumes with the ordinary prompt, which is then
# true — nothing about the contract changed between the park and the wake.
BOUNCE_PROMPT_FILE="$RUNTIME/bounce-prompt.md"
BOUNCE_DELIVERED=no

RESUME_PROMPT="A provider usage limit interrupted the previous turn. Nothing you
did caused it and nothing about the contract has changed. Continue where you
stopped: re-read the working tree to see what is already done, then finish the
contract. Do not start over and do not revert your own earlier work."

RESUME_PROMPT_AFTER_TIMEOUT="The previous turn ran past its time limit and was stopped before it
finished; the contract has not changed. Continue where you stopped: re-read the
working tree to see what is already done, then finish the contract. Do not start
over and do not revert your own earlier work. If a command hung, give it a
timeout or find another way to the same check rather than running it again as it was."

# ---------------------------------------------------------------------------
# ENDING AN ATTEMPT. The attempt's processes are found by walking children from the
# subshell that runs the pipeline, because the things to end are not in one process
# group: Codex runs its tool commands as it sees fit, macOS has no setsid, and the
# `set -m` + `kill -- -pgid` of scripts/watchdog.sh would also move this pipeline out of
# the lane's own group, so a lane torn down by its supervisor would stop taking Codex with it.
#
# The tree is read BEFORE the TERM: once a parent dies its children are re-parented away
# and a second walk cannot find them, which is how a grandchild outlives the attempt.
# TERM first so Codex can clean up; whatever is still alive after the grace is KILLed,
# including a child that ignores TERM.
# ---------------------------------------------------------------------------
_tree() { # <pid> -> its descendants, one per line
  local child
  for child in $(pgrep -P "$1" 2>/dev/null); do
    printf '%s\n' "$child"
    _tree "$child"
  done
}

end_tree() { # <root pid>: end everything under it, never the root itself
  local pids p alive late steps=0
  pids="$(_tree "$1")"
  [ -n "$pids" ] || return 0
  # shellcheck disable=SC2086
  kill -TERM $pids 2>/dev/null
  while [ "$steps" -lt $(( 10#$KILL_GRACE * 5 )) ]; do
    alive=""
    for p in $pids; do kill -0 "$p" 2>/dev/null && alive=yes; done
    [ -z "$alive" ] && return 0
    sleep 0.2
    steps=$((steps + 1))
  done
  # Only what is STILL ALIVE at the last poll: a pid that has gone may have been handed to
  # something else in the grace, and the snapshot is old.
  late=""
  for p in $pids; do kill -0 "$p" 2>/dev/null && late="$late $p"; done
  pids="$late $(_tree "$1")"
  # shellcheck disable=SC2086
  kill -KILL $pids 2>/dev/null
  return 0
}

# One attempt, run as ONE background job so a watcher can end it:
#
#     ( codex | tee -a EVENTS | tee CURRENT | PROGRESS ; echo "${PIPESTATUS[0]}" > RC ) &
#
# Still a straight pipeline inside, so PIPESTATUS reads codex's exit code and not tee's or the
# condenser's -- process substitution plus `wait` does not reliably do that on bash 3.2 -- and
# the code is carried out of the subshell in a file. The subshell's own stderr is silenced so
# bash's "Terminated: 15" notice for an ended stage never reaches the log; the stages' stderr
# is passed through on fd 3, which is exactly where it went before.
#
# The watcher polls once a second against $SECONDS (no fork per tick), marks the attempt as
# timed out BEFORE it ends anything, and is waited for -- not killed -- when it has fired, or
# the KILL stage would be cut off by the attempt ending under it.
attempt_once() {
  local rc job watcher=""
  : > "$CURRENT"
  build_argv
  if [ -n "${SESSION_ID:-}" ]; then
    say "resuming session $SESSION_ID (attempt $ATTEMPT)"
  else
    say "starting codex (attempt $ATTEMPT)"
  fi
  ATTEMPT_TIMED_OUT=no
  rm -f "$ATTEMPT_RC" "$ATTEMPT_FLAG"
  (
    exec 3>&2 2>/dev/null
    UV_CACHE_DIR="$FORGE_LANE_RUNTIME/uv-cache" "${ARGV[@]}" < /dev/null 2>&3 \
      | tee -a "$EVENTS" 2>&3 \
      | tee "$CURRENT" 2>&3 \
      | "$PROGRESS" --session-id-file "$SESSION_FILE" 2>&3
    echo "${PIPESTATUS[0]}" > "$ATTEMPT_RC"
  ) &
  job=$!
  if [ "$MAX_RUN_SEC" -gt 0 ]; then
    (
      # +1 because $SECONDS counts whole seconds: the attempt is never ended EARLY, only
      # up to a second late. It keeps looking until the job is gone, so a stage that was not
      # forked yet when the tree was read is found on the next pass.
      deadline=$(( SECONDS + MAX_RUN_SEC + 1 ))
      while kill -0 "$job" 2>/dev/null; do
        if [ "$SECONDS" -ge "$deadline" ]; then
          : > "$ATTEMPT_FLAG"
          end_tree "$job"
        fi
        sleep 1
      done
    ) > /dev/null 2>&1 &
    watcher=$!
  fi
  INT_JOB="$job"; INT_WATCHER="$watcher"
  wait "$job" 2>/dev/null
  INT_JOB=""; INT_WATCHER=""
  if [ -n "$watcher" ]; then
    [ -e "$ATTEMPT_FLAG" ] || kill "$watcher" 2>/dev/null
    wait "$watcher" 2>/dev/null
  fi
  rc=""
  [ -s "$ATTEMPT_RC" ] && rc="$(head -1 "$ATTEMPT_RC")"
  case "$rc" in ""|*[!0-9]*) rc=1;; esac
  # The watcher's mark ALONE is the timeout, whatever the exit code: a codex that traps TERM
  # and exits 0 has not finished -- unfinished work must never pass as a clean finish. The
  # watcher marks only while the job is alive, a moment before it ends anything.
  if [ -e "$ATTEMPT_FLAG" ]; then
    ATTEMPT_TIMED_OUT=yes
    [ "$rc" -ne 0 ] || rc=124
  fi
  BOUNCE_DELIVERED=yes
  read_session_id
  # Keep each attempt before scratch cleanup or quota parking. Session usage is
  # cumulative; the reader keeps only the last record of a resumed session.
  "$SCRIPT_DIR/lane-usage.sh" "${HERMES_KANBAN_BOARD:-}" "$TASK_ID" "$RUN_ID:$ATTEMPT" "${SESSION_ID:-}" || :
  return "$rc"
}

# INT and QUIT, from a person at a foreground terminal. The attempt is a background job, and
# bash starts those with both signals IGNORED (and `trap - INT QUIT` inside the job does not
# undo it), so without this a Ctrl-C ended this script and left Codex and everything under it
# running. The same tree kill the watcher uses, then 130 / 131 as a shell would. Where this
# script itself starts with them ignored -- run in the background by lane.sh -- bash makes the
# traps no-ops, which leaves the lane's own path exactly as it was. TERM is not trapped.
INT_JOB=""; INT_WATCHER=""
on_interrupt() { # <exit code>
  trap '' INT QUIT
  [ -z "$INT_WATCHER" ] || kill "$INT_WATCHER" 2>/dev/null
  [ -z "$INT_JOB" ] || end_tree "$INT_JOB"
  say "interrupted; the attempt's processes were ended"
  exit "$1"
}
trap 'on_interrupt 130' INT
trap 'on_interrupt 131' QUIT

# A timed-out attempt ends the run (exit 4), and the run's scratch directory goes with the
# card's next run id -- so the session is left where the NEXT run looks for one: a record
# keyed by task, <task>.resume, beside the park record and adopted the same way. It is a
# different file from the park record because that one means "parked for quota until", which
# scripts/run-watch.sh and digest.sh say aloud to the operator. Atomic for the same reason.
#
# Written even when no session id had been captured (its session is then empty and nothing is
# adopted): the record is also how scripts/lane.sh knows the next run CONTINUES a stopped
# attempt whose worktree may hold unfinished edits and a red check, which lane-setup.sh must
# then tolerate instead of blocking `failing-prereq` before Codex is resumed.
keep_session_for_resume() {
  local tmp="$PARK_ROOT/.$TASK_ID.resume.$$" at
  at="$(now)"
  cat > "$tmp" << JSON
{
  "schema": "forge.resume.v1",
  "task_id": "$(jesc "$TASK_ID")",
  "run_id": "$(jesc "$RUN_ID")",
  "workspace": "$(jesc "$WS")",
  "codex_session_id": "$(jesc "$SESSION_ID")",
  "reason": "attempt-limit",
  "parked_at": $at
}
JSON
  mv -f "$tmp" "$PARK_ROOT/$TASK_ID.resume" 2>/dev/null || { rm -f "$tmp"; return 1; }
}

# The block reason for an attempt ended at its limit -- the script's last line.
timeout_give_up() {
  local shown kept written=no
  if [ $(( MAX_RUN_SEC % 60 )) -eq 0 ]; then shown="$(( MAX_RUN_SEC / 60 )) min"; else shown="${MAX_RUN_SEC} s"; fi
  keep_session_for_resume && written=yes
  if [ "$written" != yes ]; then
    say "WARNING: the resume record could not be written to $PARK_ROOT"
    kept="the resume record could not be written, so the next run will not know the worktree holds unfinished edits — raise the limit"
  elif [ -n "${SESSION_ID:-}" ]; then
    say "attempt $ATTEMPT ran ${shown} without finishing and was ended; session $SESSION_ID kept in $PARK_ROOT/$TASK_ID.resume"
    kept="the session and the worktree's unfinished edits are kept — unblock the card to resume them, or raise the limit"
  else
    say "attempt $ATTEMPT ran ${shown} without finishing and was ended; no session id had been captured"
    kept="no session had started, so unblocking starts a fresh attempt in the same worktree — or raise the limit"
  fi
  echo "env: codex ran ${shown} without finishing (limit FORGE_CODEX_MAX_RUN_MIN); $kept"
}

SESSION_ID=""
ATTEMPT=0
JUST_PARKED=no
read_session_id

# A supervisor killed during a multi-hour park leaves the run to a successor
# with a NEW run id and therefore a new, empty scratch directory -- so the
# session id is gone from where this run would look for it. The park record is
# keyed by task for exactly this: adopt its session id and continue the same
# Codex session instead of paying for the comprehension twice. Only when the
# workspace matches; a record pointing somewhere else is evidence of a moved
# card, not an invitation to resume into the wrong tree.
#
# Two records can carry the way back, both keyed by task and read the same way: the park
# record a quota wait leaves, and the <task>.resume a timed-out attempt leaves (see
# keep_session_for_resume). The NEWER is tried first, and the other only if that one is
# refused -- a stale record of one kind must not hide a live one of the other.
adopt_record() { # <file> <what to call it in the log> -> 0 when SESSION_ID was set from it
  local file="$1" what="$2" rc
  record_check "$file"; rc=$?
  [ -n "$REC_SESSION" ] || return 1
  if [ "$rc" != 0 ]; then
    say "ignoring $what: $REC_WHY"
    return 1
  fi
  SESSION_ID="$REC_SESSION"
  say "adopting session $SESSION_ID from the $what left by an earlier run"
  return 0
}
if [ -z "$SESSION_ID" ]; then
  PARK_FILE="$PARK_ROOT/$TASK_ID.json"
  RESUME_FILE="$PARK_ROOT/$TASK_ID.resume"
  if [ "$RESUME_FILE" -nt "$PARK_FILE" ]; then
    adopt_record "$RESUME_FILE" "resume record" && RESUME_PROMPT="$RESUME_PROMPT_AFTER_TIMEOUT"
    [ -n "$SESSION_ID" ] || adopt_record "$PARK_FILE" "park record"
  else
    adopt_record "$PARK_FILE" "park record" \
      || { adopt_record "$RESUME_FILE" "resume record" && RESUME_PROMPT="$RESUME_PROMPT_AFTER_TIMEOUT"; }
  fi
fi

while :; do
  ATTEMPT=$((ATTEMPT + 1))

  # Pre-emptive: decide BEFORE spawning Codex, which is the only boundary in a
  # chunk where nothing has been mutated and a stop costs nothing.
  if [ "$JUST_PARKED" = yes ]; then
    JUST_PARKED=no
    say "pre-flight: skipped — the window this run waited on has just reset"
    verdict="clear"
  else
    verdict="$(quota_verdict)"
  fi
  case "$verdict" in
    blocked*)
      wake="${verdict#*wake_at=}"; wake="${wake%% *}"
      windows="${verdict#*windows=}"; windows="${windows%% *}"
      say "pre-flight: $verdict"
      park_until "$wake" "$windows" || {
        quota_give_up "$windows"
        exit 5
      }
      JUST_PARKED=yes
      continue
      ;;
    unknown*)
      say "pre-flight: $verdict (proceeding; no snapshot to judge)"
      ;;
  esac

  # Captured explicitly: `$?` read after a completed `if` is the status of the
  # `if` itself, which is 0 whenever the condition merely tested false. That
  # reported every usage-limit exit as "codex exited 0".
  attempt_once
  rc=$?
  if [ "$rc" -eq 0 ]; then
    say "codex finished cleanly after $ATTEMPT attempt(s), ${TOTAL_WAITED}s waited"
    # Before anything is cleaned up, and never fatal: forge-lane §7 copies this
    # file's values into the chunk envelope, and a run whose provenance could
    # not be read is still a run whose diff must reach a PR.
    record_codex_model
    say "codex model: ${CODEX_MODEL:-unset} ${CODEX_EFFORT:-} (source: $CODEX_MODEL_SOURCE)"
    # Unconditionally, not `[ "$PARKS" -gt 0 ]`. A run that ADOPTED a record
    # never parks itself, so the guarded form left the record on disk after a
    # clean finish -- and the next run on that card would adopt a session that
    # had already completed, sending it "a usage limit interrupted you" against
    # a contract that has since moved on. The task is done; the record is spent.
    rm -f "$PARK_ROOT/$TASK_ID.json" "$PARK_ROOT/$TASK_ID.resume"
    exit 0
  fi

  # Reactive: the limit landed mid-turn. Ask the stream it just wrote, not a
  # guess about the exit code -- codex returns non-zero for many reasons and
  # only one of them is worth waiting out.
  #
  # $CURRENT, never $EVENTS. This is the same rule the pre-flight gate follows
  # and the reason the two logs exist: the append-only log still holds the
  # exhausted token_count and the usage_limit_reached marker from attempt 1, so
  # asking IT after attempt 2 fails for an unrelated reason -- a dropped
  # connection, an expired token -- reports a limit that is no longer real and
  # parks on a window the provider now says is 5% used. Nothing bounds that by
  # default. An append-only log cannot answer a question about *now*.
  verdict="$("$QUOTA_WINDOW" --threshold "$PARK_PCT" "$CURRENT" 2>/dev/null)"
  case "$verdict" in
    blocked*)
      wake="${verdict#*wake_at=}"; wake="${wake%% *}"
      windows="${verdict#*windows=}"; windows="${windows%% *}"
      say "codex exited $rc on a usage limit: $verdict"
      park_until "$wake" "$windows" || {
        quota_give_up "$windows"
        exit 5
      }
      JUST_PARKED=yes
      ;;
    *)
      # An attempt ended at its time limit is not "an unrelated failure": its session is the
      # whole point, and is left for the unblock instead of cleared. The usage-limit arm
      # above still comes first -- a window that is really exhausted is waited out, and the
      # time spent there does not count against the attempt.
      if [ "$ATTEMPT_TIMED_OUT" = yes ]; then
        timeout_give_up
        exit 4
      fi
      say "codex exited $rc and the stream shows no usage limit ($verdict)"
      rm -f "$PARK_ROOT/$TASK_ID.json" "$PARK_ROOT/$TASK_ID.resume"
      echo "env: codex exec exited $rc for a reason that is not a usage limit;" \
           "see $EVENTS"
      exit 4
      ;;
  esac
done
