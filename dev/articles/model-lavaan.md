# lavaan fits

[Models](https://data-wise.github.io/medfit/dev/articles/models.md) ›
SEM and lavaan › lavaan fits

You fitted the model as a structural equation model with lavaan and want
the same effects and tables. Part of the
[Models](https://data-wise.github.io/medfit/dev/articles/models.md)
collection.

|  |  |
|----|----|
| **Structure** | simple, serial or parallel mediation, a treatment-by-mediator product, or a two-level (1-1-1) model, written as lavaan syntax |
| **Class returned** | `MediationData`, `SerialMediationData`, `ParallelMediationData`, `InteractionMediationData`, `TwoLevelMediationData` or `TwoLevelParallelMediationData` |
| **Route** | `extract_mediation(<lavaan fit>, treatment = , mediator = , outcome = )` |
| **Needs** | `lavaan` |

## Simple mediation

Label the paths in the syntax, fit with
[`lavaan::sem()`](https://rdrr.io/pkg/lavaan/man/sem.html), then
extract:

``` r
syntax <- paste0("
  mediator1 ~ a * treatment + ", covs, "
  outcome ~ b * mediator1 + c_prime * treatment + ", covs)
fit <- lavaan::sem(syntax, data = mediation_demo)
x <- extract_mediation(fit, treatment = "treatment", mediator = "mediator1",
                       outcome = "outcome")
class(x)[1]
```

    [1] "medfit::MediationData"

``` r
tidy(x, type = "effects", conf_int = TRUE)
```

    # A tibble: 3 × 5
      term  estimate std_error conf_low conf_high
      <chr>    <dbl>     <dbl>    <dbl>     <dbl>
    1 nie      0.333    0.0642  0.207       0.459
    2 nde      0.206    0.109  -0.00801     0.420
    3 te       0.539    0.119   0.306       0.771

Every function from the [simple mediation
page](https://data-wise.github.io/medfit/dev/articles/model-simple.md)
works on `x`.

## Serial mediation

Give `mediator` two names, in chain order. The class follows the
structure:

``` r
syntax_s <- paste0("
  mediator1 ~ a * treatment + ", covs, "
  mediator2 ~ d * mediator1 + a2 * treatment + ", covs, "
  outcome ~ b * mediator2 + b1 * mediator1 + c_prime * treatment + ", covs)
xs <- extract_mediation(lavaan::sem(syntax_s, data = mediation_demo),
                        treatment = "treatment",
                        mediator = c("mediator1", "mediator2"),
                        outcome = "outcome")
class(xs)[1]
```

    [1] "medfit::SerialMediationData"

``` r
tidy(xs, type = "effects", conf_int = TRUE)
```

    # A tibble: 4 × 5
      term      estimate std_error conf_low conf_high
      <chr>        <dbl>     <dbl>    <dbl>     <dbl>
    1 nie         0.0755    0.0211   0.0342     0.117
    2 nie_total   0.367     0.0690   0.232      0.503
    3 nde         0.171     0.106   -0.0366     0.379
    4 te          0.539     0.119    0.306      0.771

The row `nie` is the chain through both mediators; `nie_total` adds the
paths that skip a mediator. See [Serial
mediation](https://data-wise.github.io/medfit/dev/articles/model-serial.md).

## Parallel mediation

``` r
syntax_p <- paste0("
  mediator1 ~ a1 * treatment + ", covs, "
  mediator3 ~ a2 * treatment + ", covs, "
  outcome ~ b1 * mediator1 + b2 * mediator3 + c_prime * treatment + ", covs, "
  mediator1 ~~ mediator3")
xp <- extract_mediation(lavaan::sem(syntax_p, data = mediation_demo),
                        treatment = "treatment",
                        mediator = c("mediator1", "mediator3"),
                        outcome = "outcome", structure = "parallel")
class(xp)[1]
```

    [1] "medfit::ParallelMediationData"

``` r
nie(xp)
```

    Natural Indirect Effect (NIE): 0.4324

## Why use a lavaan fit

The equations are fitted together, so the stored covariance includes the
covariances among the paths. That matters most for serial chains, where
the lm/glm route sets them to zero (see [Serial
mediation](https://data-wise.github.io/medfit/dev/articles/model-serial.md)).

For parallel mediators, write the line `m1 ~~ m2` with your mediator
names to estimate their residual covariance, as above. Without it the
covariance is fixed at 0 and medfit warns. The lm/glm route [estimates
it unless you state a
zero](https://data-wise.github.io/medfit/dev/articles/model-parallel.html#residual-covariance-of-the-mediators).

## Limits

- **The regressions must name the variables.**
  [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  finds each path by the variable names, so the model must contain
  `outcome ~ mediator1`; if it does not, extraction stops with “Could
  not find b path (mediator -\> outcome)”.
- **Four-way effects** (a treatment-by-mediator product) need the mean
  structure and a specific syntax; see [Model
  Extraction](https://data-wise.github.io/medfit/dev/articles/extraction.md)
  for what is supported before relying on it.
- **A two-level fit returns `TwoLevelMediationData`.** A fit with two
  `level:` blocks (X, M and Y on level-1 units) extracts to the within
  and between paths; see [Two-level
  mediation](https://data-wise.github.io/medfit/dev/articles/model-twolevel.md)
  for the estimand and its limits. With two or more parallel mediators
  it returns `TwoLevelParallelMediationData` (experimental). Fits with
  more than two levels (condition class
  `medfit_error_lavaan_multilevel`) or with `group =` (class
  `medfit_error_lavaan_multigroup`) are refused. Before the guard,
  extraction returned the within-level (or first-group) paths with the
  total sample size, which is a wrong answer. A single-level fit that
  only sets `cluster =` for robust standard errors still extracts
  ([issue \#394](https://github.com/Data-Wise/medfit/issues/394)).
- To write a model as syntax **without** lavaan, with latent mediators
  and constraints, use the [sem
  engine](https://data-wise.github.io/medfit/dev/articles/model-sem.md).

**Next:** Fit the model in medfit syntax: [The sem engine: paths and
defined
parameters](https://data-wise.github.io/medfit/dev/articles/model-sem.md)

## Related

[Cookbook recipe
10](https://data-wise.github.io/medfit/dev/articles/cookbook.html#i-use-lavaan)
\| [Model
Extraction](https://data-wise.github.io/medfit/dev/articles/extraction.md)
\| [The sem
engine](https://data-wise.github.io/medfit/dev/articles/model-sem.md)
