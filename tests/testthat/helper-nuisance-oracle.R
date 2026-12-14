# Oracles for the scaled statistic with a partial `fixed_x` subset (D1, R/sem-fixedx-nuisance.R).
#
# 1. `nz_recast()`: the lavaan recast model of the ledger. Each free exogenous variable z is regressed on the fixed ones
#    (`z ~ x`), the residual covariances of the free ones are free, and lavaan runs with `fixed.x = TRUE`: a
#    reparametrization of the engine's model in which the covariances of the fixed and the free variables are free
#    parameters. Exact oracle for the estimates, the standard errors of the corresponding parameters, the scaling factor
#    and the scaled statistic.
# 2. `nz_hand()`: an independent hand derivation. It shares no code with the engine (no `.sem_*` function, no RAM): the
#    implied moments come from direct path algebra, every Jacobian and score from central differences, the weight from
#    an explicit duplication matrix, Gamma from the casewise fourth moments, the traces from the augmented Jacobian
#    (one extra column per covariance of a fixed and a free variable). Models: recursive, observed variables, the
#    exogenous variables first. It reports the MLR factor, the MLM factor, the MLMV pair (1 / a, b) and the MLMVS pair
#    (c, df*).

# Skewed, heavy-tailed data: x, w fixed candidates; cv, c2 free exogenous; m, y endogenous.
nz_data <- function(seed, n = 300L) {
  set.seed(seed)
  sk <- function(k) stats::rexp(k) - 1
  x <- stats::rnorm(n)
  cv <- 0.4 * x + sk(n)
  c2 <- 0.3 * cv + stats::rnorm(n)
  w <- 0.3 * x + stats::rt(n, 5)
  m <- 0.5 * x + 0.3 * cv + 0.2 * w + sk(n)
  y <- 0.4 * m + 0.2 * x + 0.3 * c2 + sk(n)
  data.frame(x = x, w = w, cv = cv, c2 = c2, m = m, y = y)
}

# The recast model text: `syntax` is the engine's model, `fixed` the fixed exogenous variables, `free` the free ones.
nz_recast_syntax <- function(syntax, fixed, free) {
  reg <- unlist(lapply(free, function(z) paste0(z, " ~ ", paste(fixed, collapse = " + "))))
  res <- if (length(free) > 1L) {
    utils::combn(free, 2L, function(p) paste0(p[1L], " ~~ ", p[2L]))
  }
  paste(c(syntax, reg, res), collapse = "\n")
}

# lavaan's recast fit and the scaled quantities, for `estimator` in MLR, MLM, MLMV, MLMVS.
nz_recast <- function(syntax, data, fixed, free, estimator, meanstructure = TRUE, information = "default") {
  txt <- nz_recast_syntax(syntax, fixed, free)
  args <- list(txt, data, estimator = estimator, fixed.x = TRUE, meanstructure = meanstructure)
  if (!identical(information, "default")) args$information <- information
  fit <- suppressWarnings(do.call(lavaan::sem, args))
  fm <- lavaan::fitMeasures(fit, c("chisq", "df", "chisq.scaled", "chisq.scaling.factor"))
  shift <- if (estimator == "MLMV") lavaan::lavInspect(fit, "test")[[2L]]$shift.parameter
  dfs <- if (estimator == "MLMVS") lavaan::fitMeasures(fit, "df.scaled")
  list(fit = fit, chisq = fm[["chisq"]], df = fm[["df"]], scaled = fm[["chisq.scaled"]],
       factor = fm[["chisq.scaling.factor"]], shift = shift, df_scaled = unname(dfs))
}

# ---- the hand derivation -------------------------------------------------------------------------------------------

# Duplication matrix: vec(S) = D vech(S) for symmetric S (p x p), vech in column-major lower-triangle order.
nz_dup <- function(p) {
  idx <- which(lower.tri(diag(p), diag = TRUE), arr.ind = TRUE)
  d <- matrix(0, p * p, nrow(idx))
  for (k in seq_len(nrow(idx))) {
    d[(idx[k, 2L] - 1L) * p + idx[k, 1L], k] <- 1
    d[(idx[k, 1L] - 1L) * p + idx[k, 2L], k] <- 1
  }
  d
}

# A recursive observed-variable model. `eq` is a named list (target = predictors, in topological order); `free` and
# `fixed` the exogenous variables. Parameters are named: `t~p` paths, `t~~t` residual variances, `t~1` intercepts, and
# for the free exogenous variables `e~1`, `e~~e`, `e~~e2`. The covariances `e~~f` of a free and a fixed variable are the
# nuisance parameters (constants of the engine's model, extra parameters of the augmented one).
nz_model <- function(eq, free, fixed, data, mean = TRUE) {
  vars <- c(free, fixed, names(eq))
  x <- as.matrix(data[, vars])
  n <- nrow(x)
  xbar <- colMeans(x)
  s <- crossprod(sweep(x, 2L, xbar)) / n
  nuis <- if (length(free) && length(fixed)) as.vector(outer(free, fixed, paste, sep = "~~")) else character()
  pn <- c(unlist(lapply(names(eq), function(t) paste0(t, "~", eq[[t]]))),
          paste0(names(eq), "~~", names(eq)),
          if (mean) paste0(names(eq), "~1"),
          if (mean) paste0(free, "~1"),
          paste0(free, "~~", free),
          if (length(free) > 1L) utils::combn(free, 2L, function(p) paste0(p[1L], "~~", p[2L])))
  p <- length(vars)
  # moments (mu, Sigma) of all variables from the named parameter vector `th` (nuisance included when named)
  implied <- function(th) {
    a <- matrix(0, p, p, dimnames = list(vars, vars))
    for (t in names(eq)) for (q in eq[[t]]) a[t, q] <- th[[paste0(t, "~", q)]]
    sm <- matrix(0, p, p, dimnames = list(vars, vars))
    for (t in names(eq)) sm[t, t] <- th[[paste0(t, "~~", t)]]
    for (e in free) sm[e, e] <- th[[paste0(e, "~~", e)]]
    if (length(free) > 1L) for (pr in utils::combn(free, 2L, simplify = FALSE)) {
      sm[pr[1L], pr[2L]] <- sm[pr[2L], pr[1L]] <- th[[paste0(pr[1L], "~~", pr[2L])]]
    }
    for (f in fixed) {
      sm[f, fixed] <- s[f, fixed]
      for (e in free) {
        key <- paste0(e, "~~", f)
        sm[e, f] <- sm[f, e] <- if (key %in% names(th)) th[[key]] else s[e, f]
      }
    }
    al <- numeric(p)
    names(al) <- vars
    if (mean) {
      for (t in names(eq)) al[t] <- th[[paste0(t, "~1")]]
      for (e in free) al[e] <- th[[paste0(e, "~1")]]
      al[fixed] <- xbar[fixed]
    }
    b <- solve(diag(p) - a)
    list(mu = as.vector(b %*% al), sigma = b %*% sm %*% t(b))
  }
  list(vars = vars, x = x, n = n, xbar = xbar, s = s, eq = eq, free = free, fixed = fixed, mean = mean,
       par_names = pn, nuis = nuis, implied = implied, p = p)
}

# Equation-by-equation OLS: the ML estimates of a recursive model with free exogenous moments (the likelihood
# factorizes), residual variances with divisor n.
nz_ols <- function(md) {
  th <- numeric()
  for (t in names(md$eq)) {
    f <- stats::lm(md$x[, t] ~ md$x[, md$eq[[t]], drop = FALSE])
    th[paste0(t, "~", md$eq[[t]])] <- stats::coef(f)[-1L]
    th[paste0(t, "~~", t)] <- sum(stats::resid(f)^2) / md$n
    if (md$mean) th[paste0(t, "~1")] <- stats::coef(f)[[1L]]
  }
  for (e in md$free) {
    th[paste0(e, "~~", e)] <- md$s[e, e]
    if (md$mean) th[paste0(e, "~1")] <- md$xbar[[e]]
  }
  if (length(md$free) > 1L) for (pr in utils::combn(md$free, 2L, simplify = FALSE)) {
    th[paste0(pr[1L], "~~", pr[2L])] <- md$s[pr[1L], pr[2L]]
  }
  th[md$par_names]
}

# Central-difference Jacobian of a vector-valued function.
nz_jac <- function(f, th, h = 1e-6) {
  out <- vapply(seq_along(th), function(j) {
    hj <- h * max(abs(th[[j]]), 1)
    up <- dn <- th
    up[[j]] <- th[[j]] + hj
    dn[[j]] <- th[[j]] - hj
    (f(up) - f(dn)) / (2 * hj)
  }, numeric(length(f(th))))
  matrix(out, ncol = length(th))
}

# The hand scaled statistics at the parameters `th` (named, as nz_ols() returns them, or the engine's estimates mapped
# by name). `augment = TRUE` adds the nuisance covariances (the covariances of the free and the fixed variables) as
# parameters at their sample values; FALSE is the naive (defective) trace of the engine before the fix. `ties` is a list
# of character vectors of parameter names constrained equal (a linear equality constraint).
nz_hand <- function(md, th, augment = TRUE, ties = list()) {
  nuis <- if (augment) md$nuis else character()
  base <- c(th[md$par_names], stats::setNames(md$s[cbind(sub("~~.*", "", nuis), sub(".*~~", "", nuis))], nuis))
  # tying map: theta = T phi, with phi the free coordinates (a tie list equates the named parameters)
  tmap <- diag(length(base))
  dimnames(tmap) <- list(names(base), names(base))
  drop <- character()
  for (tie in ties) {
    for (nm in tie[-1L]) {
      tmap[, tie[1L]] <- tmap[, tie[1L]] + tmap[, nm]
      drop <- c(drop, nm)
    }
  }
  tmap <- tmap[, !colnames(tmap) %in% drop, drop = FALSE]
  phi0 <- base[colnames(tmap)]
  expand <- function(phi) stats::setNames(as.vector(tmap %*% phi), names(base))
  vars <- md$vars
  p <- md$p
  vech <- function(m) m[lower.tri(m, diag = TRUE)]
  # moments in the order (means, vech Sigma); the means only with a mean structure
  mom <- function(phi) {
    im <- md$implied(expand(phi))
    c(if (md$mean) im$mu, vech(im$sigma))
  }
  idx <- which(lower.tri(diag(p), diag = TRUE), arr.ind = TRUE)
  fx <- match(md$fixed, vars)
  keep_cov <- !(idx[, 1L] %in% fx & idx[, 2L] %in% fx)
  keep <- c(if (md$mean) !(seq_len(p) %in% fx), keep_cov)
  # the kept moments minus the parameters, the nuisance ones included (the engine counts them out of the moments)
  df <- sum(keep) - length(phi0) - if (augment) 0L else length(md$nuis)
  dm <- nz_jac(mom, phi0)[keep, , drop = FALSE]
  im0 <- md$implied(expand(phi0))
  sinv <- solve(im0$sigma)
  dupm <- nz_dup(p)
  w_cov <- 0.5 * t(dupm) %*% kronecker(sinv, sinv) %*% dupm
  w <- if (md$mean) {
    out <- matrix(0, p + ncol(w_cov), p + ncol(w_cov))
    out[seq_len(p), seq_len(p)] <- sinv
    out[-seq_len(p), -seq_len(p)] <- w_cov
    out
  } else {
    w_cov
  }
  w <- w[keep, keep, drop = FALSE]
  # Gamma: casewise moment vector with the fixed-regressor form (the part explained by the fixed variables removed)
  gof <- function(v) {
    d <- sweep(v, 2L, colMeans(v))
    cbind(if (md$mean) v, d[, idx[, 1L]] * d[, idx[, 2L]])
  }
  g <- gof(md$x)
  if (length(fx)) {
    yhat <- md$x
    yhat[, -fx] <- stats::lm.fit(cbind(1, md$x[, fx, drop = FALSE]), md$x[, -fx, drop = FALSE])$fitted.values
    g <- g - gof(yhat)
  }
  gam <- (crossprod(sweep(g, 2L, colMeans(g))) / md$n)[keep, keep, drop = FALSE]
  # projected inverse of D'WD: the tying map makes the columns of dm the free directions already
  a_inv <- solve(crossprod(dm, w %*% dm))
  ug <- w %*% gam - w %*% dm %*% a_inv %*% crossprod(dm, w) %*% gam
  t1 <- sum(diag(ug))
  t2 <- sum(ug * t(ug))
  # MLR: casewise scores of the model log-likelihood in phi by central differences, the observed information from the
  # central-difference Hessian of the total log-likelihood, and the saturated trace of the kept moments
  ll_cases <- function(phi) {
    im <- md$implied(expand(phi))
    cen <- sweep(md$x, 2L, if (md$mean) im$mu else md$xbar)
    -0.5 * (as.numeric(determinant(im$sigma)$modulus) + rowSums((cen %*% solve(im$sigma)) * cen))
  }
  scores <- nz_jac(ll_cases, phi0, h = 1e-5)
  ll_tot <- function(phi) sum(ll_cases(phi))
  grad_tot <- function(phi) as.vector(nz_jac(function(z) ll_tot(z), phi, h = 1e-5))
  hess <- nz_jac(grad_tot, phi0, h = 1e-4)
  info <- -(hess + t(hess)) / 2
  h0 <- sum(solve(info) * crossprod(scores))
  # saturated model: the means and covariances of the variables that are not both fixed, the fixed ones constants
  sat_names <- c(if (md$mean) paste0("m", vars[!vars %in% md$fixed]),
                 paste0("s", idx[keep_cov, 1L], "_", idx[keep_cov, 2L]))
  sat0 <- c(if (md$mean) md$xbar[!vars %in% md$fixed], md$s[idx][keep_cov])
  names(sat0) <- sat_names
  sat_ll <- function(sv) {
    mu <- md$xbar
    sg <- md$s
    pos <- 0L
    if (md$mean) {
      free_m <- which(!vars %in% md$fixed)
      mu[free_m] <- sv[seq_along(free_m)]
      pos <- length(free_m)
    }
    kk <- idx[keep_cov, , drop = FALSE]
    sg[kk] <- sv[pos + seq_len(nrow(kk))]
    sg[kk[, 2:1, drop = FALSE]] <- sv[pos + seq_len(nrow(kk))]
    cen <- sweep(md$x, 2L, if (md$mean) mu else md$xbar)
    -0.5 * (as.numeric(determinant(sg)$modulus) + rowSums((cen %*% solve(sg)) * cen))
  }
  b1 <- crossprod(nz_jac(sat_ll, sat0, h = 1e-5))
  a1 <- -(function() {
    hh <- nz_jac(function(z) as.vector(nz_jac(function(u) sum(sat_ll(u)), z, h = 1e-5)), sat0, h = 1e-4)
    (hh + t(hh)) / 2
  })()
  h1 <- sum(solve(a1) * b1)
  list(df = df, t1 = t1, t2 = t2, mlm = t1 / df, mlmv_scale = 1 / sqrt(df / t2), mlmv_shift = df - sqrt(df / t2) * t1,
       mlmvs_df = t1^2 / t2, mlmvs_factor = t2 / t1, mlr = (h1 - h0) / df, h1 = h1, h0 = h0)
}
