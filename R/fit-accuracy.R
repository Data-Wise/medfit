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
#' `hc3` is the rounding of the HC3 weights at high leverage. Here `y` is the (working) response, linear predictor
#' plus residual, and `sigma` the square root of the dispersion of `summary()`.
#'
#' @param model An `lm` or `glm` fit, not a subclass.
#' @param hc3 Whether the HC3 term is wanted; it is 0 otherwise.
#' @return `c(signal =, design =, score =, hc3 =)`, whose sum is the error `delta`; NULL when the check cannot run.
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
    return(c(signal = Inf, design = Inf, score = Inf, hc3 = if (hc3) Inf else 0))
  }

  # Rows of weight zero take no part, and a glm working residual there need not be finite
  w <- model[["weights"]]
  if (is.null(w)) w <- rep(1, nrow(design))
  used <- w > 0
  w <- unname(w[used])
  x <- design[used, estimated, drop = FALSE]
  e <- unname(model[["residuals"]][used])
  is_glm <- inherits(model, "glm")
  eta <- unname(model[[if (is_glm) "linear.predictors" else "fitted.values"]][used])
  o <- model[["offset"]]
  o <- if (is.null(o)) numeric(length(w)) else unname(o[used])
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
  q1 <- root_w * x %*% backsolve(r_factor, diag(rank))

  signal <- eps * (norm_w(y) + norm_w(o) + sum(abs(b) * sqrt(colSums(w * x^2)))) / sigma
  gram <- crossprod(q1) - diag(rank)
  design_error <- if (all(is.finite(gram))) norm(gram, "2") else Inf
  score <- sqrt(sum(crossprod(q1, root_w * (y - o - drop(x %*% b)))^2)) / sigma
  hc3_error <- 0
  if (hc3) {
    size <- root_w * (abs(y) + abs(o) + drop(abs(x) %*% abs(b)))
    hc3_error <- .fit_accuracy_hc3(q1, root_w * e, size)
  }

  c(signal = signal, design = design_error, score = score, hc3 = hc3_error)
}

#' HC3 term: `||dD sqrt(h)|| / smin(S)`, `dD = eps (size / (1 - h) + |e| / (1 - h)^2)`, `S` the R factor of `Q1 D`
#'
#' `e` and `size` are weighted, `h` are the leverages and `D = e / (1 - h)`. A row with `1 - h` below 1e-13 gives Inf.
#' @noRd
.fit_accuracy_hc3 <- function(q1, e, size) {
  h <- rowSums(q1^2)
  gap <- 1 - h
  if (!isTRUE(all(gap >= 1e-13))) return(Inf)
  scaled <- q1 * (e / gap)
  if (!all(is.finite(scaled))) return(Inf)
  d_error <- .Machine$double.eps * (size / gap + abs(e) / gap^2)
  smallest <- min(svd(qr.R(qr(scaled, LAPACK = TRUE)), nu = 0, nv = 0)$d)
  sqrt(sum(d_error^2 * h)) / smallest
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

#' Are the working weights behind a glm's covariance those of its final coefficients?
#'
#' @param model An `lm` or `glm` fit, not a subclass.
#' @return The largest relative change between the working weights used and those at the final coefficients: 0 for
#'   `lm` and a Gaussian identity `glm`, Inf when no row has a positive weight, NULL for another class.
#' @noRd
.working_weight_change <- function(model) {
  if (!.is_lm_or_glm(model)) return(NULL)
  if (!inherits(model, "glm")) return(0)
  family <- model$family
  if (family$family == "gaussian" && family$link == "identity") return(0)
  final <- model$prior.weights * family$mu.eta(model$linear.predictors)^2 / family$variance(model$fitted.values)
  used <- model$weights > 0
  if (!any(used)) return(Inf)
  max(abs(final[used] / model$weights[used] - 1))
}
