# Retro metrics — does the flywheel actually turn?

`/retro` proposes changes to Forge itself. Nothing measured whether any of them
helped, so the loop could only accumulate: it had no way to tell an improvement
from a regression, and every proposal was equally defensible.

The log keeps the original three review signals, the deterministic gate signal,
and two observability cells: operator touches and exact driver-usage coverage.
They are deliberately few. A number nobody reads is worse than no number,
because it looks like rigour.

## Who computes these

`scripts/metrics.sh`, and nothing else:

```bash
make metrics BOARD=<slug> [SINCE=YYYY-MM-DD] [UNTIL=YYYY-MM-DD]
./scripts/metrics.sh <slug> --since .. --until .. --markdown-row   # a Log row
```

Every row below the separator in the Log is pasted from `--markdown-row`. This
is not ceremony. Until 2026-07-30 the numbers were derived by a language model
reading printed board output, and every way that could fail, it did: the bounce
rate read `0.00` for a run with 12 bounces (F3), one row reads `n/a` because a
key was misspelled, the largest run in the project's history had no row at all,
and 22 malformed chunk envelopes went unseen for three days. See audit F27.
**Deriving any of these by hand is a defect, not a fallback.**

## The numbers

### 0. Gate block rate — and why it is not a bounce rate

**Definition:** `gate runs that blocked / gate runs`, over the period, plus the
distribution of **which check did the blocking**. Reported first and labelled
separately. It is *not* a bounce rate and must never be averaged into one.

**Source:** `forge.gate.v1` results on `task_runs` — `$.result` for the rate,
`$.blocks[]` for the per-check distribution. Emitted by `scripts/prejudge.sh`
and stored unmodified by the `forge-prejudge` driver (ADR-0009 D9.4), either
standalone (the gate blocked, no scorer ran) or nested under `$.gate_result`
on the `forge.judge.v1` row a clear gate's scorer produces — not `$.gate`,
which `forge.gate.v1` already uses for its own constant `"forge-prejudge-gate"`
label.

**Series break 2026-09-04.** Before this date only a BLOCKED gate was ever
stored — a clear result lived in card-body prose only, nowhere `task_runs`
could be queried. Every period with zero blocks therefore read "gate n/a — 0
gate runs", indistinguishable from a period where the gate never ran at all.
Measured on `jobapp-second-instance`, 2026-09-02..09-04: 4 real prejudge runs,
at least 2 with a clear gate that reached a scored verdict, 0 stored
`forge.gate.v1` results of either kind. `scripts/prejudge-review.sh` Stage 4c
now nests the clear result under the judge envelope's `gate_result` key so this
denominator is observable in the common case (a clear gate) as well as the rare
one. Rows before this date cannot be backfilled — the exhaust is gone — so a
"0 gate runs" period from before 2026-09-04 must be read as "gate producer was
blind to clears," not as "the gate did not run."

**Why it is its own number.** A gate block costs **zero model tokens and zero
scorer latency**, because it lands before anything is spawned; a bounce costs a
full review. They are different events with different prices, and a single
blended rate would hide the gap between a filter and a judge — the same defect,
from the other side, as the tier-blind rate F3 exposed. It would also make
ADR-0009 D9.5's experiment unreadable: if a gate block and a model bounce are
one number, no later period can show which stage did the filtering.

**Reads as:** how much of what reaches review is mechanically wrong. A period
where this rises while tier 2's bounce rate falls is the change working — the
program absorbing defects that used to cost a human. A period where the
`by_check` distribution collapses onto one check is a gate with one useful check
in it, and that is worth knowing before anyone concludes the other six earn
their place.

**No dollar figure belongs in the gate rate.** The blocked path avoids OAuth
work, which is free at the margin. Metered Hermes driver usage is reported from
its own exact session rows in number 4 below; do not infer a saving by applying
that price to work the gate prevented from spawning.

### 1. Bounce rate

**Definition:** `bounced chunk cards / chunk cards judged at that tier`, over
the period, **reported separately for tier 1 and tier 2**. A chunk counts as
bounced if **any** verdict against it was `bounce`, even if a later attempt was
approved — the cost was already paid.

**Source:** canonical `forge.judge.v1` verdicts on `task_runs`, attributed to
the chunk card the reviewed card hangs off. Tier comes from the `profile` of the
run carrying the verdict — `forge-prejudge` is tier 1, everything else including
an operator's unassigned card is tier 2 — never from the card title.

**Tier 1's number now covers its model stage only.** Since ADR-0009 tier 1 is
two stages: a gate that emits `forge.gate.v1` and never scores, then the
`claude -p` scorer that emits `forge.judge.v1` as before. Only the second
produces a verdict, so only the second appears here. Gate blocks are number 0
above, and a PR that the gate blocked never reached the scorer at all — so the
two denominators are different populations, not two views of one.

**Changed 2026-07-30 (F3), and this is the correction that motivated it.** The
old definition counted tier-1 verdicts only. Tier 1 bounced **0 of 17** on the
`forgeboard-report` run while tier 2 bounced **12**, so the published figure for
the largest run to date was `0.00` — blind to the run's dominant failure mode
*by construction*. A single blended rate would have hidden it just as well in
the other direction, so the two tiers are reported side by side: they measure
different filters, and the gap between them is itself the diagnostic.

**Denominator honesty.** A chunk that was never judged at a tier cannot have
bounced at it, so the denominator is chunk cards that received at least one
canonical verdict at that tier — not all completed chunks. When those differ, the
gap is a metadata-discipline problem and belongs in the row's prose. Chunk cards
are identified by card **shape** (a completed card parenting a `forge-prejudge`
card, or one with a `forge-codex-lane` run), never by "carries a chunk
envelope" — that would drop malformed runs out of the denominator and hide the
exact defect the envelope count exists to find.

**Reads as:** how often work reaches review in a state review rejects. Rising
means chunks are too big, contracts too vague, or the lane model too weak — the
retro's job is to say which.

### 2. Mean judge score, dimensions 1–3

**Definition:** the arithmetic mean of `spec_fidelity`, `scenario_integrity` and
`architectural_conformance` across every verdict in the period. Range 0–3.

**Source:** `forge.judge.v1` `.scores`. Dimensions 4–6 (scope discipline, debt
honesty, doc reconciliation) are deliberately excluded: they measure hygiene,
which gates already enforce. 1–3 measure whether the work was *right*.

**Reads as:** quality of what survives to review. This is the number that must
not fall when the bounce rate falls — the two together catch a "fix" that merely
made review more permissive.

### 3. `reason_class` distribution

**Definition:** counts per class over the period's `blocked` events, where the
class is the leading `<token>:` of the block reason. The machine source is
`rubrics/run-metadata-contract.json`; its current documented vocabulary is:
`stale-spec`, `failing-prereq`, `env`, `ci-red`, `judge-bounce`,
`gate-misrouted`, `gate-unrunnable`, `other`. `gate-unrunnable` was added
2026-08-04 with ADR-0009: it is the prejudge driver's reason when
`scripts/prejudge.sh` exits 2 — no `gh`, no network, PR unreadable — and it is a
fact about the substrate, never a verdict on the work. `ci-red` stays in the
vocabulary for the historical rows that carry it; new CI failures block at the
gate instead. Anything whose reason does not begin with a bare
lowercase slug is `(unclassified)`; a class outside the vocabulary is counted
and flagged rather than folded into `other`.

**Source:** `task_events.payload.reason` where `kind='blocked'`.

**Not `forge.block.v1` — that envelope has never existed and cannot (F26).**
`kanban_block` takes no metadata parameter, so nothing can carry it; the count
of runs carrying it is printed on every report and has always been 0. The
leading-token convention is what emerged instead, and it is followed about a
quarter of the time, which is why `(unclassified)` is large and load-bearing.
A period dominated by `(unclassified)` is not a period without problems — it is
a period whose *producers* are broken, and that is the finding.

**Reads as:** where the system loses runs. It is a distribution, not a scalar,
on purpose — the shape names the layer to fix. A period dominated by `stale-spec`
is a roadmap problem; by `env`, a substrate problem. A large `other` bucket means
the vocabulary is wrong and should be extended.

### 4. Driver-usage coverage and exact session telemetry

**Definition:** completed profiled runs on chunk cards whose top-level
`task_runs.metadata.worker_session_id` joins the `sessions.id` row in the state
database for that exact `task_runs.profile`. The log cell reports
`joined / eligible`, the sum of reported estimates, and actual cost only when
Hermes reports one. Missing identifiers, missing session rows, and unavailable
profile databases are **unjudged**, never zero usage.

Coverage remains run-based, but telemetry and cost are session-based. When two
runs share the same `(profile, worker_session_id)`, JSON preserves both under
the session's `runs` mapping and names the tuple in `shared_attribution`; token
and cost totals charge that unique session once.

**Source:** the board and `$HERMES_HOME/profiles/<profile>/state.db`, each read
through `scripts/board-snapshot.sh`. `sessions` is authoritative for per-session
model, provider, API calls, input/output/cache/reasoning tokens and cost status.
Every matching `session_model_usage` row is preserved in JSON as the per-model
breakdown. This exact id-and-profile join is the F48 substrate contract; titles,
timestamps and model names are not attribution keys.

**Cost honesty:** Hermes 0.19 currently reports `cost_status=estimated` and an
`estimated_cost_usd` while `sessions.actual_cost_usd` is null. Its per-model
table stores missing actual cost as a schema-default zero. Metrics emits that
value as null unless the same row's status says the cost is actual. The
generated cell therefore says `estimated $… · actual n/a`; it never turns the
storage default into a zero-dollar measurement. Coverage must be read beside
the amount: a partial estimate is not a board total.

**Reads as:** whether the metered Hermes driver is observable enough for usage
comparisons. A low coverage rate is first a telemetry finding. Model/provider
mix and token/cache totals live in JSON and text output for investigation; the
retro row intentionally carries only coverage and cost provenance.

### 5. Operator touches

**Definition:** comments by an author that never ran as a profile on the board,
plus every `unblocked` event in the period. The generated row carries the raw
count in its own cell.

**This remains a floor.** Hermes unblock events have no actor, and interactive
review sessions, PR closures, locally assembled prompts, and CLI calls that do
not write board exhaust remain invisible. The script does not divide by
completed cards and call them merged chunks: the board has no trustworthy merge
marker. The dedicated cell closes F31's presentation gap without overstating
what the existing source can see.

### 6. Implementer model — which model actually wrote the diff

**Definition:** the chunk handoff runs in the period — `completed` before epic
FL3, `review_requested` since (epic P4) — split into four buckets
that **partition** that denominator: `from_rollout`, `requested_only`,
`unverified` (a model with no source marker) and `unrecorded` (no model named at
all). `by_model` carries one row per distinct model/effort/source/requested
tuple with its run count. Every figure is a count; there is no rate, because the
interesting number is not a ratio but whether any run at all is unattributed.

**Source:** `codex_model`, `codex_reasoning_effort`, `codex_model_source` and
`codex_model_requested` on the flat `forge.chunk.v1` envelope, written by
`forge-lane` §7 from what `scripts/codex-run.sh` read out of Codex's own session
rollout. Declared, and **optional**, in `rubrics/chunk-handoff.schema.json` —
the `lane` enum includes `claude-interactive`, which has no Codex model at all.

**This is not the driver-usage model above, and the two must never be read as
one.** Number 4 comes from Hermes `sessions`/`session_model_usage`, which is the
metered driver: the cheap agent that reads the lane protocol and shells out. It
is never Codex. Until `codex_model` existed this report had no source of any
kind for the model that authored the code, and said so only by omission.

**`codex_model_source` is counted separately for the same reason a gate block is
not a bounce.** `rollout` is evidence — Codex's own session log said so.
`requested` is intent — the rollout could not be read, so all that is known is
the pin that was *asked for*. Summing the two into one "model recorded" figure
would report a run whose provenance was lost as though it had been confirmed,
which is F22 wearing the fix's clothes. `unverified` is the third honest state:
`codex_model_source` is optional, so a producer predating it — or a card an
operator completes by hand — is schema-valid and unproven.

**Why this number exists at all — 2026-09-08.** The Codex desktop app rewrote
`~/.codex/config.toml` to a model nobody pinned. `config/codex-pin-live` FAILED
against it; the control worked and **nobody looked**. Lane run 52 on
`redglass-run-1` then authored CHUNK-11 under that unpinned model, and run 55
approved it at 13:44 with nothing on the card naming what wrote the diff. That
was an *attention* failure, not a detection failure. The companion half of this
number therefore lives where a human cannot miss it:
`scripts/prejudge-review.sh` puts the model and its source marker on the tier-2
card an operator opens before merging, and prints its own absence rather than
staying silent.

**Reads as:** whether any merged work is unattributed, and whether the pin held.
A non-zero `requested_only` says provenance is degrading — read it as a
telemetry finding about the rollout read, not as a fact about the model. A
`by_model` row carrying `requested` (the pin) *different* from `model` (what
ran) is F22 recurring, live.

**Series break, and no Log cell yet.** No period before 2026-09-08 has this
exhaust, and the retro Log's rows cannot be backfilled from memory — this file's
own honesty rules forbid it. The numbers are therefore reported in the text and
JSON output of `scripts/metrics.sh` only; the Log row keeps its nine cells.
Adding a tenth is worth doing once there are periods on both sides of it to
compare.

## Judge telemetry remains contextual

`forge.judge.v1` carries `tokens_estimate` and a full `cost` block since
2026-08-01 (audit F30). Both are STAMPED by the tier-1 harness, not demanded by
the schema: they come off a usage envelope, and a review with no harness behind
it — an interactive tier-2 `/judge` — has none to read. So an absent figure
means "not measurable on that path", never zero. Neither replaces the
driver-usage number above, and the reason is worth stating so nobody combines
incomparable paths.

**`tokens_estimate` = `input + cache_creation + output`** — tokens new to the
model on that call. It deliberately **excludes `cache_read`**: cached re-reads
are real tokens but counting them would make a resumed session score higher than
a cold one, which inverts the signal delta review exists to produce.

**Series break 2026-08-01 (F45).** Before that date the field was
`input + output`, which on `claude -p` measured *output alone* — the prompt is
billed to `cache_creation_input_tokens`, and a 131 KB prompt contributes ~9 to
`input_tokens`. Verdicts either side of that date are not comparable. No row
below has ever carried a token figure, so no published series is affected.

**`cost.total_cost_usd` is recorded and is not spend.** On the OAuth path it is
a notional list-price signal nobody pays. The metered Hermes driver is measured
separately from its profile state; the two sources remain separate because they
describe different engines and different billing modes.

## How this is used

- `/retro` step 1 opens by reporting **whether the numbers moved since the last
  retro**, and whether the changes proposed last time had their stated effect.
- `/retro` step 3 requires each proposed change to name the number it expects to
  move, and in which direction. **A proposal that cannot name its metric is a
  preference, not a lesson** — park it or drop it.
- A change whose number did not move within two retro periods is reverted or
  re-argued from new evidence. Accumulating unfalsifiable improvements is the
  failure mode this file exists to prevent.

## Honesty rules

- Record the period even when the numbers are **unavailable** — write `n/a` and
  why. A missing row is indistinguishable from a skipped retro.
- Never backfill a row from memory. If the exhaust is gone, the row is `n/a`.
- Small n is normal early. Report the denominator, not just the rate: `0.33 (1/3)`
  is honest, `33%` is not.

## Log

One row per retro. Newest last.

| Retro date | Period | Bounce rate | Mean score d1–3 | `reason_class` distribution | Operator touches | Driver usage | Changes proposed | Did last period's changes move their number? |
|---|---|---|---|---|---|---|---|---|
| 2026-07-28 | hello-chunk (first run) | 0.00 (0/1) | 3.00 (1 verdict) | empty (0 blocked cards) | n/a — not recorded | n/a — not recorded | — (baseline row) | n/a — no prior period |
| 2026-07-28 | ladder run, rung 3 (`forge-ladder`) | 0.00 (0/1) | 3.00 (1 verdict) | `other` ×1 (tier-2 card misrouted, self-blocked) | n/a — not recorded | n/a — not recorded | 8 findings, 5 fixed — see `docs/archive/ladder-2026-07-28.md` | n/a — no changes were proposed last period |
| 2026-07-28 | ladder run, rung 4 (`forge-ladder`) | 0.00 (0/1) | 3.00 (1 verdict) | `other` ×1 (tier-2 card on a ghost assignee) | n/a — not recorded | n/a — not recorded | 1 finding, detection added; the underlying gap left OPEN | **no** — the tier-2 SOUL fix did not produce the specified card shape |
| 2026-07-28 | controlled bounce, PR #6 (`forge-ladder`) | 1.00 (1/1) | 2.33 (1 verdict) | empty (0 blocked cards) | n/a — not recorded | n/a — not recorded | worktree route, hard driver boundary, clean-worktree proof | yes for routing/role; clean proof awaits the next lane |
| 2026-07-28 | dependency D1 → D2 (`forge-dependency-clone-20260728`) | 0.00 (0/2) | 3.00 (2 verdicts) | `failing-prereq` ×1 | n/a — not recorded | n/a — not recorded | atomic parent creation, merged-PR gate, no implicit stacks | no — 3/3 scope score missed D1 files in D2 PR |
| 2026-07-28 | CI-red recovery, PR #10 (`forge-dependency-clone-20260728`) | n/a — observed bounce used noncanonical metadata | 3.00 (1 green verdict; red sentinel absent) | empty (0 blocked cards) | n/a — not recorded | n/a — not recorded | repo-independent `gh`; canonical CI-red verdict | yes — worktree repair and clean proof both held live |

*Rows below this line are generated by `scripts/metrics.sh --markdown-row`. Only
the last two columns are written by a human.*

| 2026-07-30 | forge-ladder, 2026-07-29..2026-07-30 | t1 0.00 (0/7) · t2 0.71 (12/17) | 2.19 (24 verdicts) | `(unclassified)` ×20, `failing-prereq` ×8, `review-required` ×1 | 9 | driver 0.88 (15/17) · 14 unique sessions · estimated $1.452335808 · actual n/a | `make metrics` (F27): the three numbers become a program | **cannot tell** — no CI-red bounce occurred, so last period's canonical CI-red verdict was never exercised |
| 2026-09-04 | jobapp-second-instance, 2026-09-02..2026-09-04 | gate n/a — 0 gate runs in period · t1 0.00 (0/2) · t2 n/a — 0 verdicts in period | 2.67 (2 verdicts) | `(unclassified)` ×6, `other` ×5, `blast-radius` ×1, `failing-prereq` ×1 | 20 | driver 1.00 (4/4) · estimated $0.290513886 · actual n/a | gate CTE reads a `gate_result` nested on `forge.judge.v1` (Stage 4c); `judge_model` no longer required; `touches-exempt.sh` matches root-level `ROADMAP.md`; `forge-lane` §7 reads its own child back; `start-chunk` gates on parent `mergedAt`; `prejudge-review.sh` splits `env:` from `other:` on a scorer API failure | n/a — first row for this board |

**First row for `jobapp-second-instance` — first retro on this board, no prior period to compare.** The dominant finding is the gate cell itself:
**`gate n/a — 0 gate runs in period` is wrong, not empty.** Four prejudge runs executed in this window (C10, C13, C19, C20) and at least two (C19, and C20's out-of-band completion) had a CLEAR gate that reached a scorer or a hand-completed summary — `run 25`'s own stored `summary` is a verbatim PASS/WARN/SKIP gate report. Zero of the four ever stored `forge.gate.v1`, because that schema was only ever written on the BLOCK path (`prejudge-review.sh`'s own comment: "a gate block produces a `forge.gate.v1` object and no verdict") — a CLEAR run's result lived in card-body prose only, and `scripts/fixtures/metrics-board.sql` already modeled a clear run as a countable, standalone row that the real driver never produced. This retro's PR nests the gate's own object under a new `gate_result` key on the `forge.judge.v1` row a clear gate's scorer produces, and widens the CTE to read both shapes. **This row still reads `gate n/a`** — the fix only changes what future runs store, and nothing here backfills exhaust that is already gone; the next retro on this board is the first one this cell can actually answer.
**Bounce rate and mean score are thin (n=2) and should not be read as a trend.** The denominator is 2 chunk cards, not 4: only C10 and C19 ever produced a canonical `forge.judge.v1`. C13's scorer returned no structured verdict at all (substrate block) and C20's prejudge never reached the scorer (see below) — both correctly excluded per this file's denominator-honesty rule, not silently folded into a 0.00 rate over 4. C19's verdict carried `verdict_divergence: true` (asserted `approve-with-nits`, derived `approve` from its own scores, 8605 output tokens — a self-consistency defect, not truncation).
**`reason_class`: `blast-radius` ×1 and `(unclassified)` ×6 are the two buckets worth a second look.** `blast-radius` is not in the documented vocabulary (`stale-spec`, `failing-prereq`, `env`, `ci-red`, `judge-bounce`, `gate-misrouted`, `gate-unrunnable`, `other`) and is left uncounted rather than folded into `other` — this retro did not resolve whether `lane-blast-radius.sh` is a genuine parallel-worktree hazard or a one-off; see the PR body. `(unclassified)` ×6 includes the tier-2 operator-review-required sentinel (F26's `forge.block.v1` still does not exist) and is not new.
**Operator touches: 20 (18 comments + 2 unblocks) on a board with 4 merged chunks in under three days** is a floor, not a full account of the hours a stuck `active_pr` guard (item below) and a manual gate re-run cost off-board.

The two observability cells in the 2026-07-30 generated row were replayed from
the live board and profile-state snapshots on 2026-08-10, then corrected on
2026-08-11 after independent review found two runs sharing one session. They
are executable backfill, not memory; the earlier hand-authored rows remain
`n/a`.

**Baseline (2026-07-28).** `CHUNK-HELLO-1` on board `forge-hello`: card
`t_1b7be3bb` completed on its first run, prejudge `t_1570a10e` returned
`approve` with 3/3 on every dimension, PR #1 green, nothing blocked.

Read this row with more suspicion than pride. **n = 1, on a six-line function
written to be easy.** A perfect score on the first measurement is exactly what
a filter that is not discriminating would also produce, so this row cannot yet
distinguish "the work was good" from "tier 1 approves everything". The second
and third rows are what make it a metric rather than a number.

Two things to watch specifically:

- **If d1–3 stays at 3.00 across the next few chunks, the score is decorative**
  and the rubric needs sharper discrimination, not congratulation.
- **Bounce rate of 0.00 is only meaningful once something has bounced.** Until
  a bounce happens the tier-1 filter is unproven in the direction that matters:
  we have never seen it reject anything.

**Rows two and three (2026-07-28, ladder run).** Two chunks on board
`forge-ladder`, one per row: `CHUNK-C3` (card `t_01649280`, prejudge
`t_4a0f55d3`, PR #4) and `CHUNK-C4` (card `t_c0f8f0bc`, prejudge `t_cfc13c3e`,
PR #5). Both completed on their first run, both returned `approve` with 3/3 on
every dimension, both green and merged after a hand review at tier 2.

Both things the baseline said to watch got worse, not better:

- **d1–3 was 3.00 for the third time here — eighteen dimension scores, eighteen
  3s.** Superseded later the same day: the controlled-bounce row below scored
  **2.33**, the first non-3 this rubric has ever produced. The worry recorded
  here was answered by injecting a fault, not by waiting.
  The baseline called a single 3.00 indistinguishable from an undiscriminating
  filter. Three of them is not evidence of quality; it is the same non-evidence
  three times, and the case for treating the score as decorative is stronger
  each time it repeats.
- **Bounce rate was still 0.00 (0/3) at this point.** Also answered below: the
  controlled bounce made it 1.00 (1/1) for that period.

The `reason_class` bucket is `other` in the two rung rows, which is the
vocabulary doing its job: "the tier-2 review card did not land as a human gate"
is not `stale-spec`, `env` or `ci-red`. It happened **twice** — once dispatched
to a lane, once parked on a ghost assignee — which was the stated bar for
extending the vocabulary. The next retro should add a class for it
(`gate-misrouted` or similar) rather than let `other` absorb a recurring
failure.

The rung-4 row is the one that earns its keep: it is the first row in this file
to answer *"did last period's fix do what it claimed?"* with **no**. The
read-back added after rung 3 stopped the tier collapse but still produced
`assignee="forge-operator", status="ready"` instead of unassigned + blocked. It
held only because that profile does not exist. That row is the reason the
sticky-sentinel handoff below was built, and it is why the answer column is not
decoration.

The `reason_class` bucket is `other` ×1, which is the vocabulary doing its job:
"the tier-2 review card was dispatched to a lane instead of a human" is not
`stale-spec`, `env` or `ci-red`. One occurrence does not justify extending the
vocabulary; a second would.

**Controlled bounce row.** This is fault injection, not a production-quality
sample. The PR was deliberately CI-green while its Then step returned a boolean
that pytest-bdd ignores. Prejudge scored d1–3 as 3/1/3 and emitted an executable
bounce. The first fix route defaulted to scratch; the corrected route resumed
the rejected branch's preserved linked worktree. See
`docs/archive/experiment-2026-07-28.md` for the operator-time and correction ledger;
the three retro numbers above are diagnostic exhaust, not the success criteria.

**Dependency row.** Card-level gating worked, but D2 promoted when D1 merely
opened PR #7. Its first `dependency` block immediately auto-promoted because
the linked card was already done; its retry invented a stack, and PR #8 showed
six D1+D2 files against `main`. Tier 1 still returned 3/3 scope discipline.
ADR-0008 moves the gate to parent `mergedAt` and keeps the wait sticky.

**`forgeboard-report` row (2026-07-30) — the first machine-generated row, and
the one this file was missing.** Six chunks, five merged, on board
`forge-ladder`; the largest run in the project's history and, until now, the
only one with no row at all. Reproduce it with
`make metrics BOARD=forge-ladder SINCE=2026-07-29 UNTIL=2026-07-30`.

- **`t1 0.00 (0/7) · t2 0.71 (12/17)` is the whole of F3 in one cell.** The old
  definition would have published `0.00` for this run. Tier 1 approved
  everything it looked at; tier 2 bounced 12 of the 17 chunk cards it judged.
  Both numbers are true, and reporting only the first was the defect.
- **Tier 1's denominator is 7, not 17, and that is a finding rather than a
  sample size.** Seventeen prejudge runs executed in this window; only **7**
  carry canonical `forge.judge.v1`. The other ten have the right *shape* and no
  `schema` key, so nothing can count them. They are not backfilled here. The
  honest reading is that tier 1's rate covers under half of tier 1's work.
- **`(unclassified)` ×20 is the F26 story, measured.** Twenty-two of this
  board's block events read `tier-2 operator review required: …`, which carries
  no class token. `forge.block.v1` runs: **0**, as always.
- **Zero conforming chunk envelopes.** All 17 chunk completions in the window
  nest under `$."forge.chunk.v1"`; none uses the documented flat shape. That
  count is why `forgeboard-report` exits 4 on the board that built it (F1), and
  it was available in SQL from the first day of the run.
- **Operator touches: 9 (1 comment + 8 unblocks).** This is a floor, not a
  count. The operator drove 17 tier-2 reviews off-board, closed 4 PRs by hand
  and assembled every review prompt manually; none of that touches the board, so
  none of it is here (F31). A metric that cannot see the human is exactly how a
  change that improves all three numbers while costing more operator time gets
  called an improvement.

**One correction this row makes to the audit that commissioned it.** The audit
reports mean tier-2 d1–3 as **1.90** (§"The run, in numbers", F3, F27). It is
**1.88** — 96 dimension points over 51 dimensions, 17 verdicts, no nulls. The
board-lifetime figures in F27 all reproduce exactly, and they are the ones that
came with an executed query attached; 1.90 was asserted in prose beside it. The
audit's own thesis, arriving one day early and at its own expense.

**CI-red row.** The operational loop worked: Tier 1 saw red, created fix card
`t_0a443d25` in the rejected branch's worktree, the lane removed only the
injected failure, PR #10 turned green, and the second Tier 1 run handed off to
the operator. The metric did not: the first review stored custom
`forge.prejudge.v1.*` keys instead of `forge.judge.v1`, so the definition above
cannot count its real bounce. The row stays `n/a` rather than being backfilled
from prose. The corrected protocol emits zero-score canonical metadata without
calling the judging model.
