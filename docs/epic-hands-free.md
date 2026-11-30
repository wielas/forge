# Epic — hands-free Forge

**Opened 2026-09-24** from the JobApp (`jobapp-second-instance`) and redglass
(`redglass-run-1`, repo `wielas/vault`) runs; revised the same day after a
gap review. This document is the plan and the only progress record: its
*Session plan* table says what is built and what is next. Item ids use track prefixes (`Q`, `FL`,
`MS`, `GW`, `EN`, `PL`, `WL`) so they never collide with audit findings
(`F<n>`) or roadmap chunks (`CHUNK-<n>`).

The [epic history](archive/epic-hands-free-history.md) holds the track descriptions, decisions, finished session notes and closed parking-lot entries.

## Session plan

The critical path runs to run A; items tagged optional stay off it. This table
is the epic's only progress record: a session updates its own row when it
closes.

| Session | Items | Why here | Status | PR |
|---|---|---|---|---|
| S0 | this document; operator: merge it, Q3, remove `builder` | Plan agreed | done — #73 merged 2026-09-25; `builder` is gone (no such profile, `kanban.default_assignee` unset, read 2026-10-26). Q3's last clause, Hermes authenticated against the OpenAI subscription, confirmed by the operator on 2026-10-26 | #73 |
| S1 | Q1, Q2, Q4, FL1 | Decisions recorded; epic discoverable | done | #74 |
| S1b | P1 *(promoted from the parking lot when S2 opened)* | A red baseline on clean `main` weakens every closing comparison to "the same 4" | done | #75 |
| S2 | FL2, FL3, FL7 | Lane as a program; one card per chunk | done | #76 |
| S2b | P6 *(promoted from the parking lot when S3 opened)* | Every bootstrap ended in FATAL on a correct write, so the one signal the operator reads after a deploy had to be ignored | done | #77 |
| S3 | FL4, FL6 *(FL5 and FL8 split out at S3's opening)* | The verifier complete, but only recommending | done | #78 |
| S3b | FL5 *(split from S3)*. **Closed 2026-10-01: met in part — the first three clauses as the probe's verdicts, the last amended on measurement.** The replays were recovered from board snapshots, `gh` and the tier-2 transcripts. Only names and SHAs are committed (`scripts/fixtures/mutation-replays.tsv`), because JobApp and `wielas/vault` are private and this repository is public. The probe is hand-rolled after an evaluation of mutmut and cosmic-ray (FL5). Replayed, the probe's verdict on C21, C17 and the ladder's PR #6 is `survived`, and on PR #6's fix `pass`. It also returns `survived` on all six of redglass's all-3s PRs, mostly on lines no test runs or checks; FL5 holds the triage. So **by the operator's decision the probe ships reporting**. Its verdict goes on every hold, and the verifier *bounces* on it only under `FORGE_MUTATION_PROBE_BOUNCE=1` (`verifier/mutation-probe-bounces-only-behind-its-switch`). As shipped, nothing bounces on the probe; the deferrals are carried in S7's row. Five default cases were added (four offline, one on the installed kernel), plus one opt-in replay case, and each was seen red against its defect. Measured from a linked worktree, `make verify` went from 488 / 0 / 11 to 493 / 0 / 12; the extra skip is the opt-in replay case. Rebased on 2026-10-02 onto `main` @ `64c20f0` (after S5b, S7 and S6c), and re-measured from the main checkout: 509 / 0 / 11 to 514 / 0 / 12, the same five cases and one skip; S6c's `verifier/a-human-chunk-can-be-bounced` still passes through this PR's `prejudge-review.sh`. One discovery: P17. | The mutation probe is what caught JobApp C21; its replays have to be recovered from the boards first, which is its own half of the work | done | #84 |
| S3c | FL8 *(split from S3)* | Nothing bills per token until EN1 configures a cheap implementer, so the cap has nothing to measure before then | planned | |
| S4 | GW6, GW1, GW2 *(GW4 and WL3 split out at S4's opening; P4 and P10(3) folded in)* | Runs become observable: run A is measured by GW6's numbers, and the operator merges it from a phone off GW2's digest | done | #79 |
| S4b | GW4, WL3 *(split from S4)*; P7 triaged with WL3 | Runs start with one command and the graph is visible — convenience, neither changes what run A measures | planned | |
| S5 | PL1–PL4, MS1, MS2's declaration *(MS2's runner and replay split out at S5's opening; PL3's tier-scaled caps deferred to EN4/EN6)* | The new project is planned with the new skills | done | #80 |
| S5b | MS2's runner and its redglass replay *(split from S5; MS2's "failures become chunk cards" moved to S8 at S5b's opening)*. *Done when (**proposed at S5b's opening — the row had none**): `scripts/probe-run.sh <project> GATE-<m>` runs a gate's frozen v1 probe from the project root, with no shell, and keeps three outcomes apart — 0 every case holds, 1 a finding named by case (timeouts included), 2 no verdict; a probe or input the manifest does not hold, and a command that cannot start, get no verdict; v1 has one definition, which both scripts read; the gate card names the command; MS2's replay meets S5's three conditions; every new case is seen red against its defect; and v1 is bumped only if the replay shows it wrong. **Closed 2026-10-01: met.** `scripts/forge_probe.py` holds v1 once, and `acceptance-freeze` imports it; the `probe/` group (16 cases) and `bootstrap/gate-names-its-probe-runner` prove the rest. A case ends when its command exits, its output going to files; the last line names what failed and the commit, and is paste-safe. v1 now refuses a symlink in an input (a freeze bug fix) and expectations that cannot discriminate (a deliberate tightening); no frozen plan changed, so v1 is not bumped. The replay's probe is a synthetic one M4's gate should have carried, committed once by the operator to a private local redglass branch and pinned here by SHA. It flags `f32abeb` (all three adversarial corpora advance; the control advances too) and clears `713f1eb` (5 of 5). Its third condition is met in purpose: each corpus is stored in the newer tree's form and projected onto the tree's own schema, validated clean before the gates run. 28 mutants each reddened their case, as did the old hold text, the two replay trees swapped, and the pre-review pipe-based runner on `a-case-ends-when-its-command-exits`. `make verify` went from 488 / 0 / 11 to 505 / 0 / 11. Two independent reviews found four exit-code or hang defects, two holes in the freeze, and smaller issues; all were fixed before merge, except two additions for S8 (P20). Discoveries: P18, P19, P20.* | Run A's flip criterion counts what the milestone probe finds, so something must execute the probe S5 declares before S7 | done | #83 |
| S6 | Plan the new project — operator-led. *The project is **The Squatfather** (`the-squatfather`), a local AI strength coach for the operator alone. It keeps their training history, notes, goals and weight. Once a week it reviews the week's Garmin Fenix 7 Pro workouts with them and adjusts the plan (progressive overload, new exercises, travel and one-off events), then loads the next week onto the watch. Nutrition and other users are out. It runs on this machine, through Hermes or Claude. It was stamped at `~/dev/the-squatfather` from `templates/python-service` at `78f6f1f`, and its repo is `wielas/Squatfather`, private, so `merge-gate.sh` reports `UNAVAILABLE` and commissioning records `posture: UNGATED`. Done when (**proposed at S6's opening — this row had none**): `plan-check --stage scope` and `--stage architect` are CLEAR, with every verdict backed by a real `spikes/` directory; `roadmap-check` is CLEAR, or the sign-off answers each finding; `acceptance-freeze` writes `contract-freeze.json`; the plan has three milestones, `GATE-M1`–`GATE-M3`, each with a probe holding at least one `realistic` case (records ≥ 2) and one `adversarial` case; and the operator signed off each stage. M3 is tiered `strong` and re-tiered in S12 (operator's call, S6's opening). If S5b bumps the probe to `forge.probe.v2`, these probes are re-declared. Commission and bootstrap are S7's. **Closed 2026-10-01: met.** Scope, architect and roadmap were each signed off by the operator. Read from the runtime at `78f6f1f`: `plan-check` scope CLEAR (6 pass) and architect CLEAR (4 pass), with two spikes, `garmin-lib` proven and `garmin-live` disproven (a 429 on one login attempt); `roadmap-check` CLEAR (14 pass, 0 warn); `acceptance-freeze` 30 contracts, byte-identical to the committed manifest. The plan is 3 milestones and 10 chunks (5 / 3 / 2) against a budget of 3 and 10. The probes hold 2 realistic + 3 adversarial cases (M1), 2 + 2 (M2) and 2 + 1 (M3). There is one root, CHUNK-1. M1's one human chunk, CHUNK-5, has parents, so P13 is promoted to row S6b. `GATE-M1` is also held on a live Garmin spike the operator runs during M1. The plan reaches `main` through Squatfather PR #1.* | Scope → architect with spikes → roadmap, three milestones | done | #81 |
| S6b | P13 *(promoted at S6's close)*. *Done when (**proposed at S6b's opening — neither the row nor P13 had one**): the digest's waiting list skips a `blocked` card whose last block reason is the bootstrap's interactive hold while any parent is not `done` or `archived`, and lists it as before once all are; that reason is one string both scripts source, and what the bootstrap really writes is checked against it; `digest/fixture-message-exact`'s expected text is unchanged; and every new case has been seen red against its defect. **Closed 2026-10-01: met.** Measured first on Hermes 0.21.5 in an isolated `HERMES_HOME`: the hold survives `link`, and `main`'s digest listed the chunk while its only parent was `ready`. Three cases, all red before the fix: `digest/an-interactive-chunk-speaks-only-when-its-parents-are-done` (CHUNK-5's two parents, with four controls), `bootstrap/interactive-hold-is-the-reason-the-digest-skips`, and the opt-in `bootstrap/real-hermes-interactive-chunk-waits-for-its-parents`. Eight mutants each reddened their case. `make verify` went from 486 / 0 / 10 to 488 / 0 / 11; the extra skip is the opt-in case. One discovery, P16.* | M1's human chunk, CHUNK-5, has parents, so without it the digest lists it as waiting on the operator from run A's first day | done | #82 |
| S6c | P16, P21 *(promoted at S7's opening)*. *Done when (**proposed at S7's opening**): a human-tier chunk handed off through `lane-handoff.sh` can be bounced. The kernel records an implementer, so `request-changes` lands the card `ready` on the non-spawnable `forge-operator-handoff`. `bounce.sh` accepts that sentinel as a human chunk's implementer. A bounced human chunk is listed under "waiting on you". Its interactive hold renders decision-first rather than as `other`. Every new case is seen red against its defect, and the human-handoff bounce runs on the installed kernel. **Closed 2026-10-02: met.** `lane-handoff.sh` gives an unassigned card `forge-operator-handoff` before it unblocks it, so the kernel records an implementer. `bounce.sh` accepts the sentinel as a human chunk's implementer and reports "back with the operator". The digest lists a returned human chunk under "waiting on you" (`returned:`), not in flight. `INTERACTIVE_HOLD_REASON` is a decision-first `interactive:` message. Three new cases, and `lane/lane-handoff-is-fail-closed` widened: `verifier/a-human-chunk-can-be-bounced` runs the whole loop on the installed kernel in an isolated `HERMES_HOME`, with the real scripts and the card the bootstrap makes; `digest/an-interactive-hold-is-decision-first`; `digest/a-returned-human-chunk-waits-on-you`. Six mutants, one per fix, each reddened exactly the cases it targets. With the sentinel left off, the real-kernel case fails with P21's own `handoff-integrity` refusal. The opt-in `bootstrap --with-hermes` is 16 / 0 / 0 with the new hold. `make verify` went from 506 / 0 / 11 (`main` @ `5989f1c`) to 509 / 0 / 11. Folded in at the opening: two `docs/archive/run-a.md` defects found by #85's review. One discovery, P23, folded in at the close as a one-line `docs/archive/run-a.md` fix.* | Run A's seeded defect goes through CHUNK-5, the human chunk. Today any verifier bounce of a human chunk strands it as `other: handoff-integrity`, and its hold reads "risk unknown" | done | #86 |
| S6d | P24 *(promoted at run A attempt 1's halt, 2026-10-03)*. *Done when (**proposed at S6d's opening**; clause 1 corrected at the design review: `bounce.sh` is the operator's tool, not the verifier's): (1) under the fence a real worker's terminal carries — built with Hermes's own `delegated_child_subprocess_env`, never by hand — neither the lane's program (`lane.sh`, `lane-handoff.sh`) nor the verifier's (`prejudge-review.sh`) attempts a board mutation, and each exits with a code distinct from "nothing to do" and an envelope naming exactly one lifecycle tool and its arguments; (2) the lane's program takes its inputs only from what the fenced terminal keeps plus explicit arguments whose source the skill names, and so does the verifier's invocation in its SOUL; (3) on the installed kernel, in an isolated `HERMES_HOME`, performing each envelope's call through Hermes's real worker tool handler, in a dispatcher-granted context, lands the lane's hand-off in `review` on `forge-verifier` with the implementer recorded, a verifier fail `ready` on the recorded implementer, a recommend-only pass `blocked` with the decision-first hold, and a human chunk handed off by the operator still bounceable to `forge-operator-handoff`; (4) `metadata-live.sh`, `make metrics` and the merge-watcher still read what run A measures; (5) the `forge-lane` skill's and the verifier SOUL's exit tables match the programs, and `verify` asserts it; (6) every new case is seen red against its defect, including a restored CLI mutation in worker mode and a read of a scrubbed variable. Baseline at the opening (`main` @ `6ab619f`): 515 / 0 / 12. **Closed 2026-10-04: met.** `lane.sh --task` and `prejudge-review.sh --contract-from-card` never write the board. Each prints one compact `forge.lane.v2` / `forge.review.v2` envelope line naming one lifecycle call (`terminate`, with `on_error`), and the driver makes it verbatim (exit 4 routed, 3 substrate, 2 usage; a real run never exits 0). Both run in the background and are read with `process_manage log`, because a foreground call dies at 420 s and a wait keeps 2000 characters. The run id is read off the card. H1: the lane refuses a review claim. H2: the verifier checks the hand-off against the lane's host copy, redaction-consistently, and checks the PR URL. The verdict is a host file under one state root (`scripts/forge-state.sh`), which the merge-watcher reads first. PARK is a `parked N×` line in the hand-off summary. `forge-verifier` ships an identity-only `sdlc-review` shim (P28). ADR-0010 D10.3 and ADR-0019 carry dated amendments. 18 new cases, each running a real program in the fence that Hermes's own `delegated_child_subprocess_env` builds, then making the envelope's call through the real tool registry in an isolated `HERMES_HOME`. Among them, the SOUL's block and the skill's launch line are executed through the installed `terminal`/`process_manage`. 37 mutants in two rounds, all caught. The two that restore a CLI call are seen only by the argv-log cases, and one survivor (R9) was closed with a case. An independent review asked for changes (F1–F6, S1–S9), and all were made. Folded in at the close: P27 (the terminator pin, which now imports the installed toolset and runs by default) and P28. `make verify` went from 515 / 0 / 12 to 531 / 3 / 11 before deploy. The three reds are the live-profile sync checks (`config/soul-in-sync/forge-codex-lane`, `…/forge-verifier`, `config/skill-shim-in-sync/forge-verifier`), which go green when `profiles-bootstrap.sh` runs. The skip that went is `lane/terminators-match-the-substrate`.* | Run A cannot pass a single handoff until the lane and the verifier end their runs through the worker's own tools | done | #87 |
| S7 | **Run A = milestone 1**; FL4's last clause *(deferred from S3: the disagree path under a dispatcher that could really claim the card, which no isolated `HERMES_HOME` can supply)*; GW2's done-when *(deferred from S4: a week of digests read from a phone, which only a live run can supply)*; FL5's precision and its switch *(deferred from S3b; decided below)*. **Closed 2026-11-06: met in part — Run A ran to its end state and its Results are pasted ([`docs/archive/run-a.md`](archive/run-a.md#results)), but the flip criterion is unmet and run B runs in shadow.** CHUNK-1 to CHUNK-5 are merged on green CI at the head each PR merged at, their cards are done, and `GATE-M1` was probed (5 of 5, exit 0, at `f0fd89f`) and is still held. D-1 is recorded as met per the owner's record (the `bounce.sh` console output is not in the evidence pack). S-1 is uncredited and not evidenced, so flip clause 1 is not established; clause 2 is not met under the owner's ruling of 2026-11-06 ("CHUNK-5 counts, CHUNK-2 not"; established on the frozen wording alone); clause 3 holds only vacuously, because the probe found nothing. GW2: met, 2–4 November by owner ruling of 2026-11-06 ("Yes, they were yes."), with the provenance caveats in the Results. FL5's switch: owner ruling of 2026-11-06, "Keep reporting-only" (unset; precision is measured in run B and decided at the M2 checkpoint). The frozen metadata reading is `valid=17 invalid=4 unjudged=0`, exit 1, excepted for closeout by the owner. No owner ruling is outstanding. *Opened 2026-10-02. The protocol is `docs/archive/run-a.md`. This row's first PR registers it before launch, and a second PR adds the results at the end of M1. That departs from "one session, one PR" by **the operator's decision at the opening**: the run spans days, and S6c must see its row on `main`. The protocol is frozen at `RUN_START`, as the launch record's `FORGE_SHA`, so S6c and S3b may still edit it. Preconditions: S6c and S3b (#84, rebased) merge and deploy before `RUN_START`. Decided at the opening, before launch:*<br>*– The seeded defect is S-1, which the operator plants in CHUNK-5. Only the scorer's verdict decides whether it was caught. A gate or merged-tree bounce unrelated to the seed voids the attempt.*<br>*– A reporting mutation probe's "would bounce" is not a bounce. S3b defers two things to this row: the probe's precision, measured from the holds, and the operator's decision on its switch at M1's checkpoint. Both read `docs/archive/run-a.md`'s list of each recommended PR's probe verdict beside the operator's judgement of it.*<br>*– FL4's clause is met by drill D-1 on CHUNK-2, declared in advance and excluded from the flip count.*<br>*– Claude Code and Codex are not frozen; they stay current. Run A records the versions it ran on, and a version that moves mid-run is recorded rather than a stop. That amends* Hold still during the epic*. Hermes alone stays held.*<br>*– `GATE-M1` is not completed in run A.*<br>*Done when (**proposed at S7's opening — the row had none**): `docs/archive/run-a.md` is executed to its end state. CHUNK-1 to CHUNK-5 are merged, each on a green PR, and their cards are done. `GATE-M1` has been probed and is still held. S-1 and D-1 are recorded, and seven digests judged. Its* Results *hold only pasted output, and the flip verdict is recorded clause by clause. Baseline at the opening (`main` @ `affc967`): 505 / 0 / 11.*<br>*Attempt 1 launched 2026-10-03T07:43:39Z and halted the same day at CHUNK-1's handoff: the kernel's descendant fence refused the lane's CLI handoff (P24), and the chunk had re-sorted three frozen probes (P25). Attempt 2 runs after S6d, on board `squatfather-run-a2`, under `docs/archive/run-a.md`'s amendment of 2026-10-03.*<br>*S6d merged on 2026-10-04 and is deployed (runtime = `main` = `bd255a4`, read 2026-10-26). Attempt 2's launch waits on three things: the P25 PR (the template's first-party pin), a docs-only pre-launch amendment, and the hello-forge rehearsal it specifies. That amendment (`docs/archive/run-a.md`, 2026-10-26) is a further S7 PR, besides the registration PR and the results PR at the end, on branch `slice/s7-attempt2-prelaunch-amendment`. It departs from one session, one PR as the registration PR did, because the rehearsal needs a procedure on `main` before anyone can run it. It changes no code and no frozen input: it records the inputs as read on 2026-10-26 (Squatfather `main` `b66be28`; tool versions), the rehearsal's exact procedure and pass check, and the order of attempt 1's cleanup.*<br>*The P25 PR (#88) merged on 2026-10-26 and that amendment (#89) on 2026-10-27, and the rehearsal ran the same day. **Rehearsal 1 failed at R3/R4** on board `hello-rehearsal-a2`: the lane ran Codex, passed `make check`, pushed `46fabde`, and then blocked because `chunk/hello-1-greet` already had MERGED PRs (`lane.sh` 485-507, after the paid run). The amendment's premise, that deleting the stale branch freed the name, was wrong. What it did prove is that S6d's driver tool path works for a block: `kanban_block` returned `ok` / `blocked`, with no fence strings. Run A's CHUNK-1 would have met the same wall, on CLOSED PR #2. One further PR, #90, follows on branch `slice/bootstrap-branch-suffix`: P30 (`board-bootstrap.sh --branch-suffix` and a guard that refuses a branch any PR has used), P31 (the template caps pytest below 9.2, which broke six verify cases on 2026-10-27) and a second docs-only amendment (`docs/archive/run-a.md`, 2026-10-27) that corrects the premise, gives rehearsal 2 its commands on board `hello-rehearsal-a2b` with suffix `a2b`, replaces precondition 8 (the old loop wrote to other boards), and disposes of the dead attempt-1 card. P29 (the digest's "Risk: unknown") is parked until after run A. Launch moves to this PR's merge commit as `FORGE_SHA`; the product stays `b66be28`.*<br>*#90 merged on 2026-10-28 and **rehearsal 2 failed at R3/R4** after it, on board `hello-rehearsal-a2b` (card `t_318f003c`): P30's guard printed `free chunk/hello-1-greet-a2b`, the dispatcher spawned the lane, Codex ran (about 85 s), the lane pushed `093c30c` and opened PR hello-forge#7, and then it blocked at the hand-off, `other: the completion envelope failed its contract — branch: id does not match chunk_id`. `board-bootstrap.sh --hello` named the branch in lower case under the title `CHUNK-HELLO-1:`, and `validate-metadata.py` compares them case-sensitively; the check had been digits-only until 2026-09-01 and the lane that calls it dates from 2026-09-26, so hello never met it. The driver path again worked for a block (`kanban_block` `ok`, 0 fence strings). Not reached: `kanban_request_review` and the verifier. One further PR, on branch `slice/hello-branch-case`: P33 (`--hello` names `chunk/HELLO-1-greet`, with `bootstrap/hello-branch-satisfies-the-envelope-contract` pairing the title and the branch with the validator) and a third docs-only amendment (`docs/archive/run-a.md`, 2026-10-28, amendment 3) that records rehearsal 2, gives its cleanup (R7 arm A) as blocks to run before rehearsal 3, gives rehearsal 3 board `hello-rehearsal-a2c` with suffix `a2c` and replaces R3's `watch` and `tail`, which never exit, with a bounded poll. P29 gains this card as a further instance (rehearsal 1 and `t_da03d07a` are already listed). Launch moves to that PR's merge commit as `FORGE_SHA`; the product stays `b66be28`.*<br>*#91 merged on 2026-10-28. **Rehearsal 3 failed at R4** on board `hello-rehearsal-a2c` (card `t_e6c88a46`, PR hello-forge#8): the lane handed off, and the verifier blocked `env: judge-envelope — claude -p reported an API failure before returning a verdict (is_error=true, api_error_status=401)`. That is the environment, not a defect in the flow, so it has no P-entry: `CLAUDE_CODE_OAUTH_TOKEN` in `~/.hermes/.env` was invalid, and the four profile `.env` files carried an older dead copy that the gateway had backfilled. The operator renewed the token, removed the dead profile lines (backups `.env.bak-dead-token-20261028`) and restarted the gateway. `make preflight` had passed because its token check is presence-only, so amendment 4 adds a stripped-env probe as a precondition. **Rehearsal 4 failed at R3** on board `hello-rehearsal-a2d` (card `t_6e076ae7`, PR hello-forge#9): the lane's envelope named `kanban_request_review` with `reviewer: forge-verifier`, the driver called it with `{summary, metadata, artifacts: []}`, the card went `review` still assigned to the lane, and the dispatcher's next claim was blocked by `lane.sh`'s own `handoff-integrity` guard (**P34**). One further PR, on branch `slice/driver-call-hook`: P34 (each program records the terminal call it names, and a `pre_tool_call` hook in the lane's and the verifier's profile rewrites the driver's call to the record, failing open), P35 (`board-bootstrap.sh` ran `kanban init` before `boards create`, initialising the current board) and a fourth docs-only amendment (`docs/archive/run-a.md`, 2026-10-28, amendment 4) that records rehearsals 3 and 4, adds a token precondition and a hook check, gives rehearsal 4's cleanup (R7 arm A) and gives rehearsal 5 board `hello-rehearsal-a2e` with suffix `a2e`. Launch moves to that PR's merge commit as `FORGE_SHA`; the product stays `b66be28`.*<br>*#92 merged on 2026-10-29 and **rehearsal 5 failed at R4** on board `hello-rehearsal-a2e` (card `t_45b0240f`, PR hello-forge#10): the P34 hook is validated (`R4HOOKOK=1`), R7 was run, the evidence is tagged `run-a-attempt-2/rehearsal-5` at `4b74940`, PR #10 is closed, the board and the card are archived, and `a2e` is spent. The verifier's judge call returned `is_error: true`, "Failed to authenticate: OAuth session expired and could not be refreshed": a routed worker's environment has no `CLAUDE_CODE_OAUTH_TOKEN`, because the dispatcher strips every name the root `.env` defines, and T2 of amendment 4 had called the missing profile line "inherits the root's" (**P36**). One further PR, on branch `slice/claude-p-token-fallback`: P36 (`scripts/claude-token.sh`, which `prejudge-review.sh` sources so that its `claude` carries the root token; four `verifier/` cases; `make preflight` section 12, which builds the worker environment with Hermes' own code) and a fifth docs-only amendment (`docs/archive/run-a.md`, 2026-10-29, amendment 5) that records rehearsal 5, corrects T2, adds the section 12 reading as a precondition and gives rehearsal 6 board `hello-rehearsal-a2f` with suffix `a2f`. Launch moves to that PR's merge commit as `FORGE_SHA`; the product stays `b66be28`.*<br>*#93 merged on 2026-10-29. **Rehearsal 6 PASSED** on board `hello-rehearsal-a2f` (card `t_a52f3935`): hello-forge PR #11 got a hold `merge-pending:`, the judge (opus) approved with 0 findings at $0.4635, `R4HOOKOK=1`, R7 done, the evidence is tagged `run-a-attempt-2/rehearsal-6` at `c4ce8305200a793791a82be350a2df8c0a70e646` and the board is archived; the judge authenticated, which proves PR #93 live. **The first commission of attempt 2 then FAILED** (`~/dev/the-squatfather/.forge/commission-20261029T220942Z.3wRnsR.md`; evidence in `.forge/run-a-attempt-2-commission-1/`): overall FAIL, posture UNGATED, `--with-codex` 563 / 5 / 10. Four of the failures were `config/external-dirs`, because it was run from `~/dev/forge` and not from the runtime checkout (precondition 7 said `~/dev/forge`); one was `substrate/codex-worktree-commit`, a real defect (**P37**): codex-cli 0.164.0 no longer lets a `workspace-write` sandbox write a linked worktree's own gitdir on the strength of a grant for the common dir, and rehearsals 1 to 6 had committed only through an `auto_review` escalation in `~/.codex/config.toml`. Board `squatfather-run-a2` was not created. One further PR, on branch `slice/codex-worktree-gitdir-root`: P37 (`codex-run.sh` grants both roots on the fresh and the resume path, `--print-sandbox-roots`; `quota/` cases and mutants; `make preflight` section 13, a free `codex sandbox` probe; `scripts/codex-rollout-check.py`) and a sixth docs-only amendment (`docs/archive/run-a.md`, 2026-10-30, amendment 6) that records rehearsal 6 and the commission, corrects precondition 7 to run from `~/dev/forge-runtime`, adds section 13 as precondition 12 and gives rehearsal 7 board `hello-rehearsal-a2g` with suffix `a2g` and the rollout check as an extra pass check. Launch moves to that PR's merge commit as `FORGE_SHA` *(superseded by #96 / amendment 8: `FORGE_SHA` is #96's merge commit or a later deployed `main`)*; the product stays `b66be28`.*<br>*#94 merged on 2026-10-30 as `72028ee` and is deployed. One further PR, on branch `slice/codex-approval-never`: P38 (`codex-run.sh` passes `-c approval_policy="never"` on both argv branches, so a sandbox refusal is a failure and not an auto-approved escalation; the paid probe mirrors it; `codex-rollout-check.py --expect-approval`, which rehearsal 7's `R4ROLLOUTOK` now includes; `quota/` cases and mutants) and a seventh docs-only amendment (`docs/archive/run-a.md`, 2026-10-30, amendment 7). Launch moves to that PR's merge commit as `FORGE_SHA` *(superseded by #96 / amendment 8: `FORGE_SHA` is #96's merge commit or a later deployed `main`)*; the product stays `b66be28`.*<br>*#95 merged on 2026-10-30 as `59c0ba1` and is deployed. **Rehearsal 7 PASSED** on board `hello-rehearsal-a2g` (card `t_70dbba8e`, hello-forge PR #12, codex-cli 0.164.0): the preconditions all passed on the deployed `main` (preflight 114 / 2 / 0, `make verify` 588 / 0 / 11 at 7 boards, P11OK, P12OK, T1, T2, H1), the hold read `merge-pending:`, the judge (opus) approved with 0 findings at $0.4320, `R4HOOKOK=1`, and `R4ROLLOUTOK=1` with one rollout, denial 0, escalation 0, guardian_review 0, both writable roots recorded and `approval_policy` recorded as `never`. The lane committed without an escalation for the first time since codex 0.164.0, which proves #94 and #95 live on the fresh `codex exec` path, including that `codex exec` maps two `--add-dir` flags to two writable roots. R7 was done (tag `run-a-attempt-2/rehearsal-7` at `c4ad862`; PR #12 closed; board and card archived); `a2g` is spent and the next suffix is `a2h`. **Not proven:** the `codex exec resume` path's `approval_policy` pin, because the card neither parked nor bounced (see P38). One further PR, on branch `slice/run-a-rehearsal-7-record`, is docs-only: an eighth amendment (`docs/archive/run-a.md`, 2026-10-30, amendment 8) that records rehearsal 7, corrects amendment 7's `make verify` baseline from 586 to 588 (two review-fix cases were added to #95 after that number was written; formula `588 + max(0, N - 7)`), restates `FORGE_SHA` as that PR's merge commit or a later deployed `main`, and fixes the order: deploy, the paid commission from `~/dev/forge-runtime`, T1 to T4 for `t_da03d07a`, then stop for the user's go before Launch.* | Variable: the flow. Codex, recommend-only, the operator merges, one seeded defect | done — met in part | #85 (registration); pre-launch amendment: #89; P25: #88; P30, P31 and amendment 2: #90 (branch `slice/bootstrap-branch-suffix`); P33 and amendment 3: #91 (branch `slice/hello-branch-case`); P34, P35 and amendment 4: #92 (branch `slice/driver-call-hook`); P36 and amendment 5: #93 (branch `slice/claude-p-token-fallback`); P37 and amendment 6: #94 (branch `slice/codex-worktree-gitdir-root`); P38 and amendment 7: #95 (branch `slice/codex-approval-never`); rehearsal 7's record and amendment 8: branch `slice/run-a-rehearsal-7-record`; results and closeout: #103 (branch `slice/s7-results`) |
| S8 | MS4's checkpoint core; MS2's "failures become chunk cards" *(moved from S5b at its opening)*; P20 *(promoted at S8's opening)*. *MS3 and MS5, GW3, and WL1 with the rehearsal on M1 split out at S8's opening, into S8c, S8d and S8e.* *Done when (**proposed at S8's opening**): `scripts/checkpoint.sh <project> --board <slug> --gate GATE-<m> (--rehearse | --apply)` assembles the checkpoint report with every number read from `probe-run.sh`, `metrics.sh` or the gate card, and the model only phrases it (`checkpoint/numbers-are-scripted`); probe 0 passes and proceeds (decision 6), 1 blocks decision-first with accept / redirect / park, 2 is no verdict and never a pass, cost over the estimate blocks, and a gate card with no usable estimate blocks too (`checkpoint/outcomes`); `--rehearse` writes nothing, on a cp-snapshot of a fixture board against a stub that fails on any write verb, and the held gate stays held (`checkpoint/rehearse-writes-nothing`); every outcome fails closed: a pass needs a probe that exited 0, and metrics.sh and the checkpoint must count the same chunks (`checkpoint/skipped-probe-never-passes`, `checkpoint/disagreeing-counts-block`); a product defect yields a chunk-card draft, a probe defect an amendment draft, and an ambiguous finding blocks, all as text (`checkpoint/finding-is-classified`); metrics.sh compares a gate's chunks with its estimate (`metrics/milestone-cost-vs-estimate`); P20: `probe-run.sh --logs` keeps every case's whole output and a case that rewrites its frozen input is named (`probe/logs-dir-keeps-full-output`, `probe/post-run-input-change-is-named`); every new case seen red against its defect and against a mutant. P14 is not decided here: it stays an owner decision.* *Merged 2026-11-05 as #102 (`1b33584`); nothing is deployed. P14 was decided afterwards, on 2026-11-06 (decision 8), and is built later. #102's three parked minors are P41. Observation, 2026-11-06: after #100 and the restored all-boards wrapper, the digest preview is about 15k characters across 4 boards, roughly 4 Telegram messages. It is not a finding. It becomes a parking-lot entry only if the owner later finds it too long.* | The milestone checkpoint is a program whose numbers and outcomes are asserted, and it can be rehearsed without releasing a gate | done — merged (`1b33584`) | #102 |
| S8b | P9, P10(4), P10(5) *(split from S8, parked since S3 as "must close before `FORGE_VERIFIER_MERGE=1`")*. *Done when (**proposed at S8b's opening — the row had none**): the merge-watcher completes a card whose PR was merged at a head the verdict did not approve with both heads and "NOT a verified merge" in its result, once on stdout, in a comment and on the digest's landed line (`verifier/watcher-flags-head-drift`); merge mode refuses, before asking GitHub, a PR whose head is not the verified head, holds the card `merge-pending:` naming both heads (so a hand merge is completed and flagged, `verifier/head-drift-refusal-then-hand-merge-is-flagged`), and does not re-open review (`verifier/merge-mode-refuses-a-head-that-moved`); a `gh pr merge` that lands the squash and exits non-zero is read back from GitHub and takes the rc-4 `merge-pending:` hold (`verifier/merge-nonzero-exit-reads-back`); the hold's own failed write falls back to a `merge-pending:` block the watcher still finds (`verifier/failed-hold-write-keeps-merge-pending-prefix`). Each new case has a mutant that turns it red, and all but the last were also seen red against the unchanged scripts; `verifier/failed-hold-write-keeps-merge-pending-prefix` executes a fallback that already existed, so only its mutant turns it red. **Owner decision 2026-11-05 (P9): flag, and refuse merge mode.** Nothing is deployed; the runtime is frozen for Run A.* | Merge reliability: a merge the verdict did not cover is flagged, never counted as verified | done — merged (`c8c6b04`) | #101 |
| S8c | MS3, MS5 *(split from S8)*: `forge-overseer` on gate cards, exceptions and triage, never per chunk, with usage recorded per invocation; triage and contract amendments with an owner, empty at every checkpoint. *Decisions of 2026-11-06 that land here: the `gate_completions` row of P14 (decision 8); the MS3 spike (the model id is account-gated and unverified, `model-pins.sh` has no overseer pin, usage per invocation has to be read from the Hermes sessions table and not from `hermes usage --json`; read from source, not executed); the MS5/P8 spike (triage exits without a model, so no auxiliary model is needed for promote, fold and close; read from source, not executed) and its anonymised redglass fixture (decision 11); `forge-orchestrator` is not retired here (decision 12; a recommendation, not an owner ruling). #102's parked minors, P41, are in scope when this row opens `checkpoint.sh` to wire the overseer. P40 is triaged at this row's opening, because the checkpoint reads `metrics.sh`.* *Done when (**from the S8c brief; the owner's decisions of 2026-11-06 applied**): `overseer/`: the model is pinned once in `model-pins.sh` and the bootstrap composes it (`overseer/pin-is-sourced`); the SOUL forbids per-chunk work, names the three gate programs through `~/.forge/repo`, only rehearses, never applies and is never spawned on a card (`overseer/soul-is-gate-only`); the bootstrap creates and reads the profile back (`overseer/bootstrap-creates-the-profile`), with a terminal and no `kanban` toolset, since the overseer runs unfenced and its LLM never writes the board (`overseer/profile-has-no-kanban-toolset`; the preflight reads the deployed profile; `profiles-bootstrap.sh` must be re-run on the host); no chunk card, and (decision 13) no live card of any kind, a gate included, is ever assigned to it, the guard comparing names trimmed and lowercased as Hermes does and being called by the board bootstrap, by triage's promote and by the preflight's audit of every live board (`overseer/no-chunk-card-is-ever-assigned`, `overseer/guard-compares-names-as-hermes-does`, `overseer/preflight-asks-the-guard`); `make metrics` shows its usage per invocation from the profile's own Hermes sessions (`overseer/usage-recorded-per-invocation`). `triage/`: close, fold and promote are audited with the action, the actor and the reason, need no model, and every board call carries `--board`; `--apply` names its actor; a title that starts with `-` follows `--`; a fold lands on a live card; no exit touches a gate (by title, or by a milestone-gate reason on a `blocked` or `block_loop_detected` event) or the parent of a live card, and a refusal writes nothing and says that leaving triage is the operator's decision (`triage/exits-are-audited`, `triage/triage-calls-always-carry-board`, `triage/apply-needs-an-explicit-actor`, `triage/promote-and-fold-arguments-are-safe`, `triage/promote-assignee-is-normalised`, `triage/gate-and-parent-cards-are-refused`); a plan empties the anonymised redglass triage board, on a stateful stub and on the installed kernel (`triage/fixture-is-anonymised`, `triage/plan-empties-triage`, `triage/kernel-exits-need-no-model`); an amendment re-freezes through `acceptance-freeze`, updates the contract and writes the decision entry atomically, each step failed for real (`triage/amendment-is-atomic`, `triage/amendment-touches-only-the-contract`). `metrics/gate-completions-row`: a gate completion is its own row and the north star is byte-identical. #102's minors: `checkpoint/passes-only-after-complete`, `checkpoint/gate-moved-before-complete-is-no-verdict`, `checkpoint/rehearse-hash-sees-the-wal`; `checkpoint/completion-is-read-back`: a `complete` that exits 0 while the gate is not done is no pass (the gate is read again from a fresh snapshot); and `checkpoint/unreadable-readback-is-unverified`: when that read cannot be taken (tried twice) the run exits 2 with "completion unverified — check the card", which is neither a pass nor "did NOT pass". Each new case was seen red against the unchanged tree and against 23 mutants (applied by an out-of-tree harness and not itemised here; the PR body (#105) lists the five that re-prove `triage/fixture-is-anonymised`). The review of #105 added eight cases (the ones named above for the guard's names, the gate and parent refusals, the actor, the `--` title and the fold target, the checkpoint read-back and its unreadable twin, and the overseer profile's missing `kanban` toolset); each was red against the unfixed script, and each carries its mutants inside the case. **Closed (in source, not deployed): met.** `make verify` went from 617 passed / 0 failed / 11 skipped to 642 / 0 / 12 (634 / 0 / 12 before the review's eight cases; the one new skip is `config/soul-in-sync/forge-overseer`, which goes green once `profiles-bootstrap.sh` creates the profile on the host); the new groups `overseer` and `triage` are registered in both lists, `--help`, `--list`, CLAUDE.md and the Makefile. Not built: a dispatched overseer's board writes (a worker's terminal is fenced; see P42), so no gate is routed to the overseer and `GATE-*` stays held and unassigned. Whether the pinned model answers on this account is the operator's live check. **Known limitation:** `metrics.sh` attributes a gate completion to the checkpoint by its result text (`LIKE 'checkpoint pass:%'`), so an operator who types that prefix when completing a gate by hand would be counted as the checkpoint; the row measures what the results say, not who ran `complete`.* | The overseer phrases and judges what `checkpoint.sh` computes, and nothing is stranded in triage | done — merged (`33571fe`) | #105 |
| S8d | GW3 *(split from S8)*: replies restricted to the operator's paired chat and allowlisted scripts, one script per decision verb (`accept`, `redirect`, `park`). *Corrected 2026-11-06 by a source spike (GW3): the restriction is `TELEGRAM_ALLOWED_USERS`, not `telegram.allowed_chats`, which filters group chats only. The design is one forge plugin that registers `/accept`, `/redirect` and `/park`, each calling exactly one script. *Corrected 2026-11-09 by a second source read (GW3): the replay ledger is inside each handler, not in `pre_gateway_dispatch`, which is not called on the busy path; the names are single words, because `allow_admin_from` matches the typed name exactly; and a verb sent mid-turn reaches the agent as text. Also lands here (decision 13): the cron `--no-agent` job that runs `checkpoint.sh`.* *Done when (**owner sign-off 2026-11-09**): a forge Hermes plugin registers single-word /accept, /redirect and /park; each handler calls exactly one allowlisted forge script with --board, checks the sender id itself, never raises, and is idempotent on (chat_id, message_id). `make verify SUITES=gateway` proves that an unpaired chat, a malformed command, a replay, an unlisted verb and bad args each exit non-zero with zero board and GitHub writes; that each verb maps to one script; and that a verb arriving mid-turn, which reaches the agent as text, can never become a board write on a gate card. The `gateway` group is registered in both verify.sh group lists (F65). Field notes record the busy-path behaviour and the operator rule '/stop first'.* *Scoped 2026-11-11 (owner decision 14; the signed wording above is kept): "the operator's paired chat" in the done-when is the direct message of the DEDICATED forge-gate bot, bound to the profile `forge-gate` whose toolset is empty. The owner's main Telegram agent keeps its tools, and a verb typed to it is answered `refused: send gate verbs to the forge-gate bot`. The brief's decision 3 (strip tools from the Telegram toolset) is superseded; it applies to forge-gate alone, where there is nothing to strip.* *Closed (in source, not deployed): met.* The plugin, the profile, the three scripts, the cron job and its arming file, the guard and `make preflight` section 14 are built; the group is `gateway/` (28 cases, 99 mutants on copies of the plugin, the scripts, the bootstrap and the SOUL, none applied in place). Each clause of the done-when and the case that proves it: registers `/accept`, `/redirect` and `/park` — `gateway/plugin-registers-three-commands` and, in an isolated `HERMES_HOME`, `gateway/real-hermes-loads-the-plugin-and-routes-only-three-verbs` (the gateway's own lookup finds three names and none of `complete`, `gate-accept`, `gate_accept`; the plugin is per profile: enabled in forge-gate's home it is found there and not in the root's); one script with `--board` — `each-verb-maps-to-one-script`, `every-hermes-kanban-call-carries-board`; checks the sender — `unpaired-chat-refused` (the world is armed `apply` with writes allowed, so a broken check would complete the gate; it includes the paired operator typing to the main bot, the default profile, another profile and a lookalike); never raises — `handler-never-raises`; idempotent — `replay-is-a-noop` (real scripts: a replayed `/park` writes once); unpaired, malformed, replay, unlisted and bad args refused with zero writes — those four cases and `malformed-command-refused`, `unlisted-verb-refused`, `bad-args-refused` (at the handler a refusal is a `refused:` reply and the script never runs, at the script it is exit 1); a mid-turn verb never a board write — the forge-gate profile holds NO tools (`forge-gate-profile-has-no-tools`: the real bootstrap into a scratch root, then Hermes' own resolver), its guard refuses everything but a board read (`guard-forge-gate-blocks-everything`, and `busy-text-never-writes-a-gate` through the real `handle_function_call` with the session bound as a ContextVar and the profile set), and its SOUL says only what is true (`forge-gate-soul-says-what-the-plugin-does`); the host half is `deployed-forge-gate-has-no-tools` and preflight section 14, a skip and WARNs until the operator creates the profile; group registered — `cli/default-suites-names-every-registered-group` (23 groups) and `manifest/list-matches-the-suite`; field notes — `docs/hermes-field-notes.md`, *The paired gateway*. `make verify` went from 642 / 0 / 12 (a contended run read 641 / 1 / 12: `triage/exits-are-audited` failed once beside a second verify and passed alone on pristine `main`) to the counts in the PR. *The first review of the PR found, and this slice fixed:* the realpath mutant was caught on macOS only because `/var` is a symlink (a Linux CI failure); the SQL escaping in `gate-reply.sh` broke on the mini's bash 3.2 for any text with an apostrophe; relative paths were placed against this process's cwd; the arming parse counted newlines; a `/park` during a minutes-long probe could lose to the completion (`checkpoint.sh --before-complete`). *The second review* found a V4A patch grammar the guard's regex missed (the guard now asks Hermes' own parser), the case-insensitive filesystem, and a `/park` that wrote its comment before it disarmed. P43 recorded. | The checkpoint's options become replies; until then only `accept` has a command | done — merged 2026-11-13 (`c14203a`), not deployed. CI on Linux skips `gateway/preflight-asks-the-gateway`'s three Hermes-dependent mutants; the mini runs them. The independent review of the final state found no path that completes a gate without the operator's sender id and an `apply` arming file; its follow-ups are P44 | #106 |
| S8e | *Folded into S9 by decision 17 (2026-11-13).* Was: a docs-only results PR with the checkpoint rehearsal on a held-M1 snapshot, WL1's disposition, and P10(1) and P10(2) | The rehearsal is a launch step, not a PR | folded | |
| S8f | `hermes/board-sync.sh`: the plan is the source of truth and the board its projection. A dry run by default; `--apply` creates, links, edits and unlinks in an order that cannot release a card early, and refuses a release without `--allow-release`. Replaces the manual reconciliation S9's row describes | The lane builds from the card body, a copy made at bootstrap; Squatfather's plan changed twice since, and bootstrap is create-only | done — merged 2026-11-13 (`ab6edfa`), not deployed. A dry run against the Squatfather's live board and its plan at `ac06baf` (read-only; a dry run calls no Hermes verb) names the same 14 steps the manual procedure derived by hand: 3 creates, 6 body updates, 4 links and 1 unlink, with the link before the unlink; it needs `--branch-suffix a2`, the suffix that board was bootstrapped with. A missing gate or hand-built chunk is reported `MANUAL`, not created | #108 |
| S8g | `scripts/merge-authority.sh` with `grant`, `revoke` and `status <board>`: merge mode per board, by an explicit recorded grant, never for a hand-built chunk (decision 15). `FORGE_VERIFIER_MERGE=1` still works for the cases | Merge mode had a switch in code and no way to turn it on for a live verifier, and an environment variable would cover every board at once | done — merged 2026-11-13 (`7ae3ab8`), not deployed. Under a grant only a chunk whose recorded implementer is exactly `forge-codex-lane` is merged; every other value is held. A grant file must be one JSON document naming exactly this board. The independent review found no way to turn merge mode on without a valid grant; its hardening follow-ups are in the merge. The grant is an operator switch, not a security boundary: anything running as the owner's user can write the file, as with the gate's arming file. **Not proven:** merge mode has never run live (`docs/archive/run-b.md`, step 6) | #109 |
| S8h | The digest collapses a board untouched for 14 days or more, with nothing running, to one line in a closing section (`FORGE_DIGEST_DORMANT_DAYS`) | The daily message was 19 KB, most of it boards nobody had touched since July | done — merged 2026-11-13 (`10a6d95`), not deployed. Measured on the host for 2026-11-11: 18,944 bytes before, 15,020 after, because only one board is dormant yet; two others had events on 2026-11-10 (P45) and cross the 14-day line on 2026-11-24 | #107 |
| S8i | `scripts/watchdog.sh` and its LaunchAgent: gateway, cron ticker, digest and `kanban.auto_decompose` checked every 10 minutes outside Hermes, alerts on a change of state, and an optional heartbeat URL for what the host cannot report about itself. `make preflight` FAILs while `kanban.auto_decompose` is not false (P45) | Two silent gateway outages in November, and the kernel's auto-decomposer dispatching work on two old boards on 2026-11-10 | done — merged 2026-11-13 (`3b44701`), not deployed and not installed. Read on the host the same day with `--no-alert`: gateway, ticker and digest OK, `auto_decompose` FAIL. The watchdog reads `config.yaml` itself, because `hermes` is not on launchd's PATH and Hermes may be what is down; the Telegram API host is fixed, so no variable can redirect the bot token. **Not proven:** no alert has been sent for real, and with FileVault on nothing on the host runs after a restart, so only the heartbeat URL reports that | #110 |
| S9 | **Run B = milestone 2**. *Decided 2026-11-06 (decisions 9 and 10): the variable is the overseer plus the milestone checkpoint on the live path (MS3, MS4, GW3), and merge authority stays in shadow. S9 pre-registers one fresh seeded defect in one M2 chunk, and records its tag, SHA and scorer outcome before that chunk runs. **Board reconciliation:** the Squatfather's board does not match its M2 plan, and the operator procedure is drafted outside this repository (`~/forge-evidence/reconciliation/`), with no product content committed. Its findings: MATCH 6, UPDATE 5, CREATE 3 (CHUNK-11, CHUNK-12, CHUNK-13), ANOMALY 2 (stale card bodies on CHUNK-5, which is done, and on CHUNK-8, which is todo). `board-bootstrap.sh` cannot reconcile an existing board (it is create-only and the rollout doc forbids a rebootstrap), so the steps are manual. Ordering hazard: link CHUNK-11 to CHUNK-9 before unlinking GATE-M2 from CHUNK-9, because an `unlink` re-computes readiness for the whole board and would release CHUNK-9 early. Never archive a gate: archived counts as done and releases its children. **Owner decisions on the reconciliation, 2026-11-06, given in a working session:** (1) the Squatfather's 13-chunk plan budget: "Approved". (2) CHUNK-13 and CHUNK-11, flagged high-risk: "Keep them as they are, we'll see how it goes." No reslice. (3) Update CHUNK-8's stale card body to match Squatfather PR #10: "yes". CHUNK-5's stale body stays as it is, because the card is done; that follows the plan's default and is not an owner ruling.* | *Amended 2026-11-13 (decisions 15 to 17), effective at the owner's go: the verifier merges lane-built chunks under a per-board grant (S8g); no seeded defect is required; the board is reconciled with `board-sync.sh` (S8f) instead of the manual procedure above; the checkpoint rehearsal on held M1 is a launch step.* | Variables: merge authority with the verifier, and the overseer and the checkpoint on the live path | complete 2026-11-16: M2 and M3, eight verifier merges, all milestone probes passing; see docs/archive/run-b.md | #128 and recovery record |
| S9a | `scripts/forge.sh`: `forge status [<board>]` (read-only; exit 1 when something waits on the operator) and `forge stop <board>` (revoke and disarm, read back). New `front` group (decision 20) | The operator's surface was a dozen script paths, and stopping a run was two of them | done — merged 2026-11-14 (`c38e2a8`), deployed | #113 |
| S9b | The checkpoint cron fetches and fast-forwards the product checkout before it probes; an unreachable origin, or local commits origin lacks, is said once and not probed (decision 22). `gateway/cron-probes-what-was-merged` | In a hands-free run the verifier merges on GitHub and nothing pulled the local checkout, so `GATE-M2`'s probe would have judged a tree without milestone 2. **`GATE-M2` is not armed until this is deployed** | done — merged 2026-11-14 (`db90a37`), deployed; run once in rehearse against the Squatfather repo | #112 |
| S9c | `docs/state.md` is one page; the 767-line file is `docs/archive/state-2026-11-14.md`, unedited (decision 21, WL6) | Every session paid for the sediment | done — merged 2026-11-14 (`5b5790e`) | #114 |
| S9d | The watchdog probes the verifier's `claude` token for life, not presence: the verifier's own call, at most every 6 hours (30 minutes after a failure), bounded at 90 s; alive, dead and could-not-ask are kept apart and the token never leaves the child's environment (decision 22) | A dead token passed preflight twice in October and stalled every verifier run until a person noticed | done — merged 2026-11-14 (`f9763f9`), deployed; it answered on the host | #115 |
| S9e | `forge rehearse` (the hello-forge smoke test with its cleanup, granting only the board it created and revoking on every exit) and `forge go` (the launch: shows what it will put in force, asks, grants, arms, resumes the cron) (decision 20) | The rehearsal was 60 lines of prose across eight amendments, and the launch three script paths | done — merged 2026-11-14 (`04034da`), deployed. `forge rehearse` then ran live once and passed in 4 min 12 s (`wielas/hello-forge#15`); its cleanup's last read failed on an untracked `.build/` left by a stale lefthook path in hello-forge, repaired on the host, and the rehearsal's own git calls now skip local hooks | #116 |
| S9f | The suite is quick again. `cli/flags-exist` forked a `grep` per documentation line per command pattern (about 214,000 pipelines for 28 matching lines, 344 s on CI); the lines are filtered once first, with an oracle case comparing the fast path with the slow one. Every run ends with seconds per group. CI runs `verify.sh --shard k/3` as three parallel jobs; the partition is computed from `DEFAULT_SUITES` and asserted (`cli/shards-partition-the-default-suites`), `manifest` runs in every shard, and an aggregating job keeps the required check's name `verify` and passes only on `success` | CI was 17.5 minutes per PR, and that set the pace of every session. The plan was cross-validated by an independent review before it was built; its corrections (manifest in every shard, an empty shard is an error, the shard count from `strategy.job-total`, the allow-list aggregator) are in | done — merged 2026-11-14 (`d100114`). The PR's own CI took 4m27s; the `gateway` group (about 250 s) is now the floor. Deferred: splitting `gateway` across shards | #119 |
| S9g | `forge new` (stamp, `git init -b main`, `make setup`, first commit, and with `--github` the repository and its protection), `forge start <dir>` (a re-runnable twelve-rung ladder from "is it a repository" to "the board matches the plan"; the first unmet rung is `NEXT` with its remedy, and the last rung bootstraps the board after showing what starts at once and asking), and `forge go --gate GATE-Mn --ahead` (a later gate armed before its milestone is done, which the cron already supported) (decision 20, WL3) | Starting a product was a page of prose and about ten commands across two documents | done — merged 2026-11-14 (`a612b92`), deployed. On a project already on its board every rung but the board's own warns and the ladder goes on; run read-only on the Squatfather it ends "already on board" with two warnings (P46). **Not proven:** `forge new` and the bootstrapping rung have run only against fixtures | #118 |
| S9h | `scripts/run-watch.sh`: a ten-minute `--no-agent` cron job that sends one block per new hold, landing, stall, idle card or armed gate with no cron job; `forge status`, the digest and it share one `waiting` query, which now says "the worker gave up" for a `gave_up` hold | An unattended run advanced at one human decision a day and could wedge unseen | built, offline-tested, **not installed** (two commands in the operator guide; `make preflight` WARNs until then) | #122 |
| S9i | A Codex attempt (`FORGE_CODEX_MAX_RUN_MIN`, 120) and a quota park (`FORGE_QUOTA_MAX_WAIT`, now 21600) are bounded; both end in an `env:` block that `unblock` resumes | A hung Codex or a weekly window held the host's one worker slot, silently | built, offline-tested, **not seen live** | #123 |
| S9j | A judge usage limit (HTTP 429) is waited out in-process (`FORGE_JUDGE_QUOTA_MAX_WAIT`, 1800) and then held as `env: claude usage limit …` with no "fix it"; Hermes cannot schedule a worker's card (field notes); the checkpoint report quotes the last lines of each failing probe case | Two reviews held three hours for a limit nobody could fix; a probe finding classified blind | built, offline-tested, **not seen live** | |
| S9k | The verifier judges with OpenAI/Codex first, falls back to Claude, and the watchdog treats Claude HTTP 429 as a healthy usage-limit WARN | Owner chose pace over cross-vendor review on 2026-11-15 | built, offline-tested | |
| S9l | #129 detects a silent launchd watchdog once and its return once | A loaded timer missed hours of scheduled runs | deployed; actual notification receipt and scheduling repair unproven | #129 |
| S9m | Recover Slice 2; calendar watchdog schedule supported by a three-minute host experiment; bounded GitHub read retries; immutable review evidence; event-based bounce counts; reconcile M2/M3 evidence | M3 needed an unblock for a transient diff read; repeat holds could enter triage; verdict overwrites hid real bounces | merged and deployed 2026-11-17 at `7b842ec`; all required CI passed after restoring the model-settings block; preflight 145/6/0; calendar LaunchAgent reinstalled and ran healthy at 08:00 without a kick; live rehearsal passed in 3m31s (#25, reverted by #26). Receipts and next steps: docs/handoff-2026-11-17.md | #130 |
| S10 | EN5, EN1, EN2 | Engine groundwork | planned | |
| S11 | EN3 (decides EN8) | Pi vs Hermes-native, on data | planned | |
| S12 | EN4, FL9; cheaper-implementer Run C | M3 has already completed as Run B on the strong lane. Choose a fresh comparable workload only after usage accounting and a second-product proof | superseded 2026-11-16; deferred experiment | |
| S13 | WL2, WL4–WL7, GW5, EN6 | Consolidate, trim, re-document | planned | |
| any | EN7 *(optional)*, EN8 *(conditional)* | Experiments | — | |

## How we run this epic

**Three places, kept apart.**
- `~/dev/forge` — the dev checkout. Slices are built here on `slice/*`
  branches. Nothing live reads it, so a half-finished branch cannot reach a
  running lane.
- `~/dev/forge-runtime` — what every Hermes profile executes (`~/.forge/repo`
  points at it). It changes only by a deliberate deploy after a merge.
- This document — the only status record. Its session table says what is
  done; nothing else does.

**Who does what.** Claude builds in the dev checkout, runs the offline suites,
and opens the PR. The operator merges, deploys, and performs every host
mutation — `hermes config`, profiles, the gateway, launchd — and every live
run. Claude hands those over as exact commands and never runs them itself.
*Amended 2026-11-14 (decision 19): the session also deploys, runs preflight, board sync,
rehearsals and their cleanup on the host, and records them. A merge-authority grant on a
product board and an `apply` arming remain the owner's own commands.*

**One session, one PR.** A session delivers the items in its row and nothing
else. When an item turns out bigger than its row, it is split and the new
piece gets its own row; the PR is never widened. Anything discovered on the
way goes to the parking lot below, with its evidence, and is triaged when the
next session opens.

**Opening a session.**
1. Start from a clean `main`: `git switch main && git pull --ff-only`.
2. Run `make verify` and record the baseline: passed / failed / skipped.
   *Amended 2026-11-13 (decision 18): the baseline is the last green CI run on `main`; run
   locally only the groups the session touches.*
3. Read this document's session table and parking lot, then write the session
   brief: the items, each item's *done when* copied verbatim, what is out of
   scope, which `verify` group proves each item, and any operator step.
4. `git switch -c slice/s<n>-<short-name>`.

**Building.** Test first: add the `verify` case, watch it fail, implement,
watch it pass. Then prove the case can fail: reintroduce the defect, confirm
red, restore. Anything that needs real Hermes runs under an isolated
`HERMES_HOME`, never against a live board or the running gateway. No paid
probes (`WITH_CODEX=1`) unless the brief names them.

**Closing a session.**
1. Run `make validate` and a full `make verify`, and compare with the
   baseline: failed stays 0, passed rises by the new cases, and any rise in
   skipped is explained. A drop in passed is a regression, even when nothing
   fails.
2. Update the session's row in this document (status, PR), and `state.md`
   only where a proven or not-proven claim changed.
3. Open the PR. Its body is the brief plus the before/after counts. CI must
   pass.

**Landing (operator).**
1. Merge, then run `make verify` and `make preflight` on `main` (CLAUDE.md).
2. If the slice changes anything a profile executes, deploy:
   `git -C ~/dev/forge-runtime pull --ff-only`. If profile files changed, also
   run `./hermes/profiles-bootstrap.sh` from the runtime — under bash, never
   zsh. Then run `make preflight` again; a drop in PASS count is the signal.
3. Rollback is `git -C ~/dev/forge-runtime checkout <previous-sha>`, then
   `make preflight`.

**Proving runs are their own sessions,** with a protocol written before the
run starts: the runtime SHA, what is measured, the flip criterion, and the
stop rules. The results section is filled only from pasted output, never from
a model's arithmetic.

**Hold still during the epic.** No Hermes, Codex or Claude Code upgrade
mid-epic except as its own session, using the carried-patch procedure. Never
two new variables in one run. *Amended 2026-10-02 at S7's opening, by the
operator's decision: Claude Code and Codex are kept current, because getting
the newest harness often matters more than holding it still. A proving run
records the versions it ran on, and a version that moves mid-run is recorded
beside its results rather than stopping it. Hermes still holds still: its
update path destroys the carried patch (WL7).*

**Closing a parking-lot entry.** When an entry closes, move it verbatim, with its closing note, to
`docs/archive/epic-hands-free-history.md`; the parking lot holds open entries only.

**Starting a session.** Open a fresh Claude Code session in `~/dev/forge` and
say: *"Run epic session S<n> per docs/epic-hands-free.md, § How we run this
epic."*

## Parking lot

Discoveries made during a session that are not its items. Each carries its
evidence and is triaged when the next session opens: promoted to an item,
folded into an existing one, or closed with a reason.

**P7 (S2 landing, split from P6). The bootstrap records the path it was
invoked from.** *Triaged at S4's opening: **moved to S4b**, with WL3, whose
`forge run` has to reach the runtime the same way.* `skills.external_dirs` is written as `$FORGE_DIR/skills`, where
`FORGE_DIR` is the parent of the script that ran, so the invocation path
decides what every live profile reads. Running it from `~/dev/forge` pointed
all four profiles at the dev checkout; running it from `~/dev/forge-runtime`
writes a form `config/external-dirs` rejects. The one correct form is
**through `~/.forge/repo/hermes/profiles-bootstrap.sh`**, which is what *§ How
we run this epic* means by "from the runtime". Nothing asserts this today: the
live check (`config/external-dirs`, S1b's runtime arm) can only see the result
after the fact, and it skips wholesale without Hermes. Triage: either an
offline case that pins the accepted form, or a refusal in the script itself
when `FORGE_DIR` is not the runtime the `~/.forge/repo` symlink resolves to.
*Open; not fixed in S2b, whose PR is deliberately P6's fix alone.*

**P10 (S3 review). Five edges left open by S3's review fixes.** *Triaged at S4's
opening: (3) is **folded into GW1** and fixed. "Merged but the card did not
complete" is now reported once per hold, decision-first, executed by
`verifier/merge-watcher-reports-once`. (1) and (2) are untouched by S4 and stay
open. (4) and (5) sit in merge mode and stay with P9 in S8.* Each was found
by reading the code and none has been measured. (4) and (5) sit in merge mode,
which is off, so like P9 they must close before `FORGE_VERIFIER_MERGE=1`. (1) `--dry-run` promises that no
board is touched, but a gate-blocked PR routes *before* the dry-run exit. Run
with a live board, it still makes the `request-changes` transition. (2)
`merge-check.sh` prepares the clone once, on the head, before `main` is merged
in. So when `main` changes dependencies, the union can go red for environment
reasons, and that red reads as `check-failed`, a bounce. (3) The merge-watcher's
"merged but the card did not complete" line repeats every sweep. That is the
same noise `merge-watcher-reports-once` removed for a closed PR. (4)
`route_merge` treats any non-zero exit from `gh pr merge` as "nothing merged"
and never reads the state back. If `gh` exits non-zero after the squash has
landed (a failed `--delete-branch`, say), the card is blocked
`other: handoff-integrity`, which the watcher does not sweep. That is the
stranding the `merged-held` path fixed for a failed completion. The cheap fix
is to read the state back on a non-zero exit and take the rc-4 path on
`MERGED`. (5) When the post-merge `merge-pending:` hold itself fails, the
substrate reason is written to start with `merge-pending:` so the watcher can
still find it. No case has executed that fallback.
*(4) and (5) **closed at S8b**: (4) by
`verifier/merge-nonzero-exit-reads-back` (a non-zero exit is read back;
`MERGED` takes rc 4; a definite not-merged answer stays `return 1`; an answer
that cannot be read, after one retry, also takes rc 4, because a hold the
watcher resolves later cannot strand a merge that landed), (5) by
`verifier/failed-hold-write-keeps-merge-pending-prefix`, which executes the
fallback on the real kernel. (1) and (2) are still open.*

**P11 (S4). The `forge-digest` profile no longer has a job.** GW2's digest
runs under `hermes cron --no-agent`, so no model reads the boards or relays the
message. The `forge-digest` SOUL still tells a model to `kanban_list` and
compose the numbers, and the Roles table still lists a "cheap model relaying
script output". Neither was ever scheduled, so nothing runs it today. The
profile, its SOUL and the Roles row should go together, once run A's week of
digests confirms nothing wants a model there. Changing a SOUL is a
`profiles-bootstrap.sh` step, so S4 left it alone. Triage with WL retirement
(S13), or earlier if the operator would rather not keep an idle profile.
*Triaged at S5's opening: **moved to S13**, with WL retirement.*

**P12 (S4). The retro log's generated row has no north-star cell.** GW6 says
`/retro` *and* `make metrics` lead with the north-star numbers. S4 did the
second. `metrics.sh --markdown-row` still emits the nine columns
`docs/retro-metrics.md` defines, and `metrics/markdown-row-has-operator-and-driver-cells`
pins that header. Adding a column is a change to the retro log's format, and
WL5 (S13) retargets `/retro` at these numbers anyway. Until then the retro
reads them from `make metrics`' first section. *Triaged at S5's opening:
**folded into WL5** (S13).*

**P17 (S3b). Two `make verify` runs at once share one lab directory.**
`scripts/verify.sh` sets `LABROOT="$HOME/.forge-verify-lab"`, the `substrate`
group starts `worktree-gitfile` with `rm -rf "$LABROOT"`, and every run's EXIT
trap removes it again. S3b ran its baseline and closing suites in a linked
worktree while S5b ran its own in another, so one run can delete the other's
lab between its `mkdir` and its check, and `substrate/worktree-gitfile` (and
the paid `--with-codex` probes, which use the same path) would fail for a
reason that is not a defect. Found by reading the code; not observed. The fix
is a per-run lab (`mktemp -d` under
`$HOME`, which keeps it out of `/tmp` for the reason the comment gives).
Triage before the epic runs sessions in parallel again.

**P18 (S5b). A probe's `run` can name a driver outside its input, and nothing
freezes it.** `validate_probe` hashes every file under each case's `input`.
The argv is hashed as part of the probe file, but a file it names elsewhere is
not. Running the product itself (`src/...`) is the point. A probe-authored
driver outside the input, though, is code an implementation branch could
change without `--check-base` seeing it. The Squatfather's probes and the
redglass replay both keep their drivers inside the input (`{input}/run.py`), so
nothing is exposed today. Fix shape: `/roadmap` says drivers live under the
input, and `acceptance-freeze` refuses an argv path under `tests/probes/` that
lies outside its own case's input. The same holds for a file named indirectly,
such as a `.DS_Store` read by a script. S5b refuses only an argument that names
one. Triage with the next planning change, before a second project plans.

**P19 (S5b). An expected exit of 1 is also what a crash returns.** The
Squatfather's GATE-M3 case `partial-push-reports-scheduled-and-missing`
expects exit 1. Run against a copy of the plan while opening S5b, before any
code exists, it missed only on stdout, because the `ModuleNotFoundError`
traceback also exited 1. Its stdout substring is what keeps it honest. The replay's driver
avoids this: it keeps 1 for a crash and uses 10, 20, 30 and 40. Fix shape: a
`roadmap-check` warning on an expected exit of 1 or 2 (a crash, argparse's
usage error), or a line in `/roadmap`. Triage with P18. The Squatfather need
not amend anything for run A, since its substring already guards the case.

**P22 (S7 opening). The cron step that `digest.sh` and `merge-watcher.sh`
document cannot be done.** Both headers tell the operator to symlink the script
into `~/.hermes/scripts/` and name the link in `hermes cron create --script`.
Hermes 0.21.5 resolves the path first, and refuses one that resolves outside
that directory, symlinks included (`hermes_cli/cron.py:579-585`, "script
resolves outside …"). The live crons use two wrapper files instead, which
`exec bash "$HOME/.forge/repo/scripts/…" "$@"`, and whose own comments say why.
`digest/cron-symlinks-reach-their-siblings` still asserts the symlink shape.

Nothing is broken today: the wrappers work, and the scripts still find their
siblings through the symlinked `~/.forge/repo`. But an operator following
either header gets a refusal. Triage with the next change to either script.

**P25 (run A, attempt 1). A planned project's frozen probes do not stay
lint-clean as its chunks add modules.** CHUNK-1's PR #2 changed
`tests/probes/m{1,2,3}/run.py`, three files that `contract-freeze.json` hashes.
The edits only re-sort imports.

The cause:
- The project's ruff config selects `I` but names no first-party package, so
  ruff classes a `the_squatfather.*` submodule as first-party only once its file
  exists.
- CHUNK-1 created `domain` and `store`. The frozen probes then failed `I001`,
  `make check` went red, and the lane re-sorted them.
- The verifier's gate (`prejudge.sh` ~624) refuses a changed frozen file, so
  CHUNK-1 would have bounced.
- Every chunk that adds a module hits the same contradiction, CHUNK-5's seeded
  attempt included.

Measured on scratch copies, and reproduced by an independent review, with
`known-first-party = ["the_squatfather"]`:
- the frozen probes lint clean at `388d78d`, with CHUNK-1's code, and with stubs
  for every module the probes and docs name;
- `make check` is green;
- all 30 hashes are intact.

Without the pin, the probes are red in every intermediate state. The product
side is Squatfather PR #3, which must merge before run A's relaunch. Forge's
side is open:
- `templates/python-service/template/pyproject.toml.jinja` pins no first-party
  package, so every Forge-planned project carries the defect.
- `roadmap-check` does not test that frozen files stay lint-clean as the planned
  modules appear.

*Triaged 2026-10-26: split.*
- **Template side, done:** `pyproject.toml.jinja` now pins
  `known-first-party = ["{{ package_name }}"]`, proved by
  `template/first-party-pinned` (`slice/p25-template-first-party-pin`). It
  stamps a project and lints one probe file with no planned module on disk and
  again with them written; a mis-sorted control must still be flagged. Seen red
  against the old template and against the pin deleted from a stamp.
- **Run A does not depend on it.** Squatfather PR #3 carries the product pin,
  and `roadmap-check` reads no lint config. It merges before attempt 2's launch,
  alongside the pre-launch `docs/archive/run-a.md` amendment. No profile executes the
  template, so no profile redeploy is needed.
- **`roadmap-check` testing that frozen files stay lint-clean** as planned
  modules appear: parked, unscheduled. It needs a design that stubs the planned
  modules and runs the linter.

**P26 (S6d). A long lane run costs the driver one turn every 420 seconds.** In
attempt 1, the driver's `process_manage wait` with `timeout: 1800` returned at
420 s ("timed out after 420.0s"). The tool bridge caps a concurrent tool call at
`_DEFAULT_CONCURRENT_TOOL_TIMEOUT_S` (`agent/tool_executor.py:131`). So a
4-hour quota park is about 35 wait turns, and a 2-hour Codex run about 17.

The budget looks safe, but this is read from records, not from a run that hit a
cap:
- The fenced terminal's env carried `HERMES_MAX_ITERATIONS=60`. That is the
  gateway bridging `~/.hermes/config.yaml`.
- The lane session recorded `max_iterations: 500`, which is the default
  (`agent/iteration_budget.py:4`). The lane profile sets no `agent.max_turns`.

Attempt 1's CHUNK-1 used 12 tool calls. Triage when the next session opens.
*Found by S6d's design pass; outside P24.* *S6d's review found the sharp end of the same cap. A **foreground** call dies at
420 s, so the verifier's review program, whose CI wait alone is 600 s, could
never have returned its envelope. A wait also shows only the last 2000
characters of output, which cut off the lane's envelope. Both are fixed in S6d
(review F2, F3): both programs launch in the background and print one compact
envelope line, which the driver reads with `process_manage log`. The turn
budget itself stays parked.*

**P29 (run A attempt 2, rehearsal 1). The digest renders every block it has no
class for as "Risk: unknown".** `scripts/digest.sh` takes the class from the text
before the first `:` of a card's last block reason (line 196). A prefix that
`class_decision` does not know falls to `other` (lines 201-204), and `other`'s
risk line is "unknown — the card holds until someone looks"
(`scripts/decision-message.sh` 107-110). Verified by running `class_decision`:
`handoff-integrity` and `some-new-thing` are unknown, `other` and `env` are known.

Where it bites:
- The lane and the verifier write their substrate faults as `other: handoff-integrity — …`
  (`lane.sh` 267 and 630; `prejudge-review.sh` 348, 754, 765, 1312, 1351). Those
  take the `other` class by their literal prefix, not through the fall-through,
  and so do rehearsal 1's block, `other: chunk/hello-1-greet already has a MERGED
  PR …` (`lane.sh` 485-507), and the dead attempt-1 card `t_da03d07a`, whose
  reason begins `other: handoff of … did not land`. A bare `handoff-integrity: …`,
  or any prefix a later program invents, takes the fall-through instead.
- Either way the operator reads "Risk: unknown" about a card whose cause is
  known and specific: a branch whose name GitHub has spent, or a hand-off the
  kernel refused. Run on a copy of attempt 1's board on 2026-10-27, the digest
  printed exactly that for `t_da03d07a`.
- The stop rules treat `other: handoff-integrity` as a stop, but nothing in the
  digest's text says so.
- **A further instance (2026-10-28, rehearsal 2).** Card `t_318f003c` blocked with
  `other: the completion envelope failed its contract — branch: id does not match
  chunk_id` (`lane.sh` 585). It takes the `other` class by its literal prefix and so
  renders as "Risk: unknown — the card holds until someone looks", about a cause that
  was known and specific (P33). The digest still renders it this way: P33 fixed the
  cause, not the table.

**Parked, with the fix after run A.** No code changes during the run (*No deploy
to `~/dev/forge-runtime`*). Shape of the fix: a class for each `other:` reason a
program emits on purpose, so the table answers for it, and a check that compares
the table with the reasons the programs write, in both directions, as
`decision_classes` already does for the contract's registry. Unscheduled.

**P39 (S7 recovery). The root metadata sweep reports the `forge-prejudge`
producer as missing.** `docs/archive/run-a.md` cites this entry from its *Tool versions*
judgement and its recovery record without it having existed here. At the root
checkpoint, and again at the end of M1, `metadata-live` returned exit 1, with
`valid=17 invalid=4 unjudged=0` and one more line: `missing
producer=forge-prejudge: no post-cutoff completed or review_requested run`.
`docs/archive/run-a.md` calls that producer obsolete. The owner allowed that one exception, for
the root and end-of-M1 readings, and nothing wider: another missing producer, an
invalid row or an unjudged row remains a stop. It is a bounded exception and not
a pass. It is separate from the four invalid rows, which are the bootstrap's own
operator holds of 31 October (CHUNK-5 and GATE-M1 to M3); the owner covered
those by a bounded historical exception on 2026-11-04, and #98 (merged) repairs
the reading for the future. Open: whether the sweep should stop expecting a
producer that no flow runs. No slice owns it. Triage it when the next session
opens.

**P43 (S8d). Hermes and forge read `HERMES_KANBAN_HOME` differently.** Hermes' `kanban_home()` is the root
(`kanban_db.py:399-407`), and a named board is `<root>/kanban/boards/<slug>/kanban.db`. Forge's `checkpoint.sh`,
`metrics.sh`, `digest.sh`, `triage.sh`, `commission.sh`, `metadata-live.sh` and now `gate-reply.sh` read
`${HERMES_KANBAN_HOME:-$HERMES_HOME/kanban}/boards/<slug>/kanban.db`, one level up. The two agree only while the
variable is unset, which is the live state (`~/.hermes/.env` does not set it). Every fixture that sets it sets it
for forge's scripts and not for Hermes, so `make verify` cannot see the difference. If a host ever exports it,
every forge script reads a board Hermes does not write. Not fixed here: it touches seven scripts and their
fixtures, and nothing is exposed while it is unset. Evidence: the two lines above, read, and
`gateway/*` building its worlds without the variable.

**P44 (S8d review, 2026-11-13). Follow-ups from the independent review of #106; none blocked the merge.** (1) Hermes' built-in `/kanban complete <card>` still runs on the forge-gate bot and ignores arming. Only the verified operator can type it, but restricting forge-gate to `accept`, `redirect`, `park` and `stop` is cheap; check first that plugin verbs still pass the slash-access check. (2) `checkpoint.sh`'s message says "your paired Telegram chat" without naming the forge-gate bot. (3) `gate-accept.sh` takes no lock: if the cron completes the gate first, `/accept` replies "refused" although the gate is done; nothing is written twice. (4) The main-agent tripwire matches only `kanban` in terminal text, so it does not see `checkpoint.sh --apply` or a write to the arming file; it is documented as a convenience and not a boundary. (5) The replay ledger never expires and is keyed on chat and message id, so a recreated bot could replay early ids. *Open; (1) and (2) after the live smoke test.*

**P46 (found 2026-11-14 by `forge start`). `plan-check --stage architect` accepts `proven` only with a spike directory.** The
Squatfather's `docs/feasibility.md` row "Model port and privacy guard" reads `proven` with spike `none`: it was proven by
building CHUNK-5, after which the row was updated, and the checker reports `FAIL rows`. Either the checker learns a second
kind of evidence (a merged chunk named in the row) or the row's verdict vocabulary gains one. The same run shows
`roadmap-check` WARN `spec-budget` for CHUNK-5's contract (6,020 bytes against 6,000), on a chunk that is done. Neither
blocks a running board (`forge start` warns); both would stop a new one. Not triaged.

## Open questions

1. ~~Merge method: squash with branch deletion, and `worktree-sweep` after each
   merge?~~ **Settled in FL1: yes to all three** — ADR-0019 D19.6, which also
   records why each part is load-bearing (the revert path depends on the
   squash).
2. Do Codex and Hermes's OpenAI OAuth draw on the same quota? Run B measures.
3. Roadmap authorship: revisit after run B whether the overseer drafts it and
   the operator approves through the gateway.
4. A second project template (web / TypeScript, with a JS mutation tool) —
   after run C, if the next creative project needs one.

`~/dev/forge-tutorials` rung 4 (prejudge + judge) is not written yet and would
teach the flow this epic retires; hold it until run B.
