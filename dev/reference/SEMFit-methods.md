# Methods for SEMFit objects

Accessors and display for a
[SEMFit](https://data-wise.github.io/medfit/dev/reference/SEMFit.md)
returned by
[`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md).

## Value

[`coef()`](https://rdrr.io/r/stats/coef.html) a named numeric vector;
[`vcov()`](https://rdrr.io/r/stats/vcov.html) a matrix;
[`nobs()`](https://rdrr.io/r/stats/nobs.html) an integer;
[`logLik()`](https://rdrr.io/r/stats/logLik.html) an object of class
`"logLik"`; [`summary()`](https://rdrr.io/r/base/summary.html) an object
of class `"summary_SEMFit"`;
[`print()`](https://rdrr.io/r/base/print.html) invisibly returns its
argument.

## Details

These are S7 methods for the base generics, so there is no separate
usage section; each takes the
[SEMFit](https://data-wise.github.io/medfit/dev/reference/SEMFit.md)
object as its first argument (`object`, or `x` for
[`print()`](https://rdrr.io/r/base/print.html)) and ignores further
arguments in `...`, except that
[`print()`](https://rdrr.io/r/base/print.html) and
[`summary()`](https://rdrr.io/r/base/summary.html) also take `settings`
(see the last bullet).

- [`coef()`](https://rdrr.io/r/stats/coef.html) returns the
  free-parameter estimates, named as lavaan names its coefficients: the
  label when the row has one, else `lhs op rhs` without spaces (`"M~X"`,
  `"X~~X"`, `"eta=~m2"`). [`vcov()`](https://rdrr.io/r/stats/vcov.html),
  [`tidy()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  and the accessors
  [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
  reads use the same names.

- [`vcov()`](https://rdrr.io/r/stats/vcov.html) returns their
  covariance, projected onto the active constraints and bounds; rows for
  a pinned parameter are zero.

- [`nobs()`](https://rdrr.io/r/stats/nobs.html) returns rows used after
  listwise deletion by default; for bounded FIML it counts rows with any
  observed model variable.

- For listwise fits, [`logLik()`](https://rdrr.io/r/stats/logLik.html)
  returns the log likelihood with the means free; its `df` attribute
  counts the free parameters plus one mean per observed variable that is
  not fixed. With `fixed_x` it is conditional on the fixed variables
  (lavaan's value), so [`AIC()`](https://rdrr.io/r/stats/AIC.html) and
  [`BIC()`](https://rdrr.io/r/stats/AIC.html) of fits with different
  fixed sets or data stop instead of ranking them; the same holds for
  [`anova()`](https://rdrr.io/r/stats/anova.html) and
  [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md).
  A `fixed_x` fit also lists its fixed moments after the free parameters
  in
  [`tidy()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  (`fixed_x` column `TRUE`, no standard error) and in
  [`summary()`](https://rdrr.io/r/base/summary.html);
  [`coef()`](https://rdrr.io/r/stats/coef.html) and
  [`vcov()`](https://rdrr.io/r/stats/vcov.html) leave them out.
  [`print()`](https://rdrr.io/r/base/print.html) and
  [`summary()`](https://rdrr.io/r/base/summary.html) say what the log
  likelihood is conditional on. The `"logLik"` object also carries the
  likelihood kind and data set it came from (an advisory `medfit_basis`
  attribute: whether the fit is two-level, its `fixed_x` set, its row
  count and its cluster assignment), of which medfit's own
  [`AIC()`](https://rdrr.io/r/stats/AIC.html) and
  [`BIC()`](https://rdrr.io/r/stats/AIC.html) read the two-level flag
  and the `fixed_x` set; its value, `df` and `nobs` are unchanged. A
  [`logLik()`](https://rdrr.io/r/stats/logLik.html) that has lost the
  attribute (after [`unclass()`](https://rdrr.io/r/base/class.html) or
  arithmetic on it) is not checked.

- **Comparisons built on
  [`logLik()`](https://rdrr.io/r/stats/logLik.html) and
  [`nobs()`](https://rdrr.io/r/stats/nobs.html).** medfit's own
  [`anova()`](https://rdrr.io/r/stats/anova.html), and
  [`AIC()`](https://rdrr.io/r/stats/AIC.html) and
  [`BIC()`](https://rdrr.io/r/stats/AIC.html) of several fits, apply the
  comparability checks that exist for them.
  [`AIC()`](https://rdrr.io/r/stats/AIC.html),
  [`BIC()`](https://rdrr.io/r/stats/AIC.html) and
  [`anova()`](https://rdrr.io/r/stats/anova.html) of two or more sem
  engine two-level fits (`fit_sem(cluster = )`, experimental) return a
  result only when the fits have the same observed variables at each
  level, the same rows in the same order and the same cluster
  assignment; otherwise they stop with class
  `medfit_error_twolevel_incomparable` (a child of
  `medfit_error_twolevel_unsupported`), whose `check` field names the
  failed check (`"observed"`, `"rows"`, `"data"`, `"partition"`; also,
  defensively, `"estimator"`, `"weights"` and `"admissibility"`; for
  [`anova()`](https://rdrr.io/r/stats/anova.html) also `"nesting"`, a
  restricted fit that is not nested in the full one level by level, and
  `"df"`, equal degrees of freedom). A two-level fit mixed with a
  single-level fit, another class or the
  [`logLik()`](https://rdrr.io/r/stats/logLik.html) of another fit is
  refused with class `medfit_error_twolevel_unsupported`. A function
  from another package that builds a likelihood-ratio test or an
  information-criterion table from
  [`logLik()`](https://rdrr.io/r/stats/logLik.html) and
  [`nobs()`](https://rdrr.io/r/stats/nobs.html) of each fit runs none of
  medfit's checks and can return a number for fits on different rows or
  cluster partitions, or for non-nested fits. medfit's own
  [`AIC()`](https://rdrr.io/r/stats/AIC.html) and
  [`BIC()`](https://rdrr.io/r/stats/AIC.html) also check a
  [`logLik()`](https://rdrr.io/r/stats/logLik.html) passed beside a fit
  (`AIC(fit, logLik(other_fit))`), and refuse two things: the
  [`logLik()`](https://rdrr.io/r/stats/logLik.html) of a native
  two-level fit, and one whose `fixed_x` set differs from the fits'.
  Nothing else about that
  [`logLik()`](https://rdrr.io/r/stats/logLik.html) is compared. Among
  the cases that stay unchecked are a
  [`logLik()`](https://rdrr.io/r/stats/logLik.html) with a different row
  count, one from a fit with different observed variables (a product
  column included), and one from a bounded FIML fit against listwise
  fits of the same rows; `AIC(logLik(a), logLik(b))`, which base R
  answers with one number for the first, never reaching medfit; a first
  argument that is not a `SEMFit`; a function from another package that
  reads [`logLik()`](https://rdrr.io/r/stats/logLik.html) and
  [`nobs()`](https://rdrr.io/r/stats/nobs.html), which ignores the
  attribute; a [`logLik()`](https://rdrr.io/r/stats/logLik.html) that
  has lost the attribute; and an object whose own
  [`logLik()`](https://rdrr.io/r/stats/logLik.html) method returns the
  [`logLik()`](https://rdrr.io/r/stats/logLik.html) of another fit (a
  user-defined wrapper class), because medfit reads the attribute from
  the argument itself. For a two-level fit, test with
  [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
  or
  [`twolevel_equal_indirect()`](https://data-wise.github.io/medfit/dev/reference/twolevel_equal_indirect.md),
  which refit on the fit's own data and clusters.

- **Bounded FIML.** Raw total Gaussian
  [`logLik()`](https://rdrr.io/r/stats/logLik.html) includes constants;
  its `df` attribute counts the free parameters (8 or 9 for three
  variables; 13 or 14 with one covariate; 19 or 20 with two; for two
  mediators see
  [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)).
  AIC/BIC use retained N. `f` and model-test `df` are unavailable: no
  saturated missing-data reference fit is performed. SEMFit
  [`glance()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  retains likelihood/IC fields with unavailable model tests and a
  reason. Extracted-object
  [`glance()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  is instead deferred. Normal parameter intervals, extraction and
  unstandardized path/effect summaries are supported; bootstrap,
  profiles, MBCO and fit tests refuse. See
  [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
  for settings, provenance and dispatch boundaries.

- **Model test with a product term.** The global chi-square is not valid
  when a factor of a product term (`x:m`) is itself a regression target,
  because the model then treats the product as exogenous although it is
  a function of `m`; nor when the variances and covariances of the
  exogenous variables (every product included) are restricted (fixed,
  labeled, bounded, or left out because a `~~` statement names one of
  them; a `fixed_x` moment is not a restriction).
  [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
  then warns once,
  [`glance()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  reports `chisq`, `df` and `p_value` as `NA` (with the reason in
  `attr(, "note")`), [`summary()`](https://rdrr.io/r/base/summary.html)
  prints the reason, and [`anova()`](https://rdrr.io/r/stats/anova.html)
  and
  [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
  stop naming the product. The coefficients equal equation-wise least
  squares and the sandwich standard errors are unaffected, but only with
  observed information: `fit_sem(information = "expected")` stops for a
  product with an endogenous factor, because its standard errors (the
  sandwich built on them included) are wrong there.
  [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
  also warns once for any product term fitted without
  `se_type = "sandwich"`.
  [`logLik()`](https://rdrr.io/r/stats/logLik.html),
  [`AIC()`](https://rdrr.io/r/stats/AIC.html) and
  [`BIC()`](https://rdrr.io/r/stats/AIC.html) stay defined, but the
  values of a fit with a product are not comparable with those of a fit
  without one (the product column enters the likelihood), so
  `AIC(fit_a, fit_b)`, [`BIC()`](https://rdrr.io/r/stats/AIC.html),
  [`anova()`](https://rdrr.io/r/stats/anova.html) and
  [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
  refuse such a pair.

- [`anova()`](https://rdrr.io/r/stats/anova.html) tests nested fits by
  the likelihood-ratio statistic \\n (F_r - F_f)\\ on the difference in
  model degrees of freedom: `anova(fit_full, fit_restricted)`, or
  several fits, each tested against the one with fewer degrees of
  freedom. It compares fits that were already made and never refits. The
  fits must use the same observed variables and rows, and neither may
  have sampling weights or have failed to converge. Nesting is checked
  by parameter-table inclusion: the restricted fit may free no parameter
  the other leaves out and must have more degrees of freedom. That is
  necessary for nesting, not sufficient; whether two models are nested
  in substance is the analyst's responsibility. A restricted fit with a
  smaller discrepancy than the model it restricts is an error (one fit
  is not at its global optimum). An inequality of the larger model,
  linear or not, counts as kept only when the restricted fit has the
  same constraint in its own parameters, proved and not probed: the same
  text on swapped labels is the reverse constraint, and a changed `:=`
  definition or constant is another constraint (`+ 1` and
  `+ 1.0000000000005` are two constraints; no tolerance), so the pair is
  refused as not nested. The fitter evaluates a constraint in floating
  point, so algebra is not the test. Two nonlinear constraints are the
  same only when they are the same tree after the changes that are exact
  in IEEE arithmetic: constant subtrees folded to the double the fitter
  computes (after a label fixed in the restricted fit is replaced by its
  value), the two operands of one `+` or `*` swapped (`b*a` for `a*b`),
  and a positive constant factor of the whole function dropped
  (`2*(a*b)` for `a*b`, `k` from 2^-50 to 2^50, since the sign of `k*g`
  is the sign of `g`). A grouping is never changed (`(x*y)*z` is not
  `x*(y*z)`), and an algebraic rewrite (`a*a` for `a^2`,
  `2*(a*b) - 0.02` for `a*b - 0.01`) is refused, the safe side. A linear
  inequality is kept when its unnormalized coefficients and constant are
  equal, or equal after an exact power-of-two scale. A label tie in the
  restricted fit changes nothing. A bound whose parameter table does not
  line up with its rows is refused. A path the restricted fit omits is
  fixed at 0, so a bound of the larger fit that excludes 0 is not kept
  (a fixed value or an omitted path is compared to a bound exactly, with
  no slack; a free estimate is inside to the optimizer's 1e-8). When a
  bound or an inequality on a tested parameter is active at the
  restricted fit, the null lies on the boundary of the parameter space,
  the statistic is a mixture of chi-squares, and the function warns that
  the p-value is not valid, as
  [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
  does (a nonlinear inequality is active when its distance to the
  boundary in parameter units, its value over the length of its
  gradient, is below 1e-6, whatever its scale; an active row with no
  usable gradient, flat or non-finite, is flagged whichever parameter is
  tested). A pair is matched when both fits write the inequality the
  same way: `0 < d` in both fits matches through a factor as `d > 0`
  does, while for a defined parameter (`d := a*b`) `d > 0` in one fit
  and `0 < d` in the other is refused as not nested; on a path label
  both spellings are the same bound. Decimal coefficients are mapped
  through a label tie by summing the parsed literals, so no tolerance is
  involved. A bound or inequality that only the restricted fit has, or
  that the larger fit does not hold active (with the same bounds or the
  same rows), counts as tested when it is active at the restricted fit,
  even if the null does not name its parameters (a bound with two ends
  is compared end by end: the lower end in the larger fit and the upper
  end in the restricted fit are different bounds); one held active at
  both fits is treated as not moving the reference distribution, an
  approximation that is not exact even for a Gaussian model (with a
  nuisance bound on the boundary at both fits the exact reference is a
  chi-bar-square mixture whose weights depend on the correlation with
  the tested direction; a half-plane bound in the larger fit and a ray
  in the restricted fit can bind together and give another law). The
  simulated test size of 0.050 to 0.054 holds for the settings checked
  (one nuisance bound, one tested parameter, correlations of -0.2 to
  0.95) and is not a guarantee. One warning per pair names every cause.
  A restricted fit that fixes a parameter at a value equal to a bound of
  the larger fit, which frees it, is on the boundary too, whether or not
  that bound is active at the larger fit (two-level fits as well). The
  p-value is still returned; the logical attribute `attr(x, "p_valid")`
  (named by row, `NA` for the first) is `FALSE` for each such row, so
  code can read the verdict without parsing the warning. It belongs to
  the object [`anova()`](https://rdrr.io/r/stats/anova.html) returns:
  subsetting it with `[` or binding rows drops the attribute. Returns an
  object of class `"anova"` with columns `Df`, `Chisq` (n times the
  discrepancy), `Chisq diff`, `Df diff` and `Pr(>Chisq)`. Name rows by
  naming the arguments after the first. For fits with
  `estimator = "MLR"`, `"MLM"`, `"MLMV"` or `"MLMVS"` it is the plain ML
  chi-square difference test, not a scaled difference test (lavaan's
  `lavTestLRT()` scales the difference for these estimators; medfit does
  not);
  [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
  likewise uses the plain ML likelihood ratios. Such a call raises the
  classed warning `medfit_warning_robust_difference`, once per call, and
  returns the same numbers as without it; fits with `"ML"` or `"MLF"` do
  not raise it. Suppress it with
  `suppressWarnings(expr, classes = "medfit_warning_robust_difference")`.
  `anova(fit_restricted, fit_full)` of sem engine two-level fits
  (`fit_sem(cluster = )`, experimental) tests nesting level by level (a
  shared label counts across levels) and returns the likelihood-ratio
  table when the fits share their observed variables, rows and cluster
  assignment. `Chisq diff` is -2 times the log-likelihood difference,
  and `Chisq` is `NA` because medfit fits no saturated two-level model.
  Fits that fail a check stop with class
  `medfit_error_twolevel_incomparable` (`check = "nesting"` when the
  restricted fit is not nested). To test whether the level-2 variance of
  an outcome is 0, compare a fit with `Y ~~ lower(0)*Y` in the level-2
  block with one that has `Y ~~ 0*Y`. When that is the only difference,
  `Y` predicts nothing at level 2 and has no free residual covariance
  there, neither fit has a constraint row, no other level-2 variance is
  near 0, the other level-2 residuals are not nearly collinear and no
  other bound is active, the p-value uses the 50:50 mixture of
  chi-square(0) and chi-square(1) (Self and Liang, 1987; Stram and Lee,
  1994): half the chi-square(1) tail, and 1 when the estimate is at its
  bound (if the statistic is then above 1e-6, one fit is not at its
  optimum: a warning, and `p_valid = FALSE`; below -1e-6
  [`anova()`](https://rdrr.io/r/stats/anova.html) stops, as for any
  pair). The printed table names this reference and `p_valid` is `TRUE`,
  which means that it is the right large-sample reference; with few
  clusters the test is conservative. Any other level-2 variance that the
  restricted fit fixes at 0, a full fit without the declared bound
  included, puts the null on the boundary of the parameter space
  (`medfit_warning_twolevel_boundary`, `p_valid = FALSE`), as does an
  active bound or inequality that only the restricted fit has; a level-2
  variance below 1% of its implied between plus within variance raises
  `medfit_warning_twolevel_near_boundary` and leaves `p_valid` alone. A
  nonlinear constraint is refused (use
  [`twolevel_equal_indirect()`](https://data-wise.github.io/medfit/dev/reference/twolevel_equal_indirect.md)),
  and so is a two-level fit mixed with a single-level fit
  (`medfit_error_twolevel_unsupported`); use
  [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
  or
  [`twolevel_equal_indirect()`](https://data-wise.github.io/medfit/dev/reference/twolevel_equal_indirect.md)
  for a test on one fit. `AIC(fit_a, fit_b)` and
  [`BIC()`](https://rdrr.io/r/stats/AIC.html) of several sem engine
  two-level fits return a table when the fits share their observed
  variables, rows and cluster assignment (class
  `medfit_error_twolevel_incomparable` otherwise) and refuse a two-level
  fit mixed with a single-level one.

- [`confint()`](https://rdrr.io/r/stats/confint.html) returns Wald
  (normal) intervals for the free parameters and the defined parameters,
  `confint(fit, parm, level = 0.95)`; `parm` takes names or positions. A
  parameter pinned by a constraint or sitting on a bound has a zero
  standard error and a point interval.

- [`tidy()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  returns one row per free parameter, then the moments `fixed_x` fixed
  (a `fixed_x` column, only when something is fixed), then per defined
  parameter: `term` (the name
  [`coef()`](https://rdrr.io/r/stats/coef.html) uses), `op` (the
  operator of its row in the parameter table, `:=` for a defined
  parameter), `estimate`, `std_error`, `statistic` (the z value, `NA`
  when the standard error is zero), `p_value` (two-sided), and with
  `conf_int = TRUE`, or a written `conf_level`, the interval
  [`confint()`](https://rdrr.io/r/stats/confint.html) returns
  (`conf_low`, `conf_high`, at `conf_level`, 0.95 if not written; see
  [tidy_s7_object](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)).
  `type` is `"all"` (default), `"parameters"` or `"defined"`.

- [`glance()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  returns one row: `nobs`, `npar` (free parameters after the equality
  constraints), `df`, `chisq` (n times the minimized discrepancy, the
  test of the model against the saturated one), `p_value` (`NA` when
  `df` is 0), `logLik`, `AIC` and `BIC` (with the means free, as
  [`logLik()`](https://rdrr.io/r/stats/logLik.html) defines them) and
  `fixed_x`, the names the fit holds at their sample moments,
  comma-joined (`""` when none). A fit with `estimator = "MLR"` adds
  `chisq_scaled`, `scaling_factor` and `p_value_scaled` after `p_value`:
  the Yuan-Bentler scaled chi-square; `"MLM"` adds the same three
  columns with the Satorra-Bentler scaled chi-square, and `"MLMV"` adds
  them with the scaled-and-shifted statistic plus a fourth,
  `shift_parameter` (the shift `b` of \\aT + b\\; no other fit has this
  column). `"MLMVS"` adds them with the mean-and-variance adjusted
  (Satterthwaite) statistic plus a fourth, `df_scaled` (its fractional
  degrees of freedom, on which `p_value_scaled` is computed; no other
  fit has this column). `"MLF"` adds nothing: its
  [`glance()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  row equals the ML row. The plain `chisq`, `df` and `p_value` stay in
  every case (see
  [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)).
  A fit with sampling weights has no likelihood, so its `chisq`,
  `p_value`, `logLik`, `AIC` and `BIC` are `NA`. There is no `converged`
  column:
  [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
  returns a fit only for a solution that passed the acceptance gate and
  errors otherwise, so `@converged` is `TRUE` for every `SEMFit` and
  would carry no information.

- [`summary()`](https://rdrr.io/r/base/summary.html) collects the
  estimates, standard errors and z statistics, the defined parameters,
  and the diagnostics: rows dropped, information type, degrees of
  freedom, retries, stationarity, optimum status, active bounds and
  constraints, improper-solution flags and the multiplier sign check.
  The `Information:` line and the `information` element of the summary
  name the information the standard errors use: `observed` or
  `expected`, and `first-order` for `estimator = "MLF"` (`"MLM"`,
  `"MLMV"` and `"MLMVS"` give `expected`). The S7 slot `@information` is
  the information the optimizer's acceptance gate and the refits of
  [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
  and
  [`compare_lr()`](https://data-wise.github.io/medfit/dev/reference/compare_lr.md)
  use, always `"observed"` or `"expected"`: for an MLF fit it stays
  `"observed"`, whatever the standard errors use (`@diagnostics$se_type`
  is `"firstorder"`).

- **Settings that differ from lavaan.**
  [`print()`](https://rdrr.io/r/base/print.html) and
  [`summary()`](https://rdrr.io/r/base/summary.html) take `settings`,
  one of `"auto"`, `"all"` and `"none"`. Its default is
  `getOption("medfit.show_settings")`; when that option is unset the
  default is `"auto"` for both. An invalid option value raises the
  classed warning `medfit_warning_show_settings` once per session and
  the default applies; `settings = NULL` means the default; any other
  value of the argument stops.
  [`summary()`](https://rdrr.io/r/base/summary.html) keeps the choice on
  the object it returns, and printing that summary uses it unless
  `print(summary(fit), settings = )` gives another. A summary made with
  `"none"` holds no table, so printing it with `"auto"` or `"all"`
  raises the classed warning `medfit_warning_no_settings_table` and
  prints without the table; make it again with
  `summary(fit, settings = "all")`. Summaries saved before 0.23.0 print
  without a table by default. Explicitly requesting one gives the same
  warning class.

  - [`summary()`](https://rdrr.io/r/base/summary.html) with `"auto"` or
    `"all"` adds a `Settings:` table with one row for each of eight
    settings: `estimator`, `test statistic`, `std. errors`,
    `information`, `fixed_x`, `mean structure`, `missing data` and
    `logLik basis`. The columns are the setting, the value this fit
    used, the value
    [`lavaan::sem()`](https://rdrr.io/pkg/lavaan/man/sem.html) uses by
    default for the same model, and a note. Every row is listed, whether
    or not it differs. A note reading `no effect on reported numbers`
    marks a difference that cannot change any number the fit prints,
    `adds intercepts only` a saturated mean structure (it adds intercept
    rows and counts them in the free parameters, and changes no
    estimate, standard error, test or likelihood), and `not measured` a
    difference whose effect could not be computed for this fit (never
    named in the line).

  - The line under the table names the settings most likely to change
    results. A differing setting is a candidate only if it can change a
    printed number for this fit: for example, a different `information`
    counts only when the observed and the expected information matrices
    differ at the estimate (a recursive path model has the same standard
    errors under either), a different `mean structure` only when some
    intercept is restricted, and a different `missing data` rule only
    when rows have missing values. The candidates are ranked in two
    tiers. Tier 1, inference: `estimator`, `std. errors`, `information`,
    `test statistic`, `missing data` and `mean structure`. Tier 2, fit
    and likelihood: `fixed_x` and `logLik basis`. The line names every
    candidate of the lowest tier that has one, as
    `Most likely to change results: <setting> (<used> vs <lavaan>)`,
    with one sentence on what a tier changes. Two cases do not follow
    the tier list: `fixed_x` is tier 1 for a fit with missing exogenous
    values under `missing = "fiml"` and for a two-level fit, where
    lavaan's fixed exogenous variables change a between-level standard
    error. When no difference qualifies the line reads
    `Differs from lavaan only in settings that do not change estimates, standard errors, tests or likelihood.`,
    and when nothing differs, `Matches lavaan defaults for this model.`

  - [`print()`](https://rdrr.io/r/base/print.html) with `"auto"` adds
    one line,
    `Differs from lavaan (most likely to change results): ...; see summary() for all settings.`,
    only when a candidate exists; a fit without one prints the text it
    always printed. `"all"` prints the table and the line after the
    status lines, as [`summary()`](https://rdrr.io/r/base/summary.html)
    does. `"none"` prints, for both functions, the text from before the
    table existed, byte for byte.

  - Nothing is computed from lavaan when the text is printed, and no
    model is refitted. The lavaan column is a fixed table, checked
    against `lavaan::lavInspect(fit, "options")` by the package tests
    for lavaan version 0.7-3. Limits: the `information` setting is
    compared with the engine's own observed and expected information
    matrices, with a scale-free criterion, for every single-level fit
    whose expected information the engine allows (a model with a product
    of exogenous variables included). Three cases cannot be compared: a
    model with a product of an endogenous variable (the engine refuses
    expected information there), FIML on complete rows, and an object
    without an engine record. For these the row reads `not measured`, is
    never named in the line, and is not called harmless; the note under
    the table then ends with
    `The effect of <setting> on reported numbers was not measured.` A
    fit with `missing = "fiml"` and missing values counts `information`
    as a candidate; a two-level fit never differs in it. The comparison
    is cached per fit content and runs only when `settings` is not
    `"none"`; `settings = "none"` builds nothing.

  - **A product with an endogenous factor.** lavaan models the product
    column with a free variance and no covariance to the fixed exogenous
    variables, so its log likelihood is not the engine's, which is
    conditional on the product (held fixed) or carries a covariance term
    to it (modeled). For an unweighted fit (a weighted fit has no log
    likelihood) whose product has a regression target among its factors,
    the `logLik basis` row differs from lavaan's and its note reads
    `not comparable`, whatever `fixed_x` is (measured against lavaan on
    the default fit, a `fixed_x` subset that leaves the product modeled,
    `fixed_x = FALSE` and a model with a covariate). The `fixed_x` row
    differs too when the engine holds the product fixed, which lavaan
    does not. An indicator of a latent variable counts only if the model
    also regresses it on something (`i1 ~ x`); an indicator that is only
    a measurement does not, because lavaan keeps that product fixed.
    Like every setting, the rows are named in the line only when no
    tier-1 setting qualifies (a robust estimator or sandwich standard
    errors puts tier 1 first), but the note under the table adds,
    whenever the `logLik basis` row qualifies, that `logLik`, `AIC`,
    `BIC` and likelihood-ratio tests cannot be compared with a lavaan
    fit of the same model: because lavaan models the product instead of
    holding it fixed, or, when the engine models the product too,
    because lavaan has no covariance between the fixed exogenous
    variables and the product column. When the note names the rows (tier
    2), its tier sentence says the estimates are not changed and the
    standard errors are not changed under observed information (the only
    information the engine allows for this model). A model with no
    product, and one whose products have exogenous factors only, has the
    same `logLik` as lavaan with a single outcome; with several outcomes
    in a model with a product the engine fixes the residual covariance
    between outcomes at zero (lavaan frees it), so the values can differ
    slightly, and the settings note does not mention it.

## See also

[`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md),
[SEMFit](https://data-wise.github.io/medfit/dev/reference/SEMFit.md)

## Examples

``` r
# \donttest{
fit <- fit_sem(
  "mediator1 ~ a*treatment\noutcome ~ b*mediator1 + treatment\nab := a*b",
  data = mediation_demo, fixed_x = FALSE, meanstructure = NULL
)
coef(fit)
#>                    a                    b    outcome~treatment 
#>           0.45599612           0.71342873           0.04057666 
#> mediator1~~mediator1     outcome~~outcome treatment~~treatment 
#>           1.15847022           1.18044624           0.24999375 
vcov(fit)[c("a", "b"), c("a", "b")]
#>               a             b
#> a  1.158499e-02 -3.349652e-14
#> b -3.349652e-14  2.547425e-03
nobs(fit)
#> [1] 400
summary(fit)
#> Summary of SEMFit
#> =================
#> 
#> Observations: 400
#> Degrees of freedom: 0
#> Information: observed
#> Standard errors: model-based
#> Converged: Yes
#> 
#> Settings:
#>   setting        used                lavaan default      note
#>   estimator      ML                  ML                  -
#>   test statistic standard            standard            -
#>   std. errors    model-based         model-based         -
#>   information    observed            expected            no effect on reported
#>                                                          numbers
#>   fixed_x        none                treatment           fixed set differs
#>   mean structure no                  no                  -
#>   missing data   listwise            listwise            -
#>   logLik basis   all variables       conditional on t... not comparable
#> 
#> Most likely to change results: fixed_x (none vs treatment); logLik basis (all
#> variables vs conditional on treatment). logLik, df, AIC and BIC are on a
#> different basis from a default lavaan fit; paths and standard errors are not
#> changed by these settings.
#> 
#> Parameters:
#>                    name    est     se       z      p
#>                       a 0.4560 0.1076  4.2366 <1e-04
#>                       b 0.7134 0.0505 14.1351 <1e-04
#>     outcome ~ treatment 0.0406 0.1111  0.3654  0.715
#>  mediator1 ~~ mediator1 1.1585 0.0819 14.1421 <1e-04
#>      outcome ~~ outcome 1.1804 0.0835 14.1421 <1e-04
#>  treatment ~~ treatment 0.2500 0.0177 14.1421 <1e-04
#> 
#> Defined parameters:
#>  name expr    est     se
#>    ab  a*b 0.3253 0.0802
#> 
#> Diagnostics:
#>   Optimizer status: 4; stationarity 1.22e-08; retries 0
#>   Active bounds: none
#>   Active constraints: none
#>   Improper solution: no
#>   Multiplier sign check: ok
generics::tidy(fit, conf_int = TRUE)
#> # A tibble: 7 × 8
#>   term            op    estimate std_error statistic  p_value conf_low conf_high
#>   <chr>           <chr>    <dbl>     <dbl>     <dbl>    <dbl>    <dbl>     <dbl>
#> 1 a               ~       0.456     0.108      4.24  2.27e- 5    0.245     0.667
#> 2 b               ~       0.713     0.0505    14.1   2.31e-45    0.615     0.812
#> 3 outcome~treatm… ~       0.0406    0.111      0.365 7.15e- 1   -0.177     0.258
#> 4 mediator1~~med… ~~      1.16      0.0819    14.1   2.09e-45    0.998     1.32 
#> 5 outcome~~outco… ~~      1.18      0.0835    14.1   2.09e-45    1.02      1.34 
#> 6 treatment~~tre… ~~      0.250     0.0177    14.1   2.09e-45    0.215     0.285
#> 7 ab              :=      0.325     0.0802     4.06  4.95e- 5    0.168     0.482
generics::glance(fit)
#> # A tibble: 1 × 9
#>    nobs  npar    df chisq p_value logLik   AIC   BIC fixed_x
#>   <int> <int> <dbl> <dbl>   <dbl>  <dbl> <dbl> <dbl> <chr>  
#> 1   400     6     0     0      NA -1488. 2994. 3030. ""     

# a likelihood-ratio test of b = 0 against the fitted model
fit0 <- fit_sem(paste0(fit@model, "\nb == 0"), data = mediation_demo,
  fixed_x = FALSE, meanstructure = NULL)
anova(fit, fit0)
#> Likelihood-ratio (chi-square difference) test for SEMFit models
#> 
#> n = 400; Chisq is n times the minimized discrepancy
#> 
#>      Df  Chisq Chisq diff Df diff Pr(>Chisq)    
#> fit   0   0.00                                  
#> fit0  1 162.05     162.05       1  < 2.2e-16 ***
#> ---
#> Signif. codes:  0 ‘***’ 0.001 ‘**’ 0.01 ‘*’ 0.05 ‘.’ 0.1 ‘ ’ 1
# }
```
