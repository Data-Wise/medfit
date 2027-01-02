# Fit a Structural Equation Model by Maximum Likelihood

Fits a model written in lavaan-style syntax to raw data with the sem
engine, medfit's own maximum-likelihood SEM fitter, and returns a
[SEMFit](https://data-wise.github.io/medfit/dev/reference/SEMFit.md)
object. The engine handles observed and latent variables, user labels,
fixed values, starts and bounds, equality and inequality constraints
(`==`, `<`, `>`, linear or nonlinear), and defined parameters (`:=`)
with delta-method standard errors.

## Usage

``` r
fit_sem(
  model,
  data,
  information = c("observed", "expected"),
  n_starts = NULL,
  control = list(),
  weights = NULL,
  se_type = c("model", "sandwich"),
  meanstructure = TRUE,
  fixed_x = TRUE,
  sampling_weights = lifecycle::deprecated(),
  missing = c("listwise", "fiml"),
  cluster = NULL,
  estimator = c("ML", "MLR", "MLF", "MLM", "MLMV", "MLMVS")
)
```

## Arguments

- model:

  Character: model syntax. Lines may use `~` (regression), `=~` (latent
  variable), `~~` (variance or covariance), `label*variable` modifiers,
  [`start()`](https://rdrr.io/r/stats/start.html), `lower()` and
  `upper()`, and the constraint operators `==`, `<`, `>` and `:=`. An
  intercept is written `y ~ 1` (alone or with other terms, as in
  `y ~ 1 + x`) and turns on the mean structure. A product of two
  observed variables is written `x:m` on the right side of a regression
  (canonical name `m:x`);
  [`?"medfit-syntax"`](https://data-wise.github.io/medfit/dev/reference/medfit-syntax.md)
  lists the supported class and each limit.

- data:

  A data frame with the model's observed variables. Numeric columns are
  used as is; a factor, character or logical column named on a
  regression's right side is expanded to 0/1 dummies
  ([`?"medfit-syntax"`](https://data-wise.github.io/medfit/dev/reference/medfit-syntax.md)
  lists the rules and limits). Rows with missing values in those columns
  are dropped once (listwise deletion) and counted in `n_dropped` under
  the default `missing = "listwise"`. Bounded `missing = "fiml"` accepts
  numeric model columns only, retains rows with any observed model
  variable, and drops only all-empty model rows; extra columns do not
  select rows.

- information:

  Character: `"observed"` (default) or `"expected"` information for the
  standard errors. `"expected"` is an error for a model with a product
  term that has an endogenous factor (the product is a function of
  another variable, so the expected information gives wrong standard
  errors); use the default with `se_type = "sandwich"`. Bounded FIML
  supports only `"observed"`.

- n_starts:

  Positive integer or `NULL`: number of optimizer starts tried before
  the fit is declared failed (`NULL` uses 5). Retries use perturbed
  starts drawn under a fixed seed and never change the caller's random
  number stream; with 3 or more starts the last attempt is the model's
  own moment-based start, so a start in a bad basin does not end the
  fit. With a nonlinear constraint, which can leave several local
  optima, every start is tried and the best accepted one is kept (a
  warning says when the accepted starts disagree); otherwise the first
  accepted start is used. A supported nonzero-product equality searches
  both sign branches independently, with `n_starts` starts per nonempty
  branch; aggregate diagnostics report the actual attempts, not the
  number of branches. For FIML, only `NULL` or `3` is supported: three
  starts per solver, with refinements counted separately.

- control:

  A
  [`sem_control()`](https://data-wise.github.io/medfit/dev/reference/sem_control.md)
  object, or a plain list of options passed to the optimizer (`nloptr`),
  the same as `sem_control(nloptr = <list>)`. An `n_starts` given both
  here (in
  [`sem_control()`](https://data-wise.github.io/medfit/dev/reference/sem_control.md))
  and as the argument must agree. FIML requires `optimizer = "auto"`, an
  empty `nloptr` list (or the empty plain list) and `n_starts` `NULL` or
  3, under its initial validated numerical protocol. The resolved
  protocol is recorded in `fit@diagnostics$protocol`.

- weights:

  Optional numeric vector of non-negative case weights, one per row of
  `data` (`NULL`, the default, fits unweighted). The fit is weighted
  maximum likelihood on the weighted mean and covariance; the scale of
  the weights does not matter. Rows dropped for missing values drop
  their weights with them. Use with `se_type = "sandwich"`. FIML rejects
  every non-NULL weight vector.

- se_type:

  Character: `"model"` (default) takes the covariance of the estimates
  from the inverse information; `"sandwich"` uses the robust sandwich
  covariance \\A^{-1} B A^{-1}\\ with casewise scores (HC0-type: it
  equals `sandwich::vcovHC(type = "HC0")` per equation and lavaan's
  robust standard errors with `sampling.weights`, and is smaller than
  the HC3 default of the glm route by a factor that shrinks like
  \\1/n\\). Model-based standard errors are not valid under weights. In
  a two-level model (`cluster`) `"sandwich"` is the cluster-robust
  sandwich: per-cluster scores, \\B = \sum_j s_j s_j'\\ with no
  small-sample factor (CR0), the observed information as \\A\\,
  projected under active linear constraints; it matches lavaan's
  `se = "robust.huber.white"` for the same two-level model.

- meanstructure:

  Logical or `NULL`. `TRUE` (default) fits a mean structure; `NULL` fits
  one only when the model writes an intercept (`y ~ 1`, free or fixed);
  `FALSE` fits covariances only and errors if an intercept is written.
  With a mean structure every observed variable whose intercept is not
  written has a free one, so a model with only free intercepts has the
  same estimates and standard errors as the covariance-only fit. A
  latent variable's mean is fixed at 0. A model with a product term
  (`y ~ x + m + x:m`) always fits the mean structure (it needs the
  mediator intercept for the four-way decomposition), so with a product
  `meanstructure = FALSE` is an error. An explicit `NULL` or `FALSE` is
  kept as given for listwise fits. FIML requires `TRUE`.

- fixed_x:

  `TRUE` (default), `FALSE`, or a character vector of exogenous observed
  variable names. The selected variables (`TRUE`: every exogenous
  observed variable, product columns included) have their mean (with a
  mean structure), variance and the exogenous covariances the model
  contains fixed at the sample moments of the estimation sample
  (weighted when `weights` are given) and removed from estimation, as
  lavaan does with `fixed.x = TRUE`. The structural estimates, their
  standard errors, the degrees of freedom and the chi-square do not
  change; the parameter count and the log likelihood do: the log
  likelihood (and so AIC and BIC) is conditional on the fixed variables,
  and `glance()$fixed_x` lists them. Models whose `fixed_x` sets or data
  differ cannot be compared with
  [`stats::anova()`](https://rdrr.io/r/stats/anova.html),
  [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md),
  [`AIC()`](https://rdrr.io/r/stats/AIC.html) or
  [`BIC()`](https://rdrr.io/r/stats/AIC.html). A (co)variance or
  intercept statement on a selected variable is an error (lavaan would
  silently keep it free). The fixed rows stay in the parameter table
  (`fixed_x` column, no standard error) but not in
  [`coef()`](https://rdrr.io/r/stats/coef.html) or
  [`vcov()`](https://rdrr.io/r/stats/vcov.html). Left unset it resolves
  to an explicit subset: every exogenous observed variable (product and
  factor-dummy columns included) except those a `~~` or `~1` statement
  names, which are left free with a message of class
  `medfit_message_fixed_x_lenient` (an explicit `TRUE` errors there
  instead; an explicit `FALSE` is kept). `glance()$fixed_x` names the
  set the fit used.

- sampling_weights:

  **\[deprecated\]** Renamed `weights`, the name
  [`fit_mediation()`](https://data-wise.github.io/medfit/dev/reference/fit_mediation.md)
  uses; the old name still works with a warning.

- missing:

  Exact missing-data method: `listwise` (default) or bounded Gaussian
  `fiml` (no abbreviations). FIML requires explicit `fixed_x = FALSE`;
  see the Bounded FIML section. The argument is appended to preserve
  existing positional calls.

- cluster:

  **Experimental.** `NULL` (default) or a string: the name of the
  cluster column of `data`, for a two-level model written with `level:`
  blocks (`level: 1` or `level: within`; `level: 2`, `level: between` or
  the cluster variable's name). Two-level only: `cluster` without
  `level:` blocks, and `level:` blocks without `cluster`, are errors
  (`medfit_error_twolevel_cluster`, which also covers more than two
  levels, fewer than two clusters and a missing or incomplete cluster
  column); misordered `level:` blocks are
  `medfit_error_twolevel_syntax`; a within variable constant in every
  cluster, or a cluster-level variable in a `level: 1` row, is
  `medfit_error_twolevel_varset`. A model that passes the two-level
  checks is fitted by maximum likelihood (experimental); an inadmissible
  solution (a negative variance or an implied covariance that is not a
  covariance matrix, at either level; a level-2 variance fixed at 0 is
  allowed) stops with `medfit_error_twolevel_inadmissible`, which keeps
  the fit and its outcome ledger.
  [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  on a native two-level fit returns a `TwoLevelMediationData` for one
  mediator and a `TwoLevelParallelMediationData` for two or more
  (`@source` is `"native"`), with the warnings of the lavaan two-level
  adapter.
  [`glance()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  adds `n_clusters`, `cluster_size_min` and `cluster_size_max` (counted
  after listwise deletion); its `chisq` and `p_value` are `NA` with a
  note, because the engine fits no saturated two-level model. See the
  "Two-level models" section of
  [medfit-syntax](https://data-wise.github.io/medfit/dev/reference/medfit-syntax.md).
  Unset `fixed_x` means `FALSE` on this route; an explicit
  `fixed_x = TRUE`, `meanstructure = FALSE`, `weights`,
  `missing = "fiml"`, `information = "expected"`, latent variables,
  product terms and nonlinear constraints are refused with classed
  errors (`medfit_error_twolevel_*`), as are
  [`compare_lr()`](https://data-wise.github.io/medfit/dev/reference/compare_lr.md)
  and [`anova()`](https://rdrr.io/r/stats/anova.html),
  [`AIC()`](https://rdrr.io/r/stats/AIC.html) or
  [`BIC()`](https://rdrr.io/r/stats/AIC.html) of such a fit mixed with a
  single-level fit (`medfit_error_twolevel_unsupported`; two two-level
  fits are compared); the one nonlinear row admitted is the equality of
  the within and between indirect effects (`a_w*b_w == a_b*b_b`, the
  null of
  [`twolevel_equal_indirect()`](https://data-wise.github.io/medfit/dev/reference/twolevel_equal_indirect.md)).
  `se_type = "sandwich"` gives the cluster-robust sandwich (see
  `se_type`), and
  [`glance()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  then reports `se_type`. Appended last to preserve positional calls.

- estimator:

  One of `"ML"` (the default), `"MLR"`, `"MLF"`, `"MLM"`, `"MLMV"` and
  `"MLMVS"`, the maximum-likelihood family of lavaan. Every value keeps
  the ML estimates (identical to `"ML"` to the last bit) and the
  unscaled `chisq`, `df`, `p_value`, `logLik`, `AIC` and `BIC`; the
  values differ in the standard errors and in the test columns
  [`glance()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  adds. [`anova()`](https://rdrr.io/r/stats/anova.html) and
  [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
  on an `"MLR"`, `"MLM"`, `"MLMV"` or `"MLMVS"` fit use the plain
  chi-square, not a scaled difference test (lavaan's `lavTestLRT()`
  scales the difference for these estimators).

  - `"MLR"`: unless `se_type` is given, the sandwich standard errors;
    [`glance()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
    adds `chisq_scaled`, `scaling_factor` and `p_value_scaled`, the
    Yuan-Bentler scaled chi-square that lavaan reports for
    `estimator = "MLR"` (`test = "yuan.bentler.mplus"`: the ML
    chi-square divided by the scaling factor, from the casewise scores
    of the model and of the saturated mean and covariance model).

  - `"MLF"`: the standard errors come from the first-order information
    (the inverse of the cross product of the casewise model scores), as
    lavaan's `estimator = "MLF"` (`se = "standard"`,
    `information = "first.order"`). No scaled statistic.
    [`summary()`](https://rdrr.io/r/base/summary.html) and
    [`print()`](https://rdrr.io/r/base/print.html) show
    `Information: first-order` (so does the `information` element of the
    summary; the S7 slot `@information` stays `"observed"`, see
    [SEMFit](https://data-wise.github.io/medfit/dev/reference/SEMFit.md)).
    With `fixed_x = FALSE` and a 0/1 exogenous variable, with the mean
    structure (the default), the first-order information is singular
    (the variable's mean and variance scores are collinear): the
    standard errors are `NA` with a singular-information warning, as in
    lavaan 0.7-3. Use `fixed_x = TRUE` (the default),
    `meanstructure = FALSE` or `estimator = "MLR"`.

  - `"MLM"`: lavaan's `estimator = "MLM"` (`se = "robust.sem"`,
    `test = "satorra.bentler"`, expected information). The standard
    errors are \\(D'WD)^{-1} D'W \Gamma W D (D'WD)^{-1} / n\\ with the
    sample fourth-moment matrix \\\Gamma\\, and
    [`glance()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
    adds `chisq_scaled`, `scaling_factor` and `p_value_scaled`: the ML
    chi-square divided by the factor, `df` unchanged.

  - `"MLMV"`: lavaan's `estimator = "MLMV"` (`se = "robust.sem"`,
    `test = "scaled.shifted"`, expected information). The standard
    errors are those of `"MLM"`;
    [`glance()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
    adds `chisq_scaled`, `scaling_factor`, `p_value_scaled` and
    `shift_parameter`. The statistic is \\aT + b\\ on the unchanged
    `df`, with \\a = \sqrt{df / tr((U\Gamma)^2)}\\ and \\b = df - a\\
    tr(U\Gamma)\\; `scaling_factor` is `1 / a` and `shift_parameter` is
    `b`, as lavaan reports them. With one degree of freedom and a
    defined test (see below) it equals the `"MLM"` statistic (`b = 0`).

  - `"MLMVS"`: lavaan's `estimator = "MLMVS"` (`se = "robust.sem"`,
    `test = "mean.var.adjusted"`, expected information), the
    mean-and-variance adjusted test with Satterthwaite degrees of
    freedom. The standard errors are those of `"MLM"`;
    [`glance()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
    adds `chisq_scaled`, `scaling_factor`, `p_value_scaled` and
    `df_scaled`. With \\t_1 = tr(U\Gamma)\\ and \\t_2 =
    tr((U\Gamma)^2)\\, the scaled degrees of freedom are \\df^\* = t_1^2
    / t_2\\ (fractional, `df_scaled`), the factor is \\t_1 / df^\*\\ and
    the statistic is the ML chi-square divided by it, referred to a
    chi-square with \\df^\*\\ degrees of freedom (`p_value_scaled`);
    `df` stays the integer degrees of freedom. With one degree of
    freedom and a defined test (see below) it equals the `"MLM"` and
    `"MLMV"` statistic (`df_scaled = 1`).

  The scaled statistic of `"MLM"`, `"MLMV"` and `"MLMVS"` is not defined
  when the fourth-moment variance of the restricted moments is
  numerically zero, as when the only restriction is on the variance of a
  balanced binary predictor: \\tr(U\Gamma)\\ is then at most `1e-10`
  times \\tr(W\Gamma)\\, the trace of the product before projection
  (roundoff leaves about `1e-16` of it), or a second trace is not valid,
  or the effective df \\tr(U\Gamma)^2 / tr((U\Gamma)^2)\\ lies more than
  `1e-8` outside its possible range, from 1 to `df`. `chisq_scaled`,
  `scaling_factor` and `p_value_scaled` (and `df_scaled` for `"MLMVS"`,
  `shift_parameter` for `"MLMV"`) are then `NA`, with one classed
  warning `medfit_warning_mlfamily_degenerate` (parent class
  `medfit_warning_mlfamily`) per fit that names the check that fired;
  the plain `chisq`, `df` and `p_value`, the estimates and the standard
  errors are unchanged. lavaan 0.7-3 returns `NA`, `NaN`, a very large
  or infinite value, or fails there.

  Above the `1e-10` cutoff the roundoff in \\tr(U\Gamma)\\ (about
  `1e-16` of \\tr(W\Gamma)\\) still shows: when the fourth-moment
  variance behind an exogenous moment is tiny (the ratio
  \\tr(U\Gamma)/tr(W\Gamma)\\ below about `1e-6`; for example a nearly
  balanced binary exogenous variable whose variance is fixed with
  `x ~~ v*x`), the relative error of the scaled statistic is about
  `1e-16` divided by the ratio (`1e-6` at a ratio of `1e-10`, `1e-8` at
  `1e-8`). `"MLMV"` and `"MLMVS"` return `NA` with the warning from
  `1e-10` up to a ratio of about `1e-8` (every fit up to `3e-9` in the
  cases measured, some to `1.3e-8`, none from `1e-7`), through the
  effective df check; `"MLM"` has no second trace and is reported with
  that error. The statistic is large there because the scaling factor is
  small. lavaan also fails or returns extreme values.

  The scaled statistics of `"MLM"`, `"MLMV"` and `"MLMVS"` also lose
  accuracy when a variable's mean is more than about `1e5` times its
  standard deviation, because the fourth moments are formed from the raw
  data (the plain `chisq` does not change). On an over-identified chain
  model (`n = 300`, `df = 1`) `"MLM"` changed by a relative `1e-6` at a
  mean of `1e5` times the standard deviation, `6e-5` at `1e6` and `2e-3`
  at `1e7`; `"MLMV"` and `"MLMVS"` return `NA` with the effective df
  warning from about `1e4`. Center such variables first.

  With `fixed_x` naming only some of the exogenous observed variables (a
  partial subset; an unset `fixed_x` resolves to one when the model
  writes `~1` or `~~` on some, not all, of them), each covariance
  between a fixed and a free exogenous variable is held at its sample
  value, which is its maximum likelihood estimate, so it is an estimated
  quantity and not a constant. The scaled statistic of `"MLR"`, `"MLM"`,
  `"MLMV"` and `"MLMVS"` counts each as one nuisance parameter (one
  extra Jacobian column; the formulas are in the Methods and Formulas
  article for the sem engine). In an observed-variable recursive model
  the factor, `chisq_scaled` and `p_value_scaled` then equal lavaan's
  recast model (each free exogenous variable regressed on the fixed
  ones, with `fixed.x = TRUE`; lavaan has no partial `fixed.x`) and an
  independent hand derivation, to about `1e-6`. A path fixed at 0
  (`0*y`) does not count against the recursive structure; a path fixed
  at a nonzero value does.

  Three shapes are outside what is shown. (1) A latent variable or a
  nonrecursive path: `"MLM"`, `"MLMV"` and `"MLMVS"` refuse before any
  fit (the classed errors above). (2) A fixed or tied mean (`z ~ 0*1`, a
  constant, or a label that a constraint or another row uses) of a free
  exogenous variable that is paired with a fixed one: the three refuse
  after the fit and before any result is returned. This is a scope limit
  and not a wrong number: the engine restricts the marginal mean of `z`,
  and it equals lavaan's recast model written with the same restriction
  (`z ~ i*1 + g*x` with `i + g * xbar == c`, `xbar` the sample mean of
  the fixed variable) to about `2e-7` in the few cases checked, whereas
  the recast that fixes the conditional intercept is a different model
  (for example `"MLR"` 0.882 against 0.808, `"MLM"` 0.714 against
  0.793). The restriction is validated on a handful of cases only, so it
  is not admitted (the message says to leave the mean free). A free mean
  that is labeled but used in no constraint runs. (3) A safety check
  after the fit, that the fixed-free covariances at their sample values
  are stationary for the model that estimates them (gradient at most
  `1e-6`; no real model tripped it, at most `2.5e-9` over 19 shapes), is
  a third reason to refuse. In each of the three shapes `"MLR"` returns
  `chisq_scaled`, `scaling_factor` and `p_value_scaled` as `NA`, with
  the classed warning `medfit_warning_mlr_fixed_x` (parent class
  `medfit_warning_mlr`), when the fit has a fixed-free covariance; the
  plain `chisq`, `df`, `p_value`, the estimates and the standard errors
  are unchanged, and `fit@diagnostics$mlr$unsupported` holds the reason
  text (the settings table of
  [`summary()`](https://rdrr.io/r/base/summary.html) still names the
  Yuan-Bentler test for such a fit; the `NA` is reported only by the
  warning). A latent model whose partial subset has no fixed-free
  covariance (for example a written variance `w ~~ 1*w` on the free
  variable) runs for `"MLR"` and equals lavaan (`3.9e-7` over 6 seeds);
  the other three still refuse it before the fit, which is conservative
  (with the check bypassed they equal lavaan to `2.5e-6`). Releases
  0.21.0 to 0.22.2 returned a wrong `"MLR"` scaled statistic for a
  partial subset (see `NEWS.md`).

  Calibration with a partial subset, measured on a mediation model with
  two fixed and two free exogenous variables (1,000 replications per
  cell, 300 at `n = 10000`; two-sided Wilson 95% intervals;
  `alpha = 0.05`; errors from a lognormal scale mixture, t(3), a skewed
  chi-square or heteroskedastic): at `n = 500` and `2000` the null
  rejection rate of `"MLR"` was 0.054 to 0.077 over eight cells, the
  interval excluding 0.05 in four of them (0.068 to 0.077); it fell with
  `n` (0.077, 0.060 and 0.057 at `n = 500`, `2000` and `10000` for the
  mixture). That is lavaan's own Yuan-Bentler behavior and not a
  property of the partial subset: the `"MLR"` decision equaled lavaan's
  `"MLR"` on the recast model in 8,000 of 8,000 paired datasets (0
  discordant), and equaled medfit's `"MLR"` with every exogenous
  variable fixed. A second, harsher study (kurtosis about 36, `n = 500`
  and `2000`, 500 replications) gave 0.082 to 0.127, again identical to
  `"MLR"` with every exogenous variable fixed. `"MLM"` and `"MLMV"`
  contained 0.05 in every cell of the first study (and equaled
  lavaan's); in the second study the intervals of `"MLM"`, `"MLMV"` and
  `"MLMVS"` contained 0.05 in 16 of 18 cells, the other two (`"MLMV"`
  and `"MLMVS"`, `n = 500`, kurtosis about 36) being conservative
  (0.026). The plain ML test rejected 0.11 to 0.20 there. Power against
  an omitted path of 0.15 at `n = 2000` was 0.83 to 0.97 for the scaled
  tests, equal to lavaan's.

  With a partial subset the standard errors of the paths, of the
  endogenous intercepts and of the residual variances are those of
  lavaan's recast model. The standard error of a free exogenous
  variable's own mean or variance is conditional on the fixed
  covariances, which the engine holds as known, and so on the fixed
  variables. The mean standard error equals lavaan's standard error of
  the fitted mean at the sample means of the fixed variables (the recast
  model with centered predictors), not the raw-x intercept standard
  error (0.988 to 1.013 of it); it is 0.906 to 0.941 of the marginal one
  in the cases measured. The variance standard error was up to 16
  percent below the marginal value (up to 17 percent for `"ML"`, which
  behaved this way in earlier releases). `"MLM"`, `"MLMV"` and `"MLMVS"`
  now report these standard errors for a partial subset; use
  `fixed_x = FALSE` for the marginal ones.

  Each of `"MLF"`, `"MLM"`, `"MLMV"` and `"MLMVS"` is single level,
  complete data, no `weights`, linear equality constraints only, no
  estimate on a bound, and takes no explicit `information` and no
  `se_type = "sandwich"` (leave `se_type` unset, or `"model"`;
  `estimator = "MLR"` gives the sandwich); `"MLR"` has the same shape
  limits and accepts `information`. A refusal is a classed error of the
  family `medfit_error_mlr_*`, `medfit_error_mlf_*`,
  `medfit_error_mlm_*`, `medfit_error_mlmv_*` or `medfit_error_mlmvs_*`
  (`information`, `se_type`, `weights`, `missing`, `twolevel`,
  `constraints`, `bounds`), each also of the parent class
  `medfit_error_mlr`, `medfit_error_mlf`, `medfit_error_mlm`,
  `medfit_error_mlmv` or `medfit_error_mlmvs`. `"MLM"`, `"MLMV"` and
  `"MLMVS"` also refuse a product of an endogenous variable
  (`medfit_error_mlm_product`, `medfit_error_mlmv_product`,
  `medfit_error_mlmvs_product`: their expected-information standard
  errors are wrong there; use `"MLR"`) and a `fixed_x` subset in the
  shapes listed above (a latent variable or a nonrecursive path, a fixed
  or tied mean beside a fixed exogenous variable;
  `medfit_error_mlm_fixed_x`, `medfit_error_mlmv_fixed_x`,
  `medfit_error_mlmvs_fixed_x`: use `TRUE`, `FALSE`, a vector naming
  every exogenous variable, or `"ML"`; when the model writes a `~1` or
  `~~` statement on some, but not all, of the exogenous variables, the
  unset default leaves those free and fixes the rest, so in such a model
  it refuses too, and `TRUE` and a full vector fail on the statement, so
  use `FALSE`, `"ML"` or `"MLR"`). `"MLF"` warns for a `:` product and
  recommends `"MLR"`. Any other estimator (`"GLS"`, `"ULS"`, `"WLS"`,
  `"DWLS"`, `"WLSMV"`, ...) stops with `medfit_error_estimator`. A
  product term that makes the model test invalid leaves the scaled
  statistic `NA` too. `"MLM"`, `"MLMV"` and `"MLMVS"` build the sample
  fourth-moment matrix of the `p + p(p + 1) / 2` moments of `p` observed
  variables, so their time and memory grow with the square of that
  count. Appended last to preserve positional calls.

## Value

A [SEMFit](https://data-wise.github.io/medfit/dev/reference/SEMFit.md)
object. With a product term whose factor is a regression target (`x:m`
with `m` regressed on `x`),
[`glance()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
reports the chi-square, df and p-value as `NA` with a note, and
[`anova()`](https://rdrr.io/r/stats/anova.html) and
[`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
refuse; see
[SEMFit-methods](https://data-wise.github.io/medfit/dev/reference/SEMFit-methods.md).
`diagnostics$ledger` holds the versioned outcome ledger described below.

## Defaults changed in 0.15.0

`fixed_x` is the exogenous observed variables (lavaan's
`fixed.x = TRUE`) and `meanstructure = TRUE`, so a default fit matches a
[`lavaan::sem()`](https://rdrr.io/pkg/lavaan/man/sem.html) fit with
`meanstructure = TRUE` (a default
[`lavaan::sem()`](https://rdrr.io/pkg/lavaan/man/sem.html) fit has the
same paths and log likelihood, but fits no means, so its AIC and BIC are
smaller). Against 0.14.x the parameter count,
[`logLik()`](https://rdrr.io/r/stats/logLik.html),
[`AIC()`](https://rdrr.io/r/stats/AIC.html),
[`BIC()`](https://rdrr.io/r/stats/AIC.html) and the names in
[`coef()`](https://rdrr.io/r/stats/coef.html),
[`vcov()`](https://rdrr.io/r/stats/vcov.html) and
[`tidy()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
change; the structural estimates and their standard errors did not
change on the cases measured. Which random start a multi-start fit tries
can change too (the retry seed follows the parameter names). To keep the
0.14.x results, pass `fixed_x = FALSE, meanstructure = NULL`. The 0.14.x
`options(medfit.native_defaults)` opt-in no longer has any effect.

## Bounded FIML

Explicit `missing = "fiml"` fits a joint Gaussian random-X model under
ignorable missingness (for example, MAR with the usual ignorability
conditions). It evaluates observed components, without imputing values.
It supports numeric continuous observed variables in five shapes: X -\>
M -\> Y (three variables), the same model with one covariate `Z`, with
two covariates `Z1` and `Z2`, two parallel mediators and two serial
mediators (see below). The X -\> Y path is free or fixed exactly at
zero, intercepts are free, and disturbances are independent except the
free mediator residual covariance of the parallel form. Names and labels
are arbitrary.

With covariates the regressions are `M ~ X + Z` and `Y ~ M + X + Z` (one
covariate), or `M ~ X + Z1 + Z2` and `Y ~ M + X + Z1 + Z2` (two). Every
exogenous variable needs a written path to `Y`, and every covariate path
to `M` is free. The exogenous variables have a free joint covariance:
write every pair (in either order) or none; a partial set is refused.
Any variable may be incomplete. With no `Y` path fixed at zero, the
first exogenous variable is the fit's treatment and
[`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
may name any exogenous variable as the treatment; with exactly one `Y`
path fixed at zero, that variable is the treatment. Parameter counts are
8 or 9 (three variables), 13 or 14 (one covariate) and 19 or 20 (two
covariates), without or with the direct path. Three or more covariates,
a covariate on one equation only, residual covariances (other than the
parallel mediator covariance), extra predictors beyond these, latent
variables, products, factors, correlated disturbances, parameter ties,
bounds, general constraints, defined parameters and syntax-supplied
starts are not supported. The covariate fits are implemented and
numerically verified against lavaan and an independent likelihood; their
coverage has not been calibrated or statistically admitted. Input checks
and local numerical gates do not establish global identification, a
global optimum or inference coverage.

Two parallel mediators (`M1 ~ X`, `M2 ~ X`, `Y ~ M1 + M2`, with or
without `Y ~ X`) are fitted in two forms. Independent residuals require
the statement `M1 ~~ 0*M2` (either order): an omitted statement is
refused, so that the zero is a stated choice
([`lavaan::sem()`](https://rdrr.io/pkg/lavaan/man/sem.html) fixes it at
0 without a message, and frees it only in a model without the `Y`
equation). A free, label-less `M1 ~~ M2` fits the mediator residual
covariance. A labeled, fixed nonzero, bounded, tied or otherwise
constrained covariance is refused. The free-parameter count is 12 or 13
(independent residuals) and 13 or 14 (free covariance), without or with
the direct path.
[`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
needs both mediators named and returns a `FIMLParallelMediationData`
object with the full path covariance of `a1`, `a2`, `b1`, `b2` and
`c_prime`, so the sum of the indirect effects keeps every cross-path
term. Extraction refusals for the parallel form have class
`medfit_error_fiml_extract_unsupported`.

Two parallel mediators also take one covariate `Z` or two covariates
`Z1`, `Z2` (`M1 ~ X + Z`, `M2 ~ X + Z`, `Y ~ M1 + M2 + X + Z`, in either
residual form). The covariate rules are those above: every exogenous
variable has a free path to both mediators and a written path to `Y`,
the exogenous covariance is free (write every pair or none), and any
variable may be incomplete. With no `Y` path fixed at zero,
[`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
may name any exogenous variable as the treatment; with one fixed at zero
that variable is the treatment. The free-parameter count is 18 to 20
(one covariate) and 25 to 27 (two), without or with the direct path and
the free residual covariance. Three or more mediators, three or more
covariates and a covariate on only some of the equations stay refused.

Two serial mediators are fitted in two forms, each with no, one or two
covariates: the saturated forward graph `M1 ~ X`, `M2 ~ M1 + X` and
`Y ~ M1 + M2 + X`, and the pure chain `M1 ~ X`, `M2 ~ M1` and `Y ~ M2`
(the direct path `Y ~ X` is free, `0*X`, or omitted in both without a
covariate), with the independence of all three disturbance pairs written
as `M1 ~~ 0*M2`, `M1 ~~ 0*Y` and `M2 ~~ 0*Y` (either order within a
pair; an omitted or free statement is refused). The saturated model has
14 free parameters (13 with the direct path fixed) and is just
identified with the direct path free, so a pair of variables that is
never observed together makes the fit fail closed
(`medfit_sem_fiml_error` at the numerical stage). The chain has 12 free
parameters (11 with the direct path fixed), is overidentified (2 or 3
degrees of freedom) and so is a restriction the data can reject; it
fails closed for fewer unobserved pairs. A graph with exactly one of the
two shortcuts, and a fixed or labeled shortcut, is refused. With one
covariate `Z` it predicts `M1`, `M2` and `Y` (`M1 ~ X + Z`,
`M2 ~ M1 + X + Z` or `M2 ~ M1 + Z`, `Y ~ ... + X + Z`), `X` and `Z` have
a free covariance, and every exogenous variable needs a written `Y` path
(free; at most one fixed at exactly zero, which makes that variable the
treatment). The saturated model then has 20 free parameters (19) and the
chain 18 (17). With two covariates `Z1` and `Z2` both predict every
equation, the three exogenous covariances (`X ~~ Z1`, `X ~~ Z2`,
`Z1 ~~ Z2`) are all written or none (a partial set is refused), and the
saturated model has 27 free parameters (26) and the chain 25 (24). In
the pure chain the treatment is structural, the variable with no path to
`M2`: leaving a variable out of the equation of `M2` makes it the
treatment, and exactly one variable may be left out. In the saturated
graph with a fixed-zero direct path the variable with the fixed-zero
path is the only valid treatment.
[`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
needs both mediators named in the fitted order (the reversed order is
refused) and returns a `FIMLSerialMediationData` object with the full
covariance of `a`, `a2` (X to M2), `d1` (M1 to M2), `b1` (M1 to Y), `b`
and `c_prime`;
[`nie()`](https://data-wise.github.io/medfit/dev/reference/nie.md) is
the chain effect `a * d1 * b`, `nie(type = "total")` adds
`a2 * b + a * b1`, and
[`paths()`](https://data-wise.github.io/medfit/dev/reference/paths.md),
[`tidy()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md),
`coef(type = "paths")` and
[`summary()`](https://rdrr.io/r/base/summary.html) list all six paths.
For the chain the object has the four paths `a`, `d1`, `b` and
`c_prime`, and
[`nie()`](https://data-wise.github.io/medfit/dev/reference/nie.md) and
`nie(type = "total")` are the same effect. The covariate's coefficients
are never paths: the aliases are the treatment's. In the saturated graph
with a free direct path a covariate may be named the treatment; in the
pure chain naming a covariate is refused (both covariates, with the
classed `medfit_error_fiml_extract_unsupported`). Its normal intervals
are available;
[`pm()`](https://data-wise.github.io/medfit/dev/reference/pm.md),
[`quick()`](https://data-wise.github.io/medfit/dev/reference/quick.md),
[`glance()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
and bootstrap intervals are not (`bootstrap_mediation(source_fit = )`
stays withheld, and behind that guard a serial fit raises
`medfit_error_fiml_serial_source_fit`). Serial models with three or more
covariates and every other serial shape stay refused.

Supply `fixed_x = FALSE` explicitly; omission, `TRUE` and named subsets
are errors. Require `meanstructure = TRUE`, `information = "observed"`,
`se_type = "model"`, no weights, empty `control`, and `n_starts = NULL`
or `3`. These numerical-control restrictions reproduce the initial
validated protocol. Missing values never select FIML automatically, and
a failed fit never falls back to listwise deletion.
[`fit_mediation()`](https://data-wise.github.io/medfit/dev/reference/fit_mediation.md)
with `engine = "sem"` forwards these settings through `engine_args`; its
`se_type = "model"` remains a top-level argument.

[`nobs()`](https://rdrr.io/r/stats/nobs.html) counts rows with any
observed model variable; `n_dropped` counts only all-empty rows.
Singleton patterns and data with no complete rows are supported when the
local identification and information checks pass. Original positional
row IDs and pattern counts are retained.
[`logLik()`](https://rdrr.io/r/stats/logLik.html) includes the full
Gaussian constants, with its `df` attribute equal to the free-parameter
count (8 or 9 for three variables; see above for covariates). AIC and
BIC use that likelihood and retained row count. The discrepancy `f` and
model-test `df` are `NA`: no saturated missing-data reference model is
fitted.

Supported operations include SEMFit coefficient/covariance and
likelihood summaries, parameter tidy/normal confidence intervals, and
extraction followed by
[`paths()`](https://data-wise.github.io/medfit/dev/reference/paths.md),
[`nie()`](https://data-wise.github.io/medfit/dev/reference/nie.md),
[`nde()`](https://data-wise.github.io/medfit/dev/reference/nde.md),
[`te()`](https://data-wise.github.io/medfit/dev/reference/te.md),
[`coef()`](https://rdrr.io/r/stats/coef.html),
[`vcov()`](https://rdrr.io/r/stats/vcov.html), print/summary, tidy and
normal path/effect confidence intervals. Extracted aliases follow
topology; source labels/full covariance remain in the validated durable
fit context. At a = b = 0, the NIE point value remains available but its
inferential fields are unavailable; a known fixed direct path is a
different case.

SEMFit
[`glance()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
reports likelihood/IC fields with unavailable model-test fields;
extracted-object
[`glance()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md),
[`quick()`](https://data-wise.github.io/medfit/dev/reference/quick.md),
[`pm()`](https://data-wise.github.io/medfit/dev/reference/pm.md),
extracted-object bootstrap, profiles, MBCO and fit tests remain
unavailable. The
[`bootstrap_mediation()`](https://data-wise.github.io/medfit/dev/reference/bootstrap_mediation.md)
`source_fit` intervals are implemented but withheld (refused with a
classed error) until statistical admission is decided; a covariate fit
is additionally refused with `medfit_error_fiml_covariate_source_fit`
(including a parallel fit with covariates) and a parallel fit without
covariates with `medfit_error_fiml_parallel_source_fit`, so no
source-fit interval exists for either. Delta-method Wald intervals stay
available for these extracted objects; as for the three-variable model,
the NIE standard error is `NA` only at the exact origin (every a and b
path exactly zero). Object-aware package guards precede
package-controlled refits/RNG/workers; opaque user callbacks and
external-first dispatch remain outside that guarantee.
Adapter/topology/numerical failures retain stage, reason, original
parent and completed attempts; basic argument-type errors can occur
earlier. A dedicated `fiml-1` ledger binds likelihood, rows, settings
and attempts; the version-1 ledger below continues to describe listwise
fits. See the Methods and Formulas article, Bounded FIML, for the
likelihood and the sem engine guide for the supported workflow. Bounded
FIML was introduced in 0.16.0; released 0.15.0 does not provide this
option.

## Nonzero-product search coverage

One equality `c*a*b == q` is supported when the constants and `q/c` are
finite and nonzero, `a` and `b` are distinct free scalar labels after
expanding definitions, and no other constraint row involves either
label. The engine fits both signs of `a` independently with the existing
optimizer and acceptance gates, respecting user bounds and effective
variance floors. It returns the lowest accepted discrepancy only when
each required sign branch is accepted or excluded by an explicit bounds
contradiction. An unresolved branch stops the fit with
`medfit_error_no_convergence`; an all-empty search returns no fit.
Zero-product fitting is unchanged. Repeated factors, multiple product
equalities, coupled rows and other unsupported shapes retain local
search.

`internals$search_evidence` is a separate versioned internal record, not
a change to the outcome-ledger schema. Its `coverage` is `charted` for
covered sign branches, `local` for unsupported shapes, or `unresolved`
for an incomplete search. It retains restrictions, context, branch
states, candidates, objectives, gates and attempts; validation checks
their attribution to the model and sample. Charted coverage does not
prove a global optimum within a branch. Existing optimum status meanings
are retained, and objects without this optional record remain usable.
Counts distinguish optimizer starts, accepted starts and synthetic
reference attempts.

The stored raw constraint residual is diagnostic only. Its optional
standardized value uses the gradient and covariance at an already
available matching reference fit without the tested restriction, never
the projected constrained covariance. No additional fit or covariance
calculation is requested. The ordinary optimizer reference lacks
covariance, so the standard error and standardized residual are `NA`
with reason `reference_covariance_unavailable`. These diagnostics do not
affect acceptance or inference.

## Constrained standard errors

Observed-information covariance includes the curvature of active
nonlinear constraints; expected information retains its Fisher
definition. Sandwich standard errors use the corresponding information
as bread. Active inequalities, user bounds and solver variance floors
give a local tangent covariance, with exactly zero variance for a pinned
coordinate. This is not the full sampling distribution at a boundary.
See the Methods and Formulas article, under Constraints, for the
covariance formula.

## Outcome ledger

`diagnostics$ledger` is a list with `schema_version = 1L`. Each node has
`id`, `parent_id`, the exact parsed `constraints`, and `context` (the
estimation `sample`, the model syntax and parameters, the likelihood
`domain`, the settings and `n_obs`). `enumeration` records `state` and
the number of required children; `complete` means every required
restriction was attempted, not that any was globally optimized.
`outcome` is `resolved` or `unresolved`. Separate fields record
`optimizer` (acceptance state, original status, decrement, retries and
optimum diagnostics), `likelihood` (availability and `f`), `feasibility`
(`witness` or `unknown`), `covariance` (`available`, `unavailable`,
`not_retained` or `failed`), `improper`, the retained `notices`
(warnings and messages), the original `condition` (class, message, call)
and the recursive `children`. IDs are deterministic positions within the
call, not certificates of equivalent parameter spaces. No global optimum
is asserted, and a failed branch is unknown, never certified infeasible.

A node whose constraints hold zero-product rows also has `branch_map`:
`state`, `raw_count`, the parser `factor_counts`, `unique_count` and
`raw_to_canonical`, a structural restriction-set ID for each raw row.
The IDs collapse duplicate or permuted constraint rows, not arbitrary
affine equivalence, and every raw row is still fitted in its original
order (ties go to the first). More than 64 raw combinations, duplicates
included, is refused before the grid is allocated, even when the unique
count would be smaller; that node is `not_enumerated`, with an unknown
unique count and no raw mapping, and nothing is fitted or certified. Its
message prints the count without scientific notation, labels a count
above \\2^{53}\\ as approximate (a double need not be an exact
cardinality there) and names an overflow; `raw_count` is `Inf` on
overflow. If the map cannot be built while an error is recorded, its
`state` is `unavailable` with that condition, and the original error is
not replaced. The map is rebuilt from the node's constraints during
validation, so a forged map is refused.

The one proof of emptiness in this version-1 ledger is the literal
certificate `literal_zero_nonzero`: an explicit `label == 0` equality
and an explicit finite nonzero literal equality on the same parsed label
(`a == 0` with `a == 1`). Its label, source rows and values are kept in
`certificate` and rebuilt from the node's own parsed parameters and
constraints before any inference uses it. A certified-empty branch is
retained with `outcome = "excluded"`, `feasibility = "certified_empty"`
and an unavailable likelihood: it is not fitted and is not a successful
fit. No tolerance, solver status, numerical rank, bound, general affine
contradiction or fixed value in the parameter table is a proof, and a
literal too small to represent (`1e-999`) is unknown.

A zero-product fit returns only if at least one required branch resolves
and every other branch resolves or is certified empty. A direct fit
whose own equalities contradict literally stops with
`medfit_sem_infeasible`, and a union whose every branch is certified
empty with `medfit_sem_empty_union`; both are refinements of
`medfit_error_no_convergence` and carry the ledger. Otherwise it stops
with a `medfit_error_no_convergence` error, never a fit; the error
carries the ledger of every required branch as `$ledger` and, when a
branch survived, `$best_survivor` (its `id` and discrepancy `f`,
diagnostic only, never a p-value). The union's own node does not
aggregate its children's notices; inspect each child. The notices of a
failed call are in the ledger only; the error message keeps its text. A
data or model error keeps its own class and also carries `$ledger`. The
estimation sample is stored once, on the root node; a descendant fitted
on the same rows carries only `context$sample_hash`. A fit made before
the ledger existed must be refitted before
[`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
can use it, which refuses it with a `medfit_error_ledger` error.

When the optimizer accepts a fit and the covariance stage explicitly
diagnoses non-positive-definite information or a negative variance, the
call stops with `medfit_sem_covariance_error`, never a fit. The class is
a sibling of `medfit_error_no_convergence`: no optimizer failed, so the
handlers that report an unresolved result for an optimizer failure do
not take it. Its fields are `schema_version = 1L`,
`stage = "covariance"`, `partial` (the accepted optimizer result: `f`,
`theta`, sample, domain, dimensions and settings; no `vcov` or
`defined`) and `ledger` (the same node as `partial$ledger`, with
`covariance = "failed"` and `post_fit`: versioned evidence with the
original condition's class, message, call and diagnostic kind,
`information_not_pd` or `negative_variance`). Other covariance errors
propagate unchanged, without a retained likelihood. Singular information
still warns and returns an NA covariance, recorded as `unavailable`
rather than `failed`. The message is the original one. Resolved here
means an accounted-for accepted likelihood, not a successful covariance.
A union root reports the first failing branch's `post_fit`, in branch
order, even when another branch supplies its minimum likelihood, and
does not claim the winning branch failed: inspect the branch IDs. A
branch that did not converge still stops the call with
`medfit_error_no_convergence` first. Definition values and gradients are
checked before the covariance, and model, data, optimizer, objective and
other errors get no covariance certificate. The condition is not
accepted as an input to
[`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md),
and a fit that carries `post_fit` is refused with `medfit_error_ledger`.

## See also

[SEMFit](https://data-wise.github.io/medfit/dev/reference/SEMFit.md),
[`fit_mediation()`](https://data-wise.github.io/medfit/dev/reference/fit_mediation.md)

## Examples

``` r
# \donttest{
fit <- fit_sem(
  "mediator1 ~ a*treatment\noutcome ~ b*mediator1 + treatment\nab := a*b",
  data = mediation_demo, fixed_x = FALSE, meanstructure = NULL
)
fit@defined
#>   name expr       est         se
#> 1   ab  a*b 0.3253207 0.08016376

# A treatment-by-mediator product: the four-way decomposition
fit4 <- fit_sem(
  "mediator1 ~ treatment\noutcome_int ~ treatment + mediator1 + treatment:mediator1",
  data = mediation_demo, se_type = "sandwich"
)
#> Warning: the model test is not valid for this model: the product 'mediator1:treatment' has an endogenous factor ('mediator1'). `glance()` and `summary()` report the chi-square, df and p-value as NA, and `anova()` and `mbco_sem()` refuse. The coefficients equal equation-wise OLS, and the sandwich standard errors (observed information) are unaffected.
decompose(extract_mediation(fit4, treatment = "treatment", mediator = "mediator1",
                            outcome = "outcome_int"))
#>        cde    int_ref    int_med        pie        nde        nie      total 
#> 0.04048833 0.07763088 0.22810575 0.32526471 0.11811921 0.55337046 0.67148967 
# }
```
