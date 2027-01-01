# medfit Cookbook

Twenty-six task-sized recipes. Each says when to use it, runs on
`mediation_demo` (except the cluster, two-level, latent-mediator and
missing-data recipes, which simulate their data), and links to the
article that explains it. For a one-page lookup see the [Reference
Card](https://data-wise.github.io/medfit/dev/articles/refcard.md).

These recipes need medfit 0.8.0 or later (recipe 11 needs 0.18.0 for
`engine = "sem"`; on an older release write `engine = "native"`; recipes
18 and 19 need 0.15.0 for the defaults they show, recipe 20 and the
native route in recipe 7 need 0.10.0,
[`mediator_reference_mean()`](https://data-wise.github.io/medfit/dev/reference/mediator_reference_mean.md)
in recipe 7 needs 0.29.0, recipe 21 needs 0.11.0, recipe 22 needs
0.16.0, recipe 23 needs 0.17.0, recipe 24 needs 0.19.0, recipe 25 needs
0.21.0 (its `"MLF"`, `"MLM"`, `"MLMV"` and `"MLMVS"` variants need
0.23.0), and recipe 26 needs 0.20.0
([`anova()`](https://rdrr.io/r/stats/anova.html),
[`AIC()`](https://rdrr.io/r/stats/AIC.html) and
[`BIC()`](https://rdrr.io/r/stats/AIC.html) of several two-level fits
need 0.25.0)). CRAN has 0.21.3, which lacks the changes of 0.22.0 and
later (the ML-family estimators of recipe 25 among them), and CRAN’s
older 0.3.2 also lacks `mediation_demo` and the native, joint and
cluster functions; install from GitHub or r-universe (see the [home
page](https://data-wise.github.io/medfit/#install)).

> **At a glance**
>
> **Use this when:** you know the task and want a short recipe you can
> run.  
> **You get:** short recipes, each with code on `mediation_demo` (or
> simulated data) and a link to the page that explains it.  
> **Reading time:** 15 min

**Find your recipe**

| I want to … | Recipe |
|----|----|
| **Basics (1-4)** |  |
| Get a mediation answer from a data frame fast | [1](#one-line-mediation) |
| Reuse mediator and outcome models I already fitted with lm | [2](#i-already-have-lm-fits) |
| Analyze a binary outcome with a logistic model | [3](#binary-outcome) |
| Weight cases and get robust standard errors | [4](#weights-and-robust-standard-errors) |
| **Several mediators and interactions (5-8)** |  |
| Fit two mediators linked in a chain | [5](#two-mediators-in-a-chain) |
| Fit two mediators side by side | [6](#two-mediators-side-by-side) |
| Let the mediator interact with the treatment | [7](#treatment-by-mediator-interaction) |
| Handle many mediators with treatment-by-mediator products | [8](#many-mediators-with-products) |
| **Clusters, two-level and lavaan (9, 10, 23, 24, 26)** |  |
| Analyze a cluster-randomized trial with mixed models | [9](#cluster-randomized-trial) |
| Extract mediation effects from an existing lavaan fit | [10](#i-use-lavaan) |
| Separate within and between effects in a two-level fit | [23](#a-two-level-lavaan-fit-within-and-between) |
| Use two parallel mediators in a two-level fit | [24](#two-parallel-mediators-in-a-two-level-lavaan-fit) |
| Fit a two-level model without lavaan and test one level | [26](#a-native-two-level-fit-and-tests-at-one-level) |
| **The sem engine (11, 12, 14-21)** |  |
| Fit a latent mediator from model syntax | [11](#a-latent-mediator-native-engine) |
| Impose a nonlinear constraint or a longer chain | [12](#a-nonlinear-constraint-or-a-longer-chain-native-engine) |
| Compare two sem engine models with a likelihood-ratio test | [14](#compare-two-native-models) |
| Get an interval for a defined parameter | [15](#a-defined-parameter-and-its-interval) |
| Bound a variance or fix a path | [16](#bound-a-variance-or-fix-a-path) |
| Check a sem engine fit before trusting it | [17](#check-a-native-fit-before-trusting-it) |
| Fix exogenous covariates at their sample values (fixed_x) | [18](#fix-exogenous-covariates-fixed_x) |
| Estimate observed intercepts and means in a sem fit | [19](#observed-intercepts-and-means) |
| Split the effect into the four-way decomposition | [20](#four-way-decomposition-from-a-native-fit) |
| Include a categorical covariate in a sem engine fit | [21](#a-categorical-covariate-in-a-native-fit) |
| **Inference and missing data (13, 22, 25)** |  |
| Test joint significance for a binary or count outcome | [13](#joint-significance-for-a-binary-or-count-outcome) |
| Handle missing data with bounded FIML | [22](#missing-data-bounded-fiml) |
| Get robust standard errors and a scaled chi-square in a sem fit | [25](#robust-standard-errors-and-a-scaled-test-mlr) |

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
covs <- c("covariate1", "covariate2")
```

## 1. One-line mediation

*When:* one mediator, one outcome, a data frame, and you want an answer
now.

``` r
res <- med(mediation_demo, treatment = "treatment", mediator = "mediator1",
           outcome = "outcome", covariates = covs)
quick(res)
```

    NIE = 0.333  | NDE = 0.206 | PM = 61.8 %

``` r
nde(res)   # one effect at a time: nie(), nde(), te(), pm()
```

    Natural Direct Effect (NDE): 0.2058

More: [Getting
Started](https://data-wise.github.io/medfit/dev/articles/getting-started.md).

## 2. I already have `lm` fits

*When:* you fitted the mediator and outcome models yourself.

``` r
fit_m <- lm(mediator1 ~ treatment + covariate1 + covariate2, mediation_demo)
fit_y <- lm(outcome ~ treatment + mediator1 + covariate1 + covariate2,
            mediation_demo)
x <- extract_mediation(fit_m, model_y = fit_y,
                       treatment = "treatment", mediator = "mediator1")
tidy(x, type = "effects", conf_int = TRUE)
```

    # A tibble: 3 × 5
      term  estimate std_error conf_low conf_high
      <chr>    <dbl>     <dbl>    <dbl>     <dbl>
    1 nie      0.333    0.0645  0.206       0.459
    2 nde      0.206    0.110  -0.00936     0.421
    3 te       0.539    0.119   0.304       0.773

More: [Model
Extraction](https://data-wise.github.io/medfit/dev/articles/extraction.md).

## 3. Binary outcome

*When:* the outcome is 0/1. Fit the outcome with
[`glm()`](https://rdrr.io/r/stats/glm.html); the `b` path and `c'` are
on the logit scale.

``` r
fit_m <- lm(mediator1 ~ treatment + covariate1 + covariate2, mediation_demo)
d <- mediation_demo
d$outcome_bin <- as.integer(d$outcome > median(d$outcome))
fit_yb <- glm(outcome_bin ~ treatment + mediator1 + covariate1 + covariate2,
              data = d, family = binomial())
xb <- extract_mediation(fit_m, model_y = fit_yb,
                        treatment = "treatment", mediator = "mediator1")
paths(xb)
```

            a         b   c_prime
    0.5826425 0.8632919 0.1271924 

More: [Model
Extraction](https://data-wise.github.io/medfit/dev/articles/extraction.md).

## 4. Weights and robust standard errors

*When:* inverse-probability weights, or case weights for independent
observations. Pair them with `se_type = "sandwich"`; model-based
standard errors are not valid under inverse-probability weights. The
sandwich (HC3) standard errors treat the observations as independent, so
they do not handle survey clusters, strata or replicate weights.

``` r
ps <- glm(treatment ~ covariate1 + covariate2, family = binomial(),
          data = mediation_demo)
p_t <- fitted(ps)
p_m <- mean(mediation_demo$treatment)
ipw <- ifelse(mediation_demo$treatment == 1, p_m / p_t, (1 - p_m) / (1 - p_t))
xw <- fit_mediation(
  outcome ~ treatment + mediator1 + covariate1 + covariate2,
  mediator1 ~ treatment + covariate1 + covariate2,
  data = mediation_demo, treatment = "treatment", mediator = "mediator1",
  weights = ipw, se_type = "sandwich"
)
tidy(xw, type = "effects", conf_int = TRUE)
```

    # A tibble: 3 × 5
      term  estimate std_error conf_low conf_high
      <chr>    <dbl>     <dbl>    <dbl>     <dbl>
    1 nie      0.335    0.0657   0.206      0.463
    2 nde      0.208    0.115   -0.0180     0.433
    3 te       0.542    0.119    0.308      0.776

More: [Getting
Started](https://data-wise.github.io/medfit/dev/articles/getting-started.md).

## 5. Two mediators in a chain

*When:* treatment, then mediator 1, then mediator 2, then outcome. Put
every mediator in the outcome model.

``` r
fit_m1 <- lm(mediator1 ~ treatment + covariate1 + covariate2, mediation_demo)
fit_m2 <- lm(mediator2 ~ treatment + mediator1 + covariate1 + covariate2,
             mediation_demo)
fit_ys <- lm(outcome ~ treatment + mediator1 + mediator2 + covariate1 +
               covariate2, mediation_demo)
xs <- extract_mediation(fit_m1, model_y = fit_ys, treatment = "treatment",
                        mediator = c("mediator1", "mediator2"),
                        mediator_models = list(fit_m2))
c(chain = unname(nie(xs)), every_path = unname(nie(xs, type = "total")),
  total = unname(te(xs)))
```

         chain every_path      total
    0.07545039 0.36740438 0.53856776 

[`nie()`](https://data-wise.github.io/medfit/dev/reference/nie.md) is
the full chain `a d b`; `type = "total"` adds the paths that skip a
mediator. More: [Model
Extraction](https://data-wise.github.io/medfit/dev/articles/extraction.md).

## 6. Two mediators side by side

*When:* both mediators are driven by the treatment, neither by the
other.

``` r
fit_m1 <- lm(mediator1 ~ treatment + covariate1 + covariate2, mediation_demo)
fit_m3 <- lm(mediator3 ~ treatment + covariate1 + covariate2, mediation_demo)
fit_yp <- lm(outcome ~ treatment + mediator1 + mediator3 + covariate1 +
               covariate2, mediation_demo)
xp <- extract_mediation(fit_m1, model_y = fit_yp, treatment = "treatment",
                        mediator = c("mediator1", "mediator3"),
                        mediator_models = list(fit_m3), structure = "parallel")
```

    Residual covariance of mediator1 and mediator3 not stated: estimated (residual
    correlation 0.01). SEM text (lavaan, fit_sem()) that omits it assumes 0. To
    state it: residual_cov = mediator1 ~~ mediator3 (estimate) or mediator1 ~~
    0*mediator3 (zero).

``` r
paths(xp)
```

           a1        b1        a2        b2   c_prime
    0.5826425 0.5685676 0.4760604 0.2124038 0.1061791 

``` r
nie(xp)
```

    Natural Indirect Effect (NIE): 0.4324

The effect is the sum of the per-mediator products. The message says
that the residual covariance of the two mediators was estimated; state
it with `residual_cov` to choose. More: [Parallel
mediation](https://data-wise.github.io/medfit/dev/articles/model-parallel.html#residual-covariance-of-the-mediators),
[Model
Extraction](https://data-wise.github.io/medfit/dev/articles/extraction.md).

## 7. Treatment-by-mediator interaction

*When:* the outcome model has `treatment * mediator`. You get the
four-way decomposition (CDE, INTref, INTmed, PIE) at a reference
mediator level `m_star`.

``` r
fit_m <- lm(mediator1 ~ treatment + covariate1 + covariate2, mediation_demo)
fit_yi <- lm(outcome_int ~ treatment * mediator1 + covariate1 + covariate2,
             mediation_demo)
xi <- extract_mediation(fit_m, model_y = fit_yi, treatment = "treatment",
                        mediator = "mediator1", m_star = 0)
decompose(xi)
```

           cde    int_ref    int_med        pie        nde        nie      total
    0.21521278 0.04353909 0.27709549 0.34001758 0.25875187 0.61711307 0.87586495 

The sem engine gives the same parts from model syntax (0.10.0 or later):
write the product as `treatment:mediator1`. The fit warns once that the
global model test is not available for a product of a regression target.

``` r
sem_i <- suppressWarnings(fit_sem(
  "mediator1 ~ treatment + covariate1 + covariate2
   outcome_int ~ treatment + mediator1 + treatment:mediator1 + covariate1 + covariate2",
  mediation_demo, se_type = "sandwich"
))
decompose(extract_mediation(sem_i, treatment = "treatment", mediator = "mediator1",
                            outcome = "outcome_int"))
```

           cde    int_ref    int_med        pie        nde        nie      total
    0.21521278 0.04353909 0.27709549 0.34001758 0.25875187 0.61711307 0.87586495 

To compute the NDE from the coefficients, for example for each draw of a
simulation, use the weights of
[`mediator_reference_mean()`](https://data-wise.github.io/medfit/dev/reference/mediator_reference_mean.md),
which give the mean of the mediator at treatment 0:

``` r
ref <- mediator_reference_mean(xi)
est <- xi@estimates
m0 <- sum(ref$weights * est[names(ref$weights)]) + ref$constant
c(formula = est[["c_prime"]] + est[["theta3"]] * m0, nde = as.numeric(nde(xi)))
```

      formula       nde
    0.2587519 0.2587519 

More: [Model
Extraction](https://data-wise.github.io/medfit/dev/articles/extraction.md),
[the sem engine product
term](https://data-wise.github.io/medfit/dev/articles/model-sem.html#product-terms).

## 8. Many mediators with products

*When:* several mediators and a treatment-by-mediator term. The result
is the joint effect over the mediator block; bootstrap it with
[`joint_effects()`](https://data-wise.github.io/medfit/dev/reference/joint_effects.md).

``` r
fit_m1 <- lm(mediator1 ~ treatment + covariate1 + covariate2, mediation_demo)
fit_m2 <- lm(mediator2 ~ treatment + mediator1 + covariate1 + covariate2,
             mediation_demo)
fit_yj <- lm(outcome_int ~ treatment * mediator1 + mediator2 + covariate1 +
               covariate2, mediation_demo)
xj <- extract_mediation(fit_m1, model_y = fit_yj, treatment = "treatment",
                        mediator = c("mediator1", "mediator2"),
                        mediator_models = list(fit_m2))
boot_j <- bootstrap_mediation(
  function(theta) joint_effects(xj, theta)[["nie"]],
  method = "parametric", mediation_data = xj, n_boot = 1000, seed = 1
)
c(estimate = unname(nie(xj)), lower = boot_j@ci_lower, upper = boot_j@ci_upper)
```

     estimate     lower     upper
    0.6560315 0.4258994 0.8993947 

To use several cores, add `parallel = TRUE` and `ncores`. A fixed `seed`
gives the same replicates for any number of cores and for a sequential
run:

``` r
boot_j2 <- bootstrap_mediation(
  function(theta) joint_effects(xj, theta)[["nie"]],
  method = "parametric", mediation_data = xj, n_boot = 1000, seed = 1,
  parallel = TRUE, ncores = 2
)
identical(boot_j@boot_estimates, boot_j2@boot_estimates)
```

    [1] TRUE

More: [Methods and
Formulas](https://data-wise.github.io/medfit/dev/articles/methods.md)
and
[Reproducibility](https://data-wise.github.io/medfit/dev/articles/bootstrap.html#reproducibility).

## 9. Cluster-randomized trial

*When:* the treatment is assigned to whole clusters (schools) and the
mediator and outcome are measured on individuals. Formulas hold fixed
effects only; the engine adds the random cluster intercept.

``` r
set.seed(2026)
J <- 40
n <- 10
cl <- rep(seq_len(J), each = n)
x_j <- sample(rep(0:1, length.out = J))
v <- rnorm(J, sd = 0.5)
u <- rnorm(J, sd = 0.5)
cdat <- data.frame(school = factor(cl), X = x_j[cl])
cdat$M <- 0.5 * cdat$X + v[cl] + rnorm(J * n)
mbar <- ave(cdat$M, cdat$school)
cdat$Y <- 0.2 * cdat$X + 0.3 * (cdat$M - mbar) + 0.6 * mbar + u[cl] + rnorm(J * n)
```

``` r
xc <- fit_mediation(Y ~ X + M, M ~ X, data = cdat, treatment = "X",
                    mediator = "M", engine = "lmer", cluster = "school")
tidy(xc, type = "effects", conf_int = TRUE)
```

    # A tibble: 5 × 5
      term      estimate std_error conf_low conf_high
      <chr>        <dbl>     <dbl>    <dbl>     <dbl>
    1 nie         0.209     0.127  -0.0397      0.458
    2 nde         0.0772    0.227  -0.368       0.522
    3 te          0.287     0.241  -0.186       0.760
    4 own         0.103     0.0543 -0.00323     0.210
    5 spillover   0.106     0.0886 -0.0675      0.280

``` r
decompose(xc)
```

          own spillover       nie
    0.1032345 0.1061099 0.2093444
    attr(,"label")
    [1] "cluster-average, large-cluster approximation"

With few clusters add `se_type = "kr"` (needs `pbkrtest`), and bootstrap
whole clusters for the product effects:

``` r
nie_of <- function(dd) {
  unname(nie(fit_mediation(Y ~ X + M, M ~ X, data = dd, treatment = "X",
                           mediator = "M", engine = "lmer", cluster = "school")))
}
boot_c <- bootstrap_mediation(
  nie_of, method = "nonparametric", data = cdat, cluster = "school",
  n_boot = 200, seed = 123
)
```

    Warning: 3 bootstrap samples failed and were excluded (3 of them singular or
    non-convergent refits; 3 of 200 replicates, 2%)

``` r
boot_c
```

    BootstrapResult object
    ======================

    Method:   nonparametric
    Estimate:   0.2093
    N bootstrap samples: 197

    95% Confidence Interval:
      Lower:  -0.0038
      Upper:   0.5241

The warning, when it appears, counts the draws dropped as singular or
non-convergent refits; the interval uses the rest. The own and spillover
split is a large-cluster approximation, and the interval evidence for
the cluster bootstrap is for other designs; see [Methods and
Formulas](https://data-wise.github.io/medfit/dev/articles/methods.md)
and [Bootstrap
Inference](https://data-wise.github.io/medfit/dev/articles/bootstrap.md).

## 10. I use lavaan

*When:* you fitted the model as a structural equation model. The same
accessors apply.

``` r
syntax <- "
  mediator1 ~ a * treatment + covariate1 + covariate2
  outcome ~ b * mediator1 + c_prime * treatment + covariate1 + covariate2
"
sem_fit <- lavaan::sem(syntax, data = mediation_demo)
xl <- extract_mediation(sem_fit, treatment = "treatment",
                        mediator = "mediator1", outcome = "outcome")
tidy(xl, type = "effects", conf_int = TRUE)
```

    # A tibble: 3 × 5
      term  estimate std_error conf_low conf_high
      <chr>    <dbl>     <dbl>    <dbl>     <dbl>
    1 nie      0.333    0.0642  0.207       0.459
    2 nde      0.206    0.109  -0.00801     0.420
    3 te       0.539    0.119   0.306       0.771

More: [Model
Extraction](https://data-wise.github.io/medfit/dev/articles/extraction.md).

## 11. A latent mediator, sem engine

*When:* the mediator is a construct measured by several indicators, and
you want its indirect effect without first averaging the indicators into
a score. The mediator `eta` is not a column of the data; the model
syntax defines it.

``` r
set.seed(11)
n <- 400
X <- rnorm(n)
eta <- 0.5 * X + rnorm(n, sd = 0.9)
ldat <- data.frame(
  X = X,
  m1 = eta + rnorm(n, sd = 0.7),
  m2 = 0.8 * eta + rnorm(n, sd = 0.7),
  m3 = 0.7 * eta + rnorm(n, sd = 0.8)
)
ldat$Y <- 0.4 * eta + 0.2 * X + rnorm(n, sd = 0.8)
```

``` r
syntax <- "
  eta =~ m1 + m2 + m3
  eta ~ a * X
  Y ~ b * eta + cp * X
"
xs <- fit_mediation(model = syntax, data = ldat, treatment = "X",
                    mediator = "eta", engine = "sem")
tidy(xs, type = "effects", conf_int = TRUE)
```

    # A tibble: 3 × 5
      term  estimate std_error conf_low conf_high
      <chr>    <dbl>     <dbl>    <dbl>     <dbl>
    1 nie      0.169    0.0310    0.108     0.229
    2 nde      0.255    0.0487    0.159     0.350
    3 te       0.423    0.0445    0.336     0.510

[`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
fits the same syntax and returns the `SEMFit`.
[`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
tests the indirect effect as the minimum of two likelihood-ratio tests,
refitting with `a == 0` and with `b == 0`:

``` r
mbco_sem(fit_sem(syntax, ldat), "a", "b")
```


        Minimum-of-two likelihood-ratio tests (MBCO) for an indirect effect

    data:  a * b = 0
    MBCO = 46.753, df = 1, p-value = 8.054e-12

Optimizer settings for either call go in `control = sem_control()` (for
example `sem_control(nloptr = list(maxeval = 20000L))`); a plain list of
`nloptr` options still works.

## 12. A nonlinear constraint or a longer chain, sem engine

*When:* you want to fix the direct effect at the indirect effect
(`cp == a*b`), or test the indirect effect of a three-mediator-step
chain, which is a product of three paths. Constraints may be nonlinear
in the labels.

``` r
base <- "
  mediator1 ~ a * treatment
  outcome ~ b * mediator1 + cp * treatment
"
free <- fit_sem(base, mediation_demo)
tied <- fit_sem(paste0(base, "cp == a * b"), mediation_demo)
rbind(free = coef(free)[c("a", "b", "cp")], tied = coef(tied)[c("a", "b", "cp")])
```

                 a         b         cp
    free 0.4559961 0.7134287 0.04057665
    tied 0.3381172 0.6831633 0.23098930

The tied fit has one more degree of freedom and its standard errors
respect the constraint. `anova(tied, free)` is the likelihood-ratio test
of it. For a chain `a`, `d`, `b`,
[`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
takes the paths and returns the minimum of the single-path tests,
referred to a chi-square with one degree of freedom (conservative when
several paths are zero):

``` r
chain <- "
  mediator1 ~ a * treatment
  mediator2 ~ d * mediator1 + treatment
  outcome ~ b * mediator2 + mediator1 + treatment
"
mbco_sem(fit_sem(chain, mediation_demo), paths = c("a", "d", "b"))
```


        Minimum-of-3 likelihood-ratio tests (MBCO) for an indirect effect

    data:  a * d * b = 0
    MBCO = 17.557, df = 1, p-value = 2.788e-05

## 13. Joint significance for a binary or count outcome

*When:* the outcome is binary or a count and you want to know whether
the mediated path exists, without an outcome-scale effect. Test `a = 0`
and `b = 0` separately and take the larger p-value (conservative). Each
test is a likelihood-ratio test for a binomial or Poisson model and an F
test for a Gaussian, Gamma or `quasi*` model, whose dispersion is
estimated.

``` r
d <- mediation_demo
d$outcome_bin <- as.integer(d$outcome > median(d$outcome))
```

``` r
joint_test <- function(fit_a, term_a, fit_b, term_b) {
  one <- function(fit, term) {
    known <- fit$family$family %in% c("binomial", "poisson")
    col <- if (known) "Pr(>Chi)" else "Pr(>F)"
    drop1(fit, scope = term, test = if (known) "LRT" else "F")[term, col]
  }
  p <- c(a = one(fit_a, term_a), b = one(fit_b, term_b))
  c(p, joint = max(p))
}
fit_a <- glm(mediator1 ~ treatment + covariate1 + covariate2, data = d)
fit_b <- glm(outcome_bin ~ treatment + mediator1 + covariate1 + covariate2,
             data = d, family = binomial())
joint_test(fit_a, "treatment", fit_b, "mediator1")
```

               a            b        joint
    8.096703e-09 2.024938e-12 8.096703e-09 

More: [GLM
families](https://data-wise.github.io/medfit/dev/articles/model-glm-families.html#joint-significance-test-for-the-indirect-effect).

## 14. Compare two sem engine models

*When:* you want to know whether a path or a constraint is needed, on
the native engine. [`anova()`](https://rdrr.io/r/stats/anova.html) is
the likelihood-ratio test for nested `SEMFit`s; it refits nothing.
[`glance()`](https://generics.r-lib.org/reference/glance.html) gives AIC
and BIC side by side.

``` r
full <- fit_sem("
  mediator1 ~ a * treatment
  outcome ~ b * mediator1 + cp * treatment
", mediation_demo)
reduced <- fit_sem("
  mediator1 ~ a * treatment
  outcome ~ b * mediator1
", mediation_demo)
anova(reduced, full)
```

    Likelihood-ratio (chi-square difference) test for SEMFit models

    n = 400; Chisq is n times the minimized discrepancy

            Df  Chisq Chisq diff Df diff Pr(>Chisq)
    full     0 0.0000
    reduced  1 0.1335    0.13346       1     0.7149

``` r
rbind(reduced = glance(reduced)[, c("npar", "chisq", "AIC", "BIC")],
      full = glance(full)[, c("npar", "chisq", "AIC", "BIC")])
```

    # A tibble: 2 × 4
       npar    chisq   AIC   BIC
    * <int>    <dbl> <dbl> <dbl>
    1     6 1.33e- 1 2408. 2432.
    2     7 4.54e-30 2409. 2437.

The restricted model is the one with more degrees of freedom. A small
chi-square difference says dropping `cp` costs little.

To check a constrained likelihood ratio (the product null of an indirect
effect) against an independent fit in lavaan or OpenMx, use
[`compare_lr()`](https://data-wise.github.io/medfit/dev/reference/compare_lr.md).
It needs one of those packages and refits the null from two starts, so
this chunk is not run here; the [lavaan
comparison](https://data-wise.github.io/medfit/dev/articles/lavaan-comparison.html#checking-a-constrained-lr-against-lavaan-or-openmx)
article explains how to read the result and its warnings.

``` r
compare_lr(full, paths = c("a", "b"), engine = "lavaan")
```

## 15. A defined parameter and its interval

*When:* you want the indirect effect, the total effect or the proportion
mediated with a standard error and an interval, from one fit. Define
each with `:=`; the delta method gives the standard error.

``` r
dfit <- fit_sem("
  mediator1 ~ a * treatment + covariate1
  outcome ~ b * mediator1 + cp * treatment + covariate1
  ab := a * b
  total := cp + a * b
  pm := ab / total
", mediation_demo)
dfit@defined
```

       name       expr       est         se
    1    ab      a * b 0.3331241 0.06436069
    2 total cp + a * b 0.5373844 0.11890026
    3    pm ab / total 0.6198991 0.13949633

``` r
confint(dfit)[c("ab", "total", "pm"), ]
```

              2.5 %    97.5 %
    ab    0.2069795 0.4592688
    total 0.3043441 0.7704246
    pm    0.3464914 0.8933069

The interval for `pm` is wide because a ratio is unstable when the total
is small;
[`bootstrap_mediation()`](https://data-wise.github.io/medfit/dev/reference/bootstrap_mediation.md)
on the extracted object is the alternative.

## 16. Bound a variance or fix a path

*When:* a variance should not go below a floor, or a path is known.
Write the bound or the value in the syntax and read the diagnostics: an
active bound means the estimate sits on the edge.

``` r
bounded <- fit_sem("
  mediator1 ~ a * treatment
  outcome ~ b * mediator1 + 0 * treatment
  outcome ~~ lower(2) * outcome
", mediation_demo)
bounded@diagnostics$active_bounds
```

    [1] "outcome~~outcome"

``` r
round(coef(bounded)[c("a", "b")], 3)
```

        a     b
    0.456 0.717 

`lower(2)` is above the variance the data want (about 1.2), so the bound
binds and is reported. `0 * treatment` fixes the direct effect at zero.

## 17. Check a sem engine fit before trusting it

*When:* before you report a sem engine fit. Read the diagnostics, then
ask whether the model fits when it has restrictions (`df > 0`).

``` r
chk <- fit_sem("
  mediator1 ~ treatment
  mediator2 ~ treatment
  outcome ~ mediator1 + mediator2
", mediation_demo)
chk@diagnostics[c("status", "active_bounds", "improper", "sign_check")]
```

    $status
    [1] 3

    $active_bounds
    character(0)

    $improper
    character(0)

    $sign_check
    [1] "ok"

``` r
glance(chk)[, c("df", "chisq", "p_value")]
```

    # A tibble: 1 × 3
         df chisq  p_value
      <dbl> <dbl>    <dbl>
    1     2  138. 9.35e-31

No active bound, no improper solution and a passing sign check mean the
optimizer is fine. The chi-square on 2 degrees of freedom is large, so
the model leaves out something the data contain (here, the covariance of
the two mediators’ residuals): the fit converged, and the model is still
wrong.

More: [Methods and
Formulas](https://data-wise.github.io/medfit/dev/articles/methods.md).

## 18. Fix exogenous covariates (`fixed_x`)

*When:* a native model with many covariates needs many parameters, or
you want to compare with lavaan’s default `fixed.x = TRUE`. Since 0.15.0
a sem engine fit fixes the means, variances and covariances of the
exogenous observed variables at their sample values by default
(`fixed_x` left unset); `fixed_x = FALSE` estimates them instead. Left
unset, `fixed_x` resolves to the explicit set of exogenous variables, so
`glance()$fixed_x` names what was fixed.

``` r
syntax <- "
  mediator1 ~ a * treatment + covariate1 + covariate2
  outcome ~ b * mediator1 + covariate1 + covariate2
  ab := a * b
"
fixed <- fit_sem(syntax, mediation_demo)
free <- fit_sem(syntax, mediation_demo, fixed_x = FALSE)
rbind(free = coef(free)[c("a", "b")], fixed_x = coef(fixed)[c("a", "b")])
```

                    a         b
    free    0.5826425 0.5996207
    fixed_x 0.5826425 0.5996207

``` r
rbind(free = sqrt(diag(vcov(free)))[c("a", "b")], fixed_x = sqrt(diag(vcov(fixed)))[c("a", "b")])
```

                     a          b
    free    0.09836668 0.05120516
    fixed_x 0.09836668 0.05120516

``` r
rbind(free = free@defined[, c("est", "se")], fixed_x = fixed@defined[, c("est", "se")])
```

                  est         se
    free    0.3493645 0.06609875
    fixed_x 0.3493645 0.06609875

The estimates, standard errors and the defined parameter `ab` agree to
the digits shown. What changes is how many parameters the optimizer
carries:

``` r
cbind(fit = c("free", "fixed_x"), rbind(glance(free), glance(fixed))[, c("npar", "df", "chisq", "fixed_x")])
```

          fit npar df    chisq                           fixed_x
    1    free   19  1 3.543201
    2 fixed_x   10  1 3.543201 treatment, covariate1, covariate2

The parameter count falls from 19 to 10 (the free fit also estimates the
exogenous variances, covariances and means) while `df` and `chisq` stay
put. `glance()$fixed_x` lists what is fixed (`""` when nothing is). With
`fixed_x`, the fixed rows stay in
[`tidy()`](https://generics.r-lib.org/reference/tidy.html) flagged
`fixed_x = TRUE`, with no standard error, and the log likelihood,
[`AIC()`](https://rdrr.io/r/stats/AIC.html) and
[`BIC()`](https://rdrr.io/r/stats/AIC.html) become conditional on the
fixed variables, so they differ from the free fit’s.

``` r
tf <- tidy(fixed)
tf[tf$fixed_x, c("term", "estimate", "std_error")]
```

    # A tibble: 9 × 3
      term                   estimate std_error
      <chr>                     <dbl>     <dbl>
    1 treatment~~treatment    0.250          NA
    2 treatment~~covariate1  -0.0700         NA
    3 treatment~~covariate2  -0.00246        NA
    4 covariate1~~covariate1  1.04           NA
    5 covariate1~~covariate2  0.00266        NA
    6 covariate2~~covariate2  0.250          NA
    7 treatment~1             0.502          NA
    8 covariate1~1            0.0174         NA
    9 covariate2~1            0.482          NA

``` r
tryCatch(anova(free, fixed), error = function(e) cat(conditionMessage(e), "\n"))
```

    the fits have different `fixed_x` sets (free: none; fixed: covariate1, covariate2, treatment): their likelihoods condition on different variables, so they cannot be compared 

Compare fits only when they fix the same variables.
[`anova()`](https://rdrr.io/r/stats/anova.html),
[`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
and
[`AIC()`](https://rdrr.io/r/stats/AIC.html)/[`BIC()`](https://rdrr.io/r/stats/AIC.html)
across several fits stop when the fixed sets differ, as above. Pass a
character vector (for example `fixed_x = "treatment"`) to fix a subset.

Since 0.15.0 the default is to fix the exogenous observed variables;
pass `fixed_x = FALSE` to keep the free exogenous block. See [the 0.15.0
defaults](https://data-wise.github.io/medfit/dev/articles/sem-defaults-0-15.md).

More: [Methods and
Formulas](https://data-wise.github.io/medfit/dev/articles/methods.md),
[the sem engine
guide](https://data-wise.github.io/medfit/dev/articles/sem-guide.md).

## 19. Observed intercepts and means

*When:* you want the intercepts of a native model, or a test of whether
an intercept is zero. Since 0.15.0 every sem engine fit has a mean
structure by default (`meanstructure` left unset is `TRUE`): an
intercept is free for every observed variable you did not mention, as
lavaan does with `meanstructure = TRUE`. Writing an intercept
(`outcome ~ 1`) is only needed to restrict it. The paths and their
standard errors do not change.

``` r
paths <- "
  mediator1 ~ a * treatment
  outcome ~ b * mediator1 + cp * treatment
"
free <- fit_sem(paths, mediation_demo)
tf <- tidy(free)
tf[tf$op == "~1", c("term", "estimate", "std_error")]
```

    # A tibble: 3 × 3
      term        estimate std_error
      <chr>          <dbl>     <dbl>
    1 mediator1~1    0.155    0.0763
    2 outcome~1      0.231    0.0774
    3 treatment~1    0.502   NA     

The outcome and mediator intercepts equal the
[`lm()`](https://rdrr.io/r/stats/lm.html) intercepts of the same
equations. The mean of `treatment` is the sample mean, fixed with the
other exogenous moments, so its row has no standard error. Writing
`outcome ~ 1` in the syntax returns the same fit, because the default
already estimates that intercept.

A fixed intercept is a restriction. `outcome ~ 0*1` costs one degree of
freedom and changes the other estimates, so
[`anova()`](https://rdrr.io/r/stats/anova.html) can test it:

``` r
zero <- fit_sem(paste0(paths, "outcome ~ 0*1"), mediation_demo)
round(c(free = free@theta[["cp"]], fixed_at_zero = zero@theta[["cp"]]), 3)
```

             free fixed_at_zero
            0.041         0.262 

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

``` r
AIC(free, zero)
```

         df      AIC
    free  7 2409.499
    zero  6 2416.313

The test rejects zero, and the restricted model has the larger AIC. A
fit with the mean structure off has no intercepts to restrict.

Pass `meanstructure = NULL` to fit a mean structure only when the model
writes `~1` or a product (the 0.14.x rule), or `meanstructure = FALSE`
for covariances only. See [the 0.15.0
defaults](https://data-wise.github.io/medfit/dev/articles/sem-defaults-0-15.md).

More: [The sem engine,
intercepts](https://data-wise.github.io/medfit/dev/articles/model-sem.html#intercepts).

## 20. Four-way decomposition from a sem engine fit

*When:* the outcome depends on the treatment, the mediator and their
product, and you want the controlled direct effect, the two interaction
terms and the pure indirect effect. Write the product as
`treatment:mediator1` in the outcome equation, fit with
[`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md),
and extract. A product needs the mean structure (on by default;
`meanstructure = FALSE` is an error), so the covariate in the mediator
equation enters the reference interaction through its sample mean. The
fit warns that the global test is not valid with a product and
recommends the sandwich covariance; the chunk silences the warning and
asks for the sandwich. A factor covariate (for example a `group` column
in the mediator equation) is expanded to dummies and enters the same
way; a factor treatment or mediator is not supported, so recode a
two-level factor as 0/1 first.

``` r
four_way <- "
  mediator1 ~ treatment + covariate2
  outcome_int ~ treatment + mediator1 + treatment:mediator1 + covariate2
"
fit20 <- suppressWarnings(fit_sem(four_way, mediation_demo, se_type = "sandwich"))
fw20 <- extract_mediation(fit20, treatment = "treatment", mediator = "mediator1",
                          decomposition = "four_way")
tidy(fw20, type = "components", conf_int = TRUE)
```

    # A tibble: 4 × 5
      term    estimate std_error conf_low conf_high
      <chr>      <dbl>     <dbl>    <dbl>     <dbl>
    1 cde       0.0423    0.119  -0.191       0.275
    2 int_ref   0.0769    0.0415 -0.00442     0.158
    3 int_med   0.228     0.0707  0.0891      0.366
    4 pie       0.326     0.0850  0.160       0.493

The components sum to the natural direct and indirect effects, and
`m_star` moves the reference level of the mediator (default 0), which
shifts weight between the controlled direct effect and the reference
interaction.

The standard errors treat the covariate mean as fixed, so they are
conditional on the observed covariates and slightly too small for a
population average. To add the variance of the estimated covariate mean
to INT_(ref), the NDE and the TE, set the option below (the default
stays conditional, as lavaan’s `:=` is); the other components do not
change:

``` r
op <- options(medfit.covariate_mean_variance = TRUE)
tidy(fw20, type = "components")[, c("term", "std_error")]
```

    # A tibble: 4 × 2
      term    std_error
      <chr>       <dbl>
    1 cde        0.119
    2 int_ref    0.0415
    3 int_med    0.0707
    4 pie        0.0850

``` r
options(op)
```

On `mediation_demo` the added term is about 0.08% of the INT_(ref)
standard error, so the table matches the one above to the digits shown;
it matters when the interaction and the effect of the covariate on the
mediator are both large (in one simulated case 0.0995 becomes 0.1516
against a bootstrap SD of 0.1568).

The other route is the nonparametric bootstrap, which refits the model
on each resample:

``` r
int_ref_stat <- function(dat) {
  f <- suppressWarnings(fit_sem(four_way, dat))
  extract_mediation(f, treatment = "treatment", mediator = "mediator1",
                    decomposition = "four_way")@int_ref
}
boot20 <- bootstrap_mediation(int_ref_stat, method = "nonparametric",
                              data = mediation_demo, n_boot = 200, seed = 1)
c(estimate = boot20@estimate, lower = boot20@ci_lower, upper = boot20@ci_upper)
```

        estimate        lower        upper
     0.076915831 -0.003651384  0.160267019 

More: [The sem engine, product
term](https://data-wise.github.io/medfit/dev/articles/model-sem.md).

## 21. A categorical covariate in a sem engine fit

*When:* a covariate is a factor, character or logical column (a group, a
site, a yes/no flag). Write the column name where a numeric covariate
would go. The engine replaces it with one 0/1 dummy per non-reference
level, named `<column>_<level>`; the reference is the first factor level
(a character column sorts in the C locale). The rows of the fit are
named `mediator1~group_mid`, so read them like any other path. The chunk
cuts `covariate1` into three groups to have a factor to use.

``` r
dat21 <- transform(mediation_demo,
                   group = cut(covariate1, c(-Inf, -0.5, 0.5, Inf), labels = c("low", "mid", "high")))
fit21 <- fit_sem("
  mediator1 ~ a*treatment + group
  outcome ~ b*mediator1 + cp*treatment + group
  ind := a*b
", dat21)
tidy(fit21)[1:7, ]
```

    # A tibble: 7 × 7
      term                 op    estimate std_error statistic  p_value fixed_x
      <chr>                <chr>    <dbl>     <dbl>     <dbl>    <dbl> <lgl>
    1 a                    ~        0.549    0.102       5.40 6.76e- 8 FALSE
    2 mediator1~group_mid  ~        0.328    0.125       2.63 8.56e- 3 FALSE
    3 mediator1~group_high ~        0.948    0.124       7.65 1.98e-14 FALSE
    4 b                    ~        0.618    0.0524     11.8  3.37e-32 FALSE
    5 cp                   ~        0.128    0.110       1.16 2.47e- 1 FALSE
    6 outcome~group_mid    ~        0.463    0.132       3.52 4.38e- 4 FALSE
    7 outcome~group_high   ~        0.729    0.139       5.25 1.53e- 7 FALSE  

The estimates equal a fit with the dummies written by hand (`group_mid`,
`group_high`), and `a`, `b` and `ind` keep their usual meaning. A label
goes on one dummy, never on the factor: `b*group` stops with a message
that names the dummies. To test one dummy, label it and constrain the
label:

``` r
fit21b <- fit_sem("
  mediator1 ~ a*treatment + group
  outcome ~ b*mediator1 + cp*treatment + group + z*group_mid
  z == 0
", dat21)
tidy(fit21b)[grepl("group", tidy(fit21b)$term, fixed = TRUE), ]
```

    # A tibble: 10 × 7
       term                   op    estimate std_error statistic   p_value fixed_x
       <chr>                  <chr>    <dbl>     <dbl>     <dbl>     <dbl> <lgl>
     1 mediator1~group_mid    ~       0.328      0.125      2.63  8.56e- 3 FALSE
     2 mediator1~group_high   ~       0.948      0.124      7.65  1.98e-14 FALSE
     3 outcome~group_high     ~       0.474      0.120      3.94  8.11e- 5 FALSE
     4 treatment~~group_mid   ~~      0.0329    NA         NA    NA        TRUE
     5 treatment~~group_high  ~~     -0.0359    NA         NA    NA        TRUE
     6 group_mid~~group_mid   ~~      0.224     NA         NA    NA        TRUE
     7 group_mid~~group_high  ~~     -0.118     NA         NA    NA        TRUE
     8 group_high~~group_high ~~      0.228     NA         NA    NA        TRUE
     9 group_mid~1            ~1      0.338     NA         NA    NA        TRUE
    10 group_high~1           ~1      0.35      NA         NA    NA        TRUE   

`fixed_x = "group"` fixes every dummy of the factor at its sample
moments, and a dummy name fixes one:

``` r
fit21c <- fit_sem("
  mediator1 ~ a*treatment + group
  outcome ~ b*mediator1 + cp*treatment + group
", dat21, fixed_x = "group")
generics::glance(fit21c)$fixed_x
```

    [1] "group_mid, group_high"

Limits: a factor as an outcome or a mediator, an ordered factor, and a
product of two factors are refused with a message that says why;
`group:mediator1` expands to one product per dummy. A bootstrap that
refits from raw data re-expands the factor in each resample, so a level
missing from a character column’s resample changes the reference level.

More: [The sem engine, paths and defined
parameters](https://data-wise.github.io/medfit/dev/articles/model-sem.md),
[`?"medfit-syntax"`](https://data-wise.github.io/medfit/dev/reference/medfit-syntax.md)
(section Factor covariates).

## 22. Missing data: bounded FIML

*When:* some rows are missing a value on the mediator or the outcome and
you want to keep them rather than delete them listwise. The opt-in is
narrow (continuous Gaussian variables, `fixed_x = FALSE`, a mean
structure, observed information, model-based standard errors, no
weights) and never falls back to listwise deletion. The chunk simulates
X, M and Y and blanks every seventh mediator value. Statistically it is
not admitted: it assumes the missingness is ignorable and its intervals
are not calibrated for coverage.

``` r
d <- withr::with_seed(271L, {
  n <- 400L
  x <- .8 + stats::rnorm(n, sd = 1.1)
  m <- -.4 + .5 * x + stats::rnorm(n, sd = .8)
  y <- .7 + .6 * m + .25 * x + stats::rnorm(n, sd = .9)
  data.frame(treatment = x, mediator1 = m, outcome = y)
})
d$mediator1[seq(1, nrow(d), by = 7)] <- NA_real_
syntax <- "mediator1 ~ a*treatment
outcome ~ b*mediator1 + cp*treatment"
fit <- fit_sem(syntax, d, missing = "fiml", fixed_x = FALSE,
               meanstructure = TRUE, information = "observed", se_type = "model")
c(rows_kept = nobs(fit), rows_complete = sum(stats::complete.cases(d)))
```

        rows_kept rows_complete
              400           342 

``` r
z <- extract_mediation(fit, treatment = "treatment", mediator = "mediator1")
tidy(z, type = "effects")
```

    # A tibble: 3 × 3
      term  estimate std_error
      <chr>    <dbl>     <dbl>
    1 nie      0.279    0.0365
    2 nde      0.247    0.0508
    3 te       0.527    0.0457

Any setting outside the validated scope stops with a classed error that
says why (see
[Troubleshooting](https://data-wise.github.io/medfit/dev/articles/guide-troubleshooting.html#bounded-fiml-refusals)).
More: [Bounded
FIML](https://data-wise.github.io/medfit/dev/articles/model-fiml.md).

## 23. A two-level lavaan fit: within and between

*When:* treatment, mediator and outcome are all measured on level-1
units nested in clusters, you have a `lavaan` two-level fit (`level:`
blocks, `cluster =`), and you want the indirect effect at each level.
The estimand is the fixed-slope one with latent cluster means; the
contrast between the levels is descriptive, not a test. The chunk
simulates 100 clusters of 5.

``` r
set.seed(394)
J <- 100
n <- 5
id <- rep(seq_len(J), each = n)
xb <- rnorm(J)[id]
xw <- rnorm(J * n)
m <- 0.4 * xw + 0.7 * xb + 0.5 * rnorm(J)[id] + rnorm(J * n)
y <- 0.3 * xw + 0.2 * xb + 0.5 * (m - ave(m, id)) + 0.9 * ave(m, id) + 0.5 * rnorm(J)[id] + rnorm(J * n)
d2 <- data.frame(id = id, X = xb + xw, M = m, Y = y)
model2 <- "
  level: 1
    M ~ X
    Y ~ M + X
  level: 2
    M ~ X
    Y ~ M + X
"
fit2 <- lavaan::sem(model2, data = d2, cluster = "id")
z <- extract_mediation(fit2, treatment = "X", mediator = "M", outcome = "Y")
nie(z, level = "both")
```

    Natural Indirect Effect (NIE), both levels: within = 0.2635, between = 1.1512

``` r
tidy(z, type = "effects")[c(1, 5, 9), ]
```

    # A tibble: 3 × 3
      term         estimate std_error
      <chr>           <dbl>     <dbl>
    1 nie_within      0.263    0.0351
    2 nie_between     1.15     0.235
    3 nie_contrast   -0.888    0.244 

``` r
bootstrap_mediation(
  twolevel_statistic(z, "nie_between"),
  method = "parametric", mediation_data = z, n_boot = 500, seed = 1
)
```

    BootstrapResult object
    ======================

    Method:   parametric
    Estimate:   1.1512
    N bootstrap samples: 500

    95% Confidence Interval:
      Lower:   0.7171
      Upper:   1.6291

[`twolevel_statistic()`](https://data-wise.github.io/medfit/dev/reference/twolevel_statistic.md)
builds the callback for
[`bootstrap_mediation()`](https://data-wise.github.io/medfit/dev/reference/bootstrap_mediation.md):
pass the object for the parametric bootstrap, or the `lavaan` fit with
`treatment`, `mediator`, `outcome` and `cluster =` for the cluster
bootstrap (report its percentile interval). A treatment or mediator with
almost no between-cluster variance gives a within-only result and the
classed warning `medfit_between_unidentified`. More: [Two-level
mediation](https://data-wise.github.io/medfit/dev/articles/model-twolevel.md).

To test whether the within and the between indirect effects are equal,
fit the model with `fit_sem(cluster = )` and the paths labeled `a_w`,
`b_w`, `a_b` and `b_b`, as in [recipe
26](#a-native-two-level-fit-and-tests-at-one-level), and pass that fit
to `twolevel_equal_indirect(fit)`: a likelihood-ratio test of
`a_w*b_w == a_b*b_b` against chi-square(1), experimental. `n_boot = 200`
adds a parametric bootstrap p-value for few clusters, conditional on
admissible refits (`boot$n_dropped` counts the rest). An inadmissible or
non-converged constrained refit gives an unresolved result (statistic
`NA`) with a warning, and the descriptive contrast of
`nie(level = "contrast")` carries no p-value.

## 24. Two parallel mediators in a two-level lavaan fit

*When:* as in recipe 23, but two or more mediators each carry part of
the effect and none is regressed on another.
[`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
with a mediator vector returns `TwoLevelParallelMediationData`
(experimental): the specific indirect effect of each mediator and their
total, at each level. The chunk simulates 100 clusters of 5.

``` r
set.seed(395)
J <- 100
n <- 5
id <- rep(seq_len(J), each = n)
xb <- rnorm(J)[id]
xw <- rnorm(J * n)
m1 <- 0.4 * xw + 0.7 * xb + 0.5 * rnorm(J)[id] + rnorm(J * n)
m2 <- 0.3 * xw + 0.5 * xb + 0.5 * rnorm(J)[id] + rnorm(J * n)
y <- 0.3 * xw + 0.2 * xb + 0.5 * (m1 - ave(m1, id)) + 0.9 * ave(m1, id) +
  0.4 * (m2 - ave(m2, id)) + 0.6 * ave(m2, id) + 0.5 * rnorm(J)[id] + rnorm(J * n)
d3 <- data.frame(id = id, X = xb + xw, M1 = m1, M2 = m2, Y = y)
model3 <- "
  level: 1
    M1 ~ X
    M2 ~ X
    Y ~ M1 + M2 + X
    M1 ~~ M2
  level: 2
    M1 ~ X
    M2 ~ X
    Y ~ M1 + M2 + X
    M1 ~~ M2
"
fit3 <- lavaan::sem(model3, data = d3, cluster = "id")
zk <- extract_mediation(fit3, treatment = "X", mediator = c("M1", "M2"), outcome = "Y")
nie(zk, level = "both")
```

    Natural Indirect Effect (NIE), both levels: within = 0.3629, between = 1.0771

``` r
nie(zk, type = "specific")
```

    Natural Indirect Effect (NIE): M1 = 0.1861, M2 = 0.1768

``` r
tidy(zk, type = "effects")
```

    # A tibble: 15 × 3
       term            estimate std_error
       <chr>              <dbl>     <dbl>
     1 nie_M1_within     0.186     0.0314
     2 nie_M2_within     0.177     0.0302
     3 nie_within        0.363     0.0435
     4 nde_within        0.244     0.0591
     5 te_within         0.607     0.0610
     6 pm_within         0.598     0.0729
     7 nie_M1_between    0.609     0.110
     8 nie_M2_between    0.468     0.123
     9 nie_between       1.08      0.166
    10 nde_between       0.0953    0.139
    11 te_between        1.17      0.119
    12 pm_between        0.919     0.117
    13 nie_M1_contrast  -0.423     0.119
    14 nie_M2_contrast  -0.291     0.132
    15 nie_contrast     -0.714     0.178 

``` r
bootstrap_mediation(
  twolevel_statistic(zk, "nie_j", level = "between", specific = "M1"),
  method = "parametric", mediation_data = zk, n_boot = 500, seed = 1
)
```

    BootstrapResult object
    ======================

    Method:   parametric
    Estimate:   0.6090
    N bootstrap samples: 500

    95% Confidence Interval:
      Lower:   0.4082
      Upper:   0.8447

[`nie()`](https://data-wise.github.io/medfit/dev/reference/nie.md) gives
the total by default and one value per mediator with
`type = "specific"`. In
[`twolevel_statistic()`](https://data-wise.github.io/medfit/dev/reference/twolevel_statistic.md),
`effect` is `"nie"`, `"nie_j"` (with the mediator in `specific`),
`"nde"` or `"te"`, and `level` is `"within"`, `"between"` or
`"contrast"`. The between level is kept only when the treatment and
every mediator have an ICC of at least 0.01. More: [Two-level
mediation](https://data-wise.github.io/medfit/dev/articles/model-twolevel.md).

## 25. Robust standard errors and a scaled test (MLR)

*When:* the sem engine fits your model and you doubt normality of the
variables: `estimator = "MLR"` keeps the ML estimates, replaces the
model-based standard errors with the sandwich ones, and adds the
Yuan-Bentler scaled chi-square. The chunk fits one model twice and puts
the two side by side.

``` r
syntax25 <- "
  mediator1 ~ a * treatment + covariate1 + covariate2
  outcome ~ b * mediator1 + covariate1 + covariate2
"
fit_ml <- fit_sem(syntax25, mediation_demo)
fit_mlr <- fit_sem(syntax25, mediation_demo, estimator = "MLR")
tab <- tidy(fit_ml)[, c("term", "estimate", "std_error")]
names(tab)[3] <- "se_ml"
tab$estimate_mlr <- tidy(fit_mlr)$estimate
tab$se_mlr <- tidy(fit_mlr)$std_error
tab[tab$term %in% c("a", "b"), ]
```

    # A tibble: 2 × 5
      term  estimate  se_ml estimate_mlr se_mlr
      <chr>    <dbl>  <dbl>        <dbl>  <dbl>
    1 a        0.583 0.0984        0.583 0.0973
    2 b        0.600 0.0512        0.600 0.0530

``` r
glance(fit_ml)[, c("df", "chisq", "p_value")]
```

    # A tibble: 1 × 3
         df chisq p_value
      <dbl> <dbl>   <dbl>
    1     1  3.54  0.0598

``` r
glance(fit_mlr)[, c("df", "chisq", "chisq_scaled", "scaling_factor", "p_value_scaled")]
```

    # A tibble: 1 × 5
         df chisq chisq_scaled scaling_factor p_value_scaled
      <dbl> <dbl>        <dbl>          <dbl>          <dbl>
    1     1  3.54         3.46           1.02         0.0629

The estimates and `chisq` are equal; the standard errors and the scaled
columns differ.
`fit_mediation(engine = "sem", model = , engine_args = list(estimator = "MLR"))`
does the same and uses the sandwich standard error unless `se_type` is
given. Fits with `cluster` or `level:` blocks, `missing = "fiml"`,
`weights`, inequality or nonlinear constraints or an estimate on a bound
stop with the classed errors `medfit_error_mlr_twolevel`,
`medfit_error_mlr_missing`, `medfit_error_mlr_weights`,
`medfit_error_mlr_constraints` and `medfit_error_mlr_bounds`.
`estimator = "MLF"`, `"MLM"`, `"MLMV"` and `"MLMVS"` are the other
ML-family estimators (first-order information standard errors; robust
standard errors with the Satorra-Bentler scaled chi-square; the same
standard errors with the scaled-and-shifted statistic and
`shift_parameter` in
[`glance()`](https://generics.r-lib.org/reference/glance.html); the same
standard errors with the mean-and-variance adjusted statistic and
`df_scaled` in
[`glance()`](https://generics.r-lib.org/reference/glance.html)): swap
the value in the chunk above. They stop with the matching
`medfit_error_mlf_*`, `medfit_error_mlm_*`, `medfit_error_mlmv_*` and
`medfit_error_mlmvs_*` classes, and any other estimator (`"GLS"`,
`"ULS"`, `"WLS"`, `"DWLS"`, `"WLSMV"`) stops with
`medfit_error_estimator`. More: [The sem
engine](https://data-wise.github.io/medfit/dev/articles/model-sem.html#mlr),
[the other ML-family
estimators](https://data-wise.github.io/medfit/dev/articles/model-sem.html#ml-family).

## 26. A native two-level fit and tests at one level

*When:* the data are as in recipe 23, but you want medfit’s own sem
engine to fit the two-level model (no `lavaan`), and a test of the
indirect effect at one level or of whether the within and between
indirect effects are equal. `fit_sem(model, data, cluster = )` fits
observed-variable 1-1-1 mediation from the same `level:` syntax;
[`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
returns the same `TwoLevelMediationData` with `@source` set to
`"native"`. Label the paths so
[`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
can name them. Experimental. The chunk simulates 100 clusters of 5.

``` r
set.seed(396)
J <- 100
n <- 5
id <- rep(seq_len(J), each = n)
xb <- rnorm(J)[id]
xw <- rnorm(J * n)
m <- 0.4 * xw + 0.7 * xb + 0.5 * rnorm(J)[id] + rnorm(J * n)
y <- 0.3 * xw + 0.2 * xb + 0.5 * (m - ave(m, id)) + 0.9 * ave(m, id) + 0.5 * rnorm(J)[id] + rnorm(J * n)
d26 <- data.frame(id = id, X = xb + xw, M = m, Y = y)
model26 <- "
  level: 1
    M ~ a_w*X
    Y ~ b_w*M + X
  level: 2
    M ~ a_b*X
    Y ~ b_b*M + X
"
fit26 <- fit_sem(model26, data = d26, cluster = "id")
z26 <- extract_mediation(fit26, treatment = "X", mediator = "M", outcome = "Y")
z26@source
```

    [1] "native"

``` r
nie(z26, level = "both")
```

    Natural Indirect Effect (NIE), both levels: within = 0.1708, between = 0.7903

``` r
mbco_sem(fit26, "a_b", "b_b")
```


        Minimum-of-two likelihood-ratio tests (MBCO) for an indirect effect

    data:  a_b * b_b = 0
    MBCO = 34.548, df = 1, p-value = 4.158e-09

``` r
twolevel_equal_indirect(fit26)
```


        Likelihood-ratio test of equal indirect effects across the two levels

    data:  a_w * b_w == a_b * b_b
    LR = 23.358, df = 1, p-value = 1.345e-06


    Within vs between indirect effect: free fit 0.1708 vs 0.7903; clusters = 100

`mbco_sem(fit, "a_b", "b_b")` tests the between indirect effect against
zero (`"a_w", "b_w"` the within one; paths from different levels stop
with `medfit_error_twolevel_unsupported`).
`twolevel_equal_indirect(fit)` is the likelihood-ratio test of
`a_w*b_w == a_b*b_b` against chi-square(1); `n_boot = 200` adds a
parametric bootstrap p-value for few clusters. A refit that is
inadmissible or does not converge gives an unresolved result (statistic
`NA`) with a warning, never a number. `se_type = "sandwich"` gives
cluster-robust standard errors.
[`compare_lr()`](https://data-wise.github.io/medfit/dev/reference/compare_lr.md)
refuses a sem engine two-level fit
(`medfit_error_twolevel_unsupported`).
[`anova()`](https://rdrr.io/r/stats/anova.html) and
[`AIC()`](https://rdrr.io/r/stats/AIC.html)/[`BIC()`](https://rdrr.io/r/stats/AIC.html)
of several sem engine two-level fits return a table when the fits share
their rows, observed variables and cluster assignment
(`medfit_error_twolevel_incomparable` otherwise).
[`anova()`](https://rdrr.io/r/stats/anova.html) also needs the
restricted fit nested in the full one level by level, reports `Chisq` as
`NA` and refuses a nonlinear constraint (use
[`twolevel_equal_indirect()`](https://data-wise.github.io/medfit/dev/reference/twolevel_equal_indirect.md)
for that test). A missing, `NaN` or single-valued cluster id stops with
`medfit_error_twolevel_cluster`.

For an interval by resampling clusters,
[`twolevel_statistic()`](https://data-wise.github.io/medfit/dev/reference/twolevel_statistic.md)
builds the callback from a `lavaan` fit only and stops with
`medfit_error_twolevel_unsupported` for a
[`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
fit (it does accept the extracted `z26` for the parametric bootstrap, as
in recipe 23). Write the callback yourself:
`bootstrap_mediation(cluster = )` passes it the resampled data, with
each drawn cluster relabeled as its own cluster, and it refits, extracts
and returns one number.

``` r
between_nie <- function(d) {
  f <- fit_sem(model26, data = d, cluster = "id")
  nie(extract_mediation(f, treatment = "X", mediator = "M", outcome = "Y"), level = "between")
}
boot26 <- bootstrap_mediation(
  between_nie, method = "nonparametric", data = d26, cluster = "id", n_boot = 50, seed = 1
)
c(estimate = boot26@estimate, lower = boot26@ci_lower, upper = boot26@ci_upper)
```

     estimate     lower     upper
    0.7903319 0.6132689 1.1257888 

A refit that errors (an inadmissible resample) or warns (a resample
whose between level is not identified) counts as failed and is excluded,
with a warning. Report the percentile interval; `n_boot = 50` only keeps
the page fast, so use at least several hundred. More: [The sem engine
route](https://data-wise.github.io/medfit/dev/articles/model-twolevel.html#the-sem-engine-route),
[testing the indirect effect at one
level](https://data-wise.github.io/medfit/dev/articles/model-twolevel.html#testing-the-indirect-effect-at-one-level),
[Bootstrap](https://data-wise.github.io/medfit/dev/articles/model-twolevel.html#bootstrap).

## Which recipe returns which object

Every exported class appears in a recipe, or the table says why not; the
three `FIML*` classes are returned by
[`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
and are not exported.

| Object | Recipe |
|----|----|
| `MediationData` | 1, 2, 3, 4, 10, 11 |
| `SerialMediationData` | 5 |
| `ParallelMediationData` | 6 |
| `InteractionMediationData` | 7, 20 |
| `JointMediationData` | 8 |
| `ClusterMediationData` | 9 |
| `SEMFit` | 11 to 21, 25 (`estimator = "MLR"`), 26 (a native two-level fit) |
| `BootstrapResult` | 8, 9, 20, 23, 24 and 26 (returned by [`bootstrap_mediation()`](https://data-wise.github.io/medfit/dev/reference/bootstrap_mediation.md)) |
| `SensitivityPlotData` | none: it holds plot data that another package computed; see [its help page](https://data-wise.github.io/medfit/dev/reference/SensitivityPlotData.md) for an example |
| `FIMLMediationData`, `FIMLParallelMediationData`, `FIMLSerialMediationData` | 22 (the simple model; the parallel and serial forms are in [Bounded FIML](https://data-wise.github.io/medfit/dev/articles/model-fiml.md)) |
| `TwoLevelMediationData` | 23 and 26 (an [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md) on a two-level `lavaan` fit or a native `fit_sem(cluster = )` fit, and [`twolevel_statistic()`](https://data-wise.github.io/medfit/dev/reference/twolevel_statistic.md) for its bootstrap; see [Two-level mediation](https://data-wise.github.io/medfit/dev/articles/model-twolevel.md)) |
| `TwoLevelParallelMediationData` | 24 (an [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md) on a two-level `lavaan` fit with two or more mediators, and [`twolevel_statistic()`](https://data-wise.github.io/medfit/dev/reference/twolevel_statistic.md) for its bootstrap; see [Several parallel mediators](https://data-wise.github.io/medfit/dev/articles/model-twolevel.html#several-parallel-mediators)) |
| [`twolevel_equal_indirect()`](https://data-wise.github.io/medfit/dev/reference/twolevel_equal_indirect.md), [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md) at one level | 23 (prose), 26 (the test that the within and between indirect effects of a `fit_sem(cluster = )` fit are equal; see [Two-level mediation](https://data-wise.github.io/medfit/dev/articles/model-twolevel.md)) |

**Next:** Look up one call: [Reference
Card](https://data-wise.github.io/medfit/dev/articles/refcard.md). Pick
a model page:
[Models](https://data-wise.github.io/medfit/dev/articles/models.md)
