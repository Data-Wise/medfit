# Native SEM engine: standard errors from the information matrix.
#
# Internal. The covariance of the estimates is the inverse of the information
# for the log likelihood, observed or expected (spec Q4); both are scaled by n.
# A singular information matrix (an unidentified model) gives an NA covariance
# and one warning, never an error in the middle of a fit.

# Smallest reciprocal condition number of the Jacobi-scaled information that
# still counts as identified. Healthy K10 structures sit at 0.06 to 0.3; an
# unidentified model gives 4e-17 (expected) and about 1e-11 (observed, where the
# central difference limits the rank to about 1e-10). Provisional until S6.
.sem_info_singular_tol <- 1e-8

# `se_type = "sandwich"` replaces the bread-only inverse A^-1 by A^-1 B A^-1 with B from `.sem_scores()`
# (robust to the weights and to misspecified normality; projected the same way, Z (Z'AZ)^-1 Z'BZ (Z'AZ)^-1 Z').
# `se_type = "firstorder"` (`estimator = "MLF"`) uses B itself as the information, V = Z (Z'BZ)^-1 Z' (no sandwich).
# `se_type = "mlm"` (`estimator = "MLM"`) is the sandwich with the expected information as the bread and the caller's
# `meat` (the Satorra-Bentler n D'W Gamma W D of `.sem_mlm_meat()`, required) in place of the cross product of scores.
# A caller with its own meat passes it as `meat` (theta units): the two-level fit's per-cluster CR0 meat from
# `.sem_meat_ml2()`, since `.sem_scores()` is single-level and casewise.
# `cons` (from `.sem_constraint_rows()`) and the bounds `lb`, `ub` enter as the
# active set at `theta`: the covariance is projected onto the directions that keep
# every active equality, active inequality (as an equality) and active bound,
# V = Z (Z' I Z)^-1 Z' with Z the null-space basis from `.sem_active_set()` (spec
# Q5). With nothing active Z spans everything and the plain inverse is used, so an
# unconstrained fit is unchanged. A pinned coordinate gets zero variance.
.sem_vcov <- function(theta, ram, smp, information = c("observed", "expected"), cons = NULL,
                      lb = rep(-Inf, ram$q), ub = rep(Inf, ram$q),
                      se_type = c("model", "sandwich", "firstorder", "mlm"), meat = NULL) {
  information <- match.arg(information)
  se_type <- match.arg(se_type)
  if (se_type == "mlm") {
    information <- "expected"
  }
  checkmate::assert_matrix(meat, mode = "numeric", nrows = ram$q, ncols = ram$q, null.ok = TRUE, .var.name = "meat")
  ctr <- .sem_center_map(ram, smp)
  # With a mean structure the information is built, inverted and checked in the centered coordinates (see
  # `.sem_center_map()`) and mapped back exactly: V = T V_phi T', since I = T^-T I_phi T^-1.
  info <- if (se_type == "firstorder") {
    .sem_info_firstorder(theta, ram, smp, ctr)
  } else if (information == "observed") {
    .sem_info_observed(theta, ram, smp, ctr)
  } else {
    .sem_info_expected(theta, ram, smp, ctr)
  }
  tmat <- if (is.null(ctr)) NULL else ctr$t
  act <- .sem_active_set(theta, ram, smp, lb, ub, if (is.null(cons)) .sem_no_cons(ram$q) else cons)
  if (se_type != "firstorder" && information == "observed" && any(act$active_row) &&
        (!is.null(cons$nl) || !is.null(cons$nli))) {
    gx <- .sem_eval(theta, ram, smp, TRUE)$g * act$u
    curvature <- .sem_lagrangian_hessian(matrix(0, ram$q, ram$q), gx, act, cons, theta) /
      outer(act$u, act$u) * smp$n / 2
    if (!is.null(tmat)) curvature <- crossprod(tmat, curvature %*% tmat)
    info <- info + curvature
  }
  pinned <- !all(act$free) || any(act$active_row)
  z <- if (pinned) act$z_theta else NULL
  meat <- if (!se_type %in% c("sandwich", "mlm")) {
    NULL
  } else if (is.null(meat)) {
    if (se_type == "mlm") stop("se_type = \"mlm\" needs its `meat` (.sem_mlm_meat())", call. = FALSE)
    scores <- .sem_scores(theta, ram, smp)
    # centered before they are squared: with a mean far from 0 the squares lose the digits that the centering needs
    crossprod(if (is.null(tmat)) scores else scores %*% tmat)
  } else if (is.null(tmat)) {
    meat
  } else {
    crossprod(tmat, meat %*% tmat)
  }
  vc <- if (is.null(z)) {
    bread <- .sem_checked_invert_info(info)
    if (!is.null(bread) && !is.null(meat)) bread <- bread %*% meat %*% bread
    if (is.null(bread) || is.null(tmat)) bread else tmat %*% bread %*% t(tmat)
  } else if (ncol(z) == 0L) {
    matrix(0, ram$q, ram$q)
  } else {
    # An orthonormal basis of the same subspace in the centered coordinates and in units of the standard errors. In
    # theta units a tangent along a path also moves its intercept by the mean, and parameters of different size mix;
    # both inflate the condition number of Z' I Z.
    pinned_rows <- rowSums(z != 0) == 0
    if (!is.null(tmat)) z <- z - ctr$c %*% z # the inverse of `I + C` is `I - C`, since C^2 = 0
    size <- 1 / sqrt(abs(diag(info)))
    size[!is.finite(size)] <- 1
    zc <- size * qr.Q(qr(z / size))[, seq_len(ncol(z)), drop = FALSE]
    z <- if (is.null(tmat)) zc else tmat %*% zc
    # a coordinate the active set pins has an exactly zero row; the round trip leaves roundoff there (a 1e-18 SE
    # and a z-statistic in `tidy()`), so restore the exact zero. Only structural zeros: a tiny nonzero share of a
    # free direction is real variance and stays.
    z[pinned_rows, ] <- 0
    bread <- .sem_checked_invert_info(crossprod(zc, info %*% zc))
    if (!is.null(bread) && !is.null(meat)) bread <- bread %*% crossprod(zc, meat %*% zc) %*% bread
    if (is.null(bread)) NULL else z %*% bread %*% t(z)
  }
  if (is.null(vc)) {
    warning("information matrix is singular; the model may not be identified", call. = FALSE)
    vc <- matrix(NA_real_, ram$q, ram$q)
  }
  if (all(is.finite(vc)) && any(diag(vc) < 0)) {
    stop(.sem_covariance_diagnostic("negative_variance", "covariance has a negative variance"))
  }
  dimnames(vc) <- list(ram$par_names, ram$par_names)
  (vc + t(vc)) / 2
}

# Singular information retains its warning and NA covariance; an invertible indefinite matrix is a diagnostic.
.sem_checked_invert_info <- function(info) {
  if (!all(is.finite(info))) return(NULL)
  scale <- abs(diag(info))
  zero <- scale == 0
  if (any(zero)) scale[zero] <- apply(abs(info[zero, , drop = FALSE]), 1L, max)
  if (any(scale == 0)) return(NULL)
  d <- 1 / sqrt(scale)
  scaled <- info * outer(d, d)
  if (rcond(scaled) <= .sem_info_singular_tol) return(NULL)
  if (any(eigen(scaled, symmetric = TRUE, only.values = TRUE)$values <= 0)) {
    stop(.sem_covariance_diagnostic("information_not_pd", "information matrix is not positive definite"))
  }
  .sem_invert_info(info)
}

# Inverse of an information matrix, or NULL when it is not finite or singular
# (Jacobi-scaled reciprocal condition number at or below `.sem_info_singular_tol`). The scaled matrix is the one
# inverted: with variables of very different units solve() calls the unscaled one singular.
.sem_invert_info <- function(info) {
  d <- if (all(is.finite(info))) 1 / sqrt(diag(info)) else NA_real_
  unit <- outer(d, d)
  if (all(is.finite(unit)) && rcond(info * unit) > .sem_info_singular_tol) {
    tryCatch(solve(info * unit) * unit, error = function(e) NULL)
  }
}

# Defined parameters (`:=`): value and delta-method standard error at the
# estimates. Each definition has its other definitions substituted, is evaluated
# at the labelled free parameters, and differentiated by central differences with
# step eps^(1/3) * max(|x|, 1), SE = sqrt(g' V g). `V` is the covariance of the
# estimates (projected when constraints are active). A definition that uses no
# parameter has zero SE.
.sem_defined <- function(constraints, theta, vcov) {
  d <- constraints[constraints$op == ":=", , drop = FALSE]
  out <- data.frame(name = d$lhs, expr = d$rhs, est = rep(NA_real_, nrow(d)), se = rep(NA_real_, nrow(d)),
                    stringsAsFactors = FALSE)
  if (!nrow(d)) {
    return(out)
  }
  defs <- .sem_defs(stats::setNames(d$rhs, d$lhs))
  for (i in seq_len(nrow(d))) {
    tree <- .sem_expr_subst(defs[[i]], defs)
    labels <- all.vars(tree)
    unknown <- setdiff(labels, names(theta))
    if (length(unknown)) {
      stop("defined parameter '", d$lhs[i], "' refers to '", unknown[1L], "', which is not a free parameter",
           call. = FALSE)
    }
    x <- theta[labels]
    out$est[i] <- .sem_expr_value(tree, x, d$rhs[i])
    if (!length(labels)) {
      out$se[i] <- 0
      next
    }
    g <- vapply(seq_along(labels), function(k) {
      h <- .Machine$double.eps^(1 / 3) * max(abs(x[[k]]), 1)
      up <- dn <- x
      up[[k]] <- x[[k]] + h
      dn[[k]] <- x[[k]] - h
      (.sem_expr_value(tree, up, d$rhs[i]) - .sem_expr_value(tree, dn, d$rhs[i])) / (2 * h)
    }, numeric(1))
    if (is.null(vcov)) next # validation-only pass (values and gradients), not an invented covariance
    v <- vcov[labels, labels, drop = FALSE]
    out$se[i] <- if (anyNA(v)) NA_real_ else sqrt(max(0, as.numeric(crossprod(g, v %*% g))))
  }
  out
}
