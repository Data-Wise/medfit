# Where medfit repeats verification

14 December 2026 · dev `3b1ad46d` · Audit and proposals only

**Start with two independent fixes.** Give website publication one owner and
investigate R-devel dependency cache misses. The biggest recurring local cost is
the second full suite after a squash. Changing that requires a separate decision
about what evidence the merged commit must supply.

| Priority | Observation | Potential gain | Cost and risk |
|---|---|---|---|
| 1 | Main push and publication both deployed `868b5dce` | 6m54s of runner time on this release | Small change, medium risk of missed publication |
| 2 | R-devel dependency setup consumed 23m33s of 27m48s | Investigate the longest release job first. Savings unknown | Low risk to measure |
| 3 | Two clean squash merges repeated 50m52s of source tests combined | About 25 minutes per comparable merge if policy changes | Medium effort, high assurance risk |
| 4 | Both hosts specify the same sequence in prose | Fewer scheduling errors and less drift | Medium effort, low risk in report-only mode |

These times overlap other work. They are neither additive elapsed savings nor
billing estimates. No check is disabled by this report.

## What runs today

1. **Intake.** Codex and Claude Code use parallel [Codex](../.agents/skills/medfit-orchestrator/SKILL.md)
   and [Claude](../.claude/skills/medfit-orchestrator/SKILL.md) instructions.
   Identify the branch, task, worktree, review scope and manual or explicit
   auto mode. Keep each host's push permissions separate.
2. **Change and feedback.** Implementation goes through independent oracle QA,
   targeted tests and affected simulations. When docs follow, pre-docs gates
   precede them. Docs-only tasks start with docs. Changes invalidate affected
   evidence. A final gate still runs on the finished revision. A quick check
   already includes its quick source suite.
3. **Local final checks.** [check-dev.py](../scripts/check-dev.py) runs harness
   parity, guard, receipt and risk fixtures, isolated installation, advisory
   docaudit, lint and Rforge package check with `--as-cran`. Add `--site` for
   rendered changes. Separately run `scripts/check-local.sh --full-tests`
   with NOT_CRAN true. The installed package and source suites exercise
   different inputs. Keep the [release-only long tier](../scripts/check-local-full.sh)
   out of ordinary dev runs. For web changes record link and headless checks
   against the fresh build. Virtual speech and axe do not establish native
   VoiceOver behavior or resolve manual contrast checks.
4. **Integration.** Validate stage reports and source identities, review the
   actual logs, scan the diff and PR body, then push and open the authorized
   PR. Independently review the live diff. The [guard](../scripts/integration_guard.py)
   checks live risk against paths and body, head, base, merge tree, threads,
   scope and check state. Auto applies only to the task's own eligible dev PR.
   After squash verify the actual parent and tree in a detached checkout and
   repeat local final gates there. The guard itself does not run those gates.
5. **Release.** Freeze the candidate, verify numerical and dependent-package
   evidence and the exact release receipt. Review the dev-to-main PR, verify
   hosted jobs and actual main tree, then verify publication, tag and live
   site under separate authorization. CRAN and #635 remain on hold.

## Local evidence

The two pairs below come from source logs, not just PR descriptions. Each of
the four runs passed 30,197 assertions in 276 files with five skips, no errors
or warnings and a clean eligible finish. Both pairs also repeated Rforge.
The site build ran on both sides of #647 only. Neither PR needed hosted jobs.

| PR | Before → after | Shared tree | Source seconds | Local log IDs |
|---|---|---|---|---|
| [647](https://github.com/Data-Wise/medfit/pull/647) CSS | 657ede30 → 2a4b6075 | abdcbdb5 | 1,546 → 1,549 | gWjFE1 → ZvnUXc |
| [648](https://github.com/Data-Wise/medfit/pull/648) planning and status | 7c5c76ff → 3b1ad46d | d2208604 | 11,441 → 1,503 | pZUUBp → 0UtZ1v |

For each ID inspect `medfit-check-local.<ID>/run.log` in the local temporary
directory. Compare `test_file finish`, `test_totals`, `source_end` and
`run finish`. These files are temporary. The #648 pre-merge outlier includes
4,791 wall seconds for the few-clusters harness with about 123 R-process CPU
seconds. The cause is unknown. Track elapsed time and CPU separately.
On #647 the slowest individual file took 131 seconds. A single slow test
does not explain the usual 26-minute total.

**No historical pair qualifies for automatic reuse.** The commits and
worktrees differ, and equal trees do not attest to ignored inputs, tools or
environment. The [H6 proposal](PROPOSAL-harness-evidence-2026-12-13.md)
requires exact keys. These observations do not count toward its threshold.
The parked seven-task pilot remains parked.

## GitHub inventory

All 12 definitions live in [workflows](../.github/workflows/). Routine dev
PRs have no required hosted contexts. Main's required names at inspection
were `ubuntu-latest (release)`, `gates (rest)` and `gates (reliability)`.
Check live rules again before changing any trigger.

| Workflow | Trigger and purpose |
|---|---|
| R-CMD-check | Main PR and push, manual. Five platform/R combinations plus noSuggests |
| gates | Main PR or manual. Six reliability and three other shards, two aggregators |
| lint | Main or master PR and push. Harness checks and lint |
| risk-tier | Main PR open, edit, synchronize or reopen. Body changes can affect admission |
| test-coverage | Main PR and push, manual. Scope check then instrumented tests. Main always runs coverage |
| pkgdown | Main/master PR with exclusions, push, published release or manual. PR builds only |
| qc-monthly | Monthly, manual or dev PR labeled run-qc. Four gate jobs plus drift. PRs do not publish |
| revdep-check | Weekly or manual downstream compatibility |
| s7-watch | Weekly or manual S7 version and lifecycle checks |
| site-links | Weekly or manual deployed-site crawl |
| rhub | Manual platform checks |
| claude | Selected issue, comment and review events subject to its job condition |

[Release PR #643](https://github.com/Data-Wise/medfit/pull/643) provides a
concrete comparison. The [PR site build](https://github.com/Data-Wise/medfit/actions/runs/49314021548)
took 7m53s and skipped deployment. The [main push](https://github.com/Data-Wise/medfit/actions/runs/49340729387)
and [published release](https://github.com/Data-Wise/medfit/actions/runs/49346361504)
each completed a deployment, taking 6m42s and 6m54s for the jobs. Same source
does not prove identical generated bytes. Main also reran lint, package checks
and coverage. Preserve these while they provide main-specific evidence.
Two risk runs on the same PR head also need the event payload compared before
calling them redundant.

The [R matrix](https://github.com/Data-Wise/medfit/actions/runs/49314021598)
shows 1,413 seconds installing dependencies on Ubuntu devel versus 184 seconds
checking the package. The longest reliability shard was 399 seconds. Rebalancing
simulation shards alone cannot meet the [ten-minute goal](PLAN-ci-under-10min-2026-11-27.md).

## Performance follow-up

**For developer wait time, benchmark two local workers first.** This keeps
both required verification passes. For release latency, investigate cache
misses before changing tests. Removing the second site deployment primarily
saves runner time after publication.

### Local scheduling experiment

On the two post-merge runs the source phase took 1,549 and 1,503 seconds.
The concurrent Rforge checks spanned approximately 455 and 144 seconds
respectively, measured from source.log to site-4.log or check.json file
modification times. Even eliminating Rforge entirely would leave the longer
source phase in place. Adding the two durations would overstate the wait.

I replayed the serial logs offline. In the first #647 run, sort all 276 files
by decreasing elapsed time, preserving logged order on ties. Assign each file
to the less loaded of two groups, choosing the first on ties. Freeze those
two lists of 138 files and sum the recorded times on each subsequent run.

| Run | Actual serial phase, s | Modeled worker A / B, s |
|---|---:|---:|
| #647 before merge, used to assign files | 1,546 | 772 / 772 |
| #647 after merge | 1,549 | 780 / 766 |
| #648 before merge, elapsed-time outlier | 11,441 | 7,123 / 4,315 |
| #648 after merge | 1,503 | 755 / 745 |

The longer group gives an optimistic estimate of about 13 minutes for each
ordinary post-merge run. This assumes unchanged file times, independent files
and no extra startup, memory pressure or contention. No parallel tests ran.
The outlier shows why historical wall times alone make unstable weights.

### Hosted R-devel comparison

Seven consecutive R-CMD-check runs, Ubuntu devel job only. Durations are
seconds from each step's start and completion timestamps. Hit includes a
successful fallback restore. A failed job contributes diagnostic data only.

| Run | Event | Cache | Dependencies | Package check | Job |
|---|---|---|---:|---:|---:|
| [46355951016](https://github.com/Data-Wise/medfit/actions/runs/46355951016) | PR | hit | 34 | 156 | 273 |
| [46356823852](https://github.com/Data-Wise/medfit/actions/runs/46356823852) | push | hit | 35 | 166 | 254 |
| [46695729182](https://github.com/Data-Wise/medfit/actions/runs/46695729182) | PR | hit | 50 | 200 | 326 |
| [46700561444](https://github.com/Data-Wise/medfit/actions/runs/46700561444) | push | hit | 43 | 167 | 263 |
| [49235797375](https://github.com/Data-Wise/medfit/actions/runs/49235797375) | PR, failed | miss | 1,562 | 190 | 1,801 |
| [49314021598](https://github.com/Data-Wise/medfit/actions/runs/49314021598) | PR | miss | 1,413 | 184 | 1,668 |
| [49340729585](https://github.com/Data-Wise/medfit/actions/runs/49340729585) | push | miss | 1,302 | 160 | 1,524 |

Median setup rose from 39 to 1,413 seconds. Package-check times overlap.
The three misses built OpenMx 2.23.3 in 691, 625 and 577 seconds respectively.
Compilation is inside setup and can overlap other builds. The samples differ
in date, source and R revision. They cannot isolate the cause of a miss or
establish the gain from a new cache policy. Check cache scope, retention,
evictions and key changes before adding another cache. The existing action
already saves and restores dependencies.

### Proposed measurement and rollback rules

- **Local trial.** Alternate serial and two-worker runs for five matched
  pairs on one clean revision, same machine, R libraries, seeds, BLAS threads
  and concurrent workload. Use independent temporary checkouts. Measure total
  phase time including startup and aggregation. Require at least 20% median
  improvement and four faster pairs. Reject on changed outcomes, missing or
  repeated files, new skips, snapshot changes or unacceptable memory pressure.
- **Hosted trial.** Compare like cache states and equivalent dependency sets.
  Record setup, compilation, check and total job time separately. Investigate
  setup above five minutes and flag jobs above the existing ten-minute goal.
  Include cache maintenance costs. Never remove OpenMx checks to meet a budget.
- **Decision log.** Record revision, environment, baseline, trial, correctness,
  and keep or revert for every attempt. Current decisions are to advance the
  two-worker model to a controlled trial and investigate cache visibility.
  Neither result warrants enabling an optimization yet.

## Proposed refactor and decision points

### First changes to trial separately

- **Website owner.** Keep main pushes as the normal publisher. Serialize writes
  by destination, including the manual route. On release verify the deployed
  source, generated version, assets and destination. Skip only with trustworthy
  matching deployment evidence. Recover missing publication through a guarded
  rebuild. Reject stale tags that would overwrite a newer site. Test concurrent
  events, failed push, manual recovery, tag mismatch and preservation of dev/.
  Retain the previous artifact and restore the old trigger if recovery fails.
- **CI maintainer.** Extend the seven-run sample with download and compilation
  timings for the next five comparable R-devel runs. Compare cold and warm installs before
  adjusting dependency caches. Separate OS, R build, dependency resolution and
  toolchain keys. Never substitute release R for devel. Roll back on stale
  packages or changed check results.
- **Harness maintainer.** Generate one ordered check list from change class,
  stage and target. Let both hosts consume it and keep permissions at each
  host boundary. First print the list beside current decisions. Test planning,
  CSS, README, executable script, optimizer rename, mixed and release diffs.
  Unknown inputs select full verification. Keep one full producer per request,
  reference its log from both reports and prevent a standalone quick run when
  already included. Do not remove an early focused run that informs edits.

### Local policy options requiring approval

1. **Keep strict verification.** Benchmark two isolated source workers against
   serial execution. Partition by historical CPU time. Verify file union,
   counts, skips, seeds, temporary files and snapshot integrity. Return to serial
   on any discrepancy. Do not change numerical tolerances.
2. **Reduce post-merge work.** Compare a proposed shorter decision with actual
   full runs while both still execute. Restrict any later exception to trusted
   same-tree dev squashes. Keep the live guard, actual parent/tree verification,
   clean detached install, load smoke test and affected docs checks. Require
   trusted immutable evidence, expiry, input fingerprints and a new binding
   to the merge. Missing evidence, changed environment, commit-sensitive tests,
   dirty inputs or release work require full verification. This explicitly
   changes the current cross-commit policy and requires separate approval.
3. **Consider a narrow administrative path last.** #648 changed two files
   excluded by .Rbuildignore. Source tests still read planning fixtures
   ([example](../tests/testthat/test-twolevel-few-clusters-harness.R#L839)).
   Prove an exact file allowlist against readers and generated outputs. Never
   skip by directory or Markdown suffix. Preserve full pre-PR tests unless the
   standing repository requirement changes.

### Acceptance and rollback

Keep the existing H2/H3 acceptance decision separate. Before a shared check
ledger, measure ten consecutive eligible tasks under H6. Require at least three
verified duplicates totaling 30 minutes, then seek separate approval. Record
unknowns, false matches, critical-path time and runner minutes separately.
Any disagreement disables reuse. One explicit full-run override must bypass
every optimization. Do not combine trigger edits, local admission changes and
test parallelism in one PR.

Opus reviewed an anonymous timing summary only. Its staged comparison and
rollback recommendations are incorporated above. A SHA alone is insufficient
for deployment reuse, and build exclusions alone cannot justify skipping source
tests. No repository files were supplied for that review.

## Documentation drift

The [roadmap](medfit-roadmap.md) still calls the monthly metric fix pending
in its maintenance paragraph. The [task list](TODOS.md) records #640's five
verified jobs but still lists release steps for the shipped 0.23.0 milestone.
Reconcile those records against individual receipts before marking substeps
complete. No pilot, release or workflow changes are part of this audit.
