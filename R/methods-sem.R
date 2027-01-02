# Methods for SEMFit: coef, vcov, nobs, logLik, print and summary.
#
# `logLik()` is the multivariate normal log likelihood at the estimates with the
# means free (saturated), the quantity lavaan reports for a fixed.x = FALSE model.
# Everything here reads the fitted object; nothing refits.

#' Methods for SEMFit objects
#'
#' @description
#' Accessors and display for a [SEMFit] returned by [fit_sem()].
#'
#' @details
#' These are S7 methods for the base generics, so there is no separate usage
#' section; each takes the [SEMFit] object as its first argument (`object`, or
#' `x` for `print()`) and ignores further arguments in `...`, except that
#' `print()` and `summary()` also take `settings` (see the last bullet).
#'
#' * `coef()` returns the free-parameter estimates, named as lavaan names its
#'   coefficients: the label when the row has one, else `lhs op rhs` without
#'   spaces (`"M~X"`, `"X~~X"`, `"eta=~m2"`). `vcov()`, `tidy()` and the
#'   accessors `extract_mediation()` reads use the same names.
#' * `vcov()` returns their covariance, projected onto the active constraints
#'   and bounds; rows for a pinned parameter are zero.
#' * `nobs()` returns rows used after listwise deletion by default; for bounded
#'   FIML it counts rows with any observed model variable.
#' * For listwise fits, `logLik()` returns the log likelihood with the means free; its `df`
#'   attribute counts the free parameters plus one mean per observed variable
#'   that is not fixed. With `fixed_x` it is conditional on the fixed variables
#'   (lavaan's value), so `AIC()` and `BIC()` of fits with different fixed sets
#'   or data stop instead of ranking them; the same holds for `anova()` and
#'   [mbco_sem()]. A `fixed_x` fit also lists its fixed moments after the free
#'   parameters in `tidy()` (`fixed_x` column `TRUE`, no standard error) and in
#'   `summary()`; `coef()` and `vcov()` leave them out. `print()` and `summary()`
#'   say what the log likelihood is conditional on. The `"logLik"` object also
#'   carries the likelihood kind and data set it came from (an advisory `medfit_basis`
#'   attribute: whether the fit is two-level, its `fixed_x` set, its row count and its cluster
#'   assignment), of which medfit's own `AIC()` and `BIC()` read the two-level flag and the
#'   `fixed_x` set; its value, `df` and `nobs` are unchanged. A `logLik()` that has lost the
#'   attribute (after `unclass()` or arithmetic on it) is not checked.
#' * **Comparisons built on `logLik()` and `nobs()`.** medfit's own `anova()`,
#'   and `AIC()` and `BIC()` of several fits, apply the comparability checks
#'   that exist for them. `AIC()`, `BIC()` and `anova()` of two or more sem engine two-level fits
#'   (`fit_sem(cluster = )`, experimental) return a result only when the fits have
#'   the same observed variables at each level, the same rows in the same order
#'   and the same cluster assignment; otherwise they stop with class
#'   `medfit_error_twolevel_incomparable` (a child of
#'   `medfit_error_twolevel_unsupported`), whose `check` field names the failed
#'   check (`"observed"`, `"rows"`, `"data"`, `"partition"`; also, defensively,
#'   `"estimator"`, `"weights"` and `"admissibility"`; for `anova()` also
#'   `"nesting"`, a restricted fit that is not nested in the full one level by
#'   level, and `"df"`, equal degrees of freedom). A two-level fit mixed with
#'   a single-level fit, another class or the `logLik()` of another fit is refused
#'   with class `medfit_error_twolevel_unsupported`. A function from another
#'   package that builds a likelihood-ratio test or an information-criterion
#'   table from `logLik()` and `nobs()` of each fit runs none of medfit's
#'   checks and can return a number for fits on different rows or cluster
#'   partitions, or for non-nested fits. medfit's own `AIC()` and
#'   `BIC()` also check a `logLik()` passed beside a fit
#'   (`AIC(fit, logLik(other_fit))`), and refuse two things: the `logLik()` of a
#'   native two-level fit, and one whose `fixed_x` set differs from the fits'.
#'   Nothing else about that `logLik()` is compared. Among the cases that stay
#'   unchecked are a `logLik()` with a different row count, one from a fit with
#'   different observed variables (a product column included), and one from a
#'   bounded FIML fit against listwise fits of the same rows;
#'   `AIC(logLik(a), logLik(b))`, which base R answers with one number for the
#'   first, never reaching medfit; a first argument that is not a `SEMFit`; a
#'   function from another package that reads `logLik()` and `nobs()`, which
#'   ignores the attribute; a `logLik()` that has lost the attribute; and an object whose own
#'   `logLik()` method returns the `logLik()` of another fit (a user-defined wrapper class), because
#'   medfit reads the attribute from the argument itself. For a two-level fit, test
#'   with [mbco_sem()] or [twolevel_equal_indirect()], which refit on the fit's
#'   own data and clusters.
#' * **Bounded FIML.** Raw total Gaussian `logLik()` includes constants; its `df`
#'   attribute counts the free parameters (8 or 9 for three variables; 13 or 14 with one
#'   covariate; 19 or 20 with two; for two mediators see [fit_sem()]). AIC/BIC use
#'   retained N.
#'   `f` and model-test `df` are unavailable: no saturated missing-data reference
#'   fit is performed. SEMFit `glance()` retains likelihood/IC fields with unavailable
#'   model tests and a reason. Extracted-object `glance()` is instead deferred.
#'   Normal parameter intervals, extraction and unstandardized path/effect
#'   summaries are supported; bootstrap, profiles, MBCO and fit tests refuse.
#'   See [fit_sem()] for settings, provenance and dispatch boundaries.
#' * **Model test with a product term.** The global chi-square is not valid when
#'   a factor of a product term (`x:m`) is itself a regression target, because
#'   the model then treats the product as exogenous although it is a function of
#'   `m`; nor when the variances and covariances of the exogenous variables
#'   (every product included) are restricted (fixed, labeled, bounded, or left
#'   out because a `~~` statement names one of them; a `fixed_x` moment is not a
#'   restriction). `fit_sem()` then warns once, `glance()` reports `chisq`, `df`
#'   and `p_value` as `NA` (with the reason in `attr(, "note")`), `summary()`
#'   prints the reason, and `anova()` and [mbco_sem()] stop naming the product.
#'   The coefficients equal equation-wise least squares and the sandwich
#'   standard errors are unaffected, but only with observed information:
#'   `fit_sem(information = "expected")` stops for a product with an endogenous
#'   factor, because its standard errors (the sandwich built on them included)
#'   are wrong there. `fit_sem()` also warns once for any product term fitted
#'   without `se_type = "sandwich"`. `logLik()`, `AIC()` and `BIC()` stay
#'   defined, but the values of a fit with a product are not comparable with
#'   those of a fit without one (the product column enters the likelihood), so
#'   `AIC(fit_a, fit_b)`, `BIC()`, `anova()` and [mbco_sem()] refuse such a
#'   pair.
#' * `anova()` tests nested fits by the likelihood-ratio statistic
#'   \eqn{n (F_r - F_f)}{n * (F_r - F_f)} on the difference in model degrees
#'   of freedom: `anova(fit_full, fit_restricted)`, or several fits, each tested
#'   against the one with fewer degrees of freedom. It compares fits that were
#'   already made and never refits. The fits must use the same observed
#'   variables and rows, and neither may have sampling weights or have failed to
#'   converge. Nesting is checked by parameter-table inclusion: the restricted
#'   fit may free no parameter the other leaves out and must have more degrees
#'   of freedom. That is necessary for nesting, not sufficient; whether two
#'   models are nested in substance is the analyst's responsibility. A
#'   restricted fit with a smaller discrepancy than the model it restricts is an
#'   error (one fit is not at its global optimum). An inequality of the larger
#'   model, linear or not, counts as kept only when the restricted fit has the
#'   same constraint in its own parameters, proved and not probed: the same
#'   text on swapped labels is the reverse constraint, and a changed `:=`
#'   definition or constant is another constraint (`+ 1` and
#'   `+ 1.0000000000005` are two constraints; no tolerance), so the pair is
#'   refused as not nested. The fitter evaluates a constraint in floating
#'   point, so algebra is not the test. Two nonlinear constraints are the same
#'   only when they are the same tree after the changes that are exact in
#'   IEEE arithmetic: constant subtrees folded to the double the fitter
#'   computes (after a label fixed in the restricted fit is replaced by its
#'   value), the two operands of one `+` or `*` swapped (`b*a` for `a*b`),
#'   and a positive constant factor of the whole function dropped (`2*(a*b)`
#'   for `a*b`, `k` from 2^-50 to 2^50, since the sign of `k*g` is the sign of
#'   `g`). A grouping is never changed (`(x*y)*z` is not `x*(y*z)`), and an
#'   algebraic rewrite (`a*a` for `a^2`, `2*(a*b) - 0.02` for `a*b - 0.01`) is
#'   refused, the safe side. A linear inequality is kept when its unnormalized
#'   coefficients and constant are equal, or equal after an exact
#'   power-of-two scale. A label tie in the restricted fit changes nothing.
#'   A bound whose parameter table does not line up with its rows is refused. A
#'   path the restricted fit omits is fixed at 0, so a bound of the larger fit that excludes 0 is not kept (a
#'   fixed value or an omitted path is compared to a bound exactly, with no
#'   slack; a free estimate is inside to the optimizer's 1e-8). When a bound or an
#'   inequality on a tested parameter is active at the restricted fit, the null
#'   lies on the boundary of the parameter space, the statistic is a mixture of
#'   chi-squares, and the function warns that the p-value is not valid, as
#'   [mbco_sem()] does (a nonlinear inequality is active when its distance to
#'   the boundary in parameter units, its value over the length of its gradient,
#'   is below 1e-6, whatever its scale; an active row with no usable gradient,
#'   flat or non-finite, is flagged whichever parameter is tested). A pair is matched
#'   when both fits write the inequality the same way: `0 < d` in both fits
#'   matches through a factor as `d > 0` does, while for a defined parameter
#'   (`d := a*b`) `d > 0` in one fit and `0 < d` in the other is refused as not
#'   nested; on a path label both spellings are the same bound. Decimal coefficients are mapped
#'   through a label tie by summing the parsed literals, so no tolerance is
#'   involved. A bound or inequality that only the restricted fit has,
#'   or that the larger fit does not hold active (with the same bounds or the
#'   same rows), counts as tested when it is active at the restricted fit, even
#'   if the null does not name its parameters (a bound with two ends is compared end
#'   by end: the lower end in the larger fit and the upper end in the restricted fit
#'   are different bounds); one held active at both fits
#'   is treated as not moving the reference distribution, an approximation
#'   that is not exact even for a Gaussian model (with a nuisance bound on the
#'   boundary at both fits the exact reference is a chi-bar-square mixture
#'   whose weights depend on the correlation with the tested direction; a
#'   half-plane bound in the larger fit and a ray in the restricted fit can
#'   bind together and give another law). The simulated test size of 0.050 to
#'   0.054 holds for the settings checked (one nuisance bound, one tested
#'   parameter, correlations of -0.2 to 0.95) and is not a guarantee. One warning
#'   per pair names every cause. A restricted fit that fixes a parameter at a value equal to a
#'   bound of the larger fit, which frees it, is on the boundary too, whether
#'   or not that bound is active at the larger fit (two-level fits as well).
#'   The p-value is still returned; the logical attribute
#'   `attr(x, "p_valid")` (named by row, `NA` for the first) is `FALSE` for each
#'   such row, so code can read the verdict without parsing the warning. It
#'   belongs to the object `anova()` returns: subsetting it with `[` or binding
#'   rows drops the attribute. Returns
#'   an object of class `"anova"` with columns `Df`,
#'   `Chisq` (n times the discrepancy), `Chisq diff`, `Df diff` and
#'   `Pr(>Chisq)`. Name rows by naming the arguments after the first. For fits
#'   with `estimator = "MLR"`, `"MLM"`, `"MLMV"` or `"MLMVS"` it is the plain ML
#'   chi-square difference test, not a scaled difference test (lavaan's `lavTestLRT()` scales the difference
#'   for these estimators; medfit does not); [mbco_sem()] likewise uses the plain ML likelihood ratios. Such a
#'   call raises the classed warning `medfit_warning_robust_difference`, once per call, and returns the same
#'   numbers as without it; fits with `"ML"` or `"MLF"` do not raise it. Suppress it with
#'   `suppressWarnings(expr, classes = "medfit_warning_robust_difference")`. `anova(fit_restricted, fit_full)` of
#'   sem engine two-level fits (`fit_sem(cluster = )`, experimental) tests nesting level by level (a shared label counts
#'   across levels) and returns the likelihood-ratio table when the fits share their observed variables, rows and
#'   cluster assignment. `Chisq diff` is -2 times the log-likelihood difference, and `Chisq` is `NA` because medfit
#'   fits no saturated two-level model. Fits that fail a check stop with class `medfit_error_twolevel_incomparable`
#'   (`check = "nesting"` when the restricted fit is not nested). To test whether the level-2 variance of an outcome
#'   is 0, compare a fit with `Y ~~ lower(0)*Y` in the level-2 block with one that has `Y ~~ 0*Y`. When that is the
#'   only difference, `Y` predicts nothing at level 2 and has no free residual covariance there, neither fit has a
#'   constraint row, no other level-2 variance is near 0, the other level-2 residuals are not nearly collinear and no
#'   other bound is active, the p-value uses the 50:50 mixture of chi-square(0) and chi-square(1) (Self and Liang,
#'   1987; Stram and Lee, 1994): half the chi-square(1) tail, and 1 when the estimate is at its bound (if the
#'   statistic is then above 1e-6, one fit is not at its optimum: a warning, and `p_valid = FALSE`; below -1e-6
#'   `anova()` stops, as for any pair). The printed table names this reference and `p_valid` is `TRUE`, which means
#'   that it is the right large-sample reference; with few clusters the test is conservative. Any other level-2
#'   variance that the restricted fit fixes at 0, a full fit without the declared bound included, puts the null on the
#'   boundary of the parameter space (`medfit_warning_twolevel_boundary`, `p_valid = FALSE`), as does an active bound
#'   or
#'   inequality that only the restricted fit has; a level-2 variance below 1% of its implied between plus within
#'   variance raises `medfit_warning_twolevel_near_boundary` and leaves `p_valid` alone. A nonlinear constraint is
#'   refused (use [twolevel_equal_indirect()]), and so is a two-level fit mixed with a single-level fit
#'   (`medfit_error_twolevel_unsupported`); use [mbco_sem()] or [twolevel_equal_indirect()] for a test on one fit.
#'   `AIC(fit_a, fit_b)` and `BIC()` of several
#'   sem engine two-level fits return a table when the fits share their observed variables, rows and cluster assignment
#'   (class `medfit_error_twolevel_incomparable` otherwise) and refuse a two-level fit mixed with a single-level one.
#' * `confint()` returns Wald (normal) intervals for the free parameters and
#'   the defined parameters, `confint(fit, parm, level = 0.95)`; `parm` takes
#'   names or positions. A parameter pinned by a constraint or sitting on a
#'   bound has a zero standard error and a point interval.
#' * `tidy()` returns one row per free parameter, then the moments `fixed_x` fixed (a `fixed_x`
#'   column, only when something is fixed), then per defined parameter:
#'   `term` (the name `coef()` uses), `op` (the operator of its row in the
#'   parameter table, `:=` for a defined parameter), `estimate`, `std_error`,
#'   `statistic` (the z value, `NA` when the standard error is zero),
#'   `p_value` (two-sided), and with `conf_int = TRUE`, or a written
#'   `conf_level`, the interval `confint()` returns (`conf_low`, `conf_high`, at
#'   `conf_level`, 0.95 if not written; see [tidy_s7_object]). `type`
#'   is `"all"` (default), `"parameters"` or `"defined"`.
#' * `glance()` returns one row: `nobs`, `npar` (free parameters after the
#'   equality constraints), `df`, `chisq` (n times the minimized discrepancy,
#'   the test of the model against the saturated one), `p_value` (`NA` when
#'   `df` is 0), `logLik`, `AIC` and `BIC` (with the means free, as `logLik()`
#'   defines them) and `fixed_x`, the names the fit holds at their sample moments,
#'   comma-joined (`""` when none). A fit with `estimator = "MLR"` adds `chisq_scaled`, `scaling_factor` and
#'   `p_value_scaled` after `p_value`: the Yuan-Bentler scaled chi-square; `"MLM"` adds the same three columns with
#'   the Satorra-Bentler scaled chi-square, and `"MLMV"` adds them with the scaled-and-shifted statistic plus a fourth,
#'   `shift_parameter` (the shift `b` of \eqn{aT + b}{a T + b}; no other fit has this column). `"MLMVS"` adds them
#'   with the mean-and-variance adjusted (Satterthwaite) statistic plus a fourth, `df_scaled` (its fractional degrees
#'   of freedom, on which `p_value_scaled` is computed; no other fit has this column). `"MLF"` adds nothing: its
#'   `glance()` row equals the ML row. The plain `chisq`, `df` and `p_value` stay in every case (see
#'   [fit_sem()]).
#'   A fit with sampling weights has no likelihood, so its
#'   `chisq`, `p_value`, `logLik`, `AIC` and `BIC` are `NA`. There is no
#'   `converged` column: `fit_sem()` returns a fit only for a solution that
#'   passed the acceptance gate and errors otherwise, so `@converged` is `TRUE`
#'   for every `SEMFit` and would carry no information.
#' * `summary()` collects the estimates, standard errors and z statistics, the
#'   defined parameters, and the diagnostics: rows dropped, information type,
#'   degrees of freedom, retries, stationarity, optimum status, active bounds and constraints,
#'   improper-solution flags and the multiplier sign check. The `Information:` line
#'   and the `information` element of the summary name the information the standard errors use: `observed` or
#'   `expected`, and `first-order` for `estimator = "MLF"` (`"MLM"`, `"MLMV"` and `"MLMVS"` give `expected`). The S7
#'   slot `@information` is the information the optimizer's acceptance gate and the refits of `mbco_sem()` and
#'   `compare_lr()` use, always `"observed"` or `"expected"`: for an MLF fit it stays `"observed"`, whatever the
#'   standard errors use (`@diagnostics$se_type` is `"firstorder"`).
#' * **Settings that differ from lavaan.** `print()` and `summary()` take `settings`, one of `"auto"`, `"all"` and
#'   `"none"`. Its default is `getOption("medfit.show_settings")`; when that option is unset the default is `"auto"` for
#'   both. An invalid option value raises the classed warning `medfit_warning_show_settings` once per session and
#'   the default applies; `settings = NULL` means the default; any other value of the argument stops. `summary()`
#'   keeps the choice on the object it returns, and printing that summary uses it unless
#'   `print(summary(fit), settings = )` gives another. A summary made with `"none"` holds no table, so printing it with
#'   `"auto"` or `"all"` raises the classed warning `medfit_warning_no_settings_table` and prints without the table;
#'   make it again with `summary(fit, settings = "all")`. Summaries saved before 0.23.0 print without
#'   a table by default. Explicitly requesting one gives the same warning class.
#'   * `summary()` with `"auto"` or `"all"` adds a `Settings:` table with one row for each of eight settings:
#'     `estimator`, `test statistic`, `std. errors`, `information`, `fixed_x`, `mean structure`, `missing data` and
#'     `logLik basis`. The columns are the setting, the value this fit used, the value `lavaan::sem()` uses by default
#'     for the same model, and a note. Every row is listed, whether or not it differs. A note reading
#'     `no effect on reported numbers` marks a difference that cannot change any number the fit prints, `adds
#'     intercepts only` a saturated mean structure (it adds intercept rows and counts them in the free parameters, and
#'     changes no estimate, standard error, test or likelihood), and `not measured` a difference whose effect could not
#'     be computed for this fit (never named in the line).
#'   * The line under the table names the settings most likely to change results. A differing setting is a
#'     candidate only if it can change a printed number for this fit: for example, a different `information` counts
#'     only when the observed and the expected information matrices differ at the estimate (a recursive path model
#'     has the same standard errors under either), a different `mean structure` only when some intercept is
#'     restricted, and a different `missing data` rule only when rows have missing values. The candidates are
#'     ranked in two tiers. Tier 1, inference: `estimator`, `std. errors`, `information`, `test statistic`,
#'     `missing data` and `mean structure`. Tier 2, fit and likelihood: `fixed_x` and `logLik basis`. The line
#'     names every candidate of the lowest tier that has one, as `Most likely to change results: <setting>
#'     (<used> vs <lavaan>)`, with one sentence on what a tier changes. Two cases do not follow the tier list:
#'     `fixed_x` is tier 1 for a fit with missing exogenous values under `missing = "fiml"` and for a two-level fit,
#'     where lavaan's fixed exogenous variables change a between-level standard error. When no difference
#'     qualifies the line reads `Differs from lavaan only in settings that do not change estimates, standard errors,
#'     tests or likelihood.`, and when
#'     nothing differs, `Matches lavaan defaults for this model.`
#'   * `print()` with `"auto"` adds one line, `Differs from lavaan (most likely to change results): ...; see summary()
#'     for all settings.`, only when a candidate exists; a fit without one prints the text it always printed.
#'     `"all"` prints the table and the line after the status lines, as `summary()` does. `"none"` prints, for
#'     both functions, the text from before the table existed, byte for byte.
#'   * Nothing is computed from lavaan when the text is printed, and no model is refitted. The lavaan column is a
#'     fixed table, checked against `lavaan::lavInspect(fit, "options")` by the package tests for lavaan version 0.7-3.
#'     Limits: the `information` setting is compared with the engine's own observed and expected information
#'     matrices, with a scale-free criterion, for every single-level fit whose expected information the engine allows
#'     (a model with a product of exogenous variables included). Three cases cannot be compared: a model with a product
#'     of an endogenous variable (the engine refuses expected information there), FIML on complete rows, and an object
#'     without an engine record. For these the row reads `not measured`, is never named in the line, and is not
#'     called harmless; the note under the table then ends with `The effect of <setting> on reported numbers was not
#'     measured.` A fit with `missing = "fiml"` and missing values counts `information` as a candidate; a two-level
#'     fit never differs in it. The comparison is cached per fit content and runs only when `settings` is not
#'     `"none"`; `settings = "none"` builds nothing.
#'   * **A product with an endogenous factor.** lavaan models the product column with a free variance and no covariance
#'     to the fixed exogenous variables, so its log likelihood is not the engine's, which is conditional on the product
#'     (held fixed) or carries a covariance term to it (modeled). For an unweighted fit (a weighted fit has no log
#'     likelihood) whose product has a regression target among its factors, the `logLik basis` row differs from
#'     lavaan's and its note reads `not comparable`, whatever `fixed_x` is (measured against lavaan on the default
#'     fit, a `fixed_x` subset that leaves the product modeled, `fixed_x = FALSE` and a model with a covariate). The
#'     `fixed_x` row differs too when the engine holds the product fixed, which lavaan does not. An indicator of a
#'     latent variable counts only if the model also regresses it on something (`i1 ~ x`); an indicator that is only a
#'     measurement does not, because lavaan keeps that product fixed. Like every setting, the rows are named in the
#'     line only when no tier-1 setting qualifies (a robust estimator or sandwich standard errors puts tier 1 first),
#'     but the note under the table adds, whenever the `logLik basis` row qualifies, that `logLik`, `AIC`, `BIC` and
#'     likelihood-ratio tests cannot be compared with a lavaan fit of the same model: because lavaan models the
#'     product instead of holding it fixed, or, when the engine models the product too, because lavaan has no
#'     covariance between the fixed exogenous variables and the product column. When the note names the rows (tier
#'     2), its tier sentence says the estimates are not changed and the standard errors are not changed under
#'     observed information (the only information the engine allows for this model). A model with no product, and
#'     one whose products have exogenous factors only, has the same `logLik` as lavaan with a single outcome; with
#'     several outcomes in a model with a product the engine fixes the residual covariance between outcomes at zero
#'     (lavaan frees it), so the values can differ slightly, and the settings note does not mention it.
#'
#' @return `coef()` a named numeric vector; `vcov()` a matrix; `nobs()` an
#'   integer; `logLik()` an object of class `"logLik"`; `summary()` an object of
#'   class `"summary_SEMFit"`; `print()` invisibly returns its argument.
#' @examples
#' \donttest{
#' fit <- fit_sem(
#'   "mediator1 ~ a*treatment\noutcome ~ b*mediator1 + treatment\nab := a*b",
#'   data = mediation_demo, fixed_x = FALSE, meanstructure = NULL
#' )
#' coef(fit)
#' vcov(fit)[c("a", "b"), c("a", "b")]
#' nobs(fit)
#' summary(fit)
#' generics::tidy(fit, conf_int = TRUE)
#' generics::glance(fit)
#'
#' # a likelihood-ratio test of b = 0 against the fitted model
#' fit0 <- fit_sem(paste0(fit@model, "\nb == 0"), data = mediation_demo,
#'   fixed_x = FALSE, meanstructure = NULL)
#' anova(fit, fit0)
#' }
#'
#' @name SEMFit-methods
#' @seealso [fit_sem()], [SEMFit]
NULL

S7::method(coef, SEMFit) <- function(object, ...) {
  if (.sem_fiml_is(object)) .sem_fiml_require(object)
  object@theta
}

S7::method(vcov, SEMFit) <- function(object, ...) {
  if (.sem_fiml_is(object)) .sem_fiml_require(object)
  object@vcov
}

S7::method(nobs, SEMFit) <- function(object, ...) {
  if (.sem_fiml_is(object)) .sem_fiml_require(object)
  object@n_obs
}

# -2 log L = n * (F + log|S| + p + p log(2 pi)), with S the ML covariance and F the minimized discrepancy.
# A covariance-only fit leaves the means saturated, so its parameter count adds the p means; a mean-structure
# fit already has its free intercepts in `theta`, and fixed ones are not parameters.
S7::method(logLik, SEMFit) <- function(object, ...) { # nolint: object_name_linter.
  if (.sem_fiml_is(object)) {
    .sem_fiml_require(object)
    l <- object@internals$likelihood
    return(.sem_loglik_basis(structure(-l$nll, df = l$k, nobs = l$n_obs, class = "logLik"), object))
  }
  if (!is.null(object@internals$weights)) {
    stop("logLik() is not defined for a fit with sampling weights: the weighted likelihood is a pseudo likelihood",
         call. = FALSE)
  }
  ram <- object@internals$ram
  if (isTRUE(ram$twolevel)) {
    # the two-level objective is f = -2 log L / N itself (`.sem_eval_ml2()`), with the means in theta
    return(.sem_loglik_basis(structure(-0.5 * object@n_obs * object@f, df = .sem_n_free(object),
                                       nobs = object@n_obs, class = "logLik"), object))
  }
  smp <- .sem_sample(object@data, ram)
  ll <- -0.5 * smp$n * (object@f + smp$logdet + smp$p + smp$p * log(2 * pi))
  # With `fixed_x` the likelihood is conditional on the fixed block: drop that block's marginal normal term, which
  # is evaluated at its fixed (sample) moments and does not depend on the model (lavaan's fixed.x = TRUE value).
  fx <- object@internals$fixed_x
  if (length(fx)) {
    k <- length(fx)
    sx <- smp$s[match(fx, ram$obs), match(fx, ram$obs), drop = FALSE]
    ll <- ll + 0.5 * smp$n * (as.numeric(determinant(sx, logarithm = TRUE)$modulus) + k + k * log(2 * pi))
  }
  .sem_loglik_basis(structure(ll, df = .sem_loglik_df(object, smp$p), nobs = smp$n, class = "logLik"), object)
}

# What a logLik value is a likelihood of, kept on the object as `medfit_basis` (#670): AIC() and BIC() read it when a
# logLik is passed beside a SEMFit (`.sem_ic_table()`). It holds the data and the likelihood kind only, never the
# estimator or `se_type` (an ML and a robust fit of the same data have identical logLik()). `partition` stores the
# cluster codes themselves, not the ledger `sample_hash`, which does not separate two partitions of the same rows.
# A reader that ignores the attribute (another package's AIC() on a bare logLik) is not protected.
.sem_loglik_basis <- function(ll, object) {
  tl <- isTRUE(object@internals$ram$twolevel)
  ids <- if (tl) object@internals$cluster_ids
  attr(ll, "medfit_basis") <- list(
    twolevel = tl, fixed_x = .sem_fixed_signature(object), n_obs = attr(ll, "nobs"),
    partition = if (tl && !is.null(ids)) .sem_cluster_codes(ids)
  )
  ll
}

# Parameter count behind AIC and BIC (see logLik above). Without a mean structure the means of the variables that
# are not fixed are saturated parameters; a fixed variable's mean is fixed, so it adds none.
.sem_loglik_df <- function(object, p) {
  .sem_n_free(object) + (p - length(object@internals$fixed_x)) * !isTRUE(object@internals$ram$has_mean)
}

# Rows of a parameter table that `fixed_x` fixed; a table built without the flag column (a hand-built fit) has none.
.sem_fixed_rows <- function(tab) {
  if ("fixed_x" %in% names(tab)) tab$fixed_x %in% TRUE else rep(FALSE, nrow(tab))
}

# One line for print() and summary(): what the likelihood is conditional on, or NULL when nothing is fixed.
.sem_fixed_x_note <- function(fixed_x) {
  if (length(fixed_x)) paste0("logLik is conditional on: ", paste(fixed_x, collapse = ", ")) else NULL
}

# Effective number of free parameters: the parameter vector minus what the explicit equalities remove.
# A fit stored before that rank was recorded counts every element of `theta`.
.sem_n_free <- function(object) {
  length(object@theta) - (object@internals$eq_rank %||% 0L)
}

# Row names for the parameter table: the label when there is one, otherwise `lhs op rhs`.
.sem_row_names <- function(tab) {
  ifelse(!is.na(tab$label) & nzchar(tab$label), tab$label, trimws(paste(tab$lhs, tab$op, tab$rhs)))
}

S7::method(print, SEMFit) <- function(x, ..., settings = .sem_settings_choices) {
  mode <- .sem_settings_mode(settings, "print")
  .sem_validate_fit_search(x)
  cat("SEMFit (native maximum likelihood)\n")
  if (.sem_fiml_is(x)) {
    .sem_fiml_require(x)
    cat("  FIML, random X; retained partial rows (only all-empty rows dropped)\n")
  }
  cat("==================================\n\n")
  cat(sprintf("  Observations:  %d", x@n_obs))
  if (x@n_dropped > 0L) cat(sprintf(" (%d dropped for missing values)", x@n_dropped))
  cat("\n")
  cat(sprintf("  Parameters:    %d free, %s df\n", .sem_n_free(x), format(x@df)))
  cat(sprintf("  Information:   %s\n", .sem_information_label(x@information, x@diagnostics$se_type)))
  if (!is.null(x@diagnostics$se_type)) {
    se_label <- .sem_se_label(x@diagnostics$se_type, .sem_n_clusters(x))
    cat(sprintf("  Std. errors:   %s%s\n", se_label, if (!is.null(x@internals$weights)) ", sampling weights" else ""))
  }
  cat(sprintf("  Converged:     %s\n", ifelse(x@converged, "Yes", "No")))
  evidence <- x@internals$search_evidence
  if (!is.null(evidence)) {
    cat(sprintf("  Search:        %s (branch coverage, not global optimality)\n", evidence$coverage))
  }
  reason <- .sem_modeltest_reason(x)
  if (!is.null(reason)) cat(sprintf("  Note:          %s\n", .sem_modeltest_note(reason)))
  note <- .sem_fixed_x_note(x@internals$fixed_x)
  if (!is.null(note)) cat(sprintf("  %s\n", note))
  act <- c(x@diagnostics$active_bounds, x@diagnostics$active_constraints)
  if (length(act)) cat(sprintf("  Active:        %s\n", paste(act, collapse = ", ")))
  if (length(x@diagnostics$improper)) {
    cat(sprintf("  Improper:      %s\n", paste(x@diagnostics$improper, collapse = "; ")))
  }
  if (mode == "auto") {
    line <- .sem_settings_print_line(.sem_settings_table(x))
    if (length(line)) cat(paste0(line, "\n"), sep = "")
  } else if (mode == "all") {
    cat("\n", paste(.sem_settings_block(.sem_settings_table(x)), collapse = "\n"), "\n", sep = "")
  }
  if (nrow(x@defined)) {
    cat("\nDefined parameters:\n")
    for (i in seq_len(nrow(x@defined))) {
      cat(sprintf("  %-12s %9.4f  (SE %.4f)\n", x@defined$name[i], x@defined$est[i], x@defined$se[i]))
    }
  }
  cat("\nUse summary() for the parameter table and diagnostics.\n")
  invisible(x)
}

# The information line of print() and summary(): an MLF fit takes its standard errors from the first-order information,
# although its slot keeps the "observed" the optimizer gate used; every other fit prints the slot.
.sem_information_label <- function(information, se_type) {
  if (identical(se_type, "firstorder")) "first-order" else information
}

# The standard-error label of print() and summary(): a two-level sandwich is cluster-robust (CR0) over its clusters.
.sem_se_label <- function(se_type, n_clusters = NULL) {
  if (se_type == "firstorder") return("first-order information (MLF)")
  if (se_type == "mlm") return("robust (Satorra-Bentler, MLM)")
  if (se_type == "mlmv") return("robust (Satorra-Bentler, MLMV)")
  if (se_type == "mlmvs") return("robust (Satorra-Bentler, MLMVS)")
  if (se_type != "sandwich") return("model-based")
  if (is.null(n_clusters)) return("sandwich (robust)")
  sprintf("cluster-robust sandwich (CR0, %d clusters)", n_clusters)
}

# Number of clusters of a two-level fit (after listwise deletion); NULL for a single-level fit.
.sem_n_clusters <- function(x) {
  if (!isTRUE(x@internals$ram$twolevel)) return(NULL)
  length(unique(x@internals$cluster_ids))
}

S7::method(summary, SEMFit) <- function(object, ..., settings = .sem_settings_choices) {
  mode <- .sem_settings_mode(settings, "summary")
  if (.sem_fiml_is(object)) .sem_fiml_require(object)
  fx <- .sem_fixed_rows(object@table)
  tab <- object@table[object@table$free | fx, , drop = FALSE]
  coefs <- data.frame(
    name = .sem_row_names(tab), est = tab$est, se = tab$se, z = tab$est / tab$se,
    stringsAsFactors = FALSE
  )
  coefs$p <- 2 * stats::pnorm(-abs(coefs$z))
  if (any(fx)) coefs$fixed_x <- tab$fixed_x %in% TRUE
  reason <- .sem_modeltest_reason(object)
  out <- structure(
    list(
      fixed_x = object@internals$fixed_x, coefficients = coefs, defined = object@defined, n_obs = object@n_obs,
      n_dropped = object@n_dropped, model_test_note = if (!is.null(reason)) .sem_modeltest_note(reason),
      df = if (is.null(reason)) object@df else NA_real_,
      information = .sem_information_label(object@information, object@diagnostics$se_type),
      converged = object@converged, f = object@f,
      diagnostics = object@diagnostics, n_clusters = .sem_n_clusters(object),
      settings = mode, settings_table = if (mode != "none") .sem_settings_table(object)
    ),
    class = "summary_SEMFit"
  )
  if (.sem_fiml_is(object)) out$likelihood <- object@internals$likelihood
  out
}

#' Print Summary for SEMFit
#'
#' @param x A summary_SEMFit object
#' @param ... Additional arguments (ignored)
#' @param settings One of `"auto"`, `"all"` and `"none"`; by default the choice `summary()` kept on the object.
#'   `"auto"` and `"all"` print the `Settings:` table and the note; `"none"` the text without them.
#' @return Invisibly returns `x`. Called for its side effect of printing the
#'   formatted summary to the console.
#' @noRd
print_summary_semfit <- function(x, ..., settings = .sem_settings_choices) {
  # A summary saved before the Settings table existed has neither `settings` nor `settings_table`: by default it
  # prints as "none"; an explicit "auto" or "all" is honored and warns below.
  legacy <- is.null(x[["settings"]])
  default_arg <- is.null(settings) || identical(settings, .sem_settings_choices)
  mode <- if (default_arg && legacy) {
    "none"
  } else if (identical(settings, .sem_settings_choices)) {
    .sem_settings_mode(x[["settings"]], "summary")
  } else {
    .sem_settings_mode(settings, "summary")
  }
  cat("Summary of SEMFit\n")
  fiml <- identical(x$likelihood$method, "fiml")
  if (fiml) cat("FIML, random X; retained partial rows\n")
  cat("=================\n\n")
  cat(sprintf("Observations: %d", x$n_obs))
  if (x$n_dropped > 0L) {
    cat(sprintf(if (fiml) " (%d all-empty rows dropped)" else
                  " (%d dropped for missing values, listwise deletion)", x$n_dropped))
  }
  cat("\n")
  cat(sprintf("Degrees of freedom: %s\n", format(x$df)))
  if (!is.null(x$model_test_note)) cat("Note: ", x$model_test_note, "\n", sep = "")
  cat(sprintf("Information: %s\n", .sem_information_label(x$information, x$diagnostics$se_type)))
  if (!is.null(x$diagnostics$se_type)) {
    cat(sprintf("Standard errors: %s\n", .sem_se_label(x$diagnostics$se_type, x$n_clusters)))
  }
  cat(sprintf("Converged: %s\n", ifelse(x$converged, "Yes", "No")))
  optimum <- x$diagnostics$optimum
  if (!is.null(optimum) && optimum$status %in% c("disagreed", "single")) {
    cat(sprintf("Optimum: %s (%d of %d starts accepted)\n", optimum$status,
                optimum$n_accepted, optimum$n_starts))
  }
  note <- .sem_fixed_x_note(x$fixed_x)
  if (!is.null(note)) cat(note, "\n", sep = "")
  if (mode != "none" && is.null(x$settings_table)) {
    made <- if (legacy) {
      "this summary was saved by a medfit version that kept no Settings table"
    } else {
      "this summary was made with `settings = \"none\"` and holds no Settings table"
    }
    msg <- paste0(made, "; call `summary(fit, settings = \"", mode, "\")` to get one.")
    rlang::warn(msg, class = "medfit_warning_no_settings_table")
  }
  if (mode != "none" && !is.null(x$settings_table)) {
    cat("\n", paste(.sem_settings_block(x$settings_table), collapse = "\n"), "\n", sep = "")
  }
  cat("\nParameters:\n")
  out <- x$coefficients
  out[c("est", "se", "z")] <- lapply(out[c("est", "se", "z")], function(v) round(v, 4))
  out$p <- format.pval(x$coefficients$p, digits = 3, eps = 1e-4)
  out$p[is.na(x$coefficients$p)] <- ""
  print(out, row.names = FALSE, na.print = "")
  if (nrow(x$defined)) {
    cat("\nDefined parameters:\n")
    d <- x$defined[c("name", "expr", "est", "se")]
    d[c("est", "se")] <- lapply(d[c("est", "se")], function(v) round(v, 4))
    print(d, row.names = FALSE)
  }
  dg <- x$diagnostics
  none <- function(v, empty) if (length(v)) paste(v, collapse = ", ") else empty
  cat("\nDiagnostics:\n")
  cat(sprintf("  Optimizer status: %s; stationarity %.2e; retries %d\n", format(dg$status), dg$decrement,
              dg$retries))
  cat(sprintf("  Active bounds: %s\n", none(dg$active_bounds, "none")))
  cat(sprintf("  Active constraints: %s\n", none(dg$active_constraints, "none")))
  cat(sprintf("  Improper solution: %s\n", none(dg$improper, "no")))
  cat(sprintf("  Multiplier sign check: %s\n", dg$sign_check))
  invisible(x)
}


# Wald (normal) interval and test for estimates with standard errors; a zero or non-finite SE (a parameter pinned by
# a constraint or sitting on a bound) gives a point interval and no test, never an infinite z.
.sem_wald <- function(est, se, level) {
  a <- (1 - level) / 2
  z <- ifelse(is.finite(se) & se > 0, est / se, NA_real_)
  q <- stats::qnorm(1 - a)
  list(z = z, p = 2 * stats::pnorm(-abs(z)), low = est - q * se, high = est + q * se, probs = c(a, 1 - a))
}

# Estimates and standard errors of the free parameters, then the defined parameters, in one named list.
.sem_est_se <- function(object) {
  def <- object@defined
  list(
    est = c(object@theta, stats::setNames(def$est, def$name)),
    se = c(sqrt(diag(object@vcov)), stats::setNames(def$se, def$name)),
    defined = c(rep(FALSE, length(object@theta)), rep(TRUE, nrow(def)))
  )
}

S7::method(confint, SEMFit) <- function(object, parm = NULL, level = 0.95, ...) {
  if (.sem_fiml_is(object)) {
    .sem_fiml_require(object)
    args <- list(...)
    if (!is.null(args$method) && !identical(args$method, "normal")) {
      .sem_fiml_refuse(object, "non-normal confidence intervals")
    }
  }
  checkmate::assert_number(level, lower = 0, upper = 1, .var.name = "level")
  v <- .sem_est_se(object)
  pick <- names(v$est)
  if (!is.null(parm)) {
    avail <- "Free parameters and defined parameters are available (see names(coef(fit)) and fit@defined$name)."
    if (is.numeric(parm)) {
      bad <- parm[!(parm %in% seq_along(v$est))]
      if (length(bad)) {
        stop("`parm` positions out of range: ", paste(bad, collapse = ", "), ". There are ", length(v$est),
             " parameters. ", avail, call. = FALSE)
      }
      pick <- names(v$est)[parm]
    } else {
      pick <- parm
      unknown <- setdiff(pick, names(v$est))
      if (length(unknown)) {
        stop("unknown parameter in `parm`: ", paste(unknown, collapse = ", "), ". ", avail, call. = FALSE)
      }
    }
  }
  w <- .sem_wald(v$est[pick], v$se[pick], level)
  out <- cbind(w$low, w$high)
  dimnames(out) <- list(pick, paste(format(100 * w$probs, trim = TRUE, scientific = FALSE, digits = 3), "%"))
  out
}

# The operator of the parameter-table row behind each element of `theta`: through `par_map` when the engine
# recorded it, else by matching the name to a row's label or to "lhs op rhs" (a hand-built object).
.sem_theta_op <- function(x) {
  tab <- x@table
  pm <- x@internals$par_map
  if (!is.null(pm)) {
    return(tab$op[match(seq_along(x@theta), pm)])
  }
  key <- ifelse(nzchar(tab$label) & !is.na(tab$label), tab$label, paste0(tab$lhs, tab$op, tab$rhs))
  tab$op[match(names(x@theta), key)]
}

# One row per free parameter, then per defined parameter: estimate, standard error, z statistic and its two-sided
# p-value, and with `conf_int` the Wald interval, the same numbers `confint()` returns. `term` is the name `coef()`
# uses; `op` is the operator of the parameter's row in the parameter table (`:=` for a defined parameter).
.tidy_semfit <- function(x, type = c("all", "parameters", "defined"), conf_int = FALSE, conf_level = 0.95, ...) {
  if (.sem_fiml_is(x)) .sem_fiml_require(x)
  type <- match.arg(type)
  ci <- .tidy_interval(!missing(conf_int), conf_int, !missing(conf_level), conf_level, .tidy_dots(...))
  conf_int <- ci$conf_int
  v <- .sem_est_se(x)
  op <- c(.sem_theta_op(x), rep(":=", nrow(x@defined)))
  keep <- switch(type, all = rep(TRUE, length(v$est)), parameters = !v$defined, defined = v$defined)
  w <- .sem_wald(v$est, v$se, ci$conf_level)
  out <- data.frame(
    term = names(v$est), op = op, estimate = unname(v$est), std_error = unname(v$se), statistic = w$z,
    p_value = w$p, stringsAsFactors = FALSE
  )
  if (conf_int) {
    out$conf_low <- w$low
    out$conf_high <- w$high
  }
  nm <- if (conf_int) c("conf_low", "conf_high") else character()
  out$fixed_x <- FALSE
  # Moments fixed by `fixed_x` are shown after the free parameters (estimate = the sample moment, no SE).
  fx <- x@table[.sem_fixed_rows(x@table), , drop = FALSE]
  if (nrow(fx) && type != "defined") {
    fixed_rows <- data.frame(
      term = paste0(fx$lhs, fx$op, ifelse(fx$op == "~1", "", fx$rhs)), op = fx$op, estimate = fx$est,
      std_error = NA_real_, statistic = NA_real_, p_value = NA_real_, stringsAsFactors = FALSE
    )
    for (col in nm) fixed_rows[[col]] <- NA_real_
    fixed_rows$fixed_x <- TRUE
    free_part <- out[keep & !v$defined, , drop = FALSE]
    def_part <- out[keep & v$defined, , drop = FALSE]
    out <- rbind(free_part, fixed_rows, def_part)
  } else {
    out <- out[keep, , drop = FALSE]
    out$fixed_x <- NULL
  }
  rownames(out) <- NULL
  if (requireNamespace("tibble", quietly = TRUE)) {
    out <- tibble::as_tibble(out)
  }
  out
}

# One row: the sample size, the effective number of free parameters, the chi-square test of the model against the
# saturated one (n times the discrepancy, its df and p-value) and the likelihood-based criteria. There is no
# `converged` column: a SEMFit exists only for a solution that passed the acceptance gate (otherwise fit_sem()
# errors), so `@converged` is TRUE for every fit and would carry no information. A fit with sampling weights has
# a weighted discrepancy that is not a likelihood, so its chi-square, p-value, log likelihood, AIC and BIC are NA.
# A two-level fit (S4a.5) has no saturated two-level model in the engine, so its chi-square and p-value are NA with a
# note; it keeps df, the total log likelihood and the criteria, and adds the cluster count and the cluster-size range.
.glance_semfit <- function(x, ...) {
  weighted <- !is.null(x@internals$weights)
  twolevel <- isTRUE(x@internals$ram$twolevel)
  # a product term can make the global test invalid: chi-square, df and p-value are then NA, with a note
  note <- .sem_modeltest_reason(x)
  invalid <- !is.null(note)
  chisq <- if (weighted || invalid || twolevel) NA_real_ else .sem_chisq(x)
  ll <- if (weighted) NULL else stats::logLik(x)
  out <- data.frame(
    nobs = x@n_obs, npar = .sem_n_free(x), df = if (invalid) NA_real_ else x@df, chisq = chisq,
    p_value = if (!weighted && !invalid && !twolevel && x@df > 0) {
      stats::pchisq(chisq, df = x@df, lower.tail = FALSE)
    } else {
      NA_real_
    },
    logLik = if (weighted) NA_real_ else as.numeric(ll),
    AIC = if (weighted) NA_real_ else stats::AIC(ll), BIC = if (weighted) NA_real_ else stats::BIC(ll),
    fixed_x = paste(x@internals$fixed_x, collapse = ", "), stringsAsFactors = FALSE
  )
  if (any(x@diagnostics$estimator %in% c("MLR", "MLM", "MLMV", "MLMVS"))) {
    # estimator = "MLR": the Yuan-Bentler scaled chi-square; "MLM": the Satorra-Bentler one; "MLMV": the scaled-and-
    # shifted one, with its shift as a fourth column; "MLMVS": the mean-and-variance adjusted one, with its scaled df
    # as a fourth column. All follow the plain test (NA wherever the plain one is)
    mlr <- switch(x@diagnostics$estimator, MLM = x@diagnostics$mlm, MLMV = x@diagnostics$mlmv,
                  MLMVS = x@diagnostics$mlmvs, x@diagnostics$mlr)
    scaled <- data.frame(chisq_scaled = if (invalid) NA_real_ else mlr$chisq_scaled,
                         scaling_factor = if (invalid) NA_real_ else mlr$scaling_factor,
                         p_value_scaled = if (invalid) NA_real_ else mlr$p_value_scaled)
    if (identical(x@diagnostics$estimator, "MLMV")) {
      scaled$shift_parameter <- if (invalid) NA_real_ else mlr$shift_parameter
    }
    if (identical(x@diagnostics$estimator, "MLMVS")) {
      scaled$df_scaled <- if (invalid) NA_real_ else mlr$df_scaled
    }
    at <- match("p_value", names(out))
    out <- cbind(out[seq_len(at)], scaled, out[-seq_len(at)])
  }
  if (twolevel) {
    ids <- x@internals$cluster_ids
    sizes <- as.integer(table(factor(ids, levels = unique(ids))))
    out$n_clusters <- length(sizes)
    out$cluster_size_min <- min(sizes)
    out$cluster_size_max <- max(sizes)
    out$se_type <- x@diagnostics$se_type
  }
  if (requireNamespace("tibble", quietly = TRUE)) {
    out <- tibble::as_tibble(out)
  }
  if (invalid) attr(out, "note") <- .sem_modeltest_note(note)
  if (twolevel && !invalid) {
    attr(out, "note") <- paste0("chi-square test not available for a two-level fit: the engine fits no saturated ",
                                "two-level model (experimental)")
  }
  out
}

# The note `glance()` carries as attribute "note" and `summary()` prints when the model test is unavailable.
.sem_modeltest_note <- function(reason) {
  if (identical(reason, .sem_fiml_modeltest_note())) return(reason)
  paste0("model test not valid with a product of an endogenous variable or a restricted exogenous block (", reason,
         ")")
}
