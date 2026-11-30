# Operator guide

## The front door

Start a new product in this order. Replace the placeholders with your project path, board and branch suffix.

```bash
forge new <name> [--dest <dir>] [--github <owner>/<repo> [--public]]
# In Claude Code in the new project: /scope → /architect → /roadmap
# From the Forge checkout:
PROJECT=/absolute/path/to/product
make roadmap-check PROJECT="$PROJECT"   # repeat until CLEAR
forge start <project dir> [--board <slug>] [--branch-suffix <s>] [--root-only] [--commission] [--yes]
forge go <board> --project <abs dir> [--branch-suffix <s>] [--gate GATE-Mn]... [--ahead] [--yes]
```

During the run, `forge status [<board>]` shows what needs you, `forge report <board>` shows results,
and `forge stop <board>` revokes merge authority and disarms the gates. If a hold reaches your phone,
open the named card with `/kanban show t_abc` and follow the action in the alert. For
`env: judge-unavailable`, let the watchdog retry. [Phone commands](#steering-the-board-from-your-phone) · [Hold recovery](#when-a-night-run-goes-wrong)

**Operator reference**

- [Hermes housekeeping, worktrees and live metadata](operator-reference.md#hermes-housekeeping)
- [Commission before the board can spend](operator-reference.md#commission-before-the-board-can-spend)
- [Stage the first board card](operator-reference.md#stage-the-first-board-card)
- [When the plan changes after bootstrap](operator-reference.md#when-the-plan-changes-after-bootstrap)
- [Landing a stack of PRs](operator-reference.md#landing-a-stack-of-prs)
- [Claude Code](operator-reference.md#claude-code-the-parts-that-matter-here)
- [Codex](operator-reference.md#codex-the-parts-that-matter-here)
- [Learning to judge](operator-reference.md#learning-to-judge--the-skill-that-makes-this-work)
- [Cost intuition](operator-reference.md#cost-intuition)

## Launch a genuine product run

`make install` links `~/.local/bin/forge` to `~/.forge/repo/scripts/forge.sh`. Use `forge help` for the command list.
`new` stamps `templates/python-service` at `<dir>/<name>` (default directory `~/dev`), runs `git init -b main`
and `make setup`, and makes the first commit. It refuses an existing destination. With `--github` it creates
the repository, pushes, runs `make protect` and reports whether GitHub can gate it. Follow its prompt to open
Claude Code in the project and run `/scope`, then `/architect` and `/roadmap`.

Repeat the advisory roadmap check until it prints `CLEAR`. Freeze acceptance, commit the current
manifest and push the plan. Choose a new board slug and a fresh lowercase branch suffix for this run.
Use that same suffix on every invocation for the board.

`start` checks git, origin, `.forge/` ignored, scope and architect (`plan-check`),
roadmap (`roadmap-check`), frozen acceptance, pushed plan, merge gate, host, lanes and board. Follow the first
`NEXT` and rerun. Exit 2 means it could not ask. On a new board the checks are read-only until `start` shows
which card will start immediately and asks for `y` at a terminal or `--yes`. It bootstraps and reads the board
back. `--commission` runs the paid `commission.sh` first, only on a new board. For a board already holding cards,
unmet prerequisites print `warn`. An in-sync board prints “already on board” and exits 0 with the warning count.
Board drift prints `NEXT`.

**Staged first run.** For a new empty board, commission and release only the root. The manual commands below
run from the Forge checkout with a durable absolute project path and a committed, frozen roadmap. Check the
[merge posture](#products-github-cannot-gate) of the remote. Set `SUF` to the fresh suffix.

```bash
PROJECT=/absolute/path/to/product
BOARD=product-slug

make roadmap-check PROJECT="$PROJECT"   # repeat until CLEAR
make commission PROJECT="$PROJECT" BOARD="$BOARD"   # paid; must be green
(cd "$PROJECT" && "$HOME/.forge/repo/hermes/board-bootstrap.sh" "$BOARD" --root-only --branch-suffix "$SUF")
```

After the root PR merges, run the post-`RUN_START` metadata and metrics checks. Stop on invalid or
unjudged metadata. A green checkpoint authorises full bootstrap. Repeat both checks when the graph
completes, run `/retro` and reconcile the live-proof findings. The [staged run guide](staged-run-guide.md)
has host preparation, the new-board assertion, exact exit codes and closeout. See also
[branch suffixes and full bootstrap](operator-reference.md#stage-the-first-board-card).

`go` shows the board, board-sync dry run, product checkout and ready gate. Read which cards the gate will
release before confirming the merge grant, arming and checkpoint cron. With no terminal and no `--yes` it
exits 2 before changing anything. Exit 1 refusals include board drift, a checkout other than clean `main`
at `origin/main`, or a gate already armed or held by `/park` without `--rearm`. Repeat `--gate` for multiple
gates. `go --ahead` arms an unfinished milestone early. The cron waits for every chunk and completes
the gate when the checkpoint passes.

**After a deploy or tool upgrade**, `forge rehearse` spends one Codex run and one judge call on
`~/dev/hello-forge`. The throwaway `hello-rehearsal-*` board goes from lane through PR, CI, verifier,
merge and completion in about three minutes. Only that board gets a grant, revoked on every exit. Evidence
goes under `~/forge-evidence/rehearsals/`. A pass archives the board and reverts the merge through a PR.
Exit 0 means success, 1 leaves a failed run for inspection and prints `forge rehearse --cleanup <board>`,
and 2 means it could not run or finish. `--mode recommend` exercises the hold, `--keep` skips cleanup,
and `--reset` repairs a hello repo whose merge was never reverted. No test runs the rehearsal.

## The daily loop

You plan with Claude Code on your laptop (`/scope` → `/architect` → `/roadmap`); the board runs on the Hermes host.
Once the plan is on the board, the dispatcher spawns `forge-codex-lane` per lane card. Prejudge bounces
red CI, scenarios that fail to test the promised behaviour, and scope creep. The verifier judges survivors.
Use `/judge` for human review. Approved PRs wait for your merge unless the verifier has authority to merge them.

- `forge status [<board>]` is read-only. Exit 0 means nothing waits on you and the watchdog is healthy,
  1 means a card waits or the watchdog is unhealthy, and 2 means the host or board could not be read.
- `forge report <board>` shows elapsed and active time, bounces, holds, operator touches and retained usage.
  Use `forge report <board> [--json]` for the optional JSON form. Exit 0 includes partial reports.
  Exit 2 means bad usage or a board-read failure.
- `forge stop <board>` exits 0 only after reading back that the grant is gone and every gate disarmed.
  Running cards finish their run and completed merges stand.

The report uses `board-snapshot.sh`. Elapsed time runs from the first chunk start to the last completion
(or now for open work). Active lane and verifier times sum task runs. Missing times and usage show
`UNKNOWN` alongside known subtotals. The operator-touch rule is beside `operator_touch` in `scripts/run-report.py`.

Judge rounds come from `<state root>/verdicts/history/`, with the latest verdict filling only a missing
final round. A bounce without a retained round or gate-stage evidence leaves cost `UNKNOWN-partial`.
Deterministic gate bounces need no judge usage. A completion without a final verdict leaves review
coverage unknown. Only `cost_basis: billed` counts as billed dollars (`cost_usd` in JSON).
Other Claude costs, including OAuth subscription calls, are list-price estimates (`estimated_cost_usd`).
Claude tokens include input, cache creation, cache reads and output. Codex subscription tokens already
include cached reads in input. Under `<state root>/lane-usage/` the last cumulative record counts once
per session. Older runs use the retained rollout (plain or `.jsonl.zst`). More runs than retained sessions
means `UNKNOWN-partial`. Overwritten session identities cannot be recovered.

The unattended verifier judge is OpenAI/Codex first, with Claude as fallback. Set
`FORGE_JUDGE_ORDER` to `codex claude` (default), `claude codex`, `codex`, or `claude`;
`FORGE_JUDGE_MODEL` and `FORGE_JUDGE_EFFORT` override the pinned `gpt-6-astra`/`high`,
and `FORGE_JUDGE_TIMEOUT` bounds the Codex call in seconds (`0` means no bound).

## Steering the board from your phone

A run-watch alert names the card, its hold reason and the action to take. Read the card first.
Telegram’s `/kanban` works while an agent is mid-turn.

| You want to | Command |
|---|---|
| See what's happening | `/kanban list` · `/kanban stats` |
| Read one card fully | `/kanban show t_abc` |
| Steer a stuck worker | `/kanban comment t_abc "use the 2026 schema"` |
| Release a blocked card | `/kanban unblock t_abc` |
| Stop something | `/kanban block t_abc "wrong approach"` |

A comment lands on the card thread. The next run reads it in `kanban_show()`. The current run continues.

For a checkpoint hold, read the failing probe output before `/accept`. The report quotes up to three
failing cases and counts the rest. It labels the product text and prefixes each line with `      | `.
It shows the last lines of stdout and any stderr (up to 6 lines and 600 characters), cleaned of control
characters, a leading `/`, backticks and `](`. Treat it as product output. To read every case in full,
run `~/.forge/repo/scripts/probe-run.sh <project> GATE-<m> --logs <dir>`.
On the paired `forge-gate` bot, use the reply printed in the report. If the bot is busy, send `/stop` first,
then the reply as its own message. Without a paired bot, the operator can run the corresponding script by hand.

| Decision | Telegram reply | Shell script |
|---|---|---|
| Accept the milestone as it stands (gate armed for apply) | `/accept <board> <GATE-id> [why]` | `scripts/gate-accept.sh` |
| Record what must change and keep the gate held | `/redirect <board> <GATE-id> <text>` | `scripts/gate-redirect.sh` |
| Stop and leave the gate held | `/park <board> <GATE-id> [why]` | `scripts/gate-park.sh` |

[Paired gateway setup](hermes-field-notes.md#the-paired-gateway-gw3-s8d)

## When a night run goes wrong

**`env: judge-unavailable`.** When every configured judge hits a usage limit, an HTTP 401/403,
a missing CLI or a missing login, the hold names each engine’s error. Leave the card blocked.
Every ten minutes the watchdog looks for evidence that an engine can judge again:

- Claude answered its regular token probe after the hold.
- Codex's stated reset passed at least 60 seconds ago and the CLI is present.
- After a missing CLI or login, `codex login status` succeeds. After an auth refusal, the
  credentials must also have been renewed since the hold.

The watchdog runs `hermes kanban --board <board> unblock <id>` and review starts again. Recovery
makes no extra model call. The outage itself produces no verdict or merge. Retries are recorded in
`~/.forge/judge-resumes/cards.json` and limited to one per card per 30 minutes. After three in one
outage, the watchdog asks you to inspect the engines. Repair the cause, then use the same unblock
command. A verdict, bounce or different hold resets the count. Bad JSON, a schema failure or a 5xx
takes the envelope-failure path.

For a worker hold, inspect the card in increasing detail. `context` shows the input the model saw.

```bash
hermes kanban watch              # live event stream, all cards
hermes kanban tail <id>          # one card's events
hermes kanban runs <id>          # attempt history — one row per try
hermes kanban log <id>           # the worker's raw stdout
hermes kanban context <id>       # exactly what the worker was shown
```

**Parked for Codex quota.** Leave a lane showing `PARKED on primary,secondary until …` to resume its
session at the provider's reset (ADR-0016). `~/.forge/lane-parks/<task-id>.json` names the windows, wake
time and session. During a park the worker terminal cannot write to the board. Its scratch log records
`PARK-COMMENT env: codex usage limit on …` and its eventual hand-off says `Parked N× on a Codex usage limit (<windows>)`.
Check for a driver `heartbeat` about once a minute. A park can outlast the 4h stale timeout.

- `FORGE_QUOTA_MAX_WAIT` bounds all parks in one run (seconds, default `21600`, `0` waits forever).
  A reset beyond the remaining allowance immediately blocks `env: codex usage limit on <windows>`.
  Unblock after the stated reset time.
- `FORGE_CODEX_MAX_RUN_MIN` bounds one `codex exec` attempt (minutes, default `120`, `0` unlimited,
  parked time excluded). On expiry the process tree ends and the card blocks `env: codex ran <n> min without finishing`.
  Unblock to resume, or raise the limit. Both settings take whole numbers such as `14400`. An unreadable
  value exits 2 at startup and names the setting.

Both limits free the host slot and keep the session and unfinished edits. On unblock the lane finds
`~/.forge/lane-parks/<task-id>.json` or `<task-id>.resume` for this worktree within a week. It accepts a
dirty tree or red `make check` on resumption. The final check must be green and the tree clean.

**Claude quota during review.** If `claude -p` hits the account's 5-hour limit (HTTP 429) and no
later engine can take over, the review waits up to `FORGE_JUDGE_QUOTA_MAX_WAIT` seconds (default 1800).
For a stated reset it adds `FORGE_JUDGE_QUOTA_MARGIN` (60 s). A reset beyond the allowance holds
immediately. Without a reset time the backoff uses `FORGE_JUDGE_QUOTA_STEP` (120 s) and
`FORGE_JUDGE_QUOTA_CAP` (600 s). While waiting, the review occupies the host’s worker slot and the
card stays `running`. `forge status`, digest and run-watch show the return time recorded in
`~/.forge/judge-waits/<task-id>.json`.

**`other: handoff-integrity — the review hand-off of <id> was refused by the kernel`.** The branch
is pushed and the PR is open, but the driver's `kanban_request_review` failed. An ordinary unblock
would send finished work through Codex again. Recover from your own shell with the command in the hold:

```bash
~/.forge/repo/scripts/lane-handoff.sh <id> --board <board> --summary "<one line>" \
  --metadata ~/.forge/lane-sessions/<board>-<id>.metadata.json
```

That file is the envelope the lane validated, kept on the host; the script validates it
again, unblocks the card, and hands it to `forge-verifier` with the reviewer named.

The lane and verifier save the intended `kanban_request_review`, `kanban_request_changes`, `kanban_block`
or `kanban_complete` call under `~/.forge/lane-sessions/<board>-<profile>-<hash>.pending.json`. Both profiles
use a `pre_tool_call` hook (`~/.forge/repo/scripts/driver-call-hook.sh`, installed by `profiles-bootstrap.sh`)
to restore arguments the driver retyped. A different tool is refused and the message names the correct one.
If the hook, record, clock or session is wrong, the driver's arguments go through. `make preflight` checks
both profiles carry the hook. After deploying profile changes, run `./hermes/profiles-bootstrap.sh` from the runtime.

A card reclaimed to `ready` after an hour without a heartbeat reruns. A quota/auth error, a recent success or a
comment linking an open PR can trigger the respawn guard.

## Liveness

The `ai.forge.watchdog` LaunchAgent runs `/bin/bash ~/.forge/repo/scripts/watchdog.sh` independently
of Hermes at minutes 00, 10, 20, 30, 40 and 50 (`StartCalendarInterval`). Install from the deployed runtime
with `~/.forge/repo/scripts/watchdog-install.sh`. Use `--print` to see the plist or `--uninstall` to remove it.
Reinstall after a schedule change and confirm the timestamp advances on a scheduled boundary.
`scripts/watchdog.sh --no-alert` prints the readings without sending alerts or changing state.

Each pass checks five things:

1. `launchctl print` shows `ai.hermes.gateway` running.
2. The newest `forge-merge-watcher` output is under `FORGE_WATCHDOG_TICK_MAX_MIN` (30 minutes) old.
3. The newest `forge-digest` output is under 26 hours old.
4. `kanban.auto_decompose` is explicitly `false` in `~/.hermes/config.yaml`. An absent key defaults
   to `true`. Fix it with `hermes config set kanban.auto_decompose false`.
5. The verifier’s Claude token answers a small `claude -p` call (haiku, JSON). `make preflight` checks
   only for the `CLAUDE_CODE_OAUTH_TOKEN` line. The watchdog gets the worker’s token from `~/.hermes/.env`
   through `scripts/claude-token.sh`.

Exit 0 means healthy (including `WARN`), 1 unhealthy, and 2 unable to run. For the token, `OK` means it
answered. `is_error: true` means `FAIL` and alerts. A missing binary or token line, timeout or missing JSON
gives `WARN`, which neither alerts nor signals recovery. `FORGE_WATCHDOG_TOKEN_EVERY` defaults to 21600 s,
`FORGE_WATCHDOG_TOKEN_RETRY` after FAIL or WARN to 1800 s, and `FORGE_WATCHDOG_TOKEN_TIMEOUT` to 90 s.
`FORGE_WATCHDOG_TOKEN=0` disables the check. Renew a failed token with `claude setup-token` in
`~/.hermes/.env`, restart the gateway and check immediately. The alert clears on recovery.

```bash
FORGE_WATCHDOG_TOKEN_EVERY=0 FORGE_WATCHDOG_TOKEN_RETRY=0 scripts/watchdog.sh --no-alert
```

**Watchdog alerts.** Telegram gets the failing checks when health changes, a reminder at most every
`FORGE_WATCHDOG_REMIND_HOURS` (6) hours while unhealthy, and one recovery message. The watchdog calls
the Bot API directly with `curl`, using `TELEGRAM_BOT_TOKEN` and `TELEGRAM_HOME_CHANNEL` from
`~/.hermes/.env`. The token travels on stdin and is excluded from argv, output and state.
Only `"ok":true` counts as delivery. A refused message retries next pass. Without a token the pass
reports that and exits by health. State is `~/.forge/watchdog/state.json` and the log is
`~/.forge/watchdog/watchdog.log`.

**Host down.** Put `FORGE_HEARTBEAT_URL=<url>` in `~/.forge/watchdog.env` (keep the secret off-repo).
Each healthy pass sends a GET. A hosted dead-man’s switch such as healthchecks.io can alert when pings
stop. With FileVault locked after a restart, the gateway, cron and watchdog cannot run until someone unlocks
the disk. Only the external heartbeat can report that silence. For a planned restart, `sudo fdesetup authrestart`
unlocks the next boot once. Disabling FileVault for unattended recovery is the owner’s security decision.

**Board alerts.** Alongside the daily digest and on-demand `forge status`, `scripts/run-watch.sh` runs as a
`--no-agent` cron every ten minutes. A new alert tells you about:

- A card waiting on you, with its recovery command or the worker’s crash error.
- A landed chunk or gate, including “NOT a verified merge” if the head drifted.
- A run over 45 minutes (reminders every 3 hours), including its quota wake time when parked.
- A ready or review card waiting to start while nothing runs on any board, including the dispatcher’s `active_pr` guard.
- An armed gate whose `forge-checkpoint` job is missing or paused.

The first tick sends current holds once and records the rest. Later silence means nothing new. An unreadable
board is reported once. If run-watch cannot save state, the cron fails and the alert repeats every tick.
Install the wrapper as a file on the host because Hermes refuses a symlink:

```bash
printf '#!/usr/bin/env bash\nexec bash "$HOME/.forge/repo/scripts/run-watch.sh" "$@"\n' > ~/.hermes/scripts/forge-run-watch.sh && chmod +x ~/.hermes/scripts/forge-run-watch.sh
hermes cron create 'every 10m' --name forge-run-watch --no-agent --script forge-run-watch.sh --deliver telegram
```

`scripts/run-watch.sh --dry-run` prints what it would send and writes nothing; its state is `~/.forge/run-watch/<board>.json`.
Thresholds: `FORGE_RUN_WATCH_RUNNING_MAX_MIN` (45), `FORGE_RUN_WATCH_REMIND_MIN` (180), `FORGE_RUN_WATCH_IDLE_MAX_MIN` (30).
`make preflight` warns while no job named `forge-run-watch` exists.

## Letting the verifier merge

By default the verifier holds approved PRs for you to merge. A board grant lets it squash-merge
approved chunks built by `forge-codex-lane`. Other chunks, including `forge-operator-handoff`, stay
held for your merge. The grant file (`merge-authority/<board>.json` under `~/.forge`) records who
granted it and when. Run these commands from your own shell. Workers cannot grant authority.

```bash
~/.forge/repo/scripts/merge-authority.sh grant <board> --by <you> [--reason "<why>"]
~/.forge/repo/scripts/merge-authority.sh status [<board>]
~/.forge/repo/scripts/merge-authority.sh revoke <board>     # stops it, in one command
```

With `status <board>`, exit 0 means granted and 1 means ungranted. Plain `status` lists all grants,
exiting 0 even for an empty list. Exit 1 flags a `MALFORMED` file, which grants nothing.

The verifier reads the grant at the merge decision. Revoking during review takes effect then.
Completed merges stand and the card records `... (board merge authority granted by <you> at <time>)`.
Leave the legacy `FORGE_VERIFIER_MERGE=1` unset when using board grants. It enables merges for every
board and every chunk.

## Products GitHub cannot gate

On a private repository on a free GitHub plan, the branch protection and ruleset APIs return 403 with
“Upgrade to GitHub Pro or make this repository public to enable this feature.” `merge-gate.sh` reports
`UNAVAILABLE` (exit 5). Commissioning accepts that specific answer (ADR-0017) and records the posture:

```
overall: PASS
posture: UNGATED (merge gate unavailable on this plan: wielas/JobApp)
```

`make preflight` warns. GitHub Actions still runs, and `scripts/prejudge.sh` checks `statusCheckRollup`
and bounces a red PR. A human can still merge red or push directly to `main`. The local `no-main-push`
lefthook guard can be bypassed with `--no-verify` or `LEFTHOOK=0`. On these products **merging is entirely a
discipline question**: detection survives (Actions, prejudge), enforcement at merge time does not.

To require a gate, use `REQUIRE_GATE=1 make commission …`. Only `1` enables it and other explicit values
are refused. The stamped product’s `make protect` reports the cause on a 403. Where protection succeeds,
branch protection enforces the merge gate. On a 403, check the reported posture rather than assume: that is
F79, and F120 is what it cost.

## Where projects go

`make new` requires an absolute, durable `DEST`. There is no default, and a
destination that resolves under `/tmp`, `/private/tmp` or `$TMPDIR` is refused.

```bash
make new NAME=my-project DEST=$HOME/dev
```

This is not tidiness. `forgeboard-report` — the first real product the Forge
built — was stamped into `/private/tmp`, which macOS purges and Spotlight does
not index; it took a filesystem sweep to find it, and by then local `main` was
41 commits behind origin (audit F19). Nobody chose that directory. `DEST`
defaulted to `..`, a *relative* path, so the project landed next to whatever
directory the operator happened to be standing in. Symlinks are resolved before
the check, so `/tmp` and `/private/tmp` are the same refusal.
