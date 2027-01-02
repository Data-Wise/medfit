# Tidy, Glance, and Inference Methods for medfit Objects

`tidy()` converts a mediation data object or a
[BootstrapResult](https://data-wise.github.io/medfit/dev/reference/BootstrapResult.md)
into a tidy tibble, one row per path coefficient or effect. `glance()`
returns a one-row summary. The base generics
[`stats::coef()`](https://rdrr.io/r/stats/coef.html),
[`stats::vcov()`](https://rdrr.io/r/stats/vcov.html),
[`stats::confint()`](https://rdrr.io/r/stats/confint.html), and
[`stats::nobs()`](https://rdrr.io/r/stats/nobs.html) also have methods
for every mediation class; see Details.

`tidy()` and `glance()` are the generics of the generics package, which
medfit re-exports:
[`library(medfit)`](https://data-wise.github.io/medfit/) is enough to
call them. broom exports the same two functions, so the two packages do
not mask each other.

    tidy(x, ...)
    glance(x, ...)

## Arguments

- x:

  A
  [MediationData](https://data-wise.github.io/medfit/dev/reference/MediationData.md),
  [SerialMediationData](https://data-wise.github.io/medfit/dev/reference/SerialMediationData.md),
  [ParallelMediationData](https://data-wise.github.io/medfit/dev/reference/ParallelMediationData.md),
  [InteractionMediationData](https://data-wise.github.io/medfit/dev/reference/InteractionMediationData.md),
  [JointMediationData](https://data-wise.github.io/medfit/dev/reference/JointMediationData.md),
  [ClusterMediationData](https://data-wise.github.io/medfit/dev/reference/ClusterMediationData.md),
  [TwoLevelMediationData](https://data-wise.github.io/medfit/dev/reference/TwoLevelMediationData.md),
  [TwoLevelParallelMediationData](https://data-wise.github.io/medfit/dev/reference/TwoLevelParallelMediationData.md),
  [BootstrapResult](https://data-wise.github.io/medfit/dev/reference/BootstrapResult.md),
  or
  [SEMFit](https://data-wise.github.io/medfit/dev/reference/SEMFit.md)
  object (a `SEMFit` has its own columns; see
  [SEMFit-methods](https://data-wise.github.io/medfit/dev/reference/SEMFit-methods.md)).
  A `TwoLevelMediationData` has within and between rows (`nie_within`,
  `nie_between`, `nie_contrast`, ...); the between effect rows and the
  contrast are `NA` with a classed warning when the between level is
  unidentified (the contrast also when both `a` and `b` are equated
  across levels) (between path rows are `NA` without one). A
  `TwoLevelParallelMediationData` has the same rows, with path rows
  `a_<mediator>_within` and so on, one specific indirect effect per
  mediator (`nie_<mediator>_within`, `nie_<mediator>_between`,
  `nie_<mediator>_contrast`) and the total effects, and the same `NA`
  rules and classed warnings; its `glance()` row holds `nie_within`,
  `nie_between`, `nie_contrast`, `n_mediators`, `n_clusters`, `nobs`,
  `converged`, `between_identified` and `admissible`.

- ...:

  Passed to the class method: `type` (`"all"`, `"paths"`, `"effects"`,
  and for interaction objects `"components"`; a
  [BootstrapResult](https://data-wise.github.io/medfit/dev/reference/BootstrapResult.md)
  accepts and ignores it), `conf_int` (`TRUE` or `FALSE`, add
  `conf_low`/`conf_high`), and `conf_level` (one number from 0 to 1;
  without a level, 0.95 for a fit and the stored limits for a
  [BootstrapResult](https://data-wise.github.io/medfit/dev/reference/BootstrapResult.md);
  `NULL` counts as not written). See the section on confidence limits.
  `glance()` takes none of these.

## Value

`tidy()`: a tibble (a data frame if tibble is not installed) with
columns `term`, `estimate`, `std_error`, and, when the limits are on,
`conf_low` and `conf_high`.

`glance()`: a one-row tibble with `nie`, `nde`, `te`, `pm`, `nobs`, and
`converged`; interaction objects add `interaction` and `m_star`, and
joint objects add `cde`, `structure`, `n_mediators`, `interactions`, and
`m_star`.

## Details

Path standard errors are the square roots of the diagonal of `@vcov`.
Effect standard errors (NIE, NDE, TE, and for interaction objects the
four-way components) use the delta method over the full `@vcov`, the
same computation as `confint(parm = "effects")`, so
`tidy(conf_int = TRUE)` reproduces
[`confint()`](https://rdrr.io/r/stats/confint.html) exactly. Intervals
are normal approximations (\\\hat{\theta} \pm z \\ SE\\); the sampling
distribution of a product of coefficients is skewed, so for inference on
indirect effects prefer
[`bootstrap_mediation()`](https://data-wise.github.io/medfit/dev/reference/bootstrap_mediation.md).
`tidy()` raises no warning about this;
[`confint()`](https://rdrr.io/r/stats/confint.html) does.

For a serial chain fitted as separate lm/glm regressions, `@vcov` has
zero covariances between equations, and the effect standard errors
inherit that. The proportion mediated (reported by `glance()`) has no
standard error: it is a ratio whose delta-method standard error is
unstable when the total effect is near zero, so bootstrap it instead.

### Confidence limits of `tidy()`

The default differs between the two kinds of object. A
[BootstrapResult](https://data-wise.github.io/medfit/dev/reference/BootstrapResult.md)
carries an interval, computed when the result was made, so `tidy()`
shows it unless asked not to. The mediation data objects and a `SEMFit`
carry estimates and a covariance matrix, and `tidy()` computes limits
from them only when asked.

For a mediation data object or a `SEMFit`:

- nothing written: no limits;

- `conf_int = TRUE`: limits at `conf_level`, 0.95 if no level is
  written;

- `conf_level` written: limits at that level, also without
  `conf_int = TRUE`. This differs from broom, where `conf.level` alone
  does nothing;

- `conf_int = FALSE`: no limits, whatever the level, which is still
  checked.

For a
[BootstrapResult](https://data-wise.github.io/medfit/dev/reference/BootstrapResult.md):

- nothing written, or `conf_int = TRUE` alone: the limits stored in the
  result, without a warning;

- `conf_level` written: the limits of `confint(level = )` for the
  result, with its warnings (`NA` with a warning for a plugin result,
  `NA` without one when bounded FIML inference is withheld);

- `conf_int = FALSE`: no limits, and no interval is computed.

`std_error` does not depend on these arguments. `conf_level = NULL`
counts as not written, so a wrapper can pass it on as "no wish".

### Other arguments

An argument that `tidy()` does not use, named or not, is not evaluated;
it gives one warning of class `medfit_warning_tidy_unknown_argument`
that names it, and the result is the same as without it. The old names
`conf.int` and `conf.level` still work, with a deprecation warning. An
old and a new name of one argument in the same call, such as
`conf.level` with `conf_level`, stop with an error of class
`medfit_error_tidy_argument_names`.

### Bounded FIML

For data extracted from a bounded FIML fit, `tidy()`, coefficients,
covariance and normal path/effect intervals are supported, but
`glance()`,
[`pm()`](https://data-wise.github.io/medfit/dev/reference/pm.md) and
bootstrap intervals refuse. The bootstrap recommendations above apply
only to other supported objects. `glance()` on the source
[SEMFit](https://data-wise.github.io/medfit/dev/reference/SEMFit.md)
instead retains likelihood and information-criterion fields, with model
tests unavailable. See
[`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
for the bounded model, assumptions and inference limits.

### Base methods

- `coef(object, type = "paths")`: the path coefficients;
  `type = "effects"` gives the effects, `"all"` both, and for
  interaction objects `"components"` gives the four-way components.

- `vcov(object)`: the stored `@vcov`, covering every entry of
  `@estimates`.

- `confint(object, parm = "paths", level = 0.95)`: normal intervals for
  the paths, or with `parm = "effects"` for the effects using the
  delta-method standard errors above (interaction objects also accept
  `parm = "components"`). With `parm = "effects"` it warns that the
  normal approximation may be inaccurate for an indirect effect.

- `nobs(object)`: the number of observations.

## See also

[`bootstrap_mediation()`](https://data-wise.github.io/medfit/dev/reference/bootstrap_mediation.md),
[MediationData](https://data-wise.github.io/medfit/dev/reference/MediationData.md)

## Examples

``` r
med_data <- fit_mediation(
  formula_y = outcome ~ treatment + mediator1 + covariate1 + covariate2,
  formula_m = mediator1 ~ treatment + covariate1 + covariate2,
  data = mediation_demo,
  treatment = "treatment",
  mediator = "mediator1"
)
# medfit exports the tidy() of the generics package
tidy(med_data)
#> # A tibble: 6 × 3
#>   term    estimate std_error
#>   <chr>      <dbl>     <dbl>
#> 1 a          0.583    0.0989
#> 2 b          0.571    0.0535
#> 3 c_prime    0.206    0.110 
#> 4 nie        0.333    0.0645
#> 5 nde        0.206    0.110 
#> 6 te         0.539    0.119 
tidy(med_data, type = "effects", conf_int = TRUE)
#> # A tibble: 3 × 5
#>   term  estimate std_error conf_low conf_high
#>   <chr>    <dbl>     <dbl>    <dbl>     <dbl>
#> 1 nie      0.333    0.0645  0.206       0.459
#> 2 nde      0.206    0.110  -0.00936     0.421
#> 3 te       0.539    0.119   0.304       0.773
# a written level turns the limits on
tidy(med_data, conf_level = 0.90)
#> # A tibble: 6 × 5
#>   term    estimate std_error conf_low conf_high
#>   <chr>      <dbl>     <dbl>    <dbl>     <dbl>
#> 1 a          0.583    0.0989   0.420      0.745
#> 2 b          0.571    0.0535   0.483      0.659
#> 3 c_prime    0.206    0.110    0.0252     0.386
#> 4 nie        0.333    0.0645   0.227      0.439
#> 5 nde        0.206    0.110    0.0252     0.386
#> 6 te         0.539    0.119    0.342      0.735
glance(med_data)
#> # A tibble: 1 × 6
#>     nie   nde    te    pm  nobs converged
#>   <dbl> <dbl> <dbl> <dbl> <int> <lgl>    
#> 1 0.333 0.206 0.539 0.618   400 TRUE     
```
