# S7 Method for Extracting Mediation Structure from lm/glm Models
#
# This file implements extract_mediation() methods for:
# - lm (linear models)
# - glm (generalized linear models)
#
# The extraction follows the simple mediation pattern:
#   X -> M -> Y  # nolint: commented_code_linter.
# where:
#   - Mediator model: M ~ X + covariates
#   - Outcome model: Y ~ X + M + covariates

# Define S7 class wrappers for lm and glm
# These are needed for S7 method dispatch on S3 classes
lm_class <- S7::new_S3_class("lm")
glm_class <- S7::new_S3_class("glm")


#' Extract Mediation Structure from lm Model
#'
#' @param object Fitted lm model. For simple mediation this is the mediator
#'   model (`M ~ X + covariates`); for serial mediation it is the first
#'   mediator model (`M1 ~ X + covariates`).
#' @param model_y Fitted lm or glm model for the outcome (`Y ~ X + M + covariates`).
#'   For serial chains, include every mediator, not only the last:
#'   `Y ~ X + M1 + ... + Mk + covariates`. Only `Mk`'s coefficient becomes the
#'   `b` path, but omitting an earlier mediator that also affects `Y` biases it.
#' @param treatment Character: name of the treatment variable
#' @param mediator Character: name of the mediator variable for simple mediation
#'   (`X -> M -> Y`), OR an ordered character vector of length >= 2 for serial
#'   or parallel mediation. When a vector is supplied the method returns a
#'   [SerialMediationData], [ParallelMediationData], or [JointMediationData]
#'   object instead of [MediationData].
#' @param mediator_models List of fitted lm/glm models for mediators 2..k (the
#'   `M2 ~ M1 + ...`, ..., `Mk ~ M(k-1) + ...` regressions), in chain order.
#'   Required whenever `mediator` has length >= 2 (serial or parallel); must
#'   have length `length(mediator) - 1`.
#' @param outcome Character: name of the outcome variable (optional, auto-detected)
#' @param data Data frame: original data (optional, extracted from model if available).
#'   Rows the models dropped for missing values are removed from the stored `@data`,
#'   and `@n_obs` counts the rows the models used.
#' @param ... Additional arguments (ignored)
#'
#' @return A [MediationData] object; an [InteractionMediationData] object when
#'   a single mediator's outcome model has a treatment-by-mediator term; a
#'   [SerialMediationData] or [ParallelMediationData] object when `mediator`
#'   has length >= 2; or a [JointMediationData] object when it has length >= 2
#'   and the outcome model has a treatment-by-mediator term.
#'
#' @details
#' This method extracts mediation structure from separately-fitted linear
#' models. For simple mediation it uses two models:
#' 1. Mediator model: `M ~ X + covariates`
#' 2. Outcome model: `Y ~ X + M + covariates`
#'
#' For serial mediation (`mediator` length >= 2) it uses `k + 1` models: the
#' first mediator model in `object`, mediators 2..k in `mediator_models`, and
#' the outcome model in `model_y`. See [SerialMediationData].
#'
#' With two or more mediators, a treatment-by-mediator product in the outcome
#' model (written with `:` or `*`, e.g. `Y ~ X * M2 + M1 + C`) returns a
#' [JointMediationData] object with the joint natural effects of the mediators
#' instead; `m_star` is then a scalar or a vector named by the interacting
#' mediators. Every other product (in a mediator model, between mediators,
#' three-way, with a covariate, or inside a function such as `I(X * M)`) errors.
#'
#' The method extracts:
#' - Path coefficients (`a`, `b`, `c'`; plus `d1..d{k-1}` for serial chains)
#' - Combined parameter vector and variance-covariance matrix
#' - Residual standard deviations (for Gaussian models)
#' - Variable names and metadata
#'
#' ## Covariance contract and lm-vs-lavaan divergence
#'
#' The combined `vcov` is **block-diagonal across separately-fitted equations**,
#' so `cov(a, b)`, `cov(a, d_i)`, `cov(d_i, b)` are stored as zero. For OLS this
#' is exact when each later equation contains every regressor of the earlier one
#' (simple, serial, four-way). Parallel mediators are the exception: the blocks
#' between their equations, and so between their `a` paths, are estimated
#' (`R/residual-cov.R`). [JointMediationData] stores the full stacked
#' OLS covariance. The covariance
#' *within* the outcome equation is preserved, so `cov(b, c')` (and, in serial
#' chains, the joint covariance among outcome-equation terms) is non-zero.
#'
#' For the *same data*, a single lavaan `sem()` fit estimates all equations
#' jointly and yields the **full** (non-block-diagonal) covariance among chain
#' paths. Consequently the indirect-effect standard error / CI computed from an
#' lm chain will generally differ from (and is often tighter than) the lavaan
#' fit. This is correct given the different estimators, but downstream consumers
#' must be aware that the engine choice changes the CI for identical data.
#'
#' @examples
#' \dontrun{
#' # Simulate data
#' set.seed(123)
#' n <- 200
#' X <- rnorm(n)
#' M <- 0.5 * X + rnorm(n)
#' Y <- 0.3 * M + 0.2 * X + rnorm(n)
#' data <- data.frame(X = X, M = M, Y = Y)
#'
#' # Fit models
#' fit_m <- lm(M ~ X, data = data)
#' fit_y <- lm(Y ~ X + M, data = data)
#'
#' # Extract mediation structure
#' med_data <- extract_mediation(
#'   fit_m,
#'   model_y = fit_y,
#'   treatment = "X",
#'   mediator = "M"
#' )
#'
#' # Serial chain X -> M1 -> M2 -> Y, with a direct M1 -> Y path
#' M1 <- 0.5 * X + rnorm(n)
#' M2 <- 0.2 * X + 0.5 * M1 + rnorm(n)
#' Y2 <- 0.2 * X + 0.4 * M1 + 0.3 * M2 + rnorm(n)
#' serial_data <- data.frame(X = X, M1 = M1, M2 = M2, Y = Y2)
#' fit_m1 <- lm(M1 ~ X, data = serial_data)
#' fit_m2 <- lm(M2 ~ X + M1, data = serial_data)
#' # Keep M1 in the outcome model: M1 also affects Y, so dropping it biases b
#' fit_y2 <- lm(Y ~ X + M1 + M2, data = serial_data)
#' serial <- extract_mediation(
#'   fit_m1,
#'   model_y = fit_y2,
#'   treatment = "X",
#'   mediator = c("M1", "M2"),
#'   mediator_models = list(fit_m2)
#' )
#' }
#'
#' @noRd
S7::method(extract_mediation, lm_class) <- function(
  object,
  model_y,
  treatment,
  mediator,
  mediator_models = NULL,
  outcome = NULL,
  data = NULL,
  structure = c("auto", "serial", "parallel"),
  decomposition = c("auto", "four_way", "two_way"),
  m_star = 0,
  vcov_fun = stats::vcov,
  residual_cov = "auto",
  ...) {
  .stop_on_unused_args(as.list(substitute(list(...)))[-1L], .lm_extract_args)
  .extract_lm_entry(
    object, model_y = model_y, treatment = treatment, mediator = mediator, mediator_models = mediator_models,
    outcome = outcome, data = data, structure = structure, decomposition = decomposition, m_star = m_star,
    vcov_fun = vcov_fun, m_star_supplied = !missing(m_star), residual_cov = residual_cov
  )
}


#' Extract Mediation Structure from glm Model
#'
#' @inheritParams extract_mediation
#' @noRd
S7::method(extract_mediation, glm_class) <- function(
  object,
  model_y,
  treatment,
  mediator,
  mediator_models = NULL,
  outcome = NULL,
  data = NULL,
  structure = c("auto", "serial", "parallel"),
  decomposition = c("auto", "four_way", "two_way"),
  m_star = 0,
  vcov_fun = stats::vcov,
  residual_cov = "auto",
  ...) {
  .stop_on_unused_args(as.list(substitute(list(...)))[-1L], .lm_extract_args)
  .extract_lm_entry(
    object, model_y = model_y, treatment = treatment, mediator = mediator, mediator_models = mediator_models,
    outcome = outcome, data = data, structure = structure, decomposition = decomposition, m_star = m_star,
    vcov_fun = vcov_fun, m_star_supplied = !missing(m_star), residual_cov = residual_cov
  )
}


#' The one route from fitted lm/glm models to a mediation object
#'
#' Extraction, the mark of `.mark_vcov_fun()`, and then what the user is told about the record of the result.
#'
#' @inheritParams .extract_mediation_lm_impl
#' @noRd
.extract_lm_entry <- function(object, model_y, treatment, mediator, mediator_models = NULL, outcome = NULL,
                              data = NULL, structure = c("auto", "serial", "parallel"),
                              decomposition = c("auto", "four_way", "two_way"), m_star = 0,
                              vcov_fun = stats::vcov, m_star_supplied = FALSE, residual_cov = "auto",
                              same_rows = FALSE) {
  extract <- function(vcov_fun, residual_cov, cross = TRUE) {
    .extract_mediation_lm_impl(
      model_m = object,
      model_y = model_y,
      treatment = treatment,
      mediator = mediator,
      mediator_models = mediator_models,
      outcome = outcome,
      data = data,
      structure = structure,
      decomposition = decomposition,
      m_star = m_star,
      m_star_supplied = m_star_supplied,
      vcov_fun = vcov_fun,
      residual_cov = residual_cov,
      cross = cross,
      same_rows = same_rows
    )
  }
  models <- c(list(object), if (length(mediator) > 1L) mediator_models, list(model_y))
  # The second extraction of .mark_vcov_fun() asks whether each model's own matrix is beyond double precision. It leaves
  # out the blocks between equations, and neither stops for the statement nor records it. That is right only while no
  # path writes such blocks beside a covariance function of the user.
  x <- .mark_vcov_fun(extract(vcov_fun, residual_cov), models, vcov_fun,
                      function(vcov_fun) extract(vcov_fun, "auto", cross = FALSE))
  .signal_residual_cov(.residual_cov_of(x))
  x
}


# NOT YET WRITTEN (slice B): the one message and the one warning about residual covariances that were not stated, read
# from the record. Nothing is signalled until then.
.signal_residual_cov <- function(record) invisible(NULL)


#' Internal Implementation for lm/glm Extraction
#'
#' @param model_m Fitted model for mediator
#' @param model_y Fitted model for outcome
#' @param treatment Treatment variable name
#' @param mediator Mediator variable name (scalar) or ordered mediator vector
#'   (length >= 2, serial mediation)
#' @param mediator_models List of fitted mediator models 2..k (serial only)
#' @param outcome Outcome variable name (auto-detected if NULL)
#' @param data Original data (extracted from model if NULL)
#' @param structure,decomposition,m_star See [extract_mediation()].
#' @param vcov_fun Function returning a model's coefficient covariance
#'   (default [stats::vcov()]); passed to every worker.
#' @param m_star_supplied Logical: was `m_star` given at the call site? Set by
#'   the S7 methods from `!missing(m_star)`; an unused supplied value errors.
#' @param residual_cov See [extract_mediation()]; only `"auto"` for anything but parallel mediators.
#' @param cross Fill the blocks between the mediator equations of parallel mediators, and record it?
#' @param same_rows Did the caller fit every model to the same rows?
#'
#' @return MediationData object, or SerialMediationData when `mediator` is a
#'   vector of length >= 2
#' @noRd
.extract_mediation_lm_impl <- function(
  model_m,
  model_y,
  treatment,
  mediator,
  mediator_models = NULL,
  outcome = NULL,
  data = NULL,
  structure = c("auto", "serial", "parallel"),
  decomposition = c("auto", "four_way", "two_way"),
  m_star = 0,
  vcov_fun = stats::vcov,
  m_star_supplied = FALSE,
  residual_cov = "auto",
  cross = TRUE,
  same_rows = FALSE) {

  structure <- match.arg(structure)
  decomposition <- match.arg(decomposition)
  treatment <- .plain_role(treatment)
  mediator <- .plain_role(mediator)
  outcome <- .plain_role(outcome)
  # Names of a list of models would end up in the result. A single model is no list: its names are its parts.
  if (!is.object(mediator_models)) mediator_models <- unname(mediator_models)
  .stop_on_same_role(treatment, mediator)
  .stop_on_path_offset(c(list(model_m), mediator_models, list(model_y)), c(treatment, mediator),
                       med_models = c(list(model_m), mediator_models))
  .stop_on_column_clash(c(list(model_m), mediator_models, list(model_y)), c(treatment, mediator))

  # --- Multi-mediator: dispatch on mediator arity AND structure ---
  # The lm/glm S7 methods dispatch on object class only, so the simple-vs-
  # serial-vs-parallel decision is made here. When structure = "auto" (default)
  # and there are >= 2 mediators, infer serial vs parallel from the mediator
  # models' predictors. Branch BEFORE the scalar-mediator assertion below.
  if (length(mediator) >= 2L) {
    hits <- .find_product_terms(c(list(model_m), mediator_models, list(model_y)),
                                c(treatment, mediator))
    # --- Joint branch: treatment-by-mediator products in the outcome model ---
    # Supported products route to the joint natural effects; any other product
    # errors, naming the term and its model. No-product fits skip this block.
    if (length(hits) > 0L) {
      split <- .partition_joint_products(hits, model_y, treatment, mediator)
      .stop_on_unsupported_joint_products(split$unsupported)
      med_models <- c(list(model_m), mediator_models)
      .stop_on_transformed_responses(med_models, model_y, mediator, shift = FALSE)
      .stop_on_untreated_transform(med_models, c(treatment, mediator))
      .warn_nonlinear_paths(list(model_y), c(treatment, mediator))
      structure <- .check_joint_fit(med_models, model_y, treatment, mediator,
                                    structure, decomposition, vcov_fun)
      # .check_joint_fit() reads the term labels; an offset with the outcome is found here
      .stop_on_wrong_arrows(med_models, model_y, mediator, structure)
      # Only parallel mediators have pairs to state: NULL for a chain, which gets no record
      statement <- if (structure == "parallel") {
        .parse_residual_cov(residual_cov, mediator)
      } else {
        .stop_on_residual_cov(residual_cov, "these mediators form a chain")
      }
      .stop_on_product_clash(med_models, model_y, treatment, split$interactions)
      m_star <- .normalize_joint_m_star(m_star, split$interactions, m_star_supplied)
      return(.extract_joint_mediation_lm(
        med_models   = med_models,
        model_y      = model_y,
        treatment    = treatment,
        mediators    = mediator,
        structure    = structure,
        interactions = split$interactions,
        m_star       = m_star,
        outcome      = outcome,
        data         = data,
        statement    = statement
      ))
    }
    if (m_star_supplied) .stop_on_unused_m_star(treatment, mediator[1L])
    if (structure == "auto") {
      if (is.null(mediator_models)) {
        stop(paste0(
          "Multi-mediator extraction (length(mediator) >= 2) requires ",
          "'mediator_models'. Provide the M2..Mk models, or set ",
          "structure = 'serial' / 'parallel' explicitly."
        ), call. = FALSE)
      }
      med_models <- c(list(model_m), mediator_models)
      structure <- .classify_multimediator_structure(med_models, mediator, treatment, model_y)
    }
    med_models <- c(list(model_m), mediator_models)
    .stop_on_transformed_responses(med_models, model_y, mediator)
    .stop_on_wrong_arrows(med_models, model_y, mediator, structure)
    .warn_nonlinear_paths(c(med_models, list(model_y)), c(treatment, mediator))
    if (structure == "serial") {
      .stop_on_residual_cov(residual_cov, "these mediators form a chain")
      return(.extract_serial_mediation_lm(
        object          = model_m,
        mediator_models = mediator_models,
        model_y         = model_y,
        treatment       = treatment,
        mediators       = mediator,
        outcome         = outcome,
        data            = data,
        vcov_fun        = vcov_fun
      ))
    }
    return(.extract_parallel_mediation_lm(
      object          = model_m,
      mediator_models = mediator_models,
      model_y         = model_y,
      treatment       = treatment,
      mediators       = mediator,
      outcome         = outcome,
      data            = data,
      vcov_fun        = vcov_fun,
      statement       = .parse_residual_cov(residual_cov, mediator),
      cross           = cross,
      same_rows       = same_rows
    ))
  }

  # --- Single mediator with treatment x mediator interaction (Extension B) ---
  # Detect an X:M product term in the outcome model. When present (and not
  # explicitly disabled via decomposition = "two_way"), route to the four-way
  # decomposition worker; otherwise fall through to the standard simple path so
  # the no-interaction behavior is unchanged.
  .stop_on_residual_cov(residual_cov, "this model has one mediator")
  wrapped <- .find_wrapped_products(list(model_m, model_y),
                                    c(treatment, mediator), require_all = TRUE)
  if (length(wrapped) > 0L) {
    stop(paste0(
      "Found function-wrapped treatment-by-mediator product term(s): ",
      paste(wrapped, collapse = ", "), ". medfit recognizes the product only ",
      "when written with ':' or '*' (e.g. ", treatment, " * ", mediator,
      "); otherwise it is treated as an unrelated covariate and the effects ",
      "ignore the interaction. Rewrite the term with ':' or '*'."
    ), call. = FALSE)
  }

  .stop_on_transformed_product(model_y, c(treatment, mediator), paste0("write it as ", treatment, ":", mediator, "."))
  int_term <- .find_interaction_term(model_y, treatment, mediator)
  .stop_on_other_response(model_m, model_y, mediator, shift = decomposition == "two_way" || is.na(int_term))
  .stop_on_wrong_arrows(list(model_m), model_y, mediator)
  if (decomposition != "two_way" && !is.na(int_term)) .stop_on_untreated_transform(list(model_m), treatment)
  .warn_moderated_paths(list(model_m, model_y), treatment, mediator)
  .warn_nonlinear_paths(list(model_m, model_y), c(treatment, mediator))

  if (decomposition == "four_way" && is.na(int_term)) {
    stop(
      sprintf("decomposition = 'four_way' requires an interaction term ('%s:%s') in 'model_y'.",
              treatment, mediator),
      call. = FALSE
    )
  }
  if (decomposition != "two_way" && !is.na(int_term)) {
    .stop_on_product_clash(list(model_m), model_y, treatment, mediator)
    return(.extract_interaction_mediation_lm(
      model_m = model_m, model_y = model_y, treatment = treatment,
      mediator = mediator, int_term = int_term, outcome = outcome,
      data = data, m_star = m_star, vcov_fun = vcov_fun
    ))
  }
  if (m_star_supplied) .stop_on_unused_m_star(treatment, mediator)

  # --- Input Validation (using checkmate for fail-fast defensive programming) ---

  # Validate model_y is provided and is correct type
  checkmate::assert_multi_class(
    model_y,
    classes = c("lm", "glm"),
    .var.name = "model_y"
  )

  # Validate treatment and mediator are single character strings
  checkmate::assert_string(treatment, .var.name = "treatment")
  checkmate::assert_string(mediator, .var.name = "mediator")

  # Validate outcome if provided
  checkmate::assert_string(outcome, null.ok = TRUE, .var.name = "outcome")

  # Validate data if provided
  checkmate::assert_data_frame(data, null.ok = TRUE, .var.name = "data")

  # Get coefficient names from models
  coef_m <- stats::coef(model_m)
  coef_y <- stats::coef(model_y)

  # Check treatment exists in mediator model
  checkmate::assert_choice(
    treatment,
    choices = names(coef_m),
    .var.name = "treatment in mediator model"
  )

  # Check treatment exists in outcome model
  checkmate::assert_choice(
    treatment,
    choices = names(coef_y),
    .var.name = "treatment in outcome model"
  )

  # Check mediator exists in outcome model
  checkmate::assert_choice(
    mediator,
    choices = names(coef_y),
    .var.name = "mediator in outcome model"
  )

  # --- Extract Path Coefficients ---

  # a path: effect of X on M
  a_path <- unname(coef_m[treatment])

  # b path: effect of M on Y (controlling for X)
  b_path <- unname(coef_y[mediator])

  # c' path: direct effect of X on Y (controlling for M)
  c_prime <- unname(coef_y[treatment])

  # --- Determine Outcome Variable Name ---

  if (is.null(outcome)) {
    # Extract from model formula
    outcome <- .get_response_var(model_y)
  }

  # --- Extract Variance-Covariance Matrices ---

  # vcov_fun defaults to stats::vcov (model-based); fit_mediation(se_type =
  # "sandwich") passes .vcov_hc3 for heteroskedasticity-consistent SEs.
  vcov_m <- vcov_fun(model_m)
  vcov_y <- vcov_fun(model_y)

  # Create combined parameter vector with named elements
  # Structure: mediator model params, then outcome model params
  # Use prefixes to avoid name collisions
  names_m <- paste0("m_", names(coef_m))
  names_y <- paste0("y_", names(coef_y))

  estimates <- c(coef_m, coef_y)
  names(estimates) <- c(names_m, names_y)

  # Add convenient aliases for key paths
  estimates["a"] <- a_path
  estimates["b"] <- b_path
  estimates["c_prime"] <- c_prime

  # Build the block-diagonal SOURCE covariance of the two regressions. The
  # mediator and outcome equations are estimated separately, so their estimates
  # are independent by construction and the cross blocks are zero.
  n_m <- length(coef_m)
  n_y <- length(coef_y)
  n_src <- n_m + n_y

  vcov_src <- matrix(
    0,
    nrow = n_src, ncol = n_src,
    dimnames = list(c(names_m, names_y), c(names_m, names_y))
  )
  vcov_src[seq_len(n_m), seq_len(n_m)] <- vcov_m
  vcov_src[(n_m + 1):n_src, (n_m + 1):n_src] <- vcov_y

  # Map each alias to its source coefficient (by prefixed name) and expand with
  # FULL row/column copies via the shared helper. Copying the whole source
  # row/column -- not just the diagonal variance -- preserves cov(b, c_prime),
  # since b (y_mediator) and c_prime (y_treatment) share the outcome equation.
  # cov(a, b) stays 0 because a lives in the mediator block (block-diagonal).
  source_idx <- c(
    a = which(rownames(vcov_src) == paste0("m_", treatment)),
    b = which(rownames(vcov_src) == paste0("y_", mediator)),
    c_prime = which(rownames(vcov_src) == paste0("y_", treatment))
  )
  vcov_combined <- .expand_vcov_with_aliases(
    vcov_src,
    source_idx = source_idx,
    aliases_to_add = c("a", "b", "c_prime")
  )

  # --- Extract Residual Standard Deviations ---

  sigma_m <- .extract_sigma(model_m)
  sigma_y <- .extract_sigma(model_y)

  # --- Extract GLM Families ---
  # stats::family() works on both lm (returns gaussian) and glm fits.
  family_m <- stats::family(model_m)
  family_y <- stats::family(model_y)

  # --- Extract Data ---

  # Rows the models used, not rows supplied: `data` may hold incomplete rows
  # that glm() dropped.
  used <- .used_rows(list(model_m, model_y), data)
  equations <- .equation_records(list(model_m, model_y), data, used)
  data <- used$data
  n_obs <- used$n_obs

  # --- Get Predictor Names ---

  # Drop the intercept by name: a model fitted without one (`M ~ 0 + X`) has
  # no intercept to drop, and position 1 is then a real predictor.
  mediator_predictors <- names(coef_m)[names(coef_m) != "(Intercept)"]
  outcome_predictors <- names(coef_y)[names(coef_y) != "(Intercept)"]

  # --- Determine Source Package ---

  is_glm <- vapply(list(model_m, model_y), inherits, logical(1), what = "glm")
  source_package <- if (any(is_glm)) "stats::glm" else "stats::lm"

  # --- Check Convergence ---

  converged <- .models_converged(list(model_m, model_y))

  # --- Create MediationData Object ---

  MediationData(
    a_path = a_path,
    b_path = b_path,
    c_prime = c_prime,
    estimates = estimates,
    vcov = vcov_combined,
    sigma_m = sigma_m,
    sigma_y = sigma_y,
    family_m = family_m,
    family_y = family_y,
    treatment = treatment,
    mediator = mediator,
    outcome = outcome,
    mediator_predictors = mediator_predictors,
    outcome_predictors = outcome_predictors,
    data = data,
    n_obs = as.integer(n_obs),
    converged = converged,
    source_package = source_package,
    equations = equations
  )
}


#' Did every model of an lm/glm extraction converge?
#'
#' Each model is checked on its own (#822). A plain `lm` has no `converged` element and needs none; a `glm`, and an
#' iterative subclass of `lm` such as `MASS::rlm`, must have it `TRUE`.
#'
#' @param models List of fitted models
#' @return Logical scalar
#' @keywords internal
#' @noRd
.models_converged <- function(models) {
  all(vapply(models, function(m) {
    if (inherits(m, "glm") || !is.null(m[["converged"]])) isTRUE(m[["converged"]]) else TRUE
  }, logical(1)))
}


#' Find product terms involving the treatment or a mediator
#'
#' Scans each model's `terms()` for interaction terms (order > 1) with at least
#' one component in `vars`, plus function-wrapped products such as
#' `I(X * M1)` (see `.find_wrapped_products()`). Products among covariates alone
#' are allowed. Returns `"<response>: <term>"` labels, or `character(0)` when
#' none are found.
#'
#' @param models List of fitted lm/glm models (`NULL` entries are skipped).
#' @param vars Character vector: treatment and mediator names.
#' @noRd
.find_product_terms <- function(models, vars) {
  hits <- character(0)
  for (mod in models) {
    if (is.null(mod)) next
    tt <- stats::terms(mod)
    labs <- attr(tt, "term.labels")[attr(tt, "order") > 1L]
    involved <- vapply(strsplit(labs, ":", fixed = TRUE),
                       function(parts) any(parts %in% vars), logical(1))
    if (any(involved)) {
      resp <- deparse(stats::formula(mod)[[2L]])
      hits <- c(hits, paste0(resp, ": ", labs[involved]))
    }
  }
  unique(c(hits, .find_wrapped_products(models, vars)))
}


#' Variables of each term, and those behind the treatment and mediator
#'
#' Read from the design, not from pasted names: a factor treatment `arm` has the
#' coefficient `armB`, and a name or level can itself hold a colon.
#'
#' @param model Fitted lm/glm model.
#' @param coefs Coefficient names (treatment, mediator).
#' @return `NULL` when no term holds two variables or the design cannot be
#'   rebuilt; else a list: `labels`, `vars` (per term, as in the formula),
#'   `path` (the variables behind `coefs`), `mm` (the design) and `assign`.
#' @noRd
.design_terms <- function(model, coefs) {
  tt <- stats::terms(model)
  labels <- attr(tt, "term.labels")
  if (!any(vapply(labels, function(l) length(unique(all.vars(str2lang(l)))) > 1L, logical(1)))) return(NULL)
  mm <- tryCatch(stats::model.matrix(model), error = function(e) NULL)
  if (is.null(mm)) return(NULL)
  used <- attr(tt, "factors") != 0
  vars <- lapply(seq_along(labels), function(j) rownames(used)[used[, j]])
  behind <- attr(mm, "assign")[match(coefs, colnames(mm))]
  behind <- unlist(vars[behind[!is.na(behind) & behind > 0L]])
  list(labels = labels, vars = vars, path = unique(behind), mm = mm, assign = attr(mm, "assign"))
}


#' Warn that the paths hold where a covariate is 0 (one mediator, #797)
#'
#' With a product such as `X:C` or `M:C`, the main coefficients are the paths at
#' `C = 0`. These are also the average when every design column of `C` has mean
#' 0, so a centered covariate with a main effect gives no warning. The condition
#' class `medfit_moderated_path` lets the bootstraps tell this advisory from a
#' failed refit.
#'
#' @param models List of the mediator and the outcome model.
#' @param treatment,mediator Coefficient names.
#' @return `NULL`, invisibly.
#' @noRd
.warn_moderated_paths <- function(models, treatment, mediator) {
  hits <- unlist(lapply(models, function(model) {
    des <- .design_terms(model, c(treatment, mediator))
    if (is.null(des)) return(NULL)
    raw <- unlist(lapply(c(treatment, mediator), .variables_behind, model = model))
    form <- vapply(unique(unlist(des$vars)), .path_form, "", path = des$path, raw = raw)
    linear <- union(des$path, names(form)[form == "affine"])
    w <- stats::model.weights(stats::model.frame(model)) %||% rep(1, nrow(des$mm))
    moderated <- vapply(des$vars, function(v) {
      other <- setdiff(v, linear)
      if (length(v) < 2L || length(other) %in% c(0L, length(v))) return(FALSE)
      columns <- des$mm[, des$assign %in% match(other, des$labels), drop = FALSE]
      length(v) > 2L || !.is_centered(columns, w)
    }, logical(1))
    # Other functions of a path variable are left to `.warn_nonlinear_paths()`.
    found <- des$labels[moderated | des$labels %in% setdiff(names(form)[form == "product"], des$path)]
    if (length(found) > 0L) {
      paste0(paste0("`", found, "`", collapse = ", "), " in the model for '", .get_response_var(model), "'")
    }
  }))
  if (length(hits) > 0L) {
    warning(warningCondition(paste0(
      "The paths are those where the covariate is 0 (a factor with the default contrasts: at its reference level), ",
      "not averages over the data, because of ", paste(hits, collapse = ", "), ". Center the covariate to get the ",
      "paths at its mean."
    ), class = "medfit_moderated_path"))
  }
  invisible(NULL)
}


#' Mediator design with treatment-by-covariate columns at no treatment (#797)
#'
#' Only the columns of terms that combine the treatment with another variable
#' change; the other rows and columns, including those of a third arm, keep
#' their values.
#'
#' @param model Mediator model.
#' @param treatment Treatment coefficient name.
#' @param mm Its design matrix, or `NULL`.
#' @return `mm`, changed where needed.
#' @noRd
.untreated_products <- function(model, treatment, mm) {
  des <- .design_terms(model, treatment)
  if (is.null(mm) || is.null(des) || length(des$path) != 1L) return(mm)
  products <- which(vapply(des$vars, function(v) length(v) > 1L && des$path %in% v, logical(1)))
  columns <- which(des$assign %in% products)
  if (length(columns) == 0L) return(mm)

  tt <- stats::terms(model)
  frame <- stats::model.frame(model)
  k <- match(des$path, rownames(attr(tt, "factors")))
  x <- frame[[k]]
  if (is.numeric(x)) {
    x[] <- 0
  } else {
    # The arm whose contrast columns are all 0; sum contrasts have none, and there the treatment column is set to 0.
    main <- des$assign == des$assign[match(treatment, colnames(mm))]
    reference <- which(rowSums(abs(mm[, main, drop = FALSE])) == 0)
    if (length(reference) == 0L) {
      mm[, columns] <- 0
      return(mm)
    }
    if (!is.logical(x)) x <- factor(x, levels = model$xlevels[[names(frame)[k]]])
    x[mm[, treatment] != 0] <- x[reference[1L]]
  }
  frame[[k]] <- x
  untreated <- stats::model.matrix(tt, frame, contrasts.arg = model$contrasts)
  mm[, columns] <- untreated[, columns]
  mm
}


# Do all columns have mean 0, with or without the weights `w`? No column (no main effect): FALSE.
.is_centered <- function(columns, w) {
  if (ncol(columns) == 0L) return(FALSE)
  small <- 1e-8 * apply(abs(columns), 2L, max)
  all(abs(colMeans(columns)) <= small) || all(abs(colSums(columns * w) / sum(w)) <= small)
}


#' Find function-wrapped product terms
#'
#' A product written inside a function call, such as `I(X * M)`, is a single
#' order-1 term, so the `":"`-based scans miss it and the product is treated as
#' an unrelated covariate. This flags order-1 terms whose variables (via
#' [all.vars()]) include at least two distinct names and involve `vars`: any of
#' them by default, or all of them when `require_all = TRUE`. Single-variable
#' transforms such as `I(X^2)` or `log(C)` are not flagged. Products precomputed
#' as a data column cannot be detected from the formula.
#'
#' @param models List of fitted lm/glm models (`NULL` entries are skipped).
#' @param vars Character vector: treatment and mediator names.
#' @param require_all Logical: flag only terms involving every name in `vars`.
#' @return `"<response>: <term>"` labels, or `character(0)`.
#' @noRd
.find_wrapped_products <- function(models, vars, require_all = FALSE) {
  hits <- character(0)
  for (mod in models) {
    if (is.null(mod)) next
    tt <- stats::terms(mod)
    labs <- attr(tt, "term.labels")[attr(tt, "order") == 1L]
    wrapped <- vapply(labs, function(lab) {
      term_vars <- tryCatch(unique(all.vars(str2lang(lab))),
                            error = function(e) character(0))
      if (length(term_vars) < 2L) return(FALSE)
      if (require_all) all(vars %in% term_vars) else any(term_vars %in% vars)
    }, logical(1))
    if (any(wrapped)) {
      resp <- deparse(stats::formula(mod)[[2L]])
      hits <- c(hits, paste0(resp, ": ", labs[wrapped]))
    }
  }
  unique(hits)
}


#' Error when a multi-mediator model carries product terms
#'
#' Serial and parallel extraction estimate main-effect paths only, so a
#' product term involving the treatment or a mediator would otherwise be
#' ignored silently. Shared by the lm/glm and lavaan engines.
#'
#' @param hits Character vector of offending terms (from
#'   `.find_product_terms()` or `.find_product_terms_lavaan()`).
#' @noRd
.stop_on_multimediator_products <- function(hits) {
  if (length(hits) == 0L) return(invisible(NULL))
  stop(paste0(
    "Multi-mediator (serial or parallel) extraction does not support product ",
    "terms involving the treatment or a mediator, including function-wrapped ",
    "terms such as I(X * M) that combine one with another variable; found: ",
    paste(hits, collapse = ", "), ". These paths would be reported as main ",
    "effects that ignore the interaction. Refit without the product term(s), ",
    "or use a single mediator (whose X:M interaction is supported via the ",
    "four-way decomposition)."
  ), call. = FALSE)
}


#' Error when `m_star` was supplied but no four-way decomposition is run
#'
#' `m_star` only enters the four-way decomposition, which needs a single
#' mediator and a treatment-by-mediator product. A value supplied for any other
#' fit would be dropped silently, so refuse it. The check keys on whether the
#' argument was given at the call site, as in [fit_mediation()].
#'
#' @param treatment,mediator Variable names, used in the suggested formula.
#' @noRd
.stop_on_unused_m_star <- function(treatment, mediator) {
  stop(paste0(
    "`m_star` applies only when the outcome model has a treatment-by-mediator ",
    "term (e.g. ", treatment, " * ", mediator, ") that is not disabled by ",
    "decomposition = 'two_way'. Drop `m_star`, or add the interaction term."
  ), call. = FALSE)
}


#' Locate a treatment-by-mediator interaction term in an outcome model
#'
#' Returns the coefficient name of the `X:M` product term in `model_y`, trying
#' both orderings (`treatment:mediator` and `mediator:treatment`, since the
#' formula order determines which `lm()`/`glm()` emits). Returns `NA_character_`
#' when no interaction term is present.
#'
#' @noRd
.find_interaction_term <- function(model_y, treatment, mediator) {
  nms <- names(stats::coef(model_y))
  cand <- c(paste0(treatment, ":", mediator), paste0(mediator, ":", treatment))
  hit <- cand[cand %in% nms]
  if (length(hit) >= 1L) hit[1] else NA_character_
}


#' Extract Treatment-Mediator Interaction Structure from lm/glm Models
#'
#' @description
#' Internal worker for the four-way (VanderWeele 2014) branch of the lm/glm
#' [extract_mediation()] method. Invoked by `.extract_mediation_lm_impl()` when a
#' single mediator's outcome model carries an `X:M` term. Builds an
#' `InteractionMediationData` object for continuous `Y` and `M` with binary
#' treatment (0 -> 1) and reference mediator level `m_star`.
#'
#' @details
#' With mediator model \eqn{M = \beta_0 + \beta_1 X + \beta_2^\top C}{M = b0 + b1*X + b2'C}
#' and outcome model
#' \eqn{Y = \theta_0 + \theta_1 X + \theta_2 M + \theta_3 XM + \dots}{Y = t0 + t1*X + t2*M + t3*XM + ...}
#' the components are CDE = \eqn{\theta_1 + \theta_3 m^*}{t1 + t3*m*},
#' INTref = \eqn{\theta_3 (E[M\mid X=0] - m^*)}{t3*(E[M|X=0] - m*)},
#' INTmed = \eqn{\theta_3 \beta_1}{t3*b1}, PIE = \eqn{\theta_2 \beta_1}{t2*b1},
#' where \eqn{E[M\mid X=0]}{E[M|X=0]} evaluates covariates (and an offset) at their sample means.
#' The combined `vcov` is block-diagonal across the two separately-fitted
#' equations and named with the aliases `a`, `b`, `c_prime`, `theta3`, `b0`.
#'
#' @param int_term Character: the interaction coefficient name in `model_y`
#'   (from `.find_interaction_term()`).
#' @param m_star Numeric scalar reference mediator level.
#' @param vcov_fun Function returning a model's coefficient covariance
#'   (default [stats::vcov()]), e.g. a sandwich estimator.
#' @inheritParams .extract_serial_mediation_lm
#' @return An `InteractionMediationData` object.
#' @noRd
.extract_interaction_mediation_lm <- function( # nolint: object_length_linter.
  model_m,
  model_y,
  treatment,
  mediator,
  int_term,
  outcome = NULL,
  data = NULL,
  m_star = 0,
  vcov_fun = stats::vcov) {

  # --- Input validation ---
  checkmate::assert_multi_class(model_m, c("lm", "glm"), .var.name = "object")
  checkmate::assert_multi_class(model_y, c("lm", "glm"), .var.name = "model_y")
  checkmate::assert_string(treatment, .var.name = "treatment")
  checkmate::assert_string(mediator, .var.name = "mediator")
  checkmate::assert_number(m_star, .var.name = "m_star")

  # MVP: continuous (Gaussian) mediator and outcome only -- the linear four-way
  # formulas do not hold for non-Gaussian links (binary/survival Y are a planned
  # extension, see the interaction spec).
  non_gaussian <- function(m) {
    inherits(m, "glm") && !identical(stats::family(m)$family, "gaussian")
  }
  if (non_gaussian(model_m) || non_gaussian(model_y)) {
    stop(paste0("Four-way decomposition currently supports continuous (Gaussian) ",
                "mediator and outcome only; non-Gaussian models are not yet supported."),
         call. = FALSE)
  }
  # The linear four-way formulas also need the identity link: a Gaussian glm
  # with, say, a log link is non-linear in the coefficients.
  non_identity <- function(m) {
    inherits(m, "glm") && !identical(stats::family(m)$link, "identity")
  }
  if (non_identity(model_m) || non_identity(model_y)) {
    links <- vapply(list(model_m, model_y), function(m) {
      if (inherits(m, "glm")) stats::family(m)$link else "identity"
    }, character(1))
    stop(paste0("Four-way decomposition requires the identity link; got ",
                "link '", links[1L], "' (mediator model) and '", links[2L],
                "' (outcome model). Refit with gaussian(link = \"identity\")."),
         call. = FALSE)
  }

  coef_m <- stats::coef(model_m)
  coef_y <- stats::coef(model_y)
  if (!treatment %in% names(coef_m)) {
    stop(sprintf("Treatment '%s' is not a predictor in the mediator model.", treatment),
         call. = FALSE)
  }
  if (!mediator %in% names(coef_y)) {
    stop(sprintf("Mediator '%s' is not a predictor in 'model_y'.", mediator),
         call. = FALSE)
  }
  if (!treatment %in% names(coef_y)) {
    stop(sprintf("Treatment '%s' is not a predictor in 'model_y'.", treatment),
         call. = FALSE)
  }

  # --- Coefficients (VanderWeele notation) ---
  beta0  <- if ("(Intercept)" %in% names(coef_m)) unname(coef_m[["(Intercept)"]]) else 0
  beta1  <- unname(coef_m[treatment])   # a path (X -> M)
  theta1 <- unname(coef_y[treatment])   # c' (X -> Y main effect)
  theta2 <- unname(coef_y[mediator])    # b  (M -> Y main effect)
  theta3 <- unname(coef_y[int_term])    # X x M interaction

  dropped <- c(treatment, mediator, int_term)[is.na(c(theta1, theta2, theta3))]
  if (length(dropped) > 0L) {
    stop("The outcome model cannot estimate ", paste(dropped, collapse = ", "),
         ", because it depends on the other terms, and the effects need it. Remove the terms it depends on and refit. ",
         "If the values of the treatment or the mediator are far from 0 compared with their spread, center them first.",
         call. = FALSE)
  }

  if (is.null(outcome)) outcome <- .get_response_var(model_y)
  if (is.null(data)) {
    data <- tryCatch(stats::model.frame(model_m), error = function(e) NULL)
  }

  # --- Reference prediction E[M | X = 0]: covariates at their sample means ---
  # Means are over the mediator model's design columns, so factor dummies
  # (e.g. Gb, Gc) and transformed terms (e.g. log(C)) are included.
  m_covs <- setdiff(names(coef_m), c("(Intercept)", treatment))
  if (anyNA(coef_m)) {
    stop("The mediator model cannot estimate ", paste(names(coef_m)[is.na(coef_m)], collapse = ", "),
         ", because it depends on the other terms, and the natural direct effect needs every term of this model. ",
         "Remove it and refit. If it is the square of a year or a date with more than two different values, center ",
         "the variable before you square it; for a covariate used only as day + I(day^2) in a model with an ",
         "intercept, poly(day, 2) also works.",
         call. = FALSE)
  }
  # With case weights (frequency, survey or IPW), the means are weighted.
  mm_m <- tryCatch(stats::model.matrix(model_m), error = function(e) NULL)
  des_m <- .design_terms(model_m, treatment)
  raw <- unlist(lapply(des_m$path, function(v) all.vars(str2lang(v))))
  wrapped_m <- .find_wrapped_products(list(model_m), c(treatment, raw))
  if (length(wrapped_m) > 0L) {
    stop("medfit cannot tell the value at no treatment of the function-wrapped term(s) ",
         paste(wrapped_m, collapse = ", "), ", which the NDE needs. Write a product with ':' or '*', such as ",
         treatment, ":C.", call. = FALSE)
  }
  mm_m <- .untreated_products(model_m, treatment, mm_m)
  w_m <- tryCatch(stats::model.weights(stats::model.frame(model_m)),
                  error = function(e) NULL)
  c_bar <- .interaction_covariate_means(data, m_covs, mm = mm_m, w = w_m)
  # An offset of the mediator model is part of the prediction (#794).
  offset_bar <- .mean_offset(model_m, w = w_m)
  ref <- .reference_mean("(Intercept)" %in% names(coef_m), c_bar, offset_bar)
  m_ref <- .reference_mean_value(ref, c(b0 = beta0, stats::setNames(coef_m, paste0("m_", names(coef_m)))))
  # Keep the exact means with @data so the delta-method gradients reuse them:
  # caller-supplied data (fit_mediation() passes the raw data) is not a model
  # frame and may hold rows the mediator model did not use.
  if (!is.null(data)) {
    attr(data, "medfit_covariate_means") <- c_bar
    # NULL clears the value of an earlier extraction whose @data is reused.
    attr(data, "medfit_mean_offset") <- if (!is.null(model_m[["offset"]])) offset_bar
    # The covariate design rows and weights, for the opt-in covariate-mean variance (`.cov_mean_variance()`).
    if (!is.null(mm_m) && all(m_covs %in% colnames(mm_m))) {
      attr(data, "medfit_covariate_rows") <- mm_m[, m_covs, drop = FALSE]
      attr(data, "medfit_weights") <- w_m
      attr(data, "medfit_offset_rows") <- model_m[["offset"]]
    }
  }

  # --- Four-way components (continuous Y, M; binary X) ---
  cde     <- theta1 + theta3 * m_star
  int_med <- theta3 * beta1
  pie     <- theta2 * beta1
  int_ref <- theta3 * (m_ref - m_star)
  nde   <- cde + int_ref
  nie   <- int_med + pie
  total <- nde + nie

  # --- Combined estimates + block-diagonal source vcov ---
  names_m <- paste0("m_", names(coef_m))
  names_y <- paste0("y_", names(coef_y))
  estimates <- c(coef_m, coef_y)
  names(estimates) <- c(names_m, names_y)

  n_m <- length(coef_m)
  n_y <- length(coef_y)
  n_src <- n_m + n_y
  vcov_src <- matrix(0, n_src, n_src,
                     dimnames = list(c(names_m, names_y), c(names_m, names_y)))
  vcov_src[seq_len(n_m), seq_len(n_m)] <- vcov_fun(model_m)
  vcov_src[(n_m + 1):n_src, (n_m + 1):n_src] <- vcov_fun(model_y)

  # Aliases a/b/c_prime/theta3 (+ b0 for the INTref intercept term).
  alias_src <- c(
    a = paste0("m_", treatment),
    b = paste0("y_", mediator),
    c_prime = paste0("y_", treatment),
    theta3 = paste0("y_", int_term)
  )
  alias_val <- c(a = beta1, b = theta2, c_prime = theta1, theta3 = theta3)
  if ("(Intercept)" %in% names(coef_m)) {
    alias_src["b0"] <- "m_(Intercept)"
    alias_val["b0"] <- beta0
  }
  resolve <- function(nm) {
    w <- which(rownames(vcov_src) == nm)
    if (length(w)) w[1] else NA_integer_
  }
  source_idx <- vapply(alias_src, resolve, integer(1))
  for (al in names(alias_val)) estimates[al] <- alias_val[[al]]
  vcov_combined <- .expand_vcov_with_aliases(
    vcov_src, source_idx = source_idx, aliases_to_add = names(alias_src)
  )

  # --- Metadata ---
  sigma_m <- .extract_sigma(model_m)
  sigma_y <- .extract_sigma(model_y)
  used <- .used_rows(list(model_m, model_y), data)
  equations <- .equation_records(list(model_m, model_y), data, used)
  data <- .store_reference_mean(used$data, ref)
  n_obs <- used$n_obs
  mediator_predictors <- names(coef_m)[names(coef_m) != "(Intercept)"]
  outcome_predictors <- names(coef_y)[names(coef_y) != "(Intercept)"]
  is_glm <- inherits(model_m, "glm") || inherits(model_y, "glm")
  source_package <- if (is_glm) "stats::glm" else "stats::lm"
  converged <- .models_converged(list(model_m, model_y))

  InteractionMediationData(
    a_path = beta1, b_path = theta2, c_prime = theta1, interaction = theta3,
    cde = cde, int_ref = int_ref, int_med = int_med, pie = pie,
    nde = nde, nie = nie, total_effect = total, m_star = m_star,
    estimates = estimates, vcov = vcov_combined,
    sigma_m = sigma_m, sigma_y = sigma_y,
    treatment = treatment, mediator = mediator, outcome = outcome,
    mediator_predictors = mediator_predictors,
    outcome_predictors = outcome_predictors,
    data = data, n_obs = as.integer(n_obs),
    converged = converged, source_package = source_package,
    equations = equations
  )
}


#' Covariate means for the reference mediator mean (four-way decomposition)
#'
#' Sample (or case-weighted) means of the mediator model's covariate design
#' columns: from `mm` when given (the extractor passes
#' `model.matrix(model_m)`), else the means
#' the extractor stored on `dat` (attribute `medfit_covariate_means`), else
#' rebuilt from a model frame's `terms` attribute, else plain numeric columns
#' of `dat` (e.g. the lavaan data matrix). Uses [mean()] per column so
#' numeric-covariate results match the column means exactly.
#'
#' @param dat Data frame (the object's `@data`), or `NULL`.
#' @param covs Covariate coefficient names (mediator model, excluding the
#'   intercept and the treatment).
#' @param mm Optional design matrix of the mediator model.
#' @param w Optional case weights over the rows of `mm`; `NULL` for unweighted
#'   means. A model frame's `(weights)` column is used when rebuilding.
#' @return Named numeric vector over `covs`.
#' @noRd
.interaction_covariate_means <- function(dat, covs, mm = NULL, w = NULL) { # nolint: object_length_linter.
  if (length(covs) == 0L) return(stats::setNames(numeric(0), character(0)))
  col_means <- function(get) {
    stats::setNames(vapply(covs, get, numeric(1), USE.NAMES = FALSE), covs)
  }
  stored <- attr(dat, "medfit_covariate_means")
  if (is.null(mm) && all(covs %in% names(stored))) return(stored[covs])
  if (is.null(mm) && !is.null(attr(dat, "terms"))) {
    w <- stats::model.weights(dat)
    mm <- tryCatch(stats::model.matrix(attr(dat, "terms"), dat),
                   error = function(e) NULL)
  }
  if (!is.null(mm) && all(covs %in% colnames(mm))) {
    if (is.null(w)) return(col_means(function(cv) mean(mm[, cv])))
    return(col_means(function(cv) sum(mm[, cv] * w) / sum(w)))
  }
  if (!is.null(dat) && all(covs %in% names(dat)) &&
        all(vapply(covs, function(cv) is.numeric(dat[[cv]]), logical(1)))) {
    return(col_means(function(cv) mean(dat[[cv]], na.rm = TRUE)))
  }
  stop("Cannot compute the covariate means for E[M | X = 0] (four-way ",
       "decomposition) for: ", paste(covs, collapse = ", "), ".", call. = FALSE)
}


#' Refuse a covariate column with the name of the treatment or a mediator
#'
#' The extractors read coefficients by name. Factor `M` with level `"1"` gives a column `M1`, which can also be a
#' mediator; the path is then read from the wrong column, or not, depending on the order of the terms. The treatment may
#' be named by its column, such as `armB` for the factor `arm`: that is no clash unless `armB` is a variable too.
#'
#' @param models List of the fitted mediator and outcome models (`NULL` or
#'   another class is left to the later checks).
#' @param variables Coefficient names of the treatment and the mediators.
#' @return `NULL`, invisibly.
#' @noRd
.stop_on_column_clash <- function(models, variables) {
  models <- Filter(function(m) inherits(m, "lm"), models)
  own <- .own_variables(models, variables)
  for (model in models) {
    cols <- names(stats::coef(model))
    tt <- stats::terms(model)
    # A factor or logical variable has no column with just its own name
    classes <- attr(tt, "dataClasses")
    numeric_terms <- setdiff(attr(tt, "term.labels"),
                             names(classes)[classes %in% c("factor", "ordered", "character", "logical")])
    .stop_column_clash(model, c(setdiff(intersect(cols, own), numeric_terms),
                                intersect(cols[duplicated(cols)], variables)))
  }
  invisible(NULL)
}


# Which names in `variables` are variables of the models, not columns of a factor such as `armB`?
.own_variables <- function(models, variables) {
  named <- lapply(models, function(m) c(attr(stats::terms(m), "term.labels"), .get_response_var(m)))
  intersect(variables, unlist(named))
}


#' Refuse column names that mislead the effects of a treatment-by-mediator product
#'
#' The covariate means are matched to the coefficients of the mediator models by name, so no two of their columns may
#' share one, such as `K2` next to a factor `K` with level `"2"`. The product column of the outcome model must belong to
#' the product: with a factor `M`, `X:M` gives a column `X:M1`.
#'
#' @param med_models List of the mediator models.
#' @param model_y Outcome model.
#' @param treatment Coefficient name of the treatment.
#' @param mediators Coefficient names of the mediators with a product.
#' @return `NULL`, invisibly.
#' @noRd
.stop_on_product_clash <- function(med_models, model_y, treatment, mediators) {
  for (model in med_models) {
    cols <- names(stats::coef(model))
    .stop_column_clash(model, cols[duplicated(cols)])
  }
  cols <- names(stats::coef(model_y))
  factors <- strsplit(attr(stats::terms(model_y), "term.labels"), ":", fixed = TRUE)
  for (mediator in mediators) {
    own <- .own_variables(c(med_models, list(model_y)), c(treatment, mediator))
    product <- intersect(cols, c(paste0(treatment, ":", mediator), paste0(mediator, ":", treatment)))
    has_term <- any(vapply(factors, function(f) length(f) == 2L && all(own %in% f), logical(1)))
    .stop_column_clash(model_y, if (has_term) intersect(product, cols[duplicated(cols)]) else product)
  }
  invisible(NULL)
}


# The error itself, when there are clashing columns
.stop_column_clash <- function(model, clash) {
  if (length(clash) == 0L) return(invisible(NULL))
  stop(paste0(
    "The ", .get_response_var(model), " model has a covariate column named ",
    paste0("`", unique(clash), "`", collapse = ", "),
    ", which is also the name of the treatment, a mediator, their product or another column. Coefficients are read by ",
    "name, so the effects could be wrong. Rename a variable or the levels of the factor, and refit."
  ), call. = FALSE)
}


#' Refuse an offset that holds the treatment or a mediator (#794, #798)
#'
#' Such an offset is part of a path, but no coefficient holds it, so the effects
#' would leave it out. Found by the variable names in the offset, never by its
#' values: an offset correlated with the treatment is legitimate. For a term of
#' several variables, such as `log(P / pop)`, the names cannot tell the mediator
#' from a covariate, so only an offset with all of them is refused.
#'
#' @param models List of the fitted mediator and outcome models (`NULL` or
#'   another class is left to the later checks).
#' @param variables Coefficient names of the treatment and the mediators.
#' @param med_models Models of the mediators, in the order of `variables` after
#'   the treatment. The outcome model can have a copy of a mediator, such as a
#'   centered one, so the response counts as the mediator too.
#' @return `NULL`, invisibly.
#' @noRd
.stop_on_path_offset <- function(models, variables, med_models = NULL) {
  models <- Filter(function(model) inherits(model, c("lm", "merMod")), models)
  used <- lapply(models, function(model) {
    tt <- stats::terms(model)
    terms <- as.list(attr(tt, "variables"))[-1L][attr(tt, "offset")]
    unlist(lapply(c(terms, stats::getCall(model)$offset), .named_variables))
  })
  if (!any(lengths(used) > 0L)) return(invisible(NULL))
  behind <- .path_sets(models, variables)
  for (j in seq_len(min(length(med_models), length(variables) - 1L))) {
    response <- if (inherits(med_models[[j]], "lm")) .single_variable(.response_expr(med_models[[j]]))
    if (!is.null(response)) behind[[j + 1L]] <- c(behind[[j + 1L]], list(response))
  }
  for (i in seq_along(models)) {
    bad <- variables[vapply(behind, function(sets) {
      any(vapply(sets, function(v) all(v %in% used[[i]]), logical(1)))
    }, logical(1))]
    if (length(bad) > 0L) {
      .abort_path_offset(paste0("The model for '", .get_response_var(models[[i]]), "' has an offset that"), bad)
    }
  }
  invisible(NULL)
}

#' Variables behind each path coefficient, as one set per model that has it
#' @noRd
.path_sets <- function(models, variables) {
  lapply(variables, function(v) {
    sets <- Filter(length, lapply(models, .variables_behind, coef = v))
    if (length(sets) > 0L) sets else list(v)
  })
}

#' Terms with a transform of the treatment or a mediator (#807)
#'
#' Such a term, `I(M^2)` next to `M`, changes with the variable, but the effects
#' read the main coefficient only. Terms without a coefficient (aliased) do not
#' count, nor do products with a covariate that are linear in the variable, such
#' as `I(M * C)`: `.warn_moderated_paths()` reports those.
#'
#' @param models List of fitted models (other classes are skipped).
#' @param variables Coefficient names of the treatment and the mediators.
#' @return Data frame with one row per term: `response`, `label`, and `product`,
#'   `TRUE` when the term holds two path variables in a form other than `X:M`.
#' @noRd
.nonlinear_terms <- function(models, variables) {
  none <- data.frame(response = character(), label = character(), product = logical())
  models <- Filter(function(model) inherits(model, c("lm", "merMod")), models)
  has_call <- vapply(models, function(model) {
    any(vapply(as.list(attr(stats::terms(model), "variables"))[-1L], is.call, logical(1)))
  }, logical(1))
  if (!any(has_call)) return(none)
  sets <- .path_sets(models, variables)
  parts <- lapply(models, .design_parts, variables = variables)
  main <- union(variables, unlist(lapply(parts, `[[`, "path")))
  held <- function(v) {
    names <- .named_variables(str2lang(v))
    vapply(sets, function(s) any(vapply(s, function(x) all(x %in% names), logical(1))), logical(1))
  }
  rows <- Map(function(model, des) {
    if (is.null(des)) return(NULL)
    kept <- lapply(seq_along(des$vars), function(j) {
      vars <- des$vars[[j]]
      if (!j %in% des$live) return(NULL)
      other <- Filter(function(v) any(held(v)), setdiff(vars, des$path))
      other <- Filter(function(v) !.is_other_arm(v, des), other)
      if (length(other) == 0L) {
        basis <- Filter(function(v) inherits(des$frame[[v]], c("poly", "basis")) && NCOL(des$frame[[v]]) > 1L, vars)
        return(if (length(intersect(basis, des$path)) > 0L) FALSE)
      }
      if (sum(Reduce(`|`, lapply(vars, held))) > 1L) return(TRUE)
      # `M:I(M - 1)` is `M^2 - M`: a product of the variable with itself, however each factor is written
      if (length(union(other, intersect(vars, des$path))) > 1L) return(FALSE)
      form <- vapply(other, .path_form, "", path = main, raw = unlist(sets))
      # `M - C` alone has a coefficient of its own; in `C:I(M - 1)` the covariate multiplies it.
      if (any(form == "other") || (any(form == "affine") && length(vars) == 1L)) FALSE
    })
    hit <- lengths(kept) > 0L
    if (!any(hit)) return(NULL)
    data.frame(response = .get_response_var(model), label = des$labels[hit], product = unlist(kept[hit]))
  }, models, parts)
  do.call(rbind, c(list(none), unname(rows)))
}

#' Terms, variables and columns of a fitted model, with those of the paths
#'
#' `live` holds the terms with at least one coefficient. `NULL` when the model
#' matrix cannot be rebuilt.
#' @noRd
.design_parts <- function(model, variables) {
  tt <- stats::terms(model)
  used <- attr(tt, "factors") != 0
  mm <- tryCatch(stats::model.matrix(model), error = function(e) NULL)
  if (is.null(mm) || length(used) == 0L) return(NULL)
  b <- if (inherits(model, "merMod")) lme4::fixef(model) else stats::coef(model)
  assign <- attr(mm, "assign")
  vars <- lapply(seq_len(ncol(used)), function(j) rownames(used)[used[, j]])
  column <- match(variables, colnames(mm))
  column <- column[!is.na(column) & assign[column] > 0L]
  list(labels = colnames(used), vars = vars, live = assign[colnames(mm) %in% names(b)[!is.na(b)]],
       path = unique(unlist(vars[assign[column]])), columns = mm[, column, drop = FALSE],
       frame = stats::model.frame(model))
}

#' Is this variable the indicator of another arm, as `I(arm == "C")` is next to `I(arm == "B")`?
#' @noRd
.is_other_arm <- function(v, des) {
  binary <- function(z) all(z %in% 0:1)
  z <- des$frame[[v]]
  if (!(is.logical(z) || is.numeric(z)) || NCOL(z) > 1L) return(FALSE)
  z <- as.numeric(z) # `%in%` compares an I() column as text
  if (!binary(z)) return(FALSE)
  any(vapply(seq_len(ncol(des$columns)), function(k) {
    x <- des$columns[, k]
    binary(x) && any(x == 1) && all(x * z == 0)
  }, logical(1)))
}

#' How a variable of a model frame depends on the treatment or a mediator
#'
#' `"product"`: linear and 0 when a covariate factor is 0, such as `I(M * C / 2)`.
#' `"affine"`: linear otherwise, such as `I(M - C)` or `scale(M)`. `"other"`:
#' every other function. `"none"`: does not hold a path variable.
#'
#' @param v Variable, as text.
#' @param path Names or calls that count as the variable itself, such as `log(M)`.
#' @param raw Names of the columns behind them, such as `M`.
#' @noRd
.path_form <- function(v, path, raw) {
  # A form has a degree in the path variable (NA: not linear) and whether it is a pure product.
  constant <- list(degree = 0, pure = TRUE)
  unknown <- list(degree = NA, pure = FALSE)
  form <- function(e) {
    if (!is.numeric(e) && deparse1(e) %in% path) return(list(degree = 1, pure = TRUE))
    if (!is.call(e)) return(if (deparse1(e) %in% raw) unknown else constant)
    op <- if (is.name(e[[1L]])) as.character(e[[1L]]) else ""
    if (op %in% c("$", "[[", "[")) { # a column, such as `d$M` or `d[["M"]]`
      if (any(.index_variables(e) %in% c(path, raw))) return(unknown)
      column <- .named_variables(e)
      if (any(column %in% path)) return(list(degree = 1, pure = TRUE))
      return(if (any(column %in% raw)) unknown else constant)
    }
    args <- lapply(as.list(e)[-1L], function(a) if (identical(a, quote(expr = ))) constant else form(a))
    degree <- vapply(args, function(a) as.numeric(a$degree), 0)
    if (anyNA(degree)) return(unknown)
    if (all(degree == 0)) return(constant)
    pure <- all(vapply(args, `[[`, logical(1), "pure"))
    if (op %in% c("I", "(", "as.numeric", "c") || (op %in% c("+", "-") && length(args) == 1L)) return(args[[1L]])
    if (op == "scale" && all(degree[-1L] == 0)) return(list(degree = 1, pure = FALSE))
    if (op %in% c("+", "-")) return(list(degree = max(degree), pure = FALSE))
    if (op == "*" && sum(degree) == 1) return(list(degree = 1, pure = pure))
    if (op == "/" && degree[2L] == 0) return(list(degree = degree[1L], pure = pure))
    unknown
  }
  e <- str2lang(v)
  found <- form(e)
  if (is.na(found$degree)) return("other")
  if (found$degree == 0) return("none")
  covariate <- length(setdiff(.named_variables(e), c(path, raw))) > 0L
  if (found$pure && covariate) "product" else "affine"
}

#' Warn that the effects leave out a transform of a path variable (#807)
#'
#' The class `medfit_nonlinear_path` lets the bootstraps tell this advisory from
#' a failed refit.
#' @noRd
.warn_nonlinear_paths <- function(models, variables) {
  hits <- .nonlinear_terms(models, variables)
  if (nrow(hits) == 0L) return(invisible(NULL))
  warning(warningCondition(paste0(
    "The effects use only the main coefficient of the treatment and of each mediator, but ", .describe_terms(hits),
    " changes with them too. The effects along that path are not the average effects and can be far from them. ",
    "Use a model without the term for the effects."
  ), class = "medfit_nonlinear_path"))
}

#' Stop for a treatment-by-mediator product other than `X:M` (#807)
#' @noRd
.stop_on_transformed_product <- function(model_y, variables, advice) {
  hits <- .nonlinear_terms(list(model_y), variables)
  .stop_on_nonlinear_terms(hits[hits$product, ], paste0(
    "it is a product of the treatment with a transformed mediator, or the reverse, and the effects would ignore the ",
    "interaction. Leave the term out, or ", advice
  ))
}

#' Stop when `E[M | X = 0]` would use a transform at its observed mean (#807)
#' @noRd
.stop_on_untreated_transform <- function(models, variables) {
  .stop_on_nonlinear_terms(.nonlinear_terms(models, variables), paste0(
    "with a treatment-by-mediator product the NDE needs the mediator's average at no treatment, and medfit cannot ",
    "set this term there. Use a mediator model without it."
  ))
}

#' @noRd
.describe_terms <- function(hits) {
  paste0("`", hits$label, "` in the model for '", hits$response, "'", collapse = ", ")
}

#' Stop for a transform that makes the NDE wrong as well (#807)
#' @noRd
.stop_on_nonlinear_terms <- function(hits, why) {
  if (nrow(hits) == 0L) return(invisible(NULL))
  stop(errorCondition(paste0("medfit cannot use ", .describe_terms(hits), ": ", why),
                      class = "medfit_error_nonlinear_path"))
}

#' @noRd
.abort_path_offset <- function(what, variables) {
  stop(errorCondition(paste0(
    what, " depends on ", paste0("'", variables, "'", collapse = " and "), ". The effects would leave that part of ",
    "the path out. Put it in the formula as a predictor instead."
  ), class = "medfit_error_path_offset"))
}

#' Variables behind a coefficient: `arm` for `armB`, `M` for `log(M)`
#'
#' Constants, such as `k` in `I(M / k)`, are left out, and so is a variable that
#' only divides or is subtracted: `pop` in `log(P / pop)` is a covariate. `NULL`
#' when the model has no such coefficient.
#' @noRd
.variables_behind <- function(model, coef) {
  mm <- tryCatch(stats::model.matrix(model), error = function(e) NULL)
  term <- attr(mm, "assign")[match(coef, colnames(mm))]
  if (length(term) != 1L || is.na(term) || term == 0L) return(NULL)
  label <- attr(stats::terms(model), "term.labels")[term]
  expr <- str2lang(label)
  vars <- .named_variables(expr, index = FALSE)
  if (length(vars) < 2L) return(vars)
  # The column `M` of `cbind(M, C)`
  column <- substring(coef, nchar(label) + 1L)
  if (column %in% vars) return(column)
  vars <- setdiff(vars, .second_operands(expr))
  if (length(vars) < 2L) return(vars)
  constant <- vars %in% .constants(vars, model)
  if (all(constant)) vars else vars[!constant]
}

#' Variables of a formula that hold one value, as `k` in `I(M / k)`
#' @noRd
.constants <- function(vars, model) {
  env <- environment(stats::formula(model))
  data <- tryCatch(eval(stats::getCall(model)$data, env), error = function(e) NULL)
  vars[vapply(vars, function(v) {
    tryCatch(length(eval(as.name(v), data, env)) == 1L, error = function(e) FALSE)
  }, logical(1))]
}

#' Variables that only divide or are subtracted, as `pop` does in `P / pop` and `P - pop`
#' @noRd
.second_operands <- function(e) {
  if (!is.call(e)) return(NULL)
  args <- as.list(e)[-1L]
  if (length(args) == 2L && (identical(e[[1L]], quote(`/`)) || identical(e[[1L]], quote(`-`)))) {
    first <- .named_variables(args[[1L]])
    if (length(first) > 0L) return(union(.second_operands(args[[1L]]), setdiff(.named_variables(args[[2L]]), first)))
  }
  if (length(args) == 1L) .second_operands(args[[1L]])
}

#' Variables that pick the rows or elements of a column: `X` in `d[X + 1, "rate"]` and `d[X + 1, ]$rate`
#' @noRd
.index_variables <- function(expr) {
  if (!is.call(expr) || !is.name(expr[[1L]]) || !as.character(expr[[1L]]) %in% c("$", "[[", "[")) return(NULL)
  args <- Filter(function(a) !identical(a, quote(expr = )), as.list(expr)[-1L])
  index <- if (!identical(expr[[1L]], quote(`$`))) Filter(Negate(is.character), args[-1L])
  c(.index_variables(args[[1L]]), unlist(lapply(index, .named_variables)))
}

#' Variables an expression names: `X` in `X`, `d$X`, `d[["X"]]`, `d[, "X"]` and `X[i]`
#'
#' With `index = TRUE` also those that pick its rows or elements, `i` in `X[i]`: an offset depends on them, but they
#' are not part of the name of a path variable.
#' @noRd
.named_variables <- function(expr, index = TRUE) {
  if (!is.call(expr)) return(all.vars(expr))
  op <- if (is.name(expr[[1L]])) as.character(expr[[1L]]) else ""
  args <- Filter(function(a) !identical(a, quote(expr = )), as.list(expr)[-1L])
  if (!op %in% c("$", "[[", "[")) return(unique(unlist(lapply(args, .named_variables, index = index))))
  strings <- unlist(Filter(is.character, args[-1L]))
  named <- if (op == "$") {
    as.character(args[[2L]])
  } else if (length(strings) > 0L) {
    strings
  } else {
    .named_variables(args[[1L]], index = index)
  }
  unique(c(named, if (index) .index_variables(expr)))
}


#' Mean offset of a fitted mediator model
#'
#' The part of `E[M | X = 0]` that no coefficient holds (#794). `lm()` and
#' `glm()` store the sum of `offset()` terms and the `offset` argument over the
#' fitted rows.
#'
#' @param model A fitted `lm` or `glm`.
#' @param w Optional case weights over the fitted rows.
#' @return Numeric scalar; 0 without an offset.
#' @noRd
.mean_offset <- function(model, w = NULL) {
  offset <- model[["offset"]]
  if (is.null(offset)) return(0)
  if (is.null(w)) mean(offset) else sum(offset * w) / sum(w)
}


#' Extract Serial Mediation Structure from lm/glm Models
#'
#' Internal worker for the serial branch of the lm/glm [extract_mediation()]
#' method. Invoked by `.extract_mediation_lm_impl()` when `mediator` is a
#' character vector of length >= 2. It assembles a [SerialMediationData] object
#' for the chain `X -> M1 -> M2 -> ... -> Mk -> Y` from `k + 1` separately
#' fitted regressions.
#'
#' @param object Fitted lm/glm for the first mediator (`M1 ~ X + ...`).
#' @param mediator_models List (length `k - 1`) of fitted lm/glm models for
#'   mediators 2..k (`M2 ~ M1 + ...`, ..., `Mk ~ M(k-1) + ...`), in chain order.
#' @param model_y Fitted lm/glm for the outcome. `Mk`'s coefficient is read as
#'   `b`; the model should include `X` and every earlier mediator
#'   (`Y ~ X + M1 + ... + Mk + ...`), whose coefficients are stored as the
#'   skip-path aliases `b1..b{k-1}`. Omitting an earlier mediator that also
#'   affects `Y` biases `b`. `a * d * b` is the effect through the full chain
#'   only; `te()` sums every path.
#' @param treatment Character scalar: treatment variable name.
#' @param mediators Character vector (length >= 2): mediator names in causal
#'   order (`M1 -> M2 -> ... -> Mk`).
#' @param outcome Character scalar, or `NULL` to auto-detect from `model_y`.
#' @param data Data frame, or `NULL` to take the `object` model frame.
#' @param vcov_fun Function returning a model's coefficient covariance
#'   (default [stats::vcov()]), applied to every equation.
#'
#' @return A [SerialMediationData] object.
#'
#' @details
#' Path resolution: `a` = coefficient of `treatment` in `object`; `d_i` =
#' coefficient of `mediators[i]` in `mediator_models[[i]]` (the predecessor
#' mediator, read regardless of any additional covariates in that equation);
#' `b` = coefficient of `mediators[k]` in `model_y`; `c'` = coefficient of
#' `treatment` in `model_y` (0 with a warning if absent).
#'
#' The combined `vcov` is block-diagonal across the separately-fitted equations
#' (so `cov(a, d_i) = cov(d_i, b) = 0`) but preserves the within-`model_y`
#' covariance, so `cov(b, c')` is non-zero. See the `extract_mediation` lm
#' method docs for the lm-vs-lavaan covariance divergence this implies.
#'
#' @noRd
.extract_serial_mediation_lm <- function( # nolint: object_length_linter.
  object,
  mediator_models,
  model_y,
  treatment,
  mediators,
  outcome = NULL,
  data = NULL,
  vcov_fun = stats::vcov) {

  # --- Input validation ---
  checkmate::assert_string(treatment, .var.name = "treatment")
  checkmate::assert_character(mediators, min.len = 2, unique = TRUE,
                              any.missing = FALSE, .var.name = "mediator")
  checkmate::assert_multi_class(object, c("lm", "glm"), .var.name = "object")
  checkmate::assert_multi_class(model_y, c("lm", "glm"), .var.name = "model_y")
  checkmate::assert_string(outcome, null.ok = TRUE, .var.name = "outcome")
  checkmate::assert_data_frame(data, null.ok = TRUE, .var.name = "data")

  k <- length(mediators)

  # mediator_models is required on the serial branch: the M2..Mk regressions
  # have no other entry point. Fail with a directed message before the generic
  # checkmate type assertion (which would otherwise say only "not 'NULL'").
  if (is.null(mediator_models)) {
    msg <- paste0(
      "Serial mediation (length(mediator) >= 2) requires 'mediator_models': ",
      sprintf("a list of the %d mediator models (M2 ~ M1, ..., Mk ~ M(k-1)) in chain order.",
              k - 1L)
    )
    stop(msg, call. = FALSE)
  }

  # mediator_models must be a list of k - 1 fitted lm/glm models.
  checkmate::assert_list(mediator_models, len = k - 1L,
                         .var.name = "mediator_models")
  for (i in seq_along(mediator_models)) {
    checkmate::assert_multi_class(
      mediator_models[[i]], c("lm", "glm"),
      .var.name = sprintf("mediator_models[[%d]]", i)
    )
  }

  # Full ordered list of mediator models: object is the M1 model; mediator_models
  # hold the M2..Mk models. (length k)
  med_models <- c(list(object), mediator_models)

  # --- Order cross-check (Q2): informative stop() on any mismatch ---
  # (a) treatment predicts M1 in object, whose response must be M1.
  if (!treatment %in% names(stats::coef(object))) {
    stop(sprintf("Treatment '%s' is not a predictor in 'object' (the '%s' model).",
                 treatment, mediators[1]), call. = FALSE)
  }
  obj_resp <- .get_response_var(object)
  if (!identical(obj_resp, mediators[1])) {
    msg <- sprintf(
      "'object' must be the model for the first mediator ('%s'), but its response is '%s'.",
      mediators[1], obj_resp
    )
    stop(msg, call. = FALSE)
  }
  # (b) each mediator_models[[i]] regresses mediators[i+1] on mediators[i].
  for (i in seq_len(k - 1L)) {
    mod <- mediator_models[[i]]
    resp <- .get_response_var(mod)
    if (!identical(resp, mediators[i + 1L])) {
      msg <- paste0(
        sprintf("mediator_models[[%d]] must be the model for mediator %d ('%s'), ",
                i, i + 1L, mediators[i + 1L]),
        sprintf("but its response is '%s'. Check the order of 'mediator_models'.", resp)
      )
      stop(msg, call. = FALSE)
    }
    if (!mediators[i] %in% names(stats::coef(mod))) {
      msg <- sprintf(
        "Predecessor mediator '%s' is not a predictor in mediator_models[[%d]] (the '%s' model).",
        mediators[i], i, mediators[i + 1L]
      )
      stop(msg, call. = FALSE)
    }
  }
  # (c) last mediator predicts the response in model_y.
  if (!mediators[k] %in% names(stats::coef(model_y))) {
    stop(sprintf("Last mediator '%s' is not a predictor in 'model_y' (the outcome model).",
                 mediators[k]), call. = FALSE)
  }

  # --- Outcome name ---
  if (is.null(outcome)) outcome <- .get_response_var(model_y)

  # --- Path coefficients ---
  coef_y <- stats::coef(model_y)
  a_path <- unname(stats::coef(object)[treatment])
  d_path <- vapply(seq_len(k - 1L), function(i) {
    unname(stats::coef(mediator_models[[i]])[mediators[i]])
  }, numeric(1))
  b_path <- unname(coef_y[mediators[k]])
  # c' may be absent (full mediation) -> 0 with a warning.
  if (treatment %in% names(coef_y)) {
    c_prime <- unname(coef_y[treatment])
  } else {
    c_prime <- 0
    warning("Direct effect (c-prime path) not found in outcome model. Setting to 0.",
            call. = FALSE)
  }

  # --- Combined estimates with per-model prefixes (m1_, m2_, ..., mk_, y_) ---
  coef_list <- c(med_models, list(model_y))
  prefixes <- c(paste0("m", seq_len(k), "_"), "y_")
  named_coefs <- Map(function(mod, pre) {
    cf <- stats::coef(mod)
    stats::setNames(cf, paste0(pre, names(cf)))
  }, coef_list, prefixes)
  estimates <- unlist(unname(named_coefs))

  # Structural aliases (a, d1..d{k-1}, b, c_prime).
  d_names <- paste0("d", seq_len(k - 1L))
  alias_val <- c(
    a = a_path,
    stats::setNames(d_path, d_names),
    b = b_path,
    c_prime = c_prime
  )
  for (al in names(alias_val)) estimates[al] <- alias_val[[al]]

  # --- Block-diagonal source vcov of all k + 1 models ---
  vcov_list <- lapply(coef_list, vcov_fun)
  src_names <- unlist(Map(function(v, pre) paste0(pre, rownames(v)),
                          vcov_list, prefixes), use.names = FALSE)
  n_src <- length(src_names)
  vcov_src <- matrix(0, nrow = n_src, ncol = n_src,
                     dimnames = list(src_names, src_names))
  pos <- 0L
  for (v in vcov_list) {
    idx <- seq_len(nrow(v)) + pos
    vcov_src[idx, idx] <- v
    pos <- pos + nrow(v)
  }

  # --- Map aliases to source rows; expand with full row/column copies ---
  # a -> m1_<treatment>; d_i -> m{i+1}_<mediators[i]>; b -> y_<mediators[k]>;
  # c_prime -> y_<treatment>. Cross-model blocks are zero (separate equations),
  # so cov(a, d_i) = cov(d_i, b) = 0; cov(b, c_prime) survives (same y eqn).
  alias_src_name <- c(
    a = paste0("m1_", treatment),
    stats::setNames(
      paste0("m", seq_len(k - 1L) + 1L, "_", mediators[seq_len(k - 1L)]),
      d_names
    ),
    b = paste0("y_", mediators[k]),
    c_prime = paste0("y_", treatment)
  )

  # Paths that skip a chain link (X -> Mj, Mi -> Mj for j > i + 1, Mi -> Y for
  # i < k) are aliased too, so te() can sum every X -> Y path. A path absent
  # from its model is a structural zero and gets no alias.
  skip <- .serial_edges(k)
  skip <- skip[!skip$chain & skip$alias != "c_prime", , drop = FALSE]
  node_names <- c(treatment, mediators)
  for (r in seq_len(nrow(skip))) {
    to <- skip$to[r]
    from_nm <- node_names[skip$from[r] + 1L]
    cf <- if (to > k) coef_y else stats::coef(med_models[[to]])
    if (!from_nm %in% names(cf)) next
    alias_val[skip$alias[r]] <- unname(cf[from_nm])
    alias_src_name[skip$alias[r]] <- paste0(if (to > k) "y_" else paste0("m", to, "_"),
                                            from_nm)
    estimates[skip$alias[r]] <- unname(cf[from_nm])
  }

  resolve <- function(nm) {
    if (nm %in% src_names) which(src_names == nm)[1] else NA_integer_
  }
  source_idx <- vapply(alias_src_name, resolve, integer(1))

  vcov_combined <- .expand_vcov_with_aliases(
    vcov_src,
    source_idx = source_idx,
    aliases_to_add = names(alias_val)
  )

  # --- Residual standard deviations (Q3: per-mediator NA for non-Gaussian) ---
  sigma_mediators <- vapply(med_models, function(m) {
    s <- .extract_sigma(m)
    if (is.null(s)) NA_real_ else s
  }, numeric(1))
  if (all(is.na(sigma_mediators))) sigma_mediators <- NULL
  sigma_y <- .extract_sigma(model_y)  # NULL for non-Gaussian outcome

  # --- Predictor bookkeeping (exclude the intercept) ---
  drop_intercept <- function(nm) nm[nm != "(Intercept)"]
  mediator_predictors <- lapply(med_models,
                                function(m) drop_intercept(names(stats::coef(m))))
  outcome_predictors <- drop_intercept(names(coef_y))

  # --- Data, sample size, convergence ---
  all_models <- c(med_models, list(model_y))
  used <- .used_rows(all_models, data)
  equations <- .equation_records(all_models, data, used)
  data <- used$data
  n_obs <- used$n_obs

  converged <- .models_converged(all_models)

  source_package <- if (any(vapply(all_models, inherits, logical(1), "glm"))) {
    "stats::glm"
  } else {
    "stats::lm"
  }

  # --- Assemble SerialMediationData ---
  SerialMediationData(
    a_path = a_path,
    d_path = d_path,
    b_path = b_path,
    c_prime = c_prime,
    estimates = estimates,
    vcov = vcov_combined,
    sigma_mediators = sigma_mediators,
    sigma_y = sigma_y,
    treatment = treatment,
    mediators = mediators,
    outcome = outcome,
    mediator_predictors = mediator_predictors,
    outcome_predictors = outcome_predictors,
    data = data,
    n_obs = as.integer(n_obs),
    converged = converged,
    source_package = source_package,
    equations = equations
  )
}


#' Classify a multi-mediator structure as serial or parallel
#'
#' Conservative, backward-compatible inference for `structure = "auto"`. Returns
#' `"parallel"` only on POSITIVE evidence of a parallel structure (no mediator is
#' regressed on another, and every mediator enters the outcome model); otherwise
#' defaults to `"serial"` (the historical default for vector `mediator`). It never
#' errors -- malformed inputs fall through to the chosen worker's own validation,
#' which emits specific, directed messages. Users can always set `structure`
#' explicitly to override.
#'
#' @param med_models Ordered list of the k mediator models (`med_models[[j]]` is
#'   intended to be the model for `mediators[j]`).
#' @param mediators Character vector of mediator names (length k).
#' @param treatment Treatment variable name.
#' @param model_y The outcome model.
#' @return `"serial"` or `"parallel"`.
#' @noRd
.classify_multimediator_structure <- function(med_models, mediators, treatment, model_y) {
  k <- length(mediators)
  # Model-count mismatch: defer to the serial worker's length validation.
  if (length(med_models) != k) return("serial")

  safe_names <- function(m) tryCatch(names(stats::coef(m)), error = function(e) character(0))
  preds <- lapply(med_models, safe_names)

  # Any mediator regressed on another mediator => chain-like => serial.
  has_med_pred <- any(vapply(seq_len(k), function(i) {
    any(setdiff(mediators, mediators[i]) %in% preds[[i]])
  }, logical(1)))
  if (has_med_pred) return("serial")

  # Positive parallel evidence: every mediator enters the single outcome model
  # (Y ~ X + M1 + ... + Mk). Serial outcome models carry only the last mediator.
  if (all(mediators %in% safe_names(model_y))) return("parallel")

  # Otherwise default to serial (historical behavior; the worker validates).
  "serial"
}


#' Extract Parallel Mediation Structure from lm/glm Models
#'
#' @description
#' Internal worker for parallel mediation (`X -> M_j -> Y`, independent
#' mediators). Mirrors `.extract_serial_mediation_lm()` but the mediator models
#' are NOT chained: `mediator_models[[j - 1]]` is the model for `mediators[j]`
#' regressed on the treatment (and covariates), in mediator-index order.
#'
#' @param object Model for the first mediator (`mediators[1] ~ treatment`).
#' @param mediator_models List of the remaining mediator models 2..k, in index
#'   order (each `mediators[j] ~ treatment (+ C)`).
#' @param model_y Outcome model (`Y ~ treatment + M1 + ... + Mk (+ C)`).
#' @param treatment,mediators,outcome,data See `.extract_serial_mediation_lm()`.
#' @param statement From `.parse_residual_cov()`; NULL states nothing.
#' @param cross Fill the blocks between the mediator equations (`R/residual-cov.R`) and record what was assumed?
#' @param same_rows Passed to `.mediator_residual_cov()`.
#' @return A `ParallelMediationData` object.
#' @noRd
.extract_parallel_mediation_lm <- function( # nolint: object_length_linter.
  object,
  mediator_models,
  model_y,
  treatment,
  mediators,
  outcome = NULL,
  data = NULL,
  vcov_fun = stats::vcov,
  statement = NULL,
  cross = TRUE,
  same_rows = FALSE) {

  # --- Input validation ---
  checkmate::assert_string(treatment, .var.name = "treatment")
  checkmate::assert_character(mediators, min.len = 2, unique = TRUE,
                              any.missing = FALSE, .var.name = "mediator")
  checkmate::assert_multi_class(object, c("lm", "glm"), .var.name = "object")
  checkmate::assert_multi_class(model_y, c("lm", "glm"), .var.name = "model_y")
  checkmate::assert_string(outcome, null.ok = TRUE, .var.name = "outcome")
  checkmate::assert_data_frame(data, null.ok = TRUE, .var.name = "data")

  k <- length(mediators)

  if (is.null(mediator_models)) {
    stop(sprintf(paste0(
      "Parallel mediation (length(mediator) >= 2) requires 'mediator_models': ",
      "a list of the %d remaining mediator models (M2 ~ %s, ..., Mk ~ %s) in ",
      "mediator-index order."
    ), k - 1L, treatment, treatment), call. = FALSE)
  }
  checkmate::assert_list(mediator_models, len = k - 1L,
                         .var.name = "mediator_models")
  for (i in seq_along(mediator_models)) {
    checkmate::assert_multi_class(
      mediator_models[[i]], c("lm", "glm"),
      .var.name = sprintf("mediator_models[[%d]]", i)
    )
  }

  # Full ordered list of mediator models: object is M1; mediator_models hold
  # M2..Mk, each regressed on the treatment (NOT on a predecessor mediator).
  med_models <- c(list(object), mediator_models)

  # --- Order / structure cross-check (directed stop() on any mismatch) ---
  for (j in seq_len(k)) {
    mod <- med_models[[j]]
    resp <- .get_response_var(mod)
    if (!identical(resp, mediators[j])) {
      msg <- if (j == 1L) {
        sprintf("'object' must be the model for mediator 1 ('%s'), but its response is '%s'.",
                mediators[1], resp)
      } else {
        sprintf(paste0("mediator_models[[%d]] must be the model for mediator %d ('%s'), ",
                       "but its response is '%s'. Check the order of 'mediator_models'."),
                j - 1L, j, mediators[j], resp)
      }
      stop(msg, call. = FALSE)
    }
    if (!treatment %in% names(stats::coef(mod))) {
      stop(sprintf("Treatment '%s' is not a predictor in the '%s' model.",
                   treatment, mediators[j]), call. = FALSE)
    }
  }
  # Each mediator must enter the outcome model.
  for (j in seq_len(k)) {
    if (!mediators[j] %in% names(stats::coef(model_y))) {
      stop(sprintf("Mediator '%s' is not a predictor in 'model_y' (the outcome model).",
                   mediators[j]), call. = FALSE)
    }
  }

  # --- Outcome name ---
  if (is.null(outcome)) outcome <- .get_response_var(model_y)

  # --- Path coefficients ---
  coef_y <- stats::coef(model_y)
  a_paths <- vapply(seq_len(k), function(j) {
    unname(stats::coef(med_models[[j]])[treatment])
  }, numeric(1))
  b_paths <- vapply(seq_len(k), function(j) {
    unname(coef_y[mediators[j]])
  }, numeric(1))
  if (treatment %in% names(coef_y)) {
    c_prime <- unname(coef_y[treatment])
  } else {
    c_prime <- 0
    warning("Direct effect (c-prime path) not found in outcome model. Setting to 0.",
            call. = FALSE)
  }

  # --- Combined estimates with per-model prefixes (m1_, ..., mk_, y_) ---
  coef_list <- c(med_models, list(model_y))
  prefixes <- c(paste0("m", seq_len(k), "_"), "y_")
  named_coefs <- Map(function(mod, pre) {
    cf <- stats::coef(mod)
    stats::setNames(cf, paste0(pre, names(cf)))
  }, coef_list, prefixes)
  estimates <- unlist(unname(named_coefs))

  # Structural aliases, interleaved a1, b1, ..., ak, bk, c_prime (matches paths()).
  alias_val <- numeric(0)
  for (j in seq_len(k)) {
    alias_val[paste0("a", j)] <- a_paths[j]
    alias_val[paste0("b", j)] <- b_paths[j]
  }
  alias_val["c_prime"] <- c_prime
  for (al in names(alias_val)) estimates[al] <- alias_val[[al]]

  # --- Block-diagonal source vcov of all k + 1 models ---
  vcov_list <- lapply(coef_list, vcov_fun)
  src_names <- unlist(Map(function(v, pre) paste0(pre, rownames(v)),
                          vcov_list, prefixes), use.names = FALSE)
  n_src <- length(src_names)
  vcov_src <- matrix(0, nrow = n_src, ncol = n_src,
                     dimnames = list(src_names, src_names))
  pos <- 0L
  for (v in vcov_list) {
    idx <- seq_len(nrow(v)) + pos
    vcov_src[idx, idx] <- v
    pos <- pos + nrow(v)
  }
  # Before the aliases, which are copies of these rows
  record <- NULL
  if (cross) {
    if (is.null(statement)) statement <- .parse_residual_cov("auto", mediators)
    pairs <- .mediator_residual_cov(med_models, model_y, vcov_fun, same_rows)
    record <- .residual_cov_record(statement, pairs, c(med_models, list(model_y)), vcov_fun)
    estimated <- pairs[record$pairs$status == "estimated"]
    vcov_src <- .add_mediator_blocks(vcov_src, estimated, vapply(vcov_list, nrow, 1L))
  }

  # --- Map aliases to source rows; expand with full row/column copies ---
  # a_j -> m{j}_<treatment> (cov(a_j, a_j') from the blocks above);
  # b_j -> y_<mediators[j]> and c_prime -> y_<treatment> (one outcome equation:
  # cov(b_j, b_j') and cov(b_j, c') survive). cov(a_j, b_*) = 0 (cross-equation).
  alias_src_name <- character(0)
  for (j in seq_len(k)) {
    alias_src_name[paste0("a", j)] <- paste0("m", j, "_", treatment)
    alias_src_name[paste0("b", j)] <- paste0("y_", mediators[j])
  }
  alias_src_name["c_prime"] <- paste0("y_", treatment)
  resolve <- function(nm) {
    if (nm %in% src_names) which(src_names == nm)[1] else NA_integer_
  }
  source_idx <- vapply(alias_src_name, resolve, integer(1))

  vcov_combined <- .expand_vcov_with_aliases(
    vcov_src,
    source_idx = source_idx,
    aliases_to_add = names(alias_val)
  )

  # --- Residual standard deviations (per-mediator NA for non-Gaussian) ---
  sigma_mediators <- vapply(med_models, function(m) {
    s <- .extract_sigma(m)
    if (is.null(s)) NA_real_ else s
  }, numeric(1))
  if (all(is.na(sigma_mediators))) sigma_mediators <- NULL
  sigma_y <- .extract_sigma(model_y)

  # --- Predictor bookkeeping (exclude the intercept) ---
  drop_intercept <- function(nm) nm[nm != "(Intercept)"]
  mediator_predictors <- lapply(med_models,
                                function(m) drop_intercept(names(stats::coef(m))))
  outcome_predictors <- drop_intercept(names(coef_y))

  # --- Data, sample size, convergence ---
  all_models <- c(med_models, list(model_y))
  used <- .used_rows(all_models, data)
  equations <- .equation_records(all_models, data, used)
  data <- used$data
  n_obs <- used$n_obs

  converged <- .models_converged(all_models)

  source_package <- if (any(vapply(all_models, inherits, logical(1), "glm"))) {
    "stats::glm"
  } else {
    "stats::lm"
  }

  # --- Assemble ParallelMediationData ---
  ParallelMediationData(
    a_paths = a_paths,
    b_paths = b_paths,
    c_prime = c_prime,
    estimates = estimates,
    vcov = vcov_combined,
    sigma_mediators = sigma_mediators,
    sigma_y = sigma_y,
    treatment = treatment,
    mediators = mediators,
    outcome = outcome,
    mediator_predictors = mediator_predictors,
    outcome_predictors = outcome_predictors,
    data = data,
    n_obs = as.integer(n_obs),
    converged = converged,
    source_package = source_package,
    equations = equations,
    residual_cov = record
  )
}


#' Rows the fitted models actually used
#'
#' `lm()`/`glm()` drop rows with missing values on the model variables, so
#' `nrow(data)` overstates the sample size whenever `data` has any. This returns
#' the rows every model kept, as `n_obs` and as the matching `@data`.
#'
#' With `data = NULL`, `@data` is the first model's model frame. With `data`
#' supplied, rows any model did not use are removed from it (see
#' `.rows_in_data()`). When the rows of a model cannot be found in `data`, it warns
#' and gives the first model's model frame. Models that used different rows fit
#' different samples, so that warns.
#'
#' @param models List of fitted lm/glm models.
#' @param data Data frame supplied by the caller, or `NULL`.
#' @return List with `data` (data frame or `NULL`), `n_obs`, and `rows`, the
#'   positions in the supplied data of the rows of `data`.
#' @keywords internal
#' @noRd
.used_rows <- function(models, data) {
  # nrow(model.frame()) is the rows the fit kept; length(residuals()) would be
  # padded back to the full length under na.action = na.exclude.
  frames <- lapply(models, stats::model.frame)
  kept <- vapply(frames, nrow, integer(1))
  omitted <- lapply(models, function(m) sort(as.integer(stats::na.action(m))))
  at <- if (!is.null(data)) Map(.rows_in_data, frames, omitted, MoreArgs = list(data = data))
  mapped <- !is.null(data) && !any(vapply(at, is.null, logical(1)))
  differs <- function(x) length(unique(x)) > 1L

  if (differs(kept) || differs(omitted) || (mapped && differs(lapply(at, sort)))) {
    warning(
      "The mediator and outcome models were fitted to different sets of rows ",
      "(missing values on variables that appear in only some of the formulas, or different subsets). ",
      "The estimates combine different samples; drop the incomplete rows ",
      "before fitting so every model uses the same rows.",
      call. = FALSE
    )
  }

  # The rows all models used, each as often as the models did when they agree
  rows <- if (mapped) if (differs(lapply(at, sort))) sort(Reduce(intersect, at)) else sort(at[[1L]])
  if (length(rows) == 0L) {
    if (!is.null(data) && !mapped) {
      warning("The rows of the models could not be found in `data` (", nrow(data), " rows; the mediator model used ",
              kept[[1L]], "), so the data of the mediator model are stored instead.", call. = FALSE)
    }
    return(list(data = frames[[1L]], n_obs = kept[[1L]], rows = seq_len(kept[[1L]])))
  }
  if (!identical(rows, seq_len(nrow(data)))) data <- data[rows, , drop = FALSE]
  list(data = data, n_obs = nrow(data), rows = rows)
}


# Positions in `data` of the rows of a fit's model frame, or NULL. By row name (`3.1` is a second use of row `3`), else
# by position when the kept and the dropped rows add up. The plain variables of the frame must have the values of `data`
# there; computed ones, such as `poly(C, 2)`, depend on the rows they were computed from and are not compared.
.rows_in_data <- function(frame, omitted, data) {
  plain <- intersect(names(frame), names(data))
  holds <- function(rows) {
    !anyNA(rows) && all(vapply(plain, function(v) .same_values(data[[v]][rows], frame[[v]], exact = TRUE), logical(1)))
  }
  names <- match(rownames(frame), rownames(data))
  again <- is.na(names)
  names[again] <- match(sub("[.][0-9]+$", "", rownames(frame)[again]), rownames(data))
  if (length(plain) > 0L && holds(names)) return(names)
  if (nrow(frame) + length(omitted) != nrow(data)) return(if (length(plain) == 0L && !anyNA(names)) names)
  rows <- if (length(omitted)) seq_len(nrow(data))[-omitted] else seq_len(nrow(data))
  # A changed copy of `data` (a recoded variable) still has the counts. When no variable agrees, the dropped rows are
  # those of other data.
  agree <- vapply(plain, function(v) .same_values(data[[v]][rows], frame[[v]], exact = TRUE), logical(1))
  if (length(omitted) == 0L || length(plain) == 0L || any(agree)) rows
}


#' Extract Response Variable Name from Model
#'
#' @param model Fitted model object
#' @return Character string: response variable name
#' @noRd
.get_response_var <- function(model) {
  formula_obj <- stats::formula(model)
  response <- all.vars(formula_obj)[1]
  response
}


#' Extract Residual Standard Deviation from Model
#'
#' @param model Fitted model object
#' @return Numeric scalar or NULL
#' @noRd
.extract_sigma <- function(model) {
  if (inherits(model, "lm") && !inherits(model, "glm")) {
    # For lm, use sigma() or summary()$sigma
    return(stats::sigma(model))
  } else if (inherits(model, "glm")) {
    # For glm, check if Gaussian family
    if (model$family$family == "gaussian") {
      # For Gaussian GLM, sigma can be extracted. Under na.exclude the residuals
      # come back padded with NA for the omitted rows; those rows were not fitted.
      r <- stats::residuals(model, type = "pearson")
      return(sqrt(sum(r[!is.na(r)]^2) / model$df.residual))
    } else {
      # For non-Gaussian GLMs, sigma doesn't apply in the same way
      return(NULL)
    }
  }
  NULL
}
