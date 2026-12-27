# The regmedint engine

[Models](https://data-wise.github.io/medfit/dev/articles/models.md) ›
Single mediator › The regmedint engine

`engine = "regmedint"` computes the effects from the closed-form
regression formulas of VanderWeele, with analytical standard errors. It
needs the suggested `regmedint` package. Part of the
[Models](https://data-wise.github.io/medfit/dev/articles/models.md)
collection.

|  |  |
|----|----|
| **Structure** | one mediator, with or without an X by M term |
| **Class returned** | `MediationData`, or `InteractionMediationData` with a product |
| **Set with** | `engine = "regmedint"` in [`fit_mediation()`](https://data-wise.github.io/medfit/dev/reference/fit_mediation.md) |
| **Needs** | a numeric 0/1 treatment and the same covariates in both formulas |

## Fit it

``` r
fit_rm <- fit_mediation(
  outcome ~ treatment + mediator1 + covariate1 + covariate2,
  mediator1 ~ treatment + covariate1 + covariate2,
  data = mediation_demo, treatment = "treatment", mediator = "mediator1",
  engine = "regmedint"
)
nie(fit_rm)
```

    Natural Indirect Effect (NIE): 0.3328

## Compare with the default engine

``` r
fit_glm <- fit_mediation(
  outcome ~ treatment + mediator1 + covariate1 + covariate2,
  mediator1 ~ treatment + covariate1 + covariate2,
  data = mediation_demo, treatment = "treatment", mediator = "mediator1"
)
c(regmedint = unname(nie(fit_rm)), glm = unname(nie(fit_glm)))
```

    regmedint       glm
    0.3327695 0.3327695 

## When to choose it

| Choose `regmedint` when | Choose the default `glm` engine when |
|----|----|
| you want the closed-form standard errors for the four-way decomposition | you need weights or the sandwich covariance |
| you already use `regmedint` and want the same numbers | you want the engine with the widest options |

## Limits

- No `weights` and no `se_type = "sandwich"`.
- The treatment must be numeric 0/1 and both formulas must carry the
  same covariates.
- The responses must be columns of the data, not `log(Y)`. Formulas
  cannot have an [`offset()`](https://rdrr.io/r/stats/offset.html) or
  drop the intercept, and `formula_y` needs the main effects of the
  treatment and the mediator. The links are the identity for
  [`gaussian()`](https://rdrr.io/r/stats/family.html) and the logit for
  [`binomial()`](https://rdrr.io/r/stats/family.html). The engine stops
  for other formulas and links, unless `engine_args` sets that part of
  the model, such as `yreg = "poisson"`.
- `yreg = "loglinear"` is a modified Poisson regression for a binary
  outcome, with robust standard errors. `yreg = "poisson"` is for
  counts, with model-based ones.
- Engine-specific settings go through `engine_args`; the reference level
  of the mediator for the controlled direct effect is `m_star`.

**Next:** Choose an interval: [Which interval should I
use?](https://data-wise.github.io/medfit/dev/articles/guide-intervals.md)

## Related

[Treatment-by-mediator
interaction](https://data-wise.github.io/medfit/dev/articles/model-interaction.md)
\| [Simple
mediation](https://data-wise.github.io/medfit/dev/articles/model-simple.md)
\| [Getting
Started](https://data-wise.github.io/medfit/dev/articles/getting-started.md)
