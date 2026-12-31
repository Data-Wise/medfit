# Fit Mediation Models Using GLM Engine
#
# This file implements the fit_mediation() function for fitting mediation
# models using generalized linear models (GLM).

# Every value `engine` accepts; "sem" and "native" name the same engine. Pinned in test-api-freeze.R.
.fit_mediation_engines <- c("glm", "regmedint", "lmer", "sem", "native")

#' Fit Mediation Models
#'
#' @description
#' Fit mediation models using a specified modeling engine. This function
#' provides a convenient formula-based interface for fitting both the
#' mediator and outcome models simultaneously.
#'
#' @param formula_y Formula for outcome model (e.g., `Y ~ X + M + C`). Not used
#'   with `engine = "sem"`, which takes `model` instead.
#' @param formula_m Formula for mediator model (e.g., `M ~ X + C`). Not used
#'   with `engine = "sem"`. For parallel mediators, with the `"glm"` engine, a
#'   list of one formula per mediator, in the order of `mediator` (e.g.,
#'   `list(M1 ~ X, M2 ~ X)`): each equation is then fitted separately. A chain
#'   of mediators is not taken here.
#' @param data Data frame containing all variables. With the `"glm"` engine, rows
#'   with a missing value on any variable in either formula are dropped before
#'   fitting, so both models share one sample; `nobs()` and `@n_obs` count the
#'   rows kept. Row-level arguments (`weights` and, in `...`, `subset`, `offset`,
#'   `etastart` and `mustart`) refer to the rows of `data` as passed: they are
#'   applied to those rows first, then incomplete rows are dropped. A formula
#'   variable that is not a column of `data`, with one value per row, follows the
#'   same rows; a value that cannot, such as `lst$z` from a list, stops.
#' @param treatment Character string: name of treatment variable
#' @param mediator Character string: name of mediator variable. With a list in
#'   `formula_m`, a character vector with the name of each mediator.
#' @param engine Character string: modeling engine to use. Currently supports:
#'   \itemize{
#'     \item `"glm"`: Generalized linear models (default)
#'     \item `"regmedint"`: Closed-form regression-based (in)direct effects via
#'       the suggested \pkg{regmedint} package (VanderWeele's regression
#'       approach, with optional treatment-mediator interaction)
#'     \item `"sem"`: the sem engine, medfit's own maximum-likelihood SEM fitter, fitted from
#'       model syntax given as `model` (see [fit_sem()]). `"native"` is the legacy
#'       spelling of the same engine and is still accepted. The fit is then
#'       extracted with [extract_mediation()]. Supports observed and latent
#'       mediators, equality and inequality constraints, and `:=` parameters.
#'       Case `weights` and `se_type = "sandwich"` map to [fit_sem()]'s
#'       `weights` (weighted maximum likelihood) and its robust
#'       sandwich covariance.
#'     \item `"lmer"`: Linear mixed models for a treatment assigned to whole
#'       clusters (the 2-1-1 design), via the suggested \pkg{lme4} package;
#'       needs `cluster =` and returns a [ClusterMediationData]. The engine
#'       drops incomplete rows once, splits the mediator and each level-1
#'       covariate into its within-cluster deviation and observed cluster mean
#'       (`<M>_cwc`, `<M>_cm`), adds a random cluster intercept to both models,
#'       and fits by REML. The formulas hold fixed effects only (a random-effect
#'       term such as `(1 | id)` is an error; random slopes go in
#'       `engine_args`). It does not take `weights`, non-Gaussian families,
#'       `se_type = "sandwich"`, or extra arguments.
#'   }
#' @param cluster Character string: name of the cluster variable in `data`.
#'   Required with `engine = "lmer"`; with `engine = "sem"` it is passed to
#'   [fit_sem()] for a two-level model (experimental, see its `cluster`
#'   argument); an error with the other engines.
#' @param model Character string: model syntax for `engine = "sem"` (required
#'   there, an error with any other engine). `treatment` and `mediator` name
#'   variables in the syntax; a latent mediator need not be a column of `data`.
#'   Because `model` is a named argument, an argument passed to [stats::glm()]
#'   through `...` that partially matches it (`mod = FALSE`) now binds here and
#'   is an error with the glm engine; drop it, since `glm()`'s own `model`
#'   argument cannot be passed through.
#' @param family_y Family object for outcome model (default: `gaussian()`)
#' @param family_m Family object for mediator model (default: `gaussian()`)
#' @param weights Optional numeric vector of case weights (length `nrow(data)`),
#'   passed to both the mediator and outcome [stats::glm()] fits. Use for
#'   inverse-probability weighting (IPW). `NULL` (default) fits unweighted.
#' @param se_type Variance-covariance estimator for `@vcov`: `"model"` (default,
#'   model-based `stats::vcov`; the regmedint engine with `yreg = "loglinear"` always
#'   has regmedint's robust one) or `"sandwich"` (heteroskedasticity-consistent,
#'   type HC3, the estimator of `sandwich::vcovHC()`, recommended for
#'   IPW-weighted fits). With
#'   `engine = "lmer"` only, `"kr"` uses the Kenward-Roger adjusted covariance
#'   and stores a degrees of freedom for each path, so the path intervals are
#'   t intervals; it needs REML fits and the suggested \pkg{pbkrtest} package.
#'   With `engine = "sem"`, `"sandwich"` is the HC0-type robust covariance
#'   (see [fit_sem()]), which is smaller than the glm engine's HC3 by a factor
#'   that shrinks like 1/n.
#' @param engine_args Named list of engine-specific overrides (default:
#'   `list()`, no overrides). Ignored by `engine = "glm"`. For
#'   `engine = "sem"`, recognized names are `information`, `n_starts`, `meanstructure`, `fixed_x`, `missing`,
#'   `estimator` and
#'   `control` (passed to [fit_sem()], whose defaults for `fixed_x` and `meanstructure` changed in 0.15.0) and
#'   `outcome`, `structure`,
#'   `decomposition`, `interaction`, `a_label`, `b_label` and `cp_label`
#'   (passed to [extract_mediation()]); any other name is an error. Bounded FIML
#'   requires `engine_args = list(missing = "fiml", fixed_x = FALSE)` and the
#'   settings/limits in [fit_sem()]; `se_type = "model"` stays at the top level.
#'   Listwise defaults and the other engines' missing-data behavior are unchanged. For
#'   `engine = "lmer"`, recognized names are `random_y` and `random_m`
#'   (one-sided formulas of level-1 terms that get correlated random slopes;
#'   `~ M` in `random_y` is applied to the within-cluster mediator term) and
#'   `REML` (default `TRUE`); any other name is an error. For
#'   `engine = "regmedint"`, recognized names are `interaction`, `cvar`,
#'   `mreg`, `yreg`, `a0`, `a1`, and `c_cond`; each replaces the
#'   value the adapter would otherwise derive from the formulas, families, and
#'   data. The reference mediator level is set with `m_star`, not here.
#' @param m_star Numeric scalar: reference mediator level \eqn{m^*}{m*} at which
#'   the controlled direct effect is evaluated (default: `0`). Used only when
#'   `formula_y` carries a treatment-by-mediator term, i.e. when the returned
#'   object is an [InteractionMediationData]. Supplying it for a fit that has no
#'   such term is an error rather than a silent no-op. That check keys on whether
#'   the argument was given at the call site, not on whether it differs from the
#'   default, so a wrapper that forwards `m_star` unconditionally will trigger it
#'   on two-way fits; forward it only when its own caller supplied one. With
#'   several mediators it can be a vector named by the mediators that have a
#'   product with the treatment.
#' @param residual_cov What is assumed about the residual covariances of parallel
#'   mediators (a list in `formula_m`): `"auto"` (default, not stated: estimated,
#'   with a note), one formula such as `M1 ~~ M2` (estimated) or `M1 ~~ 0*M2`
#'   (zero), or a list of them; see [extract_mediation()]. Only `"auto"` with one
#'   mediator or another engine; with `engine = "sem"` the line, such as
#'   `M1 ~~ M2`, belongs in `model`.
#' @param ... Additional arguments passed to the fitting function. With the
#'   `"glm"` engine, `subset` (evaluated in the calling frame), `offset`,
#'   `etastart` and `mustart` describe the rows of `data` as passed, so a vector
#'   must have length `nrow(data)`; incomplete rows are dropped after they are
#'   applied. Each is evaluated in the calling frame, not inside `data`, and is
#'   passed to both the mediator and outcome models. Write these names in full:
#'   an abbreviation of a row-dependent [stats::glm()] argument, such as `off`,
#'   stops. `offset` may not depend on the treatment, a mediator or the outcome.
#'
#' @return A [MediationData] object containing the fitted mediation structure,
#'   or an [InteractionMediationData] object when `formula_y` (or the outcome equation of `model`) contains a
#'   treatment-by-mediator interaction term. With a list in `formula_m` it is a [ParallelMediationData], or a
#'   [JointMediationData] with treatment-by-mediator products. `engine = "lmer"` returns a [ClusterMediationData].
#'   `engine = "sem"`
#'   returns a [TwoLevelMediationData] with `cluster`, and a `FIMLMediationData` object with
#'   `engine_args = list(missing = "fiml", fixed_x = FALSE)`.
#'
#' @details
#' ## Model Specification
#'
#' The function fits two models:
#' \enumerate{
#'   \item **Mediator model**: `formula_m` (e.g., `M ~ X + C1 + C2`)
#'   \item **Outcome model**: `formula_y` (e.g., `Y ~ X + M + C1 + C2`)
#' }
#'
#' The treatment variable must appear in both formulas. The mediator variable
#' must appear in the outcome formula but NOT in the mediator formula (as it
#' is the response).
#'
#' ## GLM Engine
#'
#' When `engine = "glm"` (default):
#' \itemize{
#'   \item Models are fit using [stats::glm()]
#'   \item Supports all GLM families (gaussian, binomial, poisson, etc.)
#'   \item With a non-identity link the path coefficients are on the link
#'     scale, where the product \eqn{a b}{a * b} is not a natural indirect
#'     effect on the outcome scale; interpret it with care or use
#'     `engine = "regmedint"` for closed-form effects of a logistic outcome
#'   \item A treatment-by-mediator term in `formula_y` requires Gaussian
#'     identity-link models (the four-way formulas are linear); other families
#'     error
#'   \item For Gaussian models, residual standard deviations are extracted
#'   \item Non-Gaussian outcomes have `sigma_y = NULL`
#' }
#'
#' ## Common Family Specifications
#'
#' \itemize{
#'   \item `gaussian()`: Continuous outcomes (default)
#'   \item `binomial()`: Binary outcomes
#'   \item `poisson()`: Count outcomes
#'   \item `Gamma()`: Positive continuous outcomes
#' }
#'
#' ## regmedint Engine
#'
#' When `engine = "regmedint"`:
#' - Delegates to `regmedint::regmedint()` (suggested package) for closed-form
#'   natural (in)direct effects, with or without a treatment-mediator interaction
#' - Returns [MediationData] or [InteractionMediationData] depending on whether
#'   `formula_y` contains a treatment-by-mediator interaction term; use
#'   `engine_args` to override the derived regmedint arguments
#' - Stops for a model that regmedint would replace with another one: a
#'   transformed response such as `log(Y)`, an `offset()`, a removed intercept,
#'   a `formula_y` without the treatment or the mediator as a main effect, or a
#'   link other than identity for `gaussian()` and logit for `binomial()`
#'
#' ## Reference Mediator Level
#'
#' When the fit yields an [InteractionMediationData], `m_star` fixes the level
#' \eqn{m^*}{m*} at which the controlled direct effect is read off:
#' \eqn{CDE = \theta_1 + \theta_3 m^*}{CDE = theta1 + theta3 * m*} and
#' \eqn{INTref = \theta_3 (E[M \mid X = 0] - m^*)}{INTref = theta3 * (E[M | X = 0] - m*)}.
#' The two shift in compensating directions, so `nde()`, `nie()`, `te()`, and
#' `pm()` are invariant to `m_star`; only the CDE/INTref split moves.
#'
#' The engines reach the same result by different routes. `engine = "glm"`
#' applies `m_star` at *extraction* time, after the coefficients are fit;
#' `engine = "regmedint"` passes it to `regmedint::regmedint()` as `m_cde`,
#' where it is consumed by that package's closed-form estimator at *fitting*
#' time. Supplying `m_star` for a fit with no treatment-by-mediator term is an
#' error, not a silent no-op.
#'
#' @examples
#' # mediation_demo is simulated data bundled with medfit; its covariates
#' # confound the mediator-outcome relation, so both models adjust for them
#' med_data <- fit_mediation(
#'   formula_y = outcome ~ treatment + mediator1 + covariate1 + covariate2,
#'   formula_m = mediator1 ~ treatment + covariate1 + covariate2,
#'   data = mediation_demo,
#'   treatment = "treatment",
#'   mediator = "mediator1"
#' )
#' print(med_data)
#'
#' \donttest{
#' # Binary outcome (takes longer to fit): dichotomize the outcome at its median
#' demo <- mediation_demo
#' demo$outcome_bin <- as.integer(demo$outcome > stats::median(demo$outcome))
#' med_data_bin <- fit_mediation(
#'   formula_y = outcome_bin ~ treatment + mediator1 + covariate1 + covariate2,
#'   formula_m = mediator1 ~ treatment + covariate1 + covariate2,
#'   data = demo,
#'   treatment = "treatment",
#'   mediator = "mediator1",
#'   family_y = binomial()
#' )
#' }
#'
#' \donttest{
#' if (requireNamespace("lme4", quietly = TRUE)) {
#' # Treatment assigned to whole clusters (needs lme4); formulas hold fixed
#' # effects only, the engine adds the random cluster intercept
#' set.seed(1)
#' J <- 30
#' id <- rep(seq_len(J), each = 6)
#' cdat <- data.frame(school = factor(id), X = sample(rep(0:1, J / 2))[id])
#' cdat$M <- 0.5 * cdat$X + rnorm(J, sd = 0.5)[id] + rnorm(J * 6)
#' cdat$Y <- 0.2 * cdat$X + 0.4 * cdat$M + rnorm(J, sd = 0.5)[id] + rnorm(J * 6)
#' cluster_fit <- fit_mediation(
#'   Y ~ X + M, M ~ X, data = cdat,
#'   treatment = "X", mediator = "M",
#'   engine = "lmer", cluster = "school"
#' )
#' nie(cluster_fit)       # a * b_between
#' decompose(cluster_fit) # own-mediator and spillover parts
#' }
#' }
#'
#' @references
#' VanderWeele, T. J. (2014). A unification of mediation and interaction: A
#' 4-way decomposition. *Epidemiology*, 25(5), 749--761.
#'
#' @seealso [MediationData], [extract_mediation()], [bootstrap_mediation()]
#' @export
fit_mediation <- function(formula_y,
                          formula_m,
                          data,
                          treatment,
                          mediator,
                          engine = "glm",
                          family_y = stats::gaussian(),
                          family_m = stats::gaussian(),
                          weights = NULL,
                          se_type = c("model", "sandwich", "kr"),
                          engine_args = list(),
                          m_star = 0,
                          cluster = NULL,
                          model = NULL,
                          residual_cov = "auto",
                          ...) {
  se_given <- !missing(se_type) # before the reassignment: the MLR default of the sem engine depends on it
  se_type <- match.arg(se_type)
  # "sem" is the engine's name and "native" its legacy spelling (ADR-engine-vocabulary-and-controls V-1, V-2):
  # map it once here, so no later code compares against two strings and the native messages stay as they are.
  if (identical(engine, "sem")) {
    engine <- "native"
  }
  if (identical(engine, "native")) {
    .stop_on_residual_cov(residual_cov, paste(
      "engine = \"sem\" takes them from its model syntax (write the line, such as M1 ~~ M2, in `model`;",
      "several mediators need fit_sem())"
    ))
    return(.fit_mediation_native(
      model = model, data = data, treatment = treatment, mediator = mediator,
      given = list(
        formulas = !missing(formula_y) || !missing(formula_m),
        family = !missing(family_y) || !missing(family_m),
        m_star = !missing(m_star),
        se_type = se_given
      ),
      weights = weights, se_type = se_type, cluster = cluster, engine_args = engine_args,
      m_star = m_star, dots = list(...)
    ))
  }
  if (!is.null(model)) {
    stop("`model` is only used with engine = \"sem\".", call. = FALSE)
  }
  if (!missing(formula_m)) .stop_on_residual_line(formula_m)
  # Several mediator formulas are their own route; the one-mediator route below is unchanged
  if (!missing(formula_m) && is.list(formula_m) && length(formula_m) >= 2L) {
    return(.fit_mediation_parallel(
      formula_y = formula_y, formulas_m = formula_m, data = data, treatment = treatment, mediator = mediator,
      engine = engine, family_y = family_y, family_m = family_m, weights = weights, se_type = se_type,
      engine_args = engine_args, m_star = m_star, m_star_supplied = !missing(m_star), cluster = cluster,
      residual_cov = residual_cov, offset_expr = substitute(list(...))[["offset"]], ...
    ))
  }
  # --- Input Validation (using checkmate for fail-fast defensive programming) ---
  checkmate::assert_formula(formula_y, .var.name = "formula_y")
  checkmate::assert_formula(formula_m, .var.name = "formula_m")
  if (length(formula_y) != 3L || length(formula_m) != 3L) {
    stop("`", if (length(formula_y) != 3L) "formula_y" else "formula_m", "` needs a variable on its left side, as in ",
         if (length(formula_y) != 3L) "Y ~ X + M" else "M ~ X", ".", call. = FALSE)
  }
  checkmate::assert_data_frame(data, min.rows = 1, .var.name = "data")
  checkmate::assert_string(treatment, .var.name = "treatment")
  checkmate::assert_string(mediator, .var.name = "mediator")
  treatment <- .plain_role(treatment)
  mediator <- .plain_role(mediator)
  .stop_on_same_role(treatment, mediator)
  checkmate::assert_choice(engine, choices = .fit_mediation_engines, .var.name = "engine")
  .stop_on_residual_cov(residual_cov, if (engine == "glm") {
    "this model has one mediator"
  } else {
    sprintf("engine = \"%s\" fits one mediator", engine)
  })
  checkmate::assert_list(engine_args, names = "unique", .var.name = "engine_args")
  checkmate::assert_number(m_star, .var.name = "m_star")
  if (!is.null(weights)) {
    checkmate::assert_numeric(weights, len = nrow(data), lower = 0,
                              any.missing = FALSE, .var.name = "weights")
  }
  # `cluster` belongs to the lmer engine (and the sem engine, handled above); the
  # lmer engine is linear, unweighted and model-based, so refuse what it cannot
  # honor rather than ignore it.
  if (!is.null(cluster) && engine != "lmer") {
    stop("`cluster` is only used with engine = \"lmer\" or engine = \"sem\".", call. = FALSE)
  }
  if (se_type == "kr" && engine != "lmer") {
    stop("se_type = \"kr\" (Kenward-Roger) is only used with engine = \"lmer\".",
         call. = FALSE)
  }
  if (engine == "lmer") {
    if (is.null(cluster)) {
      stop("engine = \"lmer\" needs `cluster`, the name of the cluster variable.",
           call. = FALSE)
    }
    if (!is.null(weights)) {
      stop("engine = \"lmer\" does not support `weights`.", call. = FALSE)
    }
    if (se_type == "sandwich") {
      stop("engine = \"lmer\" supports se_type = \"model\" or \"kr\", not ",
           "\"sandwich\".", call. = FALSE)
    }
    if (!missing(family_y) || !missing(family_m)) {
      stop("engine = \"lmer\" fits Gaussian linear mixed models; `family_y` ",
           "and `family_m` are not used.", call. = FALSE)
    }
  }
  # regmedint has no case-weight or sandwich-vcov path; refuse rather than
  # silently ignore arguments that would change the glm engine's answer.
  if (engine == "regmedint") {
    if (!is.null(weights)) {
      stop("engine = \"regmedint\" does not support `weights`.", call. = FALSE)
    }
    if (se_type != "model") {
      stop("engine = \"regmedint\" supports se_type = \"model\" only.", call. = FALSE)
    }
  }

  # Nudge: model-based SEs are invalid under IPW. Fire once per session so tight
  # refit loops (e.g. bootstrap) are not spammed.
  if (!is.null(weights) && se_type == "model") {
    .notify_ipw_model_se()
  }


  # Validate that treatment and mediator exist in data
  checkmate::assert_choice(treatment, choices = names(data),
                           .var.name = "treatment (must be in data)")
  checkmate::assert_choice(mediator, choices = names(data),
                           .var.name = "mediator (must be in data)")

  # Validate formulas contain required variables
  vars_y <- all.vars(formula_y)
  vars_m <- all.vars(formula_m)

  if (!(treatment %in% vars_y)) {
    stop(sprintf("Treatment variable '%s' must be in formula_y", treatment),
         call. = FALSE)
  }
  if (!(treatment %in% vars_m)) {
    stop(sprintf("Treatment variable '%s' must be in formula_m", treatment),
         call. = FALSE)
  }
  if (!(mediator %in% vars_y)) {
    stop(sprintf("Mediator variable '%s' must be in formula_y", mediator),
         call. = FALSE)
  }

  # `m_star` only has meaning for the four-way decomposition, which needs a
  # treatment-by-mediator term. Refuse a value that could not be used rather
  # than dropping it silently -- same stance as the regmedint guards above.
  if (!missing(m_star)) {
    has_interaction <-
      !is.na(.find_interaction_term_formula(formula_y, treatment, mediator))
    if (engine == "regmedint" && "interaction" %in% names(engine_args)) {
      has_interaction <- isTRUE(engine_args$interaction)
    }
    if (!has_interaction) {
      stop(
        "`m_star` applies to the four-way decomposition only, which requires a ",
        "treatment-by-mediator term in `formula_y` (e.g. ", deparse(formula_y[[2]]),
        " ~ ", treatment, " * ", mediator, "). ",
        "Drop `m_star`, or add the interaction term.",
        call. = FALSE
      )
    }
  }

  .stop_on_offset_variables(substitute(list(...))[["offset"]], treatment, mediator, formula_y, data)

  # Dispatch to engine-specific function
  switch(engine,
    lmer = .fit_mediation_lmer(
      formula_y = formula_y,
      formula_m = formula_m,
      data = data,
      treatment = treatment,
      mediator = mediator,
      cluster = cluster,
      se_type = se_type,
      engine_args = engine_args,
      ...
    ),
    glm = .fit_mediation_glm(
      formula_y = formula_y,
      formula_m = formula_m,
      data = data,
      treatment = treatment,
      mediator = mediator,
      family_y = family_y,
      family_m = family_m,
      weights = weights,
      se_type = se_type,
      m_star = if (missing(m_star)) NULL else m_star,
      ...
    ),
    regmedint = .adapter_regmedint(
      formula_y = formula_y,
      formula_m = formula_m,
      data = data,
      treatment = treatment,
      mediator = mediator,
      family_y = family_y,
      family_m = family_m,
      engine_args = engine_args,
      m_star = m_star,
      ...
    ),
    stop(sprintf("Engine '%s' not implemented", engine), call. = FALSE)
  )
}


#' GLM Engine for Mediation Fitting
#'
#' @param formula_y Outcome model formula
#' @param formula_m Mediator model formula
#' @param data Data frame
#' @param treatment Treatment variable name
#' @param mediator Mediator variable name
#' @param family_y Family for outcome model
#' @param family_m Family for mediator model
#' @param weights Optional numeric case-weight vector (length `nrow(data)`), or
#'   `NULL` for an unweighted fit. Passed explicitly (not via `...`) so glm's
#'   non-standard evaluation of `weights` resolves in this frame.
#' @param m_star Numeric scalar reference mediator level for the four-way
#'   decomposition, or `NULL` when the caller did not supply one. Forwarded to
#'   [extract_mediation()] only when non-`NULL`, because the extractor refuses an
#'   `m_star` that no four-way fit uses (it keys on the call site).
#' @param ... Additional arguments (passed to glm)
#'
#' @return MediationData object
#' @keywords internal
#' @noRd
.fit_mediation_glm <- function(
  formula_y,
  formula_m,
  data,
  treatment,
  mediator,
  family_y,
  family_m,
  weights = NULL,
  se_type = c("model", "sandwich"),
  m_star = NULL,
  ...) {
  se_type <- match.arg(se_type)
  # Build glm calls via do.call so the `weights` *value* (vector or absent) is
  # inlined: passing the `weights` symbol fails because glm evaluates it in the
  # formula's environment (the caller's), not this frame. Adding `weights` only
  # when non-NULL keeps the unweighted path identical to an unweighted glm().

  # Fit both models to the rows complete on every variable in either formula, so they share one sample and `@n_obs`
  # and `@data` describe it (.glm_common_rows())
  vars <- unique(c(all.vars(formula_y), all.vars(formula_m)))
  common <- .glm_common_rows(data, vars, list(formula_m, formula_y), weights, list(...))
  formula_m <- common$formulas[[1L]]
  formula_y <- common$formulas[[2L]]
  data <- common$data
  weights <- common$weights
  dots <- common$dots

  args_m <- c(list(formula = formula_m, data = data, family = family_m), dots)
  args_y <- c(list(formula = formula_y, data = data, family = family_y), dots)
  if (!is.null(weights)) {
    args_m$weights <- weights
    args_y$weights <- weights
  }

  # Fit mediator model
  fit_m <- do.call(stats::glm, args_m)

  # Fit outcome model
  fit_y <- do.call(stats::glm, args_y)

  # Choose vcov estimator: model-based (default) or HC sandwich (for IPW).
  vcov_fun <- if (se_type == "sandwich") .vcov_hc3 else stats::vcov

  # Extract mediation structure using extract_mediation. `m_star` is applied
  # here -- extraction-time -- because the four-way split is computed from the
  # fitted coefficients; contrast the regmedint engine, which hands the same
  # value to its own estimator at fitting time.
  # extract_mediation() refuses an `m_star` that no four-way fit will use, so
  # forward it only when the caller supplied one (fit_mediation() has already
  # rejected a supplied m_star without an interaction term). Omitting it lets
  # the extractor use its default of 0.
  if (is.null(m_star)) {
    return(extract_mediation(
      object = fit_m, model_y = fit_y, treatment = treatment,
      mediator = mediator, data = data, vcov_fun = vcov_fun
    ))
  }
  extract_mediation(
    object = fit_m,
    model_y = fit_y,
    treatment = treatment,
    mediator = mediator,
    data = data,
    m_star = m_star,
    vcov_fun = vcov_fun
  )
}


#' Refuse an `offset` argument that depends on a variable of the paths
#'
#' The engines pass the value of `offset` on, so its variables can be read only from the unevaluated argument (#798).
#' Refused are the treatment, a mediator and the outcome. As in `.outcome_variables()`, the outcome is `Y` for
#' `log(Y)`, `Y - Y0` and `cbind(Y, n - Y)`, and one such as `Y1 + Y2` needs all its variables.
#'
#' @param offset_expr The unevaluated `offset`, or `NULL`.
#' @inheritParams .fit_mediation_glm
#' @return `NULL`, invisibly.
#' @keywords internal
#' @noRd
.stop_on_offset_variables <- function(offset_expr, treatment, mediator, formula_y, data) {
  named <- .named_variables(offset_expr)
  in_offset <- intersect(c(treatment, mediator), named)
  if (length(in_offset) > 0L) .abort_path_offset("`offset`", in_offset)
  if (length(formula_y) != 3L) return(invisible(NULL))
  outcome <- .response_variables(formula_y[[2L]])
  if (length(outcome) > 1L) {
    # a constant, as `k` in I(Y + k), is no part of the outcome
    env <- environment(formula_y)
    outcome <- outcome[outcome %in% names(data) | vapply(outcome, function(v) length(get0(v, envir = env)) != 1L, NA)]
  }
  if (length(outcome) > 0L && all(outcome %in% named)) {
    stop(errorCondition(sprintf(paste0(
      "`offset` depends on the outcome '%s'. The outcome comes after the treatment and the mediators, so it cannot be ",
      "part of their models. Remove it from `offset`."
    ), paste(outcome, collapse = "', '")), class = "medfit_error_path_offset"))
  }
  invisible(NULL)
}


#' The Rows All Equations Are Fitted To
#'
#' glm() alone would drop rows per model, and a variable in only one formula would leave the models on different rows.
#' `subset`, `weights`, `offset`, `etastart` and `mustart` describe the rows of `data` as passed, and glm() resolves
#' them before it drops incomplete rows. So all of them are resolved against the original rows, one row mask is built
#' and applied to the data and to each of these arguments. `subset` is consumed here (not forwarded): glm() then sees
#' the final data and aligned vectors.
#'
#' Variables of a formula that are not columns of `data` follow the rows as well (`.select_formula_variables()`).
#'
#' @param data Data frame.
#' @param vars The variables of all formulas.
#' @param formulas The formulas, as a list.
#' @param weights Case weights or `NULL`.
#' @param dots The `...` of the fit, as a list.
#' @return `formulas`, `data`, `weights` and `dots` for the glm() calls.
#' @keywords internal
#' @noRd
.glm_common_rows <- function(data, vars, formulas, weights, dots) {
  .stop_on_abbreviated_glm_args(dots)
  n_all <- nrow(data)
  vars <- intersect(vars, names(data))
  complete <- stats::complete.cases(data[, vars, drop = FALSE])
  for (arg in intersect(c("offset", "etastart", "mustart"), names(dots))) {
    if (!is.null(dots[[arg]]) && length(dots[[arg]]) != n_all) {
      stop(sprintf("'%s' has length %d but data has %d rows", arg, length(dots[[arg]]), n_all),
           call. = FALSE)
    }
  }
  # `rows` holds the original row numbers the models use. A repeated `subset`
  # index repeats the row, as it does in glm().
  has_subset <- !is.null(dots[["subset"]])
  rows <- which(complete)
  if (has_subset) {
    selected <- .subset_rows(dots[["subset"]], data)
    rows <- selected[complete[selected]]
    dots[["subset"]] <- NULL
  }
  if (length(rows) == 0L) {
    stop(
      if (has_subset) {
        "No rows remain after applying `subset` and dropping missing values."
      } else {
        "No complete rows remain after dropping missing values."
      },
      call. = FALSE
    )
  }
  for (arg in intersect(c("offset", "etastart", "mustart"), names(dots))) {
    if (!is.null(dots[[arg]])) dots[[arg]] <- dots[[arg]][rows]
  }
  if (!identical(rows, seq_len(n_all))) formulas <- lapply(formulas, .select_formula_variables, data, rows)
  if (has_subset || length(rows) < n_all) {
    data <- data[rows, , drop = FALSE]
    if (!is.null(weights)) weights <- weights[rows]
  }

  list(formulas = formulas, data = data, weights = weights, dots = dots)
}


# An abbreviation such as `off` reaches glm() as `offset`, past the checks and the row step, which read the full names
.stop_on_abbreviated_glm_args <- function(dots) {
  full <- names(formals(stats::glm))
  rowwise <- c("subset", "weights", "offset", "etastart", "mustart", "start", "na.action")
  for (arg in names(dots)[nzchar(names(dots))]) {
    meant <- full[pmatch(arg, full)]
    if (meant %in% rowwise && meant != arg) {
      stop(sprintf("`%s` abbreviates the glm() argument `%s`; write `%s` in full.", arg, meant, meant), call. = FALSE)
    }
  }
  invisible(NULL)
}


#' A formula whose variables outside `data` follow the rows used
#'
#' glm() takes a variable that is not a column of `data` from the environment of the formula, with one value per row
#' of `data` as passed. When rows are dropped, reordered or repeated it can be paired with other rows. Each term that
#' uses such a value is judged by its values: the term computed on all rows, then taken at the rows used, is what the
#' models need. A term that gives this on the rows used as it stands, such as a table looked up by a column of `data`
#' (`tab$score[match(id, tab$id)]`), is left alone. Otherwise its vectors, matrices and data frames with one value per
#' row are selected into a child of the environment, and every such term must then give what is needed, or the call
#' stops. Of scale(), poly(), cut() and splines the argument `x` is judged (`.judged_value()`). A function written in
#' the formula is not looked into.
#'
#' @param formula A formula.
#' @param data Data frame as passed.
#' @param rows Row numbers of `data` that the models use.
#' @return `formula`; with a new environment when something was selected.
#' @keywords internal
#' @noRd
.select_formula_variables <- function(formula, data, rows) {
  env <- environment(formula)
  n <- nrow(data)
  cut <- function(x) if (is.null(dim(x))) x[rows] else x[rows, , drop = FALSE]
  per_row <- function(value) !is.function(value) && n > 1L && NROW(value) == n
  value_of <- function(e, data, env) tryCatch(suppressWarnings(eval(e, data, env)), error = function(err) NULL)
  # does a part of `e` that names no column of `data` give one value per row?
  outside <- function(e) {
    if (!any(.value_names(e) %in% names(data))) return(per_row(value_of(e, data, env)))
    is.call(e) && any(vapply(.call_parts(e), outside, NA))
  }
  variables <- as.list(attr(stats::terms(formula, data = data), "variables"))[-1L]
  terms <- Filter(outside, lapply(variables, .judged_value))
  if (!length(terms)) return(formula)
  # compared without names; NROW() tells a matrix from its values
  as_values <- function(x) list(NROW(x), as.vector(x))
  needed <- lapply(terms, function(e) as_values(cut(value_of(e, data, env))))
  used <- data[rows, , drop = FALSE]
  follows <- function(i, env) identical(as_values(value_of(terms[[i]], used, env)), needed[[i]])
  failing <- which(!vapply(seq_along(terms), follows, NA, env = env))
  if (!length(failing)) return(formula)
  picked <- new.env(parent = env)
  for (name in setdiff(unlist(lapply(terms[failing], .value_names)), names(data))) {
    value <- get0(name, envir = env)
    if ((is.atomic(value) || is.data.frame(value)) && per_row(value)) assign(name, cut(value), envir = picked)
  }
  for (i in seq_along(terms)) {
    if (!follows(i, picked)) {
      stop(sprintf(paste0(
        "`%s` uses a value outside `data` that cannot follow the rows that are dropped, reordered or repeated. Put it ",
        "in `data` as a column and name the column in the formula."
      ), paste(deparse(terms[[i]]), collapse = " ")), call. = FALSE)
    }
  }
  environment(formula) <- picked
  formula
}


# scale(), poly(), cut() and splines give other values on fewer rows by themselves, also for a column of `data`: what
# has to follow the rows is their `x`
.judged_value <- function(e) {
  if (!is.call(e) || length(e) < 2L) return(e)
  called <- e[[1L]]
  if (is.call(called) && length(called) == 3L) called <- called[[3L]] # stats::poly
  if (!is.name(called) || !as.character(called) %in% c("scale", "poly", "cut", "bs", "ns")) return(e)
  .judged_value(if (is.null(e[["x"]])) e[[2L]] else e[["x"]])
}


# The arguments of a call that are evaluated: not the empty one of x[, 2], nor the name after $ or @
.call_parts <- function(e) {
  parts <- Filter(function(a) !identical(a, quote(expr = )), as.list(e)[-1L])
  if (is.name(e[[1L]]) && as.character(e[[1L]]) %in% c("$", "@")) parts[1L] else parts
}


# The names whose values an expression takes: `tab` and `id` in `tab$score[id]`
.value_names <- function(e) {
  if (is.name(e)) return(as.character(e))
  if (is.call(e)) unlist(lapply(.call_parts(e), .value_names))
}


# `~~` in `formula_m` states a residual covariance, which belongs in `residual_cov`
.stop_on_residual_line <- function(formula_m) {
  formulas <- if (inherits(formula_m, "formula")) list(formula_m) else if (is.list(formula_m)) formula_m
  # a unary ~ at the top of the right side, or in a sum there; one inside a call, as length(~A), is no statement
  holds_line <- function(e) {
    if (!is.call(e)) return(FALSE)
    if (identical(e[[1L]], quote(`~`))) return(length(e) == 2L)
    (identical(e[[1L]], quote(`+`)) || identical(e[[1L]], quote(`(`))) && any(vapply(as.list(e)[-1L], holds_line, NA))
  }
  for (f in formulas) {
    if (inherits(f, "formula") && holds_line(f[[length(f)]])) {
      # no call is offered: the line can be one that `residual_cov` refuses, such as a label or one pair of three
      .abort_residual_cov("`formula_m` holds `", .residual_cov_text(f), "`: a residual covariance is stated in ",
                          "`residual_cov`, and `formula_m` takes one formula per mediator.")
    }
  }
  invisible(NULL)
}


#' Parallel Mediators From Formulas, Each Equation Fitted Separately
#'
#' One [stats::glm()] per mediator and one for the outcome, on the same rows, read with the extraction of
#' [extract_mediation()] for parallel mediators.
#'
#' @inheritParams .fit_mediation_glm
#' @param formulas_m List of one formula per mediator, in the order of `mediator`.
#' @param engine,engine_args,cluster,residual_cov See [fit_mediation()].
#' @param m_star,m_star_supplied The reference levels, and whether the caller gave them.
#' @param offset_expr The unevaluated `offset` of the call, or `NULL`.
#' @return A `ParallelMediationData`, or a `JointMediationData` with treatment-by-mediator products.
#' @keywords internal
#' @noRd
.fit_mediation_parallel <- function(formula_y, formulas_m, data, treatment, mediator, engine, family_y, family_m,
                                    weights, se_type, engine_args, m_star, m_star_supplied, cluster, residual_cov,
                                    offset_expr, ...) {
  checkmate::assert_choice(engine, choices = .fit_mediation_engines, .var.name = "engine")
  if (engine != "glm") {
    stop("Several mediators (a list in `formula_m`) need engine = \"glm\", not \"", engine, "\".", call. = FALSE)
  }
  formulas_m <- unname(formulas_m)
  mediator <- unname(mediator)
  k <- length(formulas_m)
  checkmate::assert_formula(formula_y, .var.name = "formula_y")
  for (f in formulas_m) checkmate::assert_formula(f, .var.name = "formula_m")
  if (length(formula_y) != 3L || any(lengths(formulas_m) != 3L)) {
    stop("Every formula needs a variable on its left side, as in M1 ~ X.", call. = FALSE)
  }
  checkmate::assert_data_frame(data, min.rows = 1, .var.name = "data")
  checkmate::assert_string(treatment, .var.name = "treatment")
  checkmate::assert_character(mediator, len = k, any.missing = FALSE, unique = TRUE, .var.name = "mediator")
  .stop_on_same_role(treatment, mediator)
  checkmate::assert_list(engine_args, names = "unique", .var.name = "engine_args")
  if (!is.null(weights)) {
    checkmate::assert_numeric(weights, len = nrow(data), lower = 0, any.missing = FALSE, .var.name = "weights")
  }
  if (!is.null(cluster)) {
    stop("`cluster` is only used with engine = \"lmer\" or engine = \"sem\".", call. = FALSE)
  }
  if (se_type == "kr") {
    stop("se_type = \"kr\" (Kenward-Roger) is only used with engine = \"lmer\".", call. = FALSE)
  }
  checkmate::assert_choice(treatment, choices = names(data), .var.name = "treatment (must be in data)")
  checkmate::assert_subset(mediator, choices = names(data), .var.name = "mediator (must be in data)")

  # terms() expands `.`; the left side and the right side are read apart
  terms_of <- lapply(c(formulas_m, list(formula_y)), stats::terms, data = data)
  # the variables of the terms: one that is removed, as in X - X, is no predictor
  right <- lapply(terms_of, function(tt) {
    offsets <- as.list(attr(tt, "variables"))[-1L][attr(tt, "offset")]
    unique(unlist(lapply(c(lapply(attr(tt, "term.labels"), str2lang), offsets), all.vars)))
  })
  for (j in seq_len(k)) {
    if (!identical(all.vars(formulas_m[[j]][[2L]]), mediator[j])) {
      stop(sprintf(paste0(
        "Formula %d of `formula_m` has `%s` on its left side, but mediator %d is '%s'. List the formulas in the ",
        "order of `mediator`."
      ), j, paste(deparse(formulas_m[[j]][[2L]]), collapse = " "), j, mediator[j]), call. = FALSE)
    }
    if (!treatment %in% right[[j]]) {
      stop(sprintf("Treatment variable '%s' must be in formula %d of `formula_m`", treatment, j), call. = FALSE)
    }
  }
  missing_from_y <- setdiff(c(treatment, mediator), right[[k + 1L]])
  if (length(missing_from_y)) {
    stop(sprintf("Variable '%s' must be in formula_y", missing_from_y[1L]), call. = FALSE)
  }
  .stop_on_offset_variables(offset_expr, treatment, mediator, formula_y, data)
  if (!is.null(weights) && se_type == "model") {
    .notify_ipw_model_se()
  }

  vars <- unique(unlist(lapply(terms_of, all.vars)))
  common <- .glm_common_rows(data, vars, c(formulas_m, list(formula_y)), weights, list(...))
  formulas_m <- common$formulas[seq_len(k)]
  formula_y <- common$formulas[[k + 1L]]
  fit <- function(formula, family) {
    args <- c(list(formula = formula, data = common$data, family = family), common$dots)
    if (!is.null(common$weights)) args$weights <- common$weights
    do.call(stats::glm, args)
  }
  fits_m <- lapply(formulas_m, fit, family = family_m)
  fit_y <- fit(formula_y, family_y)
  rows <- lapply(c(fits_m, list(fit_y)), function(model) rownames(stats::model.frame(model)))
  if (!all(vapply(rows, identical, logical(1), rows[[1L]]))) {
    stop("The models were not fitted to the same rows: a term such as log() of a value that is not positive drops a ",
         "row from one model only. Remove those rows from `data`.", call. = FALSE)
  }
  # Before the extraction, whose advice for a chain is an argument that fit_mediation() does not have
  .stop_on_wrong_arrows(fits_m, fit_y, mediator, "parallel", chain_advice = paste(
    "fit_mediation() takes parallel mediators only; for a chain, fit each model with lm() and give them to",
    "extract_mediation() with the mediators in causal order."
  ))

  extract <- function(vcov_fun) {
    .extract_lm_entry(
      fits_m[[1L]], model_y = fit_y, treatment = treatment, mediator = mediator, mediator_models = fits_m[-1L],
      data = common$data, structure = "parallel", vcov_fun = vcov_fun,
      m_star = m_star, m_star_supplied = m_star_supplied, residual_cov = residual_cov, same_rows = TRUE
    )
  }
  # the joint fit of a product model refuses in terms of `vcov_fun`, which fit_mediation() does not have
  if (se_type == "sandwich" && length(.find_product_terms(c(fits_m, list(fit_y)), c(treatment, mediator))) > 0L) {
    # first the checks of the joint fit itself, so that only a call that runs is advised
    suppressMessages(suppressWarnings(extract(stats::vcov)))
    stop("se_type = \"sandwich\" is not supported for several mediators with a treatment-by-mediator product. Use ",
         "se_type = \"model\", or bootstrap_mediation(method = \"nonparametric\").", call. = FALSE)
  }

  extract(if (se_type == "sandwich") .vcov_hc3 else stats::vcov)
}


#' Row numbers selected by a glm `subset` argument
#'
#' Resolves `subset` against the rows of `data` by indexing them, as
#' [stats::model.frame()] does (a logical, positive or negative integer, or
#' row-name vector), and returns the selected row numbers in order. A repeated
#' index repeats the row; `NA` entries and out-of-range indices select nothing.
#'
#' @param subset The evaluated `subset` argument.
#' @param data Data frame the subset indexes.
#' @return Integer vector of row numbers of `data`.
#' @keywords internal
#' @noRd
.subset_rows <- function(subset, data) {
  idx <- seq_len(nrow(data))
  names(idx) <- rownames(data)
  selected <- unname(idx[subset])
  selected[!is.na(selected)]
}


#' HC3 Covariance Matrix From the QR Decomposition of the Fit
#'
#' The estimator of `sandwich::vcovHC(type = "HC3")`. That function multiplies three matrices,
#' `(X'WX)^-1 X'DX (X'WX)^-1`, and loses about twice as many digits as `stats::vcov()`: with a raw year and its square
#' the result is no longer symmetric or positive semidefinite. With `sqrt(W) X = QR` the same matrix is `A A'` with
#' `A = R^-1 Q' diag(e / (1 - h))` (`e` the weighted working residuals, `h` the leverages), which is both by
#' construction and as accurate as `stats::vcov()`. Rows with weight 0 have no part in the fit and are left out.
#'
#' @param model A fitted `glm`.
#' @return Covariance matrix of the coefficients; all `NaN`, with a warning, when an observation has leverage 1.
#' @keywords internal
#' @noRd
.vcov_hc3 <- function(model) {
  k <- seq_len(model$rank)
  q <- qr.Q(model$qr)[, k, drop = FALSE]
  rest <- 1 - rowSums(q^2)
  e <- sqrt(model$weights) * model$residuals
  # glm() leaves rows with weight 0 out of the decomposition. Its row names are those of the model matrix; the residuals
  # can have others, from the response.
  if (nrow(q) != length(e)) e <- e[match(rownames(model$qr$qr), rownames(stats::model.matrix(model)))]
  v <- tcrossprod(backsolve(qr.R(model$qr)[k, k, drop = FALSE], t(q * (e / rest))))
  # rounding leaves up to about 1e-14 of an exact 0
  if (any(rest < 1e-13)) {
    warning("HC3 standard errors are undefined, because the model fits these observations exactly (leverage 1): ",
            paste(names(e)[rest < 1e-13], collapse = ", "), ".", call. = FALSE)
    v[] <- NaN
  } else if (any(rest < 1e-10)) {
    warning("HC3 standard errors are numerically unstable, because the leverage of these observations is close to 1: ",
            paste(names(e)[rest < 1e-10], collapse = ", "), ".", call. = FALSE)
  }
  # as stats::vcov(): NA for a term that could not be estimated
  nm <- names(model$coefficients)
  out <- matrix(NA_real_, length(nm), length(nm), dimnames = list(nm, nm))
  out[model$qr$pivot[k], model$qr$pivot[k]] <- v
  out
}
