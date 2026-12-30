# Native SEM engine: the MLR estimator (ML estimates, robust standard errors, Yuan-Bentler scaled chi-square).
#
# Internal. `estimator = "MLR"` keeps the ML point estimates, and reports the Yuan-Bentler test that lavaan's
# `estimator = "MLR"` reports by default (`test = "yuan.bentler.mplus"`): the ML chi-square T divided by the scaling
# factor c = (tr(A1^-1 B1) - tr(E^-1 B0)) / df, where
#   * A1, B1 are the expected information and the cross product of the casewise scores of the saturated (unstructured)
#     mean and covariance model, per case, evaluated at the sample moments;
#   * E is the model information (observed or expected, as `information` asks) and B0 the cross product of the model's
#     casewise scores, per case, so tr(E^-1 B0) = sum(V_model * crossprod(scores)) with V_model the model-based
#     covariance of the estimates (projected on the active set, as every standard error of the engine is).
# With a fixed exogenous block the moments of those variables are not saturated parameters (lavaan drops them from
# A1 and B1); the same rows and columns are dropped here. The Satorra-Bentler (MLM) factor is a different number
# (`estimator = "MLM"`, below): it is tr(U Gamma) / df with the normal-theory weight W but the SAMPLE fourth-moment
# matrix Gamma (a normal-theory Gamma gives a factor of exactly 1), where this factor needs the casewise scores.

# The saturated trace tr(A1^-1 B1) for the observed data `x` (n x p). `has_mean` adds the mean block, `fixed` is the
# integer index of the fixed exogenous columns, whose mean and mutual covariances are dropped.
.sem_mlr_trace_h1 <- function(x, has_mean, fixed = integer()) {
  n <- nrow(x)
  p <- ncol(x)
  d <- sweep(x, 2L, colMeans(x))
  sigma <- crossprod(d) / n
  sigma_inv <- chol2inv(chol(sigma))
  z <- d %*% sigma_inv
  idx <- which(lower.tri(sigma, diag = TRUE), arr.ind = TRUE)
  # score of sigma_rc for r >= c: (Sigma^-1 d d' Sigma^-1 - Sigma^-1)_rc, halved on the diagonal
  s_cov <- vapply(seq_len(nrow(idx)), function(k) {
    r <- idx[k, 1L]
    cc <- idx[k, 2L]
    (z[, r] * z[, cc] - sigma_inv[r, cc]) * (if (r == cc) 0.5 else 1)
  }, numeric(n))
  # expected information of vech(Sigma): (1/2) D' (Sigma^-1 x Sigma^-1) D, entry by entry
  a_cov <- outer(seq_len(nrow(idx)), seq_len(nrow(idx)), Vectorize(function(k, l) {
    r <- idx[k, 1L]
    cc <- idx[k, 2L]
    u <- idx[l, 1L]
    v <- idx[l, 2L]
    f <- sigma_inv[r, u] * sigma_inv[cc, v] + sigma_inv[r, v] * sigma_inv[cc, u]
    0.5 * f * (if (u == v) 0.5 else 1) * (if (r == cc) 0.5 else 1) * 2
  }))
  scores <- s_cov
  a <- a_cov
  keep_cov <- !(idx[, 1L] %in% fixed & idx[, 2L] %in% fixed)
  if (has_mean) {
    scores <- cbind(z, s_cov)
    a <- rbind(cbind(sigma_inv, matrix(0, p, ncol(a_cov))), cbind(matrix(0, ncol(a_cov), p), a_cov))
    keep <- c(!(seq_len(p) %in% fixed), keep_cov)
  } else {
    keep <- keep_cov
  }
  b <- crossprod(scores) / n
  a <- a[keep, keep, drop = FALSE]
  # inverted on the scale of its diagonal, so that the units of the variables do not matter
  unit <- outer(1 / sqrt(diag(a)), 1 / sqrt(diag(a)))
  sum(solve(a * unit) * unit * b[keep, keep, drop = FALSE])
}

# The classed refusal of an MLR request this engine does not define (the reason is in the message).
.sem_mlr_abort <- function(msg, what) {
  rlang::abort(msg, class = c(paste0("medfit_error_mlr_", what), "medfit_error_mlr"), call = NULL)
}

# `estimator = "MLR"` entry guards, in order: the route (two-level, FIML), sampling weights, then the constraint
# shapes. The scaled statistic is defined and checked against lavaan for single-level complete-data fits with linear
# equality constraints; every other shape is refused rather than reported without an oracle.
.sem_mlr_guard <- function(model, weights, missing, cluster) {
  if (!is.null(cluster) || .sem_has_level_lines(model)) {
    .sem_mlr_abort(paste0("estimator = \"MLR\" is not defined for a two-level model (`cluster =` or `level:` blocks); ",
                          "the cluster-robust two-level sandwich has no scaled chi-square in the engine"), "twolevel")
  }
  if (identical(missing, "fiml")) {
    .sem_mlr_abort(paste0("estimator = \"MLR\" is not defined with missing = \"fiml\"; the scaled statistic is ",
                          "implemented for complete data (listwise deletion)"), "missing")
  }
  if (!is.null(weights)) {
    .sem_mlr_abort(paste0("estimator = \"MLR\" is not defined with `weights`; the sandwich standard errors are ",
                          "available with se_type = \"sandwich\", but the scaled chi-square is not implemented"),
                   "weights")
  }
  parsed <- tryCatch(.sem_parse(paste(model, collapse = "\n")), error = function(e) NULL)
  if (!is.null(parsed) && nrow(parsed$constraints) &&
        (any(parsed$constraints$op %in% c("<", ">")) || .sem_has_nonlinear_constraint(parsed$constraints))) {
    .sem_mlr_abort(paste0("estimator = \"MLR\" is not defined with inequality or nonlinear constraints; ",
                          "only linear equality constraints are supported (equal labels or `==`)"), "constraints")
  }
  invisible()
}

# The MLR record of a fitted SEMFit: the Yuan-Bentler scaled chi-square, its scaling factor and p-value, stored in
# `@diagnostics$mlr` (read by `glance()`), plus `@diagnostics$estimator`. `refit_model` is the fit's model-based
# counterpart (same data, settings and estimates, `se_type = "model"`) that supplies V_model; it is the fit itself
# when that already is the model-based one. The statistic is NA with the model-test note when a product term makes
# the global test invalid, as `glance()` does for the plain chi-square.
.sem_mlr_record <- function(fit, model_fit) {
  if (length(fit@diagnostics$active_bounds)) {
    bound_msg <- paste0("estimator = \"MLR\" is not defined when an estimate sits on a bound (%s); the scaled ",
                        "statistic would need the bound's projected information, which has no lavaan oracle")
    .sem_mlr_abort(sprintf(bound_msg, paste(fit@diagnostics$active_bounds, collapse = ", ")), "bounds")
  }
  df <- fit@df
  chisq <- .sem_chisq(fit)
  na <- list(test = "yuan.bentler.mplus", chisq = chisq, chisq_scaled = NA_real_, scaling_factor = NA_real_,
             p_value_scaled = NA_real_, trace_h1 = NA_real_, trace_h0 = NA_real_)
  mlr <- na
  if (is.null(.sem_modeltest_reason(fit)) && df > 0) {
    ram <- fit@internals$ram
    smp <- .sem_sample(fit@data[, ram$obs, drop = FALSE], ram)
    fixed <- match(fit@internals$fixed_x, ram$obs)
    fixed <- fixed[!is.na(fixed)]
    h1 <- .sem_mlr_trace_h1(smp$x, isTRUE(ram$has_mean), fixed)
    # a partial `fixed_x` subset: the covariances of the fixed and the free exogenous variables are estimated nuisance
    # quantities, one extra parameter each (R/sem-fixedx-nuisance.R); `aug` is NULL otherwise and h0 is as before
    aug <- .sem_nuisance_prepare(fit, smp, "MLR")
    if (!is.null(aug$unsupported)) {
      mlr$unsupported <- aug$unsupported
      .sem_mlr_warn_fixed_x(aug$unsupported)
    } else {
      h0 <- if (is.null(aug)) {
        sum(model_fit@vcov * crossprod(.sem_scores(fit@theta, ram, smp)))
      } else {
        sum(.sem_nuisance_vcov(aug, smp, model_fit@information) * crossprod(.sem_scores(aug$theta, aug$ram, smp)))
      }
      sfac <- (h1 - h0) / df
      reason <- .sem_mlfamily_degenerate(h1 - h0, NULL, h1, df)
      mlr$trace_h1 <- h1
      mlr$trace_h0 <- h0
      if (!is.null(reason)) {
        mlr$degenerate <- reason
        .sem_mlfamily_warn_degenerate("MLR", reason, h1 - h0, NULL, h1, df)
      } else {
        mlr$scaling_factor <- sfac
        mlr$chisq_scaled <- chisq / sfac
        mlr$p_value_scaled <- stats::pchisq(mlr$chisq_scaled, df = df, lower.tail = FALSE)
      }
    }
  } else if (is.null(.sem_modeltest_reason(fit)) && df == 0) {
    mlr$chisq_scaled <- chisq
  }
  dg <- fit@diagnostics
  dg$estimator <- "MLR"
  dg$mlr <- mlr
  fit@diagnostics <- dg
  fit
}

# The MLF estimator (ML estimates, first-order information standard errors, ordinary chi-square).
#
# Internal. `estimator = "MLF"` is lavaan's `se = "standard"` with `information = "first.order"`: the estimates, the
# chi-square, df, p-value, logLik, AIC and BIC are those of `estimator = "ML"` (bit for bit), and the covariance of the
# estimates is the inverse of the cross product of the casewise model scores (`.sem_info_firstorder()`, projected on
# the active set as every covariance of the engine is). The fit runs with `se_type = "firstorder"`, so the table, the
# defined parameters and `vcov()` all use it. An explicit `information` is refused (MLF implies first-order
# information), and so is `se_type = "sandwich"` (the sandwich is the MLR error structure; `se_type = "model"` is the
# default spelling of the estimator's own standard errors). The shapes MLR refuses are refused for the same reason:
# there is no lavaan oracle for them in the engine.

# The classed refusal of an MLF request this engine does not define (the reason is in the message).
.sem_mlf_abort <- function(msg, what) {
  rlang::abort(msg, class = c(paste0("medfit_error_mlf_", what), "medfit_error_mlf"), call = NULL)
}

# `estimator = "MLF"` entry guards, in order: the route (two-level, FIML), sampling weights, the constraint shapes,
# then the two settings MLF fixes itself (`information` and `se_type`). `info_unset` and `se_unset` are TRUE when the
# caller did not pass the argument.
.sem_mlf_guard <- function(model, weights, missing, cluster, info_unset, se_type, se_unset) {
  if (!is.null(cluster) || .sem_has_level_lines(model)) {
    .sem_mlf_abort(paste0("estimator = \"MLF\" is not defined for a two-level model (`cluster =` or `level:` blocks); ",
                          "the first-order information of the two-level likelihood is not implemented"), "twolevel")
  }
  if (identical(missing, "fiml")) {
    .sem_mlf_abort(paste0("estimator = \"MLF\" is not defined with missing = \"fiml\"; the first-order information is ",
                          "implemented for complete data (listwise deletion)"), "missing")
  }
  if (!is.null(weights)) {
    .sem_mlf_abort(paste0("estimator = \"MLF\" is not defined with `weights`; the first-order information of the ",
                          "weighted pseudo likelihood has no lavaan oracle in the engine"), "weights")
  }
  parsed <- tryCatch(.sem_parse(paste(model, collapse = "\n")), error = function(e) NULL)
  if (!is.null(parsed) && nrow(parsed$constraints) &&
        (any(parsed$constraints$op %in% c("<", ">")) || .sem_has_nonlinear_constraint(parsed$constraints))) {
    .sem_mlf_abort(paste0("estimator = \"MLF\" is not defined with inequality or nonlinear constraints; ",
                          "only linear equality constraints are supported (equal labels or `==`)"), "constraints")
  }
  if (!info_unset) {
    .sem_mlf_abort(paste0("estimator = \"MLF\" uses the first-order information (the cross product of the casewise ",
                          "scores) for its standard errors; leave `information` unset"), "information")
  }
  if (!se_unset && !identical(se_type, "model")) {
    .sem_mlf_abort(paste0("estimator = \"MLF\" has its own standard errors (first-order information); ",
                          "se_type = \"", se_type, "\" is not defined with it (leave `se_type` unset)"), "se_type")
  }
  invisible()
}

# The MLF record of a fitted SEMFit: `@diagnostics$estimator`. An estimate on a bound is refused, as for MLR: the
# covariance would be the projected first-order information, which has no lavaan oracle.
.sem_mlf_record <- function(fit) {
  if (length(fit@diagnostics$active_bounds)) {
    bound_msg <- paste0("estimator = \"MLF\" is not defined when an estimate sits on a bound (%s); the first-order ",
                        "covariance would need the bound's projected information, which has no lavaan oracle")
    .sem_mlf_abort(sprintf(bound_msg, paste(fit@diagnostics$active_bounds, collapse = ", ")), "bounds")
  }
  dg <- fit@diagnostics
  dg$estimator <- "MLF"
  fit@diagnostics <- dg
  fit
}

# The MLM estimator (ML estimates, Satorra-Bentler robust standard errors and scaled chi-square).
#
# Internal. `estimator = "MLM"` is lavaan's `se = "robust.sem"` with `test = "satorra.bentler"` and the expected
# information: the estimates, the chi-square, df, p-value, logLik, AIC and BIC are those of `estimator = "ML"` (bit for
# bit). With g_i = (y_i, vech((y_i - ybar)(y_i - ybar)')) the moment vector of case i,
#   * W is the normal-theory weight, blockdiag(Sigma^-1, (1/2) Dup'(Sigma^-1 x Sigma^-1) Dup) at the estimates, so the
#     expected information is n D'WD with D the exact Jacobian of (mu, vech Sigma) in the free parameters;
#   * Gamma is the SAMPLE covariance of g_i (divisor n), not a normal-theory matrix (that would give a factor of 1);
#   * the standard errors are V = (D'WD)^-1 D'W Gamma W D (D'WD)^-1 / n, and the scaled statistic is T / c with
#     c = tr(U Gamma) / df, U = W - W D (D'WD)^-1 D'W.
# With a fixed exogenous block (`fixed_x`) the moments of those variables are not parameters. Their means and mutual
# covariances are left out of W, D and Gamma, and Gamma itself changes to the fixed-regressor form (lavaan's
# `fixed.x = TRUE`): the casewise vector is g(y_i) - g(yhat_i), yhat_i the OLS fit of the other variables on (1, x), so
# the variation that comes from x is removed. Dropping rows of the plain Gamma instead is wrong (it moves the trace by
# 0.08 to 0.36). Under linear equality constraints the bread is the projected inverse Z (Z'(D'WD)Z)^-1 Z' of the
# engine's other covariances, which `.sem_vcov()` forms; the meat below is in theta units. The fit runs with the
# internal `se_type = "mlm"` and `information = "expected"`, so the table, the defined parameters and `vcov()` use it.
# Size: Gamma is m x m with m = p + p (p + 1) / 2 moments (m = 135 for 15 variables, 495 for 30); it is built from an
# n x m matrix and W from two m x m index products, with no Kronecker product.

# The vech index (lower triangle, column-major) of a p x p matrix, as the (row, column) pairs the engine uses.
.sem_vech_index <- function(p) which(lower.tri(diag(p), diag = TRUE), arr.ind = TRUE)

# The sample fourth-moment matrix Gamma of the casewise moment vector, divisor n, in the order (means, vech
# covariances); `fixed` is the integer index of the fixed exogenous columns (the fixed-regressor form above).
.sem_mlm_gamma <- function(x, fixed = integer()) {
  idx <- .sem_vech_index(ncol(x))
  g_of <- function(v) {
    d <- sweep(v, 2L, colMeans(v))
    cbind(v, d[, idx[, 1L], drop = FALSE] * d[, idx[, 2L], drop = FALSE])
  }
  g <- g_of(x)
  if (length(fixed)) {
    yhat <- x
    yhat[, -fixed] <- stats::lm.fit(cbind(1, x[, fixed, drop = FALSE]), x[, -fixed, drop = FALSE])$fitted.values
    g <- g - g_of(yhat)
  }
  crossprod(sweep(g, 2L, colMeans(g))) / nrow(x)
}

# The normal-theory weight of the moment vector (means, vech covariances) at the implied covariance `sigma`, as one
# matrix. Entry ((r,c), (u,v)) of the covariance block is (S[r,u] S[c,v] + S[r,v] S[c,u]) with S = Sigma^-1, halved for
# a diagonal element of either index: (1/2) Dup'(S x S) Dup without forming the Kronecker product.
.sem_mlm_weight <- function(sigma, has_mean) {
  s <- chol2inv(chol(sigma))
  idx <- .sem_vech_index(nrow(sigma))
  r <- idx[, 1L]
  cc <- idx[, 2L]
  half <- ifelse(r == cc, 0.5, 1)
  w_cov <- (s[r, r, drop = FALSE] * s[cc, cc, drop = FALSE] + s[r, cc, drop = FALSE] * s[cc, r, drop = FALSE]) *
    outer(half, half)
  if (!has_mean) return(w_cov)
  m <- nrow(sigma)
  out <- matrix(0, m + nrow(w_cov), m + nrow(w_cov))
  out[seq_len(m), seq_len(m)] <- s
  out[-seq_len(m), -seq_len(m)] <- w_cov
  out
}

# The pieces of the MLM computation at `theta`: the weight W, the Jacobian D (theta units) and Gamma, each restricted
# to the moments that are parameters (the means and the covariances that are not both fixed-x), the sample size and
# the number of kept moments.
.sem_mlm_parts <- function(theta, ram, smp, fixed = integer()) {
  p <- smp$p
  has_mean <- isTRUE(ram$has_mean)
  idx <- .sem_vech_index(p)
  keep_cov <- !(idx[, 1L] %in% fixed & idx[, 2L] %in% fixed)
  keep <- if (has_mean) c(!(seq_len(p) %in% fixed), keep_cov) else keep_cov
  dsig <- vapply(.sem_dsigma(theta, ram), function(d) d[idx], numeric(nrow(idx)))
  # Each derivative is one column even when vapply simplifies a single moment to a vector.
  if (p == 1L) dim(dsig) <- c(1L, length(dsig))
  jac <- if (has_mean) rbind(.sem_dmu(theta, ram), dsig) else dsig
  gam <- .sem_mlm_gamma(smp$x, fixed)
  if (!has_mean) gam <- gam[-seq_len(p), -seq_len(p), drop = FALSE]
  list(w = .sem_mlm_weight(.sem_implied(ram, theta), has_mean)[keep, keep, drop = FALSE],
       d = jac[keep, , drop = FALSE], gamma = gam[keep, keep, drop = FALSE], n = smp$n)
}

# The Satorra-Bentler pieces and the model-based covariance for a record: the plain ones, or, when `fixed_x` fixes a
# subset and the fit has nuisance covariances, those of the augmented model (`.sem_nuisance_prepare()` refuses a fit
# where that is not defined).
.sem_mlfamily_parts <- function(fit, model_fit, smp, estimator, fixed) {
  aug <- .sem_nuisance_prepare(fit, smp, estimator)
  if (is.null(aug)) {
    return(list(pt = .sem_mlm_parts(fit@theta, fit@internals$ram, smp, fixed), v = model_fit@vcov))
  }
  list(pt = .sem_mlm_parts(aug$theta, aug$ram, smp, fixed), v = .sem_nuisance_vcov(aug, smp, "expected"))
}

# The MLM meat n D'W Gamma W D (q x q, theta units), the analog of the cross product of the casewise scores that the
# sandwich uses; the covariance is bread %*% meat %*% bread with the expected-information bread.
.sem_mlm_meat <- function(theta, ram, smp, fixed = integer()) {
  meat <- .sem_mlm_meat_of(.sem_mlm_parts(theta, ram, smp, fixed))
  dimnames(meat) <- list(ram$par_names, ram$par_names)
  (meat + t(meat)) / 2
}

.sem_mlm_meat_of <- function(pt) {
  wd <- pt$w %*% pt$d
  pt$n * crossprod(wd, pt$gamma %*% wd)
}

# The classed refusal of an MLM request this engine does not define (the reason is in the message).
.sem_mlm_abort <- function(msg, what) {
  rlang::abort(msg, class = c(paste0("medfit_error_mlm_", what), "medfit_error_mlm"), call = NULL)
}

# `estimator = "MLM"` entry guards, in order: the route (two-level, FIML), sampling weights, the constraint shapes,
# then the two settings MLM fixes itself (`information` and `se_type`). `info_unset` and `se_unset` are TRUE when the
# caller did not pass the argument. The same shapes as MLR and MLF are refused for the same reason: no lavaan oracle.
.sem_mlm_guard <- function(model, weights, missing, cluster, info_unset, se_type, se_unset) {
  if (!is.null(cluster) || .sem_has_level_lines(model)) {
    .sem_mlm_abort(paste0("estimator = \"MLM\" is not defined for a two-level model (`cluster =` or `level:` blocks); ",
                          "the Satorra-Bentler statistic of the two-level likelihood is not implemented"), "twolevel")
  }
  if (identical(missing, "fiml")) {
    .sem_mlm_abort(paste0("estimator = \"MLM\" is not defined with missing = \"fiml\"; the Satorra-Bentler statistic ",
                          "is implemented for complete data (listwise deletion)"), "missing")
  }
  if (!is.null(weights)) {
    .sem_mlm_abort(paste0("estimator = \"MLM\" is not defined with `weights`; the fourth-moment matrix of the ",
                          "weighted pseudo likelihood has no lavaan oracle in the engine"), "weights")
  }
  parsed <- tryCatch(.sem_parse(paste(model, collapse = "\n")), error = function(e) NULL)
  if (!is.null(parsed) && nrow(parsed$constraints) &&
        (any(parsed$constraints$op %in% c("<", ">")) || .sem_has_nonlinear_constraint(parsed$constraints))) {
    .sem_mlm_abort(paste0("estimator = \"MLM\" is not defined with inequality or nonlinear constraints; ",
                          "only linear equality constraints are supported (equal labels or `==`)"), "constraints")
  }
  if (!info_unset) {
    .sem_mlm_abort(paste0("estimator = \"MLM\" uses the expected information for its standard errors and its ",
                          "statistic; leave `information` unset"), "information")
  }
  if (!se_unset && !identical(se_type, "model")) {
    .sem_mlm_abort(paste0("estimator = \"MLM\" has its own robust standard errors (Satorra-Bentler); se_type = \"",
                          se_type, "\" is not defined with it (leave `se_type` unset; estimator = \"MLR\" gives ",
                          "the sandwich standard errors with the observed information)"), "se_type")
  }
  invisible()
}

# A `fixed_x` set that is a proper, non-empty subset of the exogenous observed variables: the engine fixes the moments
# of the chosen variables at the sample values and counts them out of df. The covariances between a fixed variable and a
# free one that the engine adds are estimated nuisance quantities, and the scaled statistic accounts for that (one extra
# Jacobian column each, `R/sem-fixedx-nuisance.R`) for observed-variable recursive models. MLM, MLMV and MLMVS refuse
# every other shape (a latent variable, a nonrecursive model) before any fit: the augmented statistic is not shown
# there. (The numeric condition for the nuisance quantities, checked after the fit, is in `.sem_nuisance_prepare()`.)
# `fixed_x = TRUE`, `FALSE` and a vector naming every exogenous variable are unaffected. The unset default resolves to a
# subset when the model writes a statement on some, but not all, of the exogenous variables (it leaves those free and
# fixes the rest); a statement on the only exogenous variable or on every one leaves none fixed, so it runs.
# `tab` is the completed parameter table and `fixed_set` the resolved fixed variables (`attr(tab, "fixed_x")`).
.sem_mlm_check_fixed_x <- function(tab, fixed_set, se_type) {
  if (!se_type %in% c("mlm", "mlmv", "mlmvs")) {
    return(invisible())
  }
  free <- setdiff(.sem_roles(tab)$ov_x, fixed_set)
  # a path fixed at 0 is not an edge (the post-fit check, `.sem_ram_recursive_observed()`, reads nonzero entries only)
  zero_path <- if ("fixed" %in% names(tab)) tab$fixed %in% 0 else FALSE
  paths <- tab[tab$op == "~" & !zero_path, , drop = FALSE]
  recursive_observed <- !any(tab$op == "=~") && .sem_acyclic(paths$rhs, paths$lhs)
  if (length(fixed_set) && length(free) && !recursive_observed) {
    abort <- if (identical(se_type, "mlmvs")) {
      .sem_mlmvs_abort
    } else if (identical(se_type, "mlmv")) {
      .sem_mlmv_abort
    } else {
      .sem_mlm_abort
    }
    # a statement the user wrote on a free variable (`x ~ 1`, `x ~~ z`) makes `fixed_x = TRUE` and a full vector fail
    # too ("the model has a statement on them"), so then only FALSE, ML or MLR work
    on_free <- (tab$op == "~~" & (tab$lhs %in% free | tab$rhs %in% free)) | (tab$op == "~1" & tab$lhs %in% free)
    stated <- tab$user %in% TRUE & on_free
    advice <- if (any(stated)) {
      named <- intersect(free, c(tab$lhs[stated], tab$rhs[stated]))
      paste0("The model writes a statement on ", paste(named, collapse = ", "),
             ", so `fixed_x = TRUE` and a vector naming every exogenous variable are refused too: use ",
             "`fixed_x = FALSE`, or `estimator = \"ML\"` or `estimator = \"MLR\"`")
    } else {
      paste0("Use `fixed_x = TRUE`, `fixed_x = FALSE` or a vector naming every exogenous variable, or ",
             "`estimator = \"ML\"`",
             if (any(grepl(":", free, fixed = TRUE))) {
               ". A product column is an exogenous variable too, so a full vector names it as well"
             })
    }
    abort(paste0(
      "estimator = \"", toupper(se_type), "\" is not defined when `fixed_x` fixes only some of the exogenous ",
      "observed variables (", paste(fixed_set, collapse = ", "), " fixed, ", paste(free, collapse = ", "),
      " free): its scaled statistic is defined for a partial subset only in an observed-variable recursive model (",
      "a latent variable or a nonrecursive path is present). ", advice
    ), "fixed_x")
  }
  invisible()
}

# The numerically degenerate scaled statistic, shared by the MLM, MLMV and MLMVS records. The scaling uses t1 = tr(U
# Gamma) and, for MLMV and MLMVS, t2 = tr((U Gamma)^2), with U Gamma = (W - W D P D' W) Gamma. When the model
# restricts only moments whose sampling variance is zero (the variance of a balanced binary predictor: its centered
# squared deviations are constant), Gamma has no variance in the directions U keeps and t1 is zero in exact
# arithmetic. The computed value is roundoff of either sign (about 1e-16 of the scale in the cases that motivated
# this, the review of PR #625, finding 1), and the statistic T / (t1 / df), its p-value and the shift are then made
# of that roundoff (1e15 of either sign, a p-value of 0 or 1, a scaled df of 0.3 to 2.2 at df = 1). lavaan returns
# NA, a very large value or an error there (versions and seeds differ); this returns NA and says which check fired.
# Five checks, each with its own reason (the `reason` string the warning reports):
#   "nonfinite"    t1 or tr(W Gamma) is not finite (or tr(W Gamma) is not positive).
#   "trace_ratio"  t1 <= 1e-10 * tr(W Gamma).
#   "second_trace" t2 is not finite or not positive (MLMV, MLMVS).
#   "df_excess"    t1^2 / t2 > df * (1 + 1e-8) (MLMV, MLMVS).
#   "df_low"       t1^2 / t2 < 1 - 1e-8 (MLMV, MLMVS).
# Scale and tolerance: the reference scale is tr(W Gamma), the trace of the unprojected product (positive; 4 to 50 in
# the fits checked). t1 is a sum of m diagonal entries, each with a rounding error of about eps times the entries of
# W Gamma, so its error is about m * eps * tr(W Gamma): 1e-13 of the scale for m = 500. A genuine small variance was
# never below 2e-5 of the scale in the fits checked (a 99 / 101 split of a binary predictor, n = 200; ordinary models
# 0.015 to 0.31), and the degenerate fits sit at 1e-16. The line is 1e-10 times the scale: three orders above the
# worst roundoff, five below the smallest genuine value. The test is on t1, which is the trace of the symmetric PSD
# matrix Gamma^(1/2) U Gamma^(1/2) (same eigenvalues as U Gamma), so it does not depend on symmetrizing, and clipping
# roundoff-negative eigenvalues can only move a negative t1 to 0, which is degenerate already.
# The df checks: U Gamma has at most df nonzero eigenvalues (U has rank df), all nonnegative, and a positive trace. For
# k nonzero eigenvalues Cauchy-Schwarz gives t1^2 <= k * t2 <= df * t2, and (sum of lambda)^2 >= sum of lambda^2 gives
# t2 <= t1^2, so the effective df t1^2 / t2 lies in [1, df]. Above df, the MLMV shift b = df - sqrt(df / t2) * t1 =
# df * (1 - sqrt(t1^2 / (df * t2))) is below zero. Below 1 (reachable only through roundoff or a t2 that is too large)
# the matrix has no valid spectrum at all, and the shift is positive (Codex review of PR #625, major: t1 = 1,
# t2 = 5 at df = 2 was accepted). Either way the matrix is not numerically what the formula
# needs. Measured on 1,512 ordinary fits (MLM, MLMV, MLMVS; seven models, fixed_x TRUE/FALSE, four error laws, n = 40
# to 600, variable scales spread by 100) the trace ratio is 0.011 to 0.32 and the worst excess t1^2 / (df * t2) - 1 is
# 2.9e-14 (at df = 1, where it is zero in exact arithmetic), 3.4e5 times under the tolerance 1e-8. The lower side, on
# 480 further ordinary MLMV and MLMVS fits (six models, df 1 to 3, the same factors; 288 at df = 1): the smallest
# t1^2 / t2 - 1 is -3.5e-14 at df = 1 (0.54 at df 2, 0.92 at df 3, far from the line), 2.9e5 times under the same
# tolerance, so the lower line reuses 1e-8. Near the degenerate range the excess is of either sign and about
# 1e-16 / ratio times a factor of 0.4 to 4 (measured on a jittered balanced binary predictor, df = 1, variable scale 1
# and 100, 72 fits at ratios 1e-13 to 1e-6; it is 1 / ratio, not 1 / ratio^2: 1e-8 at a ratio of 1e-8, 1e-6 at 1e-10,
# 1e-4 at 1e-12). With the two checks together a fit is suppressed when |excess| > 1e-8: every fit at ratios 1.1e-10
# to 3.3e-9 (both scales), some at 1.1e-8 to 1.3e-8, none from 1e-7; before the lower check only the positive sign
# fired, so a fit at 1.3e-10 to 1.1e-8 was reported or suppressed by the sign of the roundoff. The relative
# error of the scaling factor (and so of the scaled statistic) is of the same size, 1e-16 / ratio: at most 3.4e-9 in the
# usable fits above (1e-9 from a ratio of 1e-7). df = 0 never reaches this (the records handle it first).
.sem_mlfamily_zero_tol <- 1e-10
.sem_mlfamily_df_tol <- 1e-8

# NULL when the scaling is usable, else the reason it is degenerate (see above). `t2` is NULL for MLM, which uses t1
# only; `scale` is tr(W Gamma).
.sem_mlfamily_degenerate <- function(t1, t2, scale, df) {
  if (!is.finite(t1) || !is.finite(scale) || scale <= 0) {
    return("nonfinite")
  }
  if (t1 <= .sem_mlfamily_zero_tol * scale) {
    return("trace_ratio")
  }
  if (is.null(t2)) {
    return(NULL)
  }
  if (!is.finite(t2) || t2 <= 0) {
    return("second_trace")
  }
  if (t1^2 / (t2 * df) - 1 > .sem_mlfamily_df_tol) {
    return("df_excess")
  }
  if (1 - t1^2 / t2 > .sem_mlfamily_df_tol) {
    return("df_low")
  }
  NULL
}

# The one classed warning of a degenerate scaled statistic: `medfit_warning_mlfamily_degenerate` (also
# `medfit_warning_mlfamily`). It names the check that fired. The result keeps the plain test, the estimates and the
# standard errors.
.sem_mlfamily_warn_degenerate <- function(estimator, reason, t1, t2, scale, df) {
  fmt <- function(x) format(x, digits = 3)
  why <- switch(
    reason,
    nonfinite = paste0("a trace of the scaling is not finite (tr(U Gamma) = ", fmt(t1), ", tr(W Gamma) = ", fmt(scale),
                       "), as when the information matrix is singular"),
    trace_ratio = paste0("tr(U Gamma) = ", fmt(t1), " is at or below ", fmt(.sem_mlfamily_zero_tol),
                         " times tr(W Gamma) = ", fmt(scale), " (the cutoff, the roundoff level), where it cannot be ",
                         "told from rounding error ",
                         "or is too small to scale reliably; this happens when the fourth-moment variance of the ",
                         "restricted moments is numerically zero, as when the restriction is on the variance of a ",
                         "balanced binary predictor"),
    second_trace = paste0("the second trace tr((U Gamma)^2) = ", fmt(t2), " is not finite or not positive (tr(U ",
                          "Gamma) = ", fmt(t1), ")"),
    df_excess = paste0("the effective df tr(U Gamma)^2 / tr((U Gamma)^2) = ", fmt(t1^2 / t2), " exceeds df = ", df,
                       " beyond rounding, which would make the shift negative"),
    df_low = paste0("the effective df tr(U Gamma)^2 / tr((U Gamma)^2) = ", fmt(t1^2 / t2), " is below 1 beyond ",
                    "rounding, which is not possible for nonnegative eigenvalues with a positive trace")
  )
  if (identical(estimator, "MLR")) {
    # the Yuan-Bentler factor is (tr(A1^-1 B1) - tr(E^-1 B0)) / df: the same two checks (t2 is NULL) on its numerator
    why <- gsub("tr(W Gamma)", "tr(A1^-1 B1)", gsub("tr(U Gamma)", "tr(A1^-1 B1) - tr(E^-1 B0)", why, fixed = TRUE),
                fixed = TRUE)
  }
  rlang::warn(
    paste0("estimator = \"", estimator, "\": the scaled statistic is not defined for this fit and is reported as NA ",
           "(chisq_scaled, scaling_factor, p_value_scaled", if (estimator == "MLMV") ", shift_parameter",
           if (estimator == "MLMVS") ", df_scaled", "). Check that fired: ", why, ". The plain chi-square, ",
           "the estimates and the standard errors are unchanged."),
    class = c("medfit_warning_mlfamily_degenerate", "medfit_warning_mlfamily")
  )
}

# The MLM record of a fitted SEMFit: the Satorra-Bentler scaled chi-square, its scaling factor and p-value, stored in
# `@diagnostics$mlm` (read by `glance()`), plus `@diagnostics$estimator`. `model_fit` is the fit's model-based
# counterpart (same data, settings and estimates, `se_type = "model"`, expected information) that supplies V_model =
# (D'WD)^-1 / n, projected on the active set: tr(U Gamma) = tr(W Gamma) - tr(V_model * meat). An estimate on a bound
# is refused, as for MLR. The statistic is NA with the model-test note when a product term makes the global test
# invalid, as `glance()` does for the plain chi-square.
.sem_mlm_record <- function(fit, model_fit) {
  if (length(fit@diagnostics$active_bounds)) {
    bound_msg <- paste0("estimator = \"MLM\" is not defined when an estimate sits on a bound (%s); the scaled ",
                        "statistic would need the bound's projected information, which has no lavaan oracle")
    .sem_mlm_abort(sprintf(bound_msg, paste(fit@diagnostics$active_bounds, collapse = ", ")), "bounds")
  }
  df <- fit@df
  chisq <- .sem_chisq(fit)
  mlm <- list(test = "satorra.bentler", chisq = chisq, chisq_scaled = NA_real_, scaling_factor = NA_real_,
              p_value_scaled = NA_real_, trace_ug = NA_real_)
  if (is.null(.sem_modeltest_reason(fit)) && df > 0) {
    ram <- fit@internals$ram
    smp <- .sem_sample(fit@data[, ram$obs, drop = FALSE], ram)
    fixed <- match(fit@internals$fixed_x, ram$obs)
    fixed <- fixed[!is.na(fixed)]
    parts <- .sem_mlfamily_parts(fit, model_fit, smp, "MLM", fixed)
    pt <- parts$pt
    v_model <- parts$v
    trace_ug <- sum(pt$w * pt$gamma) - sum(v_model * .sem_mlm_meat_of(pt))
    mlm$trace_ug <- trace_ug
    trace_wg <- sum(pt$w * pt$gamma)
    reason <- .sem_mlfamily_degenerate(trace_ug, NULL, trace_wg, df)
    if (!is.null(reason)) {
      mlm$degenerate <- reason
      .sem_mlfamily_warn_degenerate("MLM", reason, trace_ug, NULL, trace_wg, df)
    } else {
      mlm$scaling_factor <- trace_ug / df
      mlm$chisq_scaled <- chisq / mlm$scaling_factor
      mlm$p_value_scaled <- stats::pchisq(mlm$chisq_scaled, df = df, lower.tail = FALSE)
    }
  } else if (is.null(.sem_modeltest_reason(fit)) && df == 0) {
    mlm$chisq_scaled <- chisq
  }
  dg <- fit@diagnostics
  dg$estimator <- "MLM"
  dg$mlm <- mlm
  fit@diagnostics <- dg
  fit
}

# The MLMV estimator (ML estimates, the MLM standard errors, the scaled-and-shifted chi-square).
#
# Internal. `estimator = "MLMV"` is lavaan's `se = "robust.sem"` with `test = "scaled.shifted"` and the expected
# information: the estimates, the chi-square, df, p-value, logLik, AIC, BIC and the standard errors are those of
# `estimator = "MLM"` (the fit runs with the internal `se_type = "mlmv"`, which `.sem_fit_pipeline()` hands to
# `.sem_vcov()` as "mlm"). Only the statistic differs. With U Gamma as in the MLM section (U = W - W D P D'W, P the
# projected inverse of D'WD),
#   a = sqrt(df / tr((U Gamma)^2)),  b = df - a tr(U Gamma),  statistic a T + b on df degrees of freedom,
# and lavaan reports `scaling.factor` = 1 / a and `shift.parameter` = b (`glance()`: `scaling_factor`,
# `shift_parameter`). tr((U Gamma)^2) is the sum of the squared eigenvalues of U Gamma, formed here as the elementwise
# product of U Gamma with its transpose; the matrix is m x m with m the number of kept moments (see the MLM section for
# the size). The refusals are those of MLM, in the family `medfit_error_mlmv_*` (each also `medfit_error_mlmv`).

# The classed refusal of an MLMV request this engine does not define (the reason is in the message).
.sem_mlmv_abort <- function(msg, what) {
  rlang::abort(msg, class = c(paste0("medfit_error_mlmv_", what), "medfit_error_mlmv"), call = NULL)
}

# `estimator = "MLMV"` entry guards, in the order and for the reasons of `.sem_mlm_guard()`. Returns the information
# MLMV runs on, "expected" (lavaan's), which `fit_sem()` sets.
.sem_mlmv_guard <- function(model, weights, missing, cluster, info_unset, se_type, se_unset) {
  if (!is.null(cluster) || .sem_has_level_lines(model)) {
    .sem_mlmv_abort(paste0("estimator = \"MLMV\" is not defined for a two-level model (`cluster =` or `level:` ",
                           "blocks); the scaled-and-shifted statistic of the two-level likelihood is not implemented"),
                    "twolevel")
  }
  if (identical(missing, "fiml")) {
    .sem_mlmv_abort(paste0("estimator = \"MLMV\" is not defined with missing = \"fiml\"; the scaled-and-shifted ",
                           "statistic is implemented for complete data (listwise deletion)"), "missing")
  }
  if (!is.null(weights)) {
    .sem_mlmv_abort(paste0("estimator = \"MLMV\" is not defined with `weights`; the fourth-moment matrix of the ",
                           "weighted pseudo likelihood has no lavaan oracle in the engine"), "weights")
  }
  parsed <- tryCatch(.sem_parse(paste(model, collapse = "\n")), error = function(e) NULL)
  if (!is.null(parsed) && nrow(parsed$constraints) &&
        (any(parsed$constraints$op %in% c("<", ">")) || .sem_has_nonlinear_constraint(parsed$constraints))) {
    .sem_mlmv_abort(paste0("estimator = \"MLMV\" is not defined with inequality or nonlinear constraints; ",
                           "only linear equality constraints are supported (equal labels or `==`)"), "constraints")
  }
  if (!info_unset) {
    .sem_mlmv_abort(paste0("estimator = \"MLMV\" uses the expected information for its standard errors and its ",
                           "statistic; leave `information` unset"), "information")
  }
  if (!se_unset && !identical(se_type, "model")) {
    .sem_mlmv_abort(paste0("estimator = \"MLMV\" has its own robust standard errors (Satorra-Bentler); se_type = \"",
                           se_type, "\" is not defined with it (leave `se_type` unset; estimator = \"MLR\" gives ",
                           "the sandwich standard errors with the observed information)"), "se_type")
  }
  "expected"
}

# The MLMV record of a fitted SEMFit: the scaled-and-shifted chi-square, its scaling factor (1 / a), shift (b) and
# p-value, stored in `@diagnostics$mlmv` (read by `glance()`), plus `@diagnostics$estimator`. `model_fit` is as for
# `.sem_mlm_record()`: its covariance is n^-1 P. An estimate on a bound is refused, and the statistic is NA when a
# product term makes the global test invalid.
.sem_mlmv_record <- function(fit, model_fit) {
  if (length(fit@diagnostics$active_bounds)) {
    bound_msg <- paste0("estimator = \"MLMV\" is not defined when an estimate sits on a bound (%s); the scaled ",
                        "statistic would need the bound's projected information, which has no lavaan oracle")
    .sem_mlmv_abort(sprintf(bound_msg, paste(fit@diagnostics$active_bounds, collapse = ", ")), "bounds")
  }
  df <- fit@df
  chisq <- .sem_chisq(fit)
  mlmv <- list(test = "scaled.shifted", chisq = chisq, chisq_scaled = NA_real_, scaling_factor = NA_real_,
               shift_parameter = NA_real_, p_value_scaled = NA_real_, trace_ug = NA_real_, trace_ug2 = NA_real_)
  if (is.null(.sem_modeltest_reason(fit)) && df > 0) {
    ram <- fit@internals$ram
    smp <- .sem_sample(fit@data[, ram$obs, drop = FALSE], ram)
    fixed <- match(fit@internals$fixed_x, ram$obs)
    fixed <- fixed[!is.na(fixed)]
    parts <- .sem_mlfamily_parts(fit, model_fit, smp, "MLMV", fixed)
    pt <- parts$pt
    v_model <- parts$v
    wd <- pt$w %*% pt$d
    # U Gamma = W Gamma - W D P D' W Gamma with P = n V_model
    ug <- pt$w %*% pt$gamma - wd %*% ((pt$n * v_model) %*% crossprod(wd, pt$gamma))
    trace_ug <- sum(diag(ug))
    trace_ug2 <- sum(ug * t(ug))
    mlmv$trace_ug <- trace_ug
    mlmv$trace_ug2 <- trace_ug2
    trace_wg <- sum(pt$w * pt$gamma)
    reason <- .sem_mlfamily_degenerate(trace_ug, trace_ug2, trace_wg, df)
    if (!is.null(reason)) {
      mlmv$degenerate <- reason
      .sem_mlfamily_warn_degenerate("MLMV", reason, trace_ug, trace_ug2, trace_wg, df)
    } else {
      scale <- sqrt(df / trace_ug2)
      shift <- df - scale * trace_ug
      mlmv$scaling_factor <- 1 / scale
      mlmv$shift_parameter <- shift
      mlmv$chisq_scaled <- scale * chisq + shift
      mlmv$p_value_scaled <- stats::pchisq(mlmv$chisq_scaled, df = df, lower.tail = FALSE)
    }
  } else if (is.null(.sem_modeltest_reason(fit)) && df == 0) {
    mlmv$chisq_scaled <- chisq
  }
  dg <- fit@diagnostics
  dg$estimator <- "MLMV"
  dg$mlmv <- mlmv
  fit@diagnostics <- dg
  fit
}

# The MLMVS estimator (ML estimates, the MLM standard errors, the mean-and-variance adjusted chi-square).
#
# Internal. `estimator = "MLMVS"` is lavaan's `se = "robust.sem"` with `test = "mean.var.adjusted"` (Satterthwaite) and
# the expected information: the estimates, the chi-square, df, p-value, logLik, AIC, BIC and the standard errors are
# those of `estimator = "MLM"` (the fit runs with the internal `se_type = "mlmvs"`, which `.sem_fit_pipeline()` hands to
# `.sem_vcov()` as "mlm"). Only the statistic differs. With U Gamma as in the MLM section, t1 = tr(U Gamma) and
# t2 = tr((U Gamma)^2),
#   df* = t1^2 / t2 (fractional),  scaling factor c = t1 / df* = t2 / t1,  statistic T / c referred to chi-square(df*),
# and lavaan reports `df.scaled` = df*, `scaling.factor` = c (`glance()`: `df_scaled`, `scaling_factor`). At df = 1 the
# matrix has one nonzero eigenvalue, so t2 = t1^2, df* = 1 and the statistic is the Satorra-Bentler one. t2 is the sum
# of the squared eigenvalues of U Gamma, formed as the elementwise product of U Gamma with its transpose (the MLMV
# computation, which this does not call, so the MLMV record stays as it was). The refusals are those of MLM, in the
# family `medfit_error_mlmvs_*` (each also `medfit_error_mlmvs`).

# The classed refusal of an MLMVS request this engine does not define (the reason is in the message).
.sem_mlmvs_abort <- function(msg, what) {
  rlang::abort(msg, class = c(paste0("medfit_error_mlmvs_", what), "medfit_error_mlmvs"), call = NULL)
}

# `estimator = "MLMVS"` entry guards, in the order and for the reasons of `.sem_mlm_guard()`. Returns the information
# MLMVS runs on, "expected" (lavaan's), which `fit_sem()` sets.
.sem_mlmvs_guard <- function(model, weights, missing, cluster, info_unset, se_type, se_unset) {
  if (!is.null(cluster) || .sem_has_level_lines(model)) {
    .sem_mlmvs_abort(paste0("estimator = \"MLMVS\" is not defined for a two-level model (`cluster =` or `level:` ",
                            "blocks); the mean-and-variance adjusted statistic of the two-level likelihood is not ",
                            "implemented"), "twolevel")
  }
  if (identical(missing, "fiml")) {
    .sem_mlmvs_abort(paste0("estimator = \"MLMVS\" is not defined with missing = \"fiml\"; the mean-and-variance ",
                            "adjusted statistic is implemented for complete data (listwise deletion)"), "missing")
  }
  if (!is.null(weights)) {
    .sem_mlmvs_abort(paste0("estimator = \"MLMVS\" is not defined with `weights`; the fourth-moment matrix of the ",
                            "weighted pseudo likelihood has no lavaan oracle in the engine"), "weights")
  }
  parsed <- tryCatch(.sem_parse(paste(model, collapse = "\n")), error = function(e) NULL)
  if (!is.null(parsed) && nrow(parsed$constraints) &&
        (any(parsed$constraints$op %in% c("<", ">")) || .sem_has_nonlinear_constraint(parsed$constraints))) {
    .sem_mlmvs_abort(paste0("estimator = \"MLMVS\" is not defined with inequality or nonlinear constraints; ",
                            "only linear equality constraints are supported (equal labels or `==`)"), "constraints")
  }
  if (!info_unset) {
    .sem_mlmvs_abort(paste0("estimator = \"MLMVS\" uses the expected information for its standard errors and its ",
                            "statistic; leave `information` unset"), "information")
  }
  if (!se_unset && !identical(se_type, "model")) {
    .sem_mlmvs_abort(paste0("estimator = \"MLMVS\" has its own robust standard errors (Satorra-Bentler); ",
                            "se_type = \"", se_type, "\" is not defined with it (leave `se_type` unset; ",
                            "estimator = \"MLR\" gives the sandwich standard errors with the observed information)"),
                     "se_type")
  }
  "expected"
}

# The MLMVS record of a fitted SEMFit: the mean-and-variance adjusted chi-square, its scaling factor (t1 / df*), scaled
# degrees of freedom (df*) and p-value, stored in `@diagnostics$mlmvs` (read by `glance()`), plus
# `@diagnostics$estimator`. `model_fit` is as for `.sem_mlm_record()`: its covariance is n^-1 P. An estimate on a bound
# is refused, and the statistic is NA when a product term makes the global test invalid. At df = 0 the statistic is the
# plain one (zero up to rounding, where lavaan reports exactly 0), df* is 0 as in lavaan, and the factor and p-value
# stay NA.
.sem_mlmvs_record <- function(fit, model_fit) {
  if (length(fit@diagnostics$active_bounds)) {
    bound_msg <- paste0("estimator = \"MLMVS\" is not defined when an estimate sits on a bound (%s); the scaled ",
                        "statistic would need the bound's projected information, which has no lavaan oracle")
    .sem_mlmvs_abort(sprintf(bound_msg, paste(fit@diagnostics$active_bounds, collapse = ", ")), "bounds")
  }
  df <- fit@df
  chisq <- .sem_chisq(fit)
  mlmvs <- list(test = "mean.var.adjusted", chisq = chisq, chisq_scaled = NA_real_, scaling_factor = NA_real_,
                df_scaled = NA_real_, p_value_scaled = NA_real_, trace_ug = NA_real_, trace_ug2 = NA_real_)
  if (is.null(.sem_modeltest_reason(fit)) && df > 0) {
    ram <- fit@internals$ram
    smp <- .sem_sample(fit@data[, ram$obs, drop = FALSE], ram)
    fixed <- match(fit@internals$fixed_x, ram$obs)
    fixed <- fixed[!is.na(fixed)]
    parts <- .sem_mlfamily_parts(fit, model_fit, smp, "MLMVS", fixed)
    pt <- parts$pt
    v_model <- parts$v
    wd <- pt$w %*% pt$d
    # U Gamma = W Gamma - W D P D' W Gamma with P = n V_model
    ug <- pt$w %*% pt$gamma - wd %*% ((pt$n * v_model) %*% crossprod(wd, pt$gamma))
    trace_ug <- sum(diag(ug))
    trace_ug2 <- sum(ug * t(ug))
    mlmvs$trace_ug <- trace_ug
    mlmvs$trace_ug2 <- trace_ug2
    trace_wg <- sum(pt$w * pt$gamma)
    reason <- .sem_mlfamily_degenerate(trace_ug, trace_ug2, trace_wg, df)
    if (!is.null(reason)) {
      mlmvs$degenerate <- reason
      .sem_mlfamily_warn_degenerate("MLMVS", reason, trace_ug, trace_ug2, trace_wg, df)
    } else {
      df_scaled <- trace_ug^2 / trace_ug2
      mlmvs$df_scaled <- df_scaled
      mlmvs$scaling_factor <- trace_ug / df_scaled
      mlmvs$chisq_scaled <- chisq / mlmvs$scaling_factor
      mlmvs$p_value_scaled <- stats::pchisq(mlmvs$chisq_scaled, df = df_scaled, lower.tail = FALSE)
    }
  } else if (is.null(.sem_modeltest_reason(fit)) && df == 0) {
    mlmvs$chisq_scaled <- chisq
    mlmvs$df_scaled <- 0
  }
  dg <- fit@diagnostics
  dg$estimator <- "MLMVS"
  dg$mlmvs <- mlmvs
  fit@diagnostics <- dg
  fit
}
