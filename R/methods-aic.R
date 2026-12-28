# AIC() and BIC() for SEMFit.
#
# Two values are comparable only when the fits share their observed variables (a product term adds a column to the
# likelihood). A fit with `fixed_x` has a likelihood that is conditional on its fixed block, so two such values are
# comparable only when the fixed sets and the estimation data agree. Base R's `AIC()`/`BIC()` reach `logLik()`
# through their default methods and would rank incompatible likelihoods; these methods refuse instead. They dispatch
# on the first argument only (a base-R limit): `AIC(lm_fit, sem_fit)` never reaches this code.

# The fixed set of a fit, sorted: what its likelihood conditions on.
.sem_fixed_signature <- function(fit) {
  sort(fit@internals$fixed_x %||% character())
}

# Error when the fits do not share a fixed set, or (when anything is fixed) the estimation data.
.sem_check_comparable <- function(models) {
  if (length(models) < 2L) {
    return(invisible(TRUE))
  }
  fiml <- vapply(models, .sem_fiml_is, logical(1))
  if (any(fiml)) {
    if (!all(fiml)) stop("FIML and listwise likelihood contexts cannot be compared", call. = FALSE)
    lapply(models, .sem_fiml_require)
    if (!all(vapply(models[-1L], function(x) identical(x@data, models[[1L]]@data), logical(1)))) {
      stop("FIML likelihood comparisons require identical model variables and retained rows", call. = FALSE)
    }
  }
  sets <- lapply(models, .sem_fixed_signature)
  if (!all(vapply(sets[-1L], identical, logical(1), sets[[1L]]))) {
    desc <- vapply(sets, function(s) if (length(s)) paste(s, collapse = ", ") else "none", character(1))
    stop("the fits have different `fixed_x` sets (", paste(sprintf("%s: %s", names(models), desc), collapse = "; "),
         "): their likelihoods condition on different variables, so they cannot be compared", call. = FALSE)
  }
  if (length(sets[[1L]])) {
    tryCatch(.sem_anova_same_data(models), error = function(e) {
      stop(conditionMessage(e), " With `fixed_x` the likelihood conditions on the data's fixed block.",
           call. = FALSE)
    })
  }
  invisible(TRUE)
}

# The fixed-set check for a logLik passed beside SEMFits (`.sem_ic_table()`): `sets` are the named sorted fixed sets
# of the fits and of the logLik bases. The message is deliberately duplicated from `.sem_check_comparable()`:
# test-sem-fixed-x-compare.R and tests/sim/sem-fixed-x-gate.R mutate that function's text, so it must stay unchanged.
.sem_check_basis_fixed_sets <- function(sets) {
  if (!all(vapply(sets[-1L], identical, logical(1), sets[[1L]]))) {
    desc <- vapply(sets, function(s) if (length(s)) paste(s, collapse = ", ") else "none", character(1))
    stop("the fits have different `fixed_x` sets (", paste(sprintf("%s: %s", names(sets), desc), collapse = "; "),
         "): their likelihoods condition on different variables, so they cannot be compared", call. = FALSE)
  }
  invisible(TRUE)
}

# Refuse a model test (`anova()`, `mbco_sem()`) for a fit whose global test is invalid because of a product term
# (see `.sem_product_modeltest()`). `what` names the refused function in the message.
.sem_check_modeltest <- function(models, what) {
  for (i in seq_along(models)) {
    reason <- .sem_modeltest_reason(models[[i]])
    if (!is.null(reason)) {
      nm <- names(models)[i]
      who <- if (length(nm) && !is.na(nm) && nzchar(nm)) paste0("'", nm, "', ") else ""
      stop(.product_condition(paste0(
        what, " is not available for ", who, "a model with a product term: ", reason, ". The model test and a ",
        "likelihood-ratio contrast against another fit are not chi-square there. The coefficients and the ",
        "sandwich standard errors (`se_type = \"sandwich\"`, observed information) are unaffected."
      ), "medfit_error_product_modeltest"))
    }
  }
  invisible(TRUE)
}

# AIC() and BIC() only: fits over different observed variables (a product column is one) have likelihoods of
# different data, so they would rank incomparable values. (`anova()` has its own message for this.)
.sem_check_same_observed <- function(models) {
  if (length(models) < 2L) {
    return(invisible(TRUE))
  }
  obs <- lapply(models, function(m) sort(m@internals$ram$obs))
  if (!all(vapply(obs[-1L], identical, logical(1), obs[[1L]]))) {
    stop(.product_condition(paste0(
      "the fits use different observed variables (",
      paste(sprintf("%s: %s", names(models), vapply(obs, paste, character(1), collapse = ", ")), collapse = "; "),
      "): their likelihoods describe different data (a product term adds a column), so AIC and BIC cannot be ",
      "compared"
    ), "medfit_error_product_observed"))
  }
  invisible(TRUE)
}

# The `medfit_basis` of a logLik argument as list(twolevel, fixed_x), or NULL when it has none. The attribute is read
# exactly, and one that is not a list (a forged or foreign attribute) is ignored; a missing fixed_x is the empty set.
.sem_read_basis <- function(x) {
  b <- attr(x, "medfit_basis", exact = TRUE)
  if (!is.list(b)) {
    return(NULL)
  }
  fixed_x <- b[["fixed_x"]] %||% character()
  if (!is.atomic(fixed_x)) {
    return(NULL)
  }
  list(twolevel = isTRUE(b[["twolevel"]]), fixed_x = sort(as.character(fixed_x)))
}

.sem_ic_table <- function(object, dots, exprs, penalty) {
  models <- c(list(object), dots)
  nm <- vapply(exprs, function(e) if (is.language(e)) paste(deparse(e), collapse = "") else NA_character_, "")
  # a call that passes the fits by value (do.call) has no expression to name them by; number them instead
  if (anyNA(nm) || anyDuplicated(nm)) nm <- paste0("model", seq_along(models))
  names(models) <- nm
  sem <- vapply(models, function(m) S7::S7_inherits(m, SEMFit), logical(1))
  # #670, #708: native two-level fits compared with each other pass the two-level same-data checks (observed variables,
  # rows, cluster assignment); a mixed call is refused before the single-level same-data checks, which read
  # `ram$obs`. Single-fit AIC() and BIC() never reach this table.
  if (all(sem) && .sem_twolevel_all(models)) {
    # D3, D9: the single-level same-data and comparability checks read `ram$obs` and are never reached here
    .sem_twolevel_same_data(models, "AIC() or BIC() of several fits")
    return(.sem_ic_values(models, penalty))
  } else {
    for (m in models[sem]) {
      .sem_twolevel_refuse(m, "AIC() or BIC() of several fits", hint = .sem_twolevel_compare_hint, yet = FALSE)
    }
  }
  # a logLik passed beside a SEMFit carries the basis of the fit it came from (`.sem_loglik_basis()`): refuse a
  # two-level one the same way. A logLik without the attribute (stats::logLik of an lm) is not checked.
  basis <- Filter(Negate(is.null), lapply(models[!sem], .sem_read_basis))
  for (b in basis) {
    if (b$twolevel) {
      .twolevel_abort(paste0("AIC() or BIC() of several fits is not available for a native two-level fit; ",
                             .sem_twolevel_compare_hint), "medfit_error_twolevel_unsupported")
    }
  }
  if (any(vapply(models[sem], .sem_fiml_is, logical(1))) && !all(sem)) {
    stop("FIML likelihood comparisons require supported SEMFit contexts; cannot compare another class: ",
         paste(names(models)[!sem], collapse = ", "), call. = FALSE)
  }
  if (any(vapply(models[sem], function(m) length(.sem_fixed_signature(m)) > 0L, logical(1))) && !all(sem)) {
    stop("a SEMFit with `fixed_x` has a conditional likelihood and cannot be compared with a model of another class: ",
         paste(names(models)[!sem], collapse = ", "), call. = FALSE)
  }
  .sem_check_same_observed(models[sem])
  .sem_check_comparable(models[sem])
  # last of the refusals, so every input that errored before keeps its exact error: a logLik whose fixed set differs
  # from the fits' (a conditional against a joint likelihood) used to return a table
  if (length(basis)) {
    .sem_check_basis_fixed_sets(c(lapply(models[sem], .sem_fixed_signature), lapply(basis, function(b) b$fixed_x)))
  }
  .sem_ic_values(models, penalty)
}

.sem_ic_values <- function(models, penalty) {
  lls <- lapply(models, stats::logLik)
  df <- vapply(lls, attr, numeric(1), "df")
  val <- -2 * vapply(lls, as.numeric, numeric(1)) + penalty(lls) * df
  data.frame(df = df, ic = unname(val), row.names = names(models))
}

#' @noRd
S7::method(AIC, SEMFit) <- function(object, ..., k = 2) {
  dots <- list(...)
  if (!length(dots)) {
    return(stats::AIC(stats::logLik(object), k = k))
  }
  exprs <- c(list(substitute(object)), as.list(substitute(list(...)))[-1L])
  out <- .sem_ic_table(object, dots, exprs, function(lls) k)
  names(out)[2L] <- "AIC"
  out
}

#' @noRd
S7::method(BIC, SEMFit) <- function(object, ...) {
  dots <- list(...)
  if (!length(dots)) {
    return(stats::BIC(stats::logLik(object)))
  }
  exprs <- c(list(substitute(object)), as.list(substitute(list(...)))[-1L])
  out <- .sem_ic_table(object, dots, exprs, function(lls) log(vapply(lls, attr, numeric(1), "nobs")))
  names(out)[2L] <- "BIC"
  out
}
