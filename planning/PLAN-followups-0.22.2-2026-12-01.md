# Follow-ups after the 0.22.2 release (2026-12-01)

Status: in progress. 0.22.2 is released on GitHub (tag `v0.22.2` at `8473a63f`, release PR #597) and uploaded to
win-builder (devel and release); the CRAN upload is the maintainer's. This file tracks what remains. Evidence labels:
**measured** (ran it), **read** (read it from a page or file), **inference**.

## Issues and plan

| # | Issue | Evidence (2026-12-01) | Plan | Owner | When |
|---|---|---|---|---|---|
| 1 | win-builder result for 0.22.2 | Uploaded devel and release from the extracted `v0.22.2` tree (measured: no upload error). Result for R 4.6.2 release arrived (read, win-builder log): Status 1 NOTE, only 'Days since last update: 3'; install 18 s, check 183 s, tests 36 s. The R-devel result had not arrived. | Release is clean. Look for the R-devel "win-builder" mail. 0 errors and 0 warnings on devel too: proceed. A Windows problem: fix on `dev`, release 0.22.3, do not re-tag 0.22.2. | Claude | Today |
| 2 | macOS test ERROR on 3 flavors | Still `ERROR` on 0.21.3 (read: CRAN check page). Fix is in 0.22.2 but unproven until CRAN rechecks. | Maintainer uploads from the detached `v0.22.2` tag; read `Version:` in the confirmation email first. | Maintainer | CRAN's email, or 2026-12-08 |
| 3 | S7 "upgrade" issue (deadline 2026-12-11) | CRAN is rechecking: Debian clang moved from 0.3.2 ERROR to 0.21.3 OK today. Windows (3 flavors) and Linux patched/release still show 0.3.2 (read). | Check the page daily. If rows still show 0.3.2 on 2026-12-09, email CRAN the evidence (0.21.3 accepted 2026-11-28). | Claude checks, maintainer emails | Daily |
| 4 | macOS x86_64 check time | 757 to 814 s total on 0.21.3 (read). 0.22.x runs far fewer tests under CRAN's settings (measured: about 8 s locally). | Read the x86_64 timings after 0.22.2 is checked; act only if CRAN complains. | Claude | After acceptance |
| 5 | Locale-fragile tests | `scripts/assess.sh` lists tests that change the locale: 2 files, both reviewed (measured). | Run `scripts/assess.sh` before each CRAN submission. | Claude | Each submission |
| 6 | Reverse dependencies for 0.22.2 | Not rerun. `R/`, `man/` and `NAMESPACE` are identical to 0.21.3 (measured: empty `git diff`). | Optional: run RMediation's and probmed's suites against the tag in a scratch library. | Optional | Before 2026-12-08 |
| 7 | Branch clutter | 79 refs not merged into `dev` (measured). | See the audit below. | Claude and maintainer | This week |
| 8 | Notes and memory | `.STATUS` lacked the win-builder upload, the assess tool and the findings below. | Done in this PR. | Claude | Now |
| 9 | Pending docs work | K2 reader sessions; rforge version-drift bug (outside this repo). | Unchanged; not blocking CRAN. | Maintainer | Later |

## Findings worth keeping

- **testthat pins collation to C inside tests** (`local_reproducible_output()` calls `withr::local_collate("C")`, read in
  testthat 3.3.2). A planted collation-dependent test passed under `C`, `en_US`, `en_GB` and `de_DE` (measured), so a
  locale matrix over the suite cannot find this bug class. The 0.21.3 failure came from a test that set the locale itself.
  `scripts/assess.sh` therefore scans for tests that change the locale and lists them.
- **testthat turns a missing Suggests package inside a test into a SKIP**, not an error (measured, testthat 3.3.2). An
  unguarded test use shows only as a higher SKIP count in the Suggests-only check; an unguarded use in an Rd example is
  an ERROR there.
- **A dev to main back-merge branch must merge with a merge commit, not a squash**, so `main` stays an ancestor of `dev`
  (main requires it on the next release PR). #598 did this and the ancestry check passed.
- `gh pr checks` returns a connection error during a network blip; a watcher must treat that as "retry", not "done".

## Branch audit (2026-12-01, measured)

79 refs were not merged into `origin/dev`. Joined with GitHub PR records (`gh pr list --state all`):

| Class | Count | Action |
|---|---|---|
| PR merged and branch tip equals the PR head | 48 local branches (plus remote copies already auto-deleted) | 44 local branches deleted (manifest below); 4 kept because other worktrees have them checked out: `codex/fiml-admission-plan`, `feature/development-throughput`, `feature/rforge-nonpublishing-branches`, `fix/sem-product-token-locale-test` |
| PR merged, but the tip moved after the PR | 1 (`chore/dev-version-0.17.0.9000`, 5 commits) | Kept; needs a look |
| PR closed unmerged | 3 (`ci/book-render`, `docs/stage3-refactor`, `origin/docs/stage3-refactor`) | Kept; decide |
| No PR | 26 refs | Kept. Load-bearing, never delete: `gh-pages`, `qc-results`. Private, never push: `feature/multilevel-lit-proposals` (proposals stay out of the public repo). The rest are `backup/*`, `probe/*`, `worktree-agent-*` and `claude/*` or `codex/*` WIP: maintainer decides. |

Restore any deleted branch with `git branch <name> <sha>` from the table below (commits stay reachable through their merged PRs
and the reflog).

## Deleted local branches (restore manifest)

| Branch | Tip |
|---|---|
| `claude/cran-readiness-0212-258637` | `942be9319f8e` |
| `claude/docs-pipeline-f3d4cc` | `232d84f1a58d` |
| `claude/docs-site-audit-b3cfdf` | `25e2aca4580a` |
| `claude/restore-a47c59` | `cd1debb32fd8` |
| `codex/finish-website` | `5979f8b77f91` |
| `docs/accept-docs-release-adr` | `7bbd5a1ced38` |
| `docs/adhd-design-proposal` | `20dd5c9bdee7` |
| `docs/engine-vocabulary-adr` | `75dff4148480` |
| `docs/home-and-simple-pilot` | `9db4afc3dcde` |
| `docs/model-pages-template` | `fe4ae509ff01` |
| `docs/release-0.17-decisions` | `696802ae4c1f` |
| `docs/release-docs-pipeline` | `75d5472954c6` |
| `docs/stale-0.17-wording` | `4ebf5c380271` |
| `docs/status-fields-0.21.3` | `b047a84646a3` |
| `feature/504-twin-certificate` | `0aa26c44928f` |
| `feature/assess-builder` | `f9840f66c160` |
| `feature/back-merge-0.21.0` | `56f3a7764248` |
| `feature/ci-codecov-push-only` | `db5b9c01c68d` |
| `feature/ci-docs-c8` | `033891f085de` |
| `feature/ci-matrix-fix` | `d45c675c5851` |
| `feature/ci-pin-ubuntu` | `7745e4aa9e79` |
| `feature/ci-under-10min` | `a0fa1132661e` |
| `feature/covr4-mutation-skip` | `0c498c6c47f7` |
| `feature/docs-few-clusters-note` | `0c9410671e81` |
| `feature/docs-r4-fixes` | `41fd27e900a9` |
| `feature/engine-sem` | `c5338cb1ebca` |
| `feature/few-clusters-plan` | `3e9b23e1e8fc` |
| `feature/few-clusters-t4` | `5ab108198fa4` |
| `feature/few-clusters-t5` | `5c3adf93d866` |
| `feature/few-clusters-t6` | `b483ebc921fb` |
| `feature/few-clusters-t8` | `1658589ee86c` |
| `feature/fix-covr-src-tests` | `666faf98cdda` |
| `feature/fix-lifecycle-svg` | `fff659b8cbf5` |
| `feature/k1-snapshot-covr` | `59c78232aace` |
| `feature/mlr-p1a` | `d49e0bdbf9df` |
| `feature/multilevel-lit-notes` | `6798cfea4190` |
| `feature/release-0.19.0` | `144b5fb90497` |
| `feature/release-0.20.0` | `2c4302c407dd` |
| `feature/release-0.20.0-grill` | `9f0b47cd1f93` |
| `feature/release-0.21.0` | `1a9db530eba3` |
| `feature/roadmap-0.20.0-board` | `51b64b3e0882` |
| `feature/roadmap-0.20.0-released` | `fa37cf24a612` |
| `feature/sem-control` | `82ca969ca1f3` |
| `feature/twolevel-provenance` | `0836788417e1` |
