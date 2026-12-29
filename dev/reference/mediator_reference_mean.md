# Mean of the Mediator at No Treatment, as Weights on the Estimates

For a linear
[InteractionMediationData](https://data-wise.github.io/medfit/dev/reference/InteractionMediationData.md)
fit, the natural direct effect and the total effect need the mean of the
mediator at treatment 0, \\m\_{ref} = E\[M \mid X = 0, \bar c\]\\. This
function returns it as weights on named elements of `@estimates` plus a
constant. With the weights, a package that draws the coefficients from
`@estimates` and `@vcov` can compute the effects from each draw, so that
the uncertainty of \\m\_{ref}\\ and its covariance with the other
coefficients are kept.

## Usage

``` r
mediator_reference_mean(object)
```

## Arguments

- object:

  An
  [InteractionMediationData](https://data-wise.github.io/medfit/dev/reference/InteractionMediationData.md)
  object.

## Value

A list with

- `weights`: named numeric vector. Each name occurs exactly once in
  `names(object@estimates)` and in both dimnames of `object@vcov`. It is
  empty when the mediator model has no intercept and no covariates.

- `constant`: one number, the mean offset of the mediator model (0
  without an offset).

Or `NULL`, never a guess, when the formulas above do not hold or cannot
be checked:

- the mediator or outcome model is not linear, such as a logistic
  outcome with `engine = "regmedint"` or an ordered outcome in lavaan;

- the object was extracted with `standardized = TRUE`, where `@vcov` is
  the covariance of the unstandardized estimates;

- a name would occur twice, such as a lavaan label `b0` shared by the
  mediator intercept and another parameter;

- the object does not hold the values: `@data` was removed or replaced,
  the lavaan model was fitted to summary statistics, the object was
  built by hand or by medfit 0.28.0 or earlier, or its estimates were
  changed so that they no longer give its `nde` and `total_effect`.

## Details

With `est` the vector `object@estimates` and `ref` the returned list:

    m_ref <- sum(ref$weights * est[names(ref$weights)]) + ref$constant
    nde   <- est[["c_prime"]] + est[["theta3"]] * m_ref
    total <- nde + est[["a"]] * (est[["b"]] + est[["theta3"]])

The effects are for the treatment contrast 0 to 1, whatever the coding
of the treatment. The weight of the intercept (`b0`) is 1, and the
weight of a covariate coefficient (`m_<name>`) is the covariate value
that the fit's natural direct effect uses: its mean (case-weighted in a
weighted fit), or the `c_cond` value given to `engine = "regmedint"`. A
treatment-by-covariate term written in the formula of an
[`lm()`](https://rdrr.io/r/stats/lm.html) or
[`glm()`](https://rdrr.io/r/stats/glm.html) mediator model takes its
value at no treatment; a product computed as a data column is a
covariate like any other.

The weights are fixed numbers: draws with them treat the covariate means
and the mean offset as known, as medfit's standard errors do by default.
The variance that `options(medfit.covariate_mean_variance = TRUE)` adds
is not included.

`m_star` has no part in the result. It moves the controlled direct
effect (CDE) and the reference interaction (INTref) by opposite amounts,
so their sum, the natural direct effect, and the total effect do not
depend on it.

## See also

[`nde()`](https://data-wise.github.io/medfit/dev/reference/nde.md),
[`te()`](https://data-wise.github.io/medfit/dev/reference/te.md),
[InteractionMediationData](https://data-wise.github.io/medfit/dev/reference/InteractionMediationData.md),
and
[`joint_effects()`](https://data-wise.github.io/medfit/dev/reference/joint_effects.md)
for several mediators.

## Examples

``` r
fit <- fit_mediation(
  outcome_int ~ treatment * mediator1 + covariate1,
  mediator1 ~ treatment + covariate1,
  data = mediation_demo, treatment = "treatment", mediator = "mediator1"
)
ref <- mediator_reference_mean(fit)
ref
#> $weights
#>           b0 m_covariate1 
#>   1.00000000   0.01735183 
#> 
#> $constant
#> [1] 0
#> 

# The natural direct effect from the coefficients
est <- fit@estimates
m_ref <- sum(ref$weights * est[names(ref$weights)]) + ref$constant
est[["c_prime"]] + est[["theta3"]] * m_ref
#> [1] 0.2563596
nde(fit)
#> Natural Direct Effect (NDE): 0.2564

# An interval from draws of all coefficients together. bootstrap_mediation()
# draws on the scale of the standard errors, which MASS::mvrnorm() on
# `fit@vcov` itself does not: small variances can then be lost in rounding
nde_of <- function(theta) {
  m_ref <- sum(ref$weights * theta[names(ref$weights)]) + ref$constant
  theta[["c_prime"]] + theta[["theta3"]] * m_ref
}
bootstrap_mediation(nde_of, method = "parametric", mediation_data = fit,
                    n_boot = 2000, seed = 1)
#> BootstrapResult object
#> ======================
#> 
#> Method:   parametric
#> Estimate:   0.2564
#> N bootstrap samples: 2000
#> 
#> 95% Confidence Interval:
#>   Lower:   0.0291
#>   Upper:   0.5002
```
