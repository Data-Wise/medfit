# medfit

<!-- badges: start -->
[![CRAN status](https://www.r-pkg.org/badges/version/medfit)](https://CRAN.R-project.org/package=medfit)
[![Lifecycle: stable](https://img.shields.io/badge/lifecycle-stable-brightgreen.svg)](https://lifecycle.r-lib.org/articles/stages.html#stable)
[![R-CMD-check](https://github.com/Data-Wise/medfit/actions/workflows/R-CMD-check.yaml/badge.svg)](https://github.com/Data-Wise/medfit/actions/workflows/R-CMD-check.yaml)
[![pkgdown](https://github.com/Data-Wise/medfit/actions/workflows/pkgdown.yaml/badge.svg)](https://github.com/Data-Wise/medfit/actions/workflows/pkgdown.yaml)
[![r-universe](https://data-wise.r-universe.dev/badges/medfit)](https://data-wise.r-universe.dev/medfit)
<!-- badges: end -->


<div class="home-hero">

**medfit** fits mediation models and gives you effects with intervals.
`med()` runs the analysis, `quick()` prints it, and `nie()`, `nde()`, `te()`,
`pm()` and `tidy()` read it, for every model from one mediator to a latent variable.

[Where to start](https://data-wise.github.io/medfit/articles/start-here.html)

</div>

## Install

```r
install.packages("medfit",
  repos = c("https://data-wise.r-universe.dev", "https://cloud.r-project.org"))
```

Or from GitHub: `pak::pak("data-wise/medfit")`. Releases up to 0.3.2 are too old for the examples on this site. CRAN published 0.21.3 on 2026-11-28; releases after it (0.22.0 and later) are GitHub releases unless the [CRAN page](https://cran.r-project.org/package=medfit) shows a newer one, and the `"MLF"`, `"MLM"`, `"MLMV"` and `"MLMVS"` estimators need 0.23.0 or later ([what changed](https://data-wise.github.io/medfit/articles/guide-changes.html)).

## Start here in 60 seconds

`mediation_demo` ships with the package, so this runs as written:

```r
library(medfit)

result <- med(
  data = mediation_demo,
  treatment = "treatment", mediator = "mediator1", outcome = "outcome",
  covariates = c("covariate1", "covariate2")
)
quick(result)
#> NIE = 0.333  | NDE = 0.206 | PM = 61.8 %
```

**You should see** one line. NIE is the indirect effect through the mediator, NDE the direct effect, PM the share mediated. If you get an error instead, see [When something fails](#when-something-fails).

## Pick your model

<div class="model-grid">

- [**One mediator**](https://data-wise.github.io/medfit/articles/model-simple.html) continuous outcome
- [**Binary or count**](https://data-wise.github.io/medfit/articles/model-glm-families.html) logistic, Poisson
- [**Several mediators**](https://data-wise.github.io/medfit/articles/model-parallel.html) parallel, [serial](https://data-wise.github.io/medfit/articles/model-serial.html), [joint](https://data-wise.github.io/medfit/articles/model-joint.html)
- [**Clusters**](https://data-wise.github.io/medfit/articles/model-cluster.html) schools, clinics; [two-level](https://data-wise.github.io/medfit/articles/model-twolevel.html) (experimental)
- [**lavaan or model syntax**](https://data-wise.github.io/medfit/articles/model-lavaan.html) [latent mediator](https://data-wise.github.io/medfit/articles/model-sem-latent.html), [the sem engine](https://data-wise.github.io/medfit/articles/model-sem.html)
- [**Missing data**](https://data-wise.github.io/medfit/articles/model-fiml.html) bounded FIML, not statistically admitted

</div>

More cases: the [Models table](https://data-wise.github.io/medfit/articles/models.html). Which engine? [The engine guide](https://data-wise.github.io/medfit/articles/guide-engines.html).

<details>
<summary><b>After the first run</b>: pieces, table, interval</summary>

```r
nie(result)   # indirect effect (a * b)
nde(result)   # direct effect (c')
te(result)    # total effect
pm(result)    # proportion mediated
paths(result) # a, b, c'

library(generics)
tidy(result)   # every effect with its standard error
#> # A tibble: 6 × 3
#>   term    estimate std_error
#>   <chr>      <dbl>     <dbl>
#> 1 a          0.583    0.0989
#> 2 b          0.571    0.0535
#> 3 c_prime    0.206    0.110 
#> 4 nie        0.333    0.0645
#> 5 nde        0.206    0.110 
#> 6 te         0.539    0.119 

glance(result)  # one-row model summary
#> # A tibble: 1 × 6
#>     nie   nde    te    pm  nobs converged
#>   <dbl> <dbl> <dbl> <dbl> <int> <lgl>    
#> 1 0.333 0.206 0.539 0.618   400 TRUE     

# With a bootstrap interval
result_boot <- med(
  data = mediation_demo,
  treatment = "treatment", mediator = "mediator1", outcome = "outcome",
  covariates = c("covariate1", "covariate2"),
  boot = TRUE, n_boot = 1000, seed = 42
)
quick(result_boot)
#> NIE = 0.333  [0.208, 0.458] | NDE = 0.206 | PM = 61.8 %
```

</details>

## When something fails

- [Troubleshooting](https://data-wise.github.io/medfit/articles/guide-troubleshooting.html): each error and warning, with the fix.
- [Glossary and symbols](https://data-wise.github.io/medfit/articles/guide-glossary.html): what a term or symbol means.

## Go further

[Get Started](https://data-wise.github.io/medfit/articles/getting-started.html) | [Cookbook](https://data-wise.github.io/medfit/articles/cookbook.html) (twenty-six recipes) | [Reference Card](https://data-wise.github.io/medfit/articles/refcard.html) | [Methods and Formulas](https://data-wise.github.io/medfit/articles/methods.html) | [Which interval should I use?](https://data-wise.github.io/medfit/articles/guide-intervals.html)

## More, when you need it

<details>
<summary><strong>What's new in 0.28.0</strong></summary>

* **New in 0.28.0, wrong effects now stop or warn:** refit if an `lm()`, `glm()` or `lmer()` model has an offset that
  contains the treatment or a mediator, such as `offset(0.5 * X)` (it stops), or also has a transform of one of them, such
  as `I(M^2)` (it warns, or stops where the NDE was wrong too). A model that still runs gives the same estimates.
  `SensitivityPlotData` (experimental) holds the data of a sensitivity plot, for `plot()` and `autoplot()`. See the
  [upgrade guide](https://data-wise.github.io/medfit/articles/guide-changes.html).
* **New in 0.27.0, corrected estimates:** refit or recompute if you used `engine = "regmedint"` with a transformed
  response, an offset, no intercept, another link or a missing main effect, or a treatment-by-mediator product together
  with a mediator model that has an offset or a treatment-by-covariate product. medfit now also warns when the paths hold
  only where a covariate is 0, as in `M ~ X * C`; center the covariate to get them at its mean. Objects extracted from
  `lm()` and `glm()` fits record how each regression was fitted. See the
  [upgrade guide](https://data-wise.github.io/medfit/articles/guide-changes.html).
* **New in 0.26.0:** `anova()` of two native two-level fits (experimental) gives a valid p-value for the test that an
  outcome's level-2 variance is 0: compare a fit that declares `Y ~~ lower(0)*Y` at level 2 with one that has `Y ~~ 0*Y`.
  For a positive statistic that p-value is half its 0.25.0 value; the
  [model page](https://data-wise.github.io/medfit/articles/model-twolevel.html#the-sem-engine-route) lists the conditions. `mbco_sem()` now warns when a bound on an untested parameter is active only at a
  refit. Fixed: a wrong df and standard error under a constraint such as `a^2 == 0`, and stops caused by rounding when a
  level-2 variance is 0. See the [upgrade guide](https://data-wise.github.io/medfit/articles/guide-changes.html).
* **New in 0.25.0:** `AIC()`, `BIC()` and `anova()` of several native two-level fits (experimental) return a table when the
  fits share their observed variables, rows and cluster assignment. `anova()` also checks nesting level by level, and it
  warns and sets `p_valid` to `FALSE` when the restricted fit puts a level-2 variance at 0. Behavior change: `anova()` of
  two single-level sem engine fits now warns and sets `p_valid` to `FALSE` when a bound or inequality is active only at
  the restricted fit; before, it returned `TRUE` silently. See the
  [upgrade guide](https://data-wise.github.io/medfit/articles/guide-changes.html).
* **New in 0.24.2, fixes:** `extract_mediation()` of a lm/glm fit without an intercept keeps every predictor in
  `@mediator_predictors` and `@outcome_predictors`; a cluster bootstrap with one numeric cluster id and a named scalar
  statistic now work; `boot_estimates` is identical for `parallel = TRUE` and `FALSE`; `glance()` of a saved two-level fit
  counts observed clusters only. No estimate changes. The website's menus are no longer cut off at 280px.
* **New in 0.24.1, documentation only:** cookbook recipe 26 (a native two-level fit, a test at one level and the cluster bootstrap),
  the native two-or-more-mediator two-level route, a methods section for the two-level model in the sem engine, and glossary
  and Reference Card rows. No function changes.
* **New in 0.24.0, bootstrap:** each task runs under its own seed, so a statistic that draws random numbers gives the
  same replicates for any `ncores`; a seeded run of such a statistic differs from 0.23.x. `bootstrap_mediation()` warns when the valid
  replicates cannot support the interval (a 95% interval needs 40) and reports the share of failed replicates, and a
  cluster bootstrap refuses a missing cluster id. See [Reading the bootstrap diagnostics](https://data-wise.github.io/medfit/articles/bootstrap.html#reading-the-bootstrap-diagnostics)
  and the [upgrade guide](https://data-wise.github.io/medfit/articles/guide-changes.html).
* **New in 0.24.0, two-level (experimental):** `anova()` and `AIC()`/`BIC()` of several fits refuse a native two-level fit,
  because nothing checks that the fits share their rows and clusters; test one fit with `mbco_sem()` or
  `twolevel_equal_indirect()`. In 0.25.0, `AIC()`/`BIC()` of several two-level fits return a table when the
  fits share their rows, observed variables and clusters, and `anova()` returns the likelihood-ratio table (nested level by level, `Chisq` `NA`). `logLik()` of a `SEMFit` carries an advisory basis attribute that medfit's own `AIC()` and
  `BIC()` read. A `NaN` cluster id, a cluster id in an explicit `NA` factor level and a mediator named `total` are
  refused. See the
  [model page](https://data-wise.github.io/medfit/articles/model-twolevel.html#the-sem-engine-route).
* **New in 0.24.0, warnings:** a variance at a user bound is now named as the user's bound, not the solver floor.
* **0.23.1** updates the homepage, accessibility and the probmed 0.5.0 comparison.
* **0.23.0** corrects the MLR scaled test for models with only some exogenous variables fixed.
  Refit affected models from 0.21.0 through 0.22.2. The correction applies to single models.
  Model comparisons still use the ordinary ML difference. See the
  [upgrade guide](https://data-wise.github.io/medfit/articles/guide-changes.html) for the new estimators and fit settings.

* **0.22.2** fixes a test that failed on CRAN's macOS builders; no function changes.
* **0.22.1** gives model links more touch space on phones and keeps the status badges from shifting as they load.
* **0.22.0** expands the worked examples for [model extraction](https://data-wise.github.io/medfit/articles/extraction.html) and [treatment-by-mediator interactions](https://data-wise.github.io/medfit/articles/model-interaction.html). Native two-level fits retain the existing variance rules.


* **0.21.3 (2026-11-27, GitHub; accepted by CRAN and published 2026-11-28):** no change to what any function returns; cuts the tests that run on CRAN by about half after CRAN's pretest measured the Windows check at 11 minutes against a 10-minute limit.

* **0.21.2 (2026-11-26, GitHub only; CRAN's pretest failed it on Windows check time, so 0.21.3 replaced it):** no change to what any function returns; fixes the notes CRAN's incoming checks raised (Rd usage, check time) and the open S7 issue on 0.3.2, and moves the slowest tests and gates to the local full run.

* **0.21.1 (2026-11-26, GitHub only):** no change to the package code since 0.21.0 (released 2026-11-25); the longest test files are skipped on CRAN, the test warnings are gone, and the cookbook has recipe 25 (MLR). The highlights of 0.21.0 follow.

* **0.21.0 (2026-11-25, GitHub only):** adds the MLR estimator and classed product refusals below since 0.20.0 (released 2026-11-23).
* **MLR estimator (0.21.0):** `fit_sem(model, data, estimator = "MLR")` keeps the ML estimates, uses sandwich standard errors and adds the Yuan-Bentler scaled chi-square (`chisq_scaled`, `scaling_factor`, `p_value_scaled` in `glance()`), as lavaan's MLR. It is defined for single-level complete-data fits with linear equality constraints; anything else stops with a classed error. See the [NEWS](https://data-wise.github.io/medfit/news/index.html).
* **Classed product refusals (0.21.0):** every refusal of the `:` product term has a class (`medfit_error_product_*`); messages and numbers are unchanged.
* **0.20.0 (2026-11-23, GitHub only):** adds the native two-level route below since 0.19.0 (released 2026-11-17). The two-level API is experimental, so it may change without a deprecation period.
* **Native two-level fit (0.20.0, experimental):** `fit_sem(model, data, cluster = )` fits a two-level (1-1-1) model written in `level:` blocks with the sem engine, and `extract_mediation()` on the fit returns `TwoLevelMediationData`; `fit_mediation(engine = "sem", model = , cluster = )` returns the same object. `se_type = "sandwich"` gives cluster-robust standard errors. See the [model page](https://data-wise.github.io/medfit/articles/model-twolevel.html).
* **Tests on native two-level fits (0.20.0, experimental):** `mbco_sem()` tests the indirect effect at one level, and `twolevel_equal_indirect()` tests that the within and between indirect effects are equal; a pair-sign twin certificate stops a worse local optimum from standing in the equality refit.
* **Behavior change (0.20.0, experimental):** the within-only rule for a two-level fit now reads the unrestricted (h1) ICC on both routes, so within-only results are rarer. See the [NEWS](https://data-wise.github.io/medfit/news/index.html).
* **Two-level parallel mediation (0.19.0, experimental):** `extract_mediation()` on a two-level `lavaan` fit with two or more mediators returns `TwoLevelParallelMediationData`, with per-mediator and total effects at each level, delta-method SEs and `twolevel_statistic()` for the bootstrap; since 0.20.0 a `fit_sem(cluster = )` fit with two or more mediators returns it too. One-mediator results are unchanged. See the [model page](https://data-wise.github.io/medfit/articles/model-twolevel.html#several-parallel-mediators).
* **The sem engine (0.18.0):** `fit_mediation(engine = "sem")` names medfit's own SEM fitter; `engine = "native"` still works, with identical results. `sem_control()` collects its optimizer settings. See [Which engine should I use?](https://data-wise.github.io/medfit/articles/guide-engines.html).
* **Renamed pages (0.18.0):** the sem engine articles moved (`native-guide` is now `sem-guide`, and so on); old links redirect.
* **Bounded FIML expansion (0.17.0):** one or two covariates, two parallel and two serial mediators (numerically verified, not statistically admitted). See the [model page](https://data-wise.github.io/medfit/articles/model-fiml.html).
* **Two-level mediation (0.17.0, experimental):** `extract_mediation()` on a two-level `lavaan` fit returns `TwoLevelMediationData`; lavaan floor 0.7-3. See the [model page](https://data-wise.github.io/medfit/articles/model-twolevel.html).
* **Before that:** 0.16.0 (both sign branches of a nonzero-product equality, corrected constrained standard errors) and 0.15.0 (native defaults flip: `fixed_x` and `meanstructure` on when unset).

Every release is listed in [NEWS](https://data-wise.github.io/medfit/news/index.html); upgrading from an older CRAN release (0.3.2 or 0.21.3)? See [What changed since CRAN 0.3.2 and 0.21.3](https://data-wise.github.io/medfit/articles/guide-changes.html), which lists each change by the version that made it.

</details>

<details>
<summary><strong>Bounded FIML: settings and limits</strong></summary>

medfit 0.16.0 added explicit `fit_sem(missing = "fiml", fixed_x = FALSE)` for
three-variable Gaussian random-X mediation, preserving listwise defaults. medfit 0.17.0
also fits one or two covariates, two parallel mediators
(with zero, one or two covariates) and two-mediator serial models (the saturated graph
or the pure chain, with up to two covariates; implemented and verified against lavaan, not calibrated for coverage). It is
unavailable in 0.15.0 and earlier. Observed/model SEs and
unstandardized effects and normal intervals are supported. The model requires
continuous X, M and Y, a free or exactly zero direct path, independent Gaussian
disturbances, free intercepts and ignorable missingness under that joint model.
Native `fit_mediation()` uses `engine_args` for the same opt-in. Extracted FIML
objects refuse `quick()`, `pm()` and `glance()`; fit tests, profiles and MBCO
remain unavailable. Source-fit retained-row and Gaussian parameter-draw intervals
(`bootstrap_mediation(source_fit = ...)`) are implemented but withheld: the call is
refused until statistical admission is decided. `glance()` on the source SEMFit retains likelihood/IC fields.
See the [native guide](https://data-wise.github.io/medfit/articles/sem-guide.html#bounded-fiml)
for settings and limits.

</details>

<details>
<summary><b>Already have fitted models?</b></summary>

`extract_mediation()` turns fitted models into the same objects (see [Model Extraction](https://data-wise.github.io/medfit/articles/extraction.html)):

```r
fit_m <- lm(mediator1 ~ treatment + covariate1 + covariate2, data = mediation_demo)
fit_y <- lm(outcome ~ treatment + mediator1 + covariate1 + covariate2, data = mediation_demo)
med_data <- extract_mediation(fit_m, model_y = fit_y, treatment = "treatment", mediator = "mediator1")
nie(med_data)
```

</details>

<details>
<summary><b>Cluster-randomized trial</b></summary>

When the treatment is assigned to whole clusters (such as schools), use the
`lmer` engine (needs the suggested `lme4`; add `se_type = "kr"` with `pbkrtest`
for few clusters):

```r
# 40 schools of 10 students, treatment assigned by school
set.seed(123)
J <- 40
n <- 10
school <- rep(seq_len(J), each = n)
cdat <- data.frame(school = factor(school), X = sample(rep(0:1, J / 2))[school])
cdat$M <- 0.5 * cdat$X + rnorm(J, sd = 0.5)[school] + rnorm(J * n)
cdat$Y <- 0.2 * cdat$X + 0.4 * cdat$M + rnorm(J, sd = 0.5)[school] + rnorm(J * n)

fit <- fit_mediation(
  Y ~ X + M, M ~ X, data = cdat,
  treatment = "X", mediator = "M",
  engine = "lmer", cluster = "school"
)

nie(fit)        # a * b_between
decompose(fit)  # own-mediator and spillover parts (large-cluster approximation)
```

```
#> Natural Indirect Effect (NIE): 0.328
#>        own  spillover        nie
#> 0.25763321 0.07036432 0.32799753
#> attr(,"label")
#> [1] "cluster-average, large-cluster approximation"
```

See [Methods and Formulas](https://data-wise.github.io/medfit/articles/methods.html)
for the estimand and the assumptions each effect needs.

</details>

<details>
<summary><b>Latent mediator</b> (sem engine)</summary>

When the mediator is a construct measured by several indicators, write the model
as syntax. The sem engine needs no
other package:

```r
# a latent mediator `eta` with three indicators, simulated
set.seed(11)
n <- 400
X <- rnorm(n)
eta <- 0.5 * X + rnorm(n, sd = 0.9)
ldat <- data.frame(
  X = X,
  m1 = eta + rnorm(n, sd = 0.7),
  m2 = 0.8 * eta + rnorm(n, sd = 0.7),
  m3 = 0.7 * eta + rnorm(n, sd = 0.8)
)
ldat$Y <- 0.4 * eta + 0.2 * X + rnorm(n, sd = 0.8)

syntax <- "
  eta =~ m1 + m2 + m3
  eta ~ a * X
  Y ~ b * eta + cp * X
"
fit <- fit_mediation(model = syntax, data = ldat, treatment = "X",
                     mediator = "eta", engine = "sem")
nie(fit)

mbco_sem(fit_sem(syntax, ldat), "a", "b")  # minimum of two likelihood-ratio tests
```

```
#> Natural Indirect Effect (NIE): 0.1685
#>
#> 	Minimum-of-two likelihood-ratio tests (MBCO) for an indirect effect
#>
#> data:  a * b = 0
#> MBCO = 46.753, df = 1, p-value = 8.054e-12
```

</details>

<details>
<summary><b>Classes and functions</b></summary>

| Class | Models |
|---|---|
| `MediationData` | Simple mediation: X to M to Y (paths a, b, c') |
| `InteractionMediationData` | Treatment-by-mediator interaction, four-way decomposition (CDE, INTref, INTmed, PIE) |
| `SerialMediationData` | A chain X to M1 to M2 to Y; `nie()` is the chain, `te()`/`pm()` count every path |
| `ParallelMediationData` | Mediators side by side; indirect effect is the sum of a_j * b_j |
| `JointMediationData` | Joint natural effects of several mediators with products |
| `ClusterMediationData` | Treatment assigned to clusters (2-1-1): own-mediator and spillover parts |
| `TwoLevelMediationData` | A two-level `lavaan` or sem engine fit with X, M and Y on level-1 units (1-1-1): the indirect effect at the within and the between level (0.17.0, experimental) |
| `TwoLevelParallelMediationData` | The same two-level `lavaan` or sem engine fit with two or more parallel mediators: per-mediator and total effects at each level (0.19.0, experimental) |
| `FIMLMediationData`, `FIMLParallelMediationData`, `FIMLSerialMediationData` | Bounded FIML fits (`fit_sem(missing = "fiml")`): X to M to Y, two parallel mediators, two serial mediators (see above) |
| `SEMFit` | A sem engine fit; `extract_mediation()` turns it into the classes above |
| `BootstrapResult` | Point estimates, intervals and the bootstrap distribution |
| `SensitivityPlotData` | The data of a sensitivity plot, for `plot()` and `autoplot()`; computes no result (0.28.0 or later, experimental) |

| You want to | Call |
|---|---|
| Run a mediation in one step | `med()`, `quick()` |
| Read effects and paths | `nie()`, `nde()`, `te()`, `pm()`, `paths()`, `decompose()` |
| Get a table | `tidy()`, `glance()`, `confint()`, `coef()`, `vcov()`, `nobs()` |
| Fit with control | `fit_mediation()` (engines `glm`, `regmedint`, `lmer`, `sem`) |
| Use fitted models | `extract_mediation()` (lm, glm, lmer, lavaan, `SEMFit`) |
| Write a model as syntax | `fit_sem()`, `sem_control()`, `mbco_sem()`, `compare_lr()` |
| Test that the within and between indirect effects are equal | `twolevel_equal_indirect()` |
| Bootstrap | `bootstrap_mediation()` (parametric, nonparametric, plugin), `twolevel_statistic()` |

Every function is on the [Reference Card](https://data-wise.github.io/medfit/articles/refcard.html). For the classes, see the [Introduction](https://data-wise.github.io/medfit/articles/introduction.html); for resampling, [Bootstrap Inference](https://data-wise.github.io/medfit/articles/bootstrap.html).

</details>

<details>
<summary><b>Mediationverse and related packages</b></summary>

medfit is the foundation for the **mediationverse** ecosystem:

| Package | Purpose | Role |
|---------|---------|------|
| **medfit** (this) | Model fitting, extraction, bootstrap | Foundation |
| [RMediation](https://github.com/data-wise/rmediation) | Confidence intervals (DOP, MBCO) | Application |
| [probmed](https://github.com/data-wise/probmed) | Probabilistic effect size (P_med) | Application |
| [missingmed](https://github.com/data-wise/missingmed) | Missing data: multiple imputation and inverse-probability weighting | Application |
| [medrobust](https://github.com/data-wise/medrobust) | Sensitivity analysis for misclassification | Application (independent of medfit) |
| [medsim](https://github.com/data-wise/medsim) | Simulation infrastructure | Support |
| [mediationverse](https://github.com/data-wise/mediationverse) | Meta-package | Ecosystem |

See [Ecosystem Coordination](https://github.com/Data-Wise/mediation-planning/blob/main/docs/ECOSYSTEM-COORDINATION.md) for version compatibility and development guidelines.

Also: [Package documentation](https://data-wise.github.io/medfit/), [Development Guide](https://github.com/data-wise/medfit/blob/main/CLAUDE.md), [NEWS](https://data-wise.github.io/medfit/news/index.html).

</details>
