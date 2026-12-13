# medfit harness review and proposal

December 13, 2026 · dev at `94f7a0ec` · Proposal only

**Recommendation.** First bind integration to the reviewed revision. Then check
whether stage reports are current in both runtimes. Keep human authorization
separate from evidence of correctness. No change to release holds, test tiers
or runtime permissions.

## What still needs attention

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

## Four proposed changes, in order

Each row is a separate reviewable PR. Roles indicate proposed responsibility.
The maintainer has not assigned work or authorized implementation.

- **H1 · Orchestrator maintainer** — Align Phase 5 in both copies and CLAUDE.md
  with the applicable approval rules and live PR checks below. Stop on absent
  authority or changed PR identity. Verify guard arguments without merging.
- **H2 · Gates maintainer** — Add a read-only local report checker and
  fixtures. Update the gates producer and both consumers together. Every valid
  fixture passes. Every invalid fixture stops at its expected stage.
- **H3 · QA maintainer** — Extend QA invalidation to execution inputs and path
  changes. R renames, runtime tags and runner changes force QA. Pure
  documentation examples preserve it under the rules below.
- **H4 · Runtime maintainers** — Prefer host-provided worktree placement and
  typed roles when available. Preserve manual role contracts as fallback.
  Exercise both launch paths and detect a planted shared-policy mismatch in CI.

### H1. Live integration procedure

The orchestrator owns network reads. For Codex, retain per-push app approval
and explicit authorization for the specific integration. Honor narrower
restrictions on existing branches. No report, worktree or standing instruction
overrides a current restriction.

Read the live repository, PR number, head and base names and SHAs, draft state,
mergeability, unresolved threads and required checks. Compare the approved
scope and reviewed commit with the remote head and local HEAD. Stop on missing
data, missing authorization, pending or failing checks, unresolved findings or
a changed base or head. Recheck immediately before integration. A moved base
requires a fresh diff and checks. A head guard alone cannot freeze the base.

For an authorized feature-to-dev squash only, the proposed invocation is:

```sh
gh pr merge "$PR" --repo Data-Wise/medfit --squash --match-head-commit "$REVIEWED_SHA"
```

Local CLI help confirms the flag. Mock the command and a head change in tests.
A live rejection on a deliberately moved disposable PR needs separate
authorization in a sandbox repository. Keep this evidence pending until
obtained. Never use a production PR as a test.

### H2. Offline report check

Proposed `scripts/check-agent-reports.R` takes task, run kind, docs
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
files. Additions, deletions, binary and mode changes invalidate QA. Exempt only
plain roxygen prose edits in existing R files when generated code,
registration, load order and execution inputs are unchanged. Treat directives
such as `@include`, `@export`, `@importFrom` and `@useDynLib` as executable
inputs. Rerun QA on uncertainty. Documentation and final gates still expire on
every new commit.

### H4. Shared policy and rollout

Check common rules in CI against the explicit differences in CLAUDE.md. Keep
launch, placement and push policy runtime-specific. Update affected role
contracts, both skills, registries and the policy record in the same PR
whenever a contract changes.

Use offline Git fixtures for both valid run types and for duplicate verdicts,
missing source, nonancestors, pre-docs mode, empty commits, reverts, changed
tests, R renames, each directive above and runner changes. Mock head movement,
wrong base, missing checks, unresolved feedback and absent approval. No fixture
may push or merge.

Pilot H2–H3 alongside existing manual checks on ten real tasks, including at
least three implementation, three docs-only and two partial reruns. Record SHA,
run kind, manual decision, validator decision, discrepancy and resolution in
the task’s ignored report workspace. Summarize counts and maintainer sign-off
in the harness plan. Require all fixture outcomes correct, zero false accepts
and zero unexplained differences. Repeat affected cases after a fix. This is an
acceptance sample, with no claim about error rates. Keep current blockers until
the maintainer accepts the evidence. Revert dependent changes in reverse order
with both runtime contracts together. Preserve H1 safeguards even if the
validator is disabled.

## Review reconciliation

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
