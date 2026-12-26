# Extract Natural Direct Effect (NDE)

Extract the natural direct effect from a mediation analysis result. The
NDE represents the effect of treatment on outcome that does NOT operate
through the mediator(s).

## Usage

``` r
nde(x, ...)
```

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
  or
  [TwoLevelParallelMediationData](https://data-wise.github.io/medfit/dev/reference/TwoLevelParallelMediationData.md)
  object.

- ...:

  Additional arguments passed to methods. For a `TwoLevelMediationData`,
  `level = c("within", "between", "both")` selects the level (within by
  default).

## Value

A numeric scalar of class `mediation_effect` carrying a `type`
attribute.

## Details

Without a treatment-by-mediator product (`MediationData`,
`SerialMediationData`, `ParallelMediationData`) the NDE is the
direct-path coefficient, \\NDE = c'\\. With a product it also depends on
the mediator's mean under no treatment:

- `InteractionMediationData`: \\NDE = CDE + INTref = \theta_1 + \theta_3
  E\[M \mid X = 0, \bar c\]\\.

- `JointMediationData`: \\NDE = \theta_1 + \sum_i \theta\_{3i}
  \mu^\*\_{0i}\\, with \\\mu^\*\_{0i}\\ the mean of mediator \\i\\ under
  no treatment at the covariate means.

## See also

[`nie()`](https://data-wise.github.io/medfit/dev/reference/nie.md),
[`te()`](https://data-wise.github.io/medfit/dev/reference/te.md),
[`pm()`](https://data-wise.github.io/medfit/dev/reference/pm.md),
[`paths()`](https://data-wise.github.io/medfit/dev/reference/paths.md),
[`decompose()`](https://data-wise.github.io/medfit/dev/reference/decompose.md)

## Examples

``` r
med_data <- fit_mediation(
  formula_y = outcome ~ treatment + mediator1 + covariate1 + covariate2,
  formula_m = mediator1 ~ treatment + covariate1 + covariate2,
  data = mediation_demo,
  treatment = "treatment",
  mediator = "mediator1"
)

nde(med_data)
#> Natural Direct Effect (NDE): 0.2058
```
