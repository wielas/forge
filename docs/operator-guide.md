# Operator guide — the 20% you'll use 80% of the time

Organised by what you want to do, not by which tool owns it. Everything here was
reconciled against the readiness stack on 2026-08-11; re-check after a
`hermes update`.

## The front door

`make install` links `~/.local/bin/forge` to `~/.forge/repo/scripts/forge.sh`. Seven commands:

```bash
forge new <name> [--dest <dir>] [--github <owner>/<repo> [--public]]   # a project from nothing: stamp, commit, optionally push
forge start <project dir> [--board <slug>] [--branch-suffix <s>] [--root-only] [--commission] [--yes]   # where it stands, and the next step
forge status [<board>]   # what is happening, and does anything need you; read-only
forge report <board> [--json]  # whole-run results, including missing usage and review history
forge stop <board>       # revoke merge authority and disarm every armed gate on the board
forge rehearse           # the end-to-end smoke test on hello-forge: spends one Codex run and one judge call
forge go <board> --project <abs dir> [--branch-suffix <s>] [--gate GATE-Mn]... [--ahead] [--yes]   # the launch
forge help
```

`new` stamps `templates/python-service` at `<dir>/<name>` (default `~/dev`), runs `git init -b main`, `make setup` and the first
commit, and never overwrites. With `--github` it also creates the repository, pushes, runs `make protect` and says whether GitHub
gates it (an ungated private repo on a free plan is fine). It ends by printing `next: open Claude Code in <dir> and run /scope`.
`start` is the old launch checklist as one re-runnable command: twelve rungs, each answered by the script that owns it (git, origin,
`.forge/` ignored, `plan-check` scope and architect, `roadmap-check` CLEAR, acceptance frozen with the committed manifest current,
the plan pushed, the merge gate, the host, the lanes, the board). It is read-only until the last rung, stops at the first rung not met
with one `NEXT` line, and exits 2 for a rung it could not ask. When all are met and the board does not exist it says what the
bootstrap will do (which card starts at once), asks (`--yes`, or `y` at a terminal) and bootstraps, reading the board back.
`--commission` also runs the paid `commission.sh` first (never against an existing board). On a project whose board already holds
cards, `start` asks "is it still in line with its plan": a rung not met prints `warn` and the ladder goes on, and only the board's own
rung decides (in sync: "already on board", exit 0 with a count of warnings; drift: `NEXT`). `staged-run-guide.md` remains the long form.
`go --ahead` arms a gate whose milestone is not finished: the checkpoint cron does nothing for it until every chunk is done, then
completes it by itself, which is what a multi-milestone run with nobody at the desk needs. `--gate` may repeat.

**A checkpoint report that finds a failing probe case quotes what the case printed.** Under each classified
finding it shows the last lines of the case's stdout and, if any, stderr (at most 6 lines and 600 characters; the
first three failing cases, the rest counted, so the report stays one message), each line behind `      | ` and
under a label saying it is the product's text. Read it before you `/accept`: a probe's substring check that
met "Push incomplete" is a probe defect that this makes visible at a glance. The text is cleaned (control
characters, a leading `/`, backticks, `](`), never trusted. The whole output of every case is
`~/.forge/repo/scripts/probe-run.sh <project> GATE-<m> --logs <dir>`.

`status` exits 0 when nothing waits on you, 1 when a card waits or the watchdog is not healthy, 2 when
a board or the host could not be read. `stop` exits 0 only after it has asked again and found no grant
and no armed gate; a merge already made is not undone, and a card already running finishes its run.

`report` reads the board through `board-snapshot.sh`. It prints chunk wall time, active lane and
verifier time, bounce and hold events, operator touches, lane tokens and each retained judge round.
The total elapsed time spans the earliest chunk start to the latest completion (or now for open work);
active times sum task runs. Missing usage or timing stays `UNKNOWN`, with known subtotals shown separately.
Review history comes from `<state root>/verdicts/history/`; the latest verdict supplies only a missing final
round. Bounces without retained judge rounds or gate-stage evidence remain unrecorded, and make the
cost total `UNKNOWN-partial`. Deterministic gate bounces do not imply judge usage. A completion with
no final verdict leaves review coverage unknown without inventing a judge round. Only explicit
`cost_basis: billed` is billed dollars (`cost_usd` in JSON); other Claude dollar amounts are labeled
list-price estimates (`estimated_cost_usd`), including OAuth subscription calls. Claude judge tokens
include input, cache creation, cache reads and output; Codex input already includes cached reads.
Codex judge usage is subscription tokens. Lane attempts retain cumulative tokens under
`<state root>/lane-usage/`; repeated records of a session count once, using the last record. Older runs fall
back to their retained session's rollout (plain or `.jsonl.zst`); more lane runs than retained sessions
make the subtotal `UNKNOWN-partial`. Overwritten older session identities cannot be recovered.
The event-derived operator-touch rule is documented beside `operator_touch` in `scripts/run-report.py`.
Exit 0 means a report was produced (possibly partial); exit 2 means usage or board-read failure.

`rehearse` is the check to run after every deploy and tool upgrade: a throwaway board in `~/dev/hello-forge`
goes lane, PR, CI, verifier, merge, done in about three minutes. It grants merge authority on its own
`hello-rehearsal-*` board only and revokes it on every exit, writes evidence under `~/forge-evidence/rehearsals/`,
and on a pass archives the board and reverts the merge through a PR. Exit 0 passed and cleaned up, 1 it ran and
failed (a finding: it leaves everything and prints `forge rehearse --cleanup <board>`), 2 it could not run or
finish. `--mode recommend` rehearses the holding branch instead; `--keep` skips the cleanup; `--reset` repairs a
hello repo whose merge was never reverted. No test runs it. `go` prints the board, the board-sync dry run, the
product checkout and the ready gate, says in plain words what it is about to put in force (merge authority, the
armed gate and the cards it releases, the checkpoint cron job), and asks, or takes `--yes`; with no terminal and no
`--yes` it exits 2 having changed nothing. It refuses (exit 1) a board not in sync with the plan, a checkout not on a
clean `main` at `origin/main`, and a gate that is armed or has a recorded `/park` unless `--rearm`.

## Launch a genuine product run

The canonical, copyable procedure is
[`docs/staged-run-guide.md`](staged-run-guide.md). It includes host preparation,
the new-board assertion, exact checkpoint exit codes, stop rules, and closeout.
The abbreviated contract below is only a reminder.

Once a product has a durable absolute path, a protected remote, a committed
frozen roadmap, and a new empty board slug, run this sequence from the Forge
checkout. The next command is deliberately advisory: repeat it and fix the plan
until it prints `CLEAR`.

```bash
PROJECT=/absolute/path/to/product
BOARD=product-slug

make roadmap-check PROJECT="$PROJECT"   # repeat until CLEAR
make commission PROJECT="$PROJECT" BOARD="$BOARD"   # paid; must be green
(cd "$PROJECT" && "$HOME/.forge/repo/hermes/board-bootstrap.sh" "$BOARD" --root-only --branch-suffix "$SUF")
```

`SUF` is a lowercase slug no run has used on this product before; see *Branch
names are spent* below.

After the root PR merges, run the post-`RUN_START` metadata and metrics checks
described below. Stop on invalid or unjudged metadata. Only a green checkpoint
authorises full bootstrap; after the graph completes, repeat both checks, run
`/retro`, and reconcile the live-proof findings. Commissioning is readiness
evidence, not a substitute for the lifecycle.

## The daily loop

```
plan (you + Claude Code, MacBook)   /scope → /architect → /roadmap
        ↓  cards
board (Hermes, mini)                dispatcher spawns forge-codex-lane per card
        ↓  PR
prejudge (unattended)               bounces ci-red / scenario theater / scope creep
        ↓  survivors
judge (you + Claude Code)           /judge — the only step that needs your taste
        ↓
merge                               auto only if approved AND tagged low-risk
```

The unattended verifier judge is OpenAI/Codex first, with Claude as fallback. Set
`FORGE_JUDGE_ORDER` to `codex claude` (default), `claude codex`, `codex`, or `claude`;
`FORGE_JUDGE_MODEL` and `FORGE_JUDGE_EFFORT` override the pinned `gpt-6-astra`/`high`,
and `FORGE_JUDGE_TIMEOUT` bounds the Codex call in seconds (`0` means no bound).

You are tier 2. That is the design, not a fallback: it is the one step where
human judgement is the product.

## Steering the board from your phone

`/kanban` works inside Telegram **and bypasses the running-agent guard** — you can
drive the board while an agent is mid-turn.

| You want to | Command |
|---|---|
| See what's happening | `/kanban list` · `/kanban stats` |
| Read one card fully | `/kanban show t_abc` |
| Steer a stuck worker | `/kanban comment t_abc "use the 2026 schema"` |
| Release a blocked card | `/kanban unblock t_abc` |
| Stop something | `/kanban block t_abc "wrong approach"` |

**Comments are the inter-agent protocol.** A comment doesn't interrupt the running
worker — it lands on the thread and the *next* run reads it in `kanban_show()`.
That's how you correct a card without killing it.

## When a night run goes wrong

In escalating order of detail:

```bash
hermes kanban watch              # live event stream, all cards
hermes kanban tail <id>          # one card's events
hermes kanban runs <id>          # attempt history — one row per try
hermes kanban log <id>           # the worker's raw stdout
hermes kanban context <id>       # exactly what the worker was shown
```

`context` is the one to reach for when a worker did something baffling: it shows
the card as the model saw it. Usually the card was ambiguous, not the model stupid.

**A parked lane is working, not stuck.** A card whose log shows `PARKED on
primary,secondary until …` hit a Codex usage limit and is sleeping until the
provider's own stated reset, then resuming the same session (ADR-0016). Leave
it. `~/.forge/lane-parks/<task-id>.json` says which windows blocked, when it
wakes, and which session it will resume. **The park is not on the card while it
lasts** — a worker's terminal cannot write the board (epic S6d), so the lane
no longer posts a `PARK-COMMENT`; the runner's own log has it
(`PARK-COMMENT env: codex usage limit on …`, under the run's scratch
directory), and the lane's hand-off summary says `Parked N× on a Codex usage
limit (<windows>)` once it is done. Two things are worth checking rather than
assuming: that heartbeats are still landing (they now come from the driver
process, one `heartbeat` event about a minute apart, not from the lane's own
script; a window can outlast the 4h stale timeout, and the heartbeat is all that
keeps the card alive). **Neither a park nor a Codex run waits forever.**
`FORGE_QUOTA_MAX_WAIT` is the most a run waits across all its parks, in seconds, and
defaults to `21600` (6 h); `0` means forever. When Codex states a reset further off than
what is left of it, the run gives up *at once* rather than sleeping first, and the card
blocks `env: codex usage limit on <windows>; the quota resets at <time> UTC, longer than
FORGE_QUOTA_MAX_WAIT=<n>s allows; the session and the worktree's unfinished edits are kept
— unblock the card after that time to resume them`. `FORGE_CODEX_MAX_RUN_MIN` is the most one `codex exec` attempt may stay
alive, in minutes, and defaults to `120`; `0` means no limit, and time spent parked does
not count. An attempt past it is ended (its whole process tree) and the card blocks
`env: codex ran <n> min without finishing (limit FORGE_CODEX_MAX_RUN_MIN); the session and
the worktree's unfinished edits are kept — unblock the card to resume them, or raise the
limit`. Either way the host's worker slot is free, and `unblock` continues the stopped
attempt: the lane finds `~/.forge/lane-parks/<task-id>.json` or `<task-id>.resume` (within a
week, for this worktree), tolerates the dirty tree and red `make check` the stopped Codex left,
and resumes the same Codex session. Everything after Codex is unchanged: the final check must
be green and the tree clean. **Each is a
whole number**, not a duration: `14400`, not `4h`. Every knob is validated at startup and a
value the runner cannot read exits `2` naming the knob, rather than quietly dropping the
bound you thought you had set.

**A review that hit the Claude usage limit waits only when Claude is the last arm, then holds with nothing for you to fix.** The
verifier's fallback judge (`claude -p`) answers HTTP 429 when the account's 5-hour limit is spent. The review
asks again after a wait when no later engine can take over, for at most `FORGE_JUDGE_QUOTA_MAX_WAIT` seconds in all (default `1800`;
`FORGE_JUDGE_QUOTA_STEP` 120 and `_CAP` 600 set the backoff when the answer names no reset time, and a
stated "resets 1:20pm (Europe/Copenhagen)" is waited for, plus `FORGE_JUDGE_QUOTA_MARGIN` 60 s, when it is
inside the allowance). It waits *holding the host's one worker slot*, so the lanes stop meanwhile, which is
why the allowance is short: a reset past it holds at once. While it waits the card is `running`, and `forge
status`, the digest and run-watch say "waiting for the Claude usage limit, back at <time>" instead of a stall
(`~/.forge/judge-waits/<task-id>.json` is the record).

**No judge engine available resumes by itself.** When every configured judge engine fails because of
a spent usage limit, HTTP 401/403, a missing CLI or a missing login, the card holds as
`env: judge-unavailable`, naming each attempt. The existing launchd watchdog checks these holds every
ten minutes. It uses its existing successful Claude token probe taken after the hold, or a stated Codex reset plus 60 seconds
(with the CLI present), and runs `hermes kanban --board <board> unblock <id>`. No extra model call is made
for recovery. Missing Codex CLI/login holds can also resume when `codex login status` succeeds; after a
Codex auth refusal its credentials must have been renewed since the hold. The review starts again;
nothing was judged or merged during the outage.

Recovery records are under `~/.forge/judge-resumes/cards.json`. A card resumes at most once per 30 minutes;
after three resumes in the same outage it stays blocked and the watchdog reports that it needs the operator.
A verdict, bounce or different hold resets that count. Inspect the engines and use the same unblock command
after repairing the cause. A bad JSON/schema response or a 5xx keeps the existing envelope-failure path.

**A lane card blocked `other: handoff-integrity — the review hand-off of <id> was
refused by the kernel`** did all the work — the branch is pushed and the PR is open —
and only the driver's `kanban_request_review` call failed (typically its arguments
were retyped wrongly). **Do not just `unblock` it:** a blocked card with no hand-off
re-enters the lane, which runs Codex again over finished work. The block's reason names
the recovery; it is the operator's tool, from your own shell:

```bash
~/.forge/repo/scripts/lane-handoff.sh <id> --board <board> --summary "<one line>" \
  --metadata ~/.forge/lane-sessions/<board>-<id>.metadata.json
```

That file is the envelope the lane validated, kept on the host; the script validates it
again, unblocks the card, and hands it to `forge-verifier` with the reviewer named.

**The driver's terminal call is repaired, so a retyped hand-off should no longer end
`handoff-integrity`.** The lane and the verifier name their one terminal call
(`kanban_request_review`, `kanban_request_changes`, `kanban_block`, `kanban_complete`) in an
envelope; a cheap driver model retypes it, and in rehearsal 4 it dropped `reviewer`, so the
card went `review` still assigned to the lane (P34). Each program now also records the call
under `~/.forge/lane-sessions/<board>-<profile>-<hash>.pending.json`, and a `pre_tool_call`
hook in both profiles (`~/.forge/repo/scripts/driver-call-hook.sh`, installed by
`profiles-bootstrap.sh`) rewrites the driver's call to that record. It fails **open**: if the
hook, the record, its clock or its session is wrong, the driver's own arguments go through, so a card can
still end its run. A tool that is not the program's is refused with a message naming the right
one. `make preflight` checks both profiles carry the hook; after a deploy that changes profile
files, run `./hermes/profiles-bootstrap.sh` from the runtime.

**Things that look like bugs but aren't:** a card that reverted to `ready` was
*reclaimed* (no heartbeat in an hour) — benign, it re-runs. A card that refuses to
re-spawn hit the **respawn guard**: quota/auth error, a recent success, or a
comment linking an open PR.

## Liveness

Nothing Hermes runs can report that Hermes is down, so a plain script does: a LaunchAgent,
`ai.forge.watchdog`, runs `/bin/bash ~/.forge/repo/scripts/watchdog.sh` at minutes
00, 10, 20, 30, 40 and 50 using `StartCalendarInterval`, with
no gateway, no Hermes cron and no `hermes` binary. Install it from the runtime (after a deploy that has the
script) with `~/.forge/repo/scripts/watchdog-install.sh`; `--print` shows the plist and `--uninstall`
removes it. Reinstall after deploying the calendar-schedule change; an existing loaded plist
keeps its old schedule until reinstalled. Confirm a timestamp advances on a scheduled boundary.
Read what it sees at any time, changing nothing, with `scripts/watchdog.sh --no-alert`.

**Five checks**, one `OK` or `FAIL` line each: the `ai.hermes.gateway` job is running (`launchctl print`);
the newest output of the `forge-merge-watcher` cron job is under `FORGE_WATCHDOG_TICK_MAX_MIN` (30)
minutes old, so the cron ticker is alive; the newest output of `forge-digest` is under 26 hours old;
`kanban.auto_decompose` is `false` in `~/.hermes/config.yaml` (the kernel default is `true`, so
an absent key fails too; fix with `hermes config set kanban.auto_decompose false`); and the verifier's
`claude` token still answers (below). Exit 0 healthy (a `WARN` is still healthy), 1 unhealthy, 2 cannot run.

**The token check.** `make preflight` only sees that the `CLAUDE_CODE_OAUTH_TOKEN` line is *present*; a dead token passed
it twice and every verifier run then failed with a 401. The watchdog asks a tiny `claude -p` (haiku, JSON) through
`scripts/claude-token.sh`, so the token comes from the root `~/.hermes/.env` as a worker's does: `OK` it answered;
`FAIL` (unhealthy, alerts like any other) the CLI said `is_error: true`; `WARN` it could not ask (no binary, no token
line, a timeout, no JSON), which never alerts and never reads as recovered. Knobs: asked at most every
`FORGE_WATCHDOG_TOKEN_EVERY` (21600 s), a FAIL or WARN again after `FORGE_WATCHDOG_TOKEN_RETRY` (1800 s), each bounded
by `FORGE_WATCHDOG_TOKEN_TIMEOUT` (90 s); `FORGE_WATCHDOG_TOKEN=0` switches it off. **When it fires:** renew the token
(`claude setup-token`) in `~/.hermes/.env`, restart the gateway, and check now with `FORGE_WATCHDOG_TOKEN_EVERY=0
FORGE_WATCHDOG_TOKEN_RETRY=0 scripts/watchdog.sh --no-alert`; the alert clears itself.

**Alerts go on a change, not on every pass.** Healthy to unhealthy sends one Telegram message naming the
failing checks; unhealthy to healthy sends one recovery; while it stays unhealthy it repeats at most every
`FORGE_WATCHDOG_REMIND_HOURS` (6). A message counts as sent only when Telegram answers `"ok":true`, so
a refused one is retried on the next pass. It goes straight to the Bot API with `curl`, using
`TELEGRAM_BOT_TOKEN` and `TELEGRAM_HOME_CHANNEL` from `~/.hermes/.env`, not through Hermes; the token is on curl's
stdin and in no argv, output or state file. State is `~/.forge/watchdog/state.json`, the log
`~/.forge/watchdog/watchdog.log`. With no token the pass says so and still exits by health.

**The heartbeat.** Put `FORGE_HEARTBEAT_URL=<url>` in `~/.forge/watchdog.env` (a secret; never in the repo)
and every healthy pass does a GET of it, an unhealthy one does not. Point it at a hosted dead-man's-switch
service (healthchecks.io and the like): they alert when the pings stop, so they also cover a watchdog that
cannot run.

**The limit, plainly.** With FileVault on, nothing on this machine runs after a restart until someone
unlocks the disk: no gateway, no cron, no watchdog. Only the external heartbeat can report that, because its
silence is the signal. The options: a hosted dead-man's-switch URL (above); `sudo fdesetup authrestart` for
planned restarts, which unlocks the disk once for the next boot; or turning FileVault off on a machine that
must recover by itself, which is the owner's security decision and Forge does not make it.

**What is new, pushed (`run-watch`).** The digest comes once a day and `forge status` has to be asked, so an unattended
run could advance at one human decision a day and stall unseen. `scripts/run-watch.sh` is a `--no-agent` cron job, every ten
minutes, that compares each live board with what it told you last time and sends one short block per **new** event:
a card **waiting on you** (the very set `forge status` lists, once per hold, with the command that resolves it; a card the
dispatcher blocked after a crash says "the worker gave up" and its error); a chunk or gate that **landed**, with the
merge-watcher's "NOT a verified merge" when the head drifted; a **stall** (a run past 45 minutes, again every 3 hours,
"parked for quota until ..." when a park record says so); a ready card or one in review that is **not starting** while
nothing runs on any board (or "the dispatcher is holding it: active_pr" when the dispatcher's own guard is the reason);
and a gate armed while the `forge-checkpoint` job is missing or paused. No message means nothing is new. A board's first
tick says what already waits on you, once, and only records the rest. A board it cannot read is said once. If its state
cannot be written (a full disk) the same message repeats every tick and the cron reports a failure: that is deliberate.
Install it once, on the host (Hermes refuses a symlink, so the wrapper is a file):

```bash
printf '#!/usr/bin/env bash\nexec bash "$HOME/.forge/repo/scripts/run-watch.sh" "$@"\n' > ~/.hermes/scripts/forge-run-watch.sh && chmod +x ~/.hermes/scripts/forge-run-watch.sh
hermes cron create 'every 10m' --name forge-run-watch --no-agent --script forge-run-watch.sh --deliver telegram
```

`scripts/run-watch.sh --dry-run` prints what it would send and writes nothing; its state is `~/.forge/run-watch/<board>.json`.
Thresholds: `FORGE_RUN_WATCH_RUNNING_MAX_MIN` (45), `FORGE_RUN_WATCH_REMIND_MIN` (180), `FORGE_RUN_WATCH_IDLE_MAX_MIN` (30).
`make preflight` warns while no job named `forge-run-watch` exists.

## Claude Code, the parts that matter here

- **Plan mode** (Shift+Tab) before anything non-trivial — it explores and proposes
  before editing. Cheapest way to avoid expensive wrong turns.
- **`/rewind`** or double-Esc restores conversation *and* code to a checkpoint.
- **`/clear` between unrelated tasks.** Your full conversation is re-sent every
  message; a stale session silently burns your plan limits.
- **`/usage`** shows what's eating your allowance, attributed to skills,
  subagents, plugins and MCP servers. Check it weekly.
- **`/context`** shows what's filling the window right now.
- **Subagents vs agent teams:** subagents report back to you; teammates talk to
  each other. Teams are experimental, session-scoped, and don't survive `/resume`
  — good for parallel review, wrong for unattended work.
- Skills are invoked as `/skill-name`, and that works in `-p` mode too.

## Codex, the parts that matter here

- `codex exec "<prompt>" < /dev/null` — non-interactive. The redirect is not
  optional; it reads stdin.
- `--output-schema <file>` forces schema-valid JSON out. This is how the prejudge
  verdict stays machine-readable.
- `-o <path>` writes just the final message.
- Sandbox: `-s read-only | workspace-write | danger-full-access`. There is **no
  `--full-auto`** in 0.145. `workspace-write` grants the workdir plus `/tmp` and
  `$TMPDIR` — which means a probe run under `/tmp` proves nothing about the
  sandbox. Inside a git worktree, committing also needs the git common dir
  (`git rev-parse --git-common-dir`) **and, since codex-cli 0.164.0, the
  worktree's own gitdir** (`git rev-parse --absolute-git-dir`) as writable roots;
  `scripts/codex-run.sh --print-sandbox-roots <workspace>` prints exactly what the
  lane grants. Without them `git commit` dies with `Unable to create
  …/index.lock: Operation not permitted` (measured).
- `AGENTS.md` in the repo is how you configure Codex per project — the template
  already ships one.

## Hermes housekeeping

```bash
hermes doctor                    # diagnose a broken install
hermes config check              # after every update — config drifts
hermes config migrate
hermes profile list              # who exists
hermes kanban assignees          # who the board can actually route to
```

`hermes update` syncs bundled skills to every profile and never overwrites ones
you modified. **Re-run `make preflight` after every update** — v0.18.2 → v0.19.0
silently changed `approvals.mode` and `goals.max_turns`.

**Isolate every human-driven slice; the manager owns the ledger.** Reserve the
main checkout for the manager/orchestrator. Before an implementer starts a
slice, create its branch in a separate sibling worktree:

```bash
git worktree add ../forge-slices/<slice-id> -b slice/<slice-id> main
```

The audit ledger is the manager's file. A slice may read it and commit it once
as a source document when its signed contract requires that baseline, but it
must never be the only writer or receive manager edits while it is running.
New findings and number allocation stay with the manager in the main checkout.
At handoff, the slice reports its exact worktree path, branch, HEAD, clean/dirty
status, and any unpushed commits. The manager integrates that branch before
deliberately reviewing and removing the named worktree; a handoff is never
permission to sweep sibling worktrees.

**Reclaim merged chunk worktrees — nothing else will.** `worktree` workspaces
are *preserved* on completion (only `scratch` is deleted), so every finished
chunk leaves `<repo>/.worktrees/<task-id>` behind, holding its branch. You
notice when `gh pr merge --delete-branch` fails with *"cannot delete branch …
used by worktree"* (measured 2026-07-28, PR #1). Each is a full checkout plus
the `.venv` the lane built — 50 MB a chunk.

```bash
make worktree-sweep PROJECT=$HOME/dev/my-project           # dry run: prints, changes nothing
make worktree-sweep PROJECT=$HOME/dev/my-project APPLY=1   # act
```

Dry-run is the default and `APPLY=1` is the whole difference — literally `1`,
and nothing else. `APPLY=0`, `APPLY=false` and `APPLY=no` are **refused with an
error**: on a command that removes worktrees and deletes branches, quietly doing
the opposite of what you typed is worse than making you type it again. Omit
`APPLY` entirely for a dry run.

What it will and will not do, because you should not have to read the script to
trust it:

- It only reaches worktrees under `<project>/.worktrees/`. Anything else — a
  sibling checkout, an agent worktree, the main checkout — is printed `REFUSE`
  and left alone. `PROJECT` must be absolute.
- It removes a worktree only if it is clean **and** GitHub reports a merged PR
  on that head branch **whose head commit is the one checked out here**. Merge
  state is read from the remote, not from local ancestry: a squash merge leaves
  no local ancestry, so a local test would call every squash-merged chunk
  unmerged and sweep nothing. The commit comparison is what stops a branch that
  was merged once, deleted, and later recreated with new work from reading as
  merged — a branch name is not the identity of the work on it.
- **Every git question it asks is checked for failure.** A worktree whose
  `git status` cannot be read is kept and named as unreadable, never assumed
  clean; and if it cannot enumerate the worktrees at all it exits non-zero
  rather than reporting that there was nothing to sweep.
- It deletes branches with `git branch -d`, never `-D`. When `-d` refuses — a
  squash merge makes the commit unreachable from `main`, so this is common —
  the worktree is still reclaimed and the branch is reported `RETAINED` for you
  to delete by hand once you have checked nothing is unpushed.

Sweep when the board is idle.

**Explicit review outside the bound.** Anything the sweep refuses stays in
place until a human targets that exact worktree and checks its path, branch,
`git status`, unpushed commits, and remote PR/merge state. **Never widen the unattended sweep.**
It must not reach a sibling checkout merely to make F80 disappear. Only after
that review may the operator deliberately run `git worktree remove --force
<path>` and `git branch -D <branch>` for the named checkout; those destructive
commands are not part of the unattended procedure.

**Reading a live board is never a direct read.** `make metrics` and the suite's
live-board checks both go through `scripts/board-snapshot.sh`, which copies the
board and its durable sidecars and opens the *copy*. This is not caution, it is
the only thing that works: every Hermes board is `journal_mode=wal`, and a
read-only open of a WAL database fails when the board is **idle** — the reverse
of the intuition, and exactly the state a board is in when you sit down to run
`/retro` (audit F47/F67). A `cp` only reads, so the live board is never opened,
locked or written.

What you will see if it refuses, and what each one means:

| exit | meaning |
|---|---|
| 2 | bad usage, no `sqlite3`, or no board at that path |
| 3 | the board changed under all three copy attempts — a torn read, refused rather than reported |
| 4 | the copy is zero bytes or will not open as a database |

On 3 and 4 nothing is printed to stdout and the partial copies are removed, so
there is never a half-written board left for a later reader to trust. **A number
you did not get is the point**: reporting a board that could not be read as a
board with no runs is the failure this replaced.

**Prove metadata after a real run with an explicit cutoff.** Live-board access
is opt-in; default `make verify` executes only the checked-in metadata fixture.
Automation that needs the sweep's exact status classification must call its
machine interface directly:

```bash
./scripts/metadata-live.sh <slug> --since 2026-08-09T12:34:56Z
```

That interface exits 0 for a satisfied contract, 1 for a readable contract
violation, and 2 when its source or cutoff cannot be read. `make metadata-live
BOARD=<slug> SINCE=<timestamp>` remains a human-facing convenience wrapper, but
GNU Make maps any failed recipe to its own generic nonzero status; do not use
the Make process status when automation must distinguish 1 from 2.

Copy the exact RFC3339 start instant from the run log. A missing value, a bare
date, or a timestamp without a timezone is refused before the command resolves
the board path. The sweep reads only a WAL-safe snapshot and reports
`valid`, `invalid`, `unjudged`, and `ignored` totals. It also prints valid
envelope counts by producer profile and schema, and names every bad item by task
and run. Historical rows before `SINCE` contribute only to `ignored`.

A clean result requires a post-cutoff completed run from every producer in
`rubrics/run-metadata-contract.json`, every such envelope to match that
profile's allowed schema, and every worker-authored block reason to match
`blocked_reason_pattern`. An invalid readable row is a contract failure;
malformed JSON is `unjudged`, never valid. Run the command at each staged
metadata checkpoint and stop the launch on either outcome.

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

## Commission before the board can spend

Commissioning is the one intentionally paid readiness command. Run it from the
Forge checkout only after the product has a clean tree, an `origin` remote and
an ignored `.forge/` directory:

```bash
PROJECT=$HOME/dev/my-project
BOARD=my-project
make commission PROJECT="$PROJECT" BOARD="$BOARD"
```

It runs `make verify WITH_CODEX=1`, `make preflight`, the product roadmap check,
the durable-path and clean-tree guards, remote resolution, and the existing
merge-gate check, whose verdict becomes the report's `posture:` line. Every
result and its exact output lands in
`$PROJECT/.forge/commission-<UTC>.<unique>.md`; roadmap `WARN` text remains a
warning. The GitHub repository is parsed from the product's exact `origin` URL,
passed explicitly to `gh repo view`, compared with GitHub's returned identity,
and then passed unchanged to the merge gate. Ambient `gh` context cannot
silently select a different repository. The report is published atomically;
failure to create, write, or publish it makes commissioning fail. That ignored
report is the only permitted project change, and commissioning fingerprints
the board files before and after without opening them or calling Hermes.

Once the inputs pass the initial structural checks, expect the paid Codex probe
to run even when another prerequisite fails: the command completes the evidence
report instead of stopping at its first error. Any nonzero prerequisite makes
commissioning exit nonzero, with exactly one exception — see the next section.

Repository visibility is never evidence of a gate. A private repository whose
protection could not be read, or which has protection that does not gate, is
still refused; `private: true` has never been and is not now a reason to skip
the check.

Every report ends with a mandatory `posture:` line beside `overall:`, derived
only from the merge gate's own exit code:

```
overall: PASS
posture: GATED (wielas/forgeboard-report main)
```

Read that line before the PASS. A report cannot be published without it.

## Products GitHub cannot gate

Branch protection and rulesets are **paid** GitHub features. On a private
repository on a free plan both API endpoints answer 403 with GitHub's own
sentence — *"Upgrade to GitHub Pro or make this repository public to enable this
feature."* — and `merge-gate.sh` reports `UNAVAILABLE`, exit 5.

That is an answer, not a control that failed to run: no gate can exist there, so
none was missed (ADR-0017). It does **not** fail commissioning, and the report
says what was actually established:

```
overall: PASS
posture: UNGATED (merge gate unavailable on this plan: wielas/JobApp)
```

`make preflight` reports the same condition as a named WARN rather than a PASS.

**What you lose, and it is real.** Nothing server-side stops a human merging a
red PR, and nothing stops a direct push to `main`. The `no-main-push` lefthook
guard is advisory by construction — `--no-verify` and `LEFTHOOK=0` skip it — and
its own comment says the gate that holds is off the host. On these products
there is no such gate, so **merging is entirely a discipline question**.

**What you do not lose.** GitHub Actions still run on private free-plan
repositories, and `scripts/prejudge.sh` waits on `statusCheckRollup`, which does
not depend on protection. Tier 1 still detects and bounces a red PR. What is
missing is enforcement at merge time, not detection.

**To refuse instead:** run `REQUIRE_GATE=1 make commission …` for a product you
expect to be gated. Only `1` acts; any other value is refused rather than
quietly read as the lenient default.

`make protect` in a stamped product fails the same way and already names the
cause. Where it succeeds, branch protection is the only merge gate; where it
403s, check rather than assume — that is F79, and F120 is what it cost.

## Stage the first board card

Do not release a new product graph all at once. After the roadmap is clear and
commissioning is green, create only its root card:

```bash
PROJECT=$HOME/dev/my-project
BOARD=my-project
SUF=a1
(cd "$PROJECT" && "$HOME/.forge/repo/hermes/board-bootstrap.sh" "$BOARD" --root-only --branch-suffix "$SUF")
```

`--root-only` checks the complete graph before its first Hermes command: ids and
dependencies must be well formed, exactly one root must exist, every chunk must
be reachable in topological order, and every named chunk file must exist. A bad
graph therefore creates neither a board nor a card. A good graph creates only
the root, using the same `$BOARD-$CHUNK_ID` idempotency key as full bootstrap,
so repeating the command is safe.

Let that root complete, then run the live metadata checkpoint described by the
roadmap. Stop on red or unjudged evidence. Only after it is green, extend the
same board with the rest of the graph:

```bash
(cd "$PROJECT" && "$HOME/.forge/repo/hermes/board-bootstrap.sh" "$BOARD" --branch-suffix "$SUF")
```

**Branch names are spent.** GitHub keeps a PR tied to its head branch name for
ever, and the lane blocks on a CLOSED or MERGED PR only after the paid run.
`--branch-suffix <s>` appends `-<s>` to every lane card's branch (a lowercase slug,
at most 32 characters; interactive cards and gates carry no branch). Before it
creates any card the bootstrap asks GitHub (`gh pr list --state all --head`) and
`origin` about each branch, so the project needs a GitHub `origin`. Exit codes:
**3** a branch is spent (a PR in any state, or a branch on the remote) and no card
was created, so pick a suffix nothing has used; **2** it could not ask (`gh`,
`origin` or the board unreadable), which is not the same as "free"; **4** a card
for that chunk is already on the board with a different branch, because the suffix
differs from the one the board was started with; **1** usage, a bad suffix or any
other FATAL. Pass the same suffix on every run of one board. `--hello` is a
product too: its branch is `chunk/HELLO-1-greet`, spelled with the title's
`HELLO-1` because the lane's envelope check compares the branch to the card title's
id case-sensitively (a lower-case `hello-1` is refused at the hand-off, after the
paid run), and the name is spent after its first run, so it needs a suffix every
time (`--branch-suffix a2c` gives `chunk/HELLO-1-greet-a2c`). Two spellings of one
name that differ only by case collide as local refs on a case-insensitive volume.

Full mode reuses the existing root mapping and creates each remaining card with
all of its parent ids in the same Hermes transaction. Its final reconciliation
still compares every attached parent with every edge declared by the graph;
root-only's zero-parent created set does not weaken that assertion. If the root
is `claude-interactive`, full mode also accepts its documented `done` checkpoint
without re-blocking it or erasing the human assignee; any nonterminal state
other than the original sticky block fails closed.

## When the plan changes after bootstrap

Bootstrap is create-only: a card body is a copy of `docs/chunks/<ID>.md` taken once, and the lane builds from the
card, so an amended plan does not reach the board by itself. Bring the board back in line, dry run first:

```bash
(cd "$PROJECT" && "$HOME/.forge/repo/hermes/board-sync.sh" "$BOARD" --branch-suffix "$SUF")           # the diff and the commands; writes nothing
(cd "$PROJECT" && "$HOME/.forge/repo/hermes/board-sync.sh" "$BOARD" --branch-suffix "$SUF" --apply)   # makes the board match
```

The verdict words: `CREATE`, `EDGE-ADD`, `UPDATE-BODY` and `EDGE-REMOVE` are what `--apply` changes. `STALE-DONE` (a done or
archived card whose body differs), `IN-FLIGHT` (running, in review, or blocked after a start) and `ORPHAN` (a card the plan
no longer names) are reported and never touched. `MANUAL` is what v1 does not do: a title, lane or branch that differs on a
card that has not started, and a gate or `claude-interactive` chunk with no card (create it as bootstrap does, then re-run).
Exit 0 means nothing is left to change; 1 means it differs, or the apply was refused or stopped; 2 means it could not run.
`--apply` creates with every parent named in the create, links before it unlinks, runs one mutation at a time and reads each
back, and stops at the first surprise. **A step that would leave a card with no open parent** (an unlink, or a create whose
parents are all done) makes the card dispatchable within a minute, so it is refused, with nothing written, until you pass
`--allow-release`. Pass the board's own `--branch-suffix`; it only ever writes with `create`, `link`, `edit` and `unlink`.

## Landing a stack of PRs

Slices stack: #B is based on #A's branch, #C on #B's. Two things about that are
easy to get wrong, and both cost time on 2026-08-08.

**Retarget the child BEFORE you delete the parent's branch.** GitHub is
documented to auto-retarget a PR when its base branch is deleted. When the base
branch is deleted *separately* from the merge — `git push origin --delete`, or
`gh pr merge --delete-branch` after its local step already failed — the child PR
is **CLOSED** instead, and it cannot be reopened while its base ref is missing:

```
$ gh pr reopen 27
GraphQL: Could not open the pull request. (reopenPullRequest)
$ gh pr edit 27 --base main
GraphQL: Cannot change the base branch of a closed pull request.
```

The recovery is to push the merged commit back under the old branch name, reopen,
retarget, and delete again — four remote round trips to undo one. Do this instead:

```bash
gh pr merge <parent> --merge          # no --delete-branch
gh pr edit <child> --base main        # retarget FIRST
git push origin --delete <parent-branch>
```

**Merge forward, never rebase.** Bring `main` into the bottom of the stack and
each branch into the next. Every conflict this produces is append-at-the-same-
offset — a suite name, a `bash -n` entry, a CI suite list, a ledger section
appended against an empty base — and the resolution is always to keep **both**
sides. Resolving one by choosing a side silently drops a slice's work.

## Letting the verifier merge

By default the verifier only recommends: an approved PR is held on its card and
you merge it. A **grant** lets it squash-merge approved PRs for **one board**
instead. It is a file you write on purpose (`merge-authority/<board>.json` under
`~/.forge`) naming who granted it and when; a board without one never merges.

```bash
~/.forge/repo/scripts/merge-authority.sh grant <board> --by <you> [--reason "<why>"]
~/.forge/repo/scripts/merge-authority.sh status [<board>]
~/.forge/repo/scripts/merge-authority.sh revoke <board>     # stops it, in one command
```

Only `status <board>` is a yes/no test: exit 0 means granted, 1 means not. Plain
`status` is a listing: it exits 0 once it has listed every grant (none is also 0),
and 1 only if a file there is not a valid grant (shown as MALFORMED; it grants nothing).

A grant merges only a chunk **the lane built** (recorded implementer
`forge-codex-lane`). Any other chunk, above all one you handed off yourself
(`forge-operator-handoff`), is held for you to merge, and the hold says the board
has merge authority but the merge is yours. Only you grant; the script refuses
inside a worker's terminal. The verifier reads the grant when it reaches the merge
decision, so a `revoke` during a review wins; a merge already made is not recalled.
A merge under a grant says so in the card's result: `... (board merge authority
granted by <you> at <time>)`. The old `FORGE_VERIFIER_MERGE=1` still works, for
every board and every chunk; do not set it as well.

## Learning to judge — the skill that makes this work

The judge rubric is your curriculum. Six dimensions, but only three catch what CI
cannot:

1. **Spec fidelity** — does the code do what the contract promised, literally?
2. **Scenario integrity** — would the test fail if the feature broke? Look for
   mocked-away core paths and assertion-free steps. This is where "green" lies.
3. **Scope discipline** — is the diff inside the contract's `Touches` list?

Read the diff and the contract. Not the repo. If you can't judge without more
context, that's a signal the *chunk spec* was weak — which is itself the most
useful thing you'll learn in a review.

Every finding needs `file:line` evidence, and every bounce reason must be
executable by a fresh worker with no questions: *"scenario 3 asserts nothing"*,
not *"tests could be better"*.

## Cost intuition

- `total_cost_usd` in `claude -p` output is computed at list rates and is **not a
  bill** on a subscription. Use it to compare chunks, never as spend.
- Your real budget is the rolling session/weekly usage windows.
- The lane's Hermes model is cheap on purpose — Codex does the thinking.
- Every MCP server on the mini's `~/.claude` is paid for on *every* lane
  invocation. Keep it lean.
