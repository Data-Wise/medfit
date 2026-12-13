# medfit harness review and proposal

December 13, 2026 · dev at `94f7a0ec` · Approved for staged implementation

**Recommendation.** First bind integration to the reviewed revision. Then check
whether stage reports are current in both runtimes. Keep human authorization
separate from evidence of correctness. No change to release holds, test tiers
or runtime permissions.

## Model routing for medfit

The maintainer selected this policy on December 13. It applies to remaining
work. The initial Sonnet review below predates this decision.

| Task | Claude assignment | Evidence to return |
| --- | --- | --- |
| Code and tests | Sonnet High | Diff, defects and regression checks |
| Math and statistical methods | Opus | Assumptions and counterexamples |
| Architecture decisions | Opus | Alternatives and tradeoffs |
| Planning | Opus | Dependencies and acceptance checks |

Use Sonnet with high effort for implementation, debugging and code review.
Use independent Opus adversarial review for statistical methods and numerical
algorithms. For proofs, including those in documentation, Opus must use
Anthropic’s math-proof skill.

For mixed tasks, separate the decision from its implementation. Give Opus
the question, assumptions and minimal example. Give Sonnet High the agreed
contract, diff and tests. Independent reviewers must assess the evidence
without relying on the implementer’s verdict. Record the reviewed revision,
requested and effective models, scope and unresolved findings. If the
implementation changes an assumption, return that decision to Opus. If a
required reviewer is unavailable, report the gap and hold the affected
action. Never substitute one review for the other.

In Codex, use Claude Code for Codex’s read-only change, adversarial and plan
review tools. Check the returned model and effort. For proofs check the
reviewing host’s skill catalog for Anthropic’s math-proof plugin. Its
`math-proof:solo` and `math-proof:siege` entries require explicit invocation.
A cached installation alone cannot establish use. If the review tool cannot
invoke the skill, hand off to an authorized Opus session and require evidence
of invocation. Missing tools or skills leave proof review pending.

For PR #635, Opus assesses the covariance criterion. Sonnet High checks its
implementation, the regression tests and warning attribution. Neither review
authorizes a push or merge. H4 should test code-only, decision-only, mixed
and unavailable-reviewer cases before enforcing routing in either runtime.

## Implementation record

PR #638 merged into dev at `53d699ac`.
H1 is active. Both runtimes use the read-only state guard, manual approval
by default and the task-scoped auto rule below. H2 and H3 are advisory.
H4 compares runtime policy in lint and checks review records locally.
H5 uses both manifests and verifies merge parents and repository IDs.
R setup still runs. H6 adds inventory guidance only. No cache or runner
shortcut is active. Fixtures do not count as pilot tasks.
No hosted merge trial, changes to
branch protection or automatic reuse of test results have been authorized.

### Implementation review

Opus assessed the architecture and the narrower task auto rule. Sonnet
High reviewed code through `d2bda357` and separately reviewed the H5 diff
through `0473b18f`. The first review requested stronger auto eligibility,
explicit local pilot scope, post-merge checkout instructions and a decision
on Opus effort. Both runtimes now require the creation URL for auto and
the guard checks eligible branch names. Verify ownership independently.
The pilot stays local. Record Opus effort without inventing a minimum.
Sonnet requires high effort.

H5 review prompted a dropped-manifest fixture, clearer stale-event recovery,
focused input checks and a fixture step in the existing lint job. Local
tests covered these revisions. The hosted paths and updated review fixes
have not had another independent review.

### Advisory pilot

**Parked December 13, 2026.** Tasks 08–10 are unscheduled. Resume only on
maintainer request. Keep manual checks in both runtimes. No enforcement
or check reuse has been approved.

**7 of 10 real tasks** across Codex and Claude Code. Three initial
implementations, three docs-only tasks and one implementation follow-up.
Tasks 03 and 07 included partial reruns. Count each task once across
runtimes. Manual checks remain mandatory. Acceptance is pending.

**01 · PR #638 · December 13, 2026.** Codex led harness integration at
`b5fdb0aa56ecc4917a437bd85ff38e8aec04aa87` (implementation, docs required,
no partial rerun). Codex checked the four PASS reports before integration.
Claude Code replayed the review with medfit-gates on Sonnet High at the
same clean head. Both manual reviews found matching source stamps and a
final gates report. Both validator runs agreed (current, exit 0). Claude
corrected a stray argument before obtaining a verdict. No discrepancy
remained. The validator checks freshness only. Test logs are separate.

**02 · Docs-only report guide · December 13, 2026.** Claude Code
(medfit-docs, Sonnet High) authored and reviewed the scripts guide at
`616872c2c1b9ef183794b2627a19ac68dee78a6a` (docs-only, no partial
stage rerun). Codex checked the example against the script and reviewed
the logs. Both PASS reports matched HEAD with final mode on gates alone.
Manual and validator decisions agreed (current, exit 0). No discrepancy.
The full suite passed 29,987 assertions after clearing the inherited CI
flag. The quick check passed but removed two skipped snapshots. Codex
restored both and excluded that receipt from reuse.

**03 · Quick snapshot preservation · December 13, 2026.** Claude Code
(Sonnet High) led implementation and docs. Codex integrated and verified
the fix at `924a83f6bde56e456491d1f73198d1ad166bed3b`. The old quick
runner deleted the fixture snapshot. The new runner preserved it and
full mode rejected a planted mismatch. Codex QA caught four defects
in disposable copies.

At `81a5a91bee71f6cc87d9bde1a1392bda14134f2e` all four tracked
snapshot hashes matched before and after both clean runs. Quick passed
7,325 assertions in 215 files, excluding exactly 60 guarded files.
Full passed 29,987 assertions in all 275 files.

Manual review found all reports current. The validator rejected QA
(exit 1) because the guide edit under `scripts/README.md` matched the
broader scripts rule. Only documentation had changed. A partial rerun
covered targeted QA, docs and a final review of the same revision’s
gate evidence. Manual and validator outcomes then agreed (current,
exit 0). Count this explained difference once. Task 04 addresses this.

**04 · Scripts guide QA · December 13, 2026.** Claude Code (Sonnet High)
led implementation. Codex QA caught two false accepts in fixtures when
Git classified binary changes as text. The corrected checker reads both
blobs directly. Both failures now trigger QA, as do executable edits,
mode changes, symlinks, renames and mixed guide and script changes.
Replaying task 03 with its original reports preserved QA.

The implementation and QA reports at
`cc79aa1f9c92bad097da866ddd92477480ee2392` remained current after
the guide edit at `aaece359ac55d8fd1ea98aa1f55f57c3c448f063`.
Docs and final gates passed on the latter commit. Codex manual review
and the validator agreed (current, exit 0). Count one implementation
with docs. The correction during development was part of initial QA.
No separate partial rerun was needed.

**05 · Local full-suite guide · December 13, 2026.** Claude Code
(Sonnet High) authored and signed off on the guide at
`bc5b1aaf46223d7f4151af7c8da14c8c1446c791` (docs-only, no partial
rerun). Codex tested the documented subshell with inherited `CI=true`.
The parent kept that setting. The full suite passed 29,987 assertions
with five skips and no CI skips. Quick passed 7,325 assertions. The
strict check recorded the development version and an example timing
NOTE. The example took 6.910 seconds during the check and 1.577 seconds
alone. Both reports passed at the exact commit with final mode on gates
only. Manual review and the validator agreed (current, exit 0).

**06 · Implementation report guide · December 13, 2026.** Claude Code
(Sonnet High) authored and reviewed the guide at
`b6d248cc3b30233a876a4be06b6cc08d3bb0e1ba` (docs-only, no partial
rerun). Codex ran the example against task 04’s original reports in
a disposable checkout. The checker accepted the reports, requested
docs and gates after Codex substituted a stale docs report, and accepted
the no-docs variant with that report absent. These probes count only
as verification. For task 06 both reports passed at the exact revision
with final mode on gates alone. Manual review and the validator agreed
(current, exit 0). Full and quick passed 29,987 and 7,325 assertions.

**07 · Resolving QA disagreements · December 13, 2026.** Claude Code
(Sonnet High) led a follow-up to the implementation checker. The guide
now explains how to investigate a checker warning when the manual QA
diff omits a path. Codex reproduced the disagreement with a disposable
Rd edit. That probe does not count as a task.

At `d7ee1871`, intervening guide edits had invalidated docs and gates.
Manual review and the validator agreed on that scope (exit 1). Codex
confirmed that the implementation and QA reports from `cc79aa1f`
remained byte-for-byte unchanged. The previous final gates were at
`aaece359`, correcting a reference to the earlier pre-docs run.
Only docs and final gates reran for this implementation follow-up at
`a595f83550507cd31e9174c4cb41f59bddeddfda`. Full and quick passed
29,987 and 7,325 assertions. Manual review and the validator agreed
that all four reports were current (exit 0).

All task mix minimums are met. If resumed, follow Phase 5 in either
orchestrator. Record the manual decision first, then run the checker on
the same head. Save the task kind, SHA, lead, rerun scope, both decisions,
differences, resolution and review evidence in the ignored task workspace.
Append a sanitized entry here before cleanup. Track routing evidence
separately. A replay adds evidence to the original task.

## Findings at the original development snapshot

The December 6 plan led to source stamps and partial reruns (#620) and
runtime-specific push rules (#621). Preserve those. This review covers the
agent harness and its test evidence. It does not reassess any statistical
estimator.

1. Both orchestrators, Phase 5 step 3, cite the December 9 standing merge rule.
   The current Codex instructions require explicit approval. The command also
   lacks a head guard. A new push can separate a reviewed diff from the merge.
   Treat live instructions as controlling. Require the applicable authorization
   and bind the reviewed PR head to the operation.
2. Both Source revision sections require the final gates commit to equal HEAD,
   then prescribe a tree diff. An empty commit or a change followed by a revert
   has an identical tree and a different commit. The gates role records mode in
   prose. Compare commit IDs directly for final gates and validate the mode
   explicitly.
3. QA freshness checks code and tests but omit scripts and workflow changes.
   The R filter only sees added or removed text. A pure R file rename can
   change load order without changing lines. Extend invalidation to execution
   inputs and cover path changes separately.
4. Codex Phase 1 assumes an in-repo worktree. Its launch paragraph says typed
   roles are unavailable. This session has a managed worktree location and
   typed roles. Prefer runtime-provided placement and role capabilities. Keep
   the manual contract fallback and check shared policy for drift.

## Evidence from this review

I compared the two `medfit-orchestrator/SKILL.md` files under `.agents/skills/`
and `.claude/skills/`, their Phase 5 and Source revision rules,
`.claude/agents/medfit-gates.md` under Output, and the Agent Harness section of
`CLAUDE.md`. Commits `9f1a17b2` and `65d5be05` confirm the earlier work. A
search under `scripts/` and `.github/workflows/` found no checks naming the
stage reports or workspace.

In a disposable repository on Git 2.54.0, an empty commit passed `git diff
--quiet HEAD~ HEAD`. A pure rename from `R/a.R` to `R/b.R` produced zero added
or removed lines under the current filter. With `--no-renames`, Git reported
one deletion and one addition. These reproduce gaps in the prescribed checks.
There is no evidence here of an actual incorrect merge.

## H1–H4. Core harness changes

Review each phase separately. Split H1 and H4 as described below.
Roles indicate proposed responsibility.
The maintainer approved implementation. Integration remains separate.

- **H1 · Orchestrator maintainer** — Align Phase 5 in both copies and CLAUDE.md
  with the applicable approval rules and live PR checks below. Stop on absent
  authority or changed PR identity. Verify guard arguments without merging.
- **H2 · Gates maintainer** — Add a read-only local report checker and
  fixtures. Update the gates producer and both consumers together. Every valid
  fixture passes. Every invalid fixture stops at its expected stage.
- **H3 · QA maintainer** — Extend QA invalidation to execution inputs and path
  changes. R renames, directive and runner changes force QA. Only
  qualifying prose edits can preserve QA.
- **H4 · Runtime maintainers** — Prefer host-provided worktree placement and
  typed roles when available. Preserve manual role contracts as fallback.
  Exercise both launch paths and detect a planted shared-policy mismatch in CI.

### H1. Live integration procedure

The interim fix bound both merge commands to the reviewed head. The
maintainer then selected the following exception for both runtimes,
superseding the December 9 standing rule. Default to manual, which requires
explicit approval naming the repository, PR and target. In user-selected
`auto` mode omit the separate merge prompt only for this task’s own
same-repository non-release feature PR to dev. Never infer mode from tool
permissions, reports or prior tasks. Keep push and PR permissions unchanged.
Stop on conflicts or missing evidence. Never bypass a guard.

The orchestrator owns live reads through `scripts/integration_guard.py`.
Its pre and post modes verify state only. The orchestrator handles authority,
expected checks and final gates. See Phase 5 in both runtime skills.

Read the live repository, PR number, head and base names and SHAs, draft state,
mergeability, unresolved threads and required checks. Compare the approved
scope and reviewed commit with the remote head and local HEAD. Stop on missing
data, missing authorization, pending or failing checks, unresolved findings or
a changed base or head. Recheck immediately before integration. A moved base
requires a fresh diff and checks. A head guard alone cannot freeze the base.

On December 13 the effective GitHub rules for dev showed deletion protection
only. No strict up-to-date check protects the interval after the final read.
Consider strict required checks separately with the maintainer. Until then,
after authorized integration compare the actual parent and merged tree to
the reviewed base and expected tree. Verify required target checks on the
merged commit. On dev, which lists none, use the local final gates in a
clean checkout of the merged commit. Report MERGE-DRIFT for a mismatch or
failed checks. Block downstream work on drift or missing evidence. Never
roll back automatically.

The proposed command for an authorized feature-to-dev squash follows.

```sh
gh pr merge "$PR" --repo Data-Wise/medfit --squash --match-head-commit "$REVIEWED_SHA"
```

Local CLI help confirms the flag. Mock the command and a head change in tests.
A live rejection on a deliberately moved disposable PR needs separate
authorization in a sandbox repository. Keep this evidence pending until
obtained. Never use a production PR as a test.

### H2. Offline report check

`scripts/check-agent-reports.R` takes task, run kind, docs
applicability and expected HEAD. No network, writes or GitHub commands. Check
clean status and expected HEAD before and after validation. Fail closed on Git
errors, ambiguous run kinds, missing reports, duplicate fields, unknown modes
or non-PASS verdicts. Require a full commit ID on the single Source line
immediately before the final Verdict line. Check ancestry for every stage.
Require exact commit equality for final gates and docs, even after a revert.
Require one `Mode: final` line on gates. Rerun gates for legacy reports without
mode.

Implementation requires implementer, QA, applicable docs and final gates.
Docs-only requires docs and final gates. Report the earliest stale stage,
reason, rerun scope and checked SHA. Print **Reports current for this SHA. Test
execution unverified.** A well-formed report can be fabricated. Independently
inspect command results, receipt mode, dependency versions and CI run IDs where
available. A log hash detects later edits but cannot establish who ran the
tests. Preserve the full suite and both final package checks.

### H3. QA invalidation

Compare path sets and raw modes with `git diff --no-renames --raw -z` between
QA source and HEAD. Include `R/`, `src/`, `data/`, `tests/`, `scripts/`,
`.github/workflows/`, `.github/actions/`, `DESCRIPTION` (including Collate),
`NAMESPACE`, `.Rprofile`, `.Renviron`, `renv.lock`, `configure*` and Makevars
files. Include `inst/`, `.Rbuildignore` and `vignettes/`. Path, mode and binary
changes invalidate QA. An in-place edit to `scripts/README.md` preserves
QA only if both versions have mode `100644` and each contains at most
16 MiB of valid UTF-8 without NUL bytes. Check all other paths as usual.
For `R/`, only inspect content for modified text files.
Compare complete roxygen blocks before and after the edit. Only plain
description prose outside tagged sections can preserve QA. Invalidate on
inline R, any changed directive or its continuation, including `@examples`,
`@examplesIf`, `@eval`, `@evalRd`, `@rawNamespace`, `@includeRmd`, `@include`,
`@export`, `@importFrom` and `@useDynLib`. Test edits within a multiline
example and a wrapped import. Require unchanged generated code, registration,
load order and execution inputs. Treat `man/` changes as invalidating QA
because Rd examples can execute. Rerun QA on ambiguity. Documentation and
final gates still expire on every new commit.

### H4. Shared policy and rollout

Check common rules in CI against the explicit differences in CLAUDE.md. Keep
launch, placement and push policy runtime-specific. Update affected role
contracts, both skills, registries and the policy record in the same PR
whenever a contract changes.

Split H4 into two PRs. H4a adds placement and role parity. Delimit each
permitted difference with named start and end markers for launch guidance,
Phase 1 location, Launch/Spawn wording, Phase 5 authority and steps 2 and 3,
and runtime examples. Check description metadata separately. Pin each
exception to the approved runtime text. Reject missing, duplicate, nested
or unknown markers and any other drift in the existing lint job.

H4b validates review receipts against the model table. Include the reviewed
SHA or plan digest, task class, requested and effective model, effort,
review outcome and skill invocation evidence where applicable. Compare
receipts with provider results. A declaration alone cannot prove routing.

Each PR owns its fixtures. No fixture may push or merge.

- H1 mocks head and base movement, wrong target, missing checks, unresolved
  feedback and absent approval.
- H2 keeps the current QA rule in advisory mode. Test both valid run types,
  duplicate verdicts, missing source, nonancestors, pre-docs mode, empty
  commits and reverts in temporary repositories.
- H3 replaces that QA rule. Test modified tests and scripts, path and mode
  changes, directives, inline R, untagged prose and generated outputs.
- H4 tests the model table above. A code change must select Sonnet High,
  a decision must select Opus and a mixed task must produce both records.
  A missing role, reviewer or proof skill must leave its check incomplete.

Pilot H2–H3 alongside existing manual checks on ten real tasks, including at
least three implementation, three docs-only and two partial reruns. Record SHA,
run kind, manual decision, validator decision, discrepancy and resolution in
the task’s ignored report workspace. Before cleanup, copy a sanitized row
into the harness plan. Count only archived rows. Record maintainer sign-off
in the harness plan. Require all fixture outcomes correct, zero false accepts
and zero unexplained differences. Repeat affected cases after a fix. This is an
acceptance sample, with no claim about error rates. Keep current blockers until
the maintainer accepts the evidence. Revert dependent changes in reverse order
with both runtime contracts together. Preserve H1 safeguards even if the
validator is disabled.

## H5 and H6. Eliminate repeated verification

Keep the current checks until the adoption criteria below are met.
H5 can follow H1 independently. H6 needs H2 and H3. Neither changes review
authority, statistical acceptance criteria or release holds.

### Baseline and scope

In the 100 GitHub runs sampled December 8–13, 2026, grouping by workflow and
head SHA found ten later risk-tier runs across nine heads. Together these
spanned 461 seconds from creation to update, including queue time. This is
an upper bound on elapsed work to examine, not measured savings or billed
time. PR #635 at `54c32804` returned low risk twice in
[run 49067109896](https://github.com/Data-Wise/medfit/actions/runs/49067109896)
and [run 49070195607](https://github.com/Data-Wise/medfit/actions/runs/49070195607).
Same SHA alone cannot show that PR text and base were unchanged.

Locally, the full source suite includes the 60 listed local-only files when
CI is unset. The local-only runner also owns 11 simulation gates. Counts
come from the two manifests at `94f7a0ec`. Read the manifests at run time.
The PR #635 full runs used different dependency versions, so neither could
replace the other. Later focused reruns addressed changed tests or a blocked
uv cache. A successful targeted rerun cannot turn a failed suite green.

### H5. Keep the GitHub verdict, avoid repeated setup

The CI maintainer would own two separate steps.

1. **Correct the baseline first.** The current name-only diff can lose the
   old name of a renamed risk file. Disable rename detection and collect
   NUL-delimited paths for both sides with `git diff --no-renames --name-only -z`.
   Confirm the event base is on the fetched target and is the first
   merge parent. Confirm
   the second parent matches the event head. Use that base and merge commit
   for one three-dot diff. Stop on stale refs or incomplete input. Preserve
   path bytes through classification and reject unsupported encodings.
   Restrict the R exemption to verified same-repository dev to main PRs.
   A fork named dev must pass the normal checklist. The maintainer approved
   both fixes. Use the union of base and proposed manifests. Test renames
   into, out of and between listed paths and both release cases against
   expected verdicts.
2. **Defer the shortcut** until those fixes land and risk-tier becomes a
   required check by separate decision. It was absent from both branches’
   required contexts on December 13. Keep the trigger and job name. After
   checkout, use the same paths and literal risk list as the corrected R
   check. Only a proven empty intersection may skip setup-r and Rscript.
   Run R on any hit, uncertainty or change to the workflow, classifier,
   risk list, library or entry point. Fail on missing or malformed rules.
   Keep manual reruns. Compare to the corrected baseline and document
   expected differences from the original job only for the fixes above.

Every edit reevaluates the current diff. High-risk body edits must rerun
the checklist even at the same SHA. Keep the PR body as data. Do not cancel
an earlier run on the basis of SHA alone. Confirm branch protection and
required contexts before rollout. Preserve main PR and push checks,
platforms, coverage, local versus hosted checks, monthly QC, lint,
pkgdown verification and deployment. No other same-head duplication was
established in the sample. Consider narrower metadata checks separately
only if a later audit establishes equivalent coverage.

Test the classifier against `tests/sim/risk-lib.R` using low and high risk,
edited valid and invalid bodies, base movement, renamed and deleted risk
files, policy changes, missing refs and unusual filenames. Replay the #635
case twice. Expect two visible verdicts and zero setup-r steps. For a
high-risk edited checklist expect two evaluations and a failing verdict on
removing an item. Compare offline fixtures with the corrected baseline
before rollout. Revert to unconditional setup on disagreement.

### H6. Run each equivalent local check once

The gates maintainer would own H6. First remove redundant scheduling within
one request, preflight uv and keep release runs off ordinary tasks as in
steps 3 and 4. Then measure remaining overlap across ten consecutive tasks.
Scan gate logs and receipts for completed eligible repeats under the full
key below. Record counts, summed duplicate runtime and unknowns separately.
Incomplete historical keys earn no credit. Collect missing inputs in
advisory mode. Publish a sanitized baseline before designing shared reuse.

Proposed threshold for a separate ledger PR is at least three remaining
duplicates totaling at least 30 minutes across those ten tasks. Below that,
stop at scheduling improvements. The threshold is a decision criterion,
not an observation. If approved, update both orchestrators, the gates role,
`scripts/README.md` and local runners together. Keep a worktree-local,
ignored ledger of individual checks. Plan the union of required checks
before executing. Elect one producer per exact key with an atomic lock.
A second requester waits for that result. On failure, interruption or stale
lock, require evidence of termination before replacing the producer. A failed
result remains a failure. Log each decision as run, wait, reuse or blocked,
with the reason, original run ID and duration.

1. Key by repository and worktree, exact clean HEAD and tree, command and
   normalized arguments, check kind, selected files or gates, runner and
   fixture digests including ignored inputs, R and toolchain, OS and BLAS,
   dependencies and library paths, relevant environment, seeds, workers and
   isolation. Record safe fingerprints only. Invalidate on unknown inputs,
   changed source during execution, missing logs, malformed or partial
   output, unapproved skips, failed exit or missing completion marker.
2. Enforce the existing source receipt rules in `scripts/README.md`,
   including `source_eligible=yes` and a successful finish. Require new
   structured evidence for other modes before reusing them. Validate exact
   test inventory, counts, warnings and skips against expected policy.
   Record the same eligible receipt in final gates and PR evidence. A
   report stamped at H2 still needs its own exact revision check.
3. Run focused checks early for feedback. Reuse identical focused tests,
   lint and simulations in final gates only on an exact match. Do not
   schedule a standalone quick suite when the requested quick package
   check already includes it. Run the full source suite once per required
   environment. Keep the quick package check, strict installed check and
   simulation gates separate. Preflight the writable uv cache before
   starting the full suite. Never use a dependency mismatch as a cache hit.
4. Do not launch the release-only runner on ordinary development tasks.
   On a release, retain a complete green receipt for the exact release
   commit. Source-suite execution and isolated test-file processes differ.
   Never substitute one for the other based on filename. Reuse an existing
   complete isolated run only with matching evidence. Give each attempt a
   unique directory and receipt. Reject dirty and untracked inputs, empty
   selections, failed workers and missing rows. Label tests-only and
   gates-only receipts partial so neither can satisfy or overwrite a
   release receipt. Preserve all local gates and the existing release rule.

Use disposable fixtures in `scripts/test-check-local.sh` and companion
runner tests. Two identical requests must produce one execution and two
references, including when concurrent. A new commit with the same tree,
changed helper, dependency, CI flag, filter, seed, worker count or missing
result must prevent reuse. Plant a stale CSV, dirty untracked helper,
interrupted run, empty manifest and partial receipt. None can earn release
credit. Verify one invocation per planned key and zero omitted checks.

### Adoption and rollback

Log decisions in advisory mode before any skipping. Use matched cases
for each phase independently. H5 need not wait for the H2–H3 pilot.
Record old and proposed invocation counts, setup time, wall time,
unexpected skips and verdicts.
Require all fixtures to pass, zero false reuses, identical required outcomes
and a demonstrated reduction on repeat requests. Archive sanitized results
and obtain maintainer acceptance separately for H5 and H6. Disable reuse
on disagreement and run the existing checks. Do not weaken required checks
to meet a time target.

## Opus review of repeated checks

**Needs attention.** Reconciled seven findings in this proposal. The high
finding changes the rename oracle. Five medium findings narrow the release
exception, classify whole roxygen blocks, separate routing receipts, require
a cost baseline and prioritize the interim approval fix. The low finding
adds a dev protection check and a concrete post-merge verification rule.
The revised design and fixtures still need verification before adoption.

Opus reviewed the plan, selected runtime and role contracts, risk workflow
and R rules, manifests and receipt guidance. It reproduced rename loss in
a disposable repository. Live GitHub, merge behavior, complete skill parity,
runner internals, companion plans and the revised text were outside its
review. Branch rules and the run sample were checked separately.

- Reviewed `planning/PROPOSAL-harness-evidence-2026-12-13.md`, SHA-256
  `2de5f953444db751bf9dfb6d956bba8565337a7962cded7730d0d1f36764d6ec`.
- Requested `opus`, effective `claude-opus-5-5`, deep profile, high effort,
  medium uncertainty. 500,073 tokens including 14,536 output, 11 turns,
  303.509 seconds (246.427 API), $1.08713. No evidence lease reported,
  no lease, turn or budget exhaustion and no circuit breaker.

## Earlier Opus review of routing

Opus returned **needs attention** on the routing draft. The revision separates
approval rules by runtime, records how to obtain a proof review, assigns tests
to each PR, narrows the prose exception, preserves pilot records and checks
for base drift. The later auto rule resolves the earlier standing exception.
This revision has not been reviewed again.

## Initial Sonnet review

Claude Sonnet returned **needs attention** on the first draft. All six findings
are addressed in this revision. Four medium findings led to the report trust
limit, separate live and offline procedures, measurable pilot criteria and
explicit invalidation rules. Two low findings led to the concurrency checks,
coordinated rollback and four separate PRs. The proposed live guard trial
remains deferred for separate approval.

Sonnet read the full draft and searched for contract terms. It did not inspect
the full producer contracts, CI overlap or prior PRs. The repository checks and
Git fixtures above were performed separately. Sonnet has not reviewed this
revision.

- Reviewed file `planning/PROPOSAL-harness-evidence-2026-12-13.md`, SHA-256
  `1ed2fc45d6b18fb6c5dfd9fe4c6c985dc2bf41cbaaea1ecde1bbe5b00d914533`.
- Requested `sonnet`, effective `claude-sonnet-5-5`, standard profile, medium
  effort and medium uncertainty. 44,602 tokens including 2,829 output, 3 turns,
  21.425 seconds (20.910 API), $0.11457. No evidence lease reported, no budget
  or turn exhaustion, no circuit breaker reported.

[Roadmap](medfit-roadmap.md) · [Tasks](TODOS.md) · [Earlier harness plan](PLAN-harness-review-fixes-2026-12-06.md)
