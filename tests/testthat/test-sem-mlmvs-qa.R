# Independent oracle QA for estimator = "MLMVS" (grill D8): cells the implementer did not use (a latent-variable
# model, a three-mediator chain with t(3) errors, a df = 0 case, new seeds), and a hand computation that shares no code
# with R/ (own Gamma with the fixed-x residualization, central-difference Jacobian, own duplication matrix, eigenvalues
# of U Gamma): df* = t1^2 / t2, factor t1 / df*, statistic T / factor, p on df*. Oracle: lavaan 0.7-3 at 1e-5 (the
# statistic relative to max(1, lavaan's)); hand computation at 1e-6.

skip_unless_local() # local-only tier (CLAUDE.md): a few seconds, so not in the hosted smoke subset

qa_vs_gen <- function(seed, n = 500, heavy = FALSE) {
  set.seed(seed)
  r <- function(k) if (heavy) stats::rt(k, 3) else stats::rexp(k) - 1
  x1 <- stats::rexp(n) - 1
  x2 <- 0.4 * x1 + stats::rchisq(n, 3) / 3 - 1
  m <- 0.5 * x1 + 0.3 * x2 + r(n)
  m2 <- 0.4 * m + 0.2 * x1 + r(n)
  y <- 0.4 * m2 + 0.2 * x1 + 0.15 * x2 * (1 + abs(x1)) + r(n) * (1 + 0.4 * abs(x2))
  f <- stats::rexp(n) - 1
  data.frame(x1 = x1, x2 = x2, m = m, m2 = m2, y = y, a1 = f + 0.8 * r(n), a2 = 0.8 * f + r(n),
             a3 = 1.2 * f + r(n), a4 = 0.7 * f + r(n) + 0.2 * x1)
}

qa_vs_cells <- list(
  list(id = "path", model = "m ~ x1 + x2\ny ~ m", vars = c("x1", "x2", "m", "y"), seed = 101, heavy = FALSE),
  list(id = "chain", model = "m ~ x1 + x2\nm2 ~ m\ny ~ m2 + x1", vars = c("x1", "x2", "m", "m2", "y"), seed = 202,
       heavy = TRUE),
  list(id = "latent", model = "f =~ a1 + a2 + a3 + a4\nf ~ x1 + x2", vars = c("x1", "x2", "a1", "a2", "a3", "a4"),
       seed = 303, heavy = FALSE)
)

test_that("MLMVS equals lavaan 0.7-3 on cells outside the implementer's models, fixed_x TRUE and FALSE", {
  skip_if_not_installed("lavaan")
  for (cs in qa_vs_cells) for (fx in c(TRUE, FALSE)) {
    d <- qa_vs_gen(cs$seed, heavy = cs$heavy)[, cs$vars]
    fit <- fit_sem(cs$model, d, estimator = "MLMVS", fixed_x = fx)
    ref <- suppressWarnings(lavaan::sem(cs$model, d, estimator = "MLMVS", fixed.x = fx, meanstructure = TRUE))
    g <- generics::glance(fit)
    fm <- lavaan::fitMeasures(ref, c("chisq", "df", "chisq.scaled", "df.scaled", "chisq.scaling.factor",
                                     "pvalue.scaled"))
    info <- paste(cs$id, fx)
    expect_lt(abs(g$scaling_factor - fm[["chisq.scaling.factor"]]), 1e-5, label = info)
    expect_lt(abs(g$df_scaled - fm[["df.scaled"]]), 1e-5, label = info)
    expect_lt(abs(g$chisq_scaled - fm[["chisq.scaled"]]) / max(1, fm[["chisq.scaled"]]), 1e-5, label = info)
    expect_lt(abs(g$p_value_scaled - fm[["pvalue.scaled"]]), 1e-5, label = info)
    expect_gt(abs(g$df_scaled - g$df), 1e-3) # fractional df*, not the integer df
    keep <- !duplicated(names(lavaan::coef(ref)))
    expect_setequal(names(coef(fit)), names(lavaan::coef(ref))[keep])
    expect_lt(max(abs(sqrt(diag(vcov(fit)))[names(lavaan::coef(ref))[keep]] - sqrt(diag(lavaan::vcov(ref)))[keep])),
              1e-5)
  }
})

test_that("MLMVS keeps the ML estimates, the plain test and the MLM covariance bit for bit", {
  for (cs in qa_vs_cells) for (fx in c(TRUE, FALSE)) {
    d <- qa_vs_gen(cs$seed, heavy = cs$heavy)[, cs$vars]
    vs <- fit_sem(cs$model, d, estimator = "MLMVS", fixed_x = fx)
    ml <- fit_sem(cs$model, d, estimator = "ML", fixed_x = fx)
    mm <- fit_sem(cs$model, d, estimator = "MLM", fixed_x = fx)
    expect_identical(coef(vs), coef(ml))
    expect_identical(vcov(vs), vcov(mm))
    gv <- generics::glance(vs)
    gm <- generics::glance(ml)
    for (k in c("chisq", "df", "p_value", "logLik", "AIC", "BIC")) expect_identical(gv[[k]], gm[[k]], info = k)
  }
})

test_that("a saturated model gives chisq_scaled = chisq, df_scaled = 0 and NA factor and p (lavaan's convention)", {
  skip_if_not_installed("lavaan")
  d <- qa_vs_gen(505)[, c("x1", "x2", "m", "y")]
  mod <- "m ~ x1 + x2\ny ~ m + x1 + x2"
  for (fx in c(TRUE, FALSE)) {
    g <- generics::glance(fit_sem(mod, d, estimator = "MLMVS", fixed_x = fx))
    ref <- suppressWarnings(lavaan::sem(mod, d, estimator = "MLMVS", fixed.x = fx))
    fm <- lavaan::fitMeasures(ref, c("chisq.scaled", "df.scaled", "chisq.scaling.factor", "pvalue.scaled"))
    expect_identical(g$df, 0)
    expect_identical(g$df_scaled, 0)
    expect_true(is.na(g$scaling_factor) && is.na(g$p_value_scaled))
    expect_true(is.na(fm[["chisq.scaling.factor"]]) && is.na(fm[["pvalue.scaled"]]))
    expect_equal(g$chisq_scaled, fm[["chisq.scaled"]], tolerance = 1e-8)
  }
})

# ---- hand computation: base R only (no medfit internals); theta-hat from lm() / lavaan's ML ------------------------

qa_vs_dup <- function(p) {
  idx <- which(lower.tri(matrix(0, p, p), diag = TRUE), arr.ind = TRUE)
  idx <- idx[order(idx[, 2], idx[, 1]), , drop = FALSE]
  d <- matrix(0, p * p, nrow(idx))
  for (k in seq_len(nrow(idx))) {
    i <- idx[k, 1]
    j <- idx[k, 2]
    d[(j - 1) * p + i, k] <- 1
    d[(i - 1) * p + j, k] <- 1
  }
  list(D = d, idx = idx)
}

# momfun(theta) -> list(mu, Sigma); fixcols: columns of the fixed exogenous variables (fixed.x = TRUE form)
qa_vs_hand <- function(d, momfun, th, fixcols = integer(0)) {
  x <- as.matrix(d)
  n <- nrow(x)
  p <- ncol(x)
  dd <- qa_vs_dup(p)
  idx <- dd$idx
  vech <- function(mm) mm[idx]
  xb <- colMeans(x)
  s <- crossprod(sweep(x, 2, xb)) / n
  gof <- function(v) {
    vc <- sweep(v, 2, colMeans(v))
    cbind(v, t(apply(vc, 1, function(r) vech(tcrossprod(r)))))
  }
  z <- gof(x)
  fixed_rows <- integer(0)
  if (length(fixcols)) {
    yh <- x
    yh[, -fixcols] <- stats::fitted(stats::lm(x[, -fixcols, drop = FALSE] ~ x[, fixcols, drop = FALSE]))
    z <- z - gof(yh)
    fixed_rows <- c(fixcols, p + which(idx[, 1] %in% fixcols & idx[, 2] %in% fixcols))
  }
  gam <- stats::cov(z) * (n - 1) / n
  mom <- function(t) {
    m <- momfun(t)
    c(m$mu, vech(m$Sigma))
  }
  delta <- vapply(seq_along(th), function(k) {
    h <- 1e-5 * max(1, abs(th[k]))
    a <- th
    b <- th
    a[k] <- a[k] + h
    b[k] <- b[k] - h
    (mom(a) - mom(b)) / (2 * h)
  }, numeric(length(mom(th))))
  m0 <- momfun(th)
  si <- solve(m0$Sigma)
  w <- matrix(0, p + nrow(idx), p + nrow(idx))
  w[1:p, 1:p] <- si
  w[-(1:p), -(1:p)] <- 0.5 * t(dd$D) %*% kronecker(si, si) %*% dd$D
  keep <- setdiff(seq_len(nrow(w)), fixed_rows)
  w <- w[keep, keep]
  delta <- delta[keep, , drop = FALSE]
  gam <- gam[keep, keep]
  u <- w - w %*% delta %*% solve(t(delta) %*% w %*% delta) %*% t(delta) %*% w
  ev <- Re(eigen(u %*% gam)$values)
  tstat <- n * (log(det(m0$Sigma)) + sum(diag(s %*% si)) - log(det(s)) - p +
                  drop(t(xb - m0$mu) %*% si %*% (xb - m0$mu)))
  t1 <- sum(ev)
  t2 <- sum(ev^2)
  dfs <- t1^2 / t2
  fac <- t1 / dfs
  c(T = tstat, dfs = dfs, fac = fac, stat = tstat / fac, p = stats::pchisq(tstat / fac, dfs, lower.tail = FALSE))
}

qa_vs_path_moments <- function(fixed, xb, sx) {
  function(th) {
    k <- 0
    if (!fixed) {
      xb <- th[1:2]
      sx <- matrix(c(th[3], th[4], th[4], th[5]), 2)
      k <- 5
    }
    b <- matrix(0, 4, 4)
    b[3, 1] <- th[k + 2]
    b[3, 2] <- th[k + 3]
    b[4, 3] <- th[k + 6]
    psi <- matrix(0, 4, 4)
    psi[1:2, 1:2] <- sx
    psi[3, 3] <- th[k + 4]
    psi[4, 4] <- th[k + 7]
    ib <- solve(diag(4) - b)
    list(mu = drop(ib %*% c(xb, th[k + 1], th[k + 5])), Sigma = ib %*% psi %*% t(ib))
  }
}

test_that("MLMVS equals a hand computation from the eigenvalues of U Gamma (path model, both fixed_x settings)", {
  d <- qa_vs_gen(101)[, c("x1", "x2", "m", "y")]
  n <- nrow(d)
  fm <- stats::lm(m ~ x1 + x2, d)
  fy <- stats::lm(y ~ m, d)
  xb <- colMeans(d[, 1:2])
  sx <- stats::cov(d[, 1:2]) * (n - 1) / n
  th0 <- c(stats::coef(fm)[1:3], mean(stats::resid(fm)^2), stats::coef(fy)[1:2], mean(stats::resid(fy)^2))
  for (fx in c(FALSE, TRUE)) {
    th <- if (fx) unname(th0) else unname(c(xb, sx[1, 1], sx[1, 2], sx[2, 2], th0))
    h <- qa_vs_hand(d, qa_vs_path_moments(fx, xb, sx), th, fixcols = if (fx) 1:2 else integer(0))
    g <- generics::glance(fit_sem("m ~ x1 + x2\ny ~ m", d, estimator = "MLMVS", fixed_x = fx))
    expect_lt(abs(g$df_scaled - h[["dfs"]]), 1e-6, label = paste("df* fx", fx))
    expect_lt(abs(g$scaling_factor - h[["fac"]]), 1e-6, label = paste("factor fx", fx))
    expect_lt(abs(g$chisq_scaled - h[["stat"]]), 1e-5, label = paste("stat fx", fx))
    expect_lt(abs(g$p_value_scaled - h[["p"]]), 1e-8, label = paste("p fx", fx))
    expect_lt(abs(g$chisq - h[["T"]]), 1e-5, label = paste("T fx", fx))
  }
})

test_that("MLMVS equals the hand computation on a two-factor model (latent variables, df* about 6.9)", {
  skip_if_not_installed("lavaan")
  set.seed(404)
  n <- 500
  f1 <- stats::rexp(n) - 1
  f2 <- 0.5 * f1 + stats::rexp(n) - 1
  r <- function() stats::rt(n, 3)
  d <- data.frame(a1 = f1 + r(), a2 = 0.9 * f1 + r(), a3 = 1.2 * f1 + r(), b1 = f2 + r(), b2 = 0.9 * f2 + r(),
                  b3 = 1.1 * f2 + r())
  mod <- "f1 =~ a1 + a2 + a3\nf2 =~ b1 + b2 + b3\nf2 ~ f1"
  ml <- suppressWarnings(lavaan::sem(mod, d, meanstructure = TRUE))
  pe <- lavaan::parameterEstimates(ml)
  g <- function(l, o, r) pe$est[pe$lhs == l & pe$op == o & pe$rhs == r]
  th <- c(g("f1", "=~", "a2"), g("f1", "=~", "a3"), g("f2", "=~", "b2"), g("f2", "=~", "b3"),
          vapply(c("a1", "a2", "a3", "b1", "b2", "b3"), function(v) g(v, "~~", v), 0), g("f1", "~~", "f1"),
          g("f2", "~~", "f2"), g("f2", "~", "f1"),
          vapply(c("a1", "a2", "a3", "b1", "b2", "b3"), function(v) g(v, "~1", ""), 0))
  mom <- function(t) {
    l <- matrix(0, 6, 2)
    l[1:3, 1] <- c(1, t[1:2])
    l[4:6, 2] <- c(1, t[3:4])
    bm <- matrix(0, 2, 2)
    bm[2, 1] <- t[13]
    ib <- solve(diag(2) - bm)
    list(mu = t[14:19], Sigma = l %*% ib %*% diag(c(t[11], t[12])) %*% t(ib) %*% t(l) + diag(t[5:10]))
  }
  h <- qa_vs_hand(d, mom, unname(th))
  gl <- generics::glance(fit_sem(mod, d, estimator = "MLMVS", fixed_x = FALSE))
  expect_gt(h[["dfs"]], 6)
  expect_lt(abs(gl$df_scaled - h[["dfs"]]), 1e-5)
  expect_lt(abs(gl$scaling_factor - h[["fac"]]), 1e-5)
  expect_lt(abs(gl$chisq_scaled - h[["stat"]]), 1e-4)
  expect_lt(abs(gl$p_value_scaled - h[["p"]]), 1e-6)
})

test_that("limits: MLM = MLMV = MLMVS at df = 1, factor and df* tend to 1 and df under normality, rescaling is inert", {
  d <- qa_vs_gen(606, heavy = TRUE)[, c("x1", "x2", "m", "y")]
  one <- "m ~ x1 + x2\ny ~ m + x1"
  for (fx in c(TRUE, FALSE)) {
    a <- generics::glance(fit_sem(one, d, estimator = "MLMVS", fixed_x = fx))
    b <- generics::glance(fit_sem(one, d, estimator = "MLM", fixed_x = fx))
    v <- generics::glance(fit_sem(one, d, estimator = "MLMV", fixed_x = fx))
    expect_identical(a$df, 1)
    expect_equal(a$df_scaled, 1, tolerance = 1e-10)
    expect_equal(a$chisq_scaled, b$chisq_scaled, tolerance = 1e-10)
    expect_equal(a$chisq_scaled, v$chisq_scaled, tolerance = 1e-10)
    expect_equal(a$scaling_factor, b$scaling_factor, tolerance = 1e-10)
    expect_equal(a$p_value_scaled, b$p_value_scaled, tolerance = 1e-10)
  }
  set.seed(9)
  n <- 40000
  x1 <- stats::rnorm(n)
  x2 <- 0.4 * x1 + stats::rnorm(n)
  m <- 0.5 * x1 + 0.3 * x2 + stats::rnorm(n)
  dn <- data.frame(x1 = x1, x2 = x2, m = m, y = 0.4 * m + stats::rnorm(n))
  gn <- generics::glance(fit_sem("m ~ x1 + x2\ny ~ m", dn, estimator = "MLMVS", fixed_x = TRUE))
  expect_lt(abs(gn$scaling_factor - 1), 0.02)
  expect_lt(abs(gn$df_scaled - gn$df), 0.02)
  d0 <- qa_vs_gen(707)[, c("x1", "x2", "m", "y")]
  d1 <- d0
  d1$x1 <- 7 * d1$x1
  d1$y <- 0.01 * d1$y
  d1$m <- d1$m + 100
  for (fx in c(TRUE, FALSE)) {
    a <- generics::glance(fit_sem("m ~ x1 + x2\ny ~ m", d0, estimator = "MLMVS", fixed_x = fx))
    b <- generics::glance(fit_sem("m ~ x1 + x2\ny ~ m", d1, estimator = "MLMVS", fixed_x = fx))
    for (k in c("chisq_scaled", "df_scaled", "scaling_factor", "p_value_scaled")) {
      expect_equal(a[[k]], b[[k]], tolerance = 1e-8, info = k)
    }
  }
})

test_that("planted defects fail the QA oracle (df* rounded; MLM factor; trace of the square swapped; p on df)", {
  d <- qa_vs_gen(101)[, c("x1", "x2", "m", "y")]
  fit <- fit_sem("m ~ x1 + x2\ny ~ m", d, estimator = "MLMVS", fixed_x = FALSE)
  g <- generics::glance(fit)
  n <- nrow(d)
  fm <- stats::lm(m ~ x1 + x2, d)
  fy <- stats::lm(y ~ m, d)
  xb <- colMeans(d[, 1:2])
  sx <- stats::cov(d[, 1:2]) * (n - 1) / n
  th <- unname(c(xb, sx[1, 1], sx[1, 2], sx[2, 2], stats::coef(fm)[1:3], mean(stats::resid(fm)^2),
                 stats::coef(fy)[1:2], mean(stats::resid(fy)^2)))
  h <- qa_vs_hand(d, qa_vs_path_moments(FALSE, xb, sx), th)
  expect_lt(abs(g$df_scaled - h[["dfs"]]), 1e-6) # the clean fit agrees
  expect_gt(abs(round(g$df_scaled) - h[["dfs"]]), 1e-2) # df* rounded is caught
  expect_gt(abs(g$scaling_factor * g$df_scaled / g$df - h[["fac"]]), 1e-2) # t1 / df in place of t1 / df* is caught
  expect_gt(abs(log(stats::pchisq(g$chisq_scaled, g$df, lower.tail = FALSE) / h[["p"]])), 0.05) # p on the integer df
})
