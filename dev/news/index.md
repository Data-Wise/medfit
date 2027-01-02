# Changelog

## medfit 0.32.0.9000

Development version after 0.32.0.

### Behavior changes

- **[`tidy()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  of a `BootstrapResult` now uses `conf_level` and `conf_int`: rerun
  some tables.** It ignored both, so `tidy(x, conf_level = 0.90)`
  returned the stored limits, for example the 95% ones, without a
  message. Rerun the tables that you made with
  [`tidy()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  of a bootstrap result and another level than the stored one.
  `confint(x, level = )` was right.
  - A written `conf_level` gives the limits of `confint(level = )`, with
    its warnings (`NA` for a plugin result and for withheld FIML
    inference).
  - `conf_int = FALSE` leaves `conf_low` and `conf_high` out.
  - With neither written, or with `conf_int = TRUE` alone, the limits
    are those of before.
- **`conf_level` alone now adds the limits** to
  [`tidy()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  of the mediation data objects and `SEMFit`, unless `conf_int = FALSE`
  is also written. Before, `conf_int = TRUE` was needed too. This
  differs from broom, where `conf.level` alone does nothing.
- **Invalid values stop.** `conf_level` must be one number from 0 to 1
  (`NULL` counts as not written) and `conf_int` `TRUE` or `FALSE`.
  Before, `conf_int = TRUE` on a mediation data object gave swapped
  limits for a level of -0.5, `NaN` for 95 and `NA` for `NA`.
- **Unknown arguments give a warning** that names them (class
  `medfit_warning_tidy_unknown_argument`), so a typo such as `conf_levl`
  is no longer silent. The table is returned as before.
- **An old and a new name of one argument** in one call, such as
  `conf.level` with `conf_level`, stop with an error (class
  `medfit_error_tidy_argument_names`). A fit stopped before too, with
  the message of R; a bootstrap result ignored both.

### New features

- **[`tidy()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  and
  [`glance()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  work after [`library(medfit)`](https://data-wise.github.io/medfit/)
  alone.** medfit re-exports
  [`tidy()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  and
  [`glance()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  from the generics package. broom exports the same functions, so the
  two packages do not mask each other. RMediation 1.5.0 to 1.13.0 define
  their own
  [`tidy()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md):
  if medfit is attached after one of them,
  [`tidy()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  of a [`logLik()`](https://rdrr.io/r/stats/logLik.html) fails; call
  [`RMediation::tidy()`](https://data-wise.github.io/rmediation/reference/tidy.html).

## medfit 0.32.0

### Release summary

- A minor release (GitHub only; CRAN stays on hold at 0.21.3) about the
  residual covariance of parallel mediators. **Check your results** if
  you:
  - extracted or fitted parallel mediators with
    [`lm()`](https://rdrr.io/r/stats/lm.html) or
    [`glm()`](https://rdrr.io/r/stats/glm.html) and reported standard
    errors or intervals of the total indirect effect, the total effect
    or a contrast: they assumed that the mediators’ residuals are
    uncorrelated. Extract again. Models with a treatment-by-mediator
    product were right already;
  - gave
    [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
    a lavaan model with parallel mediators and no line `M1 ~~ M2`: the
    model fixes that covariance at 0, unless a latent variable in the
    model acts on both mediators. medfit now warns; add the line and fit
    again, or state the zero;
  - gave
    [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
    a lavaan model with a residual covariance beside an arrow between
    the same two variables: if the model does not identify a path,
    medfit now stops;
  - read `@estimates` or `@vcov` of a standardized lavaan extract by
    names such as `m_X`, and the model has such a name as a label;
  - used
    [`fit_mediation()`](https://data-wise.github.io/medfit/dev/reference/fit_mediation.md)
    with the outcome in `offset =`, or with `subset` or missing values
    and a formula value outside `data`: the paths could be wrong, and
    medfit now stops.
- Extracting the same fit again does not change its estimates. Adding
  `M1 ~~ M2` to a lavaan or
  [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
  model and fitting again can change them. The new argument
  `residual_cov` states what is assumed, and the new properties
  `@residual_cov` and `@residual_params` record it.

### Behavior changes

- **Parallel mediators from [`lm()`](https://rdrr.io/r/stats/lm.html)
  and [`glm()`](https://rdrr.io/r/stats/glm.html) fits: check your
  standard errors.** `@vcov` had 0 for the covariance between the
  mediator equations. It now holds an estimate for linear regressions on
  the same rows with the default standard errors; elsewhere it stays 0,
  with a warning (below). Mediators with correlated errors have
  correlated `a` paths, so intervals of the total indirect effect could
  be too narrow or too wide.
  - Standard errors and intervals of the total indirect effect, the
    total effect and contrasts change, up or down.
  - Estimates do not change. Neither do the standard errors of single
    paths, of each `a_j * b_j` or of the direct effect.
  - For the numbers of 0.31.0, state every pair as zero:
    `residual_cov = M1 ~~ 0*M2`, or a
    [`list()`](https://rdrr.io/r/base/list.html) of such formulas with
    three or more mediators.
  - Models with a treatment-by-mediator product already estimated this
    covariance.
- **Parallel mediators from lavaan and
  [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
  fits: a new warning.** In model syntax a pair without the line
  `M1 ~~ M2` has residual covariance 0, unless a latent variable in the
  model acts on both mediators.
  [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  now says so once per call (class
  `medfit_warning_residual_cov_fixed_unstated`), also for two-level
  fits, because the standard errors of the total indirect effect, the
  total effect and contrasts can depend on that 0.
  - The estimates and `@vcov` are those of the fit, as before. medfit
    does not change the model.
  - Write `M1 ~~ M2` in the model to estimate the covariance, or
    `M1 ~~ 0*M2` to keep the 0. Both end the warning. In a two-level
    model the line goes under the `level:` that the warning names.
  - Fitting again with `M1 ~~ M2` can change the estimates too, for
    example when the mediators have different predictors.
  - Under `options(warn = 2)` the warning stops the call. Bootstrap
    draws are silent.
- **Some lavaan fits that returned effects now stop.** When the model
  does not identify a path that the effects use, other values of the
  path fit the data equally well, and the estimate depends on the
  starting values. An equality constraint in the model or
  `se = "bootstrap"` could hide that:
  [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  then returned effects with standard errors. In one model for
  `mediation_demo`, two starting values gave a `b` path of -.01 and .84
  with the same likelihood. The call now stops with class
  `medfit_error_not_identified`.
  - The usual cause is a residual covariance beside an arrow between the
    same two variables, `M ~~ Y` beside `Y ~ M` or `M1 ~~ M2` beside
    `M2 ~ M1`, without an instrument.
  - The message names the paths and, where there are any, single
    parameters that identify them when you hold them at a value that you
    can justify.
  - In a two-level fit the paths of the within level are tested, not
    those of the between level.
  - The test is about the model, not the data, and it is silent where it
    cannot tell. So a fit that does not stop can still have a path that
    is not identified. The cases are in
    [`?extract_mediation`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md),
    section “Identification of a lavaan model”.
  - Estimates and standard errors of all other lavaan fits stay the
    same.
    [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
    refuses most such models itself, as before.
- **Some standardized extracts of lavaan fits now stop because of a
  label.** medfit gives the paths of a model with one mediator second
  names, such as `m_X` for the path from `X` to the mediator. A label
  that gives such a name to another parameter, as in `M ~ X + m_X*C`,
  already stopped a raw extract. With `standardized = TRUE` the call
  ran, and `@estimates["m_X"]` was the coefficient of `C`. It now stops
  too, with `The model already has a parameter named`.
  - The paths and effects were right. Only code that reads `@estimates`
    or `@vcov` by these names could take the wrong number.
  - Such a label on two or more parameters does not stop a standardized
    extract, because no entry has that name there.
  - Rename the label in the model, and read the paths from `@a_path`,
    `@b_path` and `@c_prime`: a standardized extract has no entries with
    the second names. The names are `m_` with the treatment, and `y_`
    with the mediator or the treatment.
  - A fit with a latent or ordered treatment, mediator or outcome does
    not stop, raw or standardized: there the name is the labeled
    parameter.
- With [`lm()`](https://rdrr.io/r/stats/lm.html) and
  [`glm()`](https://rdrr.io/r/stats/glm.html) fits, a call that states
  nothing about a pair now says what was assumed, once:
  - a message (class `medfit_message_residual_cov_estimated`) names the
    pairs that were estimated;
  - a warning (class `medfit_warning_residual_cov_not_computed`) names
    the pairs that were set to 0 because they cannot be computed, and
    why: sandwich standard errors or your own `vcov_fun`, weights that
    differ, a mediator model that is not a linear regression, or rows
    that cannot be matched. Under `options(warn = 2)` it stops the call.

  Bootstrap draws are silent.
- [`fit_mediation()`](https://data-wise.github.io/medfit/dev/reference/fit_mediation.md)
  with the `glm` engine stops in three cases that ran before:
  - a formula value outside `data` with one entry per row, such as a
    vector `z` in your workspace, when rows are dropped, reordered or
    repeated (`subset`, missing values). It could be paired with the
    wrong rows without a message: in one example an `a` path was .456
    for .562. A value that already gives the right rows still runs, such
    as a table looked up by a column of `data`. A few calls that gave
    right numbers also stop: those that combine a value looked up
    outside `data` with something computed from the rows, such as
    `I(s - mean(s))`. Put the variable in `data` as a column. A value
    that is read inside a function of your own is not checked;
  - an abbreviated [`glm()`](https://rdrr.io/r/stats/glm.html) argument
    that depends on rows, such as `off =` or `na =`. It passed the
    checks and the row selection, which read the full names. Write the
    name in full;
  - the outcome in `offset =`. The paths of the outcome model could be 0
    without a message.

### New features

- [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  and
  [`fit_mediation()`](https://data-wise.github.io/medfit/dev/reference/fit_mediation.md)
  take `residual_cov`, what is assumed about the residual covariances of
  parallel mediators:
  - `"auto"` (default): nothing is stated, so each pair is estimated
    where it can be;
  - `M1 ~~ M2` estimates a pair and `M1 ~~ 0*M2` sets it to zero; give
    several as a [`list()`](https://rdrr.io/r/base/list.html). Numbers
    are written out, and nothing is evaluated;
  - a fixed number, or zeros for some pairs only, stops: each equation
    is fitted separately (`medfit_error_residual_cov_needs_joint_fit`).
    So does a stated estimate that cannot be computed
    (`medfit_error_residual_cov_not_computed`) and anything else
    (`medfit_error_residual_cov_invalid`). With a treatment-by-mediator
    product only the estimate can be stated.
- For single-level lavaan and
  [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
  fits with parallel mediators, `residual_cov` checks the model and
  never changes it: `M1 ~~ M2` needs an estimated covariance,
  `M1 ~~ 0*M2` one that is 0, and `M1 ~~ 0.3*M2` one fixed at that
  number. If the model disagrees, the call stops
  (`medfit_error_residual_cov_invalid`) and says what to write. All
  other lavaan and
  [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
  extracts take `"auto"` only.
- [`fit_mediation()`](https://data-wise.github.io/medfit/dev/reference/fit_mediation.md)
  takes a list of mediator formulas for parallel mediators (`glm`
  engine), as in
  `fit_mediation(Y ~ X + M1 + M2, list(M1 ~ X, M2 ~ X), data = d, treatment = "X", mediator = c("M1", "M2"))`.
  All models are fitted to the same rows.
- [`print()`](https://rdrr.io/r/base/print.html) of parallel mediators
  shows what was assumed about the covariance and how the equations were
  fitted. [`summary()`](https://rdrr.io/r/base/summary.html) of a
  `ParallelMediationData` now shows the paths, the effects with standard
  errors and intervals, and one row per pair of mediators.
- The result records this in the new property `@residual_cov` (`NULL`:
  not recorded), with one row per pair in `@residual_cov$pairs`, also
  for single-level lavaan and
  [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
  fits. There it holds what the model says, including latent variables
  that act on both mediators
  ([Methods](https://data-wise.github.io/medfit/articles/methods.html#residual-covariances-in-fitted-sems)).
  An object saved by 0.31.0 or earlier has no such property: check with
  `S7::prop_exists(x, "residual_cov")`.
- Extracts of single-level lavaan and
  [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
  fits say in the new property `@residual_params` where the residual
  variances and covariances are, for code that draws them together with
  the paths
  ([example](https://data-wise.github.io/medfit/articles/extraction.html#residual-variances-and-their-uncertainty)):
  - `standardized` says whether the extract is standardized;
  - `table` has one row for each residual variance of the mediators and
    the outcome, and for each pair of them: its `position` in
    `@estimates` and `@vcov`, whether the model leaves it free, fixes it
    or ties it to another parameter, and its value.
  - [`?extract_mediation`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md),
    section “Where the residual variances are”, has the columns, the
    rules for reading them and the limits.
  - Estimates, `@vcov` and the residual standard deviations do not
    change.
  - The property is `NULL` for extracts of
    [`lm()`](https://rdrr.io/r/stats/lm.html) and
    [`glm()`](https://rdrr.io/r/stats/glm.html) fits. Two-level, cluster
    and joint objects, and objects saved by 0.31.0 or earlier, do not
    have it: check with `S7::prop_exists(x, "residual_params")`. It is
    `NULL` when the paths were found by labels and the mediator or the
    outcome that you name is not in the model.

### Bug fixes

- Several mediators with a treatment-by-mediator product stopped when a
  model was stored without its response (`glm(y = FALSE)`). They now
  run.
- A single-level lavaan fit without a covariance matrix of the estimates
  stopped
  [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  with `invalid 'nrow' value (too large or NA)`, or with
  `vcov not available` for a fit made with `se = "none"`. It still
  stops, now with class `medfit_error_no_covariance`, and says what to
  do: fit the model again with standard errors, or change a parameter
  that the model does not identify. `standardized = TRUE` with
  `se = "none"` still gives estimates with `NA` standard errors.

## medfit 0.31.0

### Release summary

- A minor release (GitHub only; CRAN stays on hold at 0.21.3) that
  corrects results that were wrong without a message. **Check your
  results** if you:
  - used `extract_mediation(<lavaan fit>, standardized = TRUE)`: the
    standard errors were not standardized;
  - gave
    [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
    a mediator model for another variable, for a transform of the
    mediator, or with the outcome in it, or extracted mediators as
    parallel although one predicts another: medfit now stops;
  - used an [`offset()`](https://rdrr.io/r/stats/offset.html) with a
    copy of the treatment, a mediator or the outcome under another name,
    such as a centered one. medfit stops in one case only: check yours;
  - used your own covariance function with a covariate far from 0 and
    its square: center the covariate. medfit now warns when it finds
    this, but not in every case;
  - used `fit_sem(se_type = "sandwich")` with a predictor extremely far
    from 0 compared with its spread: fit again.
- [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
  gives standard errors in many models with variables of very different
  size, where they were `NA`. Other estimates and standard errors do not
  change, except as listed under bug fixes.

### Behavior changes

- [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  stops in cases where it returned wrong or meaningless effects without
  a message:
  - the mediator model has another variable, or a transform of the
    mediator, on its left side, as in `log(M) ~ X` with `M` in the
    outcome model.
    [`fit_mediation()`](https://data-wise.github.io/medfit/dev/reference/fit_mediation.md)
    did not compare `formula_m` with `mediator` either. A category must
    be coded the same way in both models;
  - the arrows do not fit the structure: `structure = "parallel"` with a
    mediator that predicts another one, two mediators that predict each
    other, or the outcome as a predictor of a mediator. With a
    treatment-by-mediator product this includes the outcome in an
    [`offset()`](https://rdrr.io/r/stats/offset.html) of a mediator
    model;
  - an [`offset()`](https://rdrr.io/r/stats/offset.html) has the
    mediator while the outcome model has a copy of it, such as a
    centered one. In one example the indirect effect was -.08 instead of
    .74;
  - `standardized = TRUE` with the four-way decomposition of a
    treatment-by-mediator product, whose standardized coefficients have
    different scales;
  - an argument the method does not use, such as a misspelled one or one
    for another kind of model, such as `interaction` for
    [`lm()`](https://rdrr.io/r/stats/lm.html) fits;
  - `treatment` and `mediator` name the same variable.

### Bug fixes

- [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
  gave `NA` for all standard errors, with the warning “the model may not
  be identified”, when a variable had very large or very small values,
  such as an outcome multiplied by 10,000 or a mediator divided by
  1,000. The estimates were right. Such models now have standard errors,
  also two-level fits, every `se_type` and `estimator`, and fits with
  constraints; with `estimator = "MLR"` they stopped with an error.
  Extreme sizes can still prevent a solution. With a predictor extremely
  far from 0 compared with its spread (a mean 10 million times the
  standard deviation), sandwich standard errors were a few percent off
  without a message; these are right now for models without constraints.
  With constraints, center such a predictor.
- [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
  stopped with “no start converged” when a covariance was fixed at a
  value above the start variances, as in `M1 ~~ 2*M2`, or gave a warning
  about the first start. It now fits these models. With residual
  correlations above about .96 a fixed value can have more than one
  solution, in lavaan too.
- [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
  accepted a model with latent variables whose estimated residual
  covariances are impossible, without a message. It now warns that the
  residual covariance matrix is not positive definite.
- `extract_mediation(<lavaan fit>, standardized = TRUE)` gave
  standardized estimates with unstandardized standard errors: in one
  example the direct effect was .185 with a standard error of .294,
  where lavaan has .042. The standard errors and the parametric
  bootstrap now use the covariance of the standardized estimates.
  **Check your results** if you used `standardized = TRUE`. `@estimates`
  and `@vcov` now hold standardized values. A path fixed at a number
  other than 0 can have the standard error `NA`, and so can the effects
  that depend on it.
- [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  for [`lm()`](https://rdrr.io/r/stats/lm.html) and
  [`glm()`](https://rdrr.io/r/stats/glm.html) fits made with `subset =`
  counted all rows of `data`: `@n_obs` was 400 for models fitted to 200
  rows. `@n_obs` and `@data` are now the rows of the fits. Models fitted
  to different subsets of the same size now give the warning about
  different samples.
- Names on `treatment`, `mediator` or `outcome`, as in
  `mediator = c(a = "M1", b = "M2")`, stopped valid calls of
  [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  and of `fit_mediation(engine = "regmedint")`. They are now ignored.
- Models with several mediators and a treatment-by-mediator product had
  `NA` in `@vcov`, with the warning “NAs produced by integer overflow”,
  from about 46,000 rows on. Their covariance matrix is now complete.
- [`fit_mediation()`](https://data-wise.github.io/medfit/dev/reference/fit_mediation.md)
  says that a formula without a left side needs one, instead of
  `object 'fit' not found`.
- A covariance function of your own (`extract_mediation(vcov_fun = )`)
  could give wrong standard errors and parametric bootstrap intervals
  without a message, when a covariate far from 0 enters with its square,
  such as a raw day number, or when a raw time in seconds is the
  mediator of a product. An example is HC0 computed with the matrix of
  `vcov(model)`: the standard error of the natural direct effect was up
  to 378,000 times too large.
  [`tidy()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  and [`confint()`](https://rdrr.io/r/stats/confint.html) now name such
  effects, and the parametric bootstrap warns (class
  `medfit_warning_vcov_inaccurate`). The values are not corrected:
  center the variable and fit again. **Check your results** if you used
  such a function with such a variable. A result saved by an older
  version gives no warning: extract it again from the models. The
  warning can also appear when your function is right, and it does not
  find other errors in the function. Code that reads `@vcov` directly,
  in other packages too, gives no warning.

### Documentation

- The messages about a covariance matrix that rounding made inaccurate,
  and about a term that the mediator model cannot estimate, now also
  name `poly(day, 2)`, for a covariate used only as `day + I(day^2)` in
  an [`lm()`](https://rdrr.io/r/stats/lm.html) or
  [`glm()`](https://rdrr.io/r/stats/glm.html) formula with an intercept.
  The troubleshooting guide says when to center the variable instead.

## medfit 0.30.0

### Release summary

- A minor release (GitHub only; CRAN stays on hold at 0.21.3) that
  corrects standard errors and parametric bootstrap intervals that
  rounding had made wrong, often without a message. **Check your
  results** if you:
  - have a covariate far from 0 compared with its spread, such as a raw
    year or a raw day number, above all with its square, and used
    `se_type = "sandwich"` (glm engine) or a treatment-by-mediator
    product: standard errors could be wrong. Center the covariate and
    fit again ([\#848](https://github.com/data-wise/medfit/issues/848));
  - used the parametric bootstrap, and one standard error in your fit is
    about 10 million times another or more, or your statistic uses the
    intercept and nearly dependent covariates, as a predicted mean does:
    intervals could be wrong; rerun them
    ([\#846](https://github.com/data-wise/medfit/issues/846),
    [\#848](https://github.com/data-wise/medfit/issues/848));
  - used `se_type = "sandwich"` (glm engine) with weights of exactly 0:
    standard errors and parametric bootstrap intervals were wrong; fit
    again, and rerun the intervals;
  - extracted a two-level fit with an algebraic equality across levels
    under lavaan 0.7.4: extract again
    ([\#635](https://github.com/data-wise/medfit/issues/635)).
- The estimates of the effects do not change, apart from those two-level
  fits. Standard errors of other fits are the same as in 0.29.0, apart
  from rounding. With the same `seed`, parametric bootstrap intervals
  move within simulation error; intervals that were wrong can change a
  lot.

### Behavior changes

- Results of `bootstrap_mediation(method = "parametric")`, also through
  `med(boot = TRUE)`, can move within simulation error for a fixed
  `seed`, as they do with another seed; intervals that were wrong move
  more. The draws are now made on the scale of the standard errors (see
  the first bug fix). The number of random numbers used is the same, so
  your session’s random-number stream is afterwards where it was with
  0.29.0. Results with `method = "nonparametric"` and `"plugin"` do not
  change.
- When rounding makes a standard error too unreliable to report,
  [`tidy()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md),
  [`confint()`](https://rdrr.io/r/stats/confint.html) and
  [`summary()`](https://rdrr.io/r/base/summary.html) now give `NA` and a
  warning (class `medfit_warning_vcov_inaccurate`) that names the
  effect. It was a wrong number or `NaN`, and near the limit it could be
  right. See the second bug fix.
- `se_type = "sandwich"` (glm engine) gives `NaN` for all standard
  errors of a model that fits an observation almost exactly (leverage
  within 1e-13 of 1), with a warning that names the observation. Some
  were reported before.
- `fit_mediation(se_type = "sandwich")` with the glm engine no longer
  needs the sandwich package.

### Bug fixes

- `bootstrap_mediation(method = "parametric")` gave wrong intervals,
  without a message, when the standard errors differed hugely in size.
  The small variances were lost in rounding. In one example with a
  covariate divided by 1e10, the interval of the indirect effect was
  \[-1.60, 1.90\]; it is now \[0.09, 0.23\], as with the covariate in
  ordinary units. Estimates and delta-method standard errors were right.
  **Rerun parametric intervals** if:
  - one standard error in your fit is about 10 million times another or
    more; or
  - your statistic uses the intercept and nearly dependent covariates,
    such as the natural direct effect with a treatment-by-mediator
    product and a raw year with its square. These intervals could be far
    too wide.
- **Standard errors could be wrong with a covariate far from 0 compared
  with its spread, together with its square**, often without a message,
  because rounding destroyed the covariance matrix. The estimates of the
  effects were right. **Check your results** and fit again if you have
  such a covariate, for example a year that spans a few years or a day
  number that spans a few days, and:
  - `se_type = "sandwich"` (glm engine): any standard error could be
    wrong or `NaN`. With a treatment-by-mediator product a raw year was
    enough, and the direct and total effects were hit first; with a day
    number also the paths and the indirect effect, with or without a
    product. medfit now computes the same HC3 matrix in a way that keeps
    more digits, and these are right; other fits change only in the last
    digits;
  - several mediators with a treatment-by-mediator product: the standard
    errors of the indirect, direct and total effects could be wrong with
    a raw year. The covariance between the equations is now computed in
    the same careful way;
  - a treatment-by-mediator product and a raw day number (such as 20000
    to 20004), with any `se_type`: the standard errors of INTref, the
    direct effect and the total effect cannot be computed from the
    covariance matrix. In one example that of the direct effect was
    0.011 instead of 0.086. They are now `NA`, with a warning that names
    them: center the covariate before you square or multiply it. A
    standard error near this limit is kept and named.
- The standard error of a total effect could be wrong or `NaN` when the
  mediator is nearly equal to the treatment (they differ by a part in
  100 million). It is now `NA`, with the same warning.
- `se_type = "sandwich"` (glm engine) with weights of exactly 0 gave
  wrong standard errors, with a warning about object lengths. Rows with
  weight 0 are now left out. Fit again, and rerun parametric bootstrap
  intervals of such a fit.
- The parametric bootstrap warns (class
  `medfit_warning_vcov_inaccurate`) when it finds that the covariance
  matrix is inaccurate: when it is not positive semidefinite, or when
  rounding has lost an effect of a fit with a treatment-by-mediator
  product or a combination of the regression coefficients, as with a raw
  day number and its square. Before, an interval for a statistic of your
  own, such as a predicted mean, could be far off without a message. The
  warning cannot know your statistic: an interval for the indirect
  effect can be right when it appears.
  [`tidy()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  and [`confint()`](https://rdrr.io/r/stats/confint.html) also name the
  standard errors that can be wrong because of a matrix from a function
  you gave, such as `extract_mediation(vcov_fun = sandwich::vcovHC)`
  with a raw year and its square.
- The parametric bootstrap stops, and says why, when the covariance
  matrix is far from positive semidefinite, has a negative variance, has
  missing values, or has a covariance for a parameter with variance 0.
  Some of these fits ran without a message. When the names of the
  covariance matrix are those of the estimates in another order, it now
  goes by the names; it used the position before.
- [`tidy()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md),
  [`confint()`](https://rdrr.io/r/stats/confint.html) and the parametric
  bootstrap work when `@vcov` has names on one side only or its columns
  in another order.
- A mediator model with a term that cannot be estimated, such as the
  square of a raw date that [`lm()`](https://rdrr.io/r/stats/lm.html)
  dropped, now stops with a message that names the term when the outcome
  model has a treatment-by-mediator product. So does an outcome model
  that cannot estimate the product itself, as with uncentered values
  around 2 million. Both stopped with
  `missing value where TRUE/FALSE needed`.
- An effect that a constraint fixes (such as the total effect with
  `cp + a*b == 0`) has the standard error 0, up to rounding. It could be
  `NaN`, from a variance of about -1e-20.
- [`plot()`](https://rdrr.io/r/graphics/plot.default.html) and
  `autoplot()` of a `SensitivityPlotData`: the value of a guide no
  longer covers a marker. It moves along its line or contour to a free
  place, or to the one with the most room.
- `autoplot()` of a `SensitivityPlotData` breaks a long title or
  subtitle into lines. A subtitle of 70 characters was cut off in a
  figure 4.5 inches wide. The key now always comes before the color
  scale.
- **Two-level adapter: an algebraic equality of `a` or `b` across levels
  is detected again under lavaan 0.7.4.** For users of
  [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  on a two-level `lavaan` fit with a constraint such as
  `a^2 - a2^2 == 0` (lavaan keeps two parameters): lavaan 0.7.4 meets
  the constraint only to about `6e-7` in the estimates (0.7.3: `9e-9`),
  so the two rows of its covariance matrix agree to about `2e-6` of
  their size and medfit’s positive-definiteness check, which dropped
  repeated rows at `1e-8`, called the joint block singular. The fit was
  returned as a within-only object (`medfit_between_unidentified`),
  `cross_level_equal` came back empty and `nie(level = "contrast")`
  raised instead of returning the contrast (or `NA` when both `a` and
  `b` are equated). The positive-definiteness check now also drops the
  row of a path that the numeric equality criterion found equated (and
  still drops exact repeats, now judged against the rows’ own scale);
  near-duplicate rows are never merged on their own, and the matrix is
  also checked with the dropped row still in it, so an invalid
  covariance matrix is not accepted. The default
  `medfit.twolevel_equal_diff` is `1e-5` (was `1e-6`) and the default
  `medfit.twolevel_equal_var` is `1e-6` (was `1e-10`): lavaan 0.7.4
  leaves a larger difference for a weaker path. In 101 simulated fits
  with equal paths of 0 to 0.4, medfit now finds 100. A path very close
  to 0 can still be missed and gives the within-only object with its
  warning. A pair whose estimates differ by less than the first
  tolerance (relative above 1) and whose difference has almost no
  variance counts as an equality. A constraint that sets the paths that
  close together (an offset below `1e-5`, or a ratio within 0.14% of 1
  on a path that small) is therefore treated as one; the size depends on
  the units of the variables.

### Internal changes

- medfit reads a fitted lavaan object through lavaan’s exported
  functions only, and no longer from its slots, which change in lavaan
  2.0. Results did not change. Thanks to Yves Rosseel for the patch.

## medfit 0.29.0

### Release summary

- A minor release (GitHub only; CRAN stays on hold at 0.21.3) that
  corrects wrong natural direct effects, total effects and standard
  errors. **Check your results** if you:
  - have several mediators with a treatment-by-mediator product, and
    mediator models that code the same covariate differently: the NDE
    could be wrong; extract again
    ([\#833](https://github.com/data-wise/medfit/issues/833));
  - have a covariate column with the name of a mediator or the
    treatment, such as `M1` from a factor `M`, or, with a
    treatment-by-mediator product, two columns of one name in a mediator
    model: effects could be wrong; it now stops;
  - removed or replaced `@data` of a result with a treatment-by-mediator
    product and covariates: the standard errors of the NDE and the total
    effect were wrong; extract again
    ([\#820](https://github.com/data-wise/medfit/issues/820),
    [\#828](https://github.com/data-wise/medfit/issues/828));
  - used `engine = "regmedint"` with `yreg = "loglinear"`: the standard
    errors were wrong; refit
    ([\#819](https://github.com/data-wise/medfit/issues/819)).
- Every other effect and standard error is the same as in 0.28.0, apart
  from rounding.
- New:
  [`mediator_reference_mean()`](https://data-wise.github.io/medfit/dev/reference/mediator_reference_mean.md),
  for packages that draw the coefficients of a four-way fit.

### New features

- [`mediator_reference_mean()`](https://data-wise.github.io/medfit/dev/reference/mediator_reference_mean.md)
  returns the mean of the mediator at treatment 0 of a linear
  `InteractionMediationData` fit, as weights on named elements of
  `@estimates` plus a constant
  ([\#820](https://github.com/data-wise/medfit/issues/820)). A package
  that draws the coefficients from `@estimates` and `@vcov` can then
  compute the natural direct effect and the total effect from each draw.
  It returns `NULL` where the formula does not hold, such as a logistic
  outcome with `engine = "regmedint"`. No estimate or standard error has
  changed.

### Bug fixes

- Standard errors and intervals of INTref, the NDE and the total effect
  were wrong, without a message, when `@data` had been removed from a
  result with a treatment-by-mediator product and covariates (found with
  [\#820](https://github.com/data-wise/medfit/issues/820)). In one
  example the standard error of the NDE was 0.182 instead of 0.143. They
  are now `NA`, with a warning of class
  `medfit_warning_reference_mean_missing`. Results of
  `engine = "regmedint"` were not affected. Estimates were right and
  have not changed. This affects results pooled over imputed data sets
  by missingmed. The same rule holds when `@data` was replaced by data
  with other covariate means;
  [`confint()`](https://rdrr.io/r/stats/confint.html) no longer stops
  when the replacement lacks the covariates.
- With several mediators and a treatment-by-mediator product
  (`JointMediationData`), the standard errors and intervals of the NDE
  and the total effect, and the `nde` and `te` of
  [`joint_effects()`](https://data-wise.github.io/medfit/dev/reference/joint_effects.md),
  were wrong without a message when `@data` had been replaced
  ([\#828](https://github.com/data-wise/medfit/issues/828)). In the
  example of the issue
  [`joint_effects()`](https://data-wise.github.io/medfit/dev/reference/joint_effects.md)
  gave an NDE of 0.966 instead of 0.549. They are now right, also when
  `@data` was removed, which gave `NA` or an error before:
  [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  records the covariate means of each mediator model in `equations` as
  `covariate_means`. An object without this record, such as one made by
  medfit 0.28.0 or earlier, gives `NA` with a warning of class
  `medfit_warning_reference_mean_missing` when its `@data` does not give
  its own NDE. Results used as
  [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  returned them were right and have not changed.
- With several mediators and a treatment-by-mediator product, the NDE,
  the total effect,
  [`pm()`](https://data-wise.github.io/medfit/dev/reference/pm.md) and
  the standard errors could be wrong, without a message, when the
  mediator models code the same covariate differently
  ([\#833](https://github.com/data-wise/medfit/issues/833)): another
  contrast, reference level, order of the levels or type, such as a
  number in one model and a factor in the other. In one example the NDE
  was 1.21 instead of 1.12. Each model now uses the means of its own
  columns. **Check results** from such models and extract them again; a
  saved object keeps the wrong NDE. The paths, the CDE and the NIE were
  right, and so are all effects when the models code each covariate the
  same way.
- [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  on [`lm()`](https://rdrr.io/r/stats/lm.html) and
  [`glm()`](https://rdrr.io/r/stats/glm.html) fits, and the `glm`
  engine, now stop when a covariate column has the name of the treatment
  or a mediator, for example the column `M1` of a factor `M` with level
  `1` next to the mediator `M1` (found with
  [\#833](https://github.com/data-wise/medfit/issues/833)). The effects,
  the NIE included, could be wrong without a message, depending on the
  order of the terms: -0.04 instead of 0.08 in one serial example. With
  a treatment-by-mediator product they also stop for two columns of one
  name in a mediator model, such as `K2` next to a factor `K` with level
  `2`, where the NDE could be wrong, and for a column such as `X:M1`
  that comes from `X:M`. **Rename and refit** such models.
- Joint extraction works for [`glm()`](https://rdrr.io/r/stats/glm.html)
  fits with `na.action = na.exclude` and dropped rows, and for such
  [`lm()`](https://rdrr.io/r/stats/lm.html) fits with weights that are
  all 1 ([\#834](https://github.com/data-wise/medfit/issues/834)). They
  stopped with `missing value where TRUE/FALSE needed`.
- The cluster bootstrap of a between-level effect or the
  within-minus-between contrast now works for a two-level lavaan fit
  made with `h1 = FALSE`
  ([\#821](https://github.com/data-wise/medfit/issues/821)).
  [`bootstrap_mediation()`](https://data-wise.github.io/medfit/dev/reference/bootstrap_mediation.md)
  with
  [`twolevel_statistic()`](https://data-wise.github.io/medfit/dev/reference/twolevel_statistic.md)
  lost every replicate and stopped. No wrong number was reported.
- [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  for one mediator checks the convergence of both models when one is an
  [`lm()`](https://rdrr.io/r/stats/lm.html) and the other a
  [`glm()`](https://rdrr.io/r/stats/glm.html) fit
  ([\#822](https://github.com/data-wise/medfit/issues/822)). A
  [`glm()`](https://rdrr.io/r/stats/glm.html) mediator model that
  converged stopped with an unclear error when the outcome model was an
  [`lm()`](https://rdrr.io/r/stats/lm.html). An outcome
  [`glm()`](https://rdrr.io/r/stats/glm.html) that did not converge was
  recorded as converged when the mediator model was an
  [`lm()`](https://rdrr.io/r/stats/lm.html). **Check such fits:**
  `@converged` is now `FALSE`; the estimates themselves have not
  changed. A [`MASS::rlm()`](https://rdrr.io/pkg/MASS/man/rlm.html) fit
  that did not converge is recorded too, also with several mediators or
  a treatment-by-mediator product. `@source_package` is `"stats::glm"`
  when either model is a [`glm()`](https://rdrr.io/r/stats/glm.html).
- The regmedint engine with `engine_args = list(yreg = "loglinear")`
  returned model-based Poisson standard errors, which are too large for
  a binary outcome
  ([\#819](https://github.com/data-wise/medfit/issues/819)). They are
  now the robust ones that regmedint itself reports. In the example of
  the issue the standard error of the `b` path goes from 0.089 to 0.066.
  Estimates and the other outcome types have not changed. **Refit such
  models** to correct their intervals.

## medfit 0.28.0

### Release summary

- A minor release (GitHub only; CRAN stays on hold at 0.21.3) that stops
  or warns where effects of [`lm()`](https://rdrr.io/r/stats/lm.html),
  [`glm()`](https://rdrr.io/r/stats/glm.html) and `lmer()` fits, or of
  the `glm` engine, were wrong without a message. **Refit** if a model:
  - has an offset that contains the treatment or a mediator, such as
    `offset(0.5 * X)`: it now stops
    ([\#798](https://github.com/data-wise/medfit/issues/798));
  - also has a transform of the treatment or a mediator, such as
    `I(M^2)`: it now warns, or stops where the NDE was wrong too
    ([\#807](https://github.com/data-wise/medfit/issues/807)).
- A model that still runs gives the same estimates, standard errors and
  intervals as in 0.27.0.
- New and experimental: `SensitivityPlotData`, the data of a sensitivity
  plot, with [`plot()`](https://rdrr.io/r/graphics/plot.default.html)
  and `autoplot()`.

### New features

- `SensitivityPlotData` holds the data of one panel of a sensitivity
  plot: curves and bands, intervals with open or closed ends, or a
  surface, with reference values, points and notes. Draw it with
  [`plot()`](https://rdrr.io/r/graphics/plot.default.html) or, with the
  ggplot2 package, `autoplot()`. It computes no result, so other
  packages can use it for their own analyses. Experimental: it may
  change without a deprecation period.

### Bug fixes

- [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  on [`lm()`](https://rdrr.io/r/stats/lm.html),
  [`glm()`](https://rdrr.io/r/stats/glm.html) and `lmer()` fits and the
  `glm` engine now stop when an offset contains the treatment or a
  mediator, such as `offset(0.5 * X)` in the mediator model,
  `offset(0.3 * M)` in the outcome model, or an offset that picks a row
  or element by one of them, such as `offset(rates[X + 1, "rate"])`
  ([\#798](https://github.com/data-wise/medfit/issues/798)). That part
  of the path has no coefficient, so
  [`nie()`](https://data-wise.github.io/medfit/dev/reference/nie.md) or
  [`nde()`](https://data-wise.github.io/medfit/dev/reference/nde.md) was
  wrong without a warning. **Refit such models:** put the term in the
  formula as a predictor. 0.27.0 stopped only for a mediator model
  together with a treatment-by-mediator product. The error has class
  `medfit_error_path_offset`. Other offsets still work, and no other
  result changes. The names in the offset decide, so an offset computed
  beforehand, such as `d$z <- 0.5 * d$X`, is not detected. In a mediator
  such as `log(P / pop)`, `pop` counts as a covariate, so
  `offset(log(pop))` still works.
- [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  on [`lm()`](https://rdrr.io/r/stats/lm.html),
  [`glm()`](https://rdrr.io/r/stats/glm.html) and `lmer()` fits and the
  `glm` engine now warn when a model also has a transform of the
  treatment or a mediator, such as `Y ~ X + M + I(M^2)`, `log(M)` or a
  spline next to `M`, or a product of the variable with itself, such as
  `M:I(M - 1)`
  ([\#807](https://github.com/data-wise/medfit/issues/807)). The effects
  read the main coefficient only, so
  [`nie()`](https://data-wise.github.io/medfit/dev/reference/nie.md), or
  [`nde()`](https://data-wise.github.io/medfit/dev/reference/nde.md) for
  the treatment in the outcome model, can be far from the average
  effect: 4.67 instead of 0.78 in one example. The path coefficients are
  unchanged. The warning has class `medfit_nonlinear_path`, and the
  bootstraps give it once. Two cases, where the NDE was wrong too, now
  stop with class `medfit_error_nonlinear_path`: a product other than
  `X:M`, such as `X:I(M^2)`, and, with a treatment-by-mediator product,
  such a transform in a mediator model. Not detected: a transform
  computed beforehand as a new column.
- The covariate warning (`medfit_moderated_path`) no longer appears for
  a mediator that is itself a transform with a covariate, such as
  `log(P / pop)`.
- The errors of `fit_mediation(engine = "regmedint")` for an offset or a
  removed intercept now recommend the `glm` engine only for a linear
  mediator model and, with a treatment-by-mediator product, a linear
  outcome model.

## medfit 0.27.0

### Release summary

- A minor release (GitHub only; CRAN stays on hold at 0.21.3) that
  corrects wrong estimates. **Refit or recompute** if you used:
  - `fit_mediation(engine = "regmedint")` with a transformed response,
    an [`offset()`](https://rdrr.io/r/stats/offset.html), no intercept,
    a link other than the default or a missing main effect: medfit
    fitted another model
    ([\#793](https://github.com/data-wise/medfit/issues/793));
  - [`lm()`](https://rdrr.io/r/stats/lm.html)/[`glm()`](https://rdrr.io/r/stats/glm.html)
    fits or the `glm` engine with a treatment-by-mediator product, when
    a mediator model also has an offset
    ([\#794](https://github.com/data-wise/medfit/issues/794)) or, with
    one mediator, a treatment-by-covariate product
    ([\#797](https://github.com/data-wise/medfit/issues/797)): the NDE,
    the TE, PM and the INTref component were wrong.
- A new warning says when the paths hold only where a covariate is 0, as
  in `M ~ X * C`
  ([\#797](https://github.com/data-wise/medfit/issues/797)).
- Extracts from [`lm()`](https://rdrr.io/r/stats/lm.html) and
  [`glm()`](https://rdrr.io/r/stats/glm.html) fits record how each
  regression was fitted
  ([\#750](https://github.com/data-wise/medfit/issues/750)).

### New features

- Objects extracted from [`lm()`](https://rdrr.io/r/stats/lm.html) or
  [`glm()`](https://rdrr.io/r/stats/glm.html) fits record how each
  regression was fitted, in the new `equations` property: prior weights,
  offset, fitted rows, their positions in `@data`, family, and the
  terms, factor levels and contrasts that rebuild the design. A package
  that computes an estimand from the stored coefficients can now tell a
  weighted or offset fit from a plain one. The property is `NULL`,
  meaning not recorded, for single-level lavaan and sem engine fits. No
  estimate or standard error changes. See “How each equation was fitted”
  in
  [`?extract_mediation`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  ([\#750](https://github.com/data-wise/medfit/issues/750)).

### Bug fixes

- `fit_mediation(engine = "regmedint")` now stops for models that it
  silently replaced with another one
  ([\#793](https://github.com/data-wise/medfit/issues/793)):
  - a transformed response, such as `log(Y)` or `log(M)` (the variable
    itself was fitted);
  - an [`offset()`](https://rdrr.io/r/stats/offset.html) or a removed
    intercept (both were ignored);
  - a `formula_y` with the treatment-by-mediator product but not both
    main effects (the missing one was added);
  - a link other than the identity for
    [`gaussian()`](https://rdrr.io/r/stats/family.html) or the logit for
    [`binomial()`](https://rdrr.io/r/stats/family.html), such as probit.

  **The estimates for these models were wrong, since 0.4.0: refit
  them.** Use `engine = "glm"` for an offset, for no intercept, or for
  another link of the outcome model, but only when the mediator model is
  linear and no offset contains the treatment or the mediator; with a
  treatment-by-mediator product the outcome model must be linear too.
  For a binary mediator the effects of the `glm` engine are not right
  either. Compute a transformed response as a new column first, and use
  a transformed mediator in both formulas. Models set through
  `engine_args`, such as `yreg = "poisson"`, and all other fits are
  unchanged. A few calls that were right also stop, such as `I(Y)` or
  `B == 1` for a 0/1 `B`: use the column itself.
- [`nde()`](https://data-wise.github.io/medfit/dev/reference/nde.md),
  [`te()`](https://data-wise.github.io/medfit/dev/reference/te.md),
  [`pm()`](https://data-wise.github.io/medfit/dev/reference/pm.md) and
  the INTref component are now right when a mediator model has an offset
  and the outcome model a treatment-by-mediator product
  ([\#794](https://github.com/data-wise/medfit/issues/794)).
  [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  on
  [`lm()`](https://rdrr.io/r/stats/lm.html)/[`glm()`](https://rdrr.io/r/stats/glm.html)
  fits and
  [`fit_mediation()`](https://data-wise.github.io/medfit/dev/reference/fit_mediation.md)
  with the `glm` engine left the offset out of the average mediator
  value without treatment, so the NDE was off by the product coefficient
  times the mean offset. Several mediators,
  [`joint_effects()`](https://data-wise.github.io/medfit/dev/reference/joint_effects.md)
  and the standard errors are corrected too. **Recompute these effects;
  the paths, `cde()` and
  [`nie()`](https://data-wise.github.io/medfit/dev/reference/nie.md)
  were right.** Fits without an offset are unchanged.
- [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  on
  [`lm()`](https://rdrr.io/r/stats/lm.html)/[`glm()`](https://rdrr.io/r/stats/glm.html)
  fits and the `glm` engine now warn when a model with one mediator has
  a product of the treatment or the mediator with a covariate, such as
  `M ~ X * C` or `Y ~ X + M * C`
  ([\#797](https://github.com/data-wise/medfit/issues/797)). The paths
  are those where the covariate is 0 (a factor with the default
  contrasts: at its reference level), not averages over the data. Center
  the covariate to get the paths at its mean; `X * C` with a centered
  `C` gives no warning. The warning has class `medfit_moderated_path`,
  and the bootstraps give it once. With several mediators medfit already
  stopped.
- The NDE and the INTref component are now averages over the data when
  the mediator model has a treatment-by-covariate product and the
  outcome model a treatment-by-mediator product
  ([\#797](https://github.com/data-wise/medfit/issues/797)). The average
  mediator value without treatment used the first product at the
  observed treatment. Recompute these effects. The TE adds the NIE,
  which holds where the covariate is 0, so center the covariate for the
  TE. If the outcome model also has a treatment-by-covariate product,
  the NDE holds where the covariate is 0 as well: center it for the
  average. A function-wrapped term with the treatment and another
  variable, such as `I(X * C)`, now stops there: write `X:C`.
- With a treatment-by-mediator product, the same functions now stop when
  the offset of a mediator model depends on the treatment or a mediator,
  such as `offset(0.5 * X)`
  ([\#794](https://github.com/data-wise/medfit/issues/794)). That part
  of the path was left out, so
  [`nie()`](https://data-wise.github.io/medfit/dev/reference/nie.md) was
  wrong. Put the term in the formula as a predictor instead. Not
  detected: a column computed beforehand, such as `d$z <- 0.5 * d$X`,
  and such an offset in a model without the product, whose
  [`nie()`](https://data-wise.github.io/medfit/dev/reference/nie.md) is
  still wrong.
- [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  with a treatment-by-mediator product and several mediators gives the
  same result for a named `mediator_models` list, such as
  `list(M2 = fit)`, as for an unnamed one. The name used to end up in
  the coefficient names:
  [`tidy()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  and [`confint()`](https://rdrr.io/r/stats/confint.html) lost the paths
  into the later mediators,
  [`tidy()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  and [`summary()`](https://rdrr.io/r/base/summary.html) had no standard
  error for any effect, and `confint(parm = "effects")` and
  [`joint_effects()`](https://data-wise.github.io/medfit/dev/reference/joint_effects.md)
  stopped with an error. The effect estimates were right.

### Ecosystem notes

- The `equations` property is additive and last in `MediationData`,
  `InteractionMediationData`, `SerialMediationData`,
  `ParallelMediationData` and `JointMediationData`. Code that copies one
  of these objects and replaces its estimates or data, such as pooling
  over imputations, should set `equations` to `NULL`.

## medfit 0.26.0

### Release summary

- A minor release (GitHub only; CRAN stays on hold at 0.21.3).
  [`anova()`](https://rdrr.io/r/stats/anova.html) of two sem engine
  two-level fits (experimental) gives a valid p-value for the test that
  one outcome’s level-2 variance is 0
  ([\#774](https://github.com/data-wise/medfit/issues/774)).
  [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
  warns when a bound on an untested parameter is active only at a refit
  ([\#748](https://github.com/data-wise/medfit/issues/748)). A
  constraint such as `a^2 == 0` no longer returns a wrong df and
  standard error
  ([\#777](https://github.com/data-wise/medfit/issues/777)), and a
  constraint with a zero gradient no longer stops the fit with an
  internal error
  ([\#752](https://github.com/data-wise/medfit/issues/752)).

### New features

- [`anova()`](https://rdrr.io/r/stats/anova.html) of two sem engine
  two-level fits (experimental) gives a valid p-value for the test that
  an outcome’s level-2 variance is 0. Compare a fit with
  `Y ~~ lower(0)*Y` in the `level: 2` block with one that has
  `Y ~~ 0*Y`. The p-value uses the 50:50 mixture of chi-square(0) and
  chi-square(1): half the chi-square(1) tail for a positive statistic,
  and 1 when the estimate is at its bound and the two fits agree (within
  1e-6 in the statistic). The printed table names the reference.
  Behavior change: for these pairs the p-value of a positive statistic
  is half its former value, `p_valid` is `TRUE` instead of `FALSE`, and
  `medfit_warning_twolevel_boundary` is not raised. `p_valid = TRUE`
  means the reference is right in large samples; with few clusters the
  test is conservative. A full fit without the declared bound, and every
  other test of a zero variance, keeps the ordinary p-value and the
  warning. The conditions are in
  [`?"SEMFit-methods"`](https://data-wise.github.io/medfit/dev/reference/SEMFit-methods.md).

### Bug fixes

- [`anova()`](https://rdrr.io/r/stats/anova.html) of two sem engine fits
  no longer refuses a nested pair because the models write a covariance
  in the other order (`X ~~ C` and `C ~~ X`) or list the predictors in
  another order (`X + C` and `C + X`). Single-level and two-level fits.
  No statistic or p-value changes.
- [`anova()`](https://rdrr.io/r/stats/anova.html) of two single-level
  sem engine fits now sets `p_valid = FALSE` and warns when the
  restricted fit ties two parameters by a repeated label and a bound or
  inequality on them is active, as it does for the same tie written as
  `a == s`. It no longer does so only because the restricted fit reuses
  the label of a dropped parameter.
- [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
  with a nonlinear constraint that has a zero gradient at the point
  judged (a flat branch of
  [`min()`](https://rdrr.io/r/base/Extremes.html) or
  [`max()`](https://rdrr.io/r/base/Extremes.html)) no longer stops with
  `missing value where TRUE/FALSE needed` or
  `infinite or missing values in 'x'`
  ([\#752](https://github.com/data-wise/medfit/issues/752)). A row that
  holds, or is violated by no more than the constraint tolerance, now
  counts as satisfied. A violated row stops with
  `medfit_error_no_convergence`, which names the constraint and its raw
  violation. Thanks to [@M-Colley](https://github.com/M-Colley)
  ([\#763](https://github.com/data-wise/medfit/issues/763)).
- [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
  no longer returns a wrong df and standard error for a constraint such
  as `a^2 == 0` when the estimate is already 0
  ([\#777](https://github.com/data-wise/medfit/issues/777)). The
  gradient of a square is 0 there, so the constraint was not counted:
  the df was one too low and the standard error of `a` was positive. The
  fit now matches the one with `a == 0`, or stops with
  `medfit_error_no_convergence` and suggests the linear form.
- [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
  now warns that its p-value is not valid when a bound or an inequality
  on an untested parameter is active at a refit but not at the fit
  (`cp < 0.1` that binds only once `b = 0`), as
  [`anova()`](https://rdrr.io/r/stats/anova.html) has done since 0.25.0
  ([\#748](https://github.com/data-wise/medfit/issues/748)). The
  constraint can inflate the statistic. Behavior change: such calls were
  silent. No statistic or p-value changes.
- A two-level model that fixes a level-2 variance at 0 (`Y ~~ 0*Y`), or
  whose estimate sits at a declared bound of 0, no longer stops because
  of rounding. The check now reads the level-2 residual matrix, where a
  fixed 0 is exact. Before, the sign of a rounding error near 1e-17
  decided, and about half of such fits stopped with
  `medfit_error_twolevel_inadmissible`. Fits that already returned are
  unchanged, except that a model which fixes a level-2 residual
  correlation at exactly 1 or -1 can now stop. Negative variances, and a
  zero variance with a nonzero covariance, still stop.
- The “optimization incomplete” error of
  [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
  now has class `medfit_error_no_convergence`, so a refit of
  [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
  that ends there gives an unresolved result (statistic `NA`, with a
  warning) instead of stopping.
- The error for a negative level-2 variance says how to declare a bound,
  and the “no start converged” error names a level-2 variance fixed at 0
  when it can leave slopes undefined.

## medfit 0.25.0

### Release summary

- A minor release (GitHub only; CRAN stays on hold at 0.21.3).
  [`AIC()`](https://rdrr.io/r/stats/AIC.html),
  [`BIC()`](https://rdrr.io/r/stats/AIC.html) and
  [`anova()`](https://rdrr.io/r/stats/anova.html) of several native
  two-level fits (experimental) now return a table once the fits pass
  same-data and nesting checks
  ([\#708](https://github.com/data-wise/medfit/issues/708)).
  [`anova()`](https://rdrr.io/r/stats/anova.html) of single-level sem
  engine fits flags a bound or inequality that is active only at the
  restricted fit, which changes `p_valid` for such pairs
  ([\#746](https://github.com/data-wise/medfit/issues/746)), and
  compares equality constraints by parameter instead of label name
  ([\#747](https://github.com/data-wise/medfit/issues/747)). The
  sign-feasibility test no longer drops feasible boxes at large
  parameter scale
  ([\#667](https://github.com/data-wise/medfit/issues/667)).

### New features

- [`AIC()`](https://rdrr.io/r/stats/AIC.html) and
  [`BIC()`](https://rdrr.io/r/stats/AIC.html) of two or more sem engine
  two-level fits (`fit_sem(cluster = )`, `TwoLevelMediationData` route;
  the two-level API stays experimental) now return a table instead of
  stopping. The fits must be of the same data: the same observed
  variables at each level, the same rows in the same order, and the same
  cluster assignment. Rows are compared on the model variables, as the
  single-level [`anova()`](https://rdrr.io/r/stats/anova.html) compares
  its data. Clusters are compared by first-appearance codes, so
  relabeling the cluster ids does not matter. Fits that fail a check
  stop with the new class `medfit_error_twolevel_incomparable`, a child
  of `medfit_error_twolevel_unsupported`, so a handler written for the
  0.24.x refusal still catches it. Its `check` field names the failed
  check (`"observed"`, `"rows"`, `"data"`, `"partition"`, and,
  defensively, `"estimator"`, `"weights"` and `"admissibility"`). The
  cluster assignment matters because a two-level likelihood counts a
  between-only variable once per cluster: two assignments of the same
  rows give likelihoods that are not comparable. Behavior change: calls
  that stopped in 0.24.x now return a table when the checks pass. A
  two-level fit mixed with a single-level fit or with a
  [`logLik()`](https://rdrr.io/r/stats/logLik.html) still stops with
  `medfit_error_twolevel_unsupported`, and the single-level
  [`AIC()`](https://rdrr.io/r/stats/AIC.html)/[`BIC()`](https://rdrr.io/r/stats/AIC.html)
  paths are unchanged. The refusal hint now says to compare two-level
  fits with each other and to test one fit with
  [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
  or
  [`twolevel_equal_indirect()`](https://data-wise.github.io/medfit/dev/reference/twolevel_equal_indirect.md).
  [`logLik()`](https://rdrr.io/r/stats/logLik.html) of one fit is
  unchanged ([\#708](https://github.com/data-wise/medfit/issues/708)).
- [`anova()`](https://rdrr.io/r/stats/anova.html) of two or more sem
  engine two-level fits is now the likelihood-ratio test
  ([\#708](https://github.com/data-wise/medfit/issues/708), S2b). It
  runs the same-data checks of
  [`AIC()`](https://rdrr.io/r/stats/AIC.html)/[`BIC()`](https://rdrr.io/r/stats/AIC.html),
  then checks level by level that the restricted fit is nested in the
  full one. A restriction at one level does not stand for the other, and
  a shared label counts across levels. A pair that is not nested, or
  that has equal degrees of freedom, stops with
  `medfit_error_twolevel_incomparable` (`check = "nesting"` or `"df"`).
  `Chisq diff` is -2 times the log-likelihood difference. `Chisq` is
  `NA` because medfit fits no saturated two-level model. A restricted
  fit that forces a level-2 variance to 0 puts the null on the boundary
  of the parameter space:
  [`anova()`](https://rdrr.io/r/stats/anova.html) raises the new classed
  warning `medfit_warning_twolevel_boundary` and sets the `p_valid`
  attribute to `FALSE`. It does the same for a bound or an inequality
  that only the restricted fit has and that is active there. A level-2
  variance of the restricted fit below 1% of its implied between plus
  within variance raises the new `medfit_warning_twolevel_near_boundary`
  and leaves `p_valid` alone. The 1% cut comes from
  [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
  and is not calibrated for
  [`anova()`](https://rdrr.io/r/stats/anova.html). A nonlinear
  constraint stops with `medfit_error_twolevel_unsupported`; to test
  whether the within and between indirect effects are equal, use
  [`twolevel_equal_indirect()`](https://data-wise.github.io/medfit/dev/reference/twolevel_equal_indirect.md).
  Behavior change: [`anova()`](https://rdrr.io/r/stats/anova.html) of
  two two-level fits stopped in 0.24.x and now returns a table; a mixed
  pair still stops, and the refusal message no longer ends in “yet”.

### Known limitations

- A two-level model that fixes a level-2 variance at exactly 0
  (`Y ~~ 0*Y` at level 2) can stop while it is fitted, with
  `medfit_error_twolevel_inadmissible`: the implied between covariance
  is then singular, and rounding can decide the admissibility check. It
  stopped in 26 of 60 simulated data sets.
  [`anova()`](https://rdrr.io/r/stats/anova.html) then has no restricted
  fit to test. No wrong result is returned.
- [`anova()`](https://rdrr.io/r/stats/anova.html) and
  [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
  treat one case differently
  ([\#748](https://github.com/data-wise/medfit/issues/748)). When a
  bound or inequality on an untested parameter is active only at the
  restricted fit, [`anova()`](https://rdrr.io/r/stats/anova.html) now
  warns and sets `p_valid` to `FALSE`;
  [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
  does not warn, as its help page says.

### Bug fixes

- [`anova()`](https://rdrr.io/r/stats/anova.html) of two sem engine fits
  now compares equality constraints by the parameters they constrain,
  not by label name
  ([\#747](https://github.com/data-wise/medfit/issues/747)). Before, a
  restricted fit that used the same label on another path (`a == 0.3`
  after swapping the labels `a` and `b`) passed as nested and got a
  p-value. Such a pair now stops as not nested, and so does a nonlinear
  equality or a `:=` definition that changed meaning. Pairs that were
  refused although they are nested are now tested: a renamed label, a
  path fixed at the value the larger fit constrains it to, an omitted
  path for `a == 0`, and one repeated label for `a == b`. Statistics of
  pairs that were tested correctly do not change. A nonlinear equality
  must be written the same way in both fits; an algebraic rewrite, also
  inside a `:=` definition, stops as not nested, the safe side.

- [`anova()`](https://rdrr.io/r/stats/anova.html) no longer accepts a
  fit without a mean structure as nested in a fit that bounds an
  intercept (`outcome ~ i*1` with `i < 0.05`). The intercepts such a fit
  leaves out are free, not 0, so the bound is not kept.

- [`anova()`](https://rdrr.io/r/stats/anova.html) of two sem engine fits
  now flags a bound or inequality that is active only at the restricted
  fit ([\#746](https://github.com/data-wise/medfit/issues/746)). Before,
  when the restricted fit had a bound or inequality row that the larger
  fit lacked or held inactive,
  [`anova()`](https://rdrr.io/r/stats/anova.html) returned
  `p_valid = TRUE` and no warning. The null then lies on the boundary of
  the parameter space, and the statistic is not chi-square(df). The
  tested set now includes such rows:
  [`anova()`](https://rdrr.io/r/stats/anova.html) raises the boundary
  warning and returns `p_valid = FALSE` (the classed
  `medfit_warning_twolevel_boundary` for two-level fits). A row is not
  counted when the larger fit holds it active too: a bound on the same
  row with the same limits, or an inequality with the same text on the
  same rows. Not flagging a row that is active at both fits is an
  approximation, and it is not exact even for a Gaussian model; the
  simulated test size of 0.050 to 0.054 holds only for the settings
  checked. On `mediation_demo`, three pairs now warn: `a > 0.9` with
  `cp == 0` (LR 16.79824), a shared `cp < 0.05` with `b == 0` (LR
  167.6522), and `b < a` with `cp == 0` (LR 4.979428). The statistic and
  the p-value are unchanged; only `p_valid` and the warning move.
  Behavior change: a call that silently returned `p_valid = TRUE` now
  warns and returns `FALSE`.

  Which pairs are accepted also changes. A linear inequality of the
  larger model counts as kept only when the restricted fit holds the
  same constraint. The same text on swapped labels (`b > a` with `a` and
  `b` exchanged) is the reverse constraint, so the pair is refused as
  not nested instead of tested (before: LR 4.9794, `p_valid = TRUE`).
  The same holds for a nonlinear inequality on swapped labels and for a
  changed `:=` definition (`d := b - a` against `d := a*b`, both
  `d > 0`). A path the restricted fit omits counts as fixed at 0: a
  bound of the larger fit that excludes 0 (`cp > 0.02` with the path
  dropped) is refused, and a bound that equals 0 is the boundary. A
  label tie in the restricted fit does not make a nested inequality look
  moved (`b > a` against a fit with `cp` tied to `a` is tested, LR
  7.182402, `p_valid = TRUE`). Both the single-level and the two-level
  path also flag a restricted fit that fixes a parameter at a value
  equal to a bound of the larger fit, where the larger fit frees it
  (found in the review of
  [\#745](https://github.com/data-wise/medfit/issues/745)); a value
  strictly inside the bound stays valid. A bound at the lower end in the
  larger fit and at the upper end in the restricted fit is a different
  bound, so a null on the upper end is flagged. A two-level slope fixed
  or omitted against a full bound of 0 is flagged, and a two-level pair
  with two boundary causes raises one classed warning that names both. A
  nonlinear inequality that is active at the restricted fit but has no
  usable gradient there (a flat row or a non-finite entry) is flagged
  whichever parameter is tested.

  How two constraints are compared: with no tolerance anywhere. A
  constraint is the same as another only when it is proved the same, not
  probed. Two nonlinear constraints are the same when they are the same
  tree after changes that are exact in IEEE arithmetic: constant
  subtrees folded to the double the fitter computes, the two operands of
  one `+` or `*` swapped, and a positive constant factor of the whole
  function dropped. A linear inequality needs equal unnormalized
  coefficients or an exact power-of-two scale. So `+ 1` and
  `+ 1.0000000000005` are two constraints, as are `(x*y)*z` and
  `x*(y*z)` and any algebraic rewrite (`a*a` for `a^2`, `2*(a*b) - 0.02`
  for `a*b - 0.01`). Such pairs are refused as not nested, the safe
  side: two functions can agree at every point tried and differ
  elsewhere, as `min(1, 10 - a)` and `min(1, 11 - a)` do. An identical
  constraint is never refused for a tiny coefficient. A fixed value or
  an omitted path is compared to a bound exactly, so an omitted path
  does not satisfy a bound of 5e-13, and a value that is not the bound
  is not at it. Whether a nonlinear inequality is active at the
  restricted fit depends on its distance to the boundary in parameter
  units, not on its scale. On the bound route, a parameter table that
  does not line up with its rows is refused as not nested. A warning
  cause is no longer dropped or doubled when a label is reused or ties
  several rows. `0 < d` written in both fits matches through a factor as
  `d > 0` does (a leading `0 -` is looked through). For a defined
  parameter such as `d := a*b`, `d > 0` in one fit and `0 < d` in the
  other is still refused as not nested; on a path label both spellings
  are the same bound. Decimal coefficients map through a label tie
  exactly: `0.1*a + 0.2*b` with `b` tied to `a` is matched by summing
  the parsed literals, and unequal decimals (`0.21` against `0.2`) still
  refuse. Known limits, recorded in the
  [\#708](https://github.com/data-wise/medfit/issues/708) spec: a
  positive factor outside 2^-50 to 2^50 is not dropped and refuses, and
  a signed zero is not told apart.

- The sign branch of a product of parameters in the native sem engine is
  now empty, not `NA`, when a factor’s magnitude has a lower bound of
  `Inf` (`lb = Inf` on a positive factor, `ub = -Inf` on a negative
  one). Such a factor has no finite value, and the log sums became
  `Inf + -Inf`. No caller in the package passed such bounds
  ([\#743](https://github.com/data-wise/medfit/issues/743)).

- The sign-feasibility test for a product of parameters in the native
  sem engine could wrongly report that no sign pattern is feasible when
  the bounds of one factor are huge and the bounds of another tiny
  ([\#667](https://github.com/data-wise/medfit/issues/667)). The test,
  `.sem_sign_bounds()`, runs when an equality constraint fixes a product
  of two parameters to a nonzero value, as in `a * b == 0.2`, and the
  fit searches its two sign branches. Its rounding margin ignored the
  size of the individual bound logs, which cancel in the sum: in a scan
  of 131,728 boxes, 911 feasible ones were dropped as empty at large
  parameter scale. The margin now grows with those logs. A feasible box
  is never dropped, and a box infeasible by more than about 23 eps times
  the largest log (about 3.5e-12 on the log scale at a factor of 2^1000)
  is always dropped. A box in between may be dropped or kept, and a kept
  box goes to the solver. A box infeasible by less than the margin is
  now kept and sent to the solver instead of being proved empty, so the
  branch of such a box can move from `proved_empty` to a solver outcome;
  no feasible branch is lost. No exported function, argument or message
  changed.

## medfit 0.24.2

### Release summary

- A patch release (GitHub only; CRAN stays on hold at 0.21.3). It fixes
  the predictor lists of a no-intercept lm/glm extraction
  ([\#650](https://github.com/data-wise/medfit/issues/650)), several
  bootstrap edge cases (a single numeric cluster id, a named scalar
  statistic, names under `parallel = TRUE`, the caller’s random numbers
  under Box-Muller) and the
  [`glance()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  cluster size of a saved two-level fit
  ([\#711](https://github.com/data-wise/medfit/issues/711)), and the
  website menus are no longer cut off at 280px. No estimate, standard
  error or interval of a fit or a bootstrap that ran correctly before
  changes.

### Bug fixes

- [`bootstrap_mediation()`](https://data-wise.github.io/medfit/dev/reference/bootstrap_mediation.md)
  review follow-ups
  ([\#711](https://github.com/data-wise/medfit/issues/711)). A cluster
  bootstrap with a single numeric cluster id (for example `7`) resampled
  from `1:7`; it now resamples that one cluster. A named scalar
  statistic (`coef(fit)["x"]`) no longer fails the cluster route (the
  extraction of `"estimate"` found `estimate.x`). `boot_estimates` no
  longer keeps the names of a named statistic under `parallel = TRUE`,
  so it is identical to the sequential result. Under
  `RNGkind(normal.kind = "Box-Muller")` the parametric, nonparametric
  and cluster routes discard the caller’s cached normal draw in every
  path (also after a statistic that draws), so the caller’s later normal
  draws no longer depend on `parallel`; this limit is now stated in
  [`?bootstrap_mediation`](https://data-wise.github.io/medfit/dev/reference/bootstrap_mediation.md).
- [`AIC()`](https://rdrr.io/r/stats/AIC.html) and
  [`BIC()`](https://rdrr.io/r/stats/AIC.html) ignore a forged
  `medfit_basis` attribute whose `fixed_x` is not atomic instead of
  failing.
  [`glance()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  of a native two-level fit saved by 0.23.x counts only the observed
  clusters when the stored cluster ids are a factor with an unused level
  (it reported `cluster_size_min = 0`).
- [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  on a single-mediator lm/glm fit without an intercept (`M ~ 0 + X + C`)
  no longer drops the first real predictor from `@mediator_predictors`
  and `@outcome_predictors`: the intercept is now removed by name, as
  the serial, parallel, four-way and regmedint extractors already did.
  Paths and `@vcov` were not affected; code that read the predictor
  lists (for example probmed’s `pmed()`, which stopped for lack of the
  treatment) now gets the full set. Thanks to
  [@hanming5](https://github.com/hanming5)
  ([\#650](https://github.com/data-wise/medfit/issues/650)).

### Documentation

- The website’s navbar menus are no longer cut off at 280px: the height
  cap that pkgdown’s Bootstrap sets on dropdown menus is lifted to the
  window height on desktop and removed in the collapsed phone navbar. At
  1280x800 the Models menu showed 36% of its entries and Guides 46%; at
  that size Guides now shows all of them and Models 95%.

## medfit 0.24.1

### Release summary

A documentation-only GitHub release (CRAN stays on hold at 0.21.3): no
function returns a different result from 0.24.0. It adds cookbook recipe
26 and brings the pages for the sem engine’s two-level route, the
methods article, the glossary and the Reference Card in line with the
code.

### Documentation

- Cookbook recipe 26 fits a two-level model with the sem engine
  (`fit_sem(cluster = )`) and tests the indirect effect at one level; it
  also shows the cluster bootstrap of a native two-level fit with a
  hand-written `statistic_fn`, because
  [`twolevel_statistic()`](https://data-wise.github.io/medfit/dev/reference/twolevel_statistic.md)
  builds the refit callback from a `lavaan` fit only. The two-level page
  has the same note.
- The pages say that
  [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  of a `fit_sem(cluster = )` fit with two or more mediators returns
  `TwoLevelParallelMediationData` (experimental, 0.20.0), as a two-level
  `lavaan` fit does; the page also lists the one nonlinear row the
  native two-level route admits (`a_w*b_w == a_b*b_b`) and the condition
  classes of its other refusals.
- The glossary defines FIML, starts, admissible and inadmissible, and
  the bootstrap replicate, failed share and extreme endpoints; the
  Reference Card lists the bootstrap options (`seed`, `parallel`,
  `ncores`), `med(boot = TRUE)` and the two-level, scaled-statistic and
  FIML warnings; the README function table lists
  [`sem_control()`](https://data-wise.github.io/medfit/dev/reference/sem_control.md),
  [`compare_lr()`](https://data-wise.github.io/medfit/dev/reference/compare_lr.md),
  [`twolevel_statistic()`](https://data-wise.github.io/medfit/dev/reference/twolevel_statistic.md)
  and
  [`twolevel_equal_indirect()`](https://data-wise.github.io/medfit/dev/reference/twolevel_equal_indirect.md).
- Version labels: the rows and callouts for the 0.24.0 bootstrap and
  comparison changes say 0.24.0, the start page no longer points to the
  `dev` branch for them, and the troubleshooting page names the versions
  the estimator and bootstrap examples need.

## medfit 0.24.0

### Release summary

A GitHub release (CRAN stays on hold at 0.21.3). It makes a bootstrap
that draws random numbers reproducible for any `ncores`, adds
diagnostics for bootstrap replicates that cannot support an interval,
stops [`anova()`](https://rdrr.io/r/stats/anova.html),
[`AIC()`](https://rdrr.io/r/stats/AIC.html) and
[`BIC()`](https://rdrr.io/r/stats/AIC.html) from comparing native
two-level fits, fixes two-level and cluster-bootstrap defects, and
brings the documentation site in line with the code. See “Behavior
change” for the results that differ from 0.23.1.

### New features

- [`bootstrap_mediation()`](https://data-wise.github.io/medfit/dev/reference/bootstrap_mediation.md)
  now warns, with class `medfit_warning_bootstrap_extreme_endpoints`,
  when the valid replicates cannot support the requested interval: an
  interval probability `alpha` needs `1 < (R + 1) * alpha < R` for `R`
  non-missing replicates, the rule of `boot::norm.inter()`. A 95%
  interval needs at least 40 valid replicates.
  [`confint()`](https://rdrr.io/r/stats/confint.html) on a
  `BootstrapResult` warns the same way when it recomputes the interval
  at a level other than the stored one and the stored replicates cannot
  support that level (the stored interval itself warned when
  [`bootstrap_mediation()`](https://data-wise.github.io/medfit/dev/reference/bootstrap_mediation.md)
  built it). `med(boot = TRUE)` warns too, through
  [`bootstrap_mediation()`](https://data-wise.github.io/medfit/dev/reference/bootstrap_mediation.md).
  The interval itself is unchanged
  ([\#688](https://github.com/data-wise/medfit/issues/688)).
- The warning for failed bootstrap replicates now has class
  `medfit_warning_bootstrap_failed` and reports the share of the
  requested replicates that failed, for example
  `(10 of 100 replicates, 10%)`
  ([\#688](https://github.com/data-wise/medfit/issues/688)).

### Behavior change

- [`bootstrap_mediation()`](https://data-wise.github.io/medfit/dev/reference/bootstrap_mediation.md)
  with a `statistic_fn` that draws random numbers now gives the same
  replicates for any `ncores`, and for a sequential run
  ([\#686](https://github.com/data-wise/medfit/issues/686), ADR N-6).
  Each task runs under a seed drawn in the parent after the resamples,
  so a statistic that does not draw keeps its replicates exactly.
  Behavior change: a seeded run of a statistic that draws gives
  different replicates from 0.23.x (sequential runs included). The
  caller’s random number state after a bootstrap also differs from
  0.23.x for every statistic, drawing or not, except with
  `method = "plugin"`, which draws nothing: it advances by the task-seed
  draws, and the replicates no longer advance it. Only the one
  point-estimate call still does. So a second
  [`bootstrap_mediation()`](https://data-wise.github.io/medfit/dev/reference/bootstrap_mediation.md)
  call without `seed =` gives different results from 0.23.x.
- [`bootstrap_mediation()`](https://data-wise.github.io/medfit/dev/reference/bootstrap_mediation.md)
  with the default `ci_level = 0.95` and fewer than 40 valid replicates
  now warns, with class `medfit_warning_bootstrap_extreme_endpoints`
  (see New features). Code that runs a small bootstrap under
  `options(warn = 2)` or `expect_no_warning()` (a test in a package that
  calls
  [`bootstrap_mediation()`](https://data-wise.github.io/medfit/dev/reference/bootstrap_mediation.md)
  or `med(boot = TRUE)` with `n_boot` below 40) now fails: raise
  `n_boot` to at least 40, or muffle that class. The interval itself is
  unchanged.
- [`anova()`](https://rdrr.io/r/stats/anova.html), and
  [`AIC()`](https://rdrr.io/r/stats/AIC.html) and
  [`BIC()`](https://rdrr.io/r/stats/AIC.html) of several fits, now
  refuse a native two-level fit (`fit_sem(cluster = )`, experimental)
  with the `medfit_error_twolevel_unsupported` error, mixed with a
  single-level fit included. They compared fits to different data
  without noticing: nothing checked the cluster assignment, the retained
  rows or the observed variables, and the nesting check could not tell
  the two levels apart, so a different cluster partition, swapped
  level-specific restrictions or a dropped cross-level label tie got a
  likelihood-ratio table
  ([\#670](https://github.com/data-wise/medfit/issues/670)). Behavior
  change, a correctness fix: such calls used to return a table, and now
  stop. The two-level API is experimental, so there is no deprecation
  period. For a likelihood-ratio test on one fit use
  [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
  or
  [`twolevel_equal_indirect()`](https://data-wise.github.io/medfit/dev/reference/twolevel_equal_indirect.md),
  which refit on the fit’s own data and clusters.
  [`AIC()`](https://rdrr.io/r/stats/AIC.html),
  [`BIC()`](https://rdrr.io/r/stats/AIC.html),
  [`logLik()`](https://rdrr.io/r/stats/logLik.html) and
  [`nobs()`](https://rdrr.io/r/stats/nobs.html) of a single two-level
  fit are unchanged, except that a fit with a nonlinear equality
  constraint now counts it in `df` (see the bug fixes below).
  Comparisons of two-level fits to the same data, behind those checks,
  are planned. medfit’s own
  [`anova()`](https://rdrr.io/r/stats/anova.html),
  [`AIC()`](https://rdrr.io/r/stats/AIC.html) and
  [`BIC()`](https://rdrr.io/r/stats/AIC.html) of several fits apply the
  comparability checks that exist for them, and refuse a two-level fit
  because the checks that would make such a comparison valid (same rows,
  same cluster assignment, nesting level by level) do not exist yet. A
  function from another package that builds a test or an
  information-criterion table from
  [`logLik()`](https://rdrr.io/r/stats/logLik.html) and
  [`nobs()`](https://rdrr.io/r/stats/nobs.html) of each fit runs none of
  medfit’s checks and can return a number for fits on different rows or
  cluster partitions, or for non-nested fits (see `?SEMFit-methods`).
  Detail: [`anova()`](https://rdrr.io/r/stats/anova.html) of a two-level
  fit and a bounded-FIML fit now raises the classed
  `medfit_error_twolevel_unsupported` error in either argument order;
  before, the bounded-FIML refusal, an error without a medfit class,
  came first.
- [`logLik()`](https://rdrr.io/r/stats/logLik.html) of a `SEMFit` now
  carries the likelihood kind and data set it came from (an advisory
  `medfit_basis` attribute: whether the fit is two-level, its `fixed_x`
  set, its row count and its cluster assignment). medfit’s own
  [`AIC()`](https://rdrr.io/r/stats/AIC.html) and
  [`BIC()`](https://rdrr.io/r/stats/AIC.html) read the two-level flag
  and the `fixed_x` set when a
  [`logLik()`](https://rdrr.io/r/stats/logLik.html) is passed beside a
  fit: they refuse the [`logLik()`](https://rdrr.io/r/stats/logLik.html)
  of a native two-level fit (`medfit_error_twolevel_unsupported`) and
  one whose `fixed_x` set differs from the fits’ (the existing
  “different `fixed_x` sets” refusal, or, when a `SEMFit` argument has a
  `fixed_x` set, the conditional-likelihood refusal that already came
  first). Behavior change, a correctness fix:
  `AIC(fit, logLik(other_fit))` used to return a table that ranked a
  joint likelihood against a conditional one, or a two-level likelihood
  against another, and now stops. The value, `df` and `nobs` of
  [`logLik()`](https://rdrr.io/r/stats/logLik.html) are unchanged.
  Nothing else about that
  [`logLik()`](https://rdrr.io/r/stats/logLik.html) is compared; among
  the cases that stay unchecked are a
  [`logLik()`](https://rdrr.io/r/stats/logLik.html) with a different row
  count, one from a fit with different observed variables (a product
  column included), one from a bounded FIML fit against listwise fits of
  the same rows, `AIC(logLik(a), logLik(b))` (base R returns one number
  for the first), a first argument that is not a `SEMFit`, a function
  from another package that reads
  [`logLik()`](https://rdrr.io/r/stats/logLik.html) and
  [`nobs()`](https://rdrr.io/r/stats/nobs.html), a
  [`logLik()`](https://rdrr.io/r/stats/logLik.html) that has lost the
  attribute (after [`unclass()`](https://rdrr.io/r/base/class.html) or
  arithmetic on it), and an object whose own
  [`logLik()`](https://rdrr.io/r/stats/logLik.html) method returns the
  [`logLik()`](https://rdrr.io/r/stats/logLik.html) of another fit (the
  attribute is read from the argument itself)
  ([\#670](https://github.com/data-wise/medfit/issues/670)).

### Bug fixes

- The native SEM optimizer no longer calls a user bound the solver
  floor. A variance at a user upper bound, or at a user lower bound at
  least as strict as the solver floor, now warns “variance is at the
  user’s upper bound” (or “lower bound”; “variances are” for several);
  `solver floor` is kept for a variance active at the floor itself, and
  a fit with both kinds gives one warning for each (a variance at the
  floor with a user upper bound within the same window gets both). The
  floor warning now also reads “variances are” for several. A variance
  within the window of both user bounds is named at the nearer one (the
  upper one on a tie). As before, these warnings cover only the
  variances in a nonlinear constraint that the solver floors, those
  whose upper bound is above the floor; an active bound on any other
  variance gives no warning and is listed under “Active bounds” by
  [`summary()`](https://rdrr.io/r/base/summary.html). Only the warning
  wording changes: estimates, standard errors, log-likelihood and status
  are unchanged
  ([\#685](https://github.com/data-wise/medfit/issues/685), ADR N-2).
- `bootstrap_mediation(cluster = )` now refuses a cluster column that
  holds a missing id (`NA`, `NaN` or an explicit `NA` factor level) with
  the `medfit_error_bootstrap_cluster` error. A resample that drew the
  missing id had no rows for it, without a warning, so the replicates
  mixed sample sizes
  ([\#687](https://github.com/data-wise/medfit/issues/687)). Drop those
  rows first.
- A native two-level fit refuses a numeric cluster column that holds
  `NaN` again, with the `medfit_error_twolevel_cluster` error. The
  explicit-`NA`-level check of
  [\#679](https://github.com/data-wise/medfit/issues/679) had turned
  `NaN` into the string `"NaN"`, which passed, and the fit then failed
  with a misleading ledger error
  ([\#684](https://github.com/data-wise/medfit/issues/684)).
- `bootstrap_mediation(cluster = )` no longer drops a cluster whose id
  is the empty string. Each resample that drew the cluster lost its
  rows, without a warning, so the replicates and the interval were wrong
  ([\#680](https://github.com/data-wise/medfit/issues/680)).
- A native two-level fit now refuses a factor cluster column that holds
  a missing id in an explicit `NA` level (`factor(x, exclude = NULL)`),
  with the same `medfit_error_twolevel_cluster` error as an ordinary
  `NA` id. The level passed the check before, because
  [`is.na()`](https://rdrr.io/r/base/NA.html) is `FALSE` for it, and the
  fit then failed with a misleading optimizer error
  ([\#679](https://github.com/data-wise/medfit/issues/679)).
- `twolevel_equal_indirect(n_boot = )` no longer reports a bootstrap
  p-value of 1 when no replication resolves. With zero valid
  replications `boot$p.value` is now `NA` with a
  `medfit_warning_twolevel_equal_bootstrap_failed` warning, and
  [`print()`](https://rdrr.io/r/base/print.html) says that no
  replication resolved. Results with at least one valid replication are
  unchanged ([\#672](https://github.com/data-wise/medfit/issues/672)).
- `TwoLevelParallelMediationData` now rejects a mediator named `total`.
  The name is the aggregate row of
  [`decompose()`](https://data-wise.github.io/medfit/dev/reference/decompose.md)
  and the aggregate contrast flag, so such a mediator made the aggregate
  contrast come back `NA` and produced two rows named `total`. Rename
  the mediator (experimental API,
  [\#674](https://github.com/data-wise/medfit/issues/674)).
- [`glance()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  on a native two-level fit no longer counts a cluster that listwise
  deletion removed. With a factor cluster column, `n_clusters` included
  the unused level and `cluster_size_min` could be 0; the fitter now
  drops unused cluster levels, so every count of clusters agrees
  ([\#673](https://github.com/data-wise/medfit/issues/673)).
- Native two-level fits with a nonlinear equality constraint (for
  example `a_w * b_w == a_b * b_b`) now count that constraint in the
  model degrees of freedom, `npar`, `AIC` and `BIC`. The constraint was
  omitted before, so these numbers matched the unconstrained fit
  ([\#671](https://github.com/data-wise/medfit/issues/671)).

### Website and documentation

- The install, getting-started, start-here and upgrade pages no longer
  say that CRAN carries 0.3.2. They say that CRAN published 0.21.3 on
  2026-11-28 and that the `"MLF"`, `"MLM"`, `"MLMV"` and `"MLMVS"`
  estimators need 0.23.0 or later. The upgrade guide gains a note for
  readers coming from 0.21.3 and rows for the changes above.
- The bootstrap article explains how to read the failed-replicate and
  extreme-endpoint warnings. It and the computation-algorithms and 0.11
  pages now say that a statistic that draws random numbers is inside the
  `ncores` seed guarantee.
- The sem engine guide lists the ML-family estimators and their
  refusals, and the parallel and serial forms of bounded FIML, where it
  said “ML only” and one random-X model. The reference card and the
  lavaan comparison say that
  [`anova()`](https://rdrr.io/r/stats/anova.html) and
  [`AIC()`](https://rdrr.io/r/stats/AIC.html)/[`BIC()`](https://rdrr.io/r/stats/AIC.html)
  of several fits refuse a native two-level fit. The introduction counts
  the ten exported classes.
- The reference pages for
  [`tidy()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)/[`glance()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  methods, the lavaan arguments of
  [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  and the reserved mediator name are added or corrected,
  `citation("medfit")` takes its title and year from the package
  metadata, and the troubleshooting guide lists the warnings and errors
  of the bound, scaled-statistic, conditional-likelihood and two-level
  cases with a test that triggers each one. The release gates reject
  stale pre-release wording in the pages and NEWS, a phrase wrapped
  across lines included.

### Maintainer workflow

- The final-gates stage picks verification tier 1 or 2 from the diff,
  and the dev-PR verification tiers are documented in
  `scripts/README.md`. Gate tolerance sources (ADR N-7), frozen
  optimizer fixtures (N-9), the MLM trace-ratio cutoff (N-11), the
  extreme-scale fixture (N-1) and `ncores` invariance (N-6) have checks.

## medfit 0.23.1

### Website and documentation

- The homepage puts the worked mediation results next to the example
  code and adds quick links to installation, release notes and the
  function reference.
- GitHub and CRAN badges include a CRAN downloads count from the RStudio
  CRAN mirror. Screen readers receive badge values when available and
  descriptive labels otherwise. Homepage model links have larger
  targets.
- The probmed comparison documents the single-mediator workflow in the
  tagged 0.5.0 release, including its probability-scale intervals.

### Maintainer workflow

- A push to main builds and publishes the release site. Manual recovery
  is guarded, and a release check verifies the live site’s source and
  key files.
- The full local source suite offers an opt-in two-worker runner.
  Eligible roadmap and status edits can reuse matching full pre-merge
  evidence.

## medfit 0.23.0

### Release summary

- Saturated models with a single observed variable now retain the
  derivative matrix dimensions needed for expected information and MLM,
  MLMV and MLMVS standard errors, with or without a mean structure.
- Summaries saved before the Settings table was introduced print without
  a warning by default. An explicit table request explains how to
  regenerate the summary from the fit.
- If you used MLR with only some exogenous variables fixed in versions
  0.21.0 through 0.22.2, refit those models to update the scaled
  chi-square, scaling factor and p-value. This correction applies to
  single models. [`anova()`](https://rdrr.io/r/stats/anova.html) and
  [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
  still use the ordinary ML difference.
- The native SEM engine adds MLF, MLM, MLMV and MLMVS options. Fit
  summaries explain which settings can change results relative to
  lavaan. The website adds a worked example and light and dark themes.

### Behavior change

- **The scaled statistic of `estimator = "MLR"` was wrong with a partial
  `fixed_x` subset; it is now correct, and `"MLM"`, `"MLMV"` and
  `"MLMVS"` run that case.** For the maintainers of dependent packages
  and users of `fit_sem(estimator = "MLR")` or
  `fit_mediation(engine = "sem", engine_args = list(estimator = "MLR"))`
  with a `fixed_x` that fixes only some of the exogenous observed
  variables (a character subset, or the unset default when the model
  writes `~1` or `~~` on some, not all, of them), releases 0.21.0 to
  0.22.2 returned a wrong `chisq_scaled`, `scaling_factor` and
  `p_value_scaled` (on the dataset used to develop the fix, a scaling
  factor of 2.3 where lavaan’s equivalent model gives 0.8947 and an
  independent hand derivation 0.8947; on 24 review datasets the released
  factor was 1.57 to 2.36 where lavaan’s equivalent model gave 0.96 to
  1.30). The cause: each covariance between a fixed and a free exogenous
  variable is held at its sample value, an estimated quantity, and the
  scaled statistic did not count it as one. The fix counts each as one
  nuisance parameter (formulas in the Methods and Formulas article for
  the sem engine); the factor, the scaled statistic and its p-value now
  equal lavaan’s recast model (each free exogenous variable regressed on
  the fixed ones, with `fixed.x = TRUE`; lavaan has no partial
  `fixed.x`) and an independent hand derivation to about `1e-6`. It is a
  correctness fix of a released estimator, so it has no deprecation
  period; the release that carries it is a minor version (0.23.0).
  - **What changes and what does not.** Only `chisq_scaled`,
    `scaling_factor` and `p_value_scaled` of an `"MLR"` fit with a
    partial `fixed_x` subset change. Every result with `fixed_x = TRUE`,
    `FALSE` or a vector naming every exogenous variable is bit-identical
    to before (360 fits compared with 0.22.2.9000 before the change:
    `"ML"`, `"MLR"`, `"MLM"`, `"MLMV"` and `"MLMVS"`, both mean
    structures, four models including a latent one), and the plain
    `chisq`, `df`, `p_value`, the estimates and the standard errors of a
    partial subset do not change either. The `"MLR"` factor does not
    depend on which saturated exogenous moments are fixed (a partial
    subset, `fixed_x = TRUE` and `FALSE` agree to `2e-8`).
  - **`"MLM"`, `"MLMV"` and `"MLMVS"` accept a partial subset in an
    observed-variable recursive model.** They refused every partial
    subset (`medfit_error_mlm_fixed_x`, `medfit_error_mlmv_fixed_x`,
    `medfit_error_mlmvs_fixed_x`); the unset default that resolves to a
    partial subset (a `~1` or `~~` statement on some exogenous
    variables) now runs for them too. Still refused with the same
    classes (`TRUE`, `FALSE` and a full vector are as before):
    - a partial subset in a model with a latent variable or a
      nonrecursive path, before any fit. The check ignores a path fixed
      at 0 (`0*y`), so such a model counts as recursive; a path fixed at
      a nonzero value still refuses. The refusal message says that the
      scaled statistic “is defined for a partial subset only in an
      observed-variable recursive model”;
    - a fixed or tied mean of a free exogenous variable that is paired
      with a fixed one (`z ~ 0*1`, a constant, or a label that a
      constraint or another row uses), after the fit and before any
      result is returned. This is a scope limit, not a wrong number: the
      engine restricts the marginal mean of `z`, and it equals lavaan’s
      recast model when that is written with the same restriction
      (`z ~ i*1 + g*x`, `i + g * xbar == c`, `xbar` the sample mean of
      the fixed variable) to about `2e-7` in the few cases checked,
      while the naive recast that fixes the conditional intercept is a
      different model (for example `"MLR"` 0.882 against 0.808, `"MLM"`
      0.714 against 0.793). That restriction is validated on a handful
      of cases only, so it is not admitted; lavaan is not shown to
      disagree. The message says the mean “is fixed or constrained,
      which is outside the validated case (leave the mean free)”. A free
      mean that is labeled but used in no constraint runs;
    - a safety check after the fit, that the fixed-free covariances at
      their sample values are stationary for the model that estimates
      them (gradient at most `1e-6`). No real model tripped it (at most
      `2.5e-9` over 19 shapes).
  - **`"MLR"` outside that case returns `NA`, with a warning.** When a
    partial subset has a fixed-free covariance and the model has a
    latent variable or a nonrecursive path, a fixed or tied mean of a
    paired free exogenous variable, or fails the stationarity check,
    `chisq_scaled`, `scaling_factor` and `p_value_scaled` are `NA` with
    one classed warning `medfit_warning_mlr_fixed_x` (parent class
    `medfit_warning_mlr`), and `fit@diagnostics$mlr$unsupported` holds
    the reason text; the plain `chisq`, the estimates and the standard
    errors are unchanged. Before, the number was wrong and nothing said
    so. The `Settings:` table of
    [`summary()`](https://rdrr.io/r/base/summary.html) and the
    [`print()`](https://rdrr.io/r/base/print.html) line still name the
    Yuan-Bentler test for such a fit; the `NA` is reported only by this
    warning. A latent model whose partial subset leaves no fixed-free
    covariance (for example a written variance `w ~~ 1*w` on the free
    variable) runs for `"MLR"` and equals lavaan (`3.9e-7` over 6
    seeds); `"MLM"`, `"MLMV"` and `"MLMVS"` still refuse that shape
    before the fit, which is conservative (with the check bypassed they
    equal lavaan to `2.5e-6`).
  - **A degenerate numerator is `NA` for `"MLR"` too.** `"MLR"` now has
    the guard `"MLM"`, `"MLMV"` and `"MLMVS"` have: when
    `tr(A1^-1 B1) - tr(E^-1 B0)` is not finite or at roundoff level, the
    three scaled fields are `NA` with one
    `medfit_warning_mlfamily_degenerate` (also
    `medfit_warning_mlfamily`) that names the traces, and
    `fit@diagnostics$mlr$degenerate` is set. Ordinary fits are unchanged
    and silent (288 ordinary partial-subset fits raised none).
  - **Calibration, measured.** The tests are as calibrated with a
    partial subset as the same test with every exogenous variable fixed.
    A mediation model with two fixed and two free exogenous variables,
    errors from a lognormal scale mixture, t(3), a skewed chi-square or
    heteroskedastic, alpha = 0.05, 1,000 replications per cell (300 at
    `n = 10000`): the null rejection rate of `"MLR"` was 0.054 to 0.077
    over eight cells at `n = 500` and `2000`, with the 95% Wilson
    interval excluding 0.05 in four of them (0.068 to 0.077), and it
    falls with `n` (0.077, 0.060 and 0.057 at `n = 500`, `2000` and
    `10000` for the mixture). That mild liberal rejection is lavaan’s
    own Yuan-Bentler behavior and not a property of the fix: the
    engine’s `"MLR"` decision equaled lavaan’s `"MLR"` on the recast
    model in all 8,000 paired datasets (0 discordant), and its counts
    equaled `"MLR"` with every exogenous variable fixed and lavaan’s
    `"MLR"` with `fixed.x = FALSE`. `"MLM"` and `"MLMV"` contained 0.05
    in every cell. Power against an omitted path of 0.15 at `n = 2000`
    was 0.83 to 0.97 for the scaled tests, equal to lavaan’s. A second
    study with errors of kurtosis about 36 (500 replications) gave 0.082
    to 0.127 for `"MLR"` (identical to `"MLR"` with every exogenous
    variable fixed) and intervals containing 0.05 for `"MLM"`, `"MLMV"`
    and `"MLMVS"` in 16 of 18 cells (the two others, `"MLMV"` and
    `"MLMVS"` at `n = 500`, were conservative at 0.026). The plain ML
    test rejected 0.11 to 0.20 there.
  - **Documented, not refused: a free exogenous variable’s own mean and
    variance standard errors.** With a partial subset the engine holds
    the fixed-free covariances as known, so the standard error of a free
    exogenous variable’s own mean or variance is conditional on the
    fixed variables. The mean standard error equals lavaan’s standard
    error of the fitted mean at the sample means of the fixed variables
    (the recast model with centered predictors), not the raw-x intercept
    standard error (0.988 to 1.013 of it), and is 0.906 to 0.941 of the
    marginal one in the cases measured; the variance standard error was
    up to 16 percent below the marginal one (up to 17 percent for
    `"ML"`, which behaved this way before). Paths, endogenous intercepts
    and residual variances are unaffected. `"MLM"`, `"MLMV"` and
    `"MLMVS"` now report these standard errors for a partial subset; use
    `fixed_x = FALSE` for the marginal values.

### New features

- **[`summary()`](https://rdrr.io/r/base/summary.html) and
  [`print()`](https://rdrr.io/r/base/print.html) of a `SEMFit` show the
  settings that differ from lavaan’s defaults.**
  [`summary()`](https://rdrr.io/r/base/summary.html) gains a `Settings:`
  table with one row per setting (estimator, test statistic, std.
  errors, information, `fixed_x`, mean structure, missing data and the
  logLik basis): the value the fit used, the value
  [`lavaan::sem()`](https://rdrr.io/pkg/lavaan/man/sem.html) uses for
  the same model, and a note. Under the table a line names the settings
  most likely to change results. A differing setting is named only when
  it can change a number this fit prints: observed and expected
  information give the same standard errors in a recursive path model,
  and a saturated mean structure changes nothing, so a default
  [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
  fit of such a model reads
  `Differs from lavaan only in settings that do not change estimates, standard errors, tests or likelihood.`
  The named settings are the ones of the lowest tier that has a
  difference: tier 1 (estimator, std. errors, information, test
  statistic, missing data, mean structure), else tier 2 (`fixed_x`,
  logLik basis). [`print()`](https://rdrr.io/r/base/print.html) adds one
  line, `Differs from lavaan (most likely to change results): ...`, only
  when such a difference exists, for example with `estimator = "MLR"`,
  `fixed_x = FALSE`, `missing = "fiml"` with incomplete rows, sampling
  weights or a two-level fit; the text of a fit without one does not
  change. Both functions take `settings = c("auto", "all", "none")`,
  with the default read from `options(medfit.show_settings)` (`NULL`
  means the default; an invalid option value raises the classed warning
  `medfit_warning_show_settings` once per session and the default
  applies; printing a summary made with `"none"` under another choice
  raises `medfit_warning_no_settings_table` and prints no table):
  `"all"` prints the table and the line in
  [`print()`](https://rdrr.io/r/base/print.html), and `"none"` prints
  the text of earlier versions byte for byte and builds nothing (set
  `options(medfit.show_settings = "none")` to keep it everywhere).
  Nothing is computed from lavaan at print time; the lavaan column is a
  fixed table that the tests compare with
  [`lavaan::lavInspect()`](https://rdrr.io/pkg/lavaan/man/lavInspect.html).
  No estimate, standard error or test statistic changes. Limits: the
  information comparison uses the engine’s own matrices (scale-free),
  including a product of exogenous variables; it reads `not measured`,
  is never named and is not called harmless, for a model with a product
  of an endogenous variable, FIML on complete rows and objects without
  an engine record; FIML with missing rows counts it
  ([page](https://data-wise.github.io/medfit/articles/model-sem.html#settings-vs-lavaan)).
- **The settings note says when a product makes `logLik` incomparable
  with lavaan.** For an unweighted fit whose `:` product term has an
  endogenous factor (a regression target, an indicator of a latent
  variable counting only when the model also regresses it; the engine
  refuses a product with a latent variable itself),
  [`summary()`](https://rdrr.io/r/base/summary.html) and
  [`print()`](https://rdrr.io/r/base/print.html) of a `SEMFit` now mark
  the `logLik basis` row `not comparable`, whatever `fixed_x` is, and
  mark `fixed_x` as differing when the engine holds the product fixed,
  which lavaan does not. The note adds that `logLik`, `AIC`, `BIC` and
  likelihood-ratio tests cannot be compared with a lavaan fit of the
  same model: lavaan models the product column (free variance) where the
  engine holds it fixed, or, when the engine models the product too (a
  `fixed_x` subset without it, `fixed_x = FALSE`), lavaan has no
  covariance between the fixed exogenous variables and the product
  column. When the note names the rows (tier 2), its sentence adds that
  the estimates are not changed and the standard errors are not changed
  under observed information, the only information the engine allows for
  such a model. The rows are named in the
  [`print()`](https://rdrr.io/r/base/print.html) line only when no
  tier-1 setting qualifies. A model without a product gets no such
  mention, and neither does one with only exogenous products, whose
  `logLik` equals lavaan’s for a single outcome (with several outcomes
  in a product model the engine fixes the residual covariance between
  outcomes at zero and lavaan frees it, so the values can differ
  slightly; this is not mentioned in the note). Output text only: no
  estimate, standard error, test statistic or `logLik` changes.
- **Warning when [`anova()`](https://rdrr.io/r/stats/anova.html) or
  [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
  is called on an MLR, MLM, MLMV or MLMVS fit.** Both functions return
  the plain (unscaled) maximum-likelihood likelihood-ratio difference,
  where lavaan’s
  [`lavTestLRT()`](https://rdrr.io/pkg/lavaan/man/lavTestLRT.html)
  scales the difference for these estimators; this was documented, and
  is now also signaled at run time by the classed warning
  `medfit_warning_robust_difference`, once per call. No result changes:
  every number from `"ML"`, `"MLR"`, `"MLF"`, `"MLM"` and `"MLMV"` fits
  is bit-identical to before, and `"ML"` and `"MLF"` fits raise nothing.
  An `"MLMVS"` fit (below) raises it too.
  [`compare_lr()`](https://data-wise.github.io/medfit/dev/reference/compare_lr.md)
  does not raise it. Suppress it with
  `suppressWarnings(expr, classes = "medfit_warning_robust_difference")`.
- **MLF, MLM and MLMV estimators (sem engine).** `fit_sem(estimator = )`
  and `fit_mediation(engine = "sem", engine_args = list(estimator = ))`
  now accept `"MLF"`, `"MLM"` and `"MLMV"` besides `"ML"` and `"MLR"`,
  the maximum-likelihood family of lavaan. All three keep the ML
  estimates (identical to `estimator = "ML"` to the last bit) and the
  plain `chisq`, `df`, `p_value`, `logLik`, `AIC` and `BIC`.
  - `"MLF"`: standard errors from the first-order information (the
    inverse cross product of the casewise scores), as lavaan’s
    `estimator = "MLF"`. No scaled statistic.
    [`summary()`](https://rdrr.io/r/base/summary.html), its
    `information` element and
    [`print()`](https://rdrr.io/r/base/print.html) show `first-order`
    instead of `observed` for such a fit; the S7 slot `@information`
    stays `"observed"` (the information of the optimizer’s gate and of
    the
    [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
    and
    [`compare_lr()`](https://data-wise.github.io/medfit/dev/reference/compare_lr.md)
    refits). Known limit: with `fixed_x = FALSE` and a 0/1 exogenous
    variable, with the mean structure (the default), the first-order
    information is singular, so the standard errors are `NA` with a
    singular-information warning, as in lavaan 0.7-3; use
    `fixed_x = TRUE` (the default), `meanstructure = FALSE` (finite in
    medfit and lavaan) or `estimator = "MLR"`.
  - `"MLM"`: lavaan’s `estimator = "MLM"`: robust (`robust.sem`)
    standard errors from the expected information and the sample
    fourth-moment matrix, and the Satorra-Bentler scaled chi-square.
    [`glance()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
    adds `chisq_scaled`, `scaling_factor` and `p_value_scaled` after
    `p_value`.
  - `"MLMV"`: lavaan’s `estimator = "MLMV"`: the standard errors of
    `"MLM"` and the scaled-and-shifted statistic a T + b.
    [`glance()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
    adds `chisq_scaled`, `scaling_factor` and `p_value_scaled`, and a
    new column, `shift_parameter` (the shift `b`), which only an MLMV
    fit has. This column name is new public output of an estimator added
    in this version. The three agree with lavaan’s estimators to the
    tolerances in `tests/testthat/test-sem-mlf.R`, `test-sem-mlm.R` and
    `test-sem-mlmv.R`, and the `mlfamily` gate in `tests/sim` checks
    them and the size of the scaled tests. Normal data give `"MLR"`,
    `"MLM"` and `"MLMV"` factors near 1; the scaled statistics matter
    for skewed or heavy-tailed data. The formulas are in the Methods and
    Formulas article for the sem engine.
- **MLMVS estimator (sem engine).** `fit_sem(estimator = "MLMVS")` and
  `fit_mediation(engine = "sem", engine_args = list(estimator = "MLMVS"))`
  are lavaan’s `estimator = "MLMVS"`: the mean-and-variance adjusted
  test (Satterthwaite degrees of freedom) with the robust (`robust.sem`)
  standard errors of `"MLM"`. The ML estimates (identical to
  `estimator = "ML"` to the last bit), the standard errors of `"MLM"`
  and the plain `chisq`, `df`, `p_value`, `logLik`, `AIC` and `BIC` are
  unchanged. With t1 the trace of U Gamma and t2 the trace of its square
  (the matrices of the Methods and Formulas article), the scaled
  statistic is T / c with c = t1 / df\* and df\* = t1^2 / t2, referred
  to a chi-square distribution with the fractional df\* degrees of
  freedom.
  [`glance()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  adds `chisq_scaled`, `scaling_factor` and `p_value_scaled` as for
  `"MLM"`, and a new column, `df_scaled` (df\*), which only an MLMVS fit
  has (there is no `shift_parameter`). At `df = 0`, `df_scaled` is 0 and
  `scaling_factor` and `p_value_scaled` are `NA`, as in lavaan;
  `chisq_scaled` equals the plain chi-square, which is zero up to
  rounding (1e-29 to 2.7e-13 in review runs) where lavaan reports
  exactly 0. The refusals are those of `"MLM"` and `"MLMV"`, classed
  `medfit_error_mlmvs_*` (each also `medfit_error_mlmvs`:
  `_information`, `_se_type`, `_weights`, `_missing`, `_twolevel`,
  `_constraints`, `_bounds`, `_fixed_x`, `_product`). It agrees with
  lavaan 0.7-3 to the tolerances in `tests/testthat/test-sem-mlmvs.R`
  and `test-sem-mlmvs-qa.R`, and the `mlfamily` gate in `tests/sim` now
  checks it and the size of its scaled test. This column name is new
  public output of an estimator added in this version.
- **A degenerate scaled statistic is `NA`, with one warning.** When the
  fourth-moment variance behind the restricted moments is numerically
  zero (for example a restriction only on the variance of a balanced
  binary predictor), the factor of `"MLM"`, `"MLMV"` and `"MLMVS"` is
  `NA` instead of a number made of rounding error. `chisq_scaled`,
  `scaling_factor`, `p_value_scaled` (and `shift_parameter` for
  `"MLMV"`, `df_scaled` for `"MLMVS"`) are then `NA`, with one classed
  warning `medfit_warning_mlfamily_degenerate` (also
  `medfit_warning_mlfamily`) per fit that names the check that fired
  (five checks: a trace that is not finite, `tr(U Gamma)` at most
  `1e-10` of `tr(W Gamma)`, a second trace that is not positive, an
  effective df above `df` beyond rounding, or an effective df below 1
  beyond rounding); the plain `chisq`, `df`, `p_value`, the estimates
  and the standard errors are unchanged. lavaan 0.7-3 returns `NA`,
  `NaN`, a very large value or fails there. Above the `1e-10` cutoff the
  roundoff in `tr(U Gamma)` (about `1e-16` of `tr(W Gamma)`) still
  shows: when the ratio `tr(U Gamma) / tr(W Gamma)` is below about
  `1e-6` (as for a nearly balanced binary exogenous variable whose
  variance is fixed with `x ~~ v*x`), the relative error of the scaled
  statistic is about `1e-16` divided by the ratio (`1e-6` at `1e-10`,
  `1e-8` at `1e-8`), and `"MLMV"` and `"MLMVS"` return `NA` with the
  warning from `1e-10` up to a ratio of about `1e-8` (every fit up to
  `3e-9` in the cases measured, some to `1.3e-8`, none from `1e-7`)
  through the effective df checks; `"MLM"` has no second trace and is
  reported with that error. lavaan also fails or returns extreme values
  there.
- **Refusals are classed conditions.** Each of the four stops with a
  classed error, as `"MLR"` does, and each family has a parent class:
  `medfit_error_mlf_*` / `medfit_error_mlf`, `medfit_error_mlm_*` /
  `medfit_error_mlm`, `medfit_error_mlmv_*` / `medfit_error_mlmv` and
  `medfit_error_mlmvs_*` / `medfit_error_mlmvs`. The specific classes
  are `_information` (an explicit `information`), `_se_type`
  (`se_type = "sandwich"`: use `estimator = "MLR"`), `_weights`,
  `_missing` (`missing = "fiml"`), `_twolevel` (`cluster` or `level:`
  blocks), `_constraints` (inequality or nonlinear constraints) and
  `_bounds` (an estimate on a bound). `"MLM"`, `"MLMV"` and `"MLMVS"`
  also refuse a `fixed_x` character subset that leaves an exogenous
  variable free when the model has a latent variable or a nonrecursive
  path, before any fit (`medfit_error_mlm_fixed_x`,
  `medfit_error_mlmv_fixed_x`, `medfit_error_mlmvs_fixed_x`: use `TRUE`,
  `FALSE`, a vector naming every exogenous variable, or `"ML"`; an
  observed-variable recursive model runs a partial subset, see the
  behavior change above; in a latent or nonrecursive model, when the
  model writes a `~1` or `~~` statement on some but not all of the
  exogenous variables, the unset default leaves those free and fixes the
  rest and is refused too (a statement on the only exogenous variable,
  or on every one, leaves none fixed and runs), and `TRUE` and a full
  vector fail on the statement, so use `FALSE`, `"ML"` or `"MLR"`) and a
  `:` product term with an endogenous factor
  (`medfit_error_mlm_product`, `medfit_error_mlmv_product`,
  `medfit_error_mlmvs_product`: their expected-information standard
  errors are wrong there; use `"MLR"`). `"MLF"` fits such a product with
  a warning that recommends `"MLR"`.
- **Estimators that are still not offered.** `"GLS"`, `"ULS"`, `"WLS"`,
  `"DWLS"`, `"WLSMV"` and the other lavaan estimators stop with
  `medfit_error_estimator`; its message lists the six offered values.

### Documentation

- The website now opens with a runnable mediation example and links to
  installation, the getting started guide and the function reference.
  The package logo and browser icons feature a windcatcher from Yazd,
  Iran. The site pairs indigo navigation with an ivory background and
  teal links in the homepage sidebar. A Persian star pattern fades out
  below the homepage header. Code blocks use pale jade in light mode and
  midnight indigo in dark mode. The site follows your system theme by
  default. Choose Light, Dark or Auto in the navigation menu to change
  it.

- **The Estimators row of the lavaan comparison article now reads
  Supported, with its scope stated in the cell.** No behavior change in
  the package. The row (“Estimators other than ML”) said Partial because
  its live probe also tried GLS and could not report Supported while an
  estimator disagreed or was refused. The scope is the ML family
  (`"ML"`, `"MLR"`, `"MLF"`, `"MLM"`, `"MLMV"` and `"MLMVS"`); `"GLS"`,
  `"ULS"`, `"WLS"`, `"DWLS"` and `"WLSMV"` are out of scope and refused.
  The probe in `tests/testthat/test-lavaan-comparison.R` now fits each
  in-scope estimator against the installed lavaan on one unconstrained
  complete-data model with a skewed seeded dataset and compares
  estimates (by name), chi-square, df and p-value, standard errors
  (`"ML"`’s against lavaan’s observed information, medfit’s default) and
  the scaled quantities (`shift_parameter` for `"MLMV"`, `df_scaled` for
  `"MLMVS"`) at 1e-5; `"ML"` is fitted both without and with
  `estimator = "ML"`. `"GLS"`, `"ULS"`, `"WLS"` and `"DWLS"` are probed
  only as refused and `"WLSMV"` is checked as refused in its own test.
  Status rule: all six agree, Supported; an in-scope estimator that
  returns a wrong number or crashes, `"ML"` failing, or an out-of-scope
  estimator that is accepted and wrong, Unsupported; a classed
  `medfit_error*` refusal of an in-scope estimator, Partial. The parity
  table is now 11 Supported, 4 Partial, 5 Unsupported and 1 Different by
  design.

### Known limits

- [`anova()`](https://rdrr.io/r/stats/anova.html) and
  [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
  on an `"MLR"`, `"MLM"`, `"MLMV"` or `"MLMVS"` fit use the plain ML
  chi-square; there is no scaled difference test, while lavaan’s
  [`lavTestLRT()`](https://rdrr.io/pkg/lavaan/man/lavTestLRT.html)
  scales the difference for these estimators (a documented difference,
  unchanged for `"MLR"` since it was released).
- `"MLM"`, `"MLMV"` and `"MLMVS"` build the sample fourth-moment matrix
  of the `p + p(p + 1) / 2` moments, so their time and memory grow with
  the square of that count. A 60-variable model with 1,000 rows fitted
  in about 1.5 times the ML time; larger models were not measured.
- The scaled statistics of `"MLM"`, `"MLMV"` and `"MLMVS"` lose accuracy
  when a variable’s mean is more than about `1e5` times its standard
  deviation, because the fourth moments are formed from the raw data
  (the plain `chisq` does not change). On an over-identified chain model
  (`n = 300`, `df = 1`) `"MLM"` changed by a relative `1e-6` at a mean
  of `1e5` times the standard deviation, `6e-5` at `1e6` and `2e-3` at
  `1e7`, and `"MLMV"` and `"MLMVS"` return `NA` with the effective df
  warning from about `1e4`. Center such variables first.
- Scaled fit indices are still not provided.
- **Known issue with lavaan 0.7.4 (the current CRAN lavaan); the pull
  request that closes it is open (Data-Wise/medfit#635).** lavaan 0.7.4
  meets nonlinear and linear equality constraints less exactly than
  0.7.3 (for example `a^2 - a2^2 == 0` to about `5e-7`, against `9e-9`).
  The native engine is not affected: its results agree with independent
  oracles (hand calculations, exact recasts and `lm`), and its fits are
  not read from lavaan. What changes is the comparison with lavaan: a
  few tests that compare medfit with lavaan can differ from lavaan by
  about `1e-5`, and, by the diagnosis in that pull request,
  [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  on a lavaan two-level fit whose paths are equated across levels can
  return a within-level-only object (`medfit_between_unidentified`)
  because the equality is no longer detected. The affected comparison
  tests run only on the maintainer’s machine (`skip_unless_local()`), so
  hosted CI, CRAN checks and the smoke subset are not affected, and the
  local full-run receipt records the differences as a known item. This
  does not block a release.

## medfit 0.22.2

- No change to what any function returns: `R/`, `man/` and `NAMESPACE`
  are identical to 0.21.3 and 0.22.1.
- Test-only fix for CRAN’s macOS builders. The planted-defect locale
  test in `test-sem-product-token.R` failed on three macOS flavors,
  where `Sys.setlocale("LC_COLLATE", "en_US.UTF-8")` succeeds but
  [`sort()`](https://rdrr.io/r/base/sort.html) still returns C order, so
  it now skips there
  ([\#594](https://github.com/data-wise/medfit/issues/594),
  [\#595](https://github.com/data-wise/medfit/issues/595)). The
  collation probe is a helper, `collation_is_c()`, with its own test.

## medfit 0.22.1

- The mobile homepage gives model links more touch space and reserves
  room for status badges as they load.
- The upgrade guide covers the 0.22.0 two-level and product-model
  findings. The homepage links directly to the worked extraction and
  interaction examples.

## medfit 0.22.0

- In two-level mediation, a zero between-mediator residual variance can
  leave the total slope identified while several direct and indirect
  effects fit equally well. The native fitter retains its existing
  variance and admissibility rules.
- The global chi-square remains unavailable for a product with an
  endogenous factor.
- The Model Extraction article keeps the worked lm and lavaan extraction
  calls. The Treatment-by-mediator interaction article brings together
  the four-way formulas, reference mediator level, and regmedint
  settings.

## medfit 0.21.3

CRAN release: 2026-11-28

### Release summary

No change to what any function returns. CRAN’s incoming pretest of
0.21.2 failed on one point: the Windows check took 11 minutes against
the 10-minute limit (Debian passed). This release cuts the tests that
run under CRAN’s settings by about half.

- **CRAN check time.** The Windows pretest spent 452 s of its 11 minutes
  in tests. 33 more test files, the slowest of the files that still ran
  on CRAN, now call `skip_on_cran()`: CRAN-mode test time drops from 105
  s to 53 s on the development machine. They still run in GitHub CI and
  with `NOT_CRAN=true`.

## medfit 0.21.2

### Release summary

No change to what any function returns. This release fixes what CRAN’s
incoming checks reported for the first submission since 0.3.2, and moves
the slowest checks out of the CRAN and hosted paths.

- **CRAN pretest notes.** `SEMFit-methods.Rd` had an `\arguments`
  section without a `\usage` section (Debian note); the Windows check
  ran the tests for 25 minutes against CRAN’s 10-minute limit. The
  slowest tests and simulation gates now run only in the local full run
  (`scripts/check-local-full.sh`), and a green receipt for the release
  commit is required to release
  ([\#562](https://github.com/data-wise/medfit/issues/562)).
- **The CRAN issue on 0.3.2** (`ERROR:from:upgrade:S7`, deadline
  2026-12-11) is fixed by this release: the package works with the
  current S7.
- **CI.** Hosted jobs have time limits
  ([\#560](https://github.com/data-wise/medfit/issues/560)); the
  `gates (rest)` check is split into time-balanced shards behind one
  required aggregator job
  ([\#561](https://github.com/data-wise/medfit/issues/561)).

## medfit 0.21.1

### Release summary

No change to the package code: every function returns what it returned
in 0.21.0 (no file under `R/` differs from the `v0.21.0` tag). This
release makes the package ready to check on CRAN and adds one cookbook
recipe.

- **CRAN-ready tests.** The 17 slowest test files (FIML, two-level and
  four-way oracle runs) call `skip_on_cran()`, so a CRAN-mode
  `R CMD check` no longer spends 23 of its 24.6 minutes in tests; they
  still run in GitHub CI and with `NOT_CRAN=true`
  ([\#554](https://github.com/data-wise/medfit/issues/554)).
- **No test warnings.** The six warnings the suite reported came from
  five test files; a helper now mutes only the expected advisory in
  each, so any new warning still shows
  ([\#553](https://github.com/data-wise/medfit/issues/553)).
- **Cookbook recipe 25:** robust standard errors and the scaled test
  (MLR). Docs only
  ([\#552](https://github.com/data-wise/medfit/issues/552)).
- Records: the CI and test speed plan, with the per-file timing, the
  state-leak audit and the parallel-workers pilot
  ([\#549](https://github.com/data-wise/medfit/issues/549),
  [\#550](https://github.com/data-wise/medfit/issues/550),
  [\#551](https://github.com/data-wise/medfit/issues/551)). Nothing in
  it is adopted yet.

## medfit 0.21.0

### Release summary

- **MLR estimator (sem engine).** `fit_sem(estimator = "MLR")` keeps the
  ML estimates, uses sandwich standard errors and reports the
  Yuan-Bentler scaled chi-square (`chisq_scaled`, `scaling_factor`,
  `p_value_scaled` in
  [`glance()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md));
  it matches lavaan’s `estimator = "MLR"` to the tolerances in
  `tests/testthat/test-sem-mlr.R`
  ([\#542](https://github.com/data-wise/medfit/issues/542)). The default
  `estimator = "ML"` is unchanged to the last bit.
- **Classed product refusals.** Every refusal and the model-test warning
  of the `:` product term carries a class (`medfit_error_product_*`,
  `medfit_warning_product_modeltest`); messages and numbers are
  unchanged ([\#540](https://github.com/data-wise/medfit/issues/540)).
- Development tooling and CI, not user-facing:
  `scripts/dev-preflight.sh` and `scripts/cleanup-merged.sh`
  ([\#538](https://github.com/data-wise/medfit/issues/538),
  [\#539](https://github.com/data-wise/medfit/issues/539)), R-CMD-check
  pinned to Ubuntu 24.04 with superseded runs canceled
  ([\#536](https://github.com/data-wise/medfit/issues/536),
  [\#541](https://github.com/data-wise/medfit/issues/541)).
- **Not in this release:** fit indices and modification indices
  (including scaled fit indices under MLR), a valid scaled test for
  product models, two-level refusal lifts, serial two-level mediators,
  FIML statistical admission, and CRAN.
- GitHub-only release; CRAN stays on hold
  ([\#83](https://github.com/data-wise/medfit/issues/83)).

### New features

- **Product refusals are classed conditions (sem engine).** Every
  refusal and the model-test warning of the `:` product term now carry a
  class, so a handler can catch one kind instead of matching message
  text. All errors carry the parent class `medfit_error_product` plus a
  specific one (`medfit_error_product_syntax`, `_latent`,
  `_outcome_regressor`, `_residual_covariance`, `_fixed_coefficient`,
  `_modeltest`, `_extract` and the others tabulated in
  [`?"medfit-syntax"`](https://data-wise.github.io/medfit/dev/reference/medfit-syntax.md));
  the warning that the model test is not valid has the class
  `medfit_warning_product_modeltest`. Messages and numbers are
  unchanged. Code that tested `class(err)` for exactly
  `c("simpleError", "error", "condition")` on these conditions now sees
  the added classes first; `inherits(err, "error")` still holds. The
  two-level refusal `medfit_error_twolevel_product` is unchanged.
- **MLR estimator (sem engine).**
  `fit_sem(model, data, estimator = "MLR")` and
  `fit_mediation(engine = "sem", model = , engine_args = list(estimator = "MLR"))`
  keep the ML estimates and report the Yuan-Bentler scaled chi-square
  that lavaan reports for `estimator = "MLR"`
  (`test = "yuan.bentler.mplus"`).
  [`glance()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  adds `chisq_scaled`, `scaling_factor` and `p_value_scaled` after
  `p_value`; the plain `chisq` stays. Standard errors are the sandwich:
  [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
  defaults `se_type` to `"sandwich"` under MLR, and
  [`fit_mediation()`](https://data-wise.github.io/medfit/dev/reference/fit_mediation.md)
  does too unless `se_type` is given (an explicit `se_type = "model"`
  keeps the model-based errors). Coefficients, standard errors, `chisq`,
  the scaling factor and `chisq_scaled` agree with lavaan’s MLR to the
  tolerances in `tests/testthat/test-sem-mlr.R`, and the `mlr` gate in
  `tests/sim` checks them and the size of the test. The default
  `estimator = "ML"` is unchanged to the last bit. MLR is defined for
  single-level complete-data fits with linear equality constraints. The
  Satorra-Bentler `"MLM"` variant and every other estimator stop with
  `medfit_error_estimator`; `cluster` or `level:` blocks,
  `missing = "fiml"`, `weights`, inequality or nonlinear constraints and
  an estimate on a bound stop with `medfit_error_mlr_twolevel`,
  `medfit_error_mlr_missing`, `medfit_error_mlr_weights`,
  `medfit_error_mlr_constraints` and `medfit_error_mlr_bounds` (each
  also of class `medfit_error_mlr`).
  [`summary()`](https://rdrr.io/r/base/summary.html) does not print a
  chi-square, so it shows no scaled test. The formula is in the Methods
  and Formulas article.

### Known limits

- `estimator = "MLR"` is defined for single-level complete-data fits
  with linear equality constraints. The Satorra-Bentler `"MLM"` variant
  and every other estimator stop with `medfit_error_estimator`;
  `cluster` or `level:` blocks, `missing = "fiml"`, `weights`,
  inequality or nonlinear constraints and an estimate on a bound stop
  with `medfit_error_mlr_*` (two-level, missing, weights, constraints,
  bounds).
- Scaled fit indices are not provided under MLR;
  [`glance()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  reports the scaled chi-square, its scaling factor and p-value only,
  and [`summary()`](https://rdrr.io/r/base/summary.html) prints no
  chi-square.
- A model with a `:` product term still has `NA` chi-square, and
  [`anova()`](https://rdrr.io/r/stats/anova.html) and
  [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
  still refuse when a product factor is a regression target; MLR does
  not change that.
- The native two-level route stays experimental and may change without
  the usual deprecation period; the 0.20.0 limits on it still hold.
  `estimator = "MLR"` with `cluster` is refused.
- FIML is numerically verified, not statistically admitted.
- GitHub-only release; CRAN stays on hold
  ([\#83](https://github.com/data-wise/medfit/issues/83)).

## medfit 0.20.0

### Release summary

- **Native two-level fitting (experimental).**
  `fit_sem(model, data, cluster = )` and
  `fit_mediation(engine = "sem", model = , cluster = )` fit a two-level
  (1-1-1) model of observed variables with medfit’s own sem engine, and
  [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  returns `TwoLevelMediationData`
  ([\#486](https://github.com/data-wise/medfit/issues/486),
  [\#489](https://github.com/data-wise/medfit/issues/489),
  [\#491](https://github.com/data-wise/medfit/issues/491) to
  [\#493](https://github.com/data-wise/medfit/issues/493)). Estimates
  and standard errors match lavaan fitted with `fixed.x = FALSE`; the
  three-way oracle (O8, lavaan, OpenMx) and its tolerances are
  [\#482](https://github.com/data-wise/medfit/issues/482) and
  [\#483](https://github.com/data-wise/medfit/issues/483).
- **Cluster-robust standard errors.** `se_type = "sandwich"` gives the
  CR0 cluster sandwich for the native two-level fit, matching lavaan’s
  `robust.huber.white`
  ([\#499](https://github.com/data-wise/medfit/issues/499)).
- **Tests at two levels.**
  [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
  accepts native two-level fits
  ([\#501](https://github.com/data-wise/medfit/issues/501)), and
  [`twolevel_equal_indirect()`](https://data-wise.github.io/medfit/dev/reference/twolevel_equal_indirect.md)
  tests that the within and between indirect effects are equal
  ([\#502](https://github.com/data-wise/medfit/issues/502),
  [\#505](https://github.com/data-wise/medfit/issues/505),
  [\#507](https://github.com/data-wise/medfit/issues/507),
  [\#510](https://github.com/data-wise/medfit/issues/510)).
- **Behavior change (experimental API):** the within-only rule reads the
  unrestricted (h1) ICC on both routes
  ([\#513](https://github.com/data-wise/medfit/issues/513)).
- **Wording.** Messages and `fit_mediation(engine = "sem")` argument
  errors name the engine “sem”
  ([\#496](https://github.com/data-wise/medfit/issues/496),
  [\#497](https://github.com/data-wise/medfit/issues/497)).
- **Few-clusters records.** The simulation studies T5, T6 and T8 are
  recorded under `planning/`
  ([\#480](https://github.com/data-wise/medfit/issues/480),
  [\#484](https://github.com/data-wise/medfit/issues/484),
  [\#485](https://github.com/data-wise/medfit/issues/485),
  [\#490](https://github.com/data-wise/medfit/issues/490),
  [\#520](https://github.com/data-wise/medfit/issues/520)); they are not
  shipped, and the “Known limits” below carry what they found.
- **Not in this release:** native two-level
  [`compare_lr()`](https://data-wise.github.io/medfit/dev/reference/compare_lr.md),
  the level-2 reliability cell (S4b), the cluster bootstrap for native
  two-level fits, serial two-level mediators, random slopes and latent
  two-level mediators, FIML statistical admission, and CRAN.
- GitHub-only release; CRAN stays on hold
  ([\#83](https://github.com/data-wise/medfit/issues/83)).

### New features

- **Native two-level fitting (experimental).**
  `fit_sem(model, data, cluster = )` fits a two-level (1-1-1) model
  written in `level:` blocks with medfit’s own sem engine, and
  [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  on the fit returns a `TwoLevelMediationData` (`@source` is
  `"native"`), the same class as the lavaan two-level adapter, so
  [`nie()`](https://data-wise.github.io/medfit/dev/reference/nie.md),
  [`tidy()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md),
  [`decompose()`](https://data-wise.github.io/medfit/dev/reference/decompose.md)
  and the bootstrap work unchanged.
  `fit_mediation(engine = "sem", model = , cluster = )` returns the same
  object. Estimates and standard errors match lavaan fitted with
  `fixed.x = FALSE`, `information = "observed"` and
  `h1.information = "structured"`. The sem engine of 0.19.0 could not
  fit a model with `level:` blocks, and earlier development builds
  stopped one with class `medfit_error_twolevel_not_implemented`; it is
  now fitted. The route is experimental and may change without the
  deprecation period. Refused inputs (latent variables, products,
  `weights`, FIML, nonlinear constraints, `fixed_x = TRUE`,
  `meanstructure = FALSE`, expected information, within-only variables)
  each stop with a `medfit_error_twolevel_*` class; the “Two-level
  models” section of
  [`?"medfit-syntax"`](https://data-wise.github.io/medfit/dev/reference/medfit-syntax.md)
  lists the messages.
  [`compare_lr()`](https://data-wise.github.io/medfit/dev/reference/compare_lr.md)
  refuses a native two-level fit with class
  `medfit_error_twolevel_unsupported`; earlier development builds failed
  inside the refit with a stale “not implemented yet” message.
- **[`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
  on native two-level fits (experimental).**
  `mbco_sem(fit, "a_w", "b_w")` and `mbco_sem(fit, "a_b", "b_b")` test
  the indirect effect at one level of a `fit_sem(cluster = )` fit: the
  minimum likelihood ratio over the refits with one path set to 0 (each
  refit keeps the clusters), referred to chi-square(1). Before,
  development builds refused the call. The test is conservative when
  both paths are zero and is not a test of the between-minus-within
  contrast. The result adds `level` and `n_clusters`. Paths from
  different levels stop with class `medfit_error_twolevel_unsupported`.
  A null refit whose solution is inadmissible (a negative level-2
  variance) gives the unresolved result (statistic `NA`,
  `unresolved = TRUE`) with a warning of class
  `medfit_warning_twolevel_inadmissible` that names the refit and the
  reason, and a null refit that does not converge gives the same
  unresolved result with a warning; the statistic is never the other
  null’s likelihood ratio alone. A warning flags a level-2 variance
  below 1% of its implied between plus within variance at a refit, where
  chi-square(1) may not hold. A model with `level:` blocks that reaches
  the single-level fitter without `cluster` now says to pass `cluster`
  instead of calling native two-level estimation not implemented.
- **[`twolevel_equal_indirect()`](https://data-wise.github.io/medfit/dev/reference/twolevel_equal_indirect.md)
  (experimental).** A likelihood-ratio test that the within and the
  between indirect effects of a `fit_sem(cluster = )` fit are equal,
  `a_w*b_w == a_b*b_b`: the free fit against the fit with that one
  nonlinear equality, which the two-level guard now admits (every other
  nonlinear row is still refused with
  `medfit_error_twolevel_nonlinear`). The statistic is referred to
  chi-square(1), with the caveat that the null is singular where all
  four paths are 0 (a warning of class
  `medfit_warning_twolevel_equal_singular` flags it) and that the
  between-level asymptotics are in the number of clusters; `n_boot` adds
  a parametric bootstrap p-value for few clusters. A constrained refit
  that is inadmissible (a negative variance, a covariance matrix that is
  not positive definite), does not converge or beats the free fit is
  unresolved (statistic `NA`, `unresolved = TRUE`, a warning), never a
  likelihood-ratio number. The descriptive contrast of
  `nie(level = "contrast")` still carries no p-value, and there is no
  Wald test of it. The bootstrap p-value drops replications whose refit
  is not admissible, so it is conditional on admissible refits, and
  `boot$n_dropped` reports how many. The guard admits only that
  within-versus-between chain pairing (the same `x`, `m`, `y` at both
  levels, in either written order); a serial `a*d` or `d*b` chain of
  that shape is admitted too, without a separate oracle. The optimizer’s
  “the starts disagree” warning is no longer raised when every
  disagreeing accepted start is a sign twin of the kept fit (flipping
  the signs of the within pair, the between pair or both leaves
  `a_w*b_w == a_b*b_b` satisfied, so the twin is a worse local optimum
  of the same constraint); the lowest-discrepancy start is kept. It was
  a false alarm for a correct fit. A disagreement that is not a sign
  twin, and every other optimizer warning, still surface. After the
  refit the pair-sign twins of the kept fit are tried too (a twin
  certificate, [\#504](https://github.com/data-wise/medfit/issues/504)):
  each flip of a pair with no zero is fitted once from the kept
  estimates with that flip, and the lowest discrepancy is kept. It is a
  local search of up to three single-start solves at every `n_starts`,
  not a proof of a global optimum (a twin refit that fails is skipped);
  it changes the statistic only when a twin ends lower, so a worse twin
  is no longer kept with `n_starts = 1`. A twin that ends inadmissible
  below the kept discrepancy (a level-2 variance on its boundary) or
  with a covariance that is not positive definite makes the result
  unresolved, as it does with more starts; a result that was a number in
  0.19.0 can therefore now be unresolved when the better optimum sits on
  a level-2 variance boundary (about 2.2% of 454 stress cells at
  `n_starts = 1`; 2 of 160 QA cells). The result carries a `twin`
  element recording what the certificate did (`tried`, `replaced`,
  `flipped`, `f_gain`, `unresolved`); `flipped` is read from the signs
  of the adopted fit against the kept fit’s, not from the start that
  produced the twin: `"within"` or `"between"` when both paths of that
  pair changed sign, `"other"` once for any other sign change (including
  a path that reaches or leaves zero), and empty when no sign changed;
  [`print()`](https://rdrr.io/r/base/print.html) is unchanged. The row
  allows eight sign patterns; the certificate reaches the four of the
  kept fit’s orbit. The other orbit does hold local optima (30 of 35
  small cells, closest gap 0.02 LR), and the kept orbit still won every
  time tested (84 stress cells, 114 QA cells with an all-orthant oracle
  and 715 constrained fits from signed starts), which is evidence, not a
  proof. A call takes about 3 to 4 times as long at `n_starts = 1`,
  about twice at the default and about 1.3 times at 30 starts, and a
  bootstrap replicate costs about 2.5 times the engine fits. Because
  each bootstrap replicate now uses the certificate, `n_boot` p-values
  for a given `seed` can differ from those of 0.19.0.
- [`glance()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  on a two-level fit adds `n_clusters`, `cluster_size_min` and
  `cluster_size_max`; `chisq` and `p_value` are `NA` with a note,
  because the engine fits no saturated two-level model.
- Level-2 variances are fitted without a floor. An inadmissible
  two-level solution (a negative variance or a non-positive-definite
  implied covariance at either level) stops with class
  `medfit_error_twolevel_inadmissible`; the condition carries the fit
  and its outcome ledger, with the verdict per level. The lavaan route
  keeps its warning, `medfit_warning_twolevel_inadmissible`.
- **Cluster-robust standard errors for native two-level fits
  (experimental).**
  `fit_sem(model, data, cluster = , se_type = "sandwich")` gives the
  cluster-robust CR0 sandwich: per-cluster scores, the observed
  information as the bread and no small-sample factor. It matches
  lavaan’s `se = "robust.huber.white"` on the same two-level model.
  Under active linear constraints (for example a path equated across
  levels) the sandwich is projected, as in a single-level fit. Wald
  intervals use the normal reference, and the few-clusters warning still
  applies; the CR0 sandwich is biased downward with few clusters, and no
  correction is applied until the few-clusters study reports.
  [`print()`](https://rdrr.io/r/base/print.html) and
  [`summary()`](https://rdrr.io/r/base/summary.html) label the standard
  errors with the number of clusters, and
  [`glance()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  on a two-level fit reports `se_type`. Development builds refused
  `se_type = "sandwich"` with `cluster` (class
  `medfit_error_twolevel_weights`, which now covers `weights` only).
  `weights`, products, nonlinear constraints and
  `information = "expected"` are still refused. Internally, the
  two-level branch of
  [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
  now passes `se_type` to the fit; before, it dropped the argument,
  which had no visible effect because the sandwich was refused first.
- **Behavior change (experimental two-level API): the within-only rule
  reads the unrestricted (h1) ICC.** The ICC that decides within-only
  (below 0.01) and weak (below 0.05), and that `@icc` stores, was the
  ratio the fitted model implies; it is now the between variance over
  the total in the saturated two-level model, on both routes. The lavaan
  route reads `lavaan::lavInspect(fit, "icc")` (a between-only variable
  counts as 1); the native route estimates the same moments by an EM
  algorithm with SQUAREM acceleration on the per-size cluster summaries
  (about 3e-5 from lavaan’s EM run to convergence). A fit whose
  model-implied level-2 variance is negative had its ICC clamped to 0
  and came out within-only; its h1 ICC is usually above 0.01, so
  within-only is rarer and such a fit is now weak or identified
  (`admissible` is unchanged; differences between the two sources
  reached .363 in the few-clusters pilot). Estimates, standard errors
  and the fit are unchanged. Two new warning classes:
  `medfit_warning_twolevel_icc_h1_unavailable` (no h1 estimate, for
  example `h1 = FALSE`: the model-implied ICC is used) and
  `medfit_warning_twolevel_icc_h1_unconverged` (native EM did not
  converge; the last iterate is used). Known limit: lavaan’s default h1
  EM stops early, so in about 2% of boundary-heavy simulated datasets
  the two routes can put an ICC on opposite sides of 0.01 or 0.05 and
  differ on the within-only or weak call; pass
  `em.h1.args = list(tol = 1e-10, max_iter = 100000L)` to the lavaan fit
  (lavaan 0.7; lavaan 0.6 takes `em.h1.tol` and `em.h1.iter.max`) when
  an ICC is near a cut. The API is experimental, so no deprecation
  period applies.

### Bug fixes

- **S7 1.0.0 compatibility for `@call`.** Under S7 1.0.0, `new_object()`
  captured a property passed as `call = call`, so
  `TwoLevelMediationData` and `TwoLevelParallelMediationData` failed
  validation (“@call must be ”) and `SEMFit` and `BootstrapResult` lost
  their `@call` silently (it became `NULL`). These four classes now use
  a constructor with the same arguments that passes the properties in
  the form S7 1.0.0 accepts, and the named form under S7 0.2.2, so one
  installed medfit works with either version.

### Minor changes

- The few-clusters warning (`medfit_warning_twolevel_few_clusters`) now
  ends “they are still returned.” instead of “the adapter still returns
  them.”, because it is raised on both two-level routes.
- Two messages name the engine by its current name: `model =` with
  another engine now says “`model` is only used with engine =”sem”” (was
  `"native"`), and a request for standardized estimates from a sem fit
  says “not supported by the sem engine”. The argument checks of
  `fit_mediation(engine = "sem")` (formulas instead of `model`, a
  missing `model`, family arguments, unused arguments, unknown
  `engine_args`) also say `engine = "sem"`, whichever name the call
  used.

### Known limits

- Native two-level fitting (`fit_sem(cluster = )`) is experimental and
  may change without the usual deprecation period. The `cluster` formal
  of
  [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
  is pinned in name and order; its behavior is experimental.
- [`compare_lr()`](https://data-wise.github.io/medfit/dev/reference/compare_lr.md)
  refuses a native two-level fit (class
  `medfit_error_twolevel_unsupported`).
- With a `cluster`, `weights`, product terms, nonlinear constraints
  (except the one equality of
  [`twolevel_equal_indirect()`](https://data-wise.github.io/medfit/dev/reference/twolevel_equal_indirect.md))
  and `information = "expected"` are refused, with
  `se_type = "sandwich"` as with the default; `fixed_x = TRUE` is an
  error at two levels (class `medfit_error_twolevel_fixed_x`).
- Few clusters (simulations of the lavaan two-level adapter, with no
  cluster-bootstrap arm): unequal small clusters (5 units) fail often
  even at 50 clusters, and the failure rate first fell below 20% at 100
  clusters, the largest number tried. Between-level coverage is below
  nominal with few clusters. See “Few clusters” in [Two-level
  mediation](https://data-wise.github.io/medfit/articles/model-twolevel.html).
- A fit whose ICC for the treatment or a mediator is below 0.01 returns
  the within-level results only (class `medfit_between_unidentified`).
- S4b and the cluster bootstrap for native two-level fits are not part
  of this release.

## medfit 0.19.0

### Release summary

- **Two-level parallel mediation (experimental).**
  [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  on a two-level `lavaan` fit with two or more mediators returns the new
  `TwoLevelParallelMediationData`: per-mediator and total indirect
  effects at the within and the between level, with delta-method
  standard errors over the joint covariance of the paths, and
  [`twolevel_statistic()`](https://data-wise.github.io/medfit/dev/reference/twolevel_statistic.md)
  for
  [`bootstrap_mediation()`](https://data-wise.github.io/medfit/dev/reference/bootstrap_mediation.md)
  ([\#458](https://github.com/data-wise/medfit/issues/458) to
  [\#465](https://github.com/data-wise/medfit/issues/465)).
- Additions only: no existing call changes its result. A two-level fit
  with one mediator still returns `TwoLevelMediationData`, unchanged.
- Internal: the harness for a planned few-clusters design study lives in
  `tests/sim/` and is not shipped; no study results are part of this
  release.
- GitHub-only release; CRAN stays on hold
  ([\#83](https://github.com/data-wise/medfit/issues/83)).

### Known limits

- The two-level API (`TwoLevelMediationData`,
  `TwoLevelParallelMediationData`,
  [`twolevel_statistic()`](https://data-wise.github.io/medfit/dev/reference/twolevel_statistic.md),
  `nie(level = )`) is experimental and may change without the usual
  deprecation period ([Two-level
  mediation](https://data-wise.github.io/medfit/articles/model-twolevel.html)).
- The within-minus-between contrast is descriptive, not a test ([The
  contrast is
  descriptive](https://data-wise.github.io/medfit/articles/model-twolevel.html#the-contrast-is-descriptive)).
- When the treatment or a mediator has an ICC below 0.01, the object is
  within-only and the between level is not reported ([When the between
  level is not
  identified](https://data-wise.github.io/medfit/articles/model-twolevel.html#when-the-between-level-is-not-identified)).
- Two-level mediators must be parallel: a mediator regressed on another
  mediator (serial) is refused
  ([Limits](https://data-wise.github.io/medfit/articles/model-twolevel.html#limits)).
- No native two-level fitting (S4) and no latent mediators in the
  two-level adapter (S5); both are NO-GO as written
  ([\#394](https://github.com/data-wise/medfit/issues/394)). Two-level
  models are fitted in `lavaan` and extracted.
- Bounded FIML is numerically verified, not statistically admitted
  ([FIML
  page](https://data-wise.github.io/medfit/articles/model-fiml.html)).

### Added

- Two-level parallel mediation (experimental): the exported class
  `TwoLevelParallelMediationData` holds k \>= 2 parallel mediators on
  level-1 units, with within and between `a` and `b` paths per mediator,
  a validator and a print method.
  [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  on a two-level `lavaan` fit returns it when two or more mediators are
  given; one mediator still returns `TwoLevelMediationData`, unchanged.
  The between level is kept only when the treatment and every mediator
  have an ICC of at least 0.01; otherwise the object is within-only and
  the warning names each variable below the threshold. A mediator
  regressed on another mediator (serial), a covariate passed as a
  mediator, and a mediator listed twice or also as the treatment or
  outcome are refused with `medfit_error_twolevel_unsupported`. The
  class is experimental and may change without the usual deprecation
  period.
- Effects and standard errors for `TwoLevelParallelMediationData`
  (experimental).
  [`nie()`](https://data-wise.github.io/medfit/dev/reference/nie.md)
  takes `level =` as for one mediator and `type = "total"` (the default,
  the sum over mediators of `a_j * b_j`) or `"specific"` (one value per
  mediator);
  [`nde()`](https://data-wise.github.io/medfit/dev/reference/nde.md),
  [`te()`](https://data-wise.github.io/medfit/dev/reference/te.md),
  [`pm()`](https://data-wise.github.io/medfit/dev/reference/pm.md),
  [`paths()`](https://data-wise.github.io/medfit/dev/reference/paths.md)
  and
  [`decompose()`](https://data-wise.github.io/medfit/dev/reference/decompose.md)
  work per level. The contrast is within minus between, as for one
  mediator, and is descriptive, not a test; a mediator’s contrast is
  `NA` only when both its `a` and its `b` are equated across levels, and
  the total contrast only when every mediator’s is.
  [`tidy()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md),
  [`glance()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md),
  [`coef()`](https://rdrr.io/r/stats/coef.html),
  [`vcov()`](https://rdrr.io/r/stats/vcov.html),
  [`nobs()`](https://rdrr.io/r/stats/nobs.html),
  [`confint()`](https://rdrr.io/r/stats/confint.html) and
  [`summary()`](https://rdrr.io/r/base/summary.html) report the specific
  and total effects with delta-method standard errors over the joint
  covariance of the paths, so the covariances across mediators and
  across levels both enter. The formulas are in the Methods and Formulas
  article. One-mediator results are unchanged.
- Bootstrap for two-level parallel mediation (experimental).
  [`twolevel_statistic()`](https://data-wise.github.io/medfit/dev/reference/twolevel_statistic.md)
  now takes a `TwoLevelParallelMediationData` object (the callback for
  `method = "parametric"` or `"plugin"`) or a two-level `lavaan` fit
  with a `mediator` vector of length two or more (the cluster refit
  callback), and
  [`bootstrap_mediation()`](https://data-wise.github.io/medfit/dev/reference/bootstrap_mediation.md)
  accepts the class as `mediation_data`. For several mediators `effect`
  is `"nie"` (the total, the default), `"nie_j"` (the specific effect of
  the mediator named in the new argument `specific`), `"nde"` or `"te"`,
  and the new argument `level` is `"within"` (the default), `"between"`
  or `"contrast"` (within minus between, for `"nie"` and `"nie_j"`
  only). At the estimate the callback returns the value of
  [`nie()`](https://data-wise.github.io/medfit/dev/reference/nie.md),
  [`nde()`](https://data-wise.github.io/medfit/dev/reference/nde.md) or
  [`te()`](https://data-wise.github.io/medfit/dev/reference/te.md). A
  refit’s between level counts as identified only when the treatment and
  every mediator have an ICC of at least 0.01. An invalid `level`, or a
  contrast asked of `"nde"` or `"te"`, stops with
  `medfit_error_twolevel_level`; an unknown effect or a missing or
  unknown `specific` stops with `medfit_error_twolevel_unsupported`.
  One-mediator calls are unchanged, and `level` or `specific` with one
  mediator stops with `medfit_error_twolevel_unsupported`.

### Documentation

- [`?compare_lr`](https://data-wise.github.io/medfit/dev/reference/compare_lr.md)
  now explains its known limit
  ([\#320](https://github.com/data-wise/medfit/issues/320)). On the
  pinned design, every lavaan or OpenMx product-null LR above medfit’s
  reference was checked and is the minimum of the other line of the null
  (`a = 0` instead of `b = 0`, or the reverse), so medfit’s reference
  stands. Elsewhere, the warning is undiagnosed until both line minima
  are computed: an optimizer that stops short on either line raises the
  same warning.
- Two-level parallel mediation (experimental) is documented: the
  Two-level mediation page has a worked example with two mediators, a
  check against `lavaan`’s `:=` estimates and a fit with one mediator’s
  paths equated across levels; the troubleshooting guide lists the new
  conditions; Cookbook recipe 24 fits and bootstraps two parallel
  mediators; the reference card has the extraction and bootstrap rows.

## medfit 0.18.0

### Release summary

- **The sem engine.** `fit_mediation(engine = "sem")` names medfit’s own
  maximum-likelihood SEM fitter. `engine = "native"` still works
  unchanged, with no warning, and gives identical results.
- **Optimizer settings:
  [`sem_control()`](https://data-wise.github.io/medfit/dev/reference/sem_control.md).**
  One documented object for the sem engine’s optimizer settings,
  accepted by `fit_sem(control = )`, `mbco_sem(control = )` and
  `fit_mediation(engine_args = list(control = ))`. A plain list keeps
  its 0.17.0 meaning; results are unchanged.
- **Provenance on the experimental two-level class.**
  `TwoLevelMediationData` gains an optional `source_version`;
  `lavaan_version` stays.
- **Renamed pages.** The nine sem engine articles have new addresses;
  every old address redirects and keeps its `#section`.
- Additions only: no existing call changes its result. FIML stays
  numerically verified, not statistically admitted; the two-level API
  stays experimental.
- GitHub-only release; CRAN stays on hold
  ([\#83](https://github.com/data-wise/medfit/issues/83)).

### The sem engine

- `fit_mediation(engine = "sem")` is the new name for the native
  maximum-likelihood SEM engine, now called the sem engine.
  `engine = "native"` still works unchanged and gives no warning; the
  two spellings select the same engine and return identical results.
  Existing code needs no change (ADR-engine-vocabulary-and-controls V-1,
  V-2).

### Optimizer settings for the sem engine: `sem_control()`

- New
  `sem_control(optimizer = "auto", n_starts = NULL, nloptr = list())`
  collects the sem engine’s optimizer settings in one documented object.
  `fit_sem(control = )` and `mbco_sem(control = )` accept it, and
  [`fit_mediation()`](https://data-wise.github.io/medfit/dev/reference/fit_mediation.md)
  passes it through `engine_args = list(control = )` (no new argument).
  A plain list still works and keeps its 0.17.0 meaning: every entry is
  an `nloptr` option, the same as `sem_control(nloptr = <list>)`.
  Results are unchanged; a fit made with the plain list and one made
  with the equivalent object are identical.
- Conflicting settings stop with class
  `medfit_error_sem_control_conflict`: a top-level `n_starts` that
  differs in value from `sem_control(n_starts = )`, or
  `optimizer = "slsqp"` with a different `nloptr` `algorithm`. Equal
  values in both places are accepted.
- FIML (`fit_sem(missing = "fiml")`) accepts
  [`sem_control()`](https://data-wise.github.io/medfit/dev/reference/sem_control.md)
  with `optimizer = "auto"`, an empty `nloptr` list and `n_starts`
  `NULL` or 3; anything else stops with `medfit_sem_fiml_error`, as a
  nonempty plain list already did.
- `fit@diagnostics$protocol` records the resolved search protocol of a
  sem engine fit: the estimator, the algorithm that ran, the number of
  starts and the start rule.
- Behavior note for
  [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md):
  any
  [`sem_control()`](https://data-wise.github.io/medfit/dev/reference/sem_control.md)
  object passed as `control`, including `sem_control(n_starts = 7)`,
  replaces the `nloptr` options the fit was made with in the two null
  refits, as an explicit list already did. A top-level `n_starts = 7`
  keeps them. This matters only for a fit made with non-default `nloptr`
  options; to keep them, give `n_starts` at the top level or repeat them
  in `sem_control(nloptr = )`.

### Added

- Two-level mediation (experimental): `TwoLevelMediationData` gains an
  optional last property, `source_version` (`character(0)` or one
  non-empty string), the version of the package that made the fit, and
  `lavaan_version` may now be `character(0)` for a fit lavaan did not
  make. Both are checked on construction and on assignment. The lavaan
  adapter fills both with the lavaan version. `summary()$provenance`
  gains `source_version` and keeps `lavaan_version`. This prepares the
  object for a fit not made by lavaan (the planned native two-level
  fitter, [\#394](https://github.com/data-wise/medfit/issues/394));
  existing calls construct the same objects, and objects saved by 0.17.0
  still print and summarize. The two-level API is experimental and may
  change without the usual deprecation period.

### Changes

- Two-level [`print()`](https://rdrr.io/r/base/print.html) header names
  the source and its version (for example `lavaan 0.7.3 fit`). A
  hand-built object whose `source_package` is not `"lavaan"` no longer
  shows `lavaan_version` as its own version, and an empty
  `lavaan_version` no longer leaves a double space. When the version is
  unknown, the header and the
  [`summary()`](https://rdrr.io/r/base/summary.html) Fit line print the
  source alone.

### Documentation

- The documentation calls medfit’s own maximum-likelihood SEM fitter
  “the sem engine” and shows `engine = "sem"` in examples; `"native"`
  appears where the docs explain the alias, in quoted messages and in
  history. A new guide, “Which engine should I use?”, separates the
  engine (which fitter), the estimator (listwise ML or bounded FIML) and
  the optimizer
  ([`sem_control()`](https://data-wise.github.io/medfit/dev/reference/sem_control.md)),
  and keeps the sem engine apart from extracting a
  [`lavaan::sem()`](https://rdrr.io/pkg/lavaan/man/sem.html) fit. The
  five sem engine model pages now follow the model-page template (hidden
  setup, a Next link).
- The nine sem engine articles have new addresses: `model-native`,
  `model-native-latent`, `model-native-constraints`,
  `model-native-multi` and `model-native-factors` are now `model-sem`,
  `model-sem-latent`, `model-sem-constraints`, `model-sem-multi` and
  `model-sem-factors`; `native-guide`, `native-quickstart`,
  `native-tutorial` and `native-defaults-0-15` are now `sem-guide`,
  `sem-quickstart`, `sem-tutorial` and `sem-defaults-0-15`. Each old
  address redirects to the new page and keeps its `#section` (for
  example `native-guide.html#bounded-fiml`), so existing links and
  bookmarks still work.

## medfit 0.17.0

### Release summary

- **Bounded FIML expansion.** Covariates (one or two), two parallel
  mediators and two serial mediators (the saturated graph or the pure
  chain) are fitted by `fit_sem(missing = "fiml", fixed_x = FALSE)`.
  They are **numerically verified against lavaan, not statistically
  admitted**: no interval coverage is established, and every non-`NULL`
  `source_fit` still stops with
  `medfit_error_fiml_inference_unavailable` before any draw, refit or
  worker.
- **Two-level mediation (experimental).**
  [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  on a two-level `lavaan` fit returns `TwoLevelMediationData`;
  `nie(level = )`,
  [`twolevel_statistic()`](https://data-wise.github.io/medfit/dev/reference/twolevel_statistic.md)
  and the contrast are **experimental** and may change without the usual
  two-month deprecation period (the native two-level fitter, a later
  milestone, could change the object). The lavaan floor is now
  `>= 0.7-3`.
- **Known issue.**
  [`compare_lr()`](https://data-wise.github.io/medfit/dev/reference/compare_lr.md):
  lavaan’s product-null fit returns an LR above medfit’s reference on
  about 30% of gate runs; medfit flags it correctly
  ([\#320](https://github.com/data-wise/medfit/issues/320), open).
- **Known issues, open.**
  [\#369](https://github.com/data-wise/medfit/issues/369) (reconcile the
  [\#249](https://github.com/data-wise/medfit/issues/249) and
  [\#357](https://github.com/data-wise/medfit/issues/357) task lists
  with the merged comparison-engine and sign-branch work; bookkeeping,
  no behavior change) and
  [\#394](https://github.com/data-wise/medfit/issues/394) (a native
  joint two-level fitter, S4, and latent mediators, S5, remain; S4 and
  S5 are no-go for now, and object-based cluster bootstrap dispatch
  stays deferred).
- **Packaging.** RMediation joins `Suggests`; `TwoLevelMediationData`
  has a names-only `@usage` block so R CMD check stays clean
  ([\#426](https://github.com/data-wise/medfit/issues/426)).
- GitHub-only release; CRAN stays on hold
  ([\#83](https://github.com/data-wise/medfit/issues/83)).

### Documentation

- Two new Guides articles: “Two-level workflow, step by step”
  (`guide-twolevel-tutorial`, a checked, evaluated walkthrough from a
  `lavaan` fit to a reported result) and “How medfit is organized”
  (`guide-architecture`, Mermaid diagrams of the classes, engines and
  generics). The Troubleshooting guide now lists
  `medfit_warning_vcov_diagonal` and `medfit_error_search_evidence`. A
  new `CONTRIBUTING.md` describes the branch flow, the local gates and
  the hosted checks. `test-condition-docs.R` fails when a classed
  condition in `R/` is named nowhere in the docs.

- The native-engine book (ten chapters, 1 to 8 on the native engine, 9
  on the lavaan two-level adapter and 10 on 2-1-1 cluster mediation,
  titled “The medfit engines and model classes”) has moved out of this
  repository into its own private repository, with its history, and is
  no longer published or linked from the package website. `book/` is
  removed from the source tree; the identities its chapters teach stay
  tested here (`test-native-identities.R`, formerly part of
  `test-native-book.R`), and the oracles for the two-level adapter and
  cluster mediation stay in `test-twolevel-*.R` and
  `test-cluster-211.R`. Links from the native guide, quickstart,
  tutorial, model page, cookbook and defaults article to the book are
  removed.

- New model page “Two-level mediation (1-1-1)” (`model-twolevel`),
  cookbook recipe 23, a methods section (the estimand, the delta method
  with the cross-level covariance, the caveats), troubleshooting rows
  for the two-level conditions, and glossary terms. The page states the
  estimand’s limits: fixed slopes (the average with random slopes is
  ab + sigma_ab), latent rather than manifest cluster means, a contrast
  that is descriptive and not a test, and thresholds (50 clusters, ICC
  0.01 and 0.05) that are judgments. The page and recipe also show
  [`twolevel_statistic()`](https://data-wise.github.io/medfit/dev/reference/twolevel_statistic.md)
  and say to report the percentile interval of a cluster bootstrap, not
  the standard deviation of its draws (inadmissible refits are kept,
  which gives the between effects heavy tails).

- New articles “probmed and medfit” and “RMediation and medfit”: what
  each dependent adds, which medfit objects it accepts (a feature table
  whose statuses a test checks against live calls into probmed 0.4.1 and
  RMediation 1.11.1, skipped when they are absent), and one worked
  example each.

### Changes

- The Suggests floor for `lavaan` is now `>= 0.7-3` (was `>= 0.6-0`),
  set by the two-level adapter. The two-level and
  `extract-lavaan-multilevel` tests pass on lavaan 0.7-3 (the version
  every hosted CI leg installs) and 0.7-2, and fail on 0.6-19 and
  0.6-12: those versions refuse a cluster bootstrap in a multilevel fit
  (`se = "bootstrap"` must be `"none"`, `"standard"` or
  `"robust.huber.white"`), and 0.6-12 also differs at about 1e-8 on
  single-level cluster-robust paths. Whether the adapter works on 0.7-0
  and 0.7-1 is unverified (neither is on CRAN).

### Added

- The two-level contrast `NIE_within - NIE_between` is now returned
  unless **both** `a` and `b` are equated across levels (it was `NA`
  when either was). With only `a` equated it is `a (b_w - b_b)`, with
  only `b` equated `(a_w - a_b) b`, each with a delta-method SE from the
  joint covariance, equal to lavaan’s `:=` definition (still
  descriptive, not a test). With both equated it is `NA` (zero by
  constraint) with `medfit_warning_twolevel_constrained`, and
  `twolevel_statistic("nie_contrast")` raises
  `medfit_error_twolevel_constrained`. Behavior change relative to the
  pre-release adapter on `dev`; no released version had the old rule.

- `cross_level_equal` also finds an equality lavaan keeps as two
  parameters (for example `a^2 - a2^2 == 0`): a path is recorded as
  equated when the estimated difference of its two level estimates and
  the variance of that difference are both effectively zero (defaults
  `1e-6` relative to `max(1, |estimate|)` and `1e-10` relative to the
  summed variances; options `medfit.twolevel_equal_diff` and
  `medfit.twolevel_equal_var`). The correlation of the two estimates is
  not used: correlation -1, or +1 between proportional unequal paths,
  does not imply equality.

- [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  on a two-level `lavaan` fit (`level:` blocks, `cluster =`) now returns
  the new `TwoLevelMediationData`: the a, b and c’ paths at the within
  and the between level (one mediator, linear, no products, latent
  cluster means), read from the fit’s parameter table by free-parameter
  index with the sub-block of the joint covariance, plus per-variable
  ICCs. Behavior change: this call was refused in the previous
  development version
  ([\#395](https://github.com/data-wise/medfit/issues/395)) and returned
  the within level only before that. When the between level is not
  identified (a treatment or mediator ICC below 0.01, a non-finite or
  non-positive definite between covariance) the object is within-only
  and warns with `medfit_between_unidentified`; a non-converged fit
  without a usable within block errors with
  `medfit_error_twolevel_unusable`. Three-level and multigroup fits are
  still refused. Bootstrap callbacks are
  [`twolevel_statistic()`](https://data-wise.github.io/medfit/dev/reference/twolevel_statistic.md)
  (below).

- `TwoLevelMediationData` has effects and inference.
  [`nie()`](https://data-wise.github.io/medfit/dev/reference/nie.md),
  [`nde()`](https://data-wise.github.io/medfit/dev/reference/nde.md),
  [`te()`](https://data-wise.github.io/medfit/dev/reference/te.md) and
  [`pm()`](https://data-wise.github.io/medfit/dev/reference/pm.md) take
  `level = "within"` (the default), `"between"` or `"both"`;
  `nie(level = "contrast")` is the within minus between indirect effect
  (descriptive, not a test; no contrast exists for
  [`nde()`](https://data-wise.github.io/medfit/dev/reference/nde.md),
  [`te()`](https://data-wise.github.io/medfit/dev/reference/te.md) or
  [`pm()`](https://data-wise.github.io/medfit/dev/reference/pm.md),
  which error with `medfit_error_twolevel_level`).
  [`paths()`](https://data-wise.github.io/medfit/dev/reference/paths.md),
  [`decompose()`](https://data-wise.github.io/medfit/dev/reference/decompose.md),
  [`coef()`](https://rdrr.io/r/stats/coef.html),
  [`vcov()`](https://rdrr.io/r/stats/vcov.html),
  [`nobs()`](https://rdrr.io/r/stats/nobs.html),
  [`confint()`](https://rdrr.io/r/stats/confint.html),
  [`tidy()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md),
  [`glance()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  and [`summary()`](https://rdrr.io/r/base/summary.html) work through
  the one delta-method gradient builder, over the joint covariance of
  the paths, so the cross-level covariance enters the contrast SE.
  Between effects of a within-only object are `NA` with
  `medfit_between_unidentified`; the contrast is `NA` with
  `medfit_warning_twolevel_constrained` when both a and b are equated
  across levels. Intervals are Wald (no small-sample correction).

- [`twolevel_statistic()`](https://data-wise.github.io/medfit/dev/reference/twolevel_statistic.md)
  builds the scalar callback
  [`bootstrap_mediation()`](https://data-wise.github.io/medfit/dev/reference/bootstrap_mediation.md)
  needs for a two-level effect (`nie_within`, `nie_between`,
  `nie_contrast`, the other per-level effects and the six paths). Given
  a `TwoLevelMediationData` it is the parametric callback; given a
  two-level `lavaan` fit (plus `treatment`, `mediator`, `outcome`) it
  refits the fit’s own model on each cluster resample, with a cluster
  drawn twice refitted as two clusters. A refit that errors, warns, does
  not converge or leaves the between level unidentified is a failed
  replicate, excluded and counted in the bootstrap warning. A between
  effect of a within-only object and the contrast of a fit with `a` and
  `b` both equated across levels raise `medfit_between_unidentified` and
  `medfit_error_twolevel_constrained`.
  [`bootstrap_mediation()`](https://data-wise.github.io/medfit/dev/reference/bootstrap_mediation.md)
  now accepts a `TwoLevelMediationData` as `mediation_data`.
  Object-based cluster bootstrap dispatch is still deferred
  ([\#394](https://github.com/data-wise/medfit/issues/394)).

- Hardening of the two-level adapter (all before the first release of
  the adapter, no change to a valid fit’s numbers):

  - Behavior change: the `TwoLevelMediationData` validator now rejects
    non-finite `estimates`, a `vcov` that is not symmetric or has a
    negative diagonal, `fixed_paths` that are not rows of `estimates`,
    and `n_obs` that differs from `sum(cluster_sizes)`. The constructor
    errors on such objects instead of storing them, so a bad object
    fails at creation rather than returning wrong effects later.
  - [`pm()`](https://data-wise.github.io/medfit/dev/reference/pm.md)
    (with its standard error and the
    [`twolevel_statistic()`](https://data-wise.github.io/medfit/dev/reference/twolevel_statistic.md)
    callback) is `NA` with the existing warning when
    `|TE| < sqrt(eps) * max(|NIE|, |NDE|)` at that level (was: below
    `eps`), so a near-zero total effect gives `NA` instead of a huge
    proportion. The rule is stated in the methods article.
  - An invalid variance on the diagonal of `vcov` (negative, missing or
    non-finite) gives an `NA` standard error and one
    `medfit_warning_vcov_diagonal`, in the path standard errors of
    [`summary()`](https://rdrr.io/r/base/summary.html) and in the
    extractor’s audit table, instead of a silent `NaN`.
  - `lavaan_version` records the version of the lavaan that fitted the
    model (`"0.7-3"` is stored as `"0.7.3"`), not the installed one.
  - The admissibility check on a refit no longer swallows errors: an
    error in reading the fit now stops instead of counting as
    inadmissible.
  - [`twolevel_statistic()`](https://data-wise.github.io/medfit/dev/reference/twolevel_statistic.md)
    captures the refit environment when it is called, not when the
    callback first runs, so the objects named in the fit’s call (data,
    control lists) resolve in the environment that built the callback;
    [`?twolevel_statistic`](https://data-wise.github.io/medfit/dev/reference/twolevel_statistic.md)
    documents this. An input that is neither a `TwoLevelMediationData`
    nor a two-level lavaan fit is now the classed error
    `medfit_error_twolevel_unsupported`.
  - The `source_package` and `data` slots stay, documented as kept for
    the dependents contract shared with the other mediation classes
    (`data` is always `NULL` for the lavaan adapter).

- [`print()`](https://rdrr.io/r/base/print.html) and
  [`summary()`](https://rdrr.io/r/base/summary.html) of a serial FIML
  object (`FIMLSerialMediationData`) now name the variant (saturated, or
  the pure chain without shortcut paths) and the covariates on the line
  under the chain. The printed numbers are unchanged.

- Bounded Gaussian random-X FIML now also fits the two serial forms (the
  saturated graph and the pure chain) with TWO observed covariates `Z1`
  and `Z2`, both predicting `M1`, `M2` and `Y`, with the same three
  disturbance zeros written. The three exogenous covariances (`X ~~ Z1`,
  `X ~~ Z2`, `Z1 ~~ Z2`) are all written or none: a partial set is
  refused with a reason that names it, and every exogenous variable
  needs a written `Y` path (free, or at most one fixed at exactly zero).
  The saturated model has 27 free parameters (26 with the direct path
  fixed) and is just identified with a free direct path; the chain has
  25 (24), with 2 (3) degrees of freedom. The extracted paths are the
  treatment’s coefficients, never a covariate’s. In the saturated graph
  with a free direct path either covariate may be named the treatment;
  with a fixed-zero direct path the variable carrying the fixed zero is
  the only valid treatment and naming another one says so (a classed
  `medfit_error_fiml_extract_unsupported`). In the pure chain the
  treatment is structural, the exogenous variable with no path to `M2`:
  leaving a variable out of the equation of `M2` makes it the treatment
  (exactly one variable may be left out), and naming a covariate is
  refused. Three or more covariates stay refused. Verified against
  lavaan (estimates, covariance, logLik, `:=` effects, the relabeled
  treatment for each covariate), a closed-form equation-wise OLS oracle,
  an independent rowwise likelihood and Hessian, and OpenMx; not
  calibrated for coverage or statistically admitted.

- Bounded Gaussian random-X FIML now also fits the two serial forms (the
  saturated graph and the pure chain) with ONE observed covariate `Z`:
  `M1 ~ X + Z`, `M2 ~ M1 + X + Z` (saturated) or `M2 ~ M1 + Z` (chain),
  `Y ~ ... + X + Z`, with the same three disturbance zeros written, a
  free covariance of `X` and `Z`, and every exogenous variable needing a
  written `Y` path (free, or at most one fixed at exactly zero, which
  makes that variable the treatment). The saturated model has 20 free
  parameters (19 with the direct path fixed) and is just identified with
  a free direct path; the chain has 18 (17), with 2 (3) degrees of
  freedom. The extracted paths are the treatment’s coefficients (`a`,
  `a2`, `d1`, `b1`, `b`, `c_prime`, or `a`, `d1`, `b`, `c_prime` for the
  chain) with the full covariance from the fitted information; the
  covariate’s coefficients are never paths and the covariate is recorded
  in `fit_context`. In the saturated graph with a free direct path a
  covariate may be named the treatment; in the pure chain the treatment
  is the structural variable with no path to `M2` and naming a covariate
  is refused with `medfit_error_fiml_extract_unsupported`. Effects,
  per-effect origin rules and consumer refusals are those of the
  no-covariate forms. A second covariate is the entry above; three or
  more stay refused. Verified against lavaan (estimates, covariance,
  logLik, `:=` effects, the relabeled covariate treatment), a
  closed-form equation-wise OLS oracle, an independent rowwise
  likelihood and Hessian, and OpenMx; not calibrated for coverage or
  statistically admitted.

- Bounded Gaussian random-X FIML now also fits the pure chain of two
  serial mediators with no covariates: `M1 ~ X`, `M2 ~ M1`, `Y ~ M2`
  (plus `Y ~ X` free, `0*X` or omitted), with `X -> M2` and `M1 -> Y`
  absent and the same three disturbance zeros written. Unlike the
  saturated graph the chain is overidentified (12 free parameters, 11
  with the direct path fixed, against 14 moments: 2 and 3 degrees of
  freedom), so its likelihood is a restriction the data can reject; a
  pair of variables that is never observed together fits more often than
  in the saturated graph. A graph with exactly one shortcut, or a fixed
  or labeled shortcut, is still refused.
  [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  returns a `FIMLSerialMediationData` object whose paths are `a`, `d1`,
  `b` and `c_prime` (no `a2` or `b1` exist) with the 4 x 4 covariance
  from the fitted information;
  [`nie()`](https://data-wise.github.io/medfit/dev/reference/nie.md) and
  `nie(type = "total")` are the same effect `a * d1 * b`,
  [`te()`](https://data-wise.github.io/medfit/dev/reference/te.md) adds
  `c_prime`, and the standard errors of both indirect rows are withheld
  together only where at least two of `a`, `d1`, `b` are exactly zero.
  [`paths()`](https://data-wise.github.io/medfit/dev/reference/paths.md),
  [`tidy()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md),
  `coef(type = "paths")`,
  [`summary()`](https://rdrr.io/r/base/summary.html) and
  [`confint()`](https://rdrr.io/r/stats/confint.html) list the four
  paths (`c_prime` with value 0 and standard error 0 when it is fixed).
  [`pm()`](https://data-wise.github.io/medfit/dev/reference/pm.md),
  [`quick()`](https://data-wise.github.io/medfit/dev/reference/quick.md),
  [`glance()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  and bootstrap intervals stay refused, and
  `bootstrap_mediation(source_fit = )` stays withheld. The predictor
  lists of an extracted serial object must now match its variant
  exactly. Verified against lavaan (restriction test, estimates,
  covariance and effects), OpenMx for one cell and an independent
  likelihood; not calibrated for coverage or statistically admitted.

- Bounded Gaussian random-X FIML now also fits two serial mediators in
  the saturated forward graph with no covariates: `M1 ~ X`,
  `M2 ~ M1 + X`, `Y ~ M1 + M2 + X` (the direct path free, `0*X` or
  omitted) with the three disturbance zeros written (`M1 ~~ 0*M2`,
  `M1 ~~ 0*Y`, `M2 ~~ 0*Y`; an omitted or free statement is refused).
  The model has 14 free parameters (13 with the direct path fixed), is
  just identified with the direct path free, in which case it fails
  closed when a pair of variables is never observed together (with the
  direct path fixed some such pairs still fit).
  [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  needs both mediators in the fitted order (the reversed order is
  refused) and returns a `FIMLSerialMediationData` object with the full
  covariance of `a`, `a2`, `d1`, `b1`, `b` and `c_prime`;
  [`nie()`](https://data-wise.github.io/medfit/dev/reference/nie.md) is
  the chain effect and `nie(type = "total")` the sum of every indirect
  path, both with delta-method standard errors from the full covariance.
  [`paths()`](https://data-wise.github.io/medfit/dev/reference/paths.md),
  [`tidy()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md),
  `coef(type = "paths")`,
  [`summary()`](https://rdrr.io/r/base/summary.html) and
  [`confint()`](https://rdrr.io/r/stats/confint.html) report all six
  paths, and `confint(parm = "effects")` also reports `nie_total`. The
  standard error of an indirect effect is withheld only where its delta
  gradient is exactly zero (per effect).
  [`pm()`](https://data-wise.github.io/medfit/dev/reference/pm.md),
  [`quick()`](https://data-wise.github.io/medfit/dev/reference/quick.md),
  [`glance()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  and bootstrap intervals are refused for these objects, and
  `bootstrap_mediation(source_fit = )` stays withheld
  (`medfit_error_fiml_serial_source_fit` behind the guard). Serial
  models with covariates and other serial shapes stay refused. Verified
  against lavaan (and OpenMx for one cell), the unrestricted
  multivariate normal maximum likelihood and an independent likelihood;
  not calibrated for coverage or statistically admitted.

- Bounded Gaussian random-X FIML now also fits two parallel mediators
  with one or two observed covariates (`M1 ~ X + Z`, `M2 ~ X + Z`,
  `Y ~ M1 + M2 + X + Z`, and the two-covariate analogue), in both
  residual forms (`M1 ~~ 0*M2` written, or the free, label-less
  `M1 ~~ M2`), each with a free or exactly zero direct path. The
  covariate rules are those of the one-mediator covariate form: every
  covariate enters both mediator equations and the outcome equation, the
  exogenous variables have a free joint covariance (write every pair or
  none), every exogenous variable needs a written `Y` path (one may be
  fixed at zero and is then the treatment), and any variable may be
  incomplete. The free-parameter count is 18 to 20 with one covariate
  and 25 to 27 with two. With no `Y` path fixed at zero,
  [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  may name any exogenous variable as the treatment; it returns a
  `FIMLParallelMediationData` object with the full covariance of `a1`,
  `a2`, `b1`, `b2` and `c_prime` (covariate coefficients stay in the
  fitted covariance, not among the paths). Serial mediators with
  covariates, three or more mediators and three or more covariates stay
  refused. The fits are verified against lavaan (and OpenMx for one
  cell) and an independent likelihood, not calibrated for coverage or
  statistically admitted; `bootstrap_mediation(source_fit = )` stays
  withheld and a covariate parallel fit is also refused with
  `medfit_error_fiml_covariate_source_fit`.

- Bounded Gaussian random-X FIML
  (`fit_sem(missing = "fiml", fixed_x = FALSE)` and
  [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md))
  now also fits two parallel mediators without covariates: `M1 ~ X`,
  `M2 ~ X`, `Y ~ M1 + M2` with a free or exactly zero direct path.
  Independent residuals need `M1 ~~ 0*M2` written (an omitted statement
  is refused, since lavaan’s default would free it); a free, label-less
  `M1 ~~ M2` fits the mediator residual covariance. The free-parameter
  count is 12 or 13 (independent) and 13 or 14 (free covariance). A
  labeled, fixed nonzero, bounded, tied or constrained covariance is
  refused, as are serial mediators and three or more mediators (parallel
  mediators with covariates are described in the entry above).
  [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  returns a `FIMLParallelMediationData` object with the full covariance
  of `a1`, `a2`, `b1`, `b2` and `c_prime`, so the standard error of the
  sum of the indirect effects keeps the cross-path terms. Extraction
  refusals for this form have class
  `medfit_error_fiml_extract_unsupported`. The fits are numerically
  verified, not calibrated for coverage or statistically admitted;
  delta-method Wald intervals are available, while
  `bootstrap_mediation(source_fit = )` stays withheld
  (`medfit_error_fiml_inference_unavailable`) and a parallel fit is also
  refused with `medfit_error_fiml_parallel_source_fit`. At an exact
  origin (every `a_j` and `b_j` equal to 0) the delta gradient of the
  NIE is zero, so
  [`tidy()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  and `confint(parm = "effects")` withhold the NIE interval (NA plus a
  note), as for the single-mediator FIML object.

- Bounded Gaussian random-X FIML
  (`fit_sem(missing = "fiml", fixed_x = FALSE)` and
  [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md))
  now also fits one covariate `Z` or two covariates `Z1`, `Z2` besides
  X, M and Y: `M ~ X + covariates`, `Y ~ M + X + covariates`, a free
  joint covariance among the exogenous variables (write every pair or
  none; a partial set is refused), independent disturbances, any
  variable incomplete, and a free or exactly zero direct path. Both
  outcome paths are required. With no fixed outcome path any exogenous
  variable may be the treatment in
  [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md);
  with exactly one fixed at zero, that variable is. Three or more
  covariates, a covariate on one equation only, residual covariances,
  constraints, interactions, serial models and covariates combined with
  parallel mediators stay refused. The fits are implemented and
  numerically verified against lavaan and an independent likelihood;
  they are not calibrated for coverage or statistically admitted, and
  neither are their normal intervals.
  `bootstrap_mediation(source_fit = )` stays withheld for every FIML
  fit, and covariate fits are also refused with
  `medfit_error_fiml_covariate_source_fit`. Fits with three variables
  are unchanged.

- Bounded FIML retained-row and Gaussian parameter-draw intervals for
  the simple model are implemented behind
  `bootstrap_mediation(source_fit = ..., effect = ...)` but
  **withheld**: every non-`NULL` `source_fit` is refused with the
  classed error `medfit_error_fiml_inference_unavailable` before any
  other check, draw or refit, until statistical admission is decided.
  They have numerical verification only; no interval coverage has been
  established. Calls without `source_fit` and FIML fitting and
  extraction are unchanged.

## medfit 0.16.0

### Added

- A focused minibook unit teaches bounded FIML with a partial-row
  likelihood calculation, missingness-pattern counts, explicit
  fitting/extraction settings, supported inference and refusals, and an
  executed exercise answer. It supplements the seven complete-data
  chapters without expanding FIML support.

- Bounded FIML regression tests add observed-X MAR,
  combined-pattern/empty-row, joint-affine and near-singular fixtures
  for both direct-path parameterizations. They strengthen exact
  rank-refusal, parameter-naming and numerical-receipt checks; this adds
  validation evidence without changing FIML support or acceptance
  limits.

- Bounded FIML integration adds exact `missing = "fiml"` opt-in to
  [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
  and native
  [`fit_mediation()`](https://data-wise.github.io/medfit/dev/reference/fit_mediation.md)
  engine arguments, preserving listwise defaults and positional calls.
  It retains partially observed rows for three-variable Gaussian
  random-X mediation with a free or zero direct path, assuming ignorable
  missingness under that joint model. Choosing FIML does not establish
  MAR or protect against MNAR. Explicit `fixed_x = FALSE`, a mean
  structure, observed/model SEs, no weights and the validated
  fixed-start protocol are required. Likelihood/IC summaries and
  unstandardized extracted effects are supported; model tests,
  bootstrap, profiles and MBCO remain unavailable.

- Native fits with one supported nonzero-product equality now fit both
  sign branches independently before choosing the lowest accepted
  discrepancy. Bounds can exclude a branch; an unresolved required
  branch stops the fit. A separate internal `search_evidence` record
  reports branch coverage and actual attempts, without claiming a global
  optimum. Repeated factors, multiple product equalities and constraints
  coupled to either factor retain local search. Residual diagnostics use
  only an already available matching reference covariance; missing
  reference covariance is reported as unavailable and triggers no
  additional fit.

### Fixed

- [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  on a lavaan fit with more than one level (`level:` blocks with
  `cluster =`) now stops with the classed error
  `medfit_error_lavaan_multilevel`. It used to return an ordinary
  `MediationData` built from the within block alone, with `n_obs` equal
  to the total number of rows. This is a correctness fix (behavior
  change, no deprecation period): fit a single-level model, or use the
  two-level adapter planned in
  [\#394](https://github.com/data-wise/medfit/issues/394). A multigroup
  lavaan fit (`group =`) is likewise refused, with
  `medfit_error_lavaan_multigroup`; it used to return the first group’s
  paths with the total sample size. Single-level, single-group fits
  (also with `cluster =` robust SEs) are unchanged.

- Generic help and the README now distinguish bounded FIML normal
  summaries from deferred bootstrap, proportion-mediated and comparison
  operations, including the different
  [`glance()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  support on source fits and extracted objects.

- The native guide’s bounded FIML example now uses continuous Gaussian
  random-X data instead of the bundled demo’s binary treatment. Both
  supported entry points are executed, with a regression guard against
  reintroducing binary X.

- Hosted coverage runs only on pull requests to `main` and pushes to
  `main`, including metadata-only release changes. Development-branch
  pushes and pull requests use local validation instead. Other fast
  hosted checks remain enabled; expensive platform and OpenBLAS checks
  remain deferred until release to main.

- Source archives retain the nonlinear covariance gate used by the
  package tests.

- Native fits with active nonlinear constraints now use the constraint
  curvature in observed-information standard errors and in the observed
  sandwich bread. Expected-information standard errors retain their
  Fisher information definition. Covariance also uses the optimizer’s
  effective variance floors, so an active floor is pinned rather than
  treated as a free direction. Active inequalities and bounds give a
  local tangent covariance; it does not describe the full boundary
  sampling distribution.

- Only explicit non-positive-definite information or negative-variance
  diagnostics retain an accepted likelihood through
  `medfit_sem_covariance_error` and an internal
  [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
  null. Other covariance errors propagate unchanged. Singular
  information continues to warn and return an `NA` covariance.

### Removed

- `options(medfit.native_defaults)` is removed, as announced in 0.15.0.
  Since 0.15.0 the option had no effect (it only printed one message per
  session); it now does nothing and prints nothing. The message class
  `medfit_message_option_obsolete` no longer exists. Pass `fixed_x` and
  `meanstructure` explicitly to choose.

## medfit 0.15.0

### Native engine defaults flipped (0.15.0)

**Behavior change for
[`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
and `fit_mediation(engine = "native")`.** An unset `fixed_x` now means
the exogenous observed variables (lavaan’s `fixed.x = TRUE`) and an
unset `meanstructure` now means `TRUE`, so a default native fit matches
a default [`lavaan::sem()`](https://rdrr.io/pkg/lavaan/man/sem.html)
fit. This is the flip announced in 0.14.0 and in \[BREAKING\]
[\#329](https://github.com/data-wise/medfit/issues/329); `FALSE` and
`NULL` stay valid values, and an explicit argument is always kept as
given.

- **What does not move.** The structural estimates and their standard
  errors. The native-defaults oracle matrix (557 rows against lavaan)
  gives 503 pass, 54 declared limit and 0 block, the same counts as the
  0.14.0 baseline; the neutrality check against 0.14.1 (explicit old
  defaults) differs by 0.
- **What moves.** The conditional
  [`logLik()`](https://rdrr.io/r/stats/logLik.html) (the fixed exogenous
  block is no longer in the likelihood), the parameter count `npar`,
  [`AIC()`](https://rdrr.io/r/stats/AIC.html) and
  [`BIC()`](https://rdrr.io/r/stats/AIC.html), and the names in
  [`coef()`](https://rdrr.io/r/stats/coef.html),
  [`vcov()`](https://rdrr.io/r/stats/vcov.html) and
  [`tidy()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  (the exogenous variances, covariances and intercepts are fixed rows,
  and every observed intercept is a free row). Which random start a
  multi-start fit tries can change, because the retry seed follows the
  parameter names.
- An unset `fixed_x` resolves to an explicit character subset of the
  exogenous observed variables (`glance()$fixed_x` names it). A variable
  a `~~` or `~1` statement names is left free with a message of class
  `medfit_message_fixed_x_lenient`; an explicit `fixed_x = TRUE` still
  errors there.
- `options(medfit.native_defaults = "0.15")` is obsolete: it is ignored,
  with one message per session (class `medfit_message_option_obsolete`;
  removed in the development version). The
  `medfit_warning_default_change` warning no longer fires.
- To keep the 0.14.x results, pass
  `fixed_x = FALSE, meanstructure = NULL`.
- [`AIC()`](https://rdrr.io/r/stats/AIC.html) and
  [`BIC()`](https://rdrr.io/r/stats/AIC.html) keep medfit’s own
  parameter count, which includes the observed means that are not fixed
  whether or not they are in the parameter vector. It equals lavaan’s
  count when lavaan fits the mean structure, so medfit’s AIC and BIC
  equal those of `lavaan::sem(..., meanstructure = TRUE)` under any
  `fixed_x`; a default
  [`lavaan::sem()`](https://rdrr.io/pkg/lavaan/man/sem.html) fits no
  mean structure, and against it medfit’s AIC is larger by 2k and its
  BIC by k log n (k = the observed means not fixed; k = 2 in the worked
  example of the article). The conditional
  [`logLik()`](https://rdrr.io/r/stats/logLik.html) equals lavaan’s.
- In 0.15.0 missing data stays listwise deletion, with no `missing =`
  argument or FIML. Bounded opt-in FIML was introduced in 0.16.0.
- [`compare_lr()`](https://data-wise.github.io/medfit/dev/reference/compare_lr.md)
  runs on fits made under the new defaults. Its known limit
  ([\#320](https://github.com/data-wise/medfit/issues/320)) is unchanged
  by the flip: on the pinned design (15 seeds by 4 cells) the lavaan run
  ended above medfit’s reference in 18 of 60 runs and OpenMx in 13 of
  60, the same counts as before, with no mislabeled row.
- Docs:
  [`?fit_sem`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md),
  [`?fit_mediation`](https://data-wise.github.io/medfit/dev/reference/fit_mediation.md),
  [`?compare_lr`](https://data-wise.github.io/medfit/dev/reference/compare_lr.md),
  [`?"medfit-syntax"`](https://data-wise.github.io/medfit/dev/reference/medfit-syntax.md),
  the “Native defaults in 0.15.0” article and the guides describe the
  new defaults. The other articles, the book and the cookbook are
  updated separately.

## medfit 0.14.1

### Outcome ledger for native zero-product fits and MBCO

- Every native fit, zero-product branch and
  [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
  null now keeps a versioned outcome ledger (`fit@diagnostics$ledger`):
  a stable ID, the exact restriction, the estimation sample and
  likelihood domain, the optimizer’s acceptance state, the discrepancy,
  whether a feasible point was witnessed, covariance availability,
  retained warnings and messages, and the original condition. An
  unresolved branch is unknown, never certified infeasible, and a
  complete enumeration is not a global-optimum certificate.
- No result changes. An unresolved required zero-product branch is still
  the `medfit_error_no_convergence` error and never a fit
  ([\#303](https://github.com/data-wise/medfit/issues/303)); the error
  now carries the ledger of every required branch as `$ledger`, and the
  best surviving branch’s discrepancy as `$best_survivor` (diagnostic
  only, never a p-value). The notices of a failed branch are in the
  ledger; messages keep their text. The sample is stored once, on the
  root node.
  [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
  keeps its unresolved result (an `NA` statistic, `unresolved` `TRUE`)
  and carries the ledger as `$ledger`;
  [`compare_lr()`](https://data-wise.github.io/medfit/dev/reference/compare_lr.md)’s
  `$reference` carries it too.
- A fit whose ledger is missing, malformed or does not describe the fit
  is refused by
  [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
  with a `medfit_error_ledger` error (a fit made before this release
  must be refitted). A zero-product model whose restrictions exceed the
  64-branch cap still stops with its plain error; it now carries a
  ledger whose enumeration state is `not_enumerated`.
- [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
  validates its own root ledger (the full fit and one node per tested
  null, in order, each tied to the returned `$tests` table and the
  settings of the refit) before returning, and refuses a malformed one
  with `medfit_error_ledger`. No result or message changes; the ledger
  of a failed null records `se_type` `"model"`, the setting its refit
  used.
- Warnings and messages raised before an error are no longer replayed on
  the error; they are kept in `$ledger` only.
- Internal: fits hold their warnings and messages while running and
  replay them as condition objects, so their classes now reach the
  caller.

### Literal zero/nonzero certificates for native zero-product fits (D2)

- A zero-product branch whose equalities contradict by literal syntax
  (an explicit `label == 0` with an explicit finite nonzero literal
  equality on the same label, as `a == 0` with `a == 1`) is certified
  empty: it is kept in the ledger with the proof and an unavailable
  likelihood, and is not fitted. A union returns only if at least one
  branch resolves and every other branch resolves or is certified empty.
  No tolerance, solver status, bound, affine contradiction or fixed
  table value is a proof; a failed branch stays unknown and the fit
  stays the `medfit_error_no_convergence` error.
- Behavior change: a direct fit whose own equalities contradict
  literally now stops before the optimizer with `medfit_sem_infeasible`,
  whose message (“literal zero/nonzero contradiction: constraint … is
  violated by …”) keeps the optimizer’s wording. The semantics are
  exact, with no tolerance: any finite nonzero literal contradicts zero,
  so `a == 0` with `a == 1e-9` (or `1e-12`) now stops with
  `medfit_sem_infeasible` where `dev` returned a fit, and in a
  zero-product union `a1 * b1 == 0` with `a1 == 1e-12` now selects the
  `b1 == 0` branch instead of the `a1 == 0` branch. A union whose
  branches are all certified empty stops with `medfit_sem_empty_union`.
  Both are `medfit_error_no_convergence` errors carrying `$ledger`, so
  [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
  and
  [`compare_lr()`](https://data-wise.github.io/medfit/dev/reference/compare_lr.md)
  report them as unresolved.

### Branch map and raw cap for native zero-product fits (D3)

- A ledger node whose constraints hold zero-product rows now carries
  `branch_map`: the raw combination count (`raw_count`), the factor
  counts from the parser (`factor_counts`), a structural restriction-set
  ID for each raw row (`raw_to_canonical`) and the number of distinct
  sets (`unique_count`). Duplicate or permuted products (as `a*b == 0`
  written twice) collapse to the same ID; no affine solving is done, so
  it is not an equivalence certificate. Execution is unchanged: every
  raw row is still fitted in the original order and ties go to the
  first. No result changes.
- The 64-branch cap counts raw combinations, duplicates included, and is
  now checked with overflow-safe arithmetic before the branch grid is
  allocated, so a model with a very large product count is refused with
  the same error instead of exhausting memory. The refusal message
  prints the count without scientific notation, marks a count above 2^53
  as approximate and names an overflow (`overflow (Inf)`); the numeric
  `raw_count` and `enumeration$required` are `Inf` on overflow. An
  over-cap model is refused on its raw count alone: no literal
  certificate is tried and nothing is fitted. Its ledger has
  `enumeration$state = "not_enumerated"` and a `not_enumerated` map with
  an unknown unique count and no raw mapping. The message text for
  counts of 65 to 2^31 is unchanged.
- The map is rebuilt from each node’s own constraints when the ledger is
  validated, so a forged ID, count or state makes
  [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
  refuse the fit with a `medfit_error_ledger` error. A fit stored by a
  development build that predates the map (zero-product models only)
  must be refitted for the same reason.

### Covariance-stage evidence for native fits (D4)

- When the optimizer accepts a native fit and the covariance stage then
  fails, the accepted likelihood and its context are kept as evidence in
  a typed error, `medfit_sem_covariance_error`, never a returned fit
  ([\#303](https://github.com/data-wise/medfit/issues/303)). The class
  is a sibling of `medfit_error_no_convergence`, not a refinement: no
  optimizer failed, so the handlers that turn an optimizer failure into
  an unresolved result do not take it. It carries `$ledger` (the node,
  with `covariance` `failed` and the original condition in `post_fit`)
  and `$partial` (the accepted fit without `vcov` or `defined`); its
  message is the original one. A failure of any other kind (model, data,
  optimizer, objective, an invalid definition) is unchanged and gets no
  covariance certificate.
- A zero-product union with a covariance failure in one branch stops the
  same way after every branch has a likelihood. The root reports the
  first failing branch’s evidence, in branch order, even when another
  branch is the minimum; the branch IDs in the ledger say which one
  failed. A branch that did not converge still stops the call with
  `medfit_error_no_convergence` first.
- [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
  keeps the likelihood of a refit null whose covariance stage failed,
  after checking that it is the null that was asked for (same rows,
  domain, one more restriction). The statistic and p-value are
  unchanged, a warning names the failure, and the node of that null
  records `covariance = "failed"` and its notices. No covariance or
  standard error is invented, and boundary and identification warnings
  stay. A fit that carries covariance-failure evidence, or a malformed
  payload, is refused with `medfit_error_ledger`.
- No result changes. Definition values and gradients are now checked
  before the covariance, so an invalid definition is reported as before
  and not hidden by a covariance-stage error.

## medfit 0.14.0

### Native engine defaults change in 0.15.0

medfit 0.15.0 changes two defaults of
[`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
and `fit_mediation(engine = "native")` so that a default native fit
matches a default lavaan fit: `fixed_x` becomes the exogenous observed
variables (lavaan’s `fixed.x = TRUE`) and `meanstructure` becomes
`TRUE`. 0.14.0 changes no result; it warns and lets you opt in. The
schedule: 0.14.0 warns, and 0.15.0, at least two months after 0.14.0
(the notice runs on GitHub; both stay GitHub-only releases), flips both
defaults together. `FALSE` and `NULL` stay valid values in every
release.

- [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
  and `fit_mediation(engine = "native")` now warn when `fixed_x` or
  `meanstructure` is left unset and the model is one where its default
  will matter in 0.15.0 (an observed exogenous variable for `fixed_x`;
  no `~1` and no product term for `meanstructure`). The warning has
  class `medfit_warning_default_change`, names the argument, and is
  shown once per session per argument. Results are unchanged in 0.14.0.
  Pass the argument explicitly to keep today’s results without the
  warning, or set `options(medfit.native_defaults = "0.15")` to fit with
  the 0.15.0 defaults now (`meanstructure = TRUE`, and `fixed_x` set to
  every observed exogenous column, product and factor-dummy columns
  included, except those a `~~` or `~1` statement names). Variables left
  free that way are named on each fit in a message of class
  `medfit_message_fixed_x_lenient` (field `variables`), and
  `glance()$fixed_x` lists the fixed set. An explicit `fixed_x = TRUE`
  still errors on such a statement. In 0.15.0 the option is ignored.

- What moves under the new defaults: the parameter count,
  [`logLik()`](https://rdrr.io/r/stats/logLik.html) (conditional on the
  fixed variables), [`AIC()`](https://rdrr.io/r/stats/AIC.html),
  [`BIC()`](https://rdrr.io/r/stats/AIC.html), and the names in
  [`coef()`](https://rdrr.io/r/stats/coef.html),
  [`vcov()`](https://rdrr.io/r/stats/vcov.html) and
  [`tidy()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  (the exogenous moments leave them; the intercepts join them).
  Structural estimates and their standard errors did not move on the
  cases measured (the native-defaults oracle matrix: 557 cells against
  lavaan or a stated oracle, 503 equal and 54 recorded limits).

- The retry seed of a multi-start fit is derived from the parameter
  names, so the new parameter vector changes the random starts. A
  well-identified fit gives the same estimates; which start wins, and
  whether the start-spread warning appears, can change. The reliability
  gate is rerun under the new defaults before 0.15.0.

- **Dependents** (packages that call
  [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
  or `fit_mediation(engine = "native")`): pass `fixed_x` and
  `meanstructure` explicitly in package code, examples and tests, so
  your users see neither the warning nor a change of results in 0.15.0.
  To silence the warning in a test, catch it by class
  (`medfit_warning_default_change`).

### New features

- [`compare_lr()`](https://data-wise.github.io/medfit/dev/reference/compare_lr.md)
  now accepts native fits with a saturated mean structure (every
  intercept free) and with `fixed_x` (`TRUE`, a named subset or a
  lenient subset), in lavaan
  ([\#319](https://github.com/data-wise/medfit/issues/319)) and in
  OpenMx ([\#321](https://github.com/data-wise/medfit/issues/321)). Both
  were refused before. The fixed exogenous moments are passed to the
  engine as fixed parameters at their sample values (N denominator), so
  the engine fits the same model medfit does; in OpenMx a fit with a
  mean structure runs on the raw data of exactly the rows the fit used.
  This lets the comparison run on fits made under the 0.15.0 defaults.
  OpenMx’s default start can occasionally land above medfit’s reference;
  that is reported as the usual statistic-above-max warning
  ([\#320](https://github.com/data-wise/medfit/issues/320)).

### Bug fixes

- **Behavior change.** A parameter pinned by the active set (an equality
  such as `b == 0`, or an active bound) in a native fit with a mean
  structure now has a standard error of exactly 0, as it already had
  without one. The covariance was projected in centered coordinates and
  mapped back, which left roundoff (about 5.6e-18) on the pinned row, so
  [`tidy()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  reported a z-statistic and p-value for a parameter that is not
  estimated; they are now `NA`. Code that read those rows sees `NA`
  where it saw a huge z-statistic. Free parameters’ standard errors are
  unchanged. The fix comes first because `meanstructure = TRUE` becomes
  the default in 0.15.0.

- [`?fit_sem`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
  described `fixed_x` as fixing “every covariance with another exogenous
  variable”. An exogenous variable that the model writes a `~~`
  statement on is not paired with the other exogenous variables (as in
  lavaan), so those covariances are 0, not fixed at their sample values.
  The text now says “the exogenous covariances the model contains”, and
  [`?"medfit-syntax"`](https://data-wise.github.io/medfit/dev/reference/medfit-syntax.md)
  states the pairing rule.

## medfit 0.13.0

- Declare the existing `rlang` runtime dependency used by
  [`compare_lr()`](https://data-wise.github.io/medfit/dev/reference/compare_lr.md),
  resolving the undeclared-import R CMD check warning. \## Bug fixes

- Repair pkgdown 2.2.1’s invalid `/NA` script URL on generated 404
  pages, preserving the inline MathJax configuration.

- The native optimizer’s acceptance gate no longer rejects a result only
  because NLopt reported a roundoff-limited stop (status -4). The status
  is not the certificate: feasibility, stationarity and curvature still
  decide, and a stalled point still fails them. On some CPUs (the GitHub
  runner’s) the extreme-scale floor fixture of the nonlinear gate ended
  every correct-basin start with -4, so the only accepted start was a
  wrong-branch one with a likelihood ratio about 2700 too high and a
  single-start warning
  ([\#276](https://github.com/data-wise/medfit/issues/276)). Constrained
  fits that previously warned “only 1 of 9 starts” on such machines now
  return the right optimum.

- A roundoff-limited stop that leaves the point short of a nonlinear row
  along a flat direction is now restored onto the row by the Newton
  polish (wider reach than the ordinary polish) before the gate decides;
  the gate still checks the restored point
  ([\#276](https://github.com/data-wise/medfit/issues/276)).

- A restoration can no longer raise the discrepancy without limit. It
  was accepted whenever the gate accepted the restored point, so a
  feasible, stationary but worse point could stand and inflate a
  likelihood-ratio statistic. The rise is now capped at 4 times the
  first-order cost of restoring feasibility, \\\|g'\delta\| +
  \tfrac12\|\delta' H_L \delta\|\\ with \\\delta = -M^{+}c\\ the
  minimum-norm step back onto the active rows (the multipliers times the
  violation, without computing them; see the Methods and Formulas
  article). On the fixtures that restore, every legitimate restoration
  rises by 0.995 to 0.9998 of that cost, so none is refused; a
  restoration whose cost cannot be computed (no active row, rows of rank
  zero) is refused. The new `restoration` gate in `tests/sim` checks the
  cap with planted defects.

- **Behavior change (correctness fix):** a refit or a zero-product
  branch that the optimizer cannot fit is now an unresolved result
  instead of an error or a silent answer.
  [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
  returns a row with `converged = FALSE`, the failure text in a new
  `note` column and an `NA` statistic and p-value (never the minimum
  over the refits that worked), with a warning and a new `unresolved`
  element; this includes a null the constraints rule out (`a > 0.3` with
  the null `a = 0`), which used to stop. A model or data error in a
  refit (for example the rule-9 refusal of a label constraint with
  products) still stops. A zero-product branch that cannot be fitted
  while another succeeds now stops
  [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
  with a `medfit_error_no_convergence` error (the message lists each
  failed branch and the best survivor’s discrepancy), because the best
  of the other branches need not be the constrained optimum and a
  returned fit could be used by
  [`coef()`](https://rdrr.io/r/stats/coef.html),
  [`vcov()`](https://rdrr.io/r/stats/vcov.html),
  [`anova()`](https://rdrr.io/r/stats/anova.html) or
  [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  as if it were certified. Inside
  [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
  and
  [`compare_lr()`](https://data-wise.github.io/medfit/dev/reference/compare_lr.md)
  the failure is an unresolved row or the verdict `"unresolved"` with
  `reference$accepted = FALSE` and `reference$lr = NA`, not an error.
  Callers that read `$tests$converged` (`missingmed` does) keep working;
  code that relied on
  [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
  stopping for a failed refit must check `$unresolved`.

## medfit 0.12.0

### New features

- New
  [`compare_lr()`](https://data-wise.github.io/medfit/dev/reference/compare_lr.md)
  ([\#249](https://github.com/data-wise/medfit/issues/249)) runs the
  product-null likelihood-ratio test (`a*b == 0`) in lavaan or OpenMx
  from two starts (lavaan’s default and its `"simple"` start; for OpenMx
  medfit’s default start and the same start with the tested paths at 0)
  and compares it with medfit’s
  [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
  statistic, the best accepted refit of the two linear nulls. It warns
  only on observed evidence: `medfit_warning_engine_constraint_dropped`
  when the engine’s returned fit violates the product constraint (OpenMx
  at a zero start can drop it), and
  `medfit_warning_engine_statistic_above_max` when a feasible run’s
  statistic exceeds medfit’s (lavaan can stop at the wrong branch). Both
  inherit from `medfit_warning_engine_comparison`; a case it cannot
  judge is `"unresolved"`, never an accusation. Observed-variable
  covariance models only. The `compare-lr` gate in `tests/sim` checks
  the labeling live on both engines.

### Bug fixes

- The native acceptance gate no longer rejects a correct fit at an
  active bound because of roundoff
  ([\#238](https://github.com/data-wise/medfit/issues/238)). The
  multiplier slope of a bound is now compared with a floor that scales
  with the natural-unit gradient norm (`1e-10` of it, never below
  `1e-12`), not with the fixed `1e-12`. On the reference BLAS (the
  GitHub Linux runner) the extreme-scale floor fixture of the
  [\#213](https://github.com/data-wise/medfit/issues/213) gate
  (variances from 1e-3 to 1e3) returned a slope of 2e-12 against a
  gradient of norm 1e4, was rejected, and left a wrong-branch optimum as
  the only accepted start; the gate now passes 144 of 144 runs on that
  BLAS, and the CI `gates` workflow runs it strict.

## medfit 0.11.1

### New features

- Native `SEMFit` diagnostics now record the best-of-starts verdict in
  `@diagnostics$optimum`;
  [`summary()`](https://rdrr.io/r/base/summary.html) prints a concise
  note when starts disagree or only one start is accepted. Existing
  optimization warnings are unchanged.

- [`anova()`](https://rdrr.io/r/stats/anova.html) on `SEMFit` records
  whether each chi-square p-value is valid in the logical attribute
  `p_valid` (named by row, `NA` for the first row). It is `FALSE` where
  the null sits on the boundary of the parameter space, the case that
  already warned. The p-value and the warning are unchanged; code that
  had to read the warning text can now test `attr(x, "p_valid")`.

### Bug fixes

- [`anova()`](https://rdrr.io/r/stats/anova.html) on `SEMFit` refuses a
  pair where a nonzero fixed parameter (for example `M1 ~~ 0.5*M2`) is
  in one fit and absent from the other. Parameter-table inclusion alone
  let such a pair through, with a chi-square p-value for two models that
  are not nested. A parameter fixed at a value in one fit and free in
  the other is still a valid restriction.

- `bootstrap_mediation(method = "nonparametric")`, with or without
  `cluster =`, now draws every resample in the calling process before
  the refits are spread over cores. A fixed `seed` gives the same
  resamples and `boot_estimates` for any `ncores` and for sequential
  runs; before, each worker drew from its own random-number stream, so
  `ncores` changed the result
  ([\#247](https://github.com/data-wise/medfit/issues/247)). For a
  `statistic_fn` that uses no random numbers, sequential runs keep the
  stream of 0.11.0, so their results do not change; one that does use
  them sees a different stream, because its draws no longer interleave
  with the resampling.
  [`?bootstrap_mediation`](https://data-wise.github.io/medfit/dev/reference/bootstrap_mediation.md)
  states what the seed does and does not cover (a `statistic_fn` that
  draws random numbers itself, and BLAS thread effects in the last
  digits).

## medfit 0.11.0

### New features

- Factor, character and logical covariates in the native engine. A
  column of that kind named on a regression’s right side of
  [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
  or `fit_mediation(engine = "native")` is expanded to 0/1 dummies named
  `<column>_<level>` (reference: the first level; character columns sort
  in the C locale), built before rows with missing values are dropped.
  `g:m` expands to one product per dummy, `fixed_x = "g"` fixes every
  dummy,
  [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
  refits through a stored factor map, and four-way extraction accepts a
  factor covariate in the mediator equation. A label or fixed value on
  the factor (`b*g`) stops, as do ordered factors, a product of two
  factors, and a factor treatment or mediator; the numeric-only error
  now says where factors are accepted. Numeric-only models are
  unchanged.
- A worked example article, “Worked example: study hours, engagement and
  GPA” (`vignettes/articles/example-gpa.qmd`): a simulated mediation
  analysis with known truth, with the delta-method and Sobel formulas
  written out and a table of 26 pass/fail checks (against the truth,
  `lm`, lavaan, the native engine, a bootstrap and a Monte Carlo
  coverage study). The page stops its own build if a check fails, and
  `tests/testthat/test-example-gpa.R` runs the same code.
- Four-way standard errors can be population-average:
  `options(medfit.covariate_mean_variance = TRUE)` adds the sampling
  variance of the estimated covariate mean,
  `(theta3 * gamma)^2 * Var(c) / n` (case-weighted when the fit has
  weights), to INTref, the NDE and the TE in
  [`tidy()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  and [`confint()`](https://rdrr.io/r/stats/confint.html). The default
  is unchanged (conditional on the observed covariates, as lavaan’s `:=`
  and the glm route). On simulated data with a strong covariate effect
  on the mediator, the conditional SE of INTref, 0.0995, becomes 0.1516
  against a bootstrap SD of 0.1568; on `mediation_demo` the term is
  about 0.08% of the SE.

### Bug fixes

- [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
  no longer fails when a supplied start sits in a bad basin. The retries
  are perturbations of that start, so every attempt could stall; with
  `n_starts >= 3` the last attempt is now the model’s own moment-based
  start. Found by the reliability gate (latent structure, n = 50, one
  replicate: 4 of 9600 shipped-configuration fits ended with
  `no start converged`; now 0). A start that was accepted before is
  unchanged, and models with nonlinear constraints keep their starts.

- medfit installs and loads with development S7 (versions after 0.2.2).
  The nullable property types (`S7::class_numeric | NULL` and the list,
  data frame and call equivalents) and plain
  [`S7::class_numeric`](https://rconsortium.github.io/S7/reference/base_classes.html)
  are registered as S4 unions before the classes use them, in
  `.onLoad()` as well as at build time, and the package calls S7’s
  `S7_on_load()`, `S7_on_unload()` and `S7_on_build()` hooks when the
  installed S7 has them (S7 0.2.2 and earlier still use
  `methods_register()`). Reported and first fixed by t-kalinowski (PR
  [\#214](https://github.com/data-wise/medfit/issues/214)); the
  plain-numeric union was added because the installed package failed to
  load under development S7 although `load_all()` worked. No change for
  users of S7 0.2.2.

- Nonlinear equality and inequality constraints in the native engine no
  longer land on a wrong point
  ([\#213](https://github.com/data-wise/medfit/issues/213)). A fit such
  as `a*b/sqrt(2*(b^2*Vm+Vy)) == q` used to step to a negative variance
  (no start converged), or stop on the wrong sign branch of the
  constraint and report `converged` with a likelihood-ratio statistic of
  1459 where 0 is right. Behavior change, for fits with a nonlinear row
  only (every other fit is bit-identical): the variances that appear in
  a nonlinear row get a lower bound of `1e-4` times their natural unit
  (the variable’s variance, so it does not depend on the data scale),
  and the fit warns when a bound is active; the model without the
  nonlinear rows is fitted first, and its estimate and sign-flipped
  copies of it are extra starts; a feasible reference estimate is never
  replaced by a worse accepted fit, and a fit that reaches it no longer
  warns that the starts disagree. Checked against an independent
  profile-likelihood oracle on 24 fixtures at 6 constraint values
  (`tests/sim/sem-nonlinear-profile-gate.R`). A residual variance below
  `1e-4` of the variable’s variance (an R-squared above 0.9999) is
  outside what a nonlinear row can fit and is reported by the floor
  warning.

- [`AIC()`](https://rdrr.io/r/stats/AIC.html) and
  [`BIC()`](https://rdrr.io/r/stats/AIC.html) with several `SEMFit` fits
  now stop when the fits do not share their observed variables, and name
  the variables that differ. A product term (`x:m`) adds a column to the
  joint likelihood, so a fit with a product and the same model without
  it describe different data; before, the two were ranked anyway (on
  `mediation_demo`, the same outcome gave AIC 3934.7 with the product
  and 2994.1 without). [`anova()`](https://rdrr.io/r/stats/anova.html)
  and
  [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
  already refused such a pair
  ([\#206](https://github.com/data-wise/medfit/issues/206)).

- A fit with nonlinear constraints that found exactly one optimum among
  its starts (every other start failed or was rejected) was returned
  without a note, although the failed starts are often the sign-flipped
  ones that would have found another branch. It now warns “only 1 of N
  starts reached an accepted solution”. Found by running the simulation
  gates on a Linux runner with the reference BLAS, where the `#213`
  floor fixture at an extreme data scale (R-squared of 1 - 1e-6) kept a
  wrong-branch optimum silently; that fixture’s underlying instability
  at the floor is tracked separately.

### Lifecycle

- The native maximum-likelihood engine
  ([`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md),
  [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md),
  `SEMFit`, `fit_mediation(engine = "native")`) is no longer marked
  experimental. It met the written exit criteria in
  `planning/specs/CRITERIA-native-experimental-exit-2026-10-17.csv`: all
  17 native simulation gates re-run green on this code
  (`tests/sim/run-gates.R`), lavaan and OpenMx parity hold, and no
  correctness issue is open. From now on the exported signatures, the
  `SEMFit` properties and the model-syntax grammar in `?medfit-syntax`
  change only through a deprecation; numerical fixes are not breaking
  changes. New syntax and new properties are added without changing what
  an existing name means: the planned categorical mediators, outcomes
  and treatments will arrive as additions (the dummy names such as `g_b`
  and the product name `m:x` stay), and
  `tests/testthat/test-api-freeze.R` pins the current names, argument
  order and grammar so a rename fails the suite.

### Documentation

- Removed a literal header file path and a literal `Version {version}`
  footer placeholder that the website printed; mathematics uses the
  built-in MathJax support in pkgdown. README installation guidance now
  distinguishes available binaries from source installation.

## medfit 0.10.0

### New features

- The native engine reads a product term, `:`, in a regression:
  `y ~ x + m + x:m`
  ([`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
  and `fit_mediation(engine = "native", model = )`). The product is an
  observed exogenous variable whose column `x * m` the engine builds
  from `data` after listwise deletion, as lavaan does, so the
  likelihood, the constraints and the mean structure are unchanged.
  `x:m` and `m:x` are one term; the table,
  [`tidy()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  and the extraction use the canonical name, the two factor names sorted
  in the C locale (`m:x` for `x` and `m`), and a label (`b*x:m`) names
  the coefficient. Writing both spellings in one equation is an error
  that names both. A product term always turns the mean structure on
  (`meanstructure = FALSE` with a product is an error), because the
  four-way decomposition needs the mediator intercept. A column already
  in `data` under either spelling is used only if it equals `x * m` on
  the rows kept, and otherwise stops with a message that names the
  column; with `fixed_x = TRUE` the product column is fixed at its
  sample moments with the other exogenous variables.

- [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  on a `SEMFit` now returns the four-way decomposition
  (`InteractionMediationData`) when the outcome equation carries the
  treatment-by-mediator product; `decomposition = "four_way"` and
  `interaction =` (the product written with `:`) work, and without the
  product `decomposition = "four_way"` is refused with a message that
  says to add `x:m`. This replaces the 0.9.0 refusal. On a simple model
  the four-way parts equal the `glm` route to the printed digits, and on
  `mediation_demo` the native and lavaan coefficients and sandwich
  standard errors agree to the printed digits. The estimate names and
  `outcome_predictors` carry the canonical `m:x`; the lavaan route keeps
  the spelling you wrote. Any other product involving the treatment or
  the mediator is refused on this route. Centering matters: the
  reference level `m_star = 0` and `E[M | X = 0]` depend on where the
  mediator is centered, so CDE and INTref move with centering while NDE,
  NIE and the total do not (the native four-way article shows this).

### Supported class for a product (limits)

A model with a product is fitted only inside the class below; anything
else is an error that names the feature and says it is not yet supported
with products. A model without a product keeps every 0.9.0 capability.

- Recursive models; no residual covariance between observed outcomes (a
  `~~` between outcomes, or a free one; the covariance that completion
  would add between pure outcomes is fixed at 0 with one note, and the
  same model without the product estimates it); no shared label, fixed
  coefficient, bound, or `==`, `<`, `>` constraint on a coefficient;
  intercepts free, not shared and unconstrained; no outcome-derived
  regressor (a product factor that is the target or one of its
  descendants). `:=` parameters are allowed. Exogenous products and
  products of two exogenous variables (`x:w`) are inside the class;
  latent products, `x:x` and three-way products are not supported.

- Model tests. When a product factor is itself a regression target, or
  the exogenous (co)variance block is restricted, the global chi-square
  is not valid, so
  [`glance()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  reports chi-square, df and p-value as `NA` with a note,
  [`summary()`](https://rdrr.io/r/base/summary.html) and
  [`print()`](https://rdrr.io/r/base/print.html) show the note,
  [`anova()`](https://rdrr.io/r/stats/anova.html) and
  [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
  refuse naming the product, and `information = "expected"` is refused
  for a product with an endogenous factor (use the default observed
  information with `se_type = "sandwich"`).
  [`logLik()`](https://rdrr.io/r/stats/logLik.html), AIC and BIC stay
  defined.
  [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
  warns once when the model test is unavailable and once when a product
  is fitted without `se_type = "sandwich"`. A product of exogenous
  variables with a free exogenous block keeps the ordinary test (null
  simulation, 1000 replications, n = 500: rejection 0.055 and 0.056 at
  nominal 0.05 for normal and centered-exponential factors).

- The product depends on the 0.9.0 mean structure (a product turns it
  on) and on `fixed_x` (a fixed set includes the product columns). The
  native four-way read uses the shared worker, so it carries the
  corrections shipped in 0.9.0 (standard errors that include the
  mediator-covariate term, an error for a treatment product in the
  mediator equation, weighted covariate means in INTref; see “Behavior
  changes” under 0.9.0 below).

## medfit 0.9.0

### New features

- The native engine fits observed intercepts and means. Any `y ~ 1` row
  (or `meanstructure = TRUE` in
  [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
  and `engine_args = list(meanstructure = TRUE)` in
  [`fit_mediation()`](https://data-wise.github.io/medfit/dev/reference/fit_mediation.md))
  turns the mean structure on and frees every observed intercept the
  model does not write, as lavaan does. The fit works in mean-centered
  coordinates, so data far from zero (checked to a mean of 1e5 standard
  deviations) no longer ruins the information matrix; intercepts can be
  constrained or bounded (checked to a mean of 1e3 standard deviations).
  Weights, the sandwich covariance, linear and nonlinear constraints,
  [`anova()`](https://rdrr.io/r/stats/anova.html) (a covariance-only fit
  counts as having free intercepts),
  [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
  and `fit_mediation(engine = "native")` all work with it. The four-way
  decomposition on a native fit is refused by name until the `:`
  operator arrives (planned for 0.10.0).

- `fit_sem(fixed_x = )` (and
  `fit_mediation(engine = "native", engine_args = list(fixed_x = ))`)
  fixes the mean, variance and covariances of exogenous observed
  variables at their sample values, as lavaan’s `fixed.x = TRUE` does.
  `TRUE` selects every exogenous observed variable (product columns
  included) and a character vector selects any subset; the default stays
  `FALSE`. The structural estimates, their standard errors (model-based
  and sandwich), the degrees of freedom and the chi-square do not
  change; the parameter count falls, and the fixed rows stay in
  `@table`,
  [`tidy()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  and [`summary()`](https://rdrr.io/r/base/summary.html) with a
  `fixed_x` flag and no standard error. On one simulated model with 30
  covariates (n = 400, Apple M5 Pro) the fit went from 561 to 65
  parameters and from about 5 seconds to about 0.2 seconds; your timing
  will differ.

### Behavior changes

- With `fixed_x`, [`logLik()`](https://rdrr.io/r/stats/logLik.html),
  [`AIC()`](https://rdrr.io/r/stats/AIC.html) and
  [`BIC()`](https://rdrr.io/r/stats/AIC.html) are conditional on the
  fixed variables (lavaan’s value), so
  [`anova()`](https://rdrr.io/r/stats/anova.html),
  [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
  and multi-fit
  [`AIC()`](https://rdrr.io/r/stats/AIC.html)/[`BIC()`](https://rdrr.io/r/stats/AIC.html)
  now stop when the fits’ fixed sets or data differ. A `(co)variance` or
  intercept statement on a selected variable is an error; lavaan keeps
  such a statement free and lets the degrees of freedom move.
  [`glance()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  for a `SEMFit` gains a `fixed_x` column (`""` when nothing is fixed),
  and [`print()`](https://rdrr.io/r/base/print.html) and
  [`summary()`](https://rdrr.io/r/base/summary.html) say what the log
  likelihood is conditional on. `fixed_x = FALSE` results are unchanged.

- A fixed intercept, `y ~ 0*1`, is now a restriction in the native
  engine. 0.8.0 dropped the row and returned the covariance-only fit;
  0.9.0 reads it as “the mean of `y` is 0”, which costs one degree of
  freedom, changes the discrepancy, and can be compared with
  [`anova()`](https://rdrr.io/r/stats/anova.html) against the fit that
  frees it. Any `y ~ 1` row (free, fixed or labeled) now turns the mean
  structure on and frees every unwritten observed intercept, as lavaan
  does; `meanstructure = FALSE` with an intercept is an error. A model
  without `~1` rows is unchanged.

- Names without dots. Everything medfit names now uses snake_case:
  [`tidy()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  and
  [`glance()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  columns `std.error`, `p.value`, `conf.low` and `conf.high` became
  `std_error`, `p_value`, `conf_low` and `conf_high`, and the
  [`tidy()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  arguments `conf.int` and `conf.level` became `conf_int` and
  `conf_level`; the old argument names still work and warn. The S3
  classes of [`summary()`](https://rdrr.io/r/base/summary.html) results
  are now `summary_MediationData`, `summary_SEMFit` and so on.
  [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
  keeps `p.value`, because it returns a base-R `htest`. Update code that
  reads the old column names.

- [`anova()`](https://rdrr.io/r/stats/anova.html) and
  [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
  for `SEMFit` close two more gaps in their guards. The nesting check
  now also keeps the equalities that repeated labels impose in the
  larger model (`M ~ a*X`, `Y ~ a*M`): releasing the shared label no
  longer returns a chi-square p-value. The boundary warning now covers
  an active nonlinear inequality (`a*b > 0` at the restricted fit),
  which it missed before.

- [`anova()`](https://rdrr.io/r/stats/anova.html) for `SEMFit` no longer
  reports a p-value for a restricted model that is not nested in the
  larger one through constraints. The nesting check compared only the
  free parameters, so `a == b` against `a == 0` and `b == 0.5` (the
  second breaks the first) returned a chi-square p-value. The restricted
  model must now keep every fixed value, bound and constraint of the
  larger one (a bound includes a single-label inequality such as
  `a > 0.1`): a linear equality must follow from the restricted model’s
  equalities and fixed values, and a nonlinear equality or an inequality
  must appear verbatim. Comparisons that are not nested now stop with
  “not nested”.

- Four-way decomposition from a lavaan fit
  ([`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  with an `x:m` or `interaction =` product) gave wrong results in three
  cases, now fixed:

  - The standard errors of INTref, NDE and TE left out the
    mediator-covariate term (`g * cbar` and its covariance with the
    mediator intercept), so they were too small when the mediator
    equation has a covariate (INTref SE 0.037 against lavaan’s `:=`
    0.095 in one check). They now match lavaan’s `:=`.
  - A treatment product in the mediator equation (`m ~ x + w + x:w`), or
    a treatment-by-covariate product in the outcome equation, returned a
    wrong decomposition without a message. Both are now errors that name
    the equation.
  - With sampling weights, INTref used unweighted covariate means, so it
    differed from the lm/glm route (1.16 against 1.46 on one data set).
    It now uses the weighted means.
  - Related: a mediator predictor that is not a numeric column of the
    model data (for example a latent variable) is now an error (“Cannot
    compute the covariate means for E\[M \| X = 0\]”); it used to be
    skipped, which dropped its contribution from INTref without a
    message. A weighted multi-group fit is an error as well. Point
    estimates change only for the weighted case and for covariates that
    used to be skipped. The effects are the treatment contrast 0 to 1,
    as on the lm/glm route.

### Documentation

- Two new pages for the native engine, in the Guides menu: “Native
  engine in five minutes” (write, fit, read, test, constrain, extract)
  and “The native engine guide” (syntax, fitting and reading, standard
  errors and weights, constraints and how each kind is solved, model
  comparison and the MBCO test, diagnostics, the route to the mediation
  objects, limits). A third page, “Native engine, step by step”, walks
  the same path in nine checked steps, including a chain of three paths
  and, in the last step, `fixed_x`.

- The constraints page and the introduction no longer say native
  constraints must be linear: nonlinear constraints,
  [`anova()`](https://rdrr.io/r/stats/anova.html) for nested fits and
  `mbco_sem(paths = )` are described there.

- Cookbook recipes 14 to 17: compare two native models with
  [`anova()`](https://rdrr.io/r/stats/anova.html), a defined parameter
  with its interval, a bound or a fixed path with the diagnostics, and
  checking a native fit before trusting it. Recipe 18 fixes the
  exogenous covariates with `fixed_x`. The cookbook now has eighteen
  recipes.

## medfit 0.8.0

### New features

- [`anova()`](https://rdrr.io/r/stats/anova.html) for `SEMFit`: the
  likelihood-ratio test for nested fits,
  `anova(fit_full, fit_restricted)` or several fits in a chain. It
  reports each fit’s chi-square (n times the discrepancy), the
  difference, its degrees of freedom and the p-value, and reproduces the
  per-refit statistics of
  [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
  (221.05 and 0.083 on RMediation’s `memory_exp`). It compares fits that
  were already made and never refits. Fits on different data or
  variables, with sampling weights, that did not converge, with equal
  degrees of freedom, or where the restricted fit frees a parameter the
  other leaves out are refused, and a null on the boundary of the
  parameter space (an active bound or inequality on a tested parameter)
  warns that the p-value is not valid, as
  [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
  does. Nesting is checked by parameter-table inclusion, which is
  necessary and not sufficient.

- [`tidy()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md),
  [`glance()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  and [`confint()`](https://rdrr.io/r/stats/confint.html) for `SEMFit`.
  [`tidy()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  returns one row per free and defined parameter (`term`, `op`,
  `estimate`, `std.error`, `statistic`, `p.value`, and the interval with
  `conf.int = TRUE`);
  [`glance()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  returns one row with `nobs`, `npar`, `df`, the chi-square test against
  the saturated model, `logLik`, `AIC` and `BIC`;
  [`confint()`](https://rdrr.io/r/stats/confint.html) covers the defined
  parameters too. All agree with lavaan on a shared model to about 1e-9.
  [`glance()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  has no `converged` column:
  [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
  returns a fit only for an accepted solution, so `@converged` is `TRUE`
  for every `SEMFit` and carries no information (now documented). A fit
  with sampling weights has no likelihood, so its chi-square, `logLik`,
  `AIC` and `BIC` are `NA`.

- Nonlinear equality constraints in
  [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
  and `fit_mediation(engine = "native")`: `cp == a*b`, `a*b == 0.1`,
  `exp(a) == 1` and any equality built from the allowed functions are
  solved by SLSQP with the constraint’s value and Jacobian recomputed at
  every point (the Jacobian by central differences). The covariance is
  projected onto the null space of the Jacobian **at the solution**, and
  the degrees of freedom count the equalities’ rank there. The fit
  matches OpenMx’s constrained optimum to 1e-5 and the standard errors
  agree with a reparameterized fit and a bootstrap. Nonlinear
  inequalities are covered in the next entry. A product of labels set to
  zero (`a*b == 0`, `b1*b2*b3 == 0`, also through a `:=` name) is not
  solved by the nonlinear route, whose Jacobian vanishes at the
  solution: it is `a == 0` or `b == 0`, so the model is refitted once
  per factor from the default start and the smallest discrepancy wins
  (`fit@internals$branch` names the winning line). On RMediation’s
  `memory_exp` the `a1*b1 == 0` statistic is the exact 0.083100, where a
  nonlinear solve lands on 221.05. Several zero-product lines give the
  cartesian product of branches (at most 64).

- [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
  tests a product of k labeled paths:
  `mbco_sem(fit, paths = c("a", "d", "b"))` (or a vector in `a` with `b`
  missing) refits once per path, keeps the smallest diffLL and refers it
  to chi-square(1). With two paths it gives exactly the old result
  (`mbco_sem(fit, "a", "b")` still works). The null is a union of k
  hypotheses, so the test is conservative. A simulation gate
  (`tests/sim/sem-mbco-k-size.R`, 2000 replications per cell) found the
  size at most 0.055 at alpha = 0.05 with one zero path and under 0.005
  with two or three.

- Nonlinear inequality constraints in
  [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md):
  `a*b > 0.1`, `a*b < 0.5`, and a defined name inside a constraint
  (`ab := a*b` then `ab > 0`) are solved like the nonlinear equalities,
  as rows `c(theta) <= 0` with a recomputed Jacobian. The acceptance
  test for a curved constraint now uses the reduced Hessian of the
  Lagrangian, the objective’s Hessian plus each active nonlinear row’s
  curvature times its multiplier; the objective’s Hessian alone can call
  a saddle of the restricted problem a minimum (or the reverse).
  **`n_starts` changes meaning for a model with a nonlinear
  constraint:** every start is tried and the best accepted one is kept
  (before, the first accepted start was used), and a warning says when
  the accepted starts reached different optima, because a nonlinear
  constraint can leave several (`a*b > 0.1` is feasible for two positive
  or two negative paths). Models without a nonlinear constraint behave
  as before.

- A sum of products set to zero (`a1*b1 + a2*b2 == 0`) fits through the
  same nonlinear route and is documented as best-effort: unlike a single
  product it has no exact reduction, so the result is the best of the
  starts tried, and the starts-disagree warning means a better optimum
  may exist (raise `n_starts`).

### Behavior changes

- A `SEMFit` has one spelling for a parameter: its label, else
  `lhs op rhs` without spaces, as lavaan names coefficients.
  [`coef()`](https://rdrr.io/r/stats/coef.html),
  [`vcov()`](https://rdrr.io/r/stats/vcov.html),
  [`tidy()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  and the accessors
  [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  reads now agree. Before, [`coef()`](https://rdrr.io/r/stats/coef.html)
  of an unlabeled parameter read `"M ~ X"` and `"X ~~ X"` (with spaces)
  while the accessors read `"M~X"`, and a latent loading was named like
  a regression into its indicator (`"m2 ~ eta"`, with
  [`tidy()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  reporting `op` as `=~`). Now the names are `"M~X"`, `"X~~X"` and
  `"eta=~m2"`, and they equal `names(lavaan::coef())` on a shared model.
  Code that indexed `coef(fit)` by an unlabeled spaced name must drop
  the spaces; labeled parameters are unchanged. The wrong names were
  never part of a release’s documented interface (`SEMFit` is
  experimental).

- `fit_sem(weights = )` replaces `fit_sem(sampling_weights = )`, the
  name
  [`fit_mediation()`](https://data-wise.github.io/medfit/dev/reference/fit_mediation.md)
  already uses, and `mbco_sem(object, a, b)` replaces
  `mbco_sem(fit, a, b)`, the name the other `SEMFit` methods use. The
  old names still work and warn once per session with `lifecycle`;
  positional calls are unaffected.

### Bug fixes

- Native SEM fits with an active nonlinear constraint (`cp == a*b`,
  `a*b > k`, `a*b + cp == 0`) are polished after the solver is accepted.
  SLSQP stops along a flat constraint tangent, so estimates could sit up
  to 4e-5 from the exact optimum; a few Newton steps on the KKT system
  (using the Lagrangian Hessian) now bring them within 1e-10 of a fit
  with the constraint solved out. The acceptance gate is unchanged and
  is re-run on the polished point, which replaces the accepted one only
  if it is accepted again.

- [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
  now gives the same verdict on a wrong-side active bound whether or not
  the model has constraint lines. A solution sitting at a bound with the
  gradient pointing into the interior (a point that is not a local
  minimum) was rejected for a model without constraints but accepted
  with a warning once any `==`, `<` or `>` line was added, even one that
  never binds. It is now rejected in both cases, and the next start is
  tried; each bound is judged by the same statistic, the gradient over
  the root of the Hessian diagonal, so an indefinite Hessian cannot hide
  it. A wrong-signed active inequality constraint still warns and does
  not reject. Behavior change: a fit that returned with the warning
  “lower bound of … is active, but moving into the feasible region would
  lower the objective” now errors or uses another start.
  [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
  is experimental and no dependent package uses it, so there is no
  deprecation period.

- [`nobs()`](https://rdrr.io/r/stats/nobs.html), `@n_obs` and
  [`med()`](https://data-wise.github.io/medfit/dev/reference/med.md) no
  longer overstate the sample size when the data have missing values on
  the model variables. The lm/glm extractors counted `nrow(data)`
  although [`glm()`](https://rdrr.io/r/stats/glm.html) had dropped the
  incomplete rows, so a fit with 5 missing treatment values reported 400
  observations on 395 rows. `n_obs` now counts the rows the models used,
  and the stored `@data` drops the same rows, so the four-way covariate
  means use them too.
  [`fit_mediation()`](https://data-wise.github.io/medfit/dev/reference/fit_mediation.md)
  drops rows that are incomplete on any variable in either formula
  before fitting, so the mediator and outcome models share one sample;
  [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  warns when models you fitted yourself used different rows. The
  estimates are unchanged when the models already used the same rows;
  the native and lmer engines already counted correctly.

- [`fit_mediation()`](https://data-wise.github.io/medfit/dev/reference/fit_mediation.md)
  applies `subset`, `weights`, `offset`, `etastart` and `mustart` to the
  rows you passed, then drops incomplete rows. After
  [\#138](https://github.com/data-wise/medfit/issues/138) a `subset`
  containing an incomplete row selected the next row instead, and a
  vector `offset` stopped the fit with a length error. `n_obs` now
  counts the rows the models used when `subset` is given.

- `fit_mediation(engine = "lmer")` now stops with an error when either
  formula contains an [`offset()`](https://rdrr.io/r/stats/offset.html).
  The engine rebuilds both formulas from their terms, which exclude
  offsets, so the offset was dropped without a word and the fit was the
  same as without it.

- Joint mediation effects (several mediators with treatment-by-mediator
  products) now check that every variable two models share holds the
  same values in the same order, not only that the row names agree. A
  mediator model fitted to a reordered copy of the data with its row
  names reset used to pass, and the cross-equation covariance, and with
  it the joint effect intervals, was silently wrong.

- Fits made with `na.action = na.exclude` no longer break the
  extraction. The joint covariance came back with `NA` blocks and `NA`
  effect intervals and no error, and the residual standard deviation of
  a Gaussian [`glm()`](https://rdrr.io/r/stats/glm.html) stopped
  [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  with a missing-value error.

- [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
  now rejects a self-regression (`Y ~ Y`) and a repeated row (`Y ~ X`
  twice, or `X ~~ Y` and `Y ~~ X`) at parse time, naming the row.
  Before, `Y ~ Y` failed late with “no start converged” and a repeated
  row with “a path appears twice in the RAM specification”. Infeasible
  bounds (`a > 1` with `a < 0.5`) now stop with a message naming the
  parameter and both bounds instead of an internal assertion.

- [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
  now accepts a consistent set whose inequality repeats an equality:
  `a == b` with `a - b < 0`, or `a + b == 0.8` with `a + b > 0.8`. These
  sets stopped with “no start converged” on 5 to 7 of 12 simulated
  datasets, because the inequality is active at every feasible point and
  gave the optimizer a rank-deficient active Jacobian. The optimizer now
  gets the rows without an inequality that the equality rows imply and
  satisfy; the acceptance gate still checks every row, so an implied
  inequality the equalities violate (`a + b == 0.8` with `a + b < 0.5`)
  is still reported as violated. Behavior change: sets that errored now
  fit, and the estimates equal those of the model with the redundant
  inequality deleted.

### Documentation

- Cookbook recipe 12 shows a nonlinear constraint (`cp == a*b`) and the
  indirect effect of a three-path chain with `mbco_sem(paths = )`. The
  0.7.0 entry for `fit_mediation(engine = "native")` no longer says it
  handles serial and parallel mediators; it takes one mediator, and
  `model-native-multi` already said so.

- New article “lavaan and the native engine” (Guides menu): both engines
  run on `mediation_demo` at site build, then a feature table lists what
  each does with a status for every row. `test-lavaan-comparison.R`
  computes each status from a live probe against lavaan, so a row cannot
  change without the behavior changing.

- Every cookbook recipe from 1 to 8 now runs after the setup chunk
  alone. Recipes 3, 6, 7 and 8 used fitted models that only an earlier
  recipe created, which running the page top to bottom hid; a test now
  runs each recipe in a fresh environment.

- The cookbook and Getting Started no longer present survey weights as
  covered by `se_type = "sandwich"`: HC3 standard errors treat the
  observations as independent, so they do not handle survey clusters,
  strata or replicate weights.

- The home page now leads with the r-universe and GitHub installs of
  0.7.0 and says that CRAN 0.3.2 does not run the examples (it lacks
  `mediation_demo`,
  [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md),
  [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
  and the joint and cluster classes). Getting Started, the cookbook and
  the Reference Card state the version they need.

- Getting Started and the Introduction now cover the cluster and native
  engines (an engine table, the two classes, and a
  [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
  example), and the Model Extraction article has a section on extracting
  from a `SEMFit`.
  [`?extract_mediation`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  lists the `SEMFit` method and the `ClusterMediationData` return, and
  no longer names `brms` as a supported model type; it is still future
  work.

- [`?SEMFit`](https://data-wise.github.io/medfit/dev/reference/SEMFit.md),
  `?SEMFit-methods` and
  [`?"medfit-syntax"`](https://data-wise.github.io/medfit/dev/reference/medfit-syntax.md)
  now have examples that run.

- The Model Extraction article has a “Which section do I need?” table at
  the top, ends on Next Steps, and sets three dense paragraphs as
  bullets. The Methods article’s cluster and native engine sections now
  have subheadings.

- The Introduction counted `SEMFit` as the seventh class; it is the
  eighth. Its Package Ecosystem list now names probmed and medrobust,
  and the Reference Card gives
  [`joint_effects()`](https://data-wise.github.io/medfit/dev/reference/joint_effects.md)
  its real argument names (`object`, `estimates`).

- New **Models** menu and landing page, and a **Cookbook** menu in the
  top menu bar. The Models page has a capability matrix and a “find your
  model” table; eight model pages cover simple mediation, binary and
  non-normal variables, treatment-by-mediator interaction, weights and
  robust standard errors, the `regmedint` engine, serial, parallel and
  joint mediation. Articles are now grouped in an index. A test keeps
  every model page on the landing page, in the index and in the menu,
  and every cookbook anchor real.

- Six more model pages: cluster-randomized trials (2-1-1), lavaan fits,
  and four on the native engine (paths and defined parameters, a latent
  mediator, constraints and the MBCO test, several mediators and
  weights). They join the Models menu, the landing page and the articles
  index. A test triggers each error message the pages quote, so a
  reworded message fails the tests before a page goes stale.

- A new “Guides” menu and group with four pages: What changed since CRAN
  0.3.2 (the results that changed and the calls that now stop with an
  error), Troubleshooting (the errors and warnings a user is most likely
  to hit, each with its cause and fix), Which interval should I use?,
  and a Glossary of terms and symbols. Tests trigger every message the
  guides quote and check the known answers behind their claims.

- The home page and Getting Started are rewritten so they are quick to
  skim: a “What’s new” table, a 60-second start, a “pick your model”
  table, long examples folded away, and Getting Started cut to four
  steps that link to the model pages. A test checks that their article
  links and cookbook anchors are real.

- The Models page states that `fit_mediation(engine = "native")` takes
  one mediator; for several, fit with
  [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
  and call
  [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md).

- The bootstrap example in the README printed
  `NIE = 0.19 [0.08, 0.32] | NDE = 0.16 | PM = 55%`, which no longer
  matched the code or its own non-bootstrap fit on the same data; it now
  shows `NIE = 0.164 [0.0867, 0.256] | NDE = 0.293 | PM = 36 %`. Its
  feature list, function list and test count now include the `lmer`
  engine, cluster decomposition and native fits.

## medfit 0.7.0

medfit 0.7.0 adds an experimental native maximum-likelihood structural
equation engine. It is released on GitHub and r-universe only and is not
submitted to CRAN.

### New features

- New native maximum-likelihood structural equation engine
  (experimental). `fit_sem(model, data)` fits lavaan-style model syntax
  to raw data and returns a `SEMFit` with
  [`print()`](https://rdrr.io/r/base/print.html),
  [`summary()`](https://rdrr.io/r/base/summary.html),
  [`coef()`](https://rdrr.io/r/stats/coef.html),
  [`vcov()`](https://rdrr.io/r/stats/vcov.html),
  [`nobs()`](https://rdrr.io/r/stats/nobs.html) and
  [`logLik()`](https://rdrr.io/r/stats/logLik.html). It handles observed
  and latent variables, labels, fixed values, starts and bounds, linear
  equality and inequality constraints (`==`, `<`, `>`), and defined
  parameters (`:=`) with delta-method standard errors. The syntax is
  documented in
  [`?"medfit-syntax"`](https://data-wise.github.io/medfit/dev/reference/medfit-syntax.md),
  including the two medfit extensions (comma shorthand and
  `CONSTRAINT(...)`).
- `fit_mediation(engine = "native", model = , treatment = , mediator = )`
  fits the syntax and returns the usual mediation objects, for an
  observed or a latent single mediator (which need not be a column of
  `data`); serial and parallel mediators go through
  [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
  and then `extract_mediation(fit, mediator = c(...), outcome = )`,
  because
  [`fit_mediation()`](https://data-wise.github.io/medfit/dev/reference/fit_mediation.md)
  takes one mediator.
  [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  has a method for `SEMFit` that shares its workers with the lavaan
  route, so the aliases and covariance rows are the same; its
  `source_package` is `"medfit"`. For an observed single mediator,
  `probmed::pmed()` runs on the native route with the plugin estimator
  and the parametric bootstrap, which agrees with the glm route within
  Monte Carlo error; a latent mediator supports the plugin estimator
  only ([\#105](https://github.com/data-wise/medfit/issues/105)).
- Standard errors use observed information by default
  (`information = "expected"` is available). Against OpenMx they agree
  to 1.6e-4 in the worst of 240 simulated datasets; expected information
  for latent-variable models differs from that reference by up to 11% at
  n = 50, which is why observed is the default. Under equality
  constraints and at active bounds the covariance is projected onto the
  feasible directions, so a constrained parameter has zero variance and
  `a == b` gives the standard error of the collapsed model.
- Sampling weights and robust standard errors:
  `fit_sem(sampling_weights = , se_type = "sandwich")` fits weighted
  maximum likelihood on the weighted mean and covariance with the
  sandwich covariance from casewise scores, and
  `fit_mediation(engine = "native", weights = , se_type = "sandwich")`
  takes the same two arguments the glm engine does. The native sandwich
  is HC0-type: it equals `sandwich::vcovHC(type = "HC0")` per equation
  and lavaan’s robust standard errors with `sampling.weights` (to 1e-6
  and 1e-5), so it is a few percent narrower than the glm engine’s HC3
  default at moderate n, a gap that shrinks like
  1/n. [`logLik()`](https://rdrr.io/r/stats/logLik.html) is not defined
  for a weighted fit.
- `mbco_sem(fit, a, b)` tests the indirect effect in a
  [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
  fit as the minimum of two likelihood-ratio tests: it refits with
  `a == 0` and with `b == 0` (two linear solves), takes the smaller
  diffLL as the statistic, and refers it to chi-square with one degree
  of freedom. The result is an `htest` that also carries both diffLL
  values. It reproduces OpenMx’s diffLL on RMediation’s `memory_exp` to
  1e-6 (221.045546 and 0.083100) and lavaan’s constrained fits on a
  latent-mediator model. It tests a product of two labeled regression
  paths, refuses a fit with sampling weights or one that did not
  converge, has its refits inherit the fit’s `n_starts` and `control`,
  and warns when a bound or an inequality on the tested path puts the
  null on the boundary of the parameter space. The nonlinear `a*b == 0`
  is deliberately not solved: a nonlinear solver can stop at the branch
  with the larger statistic.
- Not yet supported by the native engine: mean structures (free
  intercepts), the four-way decomposition (it needs the mediator
  intercept; use `decomposition = "two_way"`), standardized estimates,
  and multilevel models. Nonlinear constraints are planned for a later
  release; until then a nonlinear constraint is an error that names the
  constraint.

### Bug fixes

- `bootstrap_mediation(cluster = )` no longer discards every replicate
  when the statistic refits through `fit_mediation(engine = "lmer")`
  with fewer than 25 clusters. The few-cluster warning (fewer than 25
  clusters with model-based standard errors, or fewer than 10 with any
  standard error) was counted as a failed refit, so the bootstrap that
  the warning recommends stopped with “Too many bootstrap samples
  failed”. The warning now has the condition class `medfit_few_clusters`
  and is not counted; the point estimate on the original data still
  shows it once. In 0.6.0, `se_type = "kr"` with 10 or more clusters
  avoids the warning and so avoids the failure.

### Behavior change

- [`fit_mediation()`](https://data-wise.github.io/medfit/dev/reference/fit_mediation.md)
  has a new named argument `model`. An argument passed to
  [`stats::glm()`](https://rdrr.io/r/stats/glm.html) through `...` that
  partially matches it, such as `mod = FALSE`, now binds to `model`
  instead, and `model` is an error with the glm engine. Spelling out
  `model = FALSE` does not help: drop the argument.
  [`glm()`](https://rdrr.io/r/stats/glm.html)’s own `model` argument
  cannot be passed through
  [`fit_mediation()`](https://data-wise.github.io/medfit/dev/reference/fit_mediation.md).

- [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  on a lavaan fit of a simple single-mediator model now appends the rows
  `m_<treatment>`, `y_<mediator>` and `y_<treatment>` to `@estimates`
  and `@vcov` of the returned `MediationData`. These are the names the
  lm/glm route already used, so code that resolves coefficients by name,
  such as `probmed::pmed(method = "parametric_bootstrap")`, now works on
  lavaan-derived objects instead of failing with a
  subscript-out-of-bounds error. Each new row repeats the `a`, `b` or
  `c_prime` path with the same estimate and covariances; every existing
  row keeps its name, value and position. Code that indexes `@estimates`
  or `@vcov` by position past the `a`, `b`, `c_prime` rows, or that
  counts their rows, sees three more. A lavaan fit with a latent or
  ordered treatment, mediator or outcome, and any `standardized = TRUE`
  extraction, gets none of the three rows and supports the plugin
  estimators only. Serial, parallel and four-way objects are unchanged
  ([\#106](https://github.com/data-wise/medfit/issues/106)).

### Documentation

- The cookbook has an eleventh recipe, a latent mediator fitted with the
  native engine and tested with
  [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md).
  The model syntax is documented in
  [`?"medfit-syntax"`](https://data-wise.github.io/medfit/dev/reference/medfit-syntax.md),
  the Methods and Formulas article has a section on the native engine
  with a subsection on MBCO, and the Reference Card lists
  [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md),
  [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
  and the `SEMFit` class.

### Dependencies

- `lifecycle` is now in `Imports`, and the lifecycle badge figures ship
  in `man/figures/`. Deprecations and experimental features are marked
  with it.
- `nloptr (>= 1.0.4)` is now in `Imports`: the native engine uses its
  SLSQP solver. It contains compiled code, so a source install from
  GitHub (for example `pak::pak("data-wise/medfit")`) builds it unless
  `lme4` already brought it in; the r-universe binaries need no
  compiler.
- `OpenMx` is now in `Suggests`. Only the tests use it, as the
  independent reference for standard errors and for
  [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md).

## medfit 0.6.0

### New features

- New `ClusterMediationData` class and an `lmer` method for
  [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md):
  mediation for a treatment assigned to whole clusters (such as
  schools), with the mediator and outcome measured on individuals (the
  2-1-1 design). Pass the mediator model `M ~ X + ... + (1 | cluster)`
  as `object` and the outcome model as `model_y`, both fitted with
  [`lme4::lmer()`](https://rdrr.io/pkg/lme4/man/lmer.html) on the same
  rows. The outcome model must carry the mediator as its within-cluster
  deviation plus the **observed cluster mean**, or the raw mediator plus
  the cluster mean (the within parameterization is recovered from it);
  medfit finds these terms by value, so grand-mean centering and
  [`scale()`](https://rdrr.io/r/base/scale.html) work. The natural
  indirect effect is `a * b_between`;
  [`decompose()`](https://data-wise.github.io/medfit/dev/reference/decompose.md)
  splits it into an own-mediator part `a * b_within` and a spillover
  part `a * (b_between - b_within)`, labeled as the cluster-average,
  large-cluster approximation, with a warning when the approximation
  error exceeds half the own effect’s standard error.
  [`print()`](https://rdrr.io/r/base/print.html) and
  [`summary()`](https://rdrr.io/r/base/summary.html) end with an
  “Estimand and assumptions” block.
  [`nie()`](https://data-wise.github.io/medfit/dev/reference/nie.md),
  [`nde()`](https://data-wise.github.io/medfit/dev/reference/nde.md),
  [`te()`](https://data-wise.github.io/medfit/dev/reference/te.md),
  [`pm()`](https://data-wise.github.io/medfit/dev/reference/pm.md),
  [`paths()`](https://data-wise.github.io/medfit/dev/reference/paths.md),
  [`decompose()`](https://data-wise.github.io/medfit/dev/reference/decompose.md),
  [`coef()`](https://rdrr.io/r/stats/coef.html),
  [`vcov()`](https://rdrr.io/r/stats/vcov.html),
  [`nobs()`](https://rdrr.io/r/stats/nobs.html),
  [`confint()`](https://rdrr.io/r/stats/confint.html),
  [`tidy()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md),
  [`glance()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  and
  [`quick()`](https://data-wise.github.io/medfit/dev/reference/quick.md)
  support the class, and the parametric bootstrap accepts it. Standard
  errors are delta-method SEs from lme4’s model-based covariance.
  Treatment-by-mediator and covariate-by-mediator products, non-Gaussian
  (`glmer`) fits and random slopes on anything but the within term are
  errors. `lme4` is in `Suggests`.

- `fit_mediation(engine = "lmer", cluster = )` fits the two linear mixed
  models of the cluster design (REML, random cluster intercepts, the
  mediator and any level-1 covariates split into a within-cluster
  deviation and a cluster mean) and returns a `ClusterMediationData`.
  `se_type = "kr"` applies the Kenward-Roger adjustment (`pbkrtest`, in
  `Suggests`; REML fits only): each path gets a Kenward-Roger
  denominator degrees of freedom in `@kr_df`, and
  [`confint()`](https://rdrr.io/r/stats/confint.html) and
  `tidy(conf.int = TRUE)` give t intervals for the paths while the
  product effects keep normal intervals.
  [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  warns per call when there are fewer than 25 clusters with model-based
  standard errors, and when there are fewer than 10 clusters with any
  standard error type. The methods article has a new 2-1-1 section:
  models, effects, the own/spillover approximation and its exact form,
  the covariance argument and the assumptions table.

- Fix: the
  [`?ClusterMediationData`](https://data-wise.github.io/medfit/dev/reference/ClusterMediationData.md)
  reference now cites Talloen et al. (2016, *Journal of Educational and
  Behavioral Statistics*) correctly; the entry in the development
  version cited a different title and journal.

- [`bootstrap_mediation()`](https://data-wise.github.io/medfit/dev/reference/bootstrap_mediation.md)
  gains `cluster =` for `method = "nonparametric"`: it resamples whole
  clusters with replacement and gives each draw a fresh cluster id
  before `statistic_fn` sees the data, so a cluster drawn twice is refit
  as two clusters rather than one larger one. Singular fits and
  convergence warnings from a refit count as failures: they are
  excluded, their messages are suppressed, and their number is added to
  the existing warning. `cluster = NULL` (the default) resamples rows as
  before; `cluster` with the parametric or plugin methods is an error.

- [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  on two `lmer` fits now stops when the fits kept different individuals
  within the same clusters (the same number of rows, the same cluster
  vector and the same treatment values, but different rows). It used to
  fall through to a misleading “no cluster-mean term” error, and could
  pair rows incorrectly if values coincided. The check compares the data
  row names the fits kept, so it cannot see a mismatch between frames
  whose row names were both reset (a tibble, for example).
  [`?extract_mediation`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  no longer lists `lmerMod` as future.

- The 30 internal helper functions (names starting with a dot) no longer
  have Rd pages, so the package site stops publishing 30 unlisted
  `dot-*` reference pages. No user-facing function changes.

- `fit_mediation(engine = "lmer")` now stops with a clear error when a
  formula contains a random-effect term such as `(1 | id)`: the engine
  adds the random cluster intercept itself, and the term used to reach
  `lmer()` as a fixed term and fail with
  `Invalid grouping factor specification`. The message names the formula
  and points to `engine_args` for random slopes. `I(a | b)` as a
  covariate is not affected.

### Documentation

- New “Reference Card” article listing every export and class on one
  page, and a “Cookbook” article with ten task recipes (a first fit
  through cluster designs). Both are linked from the site menu and
  README; tests check that the card names every export and that each
  recipe’s code and links resolve. The cluster examples on
  [`?fit_mediation`](https://data-wise.github.io/medfit/dev/reference/fit_mediation.md),
  [`?bootstrap_mediation`](https://data-wise.github.io/medfit/dev/reference/bootstrap_mediation.md)
  and
  [`?extract_mediation`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  now run, and Getting Started and Introduction point to the new pages.

## medfit 0.5.0

Two fixes change results (marked **Behavior change** below): serial
[`te()`](https://data-wise.github.io/medfit/dev/reference/te.md) and
[`pm()`](https://data-wise.github.io/medfit/dev/reference/pm.md) now sum
every path ([\#81](https://github.com/data-wise/medfit/issues/81)), and
`confint(parm = "paths")` finds path rows by name instead of by position
([\#82](https://github.com/data-wise/medfit/issues/82)). Both correct
wrong output, so they ship without a deprecation period. Ecosystem:
probmed and RMediation call neither function and their test suites pass
against this release. The same bugs are present in CRAN 0.3.2; see
[\#83](https://github.com/data-wise/medfit/issues/83) for workarounds.

### New features

- New `JointMediationData` class:
  [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  on lm/glm fits with two or more mediators (serial or parallel) now
  supports treatment-by-mediator product terms in the outcome model,
  written with `:` or `*` (e.g. `Y ~ X * M2 + M1 + C`). It returns the
  **joint** natural effects of the mediators as a block (VanderWeele and
  Vansteelandt 2014): for a 0/1 treatment, NIE = sum over mediators of
  (theta2 + theta3) times the total treatment effect on that mediator,
  NDE and CDE add the product terms at the covariate means and at
  `m_star`. There is no per-mediator split of the NIE. For a serial
  chain the joint NIE counts every path through the mediators, so it
  differs from the chain-only `a * d * b` that
  [`nie()`](https://data-wise.github.io/medfit/dev/reference/nie.md)
  reports by default for `SerialMediationData` (it matches
  `nie(type = "total")` when there is no product term). Standard errors
  use analytic delta-method gradients and a stacked-OLS covariance that
  includes the correlation between parallel mediator equations; they are
  conditional on the observed covariates.
  [`nie()`](https://data-wise.github.io/medfit/dev/reference/nie.md),
  [`nde()`](https://data-wise.github.io/medfit/dev/reference/nde.md),
  [`te()`](https://data-wise.github.io/medfit/dev/reference/te.md),
  [`pm()`](https://data-wise.github.io/medfit/dev/reference/pm.md),
  [`decompose()`](https://data-wise.github.io/medfit/dev/reference/decompose.md),
  [`paths()`](https://data-wise.github.io/medfit/dev/reference/paths.md),
  [`print()`](https://rdrr.io/r/base/print.html),
  [`summary()`](https://rdrr.io/r/base/summary.html),
  [`coef()`](https://rdrr.io/r/stats/coef.html),
  [`vcov()`](https://rdrr.io/r/stats/vcov.html),
  [`nobs()`](https://rdrr.io/r/stats/nobs.html),
  `confint(parm = "paths" / "effects")`,
  [`tidy()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  (types `"paths"` and `"effects"`, with delta-method SEs) and
  [`glance()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  (adding `structure`, `n_mediators`, `interactions` and `m_star`)
  support the class. The new
  [`joint_effects()`](https://data-wise.github.io/medfit/dev/reference/joint_effects.md)
  recomputes the effects at any parameter vector, which makes it the
  statistic for a parametric
  [`bootstrap_mediation()`](https://data-wise.github.io/medfit/dev/reference/bootstrap_mediation.md).
  The “Model Extraction” article has a worked example on
  `mediation_demo$outcome_int`. The fit must use Gaussian identity-link
  models without weights, an intercept in each, the same rows and the
  same covariates in every model, a numeric 0/1 treatment, and every
  mediator in the outcome model; each violation errors, naming the
  cause. `m_star` is a scalar or a vector named by the interacting
  mediators. Products elsewhere (in a mediator model,
  mediator-by-mediator, three-way, with a covariate, or
  function-wrapped) still error, as do lavaan multi-mediator fits with
  products.

- New bundled dataset `mediation_demo` (400 rows, 8 variables):
  simulated data that supports simple, serial, parallel, and
  treatment-by-mediator interaction examples from one running example.
  The covariates are mediator-outcome confounders, so examples adjust
  for them. See
  [`?mediation_demo`](https://data-wise.github.io/medfit/dev/reference/mediation_demo.md)
  for the generating equations; the generating script is in `data-raw/`.
  The “Getting Started”, “Introduction”, and “Model Extraction” articles
  and the single-mediator examples for
  [`fit_mediation()`](https://data-wise.github.io/medfit/dev/reference/fit_mediation.md),
  [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md),
  [`med()`](https://data-wise.github.io/medfit/dev/reference/med.md),
  [`quick()`](https://data-wise.github.io/medfit/dev/reference/quick.md),
  [`bootstrap_mediation()`](https://data-wise.github.io/medfit/dev/reference/bootstrap_mediation.md),
  [`nie()`](https://data-wise.github.io/medfit/dev/reference/nie.md),
  [`nde()`](https://data-wise.github.io/medfit/dev/reference/nde.md),
  [`te()`](https://data-wise.github.io/medfit/dev/reference/te.md),
  [`pm()`](https://data-wise.github.io/medfit/dev/reference/pm.md), and
  [`paths()`](https://data-wise.github.io/medfit/dev/reference/paths.md)
  now use it, adjusting for both covariates.

- `bootstrap_mediation(method = "parametric")` and `method = "plugin"`
  now accept `SerialMediationData`, `ParallelMediationData`, and
  `InteractionMediationData`, not only `MediationData`. Both methods
  read only `@estimates` and `@vcov`, which every class carries with
  matching names, so `statistic_fn` can use the path aliases directly
  (e.g. `a * d1 * b` for a serial chain, `a1 * b1 + a2 * b2` for
  parallel mediators). Previously these classes were rejected because
  they do not inherit from `MediationData`.

- `BootstrapResult` gains [`coef()`](https://rdrr.io/r/stats/coef.html)
  and [`confint()`](https://rdrr.io/r/stats/confint.html) methods.
  [`coef()`](https://rdrr.io/r/stats/coef.html) returns
  `c(estimate = ...)`;
  [`confint()`](https://rdrr.io/r/stats/confint.html) returns the stored
  percentile interval as a 1 x 2 matrix, recomputes it from the
  bootstrap distribution when a different `level` is given, and returns
  `NA` with a warning for plugin results. Previously both errored with
  “Can’t get S7 properties with `$`”.

- [`tidy()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  and
  [`glance()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  now support `ParallelMediationData` and `InteractionMediationData`;
  previously both errored with “not implemented for this S7 object
  type”.
  [`tidy()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  returns path rows (`a1, b1, ..., c_prime` or `a, b, c_prime, theta3`)
  with standard errors from
  [`vcov()`](https://rdrr.io/r/stats/vcov.html), then effect rows
  (`nie`, `nde`, `te`, plus the four-way `cde`, `int_ref`, `int_med`,
  `pie` for interaction models) with delta-method standard errors (see
  below).
  [`glance()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  adds `n_mediators` (parallel) or `interaction` and `m_star`
  (interaction).

- [`tidy()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  now reports delta-method standard errors for effect rows (NIE, NDE,
  TE, and the four-way components) for all four mediation classes, from
  the same computation as `confint(parm = "effects")`, so
  `tidy(conf.int = TRUE)` reproduces
  [`confint()`](https://rdrr.io/r/stats/confint.html) exactly.
  Previously these rows had `NA` standard errors, and
  `SerialMediationData` returned `NA` intervals with a warning.
  [`tidy()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  stays silent;
  [`?tidy.S7_object`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  documents that the intervals are normal approximations and that the
  proportion mediated should be bootstrapped.

- New [`confint()`](https://rdrr.io/r/stats/confint.html) method for
  `SerialMediationData`, with `parm = "paths"` or `"effects"`.

### Bug fixes

- [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  on a lavaan fit with sampling weights no longer fails with “Number of
  rows in data must match n_obs”. lavaan normalizes the weights to sum
  to N, so its `nobs` can read N - 1e-13 (355.99999999999994 for N =
  356), and `n_obs` was truncated to N - 1. It is now rounded. This
  affects the mediation, parallel, serial and interaction extractors.

- **Behavior change:** `confint(parm = "paths")` now finds each path’s
  row of `@vcov` by name: the alias rows (`a`, `b`, `c_prime`; `d1`, …;
  `a1`, `b1`, …; `theta3`) first, then, for `MediationData`, the
  lm-style `m_<treatment>`, `y_<mediator>`, `y_<treatment>` rows. Names
  come from `rownames(x@vcov)`, or from `names(x@estimates)` when
  `x@vcov` has none. Previously `MediationData` looked only for the
  lm-style names and otherwise warned and took the first three diagonal
  entries. That gave wrong SEs for every lavaan-extracted object, where
  rows 1-3 are a, c’, b, so b and c’ swapped SEs. It was right for a
  hand-built object with alias names only when those came first. The
  serial, parallel, interaction and joint methods returned `NA` bounds
  for a missing row. All five now error, naming the missing rows, when
  neither set of names resolves.
  [`tidy()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  still reports `NA` there, as it is descriptive;
  [`confint()`](https://rdrr.io/r/stats/confint.html) is strict.
  **Ecosystem note:** downstream code that builds these objects by hand
  with unnamed `@estimates`/`@vcov` gets an error from
  `confint(parm = "paths")` instead of a warning or `NA`.

- **Behavior change:**
  [`te()`](https://data-wise.github.io/medfit/dev/reference/te.md) and
  [`pm()`](https://data-wise.github.io/medfit/dev/reference/pm.md) for
  `SerialMediationData` now use the full total effect, the sum over
  every X-to-Y path, instead of only the chain plus the direct effect
  (`a * d * b + c'`). For the usual specification (`M2 ~ X + M1`,
  `Y ~ X + M1 + M2`) the old value left out the paths that skip a
  mediator (X -\> M1 -\> Y, X -\> M2 -\> Y) and could be badly off. In
  one simulated example it gave 0.13 where the true total effect was
  0.54. With linear models and the same covariates in every equation,
  [`te()`](https://data-wise.github.io/medfit/dev/reference/te.md) now
  equals the treatment coefficient of `lm(Y ~ X + covariates)`.
  [`pm()`](https://data-wise.github.io/medfit/dev/reference/pm.md) is
  the total indirect effect divided by that total.
  [`nie()`](https://data-wise.github.io/medfit/dev/reference/nie.md)
  still returns the chain-specific indirect effect by default. The new
  `nie(x, type = "total")` returns the total indirect effect,
  `te(x) - nde(x)`. The serial lm/glm and lavaan extractors now record
  the skip-path coefficients as `a2..ak` (`X -> Mj`), `b1..b{k-1}`
  (`Mi -> Y`) and `d{i}_{j}` (`Mi -> Mj`, j \> i + 1) in `@estimates`
  and `@vcov`. The delta-method SE of `te` in
  [`confint()`](https://rdrr.io/r/stats/confint.html) and
  [`tidy()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  differentiates the full sum. It matches lavaan `:=` SEs. Serial
  [`tidy()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  gains a `nie_total` row,
  [`glance()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  gains a `nie_total` column and `coef(type = "effects")` gains
  `indirect_total`, appended after `total` so existing positions are
  unchanged. A hand-built object whose predictor lists include a skip
  path without its coefficient gets `NA` and a warning from
  [`te()`](https://data-wise.github.io/medfit/dev/reference/te.md) and
  [`pm()`](https://data-wise.github.io/medfit/dev/reference/pm.md),
  because assuming zero would reproduce the bug. For glm fits with a
  non-identity link, the path sum is on the linear-predictor scale, as
  it already is for `MediationData`.
  [`quick()`](https://data-wise.github.io/medfit/dev/reference/quick.md)
  now prints the chain and total NIE side by side. Downstream impact:
  none for probmed (imports only
  [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md))
  or RMediation (its serial `ci()` reads `@a_path`, `@d_path` and
  `@b_path`, which are unchanged); neither calls serial
  [`te()`](https://data-wise.github.io/medfit/dev/reference/te.md) or
  [`pm()`](https://data-wise.github.io/medfit/dev/reference/pm.md). Code
  that stored serial
  [`te()`](https://data-wise.github.io/medfit/dev/reference/te.md) or
  [`pm()`](https://data-wise.github.io/medfit/dev/reference/pm.md)
  values from medfit 0.4.0 or earlier will see different numbers.

- `tidy(<SerialMediationData>, type = "effects")` no longer errors on
  mismatched row counts.

- The single-mediator four-way decomposition
  (`InteractionMediationData`, lm/glm engine) now includes factor
  covariates in E\[M \| X = 0\]. Covariate means were taken only for
  numeric data columns named after a coefficient, so a factor’s dummy
  coefficients (e.g. `Gb`, `Gc`) were skipped without a warning. NDE,
  INTref and the total effect were wrong, and so were their delta-method
  SEs. The means now come from the mediator model’s design matrix, as in
  `JointMediationData`, and both the point estimates and the gradients
  use them. Two other cases change for the same reason: transformed
  covariate terms (e.g. `log(C)`, `poly(C, 2)`) were also skipped and
  are now included, and when a caller-supplied `data` has rows the
  mediator model did not use, the means now cover only the estimation
  sample. With case weights (e.g. `fit_mediation(weights = )`), the
  means are now weighted by them; they were unweighted before. Results
  with plain numeric covariates and no weights are unchanged.
  [`fit_mediation()`](https://data-wise.github.io/medfit/dev/reference/fit_mediation.md)
  with an `X * M` outcome formula is fixed as well. The lavaan engine
  accepts only numeric observed variables, so it is unaffected.

- `JointMediationData` effect standard errors are no longer `NA` in
  [`tidy()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  and [`summary()`](https://rdrr.io/r/base/summary.html) when
  [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  receives `data =` and a model has a factor or transformed covariate
  (e.g. `G` with levels `a`/`b`/`c`, or `poly(W, 2)`);
  `confint(parm = "effects")` no longer errors for the same fits. The
  gradients rebuilt the covariate means from `@data`, which only works
  for a model frame, so the SE computation failed and
  [`tidy()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  and [`summary()`](https://rdrr.io/r/base/summary.html) caught the
  failure and reported `NA`. The extractor now stores the exact means
  the point estimate uses on `@data` (attribute
  `medfit_covariate_means`, the convention of the four-way extractor),
  so SEs with `data = d` equal those with `data = NULL`, including fits
  with `subset =`. Point estimates were already correct.

- `fit_mediation(se_type = "sandwich")` now applies the sandwich
  estimator to fits with a treatment-by-mediator interaction. The
  four-way worker ignored `vcov_fun` and always used the model-based
  [`stats::vcov()`](https://rdrr.io/r/stats/vcov.html), so the returned
  `@vcov` was identical to `se_type = "model"`, with no warning. A
  `vcov_fun` passed to
  [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  now also reaches serial and parallel fits, which ignored it the same
  way.

- The four-way decomposition now requires the identity link. A Gaussian
  [`glm()`](https://rdrr.io/r/stats/glm.html) with another link
  (e.g. `gaussian(link = "log")`) passed the family check, and the
  linear four-way formulas were applied to a model that is not linear in
  its coefficients. It now errors, naming the link.

- [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  now errors when `m_star` is supplied but no four-way decomposition or
  joint-effects fit uses it (no treatment-by-mediator term, or
  `decomposition = "two_way"`), on both the lm/glm and lavaan paths. The
  value was previously dropped silently. As in
  [`fit_mediation()`](https://data-wise.github.io/medfit/dev/reference/fit_mediation.md),
  the check keys on whether `m_star` was given at the call site, not on
  its value.

- [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  on lm/glm fits now detects products written inside a function call,
  such as `I(X * M)`. R records such a term as an ordinary covariate, so
  it previously bypassed both the multi-mediator product guard and the
  single-mediator interaction check: the fit returned main-effect
  estimates that ignored the product, with no error. Multi-mediator
  extraction now errors on any wrapped term that combines the treatment
  or a mediator with another variable (e.g. `I(X * M2)` or
  `log(M1 + C)`). Single-mediator extraction errors on a wrapped
  treatment-by-mediator product and asks for `X * M` or `X:M`, which
  route to the four-way decomposition. Single-variable transforms such
  as `I(X^2)` are unaffected, and a product precomputed as a data column
  still cannot be detected from the formula.

- `confint(parm = "effects")` for `MediationData` gave a total-effect
  interval that was too wide: it treated the indirect effect and `c'` as
  independent, dropping their covariance. It now uses the full
  delta-method gradient (on the simple `mediation_demo` fit the TE
  standard error drops from 0.127 to 0.119, matching a parametric
  bootstrap). NIE and NDE are unchanged.

- `confint(parm = "effects")` and
  [`tidy()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  now work for `MediationData` extracted from lavaan. Both located paths
  by lm-style names, so
  [`confint()`](https://rdrr.io/r/stats/confint.html) stopped with
  “Could not compute SEs for effects” and
  [`tidy()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  omitted standard errors.

- [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  with two or more mediators (serial or parallel) now errors when a
  model carries a product term involving the treatment or a mediator,
  e.g. `X:M1` in the outcome model. Previously the multi-mediator branch
  returned before any interaction check, so the product term was ignored
  silently and main-effect paths were reported as if no interaction
  existed. Applies to both the lm/glm and lavaan methods; for lavaan, a
  product precomputed as a plain data column is recognized when named
  via `interaction =`. Products among covariates alone are still
  allowed. On lm/glm, a treatment-by-mediator product in the outcome
  model is now supported through `JointMediationData` (see New
  features); every other product still errors.

- [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  on a lavaan fit whose paths carry custom labels (e.g. `M ~ aa*X`) now
  fills the alias rows of `@vcov` (`a`, `b`, `c_prime`, and the serial,
  parallel, and interaction aliases) from the labeled parameters.
  Previously the label-based parameter names from lavaan did not match
  the names the extractors looked for, so those rows and columns were
  all zero, and `bootstrap_mediation(method = "parametric")` drew a
  degenerate distribution with a zero-width interval. The simple
  extractor only recognized labels equal to
  `a_label`/`b_label`/`cp_label`; the serial, parallel, and interaction
  extractors recognized no labels at all. All four now read each path’s
  parameter name from
  [`lavaan::parTable()`](https://rdrr.io/pkg/lavaan/man/parTable.html).

- [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  on a lavaan fit now stops with an error when a user label reuses one
  of medfit’s alias names for a different path, for example `a1`/`a2`
  written for `mediator = c("M1", "M2")` while the call lists
  `c("M2", "M1")`, or a covariate path labeled `a`. The alias estimate
  was taken from the right path, but its `@vcov` row stayed the labeled
  parameter’s, so standard errors and bootstrap draws used the wrong
  variance. A label on the alias’s own path (such as the default `a`,
  `b`) is still accepted. The simple extractor now takes each alias’s
  `@vcov` row from the same parameter-table row as its estimate, so the
  two agree when the paths were found through `a_label`, `b_label`, and
  `cp_label`.

### Documentation

- The articles now evaluate their code when the site is built, instead
  of showing output typed in by hand, so the shown output cannot drift
  from the code and a broken example fails the build. The pkgdown
  workflow also runs on pull requests to `dev`. Turning this on exposed
  three broken examples in the “Introduction” article (a missing
  [`library(medfit)`](https://data-wise.github.io/medfit/) and two
  hand-built objects missing required properties), now fixed; the
  error-handling example in “Model Extraction” shows the real messages.

- New “Methods and Formulas” article collecting the estimand, formula,
  covariance and standard-error computation for every class, the
  bootstrap methods, and the fitting engines, with the assumptions each
  estimand needs.

- Help pages now cover every class:
  [`nie()`](https://data-wise.github.io/medfit/dev/reference/nie.md),
  [`nde()`](https://data-wise.github.io/medfit/dev/reference/nde.md),
  [`te()`](https://data-wise.github.io/medfit/dev/reference/te.md),
  [`pm()`](https://data-wise.github.io/medfit/dev/reference/pm.md) and
  [`paths()`](https://data-wise.github.io/medfit/dev/reference/paths.md)
  give the formulas for parallel, interaction and joint objects;
  [`decompose()`](https://data-wise.github.io/medfit/dev/reference/decompose.md)
  gains the four-way formulas, the joint method, references and an
  example; `InteractionMediationData` gains the INTref formula and
  `JointMediationData` the NDE formula;
  [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  documents the lm/glm arguments, the returned classes, and the
  covariance of the estimates;
  [`tidy()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)/[`glance()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  document
  [`glance()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  and the [`coef()`](https://rdrr.io/r/stats/coef.html),
  [`vcov()`](https://rdrr.io/r/stats/vcov.html),
  [`confint()`](https://rdrr.io/r/stats/confint.html) and
  [`nobs()`](https://rdrr.io/r/stats/nobs.html) methods; bootstrap
  intervals are stated to be percentile intervals.

- Corrected stale examples and statements in the articles and README:
  `confint(parm = "effects")` (not `type =`), tidy output with
  delta-method effect SEs, the list of classes, and the covariance
  between parallel mediator equations, which the lm/glm `@vcov` omits.

- [`?fit_mediation`](https://data-wise.github.io/medfit/dev/reference/fit_mediation.md)
  and
  [`?bootstrap_mediation`](https://data-wise.github.io/medfit/dev/reference/bootstrap_mediation.md)
  no longer merge in the placeholder stubs left over in
  `R/aab-generics.R` (removed). Each page had two usage blocks, two
  return values, duplicated details sections, and examples on
  nonexistent objects inside `\dontrun{}`. The regmedint-engine and
  reference-mediator-level notes from the
  [`fit_mediation()`](https://data-wise.github.io/medfit/dev/reference/fit_mediation.md)
  stub now live with the real function.

- Serial mediation docs now recommend including the treatment and every
  earlier mediator in the outcome model (`Y ~ X + M1 + M2`, not
  `Y ~ X + M2`). Only the last mediator’s coefficient becomes the `b`
  path, but when an earlier mediator also affects the outcome, leaving
  it out confounds `b`. The serial indirect effect `a * d * b` is the
  effect through the full chain only. Updated in the
  [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  lm/glm and lavaan documentation and the “Model Extraction” article; a
  new test checks the bias.

- Fixed the lavaan serial examples in the “Model Extraction” and
  “Bootstrap” articles, which passed `mediators =` to
  [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md);
  the argument is `mediator`.

- Repaired the “Bootstrap Inference” article so every code chunk runs
  against the current API. It now uses `mediation_demo`, adjusting for
  both covariates, and reads
  [`med()`](https://data-wise.github.io/medfit/dev/reference/med.md)’s
  bootstrap via `attr(result, "bootstrap")`. The serial example refits
  the chain nonparametrically, because the parametric and plugin methods
  accept only `MediationData`. The article also reads `BootstrapResult`
  properties directly, since that class has no
  [`coef()`](https://rdrr.io/r/stats/coef.html)/[`confint()`](https://rdrr.io/r/stats/confint.html)
  methods, and its printed output has been regenerated.

## medfit 0.4.0

### New features

- [`fit_mediation()`](https://data-wise.github.io/medfit/dev/reference/fit_mediation.md)
  gains a second engine, `engine = "regmedint"`, which fits the mediator
  and outcome regressions through the suggested package and returns
  medfit’s own classes. On a formula without a treatment-by-mediator
  term it returns a `MediationData`; on one carrying an `X:M` term it
  returns an `InteractionMediationData` with the four-way (VanderWeele)
  decomposition filled in from regmedint’s closed-form
  `cde`/`pnde`/`tnie`/`pnie`/`te` output. Auto-detection mirrors
  `extract_mediation(decomposition = "auto")`.

- [`fit_mediation()`](https://data-wise.github.io/medfit/dev/reference/fit_mediation.md)
  gains an `engine_args` argument: a named list of engine-specific
  overrides, ignored by `engine = "glm"`. For the regmedint engine it
  accepts `interaction`, `cvar`, `mreg`, `yreg`, `a0`, `a1`, and
  `c_cond`, each replacing a value the adapter would otherwise derive
  from the formulas, families, and data.

- [`fit_mediation()`](https://data-wise.github.io/medfit/dev/reference/fit_mediation.md)
  gains an `m_star` argument: the reference mediator level (`m*`) at
  which the controlled direct effect is evaluated, when the fit returns
  an `InteractionMediationData`. It closes a gap that predates the
  engine work –
  [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  has always accepted `m_star`, but
  [`fit_mediation()`](https://data-wise.github.io/medfit/dev/reference/fit_mediation.md)
  routed unrecognized arguments to
  [`stats::glm()`](https://rdrr.io/r/stats/glm.html), so
  `fit_mediation(Y ~ X * M, ..., m_star = 1)` previously failed with
  `unused argument`. The default of `0` is unchanged behavior, and
  matches the lm/glm and lavaan extractors.

  Both engines honor it, by different routes: `engine = "glm"` applies
  it at extraction time, after the coefficients are fit, while
  `engine = "regmedint"` passes it to
  [`regmedint::regmedint()`](https://rdrr.io/pkg/regmedint/man/regmedint.html)
  as `m_cde`, where that package’s closed-form estimator consumes it at
  fitting time. The two agree to delta-method tolerance on `@cde` and
  `@int_ref` at any shared `m_star`. Because `m_star` and `regmedint`’s
  `m_cde` name one quantity, `m_cde` is no longer accepted in
  `engine_args`; supplying it errors with a pointer to `m_star`. (Both
  surfaces are new in this release, so no deprecation cycle applies.)

  [`nde()`](https://data-wise.github.io/medfit/dev/reference/nde.md),
  [`nie()`](https://data-wise.github.io/medfit/dev/reference/nie.md),
  [`te()`](https://data-wise.github.io/medfit/dev/reference/te.md), and
  [`pm()`](https://data-wise.github.io/medfit/dev/reference/pm.md) are
  invariant to `m_star` – only the CDE/INTref split moves. Supplying
  `m_star` for a fit with no treatment-by-mediator term is an error
  rather than a silent no-op.

- Standard errors for the regmedint engine are analytical, not
  bootstrapped. [`confint()`](https://rdrr.io/r/stats/confint.html) on
  an `InteractionMediationData` now prefers a stored component
  covariance block when the fitting engine supplied one; objects from
  the lm/glm and lavaan extractors carry none, so their existing
  delta-method gradient path is unchanged.

### Details and limitations

- The regmedint engine requires a numeric 0/1 treatment and a linear
  (Gaussian) mediator model. Outside those cases regmedint’s closed-form
  effects are no longer the products of regression coefficients that
  `MediationData`/`InteractionMediationData` are defined in terms of, so
  the adapter raises an explicit error with guidance rather than
  returning an object whose numbers disagree with
  [`nie()`](https://data-wise.github.io/medfit/dev/reference/nie.md).
  Outcome models may be Gaussian or binomial.

- `engine = "regmedint"` does not support `weights` or
  `se_type = "sandwich"` (regmedint implements neither); supplying them
  is an error rather than a silent no-op.

- `m_cde` defaults to `0`, matching the `m_star = 0` default already
  used by the lm/glm and lavaan extractors, so all three report the
  CDE/INTref split at the same reference level.
  [`nde()`](https://data-wise.github.io/medfit/dev/reference/nde.md),
  [`nie()`](https://data-wise.github.io/medfit/dev/reference/nie.md),
  [`te()`](https://data-wise.github.io/medfit/dev/reference/te.md), and
  [`pm()`](https://data-wise.github.io/medfit/dev/reference/pm.md) are
  invariant to this choice.

- is a `Suggests` dependency; medfit checks and tests cleanly with it
  absent.

### Bug fixes

- [`BootstrapResult()`](https://data-wise.github.io/medfit/dev/reference/BootstrapResult.md)’s
  validator checked `method` for length *after* three
  `self@method != "plugin"` branches had already used it. A non-scalar
  `method` therefore raised R’s `the condition has length > 1` instead
  of the intended message, `method must be a single character string`.
  The `method` scalar and membership checks are now hoisted above every
  branch that reads it.

### Internal

- New internal helper `.find_interaction_term_formula()` (`R/utils.R`):
  the formula-level counterpart of `.find_interaction_term()`, used to
  choose the return class before any model is fitted.

## medfit 0.3.2 (2026-07-23)

CRAN release: 2026-07-23

CRAN patch release. No new features; CI/lint compatibility, CRAN
compliance, and Rd documentation fixes only (no change to exported
function behavior).

### CRAN pretest fix

- First submission attempt (2026-07-21) was archived by CRAN’s incoming
  pretest over a Debian-flavor NOTE: S7 class Rd files had `\arguments`
  without a `\usage` section (`BootstrapResult`,
  `InteractionMediationData`, `MediationData`, `ParallelMediationData`,
  `SerialMediationData`). Fixed by adding explicit constructor-call
  `@usage` signatures to all 5 S7 classes. Resubmitted 2026-07-23 and
  accepted.

### CI and lint

- Fixed `lint` job breakage from lintr 3.4.0’s tightened
  `indentation_linter` (reindented function signatures 4 -\> 2 spaces;
  whitespace only, `git diff -w` empty).
- Re-documented with roxygen2 8.0.0 (`RoxygenNote` -\>
  `Config/roxygen2/version`).

### CRAN compliance

- Fixed a stale `Date` field (CRAN incoming-feasibility check flags
  dates over a month old).
- `.Rbuildignore`d the `.remember` session-memory scratch directory,
  which was leaking into the built source tarball (`.Rbuildignore` is
  independent of `.gitignore`).
- Added `inst/WORDLIST` entries for domain vocabulary (VanderWeele
  decomposition acronyms, S7 class names, DOI journal-code fragments)
  that `spelling::spell_check_package()`/CRAN’s `aspell` pass would
  flag.
- Added `.aspell/defaults.R` to suppress a “possibly misspelled” NOTE on
  the cited author surname “VanderWeele” in the DESCRIPTION field (a
  separate aspell mechanism from `inst/WORDLIST`).

## medfit 0.3.1 (2026-06-11)

### New features

- [`fit_mediation()`](https://data-wise.github.io/medfit/dev/reference/fit_mediation.md)
  gains a `weights=` argument and a `se_type=` argument (`"model"`
  default, or `"sandwich"` for robust SEs), enabling IPW-weighted
  estimation. Unweighted calls are byte-identical to 0.3.0. Consumed by
  `missingmed`’s IPW estimator — downstream packages should require
  `medfit (>= 0.3.1)` when they pass `weights=`/`se_type=`.
  - `se_type = "sandwich"` uses the suggested package (`vcovHC`, HC3);
    it is required only on that opt-in path, so is a `Suggests`
    dependency, not `Imports`.
  - Supplying `weights=` with the default `se_type = "model"` emits a
    one-time advisory message, since model-based SEs are not valid under
    IPW.

## medfit 0.3.0 (2026-06-06)

### New features

- `MediationData` now carries the GLM `family`/link of the mediator and
  outcome models in new `family_m` and `family_y` properties (populated
  by the lm/glm and lavaan extractors; default `NULL` is treated as
  Gaussian). This lets scale-free estimands such as `probmed::pmed()`
  simulate non-Gaussian potential outcomes on the correct (e.g. logit)
  scale rather than discarding the link. Backward compatible: existing
  constructors that omit the families continue to work.

- New S7 class `InteractionMediationData` for simple mediation **with a
  treatment-by-mediator interaction** (`X:M` in the outcome model),
  carrying VanderWeele’s (2014) four-way decomposition of the total
  effect into controlled direct effect (CDE), reference interaction
  (INTref), mediated interaction (INTmed), and pure indirect effect
  (PIE), with `NDE = CDE + INTref` and `NIE = INTmed + PIE`. The class
  validator enforces both the aggregate identities and the path ties
  (`INTmed = theta3 * beta1`, `PIE = theta2 * beta1`,
  `CDE = theta1 + theta3 * m*`), so an inconsistent decomposition is
  rejected at construction. Effect extractors (`nie`, `nde`, `te`, `pm`)
  have methods for the new class, plus a new
  [`decompose()`](https://data-wise.github.io/medfit/dev/reference/decompose.md)
  generic returning all four components and the derived effects.

- [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  now builds `InteractionMediationData` from **lm/glm** fits whose
  outcome model contains an `X:M` term. A new `decomposition` argument
  (`"auto"` default / `"four_way"` / `"two_way"`) controls detection,
  and `m_star` sets the reference mediator level. Continuous (Gaussian)
  mediator and outcome are supported (non-Gaussian models error with a
  clear message); the no-interaction path is unchanged. The companion
  [`confint()`](https://rdrr.io/r/stats/confint.html) method gives
  delta-method intervals for `parm = "paths"`, `"components"` (the
  four-way CDE/INTref/INTmed/PIE), and `"effects"` (NDE/NIE/TE).

- [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  also builds `InteractionMediationData` from a **lavaan** fit. The
  interaction enters as a product variable named via the `interaction`
  argument, and the model must be fit with `meanstructure = TRUE` (the
  mediator intercept is needed for INTref). Because the SEM is estimated
  jointly, the extracted `@vcov` carries the full joint covariance of
  the paths. A “treatment-mediator interaction” section was added to the
  extraction article.

- New S7 class `ParallelMediationData` for **parallel mediation**
  (`X -> M_j -> Y` for independent mediators `j = 1..k`). The total
  indirect effect is the sum of per-mediator products, `sum(a_j * b_j)`.
  Completes the structural trio alongside `MediationData` (simple) and
  `SerialMediationData` (serial). Effect extractors (`nie`, `nde`, `te`,
  `pm`, `paths`) have methods for the new class;
  [`paths()`](https://data-wise.github.io/medfit/dev/reference/paths.md)
  returns interleaved `a1, b1, a2, b2, ..., c_prime`.

- [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  now builds `ParallelMediationData` from **lm/glm** fits: pass the
  per-mediator models via `mediator_models` and the new
  `structure = "parallel"` argument. `structure = "auto"` (default)
  infers serial vs parallel from the mediator models’ predictors,
  defaulting to serial unless there is positive evidence of a parallel
  structure. The returned `@vcov` is named `a1, b1, ..., c_prime`; the
  `b_j` (jointly fit in the outcome model) keep their mutual covariances
  and `cov(b_j, c')`, while the `a_j` (separate mediator regressions)
  are independent.

- [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  also builds `ParallelMediationData` from a single **lavaan**
  [`sem()`](https://rdrr.io/pkg/lavaan/man/sem.html) fit: pass a
  `mediator` vector and (optionally) `structure = "parallel"`.
  `structure = "auto"` infers parallel vs serial from the SEM’s
  regression rows. Because the system is estimated jointly, the
  extracted `@vcov` preserves **all** off-diagonals — including
  `cov(a_j, b_j)` and `cov(a_j, a_{j'})` — so SEs reflect the full joint
  covariance (and differ from the block-diagonal lm/glm engine for
  identical data).

- New [`confint()`](https://rdrr.io/r/stats/confint.html) method for
  `ParallelMediationData` (`parm = "paths"` or `"effects"`). The
  indirect-effect variance uses the delta method over the full
  `{a1, b1, ..., ak, bk}` covariance block, so correlated `b_j` are
  handled correctly; `method = "boot"` directs to
  [`bootstrap_mediation()`](https://data-wise.github.io/medfit/dev/reference/bootstrap_mediation.md).

### Bug Fixes

- `print(summary(x))` now shows the formatted summary for
  `MediationData`, `BootstrapResult`, and `SerialMediationData` instead
  of dumping the raw list. The `print.summary.*` S3 methods exist and
  are correct, but their `S3method()` NAMESPACE directives are not
  activated once `print` participates in S7 dispatch, so
  [`print()`](https://rdrr.io/r/base/print.html) silently fell back to
  `print.default`. They are now registered explicitly in `.onLoad()`
  (the same fix already used for `print.mediation_effect`), so dispatch
  works whether the package is installed or loaded via `load_all()`.

### Internal

- `R CMD check` is clean again (0 errors / 0 warnings / 0 notes). Added
  `@usage NULL` to the `BootstrapResult`, `ParallelMediationData`, and
  `InteractionMediationData` class docs (matching `MediationData` /
  `SerialMediationData`), which removes spurious codoc mismatches from
  the S7 constructors’ complex property defaults. The `show` method
  bodies registered in `.onLoad()` now delegate to a top-level helper
  (`.show_via_print()`) so no literal
  [`print()`](https://rdrr.io/r/base/print.html) call sits in `.onLoad`,
  clearing the “startup functions should use packageStartupMessage”
  note.

### CRAN compliance and dependencies

- Moved **MASS** from `Suggests` to `Imports`: the default parametric
  bootstrap (`bootstrap_mediation(method = "parametric")`) calls
  [`MASS::mvrnorm()`](https://rdrr.io/pkg/MASS/man/mvrnorm.html)
  unconditionally, so MASS must always be available (it previously
  failed under CRAN’s “noSuggests” check flavor).
- Documentation/CRAN fixes (forward-ported from the 0.2.1 CRAN
  resubmission): added `\value` to the exported
  `print`/`print.summary.*` methods; converted `\dontrun{}` examples to
  self-contained `\donttest{}` (the lavaan example guarded with
  [`requireNamespace()`](https://rdrr.io/r/base/ns-load.html)); spelled
  out the “GLM” acronym and added method references (`<doi:...>`) to the
  Description; enriched `inst/CITATION`.

## medfit 0.2.1 (2026-06-18)

CRAN release: 2026-06-18

CRAN patch release. No new features; documentation and compliance fixes
only (all changes forward-ported to 0.3.0).

### CRAN compliance and documentation

- Explained the “GLM” acronym in the package Description.
- Added method references (`<doi:...>`) to the Description field
  (MacKinnon, Lockwood & Williams 2004; Tofighi & MacKinnon 2011).
- Added `\value` sections to the four exported `print` /
  `print.summary.*` methods.
- Converted `\dontrun{}` examples to self-contained `\donttest{}`
  (lavaan example guarded with
  [`requireNamespace()`](https://rdrr.io/r/base/ns-load.html)).
- Enriched `inst/CITATION` with method references and ORCID.
- Moved **MASS** from `Suggests` to `Imports`: the default parametric
  bootstrap calls
  [`MASS::mvrnorm()`](https://rdrr.io/pkg/MASS/man/mvrnorm.html)
  unconditionally, so MASS must always be available.

## medfit 0.2.0 (2026-05-31)

### New features

- [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  now supports **serial mediation** (`X -> M1 -> M2 -> ... -> Mk -> Y`),
  returning a `SerialMediationData` object. For **lavaan** fits, pass an
  ordered vector of mediator names (`mediator = c("M1", "M2")`); for
  **lm/glm** sequential regressions, pass the per-mediator models via
  the new `mediator_models` argument. The returned `@vcov` is named with
  the path aliases `a`, `d1`, …, `b`, `c_prime` and preserves the full
  covariance structure (single-equation lavaan SEM keeps the
  off-diagonals; the separately-fitted lm equations are block-diagonal
  among chain paths with `cov(b, c')` preserved), so downstream serial
  indirect-effect confidence intervals are correct.

### Bug Fixes

- [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  for lavaan models now preserves the **off-diagonal** covariances among
  the `a`, `b`, and `c_prime` path aliases in the returned `@vcov`.
  Previously only the diagonal variances were copied, so
  `vcov[c("a", "b"), c("a", "b")]` reported `cov(a, b) = 0` even when
  the underlying lavaan fit had a genuinely non-zero covariance
  (e.g. single-equation SEM with correlated residuals, or the
  within-equation `cov(b, c')`). This silently biased downstream
  indirect-effect confidence intervals; the alias block now reproduces
  the true `lavaan::vcov()` covariances exactly.

- [`print()`](https://rdrr.io/r/base/print.html) on the effect objects
  returned by
  [`nie()`](https://data-wise.github.io/medfit/dev/reference/nie.md),
  [`nde()`](https://data-wise.github.io/medfit/dev/reference/nde.md),
  [`te()`](https://data-wise.github.io/medfit/dev/reference/te.md), and
  [`pm()`](https://data-wise.github.io/medfit/dev/reference/pm.md)
  (class `mediation_effect`) now reliably shows the formatted label
  (e.g. `Natural Indirect Effect (NIE): 0.1897`). Because
  `mediation_effect` is layered on the base `numeric` type, S3 dispatch
  could miss `print.mediation_effect` and fall back to the bare numeric
  value plus raw attributes. The method is now explicitly registered in
  `.onLoad()` so dispatch works whether the package is installed or
  loaded via `load_all()`.

- The **lm/glm** extractor now copies the full within-equation
  covariance onto the `a`/`b`/`c_prime` aliases, so `cov(b, c_prime)` is
  preserved (previously only the diagonal variance was copied). The
  indirect effect `a * b` is unchanged; `cov(a, b)` remains `0`
  (separate equations).

### Internal

- Overall test coverage raised to \>90% (enforced via `codecov`), and
  all repo-wide `lintr` warnings cleared. A shared alias-vcov helper
  (`.expand_vcov_with_aliases()`) now backs both the lm/glm and lavaan
  extractors so the two engines cannot drift.

## medfit 0.1.0 (2025-12-20)

**Initial CRAN release**

### Overview

medfit provides S7-based infrastructure for fitting mediation models,
extracting path coefficients, and performing bootstrap inference. It
serves as the foundation package for the mediationverse ecosystem.

### Major Features

#### User-Friendly API

- **[`med()`](https://data-wise.github.io/medfit/dev/reference/med.md)
  function** - Recommended entry point for most users
  - Fits mediator and outcome models automatically
  - Optional bootstrap inference with `boot = TRUE`
  - Supports covariates and different model families
  - Example: `med(data, treatment = "X", mediator = "M", outcome = "Y")`
- **[`quick()`](https://data-wise.github.io/medfit/dev/reference/quick.md)
  function** - One-line summary of results
  - Compact display: `NIE = 0.19 [0.08, 0.32] | NDE = 0.16 | PM = 55%`
  - Works with all medfit objects

#### Effect Extractors

- **Dedicated functions for mediation effects**
  - [`nie()`](https://data-wise.github.io/medfit/dev/reference/nie.md):
    Natural Indirect Effect (a × b)
  - [`nde()`](https://data-wise.github.io/medfit/dev/reference/nde.md):
    Natural Direct Effect (c’)
  - [`te()`](https://data-wise.github.io/medfit/dev/reference/te.md):
    Total Effect
  - [`pm()`](https://data-wise.github.io/medfit/dev/reference/pm.md):
    Proportion Mediated
  - [`paths()`](https://data-wise.github.io/medfit/dev/reference/paths.md):
    Path coefficients (a, b, c’)

#### Model Fitting and Extraction

- **[`fit_mediation()`](https://data-wise.github.io/medfit/dev/reference/fit_mediation.md)
  function** - Fit mediation models with formula interface
  - GLM engine for linear and generalized linear models
  - Support for continuous and binary outcomes
  - Covariates in both mediator and outcome models
  - Returns `MediationData` object
- **[`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  generic** - Extract from fitted models
  - Methods for lm, glm objects
  - Optional lavaan support (when installed)
  - Extracts path coefficients and variance-covariance matrices

#### Bootstrap Inference

- **[`bootstrap_mediation()`](https://data-wise.github.io/medfit/dev/reference/bootstrap_mediation.md)
  function** - Three bootstrap methods
  - **Parametric**: Fast, assumes multivariate normality
  - **Nonparametric**: Robust, resamples data and refits models
  - **Plugin**: Point estimate only
  - Parallel processing support
  - Returns `BootstrapResult` with confidence intervals

#### Tidyverse and Base R Integration

- **[`tidy()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  and
  [`glance()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  methods** for broom compatibility
  - [`tidy()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md):
    Convert to tibble (paths, effects, or both)
  - `tidy(conf.int = TRUE)`: Include confidence intervals
  - [`glance()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md):
    One-row model summary
- **Base R generics**: [`coef()`](https://rdrr.io/r/stats/coef.html),
  [`vcov()`](https://rdrr.io/r/stats/vcov.html),
  [`confint()`](https://rdrr.io/r/stats/confint.html),
  [`nobs()`](https://rdrr.io/r/stats/nobs.html)

#### S7 Class Architecture

- **Modern S7 object system** for type safety and extensibility
  - `MediationData`: Simple mediation (X → M → Y)
  - `SerialMediationData`: Serial mediation (X → M1 → M2 → … → Y)
  - `BootstrapResult`: Bootstrap inference results
  - All classes include validators, print, summary, and show methods

#### Input Validation

- **Defensive programming** with `checkmate` package
  - Fast, informative error messages
  - All user-facing functions validate inputs
  - Complements S7 class validators

### Documentation

- **Four comprehensive articles** (on the package website)
  - Getting Started: Quick introduction with examples
  - Introduction: Detailed package overview
  - Model Extraction: Extract from lm, glm, lavaan objects
  - Bootstrap Inference: Parametric and nonparametric methods
- **pkgdown website**: <https://data-wise.github.io/medfit/>

### Testing and Quality

- **427 comprehensive tests** (0 errors, 0 warnings)
  - Full coverage of S7 classes and methods
  - Validation tests for data integrity
  - Edge case handling
- **CI/CD**: GitHub Actions workflows
  - R CMD check on Ubuntu, macOS, Windows
  - Test coverage tracking with Codecov
  - Automated pkgdown deployment

### Ecosystem

- Foundation package for the **mediationverse** ecosystem
- Supports future integration with probmed, RMediation, medrobust
- Tested with R \>= 4.1.0, S7 \>= 0.1.0
