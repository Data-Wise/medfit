# Archived `.STATUS` content (the original file, kept for reference)

Moved out of `.STATUS` on 2026-12-18 (docs gap analysis, WP4). Everything below was the file's content before the
2026-10 status log was added; it describes states up to 0.3.x and the early FIML work, so none of it is current.
The live status is `.STATUS` and the roadmap's [current board](../medfit-roadmap.md#current-board).

```text
# ═══════════════════════════════════════════════════════════════════
# Below is the original .STATUS content (preserved for reference)
# ═══════════════════════════════════════════════════════════════════

📦 medfit - Infrastructure for Mediation Model Fitting
────────────────────────────────────────────────

📍 LOCATION
~/projects/r-packages/active/medfit/

⏰ LAST UPDATED
2026-06-10

────────────────────────────────────────────────

🎯 CURRENT STATUS
Priority: P1
Status: active
Progress: 100

────────────────────────────────────────────────

📋 DESCRIPTION
S7-based infrastructure for fitting mediation models,
extracting path coefficients, and bootstrap inference.
Foundation package for mediationverse ecosystem.

Version: 0.2.1 CRAN resubmission pending (branch feature/cran-round2); dev at 0.3.0; origin/main at 0.3.0. feature/fit-weights carries 0.3.1 (no PR yet).

────────────────────────────────────────────────

## ✅ Just Completed (2026-06-10) — CRAN reviewer round 2 → v0.2.1

- ✅ **Addressed CRAN round-2 feedback** (Konstanze Lauseker, 2026-06-08) on
  branch `feature/cran-round2` (based on the reviewed commit `27cc086`, since
  `main` is stale at 0.1.0): explained the "GLM" acronym; added method
  references (MacKinnon, Lockwood & Williams 2004; Tofighi & MacKinnon 2011) as
  `<doi:...>`; added `\value` to the four exported print methods; converted
  `\dontrun{}`→`\donttest{}` (self-contained, lavaan guarded); bumped to **0.2.1**.
- ✅ **Hardening** — strict `_R_CHECK_SUGGESTS_ONLY_` + `--run-donttest` caught
  the default parametric bootstrap hard-requiring **MASS** (a Suggests pkg) →
  moved **MASS to Imports**. `--as-cran --run-donttest` + DEPENDS_ONLY/SUGGESTS_ONLY
  = **0/0/0**.
- ✅ **win-builder R-devel (0.2.1)** = 1 NOTE (author surnames only; noted in cran-comments).
- ✅ **Forward-ported** all fixes + MASS→Imports to `dev` (0.3.0); added a
  **noSuggests CI job** to `R-CMD-check.yaml` (CI all green). Enriched
  `inst/CITATION` with method references + ORCID. rforge proposal written
  (`docs/specs/PROPOSAL-cran-incoming-hardening-2026-06-10.md`).
- 🎯 **NEXT:** resubmit `medfit_0.2.1.tar.gz` + confirm email → then the cascade.

## ✅ Just Completed (2026-06-03) — CRAN upload + dependabot cleanup

- ✅ **Updated the v0.2.0 GitHub release notes** with a "CRAN status: submitted —
  awaiting acceptance (hold)" banner + GitHub install snippet; fixed the stale
  "not yet submitted" line. Tag NOT moved; no new release cut (Ext A/B stay on dev).
- ✅ **Uploaded medfit_0.2.0.tar.gz to CRAN** — resubmission submitted;
  **awaiting acceptance email**. Fresh `R CMD check --as-cran` on R 4.6.0 =
  0 errors / 0 warnings / 1 expected "New submission" NOTE.
- ✅ **Merged dependabot CI bumps #29–32** (download/upload-artifact,
  codecov-action, github-script) — landed on `main`, back-merged to `dev`.
- ✅ **Retargeted Dependabot to `dev`** (`target-branch: "dev"`) so future CI
  bumps follow the dev→main PR flow instead of landing on `main`.

## ✅ Just Completed (2026-06-02) — CRAN resubmission (reviewer round 1)

- ✅ **Built + verified v0.2.0 submission tarball** — `R CMD build` then
  `R CMD check --as-cran medfit_0.2.0.tar.gz` = 0 errors / 0 warnings.
- ✅ **Full CRAN audit** — maintainer (`cre` + email), `file LICENSE`, version
  sync, R version, Date all confirmed at the tarball level.
- ✅ **Addressed CRAN reviewer feedback** (commit `27cc086`, pushed to `dev`):
  - Dropped `+ file LICENSE` → `License: GPL (>= 3)`; `git rm LICENSE`
    (template was flagged as a misplaced MIT license).
  - Single-quoted `'probmed'`, `'RMediation'`, `'medrobust'` in Description
    (CRAN spell-check).
  - `cran-comments.md` rewritten as a resubmission; `Date` bumped;
    `.Rbuildignore` now ignores the generated `CRAN-SUBMISSION` marker.
- ✅ **Installed `V8` locally** (`DOWNLOAD_STATIC_LIBV8=1`) — clears the
  HTML-manual math-rendering NOTE; local check now matches CRAN exactly
  (**0 / 0 / 1** = New submission only).
- ✅ **Opened release PR #33** (`dev → main`, "Release: medfit v0.2.0 (CRAN)") —
  all CI checks PASS, `mergeStateStatus: CLEAN`. **HELD** pending CRAN acceptance.

## ✅ Just Completed (2026-05-31) — Mediation covariance work

- ✅ **Blocker B (lavaan serial extractor)** merged to `dev` via PR #20:
  `extract_mediation()` returns `SerialMediationData` for `X→M1→…→Mk→Y`
  (named `a/d1…/b/c_prime` vcov with off-diagonals); verified end-to-end
  against RMediation's `ci_serial_mediation_data()`.
- ✅ **Blocker A** confirmed merged (PR #19) — lavaan off-diagonal `cov(b,c')`.
- ✅ **Repo-wide lint debt cleared** (PR #21): all 96 lintr warnings fixed;
  CI `lint` green for the first time since Dec 2025 — **full CI tab green on dev**.
- ✅ **lm/glm serial extractor merged** (PR #22 → `dev`) — closes Blocker B
  item 4: `mediator_models` list API, shared `.expand_vcov_with_aliases` helper,
  simple-lm `cov(b,c')` fix, lm + glm, full ordering cross-check. R CMD check OK,
  CI green. Spec: `planning/specs/SPEC-lm-serial-extractor-2026-05-31.md`.
- ✅ **Blocker B COMPLETE** (lavaan PR #20 + lm PR #22). RMediation serial CIs now
  supported for both lavaan and lm fits; v1.5.0 gated only on medfit reaching CRAN.
- ✅ **dependabot CI bumps #14–18 merged** to `dev` (download/upload-artifact,
  checkout, github-script, github-pages-deploy).
- ✅ **Test coverage >90%** (PR #23, 584 tests) + **codecov gate** (PR #24,
  `codecov.yml` enforcing ≥90% project / 80% patch).
- ✅ **Released v0.2.0** — `dev → main` (PR #25), tag `v0.2.0`, GitHub release
  published.
- ✅ **CRAN prep COMPLETE** (PR #26 → `dev`): `R CMD check --as-cran` = 0 errors /
  0 warnings / **1 expected "New submission" NOTE**. `.Rbuildignore` cleanup
  (clears non-standard-files NOTE), `inst/CITATION` added, redundant `Maintainer:`
  dropped, "vignettes"→"articles" wording. Package is **CRAN-submittable**.
- ✅ **CRAN prep synced to `main`** (PR #27, `0215535`); `dev` back-merged
  (`d8efe48`). `main` is now CRAN-clean.
- ✅ **win-builder submitted** — `devtools::check_win_devel()` uploaded; results
  emailed to dtofighi@gmail.com (~30 min).

## 🌲 Active Worktrees

- None. `feature/engine-adapter-architecture` (Ext C, PR #59) and `fix/pkgdown-planning-doc-leak`
  (PR #60) both merged to `dev` 2026-08-22; both worktrees + local/remote branches cleaned up.

🎯 Next Action — CRAN submission:
- **A)** Review the **win-builder email** (and optionally `check_win_release()` /
  `check_mac_release()`). If clean → submit.
- **B)** Submit to CRAN (`devtools::submit_cran()` or the web form) with a
  `cran-comments.md`. Note: the `v0.2.0` git tag predates the CRAN-prep commits;
  optionally move the tag/release to `main` HEAD so it matches the submitted source.
- Downstream: medfit on CRAN unblocks RMediation's `Remotes:`→`Imports` flip.
- Downstream: medfit on CRAN unblocks RMediation's `Remotes:`→`Imports` flip.

Blocked: none.

────────────────────────────────────────────────

## ✅ Just Completed (2025-12-20)

### Phase 7.5: pkgdown Site Redesign & CRAN Prep
- ✅ Fixed code chunk rendering (disabled Quarto highlighting, uses pkgdown's downlit)
- ✅ Implemented Plan A pkgdown redesign (ADHD-friendly enhancements)
- ✅ Added syntax highlighting with GitHub color palette (WCAG AAA compliant - 9.25:1 contrast)
- ✅ Fixed badge display on pkgdown site
- ✅ Created pkgdown design standard documentation for ecosystem
- ✅ Merged 11 commits from dev to main
- ✅ Version 0.1.0 ready for CRAN submission

### Phase 7: Polish & Release (Completed 2025-12-20)
- ✅ R CMD check --as-cran: **CLEAN** (0 errors, 0 warnings, 0 notes)
- ✅ Fixed .Rbuildignore to exclude .vscode directory
- ✅ DESCRIPTION file ready for CRAN submission
- ✅ pkgdown website builds successfully
- ✅ GitHub Actions: R CMD check ✓, test-coverage ✓, pkgdown ✓
- ✅ All 427 tests passing

🎯 Next Action:
**Choose one:**
- **A)** Submit v0.1.0 to CRAN (see CRAN-SUBMISSION-GUIDE.md) [est. 30 min] 🟢 RECOMMENDED
- **B)** Apply pkgdown design to probmed package [est. 2-3 hours]
- **C)** Review deployed site on GitHub Pages [est. 10 min]

Blocked: None

────────────────────────────────────────────────

✅ COMPLETED PHASES

- ✅ Phase 1: Package setup (CI/CD, documentation, Dependabot)
- ✅ Phase 2: S7 class architecture (MediationData, SerialMediationData, BootstrapResult)
- ✅ Phase 2.5: Comprehensive Quarto vignettes (4 articles)
- ✅ Phase 3: Model extraction (lm/glm, lavaan)
- ✅ Phase 4: fit_mediation() with GLM engine
- ✅ Phase 5: bootstrap_mediation() (parametric, nonparametric, plugin)
- ✅ Phase 6: Generic functions (coef, vcov, confint, nobs, effect extractors, tidy, glance)
- ✅ Phase 6.5: ADHD-friendly API (med, quick)
- ✅ Phase 7: Polish & release (R CMD check clean, CRAN-ready)

────────────────────────────────────────────────

📊 CODE QUALITY

- Tests: 427 passing (0 errors, 0 warnings)
- R CMD check: **CLEAN** (0 errors, 0 warnings, 0 notes)
- Coverage: Tracked via Codecov
- GitHub Actions: R CMD check ✓, test-coverage ✓, pkgdown ✓

────────────────────────────────────────────────

📁 KEY FILES
R/              # Source code (17 files)
tests/testthat/ # Test suite (427 tests)
man/            # Documentation
vignettes/      # Long-form docs (4 articles)

────────────────────────────────────────────────

🔗 DEPENDENCIES
Imports: S7, stats, methods, checkmate, generics, MASS (tibble is in Suggests)
Part of: mediationverse ecosystem

────────────────────────────────────────────────

🌐 WEBSITE
https://data-wise.github.io/medfit/

Key pages:
- Getting Started: /articles/getting-started.html
- Introduction: /articles/introduction.html
- Model Extraction: /articles/extraction.html
- Bootstrap Inference: /articles/bootstrap.html
# Separate local FIML feasibility study — 2026-10-29
# codex/fiml-feasibility, baseline edcf23d8; adversarial protocol committed before execution.
# Independent observed-data likelihood/observed-Hessian comparisons: 30/30 cells and 10/10 edges PASS; initial failures preserved and diagnosed without widening criteria.
# Technical GO for a separate design only; adopter/native integration unverified. See planning/studies/fiml-feasibility/report.md.
# No production changes, push, expensive CI, release or dev-to-main merge. Separate from 0.16.
# FIML numerical implementation research locally complete — 2026-10-29
# Version-pinned lavaan0.7-3: 12 source/installed functions match; six derivative/information probes PASS.
# Observed Hessian needs model-mapping curvature (0.8–2.0% fitted discrepancy if omitted); expected-information MAR validity is not established by algebra agreement.
# Memo recommends a separate random-X/means/observed-information design with current optimizer initially; fixed-X, no-complete-row initialization and downstream support need explicit gates.
# Research only; no production edits, push, expensive CI or 0.16 scope expansion.
```
