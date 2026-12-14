# Follow-ups after the 0.22.2 release (2026-12-01)

Status: in progress. 0.22.2 is released on GitHub (tag `v0.22.2` at `8473a63f`, release PR #597) and uploaded to
win-builder (devel and release); the CRAN upload is the maintainer's. This file tracks what remains. Evidence labels:
**measured** (ran it), **read** (read it from a page or file), **inference**.

## Issues and plan

| # | Issue | Evidence (2026-12-01) | Plan | Owner | When |
|---|---|---|---|---|---|
| 1 | win-builder result for 0.22.2 | Uploaded devel and release from the extracted `v0.22.2` tree (measured: no upload error). Result for R 4.6.2 release arrived (read, win-builder log): Status 1 NOTE, only 'Days since last update: 3'; install 18 s, check 183 s, tests 36 s. The R-devel result had not arrived. | Done: R-devel (r90926) also gave Status 1 NOTE, the same cadence NOTE (read, mail 2026-12-01 21:11 UTC; install 17 s, check 188 s). Both Windows results are clean. A later Windows problem: fix on `dev`, release 0.22.3, do not re-tag 0.22.2. | Claude | Done |
| 2 | macOS test ERROR on 3 flavors | Still `ERROR` on 0.21.3 (read: CRAN check page). Fix is in 0.22.2 but unproven until CRAN rechecks. The flavor page (read 2026-12-03) shows all three failing flavors run macOS Ventura 13.x: an Intel Mac mini (i5, macOS 13.3.1) for both x86_64 flavors and an M1 Mac mini (macOS 13.4) for oldrel arm64. | Maintainer uploads from the detached `v0.22.2` tag; read `Version:` in the confirmation email first. On 2026-12-02 the maintainer emailed CRAN three questions (submit now with the cadence NOTE or wait; whether the five 0.3.2 rows can be rechecked before 2026-12-11; a way to test on macOS Ventura); a reply may change the upload date. | Maintainer | CRAN's email (upload held for cadence, 2026-12-06) |
| 3 | S7 "upgrade" issue (deadline 2026-12-11) | CRAN is rechecking: Debian clang moved from 0.3.2 ERROR to 0.21.3 OK today. Windows (3 flavors) and Linux patched/release still show 0.3.2 (read). Re-read 2026-12-03 01:49 CET: the same five rows (r-devel-windows, r-patched-linux, r-release-linux, r-release-windows, r-oldrel-windows) still show 0.3.2; the four R-devel Linux flavors and r-release-macos-arm64 show 0.21.3 OK. Resolved: on the check page of 2026-12-06 (16:55 CET) all five rows read 0.21.3 OK, so no email to CRAN is needed about them. | None; the issue #523 was closed 2026-12-06 and `.github/s7-cran-seen.txt` records S7 1.0.1. | Claude | Done |
| 4 | macOS x86_64 check time | 757 to 814 s total on 0.21.3 (read 2026-12-01). Re-read 2026-12-03: `Tcheck` 780 and 803 s on the two x86_64 flavors against 93 and 105 s on the arm64 flavors (7.6 to 8.4 times); RMediation 1.11.3 shows 1,681 s and 1,596 s against 186 and 270 s (5.9 to 9.0 times). Inference: the Intel Mac minis are slow builders. 0.22.x runs far fewer tests under CRAN's settings (measured: about 8 s locally). | Read the x86_64 timings after 0.22.2 is checked; act only if CRAN complains. | Claude | After acceptance |
| 5 | Locale-fragile tests | Done. #601 (`test-locale-guard.R`) fails a test file that changes the locale without `collation_is_c()` or a listed exemption. #602 adds the `locale-emul` phase to `scripts/assess.sh`: it ran the `v0.21.3` tree and gave ERROR naming `test-sem-product-token.R` (`FAIL 1`, the CRAN failure), and gave OK on the current tree (measured). | Run `scripts/assess.sh` before each CRAN submission. | Claude | Each submission |
| 6 | Reverse dependencies for 0.22.2 | Done (measured, R 4.6.2 macOS arm64, `NOT_CRAN` unset): RMediation 1.11.3 and probmed 0.4.2 (local `dev` source) give identical status and test counts (FAIL 0; PASS 2986 and 850) under medfit 0.21.3 and 0.22.2. CRAN lists only RMediation as a reverse dependency; probmed is not on CRAN. A win-builder mail shows a probmed 0.5.0 build that this check did not use. | None for CRAN. `cran-comments.md` carries the RMediation result. | Claude | Done |
| 10 | macbuilder for 0.22.2 | `check_mac_release()` uploaded 2026-12-01 from the `v0.22.2` tree; no result mail yet (read: Gmail 2026-12-01 evening). It covers arm64 only, so it supports the fix but cannot prove it for Intel. Update 2026-12-02: both submissions failed at `checking package dependencies` (empty builder library), so there is no package result; the builder is arm64 macOS Tahoe 26.6, so it could not test Ventura either. | Closed as a builder fault, recorded in `cran-comments.md`. Emailing the mac-builder maintainers is the maintainer's call. | Claude | Done |
| 11 | Positive control on Intel macOS | Done (measured, rhub run 46782964569, 2026-12-02 UTC): `v0.21.3` on rhub `macos` (x86_64-apple-darwin20, R-devel, macOS 26.6.1, collate `en_US.UTF-8`) gave `FAIL 0 \| WARN 0 \| SKIP 217 \| PASS 5023`. rhub does not reproduce CRAN's failure, because its runner honors the locale. So an rhub pass of 0.22.2 is not evidence for the fix; only the local emulation (`locale-emul` fails `v0.21.3`, passes the current tree) and CRAN's own recheck are. | None. Do not cite an rhub macOS pass as proof; read CRAN's macOS rows after the upload. | Claude | Done |
| 7 | Branch clutter | 79 refs not merged into `dev` (measured). | See the audit below. 2026-12-02: the stale local branches and worktrees listed there were removed, together with `claude/restore-b0bd19` and `backup/fiml-g1-pre-rebase` after their content landed in #612 and #613; five other worktrees remain (`feature/development-throughput`, `fix/sem-product-token-locale-test`, two `codex/*` and one detached). | Claude and maintainer | This week |
| 8 | Notes and memory | `.STATUS` lacked the win-builder upload, the assess tool and the findings below. | Done (#600, and this PR for the evening results). | Claude | Done |
| 9 | Pending docs work | K2 reader sessions; rforge version-drift bug (outside this repo). | Unchanged; not blocking CRAN. | Maintainer | Later |
| 12 | R-hub BLAS spot check | Run 47012223991 dispatched 2026-12-03 01:31Z on `dev` at `0962866f` with `atlas,mkl` (measured); Result (measured): `mkl` and `atlas` both gave Status OK and tests `[ FAIL 0 | WARN 0 | SKIP 49 | PASS 1813 ]` (R-devel r91013 with Intel MKL 2025.3; R-devel r91009 with ATLAS 3.10). CRAN-mode smoke subset only. | Recorded in `CRAN-FLAVOR-COVERAGE-2026-12-02.md` section 3. | Claude | Done |
| 13 | R-hub `nosuggests` job failed | In the 0.22.2 pre-upload run 46742787455 (2026-12-01) the `nosuggests` job failed at `Run r-hub/actions/setup-deps@v1`, before any check; its container is Fedora 44 with R 4.7. `macos` and `donttest` passed. The cause (read from the job log): pak had to build `lavaan` 0.7-3 from source, and loading `quadprog` failed because its installed binary links `libopenblasp.so.0`, which the Fedora 44 image lacks (its BLAS is FlexiBLAS with the OPENBLAS-OPENMP backend); an image and binary-repository mismatch, not a medfit problem. R-hub's `nosuggests` platform also installs Suggests (`dependencies: "all"`) and only sets `_R_CHECK_DEPENDS_ONLY_` for the check. Rerun on `dev` at `68de284e` dispatched 2026-12-03 (run 47020911478); result read 2026-12-06: it failed the same way (the `setup` job passed; `nosuggests` stopped in `pak::lockfile_install()` building `lavaan` 0.7-3 because loading `quadprog` failed with `libopenblasp.so.0` not found). No medfit code was checked. | Fedora stays unchecked on R-hub; the image fault was reported on 2026-12-06 as r-hub/containers#129 (https://github.com/r-hub/containers/issues/129), no reply read. | Claude | When asked |
| 14 | GitHub Actions outage 2026-12-02 | Incident "Incident with Webhooks and Actions" from 16:26Z (read, githubstatus.com); no checks started on #612 or #613, and an empty commit did not help (read). Both merged on local equivalents of `lint.yaml` and `risk-tier.yaml` plus the docs tests (measured), evidence posted on #612. | When hosted checks do not run, use those local equivalents, say so in the PR, and merge only on the maintainer's word (`CLAUDE.md`, CRAN check practice). | Claude | Done |
| 15 | Questions to CRAN | Email sent 2026-12-02 evening with three questions: submit 0.22.2 now with the cadence NOTE or wait; recheck of the five 0.3.2 rows before 2026-12-11; a way to test on macOS Ventura. No reply read. | Read the reply when asked; adjust the upload gate if it names a date. | Maintainer and Claude | On reply |
| 16 | rforge issues #160 to #166 | Filed 2026-12-02 as feature requests. Revised the same evening with the flavor page, check times, the `rig` state, the CRAN-mode test count and a stale-statement check (Data-Wise/rforge). | None here; track in rforge. | Claude | Done |

## Decisions and state (2026-12-01 evening)

- **S7 rows: resolved 2026-12-06.** CRAN rechecked on its own schedule and all five rows read 0.21.3 OK on the check page of
  2026-12-06, so the planned 2026-12-09 email is not needed. Deadline was 2026-12-11.
- **Upload gate: CRAN's email only (held for cadence, decided 2026-12-06; the 2026-12-08 date was dropped).** The maintainer uploads `v0.22.2` from the detached tag
  and reads `Version:` in the confirmation email. CRAN policy asks for 48 hours before a correction, and the check page was
  updated on 2026-12-01 (read), so the gate is met.
- **CRAN page, 2026-12-01 23:57 CET (read):** `r-release-macos-arm64` is OK on 0.21.3; `r-release-macos-x86_64`,
  `r-oldrel-macos-x86_64` and `r-oldrel-macos-arm64` still ERROR on the same test; five Windows/Linux flavors still show
  0.3.2. RMediation 1.11.3 reached CRAN on 2026-12-01.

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
