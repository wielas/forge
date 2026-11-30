# Path to utility

The order of work, set 2026-11-17 after Run B and recovery release #130; status updated
2026-11-30. The [session table](epic-hands-free.md#session-plan) records progress. This page chooses the next work. The owner delegated
implementation direction and Terra/Luna orchestration to the takeover session.

## What the evidence says

Forge has delivered one complete planned product: 13 chunks across three milestones.
Run B merged eight chunks through the verifier. Its M2 and M3 probes pass 4/4 and 6/6;
GATE-M3 is complete. This demonstrates the delivery loop against frozen probes, not that
someone has successfully used the product against their real accounts.

M3 needed one operator unblock after a transient GitHub diff read. Three reviews bounced
and were repaired; the previous metrics hid all three. The watchdog was loaded but missed
its interval repeatedly. The useful next step is reliable recovery and trustworthy evidence,
followed by a real operator journey. Engine comparisons are premature.

## Ordered work and its exit evidence

| Order | Work | Done when |
|---|---|---|
| 1 | **Recover without losing the run.** Keep repeated lane/verifier holds out of triage when the card can be identified; retry read-only GitHub failures with a bound; retain every review decision; report actual bounce events. Recover the existing Slice 2 work. | Focused regression and required CI pass; deploy and one end-to-end rehearsal pass. Completed in #130: required CI, preflight and a 3m31s live rehearsal passed; the live approval payload was archived. Early identity failures and driver-authored blocks remain exceptions. #135 adds the case of both judge engines down: one named hold that resumes itself. |
| 2 | **Prove unattended liveness.** The calendar workaround is deployed and its first 08:00 scheduled run was healthy. Observe sustained operation. Diagnose the underlying scheduler fault if accessible logs become available. Verify one killed worker and one paused cron are reported within 30 minutes. Add an external heartbeat when the owner has a destination. | Scheduled readings continue for a full day without a manual kick, both fault exercises are observed, and delivery is verified. A healthy manual watchdog run is insufficient. **Status 30 Nov:** scheduling met (728 of ~735 runs, 17–22 Nov; the gaps are a reboot); delivery confirmed by the owner; both fault exercises passed: a paused cron alerted in 25 min (recovery 10 min after the resume), a killed worker in 6 min. Owed: a heartbeat destination, and a diagnosis of the launchd interval fault if logs ever allow it. |
| 3 | **Measure the whole run honestly.** Sum retained review cost/usage and lane usage; separate subscription usage from billed dollars; expose missing historical rounds. Replace stale metrics claims and distinguish cards created in the period from work completed in it. | One command produces the results table, with known/unknown totals explicitly distinguished. Historical lost verdicts are not reconstructed as zero cost. Completed in #133: `forge report <board>`. |
| 4 | **Prove the front door and actual utility.** Use the delivered Squatfather workflow with the owner, then take a second small, different Python product through `forge new`, planning, `forge start`, one verifier merge and a useful operator action. Fix the friction encountered. | A new project reaches a useful result in one sitting without editing the board or host files by hand. Private account setup and the product choice are the owner's inputs. **Status 30 Nov:** the owner chose mediastack; `forge new` stamped it; next is the owner's `/scope`. |
| 5 | **Reduce the maintenance burden.** Archive closed epic entries and retire the completed August roadmap with its obsolete checks; shorten the operator guide around the front-door commands. | State plus this plan stays below 300 lines; retired behavior no longer consumes the verification budget. Archive done in #136 (top-level docs 24 → 10 files, 19,065 → 3,814 lines); the shortened [operator guide](operator-guide.md) opens with the launch sequence and links to the [operator reference](operator-reference.md) for setup. |

The stages overlap when the evidence is independent. Do not delay recovery fixes for cost
accounting or the Telegram bot. Do not start a new engine experiment just because the next
roadmap row is an old engine row. M3 extended Run B with the existing strong lane; it did not
perform the planned cheaper-implementer Run C comparison.

## Working method

Use Terra for bounded code changes and Luna for bounded evidence gathering. Keep integration,
review and product decisions in the parent session. Separate write ownership; never run two
`verify.sh` processes on this host because its lab path is shared. Start from the last green
main CI baseline, run the affected checks once with usable host dependencies, and let required
CI cover the complete suite. Repeat only for a new change or a real failure. Do not spend model
calls on repetitive monitoring or make a sandbox/cache problem look like a product regression.

## External inputs still needed

The forge-gate Telegram bot enables phone replies to blocked checkpoints. An external
heartbeat destination can detect a restart before FileVault is unlocked. Neither is evidence
of reliability until exercised; neither blocks the code improvements above.
