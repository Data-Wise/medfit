# medfit 0.22.2 CRAN fix release checklist (2026-11-30; first drafted as "0.21.4")

Status: PLAN ONLY. Nothing is branched, tagged, built or submitted. Every step below that tags, publishes or uploads
waits for the maintainer's go-ahead, as in `PLAN-0.21.3-release-checklist-2026-11-27.md`.

## Why

CRAN accepted 0.21.3 (published 2026-11-28), but its check results (read 2026-11-30) show `tests` ERROR on
r-release-macos-x86_64, r-oldrel-macos-arm64 and r-oldrel-macos-x86_64: `test-sem-product-token.R:162`, the planted-defect
locale test (1 failure, 4,880 passes). `Sys.setlocale("LC_COLLATE", "en_US.UTF-8")` succeeds there but `sort()` still
returns C order, so the mutant cannot differ from the radix sort. The package code is correct; the test was wrong. The fix
is on `dev` as #595 (`bb8aa5f0`, a 6-line skip). Issue #594 is closed. No CRAN email about it has arrived yet (check
Gmail first). The old 0.3.2 S7 issue (`ERROR:from:upgrade:S7`) has a deadline of 2026-12-11; the 0.3.2 ERROR rows on the
other flavors should clear as CRAN rechecks with 0.21.3.

## Findings that shape the plan

- `R/`, `man/` and `NAMESPACE` are identical between `v0.21.3` and `v0.22.1` (checked with `git diff --stat`). Between
  those tags only `DESCRIPTION`, tests, vignettes, docs and CI changed. So a CRAN build that adds the #595 fix to
  0.21.3 has the same package code as 0.22.1.
- `v0.22.1` does not contain #595; it landed on `dev` afterwards.
- GitHub and `main` are at 0.22.1, so a tag `v0.21.4` would sit below the newest GitHub release.
- CRAN's macOS x86_64 check times are long (771 s and 842 s total on 0.21.3, partly the failing run). Watch them after
  the fix; no CRAN limit has been quoted for those flavors.
- A local run cannot show the bug (local `en_US` collates properly). The new skip branch is exercised only on a platform
  that sorts in C order.

## Decision D1: version number (DECIDED 2026-11-30: option A, 0.22.2 from `dev`)

| Option | What it is | Cost |
|---|---|---|
| A. 0.22.2 from `dev` (Recommended) | Normal flow: bump `dev`, release PR to `main`, tag `v0.22.2`, submit from the tag. Same package code as 0.21.3. | CRAN's NEWS shows 0.22.0 and 0.22.1 entries (docs only for CRAN users). Version jump is small. |
| B. 0.21.4 as asked | Side branch from `v0.21.3`, cherry-pick `bb8aa5f0`, bump to 0.21.4, tag `v0.21.4` off `main`. | Tag is not on `main`; version order disagrees with GitHub (0.22.1 > 0.21.4); a later 0.22.x CRAN release must also exceed it (fine), but the history is confusing. Needs a back-merge plan. |

Recommendation: A. The code is identical, the flow is the one the repo already runs, and `main`, GitHub and CRAN end up
on one number. B is valid if you want CRAN to stay on the 0.21 line. The steps below say where B differs.

## Steps

| # | Step | State |
|---|---|---|
| R0 | D1 decided (A, 0.22.2); read CRAN's email if it has arrived (deadline, wording); note the S7 deadline 2026-12-11 | open |
| R1 | Branch from `dev`; version 0.22.2, `Date`, NEWS entry ("test-only fix for CRAN macOS builders"), `.STATUS`, version-string grep across the repo | open |
| R2 | Strict CRAN-mode check of the built tarball: `devtools::check(cran = TRUE, args = "--run-donttest", env_vars = c("_R_CHECK_DEPENDS_ONLY_" = "true", "_R_CHECK_SUGGESTS_ONLY_" = "true", "_R_CHECK_CRAN_INCOMING_" = "true", "_R_CHECK_CRAN_INCOMING_REMOTE_" = "true"))`; `NOT_CRAN` unset; record timings and counts | open |
| R3 | Exercise the skip branch: move the probe `sort(c("a", "B"), method = "shell")` into a small internal test helper (`.collation_is_c()`), because `sort` is a base function and `local_mocked_bindings` may refuse to mock it (untested); mock the helper to report C order and confirm `test-sem-product-token.R` skips; plant the old guard (no probe) and confirm the mocked run fails (oracle and planted defect) | open |
| R4 | `scripts/check-local-full.sh` receipt for the release commit (a release needs a green receipt) | open |
| R5 | `urlchecker::url_check()` and `spelling::spell_check_package()`; resync `cran-comments.md` from a fresh run (do not pre-write) | open |
| R6 | Prep PR to `dev`, then release PR `dev` to `main` (A); land every CI fix on `dev` first; merge-commit for `dev` to `main` | open |
| R7 | Tag, GitHub release (`gh release create --target`), tagged-install smoke, back-merge to `.9000` | open |
| R8 | Maintainer: win-builder (R-devel) on the tarball; mac-builder only as arm64 evidence (confirmed 2026-12-02: it runs macOS Tahoe 26.6 on arm64, while the failing flavors run Ventura 13.x, so it cannot test them; it failed twice with an empty library); record the win-builder logs for R-devel, release and oldrelease and, optionally, the R-hub `macos`, `nosuggests` and `donttest` runs (`planning/CRAN-FLAVOR-COVERAGE-2026-12-02.md`); then CRAN upload from the detached tag; read `Version:` in the confirmation email before clicking | maintainer |
| R9 | After acceptance: read the CRAN check-results page for every flavor; confirm the macOS ERRORs and the 0.3.2 rows are gone; update `.STATUS`, `CLAUDE.md`, memory | open |

## cran-comments.md content to resync at R5

- Previous submission 0.21.3 was accepted 2026-11-28; this one fixes a test that failed on three macOS flavors
  (locale collation), with no change to package code.
- One NOTE expected only if the version jump rule still applies (0.21.3 to the new number is a small step; re-check).
- Real timings and expectation counts from R2, not copied from 0.21.3.

## Risks

- Submitting before CRAN's email arrives is allowed, but the email may name a deadline and ask for a specific wording.
- Another locale-dependent test could exist. A search of `R/` and `tests/testthat/` found only two (`test-sem-product-token.R`
  and `test-sem-factor-expand.R`); the second asserts invariance and cannot fail on a C-order platform.
- Check time on CRAN's macOS x86_64 machines (see findings). Re-read 2026-12-03: those Intel Mac minis take 7.6 to 8.4 times as long as the arm64 builders.
- The three failing macOS flavors run Ventura 13.x, which no service or runner we can reach provides; the fix is proven only by CRAN's own recheck.
- Never submit from `dev`, and never `git add -A` after a failing local test run (see `CLAUDE.md`, CRAN check practice).

## Next after 0.22.2 (from the roadmap; NOT in this release)

Decided 2026-11-30 (grill G3 and "add from roadmap"): 0.22.2 ships the #595 fix and version metadata only. Any item below
adds R code, so each needs the full admission checklist (independent oracle, reliability cell, planted defect, metamorphic
invariance, fault injection, registration, OpenBLAS platform run) and none can finish before the 2026-12-11 S7 deadline
without risking a repeat of the 0.21.3 macOS failure. Sources: `planning/medfit-roadmap.md` (Current board) and
`planning/PLAN-lavaan-parity-0.21.0-2026-11-24.md`.

| Item | Source | State |
|---|---|---|
| P3 two-level extensions: `weights` and additional constraints | lavaan-parity plan, section P3 | deferred on 2026-11-29 |
| Scaled fit indices, modification indices, T0 to T5 | lavaan-parity plan, "Later" | postponed to a later plan |
| P4 | lavaan-parity plan | unauthorized placeholder |
| Two-level `compare_lr()` | roadmap board (IG3 D6) | deferred |
| Serial two-level mediators (IG5s) | roadmap board | decision only, no work |
| S4b | roadmap board; lavaan-parity plan | the native between-level variance default was retained after the S4b evaluation (0.22.0); status of any remaining S4b work to confirm |
| FIML admission | roadmap board | unresolved |
| IG4 and IG6 | roadmap board | NO-GO |
| Process: guard against platform-only CRAN test failures | grill and brainstorm of 2026-11-30 | brainstorm updated 2026-12-02: ideas 1 and 4 are built, idea 2 is in step R8, idea 3 is open |
