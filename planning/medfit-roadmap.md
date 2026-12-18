> [Current board · December 18](#current-board) · [Current task index](TODOS.md)
>
> **Historical checkpoint (2026-11-01):** FI-B1/FI-B2 merged into dev through PR #379 at `0bd99134`; local numerical QA and verification passed before integration. Statistical admission is deferred. Next-release planning targets covariate, parallel and serial FIML; implementation activation, admission gates, pilots, studies and release remain deferred. Earlier local-only and blocked-status statements below are historical.
> Earlier status statements below are historical where inconsistent with this checkpoint.
>
> **Adversarial review (2026-11-07):** `dev` (`ecbfb19f`) exposes the unadmitted
> `bootstrap_mediation(source_fit=)` route with no guard while `DESCRIPTION` still
> reads `0.16.0`, the released version. Maintainer chose a guard on dev
> (2026-11-07); it merged as PR #382 (`ba50f998`). Default next-release content is no
> expanded FIML and no source-fit inference unless admitted. See the
> [review table](PLAN-FIML-next-release-model-expansion-2026-11-01.md#adversarial-review-2026-11-07-static-no-runtime-checks-no-study-run).

# medfit Package Development Roadmap

> Historical checkpoint (2026-11-15 MST): **0.18.0 is released** on GitHub at
> `v0.18.0` / main `6d226fb1` (0.17.0 at `6b9a943c`, 2026-11-12). 0.17.0 shipped the
> lavaan two-level adapter and FIML for covariates, parallel and serial mediators
> (numerically verified, not statistically admitted); 0.18.0 the sem engine name,
> `sem_control()` and two-level provenance. **2026-11-17: 0.19.0 is released** (tag `v0.19.0` at
> `2c334734`, GitHub-only) with IG5, two-level parallel mediators (experimental;
> #458-#465) ([checklist](PLAN-0.19.0-release-checklist-2026-11-16.md)); dev is 0.19.0.9000. See the
> [Current board](#current-board) reconciliations of 2026-11-15, 2026-11-17, 2026-11-21 and 2026-11-23 (native two-level
> fit, IG2, IG3 and the few-clusters T8 merged to dev; 0.20.0 was released 2026-11-24, tag `v0.20.0` at `4739e8e7`).
> This file's [Current board](#current-board) owns medfit priorities; older phase
> schedules and the extensions plan are historical design references.
> Future feature versions/dates are unassigned. CRAN remains held; hosted
> coverage is main PRs/main pushes only and expensive CI is release-only.

**Package**: medfit - Mediation model fitting and extraction infrastructure
**Historical status snapshot (2026-10-26)**: ✅ MVP complete (Phases 1–6 + 8) → **v0.3.2 accepted + published on CRAN** (2026-07-23); **v0.14.1 current on `main`/GitHub** (2026-10-26, tag `v0.14.1`; 0.14.0 released 2026-10-24; 0.15.0 (the flip) in progress, see item 3d; v0.10.0 was 2026-10-14; GitHub-only, not CRAN-submitted by decision; 0.7.0 shipped the native SEM engine 2026-10-10, 0.8.0 to 0.10.0 added nonlinear constraints, mean structure with `fixed_x`, and the `:` product term with native four-way). Extensions A (parallel mediation), B (VanderWeele four-way interaction), and C (regmedint engine adapter) shipped in 0.4.0 (2026-08-23). 0.5.0 added (#62-#82): `mediation_demo` dataset, delta-method effect SEs for all classes, D8(b) `JointMediationData` + `joint_effects()`, Methods and Formulas article, and two behavior changes (serial `te()`/`pm()` sum every path, #81; `confint(parm = "paths")` alias lookup, #82). Ext D module 1 (2-1-1 cluster mediation: `ClusterMediationData`, `lmer` engine, Kenward-Roger, cluster bootstrap; #90-#92, #95, #100) shipped in **0.6.0** (2026-10-09, GitHub-only); the native SEM engine shipped in **0.7.0** (2026-10-10, GitHub-only; #110-#124). Next = the 0.15.0 flip (native defaults; plan `PLAN-0.15.0-native-defaults-flip-2026-10-26.md`, PR #347); latent means deferred to 1.0; CRAN deferred (#83); board in `EXTENSIONS-PLAN-2026-06-03.md`.
**Historical timeline**: MVP shipped; extensions A ✅, B ✅, C ✅ (0.4.0), D8(b) ✅ (0.5.0, released 2026-09-25); native SEM ✅ (0.7.0, released 2026-10-10); C.1 blocked (CMAverse); D/E brainstormed
**Reconciled**: 2026-11-15 (historical phase details retained)

> **Design references:** Phases 7/7b/7c and `EXTENSIONS-PLAN-2026-06-03.md`
> retain historical designs. They do not override the current board below.

---

## Mission Statement

> **medfit** provides unified infrastructure for fitting and extracting mediation models in R, enabling consistent model handling across the mediation analysis ecosystem.

---

## Package Specifications

### Core Identity

**Package Name**: medfit
**Title**: Infrastructure for Mediation Model Fitting and Extraction
**Description**: Provides S7-based infrastructure for fitting mediation models, extracting path coefficients, and performing bootstrap inference. Designed as a foundation package for probmed, RMediation, and medrobust.

**Historical specification snapshot**: 0.1.0 (MVP), later annotated at 0.7.0; use DESCRIPTION for the current version/dependencies.
**License**: GPL-3
**R Version**: >= 4.1.0
**Repository**: https://github.com/data-wise/medfit

### Dependencies

**Imports** (historical DESCRIPTION snapshot):
- S7 (>= 0.1.0)
- stats
- methods
- checkmate
- generics
- MASS (mvrnorm in the default parametric bootstrap; moved from Suggests for CRAN)

**Suggests** (historical DESCRIPTION snapshot):
- lavaan (>= 0.6-0) - SEM extraction
- regmedint - `fit_mediation(engine = "regmedint")`
- sandwich - `se_type = "sandwich"`
- testthat (>= 3.0.0)
- tibble
- lme4 (future - mixed models; not yet in DESCRIPTION)

**Future Consideration**:
- OpenMx (>= 2.13) - SEM extraction (postponed for future release)

---

## Phase 1: Package Setup (Week 1) ✅ COMPLETE

**Goal**: Create package skeleton with basic infrastructure

### 1.1 Repository & Structure

- [x] Create GitHub repository: `data-wise/medfit`
- [x] Initialize R package structure
- [x] Set up `.Rbuildignore`, `.gitignore`
- [x] Create DESCRIPTION file
- [x] Create LICENSE file (GPL-3)
- [x] Set up GitHub Actions CI/CD
  - [x] R-CMD-check.yaml (multi-platform with Quarto support)
  - [x] test-coverage.yaml
  - [x] pkgdown.yaml (with Quarto rendering)

### 1.2 Documentation Setup

- [x] Create README.md with:
  - Package overview
  - Installation instructions
  - Quick start examples
  - Links to documentation
  - Ecosystem diagram
- [x] Create CLAUDE.md with:
  - Package architecture
  - Coding standards
  - Development workflow
  - S7 documentation patterns
  - Quarto vignette workflow
- [x] Create NEWS.md
- [x] Set up pkgdown configuration (_pkgdown.yml)

### 1.3 Package Files

**R/ directory structure**:
```
R/
├── aaa-imports.R           # Package imports
├── medfit-package.R        # Package documentation
├── classes.R               # S7 class definitions
├── generics.R              # S7 generic functions
├── fit-glm.R              # GLM fitting methods
├── extract-lm.R           # lm/glm extraction
├── extract-lavaan.R       # lavaan extraction
├── bootstrap.R            # Bootstrap infrastructure
├── utils.R                # Utility functions
└── zzz.R                  # .onLoad() for dynamic dispatch
```

**Note**: OpenMx extraction (`extract-openmx.R`) postponed for future release.

**Deliverables**:
- Clean package skeleton
- Passing R CMD check (even if functions are stubs)
- CI/CD workflows configured

**Time**: 2-3 days

---

## Phase 2: S7 Class Architecture (Week 1-2) ✅ COMPLETE

**Goal**: Define and implement core S7 classes

**Status**: Extended beyond original scope to include SerialMediationData for complex mediation structures.

### 2.1 MediationData Class

**Purpose**: Standardized container for mediation model structure

```r
#' @title MediationData
#' @description Base S7 class for mediation model information
MediationData <- S7::new_class(
  "MediationData",
  package = "medfit",
  properties = list(
    # Core paths
    a_path = S7::class_numeric,              # X → M
    b_path = S7::class_numeric,              # M → Y
    c_prime = S7::class_numeric,             # X → Y (direct)

    # Parameters
    estimates = S7::class_numeric,           # All parameter estimates
    vcov = S7::class_matrix,                 # Variance-covariance matrix

    # Residual variances (for Gaussian models)
    sigma_m = S7::class_numeric,             # Residual SD for M model
    sigma_y = S7::class_numeric,             # Residual SD for Y model

    # Variable names
    treatment = S7::class_character,
    mediator = S7::class_character,
    outcome = S7::class_character,
    mediator_predictors = S7::class_character,
    outcome_predictors = S7::class_character,

    # Data and metadata
    data = S7::class_data.frame | NULL,
    n_obs = S7::class_integer,
    converged = S7::class_logical,
    source_package = S7::class_character
  ),

  validator = function(self) {
    # Validate paths
    if (length(self@a_path) != 1) "a_path must be scalar"
    else if (length(self@b_path) != 1) "b_path must be scalar"
    else if (length(self@c_prime) != 1) "c_prime must be scalar"

    # Validate vcov is square
    else if (nrow(self@vcov) != ncol(self@vcov)) "vcov must be square"

    # Validate n_obs
    else if (self@n_obs < 1) "n_obs must be positive"
  }
)
```

### 2.2 BootstrapResult Class

**Purpose**: Container for bootstrap inference results

```r
#' @title BootstrapResult
#' @description Results from bootstrap inference
BootstrapResult <- S7::new_class(
  "BootstrapResult",
  package = "medfit",
  properties = list(
    # Point estimates
    estimate = S7::class_numeric,

    # Confidence intervals
    ci_lower = S7::class_numeric,
    ci_upper = S7::class_numeric,
    ci_level = S7::class_numeric,

    # Bootstrap distribution
    boot_estimates = S7::class_numeric,
    n_boot = S7::class_integer,

    # Method
    method = S7::class_character,  # "parametric", "nonparametric", "plugin"

    # Metadata
    call = S7::class_call | NULL
  ),

  validator = function(self) {
    # Validate CI
    if (self@ci_lower > self@ci_upper) "ci_lower must be <= ci_upper"
    else if (self@ci_level <= 0 || self@ci_level >= 1) "ci_level must be in (0, 1)"

    # Validate method
    else if (!(self@method %in% c("parametric", "nonparametric", "plugin"))) {
      "method must be 'parametric', 'nonparametric', or 'plugin'"
    }
  }
)
```

### 2.3 S7 Methods

Implement basic methods for both classes:

```r
# Print methods
S7::method(print, MediationData) <- function(x, ...) { ... }
S7::method(print, BootstrapResult) <- function(x, ...) { ... }

# Summary methods
S7::method(summary, MediationData) <- function(object, ...) { ... }
S7::method(summary, BootstrapResult) <- function(object, ...) { ... }

# Show methods (for compatibility)
S7::method(show, MediationData) <- function(object) print(object)
S7::method(show, BootstrapResult) <- function(object) print(object)
```

**Deliverables**:
- [x] S7 classes defined and validated (MediationData, SerialMediationData, BootstrapResult)
- [x] Basic methods (print, summary, show) for all classes
- [x] Unit tests for class validation (87 tests total)
- [x] Documentation for classes (roxygen2 + man pages)
- [x] S7 method registration via .onAttach() for installed package context

**Time**: 2-3 days (completed)

---

## Phase 2.5: Comprehensive Documentation (Added) ✅ COMPLETE

**Goal**: Create comprehensive Quarto vignettes and documentation infrastructure

**Status**: Added comprehensive documentation beyond original scope to provide clear usage examples and architectural guidance.

### 2.5.1 Quarto Vignettes Created

- [x] **Get Started** (`vignettes/medfit.qmd`)
  - Quick introduction to medfit
  - Basic S7 class usage examples
  - Simple and serial mediation examples

- [x] **Introduction** (`vignettes/articles/introduction.qmd`)
  - Detailed S7 class architecture
  - All three S7 classes (MediationData, SerialMediationData, BootstrapResult)
  - Design principles and extensibility
  - Package ecosystem context

- [x] **Model Extraction** (`vignettes/articles/extraction.qmd`)
  - Extraction patterns from lm/glm models
  - Planned lavaan extraction patterns
  - Compatibility with RMediation
  - Error handling and validation

- [x] **Bootstrap Inference** (`vignettes/articles/bootstrap.qmd`)
  - Three bootstrap methods (parametric, nonparametric, plugin)
  - Parallel processing guidance
  - Reproducibility with seeds
  - Best practices and diagnostics

### 2.5.2 Documentation Infrastructure

- [x] All vignettes use native Quarto format
  - `format: html` in YAML frontmatter
  - `execute:` options for chunk behavior
  - No knitr setup chunks needed

- [x] GitHub Actions Quarto support
  - `quarto-dev/quarto-actions/setup@v2` in workflows
  - Automatic Quarto installation for .qmd files
  - Both R-CMD-check and pkgdown workflows updated

- [x] pkgdown website configuration
  - Bootstrap 5 with Flatly theme
  - All vignettes in reference index
  - Website URL in DESCRIPTION
  - Auto-deployment to https://data-wise.github.io/medfit/

- [x] CLAUDE.md documentation
  - Quarto vignettes workflow best practices
  - pkgdown configuration patterns
  - Articles vs vignettes guidance

**Deliverables**:
- [x] Four comprehensive Quarto vignettes (>1000 lines total)
- [x] Native Quarto format throughout
- [x] Quarto support in CI/CD workflows
- [x] Published pkgdown website with all documentation
- [x] Development workflow documentation in CLAUDE.md

**Time**: 1 day (completed December 2, 2025)

---

## Phase 3: Model Extraction API (Week 2) ✅ COMPLETE

**Goal**: Implement `extract_mediation()` generic and core methods

**Status**: All extraction methods implemented and tested with comprehensive documentation.

### 3.1 Generic Definition

```r
#' Extract Mediation Structure from Fitted Models
#'
#' @description
#' Generic function to extract mediation structure (a, b, c' paths and
#' variance-covariance matrices) from fitted models.
#'
#' @param object Fitted model object
#' @param treatment Character: name of treatment variable
#' @param mediator Character: name of mediator variable
#' @param outcome Character: name of outcome variable (optional for some models)
#' @param ... Additional arguments passed to methods
#'
#' @return MediationData object
#' @export
extract_mediation <- S7::new_generic(
  "extract_mediation",
  dispatch_args = "object"
)
```

### 3.2 Method: lm/glm

**Source**: Extract from probmed `R/methods-extract.R`

```r
#' @export
S7::method(extract_mediation, lm_class) <- function(object,
                                                     treatment,
                                                     mediator,
                                                     model_y = NULL,
                                                     data = NULL,
                                                     ...) {
  # Validate inputs
  # Extract coefficients and vcov
  # Create MediationData object
  # Return
}
```

**Key steps**:
1. Copy code from probmed
2. Adapt to return MediationData (not MediationExtract)
3. Ensure explicit namespacing
4. Add comprehensive input validation
5. Handle edge cases (missing data, convergence)

### 3.3 Method: lavaan

**Source**: Extract from probmed `R/methods-extract-lavaan.R`

**Requires**: Dynamic S7/S4 dispatch (via .onLoad)

```r
# In R/zzz.R
.onLoad <- function(libname, pkgname) {
  if (requireNamespace("lavaan", quietly = TRUE)) {
    lavaan_class <- S7::as_class(methods::getClass("lavaan", where = "lavaan"))
    S7::method(extract_mediation, lavaan_class) <- extract_mediation_lavaan
  }
}

# In R/extract-lavaan.R
extract_mediation_lavaan <- function(object, treatment, mediator,
                                     outcome = NULL, standardized = FALSE, ...) {
  # Extract parameters from lavaan object
  # Auto-detect outcome if needed
  # Extract paths and vcov
  # Create MediationData object
  # Return
}
```

### 3.4 Method: OpenMx (POSTPONED)

**Status**: Postponed for future release

OpenMx integration has been deferred to a future version. Reasons:
- Complexity of OpenMx model structure
- Focus MVP on lm/glm and lavaan extraction
- OpenMx can be added in a future release when needed

**Future Implementation** (when added):
```r
#' @export
S7::method(extract_mediation, openmx_class) <- function(object,
                                                         treatment,
                                                         mediator,
                                                         outcome = NULL,
                                                         ...) {
  # Extract from OpenMx fitted model
  # Similar pattern to lavaan
}
```

**Deliverables** (MVP scope revised):
- [x] `extract_mediation()` generic
- [x] Methods for lm/glm (required)
- [x] Method for lavaan (required)
- ~~Method for OpenMx~~ (postponed to future release)
- [x] Comprehensive tests (184 tests passing)
- [x] Examples in documentation
- [x] Vignette: Model Extraction

**Time**: 3-4 days (completed)

---

## Phase 4: Model Fitting API (Week 2-3) ✅ COMPLETE

**Goal**: Implement `fit_mediation()` for GLM engine

**Status**: GLM engine shipped (plus the regmedint engine in 0.4.0, Ext C). The dead generic stub was removed in #72.

### 4.1 Generic Definition

```r
#' Fit Mediation Models
#'
#' @description
#' Fit mediation models using specified engine. Currently supports GLM.
#'
#' @param formula_y Formula for outcome model (Y ~ X + M + C)
#' @param formula_m Formula for mediator model (M ~ X + C)
#' @param data Data frame
#' @param treatment Character: treatment variable name
#' @param mediator Character: mediator variable name
#' @param engine Character: modeling engine ("glm", future: "lmer", "brms")
#' @param family_y Family for outcome model (default: gaussian())
#' @param family_m Family for mediator model (default: gaussian())
#' @param engine_args Named list of additional arguments for engine
#' @param ... Additional arguments
#'
#' @return MediationData object
#' @export
fit_mediation <- function(formula_y,
                          formula_m,
                          data,
                          treatment,
                          mediator,
                          engine = "glm",
                          family_y = stats::gaussian(),
                          family_m = stats::gaussian(),
                          engine_args = list(),
                          ...) {
  # Validate inputs
  # Dispatch to engine-specific function
  # Return MediationData
}
```

### 4.2 GLM Engine Implementation

```r
#' @keywords internal
.fit_mediation_glm <- function(formula_y, formula_m, data,
                               treatment, mediator,
                               family_y, family_m,
                               engine_args, ...) {
  # Fit mediator model
  fit_m <- stats::glm(formula_m, data = data, family = family_m)

  # Fit outcome model
  fit_y <- stats::glm(formula_y, data = data, family = family_y)

  # Extract mediation structure
  extract_mediation(fit_m, model_y = fit_y,
                   treatment = treatment, mediator = mediator,
                   data = data)
}
```

**Key features**:
- Uses `extract_mediation()` internally
- Validates formula structure
- Handles family specifications
- Error handling for convergence issues

### 4.3 Engine Dispatcher

```r
fit_mediation <- function(...) {
  engine <- match.arg(engine, c("glm"))  # Add more later

  switch(engine,
    glm = .fit_mediation_glm(...),
    stop("Engine '", engine, "' not implemented")
  )
}
```

**Deliverables**:
- [x] `fit_mediation()` function
- [x] GLM engine implementation (`R/fit-glm.R`)
- [x] Formula validation
- [x] Comprehensive tests (`tests/testthat/test-fit-*.R`)
- [x] Documentation with examples
- [x] Update vignettes

**Time**: 2-3 days

---

## Phase 5: Bootstrap Infrastructure (Week 3-4) ✅ COMPLETE

**Goal**: Implement bootstrap methods

### 5.1 Bootstrap Function

```r
#' Bootstrap Mediation Statistics
#'
#' @description
#' Perform bootstrap inference for mediation statistics
#'
#' @param data Data frame
#' @param statistic_fn Function to compute statistic (receives data, returns scalar)
#' @param method Character: "parametric", "nonparametric", or "plugin"
#' @param mediation_data MediationData object (for parametric bootstrap)
#' @param n_boot Integer: number of bootstrap samples
#' @param ci_level Numeric: confidence level (default: 0.95)
#' @param parallel Logical: use parallel processing?
#' @param ncores Integer: number of cores (NULL = auto-detect)
#' @param seed Integer: random seed for reproducibility
#'
#' @return BootstrapResult object
#' @export
bootstrap_mediation <- function(data = NULL,
                                statistic_fn,
                                method = c("parametric", "nonparametric", "plugin"),
                                mediation_data = NULL,
                                n_boot = 1000,
                                ci_level = 0.95,
                                parallel = FALSE,
                                ncores = NULL,
                                seed = NULL) {
  method <- match.arg(method)

  # Set seed if provided
  if (!is.null(seed)) set.seed(seed)

  # Dispatch to appropriate method
  switch(method,
    parametric = .bootstrap_parametric(...),
    nonparametric = .bootstrap_nonparametric(...),
    plugin = .bootstrap_plugin(...)
  )
}
```

### 5.2 Parametric Bootstrap

**Source**: Adapt from probmed `R/compute-bootstrap.R`

```r
.bootstrap_parametric <- function(mediation_data, statistic_fn,
                                  n_boot, ci_level, parallel, ncores, ...) {
  # Extract parameters and vcov from mediation_data
  mu <- mediation_data@estimates
  Sigma <- mediation_data@vcov

  # Generate bootstrap samples
  if (!requireNamespace("MASS", quietly = TRUE)) {
    stop("MASS package required for parametric bootstrap")
  }

  boot_params <- MASS::mvrnorm(n = n_boot, mu = mu, Sigma = Sigma)

  # Compute statistic for each sample
  if (parallel) {
    # Parallel implementation
    boot_estimates <- parallel::mclapply(
      1:n_boot,
      function(i) statistic_fn(boot_params[i, ]),
      mc.cores = ncores %||% parallel::detectCores() - 1
    ) |> unlist()
  } else {
    # Sequential
    boot_estimates <- apply(boot_params, 1, statistic_fn)
  }

  # Compute CI
  alpha <- 1 - ci_level
  ci <- stats::quantile(boot_estimates, probs = c(alpha/2, 1 - alpha/2))

  # Return BootstrapResult
  BootstrapResult(
    estimate = mean(boot_estimates),
    ci_lower = ci[1],
    ci_upper = ci[2],
    ci_level = ci_level,
    boot_estimates = boot_estimates,
    n_boot = as.integer(n_boot),
    method = "parametric"
  )
}
```

### 5.3 Nonparametric Bootstrap

```r
.bootstrap_nonparametric <- function(data, statistic_fn,
                                     n_boot, ci_level, parallel, ncores, ...) {
  n <- nrow(data)

  # Bootstrap function
  boot_fn <- function(i) {
    # Resample data
    boot_data <- data[sample(n, replace = TRUE), ]

    # Compute statistic
    statistic_fn(boot_data)
  }

  # Generate bootstrap samples
  if (parallel) {
    boot_estimates <- parallel::mclapply(
      1:n_boot, boot_fn,
      mc.cores = ncores %||% parallel::detectCores() - 1
    ) |> unlist()
  } else {
    boot_estimates <- vapply(1:n_boot, boot_fn, numeric(1))
  }

  # Compute CI
  alpha <- 1 - ci_level
  ci <- stats::quantile(boot_estimates, probs = c(alpha/2, 1 - alpha/2))

  # Return
  BootstrapResult(
    estimate = mean(boot_estimates),
    ci_lower = ci[1],
    ci_upper = ci[2],
    ci_level = ci_level,
    boot_estimates = boot_estimates,
    n_boot = as.integer(n_boot),
    method = "nonparametric"
  )
}
```

### 5.4 Plugin Estimator

```r
.bootstrap_plugin <- function(mediation_data, statistic_fn, ...) {
  # Compute point estimate only
  estimate <- statistic_fn(mediation_data@estimates)

  BootstrapResult(
    estimate = estimate,
    ci_lower = NA_real_,
    ci_upper = NA_real_,
    ci_level = NA_real_,
    boot_estimates = numeric(0),
    n_boot = 0L,
    method = "plugin"
  )
}
```

**Deliverables**:
- `bootstrap_mediation()` function
- Parametric, nonparametric, and plugin methods
- Parallel processing support
- Tests for reproducibility and accuracy
- Documentation

**Time**: 3-4 days

---

## Phase 6: Testing & Documentation (Week 4) ✅ COMPLETE

**Goal**: Comprehensive testing and documentation

### 6.1 Test Suite

**Test files**:
```
tests/testthat/
├── test-classes.R          # S7 class validation
├── test-extract-lm.R       # lm/glm extraction
├── test-extract-lavaan.R   # lavaan extraction
├── test-fit-glm.R          # GLM fitting
├── test-bootstrap.R        # Bootstrap methods
├── test-utils.R            # Utility functions
└── helper-test-data.R      # Test data generators
```

**Test coverage targets**:
- Overall: >90%
- Core functions: 100%
- Classes: 100%
- Bootstrap: >95%

**Test scenarios** (all covered; see `tests/testthat/`):
- [x] S7 class validation catches errors
- [x] Extraction from lm/glm matches manual
- [x] Extraction from lavaan consistent
- [x] GLM fitting produces valid MediationData
- [x] Parametric bootstrap reproducible with seed
- [x] Nonparametric bootstrap reproducible with seed
- [x] Plugin method fast and accurate
- [ ] Edge cases handled (small n, non-convergence)

### 6.2 Documentation

**Function documentation**:
- [ ] All exported functions have roxygen2 docs
- [ ] Examples that run (not just \dontrun)
- [ ] @param descriptions clear and complete
- [ ] @return descriptions specify object types
- [ ] @seealso cross-references where appropriate

**Vignettes**:
1. **Introduction to medfit** (`vignettes/introduction.qmd`)
   - What is medfit?
   - When to use it?
   - Quick start examples
   - How it fits in the ecosystem

2. **Model Extraction** (`vignettes/extraction.qmd`)
   - Extracting from different model types
   - Understanding MediationData objects
   - Troubleshooting common issues

3. **Bootstrap Inference** (`vignettes/bootstrap.qmd`)
   - Three bootstrap methods
   - When to use each
   - Parallelization
   - Reproducibility

**README.md**:
- [ ] Clear package description
- [ ] Installation instructions (GitHub)
- [ ] Quick start example
- [ ] Links to documentation
- [ ] Ecosystem diagram

**CLAUDE.md**:
- [ ] Package architecture
- [ ] Coding standards
- [ ] Development workflow
- [ ] Integration with sister packages

### 6.3 Package-Level Documentation

```r
#' medfit: Infrastructure for Mediation Model Fitting and Extraction
#'
#' @description
#' Provides S7-based infrastructure for fitting mediation models,
#' extracting path coefficients, and performing bootstrap inference.
#' Designed as a foundation package for probmed, RMediation, and medrobust.
#'
#' @details
#' Key functions:
#' \itemize{
#'   \item \code{\link{fit_mediation}}: Fit mediation models
#'   \item \code{\link{extract_mediation}}: Extract from fitted models
#'   \item \code{\link{bootstrap_mediation}}: Bootstrap inference
#' }
#'
#' Key classes:
#' \itemize{
#'   \item \code{\link{MediationData}}: Mediation model structure
#'   \item \code{\link{BootstrapResult}}: Bootstrap results
#' }
#'
#' @keywords internal
"_PACKAGE"
```

**Deliverables**:
- >90% test coverage
- All functions documented
- 3 comprehensive vignettes
- README and CLAUDE.md complete
- pkgdown website ready

**Time**: 3-4 days

---

## Phase 7: Interaction Support - VanderWeele Four-Way Decomposition ✅ COMPLETE (Ext B)

**Goal**: Support treatment-mediator interactions using VanderWeele's potential outcomes framework

**Status**: Shipped as Ext B (#38/#39/#40; single mediator). The multi-mediator case shipped on `dev` as D8(b) `JointMediationData` (#76/#77; joint effects, no per-mediator split). The design below is kept as reference.

### 7.1 Theoretical Foundation

Based on [VanderWeele (2014)](https://pubmed.ncbi.nlm.nih.gov/25000145/) "A unification of mediation and interaction: a 4-way decomposition" (*Epidemiology*, 25(5):749-61).

**Key Insight**: When treatment and mediator interact, the total effect decomposes into four components:

| Component | Interpretation | Due to |
|-----------|----------------|--------|
| **CDE** (Controlled Direct Effect) | Effect of X when M held constant | Neither mediation nor interaction |
| **INTref** (Reference Interaction) | Interaction at reference mediator level | Interaction only |
| **INTmed** (Mediated Interaction) | Interaction operating through mediator change | Both mediation and interaction |
| **PIE** (Pure Indirect Effect) | Mediated effect without interaction | Mediation only |

**Decomposition**: Total Effect = CDE + INTref + INTmed + PIE

**Relationships to traditional effects**:
- Natural Direct Effect (NDE) = CDE + INTref
- Natural Indirect Effect (NIE) = INTmed + PIE

### 7.2 Regression Model Specifications

**Mediator Model** (same as simple mediation):
```
M = β₀ + β₁X + β₂'C + εₘ
```

**Outcome Model with Interaction**:
```
Y = θ₀ + θ₁X + θ₂M + θ₃(X×M) + θ₄'C + εᵧ
```

Where:
- `θ₁` = main effect of treatment on outcome
- `θ₂` = main effect of mediator on outcome
- `θ₃` = treatment × mediator interaction coefficient
- `β₁` = effect of treatment on mediator (a path)

### 7.3 Four-Way Decomposition Formulas (Continuous Y and M)

For binary exposure (X: 0 → 1) and reference mediator level m*:

| Effect | Formula |
|--------|---------|
| **CDE(m*)** | θ₁ + θ₃m* |
| **INTref** | θ₃(β₀ + β₂'c - m*) |
| **INTmed** | θ₃β₁ |
| **PIE** | θ₂β₁ |

**Special case (m* = 0)**:
- CDE = θ₁
- INTref = θ₃(β₀ + β₂'c)
- INTmed = θ₃β₁
- PIE = θ₂β₁

**Note**: When θ₃ = 0 (no interaction):
- CDE = NDE = θ₁
- INTref = INTmed = 0
- NIE = PIE = θ₂β₁ (standard indirect effect)

### 7.4 InteractionMediationData Class Design

```r
#' @title InteractionMediationData
#' @description S7 class for mediation with treatment-mediator interaction
InteractionMediationData <- S7::new_class(
 "InteractionMediationData",
 package = "medfit",
 properties = list(
   # Path coefficients (extended)
   a_path = S7::class_numeric,           # β₁: X → M
   b_path = S7::class_numeric,           # θ₂: M → Y (main effect)
   c_prime = S7::class_numeric,          # θ₁: X → Y (main effect)
   interaction = S7::class_numeric,      # θ₃: X×M interaction

   # Four-way decomposition components
   cde = S7::class_numeric,              # Controlled Direct Effect
   int_ref = S7::class_numeric,          # Reference Interaction
   int_med = S7::class_numeric,          # Mediated Interaction
   pie = S7::class_numeric,              # Pure Indirect Effect

   # Derived effects
   nde = S7::class_numeric,              # Natural Direct Effect
   nie = S7::class_numeric,              # Natural Indirect Effect
   total_effect = S7::class_numeric,     # Total Effect

   # Reference values for decomposition
   m_star = S7::class_numeric,           # Reference mediator value

   # Standard MediationData properties
   estimates = S7::class_numeric,
   vcov = S7::class_matrix,
   sigma_m = S7::class_numeric | NULL,
   sigma_y = S7::class_numeric | NULL,
   treatment = S7::class_character,
   mediator = S7::class_character,
   outcome = S7::class_character,
   mediator_predictors = S7::class_character,
   outcome_predictors = S7::class_character,
   data = S7::class_data.frame | NULL,
   n_obs = S7::class_integer,
   converged = S7::class_logical,
   source_package = S7::class_character
 ),

 validator = function(self) {
   # Validate interaction is scalar
   if (length(self@interaction) != 1) "interaction must be scalar"
   # Validate four-way components sum to total
   else if (abs((self@cde + self@int_ref + self@int_med + self@pie) -
                self@total_effect) > 1e-10) {
     "Four-way components must sum to total effect"
   }
   # Validate NDE = CDE + INTref
   else if (abs((self@cde + self@int_ref) - self@nde) > 1e-10) {
     "NDE must equal CDE + INTref"
   }
   # Validate NIE = INTmed + PIE
   else if (abs((self@int_med + self@pie) - self@nie) > 1e-10) {
     "NIE must equal INTmed + PIE"
   }
 }
)
```

### 7.5 Formula Interface Extension

```r
# Extended fit_mediation() for interactions
fit_mediation(
 formula_y = Y ~ X + M + X:M + C,    # Includes X:M interaction
 formula_m = M ~ X + C,
 data = data,
 treatment = "X",
 mediator = "M",
 m_star = 0,                          # Reference mediator value
 decomposition = "four_way",          # "two_way" | "four_way"
 engine = "glm"
)
```

### 7.6 Extraction from Models with Interaction

The `extract_mediation()` function will detect interaction terms:

```r
# Automatic detection of X:M interaction in outcome model
fit_m <- lm(M ~ X + C, data = data)
fit_y <- lm(Y ~ X + M + X:M + C, data = data)

# Returns InteractionMediationData when interaction detected
med_int <- extract_mediation(
 fit_m,
 model_y = fit_y,
 treatment = "X",
 mediator = "M",
 m_star = 0                           # Reference for decomposition
)

# Access four-way components
med_int@cde       # Controlled Direct Effect
med_int@int_ref   # Reference Interaction
med_int@int_med   # Mediated Interaction
med_int@pie       # Pure Indirect Effect
```

### 7.7 Standard Error Computation

Use delta method for variance of decomposition components:

```r
# Variance formulas (simplified for continuous Y, M)
# Var(PIE) = β₁²Var(θ₂) + θ₂²Var(β₁) + 2β₁θ₂Cov(θ₂,β₁)
# Var(INTmed) = β₁²Var(θ₃) + θ₃²Var(β₁) + 2β₁θ₃Cov(θ₃,β₁)
# etc.
```

Alternative: Bootstrap inference (already implemented).

### 7.8 Identification Assumptions

Per VanderWeele (2014), causal interpretation requires:
1. No unmeasured exposure-outcome confounding given C
2. No unmeasured mediator-outcome confounding given C
3. No unmeasured exposure-mediator confounding given C
4. No mediator-outcome confounder affected by exposure

**Note**: medfit computes the decomposition; causal interpretation is user's responsibility.

### 7.9 Implementation Priority

| Priority | Feature | Complexity |
|----------|---------|------------|
| High | InteractionMediationData class | Medium |
| High | Detection of X:M interaction in extraction | Low |
| High | Four-way decomposition formulas (continuous) | Medium |
| Medium | Delta method SEs for decomposition | High |
| Medium | Binary outcome formulas | High |
| Low | Binary mediator formulas | High |
| Low | Survival outcome formulas | High |

### 7.10 Key References

- **VanderWeele TJ (2014)**. A unification of mediation and interaction: a 4-way decomposition. *Epidemiology*, 25(5):749-61. [PubMed](https://pubmed.ncbi.nlm.nih.gov/25000145/)
- **Valeri L, VanderWeele TJ (2013)**. Mediation analysis allowing for exposure–mediator interactions and causal interpretation. *Psychological Methods*, 18(2):137-150.
- **VanderWeele TJ (2015)**. *Explanation in Causal Inference: Methods for Mediation and Interaction*. Oxford University Press.
- **Discacciati A et al. (2019)**. Med4way: A Stata command to investigate mediating and interactive mechanisms. *Int J Epidemiol*, 48(1):15-20.

### 7.11 Deliverables

Shipped in #38/#39/#40 (2026-06-04):

- [x] InteractionMediationData S7 class
- [x] Interaction detection in extract_mediation()
- [x] Four-way decomposition computation
- [x] Delta method or bootstrap SEs
- [x] Documentation with examples
- [x] Tests comparing to regmedint (`tests/testthat/test-fit-regmedint.R`)

**Time**: 1-2 weeks (after MVP)

---

## Phase 7b: Estimation Engine Architecture (Future)

**Goal**: Unified estimation infrastructure supporting multiple causal mediation methods

**Status**: Design reference only. No standalone increment; `decompose()` shipped, the `Decomposition` class did not (see Ext C spec).

### 7b.1 User Interface Design

**Design Decision**: Hybrid approach combining simple strings for common cases with helper functions for advanced control.

#### Simple Interface (80% of users)

```r
estimate_mediation(
  formula_y = Y ~ X + M + C,
  formula_m = M ~ X + C,
  data = df,
  treatment = "X",
  mediator = "M",
  effects = "natural",     # DEFAULT: NDE + NIE
  engine = "regression"
)
```

#### Effect Specification Options

| `effects =` | Returns | Use Case |
|-------------|---------|----------|
| `"natural"` (default) | NDE, NIE | Standard mediation |
| `"interventional"` | IDE, IIE | Exposure-induced confounding |
| `"controlled"` | CDE | Policy questions |

#### Advanced Interface (helper functions)

```r
estimate_mediation(
  ...,
  effects = natural_effects(variant = "total"),     # TDE + TNIE
  effects = controlled_effects(m = 5),              # CDE at m=5
  effects = interventional_effects()                # IDE + IIE
)
```

#### Interaction Handling

When `X:M` interaction detected in formula → automatically compute BOTH decompositions:

```r
# formula_y = Y ~ X + M + X:M + C triggers both:
result@decompositions$two_way   # NDE, NIE
result@decompositions$four_way  # CDE, INTref, INTmed, PIE
```

### 7b.2 Decomposition S7 Class

**Design Decision**: Decomposition as separate S7 class for flexibility and future extensibility.

```r
#' @title Decomposition
#' @description S7 class for effect decomposition results
Decomposition <- S7::new_class(
  "Decomposition",
  package = "medfit",
  properties = list(
    type = S7::class_character,        # "two_way", "four_way", "custom"
    components = S7::class_list,       # Named list of effects
    total = S7::class_numeric,         # Total effect
    formula = S7::class_character      # Human-readable decomposition
  ),
  validator = function(self) {
    comp_sum <- sum(unlist(self@components))
    if (abs(comp_sum - self@total) > 1e-10) {
      "Components must sum to total effect"
    }
  }
)
```

#### Built-in Decomposition Constructors

```r
# Two-way (natural effects)
two_way <- function(nde, nie) {
  Decomposition(
    type = "two_way",
    components = list(nde = nde, nie = nie),
    total = nde + nie,
    formula = "NDE + NIE"
  )
}

# Four-way (VanderWeele)
four_way <- function(cde, int_ref, int_med, pie) {
  Decomposition(
    type = "four_way",
    components = list(cde = cde, int_ref = int_ref,
                      int_med = int_med, pie = pie),
    total = cde + int_ref + int_med + pie,
    formula = "CDE + INTref + INTmed + PIE"
  )
}

# Custom (future extensibility)
custom_decomposition <- function(..., formula = NULL) {
  comps <- list(...)
  Decomposition(
    type = "custom",
    components = comps,
    total = sum(unlist(comps)),
    formula = formula %||% paste(names(comps), collapse = " + ")
  )
}
```

### 7b.3 MediationData with Decompositions

**Design Decision**: MediationData stores multiple decompositions in a list.

```r
MediationData <- S7::new_class(
  "MediationData",
  properties = list(
    # Path coefficients (raw)
    a_path = S7::class_numeric,
    b_path = S7::class_numeric,
    c_prime = S7::class_numeric,
    interaction = S7::class_numeric | NULL,

    # Decomposition results (flexible)
    decompositions = S7::class_list,  # list(two_way = Decomposition, ...)

    # Standard properties
    estimates = S7::class_numeric,
    vcov = S7::class_matrix,
    # ... other properties
  )
)
```

### 7b.4 User-Friendly Access

```r
result <- estimate_mediation(...)

# Helper functions (recommended)
get_effect(result, "nde")                    # → 0.3
get_effect(result, "four_way")               # → list(cde, int_ref, int_med, pie)
get_decomposition(result, "two_way")         # → Decomposition object

# Print method
print(result)
# Mediation Analysis Results
# ==========================
# Two-way decomposition:
#   NDE: 0.30 (95% CI: 0.20, 0.40)
#   NIE: 0.20 (95% CI: 0.12, 0.28)
#   Total: 0.50
#
# Four-way decomposition:
#   CDE:     0.20   INTref: 0.10
#   INTmed:  0.08   PIE:    0.12
#   Total: 0.50
```

### 7b.5 Estimation Engine Layer (Future)

**Planned engines** based on causal mediation literature:

| Engine | Method | Key Reference |
|--------|--------|---------------|
| `"regression"` | VanderWeele closed-form (MVP) | Valeri & VanderWeele (2013) |
| `"simulation"` | Monte Carlo / quasi-Bayesian | Imai et al. (2010) |
| `"gformula"` | G-computation | Robins (1986) |
| `"ipw"` | Inverse probability weighting | VanderWeele (2009) |
| `"tmle"` | Targeted learning | Zheng & van der Laan (2012) |
| `"dml"` | Double machine learning | Chernozhukov et al. (2018) |

```r
# Engine specification
estimate_mediation(
  ...,
  engine = "regression",          # Default (MVP)
  engine_args = list(...)         # Engine-specific options
)
```

### 7b.6 Inference Options

**Design Decision**: Single `inference` argument with bootstrap as default.

```r
estimate_mediation(
  ...,
  # Inference method
  inference = "bootstrap",        # Default
  # inference = "delta",          # Delta method (analytical)
  # inference = "none",           # Point estimates only

  # Bootstrap options (when inference = "bootstrap")
  n_boot = 1000,
  ci_level = 0.95,
  ci_type = "percentile",         # or "bca", "normal"
  parallel = FALSE,
  seed = NULL
)
```

| `inference =` | Description | Use Case |
|---------------|-------------|----------|
| `"bootstrap"` (default) | Nonparametric bootstrap | General use, robust |
| `"delta"` | Delta method (analytical SEs) | Fast, large samples |
| `"none"` | Point estimates only | Quick exploration |

### 7b.7 Output and Reporting

**Summary tables:**
```r
summary(result)
#                  Estimate    SE   95% CI         p
# Total Effect        0.50  0.08  [0.34, 0.66]  <.001
# Natural Direct      0.30  0.06  [0.18, 0.42]  <.001
# Natural Indirect    0.20  0.04  [0.12, 0.28]  <.001
# Prop. Mediated      0.40  0.10  [0.21, 0.59]  <.001

# Tidy export
as.data.frame(result)            # Data frame
```
**Plotting** (ggplot2 in Suggests with base R fallback):
```r
plot(result)                     # Default: effect comparison
plot(result, type = "decomposition")  # Stacked bar (4-way)
plot(result, type = "bootstrap")      # Bootstrap distribution
```

### 7b.8 Variable Types

**MVP scope**: Continuous and binary variables only.

| Variable | Type | Model |
|----------|------|-------|
| Outcome (Y) | Continuous | `gaussian()` |
| Outcome (Y) | Binary | `binomial()` |
| Mediator (M) | Continuous | `gaussian()` |
| Mediator (M) | Binary | `binomial()` |

**Future**: Count (Poisson), survival (Cox, AFT).

### 7b.9 Design Principles

1. **Sensible defaults**: `effects = "natural"`, `engine = "regression"`, `inference = "bootstrap"`
2. **Progressive disclosure**: Simple for beginners, powerful for experts
3. **Future-proof**: Decomposition class allows custom decompositions
4. **Consistent output**: All engines return same MediationData structure
5. **Multiple decompositions**: One result can hold two-way AND four-way
6. **ggplot2 optional**: Suggests dependency with base R fallback

### 7b.10 Key References (Estimation Methods)

- **Imai K et al. (2010)**. A general approach to causal mediation analysis. *Psych Methods*.
- **Valeri L, VanderWeele TJ (2013)**. Mediation analysis allowing for exposure-mediator interactions. *Psych Methods*.
- **VanderWeele TJ (2015)**. *Explanation in Causal Inference*. Oxford University Press.
- **Zheng W, van der Laan MJ (2012)**. Targeted maximum likelihood estimation of natural direct effects. *Int J Biostat*.

---

## Phase 7c: Engine Adapter Architecture (regmedint shipped in 0.4.0; CMAverse blocked)

**Goal**: Standardize integration with external packages for advanced estimation methods

**Status**: Partly superseded. Ext C shipped one regmedint adapter by extending `fit_mediation(engine =)` (no registry, PR #59); the CMAverse adapter below is Ext C.1, blocked (see `EXTENSIONS-PLAN-2026-06-03.md`).

### 7c.1 Motivation

Rather than reimplementing complex estimation methods (g-formula, IPW, TMLE), medfit will wrap existing validated packages through a standardized adapter pattern. This provides:

- **Reliability**: Leverage battle-tested implementations
- **Reduced maintenance**: No need to maintain complex statistical code
- **Flexibility**: Users can choose their preferred backend
- **Consistency**: All engines return the same MediationData structure

### 7c.2 Adapter Pattern Overview

```
┌─────────────────────────────────────────────────────────────┐
│                      User Interface                          │
│  estimate_mediation(..., engine = "gformula", ...)          │
└─────────────────────────┬───────────────────────────────────┘
                          │
┌─────────────────────────▼───────────────────────────────────┐
│                    Engine Dispatcher                         │
│  .dispatch_engine(engine, formula_y, formula_m, data, ...)  │
└─────────────────────────┬───────────────────────────────────┘
                          │
          ┌───────────────┼───────────────┐
          ▼               ▼               ▼
    ┌──────────┐    ┌──────────┐    ┌──────────┐
    │ Internal │    │ CMAverse │    │  tmle3   │
    │ Engines  │    │ Adapter  │    │ Adapter  │
    └────┬─────┘    └────┬─────┘    └────┬─────┘
         │               │               │
         ▼               ▼               ▼
┌─────────────────────────────────────────────────────────────┐
│                 Standardized MediationData                   │
│   (Same output structure regardless of estimation method)    │
└─────────────────────────────────────────────────────────────┘
```

### 7c.3 Adapter Interface Contract

Each external engine adapter must implement:

```r
#' Engine Adapter Interface (Internal)
#'
#' All adapters must accept these standard arguments and return MediationData.
#'
#' @param formula_y Formula for outcome model
#' @param formula_m Formula for mediator model (or list for multiple)
#' @param data Data frame
#' @param treatment Character: treatment variable name
#' @param mediator Character: mediator variable name (or vector)
#' @param outcome Character: outcome variable name
#' @param effects Character: estimand type ("natural", "controlled", etc.)
#' @param engine_args List: engine-specific options passed through
#' @param ... Additional arguments
#'
#' @return MediationData object with standardized structure
.adapter_template <- function(formula_y, formula_m, data,
                              treatment, mediator, outcome,
                              effects, engine_args, ...) {
  # 1. Validate engine-specific requirements
  # 2. Transform medfit inputs → external package format
  # 3. Call external package function
  # 4. Transform results → MediationData
  # 5. Return standardized output
}
```

### 7c.4 CMAverse Adapter (First Priority)

**Package**: [CMAverse](https://bs1125.github.io/CMAverse/) (Shi et al., 2021)

**Why CMAverse first**:
- Comprehensive: g-formula, IPW, TMLE, MSM, and more
- Well-documented with active maintenance
- Supports binary/continuous treatments, mediators, outcomes
- Handles interactions and multiple mediators

**Dependency strategy**: Add to Suggests (load on demand)

```r
# In DESCRIPTION
Suggests:
    CMAverse (>= 0.1.0)
```

**Adapter implementation**:

```r
#' CMAverse Adapter
#'
#' @keywords internal
.adapter_cmaverse <- function(formula_y, formula_m, data,
                               treatment, mediator, outcome,
                               effects, engine_args, ...) {
  # Check dependency

if (!requireNamespace("CMAverse", quietly = TRUE)) {
    stop("CMAverse package required for engine = 'gformula'/'ipw'/'tmle'.\n",
         "Install with: install.packages('CMAverse')",
         call. = FALSE)
  }

  # Map medfit effects to CMAverse
  cmaverse_effect <- switch(effects,
    "natural" = "NDE_NIE",
    "controlled" = "CDE",
    "interventional" = "interventional",
    stop("Effect type '", effects, "' not supported by CMAverse adapter")
  )

  # Build CMAverse arguments
  cma_args <- list(
    data = data,
    exposure = treatment,
    mediator = mediator,
    outcome = outcome,
    EMint = engine_args$interaction %||% FALSE,
    model = engine_args$model %||% "rb",     # regression-based
    inference = engine_args$inference %||% "bootstrap"
  )

  # Merge user-provided engine_args (engine-specific options)
  cma_args <- utils::modifyList(cma_args, engine_args)

  # Call CMAverse
  cma_result <- do.call(CMAverse::cmest, cma_args)

  # Transform to MediationData
  .cmaverse_to_mediation_data(cma_result, effects = effects)
}

#' Transform CMAverse result to MediationData
#' @keywords internal
.cmaverse_to_mediation_data <- function(cma_result, effects) {
  # Extract estimates based on effect type
  estimates <- switch(effects,
    "natural" = c(
      nde = cma_result$effect.pe["pnde"],
      nie = cma_result$effect.pe["tnie"]
    ),
    "controlled" = c(
      cde = cma_result$effect.pe["cde"]
    )
  )

  # Build MediationData
  MediationData(
    a_path = cma_result$reg.output$mreg$coefficients[treatment],
    b_path = cma_result$reg.output$yreg$coefficients[mediator],
    c_prime = cma_result$reg.output$yreg$coefficients[treatment],
    estimates = as.numeric(estimates),
    vcov = .extract_cmaverse_vcov(cma_result),
    # ... additional properties
    source_package = "CMAverse"
  )
}
```

**Supported CMAverse methods via `engine_args`**:

| `engine_args$model` | CMAverse Method | Description |
|---------------------|-----------------|-------------|
| `"rb"` | Regression-based | Default, VanderWeele formulas |
| `"wb"` | Weighting-based | IPW approach |
| `"iorw"` | IORW | Inverse odds ratio weighting |
| `"msm"` | MSM | Marginal structural models |
| `"gformula"` | G-formula | Parametric g-computation |
| `"ne"` | Natural effect | Natural effect models |

### 7c.5 Engine-Specific Options via engine_args

**Design decision**: Use `engine_args = list(...)` for engine-specific options (Option A).

**Rationale**:
- Clean separation: standard arguments vs engine-specific
- Self-documenting: users see what's engine-specific
- Flexible: each adapter defines its own options
- No namespace pollution in main function signature

**Usage examples**:

```r
# CMAverse with g-formula and bootstrap
estimate_mediation(
  formula_y = Y ~ X + M + C,
  formula_m = M ~ X + C,
  data = df,
  treatment = "X",
  mediator = "M",
  effects = "natural",
  engine = "gformula",
  engine_args = list(
    model = "gformula",           # CMAverse-specific
    EMint = TRUE,                 # Exposure-mediator interaction
    mreg = list(family = "binomial"),  # Binary mediator
    yreg = list(family = "gaussian"),  # Continuous outcome
    astar = 0,                    # Reference exposure level
    a = 1,                        # Active exposure level
    nboot = 500                   # CMAverse bootstrap samples
  )
)

# tmle3 adapter (future)
estimate_mediation(
  ...,
  engine = "tmle",
  engine_args = list(
    learner_list = list(          # tmle3-specific
      A = sl3::Lrnr_glm$new(),
      M = sl3::Lrnr_ranger$new()
    ),
    max_iter = 100
  )
)
```

### 7c.6 Engine Registration System

```r
# Internal registry of available engines
.engine_registry <- new.env(parent = emptyenv())

#' Register an estimation engine
#' @keywords internal
.register_engine <- function(name, adapter_fn, package = NULL, methods = NULL) {
  .engine_registry[[name]] <- list(
    adapter = adapter_fn,
    package = package,
    methods = methods,
    available = is.null(package) || requireNamespace(package, quietly = TRUE)
  )
}

#' Initialize built-in engines
#' @keywords internal
.init_engines <- function() {
  # Internal engines (always available)
  .register_engine("regression", .adapter_regression, package = NULL,
                   methods = c("natural", "controlled"))

  # External engine adapters (available if package installed)
  .register_engine("gformula", .adapter_cmaverse, package = "CMAverse",
                   methods = c("natural", "controlled", "interventional"))
  .register_engine("ipw", .adapter_cmaverse, package = "CMAverse",
                   methods = c("natural"))

  # Future adapters
  # .register_engine("tmle", .adapter_tmle3, package = "tmle3", ...)
  # .register_engine("dml", .adapter_doubleml, package = "DoubleML", ...)
}

#' Dispatch to appropriate engine
#' @keywords internal
.dispatch_engine <- function(engine, ...) {
  if (!exists(engine, envir = .engine_registry)) {
    stop("Unknown engine: '", engine, "'. ",
         "Available: ", paste(ls(.engine_registry), collapse = ", "))
  }

  reg <- .engine_registry[[engine]]

  if (!reg$available) {
    stop("Engine '", engine, "' requires package '", reg$package, "'.\n",
         "Install with: install.packages('", reg$package, "')")
  }

  reg$adapter(...)
}
```

### 7c.7 Future Engine Adapters

| Priority | Engine | Package | Methods | Complexity |
|----------|--------|---------|---------|------------|
| **High** | gformula | CMAverse | G-computation | Medium |
| **High** | ipw | CMAverse | Weighting | Medium |
| Medium | tmle | tmle3/AIPW | Targeted ML | High |
| Medium | dml | DoubleML | Double ML | High |
| Low | bart | bartCause | Bayesian trees | High |
| Low | msm | CMAverse | Marginal structural | Medium |

### 7c.8 Error Handling and Validation

```r
#' Validate engine compatibility
#' @keywords internal
.validate_engine_request <- function(engine, effects, formula_y, ...) {
  reg <- .engine_registry[[engine]]

  # Check effect type supported
  if (!effects %in% reg$methods)

    stop("Engine '", engine, "' does not support effects = '", effects, "'.\n",
         "Supported: ", paste(reg$methods, collapse = ", "))
  }

  # Check for interaction if required
  has_interaction <- .formula_has_interaction(formula_y)
  if (effects == "four_way" && !has_interaction) {
    stop("Four-way decomposition requires X:M interaction in formula_y")
  }

  # Engine-specific validation
  if (engine == "gformula" && has_interaction) {
    message("Note: G-formula with interaction uses simulation-based estimation")
  }
}
```

### 7c.9 Testing Strategy for Adapters

```r
# tests/testthat/test-adapter-cmaverse.R

test_that("CMAverse adapter returns valid MediationData", {
  skip_if_not_installed("CMAverse")

  result <- estimate_mediation(
    formula_y = Y ~ X + M,
    formula_m = M ~ X,
    data = test_data,
    treatment = "X",
    mediator = "M",
    engine = "gformula"
  )

  expect_s7_class(result, MediationData)
  expect_equal(result@source_package, "CMAverse")
})

test_that("CMAverse adapter matches direct CMAverse output", {
  skip_if_not_installed("CMAverse")

  # Direct CMAverse call
  cma_direct <- CMAverse::cmest(...)

  # Via adapter
  result <- estimate_mediation(..., engine = "gformula")

  # Compare estimates
  expect_equal(result@nde, cma_direct$effect.pe["pnde"], tolerance = 1e-6)
})
```

### 7c.10 Documentation for Users

```r
#' Estimation Engines
#'
#' @description
#' medfit supports multiple estimation engines for causal mediation analysis.
#'
#' @section Built-in Engines:
#' \describe{
#'   \item{regression}{VanderWeele closed-form formulas. Fast, parametric.
#'     Default engine, always available.}
#' }
#'
#' @section External Engines (require additional packages):
#' \describe{
#'   \item{gformula}{G-computation via CMAverse. Handles complex confounding.}
#'   \item{ipw}{Inverse probability weighting via CMAverse.}
#'   \item{tmle}{Targeted learning via tmle3 (future).}
#' }
#'
#' @section Engine-Specific Options:
#' Pass engine-specific options via \code{engine_args}:
#' \preformatted{
#' estimate_mediation(
#'   ...,
#'   engine = "gformula",
#'   engine_args = list(
#'     model = "gformula",
#'     EMint = TRUE,
#'     nboot = 500
#'   )
#' )
#' }
#'
#' @name engines
#' @seealso \code{\link{estimate_mediation}}
NULL
```

### 7c.11 Key References

- **Shi B et al. (2021)**. CMAverse: A suite of functions for reproducible causal mediation analyses. *Epidemiology*, 32(5):e20-e22.
- **van der Laan MJ, Rose S (2011)**. *Targeted Learning*. Springer.
- **Chernozhukov V et al. (2018)**. Double/debiased machine learning. *Econometrics J*, 21(1):C1-C68.
- **Hill JL (2011)**. Bayesian nonparametric modeling for causal inference. *J Comp Graph Stat*, 20(1):217-240.

### 7c.12 Deliverables

- [ ] Engine registry system
- [ ] Adapter interface specification
- [ ] CMAverse adapter implementation
- [ ] Engine-specific option documentation
- [ ] Validation and error handling
- [ ] Tests for adapter correctness
- [ ] User documentation

**Time**: 1-2 weeks (after MVP + Phase 7b)

---

## Phase 8: Polish & Release (Week 5) ✅ COMPLETE (v0.3.2 on CRAN)

**Goal**: Finalize for release and integration

### 8.1 R CMD check

- [x] R CMD check passes on all platforms
  - [x] macOS (latest R)
  - [x] Windows (latest R)
  - [x] Ubuntu (latest R and R-devel)
- [x] 0 errors, 0 warnings (strict check 0/0/1: the Date NOTE only)

### 8.2 CI/CD

- [x] GitHub Actions passing
  - [x] R-CMD-check on multi-platform
  - [x] test-coverage reporting
  - [x] pkgdown site builds
- [x] Coverage badges in README
- [x] Build status badges

### 8.3 Documentation Website

- [x] pkgdown site deployed to GitHub Pages
- [x] All vignettes render correctly (evaluated at site build since `b888ffe`)
- [x] Function reference complete
- [x] NEWS.md formatted properly
- [ ] Search functionality works

### 8.4 Prepare for CRAN (Optional)

**If submitting to CRAN**:
- [x] CRAN comments file prepared
- [ ] All examples run < 5 seconds
- [ ] No calls to external services in tests
- [x] Appropriate use of `\donttest{}`
- [x] DESCRIPTION fields complete
- [x] cran-comments.md written

**Deliverables**:
- Production-ready package
- Clean R CMD check
- Deployed documentation
- Ready for integration with probmed

**Time**: 2-3 days

---

## Integration Plan (Week 6+)

> **Historical plan (2025-12).** What happened: probmed `Imports: medfit (>= 0.3.0)` and uses
> `extract_mediation()`; RMediation lists medfit in `Suggests (>= 0.2.0)`; medrobust does not
> depend on medfit. Both probmed and RMediation tests pass against 0.5.0.

**After medfit MVP is complete**:

### probmed Integration
1. Add medfit to DESCRIPTION (Imports)
2. Replace extraction code with medfit calls
3. Replace bootstrap code with medfit calls
4. Update tests (verify backward compatibility)
5. Update documentation
6. R CMD check passes

### RMediation Integration
1. Add medfit to DESCRIPTION (Imports)
2. Replace extraction code with medfit calls
3. Optionally use bootstrap infrastructure
4. Update tests
5. Update documentation

### medrobust Integration
1. Add medfit to DESCRIPTION (Suggests)
2. Optionally use for naive estimates
3. Update documentation

---

## Success Metrics

### MVP Success Criteria

medfit is ready for integration when:

- [x] All core functions implemented and tested
- [x] S7 classes defined and validated
- [x] >90% test coverage (94.04% on main at 0.5.0, Codecov)
- [x] R CMD check: 0 errors, 0 warnings (strict check 0/0/1: the Date NOTE only)
- [x] Documentation complete (functions + vignettes)
- [x] pkgdown site deployed
- [x] probmed can use medfit without breaking changes (probmed tests pass against 0.5.0)

### Integration Success Criteria

Integration is successful when:

- [x] probmed uses medfit backend (`importFrom(medfit, extract_mediation)`)
- [x] All probmed tests pass (465 passed, 0 failed against 0.5.0; 2026-09-25)
- [ ] probmed R CMD check clean (tracked in probmed)
- [x] No user-facing breaking changes
- [ ] Documentation updated (tracked in probmed)

---

## Timeline Summary

| Phase | Duration | Start | End | Deliverable |
|-------|----------|-------|-----|-------------|
| 1. Setup | 2-3 days | Day 1 | Day 3 | Package skeleton |
| 2. S7 Classes | 2-3 days | Day 3 | Day 6 | Classes + methods |
| 3. Extraction | 3-4 days | Day 6 | Day 10 | extract_mediation() |
| 4. Fitting | 2-3 days | Day 10 | Day 13 | fit_mediation() |
| 5. Bootstrap | 3-4 days | Day 13 | Day 17 | bootstrap_mediation() |
| 6. Testing & Docs | 3-4 days | Day 17 | Day 21 | Complete documentation |
| 7. **Interaction Support** | 1-2 weeks | Post-MVP | - | VanderWeele 4-way decomposition |
| 7b. **Estimation Engine** | 1 week | Post-MVP | - | User interface, Decomposition class |
| 7c. **Engine Adapters** | 1-2 weeks | Post-MVP | - | CMAverse integration |
| 8. Polish | 2-3 days | Day 21 | Day 24 | Production ready |

**MVP Total**: 17-24 days (3.5-5 weeks) - Phases 1-6 + 8

**Post-MVP**: Phase 7 (Interaction support) - 1-2 weeks

**Buffer**: +1 week for unforeseen issues

**Total with buffer**: 4-6 weeks (MVP), +2 weeks (with interactions)

---

## Risk Register

| Risk | Probability | Impact | Mitigation |
|------|-------------|--------|------------|
| S7/S4 dispatch issues | Low | Medium | Use probmed pattern that works |
| Bootstrap implementation complex | Medium | Medium | Extract working code from probmed |
| Test coverage below 90% | Low | Low | Write tests as we go |
| R CMD check failures | Medium | High | Test frequently, fix early |
| API design not flexible enough | Medium | High | Review with collaborators before coding |

---

## Current board

### Package work · December 18, 2026

**Next steps (recommended order; the list with tiers is in [TODOS.md](TODOS.md)).** (1) Merge [#722](https://github.com/Data-Wise/medfit/pull/722), the shorter local release run (suite without the local-only files at the same time as the local-only tier, then the gates; about 16 minutes instead of 41; no policy change). An opt-in receipt-reuse mode for docs-only releases was tried and dropped after reviews kept finding changes it would accept that a local-only test reads. (2) Gap analysis WP4 and WP5, the maintainer docs. (3) The [#711](https://github.com/Data-Wise/medfit/issues/711) follow-ups as one 0.24.2 candidate batch. (4) A spec, then code, for [#708](https://github.com/Data-Wise/medfit/issues/708) (valid comparisons of two-level fits). (5) The mediationverse pkgdown standard: a proposal is being written in a separate session and saved in the private vault; no repository change until you decide the architecture and DevOps page question. CRAN and #635 stay on hold. Why this order: the first two are small and unblock the rest, the batch is cheap code with tests already named, and #708 is the one item that needs design before code.

**Release 0.24.1 (documentation only) published** ([GitHub release](https://github.com/Data-Wise/medfit/releases/tag/v0.24.1), tag `v0.24.1` at `d65ce03d`, release PR [#719](https://github.com/Data-Wise/medfit/pull/719)). The website update ([#717](https://github.com/Data-Wise/medfit/pull/717)): cookbook recipe 26, the native two-level route and its parallel-mediator class documented, a methods section for the two-level model in the sem engine, stale 0.24.0 labels, glossary and Reference Card rows. Not done: gap analysis WP4 and WP5 (`.STATUS` trim and maintainer docs) and the "native fit" wording sweep.

**Release 0.24.0 published** ([GitHub release](https://github.com/Data-Wise/medfit/releases/tag/v0.24.0), tag `v0.24.0` at `c4bb3654`, release PR [#713](https://github.com/Data-Wise/medfit/pull/713)). The docs gap-analysis packages WP1 ([#709](https://github.com/Data-Wise/medfit/pull/709)) and WP2 ([#710](https://github.com/Data-Wise/medfit/pull/710)) and the #670 follow-ups (#704, #705, #707) shipped in it. [#670](https://github.com/Data-Wise/medfit/issues/670) is closed; Stage 2 (valid comparisons of two-level fits) is [#708](https://github.com/Data-Wise/medfit/issues/708); review follow-ups are [#711](https://github.com/Data-Wise/medfit/issues/711). Still open from December 17: #667, #622, ADR checks C2 and C5, the `abs()` tie label, the review nits and the local branches. CRAN and #635 stay on hold.

### Package work · December 17, 2026

**Merged into `dev` today.** #693 (per-task bootstrap seeds, #686), #695 and its docs follow-up #699 (the #685 floor
warning names a user bound; the only tier-2 run of the day), #697 and #700 (ADR check C4: each tolerance gate's `source`
must name a real planted defect, a clean-side measurement and a margin, with the checker hardened after an independent
review), #701 (the gates agent picks tier 1 or tier 2 from the diff, and `scripts/check-agent-reports.R` refuses a
`Tier: 1` report when a tier-2 trigger matches) and the `.STATUS` records #696, #698 and #702. Local worktrees and
branches were batch-cleaned: only clean, merged items were removed. Per-PR detail is in `.STATUS`.

**Open items.**

1. [#670](https://github.com/Data-Wise/medfit/issues/670): two-level `anova()`, `AIC` and `BIC` accept fits to
   different data and never check cluster partitions. A correctness bug; write the failing test first.
2. [#667](https://github.com/Data-Wise/medfit/issues/667): the `.sem_sign_bounds()` log-scale margin ignores
   cancellation in the bound logs and can prove a feasible branch empty. It touches `R/sem-*.R`, so it needs the full
   local suite and the admission checklist.
3. [#622](https://github.com/Data-Wise/medfit/issues/622): S7 1.0.1 readiness is verified locally; the issue remains
   open for closeout.
4. ADR checks C2 (a plain-ML mean-shift metamorphic test in `test-sem-mean-scale.R`) and C5 (the gate verification
   protocol, not sized: it depends on the open N-8 decision).
5. The `abs()` tie label in `.sem_floored_bound_kind()`: a pinned `lb == ub` variance can read "lower" instead of
   "upper" by one rounding step. A label only; it needs an `R/sem-optim.R` change (risk file), so it waits for the next
   change to that file.
6. Nits left from the #697 and #701 reviews: `scripts/check_selection.py` still shows the full suite for `final`;
   `scripts/check-dev.py` still prints "Run the full source suite separately" on every PASS; `abort(msg, "what")` builds
   a condition class from a suffix that the content trigger cannot match (the path rules catch every such helper
   today); the checker's R1 rule can pass on a mutant word in prose; the "either revision" risk-files case has no
   separate test.
7. Fifteen local branches hold commits that are not in `dev` (for example `claude/ci-parallel-tests-*`,
   `claude/fix-lavaan-074-*`, `claude/plan-multilevel-394-f40512`, `codex/issue360-doc-records`, `probe/ci-timeouts`).
   They are the maintainer's to keep or drop. Worktrees managed by Codex or the desktop app were not touched.
8. On hold: CRAN submission and [#635](https://github.com/Data-Wise/medfit/pull/635).

### Package work · December 15, 2026

[GitHub release 0.23.1](https://github.com/Data-Wise/medfit/releases/tag/v0.23.1)
shipped from main at `32bdf15b` (#658). All four main workflows,
60 local test files and 11 simulation gates passed. The tagged source
installed successfully. The [release site](https://data-wise.github.io/medfit/)
serves 0.23.1 with the source and key asset hashes verified. CRAN submission
remains on hold.

**Numerical conventions ADR.** [PR #662](https://github.com/Data-Wise/medfit/pull/662) merged
`planning/specs/ADR-numerical-conventions-2026-12.md` into `dev` (`c4e8e525`): 11 decisions, N-1 to N-11,
all `proposed`. N-1 has no medfit finding behind it; N-4 and N-8 have one only in part. N-6 and N-7 were checked on 2026-12-15
(R 4.6.2): L'Ecuyer streams are not invariant to `ncores`, so indices are drawn in the parent, and
`testthat_tolerance()` is `1.49e-8`. The detection checks marked "to add" are not scheduled. The ADR changes no
code, test or CI.

### Previous release · 0.23.0

[GitHub release 0.23.0](https://github.com/Data-Wise/medfit/releases/tag/v0.23.0)
shipped from main at `868b5dce` (#643). CRAN submission remains on hold.
See the [release plan](PLAN-partial-rows-in-scope-parity-2026-12-07.md#release-plan-for-0230)
and [task list](TODOS.md).

**Release checks.** All five hosted QC jobs passed for #640. PR #641 moved
routine checks and PR admission to the local Rforge workflow. PR #644
addressed roundoff in the settings comparison tests before release.

**Included in 0.23.0.** The ML-family updates include MLMVS,
fit settings and comparisons, the robust comparison warning and the D1
partial `fixed_x` correction (#630). The `logLik` note (#632), drift watch
(#633), parity test (#634), known-issue guidance (#636) and monthly QC
split (#637) also merged.

**Yazd website · December 13, 2026.** [PR #639](https://github.com/Data-Wise/medfit/pull/639)
merged into `dev` at `17279bff`. The design shipped with 0.23.0.
The [windcatcher and icons](../pkgdown/brand/README.md) accompany an
example-first homepage with a Persian star pattern. Code blocks use pale
jade in light mode and midnight indigo in dark mode. Readers can follow
the system theme or save a preference. The [pkgdown deployment](https://github.com/Data-Wise/medfit/actions/runs/49340729387)
succeeded on main.

**Homepage and documentation in 0.23.1.** PR #645 added a results panel and
package badges. PR #646 included available badge values in accessible link
names. PR #647 extended the 24 px minimum link height to desktop model cards.
The merged build passed all five headless accessibility cases. Manual
contrast review remains open. The comparison article uses tagged probmed
0.5.0 (#651, #657).

**Maintenance**

**[S7 1.0.1 readiness](PLAN-s7-1.0-readiness-2026-10-17.md) verified locally.**
All 190 registry pairs matched S7 0.2.2 before and after reload. No S7
compatibility patch is indicated. [#622](https://github.com/Data-Wise/medfit/issues/622)
remains open for closeout.

**Monthly QC.** The [#637 branch run](https://github.com/Data-Wise/medfit/actions/runs/49071579201)
verified the split across drift, reliability and three rest shards. The
subsequent local fix limits history metrics to the exact files accepted
by the simulation driver for this run. A crash before writing leaves a
blank metric and a failed verdict. A fresh result still supplies diagnostics
when a gate fails. Hosted verification of this fix remains pending.

**Beyond 0.23.1**

- **0.24.0 design target.** Scope scaled tests for `anova()` and `mbco_sem()` under
  MLR, MLM, MLMV and MLMVS. Comparisons currently warn and use the plain ML
  difference. D1 corrected the single-model statistic.
- D3/D4 remain gated. Define HC3 for recursive observed models, check it
  independently against `sandwich::vcovHC(type = "HC3")` and calibrate
  before considering a default change.

**Deferred.** Keep #635 on hold. Revisit #512 only with a counterexample.
Advanced multilevel work (#394, S4/S5), FIML statistical admission and
IG4/IG6 remain deferred. K2 still needs reader feedback.

### Harness follow-up

**On dev.** [#638](https://github.com/Data-Wise/medfit/pull/638) established
the harness baseline. [#649](https://github.com/Data-Wise/medfit/pull/649)
added [advisory check selection](specs/workflow/SPEC-check-selection.md)
for Codex and Claude Code. [#652](https://github.com/Data-Wise/medfit/pull/652)
recorded a median 48.5% reduction across five paired prototype runs.
[#653](https://github.com/Data-Wise/medfit/pull/653) shipped the opt-in
two-worker source runner. Both modes matched across 276 files. Serial
remains the default and supplies integration receipts. The live guard,
squash parent and tree checks, and fresh Rforge and serial checks passed
for #653.

**Post-merge verification.** The comparisons in
[#654](https://github.com/Data-Wise/medfit/pull/654) and
[#655](https://github.com/Data-Wise/medfit/pull/655) retained both full runs.
For subsequent eligible edits to the roadmap or status, the harness can
reuse matching full pre-merge evidence and run a fresh install, namespace
load and focused docs tests after verifying the squash parent and tree.
See the [runner instructions](../scripts/README.md#post-merge-checks-for-roadmap-and-status-edits).

**Website publication in 0.23.1.** A main push owns normal publication,
with manual recovery for the current main or dev tip. The production
build and published files passed verification. Local guard tests covered stale writers and manual recovery. Live recovery
and queue behavior remain unverified.

**Release CI.** The [R-devel benchmark](REPORT-r-devel-cache-2026-12-15.md)
found 22–24 minutes of dependency setup on successful cold runs and 70–79
seconds with a restored cache in 0.23.1. Keep the existing pak cache and
revisit a release-window warm-up only if R-devel misses recur. A local
Apple Silicon trial omitting Quarto from the macOS package job matched
all 52 check stages and the smoke test results. pkgdown still uses Quarto.
Verify the macOS job and measure its setup time on the next final release
PR.

**Parked.** The [advisory pilot](PROPOSAL-harness-evidence-2026-12-13.md#advisory-pilot)
stays at 7/10 across both hosts. H2–H3 report and receipt checks remain
advisory. After acceptance, H6 calls for ten consecutive tasks and
considers shared receipts only if at least three duplicates total 30
minutes or more. Strict dev protection and the hosted guard trial remain
separate decisions. The H5 R-setup shortcut remains deferred pending a
required hosted risk check and matching fixtures. See the
[harness proposal](PROPOSAL-harness-evidence-2026-12-13.md) and [task list](TODOS.md).

### Earlier board snapshots

**Reconciliation 2026-12-11 (supersedes the 2026-12-08 entry on the Estimators row, MLMVS, the MLR partial-`fixed_x` defect and the "Open" list).** Evidence: `git log origin/dev`, PRs #624 to #630.
- **Merged to `dev`, unreleased:** #624 (robust-difference warning, grill D9), #625 and #626 (`estimator = "MLMVS"` and its degenerate-scaling guard), #627 (ledger: the HC3-type native SE default is back to gated, D3), #628 (`settings =` argument and the lavaan-difference note in `print()` and `summary()` of `SEMFit`, D5/D6), #629 (the lavaan-comparison Estimators row is scope-aware and reads Supported, D8), #630 (D1: MLR scaled statistic with a partial `fixed_x` subset now equals lavaan's recast; MLM, MLMV and MLMVS run recursive partial subsets; latent, nonrecursive and fixed-or-tied-mean cases stay refused as a scope limit).
- **Known issue (2026-12-12), lavaan 0.7.4:** merged since this entry: #631 (this entry), #632 (the `logLik` note), #633 (the monthly lavaan-drift gate, own `drift` and `drift-issue` jobs) and #634 (the latent constrained mean-parity cell: lavaan 0.7.4 leaves `cp = a*b` violated by 4.35e-7 and reports the lower chi-square 45.620240, medfit's feasible optimum is 45.620254761, medfit is correct; the test bound is relaxed and the feasible optimum pinned). The full suite under lavaan 0.7.4 still showed 38 failures and 3 errors in 8 other files, all passing under 0.7.3 (`compare_lr` fixed-set and retained-null, the LR moves about 1e-5; the `test-twolevel-*` files, where an algebraic equality across levels is no longer detected). They are open in PR #635 and are a **known issue, not a release blocker**: the maintainer's rule is that lavaan is the comparison, not the target, so lavaan-agreement checks become classed warnings, medfit-against-independent-oracle checks stay hard failures, and the two-level adapter keeps only the smallest change that keeps its result correct. The affected tests are local-only, so hosted CI and CRAN checks are not affected; the local full-run receipt records them as a known item. The release is 0.23.0.
- **Lavaan parity table, now 11 Supported, 4 Partial, 5 Unsupported, 1 Different by design:** the Estimators row is Supported with the in-family scope stated (ML, MLR, MLF, MLM, MLMV, MLMVS; least-squares and categorical estimators are out of scope).
- **Open:** (1) DONE, #632 merged: `print()` and `summary()` of `SEMFit` flag a `logLik` not comparable with lavaan for endogenous-product fits; (2) DONE: the monthly lavaan-drift watch. The monthly-only gate `lavaan-drift` (`tests/sim/lavaan-drift-gate.R`) compares the current CRAN lavaan with the expectations in `tests/sim/lavaan-drift-expected.csv` (95 items, recorded with lavaan 0.7.4: version, resolved defaults per probe case and estimator, information flips, the ML-family statistics and SEs on a fixed-seed fixture) and re-runs the live medfit-against-lavaan probes; in `qc-monthly` the gate runs in its own `drift` job and a `drift-issue` job opens one deduplicated issue per drift (a timed-out `rest` shard cannot stop either; the `rest` gates themselves now run in three time-balanced shards, `rest-1` to `rest-3`, so the monthly record is complete: a single `rest` shard had reached 74 of 75 min on 2026-12-02 and timed out with the two newest gates; known limit, not fixed: a gate that crashes before writing its result file is still listed FAIL (and alerts), but `qc_metrics()` then reads the committed baseline file for its metric, so that row's metric is stale; a fix needs a run-stamped result check and a hosted run), and a lavaan version bump also fires the existing environment issue. Re-record with `Rscript tests/sim/lavaan-drift-gate.R --record`; (3) the scaled difference test for `anova()` and `mbco_sem()` under MLR, MLM, MLMV and MLMVS (not implemented); (4) D3/D4: the HC3-type default stays gated until the definition for recursive observed models is derived and checked against `sandwich::vcovHC(type = "HC3")`, then a calibration study; (5) the QA observation that MLR sandwich SEs ran too small under heavy tails is unverified, no task; (6) MLM, MLMV and MLMVS with an intercept equality differ from lavaan by 1e-3 to 4e-3 (pre-existing, no task); (7) the release grouping (the 0.22.2 CRAN upload stays held for CRAN's email; D1 to D9 bundle as 0.23.0, the maintainer's call).

**Reconciliation 2026-12-08 (supersedes the 2026-12-07 entry on lavaan parity and open work).** Evidence: `git log origin/dev`, PR #623, the plan `PLAN-partial-rows-in-scope-parity-2026-12-07.md`.
- **Merged to `dev`, unreleased:** PR #623 (`9a729eaa`, squash, 2026-12-08): `estimator = "MLF"`, `"MLM"` (Satorra-Bentler) and `"MLMV"` (scaled-and-shifted) in the native sem engine, new `glance()` column `shift_parameter` (MLMV only), the `mlfamily` gate (148 rows, 13 mutants) and the lavaan oracle probe `planning/studies/ml-family-probe/`. Full suite on the PR head: FAIL 0, PASS 24417. Two independent adversarial reviews found no blocker; their findings were fixed before the merge. The OpenBLAS platform run waits for the release PR to `main`.
- **Lavaan parity table, now 10 Supported, 5 Partial, 5 Unsupported, 1 Different by design:** the Estimators row stays Partial (MLMVS, least-squares and categorical estimators are not offered); the "Nested model comparison" row moved to Partial because `anova()` and `mbco_sem()` on MLR, MLM and MLMV fits are the plain ML difference while lavaan's `lavTestLRT` scales it (not implemented).
- **Decisions (maintainer, 2026-12-07):** "full support" means everything lavaan offers for continuous path models inside medfit's mediation scope (categorical outcomes, multiple groups, three-level and random-slope two-level, latent means out of scope); a row whose remaining gaps are out of scope may read Supported with the scope stated; the product-term global test stays `NA` (lavaan reports the restricted statistic, which tests one omitted path).
- **Reviews (2026-12-08, later):** two independent adversarial reviews (Opus, Codex) of the plans and derivations found blockers in the partial-`fixed_x` and HC3 decisions. The partial-`fixed_x` fix now has an exact oracle (lavaan recast model) for the nuisance-saturated recursive case; the HC3-type sandwich default is gated on an unresolved definition (research, kept private) and a calibration study and needs a maintainer re-decision; the QA SE/SD ratios and lavaan difference-test figures are unreplicated. See `planning/specs/GRILL-open-items-after-623-2026-12-08.md` (rows marked [revised]).
- **Open:** (1) MLMVS, the last in-family estimator (PR in flight on `feature/mlmvs`, not merged; the Estimators row stays Partial under its live probe, so the flip to Supported with a stated scope is a separate decision); (2) the scaled difference test for `anova()` and `mbco_sem()` under MLR, MLM and MLMV; (3) MLR returns a wrong scaled statistic for a partial `fixed_x` subset (factor 1.599 against lavaan's 0.655 on one model, found by QA; MLM and MLMV refuse that case): a released-estimator defect with no task yet; (4) a QA observation that medfit's MLR sandwich SEs ran too small under heavy tails in a 600-replication check: not verified, no task; (5) next rows of the plan: product-term class widening, the cheap two-level lifts (`fixed_x`, `meanstructure`, expected information), then FIML (unauthorized). CRAN, K2 reader sessions and the other items of the 2026-12-07 entry are unchanged.

**Reconciliation 2026-12-07 (supersedes the board entries of 2026-11-21 to 2026-11-27 on open work, the lavaan-parity "next" line and every "CRAN hold (#83)" statement).** Evidence: `git log origin/dev`, `.STATUS`, the CRAN check page read 2026-12-08 04:50 CET, Gmail read 2026-12-07.
- **Released, GitHub-only:** 0.22.0 (tag `v0.22.0` at `e419c1f7`, release PR #587, 2026-11-29): the native between-level variance default is retained after the S4b evaluation, and P2(b) is closed by keeping the `NA` global test for product models with an endogenous factor (population argument in `PLAN-lavaan-parity-0.21.0-2026-11-24.md`; a replacement test is optional future research). 0.22.1 (tag `v0.22.1` at `0eb6f0e7`, #592, 2026-11-29): mobile homepage and upgrade documentation. 0.22.2 (tag `v0.22.2` at `8473a63f`, #597, 2026-12-01): a test-only fix, with `R/`, `man/` and `NAMESPACE` identical to 0.21.3 (#594, #595). `dev` is 0.22.2.9000.
- **CRAN:** accepted 0.21.3 (published 2026-11-28), so the #83 hold is superseded. Later releases stay GitHub-only until a submission. The five 0.3.2 rows (the S7 issue, deadline 2026-12-11) read 0.21.3 OK on 2026-12-06. Three macOS rows (`r-release-macos-x86_64`, `r-oldrel-macos-arm64`, `r-oldrel-macos-x86_64`) still ERROR on 0.21.3 at `test-sem-product-token.R:162:3`, the locale-sort test that 0.22.2 skips through `collation_is_c()`; the fix is unproven until CRAN rechecks. The upload from the detached tag `v0.22.2` is the maintainer's and waits for CRAN's email (decided 2026-12-06); no reply to the 2026-12-02 email as of 2026-12-07.
- **Lavaan parity** (the feature table in `vignettes/articles/lavaan-comparison.qmd`, 21 rows; a test checks each status against a live probe): 11 Supported, 4 Partial (estimators, missing data, product terms, two-level), 5 Unsupported (several modifiers on one term, multiple groups, categorical outcomes, fit indices, standardized estimates and the rest), 1 Different by design (information matrix). The parity plan holds no open implementation task. Postponed and unscheduled: fit indices (T2) and their scaled forms, modification indices (T5), T1, T3, T4, the P3 two-level refusal lifts; not planned: multiple groups and categorical outcomes (backlog B3); latent means wait for 1.0. A later plan must pick up fit indices first and re-triage; it is unwritten.
- **Open:** the CRAN upload and the macOS recheck above; K2 reader sessions for the website; unchanged: FIML statistical admission unresolved, S4 and S5 NO-GO (issue #394), IG4 and IG6 NO-GO. The branch audit rows 7 and 9 of `PLAN-followups-0.22.2-2026-12-01.md` wait on the maintainer.

**Reconciliation 2026-11-21 (supersedes the 2026-11-17 line on open work).** Merged to `dev` since 0.19.0, all
experimental and unreleased: the multilevel remainder's sim-independent tasks
([plan](PLAN-multilevel-remainder-2026-11-18.md)): U1 tolerances (#482), U3 three-way oracle (#483), the U2 and S4-dec
decisions, S4a native two-level fit (`fit_sem(cluster = )`; #486, #489, #491 to #493, refusals #495), IG2 cluster-robust
SEs (#499), IG3 T-A `mbco_sem()` on two-level fits (#501) and T-B `twolevel_equal_indirect()` (#502, #505, #507);
sem-engine wording (#496, #497); ADR 4b boundary evidence (#509). The few-clusters study ran T5 (#480, #490) and T6
(#484, #485; 169,000 datasets on Hopper). **Next release gate:** M2 decided 2026-11-21, T7 dropped -> T8 (U4
package) -> release checklist; S4b is out of the next release (decided 2026-11-21). Deferred: two-level `compare_lr()` (IG3 D6), serial two-level
mediators (IG5s, decision only). Unchanged: IG4 and IG6 NO-GO, FIML admission unresolved, CRAN on hold (#83). Open PR:
#470 (rforge non-publishing branch).

**Reconciliation 2026-11-23 (supersedes the 2026-11-21 line on open work and the release gate).** Merged to `dev` since
2026-11-21: T8, the few-clusters decision table and U4 package (#520; U4 marked met, with limits: no cluster-bootstrap
arm beyond six pilot cells, the lavaan P1 arm a proxy); the 0.20.0 release grill (#521,
[decisions](DECISIONS-0.20.0-release-grill-2026-11-23.md), R20-1 to R20-5); the few-clusters note and the Known limits
draft (#522); the local verification runner (#519) and the rforge non-publishing branch declaration (#470). Listed as
merged-dev on 2026-11-23, released in 0.20.0 on 2026-11-24: S4a (#486, #489, #491 to #493, #495), IG2 (#499), IG3 (#501, #502, #505, #507) and T8 (#520). **0.20.0 is
released** (2026-11-24, tag `v0.20.0` at `4739e8e7`, release PR #526; authorized by the maintainer in words on 2026-11-23, "Release"): checklist
[PLAN-0.20.0-release-checklist-2026-11-21.md](PLAN-0.20.0-release-checklist-2026-11-21.md). Still out of it: S4b
(next cycle), T7 (dropped), two-level `compare_lr()`, serial two-level mediators (IG5s); IG4 and IG6 NO-GO, FIML
admission unresolved, CRAN on hold (#83).

**Board 2026-11-26 (0.21.1 released).** Released in 0.21.1 (tag `v0.21.1` at `0bca3ee5`, release PR #556, GitHub-only; 14 hosted checks green, `main` CI green, tagged-install smoke passed): no R changes since 0.21.0; the 17 longest test files skip on CRAN, test warnings removed (#553), cookbook recipe 25 (#552). `dev` is 0.21.1.9000 (back-merge). CRAN: 0.21.1 is not yet submitted (a 0.21.1.9000 upload from `dev` was confirmed by mistake and a withdrawal email was sent 2026-11-26; resubmit from the tag, record in `PLAN-0.21.1-release-checklist-2026-11-26.md` R10); #557 and #558 (stray `testthat-problems.rds` removed from `dev`). CI speed in flight: parallel test workers (T3), `gates (rest)` sharding (the release-PR critical path, 58 to 97 min), research note on a branch. Next: parallel test workers (T3 of `PLAN-ci-test-speed-2026-11-25.md`), 0.22.0 per `PLAN-lavaan-parity-0.21.0-2026-11-24.md`.

**Board 2026-11-26 (0.21.0 released).** Released in 0.21.0 (tag `v0.21.0` at `cc84770c`, release PR #545, GitHub-only; all 14 hosted
checks green on the release PR head, `main` CI green, tagged-install smoke passed, CRAN on hold #83): P1a `estimator = "MLR"` with the
Yuan-Bentler scaled chi-square (#542), P2(c) classed product refusals (#540), and tooling and CI (#536, #538, #539, #541, #544, #547).
`dev` is 0.21.0.9000 (back-merge). Next per `PLAN-lavaan-parity-0.21.0-2026-11-24.md`: 0.22.0 (P2(b), P3 lifts) [superseded 2026-12-07: 0.22.0 closed P2(b) and deferred the P3 lifts; see the 2026-12-07 reconciliation]; CI and test speed:
`PLAN-ci-test-speed-2026-11-25.md` (T0 done).

**Board 2026-11-24 (0.20.0 released).** Released in 0.20.0 (tag `v0.20.0` at `4739e8e7`, GitHub-only; hosted checks green on the
release PR head, tagged-install smoke passed): S4a native two-level fit (experimental), IG2 cluster-robust SEs, IG3
`mbco_sem()` and `twolevel_equal_indirect()`, and T8 (the few-clusters records, not shipped code). `dev` is 0.20.0.9000 (back-merge #531).
Not released: S4b (next cycle), T7 (dropped), two-level `compare_lr()`, serial two-level mediators (IG5s); IG4 and IG6
NO-GO, FIML admission unresolved, CRAN on hold (#83). The release-ordering policy is in
[PLAN-development-throughput-2026-11-23.md](PLAN-development-throughput-2026-11-23.md) (#529).

**Reconciliation 2026-11-17 (supersedes the 2026-11-15 line that IG1 to IG7 and any 0.19.0 scope are
unauthorized).** IG5, parallel mediators in the lavaan two-level adapter (`TwoLevelParallelMediationData`,
experimental), is **merged-dev** (#458 to #465). The few-clusters design-study plan (#464) and harness (#467 to
#469) are merged-dev, internal and not shipped; the study has no results. **0.19.0 is released** (tag `v0.19.0` at `2c334734`,
release PR #472, GitHub-only; IG5 is released),
authorized 2026-11-17 ([checklist](PLAN-0.19.0-release-checklist-2026-11-16.md), decisions
[R19-1 to R19-5](DECISIONS-0.19.0-release-grill-2026-11-16.md)). Not in 0.19.0: IG6 and IG7, solver work D-14 and
D-6, serial two-level mediators, FIML statistical admission, CRAN. Open: issue #394 (S4 and S5, NO-GO as written).

**Reconciliation 2026-11-15 (supersedes the release rows below).** 0.17.0 (tag `v0.17.0` at `6b9a943c`,
2026-11-12) and 0.18.0 (tag `v0.18.0` at `6d226fb1`, 2026-11-14) are released, GitHub-only; CRAN stays on hold
(#83). Every row of the 2026-11-11 table marked merged-dev is now **released** in 0.17.0, still numerically verified,
not statistically admitted where it says so; the two-level API is experimental. The 0.17.0 checklist is complete except R6:
its book render passed 2026-11-15 against v0.18.0 only, number checks not run, so R6 is not met for 0.17.0 (no waiver recorded). Closed since: Dependabot #381, #320 (docs only: #453, #454; a
known external-engine limit) and #369. Open: issue #394 (S4 and S5, NO-GO as written). Not authorized and
unscheduled: FIML statistical admission, the multilevel gaps IG1 to IG7, the FIML efficiency baseline, CRAN, and
any 0.19.0 scope.

The 0.16 release/test/docs milestones are complete. Do not reopen them from
historical checklists. Current dispositions:

**Reconciliation 2026-11-11 (delivery states, from `git log origin/dev`).** The statements below that FIML expansion
(FI-G0 onward) is planned or unauthorized are history: the stages are merged to `dev`. `origin/main..origin/dev` is 234 files
(+26,472 / -6,695 lines) with the version still 0.16.0. Nothing below is released or statistically admitted.

| Work | Delivery state | Merged as |
|---|---|---|
| Release guard: every non-`NULL` FIML `source_fit` refused with `medfit_error_fiml_inference_unavailable` | merged-dev | #382 |
| FI-G0 kernel, FI-G1 one or two covariates, FI-G2 parallel mediators | merged-dev, numerically verified, not admitted | #383, #384 |
| FI-G3 serial mediators, saturated and chain, 0 to 2 covariates; serial print and summary | merged-dev, numerically verified, not admitted | #385 to #390, #392 |
| Two-level mediation, lavaan adapter (#394 S0 to S2): class, extraction, effects, `twolevel_statistic()`, O8 oracle, lavaan floor 0.7-3 | merged-dev | #395, #396, #397, #400, #402 to #405 |
| Two-level hardening and the contrast rule (unless both `a` and `b` are equated) with numeric equality detection | merged-dev | #412, #415 |
| Docs: site audit, workflow and architecture guides, `CONTRIBUTING.md`, condition-docs guard; the book moved to a private repository | merged-dev | #393, #403, #410, #416, #417 |
| CI: lint, pkgdown and risk-tier pinned to `ubuntu-24.04`; lint timeout 35 minutes | merged-dev | #411, #414 |
| Native two-level fitter (S4) and latent mediators (S5) | NO-GO as written; not started | issue #394 |
| Multilevel implementation gaps IG1 to IG7 (register, unblock conditions U1 to U5) | planned, nothing authorized | `PLAN-multilevel-implementation-gaps-2026-11-11.md` |
| FIML statistical admission (stage 0 and the 11 variants) | unresolved; nothing submitted | `PLAN-FIML-statistical-admission-2026-11-01.md` |
| 0.17.0 release | **released 2026-11-12** (tag `v0.17.0` at `6b9a943c`); 0.18.0 released 2026-11-14 | `PLAN-0.17.0-release-checklist-2026-11-11.md` (complete) |

Open on 2026-11-11: Dependabot #381; issues #320 and #394. On 2026-11-15 only #394 (retitled to S4 and S5) is open.

1. **Roadmap reconciliation merged via PR #377 (2026-10-31):** one current board and
   [clause-level issue dispositions](ISSUE-369-reconciliation-2026-10-31.md).
   Issue #369's follow-through is recorded in its 2026-11-15 closure section: #249
   closed 2026-11-11, its solver and standardization clauses are decided (ADR D-14,
   D-6) but not implemented, and #320 remains a known external-engine limitation. FI-B1/FI-B2 are merged to dev; model-expansion implementation is not authorized.
2. **Next-release FIML expansion, planning only:**
   **FIML inference and observed-model expansion**
   ([paired plan](PLAN-FIML-inference-and-observed-models-2026-10-31.md)):
   FI-B0 contract -> FI-B1 incomplete-row bootstrap -> FI-B2 joint Gaussian
   parameter draws -> FI-G0 generic kernel -> FI-G1 covariates -> FI-G2 parallel
   -> FI-G3 serial. The 11-variant registry includes correlated parallel residuals
   and covariate combinations; every variant needs separate admission evidence.
   **Q12 recorded:** target >=90% per-cell and >=80% complete-stage admission
   power at true coverage .95 / interval availability .98, with lower-performance
   sensitivity reporting; rejection floors are unchanged. **Q13 recorded:**
   first admit inference for the existing simple FIML model, then admit each of
   the 11 approved variants through its own complete, preregistered stage. No
   pooling away failed cells or treating unadmitted variants as supported.
   The [expansion plan](PLAN-FIML-next-release-model-expansion-2026-11-01.md)
   breaks FI-G0 into bounded steps before covariates, parallel and serial models.
   **FI-G0 to FI-G3 status (2026-11-11):** bounded FIML fitting and extraction for
   one or two covariates, two parallel mediators and two-mediator serial models are
   merged into dev (PRs #383, #384, #385 to #392; `git log` has the commits);
   statistical admission is still pending (the models are verified against lavaan,
   not calibrated for coverage) and source-fit intervals stay withheld.
   The [stage-0 guard design](PLAN-FIML-stage0-release-guard-2026-11-01.md)
   addresses a candidate if simple-model inference remains unadmitted; the
   [admission plan](PLAN-FIML-statistical-admission-2026-11-01.md) retains the
   separate statistical decisions and deferred studies.
   The [FI-B0 checklist](DECISION-FI-B0-existing-model-inference-2026-10-31.md)
   now fixes the API/failure/test contract and three bounded numerical/resource
   defaults. Local read-only review found no blocking design findings; no runtime
   checks were run. The maintainer authorized bounded implementation on 2026-11-01 MST:
   `medfit-implementer` owns code/tests and `medfit-oracle-qa` owns independent QA. The large simulation grid, timing pilot and statistical
   resource agreement are deferred. Q12 and Q13 are recorded (above); the stage-0
   admission study itself is unauthorized, unscheduled and unbudgeted, so
   admission for release stays unresolved.
   PR #377 merged the prior planning packet as `da0d9edc`; `ff200ee9` reconciled
   its status. PR #378 merged the reviewed FI-B0 follow-up into dev as
   `5e845007`; bounded FI-B1/FI-B2 implementation then merged as #379
   (`0bd99134`). Expansion (FI-G0 onward) remains unauthorized, and FI-G0 must
   not merge to dev before the stage-0 decision (plan finding R2).
   The [evidence index](studies/fiml-inference-gates/README.md) distinguishes
   the preserved historical packet hashes from current reconciliation hashes.
   The [bounded execution plan](PLAN-FIML-bounded-inference-implementation-2026-11-01.md)
   preserves the implementation and verification history; statistical studies and release remain unauthorized.
   The separate eight-cell
   [FIML efficiency baseline](PLAN-FIML-release-and-missing-data-followups-2026-10-30.md#d-computational-efficiency-baseline-measurement-before-optimization)
   retains 32 fits per implementation, 64 total with lavaan. No meaningful
   repeated-workflow bottleneck means stop optimization and reassess; no release
   just for a benchmark. It is not a prerequisite for inference design and does
   not cover inference validation. An unaffordable inference pilot requires an
   explicit rebudget/defer decision or a separately authorized measured
   optimization task; it does not silently reopen performance work.

2b. **Multilevel mediation (2026-11-11):** the lavaan two-level (1-1-1) adapter
   (`TwoLevelMediationData`, `twolevel_statistic()`; PRs #396, #397, #400, #403 to
   #405), its hardening (#412) and the contrast rule (#415: the contrast is `NA` only
   when both a and b are equated across levels) are on dev, unreleased. Next steps:
   the contrast rule is done; **S4** (native two-level fitter) and **S5** (latent
   mediators in a two-level model) stay NO-GO as written, per the literature review
   (`specs/LIT-multilevel-sem-gaps-2026-11-11.md`); planning release 0.17.0 is
   not authorized. Implementation gaps (S4, S6, two-level tests, random slopes, more than one mediator) and the conditions
   that unblock S4 are registered in `PLAN-multilevel-implementation-gaps-2026-11-11.md`. The ten-chapter book is a separate private repository, not linked
   from this tree or the website.

3. **Separate ownership:** missingmed reconciles its existing consumer checkpoint
   against the released tag before a thin FIML adapter is considered. Raw-data
   diagnostics are an independent additive scope; MI/IPW/sensitivity views follow
   separately. medfit success does not close missingmed acceptance gates.
4. **Deferred, unassigned:** fixed-X/weighted FIML, robust/expected SEs,
   profile/MBCO, latent/categorical/multilevel/interaction FIML, correlated serial
   disturbances, unbounded graphs, caching/parallel optimization and CRAN each
   require their own scope and authorization. Row bootstrap, parameter draws
   and the 11 observed-Gaussian variants are now planned design above, not
   deferred and not shipped. Existing complete-data support implies no FIML support.
5. **Progress contract (FI-TRACK, planned only):** use namespaced task IDs,
   per-model/method evidence and separate check outcomes from delivery states.
   Distinguish locally verified, merged-dev, merged-main, released and
   reverted/withdrawn; each completion state requires its named gate/review and
   source/merge/release receipt. Reconcile this board, the active plan, `.STATUS`
   and support claims at checkpoints. No percentage or optimizer success proves
   admission; no new hosted job or automatic issue/publication action is implied.

### Ordered delivery roadmap

Roadmap reconciliation merged through PR #377. The
[FI-B0 implementation checklist](DECISION-FI-B0-existing-model-inference-2026-10-31.md)
was reviewed and integrated into dev through PR #378.
It names the backward-compatible inference entry point, independent checks and
bounded verification limits. FI-B1/FI-B2 subsequently passed local verification
and merged through PR #379. Affordability and statistical admission remain
untested; no admission study ran.

| Order | Milestone and scope | Accountable owner | Completion criterion | Current state |
|---|---|---|---|---|
| 1 | FI-B0: existing-model inference contract and verification scope | Maintainer decides; planning agent drafts | Reviewed bounded API/failure/test contract and local verification limits; existing defaults preserved; statistical admission tracked separately | Reviewed contract merged via #378; bounded execution authorized 2026-11-01 |
| 2 | FI-B1 / FI-B2: row-bootstrap and Gaussian parameter-draw intervals for the existing simple FIML model | `medfit-implementer`; `medfit-oracle-qa`; `medfit-docs`; `medfit-gates` | Each method passes its complete admission stage, regression/local gates, documented limits and executed teaching example | **Delivery state: merged-dev, not admitted, not released; criterion not yet met.** Local numerical QA and verification passed in #379. Public source-fit route refused fail-closed by the guard merged as #382 |
| 3 | FI-G0 / FI-G1: generic preparation, then one/two continuous covariates | Implementation owner; independent oracle QA | Old-model behavior preserved; each covariate variant independently admitted with extraction and both interval methods; refusal tests for unadmitted topologies pass before each slice merges to dev | **merged-dev, numerically verified with independent QA (#383, #384), not admitted, not released**; the stage-0 concern was answered by the #382 guard (`PLAN-FIML-stage0-release-guard-2026-11-01.md`; the 2026-11-07 decision is in a planning file not yet on `dev`) |
| 4 | FI-G2: two parallel mediators, 0-2 covariates, independent/correlated mediator residuals | Implementation owner; independent oracle QA | Each of six variants independently admitted; full effect covariance and both interval methods verified | **merged-dev, numerically verified (#383, #384), not admitted, not released** |
| 5 | FI-G3: two serial mediators, 0-2 covariates, independent disturbances and declared shortcuts | Implementation owner; independent oracle QA | Each of three variants independently admitted; every-path totals and both interval methods verified | **merged-dev, numerically verified (#385 to #390, #392), not admitted, not released** |
| Each stage | FI-TRACK / FI-DOCS / review checkpoint | Stage owner; docs owner; independent reviewer | Evidence, roadmap/status and support matrix agree; help/site/minibook match admitted scope | Required within the stage, not a new audit campaign |

Stage owners must be assigned before activation; roles above are responsibilities,
not claims that agents are running. The approved 11-variant expansion remains
two covariate + six parallel + three serial variants, in addition to inference
for the already released simple model. A separate complete admission decision
is required for each stage; one passing stage does not admit the rest.

**Execution:** bounded FI-B1/FI-B2 implementation and local verification authorized on
2026-11-01 MST. Code/tests: `medfit-implementer`; independent QA: `medfit-oracle-qa`.
The active plan records gates, docs ownership and cumulative resource limits.
The frozen numerical checks pass all 78 paired native/lavaan comparisons (156 public fits).
They establish fixture-level agreement, not coverage calibration or general affordability.
Earlier failed gates and verification deviations remain in the execution plan; the later local verification passed.
**Integration:** planning PR #378 and implementation PR #379 merged to dev; statistical simulation/admission and release remain deferred. FI-G0 to FI-G3 later merged to dev behind the #382 guard (see the 2026-11-11 reconciliation above).
Version assignment follows accepted capability and a separate release decision;
no feature date, release or dev-to-main merge is authorized here. The
efficiency baseline stays separate; robust SEs, likelihood-based inference and
the other deferred scopes above are not prerequisites for this roadmap closeout.

### Historical release sequence and backlog

The original week-by-week plan is complete. Entries below preserve release/design
history; old dates or incomplete task references are not the current queue:


1. ~~Release 0.6.0 (Ext D module 1)~~ — done 2026-10-09; see `planning/specs/PLAN-multilevel-mediation-2-1-1-2026-10-08.md` and `.STATUS`. Module 2 (1-1-1, random slopes) follows
   Literature review, gaps and ideas for multilevel SEM (2026-11-11): `planning/specs/LIT-multilevel-sem-gaps-2026-11-11.md`.
2. ~~Release 0.7.0 (native SEM engine)~~ — done 2026-10-10; see `planning/specs/PLAN-medfit-0-7-0-release-2026-10-10.md` and `.STATUS`.
3. ~~0.8.0 to 0.10.0 (native SEM hardening, nonlinear constraints, mean structure and `fixed_x`, the `:` product term and four-way)~~ — done 2026-10-11 to 2026-10-14; see `.STATUS`.
3b. ~~**0.11.0 to 0.13.0**~~: released 2026-10-17 to 2026-10-24 (GitHub-only; see `.STATUS`). 0.11.0: factor covariates, S7 compatibility, the #213 fix, the native gates in `tests/sim/run-gates.R`, and dropping the "experimental" label; see `planning/PLAN-0.11.0-scope-2026-10-16.md`. The old note that release/T5e/T6 were open is historical; consult the completed release plan for their final dispositions.
3c. ~~**0.14.0 (released 2026-10-24; 0.14.1 on 2026-10-26): native defaults, warn half.**~~ `fit_sem()` warns once per session when
    `fixed_x` or `meanstructure` is unset; `options(medfit.native_defaults = "0.15")` opts in to the new defaults
    (lenient `fixed_x` subset); pinned-SE fix (R-1); `compare_lr()` accepts `fixed_x` and saturated means in lavaan
    and OpenMx; the native-defaults oracle matrix gate (557 rows, 0 block). T1 to T9 merged (#315-#328), Checkpoints
    A and B approved; T10 and Checkpoint C done (release). Plan:
    `planning/PLAN-0.14.0-native-defaults-2026-10-24.md`.
3d. **0.15.0 released (2026-10-26):** native fixed-X/meanstructure defaults
    flipped; see `PLAN-0.15.0-native-defaults-flip-2026-10-26.md` and NEWS.
3e. **0.16.0 released (2026-10-31 UTC):** bounded FIML, covariance/sign-branch
    corrections and public docs/Chapter 8 shipped. The obsolete defaults option
    was removed. See `PLAN-0.16.0-GitHub-release-2026-10-30.md` for final evidence;
    `SCOPE-0.16-FIML-2026-10-30.md` retains its bounded inclusion contract.
3f. **0.17.0 released (2026-11-12):** the lavaan two-level (1-1-1) adapter, the contrast rule, FIML for covariates,
    parallel and serial mediators (not admitted); see `PLAN-0.17.0-release-checklist-2026-11-11.md`.
3g. **0.18.0 released (2026-11-14):** the sem engine name (`"native"` kept as an alias), `sem_control()`,
    two-level `source_version`, renamed sem engine pages with redirects; see NEWS.
4. **Historical CRAN trigger** — the old 0.5.0 trigger is superseded by the current explicit CRAN hold; no submission is authorized.
5. **Ext C.1 (CMAverse)** — blocked; see `planning/EXTENSIONS-PLAN-2026-06-03.md`
6. **Categorical variables (backlog, added 2026-10-17, none scheduled; each needs a named consumer and an independent oracle before it starts):**

| Item | Today | Why it is its own piece of work | Size |
|---|---|---|---|
| B1 Treatment with k > 2 levels | refused with a numeric error (D9 in `planning/specs/SPEC-native-factor-covariates-2026-10-14.md`); two levels at a time as a 0/1 column | k − 1 `a` paths, so NIE, NDE and PM are defined per contrast against the reference level (relative indirect effects); new classes or a contrast argument on the effect generics; gates against hand-coded dummies and the glm route. The most requested of the three; start with a GRILL on the contrast definition | M-L |
| B2 Categorical mediator | refused, same D9 | the same, on the `b` side, and the interaction and four-way decompositions need a definition for a dummy mediator block | M-L |
| B3 Binary or ordinal endogenous variables in the native engine | the native engine is Gaussian ML; binary and count variables go through `fit_mediation(engine = "glm")`; ordinal is supported by no engine | a different estimator (thresholds, probit or polychoric likelihood, WLSMV-style standard errors): a new likelihood, information and gate layer, with lavaan `ordered =` and OpenMx as oracles | L, weeks |

   Adding B1 to B3 later is additive: each turns a refusal into a feature, so none breaks the API frozen when the label dropped. Documented workarounds: `vignettes/articles/model-native-factors.qmd` (Limits).

---

## Open Questions

1. **Should we include OpenMx extraction in MVP?**
   - Pro: RMediation uses it
   - Con: Adds complexity
   - **Decision**: ~~Include if straightforward, defer if complex~~ **RESOLVED: Postponed to future release**. Focus MVP on lm/glm and lavaan.

2. **Should MVP include parallel bootstrap?**
   - Pro: Performance benefit
   - Con: Additional testing complexity
   - **Decision**: Include, it's straightforward

3. **CRAN submission timing?**
   - Option 1: Submit medfit to CRAN before integration
   - Option 2: Submit after probmed integration
   - **Decision**: ~~After probmed integration (reduces risk)~~ **Superseded**: medfit reached CRAN first (0.2.1, then 0.3.2 on 2026-07-23); probmed followed as a dependent

---

## Historical status snapshot (2026-10-10; superseded)

This retained snapshot is not the current queue or a live deployment receipt.
Use the [Current board](#current-board) for priorities and release dispositions.

**Historical status**: ✅ ALL MVP PHASES COMPLETE + Extensions A, B, C COMPLETE (v0.4.0) + D8(b) (v0.5.0, GitHub + r-universe) → v0.3.2 on CRAN

**Completed**:
- ✅ Phase 1: Package Setup (CI/CD, documentation, Dependabot)
- ✅ Phase 2: S7 Class Architecture (MediationData, SerialMediationData, BootstrapResult)
- ✅ Phase 2.5: Comprehensive Quarto Documentation (4 vignettes, pkgdown website)
- ✅ Phase 3: Model Extraction (lm/glm and lavaan methods)
- ✅ Phase 4: Model Fitting (GLM engine, formula interface)
- ✅ Phase 5: Bootstrap Infrastructure (parametric, nonparametric, plugin, parallel)
- ✅ Phase 6: Generic Functions (coef, vcov, confint, nobs, nie, nde, te, pm, paths, tidy, glance)
- ✅ Phase 6.5: ADHD-Friendly API (med, quick functions)
- ✅ Phase 7 (Ext B): VanderWeele four-way interaction — `InteractionMediationData`, lm/glm + lavaan extraction, delta-method CIs. PRs #38/#39/#40 merged to dev.
- ✅ Phase 7's structural sibling, Ext A (parallel mediation) — `ParallelMediationData`, lm/glm + lavaan extraction, vignette. PRs #34/#36/#37 merged to dev.
- ✅ Phase 8: Polish & Release — v0.3.2 accepted + published on CRAN (2026-07-23)
- ✅ Phase 7c (Ext C): regmedint engine adapter + `m_star` argument (PR #59) → v0.4.0, tagged and released on GitHub 2026-08-23
- ✅ D8(b): `JointMediationData` + `joint_effects()` (#76/#77, 0.5.0)
- ✅ Post-0.4.0 (0.5.0, released 2026-09-25): `mediation_demo` (#62-#67), effect SEs for all classes (#69-#75), Methods and Formulas article (#79), four-way factor covariates (#78), joint SEs with `data =` (#80), serial total effect (#81, behavior change), `confint()` path alias lookup (#82, behavior change); articles evaluate at site build

**Historical availability (2026-10-10)**:
- 🚀 v0.3.2 live on CRAN (known bugs in pinned #83); v0.5.0 on `main`/GitHub/r-universe
- 🎨 pkgdown site deployed at https://data-wise.github.io/medfit/ (0.5.0, including the Methods and Formulas article)

**Historical future-development notes**:
- Next CRAN release (carries 0.5.0's fixes) — trigger open
- Ext C.1: CMAverse adapter — blocked (not on CRAN; simulation-based effects have no slot)
- Ext D module 2 (1-1-1, random slopes, sigma_ab) / Ext E (longitudinal) — brainstormed, not spec'd; Ext D module 1 is built (see Next Actions)
- Phase 7b design (estimation-engine UI) has no standalone increment; `decompose()` shipped, no `Decomposition` class

**Historical review trigger**: after 0.8.0 (obsolete)
**Snapshot date**: 2026-10-10
**Current-board reconciliation**: 2026-10-31 MDT; inference design remains blocked before implementation.

**Board 2026-11-27 (0.21.3 released).** Released in 0.21.3 (tag `v0.21.3` at `1570f220`, release PR #571, GitHub-only; 17 hosted checks green, `main` CI green, tagged-install smoke passed): no change to what any function returns; 33 more test files skip on CRAN (105 s to 53 s locally) after CRAN's pretest measured the Windows check of 0.21.2 at 11 min. Next: the maintainer's win-builder run and CRAN upload.

**Board 2026-11-27 (0.21.3 prep).** CRAN's pretest of 0.21.2 (tag `v0.21.2`, uploaded 2026-11-27) failed on the Windows check time: 11 min against 10 min, tests 452 s. 0.21.3 skips 33 more test files on CRAN (105 s to 53 s locally); checklist `planning/PLAN-0.21.3-release-checklist-2026-11-27.md`.

**Board 2026-11-26 (0.21.2 released).** Released in 0.21.2 (tag `v0.21.2` at `28e809c6`, release PR #566, GitHub-only; 17 hosted checks green, `main` CI green, tagged-install smoke passed, CRAN-mode check of the tag tarball: 1 NOTE, tests 87 s): no change to what any function returns; the CRAN pretest notes and the S7 issue on 0.3.2 are addressed. Next: the maintainer's win-builder run and CRAN upload.

**Board 2026-11-26 (0.21.2 prep).** CRAN pretest of the withdrawn 0.21.1.9000 upload found the Windows check time and an Rd note, and CRAN has an open S7 issue on 0.3.2 (deadline 2026-12-11), so 0.21.2 is prepared on `feature/release-0.21.2` (checklist `planning/PLAN-0.21.2-release-checklist-2026-11-26.md`); it lands after the CRAN-fix PR. Tag, release and upload wait for the maintainer.
