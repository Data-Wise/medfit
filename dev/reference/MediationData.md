# MediationData S7 Class

S7 class containing standardized mediation model structure, including
path coefficients, parameter estimates, variance-covariance matrix, and
metadata.

## Usage

``` r
MediationData(a_path, b_path, c_prime, estimates, vcov, sigma_m, sigma_y,
  family_m, family_y, treatment, mediator, outcome, mediator_predictors,
  outcome_predictors, data, n_obs, converged, source_package,
  equations, residual_params)
```

## Arguments

- a_path:

  Numeric scalar: effect of treatment on mediator (a path)

- b_path:

  Numeric scalar: effect of mediator on outcome (b path)

- c_prime:

  Numeric scalar: direct effect of treatment on outcome (c' path)

- estimates:

  Numeric vector: all parameter estimates

- vcov:

  Numeric matrix: variance-covariance matrix of estimates

- sigma_m:

  Numeric scalar or NULL: residual SD for mediator model

- sigma_y:

  Numeric scalar or NULL: residual SD for outcome model

- family_m:

  GLM `family` object (or NULL): family/link for the mediator model
  (e.g. [`gaussian()`](https://rdrr.io/r/stats/family.html),
  [`binomial()`](https://rdrr.io/r/stats/family.html)). Defaults to
  unset (empty), which consumers treat as Gaussian.

- family_y:

  GLM `family` object (or NULL): family/link for the outcome model.
  Required by scale-free estimands (e.g. probmed) to simulate
  non-Gaussian potential outcomes on the correct scale. Defaults to
  unset (empty), treated as Gaussian.

- treatment:

  Character scalar: name of treatment variable

- mediator:

  Character scalar: name of mediator variable

- outcome:

  Character scalar: name of outcome variable

- mediator_predictors:

  Character vector: predictor names in mediator model

- outcome_predictors:

  Character vector: predictor names in outcome model

- data:

  Data frame or NULL: original data

- n_obs:

  Integer scalar: number of observations

- converged:

  Logical scalar: whether models converged

- source_package:

  Character scalar: package/engine used for fitting

- equations:

  Named list or NULL: how each regression was fitted (weights, offset,
  rows, terms). `NULL` means not recorded, never "unweighted". See *How
  each equation was fitted* in
  [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md).

- residual_params:

  List or NULL: for a fitted lavaan or sem engine model, where each
  residual variance and covariance is in `@estimates` and `@vcov`, and
  whether the model fixes it. `NULL` means not recorded. See *Where the
  residual variances are* in
  [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md).

## Value

A MediationData S7 object

## Details

This class provides a unified container for mediation model information
extracted from various model types (lm, glm, lavaan, etc.). It ensures
consistency across the mediation analysis ecosystem.

The class includes comprehensive validation to ensure data integrity.

## Examples

``` r
# \donttest{
# Create a MediationData object
med_data <- MediationData(
  a_path = 0.5,
  b_path = 0.3,
  c_prime = 0.2,
  estimates = c(0.5, 0.3, 0.2),
  vcov = diag(3) * 0.01,
  sigma_m = 1.0,
  sigma_y = 1.2,
  treatment = "X",
  mediator = "M",
  outcome = "Y",
  mediator_predictors = "X",
  outcome_predictors = c("X", "M"),
  data = NULL,
  n_obs = 100L,
  converged = TRUE,
  source_package = "stats"
)
# }
```
