# Website checks

Run `node --test scripts/test-badge-access.cjs` from the repository root to
check live badge labels and their fallbacks offline. On the built homepage,
inspect the three Package links in the accessibility tree. Their names
should include the displayed versions and download count when available.

After a local pkgdown build, run `Rscript scripts/fix-pkgdown-404.R docs`.
The Pages workflow runs this automatically before deployment. It removes the
invalid `/NA` source attribute that pkgdown 2.2.1 adds to inline MathJax
configuration on the 404 page; other script URLs are preserved.

Run `Rscript scripts/test-fix-pkgdown-404.R` to check the repair independently.
The repair is idempotent and does nothing when pkgdown produces a correct page.

`Rscript scripts/add-article-meta.R docs` copies each article's front-matter
`description:` into its built page as `<meta name="description">` and
`og:description` (pkgdown 2.2.1 omits them for Quarto articles). The Pages
workflow runs it after the build; it covers `docs/articles` and `docs/dev/articles`
and is idempotent. `Rscript scripts/test-add-article-meta.R` checks it on a fixture.

`python3 scripts/check-site-links.py <url-or-dir> [--exclude dev/]` crawls a
built or published site and lists every internal link or `#anchor` that does
not resolve (exit 1), or exits 2 when the site cannot be read. External links
are not checked. The weekly `site-links` workflow runs it on the release site
and on `dev/` and opens an issue on a failure. Run
`sh scripts/test-check-site-links.sh` to check that each planted defect fails.

### Publish and verify the website

| Source | Destination | Version rule |
| --- | --- | --- |
| push to `main`, or a manual run on `main` | <https://data-wise.github.io/medfit/> | release version (three parts) only |
| push to `dev`, or a manual run on `dev` | <https://data-wise.github.io/medfit/dev/> | any |

Both run `.github/workflows/pkgdown.yaml`. A push that changes only
`planning/`, `tests/`, `.claude/`, `tasks/` or `.STATUS` does not start it.
That list is in the workflow and in `IGNORED` in `scripts/site-publication.py`;
change both together. PRs targeting `main` build a preview with read access.
GitHub release events do not build the site again. Use the live site check
below when cutting a release.

A dev push that a newer dev push replaced is skipped, not failed: the newer
run publishes. Newer commits that change only the ignored files do not replace
it. A moved `main` stays an error.

The dev build is flavored in its disposable checkout by
`python3 scripts/site-flavor.py dev .`: devel mode under `docs/dev`, the
banner, the `@dev` install line and links that stay in the dev site. Each rule
must match an exact count or the build stops, so a change to the install line
in `pkgdown/index.md` or to the released-site links in `guide-changes.qmd` may
need a change in the script (`python3 -B scripts/test-site-flavor.py`).

The deployment job checks that its source is still the branch tip and that
the downloaded build matches its source, version, destination and asset
hashes. Main and dev deployments share the same GitHub Actions queue because
both write `gh-pages`. Root publication preserves the top-level `dev/`
(`clean-exclude: /dev/`) and then checks that both homepages are on the branch.
If that check fails because `dev/` is gone, run the workflow on `dev`. Each
build artifact is retained for seven days for inspection.

If the release build or deployment fails, diagnose the failed job first.
Rerun it while the source is still current, or run the pkgdown workflow on
the current `main` branch. An old source or tag is refused. After Pages finishes publishing, verify the
source and rendered version against the release tag:

```sh
site=https://data-wise.github.io/medfit
tag=v0.23.1
source_sha=$(git rev-parse "$tag^{commit}")
python3 scripts/site-publication.py verify "$site" "$source_sha" "${tag#v}" root
```

Use the actual release tag in the command. For the development site, use the
commit the run published (it can be older than the tip when only ignored files
changed since) and its `DESCRIPTION` version:

```sh
site=https://data-wise.github.io/medfit/dev
source_sha=$(curl -fsS "$site/site-build.json" | python3 -c 'import json, sys; print(json.load(sys.stdin)["source"])')
git fetch origin dev
git log --oneline "$source_sha..origin/dev"  # what the site does not have yet
version=$(git show "$source_sha:DESCRIPTION" | awk '/^Version:/{print $2}')
python3 scripts/site-publication.py verify "$site" "$source_sha" "$version" dev
```

The verifier reads the marker,
homepage, reference and article indexes, and pkgdown JavaScript from Pages.
A missing marker or a content mismatch leaves deployment unverified.
Run `python3 -B scripts/test-site-publication.py` for the local guard tests.

To see both sites before a deploy, build each in its own disposable copy of
the tree (the flavor script edits files):

```sh
python3 scripts/site-flavor.py dev .  # dev copy only
Rscript -e 'pkgdown::build_site_github_pages(new_process = FALSE, install = FALSE)'
Rscript scripts/fix-pkgdown-404.R docs
Rscript scripts/add-article-meta.R docs
python3 scripts/check-site-links.py docs --exclude dev/  # release copy
python3 scripts/check-site-links.py docs/dev             # dev copy
```

## Local verification

A PR to `dev` has no hosted checks. Pick the tier by change shape (the rule and its reasons are in `CLAUDE.md`,
"Verification tiers for `dev` PRs"):

| Tier | When | Commands | Time |
| --- | --- | --- | --- |
| 1 | every PR without a tier 2 trigger | `python3.12 scripts/check-dev.py`, then `CI=true NOT_CRAN=true Rscript -e 'devtools::test()'` (the hosted-mode suite: every file except the local-only tier), then `git checkout -- tests/testthat/_snaps` right away (the hosted-mode run deletes the snapshots of tests it skips; a later `NOT_CRAN=true` run would re-create them and pass uncompared), then the touched area's files with `NOT_CRAN=true` | about 5 to 8 min |
| 2 | risk files, `R/sem-*.R`, conditions, gates, registries, shared files, batches | `python3.12 scripts/check-dev.py`, then `scripts/check-local.sh --full-tests`, which replaces tier 1's two test runs; add the hosted-mode suite when `helper-local-only.R`, `local-only-tests.txt` or a workflow changes | 25 to 33 min |
| release | the last `dev` commit before the PR to `main`, once | `scripts/check-release-local.sh` (the suite without the local-only files, `check-local.sh --full-tests --exclude-local-only`, at the same time as the local-only testthat files of `check-local-full.sh`, then the gates alone; each file runs once) and a green full-run receipt | about 16 min (41 min when the suite and the tier run one after the other) |

The `medfit-gates` role picks the tier in `final` mode for a PR to `dev` from
`git diff --no-renames --name-only origin/dev...HEAD` and records a `Tier:` line and a `Tier triggers:` line in
`gates.md`; the drafted PR body names the tier. Tier 2 applies when the diff touches a path in either revision of
`tests/sim/risk-files.txt`, `R/sem-*.R`, `R/classes*.R`, `tests/sim/`, `DESCRIPTION` (not for a change of its `Version` and
`Date` lines only), `NAMESPACE`, `tests/testthat.R`,
`local-only-tests.txt`, `tests/testthat/helper*.R`, `tests/testthat/setup*.R` or `planning/specs/CRITERIA-*.csv`; or when
this command prints a file name (keep the `\(`: unescaped, git exits 128 with empty output, and any non-zero exit means
tier 2):

```sh
git diff --no-renames --text -G 'medfit_(error|warning|message)_|S7::new_class\(' --name-only origin/dev...HEAD -- R
```

Tier 2 also applies when a changed `R/` function's argument list belongs to a function the tests mock (compare the
changed `function(` argument lists with the names near `local_mocked_bindings`, `with_mocked_bindings`, `mockery` or
`assignInNamespace` in `tests/testthat`), or when the task block names more than one task or PR. Otherwise tier 1; when
unsure, tier 2. `NEWS.md` and `CLAUDE.md` are not exempt. A release PR (`dev` to `main`) is not tier-selected: its
`origin/dev...HEAD` diff is empty, so it takes the release path, unchanged. Any empty diff is tier 2, including a
run after merge (it reuses the recorded tier). A merge whose tree equals the reviewed head's tree reuses that final
gates PASS instead of a rerun. A release-candidate PR takes the tier its diff selects; the release check is the one
full run of a release.
`scripts/check-agent-reports.R` rechecks the path and content triggers against the recorded `Tier:` line.

Before pushing a feature to `dev`, use Python 3.12 with R, lintr, the package
dependencies and an Rforge checkout. Set `RFORGE_ROOT` if the checkout is
outside `~/projects/dev-tools/rforge`. Use a clean candidate for final evidence.

```bash
python3.12 scripts/check-dev.py
```

Then run the test commands of the tier. Add `--site` if the change can affect
the site build: `R/` code, articles, README, `_pkgdown.yml`, templates, assets
or site scripts. A change to help text (roxygen comments and `man/`) or `NEWS.md` only does not need
it, since the push to `dev` builds the site and the runner always runs
`pkgdown::check_pkgdown()` (about 30 s), which catches an export missing from
`_pkgdown.yml`. After the merge, confirm that the dev deploy succeeded: a failed
one leaves the old site up.

`check-dev.py` runs `R CMD check --as-cran` with `_R_CHECK_CRAN_INCOMING_=false`,
`_R_CHECK_CRAN_INCOMING_REMOTE_=false` and `R_DEFAULT_INTERNET_TIMEOUT=120`
unless the environment sets them: the CRAN incoming feasibility checks read CRAN
over the network and belong to the CRAN-style assessment (`scripts/assess.sh`). A check
whose errors and warnings all name a network failure (an unreachable index, a
URL that cannot be opened, a timeout) is retried once; the first run's log and envelope are kept as
`check-network.log` and `check-network.json`.
The runner checks harness contracts and risk fixtures, installs medfit in a
temporary library, then runs Rforge docs audit, the site index check, lint and one
package check with `--as-cran`. It builds the site in a disposable copy when requested.

The harness contracts include `scripts/check-planning-docs.py`. It fails when current text in `.STATUS`, `CLAUDE.md`,
`planning/TODOS.md` or the roadmap's current board calls a merged pull request "on hold" or "shelved", and when
`CLAUDE.md`, `AGENTS.md` or `planning/README.md` names a file that does not exist. It prints a note for a merged feature,
fix or refactoring that neither `NEWS.md` nor the status docs mention. It does not judge whether the wording or the
priorities are right.

Review notes and documentation warnings. Record the printed evidence path
and the separate full source test counts. Skip the standalone quick check
when running this sequence. The quick modes below are for iteration.

Immediately before a `dev` merge, check the live PR body and reviewed tree locally.

```bash
python3 scripts/integration_guard.py pre "$PR" "$REVIEWED_SHA" "$BASE_SHA" "$TREE" --branch "$BRANCH" --local-risk
```

Use the reviewed head, target commit and tree IDs. Repeat after any changes.
This check does not authorize a merge. Only request `run-qc` for a specific
hosted trial. Keep scheduled monitoring and the full release checks on `main`.

| Command | Purpose |
| --- | --- |
| `scripts/check-local.sh --full-tests` | Source-mode testthat suite with `NOT_CRAN=true`. Fails when `tests/testthat/_snaps` has changed or uncommitted files afterwards, because testthat passes a new snapshot outside CI. Record the counts for the final candidate. |
| `scripts/check-local.sh --full-tests --exclude-local-only` | The `NOT_CRAN=true` suite without the guarded local-only files (a file must be in `tests/testthat/local-only-tests.txt` and start with `skip_unless_local()`; the log shows `exclude_local_only=yes` and `test_quick_excluded files=N`). Pair it with `scripts/check-local-full.sh`, which runs those files, so no file runs twice. |
| `scripts/check-release-local.sh [--workers N]` | Release verification in one command: the suite without the local-only files runs at the same time as the local-only testthat files, then the gates run alone, and only if the suite passed. Needs a clean tree (tracked changes and untracked files other than receipts both refuse the run). Ctrl-C, TERM and HUP stop both jobs and everything they started. Refuses `--dry-run`, `--tests-only` and `--gates-only`; fails if a tracked file changes, a new snapshot appears or HEAD moves during the run. The receipt records the suite's totals and the tree ID. Prints the two exit codes and the log directory when a part failed. |
| `scripts/check-local.sh --tests-only` | Source-mode quick suite with `NOT_CRAN=false` and force-Suggests disabled. |
| `scripts/check-local.sh` | The quick suite, then a package build and check with vignettes and the repeated test pass disabled. |
| `scripts/check-local-full.sh` | The local-only tier: the testthat files in `tests/testthat/local-only-tests.txt` and the gates in `tests/sim/gates-local-only.txt` (each over about 300 s on a hosted runner, so hosted CI and CRAN skip them). Writes `planning/local-full-runs/RECEIPT-<date>-<sha>.md` and exits 1 on any failure. `--dry-run` lists the items; `--tests-only`, `--gates-only`, `--workers N`. `--gates-wait-file F [--gates-wait-pid PID]` starts the gates only after F holds exit status 0 (the wrapper uses it so the suite finishes first), and `--suite-log F` names the suite's output, from which the receipt takes its totals. A run without the suite, or a `--tests-only` or `--gates-only` run, writes a PARTIAL receipt, never a GREEN one; a run whose tree is dirty, or whose tracked files or HEAD change during the run, is not GREEN. **A release needs a green receipt for the release commit.** |
| `scripts/assess.sh` (or `source("scripts/assess.R"); assess()` from R) | Builds the tarball from this checkout and assesses it the way CRAN does: `R CMD check --as-cran --run-donttest` with `NOT_CRAN` unset and the CRAN-incoming variables, a second check with `_R_CHECK_DEPENDS_ONLY_` and `_R_CHECK_SUGGESTS_ONLY_`, a static `locale-use` scan that lists tests changing the locale (NOTE: each needs a guard for platforms that accept a locale but do not honor it, as with the 0.21.3 macOS ERROR), a `locale-emul` phase (installs the tarball and runs its tests with `NOT_CRAN` unset, `LC_COLLATE=C`, a UTF-8 `LC_CTYPE`, and `Sys.setlocale()` masked to accept a locale without changing it, via `scripts/emulate-locale.R`; ERROR names each failing test; it reproduces the 0.21.3 failure and takes minutes), `urlchecker` and `spelling`. Prints one verdict per phase (OK, NOTE, WARNING, ERROR, FAIL, SKIP) with test counts, lists NOTE text, and exits 1 on any WARNING, ERROR or FAIL. `--offline`, `--skip-suggests-only`, `--skip-emulation`, `--keep-going`. Writes only to a temp run directory, never the checkout. `sh scripts/test-assess.sh` checks it against planted defects (a failing test, an unguarded Suggests use in an example, a test that changes the locale, an unguarded locale assumption caught by `locale-emul` and its guarded twin, a missing DESCRIPTION). It does not rerun the suite under other `LC_ALL` values: testthat pins collation to C inside tests, so that finds nothing; `locale-emul` masks `Sys.setlocale()` instead. It emulates only "accepted but not honored" and cannot replace win-builder, macbuilder or CRAN's own builders. |

### Post-merge checks for roadmap and status edits

For a same-repository PR to `dev` whose entire diff modifies the existing
regular files `planning/medfit-roadmap.md`, `.STATUS`, or both, use a new
private task-owned evidence directory outside the Git checkouts. Run the
producer from a clean detached checkout of the exact reviewed head before
pushing. Keep task reports in the feature worktree so the verification checkouts
can have matching ignored inputs.

```sh
python3.12 -B scripts/check-merge-evidence.py pre "$BASE_SHA" "$EVIDENCE_DIR"
```

This command runs Rforge and the full serial source suite once. It saves
reusable evidence only after both pass and the input fingerprints match.
Use the same host and Rforge checkout on both sides. Keep Rforge clean
and the receipt directory under the current user’s control. These are local
snapshots of the inputs around the checks. The selector still lists the
full suite because it cannot verify a receipt and does not see the tier rule's content triggers.
Keep the normal local risk check, live pre-merge guard, approval, and
required target check verification.

After the squash lands, fetch `origin/dev` and use a clean detached checkout
of the actual squash commit. Pass the same task-owned evidence directory.

```sh
python3.12 -B scripts/check-merge-evidence.py post "$PR" "$REVIEWED_SHA" "$BASE_SHA" "$TREE" "$EVIDENCE_DIR"
```

The post command verifies the live PR, landed parent and tree, and ancestry
on `origin/dev`. It uses an isolated install, fresh namespace load, and
focused docs tests only when the exact scope, full gate logs, and environment
fingerprints match. Evidence expires two hours after the initial capture.
Missing, stale, altered, or mismatched evidence triggers the full local
gates. Add `--full` to run those gates unconditionally, including during any
trial that requires a full baseline on both sides. A failed check or
unexpected merge parent or tree blocks completion.

Use the standard verification path for other changes. Keep `--site` for
site-impacting changes and the full release gates for release work.

### Source suite modes

Run `scripts/check-local.sh --full-tests` locally. The runner clears an
inherited `CI` in its own process and logs `CI_cleared=yes`. Otherwise,
`skip_on_ci()` can skip local-only files and testthat can delete their
tracked snapshots. Check the log for `test_quick_excluded files=0`, review
`test_totals` and confirm there are no `On CI` skips.

Full mode stops before creating a run directory if GitHub Actions, GitLab CI,
CircleCI, Travis, Buildkite or AppVeyor reports an active runner, even when
`CI` is unset. Empty markers, `false` and `0` are inactive. Use the hosted
workflows on those services. Quick checks keep their existing environment.
The log records whether the runner inherited `CI` without printing its value.

Default and `--tests-only` runs exclude guarded local-only test files before
testthat can remove snapshots for tests skipped under `NOT_CRAN=false`.
A file must appear in `tests/testthat/local-only-tests.txt` and start with
`skip_unless_local()`. If another test with the same stem needs to run,
both stay in the suite. The log shows `test_quick_excluded files=N`.
File totals count only files visited. With `--full-tests`, the runner
applies no filter and logs `test_quick_excluded files=0`.

The runner prints a different log path for each invocation. Follow that path
with `tail -f` to see progress by file and phase. Use `--full-tests` once on the
final source tree for the full suite. Link to that same successful log from the
gate and PR reports. Serial runs report per-file wall time and R-process CPU
time. If testthat parallel mode is requested, the reporter labels replayed
events separately and records counts and the whole test phase duration.

Run `sh scripts/test-check-local.sh` to exercise the runner against a small
fixture package, including failing and interrupted runs.

A receipt is reusable only for the same verified tree, run mode and environment.
Check for `source_eligible=yes` and `run finish ... status=passed exit=0`.
The source marker checks that the checkout started and ended clean at the
same commit and tree and that the runner came from that checkout. Also verify
the command, R and dependency versions, library paths, relevant environment
options and test counts. Keep the checkout and its inputs stable throughout
the run. Changes to ignored inputs, fixtures, helpers, test settings,
dependencies or toolchain require a new receipt for affected checks. A missing
exit or an interrupted check is incomplete. A quick-test or strict-check
result serves its own gate.

The full suite runs the semopy fixture through `uv` when available. If the
default uv cache is outside the writable area, set `UV_CACHE_DIR` to a
writable directory before running the suite. When uv is present, inspect
`uv cache dir` from the checkout and verify write access to that directory
or its nearest existing parent. If uncertain, use a fresh writable
`UV_CACHE_DIR` and record the changed environment before starting tests.

For each pilot task record the ordered command inventory in its ignored
workspace. Count the quick source suite inside the default package check.
Keep separate entries for distinct revisions, dependencies, filters, seeds,
worker counts, environments and isolation. Log elapsed seconds and receipt
locations. Mark missing inputs unknown. Only complete matching evidence can
count toward the proposed ten-task measurement. Keep the advisory inventory
separate from the later H6 acceptance sample. No automatic caching is active.

### Assessing under another R or library

`scripts/assess.sh` calls bare `R` and `Rscript`, so it uses the first ones on
`PATH`. To assess under another R, such as one installed with rig
(`rig add oldrel`; rig's user mode puts R under
`~/.local/share/rig/r/<version>/bin`), put that directory first. `R_HOME` need
not be set. The third line of output, `assess: R <version>`, names the R in
use; confirm it before reading the verdicts.

```bash
PATH=$HOME/.local/share/rig/r/4.5.3/bin:$PATH sh scripts/assess.sh
```

Packages in a library outside the default one go in `R_LIBS`. Every phase
sees it, including `locale-emul`, which puts its own library first and keeps
yours after it. With `_R_CHECK_DEPENDS_ONLY_` set (`suggests-only`), the check
hides every package that DESCRIPTION does not declare.

```bash
PATH=$HOME/.local/share/rig/r/4.5.3/bin:$PATH R_LIBS=$HOME/r45lib \
  sh scripts/assess.sh --offline --skip-suggests-only
```

From R, `assess()` runs the same script through `system2()`, so it uses the
`PATH` and `R_LIBS` of that R session and does not set either.

Phases not named in the table row: `build` (`R CMD build` of the checkout,
without the manual or vignettes; a failed build stops the run unless
`--keep-going`) and `urls` (urlchecker, `SKIP` with `--offline`). Two
environment variables control where the logs go: `ASSESS_RUN_DIR` names the run
directory (created if missing); without it, `TMPDIR` (default `/tmp`) holds a
new `medfit-assess.XXXXXX` directory.

```bash
ASSESS_RUN_DIR=$HOME/assess-run sh scripts/assess.sh --offline
```

### Opt-in two-worker source suite

Run `scripts/check-local.sh --full-tests --two-workers` from a full, clean Git
checkout with Python 3.12 and no Git repository environment overrides. The runner starts two isolated source checkouts
and temporary directories, limits BLAS threads per worker, and divides both
the local-only tests and the remaining test files between workers. It checks
the file coverage, aggregates the result counts and verifies that workers
left source files and snapshots intact. Worker logs sit beside the run log.

Two-worker mode rejects checkouts with skip-worktree or assume-unchanged
files, since a serial run there may use incomplete or hidden inputs.
If setup or result verification fails, the runner reports the problem and
executes the standard serial suite. A test failure reported by a worker fails
the check. Successful parallel runs are ineligible as reusable serial receipts.
Keep using the required serial checks for integration. The benchmark used
timing-based groups and fixed file seeds. This runner uses alternating
groups and each test's existing seed behavior.

## Coverage scope

Hosted coverage runs on pulls targeting `main` and pushes to `main`, including
metadata-only changes. Regular `dev` PRs use local test, lint and site evidence.
The local guard checks the live PR description with `risk-tier`. Superseded coverage runs on a PR
remain cancellable.

Run the scope regressions locally:

```sh
python3 -m unittest discover -s .github/scripts -p test_coverage_scope.py
```

The checkout's `test-ci-workflows.R` suite also runs these regressions and checks
the workflow wiring. No hosted CI or R dependency installation is needed for the
scope tests. Expensive CI remains reserved for release to `main`.

## Branch cleanup

Run `sh scripts/cleanup-merged.sh` after PRs merge. It is read-only: it lists local branches whose tip equals the
head of a merged PR and prints the worktree-remove and branch-delete lines for you to run. A squash merge leaves a
branch looking unmerged to the safe delete, so the tip-equals-PR-head check replaces it. A branch with later commits
is reported and not offered; a branch with no merged PR (probes, open PRs) is only counted. Needs an authenticated
`gh`. Run `sh scripts/test-cleanup-merged.sh` to check it against a disposable repo with a planted moved branch.

## Session preflight

Run `sh scripts/dev-preflight.sh` at the start of a session. It fetches, then reports the current branch, origin/dev,
how far local `dev` is behind or ahead, uncommitted changes and the worktree count. A stale local `dev` prints a
STALE line: branch from `origin/dev`, because the safe delete refuses squash-merged branches off a stale base. It moves
no branch and checks nothing out. `sh scripts/test-dev-preflight.sh` checks it against a disposable clone.

## Harness checks

Run from the repository root. The existing lint job checks runtime parity and
mock integration decisions. The report fixtures stay local during the ten-task pilot. Run `sh scripts/test-agent-reports.sh`
for local report tests. Lint already covers receipt routing. Use the Phase 5 instructions
for live reads and report comparisons. Never use a synthetic fixture as a review.

### Implementation report comparison

Record the manual decision first. Run this from a clean worktree root.

```sh
HEAD_SHA=$(git rev-parse HEAD)
Rscript --vanilla scripts/check-agent-reports.R TASK implementation yes \
  "$HEAD_SHA"
```

Replace TASK with the directory name under `_agents_workspace`. Use `yes`
when the task has a docs stage and `no` when it has none. Required reports
are `implementer.md`, `qa.md`, `docs.md` (only for `yes`) and `gates.md`.

Every required report must end with `Source: <full commit ID>` followed
by `Verdict: PASS`. Only `gates.md` carries a standalone `Mode: final` line.
Implementer and QA sources must be HEAD or an ancestor. QA also goes stale
when checked inputs change. Docs and gates must match HEAD exactly.

For both run kinds, `gates.md` also carries exactly one `Tier: 1` or `Tier: 2` line and one `Tier triggers:`
line. The checker refuses `Tier: 1` for an empty diff, or when a path or content trigger of the tier rule matches the diff from the merge base
with `origin/dev` to the checked commit; a git error or a path git must quote counts as a trigger. It does not recompute
the mock-signature or bundle triggers.

If a report is stale, rerun that stage and every later applicable stage.
Commit any changes before recording each stage’s source, then check again.
Never edit a `Source:` line to pass. The manual Phase 5 checks remain
mandatory.

If the manual and advisory QA checks disagree, investigate before proceeding.
For example, a docs commit might edit `man/fit_mediation.Rd` after QA.
The manual QA diff omits `man/`, but the checker reports “QA inputs changed”
because Rd examples can run code.

Use `git diff --no-renames QA_SHA HEAD` with the commit from `qa.md` and
inspect the affected examples and test logs. Record the SHA, both decisions,
the discrepancy and its resolution in the ignored task workspace. If QA
is stale, rerun QA and all later applicable stages. Manual checks remain
binding during the advisory pilot.

For implementation tasks, editing this guide (`scripts/README.md`) in place
preserves QA if both versions are regular files with Git mode `100644`
and contain valid UTF-8 without NUL bytes, up to 16 MiB each. The checker
still examines every other changed path. Changes to executable scripts,
other files under `scripts/`, or the guide’s path or mode require fresh QA.
Docs and final gates always need the current commit.

### Docs-only report comparison

Record the manual decision first. Run this from a clean worktree root.

```sh
HEAD_SHA=$(git rev-parse HEAD)
Rscript --vanilla scripts/check-agent-reports.R TASK docs-only yes "$HEAD_SHA"
```

Replace TASK with the directory name under `_agents_workspace`. It needs
`docs.md` and `gates.md` there, each ending with `Source: <full HEAD SHA>`
immediately followed by `Verdict: PASS`. Only gates carries a standalone
`Mode: final` line above those lines. Use regular files and directories
without symlinks.

The check is advisory and offline. It does not prove tests ran or authorize a
push.

If it names a stale stage, rerun that stage and every later one at the current
HEAD, then run the check again.

Record SHA, kind, both decisions, discrepancies and resolution in the ignored
task workspace. Archive sanitized pilot rows in the harness plan before cleanup.

### Review receipts

For each reviewed subject, keep two JSON objects in the ignored task workspace.
Key receipts by scope and independently transcribed provider results by job ID.
Each receipt contains `id`, `implementer` and the following fields shared with
the provider record. Use `scope`, `subject` (full commit or `sha256:` plan digest),
`requested` (sonnet or opus), `effective` (versioned model), `effort`, `reviewer`
and `outcome` (only pass completes a review). Sonnet requires high effort.
Opus effort is recorded without a user-specified floor. Proofs also need `skill` and
`evidence` of invocation. Compare to original provider logs independently.
Select required scopes from the actual task. Split subjects across invocations.

```sh
python3 scripts/harness_receipts.py "$REVIEWED_SHA" "$RECEIPTS" "$PROVIDER" code architecture
```

Advisory results neither prove execution nor authorize integration.

## Optional check inventory

The gates role can preview obligations for Codex or Claude Code in a trusted
local worktree. This read-only command lists checks. It cannot schedule them,
grant permission, prove a result or change the current verification process.
From the root, with TASK set to the existing task directory name, run

```sh
python3.12 scripts/check_selection.py --input "_agents_workspace/$TASK/request.json"
```

The gates role supplies one UTF-8 JSON object per stage and environment.
For example, this minimal request deliberately returns 2 because it lacks
checkout and environment evidence.

```json
{"version":1,"policy":"v1","host":"codex","target":"dev","event":"open",
 "stage":"final","requests":["quick","quick-source","full"]}
```

- The host asserts `codex` or `claude`, target `dev` or `main`, and event
  `open`, `update`, `run-qc` (dev label) or `merge`. Use `pre-docs` or
  `final` before merge and `post` only for merge. Verify live state separately.
- Supply full lowercase Git IDs for `base`, `head` and `tree`, and the SHA-256
  of the resolved worktree root in UTF-8 as `worktree`. Supply `changes` as
  pairs such as `[["D","R/old.R"],["A","R/new.R"]]`. Use A, D, M or T.
  The selector checks clean status, IDs and paths locally using the merge
  base for PRs and the first parent for merges. An empty array asserts no
  changes. Omitting the field leaves the diff unconfirmed.
- The gates role supplies `environment` with lowercase SHA-256 fingerprints
  of files, fixtures, helpers, dependencies, libraries, toolchain, platform,
  blas, options, seed, workers and isolation. Use these exact keys. Use null
  for unknowns. These are assertions. Never include raw settings or secrets.
- Optional `requests` accepts quick, quick-source, full, independent-full,
  check-dev and lint. All share one input context. Use separate reports for
  different inputs, including changed helpers or an identical tree at a new
  commit. Repeats retain their origins. Containment describes overlap only.

Exit 0 means a complete advisory inventory. Exit 2 lists unknowns and
disagreements for manual review. Exit 1 means invalid input or failure.
Keep the normal manual process on every outcome, including tool failure or
timeout. Never execute output. For site changes, crawl links and review
headless accessibility results and manual findings on the fresh build.

Run offline examples with
`python3.12 -B -m unittest discover -s scripts -p 'test_check_selection.py'`.
See the [checklist and timing record](../planning/specs/workflow/todo.md).
