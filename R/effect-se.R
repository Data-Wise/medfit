# Delta-method standard errors for mediation effects
#
# One gradient builder per mediation data class, shared by tidy() and
# confint() so the two cannot disagree (SPEC-tidy-effect-se-2026-09-23.md).
# Gradients are named over the alias rows every extractor adds to @vcov
# (a, b, c_prime; d1..dk; a1, b1, ..; theta3, b0).


#' Delta-Method Standard Errors for Mediation Effects
#'
#' @param x A mediation data object.
#' @param terms Character: canonical effect keys to return. Simple, serial and
#'   parallel objects provide `"nie"`, `"nde"`, `"te"`; interaction objects
#'   also provide `"cde"`, `"int_ref"`, `"int_med"`, `"pie"`.
#' @return Named numeric vector of standard errors, one per `terms`.
#' @keywords internal
#' @noRd
.effect_se <- function(x, terms) {
  grads <- .effect_gradients(x)
  checkmate::assert_character(terms, min.len = 1, .var.name = "terms")
  checkmate::assert_subset(terms, names(grads), .var.name = "terms")
  .warn_reference_mean_missing(grads, terms)
  .effect_se_checked(x, grads, terms)
}


#' Variance From the Estimated Covariate Mean (Opt-In, Four-Way)
#'
#' INTref, NDE and TE of an `InteractionMediationData` contain the covariate mean `cbar` (through
#' `E[M | X = 0]`), whose derivative is `theta3 * gamma`. The delta method in `.effect_gradients_interaction()` holds
#' `cbar` fixed, so the SEs are conditional on the observed covariates. With
#' `options(medfit.covariate_mean_variance = TRUE)` the sampling variance of the estimated mean is added:
#' `Var(delta' cbar)` with `delta = theta3 * gamma`, estimated by `sum(w^2 (z - zbar_w)^2) / (sum w)^2` for
#' `z = delta' c_i` (which is `delta' S delta / n` without weights). Under the model the coefficient estimates are
#' conditionally unbiased given the covariates, so they are uncorrelated with `cbar` and the variances add.
#'
#' @param x An InteractionMediationData object.
#' @return A non-negative scalar, `0` when the option is off, the object is not an `InteractionMediationData`, the
#'   covariate rows are not stored, or the effects do not depend on a covariate mean.
#' @keywords internal
#' @noRd
.cov_mean_variance <- function(x) {
  if (!isTRUE(getOption("medfit.covariate_mean_variance")) || !S7::S7_inherits(x, InteractionMediationData)) {
    return(0)
  }
  rows <- attr(x@data, "medfit_covariate_rows")
  if (is.null(rows) || nrow(rows) < 2L) {
    return(0)
  }
  gamma <- x@estimates[paste0("m_", colnames(rows), recycle0 = TRUE)]
  if (anyNA(gamma)) {
    return(0)
  }
  offset <- attr(x@data, "medfit_offset_rows") %||% 0
  z <- as.numeric(rows %*% (x@interaction * unname(gamma))) + x@interaction * offset
  w <- attr(x@data, "medfit_weights")
  if (is.null(w)) {
    w <- rep(1, length(z))
  }
  z_bar <- sum(w * z) / sum(w)
  sum(w^2 * (z - z_bar)^2) / sum(w)^2
}


#' Effect Standard Errors, or NA Where `@vcov` Lacks the Rows
#'
#' For descriptive output (`tidy()`): an object built by hand without the
#' extractors' alias rows gets `NA` for an effect whose gradient refers to a
#' missing row, matching how `tidy()` already treats path SEs. `confint()`
#' calls `.effect_se()` instead, which errors.
#'
#' @inheritParams .effect_se
#' @return Named numeric vector of standard errors (`NA` where unavailable).
#' @keywords internal
#' @noRd
.effect_se_or_na <- function(x, terms) {
  # A hand-built object can lack what the gradients need (for a
  # JointMediationData, the prefixed source rows or `@data` for the covariate
  # means): report NA, as for a missing alias row, rather than stop.
  grads <- tryCatch(.effect_gradients(x), error = function(e) NULL)
  if (is.null(grads)) {
    return(stats::setNames(rep(NA_real_, length(terms)), terms))
  }
  checkmate::assert_subset(terms, names(grads), .var.name = "terms")
  .warn_reference_mean_missing(grads, terms)
  present <- vapply(terms, function(k) all(names(grads[[k]]) %in% rownames(.named_vcov(x))), logical(1))
  out <- stats::setNames(rep(NA_real_, length(terms)), terms)
  if (any(present)) out[present] <- .effect_se_checked(x, grads, terms[present])
  out
}


#' Effect Standard Errors, Checked for Rounding
#'
#' @param x A mediation data object.
#' @param grads Named list of gradients, from `.effect_gradients()`.
#' @param terms Character: effect keys whose gradients have all their rows in `@vcov`.
#' @return Named numeric vector of standard errors, `NA` with a warning where rounding decides the value.
#' @keywords internal
#' @noRd
.effect_se_checked <- function(x, grads, terms) {
  v <- .checked_variances(x, grads[terms])
  sqrt(v + ifelse(terms %in% c("int_ref", "nde", "te"), .cov_mean_variance(x), 0))
}


#' Variances of Linear Combinations of the Estimates, `NA` Where Rounding Decides Them
#'
#' The variance `g' V g` of an effect that uses the intercept and nearly dependent covariates (the natural direct effect
#' with a treatment-by-mediator product and a raw date with its square) is a small difference of huge terms, at most
#' `(sum |g_i| se_i)^2`. When that bound is more than 1e15 times the result (`.Machine$double.eps` is 2e-16), no digit
#' of the result can be trusted. In 612 simulated effects with model-based standard errors, all 174 that were off by
#' more than 5% from the same fit with the covariate centered were above this limit, and 28 others.
#'
#' From 1e14 on the value is kept, but named in the warning: 13 of 363 sandwich standard errors of INTref between 1e14.5
#' and 1e15 were off by 5 to 15%.
#'
#' A matrix from a function of the user (`vcov_fun = sandwich::vcovHC`) can hold larger errors. They show in its
#' symmetry and its eigenvalues, which do not say how far an effect is off, so its values are kept and named as well.
#'
#' @param x A mediation data object.
#' @param grads Named list of gradients over the rows of `x@vcov`.
#' @return Numeric vector of variances, named like `grads`. One warning covers them all.
#' @keywords internal
#' @noRd
.checked_variances <- function(x, grads) {
  vc <- .named_vcov(x)
  regressions <- .from_regressions(x)
  v <- vapply(grads, function(g) .gradient_var(g, vc), numeric(1))
  bound <- vapply(grads, .variance_bound, numeric(1), vc = vc)
  lost <- mapply(.lost_in_rounding, v, bound, MoreArgs = list(regressions = regressions))
  by_row <- .row_asymmetry(vc)
  skew <- vapply(grads, function(g) max(by_row[match(names(g), rownames(vc))], 0), numeric(1))
  cancels <- regressions & bound > (if (.vcov_noise(vc) > 1e-12) 1e10 else 1e14) * v
  # a function of the user can hide the same loss, see .mark_vcov_fun()
  hidden <- vapply(grads, .hidden_loss, logical(1), own_vcov = attr(x@vcov, "medfit_own_vcov"))
  doubtful <- !lost & !is.na(v) & (skew > 0.01 | cancels | hidden)
  if (any(lost, doubtful)) .warn_vcov_inaccurate(names(grads)[lost], names(grads)[doubtful])
  v[lost] <- NA_real_
  # an effect that a constraint fixes can have a variance of -1e-20 instead of 0
  pmax(v, 0)
}


#' Is a Variance Decided by Rounding?
#'
#' @param v `g' V g`.
#' @param bound `(sum |g_i| se_i)^2`, the largest value `v` can have for a valid covariance matrix.
#' @param regressions Is this an extract from separate regressions? Elsewhere a constraint can make the variance
#'   of an effect legitimately 0, so only an impossible value counts. A true 0 from separate regressions, such as HC3
#'   with an outcome that does not vary at one value of the mediator, cannot be told from a lost variance.
#' @return `TRUE` or `FALSE` (also for a missing `v`).
#' @keywords internal
#' @noRd
.lost_in_rounding <- function(v, bound, regressions) {
  if (is.na(v)) return(FALSE)
  v < -1e-12 * bound || v > bound * (1 + 1e-8) || regressions && bound > 1e15 * v
}


# 0, so that no positive variance is accepted, when a term of the effect has a negative variance
.variance_bound <- function(g, vc) {
  d <- diag(vc)[match(names(g), rownames(vc))]
  if (any(d < 0 & g != 0, na.rm = TRUE)) return(0)
  sum(abs(g) * sqrt(pmax(d, 0)))^2
}


# Was the object extracted from separate regressions? Only then can a variance close to 0 be blamed on rounding: in a
# lavaan or sem engine fit a constraint can make a variance 0 or the covariance matrix singular.
.from_regressions <- function(x) {
  !is.null(.equations_of(x)) || any(grepl("^(m[0-9]*|y)_\\(Intercept\\)$", rownames(.named_vcov(x))))
}


# `@vcov` with the names of its rows on both sides and its columns in the order of its rows: an object can have lost the
# names of one side, or have its columns in another order. A matrix without names is returned as it is.
.named_vcov <- function(x) {
  vc <- x@vcov
  rows <- rownames(vc) %||% colnames(vc)
  cols <- colnames(vc) %||% rows
  if (is.null(rows)) return(vc)
  if (!identical(rows, cols) && !anyDuplicated(rows) && setequal(rows, cols)) {
    vc <- vc[, match(rows, cols), drop = FALSE]
    cols <- rows
  }
  dimnames(vc) <- list(rows, cols)
  vc
}


# A covariance matrix on the scale of the standard errors (a correlation matrix when it is valid); a parameter with
# variance 0, or a negative one, keeps its own scale.
.standardize_vcov <- function(vc) {
  s <- sqrt(pmax(diag(vc), 0))
  s[!is.na(s) & s == 0] <- 1
  vc / outer(s, s)
}


#' Rounding Noise of a Covariance Matrix
#'
#' Measured on the scale of the standard errors: the size of the most negative eigenvalue, or the largest difference
#' between the two triangles. Below 1e-14 for `stats::vcov()` and the matrices of lavaan and the sem engine;
#' `sandwich::vcovHC()` with a raw year and its square reaches 0.005.
#'
#' @param vc Covariance matrix.
#' @return A non-negative scalar; 0 when `vc` has missing or infinite entries beside those of terms not estimated.
#' @keywords internal
#' @noRd
.vcov_noise <- function(vc) {
  ok <- is.finite(diag(vc)) # a term that could not be estimated has NA rows
  vc <- vc[ok, ok, drop = FALSE]
  if (length(vc) == 0L || !all(is.finite(vc))) return(0)
  R <- .standardize_vcov(vc)
  max(-min(eigen((R + t(R)) / 2, symmetric = TRUE, only.values = TRUE)$values), abs(R - t(R)), 0)
}


# Per row, the largest difference between the two triangles, on the same scale. In simulated sandwich matrices with a
# raw date, 446 of 447 path standard errors were within 5% when it was below 0.01, and 9 of 105 when it was above 0.03.
.row_asymmetry <- function(vc) {
  R <- .standardize_vcov(vc)
  d <- abs(R - t(R))
  d[!is.finite(d)] <- 0
  apply(d, 1L, max)
}


# TRUE when an effect of an extract from separate regressions has no usable variance: the bootstrap draws lose it in the
# same rounding. The statistic of the user is not known, so this looks at the effects of the object.
.effects_lost_in_rounding <- function(x) {
  if (!.from_regressions(x)) return(FALSE)
  vc <- .named_vcov(x)
  grads <- tryCatch(.effect_gradients(x), error = function(e) NULL)
  any(vapply(grads, function(g) {
    all(names(g) %in% rownames(vc)) &&
      .lost_in_rounding(.gradient_var(g, vc), .variance_bound(g, vc), regressions = TRUE)
  }, logical(1)))
}


# TRUE when some combination of the coefficients of the regressions has a variance that `@vcov` cannot hold: the
# smallest eigenvalue of their correlation matrix is within the rounding of eigen(). The statistic of a bootstrap can be
# such a combination without being an effect of the object: with a raw day number and its square, the draws of a
# predicted mean had up to 2,000 times the right standard deviation. In simulated fits with a covariate, its square or
# its cube, all 553 above the limit were within 8%; just above 10 times eps, 37% of those with a linear term, such as a
# time in seconds, were off by more than 10%. The matrix is singular as well when `vcov_fun` clusters by fewer groups
# than there are coefficients; the draws are then right, but this cannot be told from the matrix.
.coefficients_nearly_dependent <- function(x) {
  if (!.from_regressions(x)) return(FALSE)
  vc <- .named_vcov(x)
  source <- grepl("^(m[0-9]*|y)_", rownames(vc) %||% character(0))
  .nearly_dependent(vc[source, source, drop = FALSE])
}


# The test itself, for the covariance matrix `vc` of the coefficients of regressions. Terms without a variance (not
# estimated, or fixed) are left out.
.nearly_dependent <- function(vc) {
  if (!is.matrix(vc) || nrow(vc) != ncol(vc)) return(FALSE)
  ok <- is.finite(diag(vc)) & diag(vc) > 0
  vc <- vc[ok, ok, drop = FALSE]
  if (nrow(vc) < 2L || !all(is.finite(vc))) return(FALSE)
  R <- .standardize_vcov(vc)
  min(eigen((R + t(R)) / 2, symmetric = TRUE, only.values = TRUE)$values) < 25 * .Machine$double.eps
}


#' Mark a Result Whose Covariance Function Can Hide Lost Digits
#'
#' The checks of `@vcov` cannot see every error of a matrix that a function of the user made: a product `Z Z'` is
#' symmetric and positive semidefinite however wrong `Z` is, and its error fills the smallest eigenvalue. In a fit with
#' a raw day number and its square, HC0 computed as `tcrossprod(vcov(m) / s2 %*% t(X * e))` gave standard errors of the
#' natural direct effect up to 378,000 times too large, without a message. The model's own matrix shows that the design
#' is beyond double precision, so it is kept while the models are at hand. It says nothing about other errors of the
#' function.
#'
#' The mark is the attribute `medfit_own_vcov` of `@vcov`: the model-based matrix with the same rows. It is read by
#' `.checked_variances()`, for the effects that lose digits in it, and by `.bootstrap_parametric()`; it goes when
#' `@vcov` is replaced, and is not returned by `vcov()`. There is no warning at extraction, which a bootstrap repeats
#' for every resample without using `@vcov`.
#'
#' @param x The extracted object.
#' @param models List of the models it was extracted from: the mediators in order, then the outcome.
#' @param vcov_fun As supplied to [extract_mediation()].
#' @return `x`, unchanged unless the coefficients of a model are nearly dependent.
#' @keywords internal
#' @noRd
.mark_vcov_fun <- function(x, models, vcov_fun) {
  own_functions <- list(stats::vcov, .vcov_hc3, .regmedint_model_vcov)
  if (any(vapply(own_functions, identical, logical(1), vcov_fun))) return(x)
  # quiet: a warning here (a perfect fit) would make a cluster bootstrap drop the replicate
  own <- lapply(models, function(m) suppressWarnings(tryCatch(stats::vcov(m), error = function(e) NULL)))
  if (!any(vapply(own, .nearly_dependent, logical(1)))) return(x)
  k <- length(models) - 1L
  prefix <- c(if (k == 1L) "m_" else paste0("m", seq_len(k), "_"), "y_")
  source <- unlist(Map(function(pre, m) paste0(pre, names(stats::coef(m))), prefix, models), use.names = FALSE)
  size <- vapply(models, function(m) length(stats::coef(m)), integer(1))
  block <- matrix(0, length(source), length(source))
  from <- cumsum(c(0L, size))
  for (i in seq_along(models)) {
    rows <- from[i] + seq_len(size[i])
    block[rows, rows] <- if (identical(dim(own[[i]]), c(size[i], size[i]))) own[[i]] else NA_real_
  }
  vc <- x@vcov
  # the alias rows (a, b, c_prime, ...) are copies of source rows
  at <- match(rownames(vc), source)
  rows <- lapply(seq_len(nrow(vc)), function(i) unname(vc[i, ]))
  at[is.na(at)] <- at[match(rows[is.na(at)], rows)]
  own_vcov <- block[at, at, drop = FALSE]
  dimnames(own_vcov) <- dimnames(vc)
  attr(vc, "medfit_own_vcov") <- own_vcov
  x@vcov <- vc
  x
}


# Does the variance of an effect lose its digits in the model's own matrix? The limit is the one for a noisy matrix in
# .checked_variances(), because the error of the user's function is not known.
.hidden_loss <- function(g, own_vcov) {
  if (is.null(own_vcov)) return(FALSE)
  isTRUE(.variance_bound(g, own_vcov) > 1e10 * .gradient_var(g, own_vcov))
}


# `@vcov` as vcov() returns it, without the mark of .mark_vcov_fun()
.plain_vcov <- function(x) {
  vc <- x@vcov
  attr(vc, "medfit_own_vcov") <- NULL
  vc
}


# The warning itself, for the standard errors that are NA and those that are kept. The troubleshooting page quotes it.
.warn_vcov_inaccurate <- function(lost = character(), doubtful = character()) {
  rlang::warn(
    paste0("The covariance matrix of the estimates is too inaccurate for some standard errors.",
           if (length(lost)) paste0(" These are NA: ", paste(lost, collapse = ", "), "."),
           if (length(doubtful)) paste0(" These can be wrong: ", paste(doubtful, collapse = ", "), "."),
           " ", .center_advice),
    class = "medfit_warning_vcov_inaccurate"
  )
}


#' Warn When Effects Need a Reference Mean That Is Not Available
#'
#' `.effect_gradients_interaction()` marks its result with the attribute `reference_mean_missing` when it cannot rebuild
#' the mean of the mediator without treatment; the standard errors of INTref, NDE and TE are then `NA`. The warning is
#' given only when one of these effects was asked for. `.effect_gradients_joint()` does the same for NDE and TE.
#'
#' @param grads Named list of gradients.
#' @param terms Character: the requested effect keys.
#' @return `NULL`, invisibly.
#' @keywords internal
#' @noRd
.warn_reference_mean_missing <- function(grads, terms) {
  if (isTRUE(attr(grads, "reference_mean_missing")) && any(terms %in% c("int_ref", "nde", "te"))) {
    if ("int_ref" %in% names(grads)) {
      .warn_reference_mean("the standard errors of INTref, the NDE and the total effect")
    } else {
      .warn_reference_mean("the standard errors of the NDE and the total effect")
    }
  }
  invisible(NULL)
}


# The warning itself; `what` is NA. The troubleshooting page quotes its first words.
.warn_reference_mean <- function(what) {
  rlang::warn(
    paste0("The mean of the mediator without treatment cannot be rebuilt from this object, so ", what, " are NA. ",
           "The usual cause is that `@data`, which holds the covariate means, was removed or replaced. ",
           "Extract the effects from the models again."),
    class = "medfit_warning_reference_mean_missing"
  )
}


#' Standard Errors from Variances, NA Where a Variance Is Invalid
#'
#' `sqrt()` of a negative variance is a silent `NaN` (or a bare base warning). This returns `sqrt(v)` for finite
#' non-negative `v` (bit-identical to `sqrt()`), `NA` for a negative, missing or non-finite entry, and signals ONE
#' classed warning, `medfit_warning_vcov_diagonal`, for the whole vector when any entry is invalid.
#'
#' @param v Numeric vector of variances (a diagonal of a covariance matrix), optionally named.
#' @param where Character scalar: what the variances belong to, for the warning message.
#' @return Numeric vector of standard errors, the names of `v` kept.
#' @keywords internal
#' @noRd
.safe_se <- function(v, where) {
  ok <- is.finite(v) & v >= 0
  if (!all(ok)) {
    rlang::warn(
      sprintf(paste0("A variance on the diagonal of the covariance matrix of %s is negative or missing; ",
                     "its standard error is NA."), where),
      class = "medfit_warning_vcov_diagonal"
    )
  }
  out <- rep(NA_real_, length(v))
  out[ok] <- sqrt(v[ok])
  names(out) <- names(v)
  out
}


#' Variance of a Linear Combination of Parameters
#'
#' `t(g) %*% Sigma %*% g` over the sub-block of `vc` named by `g`.
#'
#' @param g Named numeric gradient.
#' @param vc Variance-covariance matrix with matching dimnames.
#' @return Numeric scalar.
#' @keywords internal
#' @noRd
.gradient_var <- function(g, vc) {
  nm <- names(g)
  missing_nm <- setdiff(nm, rownames(vc))
  if (length(missing_nm) > 0) {
    stop("vcov has no row for: ", paste(missing_nm, collapse = ", "),
         call. = FALSE)
  }
  as.numeric(t(g) %*% vc[nm, nm, drop = FALSE] %*% g)
}


#' Path Standard Errors from the `@vcov` Diagonal, by Name
#'
#' For `confint(parm = "paths")`. Each path is located by its alias row
#' (`a`, `b`, `c_prime`, ...), then by its `fallback` name (the lm-style
#' `m_<treatment>`, `y_<mediator>`, ...), and errors when neither resolves;
#' rows are never guessed by position. Names come from `rownames(@vcov)`, or
#' from `names(@estimates)` when `@vcov` has no dimnames (the validators keep
#' the two the same length).
#'
#' @param x A mediation data object with `@vcov` and `@estimates`.
#' @param alias Character: the row name of each path.
#' @param fallback Character (same length as `alias`) or `NULL`: a second row
#'   name to try for each path.
#' @return Numeric vector of standard errors, one per `alias`.
#' @keywords internal
#' @noRd
.path_se <- function(x, alias, fallback = NULL) {
  vc <- .named_vcov(x)
  nm <- rownames(vc)
  if (is.null(nm)) nm <- names(x@estimates)
  idx <- match(alias, nm)
  if (!is.null(fallback)) {
    idx[is.na(idx)] <- match(fallback[is.na(idx)], nm)
  }
  if (anyNA(idx)) {
    wanted <- alias[is.na(idx)]
    if (!is.null(fallback)) {
      wanted <- paste0(wanted, " (or ", fallback[is.na(idx)], ")")
    }
    stop("vcov has no row for path: ", paste(wanted, collapse = ", "),
         ". Name the rows of @estimates/@vcov with the path aliases.",
         call. = FALSE)
  }
  .path_se_checked(x, idx, alias)
}


#' Path Standard Errors From Rows of `@vcov`, Checked for Rounding
#'
#' @param x A mediation data object.
#' @param idx Integer: row of `@vcov` of each path (`NA` when it has none).
#' @param alias Character: the names of the paths, for the warning.
#' @return Numeric vector of standard errors, `NA` with a warning for a negative variance.
#' @keywords internal
#' @noRd
.path_se_checked <- function(x, idx, alias) {
  vc <- .named_vcov(x)
  v <- diag(vc)[idx]
  lost <- !is.na(v) & v < 0
  doubtful <- !is.na(v) & !lost & .row_asymmetry(vc)[idx] > 0.01
  if (any(lost, doubtful)) .warn_vcov_inaccurate(alias[lost], alias[doubtful])
  v[lost] <- NA_real_
  sqrt(v)
}


#' Add Named Gradients, Aligning on Parameter Names
#'
#' @param ... Named numeric gradients.
#' @return Named numeric gradient over the union of names.
#' @keywords internal
#' @noRd
.add_gradients <- function(...) {
  gs <- list(...)
  allnm <- unique(unlist(lapply(gs, names)))
  out <- stats::setNames(numeric(length(allnm)), allnm)
  for (g in gs) out[names(g)] <- out[names(g)] + g
  out
}


#' Effect Gradients for a Mediation Data Object
#'
#' @param x A mediation data object.
#' @return Named list: canonical effect key -> named gradient over `@vcov`.
#' @keywords internal
#' @noRd
.effect_gradients <- function(x) {
  if (S7::S7_inherits(x, InteractionMediationData)) {
    return(.effect_gradients_interaction(x))
  }
  if (S7::S7_inherits(x, JointMediationData)) {
    return(.effect_gradients_joint(x))
  }
  if (S7::S7_inherits(x, ClusterMediationData)) {
    return(.effect_gradients_cluster(x))
  }
  if (S7::S7_inherits(x, TwoLevelMediationData)) {
    return(.effect_gradients_twolevel(x))
  }
  if (S7::S7_inherits(x, TwoLevelParallelMediationData)) {
    return(.effect_gradients_twolevel_parallel(x))
  }

  if (S7::S7_inherits(x, MediationData)) {
    a <- x@a_path
    b <- x@b_path
    g_nie <- c(a = b, b = a)
  } else if (S7::S7_inherits(x, SerialMediationData)) {
    # NIE = a * d1 * ... * dk * b: each factor's partial is the product of the others
    vals <- c(x@a_path, x@d_path, x@b_path)
    names(vals) <- c("a", paste0("d", seq_along(x@d_path)), "b")
    g_nie <- vapply(seq_along(vals), function(i) prod(vals[-i]), numeric(1))
    names(g_nie) <- names(vals)
    # te sums every X -> Y path; nie_total is te without the direct path
    g_te <- .serial_te_gradient(x)
    g_nie_total <- if (anyNA(g_te)) g_te else g_te[names(g_te) != "c_prime"]
    return(list(nie = g_nie, nie_total = g_nie_total, nde = c(c_prime = 1),
                te = g_te))
  } else if (S7::S7_inherits(x, ParallelMediationData)) {
    # NIE = sum_j a_j * b_j
    k <- length(x@a_paths)
    g_nie <- c(stats::setNames(x@b_paths, paste0("a", seq_len(k))),
               stats::setNames(x@a_paths, paste0("b", seq_len(k))))
  } else {
    stop("No effect gradients for class ", class(x)[1], call. = FALSE)
  }

  g_nde <- c(c_prime = 1)
  list(nie = g_nie, nde = g_nde, te = .add_gradients(g_nie, g_nde))
}


#' Effect Gradients for a ClusterMediationData Object
#'
#' NIE = a b_B, own = a b_W, spillover = a (b_B - b_W), NDE = c', TE = NIE + c'.
#' Gradients are named over the alias rows `a`, `b_within`, `b_between` and
#' `c_prime` that every extraction adds to `@vcov`.
#'
#' @param x A ClusterMediationData object.
#' @return Named list: canonical effect key -> named gradient over `@vcov`.
#' @keywords internal
#' @noRd
.effect_gradients_cluster <- function(x) {
  a <- x@a_path
  bw <- x@b_within
  bb <- x@b_between
  g_nie <- c(a = bb, b_between = a)
  g_nde <- c(c_prime = 1)
  list(
    nie = g_nie, nde = g_nde, te = .add_gradients(g_nie, g_nde),
    own = c(a = bw, b_within = a),
    spillover = c(a = bb - bw, b_between = a, b_within = -a)
  )
}


#' Effect Gradients for a TwoLevelMediationData Object
#'
#' Per level `l`: NIE_l = a_l b_l, NDE_l = c'_l, TE_l = NIE_l + c'_l, PM_l = NIE_l / TE_l (quotient rule, `NA`
#' when `|TE_l|` is below `sqrt(eps) * max(|NIE_l|, |NDE_l|)`); the contrast is NIE_within - NIE_between.
#' Gradients are named over the alias rows (`a_within`, ..., `c_prime_between`) of `@vcov`, so the cross-level
#' covariances enter `g' V g`. A
#' between term of a within-only object has no rows in `@vcov` and so gets `NA` from `.effect_se_or_na()`; a
#' contrast that is zero by constraint (both a and b equated across levels) is named by a row `@vcov` does not have, for
#' the same reason.
#'
#' @param x A TwoLevelMediationData object.
#' @return Named list: effect key (`nie_within`, ..., `nie_contrast`) -> named gradient over `@vcov`.
#' @keywords internal
#' @noRd
.effect_gradients_twolevel <- function(x) {
  per_level <- function(level) {
    row <- function(p) paste0(p, "_", level)
    a <- S7::prop(x, row("a"))
    b <- S7::prop(x, row("b"))
    cp <- S7::prop(x, row("c_prime"))
    g_nie <- stats::setNames(c(b, a), c(row("a"), row("b")))
    g_nde <- stats::setNames(1, row("c_prime"))
    g_te <- .add_gradients(g_nie, g_nde)
    nie <- a * b
    te <- nie + cp
    g_pm <- if (.twolevel_te_defined(te, nie, cp)) {
      .add_gradients(g_nie / te, g_te * (-nie / te^2))
    } else {
      g_te * NA_real_
    }
    stats::setNames(list(g_nie, g_nde, g_te, g_pm), paste0(c("nie", "nde", "te", "pm"), "_", level))
  }
  out <- c(per_level("within"), per_level("between"))
  out$nie_contrast <- if (.twolevel_contrast_available(x)) {
    .add_gradients(out$nie_within, -out$nie_between)
  } else {
    c(nie_contrast_unavailable = NA_real_)
  }
  out
}


#' Effect Gradients for a TwoLevelParallelMediationData Object
#'
#' Per level, the specific NIE `a_j b_j` has gradient `(b_j, a_j)` over `(a_<M_j>_<level>, b_<M_j>_<level>)`;
#' the total NIE sums them; NDE, TE and PM as in the one-mediator class. A contrast's gradient is the within
#' minus the between gradient (the contrast is within minus between); an unavailable contrast (D5, or a
#' within-only object) gets a gradient over a row that does not exist, so its SE is `NA`. Between rows absent from
#' `@vcov` (within-only) give `NA` the same way.
#'
#' @param x A TwoLevelParallelMediationData object.
#' @return Named list: effect key (`.twolevel_parallel_effect_keys(x)`) -> named gradient over `@vcov`.
#' @keywords internal
#' @noRd
.effect_gradients_twolevel_parallel <- function(x) {
  meds <- x@mediators
  per_level <- function(level) {
    a <- S7::prop(x, paste0("a_", level))
    b <- S7::prop(x, paste0("b_", level))
    cp <- S7::prop(x, paste0("c_prime_", level))
    g_spec <- lapply(seq_along(meds), function(j) {
      stats::setNames(c(b[[j]], a[[j]]), paste0(c("a_", "b_"), meds[[j]], "_", level))
    })
    names(g_spec) <- paste0("nie_", meds, "_", level)
    g_nie <- do.call(.add_gradients, unname(g_spec))
    g_nde <- stats::setNames(1, paste0("c_prime_", level))
    g_te <- .add_gradients(g_nie, g_nde)
    nie <- sum(a * b)
    te <- nie + cp
    g_pm <- if (.twolevel_te_defined(te, nie, cp)) {
      .add_gradients(g_nie / te, g_te * (-nie / te^2))
    } else {
      g_te * NA_real_
    }
    c(g_spec, stats::setNames(list(g_nie, g_nde, g_te, g_pm), paste0(c("nie", "nde", "te", "pm"), "_", level)))
  }
  out <- c(per_level("within"), per_level("between"))
  avail <- .twolevel_parallel_contrast_available(x)
  contrast <- function(within, between, ok, key) {
    if (!ok) return(stats::setNames(NA_real_, paste0(key, "_unavailable")))
    .add_gradients(out[[within]], -out[[between]])
  }
  for (m in meds) {
    key <- paste0("nie_", m, "_contrast")
    out[[key]] <- contrast(paste0("nie_", m, "_within"), paste0("nie_", m, "_between"), avail[[m]], key)
  }
  out$nie_contrast <- contrast("nie_within", "nie_between", avail[["total"]], "nie_contrast")
  out
}


#' Total-Effect Gradient for a SerialMediationData Object
#'
#' The total effect is `T = [(I - B)^{-1}]_{Y,X}` over the recursive path
#' matrix B, so `dT / dB[t, f] = [(I - B)^{-1}]_{Y,t} [(I - B)^{-1}]_{f,X}`:
#' each path coefficient's partial is the sum of the path products through it
#' with that coefficient removed.
#'
#' @param x A SerialMediationData object.
#' @return Named gradient over the path aliases in `@vcov`; `NA` when the
#'   skip-path coefficients are unavailable (as for [te()]).
#' @keywords internal
#' @noRd
.serial_te_gradient <- function(x) {
  sys <- .serial_path_system(x)
  if (is.character(sys)) return(c(c_prime = NA_real_))
  y <- length(x@mediators) + 2L
  e <- sys$edges
  stats::setNames(sys$inv[y, e$to + 1L] * sys$inv[e$from + 1L, 1L], e$alias)
}


#' Effect Gradients for an InteractionMediationData Object
#'
#' When the engine stored its own component covariance (the regmedint engine),
#' each key is a unit gradient on that row. Otherwise the four-way components
#' are differentiated under the Gaussian-outcome formulas, including the
#' covariate term in the INTref reference deviation.
#'
#' That deviation has to reproduce the object's own `@int_ref`. When it does not, or when the covariate means are gone,
#' the gradients of INTref, NDE and TE are `NA` and the result carries the attribute `reference_mean_missing` (#820).
#'
#' @param x An InteractionMediationData object.
#' @return Named list: canonical effect key -> named gradient over `@vcov`.
#' @keywords internal
#' @noRd
.effect_gradients_interaction <- function(x) {
  vc <- .named_vcov(x)
  rows <- c(cde = "cde", int_ref = "int_ref", int_med = "int_med", pie = "pie",
            nde = "nde", nie = "nie", te = "total_effect")
  if (all(rows %in% rownames(vc))) {
    return(lapply(rows, function(r) stats::setNames(1, r)))
  }

  a <- x@a_path          # beta1
  b <- x@b_path          # theta2
  t3 <- x@interaction    # theta3
  m_star <- x@m_star

  # Reference deviation (E[M | X = 0] minus m_star) and its covariate gradient.
  # Covariate means as in the extractor: design columns rebuilt from @data, so
  # factor dummies and transformed terms are included.
  m_covs <- setdiff(x@mediator_predictors, x@treatment)
  no_row <- !all(paste0("m_", m_covs, recycle0 = TRUE) %in% rownames(vc))
  m_covs <- m_covs[paste0("m_", m_covs, recycle0 = TRUE) %in% rownames(vc)]
  c_bar <- if (length(m_covs) == 0L) {
    numeric(0)
  } else if (!is.null(x@data)) {
    tryCatch(.interaction_covariate_means(x@data, m_covs), error = function(e) NULL)
  }
  ref <- .reference_mean("b0" %in% rownames(vc), c_bar %||% numeric(0), .stored_mean_offset(x, "m"))
  ref_dev <- .reference_mean_value(ref, x@estimates) - m_star
  # Only covariates and an offset can be lost, so an object made by hand without them is left alone. A missing INTref
  # stays as it is: there is nothing to compare with.
  needs_data <- length(m_covs) > 0L || !is.null(.equations_of(x)[["m"]]$offset)
  lost <- no_row || is.null(c_bar) || (needs_data && isFALSE(.reference_mean_fits(ref, x)))

  g_cde <- c(c_prime = 1, theta3 = m_star)
  g_intmed <- c(theta3 = a, a = t3)
  g_pie <- c(b = a, a = b)
  g_intref <- c(theta3 = ref_dev, t3 * ref$weights)
  if (lost) g_intref[] <- NA_real_

  out <- list(
    cde = g_cde, int_ref = g_intref, int_med = g_intmed, pie = g_pie,
    nde = .add_gradients(g_cde, g_intref),
    nie = .add_gradients(g_intmed, g_pie),
    te = .add_gradients(g_cde, g_intref, g_intmed, g_pie)
  )
  if (lost) attr(out, "reference_mean_missing") <- TRUE
  out
}


#' Effect Gradients for a JointMediationData Object
#'
#' Analytic partials of the joint effects with respect to the prefixed source
#' rows of `@estimates` (`m<i>_`, `y_`). With `w_i = theta2_i + theta3_i`,
#' propagated treatment effects `B1_i = b1_i + sum_{j<i} d_ij B1_j` and
#' mediator means `mu0_i = b0_i + g_i'cbar + sum_{j<i} d_ij mu0_j`, the chain
#' rule through the recursion is carried by backward adjoints
#' `lambda_j = w_j + sum_{i>j} d_ij lambda_i` (NIE) and
#' `kappa_j = theta3_j + sum_{i>j} d_ij kappa_i` (NDE). Covariate means are
#' constants, so the SEs are conditional on the observed covariates.
#' When the means are lost (`.joint_means()`), the gradients of NDE and TE are
#' `NA` and the result carries the attribute `reference_mean_missing` (#828).
#'
#' @param x A JointMediationData object.
#' @return Named list: `nie`, `nde`, `te`, `cde` -> named gradient over `@vcov`.
#' @keywords internal
#' @noRd
.effect_gradients_joint <- function(x) {
  .assert_joint_source_rows(x)
  means <- .joint_means(x)
  pp <- .joint_parts(x, x@estimates, means)
  est <- x@estimates
  trt <- x@treatment
  meds <- x@mediators
  k <- length(meds)
  pre <- pp$pre
  covs <- pp$covs
  c_bar <- pp$c_bar
  d <- pp$d
  big_b1 <- pp$big_b1
  mu0 <- pp$mu0
  t3_rows <- pp$t3_rows
  t3 <- pp$t3
  w <- pp$w

  adjoint <- function(v) {
    out <- v
    for (j in rev(seq_len(k))) {
      later <- seq_len(k) > j
      out[j] <- v[j] + sum(d[later, j] * out[later])
    }
    out
  }
  lambda <- adjoint(w)
  kappa <- adjoint(unname(t3))

  # Keep only rows that exist (an absent row is a structural zero).
  keep <- function(g) g[names(g) %in% names(est)]
  d_rows <- function(mult, level) {
    out <- numeric(0)
    for (i in seq_len(k)) for (j in seq_len(i - 1L)) {
      out[paste0(pre[i], meds[j])] <- mult[i] * level[j]
    }
    out
  }

  g_nie <- keep(c(
    stats::setNames(lambda, paste0(pre, trt)),
    d_rows(lambda, big_b1),
    stats::setNames(big_b1, paste0("y_", meds)),
    stats::setNames(big_b1[match(x@interactions, meds)], t3_rows)
  ))
  g_cov <- unlist(lapply(seq_len(k), function(i) {
    stats::setNames(kappa[i] * c_bar[[i]], paste0(pre[i], covs[[i]], recycle0 = TRUE))
  }))
  g_nde <- keep(c(
    stats::setNames(1, paste0("y_", trt)),
    stats::setNames(mu0[match(x@interactions, meds)], t3_rows),
    stats::setNames(kappa, paste0(pre, "(Intercept)")),
    g_cov,
    d_rows(kappa, mu0)
  ))
  g_cde <- keep(c(stats::setNames(1, paste0("y_", trt)),
                  stats::setNames(unname(x@m_star[x@interactions]), t3_rows)))
  out <- list(nie = g_nie, nde = g_nde, te = .add_gradients(g_nie, g_nde), cde = g_cde)
  if (is.null(means)) attr(out, "reference_mean_missing") <- TRUE
  out
}


#' Mean Mediator Offsets of an Extracted Object
#'
#' The value the point estimate used, from `@data`, else (when `@data` was
#' removed) from the equation records.
#'
#' @param x An InteractionMediationData or JointMediationData object.
#' @param keys Names of the mediator records in `@equations`.
#' @return Numeric vector, one value per key; 0 without an offset.
#' @keywords internal
#' @noRd
.stored_mean_offset <- function(x, keys) {
  stored <- attr(x@data, "medfit_mean_offset")
  if (!is.null(stored)) return(stored)
  vapply(keys, function(key) {
    rec <- if (is.null(x@data)) .equations_of(x)[[key]]
    if (is.null(rec$offset)) return(0)
    w <- if (is.null(rec$weights)) rep(1, length(rec$offset)) else rec$weights
    sum(rec$offset * w) / sum(w)
  }, numeric(1), USE.NAMES = FALSE)
}


#' Building Blocks of the Joint Effects at a Given Estimate Vector
#'
#' Shared by the gradients and [joint_effects()]: reads the prefixed source
#' rows of `est` (`m<i>_`, `y_`) and returns the mediator-to-mediator
#' coefficients `d`, propagated treatment effects `big_b1`, mediator means at
#' X = 0 and the covariate means `mu0`, the product coefficients `t3` and the
#' NIE weights `w = theta2 + theta3`.
#'
#' @param x A JointMediationData object (structure and names).
#' @param est Named estimate vector with the source rows.
#' @param means Result of `.joint_means()`; with `NULL`, `c_bar` and `mu0` are
#'   `NA`.
#' @return A named list.
#' @keywords internal
#' @noRd
.joint_parts <- function(x, est, means) {
  trt <- x@treatment
  meds <- x@mediators
  k <- length(meds)
  g0 <- function(nm) if (nm %in% names(est)) unname(est[[nm]]) else 0
  pre <- paste0("m", seq_len(k), "_")
  covs <- .joint_cov_names(x@estimates, trt, meds)
  if (is.null(means)) {
    means <- list(
      c_bar = lapply(covs, function(v) stats::setNames(rep(NA_real_, length(v)), v)), offset = rep(NA_real_, k)
    )
  }
  c_bar <- means$c_bar

  d <- matrix(0, k, k)
  for (i in seq_len(k)) for (j in seq_len(i - 1L)) d[i, j] <- g0(paste0(pre[i], meds[j]))
  big_b1 <- vapply(pre, function(p) g0(paste0(p, trt)), numeric(1), USE.NAMES = FALSE)
  mu0 <- vapply(seq_len(k), function(i) {
    g0(paste0(pre[i], "(Intercept)")) + means$offset[i] +
      sum(vapply(covs[[i]], function(cv) g0(paste0(pre[i], cv)), numeric(1)) * c_bar[[i]])
  }, numeric(1))
  for (i in seq_len(k)[-1L]) {
    j <- seq_len(i - 1L)
    big_b1[i] <- big_b1[i] + sum(d[i, j] * big_b1[j])
    mu0[i] <- mu0[i] + sum(d[i, j] * mu0[j])
  }
  t3_rows <- .joint_theta3_rows(x@estimates, trt, x@interactions)
  t3 <- stats::setNames(numeric(k), meds)
  t3[x@interactions] <- vapply(t3_rows, g0, numeric(1))
  w <- vapply(meds, function(m) g0(paste0("y_", m)), numeric(1)) + t3
  list(pre = pre, covs = covs, c_bar = c_bar, d = d, big_b1 = big_b1, mu0 = mu0,
       t3_rows = t3_rows, t3 = t3, w = w, theta1 = g0(paste0("y_", trt)))
}


#' Error Unless a JointMediationData Object Carries Its Source Rows
#'
#' The joint effects and their gradients are computed from the prefixed
#' per-equation rows of `@estimates` (`m1_`, ..., `mK_`, `y_`) that the
#' extractor stores. A hand-built object with only the path aliases cannot
#' give the NDE, so refuse it instead of treating the missing rows as zero.
#'
#' @param x A JointMediationData object.
#' @return `x`, invisibly.
#' @keywords internal
#' @noRd
.assert_joint_source_rows <- function(x) {
  k <- length(x@mediators)
  need <- c(paste0("m", seq_len(k), "_(Intercept)"), "y_(Intercept)")
  missing_rows <- setdiff(need, names(x@estimates))
  if (length(missing_rows) > 0L) {
    stop("This JointMediationData object has no per-equation source rows in ",
         "@estimates (missing: ", paste(missing_rows, collapse = ", "), "). ",
         "Joint effects and their standard errors need the rows ",
         "extract_mediation() stores; build the object with it.", call. = FALSE)
  }
  invisible(x)
}
