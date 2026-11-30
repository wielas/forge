# Hands-free epic history

## Why

Forge was meant to be a "dream and do" tool: scope an idea interactively, then
let the machine build it. After two near-complete runs it is the opposite — the
unattended path costs more operator attention than doing the work by hand.

Lane compute was **2.4 h** on JobApp and **~8 h** on redglass, but the runs
spanned **8 and 20 days**. Every chunk needs at least one human round trip —
`/judge`, merge, then unblock the dependent child — so throughput equals the
operator's availability. Redglass CHUNK-15–19, driven interactively, merged
five chunks in about a day.

| Baseline | JobApp | redglass |
|---|---|---|
| Cards per chunk | 28 / 15 = 1.9 | 70 / 20 = 3.5 |
| Operator actions on the board per chunk (`make metrics`) | 42 / 15 = 2.8 | 37 / 20 = 1.9 |
| …plus, per chunk, a `/judge` session and a merge | yes | yes |
| Chunks merged without the operator | 0 % | 0 % |
| Lane-chunk PR open → merge, median (tail) | 3.4 h (30 h) | ~5 h (23 h; one judge card waited 334 h) |
| Chunks routed to a human by the roadmap | 7 / 16 | 8 / 20 |
| Tier-1 bounces | 0 of 6 chunks | 0 of 9 chunks |
| Chunks where tier-2 caught a real defect | 3 of 5 | 0 of 9 * |

\* Several redglass tier-2 cards were closed without a real `/judge` run
("merged", "Approved", CHUNK-8 "merged out of band") — the operator was
already skipping the step.

Two findings shape the design:

- **Neither tier caught the biggest defect.** The redglass CHUNK-15.0 probe
  found the core gates fail-open (demand cleared by another country's evidence;
  economics "moderate" with 15/16 inputs assumed; risk passing with safety
  unknown) in code that scored 3s at both tiers. The advancing fixtures held
  exactly one claim. Per-chunk scoring cannot see system-level wrongness.
- **What caught JobApp's defects was execution, not taste.** C21's bounce was
  two mutation-proven blockers; C17's finding was a provably dead predicate.
  An agent that runs things did that, and that can be automated.

The evidence ledger is the appendix at the end of this file.

## Decisions — 2026-09-24

1. **A verifier pass merges — eventually.** The deterministic gate plus an
   unattended verifier that *executes* (mutation probe of the frozen
   scenarios, `make check` on the merged tree) is enough to merge; the
   operator is not a per-chunk step, and the milestone probe is the backstop.
   The verifier runs **recommend-only** until the mutation probe and the
   milestone probe exist and a shadow run meets the flip criterion below.
2. **The operator's attention goes through the Hermes gateway** — a milestone
   checkpoint and a daily digest that say plainly what was done, and replies
   that act on the board.
3. **Retire what the runs disproved** — child judge/fix cards, the tier-1
   `claude -p` scorer once the verifier supersedes it, `start-chunk`/`end-chunk`
   as separate ceremonies, and `verify` cases that guard retired machinery.
4. **Scope, architect and roadmap stay interactive.** Architect becomes a
   *practical* stage: it spikes what can be done, how, and with what effort,
   and the plan adjusts on the spot when something turns out cheap or very
   expensive. Roadmap stays with the operator because it sets the contract
   every chunk is verified against; revisit after run B.
5. **The proving vehicle is a new small Python project.** Its three milestones
   are the three proving runs, one new variable each. Python because the
   template, gates and mutation tooling exist for it — any other stack would
   put a second template on the critical path.
6. **A passing milestone proceeds on its own.** The checkpoint informs; `park`
   or `redirect` stops or steers the run. A failed probe or a cost overrun
   against the architect's estimate waits for the operator.
   *Amended 2026-11-05 at S8's opening, by the owner's decision: when the probe
   exits 0 the checkpoint auto-passes and proceeds, as written here, rather
   than waiting for an explicit `accept`. A rehearsal still uses a mode that
   releases nothing, because GATE-M1 is held for run A. S8 also settled the
   case this decision left open: a gate card with no usable estimate cannot
   show its cost within one, so it blocks like an overrun (`checkpoint/outcomes`).*
7. **Hermes stays the orchestrator; the implementer is swappable.** The
   overseer drives on the OpenAI subscription through Hermes's native OAuth.
   Which harness implements the cheap and local tiers — Pi or Hermes-native —
   is decided on measured data (EN3), not now.

*Owner decisions, 2026-11-06, given in a working session at S8's close and
numbered on from the seven above. 8 to 11 are rulings. 12 is not.*

8. **Gate completions are counted apart (P14).** A `complete` the checkpoint
   makes on a gate is counted in its own `gate_completions` row in
   `make metrics`. The north-star row "operator actions per merged chunk" is
   unchanged, so run B stays comparable with run A's baseline. Implemented in
   S8c or a later slice, with a `metrics/` case, not in S8.
9. **Run B's one new variable is the overseer plus the milestone checkpoint on
   the live path** (MS3, MS4, GW3). Merge authority stays in shadow, because the
   flip criterion was not met.
10. **S9 pre-registers one fresh seeded defect, in one M2 chunk.** Its evidence
    trail (seed tag, SHA, scorer outcome) is recorded before the chunk runs,
    so that a later flip's clause 1 can be met. Run A's S-1 had none of the
    three.
11. **The MS5/P8 triage fixture is an anonymised subset of redglass's triage
    cards.** Real shapes and reasons; titles, bodies and paths replaced.
    `wielas/forge` is public and redglass is not.
12. **Not a ruling: `forge-orchestrator` retires with WL4.** This is the S8
    brief's recommendation, carried forward. MS3's overseer absorbs the routing
    role, but the profile is anchored in `preflight.sh`, `set-model.sh` and
    `verify.sh`, so retiring it earlier would blind those checks (F65). WL4 is
    where its retirement and the edits to those three land together.

*Owner decision, 2026-11-09, given in a working session at S8c's close and
numbered on from the twelve above. 13 is a ruling.*

13. **P42 is resolved as option 2: the overseer is never a dispatched worker.**
    `checkpoint.sh` runs from a cron `--no-agent` script. That script is not
    fenced: Hermes 0.21.5 builds its environment with `build_subprocess_env`
    (`cron/scheduler_script.py:371`), and the fence is lineage-based, set through
    `HERMES_DELEGATED_CHILD_CONTEXT` (`agent/delegation_context.py:102-164`,
    `hermes_cli/kanban.py:207-232`). The merge-watcher already completes cards
    from the same place (`merge-watcher.sh:235`). The GW3 verbs run from S8d's
    gateway plugin, whose handlers run in-process with the gateway's environment
    (`run_inbound.py:1060-1072`) and are not fenced either. The overseer LLM
    proposes only and never writes the board. The envelope pattern stays for a
    worker's own card transition (the lane, the verifier) and goes no further.
    Wiring `checkpoint.sh` into a cron `--no-agent` job lands in S8d. Read from
    source, not executed.


*Owner decision, 2026-11-11, given in a working session during S8d's review and numbered on from the thirteen above. 14 is a ruling.*

14. **The paired gateway is a DEDICATED Telegram bot, bound to a new profile `forge-gate` whose toolset is empty.** The owner's
    main Telegram agent KEEPS its terminal, code_execution, cronjob and file tools. This supersedes the S8d brief's decision 3
    (strip `terminal`, `code_execution`, and after the review `cronjob`, from `platform_toolsets.telegram`), which now applies to
    `forge-gate` alone, where there is nothing to strip. The gate verbs `/accept`, `/redirect` and `/park` run only on the
    forge-gate bot's direct message from `FORGE_OPERATOR_TELEGRAM_ID`; typed to any other bot they are answered `refused:
    send gate verbs to the forge-gate bot` and nothing runs. **The arming file is an operator switch, not a security boundary:**
    any agent running as the owner's user with a shell or a file tool (the main Telegram agent, a Claude Code session) can write
    it, and so can anything that can write `~/.local/bin/hermes`, `~/.hermes/hermes-agent/**` or `~/Library/LaunchAgents`.
    What the dedicated bot guarantees is narrower and true: a gate verb that reaches an agent as text is only ever read by an
    agent that has no tool to act on it.

*Direction set 2026-11-13, in a session to which the owner handed the roadmap ("where to take the
forge", "even if it takes modifications to the roadmap"). Numbered on from the fourteen above. 15
changes an owner ruling (decision 9), so it takes effect only at the owner's go for S9. 16 to 18 are
in force.*

15. **Run B is the first hands-free run: the verifier merges lane-built chunks.** This supersedes
    decision 9's "merge authority stays in shadow" and retires the flip criterion as the test for
    it. The basis is run A's own Results. On the four lane-built chunks the operator merged
    everything the verifier recommended and disagreed with nothing (D-1 was a declared drill), and
    the verifier bounced CHUNK-4 itself before recommending it. The criterion failed on S-1's
    missing evidence trail and on the operator editing their own hand-built chunk after the
    verdict. Neither is a verifier miss, and a second shadow milestone would measure the same
    thing while every north-star row stays at its baseline. What stands behind the authority: CI
    green and the deterministic gate before any verdict; the merged-tree check; S8b's refusal of a
    head the verdict did not cover and its merge read-back; the milestone probe at the gate; and a
    per-board grant that one command revokes (S8g). Hand-built chunks stay the operator's to merge.
    **Stop rule:** the first merged PR the owner would have bounced revokes the grant and is
    recorded in run B's results. Run B therefore carries two variables (merge authority, and the
    overseer plus checkpoint on the live path). That is a knowing departure from "one new variable
    per run": the merges act per chunk and the checkpoint acts once at the milestone's end, so the
    record keeps their effects apart.
16. **Decision 10's seeded defect is not a launch prerequisite.** It existed to meet flip clause 1,
    which decision 15 retires, and M2 has no hand-built chunk to plant it in. The mutation probe
    keeps reporting, and its precision is still read at the M2 checkpoint.
17. **S8e is folded into S9's launch sheet.** The checkpoint rehearsal on held M1 is a launch step
    whose output goes into run B's record; it is not a PR of its own. WL1 is unchanged: the
    `claude -p` scorer stays until run B's record shows what the verifier decided beside it.
    P10(1) and P10(2) stay open; neither affects merge safety (P10(2) can cause a false bounce).
18. **Lighter sessions.** CI runs the whole suite on every PR and is a required check, so a
    session runs the `verify` groups it touches and leaves the full run to CI, at its opening and
    at its close. A new case is seen red once against its defect; a mutant count is not a
    done-when. An independent review is required for a change that can write a board, a gate or a
    merge, and is otherwise at the session's discretion. Unchanged: never `make verify` in the
    runtime, and `make preflight` after every deploy.

*Direction set 2026-11-14, in a session to which the owner again handed the roadmap and the way of
working ("take the handoff lightly", "especially the rules how to work"). Numbered on from the
eighteen above. All four are in force.*

19. **The session that builds also operates the host, up to the two switches.** Deploys, preflight,
    board sync, cron setup, rehearsals and their cleanup are run by the session, on the host, and
    recorded. Granting merge authority on a product board and arming a gate `apply` stay the
    owner's own commands. This supersedes "Claude hands those over as exact commands and never
    runs them itself" (*How we run this epic*). The basis is the cost of the old rule: run A's
    seven rehearsals each took an operator round trip of a day, and on 2026-11-14 the eighth ran
    inside a session in four minutes, start to merged.
20. **The operator's surface is one command, `forge`.** WL3 is pulled forward from S4b and S13:
    `status` and `stop` first (S9a), then `go` and `rehearse`. A prose ritual on the operator's
    side becomes a subcommand, as the lane's did (ADR-0010). `forge rehearse` replaces the R0 to
    R7 procedure in `docs/run-a.md`'s amendments and is run after every deploy and tool upgrade:
    seven rehearsals found five defects that several hundred offline cases had not.
21. **Short docs now.** WL6 is pulled forward: `docs/state.md` is one page and its history is
    archived unedited (S9c). A session's comprehension cost was most of its budget.
22. **A hands-free run is walked end to end before it is armed.** Reading the flow for what a
    person used to do by hand found, before launch, that nothing fast-forwards the product
    checkout the checkpoint probes (S9b). The same walk is owed for the restart and
    dead-token cases (`docs/state.md`, *Known gaps*).

23. **Takeover direction, 2026-11-16.** The owner delegated task selection, roadmap changes and
    Terra/Luna orchestration to the implementing session. This session bundles the related run-recovery
    fixes, merges through required CI and deploys them. It closes the already-delivered final M3 gate
    through the normal checkpoint; the graph has no children of that gate. No new product milestone
    or experiment is released. Affected local checks plus required full CI replace repeated whole-suite
    passes for this slice. The next priorities are `docs/path-to-utility.md`, not the old engine rows.

## Principles

Every item below follows from these; a new item that breaks one needs an ADR.

- **Scripts run protocols; models make judgements.** Board writes, handoffs,
  merges and quota parking are programs (ADR-0010, extended to the lane). The
  CHUNK-8 storm was a cheap model making board calls.
- **Numbers come from scripts, never from a model.** Digests and checkpoints
  may phrase, never compute — Forge once published a bounce rate of 0.00 for a
  run with 12 bounces.
- **Verification executes.** Read-and-score never bounced anything in these
  runs; mutation, merged-tree checks and probes did the catching.
- **One card per chunk, one message per decision.** No decision, no message.
- **Scarcity order:** operator attention, then OpenAI quota, then dollars.
- **Authority moves to the machine only after its safeguard exists and has
  been measured.** One new variable per run.

## Roles

| Role | Who | Runs on | When |
|---|---|---|---|
| Operator | you | — | scope, architect, roadmap (interactive); milestone checkpoints; exceptions |
| Planner | Claude Code, interactive | Claude subscription | `/scope`, `/architect` (with spikes), `/roadmap` |
| Overseer | `forge-overseer` (Hermes) | GPT-6-Astra, OpenAI OAuth | milestone gates, exceptions, triage, contract amendments — never per chunk |
| Lane | `forge-codex-lane` driving `scripts/lane.sh` | cheapest driver model | per chunk |
| Implementer | Codex, Pi or Hermes-native, by tier | cheap: OpenRouter · strong: Codex (OpenAI) · local: 128 k model | per chunk |
| Verifier | `forge-verifier` (today's `forge-prejudge`) | cheapest driver + deterministic tools | per chunk |
| Digest | `forge-digest` | cheap model relaying script output | daily |

Codex and the overseer may draw on the same OpenAI quota — unverified; run B
measures it. If they do, the cheap tier becomes the default implementer and
Codex the escalation tier (EN4).

## North-star metrics

`/retro` and `make metrics` lead with these (GW6). Targets are proposals.
Baselines are JobApp / redglass; *derived* values are arithmetic over measured
counts — recompute them rather than trusting this table.

| Metric | Baseline | Target |
|---|---|---|
| Operator actions per merged chunk (board + one merge each; judge sessions not counted) | ≥ 3.8 / ≥ 2.9 *(derived)* | ≤ 0.3 |
| Chunks merged without the operator | 0 % / 0 % | ≥ 80 % |
| Lane-chunk PR open → merge, median | 3.4 h / ~5 h | < 1 h |
| Cards per chunk | 1.9 / 3.5 *(derived)* | 1 plus one gate card per milestone |
| Human-implemented chunks | 7 / 16 and 8 / 20 | ≤ 1 per milestone, by exception |
| Defects the milestone probe catches before the operator does | n/a | tracked |
| Architect estimate vs actual cost, per milestone | n/a | tracked |

## Target flow

```
/scope → /architect (spikes, effort ledger) → /roadmap      interactive
        │  milestones, each closed by a gate card carrying a whole-system probe
        ▼
forge run <project>                                          one command
        ▼
chunk card ─ lane.sh ─► PR ─ handoff ─► forge-verifier         (same card)
   ▲                                      │ gate · merged-tree check · mutation probe
   └── reopen / request_changes ◄─────────┤ fail (budget 2, then exception)
                                          ├ pass, merge mode ──► merge ─► done ─► children promote
                                          └ pass, recommend ───► blocked (needs_input)
                                                operator merges ─► merge-watcher ─► done
milestone chunks done ─► gate card: probe ─► overseer ─► checkpoint
      probe pass ─► gate done ─► next milestone starts  (reply park / redirect to stop or steer)
      probe fail or cost overrun ─► gate blocked ─► waits for the operator
daily ─► metrics script ─► forge-digest ─► Telegram: landed · in flight · waiting on you · spend
```

Hermes 0.21.5 supplies the mechanism: same-card review (`request-review`,
`request-changes`, `reopen-review`) routes changes back to the original
implementer, and `_parents_satisfied` releases a child only when its parent is
`done` or `archived`, so holding a card short of `done` until merge gates its
children natively. ADR-0007 named switching to `review-required` as its own
fallback if child cards proved unreliable; the CHUNK-8 card storm and C20's
respawn-guard trap are that proof. The recommend-only state machine was
probed on an isolated board (appendix).

---

## Track Q — quick fixes

**Q1. Codex's plain-text usage limit is a usage limit.** redglass CHUNK-6 and
CHUNK-8 got "You've hit your usage limit … try again at 11:55 AM" with no
`rate_limits` object; `quota-window.py` returned `unknown no-rate-limit-data`,
`codex-run.sh` exited 4 ("not a usage limit"), and the lane improvised a ~3 h
heartbeat wait. *Done when* a `quota/` fixture of that event parks with the
parsed reset time.

**Q2. Skills cite rubrics through `~/.forge/rubrics/`.**
`skills/judge/SKILL.md:18` and `skills/end-chunk/SKILL.md:46` use bare
`rubrics/…`, which resolves against the project cwd; redglass's closing
session concluded the rubrics did not exist. *Done when* `verify` rejects a
bare `rubrics/` path in any skill body, as it already does for `scripts/`.
**Settled in S1:** the form is `~/.forge/rubrics/`, not `~/.forge/repo/rubrics/`
as first written here. `install.sh` symlinks both, and the shorter one is
already what `forge-lane` §7, the three SOULs, `prejudge-review.sh` and the
control-arm fixture use; a second spelling of one directory is the drift this
item exists to stop.

**Q3. Operator setup** *(operator actions)*. Remove the unused `builder`
profile: it holds the same `TELEGRAM_BOT_TOKEN` as `default`, so the gateway
serves only `default` and every forge profile's bot is silent. It is also the
gateway's `kanban.default_assignee`, so that setting goes with it. No open
card on any board is assigned to it (checked 2026-09-25), and Forge
references it only in comments. Then authenticate Hermes against the OpenAI
subscription. *Done when* `hermes gateway status` shows no conflict and a
Hermes profile can call the overseer model.

**Q4. The epic is where a fresh session looks.** Link this file from
`docs/state.md`'s next-action section and from the `CLAUDE.md` router, keeping
the `docs/` group green.

## Track FL — flow

**FL1. ADR-0019: one card per chunk, same-card review, the verifier merges.**
*(Written in S1:* `docs/adr/0019-one-card-per-chunk-same-card-review.md`. *It is
a decision, so it has no* done when *and adds no proven claim to* `state.md`.*)*
Supersedes ADR-0007 D7.1–D7.3; changes ADR-0008's *mechanism* (native parent
gating) but not its rule (children build on merged parents). Records the
backtest and the new risk: a machine approval can reach `main`. Mitigations:
execution-based verification, the milestone probe, a revert path, and branch
protection **where it exists** — both product repos so far are private on a
free plan (`merge-gate.sh` exit 5), where `gh pr merge` will merge a red PR
and the verifier is the only gate. Defines recommend-only, merge mode and the
flip criterion.

**FL2. The lane is a program.** `forge-lane`'s remaining prose sections
(read card, parent check, implement, push, hand off) become `scripts/lane.sh`;
the SOUL shrinks to "run it, terminate on its exit code" (ADR-0010's pattern,
proven on prejudge). §1a's parent-merged check is deleted — native gating makes
it unreachable. The driver can then run on the cheapest model with almost no
skills (feeds EN5). *Why:* the driver made 1,166 tool calls over 28 sessions,
and its free-form board calls produced the CHUNK-8 storm. *Done when* the lane
cases pass, and the checks that anchor on `forge-lane` §3/§5's literal
`~/.forge/repo` call style (`verify.sh`, `preflight.sh`) are re-anchored on
`lane.sh` — confirmed by comparing PASS/skip counts before and after, since a
lost anchor turns into a skip, not a failure (CLAUDE.md).

**FL3. Same-card handoff and bounce re-entry.** `scripts/lane-handoff.sh`
moves the card to `review` (`hermes kanban request-review <task> --reviewer
forge-verifier --summary … --metadata …`); no model creates cards. On a bounce
the lane re-enters the same worktree, branch and PR with the verifier's reasons,
and **resumes the implementer's own session** — cached context and its earlier
exploration are reused instead of re-read. The handoff script is
harness-agnostic, so human-tier chunks finished in Claude Code or Pi end the
same way (redglass left three such cards open). *Done when* one bounce round
trip runs on fixtures and the `failing-prereq` block class (7 blocks in these
runs) cannot occur.

**FL4. `forge-verifier` v1 — gate, merged-tree check, recommend-only.**
Rename `forge-prejudge` rather than add a profile. Keep `prejudge.sh`'s
deterministic stage, including `ci-state`, which the verifier must enforce
itself because an ungated repo will not. Execute in a **separate temporary
worktree** from the PR head — merging `origin/main` into the card's own
worktree would dirty the tree the implementer resumes on a bounce — then run
`make check`. Outcomes:
- fail → `request-changes` with actionable reasons;
- pass, recommend-only → `block --kind needs_input` with a decision-first
  message (GW1); the operator merges on GitHub, and a **merge-watcher** cron
  completes cards whose PR merged (`complete` accepts `blocked → done`);
- operator disagrees → `forge bounce <task> "<reason>"`: `unblock` then
  `reopen-review` back-to-back, re-checking the end state because a dispatcher
  tick can land between the two;
- pass, merge mode → `gh pr merge --squash`, then complete *(since S3's
  review: if the merge lands and the completion does not, the card is held
  `merge-pending:` and the merge-watcher completes it)*.

~~Same-kind re-blocks route to triage at `BLOCK_RECURRENCE_LIMIT=2`, so a chunk
gets at most two operator disagreements before it becomes an exception.~~
**Amended in S3, on measurement:** that route strands the chunk. A card in
`triage` refuses `complete`, `complete --force`, `promote` and `unblock`, and its
one CLI exit (`specify`) calls an auxiliary model and returns the card to an
*implementer*, never to `done` — so a merged PR whose card reached triage can
never be completed and its children never release (ADR-0019's dated correction).
The verifier therefore never re-blocks with the last block's kind, and the budget
is counted by the script from `changes_requested` events. *Why:* redglass PR #9's
union with post-CHUNK-8 `main` failed 5 tests neither branch failed alone.
*Done when* fixture-proven, including a red-CI PR on an `UNAVAILABLE` repo that
must not merge, and the disagree path under a live dispatcher.

*S3's status against that done-when: met, except the last clause, which is met
**in part**. The red-CI PR is executed with merge mode ON. The disagree path is
executed on the real kernel, and `bounce.sh`'s own event stream proves it parks on
the non-spawnable sentinel before it unblocks. What a fixture cannot supply is a
dispatcher that could actually claim the card: in an isolated `HERMES_HOME` no
profile is on disk, so nothing is spawnable, and the control — the same window
without the park — leaves the card in exactly the same place. The remaining clause
therefore rides run A, and is carried in **S7's row** — the session table is this
epic's only progress record, so a deferral that lives in prose is a deferral the
next session will not see.*

**FL5. `forge-verifier` v2 — the mutation probe.** Mutate implementation lines
inside the diff's hunks (evaluate `mutmut` / `cosmic-ray` before writing one)
within a time budget; surviving mutants become deterministic, actionable
bounce reasons (file, line, the mutation, what no test detected). *Why:* JobApp
C21, C17, and C23's check that could not fail (#41 → #44). *Done when*
recorded replays of C21 and C17 bounce, an assertion-free PR in the style of
the July ladder's `t_624586d7` bounces, and redglass's all-3s PRs pass.

*Evaluated at S3b, before writing one (a spike, measured on ladder-forge PR #6
and redglass PRs #34 and #38).* **cosmic-ray 8.7** cannot see PR #6 at all:
it has no string, call or return operator, so it generated no mutant for the
line. It also edits the source in place (a killed run left a mutant in the
tree) and ran #38 in 544 s. **mutmut 3.8** saw PR #6 and was the fastest (66 s
on #38), because it runs only the tests that cover each mutant, in parallel.
But it has no line filter — scoping to the diff needs a wrapper that maps
generated functions back to lines and relies on an abort trick to generate
without running — it copies `src/` and `tests/` into a 40 MB `mutants/` tree
that tests reading other directories cannot run in, it would be one more
pinned tool injected into the product's environment, and it reports a mutant
no test covers as "no tests" rather than as a survivor. Under the spike's
recommended wrapper, which skips those, that drops exactly C21's blocker (see
below). So the probe is **hand-rolled** (`scripts/mutation-probe.py`, standard
library only): native line scoping, a
per-line verdict, a breadth-first budget, and it mutates in place in the
disposable clone the merged-tree check already prepared, so every data file
the tests read is present. What it gives up, measured: speed (the whole suite
per mutant, sequentially — JobApp C21 took 300 s), and mutmut's
`continue`/`break`, argument-removal and string-method operators.

*S3b's status against that done-when: met in part, and amended (2026-10-01,
on measurement and by the operator's decision at S3b's close).* The rule was
fixed before any replay ran: a changed implementation line on which every
mutant survived is a line no test observes. In the bullets below, "bounces"
means the probe's verdict is `survived`. The verifier acts on that verdict only
under the switch described after them. Replayed from the operator's local
clones at the recorded SHAs (`verifier/mutation-probe-replays-the-recorded-prs`,
opt-in):
- **C21 bounces**, on 17 lines that include the lines behind tier 2's first
  blocker: config reads that no test even executes.
- **C17 bounces**, on 9 untested lines, but **not on tier 2's line**. Its
  disabled-path message is pinned elsewhere by a prefix, which a deletion trips,
  so the line is observed. How *strongly* it is
  observed is a question for a reader, not this rule.
- **The ladder's PR #6 bounces** on `label.py:6`, and its fixed head passes.
  The gate's F14 floor already blocks that literal shape; the probe also sees
  the variant the floor cannot (`verifier/mutation-probe-finds-unobserved-lines`).
- **redglass's all-3s PRs do not pass: all six bounce**, on 98 lines.
  - 12 are decorator flags whose change nothing can observe — noise.
  - 18 are output identifiers that no test pins — minor.
  - The rest are lines no test runs or checks. Among them are 24 validation
    lines in chunk 8 that no test runs, a branch condition in chunk 11 that
    nothing decides, and the chunk-5 clause tier 2 itself flagged as not
    load-bearing. That is the fail-open class CHUNK-15.0 later exposed.

No per-line rule that bounces C21 can pass these PRs, because C21's blocker
lines are never executed either. So the last clause is amended: redglass's PRs
replay to what was measured, with this triage, rather than to `pass`. And
because a bounce is live even while approvals only recommend, **the probe ships
reporting.** Its verdict and its lines go on every hold, never on the
implementer's card, and it bounces only under the operator's
`FORGE_MUTATION_PROBE_BOUNCE=1` (`verifier/mutation-probe-bounces-only-behind-its-switch`).
Run A measures its precision from those holds, and switching it on is the
operator's call at M1's checkpoint (carried in S7's row). So the first three
clauses are met as the probe's verdicts, the verifier bounces on them only once
switched on, and the redglass clause is not met but amended to what was
measured.

**FL6. Bounce budget → exception.** Two bounce rounds, then one decision-first
exception to the operator. *Done when* (**proposed in S3 — this item had no
done-when**) two `request-changes` rounds on one card are followed by a
**completable** decision-first block rather than a third bounce, executed on the
real kernel, and the count is **windowed**: only the rounds since the last
operator decision (`unblocked` / `review_reopened`) count, so a chunk the
operator deliberately sends back gets its budget again instead of re-tripping the
exception on its first bounce. Escalating to a stronger implementer instead
arrives with EN4 — Hermes `set-model` changes the lane *driver's* model, not the
implementer's, so tier escalation needs EN1's implementer config first.

**FL7. The blast-radius audit ignores sibling lanes.** JobApp C11 blocked on a
sibling's branch-tracking entry in `.git/config`; redglass CHUNK-9 blocked
because a sibling `git pull` moved `main`. *Done when* fixtures of both pass
clean and the existing positive cases still fire.

**FL8. Spend caps per board** *(moved off S3 in S3 — row S3c, beside EN1/EN4)*.
An OpenRouter dollar cap and a card-creation rate limit per parent; exceeding
either parks the board and sends one message. FL2 removes the storm's cause; this
bounds the next unknown one once cheap implementers bill per token — which is
EN1's configuration and EN4's ladder. Run A implements on Codex against the
OpenAI subscription, so until then there is no per-token spend to cap, and a cap
on a number nothing produces is an unmeasured guard.

**FL9. Quota parking without a waiting worker.** Hermes `schedule` parks a card
until `unblock` — it has no timer, and `scheduled_at` is not on the CLI. The
lane schedules with the parsed reset time in metadata; a `hermes cron` waker
unblocks due cards; past a threshold, the card re-routes to the cheap tier
(EN4). Until then Q1 plus ADR-0016's in-lane park covers runs A and B.

## Track MS — milestones and the overseer

**MS1. Milestones are gate cards.** `graph.json` gains one gate node per
milestone: its parents are that milestone's chunks, and the next milestone's
chunks depend on it — so milestone gating is native too. This is a contract
change, not an addition: `acceptance-freeze.sh`, `roadmap-check.sh` (every id
matches a chunk file) and `board-bootstrap.sh` (single root, atomic parents)
all assume every node is a chunk with a frozen feature. The gate's assignee
must be a real profile, or the card strands silently. *Done when* the
`roadmap/` and `bootstrap/` groups cover gate nodes.
*S5: met. A gate is `GATE-<milestone>` in `graph.json`, with
`docs/chunks/GATE-<milestone>.md` carrying Milestone, Probe, Estimate and Lane.
`board-bootstrap.sh` creates it **held for the operator**, the way it creates an
interactive chunk: blocked, unassigned, and without the lane skill, worktree or
branch. Its reason is decision-first, through the one formatter, and the digest
stays silent about it until every chunk it closes is done. The gate is refused
before any board exists if it is parentless or routed anywhere but
`claude-interactive`. No profile runs a gate card yet, so "a real profile" is
S5b's (the probe runner) and S8's (the overseer). Metrics count a gate as a
card, never as a chunk. Cases: `roadmap/gates-*`, `bootstrap/gate-*`,
`bootstrap/next-milestone-waits-for-the-gate`,
`bootstrap/a-misrouted-gate-is-refused-before-any-board`,
`metrics/a-gate-is-a-card-not-a-chunk`,
`digest/a-gate-speaks-only-when-its-milestone-is-done`. The opt-in
`bootstrap/real-hermes-gate-holds-the-next-milestone` is the real kernel.*

**MS2. The milestone probe runs on the gate card.** Realistic multi-record
fixtures plus adversarial input mutations that must be rejected, declared at
roadmap time (PL3) and executed when the gate card starts. Failures become
chunk cards. *Why:* redglass CHUNK-15.0. *Done when* a replay on redglass's
pre-CHUNK-15 tree flags the fail-open gates.
*S5 built the declaration only. It is `tests/probes/gate_<milestone>.json`,
`forge.probe.v1`. Each case carries a name, a kind (`realistic`, with `records`
≥ 2, or `adversarial`), an `input` under `tests/probes/`, a `run` argv naming
`{input}`, and an `expect` of `exit` plus an optional `stdout` substring.
`acceptance-freeze` validates it and hashes it, with every input file, into
`contract-freeze.json`, so `--check-base` refuses an implementation branch
that weakens the probe (`roadmap/probe-*`,
`roadmap/a-weakened-probe-is-refused-at-review`). **The runner and the replay
are row S5b.** If S5b finds the format wrong, it bumps the schema to
`forge.probe.v2` rather than editing v1 under plans already frozen against it.
The replay must meet three conditions:
- It must not vendor `wielas/vault`, which is private, into this public repo.
  It reads a local checkout, read-only, through `git archive`, and skips when
  that checkout is absent.
- It must be two-sided: the pre-CHUNK-15 tree flags, and a post-CHUNK-16 tree
  clears.
- Its adversarial inputs must be valid under the *old* schema, so that a flag
  is a wrong verdict rather than a load error.*

*S5b: met. `scripts/probe-run.sh <project> GATE-<milestone>` runs a gate's
frozen probe. Each case runs from the project root, with no shell, and ends
when its command exits. Its exit code and stdout are then compared.
- A case that misses either, or times out, is a finding (exit 1).
- A probe or input that the manifest does not hold, an invalid probe, a
  command that cannot start, or an error in the runner itself gets no verdict
  (exit 2).

The last line is the gate card's result. It names the failed cases and the
commit the run was on, and it is safe to paste inside double quotes. The gate
card's hold names the command. It is a script the operator runs; a profile
that runs gate cards is still S8's.*

*v1 is defined once, in `scripts/forge_probe.py`, which `acceptance-freeze`
also imports. Its shape is unchanged, but two things it accepted are now
refused, at freeze time and at run time:
- **A symlink in an input.** This is a freeze bug fix: a linked directory was
  never walked, so its bytes were not hashed and `--check-base` could not see
  them change.
- **Values that cannot discriminate or cannot reach `exec`.** This is a
  deliberate tightening: an empty `stdout` (every output contains it), an exit
  outside 0–255, a string a JSON escape left unencodable, and a `run` that
  names `.DS_Store`, which the freeze ignores.

Neither changes a plan already frozen. The Squatfather's re-freeze is
byte-identical and `--check-base` accepts it. The redglass replay's probe
still validates. So v1 is not bumped.*

*The replay is `probe/redglass-replay-*`. Its probe is the one M4's gate should
have carried, written after the fact. It holds synthetic corpora, a driver and
their generator. The operator committed it once to a private local redglass
branch, `forge/gate-m4-probe`, and this repo pins that commit by SHA and holds
only the harness. On `f32abeb` the old gates advance all three adversarial
corpora, while a sound corpus advances too:
- demand is cleared by evidence it should not count;
- economics is rated `moderate` with almost every input assumed;
- risk passes while safety is unknown.

The old tree also stops the second realistic corpus, a sound one with one
unrelated weak claim (a fail-closed defect CHUNK-16 fixed too). On `713f1eb`
all five cases hold. The third condition is met in its purpose, not its
letter. Each corpus is stored in the newer tree's form. The driver
projects it onto the tree's own schema and validates it clean before the
gates run, so every flag is a wrong verdict, never a load error. The demand
flag rests partly on a link that only the newer schema has: the old tree
counts evidence the newer one scopes out, which is the defect as this epic
first described it. "Failures
become chunk cards" moved to S8, with MS4: which failure is a defect and which
is a probe bug is the checkpoint's judgement.*

**MS3. `forge-overseer` on GPT-6-Astra.** Invoked by gate cards, exceptions
and triage — never per chunk. Absorbs `forge-orchestrator`'s routing role.
Quota use recorded per invocation.
*Spike, 2026-11-06, read from Hermes 0.21.5 source and not executed:*
- *The model id `gpt-6-astra` on provider `openai-codex` is account-gated, and
  its availability to this account is unverified.*
- *`model-pins.sh` has no overseer pin.*
- *`hermes usage --json` gives percent windows only. Per-invocation tokens and
  cost live in the Hermes sessions table. `metrics.sh` reads that table, but
  only joined to chunk runs, so an invocation with no chunk is not seen today.*
- *`forge-orchestrator` is not retired here (decision 12, WL4; a recommendation, not an owner ruling).*

*S8c: met in source, not deployed. `hermes/profiles/forge-overseer.SOUL.md` is identity: it forbids
per-chunk work and names three programs through `~/.forge/repo` (`checkpoint.sh`, `triage.sh`,
`amend-contract.sh`), only in rehearsal: it never runs `--apply`, is never spawned on a card and calls no
kanban tool (decision 13), and its profile enforces that: it carries `terminal,memory,skills` and no `kanban`
toolset, because the overseer runs unfenced and Hermes lets the profile's toolset decide whether
`kanban_create` / `_comment` / `_complete` / `_unblock` exist outside a dispatched worker
(`overseer/profile-has-no-kanban-toolset`; the preflight reads the deployed profile and FAILs on `kanban`, or on
an unset list, which reads back as `hermes-cli` and carries every kanban tool). **Operator step:** re-run
`profiles-bootstrap.sh` from the runtime, which rewrites each profile's `config.yaml`; a profile created before
this change still has `kanban` until it is run, and `make preflight` says so. `scripts/model-pins.sh` pins `FORGE_PIN_OVERSEER` and
`FORGE_PIN_OVERSEER_PROVIDER` (`openai-codex`); `profiles-bootstrap.sh` writes and reads back both for
this profile only. No chunk card is ever its card, and, by decision 13, no live card of any kind:
`scripts/overseer-guard.sh` refuses it as a lane, in a graph and on a live board (any card not done or
archived that is assigned to it, a gate included, and any chunk-shaped card it holds or has a run on),
comparing names trimmed and lowercased as Hermes does, and `board-bootstrap.sh`, triage's promote and
the preflight call it. Its usage is `overseer_usage` in `make metrics`, one row per Hermes session in
its own profile. Cases: `overseer/*`. `forge-orchestrator` is not retired: that stays with WL4. Whether the pinned model
answers on this account is unverified and is the operator's check (`make preflight` with `--probe`).
**Not built, by design:** a dispatched overseer's board writes. A worker's terminal is fenced, so `--apply` of the
checkpoint and of triage are run by the operator or an unfenced session, and decision 13 (2026-11-09) rules
that the overseer is never a worker (P42).*

**MS4. The milestone checkpoint.** On the gate card, after the probe: delivered
vs FRs, the probe result, cost against the architect's estimate, batched
follow-ups, the next milestone. Numbers from scripts; the overseer phrases and
judges. On a pass the overseer completes the gate and the next milestone
starts (decision 6); `park` or `redirect <text>` stops or steers it. On a
failed probe or a cost overrun the gate blocks with a decision-first message
and waits for `accept`, `redirect <text>` or `park`. Before run B, it runs once
against M1's finished milestone, so run B does not introduce it untested.

*S8d: the replies exist (GW3) and the checkpoint runs from `scripts/checkpoint-cron.sh`, a cron `--no-agent` job
that looks only at an armed gate. On a pass with the gate armed `apply`, that job completes it (decision 6); with
no arming file nothing runs.*

**MS5. Triage and contract amendments have an owner.** Thirteen redglass
`CARD?` items sit stranded in triage, and a verifier finding like CHUNK-8's
"fix the contract, not the PR" has no path today. The overseer promotes,
folds or closes each follow-up (`hermes kanban specify`/`decompose` where they
fit) and may amend a chunk contract — re-freezing acceptance and recording a
decision entry — shown at the checkpoint. *Done when* triage is empty at every
checkpoint.
*Spike, 2026-11-06, read from Hermes 0.21.5 source and not executed (P8):* triage
exits without a model. `close` is archive. `fold` is a comment, then archive.
`promote` is a re-create as `todo`, then archive of the original, because
`promote` itself refuses triage cards (`kanban_db.py:3576`). Only `specify` and
`decompose` need an auxiliary model, so the overseer's promote, fold and close
need none. *Fixture (decision 11, 2026-11-06): an anonymised subset of
redglass's triage cards, with their real shapes and reasons and replaced titles,
bodies and paths.*

*S8c: met in source, not deployed. `scripts/triage.sh` closes, folds or promotes each card with an audit
comment naming the action, the actor and the reason, and a `plan` fails unless triage is empty
afterwards. `--apply` has no default actor (it must be named, or an operator's write would be counted
as the overseer's), and no exit may touch a gate card (by a title that begins `gate-` in any spelling, or by
a `milestone-gate` reason on a `blocked` or `block_loop_detected` event) or the parent of a live card, because
archiving either releases the cards behind it: such a card is refused, with nothing written. The refusal
says what is true of a gate in triage, which is that nothing here can finish it (the kernel's `complete`
takes only running, ready, blocked or review cards, `unblock` only blocked or scheduled ones, and the
checkpoint needs the gate blocked), so leaving triage is an operator decision; the kernel's one route out is
`hermes kanban specify <card>`, which has an auxiliary model rewrite the card and lands it in `todo`, and
triage never runs it. A promote passes its title after `--`,
and a fold target must be live (not done, archived or in triage). `scripts/amend-contract.sh` changes a frozen contract, its freeze (the real
`acceptance-freeze`) and the decision log together or not at all. Cases: `triage/*`. Two deviations from
the wording above, both on the evidence: **promote lands `ready` (`todo` only when a parent is open)**,
because the kernel offers no way to create a parentless `todo`, and it is created unassigned; and the
exits are plain board verbs, not `specify`/`decompose`, which need an auxiliary model (P8). "Empty at
every checkpoint" is a procedure, not an outcome: the checkpoint still reports the follow-ups waiting in
triage and does not block on them, because the S8 outcome table is the owner's. The Hermes card body of
an amended chunk is not updated by `amend-contract.sh` (it changes the product repository only).*

## Track GW — gateway and legibility

**GW1. One decision-first message format.** Every human-facing card or
message: what happened (one line), what it means, the one decision needed or
"none", risk, the one reply. No decision, no message. *Why:* judge card
`t_7ad8d58e` is gate jargon, then a spot-check concluding "not a defect",
then "Run /judge, then merge or bounce."
*Done when* (**proposed in S4 — this item had none**) one formatter,
`scripts/decision-message.sh`, renders every message the machine sends the
operator: the verifier's holds and exception, the merge-watcher's findings,
and the digest's waiting-on-you entries. Every block class the contract
registers has a decision entry there. The merge-watcher's stdout carries only
decisions. *S4: met, executed by `digest/every-block-class-has-a-decision`,
`digest/one-formatter` and the `verifier` group's watcher cases. A lane block
stays one `<class>: <reason>` line, because other programs parse it; the digest
expands it from the class table. A completed merge is no longer a watcher
message: the operator made it, and the digest reports it under* landed.

**GW2. The daily digest, wired.** `forge-digest` has existed since July and was
never scheduled. A script computes the content — landed (PR links), in flight,
waiting on you, spend — and the profile relays it via `hermes cron` to
Telegram. *Done when* a week of digests lets the operator tell a run's state
from a phone.
*S4: `scripts/digest.sh` is built and its whole message is fixture-exact
(`digest/`). The done-when needs a live week, so it is carried in **S7's row**.
**Decided in S4, departing from the Roles table:** no profile relays the
digest. It runs as `hermes cron … --no-agent --script`, and its stdout is the
message, as with the merge-watcher. A relaying model can still restate a
number, and "numbers come from scripts, never from a model" leaves it nothing
else to do (P11).* *Read-only against the live host, 2026-09-26: the first
message would be 12 KB (275 lines), because six dormant boards still hold 29
cards waiting on the operator. Redglass alone has 15, 13 of them in triage.
Hermes's Telegram sender chunks at 4096 UTF-16 units
(`tools/send_message_senders.py`). That was read in the source, not executed,
so a long digest arrives as several messages rather than failing. Archiving
finished boards before the cron is wired is the operator's call.*

**GW3. Replies act through allowlisted scripts** — accept/redirect/park a
milestone, merge or bounce in recommend-only mode, switch the implementer,
retry a card. Commands are accepted only from the operator's paired chat
(`telegram.allowed_chats` is empty today). `docs/state.md` still lists the
Telegram approval flow as unproven.

*Premise corrected, 2026-11-06, by a spike that read Hermes 0.21.5 source and executed
nothing.* `telegram.allowed_chats` is not the gate this item assumed.
- `telegram.allowed_chats` filters group chats only. A direct message is never
  filtered by it (hermes `adapter.py:5775`), so filling it in does not pair a direct message.
- The pairing gate is `TELEGRAM_ALLOWED_USERS`. An unauthorised direct message
  is ignored (`authz_mixin.py:697-730`).
- An inbound message reaches code without an LLM only as a slash command:
  `quick_commands` of type `exec` (static, no arguments), or a plugin's
  `register_command` handler, which receives the arguments
  (`run_inbound.py:1004-1077`). Any text that is not a slash command goes to an
  agent. `redirect <text>` needs its text, so it needs the plugin form.
- `pre_gateway_dispatch` sees the `message_id` before authorisation. *Corrected
  2026-11-09: it is not called on the busy path, so the replay ledger belongs inside
  the handler (below).*
- Minimal design: one forge plugin that registers `/accept`, `/redirect` and
  `/park`, each calling exactly one script.

*Source-read findings, 2026-11-09, closing the two questions that were open. Read in
the installed Hermes 0.21.5 at `~/.hermes/hermes-agent`, not executed.*
- `allow_admin_from` applies to plugin commands: plugin names count as known gateway
  commands (`hermes_cli/commands.py:405-411`), so the slash-access check runs
  (`gateway/run_inbound.py:822-826` to `_check_slash_access`, `gateway/run_busy.py:1081`,
  policy `gateway/slash_access.py:31-60`), but it matches the typed name exactly. A hyphenated
  name typed in Telegram's underscore form skips it, so the commands take single-word
  names.
- A plugin command sent while an agent turn is busy does not run. It interrupts the
  turn and reaches the LLM as text (`hermes_cli/commands.py:425-438`,
  `gateway/run_busy.py:767`, `gateway/run_turn.py:3895`).
- `pre_gateway_dispatch` sees `message_id` and can veto with `{"action": "skip"}`
  (`gateway/run_inbound.py:67-99,226`), but it is not called on the busy path
  (`gateway/run_busy.py:788`). The replay ledger therefore belongs inside the handler,
  keyed on `(chat_id, message_id)`, with the message id read from
  `HERMES_SESSION_MESSAGE_ID` (`gateway/run.py:4282-4299`).
- A handler exception falls through to skill rewrite and the agent
  (`gateway/run_inbound.py:1077-1079`), so a handler must never raise.
- A handler is `fn(raw_args) -> str | None`, and the returned string is the reply.
- The environments of a cron `--no-agent` script and of `quick_commands` strip
  `GH_TOKEN` and `GITHUB_TOKEN` (`tools/environments/local_env_policy.py:287`).

Decision 13 puts these verbs in the plugin's handlers and `checkpoint.sh` in a cron
`--no-agent` job; neither is a dispatched worker, so neither is fenced.
S8d's row carries the corrected done-when.

*S8d: met in source, not deployed. Owner decisions of 2026-11-09 applied: (1) three scripts with explicit
`<board> <GATE-id>` arguments, (2) redirect and park write an audit comment and a host marker, and no automation
acts on redirect text, (4) `/accept` honours arming. **Decision 3 was superseded on 2026-11-11 (decision 14): the paired
chat is the DM of a DEDICATED bot, bound to the new profile `forge-gate` whose toolset is empty, and the owner's main
Telegram agent keeps its tools.*** `hermes/plugins/forge-gateway/` registers `/accept`, `/redirect` and `/park` from a
constant three-entry table. Each handler checks the sender itself (platform telegram, a direct message, user id and chat
id both `FORGE_OPERATOR_TELEGRAM_ID` from `~/.hermes/.env`; an unset id, or a `*` in `TELEGRAM_ALLOWED_USERS` or
`GATEWAY_ALLOWED_USERS`, or an allow-all flag, in the profile's own scope or the process's, refuses everything) and then the
session's PROFILE: only `forge-gate` runs a verb, and the paired operator who sends one to any other bot is answered `refused:
send gate verbs to the forge-gate bot`. It creates `<state>/gateway/ledger/<chat>-<message>.json` `O_EXCL` before the script
runs so a replay returns the first reply and writes nothing, runs exactly one of `scripts/gate-accept.sh`, `gate-redirect.sh`,
`gate-park.sh` through `~/.forge/repo` with `--board` (25 s, and a timeout kills the whole process group and says the
outcome is unknown), and never raises. The scripts share `scripts/gate-reply.sh` and each makes one write: `accept` is
`complete` with result `accepted: <why>` (never `checkpoint pass:`), and needs the gate `blocked`, a block the cron reported
for the gate's CURRENT hold (the id of its last `blocked` event), and an arming file reading exactly `mode=apply`;
`redirect` and `park` are `operator` comments (`redirect: …`, `parked: …`), `redirect` needing the reported block and any
valid arming and `park` only a blocked gate. Each records its decision on the host and disarms the gate BEFORE it writes the
comment, so a still-armed check made in between already sees the decision. A malformed arming file (a third line, CRLF, a
symlink, a mis-spelt mode, a missing final newline) reads as not armed. `scripts/checkpoint-cron.sh` is the cron `--no-agent`
job (decision 13): it looks only at gates with an arming file (`scripts/checkpoint-arm.sh arm|disarm|list|still-armed`;
`apply` needs `--confirm-release`), is silent while a chunk is open, probes once per gate, hold and product HEAD, delivers a
block once per hold and records it for the replies, asks `still-armed` again right before `checkpoint.sh` completes the gate
(`--before-complete`), and exits non-zero only for its own faults. **GATE-M1 is armed `apply` only at the owner's go for run B
(S9); S8e arms it `rehearse`; the job is created `--paused`.** The profile is `forge-gate` (`hermes/profiles/forge-gate.SOUL.md`,
written and verified by `hermes/profiles-bootstrap.sh`): `toolsets: []` and `platform_toolsets.telegram: []`, which Hermes
reads as none; the plugin linked into its own `plugins/` and enabled in its config; `unauthorized_dm_behavior: ignore`; no
secret written by any script. Its SOUL explains the three verbs and never acts. The plugin's `pre_tool_call` guard refuses
EVERY tool call on a forge-gate turn but a board read (a second wall behind the empty toolset), and elsewhere is a tripwire,
defence in depth. **The arming file is an operator switch, not a security boundary** (decision 14). `make preflight` section
14 asks Hermes' own resolver, profile by profile, and FAILs the plugin being live before forge-gate exists with an empty
toolset. **Decisions taken in-slice, beyond the brief:** the guard also covers the file tools aimed at forge state, scripts,
plugins, config and board files, with the case-insensitive comparison APFS needs, a relative path placed by Hermes' own
resolver and a V4A patch read with Hermes' own parser (refused when it cannot be read), and `cronjob_manage` with a script;
the main bot's `cronjob` and file tools are otherwise left alone (decision 14), so the guard there blocks `write_file` or
`patch` into forge state, `~/.hermes/{scripts,plugins,profiles,kanban,cron,config.yaml}` and the runtime, and board writes
through its terminal, which the owner may veto with `FORGE_GATEWAY_MAIN_GUARD=off` in `~/.hermes/.env` (on by default and for any other value; an operator switch, not a security boundary; it never spares forge-gate); `park` asks only that the gate is blocked; `apply` arming needs `--confirm-release`; a block is delivered once per
hold. **Not built / not proven, and read from source rather than executed:** that the multiplexed gateway enters the
forge-gate scope for a message to its bot (`gateway/run_adapters.py` 1062-1126, 1499-1509; field notes), an agent turn with an
empty toolset, and `unauthorized_dm_behavior: ignore` (`run_inbound.py` 240); the operator's smoke test settles them.
`computer_use` and MCP servers on the MAIN agent, its built-in `/kanban complete`, and the writable code paths a hostile
agent could use (`~/.local/bin/hermes`, `~/.hermes/hermes-agent/**`, `~/Library/LaunchAgents`) are outside the guard. Cases:
`gateway/*`.

**GW4. A coloured, live dependency graph.** `forge graph <project>` renders
`docs/chunks/graph.json` with live board status: colour by status, outline by
implementer tier, grouped by milestone, each node linking its PR. Static HTML,
linkable from the digest.

**GW5. A `forge` meta-skill and `forge status`** — lifecycle stage, where
artifacts live, the next command — for any agent in a Forge project and for
the operator.

**GW6. North-star metrics in `make metrics`**, before run A, so the first run
is measured by the numbers this epic is judged on.
*Done when* (**proposed in S4 — this item had none**) `make metrics` leads with
the north-star block, and each number is a count with its denominator, or `n/a`
with a reason. The block is computed exactly from a board in the post-FL3
shape, and P4's envelopes are visible to both `metrics.sh` and
`metadata-live.sh`. *S4: met — `metrics/post-fl3-board-numbers-exact`,
`metrics/north-star-numbers`, `metrics/north-star-mutation-is-caught`,
`metrics/text-leads-with-the-north-star`, `metadata/live-valid-counts`.*
- *Who merged* is read from `tasks.result`, which only two producers write on a
  merge: the verifier in merge mode and the merge-watcher.
- *PR open → merge* is a board proxy: the first `review_requested` event to the
  `completed` event, labelled as such.
- The two *tracked* rows are reported as not yet measurable. There is no probe
  until MS2 and no estimate until PL2.
- The retro log's generated row does not carry the block yet (P12).

## Track EN — engines

**Position.** Hermes stays the orchestrator either way — board, dispatcher,
gateway, cron, profiles. The open choice is the implementer inside the lane
and, separately, the operator's interactive coding tool. **Pi** is the leading
candidate for the cheap and local tiers: a lean prompt, SKILL.md skills,
TypeScript extensions (published examples for sandboxing, path protection,
permission gates and micro-VM tool routing — unverified on macOS), scriptable
print, JSON and RPC modes, and OpenRouter. If it works it can also be the
operator's everyday coding tool, one harness learned deeply. **Hermes-native**
(`hermes -z`) is the zero-install baseline: same config and usage accounting,
but a ~20 k-token fixed prompt and approvals bypassed. EN3 compares both on the
same chunk and model; nothing Pi-specific is built before it. Using Pi
interactively for a human-tier chunk is a free way to learn it without adding
a pipeline variable.

**EN1. ADR-0015, built — the implementer is a configured component.** Per
board: implementer (codex / pi / hermes), model, provider, effort, tier;
per-chunk override; usage recorded per run; consumed by `lane.sh`. Subsumes
`scripts/set-model.sh`.

**EN2. Sandbox spike.** Neither Hermes nor Pi confines writes. Compare Pi's
micro-VM and Docker patterns, the Hermes docker terminal backend, and macOS
`sandbox-exec`. *Done when* a verdict rests on a measured escape test (a write
outside the worktree is refused) and the implementer's environment holds no
`gh` credentials — `lane.sh` pushes from outside the sandbox. Gates unattended
EN3/EN4.

**EN3. The harness spike.** Replay one finished chunk of the new project with
Pi and with `hermes -z`, same OpenRouter model; the verifier judges both.
Measure tokens, wall-clock, cost and verdict against the Codex original.

**EN4. The implementer ladder, live.** Cheap tier first; escalate on the bounce
budget (completes FL6); fall back to cheap while Codex is parked (FL9).
Caution from the `builder` experiment: glm-5.3-flash's C23 shipped a check that
could not fail, which is why FL5 precedes this.

**EN5. Lean worker prompts.** The lane profile carries 37 KB of system prompt
and 42.5 KB of tool schemas (~20 k tokens), including an index of ~80
unrelated skills. Scope forge profiles to the skills and toolsets they use.
*Done when* `hermes prompt-size` shows the drop.

**EN6. Local-model readiness.** A context budget per chunk (spec, touched
files, tests and prompt within ~60 % of 128 k), checked at roadmap time for the
local tier.

**EN7** *(optional experiment)*. **Session affinity** — a dependent chunk
continues its parent's implementer session. Measure tokens per chunk; Codex
re-read ~1.5–2 M mostly-cached tokens per chunk in these runs.

**EN8** *(conditional on EN3)*. **A Forge Pi package** — an L3 adapter carrying
the skills, a role-boundary extension (worktree-only writes, no push) and the
sandbox, usable unattended and interactively.

## Track PL — planning skills

Read ADR-0003 and ADR-0010 before editing any skill.

**PL1. `/scope`: ambition and restraint.** An ambition dial (toy / tool /
product), a complexity budget, a "make it delightful" pass, explicit
non-goals, and a gold-plating check.
*Done when* (**proposed in S5 — this item had none**) `/scope` writes the dial,
a numeric budget (`<n> milestones, <n> chunks`), a delight pass citing defined
FRs, a recorded gold-plating pass and a non-empty out-of-scope list, in a form
`scripts/plan-check.sh --stage scope` reads. `roadmap-check` warns when a
roadmap exceeds the budget, and removing each field reddens its own case.
*S5: met — the `roadmap/scope-*` cases, `roadmap/delight-cites-a-defined-requirement`
and `roadmap/budget-caps-the-plan`.*

**PL2. `/architect`: a practical feasibility stage.** Architect proves what can
be done, how, and with what effort before anything is planned on it:
- a prior-art scan — libraries and services before code;
- time-boxed spikes for each risky assumption, as throwaway code under
  `spikes/`, run in the interactive session;
- `docs/feasibility.md`: per component, the approach, the spike verdict, the
  estimated chunks, tier and cost, and a keep / cut / defer / swap call —
  something cheap may be pulled in, something expensive cut or deferred, right
  there, looping back to scope when the ambition shifts;
- a "decisions for you" list for what surfaced.

The ledger is a file a check can assert, not prose (ADR-0003).
*Done when* (**proposed in S5**) `scripts/plan-check.sh --stage architect`
asserts the ledger. Every row carries an approach, prior art, a spike verdict,
an estimate in chunks, a tier, a cost and a call. A `proven` or `disproven`
verdict names a `spikes/` directory that exists. The kept estimate fits the
scope's budget, or the check sends the architect back to scope. The "decisions
for you" list exists. *S5: met — `roadmap/ledger-*`,
`roadmap/architect-requires-decisions-for-you`. The architect's hard rule "no
code" now reads "no product code".*

**PL3. `/roadmap`: milestones, probes, tiers.** Milestones end in gate cards
(MS1) with declared probes (MS2). `lane` becomes an implementer tier (cheap /
strong / local / human); `human` only where a decision genuinely needs the
operator. Chunk size scales with tier; estimates carry over from the
feasibility ledger. A spec budget, because every lane re-reads the plan
(JobApp's `ROADMAP.md` is 94 KB).
*Done when* (**proposed in S5**) `/roadmap` emits:
- a gate node per milestone, with a declared probe;
- a `tier` on every chunk;
- a per-milestone estimate carried from the ledger;
- contracts, and a `ROADMAP.md` that is now an index, both within a byte budget
  (6000 per contract, 16000 for the index).

`roadmap-check` warns on each defect. *S5: met, except that **chunk size does
not yet scale with tier**. Only `strong` and `human` have an implementer before
EN1, so a cap for `cheap`/`local` would be a number with nothing to measure, and
loosening any cap needs an ADR-0012 amendment. The caps stay the strong tier's.
`roadmap-check` warns on a `cheap`/`local` tier, and the scaling rides EN4/EN6
with data. Cases: `roadmap/tier-*`, `roadmap/estimate-carries-the-ledger`,
`roadmap/spec-budget-*`. `/start-chunk` and `/end-chunk` still tick or update a
chunk's line in `ROADMAP.md`. The index keeps one line per chunk for them, and
WL2 retires both.*

**PL4. Realistic fixtures in chunk contracts.** Any scenario touching
aggregation or gating gets at least one multi-record fixture — the redglass
one-claim lesson.
*Done when* (**proposed in S5**) a contract's `**Multi-record fixtures:**`
maps a fixture of two or more records to each `@multi-record` scenario.
`acceptance-freeze` refuses a mismatch either way, or a one-record fixture, and
`roadmap-check` warns on a contract without the field. *S5: met —
`roadmap/multi-record-fixture-is-planned`,
`roadmap/multi-record-fixtures-is-a-contract-field`. Which scenarios aggregate
is the planner's judgement. No script can tell, so the tag is a declaration.*

## Track WL — weight loss

**WL1. Retire the tier-1 `claude -p` scorer** when the flip criterion is met.
The strong evidence is not "zero bounces" — that alone could mean nothing bad
came through — but that it approved JobApp C21 at 2/2/3/3/3/3, a PR tier-2
then bounced on two mutation-proven blockers. It bounced none of 15 reviewed
chunks at ~$1–1.7 per review. In fairness it bounced the deliberately
assertion-free `t_624586d7` in July, which is why FL5 must catch that class
first. Answers ADR-0011's open question; the deterministic gate stays.

**WL2. One `/chunk` skill** replaces `/start-chunk` and `/end-chunk` for human-tier
work and ends in FL3's handoff script. `docs/open-questions.md` has asked since
day one; the lane never invoked them.

**WL3. `forge run <project>`** — preflight, commission and bootstrap in one
command, replacing the staged-run guide's ritual. Root-first stays a flag.

**WL4. `verify` diet.** Classify the ~9.7 k-line suite into guards-the-flow,
guards-retired-machinery and historical; delete the latter two after WL1–WL3.
The CLAUDE.md invariants stay.
*2026-11-06: `forge-orchestrator` is retired here, not at MS3. This is the S8
brief's recommendation carried forward, not an owner ruling (decision 12). The
profile is anchored in `preflight.sh`, `set-model.sh` and `verify.sh`; retiring
it early would blind those checks (F65), so the profile and its anchors go
in the same change.*

**WL5. Retro retargeted.** `/retro` proposes changes that move the north-star
metrics, runs on the gate card, and posts through the checkpoint. The one
retro that ran (PR #58) spent its diff on metrics plumbing.

**WL6. Short docs.** A one-page `docs/state.md` and a one-page operator guide;
history archived. `state.md` is 518 lines, last reconciled 2026-08-11.

**WL7. Drop the carried Hermes patch if nothing needs it.** It exists so an
`unblock` lifts the `active_pr` guard for lanes that blocked on an unmerged
parent; FL2/FL3 remove that path, and with it the `hermes update` hazard.
Verify before dropping.

---

## Finished session notes

**Flip criterion (run A → run B).** Merge authority moves to the verifier only
if, over milestone 1: the verifier bounced every seeded defect; the operator
bounced no PR the verifier recommended (each disagreement is triaged, fixed in
FL5 and replayed); and every defect the milestone probe found was one
per-chunk verification could not have seen. Otherwise milestone 2 runs in
shadow too.

**The operator's involvement.** Run A: planning sessions, then a merge per
recommended PR from the phone. After the flip: planning sessions, a daily
digest, a reply at each milestone checkpoint, and rare exceptions.


**S9 launch record, 2026-11-14:** steps 1 to 6 of `docs/run-b.md` are done; the evidence is in
`~/forge-evidence/run-b-launch-2026-11-14/`. Step 4: the `forge-checkpoint` cron job exists, paused
(`3f8cc5b95565`). Step 5: the Squatfather checkout was fast-forwarded to `ac06baf` and
`board-sync.sh --apply --branch-suffix a2` ran its 14 steps, each read back, and ended in sync. Step 6:
**merge mode ran live for the first time and passed**, on board `hello-rehearsal-a2h` (card
`t_35fdac2e`, `wielas/hello-forge#13`): ready to merged to done in about three minutes with no
operator action; the grant was revoked, the board archived and hello-forge reset by `#14`. `a2h` is
spent; the next suffix is `a2i`. `GATE-M1` was armed `rehearse` and the cron script run twice by
hand: one report (pass, 5 of 5 at `ac06baf`), then silence, the gate still held; it was disarmed
again. **Not done: steps 7 to 9.** The grant and the `apply` arming are the owner's commands
(decision 19); `docs/state.md` gives them, as one `forge go`. By the evening #112 to #116 were merged
and deployed (rows S9a to S9e), so `GATE-M2` may be armed once the owner wants it.

**S7 recovery note, 2026-11-02:** The later evidence and its limitations are
recorded in `docs/run-a.md`'s recovery record. D-1 and the resumed approval
pin have live evidence; the original S-1 has not been evidenced or credited.
Three owner digest approvals are recorded, with timing unverified for the
third; qualifying judgments and the end-of-run ledger remain outstanding. Fresh product checks and the M1 probe were reported green,
but S7 is still in progress and no flip is authorized by those results.
`docs/s8-opening-brief.md` prepares S8 offline; it does not release the gate.

**S7 closeout note, 2026-11-06:** S7 is closed as "met in part"; the Results are in
`docs/run-a.md` and the flip verdict is clause by clause there. The flip criterion is
**not met** and run B runs in shadow. P9 and P10(4) to (5) were closed in source by S8b
(#101) but are not deployed. The next operator step is the deploy that carries #97 to
#102: `git -C ~/dev/forge-runtime pull --ff-only`, then `make preflight`, with rollback to
`0c69368`. #98 changes future metadata readings (the bootstrap holds the frozen reading
rejected are accepted), so a post-deploy reading is not comparable to Run A's frozen one.
`GATE-M1` stays held until S9. The recovery note above and the "timing unverified" text it
cites are left as written; the closeout supersedes them.

## Closed parking-lot entries and session triage

**P1 (S1). `config/external-dirs/*` is red on a clean `main`, and the epic
made it so.** *Triaged at S2's opening: promoted to row S1b, its own PR ahead
of S2, and fixed there with the third arm described below —
`external_dirs_verdict` in `scripts/verify.sh`, every arm executed offline by
`cli/external-dirs-arms`.* Four cases — `forge-codex-lane`, `forge-digest`,
`forge-orchestrator`, `forge-prejudge` — fail with

```
does not point at /Users/goonlab/dev/forge/skills
  (got '- /Users/goonlab/.forge/repo/skills')
```

The check (`scripts/verify.sh`, the `config` group) knows two worlds: the
profiles point at *this* checkout (ok), or at the main checkout while you work
in a linked worktree (skip, F49). *§ How we run this epic* introduced a third:
`~/.forge/repo` now symlinks `~/dev/forge-runtime`, which is deliberately **not**
this checkout, so the live profiles can never satisfy it again. This is the
epic's own three-places design surfacing as a red baseline, not a defect in the
profiles — and nothing here may be fixed by a host mutation, which is the
operator's.

Consequence, and why this wants deciding before S2: every session's closing
comparison is *"failed stays 0"*. It is now *"failed stays 4, and the same 4"*,
which is a weaker instrument. CI is unaffected — the `config` group skips
wholesale without Hermes.

Shape of the fix: the check gains a third arm — a match on
`~/.forge/repo/skills` passes when that symlink resolves to a real forge
checkout, and reports which one, so it keeps asserting something rather than
being deleted. Read on 2026-09-25: `~/.forge/repo → ~/dev/forge-runtime`, whose
HEAD is `f1ca5fe` (#72), one merge behind `main`.

**P2 (S1). The quota runner's stubs write the wrong envelope.** *Triaged at
S2's opening: **closed** — no structured stream exists to recover. The lane
profile's full session history (a WAL-safe copy of
`~/.hermes/profiles/forge-codex-lane/state.db`, 2026-09-26) holds 12 messages
naming `rate_limits` and 4 naming `thread.started`, and **none** naming both:
both real limit events (session `01a07acc…`, 2026-09-07; run 57, 2026-09-09,
"try again at 12:58 PM") carried a prose refusal and zero `rate_limits`
objects in the `--json` stream. So the proven reactive path is the prose one
(S1's Q1). The structured reactive arm is unobserved, and the pre-flight gate
reads the rollout, which does carry `rate_limits`. S2 rewrote `forge-lane`
without restating the structured path as proven. Still true and not fixed:
`quota-window.py`'s header says every `token_count` event `codex exec --json`
emits carries `rate_limits`, and the `--json` stream has no `token_count`
events at all. Correct it when FL9 next touches the parser.* Every stub in
`quota`'s end-to-end cases writes rollout-shaped lines into `$CURRENT`, but
`$CURRENT` holds the `codex exec --json` stream, whose events are
`thread.started` / `turn.started` / `item.completed` with a flat `usage` object
— no `payload` wrapper, no `rate_limits` key, no timestamp anywhere. Key list
taken 2026-09-25 from the one real stream on this machine,
`~/.forge/lane-quarantine/20260902-142534/scratch-forge-lane-1/codex-events.current.jsonl`:

```
type · thread_id · usage.{input_tokens,output_tokens,cached_input_tokens,
cache_write_input_tokens,reasoning_output_tokens} · item.{id,type,status,
text,command,exit_code,aggregated_output,changes[].{kind,path}}
```

S1 fixed the refusal half of this: `quota/the-reactive-exec-json-refusal-parks`
now drives the real stream shape, recovered from the lane board. **The
structured half is untested.** Nothing has ever exercised the reactive park
path against a real `--json` stream carrying `rate_limits`, so it is not known
what a *structured* limit looks like in that envelope, or whether
`find_rate_limits` finds it — and run A depends on that path. Triage: either
recover such a stream from a board, or accept that only the prose path is
proven and say so where the claim is made.


**P3 (S2). `lane/terminators-match-the-substrate` has been blind since
Hermes 0.21.5.** *Triaged at S4's opening: **left open**. It is independent of
S4 and blind only under `--with-hermes`; promote it when the `lane` group next
changes. Re-triaged at S5's opening: still open, since S5 does not touch the
`lane` group. Re-triaged at S6's opening: still open, since S6 changes no
code.* Under `--with-hermes` it fails with
`toolsets-source-yielded-no-kanban-tools`: upstream moved the kanban tool list
out of the `"kanban": {"tools": [...]}` literal into a module-level list
passed to a `_ts(...)` helper (`~/.hermes/hermes-agent/toolsets.py`, lines
31–37 and 163), so the reader's window matches nothing. It is red on a clean
`main` too, and it is skipped by default, which is why no baseline shows it.
The reader fails loudly rather than letting the MCP source stand in, as
designed. Checked by hand for S2: the four terminators in that list
(`complete`, `block`, `request_review`, `request_changes`) are all named in
the new `forge-lane` §2. Fix: re-point the reader at the list, not the literal.
*Closed by P27 (S6d, #87, merged 2026-10-04); recorded here 2026-10-26. The
case no longer parses `toolsets.py` at all. It asks the installed Hermes for its
tools, so a move of the source cannot blind it, and it runs by default rather than
under `--with-hermes`. Kept as the record of the failure.*

**P4 (S2). Metrics cannot see chunk envelopes after FL3.** *Triaged at S4's
opening: **folded into GW6** and fixed there. `metrics.sh` reads a chunk's
handoff runs (`completed` or `review_requested`, never a reviewer's) and
attributes a verdict to the chunk's own card first. `metadata-live.sh`
projects `review_requested` runs, and the rubric's producer rule names both
outcomes. The cases that fail on the old filter are
`metrics/post-fl3-board-numbers-exact` and `metadata/live-valid-counts`.* Since FL3 a chunk's
`forge.chunk.v1` rides its `review_requested` run, not a completion.
`scripts/metrics.sh` (lines 471, 515, 564) and `scripts/metadata-live.sh`
(line 108) read only `task_runs.outcome = 'completed'`. The next live run's
chunk rows would therefore be invisible to `make metrics` and to the live
metadata sweep, and `rubrics/kanban-metadata-schema.md` still states the
producer rule as "a *completed* `forge-codex-lane` run". This belongs with
GW6 (S4), which rebuilds `make metrics` around the north-star numbers anyway.
Before run A, either way. *S3 adds the other half: a `forge-verifier` run ends in
`request-changes` or a block, so no verifier envelope rides a `completed` run
either. S3 renamed the producer and aliased both names in `metrics.sh` and
`rubrics/run-metadata-contract.json`, so the recorded rows still count — but the
`outcome = 'completed'` filter is untouched and is GW6's to fix. The rubric's
producer line now names both profiles.*

**P5 (S2). How S2 lands decides S3's baseline.** S2 changes the lane's SOUL
and adds two scripts the runtime does not have yet. Until the operator deploys
it (`git -C ~/dev/forge-runtime pull --ff-only`, then
`./hermes/profiles-bootstrap.sh` under bash), `make verify` carries
`config/soul-in-sync/forge-codex-lane` red and `make preflight` two FAILs
(`~/.forge/repo/scripts/lane.sh` and `lane-handoff.sh` do not resolve; PASS
stays 90). Deploying right after merge clears all three. The cost: a lane card
dispatched live would run a full, paid chunk and hand it to a `forge-prejudge`
that still expects a child card; `prejudge-review.sh` then blocks on its
`chunk-identity` guard, so it fails closed, but after the spend. Read on
2026-09-26 through `board-snapshot.sh`: no `forge-codex-lane` card on any board
is `ready` or `running`; three are dormant (`forge-dependency-probe-20260728`
one `blocked` and one `todo`, `forge-ladder` one `blocked`), and none moves
unless someone unblocks it. S3 opens against whichever state the operator
chose, and its brief should say which. *Triaged at S3's opening: **closed**. The
operator deployed S2 before S3 opened — `~/.forge/repo → ~/dev/forge-runtime`,
whose HEAD read `68724a4`, identical to `main` — so S3's baseline is a deployed
lane, with `config/soul-in-sync` green and neither S2 preflight FAIL present.
S3's own landing repeats the same step for the same reason.*

**P9 (S3). Nothing re-verifies a card the operator repaired by hand.** An FL6
exception leaves the card blocked with the reasons on it. `bounce.sh` gives it
another machine round, and the merge-watcher now completes it if the PR is merged
— but a push to the PR branch of a *held* card starts no new review, so the
evidence behind a merge can be older than the code. While the verifier only
recommends this is the operator's judgement and nothing is wrong. **It is a hole
before merge mode is switched on** (D19.3/D19.4), because the flip makes the
verifier's last verdict the thing that merges. Options: watch the PR's head SHA
and re-open the review when it moves; or refuse merge mode for a card whose head
has moved since its verdict (`--match-head-commit` already refuses the merge
itself, which turns the hole into a failure rather than a silent one). Decide in
S8, with MS4.
*Decided 2026-11-05 (owner): **flag, and refuse merge mode; do not
re-open review.** The merge-watcher reports the head drift when it completes a
card whose PR merged at a head other than the one the verdict was about, and
that merge is never treated as verified. Verifier merge mode refuses any head
that moved after the verdict. **Closed at S8b**, with the pieces the options
above left out: the verdict's head is read from the stored envelope
(`gate_result.head`, or `head` in a gate envelope), so no schema changes. A
`bounce-budget:` hold is not flagged, because no verdict ever approved it and
the operator's hand repair is its normal exit. Executed by
`verifier/watcher-flags-head-drift` (the shape of CHUNK-5: verdict on
`0ec8c80`, merged at `2dfaf68`), `verifier/merge-mode-refuses-a-head-that-moved` and `verifier/head-drift-refusal-then-hand-merge-is-flagged`; the refusal is a `merge-pending:` hold, not a substrate block, because the watcher never sweeps `other: handoff-integrity`.*

**P8 (S3). Triage needs a model to empty, and it is a dead end for a chunk
card.** Executed 2026-09-26 in an isolated `HERMES_HOME`: a card in `triage`
refuses `complete`, `complete --force`, `promote` and `unblock`. Its one CLI exit
is `hermes kanban specify`, which calls an auxiliary model — it failed here with
`LLM error: AuxiliaryClientUnavailable` — and lands the card in `todo`, i.e. back
with an *implementer*, never at `done`. FL4 routes around it (the block kind
rotates, so a hold never reaches triage) and nothing in the per-chunk flow depends
on it. **MS5 does.** It says the overseer "promotes, folds or closes each
follow-up (`hermes kanban specify`/`decompose` where they fit)" and that triage is
empty at every checkpoint — which needs an auxiliary model configured on whichever
profile runs it, and means any card that does land in triage is a manual recovery.
Triage it with MS3/MS5 in S8.

*Spike, 2026-11-06, read from Hermes 0.21.5 source and not executed: the dead end is
only `specify`'s. Triage has exits that need no model. `close` is archive; `fold`
is a comment, then archive; `promote` is a re-create as `todo`, then archive of
the original, because `hermes kanban promote` refuses a triage card
(`kanban_db.py:3576`). Only `specify` and `decompose` need an auxiliary model,
so S8c can empty triage without configuring one. The fixture for its cases is
decision 11 (2026-11-06).*

*S8c outcome (2026-11-06, owner decision and executed on Hermes 0.21.5 in an isolated `HERMES_HOME`):
the dead end has three exits that need no model, all plain board verbs. **Close** is `archive`. **Fold**
is `comment` (the content goes onto a live card) then `archive`. **Promote** re-creates the card
outside triage with the same body and parents, then archives the original; `promote` itself refuses a
triage card (`promote only applies to 'todo' or 'blocked'`). `specify` and `decompose` are the only
verbs that need an auxiliary model, and nothing uses them, so no profile needs one configured. The
fixture is `scripts/fixtures/triage-board.sql`: 15 triage cards (the board holds 15, not the 13 this
document first counted) in the real schema, every title, body, comment and id synthetic, built from a
cp-snapshot of the redglass board. `triage/kernel-exits-need-no-model` empties it on the installed
kernel; `triage/fixture-is-anonymised` keeps real text out of the public repository.*

**P6 (S2 landing). `profiles-bootstrap.sh` reports FATAL on a correct
write under Hermes 0.21.5.** `hermes config get skills.disabled` now prints
`⚠ 'skills.disabled' is not a recognized config key — Hermes may not read it`
on **stderr**, and `verify_config` compares `2>&1` output, so all four
profiles fail readback with got/want identical apart from that line (operator
run, 2026-09-26). The key IS still read at runtime
(`agent/skill_utils.py:308`, `tools/skills_tool.py:168`; the warning comes
from `hermes_cli/config.py`'s key registry), and `config/lane-skill-scope`
passes live. The script writes every SOUL and config before it reads back, so
nothing was skipped. Fix: compare stdout only, and surface stderr without
comparing it. Until then every bootstrap ends in a FATAL the operator must
learn to ignore, S3's `forge-prejudge → forge-verifier` rename included.

*Triaged at S3's opening: promoted to row S2b, its own PR ahead of S3, and
fixed there — `verify_config` reads each key through `cfg_get`, which compares
stdout and surfaces stderr under a `note (<profile> <key>):` prefix without
comparing it. Executed offline against a stubbed 0.21.5 by
`cli/bootstrap-readback-compares-stdout-only`, which also holds the
fail-closed half: a value that really differs still FATALs. It is in `cli`
rather than `config` because `config` returns early without a live Hermes and
is not in CI. The operator trap in the same paragraph was a second finding and
is split out as P7.*

**P13 (S5). An interactive chunk speaks before it has anything to ask.**
`board-bootstrap.sh` blocks a `claude-interactive` chunk at creation. The
digest lists every blocked card, so a human chunk in milestone 3 appears under
"waiting on you" from day one, while its parents are still open. S5 fixed this
for gates only: the digest's waiting list skips a held `GATE-*` card whose
parents are not all done. The same rule for interactive chunks would change
`digest/fixture-message-exact`'s expected text, and S4's row owns that
message. Evidence: `scripts/digest.sh` `board_json`, the `waiting` query.
Triage it with the next digest change, or before run A if the M1 plan has a
human chunk with parents. *Fixed in S6b. The digest leaves out a `blocked` card
whose last block reason is the bootstrap's interactive hold while any parent is
not `done` or `archived`. That reason is now one string,
`INTERACTIVE_HOLD_REASON` in `scripts/decision-message.sh`, which the bootstrap
writes and the digest reads. The rule keys on the reason because it is the one
mark the card carries, so S4's fixture message is unchanged. Executed by
`digest/an-interactive-chunk-speaks-only-when-its-parents-are-done`,
`bootstrap/interactive-hold-is-the-reason-the-digest-skips` and, on the
installed kernel, the opt-in
`bootstrap/real-hermes-interactive-chunk-waits-for-its-parents`.* *Triaged at
S6's close: **promoted to row S6b**,
before S7. The Squatfather's CHUNK-5 is `claude-interactive` and depends on
CHUNK-2 and CHUNK-3. Triaged at S6's opening: **S6's roadmap decides
it.** If The Squatfather's M1 has a human chunk with parents, P13 is promoted to its
own row before S7. Otherwise it waits for the next digest change.*

**P14 (S5). The operator completing a gate is not an operator action in
`make metrics`.** `touches` counts comments and unblocks, and `merges` counts
the operator's merges. The `complete` that releases a milestone is neither. In
run A that is one uncounted action per milestone, and it is the checkpoint
reply MS4 later automates. Decide in S8, with MS4, whether a gate completion
counts, and whether the north-star row "operator actions per merged chunk"
should carry it.

*At S8's opening: not decided. It is an owner decision, and S8 leaves it open.
The checkpoint's `complete` on a pass (`checkpoint.sh --apply`) is the action in
question, and `metrics.sh` counts it as neither a touch nor a merge.*

***Decided 2026-11-06, by the owner (decision 8):*** *gate completions are counted
in a separate `gate_completions` row in `make metrics`. The north-star row
"operator actions per merged chunk" stays as it is, so it remains comparable
with run A's baseline. Not implemented: S8c or a later slice builds it with a
`metrics/` case, red first and with a mutant.*

*Decided 2026-11-06 (owner), built in S8c: gate completions go in a **separate** `gate_completions` row
of `make metrics`, split into those the checkpoint made (`checkpoint pass:` in the result) and the
rest, counted as the operator's. The north star's "operator actions per merged chunk" is unchanged: the
whole `north_star` object is byte-identical with a gate held, completed by the checkpoint and completed
by the operator (`metrics/gate-completions-row`). The overseer's own audit comments (author
`forge-overseer`) are not operator touches either; the operator's are.*

**P15 (S6). Claude Code upgraded itself mid-epic.** `make preflight` on
2026-09-28, after S5's deploy, reported PASS 104 / WARN 4 / FAIL 0. The fourth
WARN is new: `docs/state.md`'s recorded environment says Claude Code 2.1.281,
and the live version is 2.1.283. *Hold still during the epic* rules out an
upgrade except as its own session, and nobody chose this one. S6's planning
runs on 2.1.283, and the lane does not use Claude Code, so run A is not
affected. Triage: pin or disable Claude Code's auto-update before run A, and
update the recorded version in `state.md` when S6 closes. *At S6's close,
2026-10-01, it had moved again, to 2.1.286. `state.md` now records 2.1.286,
so preflight is green until the next unchosen upgrade. The pin is still open
and is the operator's, before run A.*

*At S7's opening, 2026-10-02:*
- Claude Code moved again, to 2.1.287. `~/.hermes/node/bin/claude` was
  re-linked at 01:19 that morning, minutes into S7's opening session.
- Codex and uv moved too, in one Homebrew upgrade at 2026-09-28 12:00:
  codex-cli 0.157.1 against a recorded 0.156.1, and uv 0.12.19 against
  0.12.18. The lane's `make check` runs through uv.
- "The lane does not use Claude Code, so run A is not affected" was incomplete.
  The verifier's scorer is `claude -p`, and the gateway's `PATH` resolves
  `~/.hermes/node/bin` first.

S7's registration PR records all three in `state.md`.
`cli/codex-run-flags-exist` passes against 0.157.1, and commissioning's paid
probe revalidates whichever Codex is installed at launch. **The pin is closed
without one, by the operator's decision at S7's opening:** Claude Code and
Codex stay current (*Hold still during the epic*, amended). Run A records
versions instead: at launch, at the root checkpoint, at the end of M1, and
whenever one moves.

*Triaged at S6's opening: P7 stays with S4b; P9, P10(4)–(5) and P14 stay with
S8; P10(1)–(2) stay open. S6 plans a project and changes no Forge code, so
none of them is in reach.*

*Triaged at S6b's opening: P13 is S6b's item. P3, P7, P9, P10 and P14 stay
where S6 left them, since S6b changes only the digest's waiting list and the
bootstrap's hold string. P15's pin is still the operator's, before run A.*

**P16 (S6b). An interactive chunk that does speak reads as `other`.** Once
its parents are done, the digest renders the bootstrap's hold as an unknown
class. Executed on Hermes 0.21.5 in an isolated `HERMES_HOME` while opening
S6b:

```
other: interactive chunk: human implementation required

What it means: something outside the known block classes stopped this card
Decision needed: read the reason and decide
Risk: unknown — the card holds until someone looks
Reply: `hermes kanban --board p13-probe show t_6ce2b0d6`
```

The card is waiting for the operator to implement it with `/start-chunk`. The
message says neither that nor what releases it, and it calls the risk unknown.
S5 gave a gate a decision-first hold (`milestone-gate`); an interactive chunk
got nothing. The fix would build the interactive hold with `decision_message`,
as the gate's is built. That changes `INTERACTIVE_HOLD_REASON`, and with it
what the digest matches, but that is one string in one place now. In run A
this is CHUNK-5's message once CHUNK-2 and CHUNK-3 merge. Triage with the next
GW1 change, or before run A reaches CHUNK-5. *Fixed in S6c.
`INTERACTIVE_HOLD_REASON` is now a decision-first message,
`interactive: this chunk is yours to implement; no lane will pick it up`,
whose reply is `/start-chunk`. It names no card, so it stays byte-identical
on every card, and the digest's exact match still holds. On the installed
kernel, the opt-in `bootstrap/real-hermes-interactive-chunk-waits-for-its-parents`
passes with the multi-line hold. Executed by
`digest/an-interactive-hold-is-decision-first`.*

*Triaged at S3b's opening: P3 stays open, since S3b does not touch the `lane`
group. P7 stays with S4b; P9, P10(4)–(5) and P14 stay with S8. P10(1) stays
open: the probe runs after the `--dry-run` exit, so what `--dry-run` routes is
unchanged. P10(2) was in reach, because the probe runs in the clone
`merge-check.sh` prepared, and stays open: the probe starts only after that
clone's union came back `pass`, so an environment that cannot build the union
never reaches it, and the stale-setup risk stays merge-check's alone. P15's pin
is still the operator's, before run A. P16 stays with the next GW1 change; S3b
writes no decision message of its own.*

*Triaged at S5b's opening: P3, P7, P9, P10 and P14 stay where S6b left them.
S5b adds a runner and changes only the words of the gate's hold, which none of
them reads. P16 is the interactive hold, not the gate's, so it still waits for
its own GW1 change, before run A reaches CHUNK-5. P15's pin is still the
operator's, before run A. MS2's middle sentence, "failures become chunk cards",
moved to S8 with MS4: whether a failed case is a defect or a probe bug is a
judgement, so it belongs to the checkpoint rather than the runner. S5b's items
start at P18, because S3b's open PR #84 claims P17.*

**P20 (S5b review). The runner keeps only a tail of a failing case's output,
and does not re-check its inputs after a run.** A second review proposed two
additions:
- `--logs <dir>`, the full stdout and stderr of every case;
- a digest check after the run, naming the case that changed its own frozen
  input. Today the next run's NO VERDICT names the path but not the cause.

Both serve S8's overseer, which reads a gate's result without an operator
beside it. Neither changes a verdict, so S5b deferred them. Triage with MS4.

*Done in S8: `--logs <dir>` and the digest check after each case
(`probe/logs-dir-keeps-full-output`, `probe/post-run-input-change-is-named`).
The check changes no verdict, as proposed, so a case that rewrote its own input
still passes, and the outcome line ends "input changed by <case>". Whether that
should become no verdict is the operator's call.*

**P21 (S7 opening). A human-tier chunk handed off from outside a worker cannot
be bounced.** This was executed on 2026-10-02 against Hermes 0.21.5 in an
isolated `HERMES_HOME`. It mirrored `lane-handoff.sh`'s operator path on a card
held the way `board-bootstrap.sh` holds one: blocked and unassigned.
1. `unblock`, then `request-review --reviewer forge-verifier`: the card reads
   `review/forge-verifier`.
2. The reviewer claims the review run.
3. `request-changes` refuses, and the card stays `running/forge-verifier`:

```
cannot request changes for t_4b955c01: review handoff has no valid implementer provenance
```

The kernel takes the implementer from the `review_requested` event, which
records the assignee at handoff (`hermes_cli/kanban_db.py`, `request_changes`).
The bootstrap takes `forge-operator-handoff` off again (`assign none`), so there
is no assignee to record. `prejudge-review.sh` then exits through
`substrate "other: handoff-integrity — request-changes did not return this card
to its implementer"`. So **any** verifier bounce of a human chunk strands the
card as a substrate block. In run A that is CHUNK-5, whether seeded or not.

Assigning `forge-operator-handoff` before `request-review` fixes the kernel
half. Executed the same way:
- `request-changes` lands the card on `ready/forge-operator-handoff`;
- a second handoff from `ready` reaches `review/forge-verifier`;
- a recommend block lands `blocked`;
- `complete` reaches `done`.

The operator's disagree path also fails on a human chunk. Executed the same
way, on a card held by a recommend block (`--kind needs_input`), `bounce.sh`
exits 1 whether or not the sentinel was assigned before the handoff:
- unassigned: "no review_requested event names an implementer to restore";
- assigned: "still parked on 'forge-operator-handoff'".

Both times the card ends `ready/forge-operator-handoff`, which is the right
place for a human chunk, and the script reports it as a failure (lines 83–93).
`lane/lane-handoff-is-fail-closed` covers the operator path against stubs
only. *Triaged at S7's opening:
promoted to row S6c, with P16.* *Fixed in S6c, in three places:
- `lane-handoff.sh` gives an unassigned card the sentinel before it unblocks
  it, so the kernel records an implementer and a bounce lands the card on
  `ready/forge-operator-handoff`.
- `bounce.sh` accepts the sentinel as a human chunk's implementer, and reports
  "back with the operator".
- The digest lists such a card under "waiting on you" (`returned:`), and no
  longer counts it in flight.

`verifier/a-human-chunk-can-be-bounced` executes the whole loop on the
installed kernel with the real scripts: the bootstrap's card, a bounce, the
digest, a second handoff, a hold, and `bounce.sh`. Before the fix it failed
with this exact `handoff-integrity` refusal.*

*Triaged at S7's opening (2026-10-02):*
- *P16 is promoted to row S6c, with P21, ahead of run A. Run A's seeded defect
  goes through CHUNK-5.*
- *P15 is **closed without a pin**, by the operator's decision. Claude Code
  and Codex stay current, and run A records the versions instead. Its dated
  note above also corrects its claim about run A.*
- *P17 sits in S3b's PR (#84), which lands before run A.*
- *P3, P7, P18, P19 and P20 stay where they were, since none is on run A's
  path.*
- *P10(1) and (2) stay open. (1), `--dry-run`, is not used in run A. If (2)
  bounces a run A chunk on an environment-red union, that bounce is a finding,
  triaged then.*
- *P9, P10(4)–(5) and P14 stay with S8. P14 does not arise in run A, because
  `GATE-M1` is not completed.*
- *P11 and P12 stay with S13.*
- *P22 is new and waits for the next change to either script. S6c's opening
  decides whether S6c, which touches the digest, takes it.*

*Triaged at S6c's opening (2026-10-02):*
- *P16 and P21 are S6c's items.*
- *The review that merged S7's registration (#85) found two defects in
  `docs/run-a.md`. Both are folded in here, because the protocol is open to
  edits until `RUN_START` and S6c rewrites its S-1 steps anyway:*
  - *the delivered digests are named `<date>_<time>.md`, not `<date>.md`;*
  - *`$RUN_START` was used as a shell variable that nothing set.*
- *P22 stays open. S6c touches `digest.sh` but not `merge-watcher.sh`, and
  fixing one header would leave the two disagreeing.*
- *Everything else stays where S7's opening left it.*

**P23 (S6c). Run A's *Inputs* registers a Hermes hash that moves every
morning without an update.** `hermes --version` prints `upstream <sha>`, and
that sha is the checkout's last-fetched `origin/main`, not what is installed.
The `hermes-daily-watch` cron (`30 8 * * *`) fetches it every morning:
`~/.hermes/scripts/hermes-watch.sh` runs `git fetch origin` (line 111). Read
on 2026-10-02:

```
$ hermes --version
Hermes Agent v0.21.5 (2026.9.24) · upstream 00373b53 · local 1a3bee0e (+1 carried commit)
$ git -C ~/.hermes/hermes-agent reflog show origin/main --date=iso -3
00373b5376 refs/remotes/origin/main@{2026-10-02 08:31:08 +0200}: fetch origin: fast-forward
a4bd966aee refs/remotes/origin/main@{2026-10-01 08:31:11 +0200}: fetch origin: fast-forward
f42f579cf8 refs/remotes/origin/main@{2026-09-30 08:32:18 +0200}: fetch origin: fast-forward
```

The installed tree has not moved: `HEAD` is still `1a3bee0e`, whose reflog
last moved on 2026-09-24. `docs/run-a.md` registered `upstream a4bd966a`, and
its *Inputs* say a difference at launch is a stop. Read literally, the operator
stops run A over a fetch. Fix shape: the Hermes row compares
`local 1a3bee0e (+1 carried commit)` only, and records `upstream` without
comparing it. It is a one-line edit, and the protocol is open until `RUN_START`.
Triage before `RUN_START`. *Folded into S6c at its close, because no session
opens between S6c and `RUN_START` to triage it. S6c's opening folded in two
`docs/run-a.md` defects on the same ground. The Hermes row now compares
`local` only. Every other* Inputs *row read back unchanged on 2026-10-02: the
driver pin, the product at `388d78d` (clean), both switches unset, the
gateway's four values, and both crons.*

**P24 (run A, attempt 1). Neither the lane's program nor the verifier's can
move its own card: Hermes fences every process a worker's terminal starts.**
Run A launched at 2026-10-03T07:43:39Z. Codex finished CHUNK-1 in eleven
minutes, with the branch pushed at `ad3fd63` and PR #2 green. The card never
reached the verifier. `lane-handoff.sh`'s `hermes kanban request-review` exited
1 with `kanban: delegate_task child contexts cannot mutate Kanban tasks via the
CLI`. The driver blocked the card with the envelope's reason, and run A halted
under its stop rules.

The mechanism, on Hermes 0.21.5 (local `1a3bee0e`):
- The terminal tool builds every child's environment through
  `delegated_child_subprocess_env` (`tools/environments/local.py:284`).
- For a dispatcher worker, that strips `HERMES_KANBAN_TASK`, `_RUN_ID` and
  `_CLAIM_LOCK`, and sets `HERMES_DELEGATED_CHILD_CONTEXT` to the board root.
- Under that marker every `hermes kanban` mutation refuses: at the CLI
  (`hermes_cli/kanban.py:152`) and in the database layer
  (`kanban_db.py::_assert_not_delegated_child_mutation`).

This is the kernel's documented contract, not a bug. "A task assignment belongs
to the dispatcher worker, not to every program it starts", and a worker ends its
run through one lifecycle tool (`kanban-worker-lanes.md`, *Descendant process
scope*). The fence predates registration: Hermes commit `a7dcf97` is in every
kernel this Mac has run since 2026-08-27. So no Input moved. The defect is
Forge's, latent since S2 made the handoff a program.

The same run hit it three more ways:
- `lane.sh` first exited 2, because `HERMES_KANBAN_TASK` had been stripped. The
  driver improvised `export HERMES_KANBAN_TASK=… HERMES_KANBAN_RUN_ID=1` and
  happened to get both right.
- Every heartbeat `lane.sh` sent failed.
- The verifier was next. Its SOUL passed `--chunk "$HERMES_KANBAN_TASK"`, and
  `prejudge-review.sh` transitioned the card through the CLI.

`lane.sh`'s PARK comment would also have failed, silently.

Why nothing caught it:
- `verify` and `commission` ran these scripts from an ordinary shell, which
  carries no fence.
- `state.md` listed the gap ("No dispatcher-spawned driver has run them yet").
- No board on this Mac had ever recorded a review handoff.

Evidence is in `~/dev/the-squatfather/.forge/run-a-attempt-1/`: the driver's
transcript, the lane's tmp dir, a board copy, the card and PR #2. *Promoted to
S6d at the halt.*

**P27 (S6d). `lane/terminators-match-the-substrate` is blind on the installed
Hermes.** With `--with-hermes` it fails on `main` @ `6ab619f`:
"toolsets-source-yielded-no-kanban-tools". The installed `toolsets.py` moved,
and the reader extracts nothing. Without the flag the case skips, so the 12-skip
baseline hides the failure. It is the only check that matches the `forge-lane`
terminator table against the kernel's tools, and that is the table S6d rewrote.
*Folded into S6d at its close, because no session opens between S6d and run A's
relaunch to triage it.*

**P28 (S6d review). Hermes force-loads its generic `sdlc-review` skill into
every review claim.** `kanban_db_dispatch.py` (~2083) appends `sdlc-review` to a
review claim's skills. `kanban.review_dispatch` defaults to true and is unset on
this host. That skill and the verifier SOUL disagree:

| | `sdlc-review` | Verifier SOUL |
|---|---|---|
| The diff | Read it | Never read it |
| An approval | `kanban_complete` | Recommend-only holds with `kanban_block` |

A cheap driver that followed the skill could complete an unmerged PR's card,
which is ADR-0008's failure. No verifier had ever been dispatcher-spawned, and
every verifier case claims its review directly, so nothing saw it. Adding the
skill to `skills.disabled` is not a fix: `forge-lane` is already disabled for
the verifier, so both preloads would be missing, and
`finalize_preloaded_skills` would crash every verifier spawn.

*Folded into S6d at its close (review F6), on the same ground as P27. Measured
in an isolated `HERMES_HOME` with Hermes's own `sync_skills` and
`build_preloaded_skills_prompt`:*
- *A profile-local `skills/devops/sdlc-review/SKILL.md` wins, because the
  profile's skills dir is searched before external dirs and the bundled copy.*
- *Hermes's re-sync treats that file as user-customised and leaves it alone.*

*So `forge-verifier` now ships an identity-only shim that `profiles-bootstrap.sh`
installs. `hermes skills reset` restores the generic copy (a simulated `hermes update` re-sync left the shim alone);
`config/skill-shim-in-sync/forge-verifier` turns red when that happens.*

**P30 (run A attempt 2, rehearsal 1). A lane is handed a branch name that GitHub
has already spent, and only finds out after the paid run.** Rehearsal 1 ran
Codex, passed `make check`, pushed `46fabde`, and then blocked: `lane.sh`
485-507 adopts an OPEN PR, creates one when there is none, and blocks on a CLOSED
or MERGED one. `chunk/hello-1-greet` carries MERGED PRs #1, #3 and #5, and
deleting the branch frees nothing, which the 2026-10-26 pre-launch amendment had
assumed. The arm dates from S2 (`68724a4`, 2026-09-26), after all three PRs, so
the earlier rehearsals that reused the name never met it. Run A's own CHUNK-1 was
next: its computed branch has PR #2, CLOSED on 2026-10-27 by attempt 1's cleanup.
Evidence and the corrected procedure: `docs/run-a.md`, Amendments, 2026-10-27.

*Closed 2026-10-27 by `slice/bootstrap-branch-suffix` (#90; code commit `bdd1461`, reviewed in `87d772b`).*
- `board-bootstrap.sh … --branch-suffix <s>` appends `-<s>` after the slug cap,
  in every mode.
- Before it creates any card it asks GitHub (`gh pr list --state all --head
  <branch>`) and `origin` about each branch it is about to hand out, and refuses
  with **exit 3** when a name has a PR in any state or exists on the remote. It
  exits **2** when it could not ask, and **1** for a bad suffix. A card already on
  the board passes, so a later full run does not re-ask about the root.
- Caveats, all recorded in the amendment: a refusal can leave an empty board
  behind; the suffix must be identical on every bootstrap run of one board;
  interactive cards and gates carry no branch, so the suffix does not reach them.
- Added in the final review of the PR: the second caveat is now enforced. After a
  card is created or returned, the full and root-only modes read its
  `branch_name` back, and a card the board already holds under a different
  suffix stops the run with **exit 4** naming both branches
  (`bootstrap/card-with-another-branch-exits-4`). The `--hello` block's cleanup
  trap is installed before its guard, so exit 2 and 3 leave no temp file behind
  (`bootstrap/hello-cleans-its-temp-files-on-a-refusal`). The operator guide,
  the staged-run guide and the README now describe the flag, the guard and exits
  1, 2, 3 and 4.
- The rule it enforces: every attempt uses branch names never used before,
  whatever their PR state. `make verify` at `bdd1461` measured 547 passed / 0
  failed / 11 skipped; that is a historical reading, and the slice's head now reads
  more (P31).

**P31 (run A attempt 2, after rehearsal 1). A template that ships no lock takes
whatever the index serves the day it is stamped, and pytest-bdd could not read
pytest 9.2.0.** pytest 9.2.0 reached PyPI on 2026-10-27 at 21:30 UTC and renamed
the private `FixtureManager._arg2fixturedefs` to `_arg2node2fixturedefs`.
pytest-bdd, 8.1.0 and 9.0.0 (the latest), reads the old name
(`_arg2fixturedefs`, in `pytest_bdd/scenario.py`), so every test run in a project stamped after that
hour crashed with `AttributeError`. The python-service template's dev group had
floors only (`pytest>=8`), shipped no `uv.lock`, and `make setup` runs a plain
`uv sync`. Six cases failed on a pristine `main`: `template/check-green`,
`template/bootstrap-push-allowed`, `template/chunk-branch-push-allowed`,
`verifier/merged-tree-prepares-a-real-project`,
`verifier/mutation-probe-finds-unobserved-lines` and
`verifier/mutation-probe-mutation-is-caught`. A product with a committed lock is
unaffected: Squatfather and hello-forge both hold pytest 9.1.1.

*Closed 2026-10-28 by `slice/bootstrap-branch-suffix` (#90).*
- The template's dev group pins `"pytest>=8,<9.2"`, with a comment that names the
  reason and the condition for lifting it: a pytest-bdd release that supports
  pytest 9.2, and a recheck of PyPI first.
- `template/pytest-capped` parses the stamped requirement and asserts it excludes
  9.2.0, then asks the venv `make setup` built which pytest it resolved and
  asserts that is below 9.2. Mutation-checked: with the cap put back to
  `pytest>=8`, that case and the three `template/` cases above go red; restored,
  green.
- `make verify` on the slice measured 551 passed / 0 failed / 11 skipped.
- Not fixed, by design: a lockless template will meet the next private-API
  rename the same way. A lock in the template would answer it, and would
  trade it for stale pins in every product; unscheduled.

**P32 (final review of #90). A check that asserts an absence read a marker that
had been renamed.** `lane/graph-parents-are-atomic` ends by asserting that the
bootstrap's full mode has no `hermes kanban … link` pass, and it took "full mode"
to be whatever follows a `# full mode:` line. That line became `# full/root-only
mode:` in epic 8, so the `sed` printed nothing, the `! … | grep` passed on
nothing, and the clause had judged an empty string since then. The first four
clauses (greps for the atomic create) still ran, which is why nothing turned red.
Found by a reviewer reading the case against the script.

*Closed 2026-10-28 by `slice/bootstrap-branch-suffix` (#90).*
- The section is extracted first, from `# full/root-only mode:`, and an empty
  extraction is a failure of its own (F65), not a pass.
- Mutation-checked both ways: renaming the marker turns the case red, and
  appending a `hermes kanban --board "$BOARD" link a b` after it does too.
- The same shape elsewhere is not swept here: any `! … | grep` over an extracted
  region has this failure mode if its region can come back empty. Unscheduled.

**P33 (run A attempt 2, rehearsal 2). `board-bootstrap.sh --hello` named a branch
the lane's own envelope check refuses, and no case paired the two.** Rehearsal 2 ran
Codex, passed `make check`, pushed `093c30c` and opened PR #7, and then blocked at the
hand-off: `other: the completion envelope failed its contract — branch: id does not
match chunk_id`. The lane derives `chunk_id` from the card title (`CHUNK-HELLO-1`,
`lane.sh` 272) and `validate-metadata.py` 365-368 requires the branch to start
`chunk/HELLO-1-`, case-sensitively. `--hello` built the lower-case literal
`chunk/hello-1-greet` (since `2947ceb`, 2026-07-27), with P30's suffix after it.
`branch_for` keeps the id's case, so only `--hello` disagreed; run A's own ids are
numeric. The check was digits-only until `9b984bf` (PR #51, 2026-09-01), and the lane
program that calls it dates from `68724a4` (2026-09-26), so hello had never met it:
rehearsal 1 stopped at the merged-PR arm, one step earlier. No verify case paired
`CHUNK-HELLO-1` with the branch the bootstrap emits: the gate's shape table uses a
lower-case `CHUNK-hello-1` title, and the envelope id-shape rows covered C10, C9.1
and 7. Evidence and the corrected procedure: `docs/run-a.md`, Amendments, 2026-10-28
(amendment 3). The reached-and-not-reached record of the rehearsal is in the same
file, under *Results*.

*Closed 2026-10-28 by `slice/hello-branch-case` (code commit `909da2b`).*
- `--hello` builds `chunk/HELLO-1-greet` (the id keeps the title's case), then the
  suffix as before. The slug stays `greet`; `branch_for`'s title slug is not used.
- `bootstrap/hello-branch-satisfies-the-envelope-contract` is the producer/consumer
  check. It takes the title and the branch `--hello` emits under the stubs, derives
  `chunk_id` with the lane's own `sed` (asserted against `lane.sh`, so the copy
  cannot drift), builds a minimal valid envelope from `chunk-valid.json`, and requires
  `validate-metadata.py` to accept it. Mutation-checked: with the lower-case literal
  restored it fails with the production message, `branch: id does not match
  chunk_id`, and so do `hello-branch-takes-the-suffix` and the spent-name seed in
  `hello-cleans-its-temp-files-on-a-refusal`; restored, all green, and `git diff`
  carries no mutation.
- Rows added beside it: `metadata/chunk-id-is-not-digits` takes `CHUNK-HELLO-1` on
  `chunk/HELLO-1-greet-a2c` (passes) and on `chunk/hello-1-greet-a2c` (fails);
  `prejudge/branch-name-reads-real-chunk-ids` takes `chunk/HELLO-1-greet-a2c` with a
  `CHUNK-HELLO-1:` title and `.chunk` `CHUNK-HELLO`;
  `template/branch-name-judges-by-argument` takes `chunk/HELLO-1-greet-a2c`.
- `lane.sh`, `validate-metadata.py`, `prejudge.sh`, the verifier, the profiles and the
  skills are untouched: the runtime a lane executes is byte-identical. Only the
  bootstrap, which the operator runs, changes, so the fix needs the deploy before
  rehearsal 3's R2.
- `make verify` measured 553 passed / 0 failed / 11 skipped on the slice (the total
  includes one `metrics/live-schema-has-fixture-columns` row per live board, so it
  follows the boards), and `./scripts/verify.sh bootstrap --with-hermes` 32 / 0 / 0.
- Not fixed, by design: the hello branch is a literal in the script, so a card
  created outside the script by hand can still disagree with its title; R2's second
  readback in the amendment checks the live card for exactly that.

**P34 (run A attempt 2, rehearsal 4). A worker's driver model retypes the call its
program names, and when it drops an argument the card ends up where nothing is
watching.** Rehearsal 4 (2026-10-28, board `hello-rehearsal-a2d`, card `t_6e076ae7`,
PR hello-forge#9) ran the lane to a hand-off. `lane.sh`'s envelope named
`kanban_request_review` with `{task_id, summary, metadata, reviewer:
"forge-verifier"}`; the driver (z-ai/glm-5.3-flash) called it with `{summary,
metadata, artifacts: []}`: no `task_id`, no `reviewer`, an `artifacts` it invented.
Hermes's `request_review` falls back to the card's `_prior_reviewer`, which is `None`
on a first hand-off, so the card went `review` still assigned to `forge-codex-lane`;
the dispatcher claimed it from `review` for the lane, and `lane.sh` 260-267 (at `cc00a87`) blocked it
(`other: handoff-integrity — card t_6e076ae7 was claimed from review by its own
implementer, so its last hand-off named no reviewer`). In rehearsal 3 the same driver
copied every argument, so the failure is intermittent. No reviewer default exists
anywhere (no card field, no config key; `kanban_create` takes no reviewer), and the
tool's result, `{ok, task_id, run_id, status}`, does not say where the card went. The
same weakness sits on every relayed call: `kanban_block` (`reason`, `kind`) from
`lane.sh`, from `prejudge-review.sh`'s substrate blocks and from its `merge-pending:`
hold; `kanban_request_changes` (`reason`); `kanban_complete` (`metadata`); and every
envelope's `on_error`, which is always a `kanban_block`. The driver's raw call is in
`docs/run-a.md`, *Results*, rehearsal 4. Evidence and the corrected procedure:
`docs/run-a.md`, Amendments, 2026-10-28 (amendment 4).

*Closed 2026-10-28 by `slice/driver-call-hook` (code commits `c70d605`, `49be7ec` and `3d0c235`; the probe is `a6d1f60`).*
- **Measured first** (`scripts/fixtures/worker-ctx.py hook-probe`, an isolated
  `HERMES_HOME`, the real `shell_hooks.register_from_config` and
  `model_tools.handle_function_call`; field-notes entry *A `pre_tool_call` shell hook…*).
  A hook's stdin is `{hook_event_name, tool_name, tool_input, session_id, cwd, profile,
  extra}`; a worker loads its profile's `hooks:` through `--accept-hooks` →
  `_prepare_agent_startup` → `register_from_config`; `{"action":"modify","args":…}`
  shallow-merges and both agent-loop paths honour it. **But the hook script's
  environment is fenced like the terminal's: `HERMES_KANBAN_TASK`, `_RUN_ID` and
  `_CLAIM_LOCK` are scrubbed from it, and nothing on stdin carries the kanban task id**
  (`extra.task_id` is a fresh uuid in a `chat -q` worker). The brief's key, board + task,
  was not available; the session stopped there, and the operator chose the key below.
- **The key is board + profile + workspace.** `HERMES_KANBAN_BOARD`, `HERMES_PROFILE` and
  `HERMES_KANBAN_WORKSPACE` survive the scrub identically in the terminal the program ran
  in and in the hook; the hook's stdin `profile` is checked against `HERMES_PROFILE`, and a
  disagreement means no record. The profile is in the key because the lane and the verifier
  work the same card in the same worktree. `HERMES_SESSION_ID` was rejected as the key:
  context compression rotates it. The record also carries the task id, and when the
  workspace basename has a task id's shape (`t_xxxxxxxx`) the hook requires it to match.
- **The program records, the hook enforces.** `forge-state.sh` holds the record
  (`forge.pending-call.v1`: `task_id`, `board`, `profile`, `workspace`, `pid`,
  `written_at`, `used`, `terminate`, `on_error`), written atomically from `envelope()` in
  both `lane.sh` and `prejudge-review.sh` beside the host copy of the hand-off
  (`lane-sessions/`). Each program **deletes its own profile's record for its workspace at
  its very start**, so a run that dies before it names a call leaves none. The hook
  (`scripts/driver-call-hook.sh`, reached only as `~/.forge/repo/scripts/driver-call-hook.sh`)
  rewrites the driver's call to the record's complete arguments and sends every declared
  parameter the record lacks as `null`, so an invented `artifacts`, `kind` or `task_id`
  cannot survive the shallow merge. An undeclared key is left for Hermes to refuse
  (`Nothing changed`). `profiles-bootstrap.sh` writes the `hooks:` block into
  `forge-codex-lane` and `forge-verifier`, and reads it back whole. The reviewer is the
  record's, so `FORGE_LANE_REVIEWER` needs nothing in the hook.
- **Every failure leaves an exit, and the hook is deliberately not `fail_closed`.** A
  `fail_closed` hook on `kanban_block` would turn any fault into a refusal of every
  terminal call, and the card would sit `running` until the 1800 s timeout. Instead:
  a missing, crashing or slow hook script, no record, an unreadable or malformed record,
  a stale one (older than `FORGE_PENDING_MAX_AGE_S` = 2100 s: the 1800 s terminal timeout
  and a margin; or from the future), another profile's, or one whose workspace field is
  not this workspace — the driver's own call goes through. A record for another task (the
  workspace basename is a task id that is not the record's) blocks the three hand-off tools
  with a message and lets `kanban_block` through unchanged. A tool that is not the
  program's `terminate` or `on_error` is refused with a message naming the right one,
  except `kanban_block`, which is never refused: it is rewritten to `on_error` when that is
  a block, to `terminate` when the program's own call is the block (the record counts its
  rewrites, so a record that names a block for both gets `terminate` first, then
  `on_error`), and left as the driver wrote it when the record plans no block.
  A call Hermes refuses with `Nothing changed` (an undeclared key) is not counted, so the
  retry of a hold is still the hold. **Exit code 2 is a block in Hermes whatever
  `fail_closed` says**, `kanban_block` included, and bash ends a failed run on 1 or 2, so the
  script runs its body in a subshell, keeps its output only if it is a JSON object, and
  always exits 0; a case drives copies that exit 2 and that hit an unbound variable, with a
  hook that is only `exit 2` as the control.
- **Staleness without a run id.** The hook cannot see the run id either, so a record's age,
  the program's delete-at-start and a **session guard** stand in for it. `FORGE_HOOK_NOW` pins
  the hook's clock for fixtures. A record left by a lane run that finished stays until the
  lane's next run in that workspace deletes it, or 2100 s pass; the verifier's record is a
  different file. The window between a re-claim and the program's start is closed by the
  session guard (added after the PR's review): the program also records `HERMES_SESSION_ID`,
  which the terminal and the hook both see (it is the hook's stdin `session_id`), and the hook
  treats a record from another session as no record, so a driver that calls a terminal tool
  before it has launched the program of a re-claimed card gets its own call. Context compression
  rotates the session id, which turns the record unusable and leaves the driver its own
  arguments: fail-open, not a trap. With no id on the program side the field is not written and
  the comparison is skipped.
- **Verified** (all against the real kernel in an isolated `HERMES_HOME`, the hook reached
  through a fake `HOME` whose `.forge/repo` is the checkout, so the literal form is what
  runs): `verifier/the-hook-restores-the-handoff` (the rehearsal-4 arguments land `review`
  on `forge-verifier`; with the hook removed they land on `forge-codex-lane`),
  `…-restores-the-verifiers-calls`, `…-refuses-a-record-that-is-not-this-runs`,
  `…-policy-keeps-an-exit-open`, `…-neutralises-keys-the-driver-invents` (including a table
  of declared keys compared with the installed schemas),
  `…-lane-and-review-claims-share-one-workspace` (a `--workspace worktree` card through the
  real dispatcher tick: both spawns get `<repo>/.worktrees/<task id>`),
  `lane/the-program-records-its-call`, `lane/the-hook-is-reached-through-forge-repo`,
  `config/profiles-carry-the-driver-call-hook` and `config/preflight-reads-the-hook-block` (the
  profile branches and the `--check` line of `preflight.sh`, cut out and run on a stubbed config
  read). `make preflight` reads both profiles'
  `hooks.pre_tool_call` and runs the hook's `--check`. Mutants, each applied to a *copy* of the worktree (the worktree itself was never
  mutated) and each reddening the case named: the hook script deleted (the four verifier
  cases that send a call through it, and `…-neutralises…`); the age guard removed
  (`…-refuses-a-record-that-is-not-this-runs`); the foreign-task refusal removed (the same);
  the profile left out of the key and out of the record check (the same); declared keys no
  longer nulled, and a declared key missing from the hook's table (`…-neutralises-keys…`);
  `used` never counted, counted for a call Hermes refuses, a wrong tool passed instead of
  refused, the body run without its subshell, and the `HERMES_REAL_HOME` fallback root dropped (all
  `…-policy-keeps-an-exit-open`);
  `lane.sh` not recording, `lane.sh` not clearing (`lane/the-program-records-its-call`);
  `prejudge-review.sh` not recording, not clearing (`…-restores-the-verifiers-calls`); the
  bootstrap not installing the hook (`config/profiles-carry-the-driver-call-hook` and four
  verifier cases), writing `fail_closed: true` (that case, and the bootstrap's own readback
  fails) and writing a bare path (that case and `lane/the-hook-is-reached-through-forge-repo`);
  the session comparison removed (`…refuses-a-record-that-is-not-this-runs`), the stdin-profile
  agreement removed (`…policy-keeps-an-exit-open`), each of preflight's missing-block, matcher,
  `fail_closed` and `--check` branches removed (`config/preflight-reads-the-hook-block`), the
  session field not written (`lane/the-program-records-its-call`),
  and P35's `init` put back (`bootstrap/init-does-not-touch-the-current-board`). A hook that is
  only `exit 2` is the in-case control that Hermes refuses a block on that code.
- `make verify` measured **564 passed / 0 failed / 11 skipped** with `hello-rehearsal-a2d` live (the total
  includes one `metrics/live-schema-has-fixture-columns` row per live board, so it follows
  the boards: 563 with the baseline's seven), up from 552 by eleven new cases (lane 2,
  verifier 6, config 2, bootstrap 1); `./scripts/verify.sh bootstrap --with-hermes` 33 / 0 / 0.
  Per group in the full run: lane 64, verifier 38 (one skip, the opt-in replays), config 34,
  bootstrap 33.
- Not settled, by design: the hook cannot be proved against a real worker without a paid
  run, so rehearsal 5's R4 reads the verifier record's `used` count (the hook ran) and compares
  the program's named call, the driver's raw call in the session database and what landed.
  Residuals: a driver that keeps an invented, undeclared key gets `Nothing changed` on every
  retry, a shallow merge cannot delete the key, and the run ends at the timeout unless the
  driver drops it itself; a compression that rotates the session id mid-run leaves the driver
  its own arguments for the rest of that run; with no `HERMES_SESSION_ID` in the program's
  terminal the session guard is off and the old window (a terminal call before the program
  starts, within 2100 s of an earlier round) is back. The reviewer a record names is whatever
  `FORGE_LANE_REVIEWER` was in the lane's environment, not the hook's. A syntax error in the
  hook script is the one fault its own subshell cannot absorb, and `make validate` refuses it.

**P35 (run A attempt 2, rehearsal 3). `board-bootstrap.sh` initialised the wrong board.**
`hermes kanban init` ran at line 235 and `boards create` at 236. The new board does not
exist yet, so `get_current_board()` ignores the exported `HERMES_KANBAN_BOARD` (it honours
the variable only while that board exists, `kanban_db.py` 421-449) and falls through to
`~/.hermes/kanban/current`. Rehearsal 3's transcript shows it: `Kanban DB initialized at
/Users/goonlab/.hermes/kanban/boards/forge-ladder/kanban.db`, re-running the schema and
migrations on a board the rehearsal has nothing to do with. Rehearsal 4 shows the same line.
`boards create` already initialises the board it creates (`create_board` calls
`init_db(board=…)`).

*Closed 2026-10-28 by `slice/driver-call-hook`, in its own commit (`51802fa`).*
- The `init` line is gone; a comment says why. `bootstrap/init-does-not-touch-the-current-board`
  asserts that no `init` precedes the first `boards create` in the commands the bootstrap
  issues, and, under the installed Hermes in an isolated home, the two premises it rests on:
  an `init` run for a board that does not exist yet reports the *current* board's database,
  and `boards create` leaves the new board with its own database. Mutation-checked: with the
  line restored the case fails.

**P36 (run A attempt 2, rehearsal 5). A routed worker's `claude` had no OAuth token.**
Rehearsal 5 failed at R4: the verifier's judge call (`prejudge-review.sh`, the S5 control arm)
returned `is_error: true`, "Failed to authenticate: OAuth session expired and could not be
refreshed". The CLI had fallen back to an expired keychain login because
`CLAUDE_CODE_OAUTH_TOKEN` was not in its environment. Measured with Hermes' own code
(`docs/hermes-field-notes.md`, the trap "A routed worker loses every name the root `.env`
defines"): `_spawn_worker` calls `strip_launch_profile_env`, which deletes every name the launch
`~/.hermes/.env` defines unless `agent/secret_scope.py` lists it as global, and this token is not
listed; the worker reloads only its own profile `.env`, which carries no token line. For
`forge-verifier`, `forge-prejudge` and `forge-codex-lane` the token is present before the strip and
absent after it. Nothing caught it because T1 (amendment 4) built its own stripped environment by
hand and T2 accepted a profile `.env` with no token line as "inherits the root's", which is false
for a routed profile, and because `make preflight`'s token checks are presence-only and said
"covered by inheritance" in a comment and a WARN.

*Closed 2026-10-29 by `slice/claude-p-token-fallback`.* The user chose the repair: Forge's
scripts load the token, Hermes is not patched, and no token line goes back into a profile `.env`.
- `scripts/claude-token.sh` (sourced, beside `forge-state.sh`) defines a `claude` function. When
  `CLAUDE_CODE_OAUTH_TOKEN` is unset or empty it reads that one line from the ROOT `.env` (a
  `HERMES_HOME` directly under `profiles/` resolves to its parent; unset is `$HOME/.hermes`),
  accepting the forms Hermes' own tokenizer accepts, never `source`s the file, exports the token
  inside a subshell that `exec`s the real `claude`, and switches xtrace off first. A token already in
  the environment wins. There is one `claude` call site a worker can reach, `prejudge-review.sh`
  (the verifier, and the legacy `forge-prejudge`); the lane, digest and orchestrator call none, and
  `preflight.sh`'s probes read the token themselves. The call site is wired by the function, not by
  an edit to its pinned lines, so `prejudge/scorer-is-the-control-arm` is unchanged.
- Four `verifier/` cases (`claude-token-reaches-the-claude-child`, `…-every-claude-call-site`,
  `…-mutation-is-caught`, `…-the-judge-call`) run the helper and the real program with the token
  unset against a stub that records presence and equality to a fixture and never a value. The wiring
  case fails, it does not skip, if a call site stops sourcing the helper, the helper disappears, a
  SOUL or skill calls `claude -p` directly, or the scan finds nothing. Eight mutants (no fallback, a
  clobbered token, the profile `.env` read, first-line-wins, the token left in the caller's
  environment, xtrace left on, an unsourced call site, a missing helper) each redden a case.
- `make preflight` section 12 runs `scripts/worker-env-probe.py`: Hermes' own functions build each
  forge profile's worker environment, including `strip_launch_profile_env`; a stub `claude` is run
  bare (the control) and through the helper; digests are compared inside the probe and nothing
  secret is printed. A Hermes function that moved is a FAIL ("could not run"), never a skip. It would
  have caught rehearsal 5. On this machine: bare `claude` absent, through the helper delivered, for
  all three profiles.
- Not done, by design: a root `.env` name other than this token that a script needs in a routed
  worker is lost the same way and is not handled; and the real worker's terminal reading the root
  `.env` is proved by rehearsal 6, not by anything that spends no tokens.

**P37 (run A attempt 2, rehearsal 6 and the first commission). The lane's Codex could not commit inside its own sandbox.**
Rehearsal 6 PASSED (board `hello-rehearsal-a2f`, card `t_a52f3935`, hello-forge PR #11 held
`merge-pending:`, judge opus, approved with 0 findings at $0.4635, `R4HOOKOK=1`), and it proved
PR #93 live: the judge authenticated. Reading its Codex rollouts afterwards for another reason
showed that the lane had *not* committed inside its sandbox. codex-cli 0.164.0 (installed
2026-10-25; 0.157.1 before it) no longer lets a `workspace-write` sandbox write a linked
worktree's own gitdir, `<common>/worktrees/<name>/`, when only `--add-dir <common>` is granted:
`git add` dies on `Unable to create '<common>/worktrees/<name>/index.lock': Operation not
permitted`. Measured with `codex sandbox` (no model call) in a lab under `$HOME`:
`writable_roots=[common]` fails, `[common, gitdir]` succeeds, `[gitdir]` alone passes the lock but
cannot write objects. The first commission of attempt 2 (precondition 7, run from `~/dev/forge`
with `--with-codex`) failed on the same thing, in `substrate/codex-worktree-commit`: overall FAIL,
563 passed / 5 failed / 10 skipped, four of the failures being `config/external-dirs` because it
was not run from the runtime checkout.

*Why nothing saw it.* The lane in rehearsals 1 to 6 hit the denial every time and still committed,
because `~/.codex/config.toml` carries `approvals_reviewer = "auto_review"`: a guardian sub-thread
approved an escalated retry (`sandbox_permissions: "require_escalated"`), and the outcome was
identical to a run that never needed it. The Codex desktop app rewrites that file (F22 is the same
file), so run A would have rested on a setting nobody had pinned. The only paid check that tests
the grant, `substrate/codex-worktree-commit`, needs `--with-codex` and so ran for the first time
on 0.164.0 in the commission.

*Closed 2026-10-30 by `slice/codex-worktree-gitdir-root`.* The user chose the repair: grant both
roots.
- `scripts/codex-run.sh` resolves the grant once (`resolve_sandbox_roots`: the common dir, and the
  worktree's `git rev-parse --absolute-git-dir` when it differs, so a main checkout grants one
  root and no duplicate) and uses it on the fresh path (`--add-dir` per root) and the resume path
  (`sandbox_workspace_write.writable_roots=[...]`). `codex-run.sh --print-sandbox-roots
  <workspace>` prints it and calls no model; the preflight probe and the paid verify probe both
  read it from there rather than carrying a copy.
- Seven `quota/` cases drive the real runner against a stub `codex` that records its argv one
  word per line, and derive the expectation from git itself: both roots on both branches for a
  linked worktree, one root in a main checkout, `--print-sandbox-roots` agreeing with the argv
  (and printing nothing on stdout when it fails), and four mutants (the gitdir dropped on the
  fresh path, dropped on the resume path, never resolved, and a main checkout's single root
  granted twice), each of which reddens a case. A mutation that changes nothing fails, it does
  not skip.
- `make preflight` section 13 builds a throwaway linked-worktree lab under `$HOME`, takes the
  roots from `codex-run.sh --print-sandbox-roots`, and runs `codex sandbox` with exactly them:
  `git add` + `git commit` must succeed. The control grants the common dir alone and must be
  denied on this Codex; if it unexpectedly passes that is a WARN, not a FAIL. A missing
  `codex sandbox`, a changed CLI shape, a runner printing fewer than two roots, or a lab that
  cannot be built is a FAIL. It honours `FORGE_CODEX_BIN`, records `codex --version`, and has no
  escalation path to borrow from. Each of its branches was exercised against a fake `codex`.
- `scripts/codex-rollout-check.py` reads a real run's rollouts for one worktree (matched by `cwd`
  inside a time window) and fails on `index.lock': Operation not permitted`, on an escalated tool
  call, on a `guardian_review` sub-thread, and, with `--expect-root`, on a root the runner meant
  to grant that the recorded `sandbox_policy.writable_roots` lacks; finding no rollout is exit 2,
  never a pass. Five `quota/` cases hold those apart (the schema prose that names
  `require_escalated` in every rollout is not an escalation). Run on rehearsal 6's rollouts it
  reports the denial, two escalated calls, the guardian thread, and recorded roots of the common
  dir alone: it would have caught rehearsals 1 to 6. It is rehearsal 7's extra pass check.
- *Blast radius.* The lane's audit (`scripts/lane-blast-radius.sh`) was checked against the new
  grant. The gitdir is a subdirectory of the common dir, so by path the grant names nothing the
  common-dir grant did not already name, and on 0.157.1 it reached it: against 0.157.1 the
  exposure is unchanged. On 0.164.0 it is a real widening, though: the sandbox could not write
  `config.worktree`, `HEAD`, `commondir` or `hooks/` there before and now can. Against what
  rehearsals 1 to 6 actually ran (an escalated, unsandboxed retry) it is still narrower. The
  audit catches those surfaces: `config.worktree`, where the lane's per-worktree
  `core.hooksPath` lives, through `git config --worktree` (`worktree-config-edited`; a new case
  writes the file directly, as a sandboxed Codex would, and asserts that reading); `hooks/`, the
  per-worktree hooks directory (`hooks-edited`); `HEAD` (`branch-changed`); and `commondir`
  (`common-git-changed`, a new case repoints it). The index and logs are Git's own task-commit
  surfaces. Measured on this machine: `make verify` 577 passed / 4 failed / 11 skipped from the
  worktree (the four `config/external-dirs` cases fail there by design; 563 + the 14 cases this
  PR adds), expected 581 / 0 / 11 on the deployed `main` at 7 boards; `make preflight` PASS 114 /
  WARN 2 / FAIL 0 on the committed, clean worktree, section 13 being two of the PASSes.
- Not done, by design: `codex exec`'s mapping of two `--add-dir` flags to two writable roots is
  proved by no free check (`codex exec --help` says only "Additional directories that should be
  writable"; the probe uses the `-c` form). Rehearsal 7's `--expect-root` reading is its first
  proof, and the commission's `substrate/codex-worktree-commit` its second. **Proven live by rehearsal 7 (2026-10-30):** the lane's
  rollout recorded both `writable_roots`, the common dir and `.git/worktrees/t_70dbba8e`, with
  denial 0 and escalation 0, and the lane committed with no escalation. The commission's
  `substrate/codex-worktree-commit` remains the second proof, still to run.

**P38 (run A attempt 2, after P37). The lane's Codex ran under whatever approval policy user config gave it.**
P37's repair grants the sandbox both git roots, so the sandbox alone should let the lane commit.
It did not stop the same escape from being available: `scripts/codex-run.sh` left Codex's approval
policy unstated, so the lane inherited Codex's default plus `approvals_reviewer = "auto_review"`
from `~/.codex/config.toml`, a file the Codex desktop app rewrites. That is what approved the
escalated `git add` and `git commit` in rehearsals 1 to 6 (the rollout of rehearsal 6 records
`approval_policy: on-request`). The user decided the lane must state the policy itself, as F22
made it state the model.

*Written 2026-10-30 on `slice/codex-approval-never`. **Closed 2026-10-30: met on the fresh path; the resume path is unexercised.** PR #95 merged as `59c0ba1` and is deployed. Rehearsal 7 (board `hello-rehearsal-a2g`, card `t_70dbba8e`) is the live proof: its rollout check printed `approval_policy recorded by the lane's Codex: ['never']`, with denial 0, escalation 0 and no guardian review, and `R4ROLLOUTOK=1`. That proves `codex exec` does not override the pin. **Not proven, and not closed:** `codex exec resume`. The card neither parked nor bounced, so there was one fresh exec and one rollout; the resume pin stays argv-only, held by the stub-recorded `quota/` case and its mutants. It is tracked here: the first live park or bounce reads it, because `--expect-approval never` covers resumed turns, and until then P38 is not fully proven. That first test is not remote: run A's seeded defect S-1 and drill D-1 make a bounce expected, so it will come mid-run, after Launch. After the first park or bounce of run A, the operator runs `codex-rollout-check.py --expect-approval never` (R4's `--cwd`/`--since`/`--until`/`--expect-root` form) on that card's rollouts before judging its next verdict or digest, and a FINDING (or exit 2) there is a stop (`docs/run-a.md` amendment 8). `docs/run-a.md` amendment 8 records the run.*
- `scripts/codex-run.sh` passes `-c 'approval_policy="never"'` on the common path of `build_argv`,
  so it reaches `codex exec` and `codex exec resume`. `codex exec` has no `-a` flag on codex-cli
  0.164.0; `-c` is the form both share. Under `never` a command the sandbox refuses is a plain
  failure returned to the model, not an approved unsandboxed retry.
- Established with no model call: `codex sandbox -c 'approval_policy="never"' -- true` accepts the
  key and a bogus value is refused with the variant list; `codex debug -c 'approval_policy="never"'
  prompt-input` renders `Approval policy is currently never` where the default names
  `auto_review`. Neither shows that `codex exec` does not override it, so that is unproven until
  rehearsal 7's rollout (proved on the fresh path by rehearsal 7; resume still open, see above).
- `scripts/codex-rollout-check.py` gains `--expect-approval <policy>`, which reads each non-guardian
  turn's `turn_context.payload.approval_policy` and fails on any other (exit 1), on a lane turn that recorded none while another did (exit 1), and on none
  recorded anywhere (exit 2, as for the roots). A finding outranks exit 2 on every path, so 2 only ever means
  nothing was found to read. Run on rehearsal 6's own rollout it reads `on-request` and
  fails, the negative control. It is part of rehearsal 7's `R4ROLLOUTOK`.
- Four `quota/` cases for the argv (both branches, plus three mutants: dropped from the fresh
  path, dropped from the resume path, another value), one for the rollout check's new flag and
  three further mutants in `codex-rollout-check-mutation-is-caught`. The paid probe
  `substrate/codex-worktree-commit` passes the same pin, so it tests the sandbox without an
  approval path; no free check exercises that edit.
- Docs-only amendment 7 in `docs/run-a.md` (2026-10-30) records PR #94 merged as `72028ee` and
  deployed (verify 581 / 0 / 11 at 7 boards, preflight 114 / 2 / 0, sections 12 and 13 PASS,
  H1 OK), restates rehearsal 7's rollout block with the new flag, says how to read a refusal now,
  and updates the baselines. Measured from the worktree, committed and clean: `make verify` 582 passed / 4 failed (the four `config/external-dirs` cases, by design) / 11 skipped, so 586 / 0 / 11 was expected on the deployed `main` at 7 boards (581 + the 5 cases this PR adds); measured on `main` `59c0ba1` it is 588 / 0 / 11, two review-fix cases having been added after that number was written (corrected in amendment 8); `make preflight` PASS 114 / WARN 2 / FAIL 0.

**P40 (S7 results, #103). `make metrics` undercounts verifier bounces.** In run A
`make metrics` printed `bounce rate 0.00 (0/5 chunk cards)` while CHUNK-4 has a
verifier `changes_requested` (its run 17) in the ledger. Read from the frozen
runtime (`0c69368`), read-only: `scripts/metrics.sh` (lines 430 to 441 and 469)
counts only `forge.judge.v1` rows whose `verdict` is `bounce`.
`scripts/prejudge-review.sh` (lines 569 to 624) records that
`kanban_request_changes` and `kanban_block` carry no metadata. A card's verdict
envelope is one host file per board and card, overwritten each time and attached
only by the merge-watcher's completed run. So only each card's final
`approve-with-nits` is counted (5), and a bounce such as CHUNK-4's run 17, or the
D-1 drill, leaves no row. A bounce rate of 0.00 for a run that had a bounce is the
failure the *Numbers come from scripts* principle names. `docs/run-a.md` keeps the printed block unaltered and
states the reading. Not fixed. Unscheduled: the choice of fix is open, and the
slice that takes it up makes it. Triage at S8c's opening.

**P41 (S8 review, #102). Three parked minors in `checkpoint.sh` and its
checks.** Parked by #102's review, for S8c or S8e:
- (a) `checkpoint.sh` (around lines 464 to 466) prints "passes" before `complete`
  has succeeded, so a failed `complete` is preceded by a line that says the gate
  passes.
- (b) The gate's status is not re-read after a long probe and before `complete`,
  so a gate that changed during the probe is not noticed.
- (c) `verify` has no standing mutant check for the `-wal` sidecar hash that the
  rehearsal takes (`checkpoint/rehearse-writes-nothing`). Nothing keeps a
  mutant that stops hashing the sidecar red.
No live gate has run `--apply`. (a) and (b) matter once S8c wires the overseer
to it.

*Closed in S8c (2026-11-06), each with a case that was red first and a mutant:* (a) `checkpoint.sh`
now completes the gate first and says "passes" only after `complete` succeeded; a refused `complete`
is exit 2 with "did NOT pass" (`checkpoint/passes-only-after-complete`). (b) `--apply` re-reads the
gate's status immediately before `complete` and returns no-verdict if it is no longer held, so a gate
completed or reopened during the probe is never completed over
(`checkpoint/gate-moved-before-complete-is-no-verdict`). (c) `checkpoint/rehearse-hash-sees-the-wal`
builds two copies of a WAL board one write apart, with identical `kanban.db` bytes, and requires the
rehearsal's hash to tell them apart while a hash of the db file alone cannot. P41 is closed.

**P42 (S8c). A dispatched overseer cannot write the board.** *Decided 2026-11-09 by
decision 13: option 2, the overseer is never a worker.* Hermes fences a worker's terminal: every
board mutation is refused there (ADR-0010's amendment, P24). `checkpoint.sh --apply` completes a gate
and `triage.sh --apply` comments, archives and creates, all with `hermes kanban` in the terminal. They
work when the operator or an unfenced session runs them, and not when a dispatcher spawns the overseer
on a card. S8c therefore routes no gate to the overseer (`GATE-*` stays held and unassigned, and the
bootstrap still refuses the overseer as a lane) and ships it as a profile an operator or the gateway
invokes. Making the dispatched path work was a design choice rather than a patch: either the programs
emit an envelope and the driver makes the one tool call, as the lane and the verifier do, or the
overseer is never a worker. **Decided (decision 13, 2026-11-09): the second.** `checkpoint.sh` runs from a
cron `--no-agent` script and the GW3 verbs from S8d's gateway plugin. Neither is a dispatched worker, so
the fence does not apply to either (the reasons and the source paths are in decision 13). The overseer
LLM proposes and never writes the board. The envelope pattern stays only for a worker's own card
transition. The wiring lands in S8d, before S9 puts the overseer on the live path.

**P45 (found 2026-11-13). The kernel's auto-decomposer dispatched work outside Forge on 2026-11-10.** `kanban.auto_decompose` is `true` in the host's root config and defaults to true when absent. At 07:44 local on 2026-11-10 a host config change gave the decomposer a working model; within a minute it turned seven parked `triage` cards on two older product boards into 19 cards (`created_by: auto-decomposer`), and the dispatcher claimed 17 runs on them over the next two hours. Most lane cards failed safe on `git fetch origin` in a scratch workspace; two "decision" cards were completed by a model, and one worker ran into a Claude quota limit. No handoff recorded it. Read from `cp` copies of the two boards on 2026-11-13. *Closed in source by S8i (preflight FAILs unless the setting is false; the watchdog checks it every 10 minutes). The operator turns the setting off, and decides what to do with the 19 cards: archiving a parent releases its children, so the whole set goes together or the boards are archived.*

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

---

## Appendix — evidence ledger (2026-09-24)

Sources: WAL-safe snapshots via `scripts/board-snapshot.sh`; project git
history and `gh pr list`; project decision logs; Hermes 0.21.5 source;
per-profile Hermes `state.db`; Codex session logs; `make metrics`.

**Block taxonomy** (every `blocked` event):

| Class | JobApp | redglass |
|---|---|---|
| Tier-2 human judge | 5 | 14 (5 duplicates) |
| Parent PR not merged (ADR-0008) | 2 | 5 |
| Human-implemented chunk | 6 | 3 |
| Driver card-creation error | 0 | 3 |
| Quota | 1 | 1 (+1 misclassified) |
| Blast-radius false positive (sibling worktree) | 1 | 1 |
| Gate substrate / handoff faults | 3 | 0 |

**Tier-1 vs tier-2 backtest.** Tier-1's derived verdict was `approve` every
time.

| Chunk | Tier-1 scores | Tier-2 outcome |
|---|---|---|
| JobApp C10 | 3/2/3/3/3/3 | approve, agreed exactly |
| JobApp C19 | 2/3/3/3/3/3 | approve (doc nit) |
| JobApp C17 | 3/3/3/3/3/2 | approve-with-nits; found a provably dead scenario predicate |
| JobApp C20 | gate hand-completed | approve-with-nits, scenario_integrity 1 |
| JobApp C21 | 2/2/3/3/3/3 | **bounce** 2/1/1/3/2/3 — two mutation-proven blockers |
| redglass 2, 3, 5, 7, 8, 11 | 3/3/3/3/3/3 | approved or merged; no defect found |
| redglass 1, 10, 12 | one 2 | approve(-with-nits); PR #9's merge exposed a 5-test union failure |

"Tier-1 approve and all 3s ⇒ auto-merge" would have merged 6/14 redglass and
0/5 JobApp PRs, and held every PR where tier-2 found a defect.

**Merge gates on the product repos.** `wielas/vault` and `wielas/JobApp` are
both private; `scripts/merge-gate.sh` exits 5 (`UNAVAILABLE`) for each, as
read 2026-09-24.

**Recommend-only state machine**, probed 2026-09-24 against the installed
Hermes under an isolated `HERMES_HOME`:
- *executed:* `review → complete → done` releases the child to `ready`;
  `reopen-review` from `review` returns the card to `ready` with the
  implementer restored and the reason recorded as a comment, three rounds
  running, with no recurrence counting; an operator-level `block` of a card in
  `review` is refused;
- *read in source, not yet executed:* `block_task` accepts only `running` or
  `ready`, and a claimed review run is `running` with `source_status=review`,
  so the verifier's own block lands in `blocked` and `unblock` returns the card
  to `review`; `complete_task` accepts `blocked → done` given a result; same-
  kind re-blocks after an unblock route to triage at
  `BLOCK_RECURRENCE_LIMIT=2`. FL4's fixtures must execute these.

**Cost.** Lane driver (deepseek-v4-flash-0731, 28 sessions, 1,030 API calls,
1,166 tool calls): $2.38. Prejudge driver: $0.42. Tier-1 scorer: $0.98–1.72
per review (subscription). Codex (gpt-5.6-luna, xhigh) exec sessions: ~1.5–2 M
input tokens per chunk, over 90 % cached, ~0.1 M output — subscription quota
is the binding constraint, not dollars.

**Hermes 0.21.5 facts used above.** Same-card review with `request-review`,
`request-changes` and `reopen-review` (review-lane spawns are exempt from the
`active_pr` and `recent_success` guards); `_parents_satisfied` counts only
`done`/`archived`; `schedule` parks until `unblock`; `set-model --provider`
overrides the worker's own model; per-task `reasoning_effort`, `max_retries`,
`goal_mode`; `swarm`, `specify`, `decompose`; `hermes -z` is one-shot with
approvals auto-bypassed and a `--usage-file` report — not a sandbox;
`hermes cron` for schedules; `notify-subscribe` for per-task delivery to a
gateway chat.

**Fixed since the runs:** §7 child-body assert (#58), tier-2 handoff with a
running parent (#60), model pins (#61–#69). **Still open:** Q1, Q2, the 13
redglass `CARD?` items.

**Size of the machine.** ~19.9 k lines under `scripts/` (`verify.sh` 9.7 k),
17 ADRs, 98 F-findings, 319 commits since 2026-07-25.
