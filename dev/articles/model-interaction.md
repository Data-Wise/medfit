# Treatment-by-mediator interaction

[Models](https://data-wise.github.io/medfit/dev/articles/models.md) ›
Single mediator › Treatment-by-mediator interaction

**Use this when:** your outcome model includes a treatment-by-mediator
interaction and you want to decompose the total effect. If you already
have fitted models, start with the extraction examples for
[lm/glm](https://data-wise.github.io/medfit/dev/articles/extraction.html#interaction-with-lmglm)
or
[lavaan](https://data-wise.github.io/medfit/dev/articles/extraction.html#interaction-with-lavaan).
Part of the
[Models](https://data-wise.github.io/medfit/dev/articles/models.md)
collection.

|  |  |
|----|----|
| **Structure** | X to M to Y, with an X by M term in the outcome model |
| **Class returned** | `InteractionMediationData` |
| **Routes** | [`fit_mediation()`](https://data-wise.github.io/medfit/dev/reference/fit_mediation.md) (glm or `regmedint` engine), [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md) on `lm`/`glm`, lavaan or a native [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md) fit |
| **Needs** | A reference mediator level `m_star`; see the family limits for each route below |

## Fit it

Write the product in the outcome formula; medfit recognizes it and
returns the four-way class. `m_star` is the mediator level at which the
controlled direct effect is evaluated (default 0).

``` r
fit <- fit_mediation(
  outcome_int ~ treatment * mediator1 + covariate1 + covariate2,
  mediator1 ~ treatment + covariate1 + covariate2,
  data = mediation_demo, treatment = "treatment", mediator = "mediator1",
  m_star = 0
)
class(fit)[1]
```

    [1] "medfit::InteractionMediationData"

``` r
decompose(fit)
```

           cde    int_ref    int_med        pie        nde        nie      total
    0.21521278 0.04353909 0.27709549 0.34001758 0.25875187 0.61711307 0.87586495 

## The four parts

| Part | Name | Reads as |
|----|----|----|
| `cde` | controlled direct effect | effect of the treatment with the mediator held at `m_star` |
| `int_ref` | reference interaction | interaction due to the mediator’s level without the treatment |
| `int_med` | mediated interaction | interaction that operates through the treatment’s effect on the mediator |
| `pie` | pure indirect effect | effect through the mediator with no interaction |

``` r
parts <- decompose(fit)
c(nde = unname(parts["cde"] + parts["int_ref"]),
  nie = unname(parts["int_med"] + parts["pie"]),
  total = unname(sum(parts[c("cde", "int_ref", "int_med", "pie")])))
```

          nde       nie     total
    0.2587519 0.6171131 0.8758649 

The natural direct effect is `cde + int_ref`, the natural indirect
effect is `int_med + pie`, and the four add to the total effect.

For a treatment contrast from 0 to 1 with continuous mediator and
outcome, let \\a\\ be the treatment coefficient in the mediator model
and \\b\\, \\c\\ and \\d\\ the mediator, treatment and product
coefficients in the outcome model. At fixed covariate values, write
\\m_0\\ for the expected mediator under control. Then CDE is \\c+d
m^\*\\, INTref is \\d(m_0-m^\*)\\, INTmed is \\d\\a\\, and PIE is
\\b\\a\\. A causal interpretation requires the identification
assumptions for the four-way decomposition (VanderWeele, 2014).

### The effects at drawn coefficients

The NDE and the total effect need \\m_0\\ at the covariate means.
[`mediator_reference_mean()`](https://data-wise.github.io/medfit/dev/reference/mediator_reference_mean.md)
returns it as weights on `@estimates` plus a constant (the mean offset),
so that you can compute both effects for any draw of the coefficients:

``` r
ref <- mediator_reference_mean(fit)
est <- fit@estimates
m0 <- sum(ref$weights * est[names(ref$weights)]) + ref$constant
c(formula = est[["c_prime"]] + est[["theta3"]] * m0, nde = as.numeric(nde(fit)))
```

      formula       nde
    0.2587519 0.2587519 

The function needs medfit 0.29.0 or later. It returns `NULL` when the
models are not both linear, when the paths were extracted with
`standardized = TRUE`, or when the object no longer holds the values of
its fit, for example because `@data` was removed or replaced. The help
page of
[`mediator_reference_mean()`](https://data-wise.github.io/medfit/dev/reference/mediator_reference_mean.md)
lists every case.

## Same result from the closed-form engine

`engine = "regmedint"` computes the same quantities from the closed-form
regression formulas, with analytical standard errors (needs the
suggested `regmedint` package).

``` r
fit_rm <- fit_mediation(
  outcome_int ~ treatment * mediator1 + covariate1 + covariate2,
  mediator1 ~ treatment + covariate1 + covariate2,
  data = mediation_demo, treatment = "treatment", mediator = "mediator1",
  engine = "regmedint"
)
all.equal(decompose(fit_rm), decompose(fit))
```

    [1] TRUE

The adapter maps regmedint’s output to the four components as `cde`,
`pnde - cde`, `tnie - pnie` and `pnie`, respectively. Use
`confint(fit_rm, parm = "components")` for analytical intervals.

### The reference mediator level

Increasing the reference mediator level by one unit adds the product
coefficient to CDE and subtracts it from INTref. To evaluate the
controlled direct effect at a mediator level of 1, pass `m_star = 1`:

``` r
med_rm_m1 <- fit_mediation(
  formula_y = outcome_int ~ treatment * mediator1 + covariate1 + covariate2,
  formula_m = mediator1 ~ treatment + covariate1 + covariate2,
  data = mediation_demo,
  treatment = "treatment",
  mediator = "mediator1",
  engine = "regmedint",
  m_star = 1
)

med_rm_m1@m_star   # the reference level that was used
```

    [1] 1

``` r
med_rm_m1@cde      # direct effect, holding the mediator at that level
```

    [1] 0.6907969

The two terms shift in exactly compensating directions, so
[`nde()`](https://data-wise.github.io/medfit/dev/reference/nde.md),
[`nie()`](https://data-wise.github.io/medfit/dev/reference/nie.md),
[`te()`](https://data-wise.github.io/medfit/dev/reference/te.md), and
[`pm()`](https://data-wise.github.io/medfit/dev/reference/pm.md) are
**invariant** to `m_star` — only the CDE/INTref split moves. Passing
`m_star` to a fit with no treatment-by-mediator term is an error, not a
silent no-op.

The engines reach the same answer by different routes. `engine = "glm"`
applies `m_star` at *extraction* time, after the coefficients are fit;
`engine = "regmedint"` hands the same value to
[`regmedint::regmedint()`](https://rdrr.io/pkg/regmedint/man/regmedint.html)
as its `m_cde` argument, where the closed-form estimator consumes it at
*fitting* time. Because the two names denote one quantity, `m_cde` is
not accepted in `engine_args` — use `m_star`.

### Other engine settings

Everything regmedint-specific that is *not* the reference level goes
through `engine_args`:

``` r
med_rmi2 <- fit_mediation(
  formula_y = outcome_int ~ treatment * mediator1 + covariate1 + covariate2,
  formula_m = mediator1 ~ treatment + covariate1 + covariate2,
  data = mediation_demo,
  treatment = "treatment",
  mediator = "mediator1",
  engine = "regmedint",
  m_star = 1,           # reference mediator level (default 0)
  engine_args = list(
    c_cond = c(0, 0),   # covariate levels for the conditional effects (one per covariate)
    interaction = TRUE  # override the formula-based auto-detection
  )
)
```

Recognized names are `interaction`, `cvar`, `mreg`, `yreg`, `a0`, `a1`,
and `c_cond`; each replaces a value the adapter would otherwise derive
from the formulas, families, and data.

**Scope.** The regmedint engine needs a numeric 0/1 treatment and a
linear (Gaussian) mediator model; the outcome may be Gaussian or
binomial, or another type set with `engine_args`, such as
`yreg = "poisson"`. Outside that range regmedint’s closed-form effects
stop being the products of regression coefficients that `MediationData`
and `InteractionMediationData` are defined in terms of, so the adapter
raises an explicit error instead of returning an object whose numbers
would disagree with
[`nie()`](https://data-wise.github.io/medfit/dev/reference/nie.md).
`weights` and `se_type = "sandwich"` are likewise refused rather than
silently ignored. `regmedint` is a suggested package — install it with
`install.packages("regmedint")`.

## The sem engine

[`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
reads the product as `treatment:mediator1` (the colon, no spaces) and
fits it by maximum likelihood with no other package. A product turns the
mean structure on, because the four-way parts need the mediator
intercept. The sandwich covariance is the standard-error choice for a
product, and the fit warns once when the global model test is not
available (here the product contains the mediator, which is itself a
regression target).

``` r
syntax <- "
  mediator1 ~ treatment + covariate1 + covariate2
  outcome_int ~ treatment + mediator1 + treatment:mediator1 + covariate1 + covariate2
"
sem <- fit_sem(syntax, mediation_demo, se_type = "sandwich")
```

    Warning: the model test is not valid for this model: the product
    'mediator1:treatment' has an endogenous factor ('mediator1'). `glance()` and
    `summary()` report the chi-square, df and p-value as NA, and `anova()` and
    `mbco_sem()` refuse. The coefficients equal equation-wise OLS, and the sandwich
    standard errors (observed information) are unaffected.

``` r
x_sem <- extract_mediation(sem, treatment = "treatment", mediator = "mediator1",
                           outcome = "outcome_int")
class(x_sem)[1]
```

    [1] "medfit::InteractionMediationData"

``` r
all.equal(decompose(x_sem), decompose(fit))
```

    [1] TRUE

The parts equal the `lm`/`glm` route, since each coefficient equals its
equation-wise least-squares estimate. `m:x` is the stored name whichever
order you write the product in (`treatment:mediator1` and
`mediator1:treatment` are one term), so `tidy(sem)` shows
`outcome_int~mediator1:treatment`.

**Centering matters.** The reference level `m_star = 0` and the mediator
mean at `treatment = 0` depend on where the mediator is centered. The
natural direct and indirect effects and the total do not; the split of
the direct effect between CDE and INTref does. Center the mediator at
the mean (or another meaningful value) before you read CDE:

``` r
d <- mediation_demo
d$m_c <- d$mediator1 - mean(d$mediator1)
sem_c <- suppressWarnings(fit_sem(
  "m_c ~ treatment + covariate1 + covariate2
   outcome_int ~ treatment + m_c + treatment:m_c + covariate1 + covariate2",
  d, se_type = "sandwich"
))
x_c <- extract_mediation(sem_c, treatment = "treatment", mediator = "m_c",
                         outcome = "outcome_int")
rbind(raw = decompose(x_sem), centered = decompose(x_c))
```

                   cde     int_ref   int_med       pie       nde       nie
    raw      0.2152128  0.04353909 0.2770955 0.3400176 0.2587519 0.6171131
    centered 0.3979924 -0.13924048 0.2770955 0.3400176 0.2587519 0.6171131
                 total
    raw      0.8758649
    centered 0.8758649

CDE and INTref move with the centering; NDE, NIE and the total stay put.

The chi-square, df and p-value are `NA` for this fit,
[`anova()`](https://rdrr.io/r/stats/anova.html) and
[`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
refuse, and `information = "expected"` is refused, because the product
contains a regression target;
[`logLik()`](https://rdrr.io/r/stats/logLik.html), AIC and BIC stay
defined, but those of a fit with the product are not comparable with
those of a fit without it, so `AIC(fit_a, fit_b)` and
[`BIC()`](https://rdrr.io/r/stats/AIC.html) refuse such a pair. The
[supported class and each
limit](https://data-wise.github.io/medfit/dev/articles/model-sem.html#product-terms)
lists what else a product model cannot contain, with the message for
each.

``` r
glance(sem)[c("chisq", "df", "p_value")]
```

    # A tibble: 1 × 3
      chisq    df p_value
      <dbl> <dbl>   <dbl>
    1    NA    NA      NA

``` r
tryCatch(anova(sem, sem), error = function(e) conditionMessage(e))
```

    [1] "anova() is not available for 'sem', a model with a product term: the product 'mediator1:treatment' has an endogenous factor ('mediator1'). The model test and a likelihood-ratio contrast against another fit are not chi-square there. The coefficients and the sandwich standard errors (`se_type = \"sandwich\"`, observed information) are unaffected."

## Limits

- For lm/glm extraction, only products written with `:` or `*` in the
  **outcome** model are recognized. A product precomputed as a data
  column cannot be seen and would be ignored, so write it in the
  formula.
- Four-way lm/glm extraction requires Gaussian identity-link models. See
  [glm
  families](https://data-wise.github.io/medfit/dev/articles/model-glm-families.md)
  for what is supported there.
- For lavaan, supply the product column, fit a mean structure and name
  the product in [the extraction
  call](https://data-wise.github.io/medfit/dev/articles/extraction.html#interaction-with-lavaan).
- The native route reads a product written in the model syntax
  (`treatment:mediator1`), not a precomputed data column, and only
  inside the [supported
  class](https://data-wise.github.io/medfit/dev/articles/model-sem.html#product-terms):
  recursive, no residual covariance between outcomes, free coefficients
  and intercepts, none shared. Without the product,
  `decomposition = "four_way"` is refused with a message that says to
  add it.

**Next:** Choose an interval: [Which interval should I
use?](https://data-wise.github.io/medfit/dev/articles/guide-intervals.md)

## Related

[Simple
mediation](https://data-wise.github.io/medfit/dev/articles/model-simple.md)
\| [Cookbook recipe
7](https://data-wise.github.io/medfit/dev/articles/cookbook.html#treatment-by-mediator-interaction)
\| [Model
Extraction](https://data-wise.github.io/medfit/dev/articles/extraction.md)
\| [Methods and
Formulas](https://data-wise.github.io/medfit/dev/articles/methods.md)
