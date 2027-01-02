# S7 Method for Extracting Mediation Structure from lavaan Models
#
# This file implements extract_mediation() method for lavaan SEM models.
#
# The extraction supports simple mediation patterns:
#   X -> M -> Y  # nolint: commented_code_linter.
# where the lavaan model typically specifies:
#   M ~ a*X      # nolint: commented_code_linter.
#   Y ~ b*M + cp*X  # nolint: commented_code_linter.
#
# Note: This method is registered dynamically in zzz.R when lavaan is available

#' Extract Mediation Structure from lavaan Model
#'
#' Internal function for extracting mediation structure from lavaan models.
#' This function is registered as an S7 method in `.onLoad()` when lavaan
#' is available. It has no Rd page: the arguments and limits users see are
#' under "Arguments for lavaan models" in [extract_mediation()] (see
#' `R/aab-generics.R`), so change the two together.
#'
#' @param object Fitted lavaan model object
#' @param treatment Character: name of the treatment variable
#' @param mediator Character: name of the mediator variable for simple
#'   mediation (X -> M -> Y), OR an ordered character vector of length >= 2 for
#'   serial mediation (X -> M1 -> M2 -> ... -> Y). When a vector is supplied the
#'   function returns a [SerialMediationData] object instead of [MediationData].
#' @param outcome Character: name of the outcome variable (optional; when omitted, the left side of the b
#'   path or the first variable regressed on the mediator)
#' @param a_label Character: label for the a path in lavaan model (default: "a")
#' @param b_label Character: label for the b path in lavaan model (default: "b")
#' @param cp_label Character: label for the c' path in lavaan model (default: "cp")
#' @param standardized Logical: extract standardized coefficients? (default: FALSE)
#' @param structure Character: one of `"auto"` (default), `"serial"`, or
#'   `"parallel"`. Selects the multi-mediator structure when `mediator` has
#'   length >= 2. `"auto"` infers it from the SEM's regression rows: a mediator
#'   regressed on another mediator implies `"serial"`, and `"parallel"` needs one
#'   outcome equation that holds every mediator; any other pattern is `"serial"`.
#'   The explicit values are authoritative and skip detection.
#' @param decomposition Character: `"auto"` (default) uses the four-way
#'   decomposition when a single mediator's outcome equation has a
#'   treatment-by-mediator product; `"four_way"` requires that product;
#'   `"two_way"` ignores it.
#' @param interaction Optional character: name of the product column in the
#'   outcome equation (lavaan takes the product as a data column). When `NULL`,
#'   `treatment:mediator` and `mediator:treatment` are tried.
#' @param m_star Numeric scalar: reference mediator level for the controlled
#'   direct effect in the four-way decomposition (default 0).
#' @param ... Must be empty: an unknown argument is an error
#'
#' @return A [MediationData] object; an [InteractionMediationData] object when
#'   a single mediator's outcome equation has a treatment-by-mediator product;
#'   a [SerialMediationData] object when `mediator` is a length >= 2 vector
#'   resolving to a serial chain; or a [ParallelMediationData] object when it
#'   resolves to parallel mediation.
#'
#' @details
#' This method extracts mediation structure from a fitted lavaan SEM model.
#' The lavaan model should specify labeled paths for the mediation structure.
#'
#' ## Typical lavaan Model Specification
#'
#' ```
#' model <- "
#'   # Mediator model
#'   M ~ a*X
#'
#'   # Outcome model
#'   Y ~ b*M + cp*X
#'
#'   # Indirect and total effects (optional)
#'   indirect := a*b
#'   total := cp + a*b
#' "
#' ```
#'
#' ## Path Labels
#'
#' By default, the function looks for paths labeled:
#' - `a`: Treatment -> Mediator path
#' - `b`: Mediator -> Outcome path
#' - `cp`: Treatment -> Outcome (direct effect) path
#'
#' You can customize these labels using the `a_label`, `b_label`, and
#' `cp_label` arguments.
#'
#' ## Alternative: Unlabeled Paths
#'
#' If paths are not labeled, the function will attempt to identify them
#' by variable names. This requires `treatment` and `mediator`; `outcome` is
#' detected when omitted (name it when several variables are regressed on
#' the mediator).
#'
#' @examples
#' \donttest{
#' if (requireNamespace("lavaan", quietly = TRUE)) {
#'   # Simulate a simple mediation data set (X -> M -> Y)
#'   set.seed(123)
#'   n <- 200
#'   X <- rnorm(n)
#'   M <- 0.5 * X + rnorm(n)
#'   Y <- 0.3 * M + 0.2 * X + rnorm(n)
#'   dat <- data.frame(X = X, M = M, Y = Y)
#'
#'   # Fit a labeled lavaan mediation model
#'   model <- "
#'     M ~ a*X
#'     Y ~ b*M + cp*X
#'   "
#'   fit <- lavaan::sem(model, data = dat)
#'
#'   # Extract the mediation structure (dispatches to the lavaan method)
#'   med_data <- extract_mediation(
#'     fit,
#'     treatment = "X",
#'     mediator = "M",
#'     outcome = "Y"
#'   )
#' }
#' }
#'
#' @section Limits:
#' A two-level fit (`lavaan::sem(..., cluster = )` with `level:` blocks) returns a [TwoLevelMediationData]
#' object with the a, b and c' paths at the within and the between level (linear paths, no products,
#' `standardized = FALSE`); see that class for the identification rules. Two or more mediators return a
#' [TwoLevelParallelMediationData] object (experimental); serial mediators, a covariate passed as a mediator,
#' and duplicate or overlapping roles are refused with `medfit_error_twolevel_unsupported`. Fits with more than two
#' levels are refused with the classed error `medfit_error_lavaan_multilevel`; extraction would otherwise
#' read the within level only.
#' Multigroup fits (`group =`) are refused with `medfit_error_lavaan_multigroup`; extraction would otherwise
#' return the first group's paths with the total sample size.
#'
#' @noRd
extract_mediation_lavaan <- function(object,
                                     treatment,
                                     mediator,
                                     outcome = NULL,
                                     a_label = "a",
                                     b_label = "b",
                                     cp_label = "cp",
                                     standardized = FALSE,
                                     structure = c("auto", "serial", "parallel"),
                                     decomposition = c("auto", "four_way", "two_way"),
                                     interaction = NULL,
                                     m_star = 0,
                                     residual_cov = "auto",
                                     ...) {
  .stop_on_unused_args(as.list(substitute(list(...)))[-1L], setdiff(names(formals()), "..."))
  treatment <- .plain_role(treatment)
  mediator <- .plain_role(mediator)
  outcome <- .plain_role(outcome)
  interaction <- .plain_role(interaction)
  # residual_cov is read for parallel mediators only; every other route takes "auto"
  no_statement <- function(what) .stop_on_residual_cov(residual_cov, what)

  # --- Accessors: every read of the fitted model goes through this list ---
  # A lavaan fit is wrapped (and lavaan's availability checked) by the lavaan
  # accessor; a ready-made accessor list passes through, so a native fit can be
  # extracted with lavaan absent.
  # A two-level fit goes to the two-level adapter (TwoLevelMediationData, #394); a fit with more levels is
  # refused before anything is read: the workers would use the within block.
  if (inherits(object, "lavaan")) {
    if (isTRUE(.lavaan_nlevels(object) == 2L)) {
      no_statement(.no_statement_twolevel)
      .assert_lavaan_single_group(object)
      return(.extract_lavaan_twolevel(
        object,
        treatment = treatment, mediator = mediator, outcome = outcome,
        standardized = standardized, interaction = interaction,
        structure = if (missing(structure)) "auto" else structure,
        decomposition = if (missing(decomposition)) "auto" else decomposition,
        m_star = if (missing(m_star)) NULL else m_star,
        a_label = if (missing(a_label)) NULL else a_label,
        b_label = if (missing(b_label)) NULL else b_label,
        cp_label = if (missing(cp_label)) NULL else cp_label
      ))
    }
    .assert_lavaan_single_level(object)
    .assert_lavaan_single_group(object)
  }
  acc <- .sem_as_accessors(object)
  .stop_on_same_role(treatment, mediator)

  # --- Input Validation (using checkmate for fail-fast defensive programming) ---

  checkmate::assert_string(treatment, .var.name = "treatment")
  # `mediator` may be a scalar (simple X -> M -> Y) or an ordered character
  # vector of length >= 2 (serial X -> M1 -> M2 -> ... -> Y). The arity selects
  # both the extraction path and the return type (MediationData for a scalar,
  # SerialMediationData for a vector).
  checkmate::assert_character(mediator, min.len = 1, any.missing = FALSE,
                              .var.name = "mediator")
  checkmate::assert_string(outcome, null.ok = TRUE, .var.name = "outcome")
  checkmate::assert_flag(standardized, .var.name = "standardized")
  structure <- match.arg(structure)
  decomposition <- match.arg(decomposition)
  if (standardized) acc <- .sem_standardized_accessors(acc, c(treatment, mediator))

  # --- Multi-mediator: dispatch on mediator arity AND structure -------------
  # The lavaan S7 method dispatches on object class only, so the simple-vs-
  # serial-vs-parallel decision is made here. With >= 2 mediators and
  # structure = "auto" (default), infer serial vs parallel from the single SEM's
  # regression rows (mirrors the lm/glm engine's `.classify_multimediator_*`).
  if (length(mediator) > 1L) {
    if (!missing(m_star)) .stop_on_unused_m_star(treatment, mediator[1L])
    .stop_on_multimediator_products(
      .find_product_terms_lavaan(acc, c(treatment, mediator), interaction)
    )
    if (structure == "auto") {
      structure <- .classify_multimediator_structure_lavaan(acc, mediator,
                                                            standardized)
    }
    if (structure == "serial") {
      no_statement(.no_statement_chain)
      return(.extract_serial_mediation_lavaan(
        acc,
        treatment    = treatment,
        mediators    = mediator,
        outcome      = outcome,
        standardized = standardized
      ))
    }
    out <- .extract_parallel_mediation_lavaan(
      acc,
      treatment    = treatment,
      mediators    = mediator,
      outcome      = outcome,
      standardized = standardized,
      statement    = .parse_residual_cov(residual_cov, mediator)
    )
    # a sem engine fit comes through here as an accessor list; its method signals once the object is complete
    if (inherits(object, "lavaan")) .signal_unstated_record(out@residual_cov)
    return(out)
  }
  no_statement(.no_statement_one)

  # --- Single mediator with treatment x mediator interaction (Extension B) ---
  # In lavaan the interaction enters as a product predictor of the outcome
  # (a data column the user multiplies, e.g. Y ~ b*M + cp*X + t3*XM). Detect it
  # by the explicit `interaction` name or an X:M / M:X term, then route to the
  # four-way worker. Falls through to the standard simple path when absent.
  int_term <- .find_interaction_term_lavaan(acc, treatment, mediator,
                                            interaction, standardized)
  if (decomposition == "four_way" && is.na(int_term)) {
    stop(
      paste0("decomposition = 'four_way' requires an interaction term in the ",
             "outcome model. Pass its name via `interaction = ` (the product ",
             "variable, e.g. 'XM') or include an '", treatment, ":", mediator,
             "' term."),
      call. = FALSE
    )
  }
  if (decomposition != "two_way" && !is.na(int_term)) {
    if (standardized) {
      stop("standardized = TRUE is not supported with a treatment-by-mediator product: each standardized coefficient ",
           "has its own scale, so they do not combine to the four-way effects. Standardize the variables before you ",
           "form the product, or use the unstandardized paths.", call. = FALSE)
    }
    return(.extract_interaction_mediation_lavaan(
      acc,
      treatment    = treatment,
      mediator     = mediator,
      int_term     = int_term,
      outcome      = outcome,
      m_star       = m_star,
      standardized = standardized
    ))
  }
  if (!missing(m_star)) .stop_on_unused_m_star(treatment, mediator)

  # --- Simple mediation (scalar mediator): path-label args apply ------------
  checkmate::assert_string(a_label, .var.name = "a_label")
  checkmate::assert_string(b_label, .var.name = "b_label")
  checkmate::assert_string(cp_label, .var.name = "cp_label")

  # --- Extract Parameter Estimates ---

  # Get parameter estimates table
  if (standardized) {
    param_table <- acc$param_table(standardized = TRUE)
    est_col <- "est.std"
  } else {
    param_table <- acc$param_table(standardized = FALSE)
    est_col <- "est"
  }

  # --- Try to Extract Paths by Label First ---

  # Look for labeled paths
  a_row <- param_table[param_table$label == a_label, ]
  b_row <- param_table[param_table$label == b_label, ]
  cp_row <- param_table[param_table$label == cp_label, ]

  paths_found_by_label <- nrow(a_row) == 1 && nrow(b_row) == 1 && nrow(cp_row) == 1

  if (paths_found_by_label) {
    # Extract from labeled paths
    a_path <- a_row[[est_col]]
    b_path <- b_row[[est_col]]
    c_prime <- cp_row[[est_col]]

    # Auto-detect outcome if not provided
    if (is.null(outcome)) {
      outcome <- b_row$lhs[1]
    }
  } else {
    # Fall back to extracting by variable names
    # Find a path: mediator ~ treatment
    a_row <- param_table[param_table$lhs == mediator &
                           param_table$op == "~" &
                           param_table$rhs == treatment, ]

    if (nrow(a_row) == 0) {
      stop(sprintf(
        "Could not find a path (treatment -> mediator). Expected '%s ~ %s'",
        mediator, treatment
      ), call. = FALSE)
    }

    a_path <- a_row[[est_col]][1]

    # Auto-detect outcome if not provided
    if (is.null(outcome)) {
      # Find equations where mediator is a predictor
      mediator_effects <- param_table[param_table$op == "~" &
                                        param_table$rhs == mediator, ]
      if (nrow(mediator_effects) > 0) {
        outcome <- mediator_effects$lhs[1]
      } else {
        stop("Could not auto-detect outcome variable. Please specify 'outcome' argument.",
             call. = FALSE)
      }
    }

    # Find b path: outcome ~ mediator
    b_row <- param_table[param_table$lhs == outcome &
                           param_table$op == "~" &
                           param_table$rhs == mediator, ]

    if (nrow(b_row) == 0) {
      stop(sprintf(
        "Could not find b path (mediator -> outcome). Expected '%s ~ %s'",
        outcome, mediator
      ), call. = FALSE)
    }

    b_path <- b_row[[est_col]][1]

    # Find c' path: outcome ~ treatment
    cp_row <- param_table[param_table$lhs == outcome &
                            param_table$op == "~" &
                            param_table$rhs == treatment, ]

    if (nrow(cp_row) == 0) {
      # c' might be zero (full mediation) or not in model
      # Set to 0 if not found
      c_prime <- 0
      warning("Direct effect (c' path) not found in model. Setting to 0.",
              call. = FALSE)
    } else {
      c_prime <- cp_row[[est_col]][1]
    }
  }

  .stop_on_wrong_sem_arrows(param_table, mediator, outcome)

  # --- Extract All Parameters and Variance-Covariance Matrix ---

  # Get all free parameter estimates
  all_coef <- acc$coef()

  # Get variance-covariance matrix, of paths that the model identifies
  rows <- rbind(a_row, b_row, cp_row)
  .stop_on_unidentified(acc$ident_model, paste0(rows$lhs, rows$op, rows$rhs), standardized)
  vcov_mat <- acc$vcov()

  # Create estimates vector with named elements
  estimates <- all_coef

  # Add convenient aliases for key paths (only if not already present)
  # Track which aliases we're adding (not overwriting)
  aliases_to_add <- character(0)
  if (!("a" %in% names(estimates))) {
    aliases_to_add <- c(aliases_to_add, "a")
  }
  if (!("b" %in% names(estimates))) {
    aliases_to_add <- c(aliases_to_add, "b")
  }
  if (!("c_prime" %in% names(estimates))) {
    aliases_to_add <- c(aliases_to_add, "c_prime")
  }

  # Add aliases
  estimates["a"] <- a_path
  estimates["b"] <- b_path
  estimates["c_prime"] <- c_prime

  # Name-based consumers (probmed's parametric bootstrap) look the three paths
  # up as m_<treatment>, y_<mediator> and y_<treatment>, the names the glm
  # route gives its coefficients. Each is a second name for a path already
  # aliased above; they are appended after it, so no existing row moves.
  # A standardized extract does not get them, but it stops like the raw one when a label in the model gives one of these
  # names to another parameter (.expand_vcov_with_aliases()).
  probmed_names <- .lavaan_probmed_alias_names(acc, treatment, mediator, outcome)
  if (!standardized) {
    aliases_to_add <- c(
      aliases_to_add,
      setdiff(unname(probmed_names), c(names(all_coef), aliases_to_add))
    )
    estimates[unname(probmed_names)] <- c(a = a_path, b = b_path, c_prime = c_prime)[names(probmed_names)]
  }

  # --- Resolve each alias to its source parameter in the original vcov ---
  #
  # Mapping the alias to a source *index* lets us copy the FULL covariance
  # structure (variances AND off-diagonal covariances), not just the diagonal
  # variance. This is essential: in single-equation SEM the a/b/c' paths are
  # estimated jointly and their pairwise covariances are non-zero.
  #
  # The source is the same parameter-table row each estimate was read from
  # (a_row / b_row / cp_row), not a path rebuilt from the variable-name
  # arguments: when the paths were found by label, those arguments need not
  # name the labeled paths. An absent c' row (zero rows) gives NA.
  source_idx <- .lavaan_alias_source_idx(
    acc,
    lhs = c(a = a_row$lhs[1], b = b_row$lhs[1], c_prime = cp_row$lhs[1]),
    rhs = c(a = a_row$rhs[1], b = b_row$rhs[1], c_prime = cp_row$rhs[1]),
    op = c(a_row$op[1], b_row$op[1], cp_row$op[1]),
    orig_names = names(all_coef)
  )
  source_idx <- c(
    source_idx,
    stats::setNames(source_idx[names(probmed_names)], unname(probmed_names))
  )

  # Expand vcov so each NEW alias carries the FULL covariance row/column of its
  # source parameter (preserving off-diagonals such as cov(a, b), which are
  # non-zero in single-equation SEM). Shared with the lm/glm extractor so the
  # two engines cannot drift in how they assemble the alias block.
  vcov_expanded <- .expand_vcov_with_aliases(
    vcov_mat,
    source_idx = source_idx,
    aliases_to_add = aliases_to_add
  )

  # --- Extract Residual Variances ---

  # In lavaan, error variances are estimated parameters
  # Look for variance of mediator and outcome residuals

  sigma_m <- NULL
  sigma_y <- NULL

  # Mediator residual variance
  m_var_row <- param_table[param_table$lhs == mediator &
                             param_table$op == "~~" &
                             param_table$rhs == mediator, ]
  if (nrow(m_var_row) > 0) {
    m_var <- m_var_row[[est_col]][1]
    if (m_var > 0) {
      sigma_m <- sqrt(m_var)
    }
  }

  # Outcome residual variance
  y_var_row <- param_table[param_table$lhs == outcome &
                             param_table$op == "~~" &
                             param_table$rhs == outcome, ]
  if (nrow(y_var_row) > 0) {
    y_var <- y_var_row[[est_col]][1]
    if (y_var > 0) {
      sigma_y <- sqrt(y_var)
    }
  }

  # --- Get Data ---

  # Try to get data from lavaan object
  data <- tryCatch({
    d <- acc$data()
    # lavaan may return a matrix; convert to data.frame if possible
    if (is.matrix(d)) {
      as.data.frame(d)
    } else if (is.data.frame(d)) {
      d
    } else {
      # If it's something else (like numeric), return NULL
      NULL
    }
  }, error = function(e) {
    NULL
  })

  # Get sample size
  # Multiple groups: the total
  n_obs <- .lavaan_n_obs(acc)

  # --- Get Predictor Names ---

  # Mediator predictors: variables that predict the mediator
  m_predictors <- param_table[param_table$lhs == mediator &
                                param_table$op == "~", "rhs"]

  # Outcome predictors: variables that predict the outcome
  y_predictors <- param_table[param_table$lhs == outcome &
                                param_table$op == "~", "rhs"]

  # --- Check Convergence ---

  converged <- acc$converged()

  # --- Create MediationData Object ---

  MediationData(
    a_path = a_path,
    b_path = b_path,
    c_prime = c_prime,
    estimates = estimates,
    vcov = vcov_expanded,
    sigma_m = sigma_m,
    sigma_y = sigma_y,
    # SEM here estimates continuous (Gaussian) responses on the identity scale.
    family_m = stats::gaussian(),
    family_y = stats::gaussian(),
    treatment = treatment,
    mediator = mediator,
    outcome = outcome,
    mediator_predictors = m_predictors,
    outcome_predictors = y_predictors,
    data = data,
    n_obs = as.integer(n_obs),
    converged = converged,
    source_package = "lavaan",
    residual_params = .sem_residual_params(acc, param_table, mediator, treatment, outcome, standardized)
  )
}


#' Extract Serial Mediation Structure from a lavaan Model
#'
#' Internal worker for the serial branch of [extract_mediation()] on lavaan
#' objects. It is invoked by `extract_mediation_lavaan()` when `mediator` is a
#' character vector of length >= 2, and returns a [SerialMediationData] object
#' describing the chain X -> M1 -> M2 -> ... -> Mk -> Y.
#'
#' @param acc Fitted lavaan model object.
#' @param treatment Character scalar: treatment variable name.
#' @param mediators Character vector (length >= 2): mediator names in causal
#'   order (`M1 -> M2 -> ... -> Mk`).
#' @param outcome Character scalar, or `NULL` to auto-detect from the variable
#'   predicted by the last mediator.
#' @param standardized Logical: extract standardized coefficients?
#' @param ... Additional arguments (ignored).
#'
#' @return A [SerialMediationData] object.
#'
#' @details
#' Paths are located in the lavaan parameter table by variable name:
#' - `a`  : `M1 ~ X`
#' - `d_i`: `M_{i+1} ~ M_i` for `i = 1 .. k-1` (the `k - 1` inter-mediator paths)
#' - `b`  : `Y ~ Mk` (the outcome equation should also include `X` and the
#'   earlier mediators `M1 .. M(k-1)`; only the `Mk` coefficient is read as `b`)
#' - `c'` : `Y ~ X` (defaults to 0 with a warning if absent -- full mediation)
#'
#' As in the simple-mediation extractor, named structural aliases
#' (`a`, `d1`, ..., `d{k-1}`, `b`, `c_prime`) are appended to `estimates` and
#' the variance-covariance matrix is expanded so that the FULL covariance
#' row/column of each source parameter is preserved. This lets downstream code
#' recover the true joint covariance of the chain (including off-diagonals)
#' via, for example, `vcov[c("a", "d1", "b"), c("a", "d1", "b")]` -- which is
#' required for serial indirect-effect standard errors.
#'
#' @noRd
.extract_serial_mediation_lavaan <- function( # nolint: object_length_linter.
  acc,
  treatment,
  mediators,
  outcome = NULL,
  standardized = FALSE) {

  # --- Input validation ---
  checkmate::assert_character(mediators, min.len = 2, unique = TRUE,
                              any.missing = FALSE, .var.name = "mediators")

  k <- length(mediators)

  # --- Parameter table & raw coefficient vector ---
  if (standardized) {
    param_table <- acc$param_table(standardized = TRUE)
    est_col <- "est.std"
  } else {
    param_table <- acc$param_table(standardized = FALSE)
    est_col <- "est"
  }
  all_coef <- acc$coef()

  # Pull a single regression coefficient (`lhs ~ rhs`) from the parameter
  # table; return NA so callers decide whether the path is required.
  get_path <- function(lhs, rhs) {
    row <- param_table[param_table$lhs == lhs &
                         param_table$op == "~" &
                         param_table$rhs == rhs, ]
    if (nrow(row) == 0) return(NA_real_)
    row[[est_col]][1]
  }

  # --- Structural paths ---
  # Validate the chain links BEFORE outcome auto-detection so a missing link
  # reports the specific path (e.g. the a path), not a vague outcome error.

  # a path: treatment predicts the first mediator.
  a_path <- get_path(mediators[1], treatment)
  if (is.na(a_path)) {
    stop(sprintf("Could not find a path (%s ~ %s).", mediators[1], treatment),
         call. = FALSE)
  }

  # d paths: each mediator predicts the next; k - 1 links in chain order.
  d_path <- vapply(seq_len(k - 1L), function(i) {
    val <- get_path(mediators[i + 1L], mediators[i])
    if (is.na(val)) {
      stop(sprintf("Could not find d path (%s ~ %s).",
                   mediators[i + 1L], mediators[i]), call. = FALSE)
    }
    val
  }, numeric(1))

  # --- Auto-detect the outcome (variable predicted by the last mediator) ---
  if (is.null(outcome)) {
    is_pred <- param_table$op == "~" & param_table$rhs == mediators[k]
    # A well-formed serial chain has the last mediator point only at the
    # outcome; exclude any mediator-valued lhs defensively.
    last_med_effects <- param_table[is_pred & !param_table$lhs %in% mediators, ]
    if (nrow(last_med_effects) == 0) {
      stop(sprintf(
        paste0("Could not auto-detect outcome: no regression has '%s' as a ",
               "predictor. Please specify the 'outcome' argument."),
        mediators[k]
      ), call. = FALSE)
    }
    outcome <- last_med_effects$lhs[1]
  }
  checkmate::assert_string(outcome, .var.name = "outcome")

  .stop_on_wrong_sem_arrows(param_table, mediators, outcome, "serial")

  # b path: last mediator predicts the outcome.
  b_path <- get_path(outcome, mediators[k])
  if (is.na(b_path)) {
    stop(sprintf("Could not find b path (%s ~ %s).", outcome, mediators[k]),
         call. = FALSE)
  }

  # c-prime path: direct treatment-to-outcome effect (may be absent).
  c_prime <- get_path(outcome, treatment)
  if (is.na(c_prime)) {
    c_prime <- 0
    warning("Direct effect (c-prime path) not found in model. Setting to 0.",
            call. = FALSE)
  }

  # --- Estimates + vcov with stable structural aliases ---
  # Mirror the simple-mediation extractor: expose named aliases
  # (a, d1..d{k-1}, b, c_prime) alongside lavaan's raw parameter vector, and
  # copy the FULL covariance row/column of each source parameter so the
  # off-diagonal covariances between chain paths are preserved.
  d_names <- paste0("d", seq_len(k - 1L))
  alias_var <- c(
    a = paste0(mediators[1], "~", treatment),
    stats::setNames(paste0(mediators[-1L], "~", mediators[-k]), d_names),
    b = paste0(outcome, "~", mediators[k]),
    c_prime = paste0(outcome, "~", treatment)
  )
  alias_val <- c(
    a = a_path,
    stats::setNames(d_path, d_names),
    b = b_path,
    c_prime = c_prime
  )

  # Paths that skip a chain link (X -> Mj, Mi -> Mj for j > i + 1, Mi -> Y for
  # i < k) are aliased too, so te() can sum every X -> Y path. Resolved here
  # from the parameter table, since user labels rename them in coef().
  skip <- .serial_edges(k)
  skip <- skip[!skip$chain & skip$alias != "c_prime", , drop = FALSE]
  node_names <- c(treatment, mediators, outcome)
  for (r in seq_len(nrow(skip))) {
    lhs <- node_names[skip$to[r] + 1L]
    rhs <- node_names[skip$from[r] + 1L]
    val <- get_path(lhs, rhs)
    if (is.na(val)) next
    alias_var[skip$alias[r]] <- paste0(lhs, "~", rhs)
    alias_val[skip$alias[r]] <- val
  }

  .stop_on_unidentified(acc$ident_model, alias_var, standardized)
  vcov_mat <- acc$vcov()
  estimates <- all_coef
  aliases_to_add <- names(alias_var)[!names(alias_var) %in% names(estimates)]
  for (al in names(alias_var)) estimates[al] <- alias_val[[al]]

  source_idx <- .lavaan_alias_source_idx_from_names(acc, alias_var, names(all_coef))

  # Same full-row/column alias expansion as the simple path and the lm/glm
  # extractor (shared helper), so the serial chain's off-diagonal covariances
  # -- needed for serial indirect-effect SEs -- are preserved.
  vcov_expanded <- .expand_vcov_with_aliases(
    vcov_mat,
    source_idx = source_idx,
    aliases_to_add = aliases_to_add
  )

  # --- Residual standard deviations (sqrt of estimated error variances) ---
  get_resid_sd <- function(v) {
    row <- param_table[param_table$lhs == v &
                         param_table$op == "~~" &
                         param_table$rhs == v, ]
    if (nrow(row) == 0) return(NA_real_)
    val <- row[[est_col]][1]
    if (is.na(val) || val < 0) return(NA_real_)
    sqrt(val)
  }
  sigma_mediators <- unname(vapply(mediators, get_resid_sd, numeric(1)))
  if (all(is.na(sigma_mediators))) sigma_mediators <- NULL
  sigma_y <- get_resid_sd(outcome)
  if (is.na(sigma_y)) sigma_y <- NULL

  # --- Predictor bookkeeping ---
  mediator_predictors <- lapply(mediators, function(m) {
    param_table[param_table$lhs == m & param_table$op == "~", "rhs"]
  })
  outcome_predictors <- param_table[param_table$lhs == outcome &
                                      param_table$op == "~", "rhs"]

  # --- Data, sample size, convergence ---
  data <- tryCatch({
    d <- acc$data()
    if (is.matrix(d)) as.data.frame(d) else if (is.data.frame(d)) d else NULL
  }, error = function(e) NULL)

  n_obs <- .lavaan_n_obs(acc)

  converged <- acc$converged()

  # --- Assemble SerialMediationData ---
  SerialMediationData(
    a_path = a_path,
    d_path = d_path,
    b_path = b_path,
    c_prime = c_prime,
    estimates = estimates,
    vcov = vcov_expanded,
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
    source_package = "lavaan",
    residual_params = .sem_residual_params(acc, param_table, mediators, treatment, outcome, standardized)
  )
}


#' Classify a multi-mediator lavaan structure as serial or parallel
#'
#' Conservative, backward-compatible inference for `structure = "auto"` on
#' lavaan objects -- the SEM analogue of `.classify_multimediator_structure()`
#' for lm/glm. Returns `"parallel"` only on POSITIVE evidence (no mediator is
#' regressed on another); otherwise defaults to `"serial"` (the historical
#' default for vector `mediator`). It never errors -- malformed inputs fall
#' through to the chosen worker's own directed validation. Users can always set
#' `structure` explicitly to override.
#'
#' Detection reads only `op == "~"` (regression) rows, so residual covariances
#' (`~~`) among mediators cannot masquerade as serial chain edges. Like the
#' lm/glm classifier, it returns `"parallel"` only on POSITIVE evidence: no
#' mediator-on-mediator edge AND every mediator enters a single common outcome
#' equation. Anything else (e.g. one mediator missing from the outcome model)
#' falls back to `"serial"`, preserving the historical vector-mediator behavior.
#'
#' @param acc Fitted lavaan model.
#' @param mediators Character vector of mediator names (length >= 2).
#' @param standardized Logical: passed through for table selection (the rows
#'   used for detection are identical, but keeping it consistent avoids a second
#'   solver call surprising the caller).
#' @return `"serial"` or `"parallel"`.
#' @noRd
.classify_multimediator_structure_lavaan <- function(acc, mediators, # nolint: object_length_linter.
                                                     standardized = FALSE) {
  param_table <- tryCatch(
    if (standardized) acc$param_table(standardized = TRUE)
    else acc$param_table(standardized = FALSE),
    error = function(e) NULL
  )
  if (is.null(param_table)) return("serial")

  reg <- param_table[param_table$op == "~", , drop = FALSE]
  # Any mediator regressed on another mediator => chain-like => serial.
  med_on_med <- reg$lhs %in% mediators & reg$rhs %in% mediators
  if (any(med_on_med)) return("serial")

  # Positive parallel evidence: some non-mediator outcome equation carries ALL
  # mediators as predictors (Y ~ X + M1 + ... + Mk). A serial outcome equation
  # holds only the last mediator, so it fails this test and defaults to serial.
  outcome_candidates <- unique(reg$lhs[reg$rhs %in% mediators &
                                         !reg$lhs %in% mediators])
  for (o in outcome_candidates) {
    if (all(mediators %in% reg$rhs[reg$lhs == o])) return("parallel")
  }

  "serial"
}


#' Extract Parallel Mediation Structure from a lavaan Model
#'
#' Internal worker for the parallel branch of [extract_mediation()] on lavaan
#' objects (`X -> M_j -> Y` for k independent mediators). It is the SEM analogue
#' of `.extract_parallel_mediation_lm()` and returns a `ParallelMediationData`
#' object. Total indirect effect = `sum_j a_j * b_j`.
#'
#' @param acc Fitted lavaan model.
#' @param treatment Character scalar: treatment variable name.
#' @param mediators Character vector (length >= 2): mediator names (any order;
#'   the `a_j`/`b_j` indices follow this vector).
#' @param outcome Character scalar, or `NULL` to auto-detect (the common
#'   non-mediator variable predicted by the mediators).
#' @param standardized Logical: extract standardized coefficients?
#'
#' @return A `ParallelMediationData` object.
#'
#' @details
#' Paths are located in the lavaan parameter table by variable name:
#' - `a_j`: `M_j ~ X`
#' - `b_j`: `Y ~ M_j`
#' - `c'` : `Y ~ X` (defaults to 0 with a warning if absent -- full mediation)
#'
#' Unlike the lm/glm engine -- where the `M_j` come from separate regressions so
#' `cov(a_j, b_j) = 0` -- lavaan estimates the whole system jointly, so the
#' expanded `vcov` preserves the FULL off-diagonal structure (including
#' `cov(a_j, b_j)` and `cov(a_j, a_j')`). Downstream SEs therefore reflect the
#' true joint covariance; tests must not hardcode any of these to zero.
#'
#' @noRd
.extract_parallel_mediation_lavaan <- function( # nolint: object_length_linter.
  acc,
  treatment,
  mediators,
  outcome = NULL,
  standardized = FALSE,
  statement = .parse_residual_cov("auto", mediators)) {

  # --- Input validation ---
  checkmate::assert_character(mediators, min.len = 2, unique = TRUE,
                              any.missing = FALSE, .var.name = "mediator")

  k <- length(mediators)

  # --- Parameter table & raw coefficient vector ---
  if (standardized) {
    param_table <- acc$param_table(standardized = TRUE)
    est_col <- "est.std"
  } else {
    param_table <- acc$param_table(standardized = FALSE)
    est_col <- "est"
  }
  all_coef <- acc$coef()

  # Pull a single regression coefficient (`lhs ~ rhs`) from the parameter table;
  # return NA so callers decide whether the path is required.
  get_path <- function(lhs, rhs) {
    row <- param_table[param_table$lhs == lhs &
                         param_table$op == "~" &
                         param_table$rhs == rhs, ]
    if (nrow(row) == 0) return(NA_real_)
    row[[est_col]][1]
  }

  # --- a paths: treatment predicts each mediator (validated up front) ---
  a_paths <- vapply(seq_len(k), function(j) {
    val <- get_path(mediators[j], treatment)
    if (is.na(val)) {
      stop(sprintf("Could not find a path (%s ~ %s).", mediators[j], treatment),
           call. = FALSE)
    }
    val
  }, numeric(1))

  # --- Auto-detect outcome: the common non-mediator predicted by a mediator ---
  if (is.null(outcome)) {
    is_pred <- param_table$op == "~" & param_table$rhs %in% mediators
    med_effects <- param_table[is_pred & !param_table$lhs %in% mediators, ]
    if (nrow(med_effects) == 0) {
      stop(sprintf(
        paste0("Could not auto-detect outcome: no regression has a mediator ",
               "(%s) as a predictor. Please specify the 'outcome' argument."),
        paste(mediators, collapse = ", ")
      ), call. = FALSE)
    }
    outcome <- med_effects$lhs[1]
  }
  checkmate::assert_string(outcome, .var.name = "outcome")

  .stop_on_wrong_sem_arrows(param_table, mediators, outcome, "parallel")

  # --- b paths: outcome regressed on each mediator ---
  b_paths <- vapply(seq_len(k), function(j) {
    val <- get_path(outcome, mediators[j])
    if (is.na(val)) {
      stop(sprintf("Could not find b path (%s ~ %s).", outcome, mediators[j]),
           call. = FALSE)
    }
    val
  }, numeric(1))

  # --- c-prime path: direct treatment-to-outcome effect (may be absent) ---
  c_prime <- get_path(outcome, treatment)
  if (is.na(c_prime)) {
    c_prime <- 0
    warning("Direct effect (c-prime path) not found in model. Setting to 0.",
            call. = FALSE)
  }

  # --- Estimates + vcov with interleaved structural aliases ----------------
  # Expose named aliases a1, b1, ..., ak, bk, c_prime (matching paths()) on top
  # of lavaan's raw parameter vector, and copy the FULL covariance row/column of
  # each source parameter. In single-equation SEM the system is estimated
  # jointly, so every off-diagonal (cov(a_j, b_j), cov(a_j, a_j'), cov(b_j, c'))
  # is real and is preserved here.
  alias_var <- character(0)
  alias_val <- numeric(0)
  for (j in seq_len(k)) {
    alias_var[paste0("a", j)] <- paste0(mediators[j], "~", treatment)
    alias_val[paste0("a", j)] <- a_paths[j]
    alias_var[paste0("b", j)] <- paste0(outcome, "~", mediators[j])
    alias_val[paste0("b", j)] <- b_paths[j]
  }
  alias_var["c_prime"] <- paste0(outcome, "~", treatment)
  alias_val["c_prime"] <- c_prime

  .stop_on_unidentified(acc$ident_model, alias_var, standardized)
  vcov_mat <- acc$vcov()
  estimates <- all_coef
  aliases_to_add <- names(alias_var)[!names(alias_var) %in% names(estimates)]
  for (al in names(alias_var)) estimates[al] <- alias_val[[al]]

  source_idx <- .lavaan_alias_source_idx_from_names(acc, alias_var, names(all_coef))

  vcov_expanded <- .expand_vcov_with_aliases(
    vcov_mat,
    source_idx = source_idx,
    aliases_to_add = aliases_to_add
  )

  # --- Residual standard deviations (sqrt of estimated error variances) ---
  get_resid_sd <- function(v) {
    row <- param_table[param_table$lhs == v &
                         param_table$op == "~~" &
                         param_table$rhs == v, ]
    if (nrow(row) == 0) return(NA_real_)
    val <- row[[est_col]][1]
    if (is.na(val) || val < 0) return(NA_real_)
    sqrt(val)
  }
  sigma_mediators <- unname(vapply(mediators, get_resid_sd, numeric(1)))
  if (all(is.na(sigma_mediators))) sigma_mediators <- NULL
  sigma_y <- get_resid_sd(outcome)
  if (is.na(sigma_y)) sigma_y <- NULL

  # --- Predictor bookkeeping ---
  mediator_predictors <- lapply(mediators, function(m) {
    param_table[param_table$lhs == m & param_table$op == "~", "rhs"]
  })
  outcome_predictors <- param_table[param_table$lhs == outcome &
                                      param_table$op == "~", "rhs"]

  # --- Data, sample size, convergence ---
  data <- tryCatch({
    d <- acc$data()
    if (is.matrix(d)) as.data.frame(d) else if (is.data.frame(d)) d else NULL
  }, error = function(e) NULL)

  n_obs <- .lavaan_n_obs(acc)

  converged <- acc$converged()

  # --- Assemble ParallelMediationData ---
  ParallelMediationData(
    a_paths = a_paths,
    b_paths = b_paths,
    c_prime = c_prime,
    estimates = estimates,
    vcov = vcov_expanded,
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
    source_package = "lavaan",
    residual_cov = .sem_residual_record(acc, mediators, treatment, outcome, statement, standardized),
    residual_params = .sem_residual_params(acc, param_table, mediators, treatment, outcome, standardized)
  )
}


#' Find product regressors involving the treatment or a mediator in a lavaan fit
#'
#' Flags regression predictors written as `a:b` with a component in `vars`,
#' plus any explicit `interaction` column name that appears as a predictor. A
#' product precomputed as a plain data column (e.g. `XM`) is only recognized
#' when named through `interaction`.
#'
#' @param acc A fitted lavaan object.
#' @param vars Character vector: treatment and mediator names.
#' @param interaction Optional character: product column name(s).
#' @noRd
.find_product_terms_lavaan <- function(acc, vars, interaction = NULL) {
  pt <- tryCatch(acc$partable(), error = function(e) NULL)
  if (is.null(pt)) return(character(0))
  reg <- pt[pt$op == "~", , drop = FALSE]
  is_prod <- vapply(strsplit(reg$rhs, ":", fixed = TRUE),
                    function(parts) length(parts) > 1L && any(parts %in% vars),
                    logical(1))
  if (length(interaction)) is_prod <- is_prod | reg$rhs %in% interaction
  # Return early: paste0() on zero-length vectors still yields ": ".
  if (!any(is_prod)) return(character(0))
  unique(paste0(reg$lhs[is_prod], ": ", reg$rhs[is_prod]))
}


#' Locate a treatment-by-mediator interaction term in a lavaan outcome equation
#'
#' In lavaan the interaction enters as a product predictor of the outcome (a data
#' column, e.g. `XM`). This returns its coefficient name, preferring an explicit
#' `interaction` argument and otherwise trying `treatment:mediator` /
#' `mediator:treatment`. Returns `NA_character_` when none is found.
#'
#' @noRd
.find_interaction_term_lavaan <- function(acc, treatment, mediator, # nolint: object_length_linter.
                                          interaction = NULL,
                                          standardized = FALSE) {
  pt <- tryCatch(
    if (standardized) acc$param_table(standardized = TRUE)
    else acc$param_table(standardized = FALSE),
    error = function(e) NULL
  )
  if (is.null(pt)) return(NA_character_)
  reg <- pt[pt$op == "~", , drop = FALSE]
  outc <- unique(reg$lhs[reg$rhs == mediator & reg$lhs != mediator])
  if (length(outc) == 0) return(NA_character_)
  preds <- reg$rhs[reg$lhs == outc[1]]
  cand <- c(interaction, paste0(treatment, ":", mediator),
            paste0(mediator, ":", treatment))
  cand <- cand[!is.null(cand) & nzchar(cand)]
  hit <- cand[cand %in% preds]
  if (length(hit)) hit[1] else NA_character_
}


#' Reject treatment products the four-way worker cannot represent
#'
#' The four-way formulas use one `a` path (the treatment coefficient in the
#' mediator equation) and one X x M product in the outcome equation. A product
#' involving the treatment anywhere else changes the effects the worker would
#' report without changing any coefficient it reads: with `m ~ x + w + x:w` the
#' `x` coefficient is the effect at `w = 0`, not the average `a` path. A product
#' is recognized by name (`x:w`) or, for a product column built by hand (`xw`),
#' by equality (to 1e-12) with the treatment times another column of the data.
#' A covariate that equals such a product exactly is indistinguishable from one
#' and is rejected too. Only variables in the model are in `data`, so a
#' hand-built product whose second factor is not in the model is not recognized.
#'
#' @param param_table Parameter table (`lhs`, `op`, `rhs`).
#' @param data Data frame of the model variables, or `NULL`.
#' @param int_term The X x M product accepted in the outcome equation.
#' @noRd
.stop_on_four_way_products <- function(param_table, data, treatment, mediator, # nolint: object_length_linter.
                                       outcome, int_term) {
  reg <- param_table[param_table$op == "~", , drop = FALSE]
  is_trt_product <- function(pred) {
    parts <- strsplit(pred, ":", fixed = TRUE)[[1L]]
    if (length(parts) > 1L && treatment %in% parts) return(TRUE)
    if (is.null(data) || !all(c(pred, treatment) %in% names(data))) return(FALSE)
    p <- data[[pred]]
    x <- data[[treatment]]
    if (!is.numeric(p) || !is.numeric(x) || length(unique(p)) < 2L) return(FALSE)
    # A product x * z is nonzero only where x is, so a handful of such rows
    # rejects nearly every candidate column before the full comparison.
    nz <- which(is.finite(x) & x != 0)
    probe <- nz[seq_len(min(length(nz), 25L))]
    for (z in setdiff(names(data), c(pred, treatment))) {
      zz <- data[[z]]
      if (!is.numeric(zz)) next
      if (length(probe) && !isTRUE(all.equal(p[probe], x[probe] * zz[probe],
                                             tolerance = 1e-12))) {
        next
      }
      if (isTRUE(all.equal(p, x * zz, tolerance = 1e-12))) return(TRUE)
    }
    FALSE
  }
  check <- function(eq, preds, what) {
    hit <- preds[vapply(preds, is_trt_product, logical(1))]
    if (length(hit)) {
      fmt <- "The four-way decomposition does not support a treatment product "
      fmt <- paste0(fmt, "in the %s equation (%s ~ %s): it changes the effects ")
      fmt <- paste0(fmt, "without changing a coefficient the decomposition reads. ")
      fmt <- paste0(fmt, "Remove it, or fit the model without the four-way decomposition.")
      msg <- sprintf(fmt, what, eq, hit[1L])
      stop(msg, call. = FALSE)
    }
  }
  check(mediator, setdiff(reg$rhs[reg$lhs == mediator], treatment), "mediator")
  check(outcome, setdiff(reg$rhs[reg$lhs == outcome],
                         c(treatment, mediator, int_term)), "outcome")
  invisible(NULL)
}


#' Extract Treatment-Mediator Interaction Structure from a lavaan Model
#'
#' @description
#' Internal worker for the four-way (VanderWeele 2014) branch of
#' [extract_mediation()] on lavaan objects. The SEM analogue of
#' `.extract_interaction_mediation_lm()`: it returns an `InteractionMediationData`
#' object for continuous `Y` and `M` with binary treatment and reference level
#' `m_star`.
#'
#' @details
#' Because lavaan fits one joint system, the expanded `vcov` preserves the FULL
#' covariance among the paths -- including `cov(beta1, theta3)` and
#' `cov(beta0, theta3)` -- unlike the block-diagonal lm/glm engine, so the
#' delta-method standard errors reflect the joint estimation. The mediator
#' intercept `beta0` (needed for INTref) is read from the `~1` row, so the model
#' must be fit with `meanstructure = TRUE`.
#'
#' The effects are for the treatment contrast 0 to 1, whatever the coding of
#' the treatment (as on the lm/glm route). The covariate part of
#' \eqn{E[M \mid X = 0]}{E[M | X = 0]} uses sample means, case-weighted when
#' the fit has sampling weights, and the standard errors are conditional on
#' them. A treatment product in the mediator equation, or a
#' treatment-by-covariate product in the outcome equation, is an error.
#'
#' @param int_term Character: the interaction (product) coefficient name in the
#'   outcome equation.
#' @param m_star Numeric scalar reference mediator level.
#' @inheritParams .extract_serial_mediation_lavaan
#' @return An `InteractionMediationData` object.
#' @noRd
.extract_interaction_mediation_lavaan <- function( # nolint: object_length_linter.
  acc,
  treatment,
  mediator,
  int_term,
  outcome = NULL,
  m_star = 0,
  standardized = FALSE) {

  checkmate::assert_string(treatment, .var.name = "treatment")
  checkmate::assert_string(mediator, .var.name = "mediator")
  checkmate::assert_string(int_term, .var.name = "interaction")
  checkmate::assert_number(m_star, .var.name = "m_star")

  if (standardized) {
    param_table <- acc$param_table(standardized = TRUE)
    est_col <- "est.std"
  } else {
    param_table <- acc$param_table(standardized = FALSE)
    est_col <- "est"
  }
  all_coef <- acc$coef()

  get_path <- function(lhs, rhs) {
    row <- param_table[param_table$lhs == lhs & param_table$op == "~" &
                         param_table$rhs == rhs, ]
    if (nrow(row) == 0) return(NA_real_)
    row[[est_col]][1]
  }

  # Outcome: a non-mediator variable predicted by the mediator.
  if (is.null(outcome)) {
    is_pred <- param_table$op == "~" & param_table$rhs == mediator &
      param_table$lhs != mediator
    cand <- param_table$lhs[is_pred]
    if (!length(cand)) {
      stop(paste0("Could not auto-detect outcome (no regression has '", mediator,
                  "' as a predictor). Please specify the 'outcome' argument."),
           call. = FALSE)
    }
    outcome <- cand[1]
  }

  .stop_on_wrong_sem_arrows(param_table, mediator, outcome)
  beta1  <- get_path(mediator, treatment)   # a path, treatment on mediator
  if (is.na(beta1)) {
    stop(sprintf("Could not find a path (%s ~ %s).", mediator, treatment), call. = FALSE)
  }
  theta2 <- get_path(outcome, mediator)     # b
  if (is.na(theta2)) {
    stop(sprintf("Could not find b path (%s ~ %s).", outcome, mediator), call. = FALSE)
  }
  theta3 <- get_path(outcome, int_term)     # interaction
  if (is.na(theta3)) {
    stop(sprintf("Could not find interaction path (%s ~ %s).", outcome, int_term),
         call. = FALSE)
  }
  theta1 <- get_path(outcome, treatment)    # c' (may be absent)
  if (is.na(theta1)) {
    theta1 <- 0
    warning("Direct effect (c-prime path) not found in model. Setting to 0.",
            call. = FALSE)
  }

  # Mediator intercept E[M | X=0, C=0], from the `~1` row (needs meanstructure).
  b0_row <- param_table[param_table$lhs == mediator & param_table$op == "~1", ]
  if (nrow(b0_row) == 0) {
    stop(paste0("Four-way decomposition needs the mediator intercept E[M | X=0]; ",
                "refit the lavaan model with meanstructure = TRUE."), call. = FALSE)
  }
  beta0 <- b0_row[[est_col]][1]

  data <- tryCatch({
    d <- acc$data()
    if (is.matrix(d)) as.data.frame(d) else if (is.data.frame(d)) d else NULL
  }, error = function(e) NULL)
  .stop_on_four_way_products(param_table, data, treatment, mediator, outcome,
                             int_term)

  # Covariate contribution to E[M | X=0]: mediator predictors other than the
  # treatment, evaluated at their (case-weighted, when the fit has weights)
  # sample means, as the lm/glm route does.
  m_covs <- setdiff(param_table$rhs[param_table$lhs == mediator &
                                      param_table$op == "~"], treatment)
  c_bar <- numeric(0)
  cov_est <- numeric(0)
  if (length(m_covs)) {
    w <- if (is.function(acc$weights)) acc$weights() else NULL
    if (is.null(data) || !all(m_covs %in% names(data)) ||
          !all(vapply(m_covs, function(cv) is.numeric(data[[cv]]), logical(1)))) {
      stop("Cannot compute the covariate means for E[M | X = 0] (four-way ",
           "decomposition) for: ", paste(m_covs, collapse = ", "), ".",
           call. = FALSE)
    }
    if (!is.null(w) && length(w) != nrow(data)) {
      stop("The sampling weights do not match the rows of the model data.",
           call. = FALSE)
    }
    c_bar <- vapply(m_covs, function(cv) {
      if (is.null(w)) mean(data[[cv]]) else sum(data[[cv]] * w) / sum(w)
    }, numeric(1))
    for (cv in m_covs) {
      cov_est[paste0("m_", cv)] <- get_path(mediator, cv)
    }
    # Keep the exact means with @data so the delta-method gradients reuse them.
    attr(data, "medfit_covariate_means") <- c_bar
    attr(data, "medfit_covariate_rows") <- as.matrix(data[, m_covs, drop = FALSE])
    attr(data, "medfit_weights") <- w
  }
  ref <- .reference_mean(TRUE, c_bar)
  m_ref <- .reference_mean_value(ref, c(b0 = beta0, cov_est))
  # An ordered variable has a probit equation.
  linear <- !any(c(mediator, outcome) %in% acc$names("ov.ord"))
  data <- .store_reference_mean(data, if (linear) ref)

  cde     <- theta1 + theta3 * m_star
  int_med <- theta3 * beta1
  pie     <- theta2 * beta1
  int_ref <- theta3 * (m_ref - m_star)
  nde   <- cde + int_ref
  nie   <- int_med + pie
  total <- nde + nie

  # Estimates + interaction aliases; single SEM keeps the full joint covariance.
  alias_var <- c(
    a = paste0(mediator, "~", treatment),
    b = paste0(outcome, "~", mediator),
    c_prime = paste0(outcome, "~", treatment),
    theta3 = paste0(outcome, "~", int_term),
    b0 = paste0(mediator, "~1")
  )
  alias_val <- c(a = beta1, b = theta2, c_prime = theta1, theta3 = theta3, b0 = beta0)
  # Mediator-covariate coefficients: the gradient of INTref, NDE and TE has a
  # g * cbar term and cov(g, b0) that need these rows.
  if (length(cov_est)) {
    alias_var[names(cov_est)] <- paste0(mediator, "~", sub("^m_", "", names(cov_est)))
    alias_val[names(cov_est)] <- cov_est
  }
  .stop_on_unidentified(acc$ident_model, alias_var, standardized)
  vcov_mat <- acc$vcov()
  estimates <- all_coef
  aliases_to_add <- names(alias_var)[!names(alias_var) %in% names(estimates)]
  for (al in names(alias_var)) estimates[al] <- alias_val[[al]]
  source_idx <- .lavaan_alias_source_idx_from_names(acc, alias_var, names(all_coef))
  vcov_expanded <- .expand_vcov_with_aliases(
    vcov_mat, source_idx = source_idx, aliases_to_add = aliases_to_add
  )

  get_resid_sd <- function(v) {
    row <- param_table[param_table$lhs == v & param_table$op == "~~" &
                         param_table$rhs == v, ]
    if (nrow(row) == 0) return(NA_real_)
    val <- row[[est_col]][1]
    if (is.na(val) || val < 0) return(NA_real_)
    sqrt(val)
  }
  sigma_m <- get_resid_sd(mediator)
  if (is.na(sigma_m)) sigma_m <- NULL
  sigma_y <- get_resid_sd(outcome)
  if (is.na(sigma_y)) sigma_y <- NULL

  mediator_predictors <- param_table$rhs[param_table$lhs == mediator &
                                           param_table$op == "~"]
  outcome_predictors <- param_table$rhs[param_table$lhs == outcome &
                                          param_table$op == "~"]
  n_obs <- .lavaan_n_obs(acc)
  converged <- acc$converged()

  InteractionMediationData(
    a_path = beta1, b_path = theta2, c_prime = theta1, interaction = theta3,
    cde = cde, int_ref = int_ref, int_med = int_med, pie = pie,
    nde = nde, nie = nie, total_effect = total, m_star = m_star,
    estimates = estimates, vcov = vcov_expanded,
    sigma_m = sigma_m, sigma_y = sigma_y,
    treatment = treatment, mediator = mediator, outcome = outcome,
    mediator_predictors = mediator_predictors,
    outcome_predictors = outcome_predictors,
    data = data, n_obs = as.integer(n_obs),
    converged = converged, source_package = "lavaan",
    residual_params = .sem_residual_params(acc, param_table, mediator, treatment, outcome, standardized)
  )
}

# Map structural aliases to lavaan's free-parameter vector ----------------
#
# lavaan names a free parameter by its user label when one is set (e.g. "aa"
# in `M ~ aa*X`) and otherwise by the "lhs op rhs" form ("M~X", "M~1"). The
# name therefore cannot be rebuilt from variable names alone; look each path
# up in parTable() and use its label if non-empty. Returns an integer index
# into `orig_names` per alias (NA when the path is absent or not free), for
# .expand_vcov_with_aliases().
.lavaan_alias_source_idx <- function(acc, lhs, rhs, op = "~", orig_names) {
  pt <- acc$partable()
  op <- rep_len(op, length(lhs))
  idx <- vapply(seq_along(lhs), function(i) {
    row <- which(pt$lhs == lhs[[i]] & pt$op == op[[i]] & pt$rhs == rhs[[i]])
    if (length(row) == 0L) return(NA_integer_)
    lab <- pt$label[row[1L]]
    nm <- if (!is.na(lab) && nzchar(lab)) lab else paste0(lhs[[i]], op[[i]], rhs[[i]])
    match(nm, orig_names)
  }, integer(1))
  stats::setNames(idx, names(lhs))
}

# Names under which name-based consumers (probmed) look up the simple path
# coefficients: m_<treatment> (the a path), y_<mediator> (b), y_<treatment>
# (c'). Returned named by the structural alias each one repeats ("a", "b",
# "c_prime"). Only an observed, continuous treatment, mediator and outcome
# get them: a latent variable has no column for a probmed bootstrap to
# simulate, and an ordered one is not Gaussian, so those fits return
# character(0) and stay plugin-only. The caller does not add them to a
# standardized extraction: probmed simulates the variables of @data, which are
# not on the standardized scale.
.lavaan_probmed_alias_names <- function(acc, treatment, mediator, outcome) {
  checkmate::assert_class(acc, "sem_accessors", .var.name = "acc")
  checkmate::assert_string(treatment, .var.name = "treatment")
  checkmate::assert_string(mediator, .var.name = "mediator")
  checkmate::assert_string(outcome, .var.name = "outcome")

  vars <- c(treatment, mediator, outcome)
  observed <- all(vars %in% acc$names("ov"))
  if (!observed || any(vars %in% acc$names("ov.ord"))) {
    return(character(0))
  }
  c(
    a = paste0("m_", treatment),
    b = paste0("y_", mediator),
    c_prime = paste0("y_", treatment)
  )
}

# Same, for aliases given in "lhs~rhs" / "lhs~1" form (named character vector).
.lavaan_alias_source_idx_from_names <- function(acc, alias_var, orig_names) { # nolint: object_length_linter.
  is_int <- grepl("~1$", alias_var)
  .lavaan_alias_source_idx(
    acc,
    lhs = stats::setNames(sub("~.*$", "", alias_var), names(alias_var)),
    rhs = ifelse(is_int, "", sub("^[^~]*~", "", alias_var)),
    op = ifelse(is_int, "~1", "~"),
    orig_names = orig_names
  )
}

#' Register lavaan Method for extract_mediation
#'
#' This function is called from `.onLoad()` to register the S7 method
#' for lavaan objects when the lavaan package is available.
#'
#' @noRd
.register_lavaan_method <- function() {
  if (requireNamespace("lavaan", quietly = TRUE)) {
    # Get the lavaan S4 class
    lavaan_class <- tryCatch({
      S7::as_class(methods::getClass("lavaan", where = asNamespace("lavaan")))
    }, error = function(e) {
      NULL
    })

    if (!is.null(lavaan_class)) {
      # Register the method
      S7::method(extract_mediation, lavaan_class) <- extract_mediation_lavaan
    }
  }
}

# Sample size of a lavaan fit, as a whole number. lavaan normalizes sampling
# weights to sum to N, so lavInspect(fit, "nobs") can read N - 1e-13 (e.g.
# 355.99999999999994); as.integer() would truncate that to N - 1 and the
# MediationData validator would reject the object. Multiple groups: the total.
#' @noRd
.lavaan_n_obs <- function(acc) {
  as.integer(round(sum(acc$nobs())))
}
