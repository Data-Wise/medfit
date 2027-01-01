# Bootstrap Inference

> **At a glance**
>
> **Use this when:** you need an interval for an indirect effect and
> must choose between the parametric, nonparametric and plugin
> methods.  
> **You get:** a `BootstrapResult` with the estimate, a percentile
> interval and the resample draws.  
> **Reading time:** 6 min

> **On this page**
>
> 1.  [Quick start](#quick-start-bootstrap-with-med)
> 2.  [Parametric](#parametric-bootstrap)
> 3.  [Nonparametric](#nonparametric-bootstrap)
> 4.  [Cluster bootstrap](#cluster-bootstrap)
> 5.  [Interpreting results](#interpreting-results)
> 6.  [How many samples?](#how-many-bootstrap-samples)
> 7.  [What the bootstrap covers](#what-the-bootstrap-covers)

## Overview

Bootstrap inference provides confidence intervals for indirect effects
without assuming normality. medfit implements three bootstrap methods:

1.  **Parametric bootstrap**: Sample from parameter distribution (fast,
    assumes normality)
2.  **Nonparametric bootstrap**: Resample data and refit models (robust,
    slower)
3.  **Plugin estimator**: Point estimate only (fastest, no CI)

All methods return a `BootstrapResult` object with consistent structure.

For bounded FIML, the source-fit route is withheld until statistical
admission (it raises `medfit_error_fiml_inference_unavailable`). Once
admitted, it requires explicit named `source_fit` and `effect`, and
explicit `method`. It provides retained-row FIML or joint Gaussian
parameter-draw percentile intervals; the callback and extracted-data
routes remain unavailable. This is narrower than the examples below. Any
required failed or interrupted replicate withholds the whole interval,
and statistical admission remains deferred. See the [sem engine
guide](https://data-wise.github.io/medfit/dev/articles/sem-guide.html#bounded-fiml)
and [Methods and Formulas: the sem
engine](https://data-wise.github.io/medfit/dev/articles/methods-sem.html#fiml-source-intervals).

## Example Data

The examples use the bundled, simulated `mediation_demo` data (see
[`?mediation_demo`](https://data-wise.github.io/medfit/dev/reference/mediation_demo.md)):
a randomized `treatment`, mediators `mediator1` and `mediator2`, an
`outcome`, and two mediator-outcome confounders, `covariate1` and
`covariate2`. Every model below adjusts for both covariates.

``` r
library(medfit)
```


    Attaching package: 'medfit'

    The following object is masked from 'package:stats':

        decompose

``` r
data(mediation_demo)
```

## Quick Start: Bootstrap with med()

The easiest way to get bootstrap confidence intervals:

``` r
# One-line bootstrap mediation
result <- med(
  data = mediation_demo,
  treatment = "treatment",
  mediator = "mediator1",
  outcome = "outcome",
  covariates = c("covariate1", "covariate2"),
  boot = TRUE,
  n_boot = 1000,
  seed = 123
)

# Instant results with CI
quick(result)
```

    NIE = 0.333  [0.212, 0.468] | NDE = 0.206 | PM = 61.8 %

``` r
# The BootstrapResult is attached as an attribute (not an S7 property)
attr(result, "bootstrap")
```

    BootstrapResult object
    ======================

    Method:   parametric
    Estimate:   0.3328
    N bootstrap samples: 1000

    95% Confidence Interval:
      Lower:   0.2117
      Upper:   0.4680

For more control over bootstrap methods, use
[`bootstrap_mediation()`](https://data-wise.github.io/medfit/dev/reference/bootstrap_mediation.md)
directly.

## Why Bootstrap for Mediation?

The sampling distribution of indirect effects (\\a \times b\\) is
typically:

- **Non-normal**: Even when a and b are normal, their product is not
- **Skewed**: Often right-skewed
- **Complex**: No closed-form distribution for general case

Bootstrap methods: - Don’t assume normality - Provide accurate coverage
(closer to nominal 95%) - Handle complex indirect effects (serial
mediation, moderated mediation)

## Parametric Bootstrap

Samples from the estimated parameter distribution:

``` r
# Fit mediation models
fit_m <- lm(mediator1 ~ treatment + covariate1 + covariate2, data = mediation_demo)
fit_y <- lm(outcome ~ treatment + mediator1 + covariate1 + covariate2,
            data = mediation_demo)

# Extract mediation structure
med_data <- extract_mediation(
  fit_m,
  model_y = fit_y,
  treatment = "treatment",
  mediator = "mediator1"
)

# Define statistic function for indirect effect
# Parameter names are prefixed by model: m_treatment (mediator model),
# y_mediator1 and y_treatment (outcome model)
indirect_effect <- function(theta) {
  theta["m_treatment"] * theta["y_mediator1"]
}

# Parametric bootstrap
boot_result <- bootstrap_mediation(
  statistic_fn = indirect_effect,
  method = "parametric",
  mediation_data = med_data,
  n_boot = 1000,
  ci_level = 0.95,
  seed = 123
)

print(boot_result)
```

    BootstrapResult object
    ======================

    Method:   parametric
    Estimate:   0.3328
    N bootstrap samples: 1000

    95% Confidence Interval:
      Lower:   0.2122
      Upper:   0.4624

``` r
summary(boot_result)
```

    Summary of BootstrapResult
    ==========================

    Method:    parametric
    Estimate:  0.3327695
    N bootstrap samples: 1000

    95% Confidence Interval:
      Lower: 0.2121975
      Upper: 0.4623539

    Bootstrap Distribution Summary:
       Min. 1st Qu.  Median    Mean 3rd Qu.    Max.
     0.1342  0.2874  0.3272  0.3311  0.3722  0.5635 

### How It Works

1.  Extract parameter estimates: \\\hat{\theta} = (\hat{a}, \hat{b},
    ...)\\
2.  Extract covariance matrix: \\\hat{\Sigma}\\
3.  For each bootstrap iteration \\i = 1, ..., B\\:
    - Sample \\\theta^\*\_i \sim N(\hat{\theta}, \hat{\Sigma})\\
    - Compute indirect effect: \\IE^\*\_i = a^\*\_i \times b^\*\_i\\
4.  Compute percentile CI from bootstrap distribution

### When to Use

- **Fast**: No model refitting required
- **Appropriate when**: Parameters are approximately normal (large n)
- **Inappropriate when**: Small samples, non-normal parameters

The interval has its nominal level in large samples when:

1.  the estimates are jointly normal;
2.  `@vcov` estimates their covariance, also between the equations;
3.  the effect is a smooth function of the estimates, and its
    delta-method variance is not 0 (for a product of two paths it is 0
    when both paths are 0);
4.  what the draws hold fixed, such as the covariate means, is fixed in
    the effect you want.

A small simulation shows what happens when one fails. Each row is one
design: linear models, a 0/1 treatment, paths of 0.4 unless stated,
covariates and errors with standard deviation 1, and a 95% interval.

| Case | Fails | Coverage |
|----|----|----|
| total indirect effect of two parallel mediators whose errors have a correlation of 0.5 / 0.8 / -0.5, with their covariance left at 0, n = 200 | 2 | 89 to 90% / 88% / 98% |
| natural direct effect *in the population*, with a treatment-by-mediator product (0.5) and a covariate that predicts the mediator very strongly (coefficient 3; with 1: 94%), n = 200 | 4 | 89% |
| indirect effect when both paths are 0, n = 50 to 1,000 | 3 | almost 100% |
| indirect effect with a product (0.3), errors three times as spread in the treated group, model-based standard errors, n = 50 / 200 | 2 | 93% / 94%; 95% with `se_type = "sandwich"` |

For [`lm()`](https://rdrr.io/r/stats/lm.html) and
[`glm()`](https://rdrr.io/r/stats/glm.html) fits of parallel mediators,
`@vcov` now holds this covariance, so the first row describes a stated
zero, a fit where it cannot be computed, and medfit 0.31.0 and earlier.
With the estimated covariance, 95% normal intervals (delta-method
standard errors, not the bootstrap) of the total indirect effect covered
93.7 to 95.6% in another simulation, with error correlations from -0.5
to 0.8 and n from 50 to 400. Where the covariance is 0, use the
nonparametric bootstrap, or
[`fit_sem()`](https://data-wise.github.io/medfit/dev/articles/model-sem-multi.md)
with the covariance of the mediators in the model (`M1 ~~ M2`); without
that line it has the same error. For a population effect, use the
nonparametric bootstrap with a statistic that computes the covariate
means again in each resample.

### Advantages

- Very fast (no refitting)
- Reproducible with seed
- Works with extracted models (no need for original data)

### Disadvantages

- Assumes multivariate normality of parameters
- May underestimate uncertainty in small samples
- Needs an accurate covariance matrix. Center a variable whose values
  are far from 0 compared with their spread (a year, a date) before you
  square or multiply it. Otherwise the interval of an effect that uses
  the intercept or the covariates, such as the natural direct effect
  with a treatment-by-mediator product, can be far too wide. The
  bootstrap warns or stops when it detects this, but it cannot detect
  every case, and the delta-method standard error can be wrong as well;
  see
  [Troubleshooting](https://data-wise.github.io/medfit/dev/articles/guide-troubleshooting.html#bootstrap-and-intervals)

## Nonparametric Bootstrap

Resamples data and refits models:

``` r
# Statistic function that refits models on resampled data
statistic_fn_refit <- function(boot_data) {
  # Fit models on bootstrap sample
  fit_m <- lm(mediator1 ~ treatment + covariate1 + covariate2,
              data = boot_data)
  fit_y <- lm(outcome ~ treatment + mediator1 + covariate1 + covariate2,
              data = boot_data)

  # Extract and compute indirect effect
  med_boot <- extract_mediation(fit_m, model_y = fit_y,
                                treatment = "treatment", mediator = "mediator1")
  med_boot@a_path * med_boot@b_path
}

# Nonparametric bootstrap (requires original data)
boot_np <- bootstrap_mediation(
  statistic_fn = statistic_fn_refit,
  method = "nonparametric",
  data = mediation_demo,
  n_boot = 1000,
  ci_level = 0.95,
  seed = 123,
  parallel = TRUE,
  ncores = 2L
)

print(boot_np)
```

    BootstrapResult object
    ======================

    Method:   nonparametric
    Estimate:   0.3328
    N bootstrap samples: 1000

    95% Confidence Interval:
      Lower:   0.2083
      Upper:   0.4748

### How It Works

1.  For each bootstrap iteration \\i = 1, ..., B\\:
    - Resample data with replacement: \\D^\*\_i\\
    - Refit mediator model on \\D^\*\_i\\
    - Refit outcome model on \\D^\*\_i\\
    - Extract paths: \\a^\*\_i\\, \\b^\*\_i\\
    - Compute indirect effect: \\IE^\*\_i = a^\*\_i \times b^\*\_i\\
2.  Compute percentile CI from bootstrap distribution

### When to Use

- **Robust**: Makes no parametric assumptions
- **Appropriate when**: Small samples, non-normal data, GLMs
- **Gold standard**: Most widely accepted method

### Advantages

- No distributional assumptions
- Robust to outliers
- Captures full sampling variability

### Disadvantages

- Computationally intensive (refits models B times)
- Requires original data
- Can be slow for complex models

### Parallel Processing

Speed up with parallel processing:

``` r
# Use two workers for this reproducible example
ncores <- 2L

# Run in parallel
boot_np_par <- bootstrap_mediation(
  statistic_fn = statistic_fn_refit,
  method = "nonparametric",
  data = mediation_demo,
  n_boot = 5000,
  parallel = TRUE,
  ncores = ncores,
  seed = 123
)
```

## Cluster Bootstrap

When the treatment is assigned to whole clusters, resample the clusters,
not the rows. Pass `cluster =` with `method = "nonparametric"`: each
draw takes clusters with replacement and gives every drawn cluster a
fresh id before `statistic_fn` sees the data, so a cluster drawn twice
is refit as two clusters, not one larger one. A refit that is singular
or warns about convergence counts as a failure: it is excluded, and the
number of failures is added to the warning.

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

nie_of <- function(d) {
  fit <- fit_mediation(
    Y ~ X + M, M ~ X, data = d, treatment = "X", mediator = "M",
    engine = "lmer", cluster = "school"
  )
  unname(nie(fit))
}

boot_cl <- bootstrap_mediation(
  nie_of, method = "nonparametric", data = cdat, cluster = "school",
  n_boot = 200, ci_level = 0.95, seed = 123
)
```

    Warning: 3 bootstrap samples failed and were excluded (3 of them singular or
    non-convergent refits; 3 of 200 replicates, 2%)

``` r
boot_cl
```

    BootstrapResult object
    ======================

    Method:   nonparametric
    Estimate:   0.2093
    N bootstrap samples: 197

    95% Confidence Interval:
      Lower:  -0.0038
      Upper:   0.5241

The warning, when it appears, reports how many draws were dropped as
singular or non-convergent refits (a cluster-level random intercept can
collapse to zero in a resample); the interval uses the remaining draws,
and `N bootstrap samples` in the print shows how many that is.

Resampling members within their clusters instead (leaving out
`cluster =`) breaks the dependence the mixed model is built on. The
published evidence for resampling whole clusters is for treatment
varying within clusters with 30 or more clusters; it is not established
for this design or for fewer clusters (see [Methods and
Formulas](https://data-wise.github.io/medfit/dev/articles/methods.md)).

## Plugin Estimator

Point estimate only, no confidence interval:

``` r
# Plugin estimator (fastest)
plugin_result <- bootstrap_mediation(
  statistic_fn = indirect_effect,
  method = "plugin",
  mediation_data = med_data
)

print(plugin_result)
```

    BootstrapResult object
    ======================

    Method:   plugin
    Estimate:   0.3328

    (No confidence interval for plugin method)

### When to Use

- Quick checks
- Point estimates for simulation studies
- When CI is not needed

### How It Works

Simply computes \\\hat{a} \times \hat{b}\\ from the fitted model. No
resampling.

## Interpreting Results

### Bootstrap Distribution

The bootstrap distribution shows the sampling variability:

``` r
# Access bootstrap estimates (parametric bootstrap from above)
boot_estimates <- boot_result@boot_estimates

# Histogram
hist(
  boot_estimates,
  breaks = 50,
  main = "Bootstrap Distribution of Indirect Effect",
  xlab = "Indirect Effect (a * b)"
)

# Add percentile CI
abline(v = boot_result@ci_lower, col = "red", lwd = 2)
abline(v = boot_result@ci_upper, col = "red", lwd = 2)
abline(v = boot_result@estimate, col = "blue", lwd = 2)
```

![Histogram of the bootstrap indirect effects, with lines at the
estimate and the interval
ends.](bootstrap_files/figure-html/distribution-1.png)

``` r
# Check for normality
qqnorm(boot_estimates)
qqline(boot_estimates)
```

![Normal quantile-quantile plot of the same bootstrap
estimates.](bootstrap_files/figure-html/distribution-2.png)

### Confidence Interval

The percentile bootstrap CI is computed as:

- Lower bound: 2.5th percentile (for 95% CI)
- Upper bound: 97.5th percentile (for 95% CI)

``` r
# 95% CI
c(boot_result@ci_lower, boot_result@ci_upper)
```

    [1] 0.2121975 0.4623539

``` r
# Change confidence level
boot_90 <- bootstrap_mediation(
  statistic_fn = indirect_effect,
  method = "parametric",
  mediation_data = med_data,
  n_boot = 1000,
  ci_level = 0.90,
  seed = 123
)
c(boot_90@ci_lower, boot_90@ci_upper) # Narrower
```

    [1] 0.2290436 0.4368061

### Statistical Significance

If the confidence interval excludes zero, the indirect effect is
statistically significant:

``` r
# Check if CI excludes zero
if (boot_result@ci_lower > 0 || boot_result@ci_upper < 0) {
  print("Indirect effect is statistically significant")
} else {
  print("Indirect effect is not statistically significant")
}
```

    [1] "Indirect effect is statistically significant"

### Reading the bootstrap diagnostics

Two warnings say that the interval rests on less than you asked for.
Since 0.24.0 the first gained its class and the failed share, and the
second is new; the interval itself is the same with or without them.

**Failed replicates.** A refit can fail on a resample, for example when
a resample has no treated units. The replicate is dropped, and the
warning `bootstrap samples failed and were excluded` (class
`medfit_warning_bootstrap_failed`) gives the share of the requested
replicates, such as `(10 of 100 replicates, 10%)`. A cluster bootstrap
adds how many of them were singular or non-convergent refits. A small
share does no harm. A large share, or one that depends on the data (many
failures when a group is small), means the interval describes only the
resamples that survived, so check the statistic and the model. With
fewer than 10 valid replicates the call stops.

**Too few valid replicates for the level.** The percentile endpoints sit
at the tail probabilities \\p = (1 - \text{level})/2\\ and \\1 - p\\.
With \\R\\ non-missing replicates an endpoint rests on interior
replicates only when \\1 \< (R + 1)\\p \< R\\, the rule of
`boot::norm.inter()`. The interval is always the type-7 quantile of the
replicates; when the rule fails, that quantile is computed from the one
or two most extreme replicates. A 95% interval needs at least 40 valid
replicates and a 99% interval 200. When the rule fails,
[`bootstrap_mediation()`](https://data-wise.github.io/medfit/dev/reference/bootstrap_mediation.md)
warns with class `medfit_warning_bootstrap_extreme_endpoints`:

``` r
res <- withCallingHandlers(
  bootstrap_mediation(function(d) mean(d$mediator1), method = "nonparametric",
                      data = mediation_demo, n_boot = 30, seed = 3),
  medfit_warning_bootstrap_extreme_endpoints = function(w) {
    message(conditionMessage(w))
    invokeRestart("muffleWarning")
  }
)
```

    A 95% interval from 30 valid bootstrap replicates has endpoints that rest on the most extreme replicates; use a larger n_boot or a lower ci_level

``` r
# The two endpoint ranks for R = 30 and 95%: the first is below 1 and the second above R = 30
(30 + 1) * c(0.025, 0.975)
```

    [1]  0.775 30.225

The fix is a larger `n_boot` or a lower `ci_level`. Failed replicates
count against the requirement, because only the valid ones are used.
[`confint()`](https://rdrr.io/r/stats/confint.html) of a
`BootstrapResult` raises the same warning when you ask for a level other
than the stored one and the stored replicates cannot support it; the
stored interval is returned without a new warning.

## Serial Mediation Bootstrap

For serial mediation (treatment -\> mediator1 -\> mediator2 -\>
outcome), the indirect effect is the product of the chain’s paths, \\a
\times d \times b\\. The parametric and plugin methods accept a
`SerialMediationData` object (and `ParallelMediationData`,
`InteractionMediationData`, `JointMediationData`,
`ClusterMediationData`, `TwoLevelMediationData` or
`TwoLevelParallelMediationData`; for the two-level classes
[`twolevel_statistic()`](https://data-wise.github.io/medfit/dev/reference/twolevel_statistic.md)
builds the callback, see [two-level
mediation](https://data-wise.github.io/medfit/dev/articles/model-twolevel.md))
as well as `MediationData`. `statistic_fn` receives the named
`@estimates` vector, which carries the chain’s path aliases `a`, `d1`,
`b`, and `c_prime`:

``` r
# Fit the chain: each model adjusts for the covariates and every upstream
# variable, so the outcome model includes mediator1 as well as mediator2
fit_serial <- function(d) {
  extract_mediation(
    lm(mediator1 ~ treatment + covariate1 + covariate2, data = d),
    model_y = lm(outcome ~ treatment + mediator1 + mediator2 +
                   covariate1 + covariate2, data = d),
    treatment = "treatment",
    mediator = c("mediator1", "mediator2"),
    mediator_models = list(
      lm(mediator2 ~ treatment + mediator1 + covariate1 + covariate2, data = d)
    )
  )
}
serial_med <- fit_serial(mediation_demo)

# Point estimate of the serial indirect effect (a * d * b)
serial_med@a_path * serial_med@d_path * serial_med@b_path
```

    [1] 0.07545039

``` r
# Parametric bootstrap: draw the chain's paths from N(estimates, vcov)
boot_serial_param <- bootstrap_mediation(
  statistic_fn = function(theta) unname(theta["a"] * theta["d1"] * theta["b"]),
  method = "parametric",
  mediation_data = serial_med,
  n_boot = 1000,
  seed = 123
)

print(boot_serial_param)
```

    BootstrapResult object
    ======================

    Method:   parametric
    Estimate:   0.0755
    N bootstrap samples: 1000

    95% Confidence Interval:
      Lower:   0.0402
      Upper:   0.1215

The lm chain above estimates each equation separately, so its covariance
matrix sets the covariances between equations to zero (see the Model
Extraction article). To avoid that assumption, bootstrap
nonparametrically by resampling the data and refitting all three models:

``` r
boot_serial <- bootstrap_mediation(
  statistic_fn = function(boot_data) {
    s <- fit_serial(boot_data)
    s@a_path * s@d_path * s@b_path
  },
  method = "nonparametric",
  data = mediation_demo,
  n_boot = 1000,
  ci_level = 0.95,
  seed = 123
)

print(boot_serial)
```

    BootstrapResult object
    ======================

    Method:   nonparametric
    Estimate:   0.0755
    N bootstrap samples: 1000

    95% Confidence Interval:
      Lower:   0.0383
      Upper:   0.1187

## Reproducibility

Set a seed for reproducible results. The same seed gives the same
results with a sequential run and any `ncores`. The parametric,
nonparametric and cluster methods draw every parameter vector or
resample in the parent process, and each task then runs under a seed
that is also drawn in the parent (the plugin method has no tasks), so a
`statistic_fn` that draws its own random numbers (a random start, a
simulated quantity) sees the same stream whatever the number of workers.
Only last-digit differences from threaded numerical libraries can
remain.

``` r
# A statistic that draws: the same seed gives the same replicates for any ncores
noisy <- function(d) mean(d$mediator1) + stats::rnorm(1, sd = 0.01)
run_seq <- bootstrap_mediation(noisy, method = "nonparametric",
                               data = mediation_demo, n_boot = 50, seed = 5)
run_par <- bootstrap_mediation(noisy, method = "nonparametric",
                               data = mediation_demo, n_boot = 50, seed = 5,
                               parallel = TRUE, ncores = 2)
identical(run_seq@boot_estimates, run_par@boot_estimates)
```

    [1] TRUE

> **Changed in 0.24.0**
>
> Before 0.24.0 a statistic that drew random numbers was outside the
> `ncores` guarantee: its replicates could differ with the number of
> workers. A seeded run of such a statistic now gives different
> replicates from 0.23.x, sequential runs included. A statistic that
> does not draw kept its replicates exactly in 0.24.0; since 0.30.0
> every seeded `method = "parametric"` result moves within simulation
> error. The parametric, nonparametric and cluster methods also draw one
> seed per task in the parent, and each task restores your random number
> state when it ends, so a statistic’s own draws no longer reach it. The
> state after the call therefore differs from 0.23.x for every
> statistic, and a second call without `seed =` gives different results
> than before. `method = "plugin"` draws nothing and is unchanged. See
> the [upgrade
> guide](https://data-wise.github.io/medfit/dev/articles/guide-changes.md).

A seeded run is repeatable, and a different seed gives different draws:

``` r
# Same seed = same results
boot1 <- bootstrap_mediation(
  statistic_fn = indirect_effect,
  method = "parametric",
  mediation_data = med_data,
  n_boot = 1000,
  seed = 123
)
boot2 <- bootstrap_mediation(
  statistic_fn = indirect_effect,
  method = "parametric",
  mediation_data = med_data,
  n_boot = 1000,
  seed = 123
)

# Identical results
identical(boot1@boot_estimates, boot2@boot_estimates)
```

    [1] TRUE

``` r
# Different seed = different results
boot3 <- bootstrap_mediation(
  statistic_fn = indirect_effect,
  method = "parametric",
  mediation_data = med_data,
  n_boot = 1000,
  seed = 456
)
identical(boot1@boot_estimates, boot3@boot_estimates)
```

    [1] FALSE

## How Many Bootstrap Samples?

General guidelines:

- **Exploratory**: 1000 samples (fast)
- **Publication**: 5000+ samples (stable CI)
- **High stakes**: 10,000+ samples (very stable)

Check stability by varying `n_boot`:

``` r
# Compare different n_boot
boot_1k <- bootstrap_mediation(
  statistic_fn = indirect_effect,
  method = "parametric",
  mediation_data = med_data,
  n_boot = 1000,
  seed = 123
)
boot_5k <- bootstrap_mediation(
  statistic_fn = indirect_effect,
  method = "parametric",
  mediation_data = med_data,
  n_boot = 5000,
  seed = 123
)
boot_10k <- bootstrap_mediation(
  statistic_fn = indirect_effect,
  method = "parametric",
  mediation_data = med_data,
  n_boot = 10000,
  seed = 123
)

# Compare CIs
rbind(
  "1K" = c(boot_1k@ci_lower, boot_1k@ci_upper),
  "5K" = c(boot_5k@ci_lower, boot_5k@ci_upper),
  "10K" = c(boot_10k@ci_lower, boot_10k@ci_upper)
)
```

             [,1]      [,2]
    1K  0.2121975 0.4623539
    5K  0.2106257 0.4645371
    10K 0.2124876 0.4640904

If CIs are similar, n_boot is sufficient.

## Alternative CI Methods

medfit currently uses **percentile bootstrap** (simplest, most common).

Future versions may add:

- **BCa (bias-corrected and accelerated)**: Adjusts for bias and
  skewness
- **Studentized bootstrap**: Better coverage in some cases
- **Bayesian bootstrap**: Posterior intervals

## Comparison with Delta Method

The delta method provides asymptotic SE for indirect effects:

`confint(parm = "effects")` computes it over the full `@vcov` (for this
model `Cov(a, b)` is exactly zero, as the outcome equation contains
every regressor of the mediator equation):

``` r
# Delta-method 95% CI for the NIE (assumes normality; warns about it)
ci_delta <- confint(med_data, parm = "effects")["nie", ]
```

    Warning: Normal approximation for NIE may be inaccurate. Consider
    bootstrap_mediation() for robust inference.

``` r
# Compare with bootstrap
ci_boot <- c(boot_result@ci_lower, boot_result@ci_upper)

rbind(delta = ci_delta, bootstrap = ci_boot)
```

                  2.5 %    97.5 %
    delta     0.2063564 0.4591826
    bootstrap 0.2121975 0.4623539

Bootstrap is generally preferred because it: - Doesn’t assume normality
of indirect effect - Handles skewness correctly - Provides better
coverage

## Best Practices

1.  **Choose method appropriately**:

    - Parametric: Large samples, normal data
    - Nonparametric: Small samples, non-normal data, GLMs
    - Plugin: Quick checks only

2.  **Set seed**: Always set seed for reproducibility

3.  **Use enough bootstraps**: At least 1000, preferably 5000+

4.  **Check convergence**: Ensure models converged on bootstrap samples,
    and read the warnings: a failed-replicate share or a “rest on the
    most extreme replicates” message means the interval needs a larger
    `n_boot` or a look at the statistic (see [Reading the bootstrap
    diagnostics](#reading-the-bootstrap-diagnostics))

5.  **Visualize distribution**: Plot histogram and Q-Q plot

6.  **Use parallel processing**: For nonparametric with large B

## Next Steps

- See
  [introduction](https://data-wise.github.io/medfit/dev/articles/introduction.md)
  for S7 class details
- Learn about [model
  extraction](https://data-wise.github.io/medfit/dev/articles/extraction.md)
- Check reference documentation for
  [`bootstrap_mediation()`](https://data-wise.github.io/medfit/dev/reference/bootstrap_mediation.md)

## Working with Bootstrap Results

### Tidyverse Integration

``` r
library(generics)
```


    Attaching package: 'generics'

    The following objects are masked from 'package:base':

        as.difftime, as.factor, as.ordered, intersect, is.element, setdiff,
        setequal, union

``` r
# Convert to tibble
tidy(boot_result)
```

    # A tibble: 1 × 5
      term     estimate std_error conf_low conf_high
      <chr>       <dbl>     <dbl>    <dbl>     <dbl>
    1 estimate    0.333    0.0637    0.212     0.462

``` r
# One-row summary
glance(boot_result)
```

    # A tibble: 1 × 4
      estimate ci_level method     n_boot
         <dbl>    <dbl> <chr>       <int>
    1    0.333     0.95 parametric   1000

### Accessing Results Directly

[`coef()`](https://rdrr.io/r/stats/coef.html) and
[`confint()`](https://rdrr.io/r/stats/confint.html) work on a
`BootstrapResult`, and its properties can be read directly:

``` r
# Point estimate
coef(boot_result)
```

     estimate
    0.3327695 

``` r
boot_result@estimate
```

    m_treatment
      0.3327695 

``` r
# Stored percentile interval
confint(boot_result)
```

                 2.5 %    97.5 %
    estimate 0.2121975 0.4623539

``` r
c(lower = boot_result@ci_lower, upper = boot_result@ci_upper)
```

        lower     upper
    0.2121975 0.4623539 

``` r
# A different level is recomputed from the stored bootstrap draws
confint(boot_result, level = 0.90)
```

                   5 %      95 %
    estimate 0.2290436 0.4368061

Computing a level other than the stored one warns (class
`medfit_warning_bootstrap_extreme_endpoints`) when the stored replicates
cannot support the level, for example a 99% interval from fewer than 200
valid replicates; see [Reading the bootstrap
diagnostics](#reading-the-bootstrap-diagnostics).

## What the bootstrap covers

- The `BootstrapResult` class with direct property access (`@estimate`,
  `@ci_lower`, `@ci_upper`).
- Parametric, nonparametric and plugin methods, with seed-based
  reproducibility and parallel processing.
- Cluster resampling for nonparametric bootstrap (`cluster =`, see the
  [Cookbook](https://data-wise.github.io/medfit/dev/articles/cookbook.md)).
- Integration with
  [`med()`](https://data-wise.github.io/medfit/dev/reference/med.md)
  through `boot = TRUE`.
- Tidyverse methods (`tidy()`, `glance()`) and base R methods
  ([`coef()`](https://rdrr.io/r/stats/coef.html),
  [`confint()`](https://rdrr.io/r/stats/confint.html)).
- Serial, parallel, interaction, joint, cluster and two-level data in
  the parametric and plugin methods.
- Percentile intervals only; BCa intervals are not implemented.

See `NEWS.md` for updates.

**Next:** Choose between the intervals: [Which interval should I
use?](https://data-wise.github.io/medfit/dev/articles/guide-intervals.md)
