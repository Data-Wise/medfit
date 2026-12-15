# Advisory check selection for medfit

**Module** [check-selection](capability-map.md) · Version 1 · Approved 2026-12-14

## Objective

Before scheduling work, give Codex and Claude Code the same ordered list of
required checks for the same inputs. Show why each check appears, which
requests overlap and which facts are missing. A reviewer must be able to
trace every request back to the rule that produced it.

This proposal makes the existing [check inventory](../../../scripts/README.md#local-verification)
inspectable. The [H6 proposal](../../PROPOSAL-harness-evidence-2026-12-13.md)
still governs any later reuse decision. The two same-tree squashes in the
[audit](../../REPORT-workflow-audit-2026-12-14.md) must each retain separate
before and after inventories. Neither pair qualifies for reuse.

## Inputs and results

Read a local snapshot containing the target, event, stage, change paths and
statuses, optional requested checks, clean source identities and environment
facts. Include both paths for renames and the original path for deletions. Record the
base, head and tree, worktree identity, and policy version. Compare against
the actual checkout. Treat dirty, missing, stale or conflicting evidence as
incomplete. Never interpret absent paths as an empty validated diff.

Output one versioned JSON document on standard output. Include the input
identities, ordered checks, unknowns and disagreements. Each check carries
a stable ID, stage, scope, reason, rule reference, prerequisites, request
origins and any containing command. Separate local commands, hosted jobs,
human decisions and live guard requirements. Keep commands as argument
arrays. Never execute input text.

| Condition | Advisory behavior |
|---|---|
| Same request within one stage | Show one entry with every origin when all inputs match |
| Parent includes a requested child | Show the containment link and retain both requests |
| Different stage, checkout, inputs or mode | Keep separate entries even for an identical tree |
| Missing comparison facts | Show possible overlap only. Credit zero savings |
| Incomplete classification or conflicting rules | Flag manual review and preserve the union of applicable checks |
| Malformed input or unsupported schema | Reject with a diagnostic and no usable inventory |

Use exit 0 for a complete inventory, 2 for incomplete and 1 for invalid
input or internal failure. All three leave the current scheduling process
in control. A successful invocation makes no claim that tests passed.
If the advisor fails, both hosts retain their existing manual obligations.

## Required examples

| Input | Expected result |
|---|---|
| Planning Markdown and .STATUS on dev, as in #648 | Docs checks, final check-dev and full source suite. No automatic hosted job on ordinary PR open |
| Homepage CSS, as in #647 | Add the site build and identify task-specific link and accessibility checks. Preserve the full suite |
| Default quick package check plus explicit quick source request | Mark the embedded quick suite. Keep full source and installed checks distinct |
| Numerical edit plus docs | Preserve independent oracle review, relevant simulations, focused pre-docs feedback and final gates |
| Optimizer file renamed out of scope | Evaluate the old path too. Retain live checklist validation |
| scripts/README.md versus an executable script | Apply the existing narrow guide exception only when validated. Preserve executable-script QA |
| Dev PR labeled run-qc | Identify the four QC gate jobs and drift job separately from ordinary dev checks |
| Release PR to main | Keep release verification, dependent checks and hosted jobs. A dev inventory cannot satisfy them |
| Squash with matching tree and different commit | List post-merge parent and tree checks and fresh final gates |
| Unknown base, changed helper or missing toolchain details | Report missing facts or changed inputs. Do not collapse affected entries |

Request equivalence requires the same command and arguments, stage, worktree,
source, selected files, fixtures, helpers, dependency versions, R libraries,
platform, BLAS, relevant options, seed, workers and isolation. Compare only
safe fingerprints. Missing values never compare equal. An explicit repeat
for independent evidence has a different purpose and stays separate.

## Local interface and ownership

Use Python 3.12 and the standard library. See the [input guide](../../../scripts/README.md#optional-check-inventory)
for the request fields and exit codes.

```sh
python3.12 scripts/check_selection.py --input _agents_workspace/example/request.json
python3.12 -m unittest discover -s scripts -p 'test_check_selection.py'
```

Current verification commands remain available independently.

```sh
python3 scripts/harness_parity.py
python3 scripts/test-integration-guard.py
python3 scripts/test-harness-receipts.py
sh scripts/test-risk-tier.sh
python3.12 scripts/check-dev.py
scripts/check-local.sh --full-tests
```

Use `python3.12 scripts/check-dev.py --site` in place of plain check-dev
for rendered changes. Its harness checks already include the first four
commands. They are listed for targeted diagnosis, not a second scheduled run.

Keep selection and fixtures in `scripts/`. Keep host instructions in
[Codex](../../../.agents/skills/medfit-orchestrator/SKILL.md) and
[Claude Code](../../../.claude/skills/medfit-orchestrator/SKILL.md).
The gates role owns the inventory. The host owns permissions and may save
sanitized output under the ignored task workspace. Keep push and merge
authority out of the shared selection rules.

Use snake_case fields and predictable ordering. Follow the repository's
[Python harness style](../../../scripts/harness_parity.py). Example of a
single entry's command field in Python:

```python
command = ["python3.12", "scripts/check-dev.py", "--site"]
```

## Acceptance and verification

- Run every example against both host adapters with independently specified
  expected IDs, reasons and prerequisites. Require identical check lists.
  Keep host-specific authorization text outside the comparison.
- Repeat each fixture twice. Require byte-identical normalized JSON, stable
  ordering and no lost request origins. Change one comparison input at a
  time and verify that false matches fail. Include spaces and newlines in paths.
- Plant missing full-suite, dropped rename, false child containment and
  cross-commit reuse defects. Each must fail a test. Cover every fallback
  branch. Existing parity, guard, risk and receipt tests must stay green.
- Verify no network, package installation, test execution, checkout writes
  or permission changes by the selector. Permit read-only Git inspection.
  Reject unexpected command input and redact sensitive environment values.
- Compare ten warm local invocations on a recorded fixture and machine.
  Proposed budget is a median below two seconds to produce the inventory.
  Report cold startup separately. No end-to-end speedup is claimed.

## Boundaries and deferred decisions

**Always** retain current verification, live admission, scientific review
and release requirements. Preserve disagreements for manual inspection.

**Ask first** before changing check coverage, adding dependencies, enabling
automatic scheduling, sharing evidence across revisions or changing CI.

**Never** translate a recommendation into permission, skip an unknown check,
record credentials, or count these examples toward the parked pilot.

Parallel execution, post-merge shortcuts, website publishing and R-devel
caching belong to the other modules. The proposed two-, ten-, fifteen- and
three-minute targets for administrative, website, code and post-merge work
are future performance goals. They confer no authority to omit tests.

**Decision.** The maintainer approved advisory-only selection and the median
reporting budget below two seconds. See the [implementation plan](plan.md).
