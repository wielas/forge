#!/usr/bin/env bash
# =============================================================================
# forge metrics — the flywheel's numbers, computed instead of asserted.
#
# `docs/retro-metrics.md` defines the numbers that decide whether the Forge is
# improving. Until this script existed, /retro asked a language model to derive
# them by reading printed board output — which is ADR-0003's exact prohibition
# applied to the one component whose whole purpose is to be trustworthy. It had
# already failed in every way it could (audit F27): a bounce rate of 0.00 on a
# run with 12 bounces, a row reading "n/a — noncanonical metadata", no row at
# all for the largest run to date, and 22 malformed chunk envelopes nobody saw
# for three days because nothing ever queried the board's own exhaust.
#
# READ-ONLY BY DESIGN, via a snapshot copy. The live board is only ever read —
# copied byte for byte into a private temp dir, fingerprinted before and after
# to prove the copy is not torn, and queried there. `make verify`'s
# metrics/is-read-only case hashes the original across invocations to keep it so.
#
# It used to open the live file `file:...?mode=ro` instead, which was wrong
# twice (audit F47). A read-only connection cannot create the `-shm` file that
# WAL requires, and every Hermes board is `journal_mode=wal` — so it worked only
# while some other process happened to hold the board open, and failed on a
# board at rest, which is exactly the state a board is in when someone sits down
# to run /retro. And `mode=ro` never addressed the torn read at all: a report
# assembled from a board being written underneath it is inconsistent whether or
# not the connection opens. The snapshot is the pattern `forgeboard-report`'s
# own `hermes.py` uses, and it fixes both.
#
# THE SNAPSHOT NO LONGER LIVES HERE. It is scripts/board-snapshot.sh, shared
# with verify.sh's live-board check, because the fix above landed on this file
# and stopped — while a check forty lines inside verify.sh went on opening a
# live board `mode=ro` for weeks afterwards, and cost a second finding (F67).
# One implementation, one behaviour, one place to fix it next time.
#
# Usage:
#   ./scripts/metrics.sh <board-slug>                    # human-readable report
#   ./scripts/metrics.sh <board-slug> --json             # the same numbers, JSON
#   ./scripts/metrics.sh <board-slug> --markdown-row     # a docs/retro-metrics.md row
#   ./scripts/metrics.sh <board-slug> --since 2026-07-29 --until 2026-07-30
#
# --since/--until are LOCAL calendar dates and both ends are inclusive.
#
# Exit: 0 on success, 2 on a usage or environment error.
# =============================================================================
set -uo pipefail

# Anchored to CONTENT, never to line numbers. `sed -n '2,27p'` printed the
# rationale and stopped one line before `# Usage:`, and the no-board branch's
# `sed -n '17,25p'` printed nine lines of F47 prose containing no usage line at
# all — both ranges were pinned to a header that had since moved beneath them,
# and metrics/help-exits-zero asserted only the exit code, so nothing reddened.
help_text()  { awk '/^# ={10}/ { n++; if (n == 2) exit; next } n == 1' "$0"; }
usage_text() { sed -n '/^# Usage:/,/^# Exit:/p' "$0"; }

BOARD=""; SINCE=""; UNTIL=""; FORMAT="text"
while [ $# -gt 0 ]; do
  case "$1" in
    --since) SINCE="${2:?--since needs YYYY-MM-DD}"; shift 2;;
    --until) UNTIL="${2:?--until needs YYYY-MM-DD}"; shift 2;;
    --json) FORMAT="json"; shift;;
    --markdown-row) FORMAT="markdown-row"; shift;;
    -h|--help) help_text; exit 0;;
    -*) echo "unknown arg: $1" >&2; exit 2;;
    *) [ -z "$BOARD" ] || { echo "only one board slug: got '$BOARD' and '$1'" >&2; exit 2; }
       BOARD="$1"; shift;;
  esac
done
[ -n "$BOARD" ] || { usage_text >&2; exit 2; }
for tool in sqlite3 jq; do
  command -v "$tool" >/dev/null 2>&1 || { echo "$tool is not on PATH" >&2; exit 2; }
done
HERE="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" 2>/dev/null && pwd -P)" || {
  echo "metrics script directory cannot be resolved" >&2
  exit 2
}
CONTRACT="$HERE/../rubrics/run-metadata-contract.json"
BLOCKED_REASON_PATTERN="$(jq -er '.blocked_reason_pattern | select(type == "string")' \
  "$CONTRACT" 2>/dev/null)" || {
  echo "blocked reason contract is unreadable at $CONTRACT" >&2
  exit 2
}
for d in $SINCE $UNTIL; do
  case "$d" in [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]) ;;
    *) echo "dates must be YYYY-MM-DD: got '$d'" >&2; exit 2;; esac
done

# [MEASURED, audit] Per-board databases live under <kanban home>/boards/<slug>/.
# The slug `default` is the exception: it is the top-level kanban.db. That same
# top-level file EXISTS for every other board too — as a stale, empty legacy
# artifact — so there is deliberately no fallback to it. A board we cannot find
# is an error, never a silent zero.
HERMES_ROOT="${HERMES_HOME:-$HOME/.hermes}"
KANBAN_ROOT="${HERMES_KANBAN_HOME:-$HERMES_ROOT/kanban}"
if [ "$BOARD" = "default" ]; then DB="$HERMES_ROOT/kanban.db"
else DB="$KANBAN_ROOT/boards/$BOARD/kanban.db"; fi
[ -f "$DB" ] || { echo "no board database at $DB" >&2; exit 2; }

# ---------------------------------------------------------------------------
# The snapshot (audit F47, F67), delegated to the one primitive that does it.
# scripts/board-snapshot.sh copies the board and its durable sidecars into a
# private directory, fingerprints the source across the copy so a torn read is
# refused rather than reported, opens the copy read-write — which is what lets
# SQLite build the `-shm` that `mode=ro` on the live file could not be given —
# and prints a path it has already proved will open.
#
# The `[ -n "$SNAP" ]` guard is not belt-and-braces. It is F47's unrecorded
# second half asserted at the call site: a failed read that prints nothing and
# claims success is worse than a failed read, so an empty stdout from the
# snapshot is an error here even if its exit code were ever to lie.
# ---------------------------------------------------------------------------
SNAPDIR="$(mktemp -d "${TMPDIR:-/tmp}/forge-metrics-snap.XXXXXX")"
SQLF="$SNAPDIR/query.sql"
trap 'rm -rf "$SNAPDIR"' EXIT
SNAP="$("$HERE/board-snapshot.sh" "$DB" "$SNAPDIR/board")" || {
  echo "could not snapshot board $BOARD; refusing to report numbers from a board that was not read" >&2
  exit 2; }
[ -n "$SNAP" ] || { echo "snapshot of board $BOARD returned no path" >&2; exit 2; }

# Timestamps in this schema are true Unix epoch seconds (`int(time.time())` in
# hermes_cli/kanban_db.py; confirmed by the db file's mtime matching MAX(
# created_at) exactly on three boards). The trap is on the OTHER side: --since
# is a local calendar date, and bare strftime('%s','2026-07-29') resolves to
# UTC midnight, which is the wrong instant by the UTC offset. The 'utc'
# modifier reads the literal as local time and returns the real epoch for it,
# so a day boundary means the operator's midnight, not Greenwich's.
epoch_of() { sqlite3 :memory: "SELECT strftime('%s','$1'${2:+,'$2'},'utc');"; }
SINCE_E=0; UNTIL_E=99999999999
[ -n "$SINCE" ] && SINCE_E="$(epoch_of "$SINCE")"
[ -n "$UNTIL" ] && UNTIL_E="$(epoch_of "$UNTIL" '+1 day')"   # --until is inclusive

# Join the board's trusted worker_session_id to the state database belonging to
# that exact run profile. Profile state is a second live SQLite substrate, so it
# gets the same WAL-safe snapshot treatment as the board. A missing/unreadable
# state database degrades only this section: the board metrics remain useful and
# the affected run is explicitly unjudged instead of acquiring zero usage.
driver_usage_json() { # $1=base JSON carrying private _driver_runs
  local base_json="$1"
  local sessions_file="$SNAPDIR/driver-sessions.ndjson"
  local joins_file="$SNAPDIR/driver-joins.ndjson"
  local unjudged_file="$SNAPDIR/driver-unjudged.ndjson"
  local limitations_file="$SNAPDIR/driver-limitations.ndjson"
  local runs_file="$SNAPDIR/driver-runs.b64"
  local profile_root="$HERMES_ROOT/profiles"
  local encoded run_json profile session_id
  local state_dir state_source state_snap session_json state_error
  local joined unjudged eligible rate

  : > "$sessions_file"
  : > "$joins_file"
  : > "$unjudged_file"
  : > "$limitations_file"
  printf '%s' "$base_json" | jq -rc '._driver_runs[] | @base64' > "$runs_file"

  while IFS= read -r encoded; do
    [ -n "$encoded" ] || continue
    run_json="$(jq -cn --arg encoded "$encoded" '$encoded | @base64d | fromjson')"
    profile="$(printf '%s' "$run_json" | jq -r '.profile')"
    session_id="$(printf '%s' "$run_json" | jq -r '.worker_session_id // empty')"

    if [ -z "$session_id" ]; then
      printf '%s' "$run_json" | jq -c \
        '. + {reason:"missing-worker-session-id"}' >> "$unjudged_file"
      continue
    fi
    case "$session_id" in
      *[!A-Za-z0-9._:~-]*)
        printf '%s' "$run_json" | jq -c \
          '. + {reason:"invalid-worker-session-id"}' >> "$unjudged_file"
        continue;;
    esac
    case "$profile" in
      ""|.|..|*[!A-Za-z0-9._-]*)
        printf '%s' "$run_json" | jq -c \
          '. + {reason:"invalid-profile"}' >> "$unjudged_file"
        continue;;
    esac

    state_dir="$SNAPDIR/profile-states/$profile"
    state_source="$profile_root/$profile/state.db"
    mkdir -p "$state_dir"

    if [ -f "$state_dir/unavailable" ]; then
      printf '%s' "$run_json" | jq -c \
        '. + {reason:"profile-state-unavailable"}' >> "$unjudged_file"
      continue
    fi
    if [ -f "$state_dir/snapshot-path" ]; then
      state_snap="$(sed -n '1p' "$state_dir/snapshot-path")"
    else
      state_snap=""
      if [ -f "$state_source" ]; then
        state_snap="$("$HERE/board-snapshot.sh" "$state_source" "$state_dir/snapshot" \
                        2>"$state_dir/snapshot.err")" || state_snap=""
      fi
      if [ -z "$state_snap" ]; then
        printf '%s\n' "profile state unavailable: $profile" > "$state_dir/unavailable"
        jq -cn --arg message "profile state unavailable: $profile" '$message' \
          >> "$limitations_file"
        printf '%s' "$run_json" | jq -c \
          '. + {reason:"profile-state-unavailable"}' >> "$unjudged_file"
        continue
      fi
      printf '%s\n' "$state_snap" > "$state_dir/snapshot-path"
    fi

    # Coverage is a property of runs, while usage is a property of sessions.
    # Hermes may legitimately attach more than one completed run to the same
    # profile/session tuple (the live forge-ladder replay does). Once that
    # unique tuple has joined, preserve the additional run mapping without
    # querying or charging its session telemetry again.
    if jq -se --arg profile "$profile" --arg session "$session_id" \
         'any(.[]; .profile == $profile and .worker_session_id == $session)' \
         "$sessions_file" >/dev/null 2>&1; then
      printf '%s' "$run_json" | jq -c \
        '{run_id, task_id, profile, worker_session_id}' >> "$joins_file"
      continue
    fi

    # session_id is restricted above to a non-SQL metacharacter alphabet. The
    # run/task/profile context is added with jq rather than interpolated here.
    # Per-model actual cost has a NOT NULL DEFAULT 0 in Hermes 0.19, so it is
    # only exposed when cost_status says it is actual. Otherwise null preserves
    # the distinction between "not supplied" and a measured zero-dollar call.
    state_error="$state_dir/query.err"
    if ! session_json="$(sqlite3 "$state_snap" 2>"$state_error" "
      SELECT json_object(
        'source', s.source,
        'model', s.model,
        'provider', s.billing_provider,
        'api_calls', s.api_call_count,
        'input_tokens', s.input_tokens,
        'output_tokens', s.output_tokens,
        'cache_read_tokens', s.cache_read_tokens,
        'cache_write_tokens', s.cache_write_tokens,
        'reasoning_tokens', s.reasoning_tokens,
        'estimated_cost_usd', s.estimated_cost_usd,
        'actual_cost_usd', CASE
          WHEN lower(COALESCE(s.cost_status,'')) LIKE 'actual%'
            THEN s.actual_cost_usd ELSE NULL END,
        'cost_status', s.cost_status,
        'cost_source', s.cost_source,
        'models', json(COALESCE((
          SELECT json_group_array(json(model_json)) FROM (
            SELECT json_object(
              'model', u.model,
              'provider', u.billing_provider,
              'billing_base_url', u.billing_base_url,
              'billing_mode', u.billing_mode,
              'task', u.task,
              'api_calls', u.api_call_count,
              'input_tokens', u.input_tokens,
              'output_tokens', u.output_tokens,
              'cache_read_tokens', u.cache_read_tokens,
              'cache_write_tokens', u.cache_write_tokens,
              'reasoning_tokens', u.reasoning_tokens,
              'estimated_cost_usd', u.estimated_cost_usd,
              'actual_cost_usd', CASE
                WHEN lower(COALESCE(u.cost_status,'')) LIKE 'actual%'
                  THEN u.actual_cost_usd ELSE NULL END,
              'cost_status', u.cost_status,
              'cost_source', u.cost_source,
              'first_seen', u.first_seen,
              'last_seen', u.last_seen
            ) AS model_json
              FROM session_model_usage u
             WHERE u.session_id = s.id
             ORDER BY u.model, u.billing_provider, u.billing_base_url,
                      u.billing_mode, u.task
          )
        ), json_array()))
      )
        FROM sessions s
       WHERE s.id = '$session_id'
       LIMIT 1;")"; then
      printf '%s\n' "profile state unreadable: $profile" > "$state_dir/unavailable"
      jq -cn --arg message "profile state unreadable: $profile" '$message' \
        >> "$limitations_file"
      printf '%s' "$run_json" | jq -c \
        '. + {reason:"profile-state-unavailable"}' >> "$unjudged_file"
      continue
    fi

    if [ -z "$session_json" ]; then
      printf '%s' "$run_json" | jq -c '. + {reason:"session-not-found"}' \
        >> "$unjudged_file"
      continue
    fi
    printf '%s' "$run_json" | jq -c \
      '{run_id, task_id, profile, worker_session_id}' >> "$joins_file"
    printf '%s' "$session_json" | jq -c --argjson run "$run_json" \
      '{profile:$run.profile, worker_session_id:$run.worker_session_id} + .' \
      >> "$sessions_file"
  done < "$runs_file"

  joined="$(jq -s 'length' "$joins_file")"
  unjudged="$(jq -s 'length' "$unjudged_file")"
  eligible=$((joined + unjudged))
  if [ "$eligible" -eq 0 ]; then rate=""
  else rate="$(awk -v joined="$joined" -v eligible="$eligible" \
                    'BEGIN { printf "%.2f", joined / eligible }')"; fi

  jq -n \
    --slurpfile sessions "$sessions_file" \
    --slurpfile joins "$joins_file" \
    --slurpfile unjudged "$unjudged_file" \
    --slurpfile limitations "$limitations_file" \
    --arg rate "$rate" '
      ($joins | length) as $joined
      | ($unjudged | length) as $unjudged_count
      | ($joined + $unjudged_count) as $eligible
      | ($sessions | map(
          . as $session
          | . + {runs: ($joins | map(
              select(.profile == $session.profile
                     and .worker_session_id == $session.worker_session_id)
              | {run_id, task_id}) | sort_by(.run_id))}
        )) as $unique_sessions
      | {
          coverage: {
            eligible: $eligible,
            joined: $joined,
            unjudged: $unjudged_count,
            rate: (if $eligible == 0 then null else $rate end)
          },
          totals: {
            api_calls: ([$unique_sessions[].api_calls] | add // 0),
            input_tokens: ([$unique_sessions[].input_tokens] | add // 0),
            output_tokens: ([$unique_sessions[].output_tokens] | add // 0),
            cache_read_tokens: ([$unique_sessions[].cache_read_tokens] | add // 0),
            cache_write_tokens: ([$unique_sessions[].cache_write_tokens] | add // 0),
            reasoning_tokens: ([$unique_sessions[].reasoning_tokens] | add // 0)
          },
          cost: {
            estimated_usd: ([$unique_sessions[].estimated_cost_usd | select(. != null)]
                            | if length == 0 then null else add end),
            estimated_sessions: ([$unique_sessions[].estimated_cost_usd | select(. != null)] | length),
            actual_usd: ([$unique_sessions[].actual_cost_usd | select(. != null)]
                         | if length == 0 then null else add end),
            actual_sessions: ([$unique_sessions[].actual_cost_usd | select(. != null)] | length)
          },
          limitations: ($limitations | unique),
          unjudged: ($unjudged | sort_by(.run_id)),
          shared_attribution: ([$unique_sessions[]
            | select(.runs | length > 1)
            | {profile, worker_session_id,
               run_ids: [.runs[].run_id], task_ids: [.runs[].task_id]}]),
          sessions: ($unique_sessions | sort_by(.profile, .worker_session_id))
        }'
}

# The overseer's usage, per invocation (epic MS3, S8c). The overseer is not a board worker, so
# there is no worker_session_id on a board run to join: its sessions are read straight from its
# own profile's Hermes `sessions` table, through a snapshot like every other WAL database here,
# windowed by the session's own started_at. An invocation is a session with no parent (a
# compression or delegation child belongs to the invocation that spawned it, and its tokens are
# its own row). A profile with no state.db, or one that cannot be read, is `available: false`
# with the reason, never a row of zeros: a quota nobody recorded is not a quota of zero.
overseer_usage_json() {
  local state="$HERMES_ROOT/profiles/forge-overseer/state.db" snap rows err="$SNAPDIR/overseer.err" reason
  unavailable() { jq -n --arg reason "$1" '{profile: "forge-overseer", available: false, reason: $reason,
                                            invocations: null, totals: null, cost: null, sessions: []}'; }
  [ -f "$state" ] || { unavailable "no state.db for forge-overseer: the profile was not created, or it never ran"; return 0; }
  snap="$("$HERE/board-snapshot.sh" "$state" "$SNAPDIR/overseer-state" 2>"$err")" && [ -n "$snap" ] \
    || { unavailable "the forge-overseer state.db could not be snapshotted ($(tail -n 1 "$err"))"; return 0; }
  rows="$(sqlite3 "$snap" "
    SELECT COALESCE(json_group_array(json(j)), json_array()) FROM (
      SELECT json_object(
        'id', s.id, 'source', s.source, 'parent_session_id', s.parent_session_id,
        'started_at', s.started_at, 'ended_at', s.ended_at,
        'model', s.model, 'provider', s.billing_provider,
        'api_calls', COALESCE(s.api_call_count, 0),
        'input_tokens', COALESCE(s.input_tokens, 0), 'output_tokens', COALESCE(s.output_tokens, 0),
        'cache_read_tokens', COALESCE(s.cache_read_tokens, 0), 'cache_write_tokens', COALESCE(s.cache_write_tokens, 0),
        'reasoning_tokens', COALESCE(s.reasoning_tokens, 0),
        'estimated_cost_usd', s.estimated_cost_usd,
        'actual_cost_usd', CASE WHEN lower(COALESCE(s.cost_status, '')) LIKE 'actual%' THEN s.actual_cost_usd ELSE NULL END,
        'cost_status', s.cost_status) AS j
        FROM sessions s
       WHERE s.started_at >= $SINCE_E AND s.started_at < $UNTIL_E
       ORDER BY s.started_at, s.id);" 2>"$err")" \
    || { unavailable "the forge-overseer sessions table could not be read ($(tail -n 1 "$err"))"; return 0; }
  printf '%s' "$rows" | jq -e 'type == "array"' >/dev/null 2>&1 \
    || { unavailable "the forge-overseer sessions query returned no JSON"; return 0; }
  jq -n --argjson sessions "$rows" '
    {profile: "forge-overseer", available: true, reason: null,
     invocations: ([$sessions[] | select(.parent_session_id == null)] | length),
     totals: {api_calls: ([$sessions[].api_calls] | add // 0),
              input_tokens: ([$sessions[].input_tokens] | add // 0),
              output_tokens: ([$sessions[].output_tokens] | add // 0),
              cache_read_tokens: ([$sessions[].cache_read_tokens] | add // 0),
              cache_write_tokens: ([$sessions[].cache_write_tokens] | add // 0),
              reasoning_tokens: ([$sessions[].reasoning_tokens] | add // 0)},
     cost: {estimated_usd: ([$sessions[].estimated_cost_usd | select(. != null)] | if length == 0 then null else add end),
            actual_usd: ([$sessions[].actual_cost_usd | select(. != null)] | if length == 0 then null else add end)},
     sessions: $sessions,
     method: "the forge-overseer profile'"'"'s own Hermes sessions table (started_at in the period); an invocation is a session with no parent"}'
}

# The query is assembled into a file rather than a variable: macOS ships bash
# 3.2, whose parser mishandles a here-document nested inside `$(...)` and dies
# with "unexpected EOF" on a script that is in fact balanced.
printf '.param set :since %s\n.param set :until %s\n' "$SINCE_E" "$UNTIL_E" > "$SQLF"
cat >> "$SQLF" <<'SQL_BODY'
WITH
-- [MEASURED] Chunk cards are identified by CARD SHAPE, never by "carries a
-- chunk envelope". Identifying them by envelope would be circular: a card with
-- malformed metadata would drop out of the denominator, and the conformance
-- count below would silently miss exactly the nonconformance this script
-- exists to detect. So: a completed card that parents a reviewer card, or
-- (fallback, for cards never reviewed) one with a forge-codex-lane run.
--
-- BOTH REVIEWER NAMES COUNT. The profile was renamed forge-prejudge ->
-- forge-verifier in epic FL4, and the recorded boards this script reads are
-- full of the old name: matching only the new one would silently empty the
-- denominator for every run before the rename, which reads as "no chunks" and
-- not as an error. Under ADR-0019 D19.1 a chunk is reviewed on ITS OWN card and
-- parents no reviewer card at all, so the first arm is history's arm; the
-- fallback is what identifies a post-FL3 lane chunk.
--
-- TWO MORE ARMS, both epic P4/GW6. A `review_requested` run exists only where an
-- implementer handed a card to same-card review (FL3), so a done card carrying
-- one IS a chunk — including a human-tier chunk handed off from an interactive
-- session, which has no lane run and parents no reviewer card, and was invisible
-- to both arms above. And a done card that carries either name a human-tier
-- chunk is given — `forge-operator-handoff`, which board-bootstrap.sh assigns to
-- interactive chunks, or `claude-interactive`, the roadmap's lane name for them
-- — on its assignee OR on any run is a human-tier chunk. Both places, because
-- measured on redglass-run-1 (2026-09-26): CHUNK-4 and CHUNK-13 kept the name
-- only on a `forge-operator-handoff` run (completion cleared the assignee), and
-- CHUNK-15..19 only on a `claude-interactive` assignee. Without this arm the
-- board read 12 chunks, 0 of them human, where the epic counts 20 and 8.
-- The arm also requires the bootstrap's title shape, `CHUNK-<id>: …` (the
-- heading of the chunk file): the tier-2 judge cards of that era ran under
-- `claude-interactive` too, and without it the same board read 28 chunks.
cc(id) AS (
  SELECT DISTINCT t.id FROM tasks t
    JOIN task_links l ON l.parent_id = t.id
    JOIN task_runs  r ON r.task_id   = l.child_id
                     AND r.profile IN ('forge-prejudge','forge-verifier')
   WHERE t.status = 'done'
  UNION
  SELECT DISTINCT t.id FROM tasks t
    JOIN task_runs r ON r.task_id = t.id
   WHERE t.status = 'done' AND r.profile = 'forge-codex-lane'
  UNION
  SELECT DISTINCT t.id FROM tasks t
    JOIN task_runs r ON r.task_id = t.id
   WHERE t.status = 'done' AND r.outcome = 'review_requested'
  UNION
  SELECT DISTINCT t.id FROM tasks t
    LEFT JOIN task_runs r ON r.task_id = t.id
   WHERE t.status = 'done'
     AND (t.assignee IN ('forge-operator-handoff','claude-interactive')
          OR r.profile IN ('forge-operator-handoff','claude-interactive'))
     AND t.title GLOB 'CHUNK-[A-Za-z0-9]*'
     AND instr(t.title, ': ') > 7
     AND substr(t.title, 7, instr(t.title, ': ') - 7) NOT GLOB '*[^A-Za-z0-9._-]*'
),
-- THE IMPLEMENTER'S HANDOFF RUNS — the ones that carry `forge.chunk.v1` (epic
-- P4). Before FL3 the lane COMPLETED its card, so the envelope rode a
-- `completed` run; since FL3 it rides the `review_requested` run the lane's
-- `request-review` closes, and every reader filtering on `completed` alone saw
-- zero chunk envelopes on a post-FL3 board. Both outcomes count.
--
-- The reviewer's runs are excluded by profile, because since D19.1 they sit on
-- the SAME card: the verifier's completion carries `forge.judge.v1`, and
-- counting it here would report every verified chunk as a malformed chunk
-- envelope in the `neither` bucket.
hr AS (
  SELECT r.* FROM task_runs r JOIN cc ON cc.id = r.task_id
   WHERE r.outcome IN ('completed','review_requested')
     AND COALESCE(r.profile,'') NOT IN ('forge-prejudge','forge-verifier')
     AND r.started_at >= :since AND r.started_at < :until
),
-- [MEASURED] Tier comes from the PROFILE of the run carrying the verdict, not
-- from the card title. forge-prejudge and its post-FL4 name forge-verifier are
-- the unattended tier; every other profile, including the unassigned cards an
-- operator drives by hand, is tier 2. Only canonical forge.judge.v1 counts —
-- that is the point of F3.
v AS (
  SELECT r.task_id,
         CASE WHEN r.profile IN ('forge-prejudge','forge-verifier')
              THEN 1 ELSE 2 END AS tier,
         json_extract(r.metadata,'$.verdict') AS verdict,
         json_extract(r.metadata,'$.judge_model') AS judge_model,
         json_extract(r.metadata,'$.judge_engine') AS judge_engine,
         (json_extract(r.metadata,'$.scores.spec_fidelity')
        + json_extract(r.metadata,'$.scores.scenario_integrity')
        + json_extract(r.metadata,'$.scores.architectural_conformance')) / 3.0 AS d13
    FROM task_runs r
   WHERE json_extract(r.metadata,'$.schema') = 'forge.judge.v1'
     AND r.started_at >= :since AND r.started_at < :until
),
-- A verdict lives on the review card; the bounce belongs to the chunk it
-- reviewed. That is usually the review card's parent, but at least one tier-2
-- card on forge-ladder hangs off the tier-1 card instead, so look two hops up.
-- Since ADR-0019 D19.1 the verdict is on the chunk card ITSELF, which is the
-- first thing tried: a verifier run on a chunk card has no parent to walk to.
va AS (
  SELECT v.*, COALESCE(
      (SELECT v.task_id WHERE v.task_id IN (SELECT id FROM cc)),
      (SELECT l.parent_id FROM task_links l
        WHERE l.child_id = v.task_id AND l.parent_id IN (SELECT id FROM cc)),
      (SELECT l2.parent_id FROM task_links l1
         JOIN task_links l2 ON l2.child_id = l1.parent_id
        WHERE l1.child_id = v.task_id AND l2.parent_id IN (SELECT id FROM cc))
    ) AS chunk_card
    FROM v
),
-- Rates and means are emitted as fixed 2-decimal STRINGS. docs/retro-metrics.md
-- requires "0.00 (0/1)", and a JSON number cannot carry a trailing zero, so a
-- bare 0.0 would reach the log as "0" — the one presentation the honesty rules
-- name. The counts beside them stay numeric, so the rate is recomputable.
-- printf('%.2f', NULL) returns '0.00', which would invent a value out of no
-- data; every use is guarded to keep an absent number absent.
tiers AS (
  SELECT tier,
         COUNT(*) AS verdicts,
         SUM(verdict = 'bounce') AS bounce_verdicts,
         CASE WHEN AVG(d13) IS NULL THEN NULL ELSE printf('%.2f', AVG(d13)) END AS mean_d13,
         COUNT(DISTINCT chunk_card) AS chunks_judged,
         COUNT(DISTINCT CASE WHEN verdict = 'bounce' THEN chunk_card END) AS chunks_bounced
    FROM va GROUP BY tier
),
-- Gate blocks are counted SEPARATELY from bounces, which is ADR-0009 D9.4.
-- Tier 1 has two stages and they leave two different envelopes. The gate emits
-- `forge.gate.v1` — a `result` and the ids of the checks that blocked, and no
-- scores, because a program forms no opinion to score. Its model stage still
-- emits `forge.judge.v1` and is still counted as tier 1 above.
--
-- A gate block costs zero model tokens and lands before any scorer is spawned;
-- a bounce costs a full review. Averaging them into one rate would hide the gap
-- between a filter and a judge — the same defect, from the other side, as the
-- single blended rate this file already refuses (F3). It would also make the
-- experiment ADR-0009 D9.5 sets up unreadable: if a gate block and a model
-- bounce are one number, no later period can show which stage did the filtering.
-- A CLEAR gate result is reachable two ways: its own standalone `forge.gate.v1`
-- row (the only shape that existed before 2026-09-04, and the only one a BLOCK
-- ever produces — a block stops before any scorer runs, so there is nothing
-- else to nest it in), or nested under `gate_result` on the `forge.judge.v1`
-- row a scored review produces (scripts/prejudge-review.sh Stage 4c, added
-- 2026-09-04). Before that date a clear gate's result was never stored at all
-- — folded into card-body prose only — so this CTE, and the fixture it is
-- tested against (scripts/fixtures/metrics-board.sql, one block row and one
-- standalone clear row), undercounted every period with zero blocks: measured
-- on jobapp-second-instance, 4 real prejudge runs and "gate n/a — 0 gate runs".
-- The second arm is additive and reads the same two facts from the nested
-- object. It is deliberately NOT named `.gate` — a genuine `forge.gate.v1` row
-- already has a `gate` field of its own, the constant string
-- "forge-prejudge-gate", and `json_extract(...,'$.gate')` on THAT row returns
-- the bare string, not an object; feeding it to `json_each(...,'$.blocks')`
-- below throws "malformed JSON" instead of matching zero rows. `gate_result`
-- cannot collide with it, so a genuine block row can never be pulled into the
-- second arm no matter what future fields forge.gate.v1 grows.
g AS (
  SELECT json_extract(r.metadata,'$.result') AS result, r.metadata AS md
    FROM task_runs r
   WHERE json_extract(r.metadata,'$.schema') = 'forge.gate.v1'
     AND r.started_at >= :since AND r.started_at < :until
   UNION ALL
  SELECT json_extract(r.metadata,'$.gate_result.result') AS result,
         json_extract(r.metadata,'$.gate_result') AS md
    FROM task_runs r
   WHERE json_extract(r.metadata,'$.gate_result') IS NOT NULL
     AND r.started_at >= :since AND r.started_at < :until
),
-- Which check did the blocking. A gate whose blocks are all one check is a gate
-- with one useful check in it, and that is worth seeing before anyone concludes
-- the other six are earning their place.
gk AS (SELECT je.value AS id FROM g, json_each(g.md, '$.blocks') je),
-- [MEASURED] Read both envelope shapes, report the divergence, normalize
-- neither: detecting it is the deliverable (audit F1/F2). "neither" is a real,
-- reachable bucket, not a defensive else-branch.
env AS (
  SELECT CASE
           WHEN json_extract(r.metadata,'$.schema') = 'forge.chunk.v1'      THEN 'flat'
           WHEN json_extract(r.metadata,'$."forge.chunk.v1"') IS NOT NULL   THEN 'nested'
           ELSE 'neither' END AS shape
    FROM hr r
),
-- WHICH MODEL WROTE THE DIFF (F22). Every other model column in this report —
-- `driver_usage` below, its `sessions[].model`, its per-model rows — comes from
-- Hermes `sessions`/`session_model_usage`, and that is the metered DRIVER: the
-- cheap agent that reads the lane protocol and shells out. It is never Codex,
-- so until `forge.chunk.v1` carried `codex_model` this report had no source at
-- all for the model that actually authored the code, and said so by omission.
--
-- 2026-09-08 is why the column exists. The Codex desktop app rewrote
-- `~/.codex/config.toml` under a running lane, `config/codex-pin-live` FAILED
-- against it, lane run 52 authored a chunk under the unpinned model, and run 55
-- approved that diff with nothing anywhere naming what wrote it.
--
-- `source` IS THE LOAD-BEARING FIELD AND IT IS COUNTED SEPARATELY, for the same
-- reason gate blocks are not folded into bounces above. `rollout` is evidence —
-- Codex's own session log said so. `requested` is intent — the rollout could
-- not be read, so all that is known is what was ASKED for, which is precisely
-- the thing the incident proved can differ from what ran. Summing the two into
-- one "model recorded" number would report a degraded run as a proven one,
-- which is F22 wearing the fix's clothes.
--
-- The fourth bucket is a model with NO source marker. It is reachable, not a
-- defensive else-branch: `codex_model_source` is optional in
-- rubrics/chunk-handoff.schema.json, so every producer that predates it — and
-- any card an operator completes by hand — is valid and unverified. NULL here
-- means the key is absent, empty or not a string; `json_type` separates that
-- from a real value without trusting `json_extract` to return NULL for both.
im AS (
  SELECT
    CASE WHEN json_type(r.metadata,'$.codex_model') = 'text'
              AND trim(json_extract(r.metadata,'$.codex_model')) <> ''
         THEN json_extract(r.metadata,'$.codex_model') END AS model,
    CASE WHEN json_type(r.metadata,'$.codex_reasoning_effort') = 'text'
              AND trim(json_extract(r.metadata,'$.codex_reasoning_effort')) <> ''
         THEN json_extract(r.metadata,'$.codex_reasoning_effort') END AS effort,
    CASE WHEN json_type(r.metadata,'$.codex_model_source') = 'text'
              AND trim(json_extract(r.metadata,'$.codex_model_source')) <> ''
         THEN json_extract(r.metadata,'$.codex_model_source') END AS source,
    CASE WHEN json_type(r.metadata,'$.codex_model_requested') = 'text'
              AND trim(json_extract(r.metadata,'$.codex_model_requested')) <> ''
         THEN json_extract(r.metadata,'$.codex_model_requested') END AS requested
    FROM hr r
),
-- forge.block.v1 does not exist and never has: kanban_block takes no metadata
-- parameter, so nothing can carry it (audit F26). The class is whatever leading
-- `token:` the free-text reason happens to start with. Anything that is not a
-- bare lowercase slug — a sentence, a timestamp like "8:07" — is honestly
-- (unclassified) rather than quietly coerced into a bucket.
--
-- The whole reason is carried alongside the class, because `documented` is a
-- claim about the REASON and not about its first token: the class extraction
-- below only requires a slug before the first colon, so `env:no-space` classes
-- as `env` while the contract's pattern — and validate-metadata.py --reason,
-- which enforces it on the producer side — reject the string outright. Testing
-- a synthesised `class + ": reason"` would agree with the SQL by construction
-- and disagree with the validator in exactly that case. The reasons are used
-- for the test and then dropped: they are free text on a durable board and
-- have no business in a metrics document.
rc AS (
  SELECT CASE WHEN p > 1 AND substr(reason,1,p-1) NOT GLOB '*[^a-z0-9-]*'
              THEN substr(reason,1,p-1) ELSE '(unclassified)' END AS class,
         reason
    FROM (SELECT reason, instr(reason,':') AS p FROM
           (SELECT json_extract(payload,'$.reason') AS reason FROM task_events
             WHERE kind = 'blocked' AND created_at >= :since AND created_at < :until)
          WHERE reason IS NOT NULL)
),
-- Best effort, and the method is reported with the number because the board
-- cannot do better (audit F31): an author that never ran as a profile here is
-- taken to be a human, and `unblocked` events record no actor at all (payload
-- is NULL on every one), so they are counted as manual by construction.
--
-- One author test is not enough since FL4. The merge-watcher runs from cron as
-- the host's default profile, which never runs a card, and writes one
-- `FORGE-WATCHER-NOTIFIED` comment per finding; by author alone every one of
-- them is an operator action. The marker is excluded by body, because it is the
-- only thing on that comment a script wrote on purpose.
ops AS (
  SELECT (SELECT COUNT(*) FROM task_comments
           WHERE author NOT IN (SELECT DISTINCT profile FROM task_runs WHERE profile IS NOT NULL)
             AND author <> 'forge-overseer'
             AND body NOT LIKE 'FORGE-WATCHER-NOTIFIED%'
             AND created_at >= :since AND created_at < :until) AS comments,
         (SELECT COUNT(*) FROM task_events WHERE kind = 'unblocked'
             AND created_at >= :since AND created_at < :until) AS unblocks
),
-- Candidate chunk runs for the second-substrate join. Keep this private list in
-- the base JSON until shell code snapshots the exact profile state databases.
-- Only finished handoff runs (hr: completed, or review_requested since FL3) with
-- a profile are eligible: operator rows have no driver, and unfinished workers
-- have no telemetry to judge.
du AS (
  SELECT r.id AS run_id, r.task_id, r.profile,
         CASE WHEN json_type(r.metadata,'$.worker_session_id') = 'text'
                    AND trim(json_extract(r.metadata,'$.worker_session_id')) <> ''
              THEN json_extract(r.metadata,'$.worker_session_id') ELSE NULL END
           AS worker_session_id
    FROM hr r
   WHERE r.profile IS NOT NULL
),
-- ===========================================================================
-- GW6 — THE NORTH STAR. The numbers the hands-free epic is judged on
-- (docs/archive/epic-hands-free-history.md § North-star metrics), each a count with its
-- denominator so it can be recomputed rather than trusted. They lead the
-- report because they are what a run is FOR; everything below them explains
-- them.
--
-- WHO MERGED is read from `tasks.result`, which exactly two producers write on
-- a merged chunk: the verifier in merge mode (`merged by forge-verifier: …`,
-- scripts/prejudge-review.sh route_merge) and the merge-watcher completing a
-- card whose PR the OPERATOR merged on GitHub (`merged: <pr> as <sha>
-- (completed by merge-watcher…)`). A done chunk with neither is `unrecorded` —
-- every chunk of the child-card era, and anything completed by hand — and is
-- counted in no rate, because nothing on the board says who merged it. One
-- known misreading, merge mode only (off until the flip): a verifier merge
-- whose completion failed is finished by the watcher and reads as the
-- operator's. It errs toward the operator, which is the safe side of the flip
-- criterion.
-- ===========================================================================
ns_chunks AS (
  SELECT t.id FROM tasks t JOIN cc ON cc.id = t.id
   WHERE t.created_at >= :since AND t.created_at < :until
),
mc AS (
  SELECT t.id,
         CASE WHEN t.result LIKE 'merged by forge-verifier:%' THEN 'verifier'
              WHEN t.result LIKE 'merged: %'
               AND t.result LIKE '%(completed by merge-watcher%' THEN 'operator'
         END AS merger,
         -- PR OPEN is the card's FIRST review_requested event: the lane hands
         -- off right after `gh pr create`, and a bounce re-enters the same PR.
         -- MERGED is its completion: the watcher's sweep (at most one interval
         -- late) or the verifier's own merge. A proxy read off the board, not
         -- GitHub's timestamps, and labelled as one in `method`.
         (SELECT MIN(e.created_at) FROM task_events e
           WHERE e.task_id = t.id AND e.kind = 'review_requested') AS pr_open,
         (SELECT MAX(e.created_at) FROM task_events e
           WHERE e.task_id = t.id AND e.kind = 'completed') AS merged_at
    FROM tasks t JOIN cc ON cc.id = t.id
   WHERE t.completed_at >= :since AND t.completed_at < :until
),
lat AS (
  SELECT merged_at - pr_open AS s FROM mc
   WHERE merger IS NOT NULL AND pr_open IS NOT NULL AND merged_at >= pr_open
),
-- SQLite has no MEDIAN: the middle one (odd) or the middle two (even), averaged.
-- On an empty set the OFFSET is 0 and AVG over nothing is NULL, which stays NULL.
lat_med AS (
  SELECT AVG(s) AS m FROM (SELECT s FROM lat ORDER BY s
          LIMIT 2 - (SELECT COUNT(*) FROM lat) % 2
         OFFSET ((SELECT COUNT(*) FROM lat) - 1) / 2)
),
-- ===========================================================================
-- Milestone cost against the architect's estimate (epic MS4, S8). Each GATE
-- card carries `**Estimate:** <n> chunks` (PL2) and is a child of exactly its
-- milestone's chunk cards, so the actual is a count of the gate's parents on
-- the board, in the estimate's own unit: chunks. An archived parent was dropped
-- from the plan and is not a cost. The estimate is parsed in the jq step below,
-- not here, so that an absent or malformed one is named rather than read as 0.
-- Board state, not a period: --since/--until do not narrow it.
-- ===========================================================================
gt AS (
  SELECT t.id, t.title, t.status, t.body,
         (SELECT COUNT(*) FROM task_links l JOIN tasks p ON p.id = l.parent_id
           WHERE l.child_id = t.id AND p.status <> 'archived') AS chunks,
         (SELECT COUNT(*) FROM task_links l JOIN tasks p ON p.id = l.parent_id
           WHERE l.child_id = t.id AND p.status = 'done') AS done,
         (SELECT COUNT(*) FROM task_links l JOIN tasks p ON p.id = l.parent_id
           WHERE l.child_id = t.id AND p.status = 'archived') AS archived
    FROM tasks t WHERE t.title LIKE 'GATE-%'
),
-- ===========================================================================
-- Gate completions (epic P14, S8c; owner decision 2026-11-06). The `complete`
-- that releases a milestone is neither a board touch nor a merge, so the north
-- star's "operator actions per merged chunk" never carried it. It is counted
-- HERE, as its own row, and that figure is unchanged by it: a gate done by the
-- checkpoint (`--result "checkpoint pass: ..."`, scripts/checkpoint.sh --apply)
-- is a machine's act, and a gate completed any other way (`accepted: <why>`, or
-- by hand) is the operator's. Neither is added to touches, merges or the total.
-- ===========================================================================
gcm AS (
  SELECT t.id, COALESCE(t.result, '') AS result FROM tasks t
   WHERE t.title LIKE 'GATE-%' AND t.status = 'done'
     AND t.completed_at >= :since AND t.completed_at < :until
),
ns AS (
  SELECT (SELECT COUNT(*) FROM ns_chunks) AS chunks,
         (SELECT COUNT(*) FROM mc WHERE merger IS NOT NULL) AS merged,
         (SELECT COUNT(*) FROM mc WHERE merger = 'verifier') AS by_verifier,
         (SELECT COUNT(*) FROM mc WHERE merger = 'operator') AS by_operator,
         (SELECT COUNT(*) FROM mc WHERE merger IS NULL) AS unrecorded,
         (SELECT comments + unblocks FROM ops) AS touches,
         (SELECT COUNT(*) FROM tasks
           WHERE created_at >= :since AND created_at < :until) AS cards,
         -- Human-implemented: a chunk no lane ever ran on.
         (SELECT COUNT(*) FROM ns_chunks c
           WHERE NOT EXISTS (SELECT 1 FROM task_runs r
                              WHERE r.task_id = c.id AND r.profile = 'forge-codex-lane')) AS human,
         (SELECT COUNT(*) FROM lat) AS lat_n,
         (SELECT m FROM lat_med) AS lat_median,
         (SELECT MAX(s) FROM lat) AS lat_max
)
SELECT json_object(
  'board', NULL, 'since', NULL, 'until', NULL,
  'north_star', (SELECT json_object(
     'chunks', chunks,
     'merged', json_object('total', merged, 'by_verifier', by_verifier,
                           'by_operator', by_operator, 'unrecorded', unrecorded),
     'merged_without_operator', json_object('count', by_verifier, 'of', merged,
        'rate', CASE WHEN merged = 0 THEN NULL
                     ELSE printf('%.2f', 1.0 * by_verifier / merged) END),
     'operator_actions', json_object('total', touches + by_operator,
        'touches', touches, 'merges', by_operator,
        'per_merged_chunk', CASE WHEN merged = 0 THEN NULL
                                 ELSE printf('%.2f', 1.0 * (touches + by_operator) / merged) END,
        'method', 'operator touches (below) plus one per merge the operator made; '
               || 'judge sessions and GitHub-only actions are not on the board and are not counted'),
     'pr_open_to_merge_hours', json_object('n', lat_n,
        'median', CASE WHEN lat_median IS NULL THEN NULL
                       ELSE printf('%.2f', lat_median / 3600.0) END,
        'max', CASE WHEN lat_max IS NULL THEN NULL
                    ELSE printf('%.2f', lat_max / 3600.0) END,
        'method', 'first review_requested event to the completed event, on merged chunk cards — '
               || 'a board proxy: the merge-watcher completes an operator merge on its next sweep'),
     'cards_per_chunk', json_object('cards', cards, 'chunks', chunks,
        'rate', CASE WHEN chunks = 0 THEN NULL
                     ELSE printf('%.2f', 1.0 * cards / chunks) END),
     'human_implemented', json_object('count', human, 'of', chunks),
     'not_yet_measurable', json_array(
        'defects the milestone probe catches before the operator does — no probe exists until MS2'))
     FROM ns),
  'gate_completions', (SELECT json_object(
     'total', COUNT(*),
     'by_checkpoint', COALESCE(SUM(result LIKE 'checkpoint pass:%'), 0),
     'by_operator', COALESCE(SUM(NOT (result LIKE 'checkpoint pass:%')), 0),
     'method', 'GATE cards with status done and a completed_at in the period; "checkpoint" means the result begins '
            || '"checkpoint pass:" (scripts/checkpoint.sh --apply), every other completion is counted as the operator''s. '
            || 'A separate row: it is in neither the operator touches nor the merges above (P14)') FROM gcm),
  '_gates', (SELECT COALESCE(json_group_array(json_object(
               'card', id, 'title', title, 'status', status, 'body', body,
               'chunks', chunks, 'done', done, 'archived', archived)), json_array())
             FROM (SELECT * FROM gt ORDER BY title)),
  'chunk_cards', (SELECT COUNT(*) FROM cc),
  'applied_bounces', (SELECT json_object(
     'events', COUNT(*), 'chunks', COUNT(DISTINCT e.task_id),
     'method', 'changes_requested events on CHUNK cards in the period; includes open cards and all causes, without inferred tier')
     FROM task_events e JOIN tasks t ON t.id = e.task_id
     WHERE e.kind = 'changes_requested' AND e.created_at >= :since AND e.created_at < :until
       AND t.title GLOB 'CHUNK-[A-Za-z0-9]*' AND instr(t.title, ': ') > 7
       AND substr(t.title, 7, instr(t.title, ': ') - 7) NOT GLOB '*[^A-Za-z0-9._-]*'),
  'verdicts', json_object(
     'total', (SELECT COUNT(*) FROM va),
     'unattributed', (SELECT COUNT(*) FROM va WHERE chunk_card IS NULL),
     'by_verdict', (SELECT json_group_object(COALESCE(verdict,'(null)'), n) FROM
                     (SELECT verdict, COUNT(*) n FROM va GROUP BY verdict ORDER BY verdict)),
     'by_engine', COALESCE((SELECT json_group_object(engine, n) FROM
                     (SELECT COALESCE(NULLIF(judge_engine,''),'unknown') AS engine, COUNT(*) n
                        FROM va WHERE judge_engine IS NOT NULL AND judge_engine <> ''
                       GROUP BY engine ORDER BY engine)), json_object())),
  'tiers', (SELECT json_group_array(json_object(
              'tier', tier, 'verdicts', verdicts, 'bounce_verdicts', bounce_verdicts,
              'mean_d13', mean_d13, 'chunks_judged', chunks_judged,
              'chunks_bounced', chunks_bounced,
              'bounce_rate', CASE WHEN chunks_judged = 0 THEN NULL
                             ELSE printf('%.2f', 1.0 * chunks_bounced / chunks_judged) END))
            FROM (SELECT * FROM tiers ORDER BY tier)),
  'mean_d13_all', (SELECT CASE WHEN AVG(d13) IS NULL THEN NULL
                          ELSE printf('%.2f', AVG(d13)) END FROM va),
  'gate', (SELECT json_object(
             'runs',    (SELECT COUNT(*) FROM g),
             'blocked', (SELECT COUNT(*) FROM g WHERE result = 'block'),
             'clear',   (SELECT COUNT(*) FROM g WHERE result = 'clear'),
             'block_rate', (SELECT CASE WHEN COUNT(*) = 0 THEN NULL
                            ELSE printf('%.2f', 1.0 * SUM(result = 'block') / COUNT(*)) END FROM g),
             'by_check', (SELECT COALESCE(json_group_object(id, n), json_object())
                          FROM (SELECT id, COUNT(*) n FROM gk GROUP BY id ORDER BY n DESC, id)))),
  'reason_class', (SELECT json_group_array(json_object('class', class, 'count', n,
                                                       'reasons', json(rs)))
                   FROM (SELECT class, COUNT(*) n, json_group_array(reason) rs
                           FROM rc GROUP BY class ORDER BY n DESC, class)),
  -- Counted, not asserted. F26 claims this envelope has never been emitted;
  -- the claim now has a number attached to it on every run.
  'forge_block_v1', (SELECT COUNT(*) FROM task_runs
                      WHERE json_extract(metadata,'$.schema') = 'forge.block.v1'
                        AND started_at >= :since AND started_at < :until),
  'envelope', (SELECT json_object('flat', SUM(shape='flat'), 'nested', SUM(shape='nested'),
                 'neither', SUM(shape='neither'), 'total', COUNT(*)) FROM env),
  -- The four buckets PARTITION `runs`: unrecorded + from_rollout +
  -- requested_only + unverified = runs, always. That is what makes the number
  -- checkable rather than decorative — a bucket quietly dropped shows up as an
  -- arithmetic contradiction instead of as a smaller total nobody notices.
  'implementer_model', (SELECT json_object(
     'runs',           (SELECT COUNT(*) FROM im),
     'unrecorded',     (SELECT COUNT(*) FROM im WHERE model IS NULL),
     'from_rollout',   (SELECT COUNT(*) FROM im WHERE model IS NOT NULL
                          AND source = 'rollout'),
     'requested_only', (SELECT COUNT(*) FROM im WHERE model IS NOT NULL
                          AND source = 'requested'),
     'unverified',     (SELECT COUNT(*) FROM im WHERE model IS NOT NULL
                          AND (source IS NULL OR source NOT IN ('rollout','requested'))),
     'by_model', (SELECT json_group_array(json_object(
                    'model', model, 'reasoning_effort', effort,
                    'source', source, 'requested', requested, 'runs', n))
                  FROM (SELECT model, effort, source, requested, COUNT(*) n
                          FROM im WHERE model IS NOT NULL
                         GROUP BY model, effort, source, requested
                         ORDER BY n DESC, model, effort, source)))),
  '_driver_runs', (SELECT COALESCE(json_group_array(json_object(
                    'run_id', run_id, 'task_id', task_id, 'profile', profile,
                    'worker_session_id', worker_session_id)), json_array())
                   FROM (SELECT * FROM du ORDER BY run_id)),
  'operator', (SELECT json_object('comments', comments, 'unblocks', unblocks,
                 'touches', comments + unblocks,
                 'method', 'comments by an author that never ran as a profile on this board, '
                        || 'except the merge-watcher''s FORGE-WATCHER-NOTIFIED markers, '
                        || 'plus every unblocked event (the event records no actor)') FROM ops)
);
SQL_BODY

# The exit code, not the emptiness of the output. sqlite3 prints `Error: ...`
# on STDOUT, so the old `[ -n "$JSON" ]` guard was satisfied by the error text
# itself: on the F47 failure this script printed a blank line and exited 0. A
# broken read reported as success is worse than the read being broken.
JSON="$(sqlite3 "$SNAP" < "$SQLF")"; rc=$?
[ "$rc" = 0 ] || { printf 'querying %s failed (sqlite3 exit %s): %s\n' "$BOARD" "$rc" "$JSON" >&2; exit 2; }
[ -n "$JSON" ] || { echo "query produced no output for $DB" >&2; exit 2; }
printf '%s' "$JSON" | jq -e . >/dev/null 2>&1 \
  || { printf 'querying %s produced non-JSON: %s\n' "$BOARD" "$JSON" >&2; exit 2; }
JSON="$(printf '%s' "$JSON" | jq \
  --arg b "$BOARD" --arg s "${SINCE:-}" --arg u "${UNTIL:-}" \
  --arg reason_pattern "$BLOCKED_REASON_PATTERN" '
    .board=$b
    | .since=(if $s=="" then null else $s end)
    | .until=(if $u=="" then null else $u end)
    | .reason_class |= map({
        class, count,
        documented: ([.reasons[] | test($reason_pattern)] | all)
      })')"
DRIVER_JSON="$(driver_usage_json "$JSON")" || {
  echo "driver usage assembly failed for board $BOARD" >&2
  exit 2
}
# Milestone cost against the architect's estimate (MS4). The estimate is read from
# the gate card's `**Estimate:** <n> chunks` line with the pattern roadmap-check
# enforces; a card with no such line, or one that is not '<n> chunks', is named
# `absent` or `malformed` and compares nothing. It is never read as zero, which
# would make every milestone look over.
JSON="$(printf '%s' "$JSON" | jq '
  def field($name): ((.body // "") | split("\n")
      | map(select(test("^[-* \\t]*\\*\\*" + $name + ":\\*\\*"))) | .[0]
      | if . == null then null
        else sub("^[-* \\t]*\\*\\*" + $name + ":\\*\\*[ \\t]*"; "") | sub("[ \\t\\r]+$"; "") end);
  .milestones = [._gates[] | . as $g
    | (field("Estimate")) as $raw
    | (if $raw == null then null else ([$raw | capture("^(?<n>[0-9]+) chunks?$") | .n | tonumber] | .[0]) end) as $est
    | { gate: ($g.title | capture("^(?<id>GATE-[A-Za-z0-9][A-Za-z0-9._-]*)") | .id? // $g.title),
        card: $g.card, status: $g.status, unit: "chunks",
        actual: $g.chunks, done: $g.done, archived: $g.archived,
        estimate: $est,
        estimate_status: (if $raw == null then "absent" elif $est == null then "malformed" else "ok" end),
        estimate_raw: $raw,
        over: (if $est == null then null else $g.chunks > $est end) }]
  | del(._gates)')"
OVERSEER_JSON="$(overseer_usage_json)" || {
  echo "overseer usage assembly failed for board $BOARD" >&2
  exit 2
}
JSON="$(printf '%s' "$JSON" | jq --argjson driver "$DRIVER_JSON" --argjson overseer "$OVERSEER_JSON" '
  . as $base
  | del(._driver_runs, .operator)
  + {driver_usage: $driver, operator: $base.operator, overseer_usage: $overseer}')"

render() { printf '%s' "$1" | jq -r "$2"; }

case "$FORMAT" in
json) printf '%s\n' "$JSON";;

markdown-row)
  # Generated, never hand-written: the honesty rules in docs/retro-metrics.md
  # require denominators rather than percentages, and n/a with a reason rather
  # than a backfill. Both are properties of this formatter, not of a good mood.
  render "$JSON" '
    def tierof(n): ([.tiers[] | select(.tier == n)] | first);
    def br(n): (tierof(n)
                | if . == null then "t\(n) n/a — 0 verdicts in period"
                  elif .bounce_rate == null then "t\(n) n/a — no verdict reached a chunk card"
                  else "t\(n) \(.bounce_rate) (\(.chunks_bounced)/\(.chunks_judged))" end);
    def period: (if .since == null and .until == null then "board lifetime"
                 else "\(.since // "board start")..\(.until // "now")" end);
    # The gate number is FIRST and separately labelled. It is not a bounce rate
    # and must never be averaged into one: it is free, it lands before a
    # reviewer exists, and a period where it rises while t2 falls is the whole
    # point of the change that produced it (ADR-0009).
    def gate: (if .gate.runs == 0 then "gate n/a — 0 gate runs in period"
               else "gate \(.gate.block_rate) (\(.gate.blocked)/\(.gate.runs))" end);
    def driver:
      if .driver_usage.coverage.eligible == 0 then "driver n/a — 0 eligible runs"
      else "driver \(.driver_usage.coverage.rate) (\(.driver_usage.coverage.joined)/\(.driver_usage.coverage.eligible))"
        + " · estimated "
        + (if .driver_usage.cost.estimated_usd == null then "n/a"
           else "$\(.driver_usage.cost.estimated_usd)" end)
        + " · actual "
        + (if .driver_usage.cost.actual_usd == null then "n/a"
           else "$\(.driver_usage.cost.actual_usd)" end)
      end;
    "| " + ([ (now | strflocaltime("%Y-%m-%d")),
              "\(.board), \(period)",
              "\(gate) · applied bounces \(.applied_bounces.events) on \(.applied_bounces.chunks) chunks · verdict recommendations \(br(1)) · \(br(2))",
              (if .mean_d13_all == null then "n/a — 0 canonical verdicts in period"
               else "\(.mean_d13_all) (\(.verdicts.total) verdicts)" end),
              (if (.reason_class | length) == 0 then "empty (0 blocked cards)"
               else ([.reason_class[] | "`\(.class)` ×\(.count)"] | join(", ")) end),
              (.operator.touches | tostring),
              driver,
              "—", "—" ] | join(" | ")) + " |"';;

text)
  render "$JSON" '
    "forge metrics — board \(.board)   period \(.since // "(board start)") .. \(.until // "(now)")",
    "",
    # GW6: the numbers the hands-free epic is judged on come FIRST. Every one is
    # printed with its denominator, and an absent one says why it is absent.
    (.north_star as $n
     | "north star — what the epic is judged on (docs/archive/epic-hands-free-history.md); \($n.chunks) chunk cards, \($n.merged.total) with a recorded merge",
       "  merged without the operator  "
         + (if $n.merged_without_operator.rate == null then "n/a — no chunk card recorded who merged it"
            else "\($n.merged_without_operator.rate) (\($n.merged_without_operator.count)/\($n.merged_without_operator.of))" end),
       "  operator actions per merged chunk  "
         + (if $n.operator_actions.per_merged_chunk == null then "n/a — no merged chunk to divide by (\($n.operator_actions.total) actions)"
            else "\($n.operator_actions.per_merged_chunk) (\($n.operator_actions.total) = \($n.operator_actions.touches) board touches + \($n.operator_actions.merges) merges, over \($n.merged.total) merged)" end),
       "  PR open -> merge  "
         + (if $n.pr_open_to_merge_hours.n == 0 then "n/a — no merged chunk card carries a review_requested event"
            else "median \($n.pr_open_to_merge_hours.median) h · max \($n.pr_open_to_merge_hours.max) h over \($n.pr_open_to_merge_hours.n)" end),
       "  cards per chunk  "
         + (if $n.cards_per_chunk.rate == null then "n/a — 0 chunk cards (\($n.cards_per_chunk.cards) cards)"
            else "\($n.cards_per_chunk.rate) (\($n.cards_per_chunk.cards) cards / \($n.cards_per_chunk.chunks) chunks)" end),
       "  human-implemented chunks  \($n.human_implemented.count) of \($n.human_implemented.of)",
       (if (.milestones | length) == 0 then "  milestone cost vs estimate  n/a — no GATE card on the board"
        else (.milestones[] | "  \(.gate) cost vs estimate  "
          + (if .estimate == null
             then "\(.actual) chunk(s) against " + (if .estimate_status == "absent" then "no estimate on the card" else "an estimate that is not <n> chunks (\(.estimate_raw))" end)
             else "\(.actual) of \(.estimate) estimated chunks" + (if .over then " — OVER" else "" end) end)
          + " (\(.done) done, card \(.status))") end),
       (if $n.merged.unrecorded > 0
        then "  \($n.merged.unrecorded) done chunk card(s) record no merge — pre-FL4 cards, or completed by hand — and are in no rate above"
        else empty end),
       "  method: \($n.operator_actions.method); PR open -> merge is \($n.pr_open_to_merge_hours.method)",
       ($n.not_yet_measurable[] | "  not yet measurable: \(.)")),
    "",
    "gate completions — gate cards done in the period; a SEPARATE row, in neither the operator touches nor the merges above (P14)",
    "  \(.gate_completions.total) = \(.gate_completions.by_checkpoint) by the checkpoint + \(.gate_completions.by_operator) by the operator",
    "",
    "tier-1 gate — stage 1, a program (ADR-0009); blocks cost zero model tokens and are NOT bounces",
    (if .gate.runs == 0 then "  no forge.gate.v1 results in period"
     else "  block rate  \(.gate.block_rate) (\(.gate.blocked)/\(.gate.runs) gate runs)"
          + "\n  by check    " + ([.gate.by_check | to_entries[] | "\(.key) ×\(.value)"]
                                  | if length == 0 then "nothing blocked" else join(" · ") end) end),
    "",
    "applied bounces — board changes_requested events on chunk cards, including open cards and all causes",
    "  \(.applied_bounces.events) events on \(.applied_bounces.chunks) chunks",
    "",
    "bounce recommendations — canonical verdicts, which do not prove a bounce was applied",
    (if (.tiers | length) == 0 then "  no canonical forge.judge.v1 verdicts in period"
     else ([.tiers[] | "  tier \(.tier)  \(.bounce_rate // "n/a") (\(.chunks_bounced)/\(.chunks_judged) chunk cards)"
                       + "   from \(.bounce_verdicts)/\(.verdicts) verdicts"
                       + (if .tier == 1 then "   [model stage only; gate blocks are the number above]" else "" end)]
           | join("\n")) end),
    "",
    "mean judge score, dimensions 1–3 (range 0–3)",
    (if (.tiers | length) == 0 then empty
     else ([.tiers[] | "  tier \(.tier)  \(.mean_d13) over \(.verdicts) verdicts"] | join("\n")) end),
    "  all     \(.mean_d13_all // "n/a") over \(.verdicts.total) verdicts"
      + (if .verdicts.unattributed > 0
         then "   (\(.verdicts.unattributed) not attributable to a chunk card)" else "" end),
    "  verdicts: " + ([.verdicts.by_verdict | to_entries[] | "\(.key) \(.value)"]
                      | if length == 0 then "none" else join(" · ") end),
    (if (.verdicts.by_engine | length) == 0 then empty
     else "  judge engine: " + ([.verdicts.by_engine | to_entries[] | "\(.key) \(.value)"] | join(" · ")) end),
    "",
    "reason class distribution — leading token of the blocked reason; legacy forge.block.v1 envelopes observed: \(.forge_block_v1)",
    (if (.reason_class | length) == 0 then "  empty (0 blocked cards)"
     else ([.reason_class[]
            | "  \(.class) ×\(.count)"
              + (if .documented then "" else "   (not in the documented vocabulary)" end)]
           | join("\n")) end),
    "",
    "chunk envelope conformance — \(.envelope.total) completed chunk runs in period, \(.chunk_cards) chunk cards on the board",
    "  flat, $.schema == \"forge.chunk.v1\"      \(.envelope.flat // 0)   <- the documented shape",
    "  nested under $.\"forge.chunk.v1\"         \(.envelope.nested // 0)",
    "  neither                                  \(.envelope.neither // 0)",
    "",
    "implementer model — which model WROTE THE DIFF, off the chunk envelope'"'"'s codex_model (F22). This is not the driver below: that is the cheap Hermes agent, never Codex",
    "  \(.implementer_model.runs) completed chunk runs   rollout-proven \(.implementer_model.from_rollout) · requested-only \(.implementer_model.requested_only) · no source marker \(.implementer_model.unverified) · no model at all \(.implementer_model.unrecorded)",
    (if .implementer_model.requested_only > 0
     then "  \(.implementer_model.requested_only) run(s) recorded INTENT, NOT EVIDENCE: codex_model_source=requested means the session rollout could not be read, so the pin that was asked for is all that is known"
     else empty end),
    (if (.implementer_model.by_model | length) == 0
     then "  no completed chunk run named a model — the 2026-09-08 shape exactly: a diff nothing on the board attributes"
     else ([.implementer_model.by_model[]
            | "  \(.model)\(if .reasoning_effort == null then "" else " \(.reasoning_effort)" end) ×\(.runs)"
              + "   source " + (.source // "absent — provenance unverified")
              + (if .requested == null then ""
                 else "   (the pin requested \(.requested); what ran is NOT what was pinned — F22)" end)]
           | join("\n")) end),
    "",
    "driver usage — completed chunk runs joined \(.driver_usage.coverage.joined)/\(.driver_usage.coverage.eligible) (\(.driver_usage.coverage.rate // "n/a")); \(.driver_usage.coverage.unjudged) unjudged; \(.driver_usage.sessions | length) unique session(s)",
    "  calls \(.driver_usage.totals.api_calls) · input \(.driver_usage.totals.input_tokens) · output \(.driver_usage.totals.output_tokens) · cache read \(.driver_usage.totals.cache_read_tokens) · cache write \(.driver_usage.totals.cache_write_tokens) · reasoning \(.driver_usage.totals.reasoning_tokens)",
    "  estimated cost " + (if .driver_usage.cost.estimated_usd == null then "n/a"
                            else "$\(.driver_usage.cost.estimated_usd) across \(.driver_usage.cost.estimated_sessions) joined session(s)" end),
    "  actual cost    " + (if .driver_usage.cost.actual_usd == null then "n/a — not reported"
                            else "$\(.driver_usage.cost.actual_usd) across \(.driver_usage.cost.actual_sessions) joined session(s)" end),
    (if (.driver_usage.limitations | length) == 0 then empty
     else ([.driver_usage.limitations[] | "  limitation: \(.)"] | join("\n")) end),
    (if (.driver_usage.sessions | length) == 0 then empty
     else ([.driver_usage.sessions[]
            | "  session \(.profile)/\(.worker_session_id), runs "
              + ([.runs[].run_id | tostring] | join(","))
              + ": \(.model) via \(.provider // "unknown") · \(.cost_status // "cost status missing") · \(.models | length) model row(s)"]
           | join("\n")) end),
    "",
    (.overseer_usage as $o
     | if $o.available | not then "overseer usage — n/a: \($o.reason)"
       else "overseer usage — \($o.invocations) invocation(s), \($o.sessions | length) session(s) in period",
            "  calls \($o.totals.api_calls) · input \($o.totals.input_tokens) · output \($o.totals.output_tokens) · cache read \($o.totals.cache_read_tokens) · cache write \($o.totals.cache_write_tokens) · reasoning \($o.totals.reasoning_tokens)",
            "  estimated cost " + (if $o.cost.estimated_usd == null then "n/a" else "$\($o.cost.estimated_usd)" end)
              + " · actual cost " + (if $o.cost.actual_usd == null then "n/a — not reported" else "$\($o.cost.actual_usd)" end),
            ($o.sessions[] | "  session \(.id) (" + (if .parent_session_id == null then "invocation" else "child of \(.parent_session_id)" end)
              + "): \(.model // "unknown") via \(.provider // "unknown") · in \(.input_tokens) out \(.output_tokens) · "
              + (if .actual_cost_usd != null then "actual $\(.actual_cost_usd)" elif .estimated_cost_usd != null then "estimated $\(.estimated_cost_usd)" else "cost n/a" end))
       end),
    "",
    "operator touches — \(.operator.touches) = \(.operator.comments) comments + \(.operator.unblocks) unblocks",
    "  method: \(.operator.method)"';;
esac
