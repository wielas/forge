# Forge — current state

Start here, then read [the path to utility](path-to-utility.md), [the current handoff](handoff-2026-11-17.md)
and [the Hermes field notes](hermes-field-notes.md). The current plan supersedes the old engine-experiment ordering.
[The epic](epic-hands-free.md) holds the session table and [How we run this epic](epic-hands-free.md#how-we-run-this-epic).
Run evidence is in [Run A](archive/run-a.md) and [Run B](archive/run-b.md).
If a behavioral claim and the code disagree, `make verify` arbitrates.

**As of 2026-11-30.** No run is active; a second product, mediastack, awaits the owner's `/scope`. The Squatfather's 13 chunks and all three milestone gates
are complete. M3 was an extension of Run B using the existing strong lane, not the planned
cheaper-implementer Run C. The final frozen probe passed 6/6 at product main `9136771`.

## What Forge does

An interactive plan (`/scope`, `/architect`, `/roadmap`) becomes a Hermes board. A lane
implements a chunk in a worktree, opens a PR, and hands it to the verifier. Deterministic
checks precede an OpenAI judge, with Claude as fallback. A valid board grant permits the
verifier to merge at the reviewed head. Otherwise the operator decides. Milestone gates
probe the integrated product. The digest and run watcher report progress and holds.

## Current implementation

Runtime is on `main` at `4021812`; preflight reads 146 PASS, 5 WARN (operator steps), 0 FAIL.
Since the takeover release (17 Nov):

- [#132](https://github.com/wielas/forge/pull/132): Hermes v0.23.2 compatibility, merged; the
  host's local pre-merge rollout branch is retired. Backup and logs: `~/.hermes/forge-upgrade-2026-11-17/`.
- [#133](https://github.com/wielas/forge/pull/133): `forge report <board> [--json]` prints one run
  table (chunks, bounces, operator touches, judge and lane usage); lanes now retain token usage.
  Claude cost is a list-price estimate, and what was never recorded is shown as unknown, not zero.
- [#134](https://github.com/wielas/forge/pull/134): model pins have one source, `scripts/model-pins.sh`.
- [#135](https://github.com/wielas/forge/pull/135): when neither judge engine answers, the verifier
  holds the card once as `env: judge-unavailable (codex: …; claude: …)`; the watchdog re-dispatches
  it at most every 30 min per card, three times, then leaves it for the operator.
- [#136](https://github.com/wielas/forge/pull/136): closed history moved to `docs/archive/`; a
  `docs` check fails on a broken relative link in the live docs.

Recovery [#130](https://github.com/wielas/forge/pull/130) (`7b842ec`) added:

- The watchdog installer uses six calendar minute boundaries per hour. An isolated host
  experiment produced three calendar runs and zero interval runs; sustained operation still
  needs observation. After reinstall, it ran at 08:00:01 CET on November 17 and finished
  healthy at 08:00:05 without a kick.
- Lane and verifier blocks rotate the kernel block kind using the identified card's last
  hold, so another recoverable hold stays blocked rather than entering triage. The verifier
  retains its initial trusted snapshot when a later read fails. Existing triage is reported
  with the recovery command.
- Verifier and deterministic gate GitHub reads get three attempts, each bounded at 30 s,
  with 2 s and 4 s backoff. Only successful output is used; merges are never retried.
- Original decision payloads are retained under `~/.forge/verdicts/history/` before a bounce
  or approval. These record intended decisions; board events prove applied transitions.
  The existing latest-verdict file remains compatible with the merge-watcher.
- Metrics report actual `changes_requested` events, including repeat bounces and open
  cards. Legacy verdict recommendation rates are labeled separately.

Normal runtime changes follow a green PR that is merged and deliberately deployed. Read
`git -C ~/dev/forge-runtime log -1` for the installed revision; the source checkout is not
proof of deployment. Validation and rollout evidence are recorded in the recovery epic row.

## Proven

| Claim | Observed evidence |
|---|---|
| A real plan becomes integrated code | Squatfather M1: five chunks, probe 5/5. M2: three chunks, probe 4/4. M3: five chunks, probe 6/6. |
| The verifier can merge an entire milestone | All eight Run B chunks merged by the verifier. M2 required two quota-related unblocks; M3 required one after a transient diff read. |
| The OpenAI judge works on the real product | All five final M3 verdicts name `codex` / `gpt-6-astra`; three M3 cards were sent back and repaired. |
| A quota wait can resume itself | CHUNK-13 parked once on the OpenAI usage limit and then completed. Exact retained pause timestamps are unavailable. |
| The final checkpoint closes the completed run | Runtime `checkpoint.sh --apply` completed GATE-M3 after 6/6 at `9136771`, five of five chunks, eight of eight delivered requirements, no downstream cards. |
| The normal loop can be rehearsed | `forge rehearse` on #130 merged hello-forge #25 in 3m31s with the Codex judge; cleanup reverted it by #26 and archived the board. Its approval is preserved in review history. |
| The watchdog runs unattended on schedule | 728 calendar runs from 17 Nov 08:00 to 22 Nov 10:40, of about 735 expected. The gaps are a reboot left at the FileVault prompt (17 Nov 20:30–22:19) and 18 Nov 19:20–19:36. |
| Holds and recoveries reach the owner's phone | The owner confirmed Telegram receipt of the 21 Nov alert and the 22 Nov recovery message. |
| A paused cron reaches the owner within 30 minutes | 30 Nov: `forge-merge-watcher` paused at 13:34:43; the watchdog's 14:00:04 pass failed `ticker` (output 35 m old) and Telegram accepted the alert; resumed at 14:00:39, recovery sent at 14:10:04. |
| A killed worker reaches the owner within 30 minutes | 30 Nov, in a rehearsal: the lane's managed worker and its children were SIGKILLed at 16:47:29; the dispatcher recorded `gave_up` (crashed) within a minute, and run-watch's 16:53:42 tick sent "WAITING ON YOU … the worker gave up (crashed)" with the unblock command; Hermes recorded it delivered. |
| Recovery checks execute kernel behavior | Repeated-hold tests use isolated real Hermes cards; GitHub retry and archive tests use subprocess/board fixtures. Required CI covers the complete suite. |

## Gaps that remain

- **Scheduling rests on a workaround.** Both fault exercises passed (below), but the launchd interval
  fault behind the calendar workaround is undiagnosed. After a crashed lane, `forge rehearse --cleanup`
  refuses until the lane's leftover worktree is removed by hand.
- **The judge-unavailable hold is unexercised live.** On 21–22 Nov the Claude fallback token was
  refused for 17 h ("organization has disabled Claude subscription access") and recovered by itself;
  had Codex been out too, the verifier would have failed unnamed. #135 makes that one named hold
  that resumes itself; it has run only in tests.
- **Some blocks cannot rotate safely.** Missing jq, an unreadable or untrusted initial card,
  a driver-authored block, or an external mutation after the snapshot can still reach triage.
- **Historical review cost is incomplete.** M2 had two bounces, M3 three. Older bounced
  verdict payloads were overwritten; board reasons survive, their original usage does not.
  New archives cannot reconstruct that missing cost. Subscription usage is not dollar cost.
- **Phone gate replies and restart detection need setup.** No forge-gate Telegram bot and
  no external heartbeat are configured. With FileVault locked after reboot, local tools
  cannot report that the machine is down.
- **One product has been delivered.** Mediastack (config → OrbStack compose for Jellyfin, the *arr
  stack and Seerr) was stamped on 30 Nov by `forge new` as private `wielas/mediastack`, posture
  UNGATED; planning starts with the owner's `/scope`. The Squatfather still needs a real user journey.

## Commands and locations

`forge status` reads progress; `forge report <board>` prints the run table; `forge stop <board>` revokes its grant and disarms its gates.
The completed Squatfather run has no merge authority or armed gates after `forge stop`
read them back; there is no next milestone to release. For the next project:

```bash
forge new my-project --dest "$HOME/dev" [--github <owner>/<repo>]
# Plan in the project: /scope, /architect, /roadmap
PROJECT=/absolute/path/to/project
make roadmap-check PROJECT="$PROJECT"
forge start /absolute/path/to/project --branch-suffix <s>
forge go <board> --project /absolute/path/to/project --branch-suffix <s>
```

- `~/dev/forge`: development; changes land through PRs with required `validate` and `verify`.
- `~/dev/forge-runtime`: live scripts, reached through `~/.forge/repo`; deploy by fast-forward
  after merge, then preflight. **Never run `make verify` here**: mutation tests edit scripts.
- `~/.forge`: host grants, latest verdicts, review history and watcher state.
- `~/forge-evidence`: private run evidence; do not commit private product contents.
- [Operator guide](operator-guide.md): detailed setup and recovery commands.

Recorded tool versions live in [`hermes/recorded-environment`](../hermes/recorded-environment); preflight warns when the host drifts.

## Checked-in model defaults

Model defaults live in [`scripts/model-pins.sh`](../scripts/model-pins.sh); change them with [`scripts/set-model.sh`](../scripts/set-model.sh).
