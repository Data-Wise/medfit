# The `residual_cov` argument: what the user states about the residual covariances of parallel mediators.
#
# Spec: planning/specs/SPEC-parallel-residual-covariance-2026-12-30.md, "What `residual_cov` accepts". The formulas are
# read from their trees and nothing is evaluated: R holds `M1 ~~ 0*M2` as `M1 ~ (~(0 * M2))`.


#' Read a `residual_cov` statement
#'
#' @param x `"auto"`, one formula such as `M1 ~~ M2`, or a non-empty list of formulas.
#' @param mediators Names of the mediators, two or more.
#' @return Data frame with one row per pair of mediators, in mediator order: `m1`, `m2`, `stated`, `status`
#'   (`"estimated"`, `"zero"` or `"fixed"`) and `value` (the number; `NA` for an estimated pair). A pair that is not
#'   stated is estimated. Anything else stops with class `medfit_error_residual_cov_invalid`.
#' @noRd
.parse_residual_cov <- function(x, mediators) {
  at <- utils::combn(length(mediators), 2L)
  pairs <- data.frame(m1 = mediators[at[1L, ]], m2 = mediators[at[2L, ]], stated = FALSE, status = "estimated",
                      value = NA_real_)
  if (identical(x, "auto")) return(pairs)

  for (formula in .residual_cov_formulas(x)) {
    shown <- .residual_cov_text(formula)
    left <- .residual_cov_left(formula, mediators, shown)
    for (term in .residual_cov_terms(formula[[3L]][[2L]])) {
      one <- .residual_cov_term(term, mediators, shown)
      if (identical(one$mediator, left)) {
        .abort_residual_cov("`", shown, "`: '", left, "' has no residual covariance with itself.")
      }
      i <- which((pairs$m1 == left & pairs$m2 == one$mediator) | (pairs$m1 == one$mediator & pairs$m2 == left))
      if (any(pairs$stated[i])) {
        .abort_residual_cov("`residual_cov` states the pair of '", left, "' and '", one$mediator, "' more than once.")
      }
      pairs$stated[i] <- TRUE
      if (is.null(one$value)) next
      pairs$status[i] <- if (one$value == 0) "zero" else "fixed"
      pairs$value[i] <- if (one$value == 0) 0 else one$value
    }
  }
  pairs
}


# The formulas of a statement other than "auto"
.residual_cov_formulas <- function(x) {
  if (inherits(x, "formula")) return(list(x))
  if (is.list(x) && !is.object(x)) {
    if (length(x) == 0L) .abort_residual_cov("`residual_cov` is an empty list; \"auto\" states nothing.")
    if (!all(vapply(x, inherits, logical(1), "formula"))) {
      .abort_residual_cov("Every element of a `residual_cov` list must be a formula such as M1 ~~ M2.")
    }
    return(unname(x))
  }
  .abort_residual_cov(if (is.null(x)) {
    "`residual_cov` is NULL; \"auto\" states nothing."
  } else if (identical(x, "zero")) {
    "\"zero\" is not a value of `residual_cov`; state a zero for a pair of mediators, as in M1 ~~ 0*M2."
  } else if (is.character(x) && length(x) > 1L && all(x %in% "auto")) {
    "`residual_cov` takes one \"auto\", not a vector of them."
  } else if (is.character(x)) {
    "`residual_cov` takes formulas, not strings: remove the quotes, as in M1 ~~ M2."
  } else {
    "`residual_cov` must be \"auto\", a formula such as M1 ~~ M2, or a list of such formulas."
  })
}


# A formula as the user wrote it: R prints M1 ~~ M2 as M1 ~ ~M2
.residual_cov_text <- function(formula) {
  text <- paste(deparse(formula, width.cutoff = 500L), collapse = " ")
  gsub("(~+)([^ ~])", "\\1 \\2", gsub("~ ~", "~~", text, fixed = TRUE))
}


# The mediator on the left of `~~`, after checking that the formula is one `~~` line
.residual_cov_left <- function(formula, mediators, shown) {
  tilde <- function(e) is.call(e) && identical(e[[1L]], quote(`~`))
  stop_here <- function(...) .abort_residual_cov("`", shown, "`: ", ...)
  if (length(formula) != 3L) stop_here("there is nothing on the left of ~~; write M1 ~~ M2.")
  left <- formula[[2L]]
  right <- formula[[3L]]
  if (tilde(left)) stop_here("one ~~ per formula; give several statements in a list().")
  if (!tilde(right)) stop_here("that is a path (one ~); write ~~ for a residual covariance.")
  if (length(right) != 2L) stop_here("one ~~ per formula; give several statements in a list().")
  if (tilde(right[[2L]])) stop_here("~~~ is not an operator; write ~~.")
  if (is.call(left) && identical(left[[1L]], quote(`+`))) {
    stop_here("one mediator on the left of ~~; several can be joined with + on the right.")
  }
  if (!is.name(left)) stop_here("the left side of ~~ is the name of one mediator.")
  .residual_cov_mediator(left, mediators, shown)
}


.residual_cov_mediator <- function(symbol, mediators, shown) {
  name <- as.character(symbol)
  if (!name %in% mediators) {
    .abort_residual_cov("`", shown, "`: '", name, "' is not a mediator. The mediators are ",
                        paste0("'", mediators, "'", collapse = ", "), ".")
  }
  name
}


# The terms of `M2 + 0*M3`
.residual_cov_terms <- function(e) {
  if (is.call(e) && identical(e[[1L]], quote(`+`)) && length(e) == 3L) {
    return(c(.residual_cov_terms(e[[2L]]), list(e[[3L]])))
  }
  list(e)
}


# One term: a mediator, or a number times a mediator
.residual_cov_term <- function(e, mediators, shown) {
  stop_here <- function(...) .abort_residual_cov("`", shown, "`: ", ...)
  op <- if (is.call(e) && is.name(e[[1L]])) as.character(e[[1L]]) else ""
  if (is.name(e)) return(list(mediator = .residual_cov_mediator(e, mediators, shown), value = NULL))
  if (op == "*" && length(e) == 3L) {
    value <- .residual_cov_number(e[[2L]], shown)
    if (is.null(value)) .abort_residual_cov_factor(e[[2L]], mediators, shown)
    if (!is.name(e[[3L]])) stop_here("after * comes the name of one mediator; give each mediator its own number.")
    return(list(mediator = .residual_cov_mediator(e[[3L]], mediators, shown), value = value))
  }
  if (!is.null(.residual_cov_number(e, shown))) stop_here("a number needs a mediator after it, as in 0*M2.")
  if (op %in% c("-", "+")) {
    stop_here(if (length(e) == 3L) {
      "- does not join terms; use +."
    } else {
      "a mediator takes no sign; write the number, as in -0.3*M2."
    })
  }
  stop_here("after ~~ come mediators, each with or without a number, as in M2 + 0*M3.")
}


# The value of a finite number literal, with signs and parentheses; NULL for anything that is no literal
.residual_cov_number <- function(e, shown) {
  stop_here <- function(...) .abort_residual_cov("`", shown, "`: ", ...)
  if (is.call(e) && length(e) == 2L && is.name(e[[1L]]) && as.character(e[[1L]]) %in% c("(", "-", "+")) {
    value <- .residual_cov_number(e[[2L]], shown)
    if (!is.null(value) && identical(e[[1L]], quote(`-`))) return(-value)
    return(value)
  }
  if (is.name(e) || is.call(e)) return(NULL)
  # a value put into the call by a program, not written as a literal
  if (length(e) != 1L) stop_here("a residual covariance is one finite number.")
  # NaN is NA to R as well, so it is told apart first; NA_character_ is a string as well
  if (is.atomic(e) && !is.nan(e) && is.na(e)) {
    stop_here("NA* frees a parameter in SEM text; here write M1 ~~ M2 to estimate the covariance.")
  }
  if (is.character(e)) stop_here("a number is written without quotes.")
  if (!is.numeric(e)) stop_here("a residual covariance is a number.")
  if (!is.finite(e)) stop_here("a residual covariance is a finite number.")
  as.numeric(e)
}


# What stands before `*` and is no number
.abort_residual_cov_factor <- function(factor, mediators, shown) {
  stop_here <- function(...) .abort_residual_cov("`", shown, "`: ", ...)
  if (is.call(factor) && identical(factor[[1L]], quote(start))) {
    stop_here("start() is a starting value of a fit, not a statement; write the number that fixes the covariance, ",
              "or no factor at all if the covariance is estimated.")
  }
  if (!is.name(factor)) stop_here("before * stands one number, written out.")
  if (as.character(factor) %in% mediators) stop_here("the number comes before the mediator, as in 0*M2.")
  stop_here(as.character(factor), " is a label in SEM text; write the number, or no factor at all if the ",
            "covariance is estimated.")
}


# Pairs as `residual_cov` formulas ("r") or as lines of SEM text ("sem"), one per row of `pairs` (m1, m2, status,
# value). SEM text has no backticks, so the caller checks its names against `.sem_name_re`.
.format_residual_cov <- function(pairs, as = c("r", "sem")) {
  as <- match.arg(as)
  name <- function(x) {
    if (as == "sem") return(x)
    vapply(x, function(v) deparse(as.name(v), backtick = TRUE), "", USE.NAMES = FALSE)
  }
  number <- vapply(seq_len(nrow(pairs)), function(i) {
    switch(pairs$status[i], zero = "0*", fixed = paste0(.format_number(pairs$value[i]), "*"), "")
  }, "")
  paste0(name(pairs$m1), " ~~ ", number, name(pairs$m2), recycle0 = TRUE)
}


# A number that reads back to itself, without an exponent (its "+" would split a term of SEM text)
.format_number <- function(v) {
  for (digits in c(15L, 17L)) {
    text <- format(v, digits = digits, scientific = FALSE, trim = TRUE, decimal.mark = ".")
    if (as.numeric(text) == v) break
  }
  text
}


.abort_residual_cov <- function(..., class = "medfit_error_residual_cov_invalid") {
  stop(errorCondition(paste0(...), class = class))
}
