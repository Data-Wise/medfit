# Internal check of the accuracy of a stored lm()/glm() fit. The error is measured, not guessed from a condition
# number: see planning/specs/SPEC-recover-lost-effect-variance-2026-12-29.md, sections 3.2 and 4.1. Nothing calls
# these functions yet.
#
# Two kinds of "no answer" are kept apart. NULL means the check cannot run (no stored model frame or QR, or another
# class). A numerical breakdown gives Inf or NaN, so that `isTRUE(sum(.fit_accuracy(m)) <= 0.01)` is FALSE.

#' Is the model a plain lm() or glm() fit? Subclasses are not checked.
#' @noRd
.is_lm_or_glm <- function(model) {
  identical(class(model), "lm") || identical(class(model), c("glm", "lm"))
}

#' Design matrix rebuilt from the stored model frame, terms, contrasts and xlevels
#'
#' Not `model.matrix(model)`, which returns a stored `x` and evaluates the call again when there is no frame, and never
#' `qr.X()`, which rebuilds the design from the decomposition under test. NULL when there is no stored frame or the
#' result does not match the coefficients and residuals.
#' @noRd
.fit_design <- function(model) {
  frame <- model[["model"]]
  if (is.null(frame) || is.null(attr(frame, "terms"))) return(NULL)
  # A contrast function written by the user would run again, and can have changed since the fit
  standard <- c("contr.treatment", "contr.sum", "contr.helmert", "contr.poly", "contr.SAS")
  if (!all(vapply(model[["contrasts"]], function(v) is.matrix(v) || isTRUE(v %in% standard), logical(1)))) return(NULL)
  # model.matrix() ignores xlev for a frame that carries terms, so the levels of character columns are set here
  xlevels <- model[["xlevels"]]
  for (v in names(xlevels)) {
    if (is.character(frame[[v]])) frame[[v]] <- factor(frame[[v]], levels = xlevels[[v]])
  }
  design <- tryCatch(
    stats::model.matrix(stats::terms(model), frame, contrasts.arg = model[["contrasts"]]),
    error = function(e) NULL
  )
  if (is.null(design) || nrow(design) != length(model[["residuals"]]) ||
        !identical(colnames(design), names(model[["coefficients"]]))) {
    return(NULL)
  }
  design
}

#' Error of the stored fit, in units of the standard error of the worst linear contrast
#'
#' With `Q1 = sqrt(w) X R^-1` over the estimated columns in pivot order, everything weighted: `design` is
#' `||Q1'Q1 - I||` (is R the root of the stored design?), `score` is `||Q1'(y - o - Xb)|| / sigma` with the residual
#' computed again (does b solve the least-squares problem?), `signal` is
#' `eps (||y|| + ||o|| + sum_j |b_j| ||x_j||) / sigma` (do strong effects or large offsets swamp the residuals?), and
#' `weights` is the change of the working weights after the last step of glm(), and `hc3` the error of the HC3 middle
#' matrix. With `hc3 = TRUE` every term is in units of the smallest HC3 standard error. Here `y` is the (working)
#' response, linear predictor plus residual, and `sigma` the square root of the dispersion of `summary()`.
#'
#' @param model An `lm` or `glm` fit, not a subclass.
#' @param hc3 Whether the HC3 term is wanted; it is 0 otherwise.
#' @return `c(signal =, design =, score =, weights =, hc3 =)`, whose sum is the error `delta`; NULL
#'   when the check cannot run.
#' @noRd
.fit_accuracy <- function(model, hc3 = FALSE) {
  checkmate::assert_flag(hc3)
  if (!.is_lm_or_glm(model) || is.null(model[["qr"]]) || !isTRUE(model[["rank"]] > 0)) return(NULL)
  design <- .fit_design(model)
  if (is.null(design)) return(NULL)

  rank <- model[["rank"]]
  k <- seq_len(rank)
  estimated <- model$qr$pivot[k]
  r_factor <- qr.R(model$qr)[k, k, drop = FALSE]
  if (!all(is.finite(r_factor)) || any(diag(r_factor) == 0)) {
    return(c(signal = Inf, design = Inf, score = Inf, weights = 0, hc3 = if (hc3) Inf else 0))
  }

  # Rows of weight zero take no part, and a glm working residual there need not be finite
  w <- model[["weights"]]
  weighted <- !is.null(w)
  used <- if (weighted) w > 0 else TRUE
  w <- if (weighted) unname(w[used]) else 1
  x <- if (all(used) && identical(estimated, seq_len(ncol(design)))) design else design[used, estimated, drop = FALSE]
  e <- unname(model[["residuals"]][used])
  is_glm <- inherits(model, "glm")
  eta <- unname(model[[if (is_glm) "linear.predictors" else "fitted.values"]][used])
  o <- model[["offset"]]
  o <- if (is.null(o)) 0 else unname(o[used])
  b <- unname(model[["coefficients"]][estimated])

  dispersion <- if (is_glm && model$family$family %in% c("binomial", "poisson")) {
    1
  } else if (model[["df.residual"]] > 0) {
    sum(w * e^2) / model[["df.residual"]]
  } else {
    NaN
  }
  sigma <- sqrt(dispersion)

  eps <- .Machine$double.eps
  root_w <- sqrt(w)
  norm_w <- function(z) sqrt(sum(w * z^2))
  y <- eta + e
  q1 <- x %*% backsolve(r_factor, diag(rank))
  if (weighted) q1 <- root_w * q1

  signal <- eps * (norm_w(y) + norm_w(o) + sum(abs(b) * sqrt(colSums(r_factor^2)))) / sigma
  gram <- crossprod(q1) - diag(rank)
  design_error <- .size_of(gram)
  score <- sqrt(sum(crossprod(q1, root_w * (y - o - drop(x %*% b)))^2)) / sigma
  out <- c(signal = signal, design = design_error, score = score, weights = .weights_error(model, used, w, q1), hc3 = 0)
  if (!hc3) return(out)
  size <- root_w * (abs(y) + abs(o) + drop(abs(x) %*% abs(b)))
  .fit_accuracy_hc3(out, q1, root_w * e, size, sigma)
}

# Frobenius norm: cheap, and never below the spectral norm
.size_of <- function(m) if (all(is.finite(m))) sqrt(sum(m^2)) else Inf

#' Did the working weights still change after the last step of glm()?
#'
#' The covariance uses the weights of the last step. With the weights at the final coefficients the information matrix
#' differs by `Q1' diag(change) Q1`, relative to itself; a row without influence does not count.
#' @noRd
.weights_error <- function(model, used, w, q1) {
  family <- model[["family"]]
  if (is.null(family) || (family$family == "gaussian" && family$link == "identity")) return(0)
  final <- model$prior.weights * family$mu.eta(model$linear.predictors)^2 / family$variance(model$fitted.values)
  .size_of(crossprod(q1, (unname(final[used]) / w - 1) * q1))
}

#' The same errors in units of the smallest HC3 standard error
#'
#' The HC3 covariance is `R^-1 S S' R^-T` with `S` the root of `Q1' D^2 Q1`, `D = e / (1 - h)`. A contrast can have an
#' HC3 standard error far below its model-based one, down to `smin(S)` against `sigma`, so errors of the coefficients
#' are scaled by `sigma / smin(S)` and relative errors of `R` by `smax(S) / smin(S)`. The `hc3` term is the error of
#' `S`: a residual is off by its own rounding and by the error of the fitted value, `sqrt(h)` times that of the
#' coefficients. A row with `1 - h` below 1e-13 gives Inf.
#' @noRd
.fit_accuracy_hc3 <- function(out, q1, e, size, sigma) {
  h <- rowSums(q1^2)
  gap <- 1 - h
  scaled <- q1 * (e / gap)
  if (!isTRUE(all(gap >= 1e-13)) || !all(is.finite(scaled))) {
    out[["hc3"]] <- Inf
    return(out)
  }
  s <- svd(qr.R(qr(scaled, LAPACK = TRUE)), nu = 0, nv = 0)$d
  smallest <- min(s)
  fitted_error <- sqrt(h) * sigma * (out[["signal"]] + out[["score"]])
  d_error <- (.Machine$double.eps * size + fitted_error) / gap + .Machine$double.eps * abs(e) / gap^2
  out[["hc3"]] <- sqrt(sum(d_error^2 * h)) / smallest
  out[c("signal", "score")] <- out[c("signal", "score")] * sigma / smallest
  out[c("design", "weights")] <- out[c("design", "weights")] * max(s) / smallest
  out
}

#' The error for several mediators
#'
#' The largest sum of [.fit_accuracy()] over the models, divided by the smallest singular value of the residual columns
#' (weighted, as everything in the check) scaled to length 1: a contrast between two nearly identical mediator
#' regressions can be far better determined than either one.
#'
#' @param models List of `lm` or `glm` fits on the same rows, the outcome model included.
#' @return A number; NULL when one model cannot be checked or the models do not have the same number of rows.
#' @noRd
.fit_accuracy_joint <- function(models) {
  checkmate::assert_list(models, min.len = 1)
  each <- lapply(models, .fit_accuracy)
  if (any(vapply(each, is.null, logical(1)))) return(NULL)
  residual <- lapply(models, function(m) {
    e <- unname(m[["residuals"]])
    w <- m[["weights"]]
    if (is.null(w)) return(e)
    e[w == 0] <- 0
    sqrt(unname(w)) * e
  })
  if (length(unique(lengths(residual))) != 1L) return(NULL)
  columns <- do.call(cbind, residual)
  columns <- sweep(columns, 2, sqrt(colSums(columns^2)), "/")
  # A column of zeros (an exact fit) has no direction
  if (!all(is.finite(columns))) return(Inf)
  max(vapply(each, sum, numeric(1))) / min(svd(columns, nu = 0, nv = 0)$d)
}
