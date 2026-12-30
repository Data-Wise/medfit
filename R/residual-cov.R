# The covariance between separately fitted equations of parallel mediators.
#
# Spec: planning/specs/SPEC-parallel-residual-covariance-2026-12-30.md, rules R8 and R9. Mediators with correlated
# residuals have correlated `a` paths, also when each equation is fitted alone. extract_mediation() does not use this
# yet (`mediator_cov = FALSE` in .extract_parallel_mediation_lm()).


#' Residual covariance of each pair of mediator models, and the covariance of their coefficients
#'
#' For the design matrices \eqn{D_j}{Dj}, the residuals \eqn{e_j}{ej} and the residual projections
#' \eqn{P_j}{Pj}, the residual covariance is \eqn{S_{jl} = e_j'e_l / tr(P_j P_l)}{S = ej'el / tr(Pj Pl)}, which is
#' unbiased, and the block of the coefficients is \eqn{S_{jl} (D_j'D_j)^{-1} D_j'D_l (D_l'D_l)^{-1}}{S (Dj'Dj)^-1 Dj'Dl
#' (Dl'Dl)^-1}. With equal designs the divisor is n - p, and with j = l the block is `vcov()` of the model. With few
#' cases and different designs these covariances need not make a covariance matrix. Then the negative eigenvalues of their
#' correlation matrix are set to 0 and its diagonal to 1, so that two mediators have a correlation of at most 1.
#'
#' Weights that vary, other covariance functions, models that are not linear regressions, and models of different rows
#' have no such block: `reason` says why. Mediators are computed in groups that share their rows: a zero for one pair of
#' three with the other two estimated could give a contrast a negative variance.
#'
#' @param med_models List of mediator models.
#' @param model_y Outcome model. It has every mediator, so it shows when two mediator models have their rows in
#'   different orders.
#' @param vcov_fun Covariance function of the single models.
#' @return Named list with one element per pair (`"1,2"`, `"1,3"`, ...): `models` (the two positions), `reason` (`NULL`
#'   when computed), `covariance` and `correlation` of the residuals (`correlation` is that of the residuals as they
#'   are, whatever the divisor), and `block`, coefficients of the first model by those of the second; `NA` for a
#'   coefficient that `lm()` dropped.
#' @noRd
.mediator_residual_cov <- function(med_models, model_y, vcov_fun = stats::vcov) {
  k <- length(med_models)
  own <- lapply(med_models, function(m) {
    if (identical(vcov_fun, stats::vcov)) return(.no_cross_term(m))
    "the standard errors come from a covariance function other than vcov(), which gives each model alone"
  })
  able <- which(vapply(own, is.null, NA))
  rows <- .row_groups(med_models[able], model_y)
  group <- replace(rep(NA_integer_, k), able, rows)
  parts <- lapply(seq_len(k), function(j) if (!is.na(group[j])) .ols_parts(med_models[[j]]))
  s <- matrix(NA_real_, k, k)
  for (g in unique(stats::na.omit(group))) {
    at <- which(group == g)
    s[at, at] <- .residual_cov_matrix(parts[at])
  }
  pairs <- utils::combn(k, 2L, simplify = FALSE)
  names(pairs) <- vapply(pairs, paste, "", collapse = ",")
  lapply(pairs, function(p) {
    reason <- c(own[[p[1L]]], own[[p[2L]]])[1L]
    if (is.null(reason) && !isTRUE(group[p[1L]] == group[p[2L]])) {
      reason <- "the mediator models cannot be shown to use the same rows in the same order"
    }
    if (!is.null(reason)) {
      return(list(models = p, reason = reason, covariance = NA_real_, correlation = NA_real_, block = NULL))
    }
    one <- parts[[p[1L]]]
    two <- parts[[p[2L]]]
    covariance <- s[p[1L], p[2L]]
    list(models = p, reason = NULL, covariance = covariance, correlation = sum(one$unit * two$unit),
         block = covariance * tcrossprod(one$h, two$h))
  })
}


# Why one mediator model alone rules out the covariance with others, or NULL
.no_cross_term <- function(model) {
  plain <- class(model)[1L] %in% c("lm", "aov") || identical(class(model), c("glm", "lm"))
  fam <- if (plain) stats::family(model)
  if (!plain || fam$family != "gaussian" || fam$link != "identity") {
    return(sprintf("the model for '%s' is not a linear regression", .get_response_var(model)))
  }
  w <- .prior_weights(model)
  if (!is.null(w) && any(w != w[1L])) return(sprintf("the model for '%s' has weights", .get_response_var(model)))
  if (model$df.residual < 1L) {
    return(sprintf("the model for '%s' has no residual degrees of freedom", .get_response_var(model)))
  }
  if (is.null(model$qr)) return(sprintf("the model for '%s' was stored without its `qr`", .get_response_var(model)))
  NULL
}


# A glm's `weights` are its working weights. NULL: not weighted.
.prior_weights <- function(model) if (inherits(model, "glm")) model[["prior.weights"]] else model[["weights"]]


# From the QR decomposition of a fit: `q`, an orthonormal basis of its design, and h = (D'D)^-1 D'. A product with the
# inverse loses too many digits for nearly dependent covariates, such as a raw year and its square. Also the residuals
# of the fitted rows (residuals() pads them under na.exclude): their variance, and `unit`, the residuals over their
# length. The length is taken apart so that no square over- or underflows.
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
  if (largest > 0) {
    unit <- r / largest
    size <- sqrt(sum(unit^2))
    unit <- unit / size
  } else {
    unit <- r
    size <- 0
  }
  list(h = h, q = q, unit = unit, size = size * largest, df = as.numeric(model$df.residual))
}


# Residual covariance matrix of the models of one group, from their .ols_parts()
.residual_cov_matrix <- function(parts) {
  df <- vapply(parts, function(p) p$df, 1)
  r <- crossprod(do.call(cbind, lapply(parts, function(p) p$unit)))
  # tr(P_j P_l) over the geometric mean of the degrees of freedom; 1 for equal designs
  ratio <- diag(length(parts))
  for (l in seq_along(parts)[-1L]) {
    for (j in seq_len(l - 1L)) {
      overlap <- sum(crossprod(parts[[j]]$q, parts[[l]]$q)^2) - ncol(parts[[j]]$q) - ncol(parts[[l]]$q)
      ratio[j, l] <- ratio[l, j] <- (length(parts[[j]]$unit) + overlap) / (sqrt(df[j]) * sqrt(df[l]))
    }
  }
  # Residual spaces that do not overlap say nothing about the covariance
  r <- ifelse(ratio > 1e-8, r / ratio, 0)
  spectrum <- eigen(r, symmetric = TRUE)
  if (min(spectrum$values) < 0) {
    r <- tcrossprod(sweep(spectrum$vectors, 2L, sqrt(pmax(spectrum$values, 0)), "*"))
    size <- sqrt(diag(r))
    size[size == 0] <- 1 # a mediator without residual variance
    r <- r / tcrossprod(size)
  }
  sd <- vapply(parts, function(p) p$size, 1) / sqrt(df)
  t(sd * r) * sd
}


#' Which mediator models have the same rows, in the same order?
#'
#' The answer is the same for all pairs of a group. A model that agrees with only some of the others
#' is `NA`. Row names do not decide alone: they are lost when a table is filtered, and kept when a column is shuffled.
#'
#' @param models Mediator models.
#' @param model_y Outcome model.
#' @return Integer vector, one group per model.
#' @noRd
.row_groups <- function(models, model_y) {
  frames <- lapply(models, function(m) .variable_keys(m, .left_side(m)))
  y <- .variable_keys(model_y, vapply(models, .left_side, ""))
  same <- diag(length(models)) == 1
  for (l in seq_along(models)[-1L]) {
    for (j in seq_len(l - 1L)) same[j, l] <- same[l, j] <- .same_rows(frames[[j]], frames[[l]], y)
  }
  group <- rep(NA_integer_, length(models))
  for (j in seq_along(models)) {
    member <- which(same[j, ])
    if (all(same[member, member]) && all(rowSums(same[member, , drop = FALSE]) == length(member))) {
      group[j] <- member[1L]
    }
  }
  group
}


# The name of the response in the model frame
.left_side <- function(model) paste(deparse(.response_expr(model), width.cutoff = 500L), collapse = " ")


#' The variables of a fitted model as character keys
#'
#' Only variables as they are: a computed term, such as `poly(C, 2)`, depends on the other rows of its model.
#'
#' @param model Fitted model.
#' @param also Names of computed terms to keep: the responses of the mediator models, such as `log(M1)`.
#' @return List with `keys`, a list with one character vector per column, `response`, its name, and `rows`, the row
#'   names; or `NULL` when the data are gone, or have changed since the fit (`model = FALSE` reads them again).
#' @noRd
.variable_keys <- function(model, also) {
  f <- tryCatch(stats::model.frame(model), error = function(e) NULL)
  if (is.null(f)) return(NULL)
  if (is.null(model[["model"]])) {
    then <- model$fitted.values + model$residuals
    now <- tryCatch(as.numeric(stats::model.response(f)), error = function(e) NULL)
    if (length(now) != length(then) || anyNA(now) || any(abs(now - then) > 1e-8 * max(abs(now)))) return(NULL)
  }
  f <- f[names(f) %in% c(all.vars(attr(stats::terms(f), "variables")), also)]
  keys <- list()
  for (v in names(f)) {
    x <- if (is.factor(f[[v]])) as.character(f[[v]]) else as.matrix(f[[v]])
    # Every digit counts; adding 0 makes 0 of -0
    if (is.numeric(x) || is.logical(x)) x[] <- sprintf("%a", as.numeric(x) + 0)
    x <- as.matrix(x)
    for (i in seq_len(ncol(x))) keys[[paste(c(v, if (i > 1L) i), collapse = "\r")]] <- as.vector(x[, i])
  }
  list(keys = keys, response = .left_side(model), rows = rownames(f))
}


#' Do two mediator models have the same rows, in the same order?
#'
#' The variables they share must agree. The outcome model has both mediators, so it can show a different order that the
#' mediator models do not: put side by side, their rows must be those of the outcome model, in any order. When each side
#' has rows that the other lacks, the row names must match them. A different order among rows that the outcome model
#' lacks, and that agree in every shared variable, cannot be seen.
#'
#' @param one,two Results of `.variable_keys()` for the mediator models.
#' @param y The same for the outcome model.
#' @return `TRUE` or `FALSE`.
#' @noRd
.same_rows <- function(one, two, y) {
  if (is.null(one) || is.null(two) || is.null(y) || length(one$rows) != length(two$rows)) return(FALSE)
  shared <- intersect(names(one$keys), names(two$keys))
  if (!identical(one$keys[shared], two$keys[shared])) return(FALSE)
  both <- c(one$keys, two$keys[setdiff(names(two$keys), shared)])
  if (!all(c(one$response, two$response) %in% names(y$keys))) return(FALSE)
  columns <- intersect(names(both), names(y$keys))
  a <- do.call(paste, c(unname(both[columns]), sep = "\r"))
  b <- do.call(paste, c(unname(y$keys[columns]), sep = "\r"))
  # Rows can repeat: the second copy of a row needs a second copy on the other side
  numbered <- function(x) paste(x, stats::ave(seq_along(x), x, FUN = seq_along), sep = "\r")
  common <- length(intersect(numbered(a), numbered(b)))
  if (common == min(length(a), length(b))) return(common > 0L)
  at <- match(y$rows, one$rows)
  hit <- !is.na(at)
  identical(one$rows, two$rows) && any(hit) && all(a[at[hit]] == b[hit])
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
