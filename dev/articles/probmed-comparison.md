# probmed and medfit

probmed builds on medfit: it reads a medfit mediation object and reports
the probability of a mediated shift (P_med), a standardized effect size,
for one mediator, with or without a treatment-by-mediator interaction,
or for parallel mediators. medfit supplies the fit and extracts its
mediation paths and covariance. probmed computes P_med and its
intervals. This page runs both on one fit and lists which medfit objects
probmed 0.10.0 accepts.

> **At a glance**
>
> **Use this when:** you are deciding whether you need P_med from
> probmed on top of a medfit fit.  
> **You get:** one fit analyzed two ways and a compatibility table
> tested against tagged probmed 0.10.0.  
> **Reading time:** 3 min

|  |  |
|----|----|
| **Use medfit when** | you want the indirect, direct and total effects with delta-method or bootstrap intervals, or any model class medfit supports |
| **Use probmed when** | you want P_med and its interval for one mediator or for parallel mediators, or the natural indirect effect of a binary outcome as a risk difference |
| **Both** | share one object: probmed calls [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md) and reads the properties of the medfit object, so a medfit fit is the input to either |

The comparison describes the [probmed 0.10.0 GitHub
release](https://github.com/Data-Wise/probmed/releases/tag/v0.10.0).
probmed is not a dependency of medfit, so the example runs when version
0.7.3 or later is installed. Other builds show the code and the results
quoted below. Since 0.9.0 probmed computes P_med exactly for one
mediator; earlier versions simulated it, so their intervals differ, more
in large samples.

``` r
library(medfit)
```


    Attaching package: 'medfit'

    The following object is masked from 'package:stats':

        decompose

``` r
library(generics)
```


    Attaching package: 'generics'

    The following objects are masked from 'package:base':

        as.difftime, as.factor, as.ordered, intersect, is.element, setdiff,
        setequal, union

``` r
ok <- requireNamespace("probmed", quietly = TRUE) && utils::packageVersion("probmed") >= "0.7.3"
```

## The same fit in both

``` r
fit <- fit_mediation(outcome ~ treatment + mediator1, mediator1 ~ treatment,
                     data = mediation_demo, treatment = "treatment", mediator = "mediator1")
c(nie = nie(fit), nde = nde(fit))
p <- probmed::pmed(fit, n_boot = 500, seed = 1)
c(p_med = p@estimate, lower = p@ci_lower, upper = p@ci_upper)
```

On `mediation_demo` the indirect effect is 0.325 and the direct effect
0.041. P_med is 0.569 with a 95% interval of about 0.536 to 0.607 (500
parametric bootstrap draws, seed 1). The indirect effect is on the
outcome’s own scale. P_med holds treatment fixed at the treated level
and compares outcomes using independent mediator draws under treatment
and control. It gives the probability of a higher outcome in the
treated-mediator scenario, plus half the probability of a tie.

The result is a `PmedResult` that also carries the product of paths
(`p@ie_estimate`, 0.329 here) and, from probmed 0.8.0, the natural
indirect effect with its interval (`p@nie_estimate`, `confint(p)`). In a
linear model like this one they estimate the same effect as medfit’s
`nie(fit)` (0.325); the values differ because probmed reports the mean
of its bootstrap draws. With a binary outcome they do not:
[`nie()`](https://data-wise.github.io/medfit/dev/reference/nie.md) of a
`glm` fit is on the link scale, while probmed’s natural indirect effect
is a difference in risk.

## Which medfit objects probmed accepts

- **One mediator:** a `MediationData` or an `InteractionMediationData`
  from
  [`fit_mediation()`](https://data-wise.github.io/medfit/dev/reference/fit_mediation.md)
  is accepted as it is. The interaction needs a continuous mediator,
  Gaussian models for both, and `se_type = "model"`.
- **Parallel mediators:** a `ParallelMediationData` is accepted when all
  mediators and the outcome are Gaussian. P_med is for the mediators
  jointly.
- **Model terms:** probmed stops when a term carries part of the effect
  outside the main paths, such as `I(M^2)` or a treatment-by-covariate
  product. See its article linked below.
- **Extracts from [`lm()`](https://rdrr.io/r/stats/lm.html) or
  [`glm()`](https://rdrr.io/r/stats/glm.html) fits:** pass the data,
  `extract_mediation(..., data = )`. probmed refits the models on the
  stored data to check the extract. Without the outcome column it stops
  for an interaction and warns for parallel mediators.
- **A fit from
  [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)**
  is not read directly. Extract it first. probmed cannot refit such an
  extract, so it computes P_med and warns that weights were not checked.
  An extract with a treatment-by-mediator product is not accepted: fit
  that model with
  [`fit_mediation()`](https://data-wise.github.io/medfit/dev/reference/fit_mediation.md).
- **Weighted fits** are not a valid input, because probmed has no
  weighted P_med. medfit 0.27.0 and later record the weights and the
  offset of an [`lm()`](https://rdrr.io/r/stats/lm.html) or
  [`glm()`](https://rdrr.io/r/stats/glm.html) fit, and probmed 0.7.6 and
  later stop when they find one (weights that are all 1 are accepted).
  It also stops when an unweighted refit of the stored data does not
  reproduce the fit, the usual result of a `subset`. A weighted
  [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
  extract has no such record and gives only a warning. See [Weighted
  fits](https://data-wise.github.io/medfit/dev/articles/model-weights.md)
  for the effects medfit reports.

## Feature table

Status describes probmed 0.10.0 acting on the medfit object in the first
column.

| Feature | medfit | probmed | Status |
|----|----|----|----|
| P_med from `MediationData` | [`fit_mediation()`](https://data-wise.github.io/medfit/dev/reference/fit_mediation.md), [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md) | `pmed()` | Supported |
| P_med from a weighted Gaussian `MediationData` | `fit_mediation(weights = )` | `pmed()` stops | Unsupported |
| P_med from `ParallelMediationData` | `extract_mediation(structure = "parallel", data = )` | `pmed()` | Supported |
| P_med from `SerialMediationData` | [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md) with `mediator_models` | no method | Unsupported |
| P_med from `InteractionMediationData` | [`fit_mediation()`](https://data-wise.github.io/medfit/dev/reference/fit_mediation.md), `extract_mediation(data = )` | `pmed()` | Supported |
| P_med from a `SEMFit` directly | [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md) | no method | Unsupported |
| P_med from a `SEMFit` after [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md) | `extract_mediation(<SEMFit>)` | `pmed()` | Supported |

“Unsupported” means the call stops today with a message that names the
reason, not that it always will; check the `NEWS.md` of probmed before
relying on a row. medfit’s `ClusterMediationData`,
`TwoLevelMediationData`, `TwoLevelParallelMediationData`,
`JointMediationData` and the FIML classes are not in the table: they
have no probmed workflow and were not exercised here.

## What each package supplies

- **probmed** computes P_med and its interval for the models above,
  using its own parametric and nonparametric bootstrap, deterministic
  MBCO interval for Gaussian models or model-based bootstrap. When
  called with formulas, probmed fits the models with
  [`stats::glm()`](https://rdrr.io/r/stats/glm.html).
- **medfit** supplies fitting and outcome-scale effects in the example
  above. probmed uses medfit to extract mediation paths and covariance.
- **Contract:** medfit’s cross-package tests pin the properties of
  `MediationData` and `ParallelMediationData` in
  `test-dependents-contract.R`. The compatibility table above describes
  the methods in probmed 0.10.0.
- **More detail:** probmed’s article [Using probmed with
  medfit](https://data-wise.github.io/probmed/articles/medfit-integration.html)
  describes the refit check and its limits.

Back to the [Reference
Card](https://data-wise.github.io/medfit/dev/articles/refcard.md), the
[Cookbook](https://data-wise.github.io/medfit/dev/articles/cookbook.md)
or [the RMediation
comparison](https://data-wise.github.io/medfit/dev/articles/rmediation-comparison.md).

**Next:** The same comparison for RMediation: [RMediation and
medfit](https://data-wise.github.io/medfit/dev/articles/rmediation-comparison.md)
