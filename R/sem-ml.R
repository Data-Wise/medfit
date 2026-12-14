# Native SEM engine: RAM core (maximum likelihood discrepancy and analytic gradient)
#
# Internal. The discrepancy is the full ML function
#   F(theta) = log|Sigma| + tr(S Sigma^-1) - log|S| - p,
# with S the divisor-n sample covariance, so F equals 2 * lavaan's `fmin` and,
# with raw data and saturated means, -2 log L differences equal n * (F_null - F_full).
# Sigma = F (I - A)^-1 S_ram (I - A)^-T F' is the model-implied covariance of
# the observed variables in RAM form.
#
# A non-positive-definite Sigma (smallest eigenvalue at most 1e-10) returns the
# finite sentinel 1e10 and a zero gradient, never an error, so nloptr can step
# back from an invalid point.

.sem_sentinel <- 1e10
.sem_pd_floor <- 1e-10

# Positive definiteness of an implied covariance, judged on the correlation scale
# (smallest eigenvalue of the correlation matrix above 1e-10) so the verdict does
# not depend on the units of the data; the spec's absolute 1e-10 on the covariance
# rejected every valid start once the data were in units near 1e-5.
.sem_sigma_pd <- function(sigma) {
  dg <- diag(sigma)
  if (!all(is.finite(dg)) || any(dg <= 0)) return(FALSE)
  d <- 1 / sqrt(dg)
  min(eigen(sigma * outer(d, d), symmetric = TRUE, only.values = TRUE)$values) > .sem_pd_floor
}

# Build the index vectors for one RAM model.
#
# `a` and `s` are data frames with columns `row`, `col` (variable names),
# `label` ("" for none) and `value` (NA = free parameter). For `a`, `row` is the
# target and `col` the source of a one-headed path; for `s` the pair is a
# symmetric (co)variance and may be given in either order. Free entries with
# the same non-empty label share one parameter. `m` (NULL for a covariance structure) is the optional
# intercept vector: rows `row` (a variable), `label`, `value` and `name`, in the same convention; its
# presence turns the mean structure on (`has_mean`), and a variable without a row has intercept 0.
.sem_ram <- function(vars, obs, a, s, m = NULL) {
  checkmate::assert_character(vars, any.missing = FALSE, unique = TRUE, min.len = 1, .var.name = "vars")
  checkmate::assert_subset(obs, vars, empty.ok = FALSE, .var.name = "obs")
  nv <- length(vars)
  idx <- function(v) {
    i <- match(v, vars)
    if (anyNA(i)) {
      stop("unknown variable ", paste(unique(v[is.na(i)]), collapse = ", "), " in the RAM specification", call. = FALSE)
    }
    i
  }
  a_row <- idx(a$row)
  a_col <- idx(a$col)
  s_row <- idx(s$row)
  s_col <- idx(s$col)
  pos_a <- (a_col - 1L) * nv + a_row
  pos_s <- (s_col - 1L) * nv + s_row
  pos_s2 <- (s_row - 1L) * nv + s_col
  has_mean <- !is.null(m)
  if (!has_mean) {
    m <- data.frame(row = character(), label = character(), value = numeric(), stringsAsFactors = FALSE)
  }
  m_row <- idx(m$row)
  if (anyDuplicated(m_row)) stop("an intercept appears twice in the RAM specification", call. = FALSE)
  if (anyDuplicated(pos_a)) stop("a path appears twice in the RAM specification", call. = FALSE)
  if (anyDuplicated(pmin(pos_s, pos_s2))) stop("a (co)variance appears twice in the RAM specification", call. = FALSE)

  label <- c(a$label, s$label, m$label)
  value <- c(a$value, s$value, m$value)
  free <- is.na(value)
  # lavaan's coefficient convention: the label, else `lhs op rhs` without spaces. A caller that knows the
  # source operator (a loading is `eta=~m2`, not a path into `m2`) passes the name; a bare RAM gets `row~col`.
  default_name <- c(paste0(a$row, "~", a$col), paste0(s$row, "~~", s$col), paste0(m$row, "~1"))
  given <- c(if (is.null(a$name)) rep(NA_character_, nrow(a)) else a$name,
             if (is.null(s$name)) rep(NA_character_, nrow(s)) else s$name,
             if (is.null(m$name)) rep(NA_character_, nrow(m)) else m$name)
  default_name <- ifelse(is.na(given), default_name, given)
  key <- ifelse(nzchar(label), label, default_name)
  par_names <- unique(key[free])
  k <- ifelse(free, match(key, par_names), NA_integer_)
  q <- length(par_names)
  na <- nrow(a)
  ns <- nrow(s)
  k_a <- k[seq_len(na)]
  k_s <- k[na + seq_len(ns)]
  free_a <- free[seq_len(na)]
  free_s <- free[na + seq_len(ns)]
  nm <- nrow(m)
  k_m <- k[na + ns + seq_len(nm)]
  free_m <- free[na + ns + seq_len(nm)]
  v_a <- value[seq_len(na)]
  v_s <- value[na + seq_len(ns)]
  v_m <- value[na + ns + seq_len(nm)]

  a0 <- matrix(0, nv, nv)
  a0[pos_a[!free_a]] <- v_a[!free_a]
  s0 <- matrix(0, nv, nv)
  s0[pos_s[!free_s]] <- v_s[!free_s]
  s0[pos_s2[!free_s]] <- v_s[!free_s]
  m0 <- numeric(nv)
  m0[m_row[!free_m]] <- v_m[!free_m]

  # Gradient map: free entry -> parameter index, so equal labels accumulate.
  n_fa <- sum(free_a)
  n_fs <- sum(free_s)
  n_fm <- sum(free_m)
  gmap <- matrix(0, q, n_fa + n_fs + n_fm)
  gmap[cbind(k_a[free_a], seq_len(n_fa))] <- 1
  gmap[cbind(k_s[free_s], n_fa + seq_len(n_fs))] <- 1
  gmap[cbind(k_m[free_m], n_fa + n_fs + seq_len(n_fm))] <- 1

  list(
    vars = vars, obs = vars[match(obs, vars)], obs_idx = match(obs, vars), nv = nv, q = q,
    par_names = par_names,
    a0 = a0, s0 = s0, eye = diag(nv),
    pos_a = pos_a[free_a], k_a = k_a[free_a],
    pos_s = pos_s[free_s], pos_s2 = pos_s2[free_s], k_s = k_s[free_s],
    s_weight = ifelse(s_row[free_s] == s_col[free_s], 1, 2),
    gmap = gmap,
    m0 = m0, pos_m = m_row[free_m], k_m = k_m[free_m],
    has_mean = has_mean
  )
}

# Sample covariance object: divisor-n covariance of the observed variables, in
# the order of `ram$obs`, with its log determinant.
.sem_sample <- function(data, ram, weights = NULL) {
  checkmate::assert_data_frame(data, min.rows = 1, .var.name = "data")
  checkmate::assert_subset(ram$obs, names(data), .var.name = "obs")
  x <- as.matrix(data[, ram$obs, drop = FALSE])
  if (anyNA(x)) {
    stop("data has missing values in the observed variables; remove incomplete rows first", call. = FALSE)
  }
  n <- nrow(x)
  p <- ncol(x)
  if (is.null(weights)) {
    xbar <- colMeans(x)
    xc <- sweep(x, 2L, xbar)
    s_mat <- stats::cov(x) * (n - 1) / n
  } else {
    # Sampling weights, rescaled to sum to n (so `n` keeps its meaning and the information scales as before):
    # the weighted mean and the weighted covariance with divisor sum(w), the moments the weighted ML fits.
    weights <- weights * n / sum(weights)
    xbar <- colSums(weights * x) / n
    xc <- sweep(x, 2L, xbar)
    s_mat <- crossprod(xc * sqrt(weights)) / n
    dimnames(s_mat) <- list(colnames(x), colnames(x))
  }
  ld <- if (n > p && .sem_cov_full_rank(s_mat)) .sem_logdet(s_mat) else NA_real_
  if (is.na(ld)) {
    stop(sprintf("sample covariance matrix is singular (n = %d, p = %d)", n, p), call. = FALSE)
  }
  # `xc` (the centered observed data) and `w` (the rescaled weights, NULL when unweighted) feed the casewise
  # scores of the sandwich covariance.
  list(s = s_mat, n = n, p = p, logdet = ld, xc = xc, w = weights, has_mean = isTRUE(ram$has_mean),
       xbar = unname(xbar), x = x)
}

# Full rank judged on the correlation scale: the smallest eigenvalue of the
# correlation matrix must exceed 1e-10. A Cholesky factorization alone is not a
# rank test: on some BLAS builds it succeeds on an exactly collinear covariance.
.sem_cov_full_rank <- function(s_mat) {
  d <- 1 / sqrt(diag(s_mat))
  all(is.finite(d)) &&
    min(eigen(s_mat * outer(d, d), symmetric = TRUE, only.values = TRUE)$values) > 1e-10
}

# log|M| for a symmetric positive-definite matrix, NA if not positive definite.
.sem_logdet <- function(m) {
  ch <- tryCatch(chol(m), error = function(e) NULL)
  if (is.null(ch)) NA_real_ else 2 * sum(log(diag(ch)))
}

# A and S_ram for a parameter vector.
.sem_ram_mats <- function(ram, theta) {
  a <- ram$a0
  a[ram$pos_a] <- theta[ram$k_a]
  s <- ram$s0
  s[ram$pos_s] <- theta[ram$k_s]
  s[ram$pos_s2] <- theta[ram$k_s]
  list(a = a, s = s)
}

# Intercept vector of the RAM (zeros where none) and the model-implied means of the observed variables.
.sem_ram_m <- function(ram, theta) {
  mv <- ram$m0
  mv[ram$pos_m] <- theta[ram$k_m]
  mv
}

.sem_implied_mean <- function(ram, theta) {
  m <- .sem_ram_mats(ram, theta)
  b <- solve(ram$eye - m$a)
  mu <- as.vector(b %*% .sem_ram_m(ram, theta))[ram$obs_idx]
  stats::setNames(mu, ram$obs)
}

# Model-implied covariance of the observed variables.
.sem_implied <- function(ram, theta) {
  m <- .sem_ram_mats(ram, theta)
  b <- solve(ram$eye - m$a)
  sigma <- (b %*% m$s %*% t(b))[ram$obs_idx, ram$obs_idx, drop = FALSE]
  sigma <- (sigma + t(sigma)) / 2
  dimnames(sigma) <- list(ram$obs, ram$obs)
  sigma
}

# Shared worker: discrepancy and, when asked, the gradient. Returns NULL when
# the implied covariance is not usable (singular I - A, non-finite, or not
# positive definite), which the wrappers turn into the sentinel.
.sem_eval <- function(theta, ram, smp, deriv) {
  if (isTRUE(ram$twolevel)) return(.sem_eval_ml2(theta, ram, smp, deriv))
  m <- .sem_ram_mats(ram, theta)
  b <- tryCatch(solve(ram$eye - m$a), error = function(e) NULL)
  if (is.null(b)) return(NULL)
  bs <- b %*% m$s
  sigma <- (bs %*% t(b))[ram$obs_idx, ram$obs_idx, drop = FALSE]
  sigma <- (sigma + t(sigma)) / 2
  if (!all(is.finite(sigma))) return(NULL)
  if (!.sem_sigma_pd(sigma)) return(NULL)
  ch <- chol(sigma)
  sigma_inv <- chol2inv(ch)
  f <- 2 * sum(log(diag(ch))) + sum(smp$s * sigma_inv) - smp$logdet - smp$p
  s_eff <- smp$s
  if (ram$has_mean) {
    # F adds (xbar - mu)' Sigma^-1 (xbar - mu), and the covariance gradient sees S + d d'.
    bm <- as.vector(b %*% .sem_ram_m(ram, theta))
    d <- smp$xbar - bm[ram$obs_idx]
    sinv_d <- as.vector(sigma_inv %*% d)
    f <- f + sum(d * sinv_d)
    s_eff <- smp$s + tcrossprod(d)
  }
  out <- list(f = f)
  if (deriv) {
    w <- sigma_inv - sigma_inv %*% s_eff %*% sigma_inv
    # d' Sigma^-1 d with d = xbar - mu has dF/dmu = -2 Sigma^-1 d
    out$g <- .sem_ram_chain(ram, b, bs, w, if (ram$has_mean) -2 * sinv_d, if (ram$has_mean) bm)
  }
  out
}

# Chain rule from the moments of the observed variables to the parameters of one RAM. `w` is dF/dSigma (p x p,
# symmetric, the derivative with every entry of Sigma treated as free, in the order of `ram$obs`), `gmu` is dF/dmu
# (length p; NULL without a mean structure), `b` = (I - A)^-1, `bs` = B S_ram and `bm` = B m. With Sigma_full = B S B'
# and mu_full = B m:
#   dF/dA_rc = 2 [B' P B Sigma_full]_rc + (gmu' F B)_r (B m)_c,  dF/dS_rc = [B' P B]_rc (twice off the diagonal),
#   dF/dm_j = (gmu' F B)_j,
# with P the p x p matrix `w` embedded in the full variable set. Equal labels sum through `ram$gmap`.
.sem_ram_chain <- function(ram, b, bs, w, gmu = NULL, bm = NULL) {
  pm <- matrix(0, ram$nv, ram$nv)
  pm[ram$obs_idx, ram$obs_idx] <- w
  g_a <- 2 * t(bs %*% t(b) %*% pm %*% b)
  g_s <- crossprod(b, pm %*% b)
  vals <- c(g_a[ram$pos_a], ram$s_weight * g_s[ram$pos_s])
  if (ram$has_mean) {
    # through mu: (dmu/dtheta)' gmu, with dmu/dm_j = F B e_j and dmu/dA_rc = F B[, r] (B m)_c.
    bo <- b[ram$obs_idx, , drop = FALSE]
    gbo <- as.vector(gmu %*% bo)
    nv <- ram$nv
    cc <- (ram$pos_a - 1L) %/% nv + 1L
    r <- (ram$pos_a - 1L) %% nv + 1L
    vals[seq_along(ram$pos_a)] <- vals[seq_along(ram$pos_a)] + gbo[r] * bm[cc]
    vals <- c(vals, gbo[ram$pos_m])
  }
  as.vector(ram$gmap %*% vals)
}

# ML discrepancy F(theta); the sentinel 1e10 for an unusable implied covariance.
.sem_fml <- function(theta, ram, smp) {
  r <- .sem_eval(theta, ram, smp, deriv = FALSE)
  if (is.null(r)) .sem_sentinel else r$f
}

# Analytic gradient of F; zeros (finite) where F is the sentinel, never an error.
.sem_grad <- function(theta, ram, smp) {
  r <- .sem_eval(theta, ram, smp, deriv = TRUE)
  if (is.null(r)) numeric(ram$q) else r$g
}

# Jacobian of the implied covariance: a list of q matrices dSigma / d theta_k
# (p x p each). Analytic: with B = (I - A)^-1 and Sigma_full = B S B',
#   d/dA_rc:  B[, r] Sigma_full[c, ] + its transpose,
#   d/dS_rc:  B[, r] B[, c]' + B[, c] B[, r]'   (once when r == c),
# and equal labels sum over their entries.
.sem_dsigma <- function(theta, ram) {
  m <- .sem_ram_mats(ram, theta)
  b <- solve(ram$eye - m$a)
  full <- b %*% m$s %*% t(b)
  nv <- ram$nv
  out <- replicate(ram$q, matrix(0, nv, nv), simplify = FALSE)
  for (i in seq_along(ram$pos_a)) {
    r <- (ram$pos_a[i] - 1L) %% nv + 1L
    cc <- (ram$pos_a[i] - 1L) %/% nv + 1L
    mm <- tcrossprod(b[, r], full[cc, ])
    k <- ram$k_a[i]
    out[[k]] <- out[[k]] + mm + t(mm)
  }
  for (i in seq_along(ram$pos_s)) {
    r <- (ram$pos_s[i] - 1L) %% nv + 1L
    cc <- (ram$pos_s[i] - 1L) %/% nv + 1L
    mm <- tcrossprod(b[, r], b[, cc])
    k <- ram$k_s[i]
    out[[k]] <- out[[k]] + if (r == cc) mm else mm + t(mm)
  }
  lapply(out, function(d) d[ram$obs_idx, ram$obs_idx, drop = FALSE])
}

# Centered coordinates for the intercepts (GRILL G9). An intercept moves with the paths: raising a path A_rc by
# dA shifts the implied mean of r by mean_c * dA, so with distant means (mean/sd of 100 or more) the Hessian
# in (A, m) is ill conditioned although the model is fine. In the coordinates phi = (A, S, m~) with
# m~_v = m_v - (x_v - sum_c A_vc x_c), where x is the sample mean (0 for a latent variable), the curvature of
# the paths and the intercepts decouples at the optimum. The map theta = T phi + c0 is affine, so T is
# constant, `T = I + C` with C[k_m(v), k_a(e)] = -x_c for a free path entry e = (v, c) of a variable v that
# has a free intercept parameter (the first variable of a shared label). Returns NULL when there is no such
# entry (a covariance structure, or no free intercept or path), and the identity map would change nothing.
.sem_center_map <- function(ram, smp) {
  if (!isTRUE(ram$has_mean) || !length(ram$k_m) || !length(ram$pos_a)) {
    return(NULL)
  }
  nv <- ram$nv
  xfull <- numeric(nv)
  xfull[ram$obs_idx] <- smp$xbar
  first <- !duplicated(ram$k_m)
  km_of <- integer(nv)
  km_of[ram$pos_m[first]] <- ram$k_m[first]
  r <- (ram$pos_a - 1L) %% nv + 1L
  cc <- (ram$pos_a - 1L) %/% nv + 1L
  hit <- km_of[r] > 0L
  if (!any(hit)) {
    return(NULL)
  }
  cmat <- matrix(0, ram$q, ram$q)
  for (i in which(hit)) {
    cmat[km_of[r[i]], ram$k_a[i]] <- cmat[km_of[r[i]], ram$k_a[i]] - xfull[cc[i]]
  }
  c0 <- numeric(ram$q)
  c0[ram$k_m[first]] <- xfull[ram$pos_m[first]]
  list(t = diag(ram$q) + cmat, c = cmat, c0 = c0, xfull = xfull, km_of = km_of)
}

# phi for a theta: the centered intercepts m~ = m - (C theta + c0) on the intercept rows, theta elsewhere.
.sem_to_phi <- function(theta, ctr) {
  as.vector(theta - ctr$c %*% theta - ctr$c0)
}

# Jacobian of the implied means: a p x q matrix, d mu / d theta_k. With B = (I - A)^-1 and m the intercept
# vector: d/dm_j = B[, j] and d/dA_rc = B[, r] (B m)_c (observed rows), equal labels summed. With `ctr` (from
# `.sem_center_map()`) the columns are those of the centered coordinates phi: a path entry of a variable that
# has a free intercept uses (B m)_c - x_c = -(xbar - mu)_c, small at the optimum.
.sem_dmu <- function(theta, ram, ctr = NULL) {
  m <- .sem_ram_mats(ram, theta)
  b <- solve(ram$eye - m$a)
  bm <- as.vector(b %*% .sem_ram_m(ram, theta))
  bo <- b[ram$obs_idx, , drop = FALSE]
  out <- matrix(0, length(ram$obs_idx), ram$q)
  nv <- ram$nv
  for (i in seq_along(ram$pos_a)) {
    r <- (ram$pos_a[i] - 1L) %% nv + 1L
    cc <- (ram$pos_a[i] - 1L) %/% nv + 1L
    shift <- if (!is.null(ctr) && ctr$km_of[r] > 0L) ctr$xfull[cc] else 0
    out[, ram$k_a[i]] <- out[, ram$k_a[i]] + bo[, r] * (bm[cc] - shift)
  }
  for (i in seq_along(ram$pos_m)) {
    out[, ram$k_m[i]] <- out[, ram$k_m[i]] + bo[, ram$pos_m[i]]
  }
  out
}

# Expected information for the log likelihood: (n / 2) * J' (Sigma^-1 x Sigma^-1) J,
# computed as (n / 2) * tr(Sigma^-1 dSigma_k Sigma^-1 dSigma_l). With a mean structure the mean term is
# added (the information is additive, G1): n * (dmu)' Sigma^-1 (dmu).
.sem_info_expected <- function(theta, ram, smp, ctr = NULL) {
  sigma <- .sem_implied(ram, theta)
  sigma_inv <- chol2inv(chol(sigma))
  w <- lapply(.sem_dsigma(theta, ram), function(d) sigma_inv %*% d)
  w_vec <- vapply(w, as.vector, numeric(smp$p^2))
  wt_vec <- vapply(w, function(x) as.vector(t(x)), numeric(smp$p^2))
  # Each derivative is one column even when vapply simplifies a single moment to a vector.
  if (smp$p == 1L) dim(w_vec) <- dim(wt_vec) <- c(1L, length(w))
  info <- smp$n / 2 * crossprod(w_vec, wt_vec)
  if (ram$has_mean) {
    dmu <- .sem_dmu(theta, ram, ctr)
    info <- info + smp$n * crossprod(dmu, sigma_inv %*% dmu)
  }
  dimnames(info) <- list(ram$par_names, ram$par_names)
  (info + t(info)) / 2
}

# Observed information for the log likelihood: (n / 2) times the symmetrized
# central-difference Jacobian of the analytic gradient of F, with the K3 step
# eps^(1/3) * max(|x|, 1) and no extra dependency.
.sem_info_observed <- function(theta, ram, smp, ctr = NULL) {
  info <- smp$n / 2 * (if (is.null(ctr)) .sem_hess_f(theta, ram, smp) else .sem_hess_f_phi(theta, ram, smp, ctr))
  dimnames(info) <- list(ram$par_names, ram$par_names)
  info
}

# Hessian of the discrepancy F: central-difference Jacobian of the analytic
# gradient, symmetrized. The step is the K3 relative step eps^(1/3) * max(|x|, u)
# with the floor u in the parameter's own units instead of a fixed 1, so the
# Hessian (and the Newton decrement built on it) transports exactly when the
# data are rescaled.
.sem_hess_f <- function(theta, ram, smp) {
  h <- .Machine$double.eps^(1 / 3) * pmax(abs(theta), .sem_step_floor(ram, smp))
  hess <- vapply(seq_along(theta), function(j) {
    up <- theta
    dn <- theta
    up[j] <- up[j] + h[j]
    dn[j] <- dn[j] - h[j]
    (.sem_grad(up, ram, smp) - .sem_grad(dn, ram, smp)) / (2 * h[j])
  }, numeric(length(theta)))
  (hess + t(hess)) / 2
}

# Hessian of F in the centered coordinates phi (see `.sem_center_map()`): the central-difference Jacobian of
# the gradient in phi, g_phi = T' g, along the columns of T. Along a path direction the intercept moves with it,
# so the implied mean stays put and the difference is small where the plain one is of size mean^2 (no
# cancellation). The step is the K3 step eps^(1/3) * max(|phi_j|, u_j), with phi_j = m~ on the intercepts.
.sem_hess_f_phi <- function(theta, ram, smp, ctr) {
  phi <- .sem_to_phi(theta, ctr)
  h <- .Machine$double.eps^(1 / 3) * pmax(abs(phi), .sem_step_floor(ram, smp))
  tt <- ctr$t
  hess <- vapply(seq_along(theta), function(j) {
    up <- theta + h[j] * tt[, j]
    dn <- theta - h[j] * tt[, j]
    as.vector(crossprod(tt, .sem_grad(up, ram, smp) - .sem_grad(dn, ram, smp))) / (2 * h[j])
  }, numeric(length(theta)))
  (hess + t(hess)) / 2
}

# Natural unit of each parameter: sd(to) / sd(from) for a path and sd(r) * sd(c)
# for a (co)variance, with a latent variable's sd taken as the mean observed sd.
# Under a rescaling of the observed variables the floor scales like the parameter.
.sem_step_floor <- function(ram, smp) {
  if (isTRUE(ram$twolevel)) {
    return(.sem_ml2_per_level(ram, smp, .sem_step_floor, 1))
  }
  sd_all <- rep(mean(sqrt(diag(smp$s))), ram$nv)
  sd_all[ram$obs_idx] <- sqrt(diag(smp$s))
  rc <- function(pos) cbind((pos - 1L) %% ram$nv + 1L, (pos - 1L) %/% ram$nv + 1L)
  ra <- rc(ram$pos_a)
  rs <- rc(ram$pos_s)
  fl <- rep(1, ram$q)
  # Assigned in reverse so that, for a shared label, the first entry wins.
  fl[rev(ram$k_s)] <- rev(sd_all[rs[, 1]] * sd_all[rs[, 2]])
  fl[rev(ram$k_a)] <- rev(sd_all[ra[, 1]] / sd_all[ra[, 2]])
  # an intercept moves in the units of its variable
  fl[rev(ram$k_m)] <- rev(sd_all[ram$pos_m])
  fl
}

# --- Native two-level likelihood (S4a.2, experimental) ---
#
# Cluster j has n_j rows y_ji over the within set W (p_w variables) and one value z_j over the between-only set Z
# (p_z variables). With y_ji = mu_W + u_Wj + e_ji, z_j = mu_Z + u_Zj, (u_W, u_Z) ~ N(0, Sigma_B) over W then Z and
# e_ji ~ N(0, Sigma_W), the within contrasts of a cluster are independent of its mean vector c_j = (ybar_j, z_j),
# which is N(mu_B, V_j) with V_j = Sigma_B + diag(Sigma_W / n_j, 0). The cluster log-likelihood (sketch item 2, O8) is
#   -1/2 [ (n_j p_w + p_z) log 2 pi + (n_j - 1) log|Sigma_W| + p_w log n_j + tr(Sigma_W^-1 SSW_j)
#          + log|V_j| + (c_j - mu_B)' V_j^-1 (c_j - mu_B) ],
# with SSW_j the within cross-products about ybar_j. Clusters of one size share V_j, so the statistics are grouped by
# size: the count, the pooled SSW and the matrix of cluster vectors c_j.

# Per-size sufficient statistics from the complete rows of the model variables and the cluster column (the rows
# `.sem_twolevel_sets()` reads). `sizes` is one entry per cluster size: `n`, `count`, `ssw` (p_w x p_w, pooled over
# the clusters of that size) and `c` (count x (p_w + p_z), the cluster vectors, columns W then Z).
.sem_sample_ml2 <- function(data, sets, cluster) {
  checkmate::assert_data_frame(data, min.rows = 1, .var.name = "data")
  w <- sets$within
  z <- sets$between
  rows <- stats::complete.cases(data[, c(w, z, cluster), drop = FALSE])
  y <- as.matrix(data[rows, w, drop = FALSE])
  zm <- as.matrix(data[rows, z, drop = FALSE])
  g <- data[[cluster]][rows]
  idx <- split(seq_len(nrow(y)), factor(g))
  n_j <- lengths(idx, use.names = FALSE)
  per <- lapply(idx, function(i) {
    yj <- y[i, , drop = FALSE]
    ybar <- colMeans(yj)
    list(c = c(ybar, zm[i[1L], ]), ssw = crossprod(sweep(yj, 2L, ybar)))
  })
  sizes <- lapply(sort(unique(n_j)), function(n) {
    sel <- per[n_j == n]
    list(n = n, count = length(sel), ssw = Reduce(`+`, lapply(sel, `[[`, "ssw")),
         c = do.call(rbind, lapply(sel, `[[`, "c")))
  })
  list(within = w, between = z, p_w = length(w), p_z = length(z), n = nrow(y), j = length(idx), sizes = sizes)
}

# The per-cluster log-determinant terms of the within part: (n - 1) log|Sigma_W| + p_w log n.
.sem_ml2_det_terms <- function(n, p_w, ld_w) {
  (n - 1) * ld_w + p_w * log(n)
}

# Covariance of the cluster vector (ybar_j, z_j) for clusters of size n: Sigma_B with Sigma_W / n added on the W
# block (`w_idx`); the W-Z block of Sigma_B stays in.
.sem_ml2_between_cov <- function(sigma_b, sigma_w, n, w_idx) {
  sigma_b[w_idx, w_idx] <- sigma_b[w_idx, w_idx] + sigma_w / n
  sigma_b
}

# Two-level log-likelihood at given moments: `sigma_w` over W, `sigma_b` and `mu_b` over W then Z (in the order of
# `smp$within`, `smp$between`, or named by variable). NULL when Sigma_W or some V_n is not positive definite.
.sem_loglik_ml2 <- function(smp, sigma_w, sigma_b, mu_b) {
  w <- smp$within
  b <- c(w, smp$between)
  if (!is.null(dimnames(sigma_w))) sigma_w <- sigma_w[w, w, drop = FALSE]
  if (!is.null(dimnames(sigma_b))) sigma_b <- sigma_b[b, b, drop = FALSE]
  if (!is.null(names(mu_b))) mu_b <- mu_b[b]
  mu_b <- unname(mu_b)
  if (!all(is.finite(sigma_w)) || !all(is.finite(sigma_b)) || !.sem_sigma_pd(sigma_w)) return(NULL)
  ch_w <- chol(sigma_w)
  ld_w <- 2 * sum(log(diag(ch_w)))
  sw_inv <- chol2inv(ch_w)
  w_idx <- seq_len(smp$p_w)
  total <- 0
  for (s in smp$sizes) {
    v <- .sem_ml2_between_cov(sigma_b, sigma_w, s$n, w_idx)
    v <- (v + t(v)) / 2
    if (!.sem_sigma_pd(v)) return(NULL)
    ch_v <- chol(v)
    dev <- sweep(s$c, 2L, mu_b)
    total <- total - 0.5 * (
      s$count * ((s$n * smp$p_w + smp$p_z) * log(2 * pi) + .sem_ml2_det_terms(s$n, smp$p_w, ld_w) +
                   2 * sum(log(diag(ch_v)))) +
        sum(sw_inv * s$ssw) + sum(chol2inv(ch_v) * crossprod(dev))
    )
  }
  total
}

# Per-level stand-ins for the single-level sample (S4a.4), for the scale rules that read `smp$s` and `smp$xbar` in a
# RAM's `obs` order (`.sem_step_floor()`, `.sem_default_start()`): level 1 gets the pooled within covariance
# SSW / (N - J); level 2 the covariance and the mean of the cluster vectors (ybar_j, z_j). These set units and starts
# only; the likelihood never reads them.
.sem_ml2_level_moments <- function(tl, smp) {
  b <- c(smp$within, smp$between)
  ssw <- Reduce(`+`, lapply(smp$sizes, `[[`, "ssw"))
  sw <- ssw / (smp$n - smp$j)
  dimnames(sw) <- list(smp$within, smp$within)
  cm <- do.call(rbind, lapply(smp$sizes, `[[`, "c"))
  colnames(cm) <- b
  sb <- if (nrow(cm) > 1L) stats::cov(cm) else diag(1, length(b))
  dimnames(sb) <- list(b, b)
  o1 <- tl$ram1$obs
  o2 <- tl$ram2$obs
  list(
    list(s = sw[o1, o1, drop = FALSE], xbar = numeric(length(o1)), n = smp$n),
    list(s = sb[o2, o2, drop = FALSE], xbar = unname(colMeans(cm)[o2]), n = smp$j)
  )
}

# Apply a single-level rule (`fun(ram, smp)`, a vector over that RAM's parameters) to each level of a two-level RAM
# and gather the results into theta; for a label shared across levels the level-1 value wins.
.sem_ml2_per_level <- function(tl, smp, fun, init) {
  mom <- .sem_ml2_level_moments(tl, smp)
  out <- rep(init, tl$q)
  out[tl$k2] <- fun(tl$ram2, mom[[2]])
  out[tl$k1] <- fun(tl$ram1, mom[[1]])
  out
}

# Implied two-level moments for theta: Sigma_W from the level-1 RAM; Sigma_B and mu_B from the level-2 RAM.
.sem_twolevel_implied <- function(tl, theta) {
  t1 <- theta[tl$k1]
  t2 <- theta[tl$k2]
  b <- c(tl$within, tl$between)
  list(sigma_w = .sem_implied(tl$ram1, t1)[tl$within, tl$within, drop = FALSE],
       sigma_b = .sem_implied(tl$ram2, t2)[b, b, drop = FALSE],
       mu_b = .sem_implied_mean(tl$ram2, t2)[b])
}

# Derivatives of the two-level log-likelihood with respect to the moments (S4a.3), every matrix entry treated as free
# (the convention `.sem_ram_chain()` expects). With V_n = Sigma_B + diag(Sigma_W / n, 0), c_n the count and
# C_n = sum_j (c_j - mu_B)(c_j - mu_B)' over the clusters of size n, G_n = dlogL/dV_n
# = -1/2 (c_n V_n^-1 - V_n^-1 C_n V_n^-1), and
#   dlogL/dSigma_B = sum_n G_n,
#   dlogL/dSigma_W = -1/2 [(N - J) Sigma_W^-1 - Sigma_W^-1 SSW Sigma_W^-1] + sum_n G_n[W, W] / n,
#   dlogL/dmu_B    = sum_n V_n^-1 sum_j (c_j - mu_B),
# with SSW pooled over all clusters. Inputs and outputs are in the order of `smp$within` (then `smp$between`); the
# point is known to be usable (the log-likelihood was finite there).
.sem_ml2_grad_moments <- function(smp, sigma_w, sigma_b, mu_b) {
  w_idx <- seq_len(smp$p_w)
  sw_inv <- chol2inv(chol(sigma_w))
  g_b <- matrix(0, nrow(sigma_b), ncol(sigma_b))
  g_w <- matrix(0, smp$p_w, smp$p_w)
  g_mu <- numeric(length(mu_b))
  ssw <- g_w
  for (s in smp$sizes) {
    n <- s$n
    v <- .sem_ml2_between_cov(sigma_b, sigma_w, n, w_idx)
    v_inv <- chol2inv(chol((v + t(v)) / 2))
    dev <- sweep(s$c, 2L, mu_b)
    g_v <- -0.5 * (s$count * v_inv - v_inv %*% crossprod(dev) %*% v_inv)
    g_b <- g_b + g_v
    g_w <- g_w + g_v[w_idx, w_idx] / n
    g_mu <- g_mu + as.vector(v_inv %*% colSums(dev))
    ssw <- ssw + s$ssw
  }
  g_w <- g_w - 0.5 * ((smp$n - smp$j) * sw_inv - sw_inv %*% ssw %*% sw_inv)
  list(sigma_w = g_w, sigma_b = g_b, mu_b = g_mu)
}

# Two-level worker of `.sem_eval()`: the log-likelihood, the objective f = -2 log L / N (N level-1 rows) and, when
# `deriv`, its gradient `g` over theta (S4a.3): the moment derivatives of `.sem_ml2_grad_moments()` scaled by -2 / N,
# put in each RAM's `obs` order and chained through that level's RAM (`.sem_ram_chain()`), then accumulated into theta
# through `k1` and `k2`, so a label shared across levels sums both contributions. NULL for an unusable point, as in
# the single-level worker.
.sem_eval_ml2 <- function(theta, tl, smp, deriv) {
  levels <- list(
    list(ram = tl$ram1, th = theta[tl$k1], k = tl$k1),
    list(ram = tl$ram2, th = theta[tl$k2], k = tl$k2)
  )
  lv <- lapply(levels, function(l) {
    l$mats <- .sem_ram_mats(l$ram, l$th)
    l$b <- tryCatch(solve(l$ram$eye - l$mats$a), error = function(e) NULL)
    l
  })
  # as in the single-level worker, only a singular I - A makes the point unusable; any other error propagates
  if (is.null(lv[[1]]$b) || is.null(lv[[2]]$b)) return(NULL)
  mom <- .sem_twolevel_implied(tl, theta)
  ll <- .sem_loglik_ml2(smp, mom$sigma_w, mom$sigma_b, mom$mu_b)
  if (is.null(ll)) return(NULL)
  out <- list(f = -2 * ll / smp$n, loglik = ll)
  if (deriv) {
    gm <- .sem_ml2_grad_moments(smp, unname(mom$sigma_w), unname(mom$sigma_b), unname(mom$mu_b))
    bv <- c(tl$within, tl$between)
    dimnames(gm$sigma_w) <- list(tl$within, tl$within)
    dimnames(gm$sigma_b) <- list(bv, bv)
    names(gm$mu_b) <- bv
    gm_sigma <- list(gm$sigma_w, gm$sigma_b)
    scale <- -2 / smp$n
    g <- numeric(tl$q)
    for (i in 1:2) {
      l <- lv[[i]]
      o <- l$ram$obs
      w <- unname(scale * gm_sigma[[i]][o, o, drop = FALSE])
      gmu <- if (l$ram$has_mean) unname(scale * gm$mu_b[o])
      bm <- if (l$ram$has_mean) as.vector(l$b %*% .sem_ram_m(l$ram, l$th))
      g[l$k] <- g[l$k] + .sem_ram_chain(l$ram, l$b, l$b %*% l$mats$s, w, gmu, bm)
    }
    out$g <- g
  }
  out
}
