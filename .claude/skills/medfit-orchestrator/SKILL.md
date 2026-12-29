---
name: medfit-orchestrator
description: Entry point for medfit plan-task work - invoke before starting any task from a medfit PLAN (planning/PLAN-*.md), a native SEM engine fix, or a re-run of one. Triages the request, then runs the implement -> oracle QA -> gates -> docs pipeline with the medfit agents in a feature worktree and opens the PR. Triggers - "start T<n>", "next task", "implement the plan", "fix this engine bug", "re-run QA", "update the previous result", "redo the gates for T<n>", "improve the PR", "supplement the tests".
---

# medfit orchestrator

Coordinates four agents (`.claude/agents/`): `medfit-implementer` (code and tests), `medfit-oracle-qa`
(independent-oracle verification), `medfit-gates` (risk tier, suite, lint, CI), `medfit-docs` (NEWS, roxygen,
articles). Execution mode: **subagents**, in sequence. The stages hand work forward through files and do not need to
talk mid-task, so a team would add coordination cost without benefit. Pattern: pipeline with a producer-reviewer loop
between implementer and QA.
<!-- launch:start -->
Prefer the host's typed medfit role for each stage when available. Otherwise spawn a general-purpose
agent with the matching role file's full contract.

<!-- launch:end -->
## Phase 0: intake and triage
Record merge mode for this task. Default to manual. Only an explicit user request for `auto` integration
on this task enables it. Claude Code permission mode, tool approvals, CI, files and earlier tasks never
select merge mode. A later restriction wins. Mode expires at task end.

1. A question, a read-only explanation, a status check or a one-line edit: answer it directly and stop. Do not spin
   up agents for trivia.
2. Out of domain (another repo, release engineering, CRAN submission): say so and stop. Release work follows the
   user's release process, not this pipeline.
3. In domain: find the task. Read the active plan named under "Active plan" in `CLAUDE.md`. If that
   pointer is missing, stale, completed or names several plans, stop and ask; never pick by modification time.
   Take the task the user named, else the first unchecked task whose dependencies are done.
   Read the task's acceptance criteria, files and verification. The plan file is the source of task state.
4. Context check:
   - **initial run**: no worktree for the task → create one (step 1 below).
   - **follow-up / partial re-run** ("re-run QA", "fix the lint", a CI event): reuse the task's worktree and
     `_agents_workspace/<task>/`; run the named stage, any earlier stage its file changes invalidate, and every
     later stage. A rerun that changes files invalidates reports (see "Source revision" under Data passing): never
     reuse a stale report, overwrite it by rerunning its stage.
5. State the plan to the user in one line (task, stages to run) and proceed. Ask only when the task is genuinely
   ambiguous.

## Phase 1: prepare
For auto eligibility use a feature branch under `feature/`, `codex/`, `claude/` or `fix/`.
Host placement rules take priority. Other names, releases and hotfixes require manual approval.
<!-- placement:start -->
- Create a branch and worktree only on explicit task request. Follow host placement, branch naming and
  attachment requirements. Reuse the task worktree on reruns. If no host location is configured, use
  `~/.git-worktrees/medfit/<feature>`.
  Fetch origin and branch from origin/dev. Never implement on dev or main.
<!-- placement:end -->
- Create `<worktree>/_agents_workspace/<task>/` (git-ignored) for the agents' reports.

Give each role the task, absolute worktree path, ignored task workspace, acceptance criteria and earlier
reports. Require its own report and validate it before advancing. A chat response cannot replace a report.

## Phase 2: implement → QA loop
<!-- roles:start -->
1. Spawn `medfit-implementer` with: the task block, the worktree path, the workspace path.
2. Spawn `medfit-oracle-qa` with: the worktree, the acceptance criteria,
<!-- roles:end -->
   `implementer.md`. It follows the `medfit-oracle-check` skill.
3. QA FAIL → send the failing cell back to the implementer; at most two loops, then stop and report to the user.
   Send the implementer every QA finding and flag in one message, not one at a time; a re-QA pass checks the changed
   behavior, numeric neutrality against `origin/dev`, and the planted defects, not the whole checklist again.
   The implementer's fix is a new commit, so it rewrites `implementer.md` with the new `Source:` and QA reruns; the
   old `qa.md` is stale and is not reused.

## Phase 3: gates
Spawn `medfit-gates` in `pre-docs` mode when a docs stage follows, else in `final` mode (the single pass), with the
worktree and the reports. It follows `medfit-risk-tier`. `pre-docs`: risk tier and checklist, lint, the focused tests
(test files the diff changes or that cover the changed `R/` files, plus `test-gate-coverage.R`, `test-adr-front-matter.R`
and the docs-consistency tests), and the `tests/sim` scripts whose covered paths the diff changes; no full suite. `final`:
everything in `pre-docs` plus the verification tier the gates role selects from the diff (tier 2, the full suite, where
`CLAUDE.md` requires it), and the drafted PR body.

**One gates run per revision.** Run the reviews of the branch diff (the Opus and Codex reviews and the adversarial
review that Phase 5 step 3 requires) alongside QA, before the PR exists (a contributor's PR: before its tier runs). Merge `origin/dev` into the branch before the
docs stage (a later merge commit stales `docs.md`). Start `final` gates only when QA and every review and re-review
have returned with no open finding. Keep at most one gates run in flight per PR; never start or re-arm one while a
review is pending. Put every finding from a review and its re-review into one fix commit, then rerun the stages it
stales once. `pre-docs` stays light: the standalone `lintr::lint_package()`, no `scripts/check-dev.py` and no
`R CMD check`; those run once, in `final`.

## Phase 4: docs, then final gates
If the task changes user-visible behavior, messages or defaults, spawn `medfit-docs` with the gates report (docs-only
tasks start here, with no earlier gates report). Then run `medfit-gates` in `final` mode on the final tree: the one tier run, plus lint and the
docs-consistency tests over the docs edits; a docs-caused failure goes back to `medfit-docs`. A final-gates fix
stales `docs.md` (see "Source revision"), so docs and final gates rerun in turn; after two such cycles stop and report
to the user. Skip this phase only when no docs changed.
The status docs (`.STATUS`, `planning/TODOS.md`, the roadmap's current board, `CLAUDE.md`) belong to the task's own PR:
the docs stage updates what the task changed or made untrue, and `python3 scripts/check-planning-docs.py` must pass. A task
without other docs does this step alone. Do not open a separate PR to record a merge.

## Review routing
Use Sonnet High for code and tests. Use Opus for math, statistics, architecture and planning.
Claude Code project agents run operational stages on Sonnet High. Do not override their model.
For a fallback launch, explicitly select Sonnet High and pass the full role contract. The top-level
orchestrator obtains separate Opus reviews for decisions before delegating implementation. A stage
that discovers an unresolved decision returns it to the orchestrator, which resumes after review.
For mixed work collect separate reviews. Give the reviewer the diff and evidence independently.
Require Opus and evidence of math-proof:solo or math-proof:siege invocation for proofs.
Hold affected actions on unavailable reviewers or unresolved findings. Never substitute a model.
Compare receipts in advisory mode using scripts/README.md. Verify actual provider results manually.

## Local check inventory
Ask gates for one inventory of required checks per revision and environment before scheduling.
Record overlapping requests, unknown inputs and estimated repeat time in the ignored task log.
The default quick package check already schedules its source tests. A request for that check
needs no additional standalone quick invocation. Preserve every distinct required mode, focused
feedback run, simulation and installed check. Preflight the uv cache as in scripts/README.md.
The isolated release runner belongs to release work. Never reuse or skip checks on pilot data.

Optional display only. From the worktree root, with the gates role's sanitized
request (scripts/README.md, Optional check inventory), use
`python3.12 scripts/check_selection.py --input "_agents_workspace/$TASK/request.json"`.
Use host codex for Codex and claude for Claude Code. Keep normal verification
and permissions unchanged on every outcome. Exit 0 means inventory complete,
2 means incomplete and 1 means invalid or failed. On missing tool, timeout,
incomplete data or disagreement, record the issue and follow the existing
manual inventory. Never execute output or use it as a receipt.

For an ordinary same-repository dev PR that only modifies existing regular
`planning/medfit-roadmap.md` or `.STATUS` files without changing their mode,
the final gates may use a clean detached checkout of `$REVIEWED_SHA` under
the host worktree rules. Keep task reports in the feature worktree. From the
detached checkout, run
`python3.12 -B scripts/check-merge-evidence.py pre "$BASE_SHA" "$EVIDENCE_DIR"`
with a new private evidence directory outside all source checkouts. This runs
the complete Rforge and serial source gates once. Record the results in the
normal gates report in the feature worktree. Use the standard gate commands
for all other diffs and for site or release work.

## Phase 5: integrate
Run the offline advisory comparison from the worktree root before any network action.
`Rscript --vanilla scripts/check-agent-reports.R TASK implementation yes HEAD_SHA` takes the task directory
name, run kind (`implementation` or `docs-only`), docs applicability (`yes` or `no`) and full expected HEAD.
Use one full commit ID per Source field. Reserve Mode for gates. Compare with the manual rules below.
Record SHA, kind, both decisions, discrepancies and resolution in the ignored task workspace. Archive
sanitized pilot rows in the harness plan before cleanup. Existing manual checks remain mandatory.
The advisory checker also flags execution inputs, Rd, paths, modes and ambiguous roxygen blocks.
It accepts only equal-line plain description replacements with unchanged parsed code in untagged blocks.
Keep manual enforcement until ten archived tasks and maintainer acceptance. Investigate disagreement.
Inspect actual command results, receipt modes, dependencies and CI IDs. A report cannot prove execution.
A tier conflict (a `Tier: 1` report whose diff matches a tier-2 trigger, or a missing or malformed tier line) means
rerunning gates at tier 2 before Phase 5 proceeds.

Enter only when every report required for the run type states PASS: implementation runs need implementer, QA, docs
(when applicable) and final gates; docs-only runs need `docs.md` and final `gates.md`. Any other state stops here and
goes to the user.
Refuse a PASS report whose `Source:` is stale, with the check under "Source revision" (Data passing): do not push;
name the earliest refused stage, run it and every later stage again (Phase 0 step 4), then re-enter Phase 5.
<!-- authority:start -->
Pushing follows the user's standing authorization of 2026-11-22: after final gates, a passing `Source:` check and a clean
leak scan, push the feature branch this orchestrator created and open the PR to `dev`; watch CI; after an adversarial
review and green checks, apply step 3. Stop on conflicting authority.
A follow-up or CI-fix request never implies authorization to push or open a PR for a branch this orchestrator did not
create (a branch or PR the user or another session owns) or for work outside this repo; ask each time. The other
runtime keeps its own gate: Codex routes each push through the app approval prompt, so the `.agents/` copy of this skill
asks before every push.
<!-- authority:end -->
Every stage that edits files (implementer, QA tests, gate fixes, docs) ends with a scoped commit on the feature branch.
Before pushing, `git status --short` must be empty and `git diff --name-only origin/dev...HEAD` must include every
file the reports cite; otherwise commit or investigate first.
1. Leak scan, before the push: scan `git diff origin/dev...HEAD` and the drafted PR body for secrets, tokens and API
   keys, absolute home paths, email addresses, and literal destructive git command text (the words for a hard reset or
   a forced push). Any hit stops the run: do not push, name the file and line to the user, and fix or hand off the hit
   before any re-entry to Phase 5.
<!-- push:start -->
2. Push and open the PR: when the clean-tree check above passes, every required report states PASS with a `Source:`
   that passes the check and the leak scan is clean, push the feature branch the orchestrator created for the task and
   open the PR to `dev` with the gates' body: `gh pr create --base dev --body-file <file>`. "Created" means a task
   worktree whose `_agents_workspace/<task>/` holds this run's reports; any other branch (a user's, another session's,
   or one with no such reports): ask first, and push only on approval.
   Creating the worktree or branch is not covered here; Phase 1 still needs the user's explicit task request.
<!-- push:end -->
3. Watch CI through the app's PR status (`gh pr checks <n>`), confirm the adversarial review of Phase 3 (an independent
   reviewer that gets the diff, not your verdict) covered the reviewed head; review only a delta made since, fix its
   findings and rerun the stages they stale, per "Source revision"; then verify the reviewed revision. Record the
   repository, PR, source and target branch, full reviewed head and base IDs and expected merge tree from the reviewed comparison. Recheck required
   contexts and expected jobs from branch rules and workflow triggers. Include all expected names, even if
   absent from the rollup. Only unrelated skipped jobs are informational. Resolve every thread and finding. Rerun stale stages and the final leak scan.
   Stop on missing evidence, changed scope, failing gates or conflicting authority in either mode.

   **Merge authority.** In `auto` mode, skip the separate merge approval prompt only for this run's own
   same-repository, non-release feature PR to `Data-Wise/medfit` branch `dev` (including `codex/` features).
   Verify ownership from this run's creation result. Otherwise require explicit merge approval naming the
   repository, PR and target. No approval means stop. Never extend auto to main, releases, another run's PR,
   admin bypass, branch deletion, push or PR creation. Keep step 2 unchanged.

   Immediately before an authorized feature squash, run the read-only guard from the clean reviewed checkout.
   In auto only, append `--auto-created-pr "$CREATED_PR_URL"` using the URL captured from this run's
   successful PR creation. Never reconstruct it from the PR number. A missing or ineligible creation
   record requires manual approval. The URL comparison alone cannot establish who opened a PR.
   Verify local `scripts/check-dev.py` results first. Use `--local-risk` for routine dev PRs. If hosted jobs are explicitly requested, verify each one separately as well. A successful guard verifies state only. Recheck after any wait.
   A changed head or base requires fresh review and checks. Never substitute a newly fetched SHA.
   `python3 scripts/integration_guard.py pre "$PR" "$REVIEWED_SHA" "$BASE_SHA" "$TREE" --branch "$BRANCH" --local-risk`
   Only after all conditions pass, use
   `gh pr merge "$PR" --repo Data-Wise/medfit --squash --match-head-commit "$REVIEWED_SHA"`.
   Do not queue or retry a rejected merge. Read the merge SHA from the merged PR. Fetch origin/dev
   and verify the SHA is on dev. Use a clean detached checkout of that SHA under the host worktree
   rules, preserving the feature checkout.
   The head guard cannot freeze the base. Verify required target checks on the merge SHA.
   If this task used the docs-only evidence producer, use
   `python3.12 -B scripts/check-merge-evidence.py post "$PR" "$REVIEWED_SHA" "$BASE_SHA" "$TREE" "$EVIDENCE_DIR"`
   from the clean detached checkout with the same task-owned evidence directory. This checks the actual merge
   and runs an isolated install, namespace load and focused docs tests when the evidence matches. Absent,
   stale or mismatched evidence requires the ordinary gates at the recorded tier. Append `--full` for a trial that requires
   both full runs. Otherwise run the standard post guard
   `python3 scripts/integration_guard.py post "$PR" "$REVIEWED_SHA" "$BASE_SHA" "$TREE"`; then:
   when the post guard passed, the final gates report's `Source:` is `$REVIEWED_SHA` and the merge commit's tree
   equals the reviewed head's tree (`git rev-parse "$MERGE_SHA^{tree}"` against `"$REVIEWED_SHA^{tree}"`), that
   final gates PASS covers the merge: record the tree match instead of rerunning. Otherwise run final gates at the
   tier recorded for the reviewed head (the merge SHA is on `origin/dev`, so its diff is
   empty and cannot select a tier), including any applicable site checks.
   Block downstream work on missing evidence. Report MERGE-DRIFT on parent, tree or check mismatch and never
   roll back automatically. Announce MERGED only after verification.
4. Tick the task in the plan file only when the plan lives on the same branch or after the PR merges; otherwise note
   it in the report.
5. GitHub Issues: if the task or the PR names an issue, link it in the PR body (`Refs #<n>`); otherwise do not touch
   issues. The plan file stays the single owner of task state.
6. Report to the user: PR link, evidence counts, planted defects, the review's findings and fixes, the merge outcome,
   what is not done.

## Data passing
Files, not messages: `_agents_workspace/<task>/{implementer,qa,gates,docs}.md` in the worktree. Each agent reads the
earlier reports and writes its own. Nothing in `_agents_workspace/` is committed.
A report's verdict is its last line, exactly `Verdict: PASS` or `Verdict: FAIL`; a missing, duplicate or
differently worded verdict line is a failed stage, whatever else the report says.

### Source revision
Every report ends with `Source: <git sha>` on the line immediately before its `Verdict:` line: the worktree `HEAD`
the stage judged, taken after its scoped commit with `git status --short` empty. A report without that line, with a
sha that is not a commit, or not directly before the verdict line, is a failed stage.
A report goes stale when files change after its `Source:`. What counts as a change depends on the stage:

| Report | Stale when, since its `Source:` |
|---|---|
| `implementer.md` | never by a file change (QA judges later code); only when its `Source:` is not an ancestor-or-equal of the tip |
| `qa.md` | code changed (`R/` outside roxygen comment lines, `src/`, `data/`, `DESCRIPTION`, `NAMESPACE`) or `tests/` changed |
| `docs.md` | any tracked file changed |
| `gates.md` (`final`) | any tracked file changed, so `Source:` must be the branch tip |

A stage that changes files therefore invalidates every later report, and any earlier report whose row above lists
what it changed; an implementer commit made after QA's `Source:` is code, so it stales `qa.md`. Plain `#` comment and
whitespace edits in `R/` count as code; only roxygen (`#'`) lines are exempt. A rebase or amend rewrites history, so
no recorded `Source:` is an ancestor and every report is refused: rerun every stage on the rewritten branch.
Check each required report before Phase 5 (`<sha>` is its `Source:`):
- `git merge-base --is-ancestor <sha> HEAD` succeeds (ancestor-or-equal of the branch tip), for every report;
- no change since `<sha>` in the report's row: `git diff --quiet <sha> HEAD` for `docs.md` and `gates.md`;
  `git diff --quiet <sha> HEAD -- src data DESCRIPTION NAMESPACE tests` for `qa.md`, plus the `R/` check
  `git diff -U0 --no-color <sha> HEAD -- R/ | grep -E '^[+-]' | grep -vE '^(\+\+\+|---) (a/|b/|/dev/null)' |
  grep -vE "^[+-][[:space:]]*#'"`, which must print nothing.
The first failing report, in pipeline order, names the stage to rerun. The rerun overwrites its report with a new
`Source:`; a rerun is the narrow pass of Phase 2 step 3, not the whole checklist again.

## Error handling
- An agent fails or returns nothing: retry once with the error in the prompt; if it fails again, stop and report the
  stage and error to the user. Every stage is required; none is skipped, and Phase 5 is not reached without a PASS
  report from each.
- Conflicting results (QA says FAIL, implementer says PASS): keep both, with their sources; QA's evidence decides.
- A hook blocks a command: do not retry it; hand the command to the user.
- Never delete data, branches or worktrees without the user's request.

## Tools
Agents refer to tools by role; the registry is `references/tools.md`.

## Test scenarios
<!-- examples:start -->
- "Start T4b" → triage in-domain → worktree → implement → QA → gates → docs → final gates → leak scan → push → PR →
  watch CI → adversarial review of any delta → verify checks → apply task merge mode → guarded merge.
- "Lint failed on #317" → follow-up → gates only, in the existing worktree; when the fix changed code or `tests/`, QA
  reruns, then docs when applicable and final gates → leak scan → push when the orchestrator created the branch, else
  ask first.
- "What does `.sem_vcov()` do?" → answered directly, no agents.
- "Release 0.14.0" → out of this pipeline → stop and say so.
- A gates fix after QA PASS ends in a QA rerun, not a push: the fix changes `R/` or `tests/`, `qa.md`'s `Source:` is
  now older than a code change, Phase 5 refuses it and names QA; QA reruns (then docs when applicable, then final
  gates) before Phase 5 is entered again.
- A leak-scan hit (a token, an absolute home path, an email, literal destructive git text) stops Phase 5 before the
  push, whatever the reports say.
- "Improve the PR" on a branch the orchestrator did not create → ask before pushing; the standing authorization
  covers only branches it created.
<!-- examples:end -->
