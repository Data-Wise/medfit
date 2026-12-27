# How each regression was fitted: the records in the `equations` property.
#
# Spec: planning/specs/SPEC-equation-provenance-750-2026-12-25.md (D1 to D8). A record never states something false:
# what cannot be read or checked is NULL or NA.

.equation_fields <- c(
  "model_class", "family", "weighted", "weights", "has_offset", "offset", "row_names", "data_rows",
  "terms", "xlevels", "contrasts"
)


#' Records for the separately fitted regressions of an lm/glm extract
#'
#' @param models List of fitted models: the mediator models in order, then the
#'   outcome model.
#' @param supplied Data frame the caller supplied, or `NULL`.
#' @param used List with `data` (what becomes `@data`) and `rows`, the positions
#'   in `supplied` of the rows of `data` (see `.used_rows()`).
#' @return Named list with one record per model; the names are the coefficient
#'   prefixes of `@estimates` without the underscore.
#' @keywords internal
#' @noRd
.equation_records <- function(models, supplied, used) {
  k <- length(models) - 1L
  keys <- c(if (k == 1L) "m" else paste0("m", seq_len(k)), "y")
  if (is.null(supplied)) supplied <- used$data
  stats::setNames(
    lapply(models, .equation_record, supplied = supplied, data = used$data, rows = used$rows),
    keys
  )
}


# The records of an object, or NULL. An object saved by medfit 0.26.0 or earlier has no such property, and reading it
# with `@` is an error.
.equations_of <- function(x) if (S7::prop_exists(x, "equations")) x@equations


# One record. Everything is read from the fit's own slots: with `model = FALSE`,
# stats::model.frame() would re-run the call on data that may have changed.
.equation_record <- function(model, supplied, data, rows) {
  frame <- model[["model"]]
  n <- if (is.null(frame)) length(model[["residuals"]]) else nrow(frame)
  row_names <- if (is.null(frame)) names(model[["residuals"]]) else rownames(frame)
  if (length(row_names) != n) row_names <- rep(NA_character_, n)

  is_glm <- inherits(model, "glm")
  # A glm's `weights` are its working weights.
  prior <- if (is_glm) model[["prior.weights"]] else model[["weights"]]
  w <- .per_row_values(prior, n, none = 1, null_is_none = !is_glm)
  off <- .per_row_values(model[["offset"]], n, none = 0, null_is_none = TRUE)

  design <- .record_design(model, data)
  list(
    model_class = class(model),
    family = stats::family(model),
    weighted = w$any,
    weights = w$values,
    has_offset = off$any,
    offset = off$values,
    row_names = row_names,
    data_rows = .fitted_data_rows(model, row_names, supplied, data, rows),
    terms = design$terms,
    xlevels = design$xlevels,
    contrasts = design$contrasts
  )
}


# Weights or offset of a fit: `any` value different from `none` (NA when the slot
# cannot be read as one number per row), and the values when there is one.
.per_row_values <- function(x, n, none, null_is_none) {
  if (is.null(x)) return(list(any = if (null_is_none) FALSE else NA, values = NULL))
  if (!is.numeric(x) || length(x) != n || anyNA(x)) return(list(any = NA, values = NULL))
  x <- as.numeric(x)
  differs <- any(x != none)
  list(any = differs, values = if (differs) x else NULL)
}


# Positions of the fitted rows in `data`, or NULL. Row names alone cannot tell: a
# tibble renumbers its rows when some are dropped. Each candidate must reproduce
# the fit's model frame.
.fitted_data_rows <- function(model, row_names, supplied, data, rows) {
  frame <- model[["model"]]
  if (is.null(frame) || is.null(data) || is.null(model[["terms"]])) return(NULL)
  if (!all(all.vars(attr(model[["terms"]], "variables")) %in% names(data))) return(NULL)

  omitted <- as.integer(model[["na.action"]])
  n_supplied <- nrow(supplied)
  matches <- function(at) {
    pos <- if (identical(at, rows)) seq_along(rows) else match(at, rows, incomparables = NA)
    if (.rebuilds_frame(model, frame, data, pos)) pos
  }
  pos <- if (length(row_names) + length(omitted) == n_supplied) {
    matches(if (length(omitted)) seq_len(n_supplied)[-omitted] else seq_len(n_supplied))
  }
  if (is.null(pos)) matches(match(row_names, rownames(supplied))) else pos
}


# Do these rows of `data` give the fit's model frame, response and offset() terms
# included? `(weights)` and `(offset)` are arguments, not variables.
.rebuilds_frame <- function(model, frame, data, pos) {
  hit <- !is.na(pos)
  if (!any(hit)) return(FALSE)
  if (!all(hit)) frame <- frame[hit, , drop = FALSE]
  if (!identical(pos, seq_len(nrow(data)))) data <- data[pos[hit], , drop = FALSE]
  # Evaluating the formula again must not be noticed: jitter() draws random numbers
  seed <- get0(".Random.seed", envir = globalenv(), inherits = FALSE)
  on.exit({
    if (!is.null(seed)) {
      assign(".Random.seed", seed, envir = globalenv()) # nolint: object_name_linter.
    } else if (exists(".Random.seed", envir = globalenv(), inherits = FALSE)) {
      rm(".Random.seed", envir = globalenv())
    }
  })
  tryCatch({
    rebuilt <- suppressMessages(suppressWarnings(stats::model.frame(
      model[["terms"]], data, na.action = stats::na.pass, xlev = model[["xlevels"]]
    )))
    same <- vapply(names(rebuilt), function(v) {
      .same_values(rebuilt[[v]], frame[[v]], exact = v %in% names(data))
    }, logical(1))
    # The level order of a factor response says which outcome is the success
    y <- attr(model[["terms"]], "response")
    if (y > 0L && (is.factor(rebuilt[[y]]) || is.factor(frame[[y]]))) {
      same <- c(same, identical(levels(droplevels(rebuilt[[y]])), levels(droplevels(frame[[y]]))))
    }
    all(same)
  }, error = function(e) FALSE)
}


# Equal values of the same kind, other attributes aside. A computed variable, such as
# poly(C, 2), is recomputed with rounding, so it may differ by 1e-8 of the largest
# value in its column.
.same_values <- function(a, b, exact) {
  if (identical(a, b)) return(TRUE)
  # A factor in place of a number, or a logical in place of 0/1, gives another design
  labels_a <- is.factor(a) || is.character(a)
  if (labels_a != (is.factor(b) || is.character(b)) || is.logical(a) != is.logical(b)) return(FALSE)
  if (labels_a) return(identical(as.character(a), as.character(b)))
  if (!identical(NCOL(a), NCOL(b)) || !identical(NROW(a), NROW(b))) return(FALSE)
  a <- matrix(as.numeric(as.matrix(a)), nrow = NROW(a))
  b <- matrix(as.numeric(as.matrix(b)), nrow = NROW(b))
  if (!identical(is.na(a), is.na(b))) return(FALSE)
  tol <- if (exact) 0 else 1e-8 * apply(abs(b), 2L, function(v) max(0, v[is.finite(v)]))
  all(a == b | abs(a - b) <= rep(tol, length.out = ncol(b))[col(b)], na.rm = TRUE)
}


# Terms, factor levels and contrasts, or NULLs when the design they give is not the
# fitted one: the terms of a gam() smooth would rebuild a linear term.
.record_design <- function(model, data) {
  tt <- model[["terms"]]
  plain <- identical(class(model), "lm") || identical(class(model), c("glm", "lm"))
  ok <- !is.null(tt) && (plain || tryCatch(
    identical(colnames(stats::model.matrix(tt, model[["model"]], contrasts.arg = model[["contrasts"]])),
              names(stats::coef(model))),
    error = function(e) FALSE
  ))
  if (!ok) return(list(terms = NULL, xlevels = NULL, contrasts = NULL))
  if (.environment_is_idle(tt, data)) environment(tt) <- globalenv()
  list(terms = tt, xlevels = model[["xlevels"]], contrasts = model[["contrasts"]])
}


# Can the formula environment be dropped? Only when every variable is a column of
# the data and every function comes from an attached package. Anything else (a
# local log(), a constant, a function of the workspace) could change later.
.environment_is_idle <- function(tt, data) {
  vars <- attr(tt, "variables")
  if (is.null(environment(tt)) || !all(all.vars(vars) %in% names(data))) return(FALSE)
  find <- function(f, env) get0(f, envir = env, mode = "function")
  tryCatch({
    called <- .called_functions(vars)
    # A name given as a string is invisible here
    !any(c("get", "get0", "mget", "eval", "evalq") %in% called) &&
      all(vapply(called, function(f) {
        own <- find(f, environment(tt))
        identical(own, find(f, parent.env(globalenv()))) && identical(own, find(f, globalenv()))
      }, logical(1)))
  }, error = function(e) FALSE)
}


# Names of the functions an expression calls; `pkg::f()` needs no lookup.
.called_functions <- function(e) {
  if (!is.call(e)) return(character(0))
  head <- e[[1L]]
  own <- if (is.name(head)) {
    as.character(head)
  } else if (!(is.call(head) && as.character(head[[1L]])[1L] %in% c("::", ":::"))) {
    .called_functions(head)
  }
  unique(c(own, unlist(lapply(as.list(e)[-1L], .called_functions))))
}


# Validator for `equations`; NULL when valid. It never compares a record with
# `@data` or `@estimates`, so a copy with its data removed stays valid.
.validate_equations <- function(eqs) {
  if (is.null(eqs)) return(NULL)
  if (!is.list(eqs) || length(eqs) == 0L) return("equations must be NULL or a non-empty list")
  keys <- names(eqs)
  if (is.null(keys) || anyNA(keys) || !all(nzchar(keys)) || anyDuplicated(keys)) {
    return("equations must have unique, non-empty names")
  }
  for (key in keys) {
    eq <- eqs[[key]]
    absent <- setdiff(.equation_fields, names(eq))
    if (!is.list(eq) || length(absent)) {
      return(sprintf("equations$%s lacks the field(s): %s", key, paste(absent, collapse = ", ")))
    }
    for (field in c("weights", "offset", "data_rows")) {
      if (!is.null(eq[[field]]) && length(eq[[field]]) != length(eq$row_names)) {
        return(sprintf("equations$%s$%s must have one value per fitted row", key, field))
      }
    }
    # Optional: only joint fits have it
    means <- eq[["covariate_means"]]
    if (!is.null(means) && !(is.numeric(means) && all(is.finite(means)) &&
                               (length(means) == 0L || (!is.null(names(means)) && all(nzchar(names(means))))))) {
      return(sprintf("equations$%s$covariate_means must be a named numeric vector of finite values", key))
    }
    for (pair in list(c("weighted", "weights"), c("has_offset", "offset"))) {
      flag <- eq[[pair[1L]]]
      if (!is.logical(flag) || length(flag) != 1L || isTRUE(flag) == is.null(eq[[pair[2L]]])) {
        return(sprintf("equations$%s$%s must be TRUE, FALSE or NA, and TRUE exactly when `%s` is given",
                       key, pair[1L], pair[2L]))
      }
    }
  }
  NULL
}
