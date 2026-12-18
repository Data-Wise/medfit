# CLAUDE.md for medfit Package

This file provides guidance to Claude Code when working with code in this repository.

---

## Quick Reference

**Package Type**: R package (S7-based mediation infrastructure)
**Main Branch**: `main` | **Dev Branch**: `dev`
**Minimum R**: 4.1.0 (native pipe `|>`)

### Essential Commands

```r
# Development cycle
devtools::load_all()              # Load package
devtools::document()              # Update docs
devtools::test()                  # Run tests
devtools::check()                 # R CMD check

# Documentation
pkgdown::build_site()             # Build website
usethis::use_pkgdown_github_pages()  # Initial setup

# Testing
testthat::test_file("tests/testthat/test-classes.R")
covr::package_coverage()          # Target: >90%
```

### Workflow Keywords

- `doc` - Update planning documentation, README, and NEWS
- `check` - Run R CMD check --as-cran, build/preview website, check GitHub Actions
- `sync` - Commit and push changes to remote

---

## About This Package

**medfit** is the foundation package for the mediationverse ecosystem, providing:
- **S7 classes**: `MediationData`, `InteractionMediationData`, `SerialMediationData`, `ParallelMediationData`, `JointMediationData`, `ClusterMediationData`, `TwoLevelMediationData`, `BootstrapResult`, `SEMFit` (native SEM fit)
- **Extraction**: Generic `extract_mediation()` with methods for lm/glm/lavaan/lmer and `SEMFit` (sem engine)
- **Fitting**: Formula-based `fit_mediation()` with the `glm`, `regmedint` and `lmer` (cluster-level treatment, `cluster =`) engines, case `weights`, and `se_type = "sandwich"` (HC3); `fit_sem()` and `fit_mediation(engine = "sem", model = )` fit medfit model syntax with the sem engine, medfit's own ML SEM fitter (`"native"` is the silent alias; `SEMFit`; `fixed_x = TRUE` or names fixes exogenous moments at the sample values, as lavaan's `fixed.x = TRUE`: same structural results, conditional logLik; `estimator = "MLF"` (first-order-information SEs), `"MLM"` (robust.sem SEs, Satorra-Bentler scaled chi-square), `"MLMV"` (the same SEs, scaled-and-shifted statistic, `shift_parameter` in `glance()`) and `"MLMVS"` (the same SEs, mean-and-variance adjusted statistic with Satterthwaite df, `df_scaled` in `glance()`; refusals `medfit_error_mlmvs_*`, #625) keep the ML estimates and refuse weights, FIML, two-level, nonlinear and inequality constraints, bounds and, for MLM, MLMV and MLMVS, an endogenous-factor product and a `fixed_x` subset that leaves an exogenous variable free in a latent or nonrecursive model (an observed-variable recursive partial subset runs: each fixed-free exogenous covariance is a nuisance parameter of the scaled statistic, `R/sem-fixedx-nuisance.R`, gate `mlr-partial`, D1; `"MLR"` reports `NA` with `medfit_warning_mlr_fixed_x` outside that case: a latent or nonrecursive model, or a fixed or tied mean of a paired free exogenous variable, a scope limit; the MLM family refuses a latent or nonrecursive subset before the fit) (`R/sem-mlr.R`, gate `mlfamily`, PR #623); `estimator = "MLR"`: ML estimates, sandwich SEs by default, Yuan-Bentler scaled chi-square in `glance()` as `chisq_scaled`/`scaling_factor`/`p_value_scaled`, single-level complete data and linear equality constraints only, `R/sem-mlr.R`)
- **Inference**: delta-method effect SEs in `tidy()`/`confint()`; bootstrap (parametric, nonparametric, plugin)
- **Data**: bundled simulated `mediation_demo` for every workflow
- **Math**: every formula lives in `vignettes/articles/methods.qmd` (Methods and Formulas) and, for the sem engine, `vignettes/articles/methods-sem.qmd`

**Core Principle**: medfit provides infrastructure, not effect sizes. Dependent packages (probmed, RMediation, medrobust) add methodological contributions.

### Package Ecosystem

| Package | Uses medfit for | Adds |
|---------|----------------|------|
| **probmed** | Fitting, extraction, bootstrap | P_med computation, visualization |
| **RMediation** | Extraction, bootstrap utilities | DOP, MBCO, MC methods |
| **medrobust** | Optional naive estimates | Sensitivity bounds, falsification |

---

## Coding Standards

### Style and Conventions

- **R version**: 4.1.0+ (native pipe `|>`)
- **OOP**: S7 modern object system
- **Style**: tidyverse with native pipe
- **Naming**: snake_case for functions/properties, CamelCase for classes

### File Organization

```
R/
├── aaa-imports.R           # Package imports
├── aab-generics.R          # S7 generics (load before methods!)
├── aac-s7-compat.R         # .s7_call_safe(): S7 1.0 constructors for classes with a `call` property
├── medfit-package.R        # Package documentation
├── classes.R               # S7 class definitions (all twelve classes)
├── data.R                  # mediation_demo documentation
├── fit-glm.R               # fit_mediation(), glm engine, weights/sandwich
├── fit-regmedint.R         # regmedint engine adapter
├── fit-lmer.R              # lmer engine: cluster means, rewritten formulas, REML fits
├── extract-lm.R            # lm/glm extraction (simple, four-way, serial, parallel)
├── extract-joint.R         # JointMediationData worker, stacked-OLS vcov
├── extract-lavaan.R        # lavaan extraction
├── extract-lmer.R          # ClusterMediationData from lme4 fits (term detection by value, KR)
├── classes-twolevel.R, extract-lavaan-twolevel.R, twolevel-statistic.R   # TwoLevelMediationData (1-1-1), TwoLevelParallelMediationData (parallel mediators) and the lavaan two-level adapter (keyed by free-parameter index, joint vcov sub-block)
├── sem-*.R                 # native SEM engine internals: parse, expr, model, ml, optim, constraints, se, sandwich, fit, mbco (mbco_sem()), outcomes (the versioned outcome ledger, `fit@diagnostics$ledger`, its validators `.sem_valid_outcome()` and `.sem_valid_mbco_outcome()`, and the D2 literal zero/nonzero certificates, `.sem_literal_zero_certificate()`); the experimental native two-level route (S4a: `fit_sem(cluster = )`, per-size sufficient statistics, likelihood and analytic gradient in `sem-ml.R`, per-level admissibility in the ledger)
├── fit-sem.R               # fit_sem(), .fit_mediation_native()
├── extract-sem.R           # accessor seam (lavaan and native), extract_mediation() for SEMFit
├── methods-sem.R           # SEMFit print/summary/coef/vcov/nobs/logLik; sem-syntax-help.R is ?"medfit-syntax"
├── compare-lr.R, compare-lr-openmx.R   # compare_lr(): detector (.lr_assess), lavaan and OpenMx adapters
├── native-defaults.R       # 0.15.0 defaults resolver, lenient fixed_x subset
├── generics-effects.R      # nie/nde/te/pm/paths/decompose
├── effect-se.R             # delta-method gradients, .effect_se(), .path_se()
├── methods-base.R          # print/summary/coef/vcov/confint/nobs
├── methods-tidy.R          # tidy()/glance()
├── med.R                   # med()/quick()
├── bootstrap.R             # Bootstrap infrastructure (cluster resampling via cluster =)
├── utils.R                 # Utilities, serial path system (te() over all paths)
└── zzz.R                   # .onLoad() for dispatch
```

### Naming Patterns

**Functions:**
- Exports: `fit_mediation()`, `extract_mediation()`, `bootstrap_mediation()`
- Internal: `.fit_mediation_glm()`, `.bootstrap_parametric()`

**Arguments:**
- `formula_y`, `formula_m` - Model specifications
- `treatment`, `mediator`, `outcome` - Variable names
- `engine` - "glm", "lmer", "regmedint", "sem" (alias "native"; "brms" is planned)
- `method` - "parametric", "nonparametric", "plugin"
- `n_boot`, `ci_level` - Bootstrap parameters

**S7 Classes:**
- CamelCase: `MediationData`, `BootstrapResult`
- Properties: snake_case (`@a_path`, `@boot_estimates`)

---

## Defensive Programming Essentials

### 1. Input Validation with checkmate

**ALWAYS** validate arguments at function entry:

```r
my_function <- function(x, method, data) {
  # --- Input Validation ---
  checkmate::assert_numeric(x, .var.name = "x")
  checkmate::assert_choice(method, c("parametric", "nonparametric"), .var.name = "method")
  checkmate::assert_data_frame(data, min.rows = 1, .var.name = "data")

  # Allow NULL for optional args
  checkmate::assert_string(optional_arg, null.ok = TRUE, .var.name = "optional_arg")

  # ... function body
}
```

**Quick reference:**
- `assert_string()` - Single character
- `assert_numeric()` - Numeric vector
- `assert_count()` - Single positive integer
- `assert_flag()` - Single logical
- `assert_choice()` - Value from set
- `assert_data_frame()` - Data frame
- `assert_multi_class()` - Any of multiple classes

### 2. Ellipsis Validation

```r
my_function <- function(x, ...) {
  rlang::check_dots_used()  # Error on unused dots (catches typos)
}
```

### 3. S7 Class Validation

```r
MyClass <- S7::new_class(
  "MyClass",
  properties = list(
    x = S7::class_numeric
  ),
  validator = function(self) {
    if (any(self@x < 0)) return("x must be non-negative")
    NULL  # Return NULL if valid
  }
)
```

### 4. Critical Rules

- **Never** use `library()` or `require()` in package functions
- **Always** use explicit namespacing: `stats::glm()`, `MASS::mvrnorm()`
- **Clean up** side effects with `on.exit()`
- **Test** error conditions for all validation

---

## S7 Object System Quick Guide

### Core Classes

**MediationData** (Simple: X → M → Y)
- Paths: `a_path`, `b_path`, `c_prime`
- Inference: `estimates`, `vcov`
- Metadata: `treatment`, `mediator`, `outcome`, `n`

**InteractionMediationData** (Simple with X × M: four-way decomposition)
- Paths plus `interaction` (θ₃); components `cde`, `int_ref`, `int_med`, `pie`; `m_star`
- E[M | X = 0] uses the mediator model's design-column means (factor dummies; case-weighted)

**SerialMediationData** (Serial: X → M1 → M2 → Y)
- Paths: `a_path`, `d_path` (vector), `b_path`, `c_prime`
- Flexible: scalar `d_path` for 2 mediators, vector for 3+
- Properties: `mediators` (names), `mediator_predictors` (list)
- `nie()` is the chain effect by default; `nie(type = "total")` and `te()`/`pm()` sum every path (skip paths stored as `a2`, `b1`, `d1_3`, ...)

**ParallelMediationData** (X → M_j → Y)
- `a_paths`, `b_paths`; NIE = Σ a_j b_j. lm/glm `@vcov` omits Cov(a_j, a_j')

**JointMediationData** (several mediators with X × M products)
- Joint NDE/NIE/CDE over the mediator block (VanderWeele & Vansteelandt 2014); stacked-OLS `@vcov`; `joint_effects()` for bootstrapping

**ClusterMediationData** (treatment assigned to clusters, 2-1-1)
- Paths `a_path`, `b_within`, `b_between`, `c_prime`; NIE = a × b_between, own a × b_within, spillover a × (b_between − b_within) (`decompose()`, labeled large-cluster approximation, D11 warning)
- `extract_mediation()` on `lmer` fits finds the mean/within/raw terms by value; `fit_mediation(engine = "lmer", cluster = )`; `se_type = "kr"` for Kenward-Roger t intervals; `bootstrap_mediation(cluster = )` for cluster resampling

**TwoLevelMediationData** (X, M, Y on level-1 units, two-level lavaan fit or native `fit_sem(cluster = )` fit, 1-1-1)
- Paths `a_within`, `b_within`, `c_prime_within` and the `_between` three; per level NIE = a × b, NDE = c', TE, PM; `nie(level = "within" | "between" | "contrast" | "both")`, contrast descriptive, not a test; the contrast is `NA` (constrained) only when both `a` and `b` are equated across levels, found by label, index, `==` row or the numeric zero-difference-and-variance check (never correlation; `.twolevel_pair_equal()`)
- Fixed slopes (not ab + sigma_ab), latent cluster means; `@vcov` is the joint 6 × 6 sub-block (cross-level covariance carried); within-only object (`medfit_between_unidentified`) when the treatment or mediator ICC < 0.01, the h1 (unrestricted) ICC on both routes (lavaan `lavInspect(fit, "icc")`; native EM, `R/sem-twolevel-h1.R`; routes can differ near the .01 and .05 cuts in about 2% of boundary-heavy datasets, `em.h1.args = list(tol = 1e-10, max_iter = 100000L)` tightens lavaan); refuses `standardized`, products, three-level, multigroup
- Native route (S4a, experimental, unreleased): `fit_sem(model, data, cluster = )` or `fit_mediation(engine = "sem", model = , cluster = )` fits observed variables with fixed slopes and `level:` blocks; `extract_mediation(<SEMFit>)` returns this class with provenance; an unset `fixed_x` resolves silently to `FALSE` (explicit `TRUE` errors, `medfit_error_twolevel_fixed_x`), `meanstructure = FALSE` errors; an inadmissible level-2 solution errors; `mbco_sem()` and `compare_lr()` refuse (`medfit_error_twolevel_unsupported`, #495); refusal table in `?"medfit-syntax"`; `se_type = "sandwich"` gives CR0 cluster-robust SEs (per-cluster scores after the fit in `R/sem-sandwich-twolevel.R`, observed-information bread, projected under linear constraints; matches lavaan `robust.huber.white`; weights, products, nonlinear constraints and `information = "expected"` still refuse; #499)
- Page `model-twolevel.qmd`, cookbook recipes 23 and 24; `twolevel_statistic()` (`R/twolevel-statistic.R`) builds the `bootstrap_mediation()` callback: the object for the parametric route, the lavaan fit plus roles for the cluster refit (`se`, `test`, `check.post` overridden only; inadmissible refits kept, so report the percentile interval, not the SD)

**TwoLevelParallelMediationData** (parallel mediators M_j in a two-level lavaan fit, experimental)
- Vector paths `a_within`, `b_within`, `a_between`, `b_between` (one entry per mediator), scalar `c_prime_within`/`c_prime_between`; NIE per level = Σ a_j b_j, `nie(type = "specific")` for one per mediator; `@vcov` carries Cov(a_j, a_j') from the joint fit; serial mediators are refused
- `twolevel_statistic()` builds its bootstrap callback too; page `model-twolevel.qmd` (several-mediator example), cookbook recipe 24

**BootstrapResult**
- Inference: `estimate`, `ci_lower`, `ci_upper`
- Distribution: `boot_estimates`
- Metadata: `method`, `n_boot`

### S7 Documentation Patterns

**Class constructors:**
```r
#' @param a_path Numeric scalar: effect of treatment on mediator
#' @return A MediationData S7 object
#' @export
MediationData <- S7::new_class(...)
```

**Methods:**
```r
#' @param x A MediationData object
#' @noRd  # CRITICAL: Don't use @export for S7 methods!
S7::method(print, MediationData) <- function(x, ...) { ... }
```

**Generics:**
```r
#' @param object Fitted model object
#' @param ... Additional arguments passed to methods
#' @export
extract_mediation <- S7::new_generic("extract_mediation", dispatch_args = "object")
```

### S7 Method Registration (REQUIRED)

In `R/zzz.R`:

```r
.onLoad <- function(libname, pkgname) {
  # 1. Register classes with S4 (BEFORE methods_register!)
  S7::S4_register(MediationData)
  S7::S4_register(SerialMediationData)
  S7::S4_register(BootstrapResult)

  # 2. Register methods
  S7::methods_register()

  # 3. Register Suggested package methods
  if (requireNamespace("lavaan", quietly = TRUE)) {
    tryCatch(.register_lavaan_method(), error = function(e) invisible(NULL))
  }
}
```

**Import full methods package:**
```r
#' @import methods
```

---

## Documentation Quick Guide

### LaTeX Equations by Context

| Context | File | Inline | Display |
|---------|------|--------|---------|
| Function docs | `.Rd` / roxygen2 | `\eqn{a \times b}{a * b}` | `\deqn{...}{...}` |
| Vignettes | `.qmd` | `$a \times b$` | `$$...$$` |

**Roxygen2 rules:**
- Two-argument form: `\eqn{latex}{ascii}` (LaTeX + fallback)
- No whitespace between command and arguments
- Avoid Unicode (θ, Σ) in .Rd files - use `\eqn{\theta}`, `\eqn{\Sigma}`

### Quarto Vignettes

**Chunk format (PREFERRED):**
````markdown
```{r}
#| label: my-chunk
#| eval: false
#| echo: true
x <- 1 + 1
```
````

**Not this:**
````markdown
```{r my-chunk, eval=FALSE, echo=TRUE}
x <- 1 + 1
```
````

**Key differences:**
- Hash-pipe (`#|`) for options
- Hyphens in labels: `my-chunk` not `my_chunk`
- Lowercase booleans: `true`/`false` not `TRUE`/`FALSE`

### Development checks

Before pushing to a `dev` PR, follow [local verification](scripts/README.md#local-verification).
Use Rforge via `python3.12 scripts/check-dev.py` with `--site` for rendered changes.
Run the local integration guard with `--local-risk` for these PRs. Keep the release checks for `main`.

**Verification tiers for `dev` PRs (decided 2026-12-16).** A PR to `dev` has no hosted checks, so the full suite is a
local choice, not a CI requirement. Pick the tier by change shape and name the tier that ran in the PR body:

- **Tier 1, every PR (about 5 to 8 minutes):** `python3.12 scripts/check-dev.py`; the hosted-mode suite
  `CI=true NOT_CRAN=true Rscript -e 'devtools::test()'` (everything except the local-only tier: 221 files, 14,463
  assertions, 213 s on 2026-12-16); and, with `NOT_CRAN=true`, the test files of the touched area, local-only ones
  included (filter by file prefix). The hosted-mode run deletes the snapshot files of tests it skips (`cluster-211.md`,
  `extract-joint.md` on 2026-12-16), so finish it with `git checkout -- tests/testthat/_snaps`.
- **Tier 2, the full local suite** (`sh scripts/check-local.sh --full-tests`, 25 to 33 minutes), required when a PR
  touches a file in `tests/sim/risk-files.txt` or `R/sem-*.R`; adds or changes a condition class, gate, structure or
  registry (`tests/sim/`, condition docs, the criteria CSV); changes `DESCRIPTION`, `NAMESPACE`, class definitions,
  shared test helpers, `tests/testthat.R` or `local-only-tests.txt`; changes the arity of a function that tests mock; or
  bundles several PRs.
- **Safety net:** run tier 2 on `dev` after about five merged tier-1 PRs (a starting count, not a measured one) and
  before a release candidate; a failure there is fixed by a PR that names the commit that introduced it.
- **Release:** the local full-run receipt for the release commit, run with `scripts/check-release-local.sh` (about 16 min: the suite without the
  local-only files runs at the same time as the local-only tier, each file once; `--reuse-from` writes a REUSED receipt after a docs-only
  change, see `scripts/README.md`).

Why: the hosted-mode suite is 14,463 of about 30,400 assertions in 3.5 of 25 to 33 minutes, the rest being the 62
local-only files. Six timed full runs on 2026-12-16 (2.7 hours in all) found nothing that tier 1 and review had not;
the full suite did catch real problems in #623, a PR that added an estimator, a gate and a condition family, which is
the tier 2 list above.

### pkgdown Configuration

**Initial setup:**
```r
usethis::use_pkgdown_github_pages()  # Creates gh-pages, workflow, config
```

**_pkgdown.yml essentials:**
- List ALL exported topics in `reference:`
- Use `starts_with()` for method patterns
- Enable MathJax: `template: math-rendering: mathjax`
- Local builds go to `docs/`; the site is published by the `pkgdown.yaml` workflow to `gh-pages`

**Vignette dependencies:**
- Add to DESCRIPTION `Suggests` OR
- Use `Config/Needs/website` for website-only deps

**Computationally expensive vignettes:**
```r
usethis::use_article("article-name")  # Not included in R CMD check
```

---

## Testing Strategy

### Coverage

- **Target**: >90% overall, 100% critical paths
- **Critical**: S7 classes, extraction, bootstrap
- **Policy integration**: PR #370 merged into `dev` as `c42e306e`; exact-head
  lint, pkgdown and risk-tier passed; merged feature branch/worktree cleaned up.
- **Hosted coverage**: PRs to `main` and pushes to `main`, unconditionally,
  including metadata-only release merges. No coverage on dev PRs or dev pushes.
  Run development checks locally using Rforge; retain independent numerical oracles.
  For lint, install the current source into an isolated library and verify fresh R
  resolves it before scanning; preserve dependency libraries and record source provenance.
  This coverage policy does not change other fast hosted checks.
- **Release-only cost**: keep the platform matrix and OpenBLAS gates deferred
  until release to `main`; this policy does not disable fast PR checks.

### Local-only tier (decided 2026-11-26, widened 2026-11-27)

The majority of the test time does not run on GitHub Actions or CRAN; it runs on the maintainer's machine. Testthat
files list themselves in `tests/testthat/local-only-tests.txt` and start with `skip_unless_local()`
(`helper-local-only.R`: `skip_on_cran()` plus `skip_on_ci()`); gates list their `gates.csv` id in
`tests/sim/gates-local-only.txt` and `run-gates.R` drops them unless `--local-only` is passed (the `gates (rest)` and
`gates (reliability)` check names do not change; `qc-monthly` passes `--local-only`, so the monthly OpenBLAS record
keeps them). `scripts/check-local-full.sh` runs the whole tier and writes
`planning/local-full-runs/RECEIPT-<date>-<sha>.md`. **A release requires a green local full-run receipt for the release
commit**, because hosted CI does not verify these items. Rule of thumb since 2026-11-27: a test file that takes more than
about 3 s in hosted mode (`CI=true NOT_CRAN=true`) on the maintainer's machine is local-only, apart from the cookbook,
troubleshooting and two-level docs guards, which stay on CI; a gate of 70 s or more is local-only. Result: hosted-mode
tests 775 s to 149 s (42 of 244 files local), CRAN-mode tests 53 s to 34 s, `gates (rest)` 1,132 s to 411 s. Plans and
lists: `planning/PLAN-local-only-tier-2026-11-26.md`, `planning/PLAN-ci-speed-2026-11-27.md`.

**Hosted smoke subset (decided 2026-11-27, #575).** Every hosted run and CRAN run executes only the 50 files that
`tests/testthat.R` selects with its `smoke` regex (plus, since #623, `test-sem-mlfamily-guards.R` (refusals before any fit, one small MLM `anova()` fit for D9 and, since #625, the degenerate-scaling fits: about 50 small fits, about 2.7 s hosted); the regex also selects the eight MLF, MLM, MLMV and MLMVS test files (each with its QA file), which skip at once as local-only) (classes, extraction, fitting, the optimizer core, bootstrap, effect
SEs, and the structural guards): about 35 s in the 2026-12-08 D9 QA measurement on the maintainer's machine (9 s at the 2026-11-27 decision), down from 140 s. The full suite runs only
locally (`scripts/check-local-full.sh`, whose receipt gates a release). `MEDFIT_TEST_FILTER=all` forces the full suite in
any environment; any other value is used as a file regex; a run that is neither CI nor CRAN is unchanged. A new test file
that guards structure (workflows, counts, API) belongs in the `smoke` regex; a heavy file needs no marker, because the
regex already leaves it out of hosted runs. Measured on dev (run 46071068028): every R-CMD-check leg 209 to 257 s;
coverage 439 s before the subset; pkgdown about 6 min, lint 3.5 min. Rule: a hosted check over 8 min on a release PR gets a
task in `planning/PLAN-ci-under-10min-2026-11-27.md`. The cookbook, troubleshooting and two-level docs guards now run only
locally. Plan: `planning/PLAN-ci-under-10min-2026-11-27.md`.

### Organization

```
tests/testthat/
├── helper-test-data.R, helper-joint.R   # Test data generators, joint oracles
├── test-classes*.R, test-validators.R   # S7 validation
├── test-extract-*.R                     # lm/glm, lavaan, serial, parallel, interaction, joint
├── test-twolevel-*.R, helper-twolevel*.R, test-twolevel-docs.R   # two-level: class, extraction, degenerate cases, effects, SEs, likelihood oracle O8; docs guard (page chunks, quoted conditions, recipes 23 and 24)
├── test-twolevel-native-*.R, helper-twolevel-native.R   # native two-level (S4a): likelihood against O8, gradient, fit, extraction (each with a `-qa` oracle file), refusals, docs guard
├── test-cluster-211.R, test-cluster-boot.R, test-cluster-harness.R, helper-cluster.R   # cluster mediation: guards, oracles, KR, fit engine, cluster bootstrap, harness
├── test-refcard-coverage.R, test-cookbook-consistency.R   # refcard names every export and class; cookbook recipes, links and cluster data match methods.qmd
├── test-docs-release.R                  # release-docs gates (ADR-docs-release-pipeline): NEWS heading and stale wording, version claims, What's new, CITATION, status lines, FIML caveat, model-page template, navbar size, CSS contrast, exports documented; planted defect per gate
├── test-model-pages*.R, test-guide-*.R   # every model page is on the landing page, index and menu; links and cookbook anchors resolve; each error message the pages and guides quote is triggered, and Suggests-dependent cases skip when the package is absent
├── test-lavaan-comparison.R             # the lavaan comparison article's feature table: each row's status is probed live against lavaan
├── test-effect-se.R, test-confint-paths.R, test-methods-*.R   # SEs, confint, tidy
├── test-serial-total-effect.R           # te() over every path
├── test-fit-*.R                         # glm, regmedint, m_star, native (test-fit-sem.R)
├── test-sem-*.R, helper-sem.R           # native SEM engine: parser, model, optimizer, constraints, SEs, weights, MBCO, methods, probmed gate, product term (`test-sem-product-*.R`: token, table, materialize, rules, mean, modeltest, extract; `test-four-way-oracle-*.R` with `helper-four-way-oracle.R`; the evidence contract: `test-sem-outcomes`, `-literal-certificates`, `-branch-map`, `-post-fit` (+ `-qa`), `-mbco-root` (+ `-qa`), `test-compare-lr-retained-null`)
├── test-native-identities.R             # hand identities the native docs teach (delta SE, MBCO, trace information, product, four-way)
├── test-native-defaults*.R, helper-native-defaults.R   # default-change warning, 0.15 option, lenient subset; oracle gate (tests/sim/native-defaults-oracle.R)
├── test-bootstrap*.R                    # Bootstrap methods
└── test-mediation-demo.R                # bundled data known answers
```

Verify numeric claims against an independent oracle (lavaan `:=`, `lm(Y ~ X + C)`
for the total effect, a hand calculation, or a nonparametric bootstrap) and plant a
defect the test must catch; the SE tests use this pattern throughout.

### Optimizer quality control (new model classes)

A change that alters the objective, the parameter vector, the constraint set, the bounds or the solver path
(base and proposed `tests/sim/risk-files.txt`, including both rename sides) is high-risk outside same-repository dev to main: its PR body carries the seven-item admission checklist, each item ticked or
`n/a: <reason>` (the `risk-tier` workflow checks it): independent oracle, reliability cell, planted defect,
metamorphic invariance, fault injection, registration (`gates.csv` row with `oracle` and `mutants`, a row in
`tests/sim/structures.csv`), platform run on the OpenBLAS runner. Every new structure needs at least an oracle, a
reliability cell and a planted defect; `test-gate-coverage.R` fails when a gate row is not real or a structure has no
gate. The `qc-monthly` workflow records one history row a month on the `qc-results` branch and opens an issue on a
failing gate or a changed environment. QC reads only the results the driver validated for that simulation run.
A gate that crashes before writing keeps its FAIL verdict and leaves the metric blank. A fresh file can supply
diagnostics even when the gate fails. Decisions live in `planning/specs/ADR-*.md`; each carries a `decisions:` list
in its front matter (`test-adr-front-matter.R`). Plan and ledger: `planning/specs/BRAINSTORM-optimizer-quality-control-2026-10-23.md`.
Numerical conventions (log scale, floors, accumulators, overflow, RNG streams, tolerances, BLAS flavors, fixture pins):
`planning/specs/ADR-numerical-conventions-2026-12.md` (N-1 to N-11); cite the id where a spec sets a threshold.

### What to Test

1. **S7 validation** - Type checking, validators, edge cases
2. **Extraction** - Accuracy, consistency, model types
3. **Fitting** - Valid output, formula parsing, convergence
4. **Bootstrap** - Reproducibility, CI coverage (~95%), parallel vs sequential
5. **Edge cases** - Small n, non-convergence, singular matrices, missing data

---

## Code Architecture

### Function Hierarchy

**User-facing:**
1. `fit_mediation()` - Fit models with formula interface
2. `extract_mediation()` - Extract from fitted models
3. `bootstrap_mediation()` - Bootstrap inference

**Internal:**
- `.fit_mediation_glm()` - GLM engine
- `.bootstrap_parametric()` - Parametric bootstrap
- `.bootstrap_nonparametric()` - Nonparametric bootstrap
- `.bootstrap_plugin()` - Plugin estimator

### Model Extraction Pattern

All `extract_mediation()` methods:
1. Validate inputs (variable names exist; unsupported products error)
2. Extract parameters (a, b, c'; plus d, skip paths, θ₃ as the structure needs)
3. Extract covariance matrix, with alias rows (`a`, `b`, `c_prime`, `d1`, ...)
4. Extract residual variances (if Gaussian)
5. Get data (if available); store covariate means on `@data` when effects need them
6. Create the S7 object for the structure (see `?extract_mediation`)
7. Return

Effect SEs (`tidy()`, `confint()`, `summary()`) all go through one gradient
builder per class in `R/effect-se.R`; path SEs through `.path_se()` (alias rows
first, error instead of guessing).

### Bootstrap Methods

| Method | Samples from | Speed | Use case |
|--------|-------------|-------|----------|
| Parametric | N(θ̂, Σ̂) | Fast | Default, assumes normality |
| Nonparametric | Resample data, refit | Slow | Robust, no normality needed |
| Plugin | Point estimate only | Fastest | Quick checks, no CI |

**Parallel processing:**
- Uses `parallel::mclapply()` (Unix)
- Auto-detects cores
- Set seed for reproducibility

### Native SEM constraint pipeline (`R/sem-constraints.R`, `R/sem-optim.R`)

Linear `==`, `<`, `>` constraints become unit-length rows `a'theta + b` (`.sem_constraint_rows()`); the
solver (nloptr SLSQP) gets constant Jacobians in natural units `x = theta / u`; every solution passes the
acceptance gate (status, constraint residual, Newton decrement on the active null space) with **all** rows.
Redundancy rule: SLSQP stops on a rank-deficient active Jacobian (LICQ fails), so the solver is handed an
independent subset of the equality rows (`.sem_independent_rows()`, #122), and the gate still checks every
row, so contradictory sets error. An inequality row in the span of the equality rows (residual below 1e-12) has a
constant value on the equality set; when it is satisfied it is active everywhere, the same degeneracy, so
`.sem_drop_implied_ineq()` (T6) drops it from the solver's rows and the gate still checks it. A violated implied row
is kept and left to the gate (no up-front error: near-dependence is not proof of infeasibility). Background and evidence:
`planning/specs/RESEARCH-redundant-constraints-2026-10-11.md`.

Nonlinear rows (`cp == a*b`, `a*b > k`, sums of products): `.sem_nl_rows()` builds closures over validated call trees
(guarded evaluator `.sem_expr_value`), values and Jacobians by central differences recomputed at every point, `cons$nl`
(equalities) and `cons$nli` (inequalities as `c <= 0`); the active set orders linear equalities, nonlinear equalities,
linear then nonlinear inequalities, and the Jacobian for the gate and the covariance projection `Z (Z' I Z)^-1 Z'` is
evaluated at the solution, not the start. The gate uses the Lagrangian Hessian (`.sem_lagrangian_hessian()`); with a
nonlinear row every start is tried and the best accepted one kept (spread warning when optima differ). A product of
labels set to zero is solved exactly by `.sem_fit_branches()` (one linear fit per factor, up to 64, clean start each).
`.sem_polish()` takes Newton steps on the KKT system of the active set after SLSQP is accepted (SLSQP stops about
3e-5 short along a flat tangent) and keeps the polished point only if the gate accepts it again. Evidence:
`tests/sim/sem-nonlinear-gate.R` (240 runs, `MUTANT=` switches) and `tests/sim/sem-mbco-k-size.R`.

### Native mean structure (`R/sem-ml.R`, `R/sem-fit.R`, `R/sem-optim.R`, `R/sem-constraints.R`)

Any `~1` row (also `y ~ 1 + x`) turns `ram$has_mean` on and frees every unwritten observed intercept (lavaan parity);
`y ~ 0*1` is a restriction (df + 1), a free latent `~1` errors, `meanstructure` is tri-state. The mean term is additive
in F, the information and the sandwich scores (no cross block). Scale rule (G9): the information, its inverse and the
gates work in centered coordinates `phi` (`.sem_center_map()`, `theta = T (phi + c0)`, Hessian by directional finite
differences, `V = T V_phi T'`); a fit whose intercepts are all free and absent from constraints, bounds and starts
runs on mean-centered data and maps back (`.sem_shift_ok()`). Intercept constraints keep the plain solver coordinates
with a centered gate: checked to mean/sd 1e3, not 1e5. `anova()` treats a covariance-only fit as having free implicit
intercepts (`.sem_anova_table()`). Four-way on a `SEMFit` needs the `:` product (below); a product turns the mean structure on. Gates:
`tests/sim/sem-mean-constrained-gate.R` (`MUTANT=badshift|nocenter`), the OLS oracle in `test-sem-mean-*.R`.

### Native product term and four-way (`R/sem-parse.R`, `R/sem-model.R`, `R/sem-fit.R`, `R/sem-anova.R`, `R/extract-sem.R`)

`x:m` on a regression's right side is an observed exogenous column `x * m`, built by `.sem_materialize_products()` after
listwise deletion; `.sem_product_name(a, b)` (C-locale sort, `m:x` for `x`, `m`) is the one name every consumer uses. A
product turns the mean structure on (`meanstructure = FALSE` errors). Supported class (`.sem_check_product_parsed()`,
`.sem_check_product_completed()`): recursive, rule 8 (no factor that is the target or a descendant), no outcome residual
covariance (the auto-added pure-outcome one is fixed at 0 with one note, GRILL H6), no shared, fixed, bounded or constrained
coefficient, free unshared intercepts; each rejection message is tabulated in `?"medfit-syntax"` and the native model
page. `.sem_product_modeltest()` marks the global test invalid when a product factor is a regression target or the exogenous
block is restricted: `glance()` chi-square/df/p are `NA` with a note, `anova()` and `mbco_sem()` refuse
(`.sem_check_modeltest()`), `information = "expected"` is refused for an endogenous factor; `.sem_chisq()` is the raw statistic (`glance()` reads it for valid fits, the gates read it when the verdict is `NA`).
`extract_mediation(<SEMFit>)` returns `InteractionMediationData` when the outcome equation carries the
treatment-by-mediator product (names carry the canonical `m:x`); another product on the treatment or mediator is refused.
Every product refusal is a classed condition: `.product_condition()` (`R/utils.R`) adds the parent `medfit_error_product` to a specific `medfit_error_product_*` class (`medfit_warning_product_modeltest` for the NA test); `.product_reraise()` keeps the classes when a parse or refit error is re-raised. Messages and numbers unchanged; the class tables are pinned by `test-product-conditions.R`.
Plan and evidence: `planning/specs/PLAN-native-four-way-2026-10-12.md`.

---

## Ecosystem Coordination

### Central Planning

Location: `~/projects/r-packages/mediation-planning/` (start at `PROJECT-HUB.md`). medfit's
`planning/ECOSYSTEM-COORDINATION.md` is a separate 2025-12 brainstorm snapshot, not a copy.

| Document | Purpose |
|----------|---------|
| `docs/ECOSYSTEM-COORDINATION.md` | Version matrix, change propagation, releases |
| `docs/MONTHLY-CHECKLIST.md` | Health checks |

### Change Propagation

When changes affect dependent packages:
- Run `tests/testthat/test-dependents-contract.R` and update its table when changing class properties or exports.
1. **Document** - Update NEWS.md with ecosystem notes
2. **Test** - `revdepcheck::revdep_check()`
3. **Notify** - Create issue with 2-month notice for breaking changes
4. **Coordinate** - Schedule updates before release

### Breaking Changes

1. GitHub issue with `[BREAKING]` prefix
2. 2-month deprecation period minimum
3. Use `lifecycle::deprecate_warn()`
4. Document migration path
5. Update ECOSYSTEM-COORDINATION.md

**Exemption — correctness fixes:** a change that replaces a wrong result with the right one
(e.g. #81 serial `te()`/`pm()`, #82 `confint()` path rows) skips the deprecation period: there is
no behavior worth preserving. Ship it with a NEWS behavior-change note and at least a minor
version bump, and check dependents' usage first (decided 2026-09-24,
`planning/specs/GRILL-0.5.0-release-2026-09-24.md`).

**Exemption — experimental APIs:** an API labeled experimental (the two-level adapter: `TwoLevelMediationData`,
`twolevel_statistic()`, `nie(level = )`) may change without the deprecation period; the label appears in the Rd
pages and NEWS (decided 2026-11-11, `planning/DECISIONS-0.17.0-release-grill-2026-11-11.md`).

---

## Common Pitfalls

1. **Variable name mismatches** - Ensure treatment/mediator match model
2. **Ignoring convergence warnings** - Check `converged` property
3. **Using plugin for inference** - Always bootstrap for CIs
4. **Skipping validation** - Use checkmate everywhere
5. **Breaking compatibility** - Coordinate with ecosystem
6. **Suppressing errors without understanding** - Research first, fix properly

---

## Important Implementation Details

### Extensible Mediation Architecture

**Design principle**: Separate classes for separate structures.

| Class | Structure | Indirect effect |
|---|---|---|
| `MediationData` | X → M → Y | a × b |
| `InteractionMediationData` | X → M → Y with X × M | INTmed + PIE (VanderWeele 2014 four-way) |
| `SerialMediationData` | X → M1 → … → Mk → Y | chain a × d × … × b; total over every path via `nie(type = "total")` |
| `ParallelMediationData` | X → M_j → Y | Σ a_j b_j |
| `JointMediationData` | several mediators with X × M products | joint NIE over the block |
| `TwoLevelMediationData` | X → M → Y on level-1 units, two-level lavaan or native fit | a_w × b_w within, a_b × b_b between (contrast descriptive) |
| `ClusterMediationData` | cluster-level X → M → Y with mixed models | a × b_between (own a × b_within, spillover the rest) |

**Why separate classes?** Clean separation, no over-engineering, extend without
breaking existing code, type safety via S7 validators.

### Engines

| Engine | Package | Method | Status |
|--------|---------|--------|--------|
| `"glm"` | (internal) | fit, then `extract_mediation()` | ✓ |
| `"regmedint"` | regmedint (Suggests) | VanderWeele closed-form | ✓ (no weights/sandwich) |
| `"lmer"` | lme4, pbkrtest (Suggests) | mixed models for cluster-level treatment; `cluster =`, `se_type = "kr"` | ✓ (no weights/sandwich/families) |
| `"sem"` (alias `"native"`) | (internal) | the sem engine: maximum-likelihood SEM from model syntax (`model = `, one mediator through `fit_mediation()`; serial and parallel through `fit_sem()` then `extract_mediation()`); latent mediators, linear and nonlinear constraints, `weights`/`se_type = "sandwich"`; `estimator = "MLR"`, `"MLF"`, `"MLM"`, `"MLMV"` and `"MLMVS"` (lavaan's ML-family tests); `anova()`, `tidy()`/`glance()`; `mbco_sem()` (k paths) | ✓ (observed intercepts and means, `meanstructure =`, the `:` product term with four-way through `extract_mediation()` in a supported class; no latent means, no latent products; two-level observed-variable fits with `cluster =`, experimental) |
| `"gformula"`, `"ipw"` | CMAverse | G-computation, IPW | Planned |
| `"tmle"` | tmle3 | Targeted learning | Future |

---

## Troubleshooting

### S7 "Class has not been registered with S4"

**Fix:**
1. Call `S7::S4_register(ClassName)` in `.onLoad()`
2. Call `S4_register()` BEFORE `methods_register()`
3. Import full methods: `@import methods`

### S7 "Overwriting method" Messages

During `devtools::load_all()`:
- **Known development-time issue** (GitHub #474)
- Does NOT affect installed packages
- Do NOT suppress with `suppressMessages()`

### lavaan Extraction Failures

**Parameter label conflicts:**
- When model uses `M ~ a*X`, parameter already named "a"
- Check `names(lavaan::coef(fit))` before adding aliases

**Data type issues:**
- `lavaan::lavInspect(object, "data")` may return matrix
- Convert to data.frame or return NULL

### Bootstrap Not Reproducible

- Set seed before calling
- For parallel: set seed before parallel call
- Verify same `n_boot`

### R File Loading Order

- S7 generics MUST load before methods
- Use prefixes: `aaa-imports.R`, `aab-generics.R`
- Methods in `extract-*.R` need `aab-generics.R` first

---

## Agent Harness

**Goal:** run plan-task work (a task from `planning/PLAN-*.md`, or a native-engine fix) through one repeatable
pipeline: implement test-first in a feature worktree, verify against an independent oracle with planted defects, pass
the risk tier and lint, sync the docs, open the PR to `dev`.

**Entry point (advisory):** for plan-task work, a native-engine fix, or a re-run of one, invoke the
`medfit-orchestrator` skill first. Questions, explanations, status checks, one-line edits and release work do not go
through it. The directive stays advisory because the harness is for plan-task work: a hard gate would fire on
questions and one-line edits, which the orchestrator's Phase 0 answers directly (decided 2026-12-06).

Agents are in `.claude/agents/` (`medfit-implementer`, `medfit-oracle-qa`, `medfit-gates`, `medfit-docs`); skills in
`.claude/skills/` (`medfit-orchestrator`, `medfit-oracle-check`, `medfit-risk-tier`). Task state lives in the plan
file; GitHub Issues are only linked from PRs. Agents' reports go to `_agents_workspace/` (git- and Rbuild-ignored).
Each report ends with `Source: <git sha>` before its `Verdict:` line; the orchestrator refuses a stale one.
Claude Code runs the four operational roles on Sonnet High. The orchestrator routes decisions about
math, statistics, architecture and planning separately to Opus. Keep the role frontmatter and
`scripts/harness_parity.py` synchronized. Verify effective model and effort in the provider record.
The Claude Code orchestrator pushes the feature branch it created and opens the PR to `dev` after every required report
passes and a leak scan of the diff and PR body is clean (the 2026-11-22 standing authorization). Both runtimes require
independent review, green checks and a merge guarded by `--match-head-commit` on the reviewed SHA.
Manual mode requires explicit merge approval. User-selected `auto` skips the merge prompt only for
this run's own same-repository non-release feature PR to dev. Both runtimes use the same Phase 5 live
guard and post-merge checks. Missing evidence blocks both modes. Codex still requires app approval
per push and permission to open a PR. This supersedes the December 9 standing merge exception.

**Source of truth for the Codex copy (decided 2026-12-06).** `.agents/skills/` is the Codex copy of the skills. Its
orchestrator must match `.claude/skills/medfit-orchestrator/SKILL.md` on the phases, the verdict and `Source:` contract
(including "Source revision" and the Phase 5 check) and the gate rules. The shared merge rule applies to both. The lint job runs
`python3 scripts/harness_parity.py` to compare common text and check description, launch, placement,
roles, authority, push and examples against `scripts/harness-pins.json`. Review each changed block
before updating its SHA-256. Keep the two tool registries aligned. Test host typed roles and fallback
with the same inputs and stage contract.

| Date | Change | Target | Reason |
|---|---|---|---|
| 2026-10-24 | Initial harness: 4 agents, 3 skills, tools registry (#318, `1729c004`) | `.claude/agents/`, `.claude/skills/` | Make the 0.14.0 plan-task pipeline (implement, oracle QA, gates, docs) repeatable |
| 2026-10-25 | Close fail-open paths, add the Codex copy (#335, `9c896ee0`) | `.claude/skills/`, `.agents/skills/` | Every stage required (fail closed), a scoped commit per stage and a clean-tree check before push, and a Codex copy with role files embedded in its stage prompts |
| 2026-10-25 | One full suite per task, QA flags in one batch (#337, `08cb2d48`) | `.claude/skills/medfit-orchestrator/`, `.claude/agents/medfit-gates.md`, `.agents/skills/medfit-orchestrator/` | `pre-docs` and `final` gates modes, so a task with a docs stage no longer ran the full suite twice |
| 2026-10-25 | D4 gates note (#340, `9599608d`) | `.claude/agents/medfit-gates.md` | Format of an `n/a` checklist item, and `risk_check()` run on the exact PR body before finishing |
| 2026-11-09 | Final PASS requires the package checks (#391, `dee8f0da`) | `.claude/agents/medfit-gates.md` | A `final` PASS needs `scripts/check-local.sh` and `R CMD check --as-cran` on the built tarball, each judged against the dev baseline |
| 2026-11-23 | Local verification (#519, `66f51919`) | `.claude/agents/medfit-gates.md`, `.claude/skills/medfit-risk-tier/`, `.agents/skills/medfit-risk-tier/` | Full suite through `scripts/check-local.sh --full-tests` with receipt rules, instead of an inline `Rscript` command |
| 2026-12-06 | Bind stage reports to a source revision (#620, `9f1a17b2`) | `.claude/agents/`, `.claude/skills/medfit-orchestrator/` | A partial rerun could leave a stale PASS that Phase 5 consumed |
| 2026-12-06 | Entry-point routing: qualify two colliding skill triggers (#618, `0d853e94`) | `description:` of `medfit-orchestrator` and `medfit-oracle-check` | Entry prompts read against the three skill descriptions showed two phrases that could reach two skills |
| 2026-12-06 | Re-confirm the tools registry and referenced paths (#619, `63ef5da9`) | `.claude/skills/medfit-orchestrator/references/tools.md`, `.agents/skills/medfit-orchestrator/references/tools.md` | The registry was dated 2026-10-24 and its paths had not been re-resolved |
| 2026-12-06 | Standing push authorization for the Claude Code orchestrator, `.agents/` brought into step, this table and the source-of-truth policy (#621, `65d5be05`) | `.claude/skills/medfit-orchestrator/`, `.agents/skills/medfit-orchestrator/`, `CLAUDE.md` | Phase 5 asked before every push against the 2026-11-22 preference; the Codex copy had drifted; five harness commits had no row |
| 2026-12-09 | Standing merge authorization: adversarial review, then squash-merge of the orchestrator's own PR to `dev` on green checks (both copies, same text) | `.claude/skills/medfit-orchestrator/`, `.agents/skills/medfit-orchestrator/`, `CLAUDE.md` | The maintainer authorized the orchestrator to open and merge its PRs; Phase 5 step 3 asked before every merge |
| 2026-12-13 | Supersede shared merge permission | Both orchestrators and CLAUDE.md | Codex requires explicit approval per integration. Both guard the reviewed head. |
| 2026-12-13 | H1 and task-scoped auto mode | Both orchestrators, scripts/integration_guard.py | User-selected auto removes only the eligible merge prompt. Manual stays explicit. |
| 2026-12-17 | Gates `final` picks tier 1 or 2 from the diff (#701) | `.claude/agents/medfit-gates.md`, both orchestrators, both risk-tier skills, `scripts/README.md` | The `final` mode ran the full suite regardless of the 2026-12-16 tier table in `CLAUDE.md` |

---

## Additional Resources

### Planning Documents

**Package:** `planning/medfit-roadmap.md`
**FIML (2026-11-11):** bounded inference (#379) and the covariate, parallel and serial fitting slices (#383 to #392) are merged into dev; statistical admission, studies, release and CRAN stay unauthorized. Contract: `planning/DECISION-FI-B0-existing-model-inference-2026-10-31.md`; the roadmap's current board owns the queue.

**Release plan:** [GitHub 0.24.0](planning/releases/0.24.0/release-notes.md) is published (tag `v0.24.0` at `c4bb3654`, 2026-12-18; the
previous release is 0.23.1). CRAN and PR #635 stay on hold. See `planning/TODOS.md` for open work.

**Harness pilot:** Parked at 7/10 in `planning/PROPOSAL-harness-evidence-2026-12-13.md`. Resume only on maintainer request. Keep manual checks in both runtimes.
**Historical plan record (2026-11-24 snapshot; none of it is an active plan pointer):** `planning/PLAN-lavaan-parity-0.21.0-2026-11-24.md` (lavaan parity for 0.21.0: P1a MLR (#542) and P2(c) product conditions (#540) are done and shipped in 0.21.0 (tag `v0.21.0`); 0.22.0 then closed P2(b) by retaining the `NA` global test for product models with an endogenous factor (population argument in the plan; a replacement test is optional future research) and deferred the P3 two-level refusal lifts, so the plan holds no open implementation task; supersedes the 2026-11-17 plan's release grouping). Previous plan: `planning/PLAN-multilevel-remainder-2026-11-18.md` (multilevel remainder: U1, U3, U2, S4; no release until T6/U4). S4a (native two-level core, `planning/PLAN-S4a-native-twolevel-core-2026-11-18.md`) is done (#489, #491-#493, #495); IG2 cluster-robust SEs is done (#499, `planning/specs/SCOPE-IG2-cluster-robust-se-2026-11-19.md`); IG3 two-level tests are done (T-A #501, T-B #502, `planning/specs/SCOPE-IG3-twolevel-tests-2026-11-19.md`). The release gate (few-clusters T8, #520) is met and the 0.20.0 release is in prep (R1 done on `feature/release-0.20.0`, no tag yet; T7 dropped, M2); S4b is next cycle (the plan's "Release gate" section). Parallel: `planning/PLAN-lavaan-parity-2026-11-17.md` (lavaan parity, T0-T6; nothing implemented yet).
**Latest FIML plan:** `planning/PLAN-FIML-bounded-inference-implementation-2026-11-01.md` (merged into dev via PR #379, `0bd99134`; statistical admission deferred). Completed: `planning/PLAN-0.16.0-GitHub-release-2026-10-30.md` (v0.16.0 published at c37c7ee8; main CI/tagged install/live site verified, release branches/worktrees cleaned; CRAN hold). Historical previous snapshots: Completed locally: `planning/PLAN-FIML-docs-audit-2026-10-30.md` (docs and final gates PASS at d29421a5; 10 HTML artifacts content/link inspected, 1,785 tests/9,796 passed assertions, lint clean, built check OK; no runtime changes, push or PR; main-only coverage unchanged). Previous: Completed: `planning/PLAN-FIML-native-guide-fixture-2026-10-30.md` (PR #371 squash-merged into dev as `04b7ac8c`; exact reviewed head `a1f03ddf` passed lint/pkgdown/risk-tier, merged tree identical; docs/local gates/user visual PASS; local and remote feature branch/worktree absent, 423 evidence files archived and hash-verified; metadata reconciliation local only; main-only coverage unchanged). Completed: the Chapter 8 plan archived in the private medfit-book repository (Chapter 8 merged into dev via PR #368, `e2f028f9`; six exact-head fast checks PASS; local numerical/docs/render/USER-visual gates PASS; feature branch/worktree removed, 805 evidence files archived and verified; duplicate post-merge coverage run 41155534928 cancelled at user request; reviewed PR coverage and Codecov PASS; no release/main merge/expensive CI). `planning/PLAN-FIML-regression-oracles-2026-10-30.md` (regression oracles and minibook support clarification merged via PR #367, `fb879fac`; post-merge coverage run 41147354533 and Codecov PASS; merged branch/worktree removed with 200 evidence files archived and verified). `planning/PLAN-FIML-bounded-integration-2026-10-29.md` (bounded FIML merged into dev via PR #364, `a894e45e`; post-merge fast coverage and Codecov PASS; included in planned 0.16 (unreleased; see `planning/SCOPE-0.16-FIML-2026-10-30.md`); 23,086 local evidence entries archived and verified; merged branch/worktree removed). `planning/PLAN-360-boundary-regression-2026-10-29.md` (issue #360 boundary regression; local implementation, independent QA and gates PASS; PR #363 to dev, namespace lint repair awaiting hosted CI). `planning/PLAN-357-first-milestone-2026-10-29.md` (issue #357 reduced milestone; merged into dev via PR #361, `446cf12d`; post-merge coverage PASS, cleanup verified); `planning/PLAN-d4-covariance-correction-2026-10-28.md` (merged into dev via PR #358, `b9af937a`). Previous: `planning/PLAN-0.15.0-native-defaults-flip-2026-10-26.md` (released); `planning/PLAN-missingmed-evidence-D1-D4-2026-10-24.md` (P0-P4 merged; Checkpoint 2 recorded in `.STATUS`). Keep plans under `planning/`; `tasks/plan.md` and `tasks/todo.md` are the closed `fixed_x` plan.
**Content of 0.17.0 (2026-11-11):** the lavaan two-level (1-1-1) adapter and its hardening (#412), the contrast rule (#415: the contrast is `NA` only when both a and b are equated across levels), the multilevel literature review (#413, `planning/specs/LIT-multilevel-sem-gaps-2026-11-11.md`; S4 and S5 stay NO-GO), CI on ubuntu-24.04 (#411) and a 35-minute lint timeout (#414). These shipped in 0.17.0 (see below); per-PR detail in `.STATUS`.
**0.17.0 released (2026-11-12, GitHub-only; CRAN hold):** tag `v0.17.0` at `6b9a943c` (the `dev` to `main` merge), GitHub release published, tagged install verified, site shows 0.17.0, `main` back-merged into `dev` (#433). Checklist `planning/PLAN-0.17.0-release-checklist-2026-11-11.md`, decisions `planning/DECISIONS-0.17.0-release-grill-2026-11-11.md`, open gaps `planning/PLAN-multilevel-implementation-gaps-2026-11-11.md`. FIML ships labeled numerically verified, not statistically admitted; the two-level API is experimental.
**Book (2026-11-10):** the ten-chapter Quarto book "The medfit engines and model classes" lives in its own private repository (`Data-Wise/medfit-book`, history kept), not in this tree and not on the package website; `book/` and its CI render were dropped. Its identities stay tested in `tests/testthat/test-native-identities.R`; its install recipe is `scripts/setup.R` there (medfit from `dev`).
**Ecosystem:** `~/projects/r-packages/mediation-planning/docs/ECOSYSTEM-COORDINATION.md`

### Related Packages

| Package | Repository | Purpose |
|---------|-----------|---------|
| probmed | github.com/data-wise/probmed | Probabilistic effect size (P_med) |
| RMediation | github.com/data-wise/rmediation | CIs (DOP, MBCO) |
| medrobust | github.com/data-wise/medrobust | Sensitivity analysis |
| medsim | github.com/data-wise/medsim | Simulation infrastructure |

---

**Last Updated**: 2026-12-15
**Maintained by**: medfit development team

**Current status:** GitHub 0.24.1 is published (documentation only) and dev is 0.24.1.9000. 0.24.0 made a drawing
bootstrap statistic reproducible for any `ncores`, adds bootstrap diagnostics, refuses `anova()`/`AIC()`/`BIC()` of native
two-level fits, fixes six two-level and cluster-bootstrap defects and corrects the documentation site. Numerical-conventions
ADR checks C1, C3, C4, C6 and C7 are merged (`planning/PLAN-numerical-conventions-checks-2026-12-15.md`). See the
[current board](planning/medfit-roadmap.md#current-board) for QC reporting
and statistical decisions. CRAN remains on hold.

**Historical status:** 2026-12-11: dev is 0.22.2.9000; D1 (the scaled statistic with a partial `fixed_x` subset) is done on `feature/mlr-partial-fixed-x`, not yet merged or released: released `"MLR"` (0.21.0 to 0.22.2) had a wrong scaled statistic there, now equal to lavaan's recast model; `"MLM"`, `"MLMV"` and `"MLMVS"` run a recursive observed-variable partial subset; the release is 0.23.0, GitHub-only first (NEWS Behavior change; plan `planning/PLAN-partial-rows-in-scope-parity-2026-12-07.md`). Before that, 2026-12-01: dev was 0.22.2.9000 after the GitHub release of v0.22.2 at 8473a63f (#597; test-only fix for the macOS locale ERROR, #595; checklist `planning/PLAN-0.22.2-cran-release-checklist-2026-11-30.md`). The CRAN upload is the maintainer's, from the detached tag, after win-builder. Before that, dev was 0.22.1.9000 after the GitHub release of v0.22.1 at 0eb6f0e7 (#592). K2 reader sessions are pending. CRAN accepted 0.21.3 (published 2026-11-28); later releases are GitHub-only. Previous status, 2026-11-29: dev is 0.22.0.9000 after the GitHub release of v0.22.0 at e419c1f7 (#587). The existing native two-level variance default is retained. Previous status, 2026-11-27: dev is **0.21.3.9000** after **0.21.3 released** (tag `v0.21.3` at `1570f220`, release PR #571, GitHub-only; CRAN's pretest had rejected 0.21.2 for a Windows check time of 11 min against 10 min, so 33 more test files skip on CRAN; CRAN upload is the maintainer's, from the detached tag, after win-builder; checklist `planning/PLAN-0.21.3-release-checklist-2026-11-27.md`). Before that, 2026-11-26: dev was **0.21.2.9000** after **0.21.2 released** (tag `v0.21.2` at `28e809c6`, release PR #566, GitHub-only; fixes CRAN pretest notes and the S7 issue on 0.3.2; CRAN upload is the maintainer's, from the detached tag; checklist `planning/PLAN-0.21.2-release-checklist-2026-11-26.md`). Before that: Before that, dev was **0.21.1.9000** after **0.21.1 released** (tag `v0.21.1` at `0bca3ee5`, release PR #556, GitHub-only; CRAN-ready tests, no R changes since v0.21.0; CRAN upload pending (a 0.21.1.9000 upload was withdrawn; resubmit from the tag, checklist R10); checklist `planning/PLAN-0.21.1-release-checklist-2026-11-26.md`); back-merge done. Before that, **0.21.0 released** (tag `v0.21.0` at `cc84770c`, release PR #545, GitHub-only; CRAN hold); dev is 0.21.0.9000 (back-merge). Before that, 2026-11-25: 0.21.0 release prep (checklist `planning/PLAN-0.21.0-release-checklist-2026-11-25.md`, decisions `planning/DECISIONS-0.21.0-release-2026-11-25.md`); 0.21.0 holds P1a (`estimator = "MLR"` with the Yuan-Bentler scaled chi-square, #542) and P2(c) (classed product refusals, #540); released as v0.21.0. 2026-11-24: **0.20.0 released** (tag `v0.20.0` at `4739e8e7`, release PR #526, GitHub-only; CRAN hold); dev is 0.20.0.9000. Before that, 2026-11-23: 0.20.0 release prep on `feature/release-0.20.0` (from dev `30a616bf`; checklist `planning/PLAN-0.20.0-release-checklist-2026-11-21.md`, decisions `planning/DECISIONS-0.20.0-release-grill-2026-11-23.md`); 2026-11-22: dev is **0.19.0.9000**; branch `feature/twolevel-icc-h1` (not pushed) reads the h1 ICC for the two-level within-only rule; 2026-11-19: dev is **0.19.0.9000**; S4a native two-level fit merged into dev, experimental and unreleased: likelihood (#489), gradient (#491), fit (#492), admissibility, extraction and `glance()` (#493), refusal for `mbco_sem()`/`compare_lr()` (#495); T5 cell 1001 recorded (#490); sem-engine wording in messages (#496) and in `fit_mediation(engine = "sem")` argument errors (#497); IG2/IG3 scope notes (#494); 2026-11-18: dev is **0.19.0.9000**; multilevel remainder U1 and U3 (#482, #483), few-clusters T5/T6 records (#484, #485) and S4a.1 native two-level parsing (#486, `555ff93f`, experimental) merged into dev; Hopper cell 1001 bootstrap running; T8 decisions open (detail in `.STATUS`); 2026-11-17: dev is **0.19.0.9000** (development); 2026-11-17: **0.19.0 released** (tag `v0.19.0` at `2c334734`, GitHub-only, release PR #472; IG5 two-level parallel mediators, `TwoLevelParallelMediationData`, experimental, #458-#465; docs audit #477; checklist `planning/PLAN-0.19.0-release-checklist-2026-11-16.md`; CRAN hold). 2026-11-15: book render PASS against `v0.18.0` (medfit-book `draft` a8226ff, whose lock pins 0.18.0; scratch copy, 14 chapters, 410-page PDF; number checks not run, so the 0.17.0 R6 item stays not met, no waiver recorded); #320 closed, docs only (`?compare_lr`, QC and 0.15 defaults articles; #453, #454); 2026-11-14: dev is **0.18.0.9000** (development); 2026-11-14: **0.18.0 released** (tag `v0.18.0` at `6d226fb1`, GitHub-only; the sem engine name, `sem_control()`, two-level provenance, renamed pages; CRAN hold); 2026-11-13: dev was **0.17.0.9000**; 2026-11-12: **0.17.0 released** (see the paragraph above). Previous record, 2026-10-31 UTC: **0.16.0 released** (tag `v0.16.0` at `c37c7ee8`, GitHub-only; bounded FIML, constrained covariance/branch corrections and current public docs/minibook; main checks, tagged install and live website verified; CRAN hold). Historical release record (2026-10-26: **0.15.0 released** (tag `v0.15.0` at `e068d75`, GitHub-only; the native defaults flip: unset `fixed_x` fixes the exogenous observed variables, unset `meanstructure` is TRUE, explicit arguments kept; `options(medfit.native_defaults)` ignored, removed in the development version; #347-#350, [BREAKING] #329 closed); 2026-10-26: **0.14.1 released** (tag `v0.14.1` at `e9803f1`, GitHub-only; the D1-D4 evidence contract, #336-#342, plus the covr fix and QC docs, #344, #345); 2026-10-24: **0.14.0 released** (tag `v0.14.0` at `b7d7566`, GitHub-only) (plan `planning/PLAN-0.14.0-native-defaults-2026-10-24.md`; PRs #315-#328: pinned-SE fix, `compare_lr()` with `fixed_x` and means in lavaan and OpenMx, the once-per-session `medfit_warning_default_change` and `options(medfit.native_defaults = "0.15")`, the native-defaults oracle gate, the agent harness; the 0.15.0 flip is announced in [BREAKING] #329); **0.13.0 released**, tag `v0.13.0` at `bb0edf0`, GitHub-only, see `.STATUS`; release PR #307 was admin-merged after both gates shards timed out on ubuntu-26.04, and the same tree passed the gates on ubuntu-24.04; 0.13.0 adds the capped status -4 restoration and unresolved MBCO results (#300) and makes a dropped zero-product branch an error from `fit_sem()` (#303); 0.12.0 adds `compare_lr()` (#249: the product-null LR in lavaan or OpenMx against `mbco_sem()`, evidence-only classed warnings, the `compare-lr` gate in `tests/sim`) and the #238 acceptance-gate fix; 0.11.1 was released 2026-10-20 (tag `v0.11.1`); the paragraph below describes 0.11.0, released 2026-10-17): CRAN had **0.3.2** (accepted 2026-07-23) until it accepted 0.21.3 (published 2026-11-28). In the 2026-10-26 record: `main` and GitHub were at **0.15.0** (0.11.0 was released 2026-10-17: release PR #244, tag `v0.11.0` at `35941ee`; r-universe follows the build, about 2 h) (GitHub-only releases, not submitted to CRAN, as 0.5.0 to 0.10.0). By the 2026-10-17 grill (G1) 0.11.0 goes to CRAN after a soak whose exit is a checklist (probmed and RMediation suites against the tag, the r-universe build, the CI gate green on `main`); RMediation submits its SEMFit-pair feature only after medfit 0.11.0 is accepted. 0.11.0 ships categorical covariates in native syntax (0/1 dummies, `g:m` products, `fixed_x = "g"`), population-average four-way SEs on request (`options(medfit.covariate_mean_variance = TRUE)`), the #213 fix (nonlinear-constrained fits no longer wander to negative variances; a floor on variances in nonlinear rows and a reference start), a default-start fallback and a single-start warning in the native optimizer, S7 1.0 compatibility (`S7_on_load`/`S7_on_build` guarded; the full suite and the registrations are identical on S7 `main` and 0.2.2), and the native engine without its "experimental" label (exported signatures, `SEMFit` properties and the `?medfit-syntax` grammar change only through a deprecation; `tests/testthat/test-api-freeze.R` pins them). CI: `.github/workflows/gates.yaml` runs the simulation gates in two Linux shards on PRs to `main` (`gates (rest)` and `gates (reliability)` are required checks on `main` since 2026-10-21; the #238 floor fixture is fixed and runs strict, and since #292/#290 the floor gate also compares every floor row with an independent floored oracle on the OpenBLAS runner), `s7-watch.yaml` checks CRAN's S7 version and the lifecycle gate against S7 `main` weekly, and `R-CMD-check` runs on `main` only (dev is gated locally with `scripts/check-local.sh`). 0.10.0 ships the `:` product term in native syntax and the four-way decomposition from a native fit through `extract_mediation()`, inside a documented supported class (rules 8 and 9; a product turns the mean structure on; chi-square is `NA` and `anova()`/`mbco_sem()` refuse when a product factor is a regression target; #181, #187-#193), with the native oracles and colon-path gates (`tests/sim/`) and the native mini-book (#183). 0.9.0 shipped observed intercepts and means in the native engine (centered coordinates, intercept constraints, `anova()` across mean status; #174) and `fixed_x` (#175, lavaan's `fixed.x = TRUE`: same structural results, conditional logLik; plan `tasks/plan.md`), with cookbook recipe 18 and step 9 of the native tutorial (#176-#180). 0.8.0 shipped nonlinear constraints in the native engine (`cp == a*b`, `a*b > k`, the exact zero-product branch split, best-effort sums of products, a Newton polish), `mbco_sem(paths = )` for a product of k paths, `anova()`/`tidy()`/`glance()`/`confint()` for `SEMFit`, one lavaan-style naming convention, the lavaan comparison article and cookbook recipes 12 and 13 (#140-#163). 0.7.0 (released 2026-10-10, tag `v0.7.0`) shipped the native maximum-likelihood SEM engine (`fit_sem()`/`SEMFit`, `fit_mediation(engine = "native")`, sampling weights and the sandwich covariance, `mbco_sem()`, and the OpenMx parity and constrained gates; #110-#124) with its docs (`?"medfit-syntax"`, cookbook recipe 11, the native section of the methods article). Plan and decisions for 0.8.0: `tasks/plan.md`, `tasks/todo.md`, `planning/specs/GRILL-medfit-0-8-0-2026-10-11.md`. 0.6.0 (2026-10-09) shipped Ext D module 1, 2-1-1 cluster mediation (`ClusterMediationData`, `engine = "lmer"`, `se_type = "kr"`, cluster bootstrap; #90-#92, #95, #100), the Reference Card and Cookbook articles (#94, #97), and 30 fewer published internal reference pages (#98). 0.5.0 (2026-09-25) changed two results: serial `te()`/`pm()` now sum every path (#81), and `confint(parm = "paths")` finds rows by name and errors instead of guessing (#82, which also fixed wrong lavaan path SEs). The site documents 0.19.0; the 0.10.0 docs overhaul (#134-#139) added a Models menu with 14 model pages, a home page and Getting Started rewrite, and a Guides menu); `main` deploys it, and `gh workflow run pkgdown.yaml --ref dev` publishes `dev` docs to the root while the Version has no `.9000`; `nobs()` now counts the rows the models used (#138). Articles evaluate their code at site build, and the pkgdown workflow runs on PRs to `dev`. Per-PR detail lives in `.STATUS`.

### CRAN check practice (learned 2026-06-10, extended 2026-07-20)

- **Before any CRAN submit, run the strict flavors** — plain `--as-cran` and the win-builder
  pretest install Suggests and skip `\donttest`, so they miss failures CRAN's *ongoing* farm
  later flags:

  ```r
  devtools::check(cran = TRUE, args = "--run-donttest",
                  env_vars = c("_R_CHECK_DEPENDS_ONLY_" = "true",
                               "_R_CHECK_SUGGESTS_ONLY_" = "true",
                               "_R_CHECK_CRAN_INCOMING_" = "true",
                               "_R_CHECK_CRAN_INCOMING_REMOTE_" = "true"))
  ```

  This caught the default parametric bootstrap hard-requiring **MASS** → MASS is now in
  **`Imports`** (not Suggests). A `noSuggests` CI job guards this on every push. The two
  `_R_CHECK_CRAN_INCOMING_*` vars simulate CRAN's new/updated-submission feasibility checks
  (Date freshness, hidden-file scan, remote URL/DOI validation) — run them every time, not
  just for first submissions.
- Any Suggests pkg used unconditionally must move to Imports, or be guarded with
  `requireNamespace()` in code **and** `skip_if_not_installed()` in tests. `\donttest` examples
  run under `--as-cran`; only genuinely-unrunnable code may keep `\dontrun{}`.
- **A test that needs a non-C locale must prove the locale took effect, then skip if not** (learned
  2026-11-30, #594/#595). `R CMD check` and testthat 3e force `LC_COLLATE=C`; on CRAN's macOS
  x86_64 and oldrel builders `Sys.setlocale("LC_COLLATE", "en_US.UTF-8")` succeeds but `sort()` still
  returns C order, and 0.21.3's planted-defect test failed there (3 flavors ERROR) after passing on the
  maintainer's machine and on win-builder. Guard such a test with `skip_if(identical(sort(c("a", "B"),
  method = "shell"), c("B", "a")), ...)` after setting the locale. No local run can catch this class; the
  hosted CRAN flavors can. Library code stays on `sort(method = "radix")`.
- **Know which CRAN flavors you can reach** (read 2026-12-03). `planning/CRAN-FLAVOR-COVERAGE-2026-12-02.md` maps the 13 flavors to
  local, hosted and CRAN-side tools. The three flavors that failed 0.21.3 run macOS Ventura 13.x on Intel and M1 Mac minis;
  win-builder, mac-builder (arm64, macOS 26.6) and R-hub (macOS 26.6.1) do not offer that OS, so only CRAN's own recheck proves
  a fix there. R-hub also has `nosuggests` (Fedora 44) and `donttest`. `devtools::check_rhub()` and `devtools::release()` are
  deprecated: use `rhub::rhub_check()` or `gh workflow run rhub.yaml -f config=<platforms>`, and `usethis::use_release_issue()`.
- **When GitHub Actions is down, run the local equivalents and say so** (2026-12-02 outage; an empty commit does not restart runs).
  `lint.yaml` is `lintr::lint_package()` on an isolated install of the tree (check that a fresh R resolves it);
  `risk-tier.yaml` runs `sh scripts/risk-tier.sh` on the event merge ref with the workflow environment.
  Without that ref use the risk skill for a local comparison and report missing hosted evidence. Add docs tests.
  Missing expected hosted checks block auto mode. Routine dev PRs use local checks.
- **`.Rbuildignore` is independent of `.gitignore`** — a directory git-ignores (e.g. the
  `.remember/` session-memory scratch dir used across the mediationverse repos) still gets
  swept into the tarball by `R CMD build` unless it's *also* in `.Rbuildignore`. `git status`
  clean proves nothing about what ships. Caught by the incoming-check's hidden-file NOTE
  during 0.3.1 prep; all 6 mediationverse repos now Rbuildignore `.remember`.
- **Run `urlchecker::url_check()` and `spelling::spell_check_package()` every cycle** — CRAN's
  own submission server runs `aspell` on Description/Rd/vignettes, so a clean local check must
  too. Domain jargon (method acronyms, S7 class names, DOI journal-code fragments) will always
  false-positive; maintain `inst/WORDLIST` as the allowlist rather than rewording legitimate
  terminology. Genuine hits are usually hyphenation artifacts (e.g. "mis-ordered" tokenizing
  to "mis") — reword those, don't just whitelist the fragment. **Caveat:** `R CMD check`'s own
  "Possibly misspelled words in DESCRIPTION" sub-check needs a local `aspell` binary — if this
  machine doesn't have one (`which aspell`), that specific check silently doesn't run and
  `devtools::check()` will under-report (0.3.1: local said 0 notes, win-builder — which does
  run `aspell` — found 1 on both devel and release: the cited author surname "VanderWeele").
  Treat win-builder as the source of truth for this particular NOTE, not the local machine.
- **`cran-comments.md` must be re-synced against the actual check output immediately before
  submission**, not written speculatively weeks ahead. The 0.3.1 draft described an
  incoming-feasibility NOTE that had already stopped occurring once the cadence window
  passed, and cited a `revdep/cran.md` file that was never created — both looked plausible
  but were wrong. Regenerate the check-results section and the revdep section from a fresh
  run right before `submit_cran()`.
- **Scale the reverse-dependency check to the actual risk.** Full `revdepcheck::revdep_check()`
  builds isolated libraries for both the CRAN and dev versions of every revdep and diffs
  complete `R CMD check` output — worth it for a large revdep count or a hard `Imports`
  dependent (e.g. probmed once it pins medfit ≥0.3.0). For a single `Suggests`-only revdep
  (medfit's only current one, RMediation), installing the dev build into a scratch
  `.libPaths()` and running the dependent's existing test suite answers the same question in
  under a minute.
- **Submit only from the release tag.** Use a detached checkout (`git switch --detach v0.21.1`) and read `Version:` in the
  confirmation email before clicking; 0.21.1.9000 was once uploaded from `dev` by mistake (2026-11-26, withdrawn by email). The
  r-universe tarball is not a CRAN tarball (top-level `extra/`, a `Repository:` field). Ignore `tests/testthat/_problems/` and
  `testthat-problems.rds` (done in `.gitignore` and `.Rbuildignore`); never `git add -A` after a failing local test run.
- CRAN submission is maintainer-manual: `devtools::submit_cran()` needs an interactive session
  and CRAN emails a confirmation link to click — it cannot be fired headless.
