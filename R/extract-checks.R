# Checks on what is passed to extract_mediation(): that no argument is lost, that each model is the one its role needs,
# and that the arrows run treatment -> mediators -> outcome. Each stops where the effects would otherwise be wrong with
# no message (planning/specs/SPEC-parallel-residual-covariance-2026-12-30.md, defects 2, 3 and 5).


# Refuse arguments an extraction method would ignore. `dots` is the method's `as.list(substitute(list(...)))[-1L]`: not
# evaluated, and not passed on as `...`, where a name could match an argument of this function.
.stop_on_unused_args <- function(dots, known) {
  if (length(dots) == 0L) return(invisible(NULL))
  labels <- names(dots)
  .abort_unused_args(if (is.null(labels)) rep("", length(dots)) else labels, known)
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


# The name of a variable without its attributes. A name, as in `mediator = c(a = "M1")`, or a label would make
# identical() fail in the checks, which then stop a valid call or let a wrong one pass.
.plain_role <- function(x) if (is.character(x)) as.vector(x) else x


# The treatment and the mediators are different variables
.stop_on_same_role <- function(treatment, mediator) {
  if (is.character(treatment) && any(mediator %in% treatment[!is.na(treatment)])) {
    stop(sprintf("`treatment` and `mediator` both name '%s'; they must be different variables.", treatment[1L]),
         call. = FALSE)
  }
  invisible(NULL)
}


#' Refuse a mediator model whose response is not the mediator
#'
#' `a` must be the effect on the variable that has `b`: with `lm(M2 ~ X)` as the model for `M1`, or `lm(log(M) ~ X)`
#' next to `M` in the outcome model, `a * b` is no indirect effect. Accepted are the term of the coefficient itself, the
#' plain variable it is made of (for categories, coded the same way in both models), and any response with the values of
#' the coefficient's column, such as `cbind(M, 1 - M)`. A constant difference (a centered mediator, or 1 and 2 for 0 and
#' 1) leaves `a` as it is in a linear model with an intercept and in a binomial one.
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
  # A binomial fit counts successes, whatever numbers stand for the two categories
  shift <- shift && (stats::family(model_m)$family %in% c("binomial", "quasibinomial") ||
                       (attr(stats::terms(model_m), "intercept") == 1L && stats::family(model_m)$link == "identity"))
  if (.response_is_term(model_m, model_y, mediator, response) ||
        .response_is_column(model_m, model_y, mediator, shift)) {
    return(invisible(NULL))
  }
  stop(sprintf(paste0(
    "The mediator model has the response `%s`, but the mediator is '%s'. The indirect effect needs the effect of the ",
    "treatment on the same variable, coded the same way, that is in the outcome model. Fit the mediator model with ",
    "'%s' on its left side."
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


# The variable of `M`, `d$M`, `d[["M"]]` and `factor(M)`; NULL for `log(M)`, `M[n:1]` and other computed terms
.single_variable <- function(expr) {
  if (is.name(expr)) return(as.character(expr))
  if (!is.call(expr) || !is.name(expr[[1L]]) || length(expr) < 2L) return(NULL)
  op <- as.character(expr[[1L]])
  if (op %in% c("(", "factor", "as.factor") && length(expr) == 2L) return(.single_variable(expr[[2L]]))
  if (op == "$" || (op == "[[" && length(expr) == 3L && is.character(expr[[3L]]))) as.character(expr[[3L]])
}


# Is the response the term of the mediator's coefficient, by name? The rows need not be the same: `a` and `b` may come
# from two samples. A categorical variable must also give each category the same number in both models.
.response_is_term <- function(model_m, model_y, mediator, response) {
  tryCatch({
    mm <- stats::model.matrix(model_y)
    label <- attr(stats::terms(model_y), "term.labels")[attr(mm, "assign")[match(mediator, colnames(mm))]]
    term <- str2lang(label)
    # A coefficient named like its term is that of a numeric variable
    if (identical(response, term) && mediator == label) return(TRUE)
    variable <- .single_variable(response)
    if (is.null(variable) || !identical(variable, .single_variable(term))) return(FALSE)
    raw_m <- stats::model.response(stats::model.frame(model_m))
    raw_y <- stats::model.frame(model_y)[[label]]
    if (!is.null(dim(raw_m)) || !is.null(dim(raw_y))) return(FALSE)
    if (is.numeric(raw_m) && is.numeric(raw_y)) return(TRUE)
    codes_m <- unique(data.frame(value = as.character(raw_m), code = .numeric_response(model_m)))
    codes_y <- unique(data.frame(value = as.character(raw_y), code = unname(mm[, mediator])))
    both <- merge(codes_m, codes_y, by = "value")
    nrow(both) == nrow(codes_m) && nrow(both) > 1L && all(both$code.x == both$code.y)
  }, error = function(e) FALSE)
}


# The response as the fit counted it: 1 for a success, successes over trials for `cbind(M, 1 - M)`
.numeric_response <- function(model) {
  y <- stats::model.response(stats::model.frame(model))
  binomial <- stats::family(model)$family %in% c("binomial", "quasibinomial")
  if (binomial && is.factor(y)) return(as.numeric(y != levels(y)[1L]))
  if (binomial && is.matrix(y) && ncol(y) == 2L) return(unname(y[, 1L] / rowSums(y)))
  if (is.matrix(y) || !(is.numeric(y) || is.logical(y))) return(rep(NA_real_, NROW(y)))
  as.numeric(y)
}


# Do the fitted responses equal the mediator's column of the other model, row by row? Rows without weight do not count.
.response_is_column <- function(model_m, model_y, mediator, shift) {
  tryCatch({
    frame <- stats::model.frame(model_m)
    y <- stats::setNames(.numeric_response(model_m), rownames(frame))
    w <- stats::model.weights(frame)
    y <- y[!is.na(y) & (if (is.null(w)) TRUE else w > 0)]
    x <- stats::model.matrix(model_y)[, mediator]
    at <- match(names(y), names(x))
    y <- unname(y)[!is.na(at)]
    x <- unname(x)[at[!is.na(at)]]
    if (length(y) < 2L) return(FALSE)
    gap <- y - x
    if (shift) gap <- gap - gap[1L]
    all(abs(gap) <= 1e-8 * max(abs(x)) + 8 * .Machine$double.eps * max(abs(y)))
  }, error = function(e) FALSE)
}


# Variables that the right side of a fitted model uses, offsets included and removed terms aside
.used_variables <- function(model) {
  tt <- stats::terms(model)
  offsets <- as.list(attr(tt, "variables"))[-1L][attr(tt, "offset")]
  exprs <- c(lapply(attr(tt, "term.labels"), str2lang), offsets, stats::getCall(model)$offset)
  unique(unlist(lapply(exprs, .named_variables)))
}


# The variables that make up the outcome: `Y` for `Y`, `log(Y + 1)`, `Y - Y0` and `cbind(Y, n - Y)`. A baseline, a
# number of trials or a constant is no part of it.
.outcome_variables <- function(model_y) {
  expr <- .response_expr(model_y)
  if (is.null(expr)) return(NULL)
  vars <- .response_variables(expr)
  if (length(vars) < 2L) return(vars)
  setdiff(vars, .constants(vars, model_y))
}


# The same from a response expression, constants included
.response_variables <- function(expr) {
  if (is.call(expr) && identical(expr[[1L]], quote(cbind))) expr <- expr[[2L]]
  setdiff(.named_variables(expr, index = FALSE), .second_operands(expr))
}


# Refuse a mediator model with the outcome among its predictors. An outcome such as `Y1 + Y2` needs all its variables.
.stop_on_outcome_predictor <- function(med_models, model_y, mediators) {
  outcome <- .outcome_variables(model_y)
  if (length(outcome) == 0L) return(invisible(NULL))
  for (j in seq_along(med_models)) {
    if (all(outcome %in% .used_variables(med_models[[j]]))) .abort_outcome_predictor(mediators[j], outcome)
  }
  invisible(NULL)
}


# What the parallel error advises where `structure` is an argument of the call
.chain_advice <- "If the mediators form a chain, use structure = \"serial\" with them in causal order."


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
#' @param chain_advice What the error for parallel mediators advises.
#' @return `NULL`, invisibly.
#' @noRd
.stop_on_wrong_arrows <- function(med_models, model_y, mediators, structure = "serial",
                                  chain_advice = .chain_advice) {
  models <- c(med_models, list(model_y))
  if (length(med_models) != length(mediators) || !all(vapply(models, inherits, logical(1), "lm"))) {
    return(invisible(NULL))
  }
  .stop_on_outcome_predictor(med_models, model_y, mediators)
  if (length(mediators) == 1L) return(invisible(NULL))
  # A model for another mediator: the workers say which one is out of place
  # unname(): a named list of models names the result of vapply()
  if (!identical(unname(vapply(med_models, .get_response_var, "")), mediators)) return(invisible(NULL))
  used <- lapply(med_models, .used_variables)
  # The coefficient can be that of a copy (a centered mediator), so the response counts as well
  sets <- Map(function(set, model) c(set, list(.single_variable(.response_expr(model)))),
              .path_sets(models, mediators), med_models)
  for (j in seq_along(mediators)) {
    others <- if (structure == "parallel") setdiff(seq_along(mediators), j) else which(seq_along(mediators) > j)
    hit <- others[vapply(others, function(i) {
      any(vapply(sets[[i]], function(v) length(v) > 0L && all(v %in% used[[j]]), logical(1)))
    }, logical(1))]
    if (length(hit)) .abort_mediator_predictor(mediators[j], mediators[hit], structure, chain_advice)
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
  outcome <- paste(outcome, collapse = "', '")
  stop(sprintf(paste0(
    "The model for the mediator '%s' uses the outcome '%s' as a predictor. The effects would be wrong: a mediator ",
    "comes before the outcome. Remove '%s' from that model."
  ), mediator, outcome, outcome), call. = FALSE)
}


.abort_mediator_predictor <- function(mediator, other, structure, chain_advice = .chain_advice) {
  other <- paste0("'", other, "'", collapse = ", ")
  stop(if (structure == "parallel") {
    sprintf(paste0(
      "The mediators are not parallel: the model for '%s' uses %s as a predictor. The effects would leave that path ",
      "out. %s"
    ), mediator, other, chain_advice)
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
  "vcov_fun", "residual_cov"
)
