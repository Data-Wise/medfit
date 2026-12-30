# Checks on what is passed to extract_mediation(): that no argument is lost, that each model is the one its role needs,
# and that the arrows run treatment -> mediators -> outcome. Each stops where the effects would otherwise be wrong with
# no message (planning/specs/SPEC-parallel-residual-covariance-2026-12-30.md, defects 2, 3 and 5).


#' Refuse arguments an extraction method would ignore
#'
#' @param ... The `...` of the method; never evaluated.
#' @param known Argument names of the method, for the suggestion.
#' @return `NULL`, invisibly.
#' @noRd
.stop_on_unused_args <- function(..., known) {
  args <- as.list(substitute(list(...)))[-1L]
  if (length(args) == 0L) return(invisible(NULL))
  labels <- names(args)
  if (is.null(labels)) labels <- rep("", length(args))
  .abort_unused_args(labels, known)
}


.abort_unused_args <- function(labels, known) {
  shown <- ifelse(nzchar(labels), paste0("`", labels, "`"), "an unnamed argument")
  near <- unlist(lapply(labels[nzchar(labels)], function(a) {
    d <- utils::adist(a, known, ignore.case = TRUE)[1L, ]
    if (min(d) <= 2L) known[which.min(d)]
  }))
  stop(paste0(
    "extract_mediation() does not use ", paste(unique(shown), collapse = ", "), " for this kind of model.",
    if (length(near)) paste0(" Did you mean ", paste0("`", unique(near), "`", collapse = ", "), "?"),
    if ("engine" %in% labels) " `engine` belongs to fit_mediation(); extract_mediation() reads models already fitted."
  ), call. = FALSE)
}


# The treatment and the mediators are different variables
.stop_on_same_role <- function(treatment, mediator) {
  if (is.character(treatment) && any(mediator %in% treatment)) {
    stop(sprintf("`treatment` and `mediator` both name '%s'; they must be different variables.", treatment[1L]),
         call. = FALSE)
  }
  invisible(NULL)
}


#' Refuse a mediator model whose response is not the mediator
#'
#' `a` must be the effect on the variable that has `b`: with `lm(M2 ~ X)` as the model for `M1`, or `lm(log(M) ~ X)`
#' next to `M` in the outcome model, `a * b` is no indirect effect. Accepted: the mediator as named, the plain variable
#' behind its coefficient (`M` for `Myes`), and any response with the values of the mediator's column, such as
#' `as.numeric(M == "yes")` or `cbind(M, 1 - M)`; a constant difference (a centered mediator) leaves `a` as it is.
#'
#' @param model_m Fitted mediator model.
#' @param model_y Fitted model with the mediator as a predictor.
#' @param mediator Coefficient name of the mediator.
#' @param shift Is a constant difference allowed? Not where the intercept of the mediator model is used.
#' @return `NULL`, invisibly.
#' @noRd
.stop_on_other_response <- function(model_m, model_y, mediator, shift = TRUE) {
  if (!inherits(model_m, "lm") || !inherits(model_y, "lm")) return(invisible(NULL))
  response <- .response_expr(model_m)
  # A mediator the outcome model lacks has its own error later
  if (is.null(response) || !is.character(mediator) || !mediator %in% names(stats::coef(model_y))) {
    return(invisible(NULL))
  }
  label <- .plain_label(response)
  if (identical(label, .plain_label(mediator))) return(invisible(NULL))
  variable <- .single_variable(response)
  if (length(variable) == 1L && variable %in% .variables_behind(model_y, mediator) &&
        .is_single_variable_term(model_y, mediator)) {
    return(invisible(NULL))
  }
  if (.response_is_column(model_m, model_y, mediator, shift)) return(invisible(NULL))
  stop(sprintf(paste0(
    "The mediator model has the response `%s`, but the mediator is '%s'. The indirect effect needs the effect of the ",
    "treatment on the same variable that is in the outcome model. Fit the mediator model with '%s' on its left side."
  ), paste(deparse(response), collapse = " "), mediator, mediator), call. = FALSE)
}


# The same for each of several mediators, against every later model that has it as a predictor. The workers report a
# model for another mediator, with its position, so only a transform of the right one is left to find here.
.stop_on_transformed_responses <- function(med_models, model_y, mediators, shift = TRUE) {
  for (i in seq_len(min(length(mediators), length(med_models)))) {
    if (!inherits(med_models[[i]], "lm") || !identical(.get_response_var(med_models[[i]]), mediators[i])) next
    for (later in c(med_models[-i], list(model_y))) {
      .stop_on_other_response(med_models[[i]], later, mediators[i], shift)
    }
  }
  invisible(NULL)
}


# Left side of the formula of a fitted model, or NULL
.response_expr <- function(model) {
  f <- tryCatch(stats::formula(model), error = function(e) NULL)
  if (length(f) == 3L) f[[2L]]
}


# An expression or a name as text, spaces and backticks aside
.plain_label <- function(x) {
  if (!is.character(x)) x <- paste(deparse(x, width.cutoff = 500L), collapse = "")
  gsub("[[:space:]`]", "", x)
}


# The variable of `M`, `d$M` and `d[["M"]]`; NULL for `log(M)` and other computed terms
.single_variable <- function(expr) {
  while (is.call(expr) && identical(expr[[1L]], quote(`(`))) expr <- expr[[2L]]
  index <- is.call(expr) && is.name(expr[[1L]]) && as.character(expr[[1L]]) %in% c("$", "[[", "[")
  if (is.name(expr) || index) .named_variables(expr, index = FALSE)
}


# Is the coefficient that of a variable itself, or of a level of one (`M`, `Myes`, `factor(M)1`), not of `log(M)`?
.is_single_variable_term <- function(model, coef) {
  mm <- tryCatch(stats::model.matrix(model), error = function(e) NULL)
  at <- match(coef, colnames(mm))
  if (is.na(at)) return(FALSE)
  term <- attr(mm, "assign")[at]
  if (is.na(term) || term == 0L) return(FALSE)
  expr <- str2lang(attr(stats::terms(model), "term.labels")[term])
  if (is.call(expr) && as.character(expr[[1L]])[1L] %in% c("factor", "as.factor")) expr <- expr[[2L]]
  length(.single_variable(expr)) == 1L
}


# Do the fitted responses equal the mediator's column of the outcome model, row by row?
.response_is_column <- function(model_m, model_y, mediator, shift) {
  tryCatch({
    y <- if (inherits(model_m, "glm")) model_m[["y"]] else stats::model.response(stats::model.frame(model_m))
    x <- stats::model.matrix(model_y)[, mediator]
    if (!is.numeric(y) || !is.null(dim(y))) return(FALSE)
    if (!is.null(names(y)) && !is.null(names(x))) {
      rows <- intersect(names(y), names(x))
      y <- y[rows]
      x <- x[rows]
    }
    if (length(y) != length(x) || length(y) < 2L) return(FALSE)
    gap <- unname(y) - unname(x)
    if (shift) gap <- gap - gap[1L]
    all(abs(gap) <= 1e-8 * max(abs(x)))
  }, error = function(e) FALSE)
}


# Variables that the right side of a fitted model uses, removed terms aside
.used_variables <- function(model) {
  labels <- attr(stats::terms(model), "term.labels")
  unique(unlist(lapply(labels, function(l) .named_variables(str2lang(l)))))
}


#' Refuse mediator models with arrows against the mediation structure
#'
#' No mediator may depend on the outcome. A parallel mediator may not depend on another mediator, and a mediator of a
#' chain not on a later one: the effects would leave those paths out. Read from the variables of the terms, so
#' `log(M1)` counts.
#'
#' @param med_models List of mediator models, one per element of `mediators`.
#' @param model_y Outcome model.
#' @param mediators Coefficient names of the mediators.
#' @param structure `"parallel"` or `"serial"`; ignored for one mediator.
#' @return `NULL`, invisibly.
#' @noRd
.stop_on_wrong_arrows <- function(med_models, model_y, mediators, structure = "serial") {
  models <- c(med_models, list(model_y))
  if (length(med_models) != length(mediators) || !all(vapply(models, inherits, logical(1), "lm"))) {
    return(invisible(NULL))
  }
  used <- lapply(med_models, .used_variables)
  # Named like a coefficient; all variables of `Y - Y0` are needed, for the baseline alone is a covariate
  outcome <- .response_expr(model_y)
  outcome_vars <- if (!is.null(outcome)) .named_variables(outcome, index = FALSE)
  sets <- .path_sets(models, mediators)
  for (j in seq_along(mediators)) {
    if (length(outcome_vars) && all(outcome_vars %in% used[[j]])) {
      .abort_outcome_predictor(mediators[j], .plain_label(outcome))
    }
    others <- if (structure == "parallel") setdiff(seq_along(mediators), j) else which(seq_along(mediators) > j)
    hit <- others[vapply(others, function(i) {
      any(vapply(sets[[i]], function(v) all(v %in% used[[j]]), logical(1)))
    }, logical(1))]
    if (length(hit)) .abort_mediator_predictor(mediators[j], mediators[hit], structure)
  }
  invisible(NULL)
}


# The same for a joint fit, from its regression rows. A path fixed at 0 is no arrow.
.stop_on_wrong_sem_arrows <- function(param_table, mediators, outcome, structure = "serial") {
  est <- param_table[[if ("est.std" %in% names(param_table)) "est.std" else "est"]]
  reg <- param_table[param_table$op == "~" & !(est %in% 0), , drop = FALSE]
  for (j in seq_along(mediators)) {
    used <- reg$rhs[reg$lhs == mediators[j]]
    if (outcome %in% used) .abort_outcome_predictor(mediators[j], outcome)
    others <- if (structure == "parallel") mediators[-j] else mediators[seq_along(mediators) > j]
    hit <- intersect(others, used)
    if (length(hit)) .abort_mediator_predictor(mediators[j], hit, structure)
  }
  invisible(NULL)
}


.abort_outcome_predictor <- function(mediator, outcome) {
  stop(sprintf(paste0(
    "The model for the mediator '%s' uses the outcome '%s' as a predictor. The effects would be wrong: a mediator ",
    "comes before the outcome. Remove '%s' from that model."
  ), mediator, outcome, outcome), call. = FALSE)
}


.abort_mediator_predictor <- function(mediator, other, structure) {
  other <- paste0("'", other, "'", collapse = ", ")
  stop(if (structure == "parallel") {
    sprintf(paste0(
      "The mediators are not parallel: the model for '%s' uses %s as a predictor. The effects would leave that path ",
      "out. If the mediators form a chain, use structure = \"serial\" with them in causal order."
    ), mediator, other)
  } else {
    sprintf(paste0(
      "The mediators do not form a chain: the model for '%s' uses %s, which comes later in `mediator`, as a ",
      "predictor. List the mediators in causal order; two mediators that predict each other are not supported."
    ), mediator, other)
  }, call. = FALSE)
}


# Arguments of the lm and glm methods
.lm_extract_args <- c(
  "model_y", "treatment", "mediator", "mediator_models", "outcome", "data", "structure", "decomposition", "m_star",
  "vcov_fun"
)
