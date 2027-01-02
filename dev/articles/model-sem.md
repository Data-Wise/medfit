# The sem engine: paths and defined parameters

[Models](https://data-wise.github.io/medfit/dev/articles/models.md) ›
SEM and lavaan › The sem engine: paths and defined parameters

Write the model as syntax and fit it by maximum likelihood with no other
package. This is the first of five pages on the sem engine. Part of the
[Models](https://data-wise.github.io/medfit/dev/articles/models.md)
collection.

|  |  |
|----|----|
| **Structure** | any path model you can write as syntax; this page uses simple mediation |
| **Class returned** | `SEMFit`, then `MediationData` from [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md) |
| **Routes** | `fit_sem(syntax, data)`, or `fit_mediation(model = syntax, engine = "sem")` |
| **Syntax** | [`?"medfit-syntax"`](https://data-wise.github.io/medfit/dev/reference/medfit-syntax.md) lists every statement |

The five pages: this one (paths and defined parameters), [a latent
mediator](https://data-wise.github.io/medfit/dev/articles/model-sem-latent.md),
[constraints and the MBCO
test](https://data-wise.github.io/medfit/dev/articles/model-sem-constraints.md),
and [several mediators and
weights](https://data-wise.github.io/medfit/dev/articles/model-sem-multi.md),
and [categorical
covariates](https://data-wise.github.io/medfit/dev/articles/model-sem-factors.md).

These examples use the default listwise path. For the separate bounded
FIML opt-in (since 0.16.0; covariates and two mediators since 0.17.0)
and its narrower support, see the [sem engine
guide](https://data-wise.github.io/medfit/dev/articles/sem-guide.html#bounded-fiml).

## Fit it

Label a path with `name * variable`; `:=` defines a new quantity from
labels and gives it a delta-method standard error.

``` r
syntax <- "
  mediator1 ~ a * treatment + covariate1 + covariate2
  outcome ~ b * mediator1 + cp * treatment + covariate1 + covariate2
  ab := a * b
  total := cp + a * b
"
fit <- fit_sem(syntax, mediation_demo)
fit
```

    SEMFit (native maximum likelihood)
    ==================================

      Observations:  400
      Parameters:    11 free, 0 df
      Information:   observed
      Std. errors:   model-based
      Converged:     Yes
      logLik is conditional on: treatment, covariate1, covariate2

    Defined parameters:
      ab              0.3328  (SE 0.0642)
      total           0.5386  (SE 0.1187)

    Use summary() for the parameter table and diagnostics.

[`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
returns a `SEMFit`. Read the defined parameters straight from it:

``` r
fit@defined
```

       name       expr       est         se
    1    ab      a * b 0.3327695 0.06415544
    2 total cp + a * b 0.5385678 0.11873128

`summary(fit)` prints the full parameter table, the optimizer
diagnostics and a table of the settings the fit used against lavaan’s
defaults ([below](#settings-vs-lavaan)).

## Get the usual objects

[`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
turns the fit into a `MediationData`, so
[`nie()`](https://data-wise.github.io/medfit/dev/reference/nie.md),
[`tidy()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
and the bootstrap work as on any other page:

``` r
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

For one mediator,
[`fit_mediation()`](https://data-wise.github.io/medfit/dev/reference/fit_mediation.md)
does both steps:

``` r
x2 <- fit_mediation(model = syntax, data = mediation_demo,
                    treatment = "treatment", mediator = "mediator1",
                    engine = "sem")
nie(x2)
```

    Natural Indirect Effect (NIE): 0.3328

## Intercepts

Since 0.15.0 every sem engine fit has a mean structure by default
(`meanstructure` left unset is `TRUE`), with a free intercept for every
observed variable you did not mention, as lavaan does with
`meanstructure = TRUE`. You write an intercept (`y ~ 1`, or `1` as a
term, `y ~ 1 + x`) to restrict it or to give it a label. The paths,
variances and their standard errors are the same as without the mean
structure; the fit also reports the intercepts and the mean of each
exogenous variable (fixed with the other exogenous moments by default,
so those rows have no standard error).

``` r
paths <- "mediator1 ~ a * treatment\noutcome ~ b * mediator1 + cp * treatment"
free <- fit_sem(paste0(paths, "\noutcome ~ 1"), mediation_demo)
tidy(free)[tidy(free)$op == "~1", c("term", "estimate", "std_error")]
```

    # A tibble: 3 × 3
      term        estimate std_error
      <chr>          <dbl>     <dbl>
    1 outcome~1      0.231    0.0774
    2 mediator1~1    0.155    0.0763
    3 treatment~1    0.502   NA     

An intercept you fix or constrain is a restriction, so it can change the
other estimates. Fixing the outcome intercept at 0 costs one degree of
freedom, and [`anova()`](https://rdrr.io/r/stats/anova.html) compares
the two fits:

``` r
zero <- fit_sem(paste0(paths, "\noutcome ~ 0*1"), mediation_demo)
c(free = free@theta[["cp"]], fixed_at_zero = zero@theta[["cp"]])
```

             free fixed_at_zero
       0.04057665    0.26236776 

``` r
anova(free, zero)
```

    Likelihood-ratio (chi-square difference) test for SEMFit models

    n = 400; Chisq is n times the minimized discrepancy

         Df  Chisq Chisq diff Df diff Pr(>Chisq)
    free  0 0.0000
    zero  1 8.8141     8.8141       1   0.002989 **
    ---
    Signif. codes:  0 '***' 0.001 '**' 0.01 '*' 0.05 '.' 0.1 ' ' 1

Equating two intercepts works the same way (`i1 == i2` with labels `i1`
and `i2`). `meanstructure = NULL` fits a mean structure only when the
model writes an intercept or a product (the 0.14.x rule), and
`meanstructure = FALSE` fits covariances only. A latent variable’s mean
is fixed at 0, and a free latent intercept stops with “latent means are
planned for a later release”.
[`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
reads the paths exactly as before; add a product term and it returns the
four-way decomposition ([below](#product-terms)).

## Compared with the `glm` engine

The two engines agree on the estimates and differ slightly in the
standard errors, because the sem engine uses maximum-likelihood (not
least-squares) variances:

``` r
glm_fit <- fit_mediation(
  outcome ~ treatment + mediator1 + covariate1 + covariate2,
  mediator1 ~ treatment + covariate1 + covariate2,
  data = mediation_demo, treatment = "treatment", mediator = "mediator1"
)
rbind(native = tidy(x, type = "effects")$std_error,
      glm = tidy(glm_fit, type = "effects")$std_error)
```

                 [,1]      [,2]      [,3]
    native 0.06415544 0.1090891 0.1187313
    glm    0.06449767 0.1097774 0.1194466

## Product terms

`x:m` (the colon, no spaces) on the right side of a regression is the
product of two observed variables, as in lavaan. The engine builds the
column `x * m` from `data` after listwise deletion and treats it as an
observed exogenous variable, so the likelihood, the constraints and the
mean structure are the same as for any other regressor. `x:m` and `m:x`
are one term, stored under the canonical name (the two names sorted in
the C locale, `m:x`), and a label (`b*x:m`) names the coefficient. A
product needs the mean structure, which is on by default. Writing the
treatment-by-mediator product in the outcome equation makes
[`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
return the four-way decomposition; the [interaction
page](https://data-wise.github.io/medfit/dev/articles/model-interaction.html#the-native-engine)
runs a worked example, including why centering the mediator matters.

``` r
four <- fit_sem(
  "mediator1 ~ treatment
   outcome_int ~ treatment + mediator1 + mediator1:treatment",
  mediation_demo, se_type = "sandwich"
)
```

    Warning: the model test is not valid for this model: the product
    'mediator1:treatment' has an endogenous factor ('mediator1'). `glance()` and
    `summary()` report the chi-square, df and p-value as NA, and `anova()` and
    `mbco_sem()` refuse. The coefficients equal equation-wise OLS, and the sandwich
    standard errors (observed information) are unaffected.

``` r
tidy(four)[1:4, c("term", "estimate", "std_error")]
```

    # A tibble: 4 × 3
      term                            estimate std_error
      <chr>                              <dbl>     <dbl>
    1 mediator1~treatment               0.456     0.108
    2 outcome_int~treatment             0.0405    0.119
    3 outcome_int~mediator1             0.713     0.0699
    4 outcome_int~mediator1:treatment   0.500     0.102 

The warning above says the global model test is not available for this
model, because the product contains the mediator, which is a regression
target (details below). The coefficients and the sandwich standard
errors are unaffected.

A product is fitted only in the class below. Anything else stops, naming
the feature, with a message that says it is not yet supported with
products; the same model works without the product. Each row gives the
limit and the start of its message.

| Limit | Message (starts with, or contains) |
|:---|:---|
| A space around `:` | “a product ‘:’ needs a variable name on each side, written without spaces (x:m)” |
| `x:x`, `x:m:w` | “of a variable with itself is not supported”, “a three-way or higher product” |
| A product as a left side (`x:m ~ y`, `x:m ~~ y`) | “cannot be a left side” |
| A product in `=~` or in a constraint expression | “is only valid on the right side of a regression” |
| A latent variable in a product | “products with latent variables are not supported in this version” |
| One product twice in an equation | “are the same product (canonical name” |
| A factor that is the target or downstream of it (`y ~ x + x:y`) | “(rule 8: no outcome-derived regressors)” |
| A loop of regressions | “The model is not recursive” |
| A residual covariance between outcomes | “A product model cannot have a residual covariance (rule 9)” |
| A label shared by two rows | “is used on more than one parameter” |
| A fixed coefficient | “has a fixed coefficient (rule 9)” |
| An inline bound on a coefficient or intercept (`lower(0)*x`) | “has a bound (rule 9” |
| `==`, `<` or `>` naming a coefficient label (`a < 1` too) | “names the coefficient label” |
| A fixed, shared or constrained intercept | “(rule 9, intercept clause” |
| `meanstructure = FALSE` | “`meanstructure = FALSE`, but the model has a product term” |
| A data column `m:x` that is not `x * m` | “is not the product of” |
| A product input that is not numeric, factor, character or logical (a date) | “needs numeric variables” |
| `information = "expected"`, endogenous factor | “is not available for a model with a product of an endogenous variable” |
| [`anova()`](https://rdrr.io/r/stats/anova.html) or [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md), endogenous factor | “is not available for” … “a model with a product term” |
| [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md) with another product on the treatment or mediator | “the native extraction does not support the product” |
| [`AIC()`](https://rdrr.io/r/stats/AIC.html) or [`BIC()`](https://rdrr.io/r/stats/AIC.html) on fits with different observed variables | “different observed variables” |
| A product of two categorical columns (`g:h`) | “both sides are categorical columns” |
| `fixed_x` naming a column that appears only inside products | “appears only inside products” |
| A product in a modifier (`y ~ a:b*x`) | “malformed modifier” |
| Four-way on a native fit without the treatment-by-mediator product | “needs the treatment-by-mediator product” |
| `extract_mediation(interaction = )` that is not a `:` product | “must be the product written with `:`” |
| `extract_mediation(interaction = )` that is not treatment by mediator | “is not the product of the treatment” |

Each error has one of the classes below and also the class
`medfit_error_product`, so a handler can match the class and a reader
the message. The warning that the model test is not valid has the class
`medfit_warning_product_modeltest`.

| Class | Raised for |
|:---|:---|
| `medfit_error_product_syntax` | spacing, `x:x`, three-way, left side, `=~`, constraint expression |
| `medfit_error_product_latent` | a latent variable in a product |
| `medfit_error_product_duplicate` | one product twice in an equation |
| `medfit_error_product_outcome_regressor` | rule 8 |
| `medfit_error_product_recursive` | a loop of regressions |
| `medfit_error_product_residual_covariance` | residual covariance between outcomes |
| `medfit_error_product_shared_label` | a label on two rows |
| `medfit_error_product_fixed_coefficient` | a fixed coefficient |
| `medfit_error_product_bound` | an inline bound |
| `medfit_error_product_constraint` | a constraint names a coefficient label |
| `medfit_error_product_intercept` | a fixed, shared or constrained intercept |
| `medfit_error_product_meanstructure` | `meanstructure = FALSE` |
| `medfit_error_product_column` | a data column that is not the product |
| `medfit_error_product_nonnumeric` | a non-numeric product input |
| `medfit_error_product_information` | `information = "expected"`, endogenous factor |
| `medfit_error_product_modeltest` | [`anova()`](https://rdrr.io/r/stats/anova.html) or [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md) |
| `medfit_error_product_observed` | [`AIC()`](https://rdrr.io/r/stats/AIC.html) or [`BIC()`](https://rdrr.io/r/stats/AIC.html) across observed variables |
| `medfit_error_product_extract` | [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md) refusals |

Two more facts are not errors. The covariance that completion would add
between two pure outcomes is fixed at 0 in a product model, with one
note; and
[`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
warns once when a product is fitted without `se_type = "sandwich"`,
which is the standard-error choice because a product is not normal.
`fixed_x = TRUE` fixes the product columns with the other exogenous
variables.

The global chi-square is not valid when a factor of the product is
itself a regression target (the model treats the product as exogenous
although it is a function of that variable), or when the exogenous
(co)variance block is restricted.
[`glance()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
then reports chi-square, df and p-value as `NA` with a note, and
[`anova()`](https://rdrr.io/r/stats/anova.html) and
[`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
refuse. A product of exogenous variables with a free block keeps the
ordinary test. [Methods and Formulas: the sem
engine](https://data-wise.github.io/medfit/dev/articles/methods-sem.html#products-and-observed-information)
gives the reason.

## Robust standard errors and a scaled test (MLR)

`estimator = "MLR"` keeps the ML estimates and, as lavaan’s
`estimator = "MLR"` does, reports sandwich standard errors and the
Yuan-Bentler scaled chi-square (`test = "yuan.bentler.mplus"`).
[`glance()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
adds the scaled test after the plain one. The model above is saturated
(`df = 0`), so this example drops the direct effect to leave one
restriction:

``` r
syntax_mlr <- "
  mediator1 ~ a * treatment + covariate1 + covariate2
  outcome ~ b * mediator1 + covariate1 + covariate2
"
fit_mlr <- fit_sem(syntax_mlr, mediation_demo, estimator = "MLR")
glance(fit_mlr)[, c("df", "chisq", "chisq_scaled", "scaling_factor", "p_value_scaled")]
```

    # A tibble: 1 × 5
         df chisq chisq_scaled scaling_factor p_value_scaled
      <dbl> <dbl>        <dbl>          <dbl>          <dbl>
    1     1  3.54         3.46           1.02         0.0629

Coefficients and `chisq` equal the default fit; the standard errors and
the scaled columns differ. The same numbers come from
`lavaan::sem(model, data, estimator = "MLR")` read with
`lavaan::fitMeasures(fit, c("chisq.scaled", "chisq.scaling.factor", "pvalue.scaled"))`;
the agreement is tested to 1e-5. MLR needs single-level complete data
and linear equality constraints. With `fixed_x` naming only some
exogenous variables, see [a partial `fixed_x`
subset](#partial-fixed-x-scaled). [Methods and Formulas: the sem
engine](https://data-wise.github.io/medfit/dev/articles/methods-sem.html#mlr-scaled)
gives the formula. [`summary()`](https://rdrr.io/r/base/summary.html)
prints no chi-square, so read the scaled test from
[`glance()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md).

## The other ML-family estimators: MLF, MLM, MLMV and MLMVS

Four more of lavaan’s maximum-likelihood estimators work the same way:
`estimator = "MLF"`, `"MLM"`, `"MLMV"` and `"MLMVS"` keep the ML
estimates (identical to `estimator = "ML"` to the last bit) and the
plain `chisq`, `df`, `p_value`, `logLik`, `AIC` and `BIC`, and change
the standard errors and the extra test columns of
[`glance()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md).

| `estimator` | Standard errors | Scaled statistic added to [`glance()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md) | Refuses |
|:---|:---|:---|:---|
| `"ML"` | model-based | none |  |
| `"MLR"` | sandwich | Yuan-Bentler: `chisq_scaled`, `scaling_factor`, `p_value_scaled` | the shape limits below; `NA` scaled fields with a warning in the partial-subset shapes |
| `"MLF"` | first-order information | none | the shape limits, an explicit `information`, `se_type = "sandwich"` |
| `"MLM"` | robust (`robust.sem`: expected information, sample fourth moments) | Satorra-Bentler: the same three columns | as `"MLF"`, a partial `fixed_x` subset when the model has a latent variable, a nonrecursive path or a fixed or tied mean of a free exogenous variable (see [a partial subset](#partial-fixed-x-scaled)), a `:` product with an endogenous factor |
| `"MLMV"` | as `"MLM"` | scaled and shifted: the same three columns and `shift_parameter` | as `"MLM"` |
| `"MLMVS"` | as `"MLM"` | mean and variance adjusted (Satterthwaite): the same three columns and `df_scaled` | as `"MLM"` |

The example fits one model with all six and puts the standard errors
side by side. The three paths are the two labeled ones and the effect of
`covariate1` on the outcome; the model leaves `covariate2` out of the
outcome equation, so it has two degrees of freedom.

``` r
syntax_ml <- "
  mediator1 ~ a * treatment + covariate1 + covariate2
  outcome ~ b * mediator1 + covariate1
"
estimators <- c("ML", "MLR", "MLF", "MLM", "MLMV", "MLMVS")
fits <- lapply(estimators, function(est) fit_sem(syntax_ml, mediation_demo, estimator = est))
names(fits) <- estimators
paths <- c("a", "b", "outcome~covariate1")
se <- sapply(fits, function(f) tidy(f)$std_error[match(paths, tidy(f)$term)])
rownames(se) <- paths
round(se, 4)
```

                           ML    MLR    MLF    MLM   MLMV  MLMVS
    a                  0.0984 0.0973 0.1019 0.0973 0.0973 0.0973
    b                  0.0511 0.0530 0.0504 0.0530 0.0530 0.0530
    outcome~covariate1 0.0552 0.0550 0.0569 0.0545 0.0545 0.0545

``` r
identical(coef(fits$MLM), coef(fits$ML))
```

    [1] TRUE

The estimates are the same; only the standard errors move. The scaled
statistics sit next to the plain one:

``` r
cols <- c("df", "chisq", "chisq_scaled", "scaling_factor", "p_value_scaled", "shift_parameter", "df_scaled")
scaled <- lapply(fits[c("MLR", "MLM", "MLMV", "MLMVS")], function(f) {
  g <- as.data.frame(glance(f))
  g[, intersect(cols, names(g)), drop = FALSE]
})
lapply(scaled, round, digits = 3)
```

    $MLR
      df chisq chisq_scaled scaling_factor p_value_scaled
    1  2 3.747        3.713          1.009          0.156

    $MLM
      df chisq chisq_scaled scaling_factor p_value_scaled
    1  2 3.747        3.627          1.033          0.163

    $MLMV
      df chisq chisq_scaled scaling_factor p_value_scaled shift_parameter
    1  2 3.747        3.626          1.034          0.163           0.001

    $MLMVS
      df chisq chisq_scaled scaling_factor p_value_scaled df_scaled
    1  2 3.747        3.622          1.035          0.163     1.997

`shift_parameter` is the shift `b` of the statistic \\a T + b\\ and only
an MLMV fit has the column; `scaling_factor` is \\1/a\\. `df_scaled` is
the fractional degrees of freedom \\df^\*\\ of the MLMVS statistic,
which is referred to a chi-square distribution with \\df^\*\\ degrees of
freedom, and only an MLMVS fit has the column. These data are close to
normal, so the four factors are near 1 and the shift is small; the
scaled statistics matter for skewed or heavy-tailed data. With one
degree of freedom MLMV, MLMVS and MLM give the same statistic. With no
degrees of freedom the MLMVS `df_scaled` is 0 and `scaling_factor` and
`p_value_scaled` are `NA`, as in lavaan, and `chisq_scaled` equals the
plain chi-square (zero up to rounding, where lavaan reports exactly 0).
[Methods and Formulas: the sem
engine](https://data-wise.github.io/medfit/dev/articles/methods-sem.html#ml-family-scaled)
gives the formulas.
[`glance()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
of an `"MLF"` fit has the same columns as an ML fit.
[`summary()`](https://rdrr.io/r/base/summary.html) shows
`Information: first-order` for MLF and `expected` for MLM, MLMV and
MLMVS (the `information` element of the summary list says the same; the
S7 slot `@information` stays `"observed"` for MLF, because it is the
information of the optimizer’s gate and of the
[`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
and
[`compare_lr()`](https://data-wise.github.io/medfit/dev/reference/compare_lr.md)
refits).

One limit of `"MLF"`: with `fixed_x = FALSE` and a 0/1 exogenous
variable, with the mean structure (the default), the first-order
information is singular (the mean and variance scores of such a variable
are collinear), so the standard errors are `NA` with a
singular-information warning. lavaan 0.7-3 fails the same way (“Could
not compute standard errors”). Without the mean structure
(`meanstructure = FALSE`) both return finite standard errors. Use
`fixed_x = TRUE` (the default), `meanstructure = FALSE` or
`estimator = "MLR"`.

All five estimators other than ML need single-level complete data, no
`weights`, linear equality constraints and no estimate on a bound. A
refusal is a classed error of the family `medfit_error_mlr_*`,
`medfit_error_mlf_*`, `medfit_error_mlm_*`, `medfit_error_mlmv_*` or
`medfit_error_mlmvs_*`, each also of the parent class
(`medfit_error_mlm`, for example):

``` r
tryCatch(
  fit_sem(syntax_ml, mediation_demo, estimator = "MLM", se_type = "sandwich"),
  error = function(e) class(e)[1:2]
)
```

    [1] "medfit_error_mlm_se_type" "medfit_error_mlm"        

`"MLF"`, `"MLM"`, `"MLMV"` and `"MLMVS"` also refuse an explicit
`information` (`medfit_error_mlf_information` and its siblings): MLF
uses the first-order information, MLM, MLMV and MLMVS the expected
information. `se_type = "sandwich"` is refused for them (`_se_type`);
`estimator = "MLR"` gives the sandwich. `"MLM"`, `"MLMV"` and `"MLMVS"`
refuse a product of an endogenous variable (`medfit_error_mlm_product`,
`medfit_error_mlmv_product`, `medfit_error_mlmvs_product`), because
their expected-information standard errors are wrong there; use `"MLR"`.
They also refuse a `fixed_x` character subset that leaves an exogenous
variable free when the model has a latent variable or a nonrecursive
path (`medfit_error_mlm_fixed_x`, `medfit_error_mlmv_fixed_x`,
`medfit_error_mlmvs_fixed_x`, raised before any fit; a fixed or tied
mean beside a fixed exogenous variable is refused after it, see the
partial-subset section below): use `TRUE`, `FALSE`, a vector naming
every exogenous variable, or `"ML"`. In an observed-variable recursive
model a partial subset runs for `"MLR"`, `"MLM"`, `"MLMV"` and
`"MLMVS"`. When the model writes a `~1` or `~~` statement on some but
not all of the exogenous variables (`x ~ 1`, `x ~~ z`), the unset
default leaves those free and fixes the rest (a partial subset; a
statement on the only exogenous variable, or on every one, leaves none
fixed and runs), and `TRUE` and a full vector fail on the statement: use
`fixed_x = FALSE`, or `"ML"` or `"MLR"` where the model is latent or
nonrecursive. `"MLF"` fits a `:` product with a warning that recommends
`"MLR"`.

When the fourth-moment variance behind the restricted moments is
numerically zero (a restriction only on the variance of a balanced
binary predictor), the scaled statistic of `"MLM"`, `"MLMV"` and
`"MLMVS"` is `NA`, with one `medfit_warning_mlfamily_degenerate` warning
that names the failed check; the plain chi-square, the estimates and the
standard errors are unchanged. Above the `1e-10` cutoff the roundoff in
`tr(U Gamma)` (about `1e-16` of `tr(W Gamma)`) still shows: when
`tr(U Gamma) / tr(W Gamma)` is below about `1e-6`, the relative error of
the scaled statistic is about `1e-16` divided by the ratio (`1e-6` at
`1e-10`, `1e-8` at `1e-8`), and `"MLMV"` and `"MLMVS"` return `NA` with
the warning from `1e-10` up to a ratio of about `1e-8` (every fit up to
`3e-9` in the cases measured, some to `1.3e-8`, none from `1e-7`);
`"MLM"` is reported with that error. lavaan also fails or returns
extreme values there. The scaled statistics of the three also lose
accuracy when a variable’s mean is more than about `1e5` times its
standard deviation (the fourth moments are formed from the raw data;
`"MLMV"` and `"MLMVS"` return `NA` from about `1e4` when `df = 1`, while
at a larger `df` the effective-df check may not fire and only the loss
of accuracy remains), so center such variables first.

### A partial `fixed_x` subset

With `fixed_x` naming only some of the exogenous variables, the engine
holds each covariance between a fixed and a free exogenous variable at
its sample value. That value is an estimate, so the scaled statistic of
`"MLR"`, `"MLM"`, `"MLMV"` and `"MLMVS"` counts it as one nuisance
parameter (the formulas are in [Methods and Formulas for the sem
engine](https://data-wise.github.io/medfit/dev/articles/methods-sem.html#partial-fixed-scaled)).
In an observed-variable recursive model the factor, `chisq_scaled` and
`p_value_scaled` equal lavaan’s recast model (each free exogenous
variable regressed on the fixed ones, with `fixed.x = TRUE`; lavaan has
no partial `fixed.x`) to about `1e-6`, and `df`, the plain chi-square,
the estimates and the standard errors do not change. Releases 0.21.0 to
0.22.2 returned a wrong `"MLR"` scaled statistic for a partial subset
(on the dataset used to develop the fix a factor of 2.3 where lavaan’s
recast gives 0.8947; on 24 review datasets 1.57 to 2.36 where lavaan’s
recast gave 0.96 to 1.30); `NEWS.md` has the details. A path fixed at 0
(`0*y`) does not count against the recursive structure; a path fixed at
a nonzero value does.

Three shapes are outside what is shown. A latent variable or a
nonrecursive path: `"MLM"`, `"MLMV"` and `"MLMVS"` refuse before any
fit. A fixed or tied mean (`z ~ 0*1`, a constant, or a label that a
constraint or another row uses) of a free exogenous variable that is
paired with a fixed one: the three refuse after the fit. That is a scope
limit and not a wrong number. The engine restricts the marginal mean of
`z`, and it equals lavaan’s recast model written with the same
restriction (`z ~ i*1 + g*x` with `i + g * xbar == c`, `xbar` the sample
mean of the fixed variable) to about `2e-7` in the few cases checked,
whereas the recast that fixes the conditional intercept is a different
model (`"MLR"` 0.882 against 0.808, `"MLM"` 0.714 against 0.793, on one
dataset). The restriction is validated on a handful of cases only, so it
is not admitted (the message says the mean “is outside the validated
case” and to leave it free); a free mean that is labeled but used in no
constraint runs. A safety check after the fit, that the fixed-free
covariances at their sample values are stationary for the model that
estimates them, is the third reason; no real model tripped it (at most
`2.5e-9` over 19 shapes). In these shapes `"MLR"` reports the three
scaled fields as `NA` with the classed warning
`medfit_warning_mlr_fixed_x` (parent `medfit_warning_mlr`) when the fit
has a fixed-free covariance, and `fit@diagnostics$mlr$unsupported` holds
the reason. A latent model whose partial subset has no fixed-free
covariance (a written `w ~~ 1*w` on the free variable) runs for `"MLR"`
and equals lavaan (`3.9e-7` over 6 seeds); the other three still refuse
it before the fit, conservatively (bypassed, they equal lavaan to
`2.5e-6`).

Calibration, with two fixed and two free exogenous variables and
heavy-tailed or skewed errors (1,000 replications per cell, 300 at
`n = 10000`, `alpha = 0.05`): the null rejection rate of `"MLR"` was
0.054 to 0.077 over eight cells at `n = 500` and `2000`, with the
interval excluding 0.05 in four (0.068 to 0.077), falling with `n`
(0.077, 0.060 and 0.057 at `n = 500`, `2000` and `10000` for a scale
mixture). This is lavaan’s own Yuan-Bentler behavior and not a property
of the partial subset: the engine’s `"MLR"` decision equaled lavaan’s
`"MLR"` on the recast model in 8,000 of 8,000 paired datasets, and
equaled medfit’s `"MLR"` with every exogenous variable fixed. `"MLM"`
and `"MLMV"` contained 0.05 in every cell. A second study with errors of
kurtosis about 36 (500 replications, `n = 500` and `2000`) gave 0.082 to
0.127 for `"MLR"`, again identical to `"MLR"` with every exogenous
variable fixed, and the intervals of `"MLM"`, `"MLMV"` and `"MLMVS"`
contained 0.05 in 16 of 18 cells (the two others, `"MLMV"` and `"MLMVS"`
at `n = 500`, were conservative at 0.026). Power against an omitted path
of 0.15 at `n = 2000` was 0.83 to 0.97, equal to lavaan’s.

The standard errors of the paths, the endogenous intercepts and the
residual variances are those of the recast model. The standard error of
a free exogenous variable’s own mean or variance is conditional on the
fixed covariances, which the engine holds as known (so conditional on
the fixed variables): its mean standard error equals lavaan’s standard
error of the fitted mean at the sample means of the fixed variables (the
recast model with centered predictors), not the raw-x intercept standard
error (0.988 to 1.013 of it), and is 0.906 to 0.941 of the marginal one
in the cases measured; its variance standard error was up to 16 percent
below the marginal one (up to 17 percent for `"ML"`, as in earlier
releases). These are documented, not refused; `"MLM"`, `"MLMV"` and
`"MLMVS"` now report them for a partial subset. Use `fixed_x = FALSE`
for the marginal values.

The other lavaan estimators (`"GLS"`, `"ULS"`, `"WLS"`, `"DWLS"`,
`"WLSMV"`) are not offered and stop with `medfit_error_estimator`.
[`anova()`](https://rdrr.io/r/stats/anova.html) and
[`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
on an MLR, MLM, MLMV or MLMVS fit use the plain ML chi-square, not a
scaled difference test; lavaan’s
[`lavTestLRT()`](https://rdrr.io/pkg/lavaan/man/lavTestLRT.html) scales
the difference for these estimators, so the two differ there. Each call
raises the classed warning `medfit_warning_robust_difference` (once per
call; `"ML"` and `"MLF"` fits, which use the plain test, do not raise
it), and the numbers are the ones the call returned before. Suppress it
with
`suppressWarnings(expr, classes = "medfit_warning_robust_difference")`.
`"MLM"`, `"MLMV"` and `"MLMVS"` build the sample fourth-moment matrix of
the \\p + p(p+1)/2\\ moments of \\p\\ observed variables, so their time
and memory grow with the square of that count: a 60-variable model with
1,000 rows fitted in about 1.5 times the ML time, and larger models were
not measured.

## Settings compared with lavaan

medfit’s defaults are not always lavaan’s.
[`summary()`](https://rdrr.io/r/base/summary.html) of a `SEMFit` lists
eight settings: the value the fit used, the value
[`lavaan::sem()`](https://rdrr.io/pkg/lavaan/man/sem.html) uses by
default for the same model, and a note.

``` r
print(fit, settings = "all")
```

    SEMFit (native maximum likelihood)
    ==================================

      Observations:  400
      Parameters:    11 free, 0 df
      Information:   observed
      Std. errors:   model-based
      Converged:     Yes
      logLik is conditional on: treatment, covariate1, covariate2

    Settings:
      setting        used                lavaan default      note
      estimator      ML                  ML                  -
      test statistic standard            standard            -
      std. errors    model-based         model-based         -
      information    observed            expected            no effect on reported
                                                             numbers
      fixed_x        treatment, covar... treatment, covar... -
      mean structure yes                 no                  adds intercepts only
      missing data   listwise            listwise            -
      logLik basis   conditional on t... conditional on t... -

    Differs from lavaan only in settings that do not change estimates, standard
    errors, tests or likelihood.

    Defined parameters:
      ab              0.3328  (SE 0.0642)
      total           0.5386  (SE 0.1187)

    Use summary() for the parameter table and diagnostics.

Every row is listed, but a difference is only worth a reader’s attention
when it can change a number the fit prints. This fit differs from lavaan
in `information` (observed against expected) and in `mean structure`,
and the table marks both as harmless: in a recursive path model the two
information matrices give the same standard errors (the row reads
`no effect on reported numbers`), and a saturated mean structure only
adds intercept parameters (`adds intercepts only`) and leaves the
estimates, standard errors, chi-square and degrees of freedom as they
are. So the line under the table says the differences do not change
estimates, standard errors, tests or likelihood, and `print(fit)` adds
nothing to its usual text.

A fit that departs from lavaan where it matters gets a line:

``` r
fit_mlr <- fit_sem(syntax, mediation_demo, estimator = "MLR")
fit_mlr
```

    SEMFit (native maximum likelihood)
    ==================================

      Observations:  400
      Parameters:    11 free, 0 df
      Information:   observed
      Std. errors:   sandwich (robust)
      Converged:     Yes
      logLik is conditional on: treatment, covariate1, covariate2
      Differs from lavaan (most likely to change results): estimator (MLR vs ML);
        std. errors (sandwich (robust) vs model-based); see summary() for all
        settings.

    Defined parameters:
      ab              0.3328  (SE 0.0667)
      total           0.5386  (SE 0.1183)

    Use summary() for the parameter table and diagnostics.

The line names the qualifying settings of the lowest tier that has one,
so it never lists everything that differs:

- **Tier 1, inference:** estimator, std. errors, information, test
  statistic, missing data, mean structure. These can move estimates,
  standard errors or test statistics.
- **Tier 2, fit and likelihood:** `fixed_x` and the logLik basis. These
  move [`logLik()`](https://rdrr.io/r/stats/logLik.html),
  [`AIC()`](https://rdrr.io/r/stats/AIC.html),
  [`BIC()`](https://rdrr.io/r/stats/AIC.html) and the degrees of
  freedom, not the paths or their standard errors.

Two settings change tier with the fit. `fixed_x` is tier 1 when
`missing = "fiml"` meets missing values in an exogenous variable
(lavaan’s default drops those rows) and in a two-level fit (the fixed
exogenous variables change a between-level standard error). A setting
also has to differ in effect: `information` qualifies only when the
observed and expected information matrices differ at the estimate (a
latent-variable model, for example), `mean structure` only when an
intercept is fixed or constrained, and `missing data` only when rows
have missing values.

`settings` controls the output of
[`print()`](https://rdrr.io/r/base/print.html) and
[`summary()`](https://rdrr.io/r/base/summary.html): `"auto"` (the
default) shows the one-line note in
[`print()`](https://rdrr.io/r/base/print.html) only when a qualifying
difference exists and the table with the note in
[`summary()`](https://rdrr.io/r/base/summary.html); `"all"` shows the
table and the note in both; `"none"` prints the text from before the
table existed, byte for byte. Set `options(medfit.show_settings = )` to
one of the three to change the default for the session. See
`?SEMFit-methods`.

The lavaan column is a fixed table, not a call to lavaan at print time,
so it describes the lavaan release the package tests were run against;
the tests compare it with `lavaan::lavInspect(fit, "options")`. The
`information` comparison uses the engine’s own observed and expected
matrices with a scale-free criterion, including a model with a product
of exogenous variables; for a model with a product of an endogenous
variable (the engine refuses expected information there), FIML on
complete rows and an object without an engine record the row reads
`not measured` and is never named in the line or called harmless; the
note under the table then says the effect of that setting was not
measured. An invalid `options(medfit.show_settings)` raises the classed
warning `medfit_warning_show_settings` once per session and the default
applies; `settings = "none"` builds nothing, so printing such a summary
with `settings = "all"` raises the classed warning
`medfit_warning_no_settings_table` and prints no table. Summaries saved
before 0.23.0 print without a table by default. To see the settings, run
`summary(fit, settings = "all")` on the original fit.

A product with an endogenous factor is a special case: lavaan models the
product column with a free variance and no covariance to the fixed
exogenous variables, so its log likelihood is not the engine’s, which is
conditional on the product (held fixed) or carries a covariance term to
it (modeled). For an unweighted fit with such a product (a weighted fit
has no log likelihood) the `logLik basis` row differs from lavaan’s and
reads `not comparable`, whatever `fixed_x` is; the `fixed_x` row differs
too when the engine holds the product fixed. The note under the table
says that `logLik`, `AIC`, `BIC` and likelihood-ratio tests cannot be
compared with a lavaan fit of the same model, giving the reason that
fits the case (lavaan models the product instead of holding it fixed;
or, when the engine models it too, lavaan has no covariance between the
fixed exogenous variables and the product). When the note names these
rows (no tier-1 setting qualifies, as in a default ML fit), its tier-2
sentence also says the estimates are not changed and the standard errors
are not changed under observed information, the only information the
engine allows for such a model. A factor of the product counts as
endogenous when it is a regression target; an indicator of a latent
variable does so only if the model also regresses it on something. A
model with no product, or with exogenous products only, has the same
`logLik` as lavaan with a single outcome; with several outcomes in a
product model the engine fixes the residual covariance between outcomes
at zero, where lavaan frees it, so the values can differ slightly, and
the note does not mention that.

The four-way fit of the product section is such a fit. It uses sandwich
standard errors, so [`print()`](https://rdrr.io/r/base/print.html) names
`std. errors` (tier 1); the table and the note under it show the
product’s effect on `logLik`:

``` r
print(four, settings = "all")
```

    SEMFit (native maximum likelihood)
    ==================================

      Observations:  400
      Parameters:    8 free, 1 df
      Information:   observed
      Std. errors:   sandwich (robust)
      Converged:     Yes
      Note:          model test not valid with a product of an endogenous variable or a restricted exogenous block (the product 'mediator1:treatment' has an endogenous factor ('mediator1'))
      logLik is conditional on: treatment, mediator1:treatment

    Settings:
      setting        used                lavaan default      note
      estimator      ML                  ML                  -
      test statistic n/a                 standard            not reported
      std. errors    sandwich (robust)   model-based         differs
      information    observed            expected            not measured
      fixed_x        treatment, media... treatment           fixed set differs
      mean structure yes                 no                  adds intercepts only
      missing data   listwise            listwise            -
      logLik basis   conditional on t... conditional on t... not comparable

    Most likely to change results: std. errors (sandwich (robust) vs model-based).
    Estimates, standard errors or test statistics can differ from a default lavaan
    fit. lavaan models the product mediator1:treatment instead of holding it fixed,
    so logLik, AIC, BIC and likelihood-ratio tests cannot be compared with a lavaan
    fit of the same model. The effect of information on reported numbers was not
    measured.

    Use summary() for the parameter table and diagnostics.

## Limits

- **Observed means only.** A free latent mean or intercept stops with
  “latent means are planned for a later release”; the latent variable’s
  mean is fixed at 0 (see [Intercepts](#intercepts)).
- **Constraints on an intercept** are checked up to a data mean about
  1,000 times the standard deviation; beyond that the fit may stop with
  “no start converged”. Constraints that leave every intercept free have
  no such limit.
- **A label must be defined** before `:=` can use it; an unknown label
  stops with “unknown parameter label”.
- **Exogenous variables are fixed at their sample moments by default**,
  as lavaan does with `fixed.x = TRUE`: the structural estimates, their
  standard errors and the degrees of freedom do not change, the
  parameter count is smaller, and
  [`logLik()`](https://rdrr.io/r/stats/logLik.html), AIC and BIC are
  conditional on the fixed variables, so fits with different fixed sets
  cannot be compared. The fixed rows stay in the parameter table without
  a standard error. `fixed_x = FALSE` estimates them (the 0.14.x
  default), and a vector of names fixes only those. AIC and BIC count
  the free intercepts and means; they equal a
  [`lavaan::sem()`](https://rdrr.io/pkg/lavaan/man/sem.html) fit with
  `meanstructure = TRUE`, and exceed a default
  [`lavaan::sem()`](https://rdrr.io/pkg/lavaan/man/sem.html) (no mean
  structure) by 2 per free intercept in AIC and by log(n) per free
  intercept in BIC.
- **AIC and BIC across product and no-product fits are not comparable.**
  The product column is an extra observed variable in the joint
  likelihood, so a fit with `x:m` and the same model without it describe
  different data (on `mediation_demo`, the same outcome gives AIC 2335.6
  with the product and 2333.6 without under the default settings; the
  gap can look small, but the two likelihoods are over different data).
  `AIC(fit_a, fit_b)`, `BIC(fit_a, fit_b)`,
  [`anova()`](https://rdrr.io/r/stats/anova.html) and
  [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
  refuse such a pair, naming the observed variables that differ.
- **Products** are limited to two observed variables inside the class in
  the table above; latent products, `x:x` and three-way products stop
  with the messages listed there.
- **Factor covariates** (a factor, character or logical column on a
  regression’s right side) become 0/1 dummies named `g_b`, `g_c`
  (reference: the first level), as
  [`lm()`](https://rdrr.io/r/stats/lm.html) builds them. A label on the
  factor (`b*g`) stops; label one dummy (`b*g_b`). A factor as an
  outcome, a mediator or a four-way treatment is not supported, and
  `g:m` expands to one product per dummy (see
  [`?"medfit-syntax"`](https://data-wise.github.io/medfit/dev/reference/medfit-syntax.md)).
- [`summary()`](https://rdrr.io/r/base/summary.html) reports
  diagnostics, including an improper solution and any active bound or
  constraint; read them before trusting a fit.

## The outcome ledger

`fit@diagnostics$ledger` records how the fit was reached: the optimizer
state, likelihood and covariance status of the fit and of each
zero-product branch, with the notices raised on the way. An unresolved
node is unknown, not infeasible; only a literal contradiction between
equalities is certified empty. A fit that cannot be trusted stops with
an error that carries the ledger as `$ledger`: see [errors that carry
evidence](https://data-wise.github.io/medfit/dev/articles/guide-troubleshooting.html#errors-that-carry-evidence)
and [how the branches are
built](https://data-wise.github.io/medfit/dev/articles/computation-algorithms.html#a-zero-product-is-a-union-of-simpler-models).

## Stability

The exported signatures of
[`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
and
[`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md),
the `SEMFit` properties and the model syntax in
[`?"medfit-syntax"`](https://data-wise.github.io/medfit/dev/reference/medfit-syntax.md)
change only through a deprecation. New syntax and new properties can be
added: a name, a table row or a property that exists today keeps its
meaning. This matters for the features listed under Limits (a
categorical mediator or outcome, for example): they will arrive as
additions, not as a rename of `g_b`-style dummy names or of the `m:x`
product name. A test (`test-api-freeze.R`) pins the current names.
Numerical fixes are not breaking changes.

**Next:** Constrain paths and test the indirect effect: [The sem engine:
constraints and the MBCO
test](https://data-wise.github.io/medfit/dev/articles/model-sem-constraints.md)

## Related

[Cookbook recipe
11](https://data-wise.github.io/medfit/dev/articles/cookbook.html#a-latent-mediator-native-engine)
\| [Cookbook recipe
19](https://data-wise.github.io/medfit/dev/articles/cookbook.html#observed-intercepts-and-means)
\| [Cookbook recipe
20](https://data-wise.github.io/medfit/dev/articles/cookbook.html#four-way-decomposition-from-a-native-fit)
\| [Methods and Formulas: the sem
engine](https://data-wise.github.io/medfit/dev/articles/methods-sem.md)
\|
[`?"medfit-syntax"`](https://data-wise.github.io/medfit/dev/reference/medfit-syntax.md)
