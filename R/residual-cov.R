# The covariance between separately fitted equations of parallel mediators.
#
# Spec: planning/specs/SPEC-parallel-residual-covariance-2026-12-30.md, rules R8 and R9. Mediators with correlated
# residuals have correlated `a` paths, also when each equation is fitted alone.


#' Residual covariance of each pair of mediator models, and the covariance of their coefficients
#'
#' For the design matrices \eqn{D_j}{Dj}, the residuals \eqn{e_j}{ej} and the residual projections
#' \eqn{P_j}{Pj}, the residual covariance is \eqn{S_{jl} = e_j'e_l / tr(P_j P_l)}{S = ej'el / tr(Pj Pl)}, and the block
#' of the coefficients is \eqn{S_{jl} (D_j'D_j)^{-1} D_j'D_l (D_l'D_l)^{-1}}{S (Dj'Dj)^-1 Dj'Dl (Dl'Dl)^-1}. With equal
#' designs the divisor is n - p, and with j = l the block is `vcov()` of the model. The divisor
#' \eqn{\sqrt{(n - p_j)(n - p_l)}}{sqrt((n - pj)(n - pl))} would give values that are too small when the covariates
#' differ and the cases are few.
#'
#' A mediator whose model is no ordinary linear regression, or whose rows cannot be shown to be those of the others, has
#' no such block, and `reason` says why. Mediators are computed in groups that share their rows: a zero for one pair of
#' three with the other two estimated could give a contrast a negative variance.
#'
#' @param med_models List of mediator models.
#' @param model_y Outcome model. It has every mediator, so it shows when two mediator models have their rows in
#'   different orders.
#' @param vcov_fun Covariance function of the single models.
#' @param same_rows `TRUE` when the caller fitted every model to the same rows: they are then not compared.
#' @return Named list with one element per pair (`"1,2"`, `"1,3"`, ...): `models` (the two positions), `reason` (`NULL`
#'   when computed), `covariance` of the residuals, `used`, the correlation it stands for, `sample`, the correlation of
#'   the residuals (their cross product over the product of their lengths, not centered), `block`, coefficients of the
#'   first model by those of the second, with `NA` for a coefficient that `lm()` dropped, and `same_design`, whether the
#'   two design matrices have the same column space (`NA` when not compared). Both correlations are `NA` when a model
#'   has no residual variance.
#' @noRd
.mediator_residual_cov <- function(med_models, model_y, vcov_fun = stats::vcov, same_rows = FALSE) {
  k <- length(med_models)
  if (k < 2L) return(list())
  reasons <- lapply(med_models, function(m) {
    if (identical(vcov_fun, stats::vcov)) return(.no_cross_term(m))
    if (identical(vcov_fun, .vcov_hc3)) {
      return("the covariance function of `se_type = \"sandwich\"` computes each equation alone")
    }
    "the standard errors come from a covariance function other than vcov(), which gives each model alone"
  })
  able <- which(vapply(reasons, is.null, NA))
  group <- replace(rep(NA_integer_, k), able, if (same_rows) able[1L] else .row_groups(med_models[able], model_y))
  parts <- lapply(seq_len(k), function(j) if (!is.na(group[j])) .ols_parts(med_models[[j]]))
  r <- matrix(NA_real_, k, k)
  for (g in unique(stats::na.omit(group))) r[which(group == g), which(group == g)] <- .residual_cor(parts[group %in% g])

  pairs <- utils::combn(k, 2L, simplify = FALSE)
  names(pairs) <- vapply(pairs, paste, "", collapse = ",")
  lapply(pairs, function(p) {
    reason <- c(reasons[[p[1L]]], reasons[[p[2L]]])[1L]
    if (is.null(reason) && !isTRUE(group[p[1L]] == group[p[2L]])) {
      reason <- paste0("the mediator models cannot be shown to use the same rows in the same order (the outcome model ",
                       if (is.null(model_y[["model"]])) {
                         "was stored without its data, `model = FALSE`)"
                       } else {
                         "must have more than half of those rows to show it)"
                       })
    } else if (is.null(reason) && is.na(r[p[1L], p[2L]])) {
      reason <- "the mediator models have too few cases for their different covariates"
    }
    one <- parts[[p[1L]]]
    two <- parts[[p[2L]]]
    same <- if (is.null(one) || is.null(two) || !isTRUE(group[p[1L]] == group[p[2L]])) NA else .same_design(one, two)
    if (!is.null(reason)) {
      return(list(models = p, reason = reason, covariance = NA_real_, used = NA_real_, sample = NA_real_,
                  block = NULL, same_design = same))
    }
    r_12 <- r[p[1L], p[2L]]
    varies <- one$sd > 0 && two$sd > 0
    list(models = p, reason = NULL, covariance = r_12 * one$sd * two$sd,
         used = if (varies) r_12 else NA_real_,
         sample = if (varies) sum(one$unit * two$unit) else NA_real_,
         block = r_12 * tcrossprod(one$sd * one$h, two$sd * two$h), same_design = same)
  })
}


# Do two models, from their .ols_parts(), have designs with the same column space?
.same_design <- function(one, two) {
  p <- ncol(one$q)
  ncol(two$q) == p && abs(p - sum(crossprod(one$q, two$q)^2)) <= 1e-8 * max(1, p)
}


# An ordinary linear regression: lm(), aov(), or glm() with the Gaussian family and the identity link
.is_linear_model <- function(model) {
  (class(model)[1L] %in% c("lm", "aov") || identical(class(model), c("glm", "lm"))) &&
    stats::family(model)$family == "gaussian" && stats::family(model)$link == "identity"
}


# Why one mediator model alone rules out the covariance with others, or NULL
.no_cross_term <- function(model) {
  why <- if (!.is_linear_model(model)) {
    "is not an ordinary linear regression"
  } else if (length(unique(.prior_weights(model))) > 1L) {
    "has weights"
  } else if (!all(is.na(stats::family(model)$dispersion))) {
    "has a fixed dispersion"
  } else if (model$df.residual < 1L) {
    "has no residual degrees of freedom"
  } else if (is.null(model$qr) || is.null(model[["model"]])) {
    "was stored without its data or its decomposition (`model = FALSE`, `qr = FALSE`)"
  }
  if (!is.null(why)) sprintf("the model for '%s' %s", .get_response_var(model), why)
}


# A glm's `weights` are its working weights. NULL: not weighted.
.prior_weights <- function(model) if (inherits(model, "glm")) model[["prior.weights"]] else model[["weights"]]


# From the QR decomposition of a fit: `q`, an orthonormal basis of its design, and h = (D'D)^-1 D'. A product with the
# inverse loses too many digits for nearly dependent covariates, such as a raw year and its square. Also the standard
# deviation of the residuals and `unit`, the residuals over their length, taken so that no square over- or underflows.
# Both are 0 for an exact fit: what rounding leaves, up to about 1e-16 of the response, is no residual, and its
# correlation with another one is noise.
# model$residuals has the fitted rows only; residuals() pads them under na.exclude.
.ols_parts <- function(model) {
  kept <- seq_len(model$rank)
  names <- names(stats::coef(model))
  r <- unname(model$residuals)
  q <- qr.Q(model$qr)[, kept, drop = FALSE]
  h <- matrix(NA_real_, length(names), length(r), dimnames = list(names, NULL))
  if (length(kept)) h[model$qr$pivot[kept], ] <- backsolve(qr.R(model$qr)[kept, kept, drop = FALSE], t(q))
  # The decomposition is that of sqrt(w) D, with one weight for all rows
  w <- .prior_weights(model)
  if (!is.null(w)) h <- h * sqrt(w[1L])
  largest <- max(abs(r))
  y <- unname(model$fitted.values) + r
  scale <- max(largest, abs(y))
  # not centered: rounding follows the size of the response, not its spread
  if (largest == 0 || sqrt(sum((r / scale)^2)) <= 100 * .Machine$double.eps * sqrt(sum((y / scale)^2))) {
    return(list(h = h, q = q, unit = numeric(length(r)), sd = 0, df = model$df.residual))
  }
  size <- sqrt(sum((r / largest)^2))
  list(h = h, q = q, unit = r / largest / size, sd = largest * size / sqrt(model$df.residual), df = model$df.residual)
}


# Residual correlations of the models of one group, from their .ols_parts(): e_j'e_l / tr(P_j P_l) over the residual
# standard deviations. With few cases and different designs they need not make a correlation matrix. Then the negative
# eigenvalues are set to 0 and it is rescaled to diagonal 1, which limits the correlation of two mediators to 1.
# NA for the group when two models have less than one residual degree of freedom in common.
.residual_cor <- function(parts) {
  r <- crossprod(do.call(cbind, lapply(parts, function(p) p$unit)))
  for (l in seq_along(parts)[-1L]) {
    for (j in seq_len(l - 1L)) {
      one <- parts[[j]]
      two <- parts[[l]]
      common <- length(one$unit) - ncol(one$q) - ncol(two$q) + sum(crossprod(one$q, two$q)^2)
      if (common < 1 - 1e-8) return(NA_real_)
      r[j, l] <- r[l, j] <- r[j, l] * sqrt(one$df) * sqrt(two$df) / common
    }
  }
  spectrum <- eigen(r, symmetric = TRUE)
  if (min(spectrum$values) >= 0) return(r)
  r <- tcrossprod(sweep(spectrum$vectors, 2L, sqrt(pmax(spectrum$values, 0)), "*"))
  size <- sqrt(diag(r))
  size[size == 0] <- 1 # a model without residual variance
  r / tcrossprod(size)
}


#' Which mediator models have the same rows, in the same order?
#'
#' The answer is the same for all pairs of a group. A model that agrees with only some of the others is `NA`.
#'
#' @param models Mediator models.
#' @param model_y Outcome model.
#' @return Integer vector, one group per model.
#' @noRd
.row_groups <- function(models, model_y) {
  frames <- lapply(models, .variable_keys)
  y <- if (!is.null(model_y[["model"]])) .variable_keys(model_y)
  same <- diag(length(models)) == 1
  for (l in seq_along(models)[-1L]) {
    for (j in seq_len(l - 1L)) same[j, l] <- same[l, j] <- .same_rows(frames[[j]], frames[[l]], y)
  }
  # Every member of a group agrees with the same models
  vapply(seq_along(models), function(j) {
    member <- which(same[j, ])
    if (all(same[member, ] == rep(same[j, ], each = length(member)))) member[1L] else NA_integer_
  }, 1L)
}


#' The variables of a fitted model as character keys
#'
#' From the stored model frame: `model.frame()` would read data that may have changed. `I(M)` and `d$M` count as `M`.
#' Terms that R itself knows to depend on the other rows, such as `poly(C, 2)` and `scale(C)`, are left out.
#'
#' @param model Fitted model.
#' @return List with `keys`, a list with one character vector per column, `plain`, the names of those that are no
#'   computed terms, `response`, the name of the response, and `rows`, the row names.
#' @noRd
.variable_keys <- function(model) {
  frame <- model[["model"]]
  tt <- model$terms
  exprs <- as.list(attr(tt, "variables"))[-1L]
  fixed <- if (is.null(attr(tt, "predvars"))) exprs else as.list(attr(tt, "predvars"))[-1L]
  keys <- list()
  plain <- character(0)
  labels <- character(length(exprs))
  for (i in seq_along(exprs)) {
    e <- exprs[[i]]
    if (is.call(e) && identical(e[[1L]], quote(I))) e <- e[[2L]]
    variable <- .single_variable(e)
    # The text of factor(X) is no number, so it keeps a name of its own
    own <- is.null(variable) || (is.call(e) && as.character(e[[1L]])[1L] %in% c("factor", "as.factor"))
    labels[i] <- if (own) paste(deparse(e, width.cutoff = 500L), collapse = " ") else variable
    if (i > 1L && !identical(exprs[[i]], fixed[[i]])) next
    x <- if (is.factor(frame[[i]])) as.character(frame[[i]]) else unclass(frame[[i]])
    x <- as.matrix(x)
    # Every digit counts; adding 0 makes 0 of -0
    if (is.numeric(x) || is.logical(x)) x[] <- sprintf("%a", as.numeric(x) + 0)
    columns <- paste0(labels[i], "\r", seq_len(ncol(x)))
    keys[columns] <- lapply(seq_len(ncol(x)), function(j) as.vector(x[, j]))
    if (!is.null(variable)) plain <- c(plain, columns)
  }
  list(keys = keys, plain = plain, response = paste0(labels[1L], "\r", 1L), rows = rownames(frame))
}


#' Do two mediator models have the same rows, in the same order?
#'
#' They must have the same row names, and what they share must agree. That is not enough when a table has lost its
#' names. The outcome model has both mediators: put side by side, their rows must be those of the outcome model, in
#' any order. Where a row name of the outcome model is one of theirs and the values differ, the order is not taken for
#' proven, unless each mediator model tells its rows apart by the compared variables: with values that repeat, another
#' pairing of the two models has the same rows. So an outcome model whose row names were renumbered, after a reorder
#' or after rows were dropped (as by dplyr::filter() on a tibble), is refused when values repeat and those at the same
#' names differ. Rows that only one side has are no problem; when both sides have some, the row names must match the
#' others. Either way the outcome model must have more than half of the rows of the mediator models. A different order
#' of one mediator model cannot be seen when the outcome model was fitted to the same reordered rows, or has row names
#' of its own; nor among rows that the outcome model lacks; nor, when the row names are lost as well, among rows that
#' have the same variables there (terms computed from them, such as I(C > 0), are not compared).
#'
#' @param one,two Results of `.variable_keys()` for the mediator models.
#' @param y The same for the outcome model, or `NULL`.
#' @return `TRUE` or `FALSE`.
#' @noRd
.same_rows <- function(one, two, y) {
  shared <- intersect(names(one$keys), names(two$keys))
  same <- identical(one$rows, two$rows) && identical(one$keys[shared], two$keys[shared])
  if (is.null(y) || !same) return(FALSE)
  both <- c(one$keys, two$keys[setdiff(names(two$keys), shared)])
  # Another computed term, such as I(C - mean(C)), can depend on the rows as well
  columns <- intersect(intersect(names(both), names(y$keys)), c(y$plain, one$response, two$response))
  if (!all(c(one$response, two$response) %in% columns)) return(FALSE)
  a <- do.call(paste, c(unname(both[columns]), sep = "\r"))
  b <- do.call(paste, c(unname(y$keys[columns]), sep = "\r"))
  # Rows can repeat, so they are counted: how many rows of the one side does the other have, each as often?
  kinds <- unique(a)
  shared_rows <- sum(pmin(tabulate(match(a, kinds), length(kinds)), tabulate(match(b, kinds), length(kinds))))
  most <- length(a) / 2
  # When the outcome model has more rows, those with the same values can be others
  distinct <- length(a) >= length(b) || length(kinds) == length(a)
  at <- match(y$rows, one$rows)
  hit <- !is.na(at)
  agree <- all(a[at[hit]] == b[hit])
  if (distinct && shared_rows == min(length(a), length(b))) {
    # Each model tells its rows apart: the values then pair them in one way only
    apart <- vapply(list(one, two), function(model) {
      !anyDuplicated(do.call(paste, c(unname(model$keys[intersect(columns, names(model$keys))]), sep = "\r")))
    }, NA)
    if (agree || all(apart)) return(shared_rows > most)
  }
  sum(hit) > most && agree
}


# Write the blocks into the covariance matrix of all coefficients. `sizes` are the numbers of coefficients of the
# models, in the order of the matrix: two coefficients of a model can have the same name.
.add_mediator_blocks <- function(v, pairs, sizes) {
  before <- cumsum(c(0L, sizes))
  for (pair in pairs) {
    if (is.null(pair$block)) next
    rows <- before[pair$models[1L]] + seq_len(nrow(pair$block))
    cols <- before[pair$models[2L]] + seq_len(ncol(pair$block))
    v[rows, cols] <- pair$block
    v[cols, rows] <- t(pair$block)
  }
  v
}


# The record on an object; NULL when there is none, also for an object saved without the property (medfit <= 0.30.0)
.residual_cov_of <- function(x) if (S7::prop_exists(x, "residual_cov")) x@residual_cov


# NULL, or the message of the first problem of a record of the parallel `mediators`
.validate_residual_cov <- function(record, mediators) {
  if (is.null(record)) return(NULL)
  fields <- c("fitted", "engine", "se_label", "same_design", "pairs")
  columns <- c("m1", "m2", "stated", "status", "covariance", "correlation", "sample_correlation", "reason")
  if (!all(fields %in% names(record)) || !isTRUE(record$fitted %in% c("separate", "joint")) ||
        !is.data.frame(record$pairs) || !all(columns %in% names(record$pairs)) ||
        !all(record$pairs$status %in% c("estimated", "zero", "fixed", "not_computed"))) {
    return(paste0(
      "residual_cov must be NULL or a list of ", paste(fields, collapse = ", "), ", with `fitted` \"separate\" or ",
      "\"joint\" and `pairs` a data frame of ", paste(columns, collapse = ", "), "."
    ))
  }
  # fewer than two mediators is the class's own message
  if (length(mediators) >= 2L) {
    each <- utils::combn(unname(mediators), 2L)
    if (!identical(as.character(record$pairs$m1), each[1L, ]) ||
          !identical(as.character(record$pairs$m2), each[2L, ])) {
      return("residual_cov$pairs must have one row for each pair of mediators, in the order of `mediators`.")
    }
  }
  NULL
}


#' The record of a parallel fit, each equation fitted separately
#'
#' Stops where separate fitting cannot do what is stated (spec R4, R9, R10): it can estimate every covariance or set
#' every one to 0.
#'
#' @param statement From `.parse_residual_cov()`.
#' @param computed From `.mediator_residual_cov()`, in the order of the rows of `statement`.
#' @param models The mediator models in order, then the outcome model.
#' @param vcov_fun Covariance function of the single models.
#' @return The `residual_cov` property: `fitted`, `engine`, `se_label`, `same_design` and `pairs`, whose `covariance` is
#'   the one used in `@vcov` (0 where none is used).
#' @noRd
.residual_cov_record <- function(statement, computed, models, vcov_fun) {
  able <- unname(vapply(computed, function(p) is.null(p$reason), logical(1)))
  zero <- statement$status == "zero"
  if (any(statement$status == "fixed") || (any(zero) && !all(zero))) {
    .abort_needs_joint_fit(statement, able, all(vapply(models, .is_linear_model, logical(1))))
  }
  refused <- which(statement$stated & statement$status == "estimated" & !able)
  if (length(refused)) {
    why <- sprintf("%s (%s)", .format_residual_cov(statement[refused, ]),
                   vapply(computed[refused], function(p) p$reason, ""))
    .abort_residual_cov(
      "`residual_cov` states a covariance as estimated that cannot be computed from these fits: ",
      paste(why, collapse = "; "), ". With residual_cov = \"auto\" it is set to 0.",
      class = "medfit_error_residual_cov_not_computed"
    )
  }
  status <- ifelse(statement$status == "estimated" & !able, "not_computed", statement$status)
  used <- status == "estimated"
  field <- function(name) unname(vapply(computed, function(p) p[[name]], numeric(1)))
  reason <- rep(NA_character_, length(status))
  reason[status == "not_computed"] <- vapply(computed[status == "not_computed"], function(p) p$reason, "")
  .new_residual_cov(statement, status, covariance = ifelse(used, field("covariance"), 0),
                    correlation = ifelse(used, field("used"), 0), sample_correlation = field("sample"),
                    reason = reason, se_label = .se_label(models, vcov_fun),
                    same_design = all(vapply(computed, function(p) p$same_design, logical(1))))
}


# The record of parallel mediators in a model with a treatment-by-mediator product, whose stacked covariance estimates
# every pair (spec R14)
.joint_residual_cov_record <- function(statement, med_models) {
  if (any(statement$status != "estimated")) {
    .abort_residual_cov(
      "With a treatment-by-mediator product in the outcome model the residual covariances of the mediators are ",
      "always estimated; a zero or a fixed value is not supported there yet.",
      class = "medfit_error_residual_cov_needs_joint_fit"
    )
  }
  parts <- lapply(med_models, .ols_parts)
  at <- utils::combn(length(med_models), 2L, simplify = FALSE)
  # What is in @vcov: .stacked_ols_vcov() uses every residual as it is, so the cut for an exact fit of .ols_parts() does
  # not apply here
  covariance <- vapply(at, function(p) .stacked_residual_cov(med_models[[p[1L]]], med_models[[p[2L]]]), numeric(1))
  # It divides by sqrt(df df), so its correlation is that of the residuals; NaN when a model has none at all
  units <- lapply(med_models, function(m) {
    r <- unname(m$residuals)
    r <- r / max(abs(r))
    r / sqrt(sum(r^2))
  })
  sample <- vapply(at, function(p) sum(units[[p[1L]]] * units[[p[2L]]]), numeric(1))
  sample[is.na(sample)] <- NA_real_
  .new_residual_cov(statement, statement$status, covariance = covariance, correlation = sample,
                    sample_correlation = sample, reason = NA_character_, se_label = "n - p",
                    same_design = all(vapply(at, function(p) .same_design(parts[[p[1L]]], parts[[p[2L]]]),
                                             logical(1))))
}


.new_residual_cov <- function(statement, status, covariance, correlation, sample_correlation, reason, se_label,
                              same_design) {
  list(
    fitted = "separate", engine = "glm", se_label = se_label, same_design = same_design,
    pairs = data.frame(m1 = statement$m1, m2 = statement$m2, stated = statement$stated, status = status,
                       covariance = covariance, correlation = correlation, sample_correlation = sample_correlation,
                       reason = reason)
  )
}


# What the standard errors are: of least squares with n - p, the HC3 of medfit, a function of the user, or what
# another kind of model reports
.se_label <- function(models, vcov_fun) {
  if (identical(vcov_fun, .vcov_hc3)) return("HC3")
  if (!identical(vcov_fun, stats::vcov)) return("custom vcov_fun")
  if (all(vapply(models, .is_linear_model, logical(1)))) "n - p" else "model-based"
}


# A statement that separate fitting cannot hold. The lines for fit_sem() are shown only where it can fit the models.
.abort_needs_joint_fit <- function(statement, able, linear) {
  estimated <- statement$status == "estimated" & (statement$stated | able)
  why <- if (any(statement$status == "fixed")) {
    "A fixed residual covariance needs a fit of all equations together."
  } else {
    "Fitting each equation separately can estimate every residual covariance or set every one to 0, not a mixture."
  }
  if (any(estimated)) {
    why <- paste0(why, " Would be estimated: ",
                  paste(.format_residual_cov(statement[estimated, ]), collapse = ", "), ".")
  }
  names <- c(statement$m1, statement$m2)
  way <- if (!linear) {
    " medfit has no fit of all equations together for these models: fit_sem() takes linear regressions only."
  } else if (!all(grepl(.sem_name_re, names))) {
    " SEM text cannot hold these mediator names; rename the variables to fit all equations with fit_sem()."
  } else {
    paste0(" In a fit_sem() model these lines say it:\n",
           paste(.format_residual_cov(statement, "sem"), collapse = "\n"))
  }
  .abort_residual_cov(why, way, class = "medfit_error_residual_cov_needs_joint_fit")
}


# Why a call takes "auto" only (`what` below): lm() models, and fitted SEMs
.no_statement_lm <- "`mediator` names one mediator (to state a pair, name all parallel mediators)"
.no_statement_one <- paste("`mediator` names one mediator (to check a pair, name all parallel mediators; a fit states",
                           "them in its model syntax)")
.no_statement_chain <- "this call reads the mediators as a chain (structure = \"serial\", given or found in the model)"
.no_statement_twolevel <- "a two-level fit states them in its model syntax, level by level"

# Models and fits without pairs of parallel mediators whose covariance this argument could state
.stop_on_residual_cov <- function(residual_cov, what) {
  if (identical(residual_cov, "auto")) return(invisible(NULL))
  .abort_residual_cov("`residual_cov` states the residual covariances of parallel mediators, and ", what,
                      "; leave it \"auto\".")
}
