# Parallel mediation

[Models](https://data-wise.github.io/medfit/dev/articles/models.md) ›
Several mediators › Parallel mediation

Two or more mediators that the treatment drives independently, with no
path between them. Part of the
[Models](https://data-wise.github.io/medfit/dev/articles/models.md)
collection.

|  |  |
|----|----|
| **Structure** | X to M_j to Y, one path per mediator |
| **Class returned** | `ParallelMediationData` |
| **Indirect effect** | the sum \\\sum_j a_j b_j\\ |
| **Routes** | `extract_mediation(..., structure = "parallel")` on `lm`/`glm`, [`fit_mediation()`](https://data-wise.github.io/medfit/dev/reference/fit_mediation.md) with a list of mediator formulas (`glm` engine), or [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md) on a lavaan or [`fit_sem()`](https://data-wise.github.io/medfit/dev/articles/model-sem-multi.md) fit |

## Fit it

``` r
fit_m1 <- lm(mediator1 ~ treatment + covariate1 + covariate2, mediation_demo)
fit_m3 <- lm(mediator3 ~ treatment + covariate1 + covariate2, mediation_demo)
fit_y <- lm(outcome ~ treatment + mediator1 + mediator3 + covariate1 +
              covariate2, mediation_demo)
x <- extract_mediation(fit_m1, model_y = fit_y, treatment = "treatment",
                       mediator = c("mediator1", "mediator3"),
                       mediator_models = list(fit_m3), structure = "parallel")
```

    Residual covariance of mediator1 and mediator3 not stated: estimated (residual
    correlation 0.01). SEM text (lavaan, fit_sem()) that omits it assumes 0. To
    state it: residual_cov = mediator1 ~~ mediator3 (estimate) or mediator1 ~~
    0*mediator3 (zero).

``` r
paths(x)
```

           a1        b1        a2        b2   c_prime
    0.5826425 0.5685676 0.4760604 0.2124038 0.1061791 

``` r
nie(x)
```

    Natural Indirect Effect (NIE): 0.4324

The message says that nothing was stated about the residual covariance
of the two mediators, so it was estimated; see
[below](#residual-covariance-of-the-mediators).

## Read it

| Quantity   | Meaning                                                        |
|------------|----------------------------------------------------------------|
| `a1`, `a2` | effect of the treatment on each mediator                       |
| `b1`, `b2` | effect of each mediator on the outcome, both in the same model |
| `nie(x)`   | \\a_1 b_1 + a_2 b_2\\, the total through both mediators        |

## Residual covariance of the mediators

Two mediators often share causes that the model does not have. Their
errors are then correlated, and so are the estimates of `a1` and `a2`,
also when each equation is fitted alone. For
[`lm()`](https://rdrr.io/r/stats/lm.html) and Gaussian
[`glm()`](https://rdrr.io/r/stats/glm.html) fits medfit estimates this
covariance. It changes the standard errors of the total indirect effect,
the total effect and contrasts, not the estimates. In the simulated data
below the errors of `M1` and `M2` are correlated.
[`fit_mediation()`](https://data-wise.github.io/medfit/dev/reference/fit_mediation.md)
takes one formula per mediator in a list:

``` r
set.seed(1)
u <- rnorm(200)                    # a cause both mediators share
sim <- data.frame(X = rep(0:1, 100))
sim$M1 <- 0.4 * sim$X + 0.8 * u + 0.6 * rnorm(200)
sim$M2 <- 0.4 * sim$X + 0.8 * u + 0.6 * rnorm(200)
sim$Y <- 0.2 * sim$X + 0.4 * sim$M1 + 0.4 * sim$M2 + rnorm(200)

fit_both <- function(...) {
  fit_mediation(Y ~ X + M1 + M2, list(M1 ~ X, M2 ~ X), data = sim,
                treatment = "X", mediator = c("M1", "M2"), ...)
}
p <- fit_both()
```

    Residual covariance of M1 and M2 not stated: estimated (residual correlation
    0.59). SEM text (lavaan, fit_sem()) that omits it assumes 0. To state it:
    residual_cov = M1 ~~ M2 (estimate) or M1 ~~ 0*M2 (zero).

``` r
p
```

    <ParallelMediationData>
      X -> {M1, M2} -> Y  (2 parallel mediators)
        M1       a1 = +0.4339   b1 = +0.4590
        M2       a2 = +0.4199   b2 = +0.3978
      Direct (c'): +0.1239
      Indirect (sum a_j*b_j): +0.3662
      Total: +0.4901   |   n = 200
      Residual covariance: estimated (r = 0.59), not stated
      Fitted: each equation separately; n - p

``` r
p@residual_cov$pairs
```

      m1 m2 stated    status covariance correlation sample_correlation reason
    1 M1 M2  FALSE estimated  0.5678931    0.586716           0.586716   <NA>

To state that the covariance is zero, write `M1 ~~ 0*M2`. The call then
gives the standard errors of medfit 0.31.0 and earlier:

``` r
p0 <- fit_both(residual_cov = M1 ~~ 0*M2)
effects <- tidy(p, type = "effects")
data.frame(term = effects$term, estimate = effects$estimate,
           se_estimated = effects$std_error,
           se_zero = tidy(p0, type = "effects")$std_error)
```

      term  estimate se_estimated    se_zero
    1  nie 0.3662095    0.1126950 0.09247597
    2  nde 0.1238725    0.1598592 0.15985924
    3   te 0.4900820    0.1879721 0.17659326

`residual_cov` takes `"auto"` (the default: not stated), one formula, or
a [`list()`](https://rdrr.io/r/base/list.html) of formulas such as
`list(M1 ~~ M2, M1 ~~ M3, M2 ~~ M3)`.
[`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
on [`lm()`](https://rdrr.io/r/stats/lm.html) or
[`glm()`](https://rdrr.io/r/stats/glm.html) fits takes the same
argument. Fitting each equation separately can estimate every covariance
or set every one to 0. A fixed number such as `M1 ~~ 0.3*M2`, or a
mixture of zeros and estimates, stops.

Some fits have no such estimate, for example with
`se_type = "sandwich"`, weights that differ, or a binary mediator. A
pair that is not stated is then set to 0 with a warning that gives the
reason. The formula and the full list of cases are in [Methods and
Formulas](https://data-wise.github.io/medfit/dev/articles/methods.html#parallel-mediators-residual-covariance).

### In lavaan and `fit_sem()` models

Model syntax is different: a pair without a line has residual covariance
0. medfit does not change the model; it warns (class
`medfit_warning_residual_cov_fixed_unstated`) and gives the lines to
choose from:

``` r
syntax <- "
  M1 ~ X
  M2 ~ X
  Y ~ X + M1 + M2
"
extract_both <- function(fit, ...) {
  extract_mediation(fit, treatment = "X", mediator = c("M1", "M2"),
                    outcome = "Y", ...)
}
s0 <- extract_both(fit_sem(syntax, sim))
```

    Warning: The fit_sem() model does not state M1 ~~ M2, so their residual
    covariance is fixed at 0; the residuals correlate 0.59. The model was not
    changed. Standard errors can depend on this zero, above all those of the total
    indirect effect, the total effect and contrasts; the estimates can depend on it
    too when the mediators are latent or have different predictors, values are
    missing or paths are constrained. Add M1 ~~ M2 to the model to estimate it, or
    M1 ~~ 0*M2 to state the zero.

With `M1 ~~ M2` in the model the covariance is estimated and nothing is
said. Here the estimates stay the same and the standard errors change,
as above:

``` r
s1 <- extract_both(fit_sem(paste0(syntax, "M1 ~~ M2"), sim))
effects1 <- tidy(s1, type = "effects")
data.frame(term = effects1$term, estimate = effects1$estimate,
           se_estimated = effects1$std_error,
           se_zero = tidy(s0, type = "effects")$std_error)
```

      term  estimate se_estimated    se_zero
    1  nie 0.3662095    0.1120649 0.09193301
    2  nde 0.1238725    0.1582526 0.15825257
    3   te 0.4900820    0.1863847 0.17502110

The estimates can change too when the mediators are latent or have
different predictors, values are missing or paths are constrained.

For a fitted model `residual_cov` is a check.
`residual_cov = M1 ~~ 0*M2` agrees with `s0`, so the warning is not
raised. A statement that the model does not meet, such as `M1 ~~ M2` for
`s0`, stops with an error that names the line to write. A number such as
`M1 ~~ 0.3*M2` is compared in the units of the mediators. Two-level
models get the same warning, level by level, and take no `residual_cov`.
What counts as zero, fixed or estimated, also with latent variables and
constraints, is in [Methods and
Formulas](https://data-wise.github.io/medfit/dev/articles/methods.html#residual-covariances-in-fitted-sems).

## Limits

- The estimate takes the residual covariance to be the same in every
  treatment group.
- Each mediator must be driven by the treatment (and covariates) only.
  If one mediator affects another, use [serial
  mediation](https://data-wise.github.io/medfit/dev/articles/model-serial.md).

**Next:** Add treatment-by-mediator products: [Joint
mediation](https://data-wise.github.io/medfit/dev/articles/model-joint.md)

## Related

[Missing data: bounded
FIML](https://data-wise.github.io/medfit/dev/articles/model-fiml.md) \|
[Serial
mediation](https://data-wise.github.io/medfit/dev/articles/model-serial.md)
\| [Joint
mediation](https://data-wise.github.io/medfit/dev/articles/model-joint.md)
\| [Cookbook recipe
6](https://data-wise.github.io/medfit/dev/articles/cookbook.html#two-mediators-side-by-side)
\| [Model
Extraction](https://data-wise.github.io/medfit/dev/articles/extraction.md)
