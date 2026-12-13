# Implementation Plan: medfit harness review fixes

**Follow-up, 2026-12-13.** #620 and #621 established the source and runtime contracts. The [reconciled proposal](PROPOSAL-harness-evidence-2026-12-13.md) documents two reproduced gaps in T1 and follow-ups to T2 and T9. The [decision queue](TODOS.md) is separate from the December 6 decisions. No new authority is granted.

Source: the read-only harness review of 2026-12-06 (`agentic-harness:harness-review`), revised after a Codex adversarial
review the same day (see "Review log"). Task state lives in this file, per `CLAUDE.md` ("Agent Harness"); `tasks/plan.md`
and `tasks/todo.md` are the closed `fixed_x` plan and are not touched. Every claim below was read from `origin/dev`
(`d9bd85e1` and later); a worktree checked out at an older commit shows older text.

**Routing update, 2026-12-13.** Use Sonnet High for code and tests. Use Opus for math, statistical methods, architecture decisions and planning. Split mixed reviews by responsibility. The proposal preserves independent Opus review and the math-proof skill for proofs. Runtime changes remain proposed.

## Overview

The harness (4 agents, 3 skills, `references/tools.md`, plus a tracked Codex copy under `.agents/skills/`) is wired
consistently and its dry-run reads cleanly. The review found record drift, one standing-preference conflict, an unsafe
interaction between partial reruns and push authority, and a second copy of the harness the first pass missed. This plan
fixes them in an order that narrows what the orchestrator may do unattended before it widens it.

## Findings carried into tasks

| # | Finding | Evidence (on `origin/dev`) | Task |
|---|---|---|---|
| F1 | `.claude` orchestrator Phase 5 asks before every push and PR; the recorded standing preference (2026-11-22) authorizes push and PR for in-scope work and keeps the ask for merge | memory `push-and-open-pr-authorized-merge-asks`; `.claude/skills/medfit-orchestrator/SKILL.md` Phase 5 | T2 |
| F2 | "Active plan" pointer names the shipped 0.21.0 lavaan-parity plan; Phase 0 step 3 stops and asks on a stale or completed pointer | `CLAUDE.md:684` | T4 |
| F3 | Change-history table has one row; git shows five later harness commits | `CLAUDE.md` "Agent Harness" table; `git log -- .claude/agents .claude/skills`: #335, #337, #340, #391, #519 | T3 |
| F4 | Entry-point directive is worded "advisory" | `CLAUDE.md:663` | T5 |
| F6 | Possible trigger overlap between the orchestrator and `medfit-risk-tier` (untested) | skill descriptions | T6 |
| F7 | `tools.md` is dated 2026-10-24 | `references/tools.md` | T7 |
| F8 | `.codex/` is untracked and not ignored in the main checkout; it is not the Codex copy of the harness | `git ls-files .codex` is empty | T8 |
| F9 | The Codex copy is the tracked `.agents/skills/` (added by #335); its orchestrator has its own Phase 5 that asks before every push, and its own "Launching a stage (Codex)" block, so it differs from `.claude/` on purpose and by drift | `diff` of the two orchestrator files; `git show 9c896ee0` | T9 |
| F10 | Partial reruns reuse `_agents_workspace/` and run only the named stage onward, and Phase 5 needs PASS reports that carry no source revision; a gates fix can leave an earlier implementer or QA PASS stale | orchestrator Phase 0 step 4 and Phase 5; `medfit-gates.md` allows gate fixes | T1 |
| F11 | The harness's own verification contract (final gates need the full suite and two package checks, even for docs-only runs) is stronger than the docs-only tier | `medfit-gates.md` "final PASS"; orchestrator Phase 4 | all tasks (see "Verification tier") |
| F12 | Two tests pin the record: `CLAUDE.md` "Current status" must name the `DESCRIPTION` version in its first 160 characters, and `.STATUS`' newest 40 lines must mention it | `tests/testthat/test-docs-release.R:66-72` | T4 |

Dropped after checking: the earlier "status paragraph says 0.22.2 is in prep" finding. On `origin/dev`, `CLAUDE.md:705`
already says `dev is 0.22.2.9000 after the GitHub release of v0.22.2`. It came from a stale worktree copy.

## Decisions the maintainer must make first

- **D-A (T2):** Push authority per runtime. Claude Code: apply the 2026-11-22 standing authorization (push and open the PR
  after final gates, provenance check and leak scan; ask before merge). Codex: `~/.codex/AGENTS.md` routes each
  push through the app approval prompt, so the `.agents/` copy keeps asking. Default: this split. Say if you want one rule
  for both.
- **D-B (T4):** Which plan is the active plan the orchestrator reads. `PLAN-followups-0.22.2-2026-12-01.md` is a CRAN
  follow-up list, not an engine-task plan, so the pointer may be left empty and Phase 0 asks, as documented.
- **D-C (T5):** Keep the entry-point directive advisory, or make it a gate limited to plan-task work.
- **D-D (T9):** Source-of-truth policy for `.agents/skills/` versus `.claude/skills/`: which sections must match, which
  may differ, and whether a script checks it.
- **D-E (verification tier):** Run `medfit-gates` in `final` mode (full suite and two package checks) for these
  prose-only edits, as the harness requires, or record an explicit waiver for prose-only changes. Default: final gates.

## Decisions recorded 2026-12-06 ("use the defaults")

The maintainer chose the defaults. D-A and D-E had defaults written above; D-B, D-C and D-D did not, so the least-change
option was taken for each and is stated here so it can be reversed.

| Decision | Outcome |
|---|---|
| D-A | Split by runtime: the `.claude/` orchestrator follows the 2026-11-22 standing authorization (push and open the PR after final gates, a matching `Source:` and a clean leak scan; ask before merge); the `.agents/` copy keeps asking, because Codex routes each push through the app approval prompt. |
| D-B | No active plan: replace the stale pointer with a statement that none is open, so Phase 0 asks, as documented. |
| D-C | Keep the entry-point directive advisory, and add one sentence saying why (the harness is for plan-task work; a hard gate would fire on trivia). |
| D-D | `.agents/` must match `.claude/` on phases, the verdict and `Source:` contract and the gate rules; it differs by design in the "Launching a stage (Codex)" block and the push-approval rule. No checking script for now; the normalized `diff` saved by T9 is the check. |
| D-E | Run `medfit-gates` in `final` mode for every phase's PR; no waiver. |

Choosing defaults settles the open questions. It does not authorize implementation: no task (T1 to T9) has started.

## Verification tier

These tasks edit files that define the harness itself. `medfit-gates.md` requires a `final` PASS (full suite via
`scripts/check-local.sh --full-tests`, plus the two package checks) before a PR, and the orchestrator requires final gates
for docs-only runs. The docs-only tier (`pre-pr-testing.md`) is a general rule that this harness contract exceeds. Unless
D-E waives it, every phase's PR runs the final gates and quotes counts. Edits to `CLAUDE.md` additionally run
`tests/testthat/test-docs-release.R` (F12).

## Task list

### Phase 1: Narrow before widening

#### Task T1: Bind reports to a source revision and invalidate stale stages (S)

**Description:** Each stage report ends with a `Source: <git sha>` line before its `Verdict:` line. A partial rerun that
changes files invalidates every later report and any earlier report whose inputs it changed. Phase 5 refuses a PASS whose
`Source:` does not match a descendant-clean state of the current branch tip. Apply the same text to `.agents/` (T9 keeps
the two in step).

**Acceptance criteria:**
- [x] The orchestrator and the four agent files state the `Source:` line and the invalidation rule.
- [x] A scenario in "Test scenarios" covers "gates fix after QA PASS" and ends in a QA rerun, not a push.

**Verification:**
- [x] Final gates on the tree; re-read Phase 0 step 4 and Phase 5 against the scenario.

**Dependencies:** none. **Files:** `.claude/skills/medfit-orchestrator/SKILL.md`, `.claude/agents/*.md`. **Scope:** M.

### Checkpoint: provenance in place
- [x] T1 merged; final gates green; no push-authority change has landed yet.

### Phase 2: Align push authority and the record

#### Task T2: `.claude` Phase 5 follows the standing authorization (XS)

**Description:** Per D-A, edit Phase 5 so that, after every required report states PASS with a matching `Source:`, and the
leak scan of the diff and PR body is clean, the orchestrator pushes the feature branch it created and opens the PR to
`dev`, watches CI, and asks before merging. Creating a worktree or branch still needs an explicit request. The sentence that
a follow-up or CI-fix request never implies authorization to push keeps its force for branches the orchestrator did not
create and for work outside this repo.

**Acceptance criteria:**
- [x] Phase 5 states the standing rule and its limits (provenance, leak scan, own branch, merge still asked).
- [x] No other `.claude/` file contradicts it; the `.agents/` copy is untouched here (T9).

**Verification:**
- [x] `grep -n -i 'ask' .claude/skills/medfit-orchestrator/SKILL.md .claude/agents/*.md` shows no ask-before-push left in
      `.claude/`; the applicable approval gates for other runtimes are named, not deleted.
- [x] Final gates.

**Dependencies:** D-A, T1. **Files:** `.claude/skills/medfit-orchestrator/SKILL.md`. **Scope:** XS.

#### Task T3: Complete the change-history table (XS)

**Description:** Add one row per later harness commit to the "Agent Harness" table: #335 (2026-10-25, close fail-open
paths, Codex copy), #337 (2026-10-25, one full suite per task, QA flags in one batch), #340 (2026-10-25, D4 gates note),
#391 (2026-11-09, final PASS requires the package checks), #519 (2026-11-23, local verification), plus rows for T1, T2 and
this plan's other edits when they land. Dates and targets come from `git log`, not memory.

**Acceptance criteria:**
- [x] Every commit that touched `.claude/agents`, `.claude/skills` or `.agents/skills` has a row.

**Verification:**
- [x] The hashes from `git log --format='%h %ad' --date=short -- .claude/agents .claude/skills .agents/skills` all appear.
- [x] `tests/testthat/test-docs-release.R` passes (F12).

**Dependencies:** T1, T2 (rows for them). **Files:** `CLAUDE.md`. **Scope:** XS.

#### Task T4: Refresh the "Active plan" pointer under the test constraints (S)

**Description:** Replace the stale "Active plan" text per D-B. Keep `Current status` naming the `DESCRIPTION` version in its
first 160 characters (F12) and point to `.STATUS` for the rest instead of restating it. Record, as a known constraint, that
`.STATUS`' newest 40 lines must mention the version: the string sits at line 21 now, and each entry added at the top costs
two lines, so about nine more entries would fail the test.

**Acceptance criteria:**
- [x] The pointer names an open plan, or states that none is, so Phase 0 behaves as documented.
- [x] The `Current status` line still passes the 160-character check.

**Verification:**
- [x] `tests/testthat/test-docs-release.R` passes on the tree; `git tag --list v0.22.2` agrees with the status text.

**Dependencies:** D-B. **Files:** `CLAUDE.md`. **Scope:** S.

### Checkpoint: record is current
- [x] T1 to T4 merged to `dev`; final gates green.

### Phase 3: Decisions and cleanups

#### Task T5: Entry-point directive (XS)

**Description:** Per D-C, either leave "advisory" with a sentence saying why, or reword as a gate limited to plan-task work
and native-engine fixes, keeping questions, status checks, one-line edits, release work and CRAN work outside it.

**Acceptance criteria:**
- [x] The directive matches Phase 0's triage rules with no wider scope.

**Verification:**
- [x] Re-read Phase 0 against the text; the out-of-domain classes are still excluded.

**Dependencies:** D-C. **Files:** `CLAUDE.md`. **Scope:** XS.

#### Task T6: Entry-point routing queries (S)

**Description:** Write 8 should-route and 8 should-not-route user prompts for the orchestrator as an entry point, with near
misses from the other skills ("CI failed", "prepare the PR", "redo the gates", "start T4b", "what does `.sem_vcov()` do?").
Composition is intended: the orchestrator delegates to agents that follow `medfit-risk-tier` and `medfit-oracle-check`, and
`medfit-gates` is also called directly on CI events. So assert exclusivity only at the entry point (one skill per user
prompt), not for downstream use. Adjust descriptions only where an entry prompt could reach two skills.

**Acceptance criteria:**
- [x] The prompt list is saved under `_agents_workspace/` with an expected route for each.
- [x] Descriptions change only where an entry prompt collides; collisions found and fixed (or "none") are recorded.

**Verification:**
- [x] Each entry prompt is read against the three descriptions; actual triggering is not claimed, only description fit.

**Dependencies:** none. **Files:** the skills' `SKILL.md` descriptions. **Scope:** S.

#### Task T7: Re-confirm the tools registry and every referenced path (S)

**Description:** Re-confirm each row of `references/tools.md` and update its date. Resolve every path and command referenced
by the harness files relative to the file that names it, in both `.claude/` and `.agents/` (for example
`../../scripts/README.md` from `.claude/agents/` resolves to the repo-root `scripts/README.md`, which exists). Check that the
named commands run, not only that files exist.

**Acceptance criteria:**
- [x] Date updated; each unchanged row re-checked against a current command or file.
- [x] A list of every referenced path with its resolved target and result is saved under `_agents_workspace/`.

**Verification:**
- [x] The list shows no unresolved path; `scripts/check-local.sh --help` and the cited workflow files exist.

**Dependencies:** none. **Files:** `references/tools.md`, harness files with a wrong link if any. **Scope:** S.

#### Task T8: Disposition of the untracked `.codex/` (XS)

**Description:** `.codex/` (`agents/`, `config.toml`, `guard-session-counts`) is not the Codex copy of the harness. Read
`.codex/config.toml` before any `git add` (pre-stage secret scan rule), then track it, ignore it, or leave it. A documented
leave-as-is decision satisfies this task.

**Acceptance criteria:**
- [x] The decision and its reason are recorded in this file; `.gitignore` or the tree changes only if the decision is to
      track or ignore.
      **Decision (2026-12-06, maintainer): leave `.codex/` untracked.** Nothing is staged, so `.codex/config.toml` was
      not opened; `.codex/` is not the Codex copy of the harness (that is the tracked `.agents/skills/`, see T9). No
      `.gitignore` or tree change. Revisit only if `.codex/` is ever to be committed (read `config.toml` first).

**Verification:**
- [x] `git status --short` either no longer shows `.codex/`, or the decision to leave it is written down.

**Dependencies:** none. **Files:** `.gitignore` (only if ignoring). **Scope:** XS.

#### Task T9: Source-of-truth policy for `.agents/skills/` (M)

**Description:** Per D-D, state which parts of `.agents/skills/` must match `.claude/skills/` (phases, verdict contract,
`Source:` rule from T1, gate rules) and which differ by design (the "Launching a stage (Codex)" block, the push-approval
rule from D-A). Apply the T1 text to `.agents/`. Record the policy in the harness section of `CLAUDE.md`, and decide whether a
script checks it.

**Acceptance criteria:**
- [x] The policy is written; after normalizing the Codex-only blocks, `diff` of the two orchestrator files shows only the
      allowed differences.
- [x] The `.agents/` copy states the Codex push-approval requirement without contradicting the `.claude/` rule.

**Verification:**
- [x] The normalized diff is saved under `_agents_workspace/`; final gates.

**Dependencies:** D-D, T1, T2. **Files:** `.agents/skills/**`, `CLAUDE.md`. **Scope:** M.

### Checkpoint: complete
- [x] All tasks ticked or explicitly dropped in this file; final gates green on the final tree.
- [x] A fresh `harness-review` finds no high or medium item left.

## Risks and mitigations

| Risk | Impact | Mitigation |
|---|---|---|
| T2 widens push authority while stale PASS reports can still be consumed | High | T1 lands first and is a checkpoint |
| One push rule is applied to a runtime that requires per-push approval | High | D-A splits it by runtime; the `.agents/` copy keeps asking |
| The Claude and Codex copies drift apart | Medium | T9 policy and a normalized diff |
| `CLAUDE.md` edits break the 160-character or 40-line checks | Medium | Run `test-docs-release.R`; T4 records the margin |
| T4 points the orchestrator at a plan that is not an engine-task plan | Medium | D-B allows "no active plan" |
| T5 hard gate makes the orchestrator fire on trivia | Medium | Keep the Phase 0 exclusions in the directive |
| Lighter verification than the harness demands | Medium | D-E defaults to final gates; any waiver is explicit |
| Description edits in T6 change triggering for other work | Medium | Change only colliding phrases at the entry point |

## Review log (Codex adversarial review, 2026-12-06)

Each finding was checked against `origin/dev` before the plan was changed.

| Codex finding | Verdict | Change |
|---|---|---|
| High: D-A ignores the Codex runtime's push approval | Accepted for the Codex copy (`~/.codex/AGENTS.md` line 26); its consequence for unattended pushes is inference | D-A split by runtime |
| High: the Codex copy is `.agents/skills/`, not `.codex/` | Accepted, verified (`git ls-tree`, `diff`) | F8, F9, T8, T9 |
| High: partial reruns can consume stale PASS reports | Accepted, read in Phase 0 step 4 and Phase 5; consequence is inference | F10, T1, ordering |
| Medium: the status-paragraph finding is already fixed | Accepted, verified at `CLAUDE.md:705`; the stale text came from an old worktree | F5 dropped |
| Medium: docs-only tier contradicts the harness's final-gates contract | Accepted, verified in `medfit-gates.md` | "Verification tier", D-E |
| Medium: exclusivity in T5 breaks intended delegation | Accepted | T6 limited to entry-point routing |
| Medium: a broken `../../scripts/README.md` link | **Rejected**: from `.claude/agents/` it resolves to the repo-root `scripts/README.md`, which exists | T7 keeps the path check, with this case as the example |
| Medium: T3 dedup conflicts with `test-docs-release.R` | Accepted, verified at lines 66-72 | F12, T4 |
| Low: "leave it" cannot pass the `.codex/` task | Accepted | T8 acceptance |
