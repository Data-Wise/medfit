# Independent oracle QA for estimator = "MLMV" (plan M3): cells the implementer did not use, a hand scaled-and-shifted
# computation that shares no code with R/ (own Gamma, central-difference Jacobian, own duplication matrix,
# eigenvalues of U Gamma as the cross-check of tr((U Gamma)^2)), the metamorphic invariances, the refusal families and
# planted defects inside the engine. Oracle: lavaan 0.7-3 estimator = "MLMV" at 1e-5 (the statistic relative to
# max(1, lavaan's)).

skip_unless_local()  # local-only tier (CLAUDE.md): about 2 to 6 s, so not in the hosted smoke subset

qa_mlmv_t3 <- function(n) stats::rt(n, 3) * 0.8

qa_mlmv_chain_data <- function(n = 320, seed = 888001) {
  set.seed(seed)
  x <- stats::rexp(n) - 1
  z <- stats::rt(n, 5)
  m1 <- 0.5 * x + qa_mlmv_t3(n)
  m2 <- 0.3 * x + 0.2 * m1 + (stats::rchisq(n, 2) - 2) / 2
  y <- 0.4 * m1 + 0.3 * m2 + 0.1 * x + 0.2 * z + qa_mlmv_t3(n) * (1 + 0.6 * abs(x))
  data.frame(x = x, z = z, m1 = m1, m2 = m2, y = y)
}

qa_mlmv_cells <- function() {
  dg <- qa_mlmv_chain_data()
  set.seed(888002)
  n <- 260
  xb <- stats::rbinom(n, 1, 0.5)
  w <- stats::rnorm(n)
  mb <- 0.6 * xb + 0.3 * w + stats::rexp(n) - 1
  db <- data.frame(x = xb, w = w, m = mb, y = 0.5 * mb + 0.2 * xb + 0.1 * w + qa_mlmv_t3(n))
  set.seed(888003)
  n <- 320
  x <- stats::rnorm(n)
  f <- 0.5 * x + stats::rt(n, 4) * 0.7
  dl <- data.frame(x = x, y1 = f + qa_mlmv_t3(n), y2 = 0.8 * f + stats::rexp(n) - 1,
                   y3 = 1.2 * f + stats::rt(n, 5) * 0.6, w = 0.4 * f + qa_mlmv_t3(n))
  set.seed(888004)
  n <- 60
  xs <- stats::rnorm(n)
  ms <- 0.5 * xs + stats::rt(n, 3)
  ds <- data.frame(x = xs, m = ms, y = 0.4 * ms + 0.2 * xs + stats::rexp(n) - 1)
  list(
    over = list("m1 ~ x\nm2 ~ x\ny ~ m1 + m2", dg), chain = list("m1 ~ x\nm2 ~ m1 + x\ny ~ m2", dg),
    equal = list("m1 ~ a*x\nm2 ~ a*x\ny ~ m1 + m2", dg),
    eqrow = list("m1 ~ a*x\nm2 ~ c*x + m1\ny ~ m1 + m2\na == c", dg),
    nomean = list("m1 ~ x\nm2 ~ m1\ny ~ m2 + x", dg, FALSE), binary = list("m ~ x + w\ny ~ m + x", db),
    latent = list("f =~ y1 + y2 + y3\nf ~ x\nw ~ f", dl), small60 = list("m ~ x\ny ~ m", ds)
  )
}

# Largest gaps to lavaan's MLMV: estimates, SEs, factor (1/a), shift (b), statistic (relative), p-value, the two traces.
qa_mlmv_gaps <- function(model, d, fx, ms = TRUE) {
  fit <- fit_sem(model, d, estimator = "MLMV", fixed_x = fx, meanstructure = ms)
  ref <- suppressWarnings(lavaan::sem(model, d, estimator = "MLMV", fixed.x = fx, meanstructure = ms))
  keep <- !duplicated(names(lavaan::coef(ref)))
  nm <- names(lavaan::coef(ref))[keep]
  stopifnot(setequal(nm, names(coef(fit))), length(nm) == length(names(coef(fit))))
  g <- generics::glance(fit)
  tt <- lavaan::lavInspect(ref, "test")$scaled.shifted
  c(est = max(abs(coef(fit)[nm] - lavaan::coef(ref)[keep])),
    se = max(abs(sqrt(diag(vcov(fit)))[nm] - sqrt(diag(lavaan::vcov(ref)))[keep])),
    factor = abs(g$scaling_factor - tt$scaling.factor), shift = abs(g$shift_parameter - tt$shift.parameter),
    scaled = abs(g$chisq_scaled - tt$stat) / max(1, tt$stat), p = abs(g$p_value_scaled - tt$pvalue),
    tr1 = abs(fit@diagnostics$mlmv$trace_ug - tt$trace.UGamma),
    tr2 = abs(fit@diagnostics$mlmv$trace_ug2 - tt$trace.UGamma2),
    df = abs(g$df - tt$df))
}

test_that("MLMV equals lavaan's MLMV on new data: binary treatment, latent, `==` row, no means, n = 60 (1e-5)", {
  skip_if_not_installed("lavaan")
  cells <- qa_mlmv_cells()
  for (nm in names(cells)) {
    for (fx in c(TRUE, FALSE)) {
      cell <- cells[[nm]]
      gp <- qa_mlmv_gaps(cell[[1]], cell[[2]], fx, if (length(cell) > 2) cell[[3]] else TRUE)
      info <- sprintf("%s fixed_x = %s", nm, fx)
      expect_true(all(gp[c("est", "se", "factor", "shift", "scaled", "p")] < 1e-5), info = info)
      expect_true(all(gp[c("tr1", "tr2")] < 1e-4), info = sprintf("%s traces, fixed_x = %s", nm, fx))
      expect_equal(gp[["df"]], 0)
    }
  }
})

test_that("MLMV differs from MLM in the statistic where df > 1 (a swap shows) and equals it at df = 1", {
  cells <- qa_mlmv_cells()
  stat <- function(est, cell, fx) {
    g <- generics::glance(fit_sem(cell[[1]], cell[[2]], estimator = est, fixed_x = fx))
    c(g$chisq_scaled, g$p_value_scaled)
  }
  for (fx in c(TRUE, FALSE)) {
    for (nm in c("over", "chain", "latent")) {
      expect_gt(abs(stat("MLMV", cells[[nm]], fx)[1L] - stat("MLM", cells[[nm]], fx)[1L]), 0.1)
    }
    # at df = 1 the shift makes a T + b equal to the Satorra-Bentler T / c (tr((U Gamma)^2) = tr(U Gamma)^2)
    expect_equal(stat("MLMV", cells$small60, fx), stat("MLM", cells$small60, fx), tolerance = 1e-9)
  }
})

test_that("MLMV keeps ML's numbers and MLM's covariance bit for bit; the shift column is MLMV's alone", {
  d <- qa_mlmv_chain_data(200, 5151)
  for (mod in c("m1 ~ x\nm2 ~ m1 + x\ny ~ m2", "m1 ~ a*x\nm2 ~ a*x\ny ~ m1 + m2")) {
    for (fx in c(TRUE, FALSE)) {
      mv <- fit_sem(mod, d, estimator = "MLMV", fixed_x = fx)
      ml <- fit_sem(mod, d, fixed_x = fx)
      mm <- fit_sem(mod, d, estimator = "MLM", fixed_x = fx)
      expect_identical(mv@theta, ml@theta)
      expect_identical(mv@f, ml@f)
      expect_identical(mv@vcov, mm@vcov)
      expect_identical(stats::logLik(mv), stats::logLik(ml))
      expect_identical(stats::AIC(mv), stats::AIC(ml))
      expect_identical(stats::BIC(mv), stats::BIC(ml))
      gv <- generics::glance(mv)
      expect_identical(gv[names(generics::glance(ml))], generics::glance(ml))
      expect_identical(names(gv), c("nobs", "npar", "df", "chisq", "p_value", "chisq_scaled", "scaling_factor",
                                    "p_value_scaled", "shift_parameter", "logLik", "AIC", "BIC", "fixed_x"))
      for (est in c("ML", "MLR", "MLF", "MLM")) {
        expect_false("shift_parameter" %in% names(generics::glance(fit_sem(mod, d, estimator = est, fixed_x = fx))))
      }
    }
  }
})

# ---- the hand scaled-and-shifted computation: no code from R/, no lavaan, not the M0 probe ---------------
qa_mlmv_hand <- function(d, fx) {
  x_mat <- as.matrix(d)
  n <- nrow(x_mat)
  vh <- function(s) s[lower.tri(s, diag = TRUE)]
  mom <- function(p) {
    b <- matrix(0, 4, 4)
    b[3, 1] <- p[["a1"]]
    b[3, 2] <- p[["a2"]]
    b[4, 3] <- p[["b"]]
    ps <- matrix(0, 4, 4)
    ps[1, 1] <- p[["vx1"]]
    ps[2, 2] <- p[["vx2"]]
    ps[1, 2] <- ps[2, 1] <- p[["cx"]]
    ps[3, 3] <- p[["vm"]]
    ps[4, 4] <- p[["vy"]]
    ib <- solve(diag(4) - b)
    list(mu = drop(ib %*% c(p[["mx1"]], p[["mx2"]], p[["im"]], p[["iy"]])), s = ib %*% ps %*% t(ib))
  }
  mvec <- function(p) {
    o <- mom(p)
    c(o$mu, vh(o$s))
  }
  lo <- which(lower.tri(diag(4), diag = TRUE), arr.ind = TRUE)
  dup <- matrix(0, 16, nrow(lo))
  for (k in seq_len(nrow(lo))) {
    dup[(lo[k, 2] - 1) * 4 + lo[k, 1], k] <- 1
    dup[(lo[k, 1] - 1) * 4 + lo[k, 2], k] <- 1
  }
  fit <- fit_sem("m ~ x1 + x2\ny ~ m", d, estimator = "MLMV", fixed_x = fx, meanstructure = TRUE)
  nmp <- c(a1 = "m~x1", a2 = "m~x2", b = "y~m", vm = "m~~m", vy = "y~~y", vx1 = "x1~~x1", vx2 = "x2~~x2", cx = "x1~~x2",
           mx1 = "x1~1", mx2 = "x2~1", im = "m~1", iy = "y~1")
  th <- coef(fit)
  p <- stats::setNames(vapply(names(nmp), function(k) {
    if (nmp[[k]] %in% names(th)) th[[nmp[[k]]]] else NA_real_
  }, 0), names(nmp))
  xm <- colMeans(x_mat[, 1:2])
  xc <- crossprod(sweep(x_mat[, 1:2], 2, xm)) / n
  if (fx) {
    p[c("mx1", "mx2", "vx1", "vx2", "cx")] <- c(xm, xc[1, 1], xc[2, 2], xc[1, 2])
  }
  free <- if (fx) c("a1", "a2", "b", "vm", "vy", "im", "iy") else names(nmp)
  mnames <- c(paste0("mu", 1:4), paste0("s", lo[, 1], lo[, 2]))
  keep <- if (fx) !(mnames %in% c("mu1", "mu2", "s11", "s21", "s22")) else rep(TRUE, length(mnames))
  jac <- vapply(free, function(k) {
    h <- 1e-6 * max(1, abs(p[[k]]))
    up <- p
    dn <- p
    up[[k]] <- up[[k]] + h
    dn[[k]] <- dn[[k]] - h
    (mvec(up) - mvec(dn)) / (2 * h)
  }, numeric(14))[keep, , drop = FALSE]
  o <- mom(p)
  si <- solve(o$s)
  w_full <- matrix(0, 14, 14)
  w_full[1:4, 1:4] <- si
  w_full[5:14, 5:14] <- 0.5 * t(dup) %*% kronecker(si, si) %*% dup
  w <- w_full[keep, keep]
  zbar <- colMeans(x_mat)
  gcase <- function(z_mat) t(apply(z_mat, 1, function(z) c(z, vh(tcrossprod(z - zbar)))))
  gm <- gcase(x_mat)
  if (fx) {
    xd <- cbind(1, x_mat[, 1:2])
    yh <- x_mat
    yh[, 3:4] <- xd %*% solve(crossprod(xd), crossprod(xd, x_mat[, 3:4]))
    gm <- gm - gcase(yh)
  }
  gam <- crossprod(sweep(gm, 2, colMeans(gm))) / n
  gam <- gam[keep, keep]
  u <- w - w %*% jac %*% solve(t(jac) %*% w %*% jac) %*% t(jac) %*% w
  df <- sum(keep) - length(free)
  ug <- u %*% gam
  ev <- Re(eigen(ug, only.values = TRUE)$values)
  tr1 <- sum(diag(ug))
  tr2 <- sum(diag(ug %*% ug))
  a <- sqrt(df / tr2)
  b <- df - a * tr1
  stat <- a * generics::glance(fit)$chisq + b
  list(fit = fit, df = df, tr1 = tr1, tr2 = tr2, a = a, b = b, stat = stat,
       p = stats::pchisq(stat, df, lower.tail = FALSE), eig_tr1 = sum(ev), eig_tr2 = sum(ev^2))
}

test_that("a, b, the statistic and the p-value equal a hand computation with an eigenvalue cross-check (1e-8)", {
  set.seed(31415)
  n <- 170
  x1 <- stats::rexp(n) - 1
  x2 <- 0.3 * x1 + stats::rt(n, 4)
  m <- 0.5 * x1 - 0.3 * x2 + (stats::rchisq(n, 3) - 3) / 2
  y <- 0.6 * m + (stats::rexp(n) - 1) * (1 + 0.5 * abs(x1))
  d <- data.frame(x1 = x1, x2 = x2, m = m, y = y)
  for (fx in c(TRUE, FALSE)) {
    hand <- qa_mlmv_hand(d, fx)
    g <- generics::glance(hand$fit)
    expect_equal(hand$eig_tr1, hand$tr1, tolerance = 1e-10)
    expect_equal(hand$eig_tr2, hand$tr2, tolerance = 1e-10)
    expect_equal(hand$fit@diagnostics$mlmv$trace_ug, hand$tr1, tolerance = 1e-8)
    expect_equal(hand$fit@diagnostics$mlmv$trace_ug2, hand$tr2, tolerance = 1e-8)
    expect_equal(g$scaling_factor, 1 / hand$a, tolerance = 1e-8)
    expect_equal(g$shift_parameter, hand$b, tolerance = 1e-8)
    expect_equal(g$chisq_scaled, hand$stat, tolerance = 1e-8)
    expect_equal(g$p_value_scaled, hand$p, tolerance = 1e-8)
    expect_equal(hand$df, g$df)
    # tr(U Gamma)^2 and tr((U Gamma)^2) are different numbers here, so the cross-check has power
    expect_gt(abs(hand$tr1^2 - hand$tr2) / hand$tr2, 0.2)
  }
})

test_that("MLMV statistic, factor and shift are invariant to order and rescaling; a mean shift leaves them alone", {
  d <- qa_mlmv_chain_data(160, 5151)
  mod <- "m1 ~ x + z\nm2 ~ m1 + x\ny ~ m2"
  cols <- c("scaling_factor", "shift_parameter", "chisq_scaled", "p_value_scaled")
  stat <- function(f) unlist(generics::glance(f)[cols])
  se <- function(f) sqrt(diag(vcov(f)))
  for (fx in c(TRUE, FALSE)) {
    f0 <- fit_sem(mod, d, estimator = "MLMV", fixed_x = fx)
    reordered <- paste(rev(strsplit(mod, "\n")[[1]]), collapse = "\n")
    for (other in list(fit_sem(mod, d[rev(seq_len(nrow(d))), ], estimator = "MLMV", fixed_x = fx),
                       fit_sem(mod, d[, rev(names(d))], estimator = "MLMV", fixed_x = fx),
                       fit_sem(reordered, d, estimator = "MLMV", fixed_x = fx))) {
      expect_equal(stat(other), stat(f0), tolerance = 1e-9)
      expect_equal(se(other)[names(se(f0))], se(f0), tolerance = 1e-9)
    }
    d2 <- d
    d2$y <- 10 * d$y
    d2$x <- 3 * d$x
    expect_equal(stat(fit_sem(mod, d2, estimator = "MLMV", fixed_x = fx)), stat(f0), tolerance = 1e-8)
    expect_equal(stat(fit_sem(mod, d + 1000, estimator = "MLMV", fixed_x = fx)), stat(f0), tolerance = 1e-6)
  }
})

test_that("extract_mediation() effect SEs on an MLMV fit equal lavaan's := SEs under MLMV", {
  skip_if_not_installed("lavaan")
  set.seed(7171)
  n <- 250
  x <- stats::rexp(n) - 1
  m <- 0.5 * x + stats::rchisq(n, 3) / 2 - 1.5
  d <- data.frame(x = x, m = m, y = 0.4 * m + 0.2 * x + (stats::rexp(n) - 1) * (1 + 0.4 * abs(x)))
  syn <- "m ~ a*x\ny ~ b*m + cp*x"
  labels <- c(nie = "ab", nde = "nde", te = "te")
  for (fx in c(TRUE, FALSE)) {
    fm <- fit_mediation(model = syn, data = d, treatment = "x", mediator = "m", engine = "sem",
                        engine_args = list(estimator = "MLMV", fixed_x = fx))
    ref <- suppressWarnings(lavaan::sem(paste0(syn, "\nab := a*b\nnde := cp\nte := ab + cp"), d, estimator = "MLMV",
                                        fixed.x = fx, meanstructure = TRUE))
    pe <- lavaan::parameterEstimates(ref)
    tt <- generics::tidy(fm)
    for (eff in names(labels)) {
      row <- pe[pe$label == labels[[eff]], ]
      expect_equal(tt$std_error[tt$term == eff], row$se[1], tolerance = 1e-6)
      expect_equal(tt$estimate[tt$term == eff], row$est[1], tolerance = 1e-6)
    }
  }
})

test_that("MLMV refusals are classed in their own family and the family does not overlap the others", {
  set.seed(808)
  n <- 150
  x <- stats::rexp(n) - 1
  z <- 0.4 * x + stats::rnorm(n)
  m1 <- 0.5 * x + stats::rexp(n) - 1
  d <- data.frame(x = x, z = z, m1 = m1, y = 0.4 * m1 + 0.1 * x + stats::rexp(n) - 1, w = stats::runif(n, 0.5, 2))
  base <- "m1 ~ x + z\ny ~ m1 + x"
  reqs <- list(
    information = list(base, information = "expected"), se_type = list(base, se_type = "sandwich"),
    weights = list(base, weights = d$w), constraints = list("m1 ~ a*x\ny ~ b*m1\nab := a*b\nab == 0.1"),
    bounds = list("m1 ~ x\ny ~ m1 + x\nm1 ~~ lower(5)*m1"), fixed_x = list(base, fixed_x = "x"),
    product = list("m1 ~ x\ny ~ m1 + x + x:m1")
  )
  for (nm in names(reqs)) {
    req <- reqs[[nm]]
    err <- tryCatch(do.call(fit_sem, c(list(req[[1L]], d, estimator = "MLMV"), req[-1L])), error = identity)
    expect_s3_class(err, paste0("medfit_error_mlmv_", nm))
    expect_s3_class(err, "medfit_error_mlmv")
    expect_false(any(c("medfit_error_mlm", "medfit_error_mlf", "medfit_error_mlr") %in% class(err)), info = nm)
    txt <- conditionMessage(err)
    expect_false(grepl("se_type = \"mlm", txt) || grepl("firstorder", txt), info = nm)
    expect_match(conditionMessage(err), "MLMV", fixed = TRUE)
    # the same request under MLM stays in MLM's family
    mm <- tryCatch(do.call(fit_sem, c(list(req[[1L]], d, estimator = "MLM"), req[-1L])), error = identity)
    expect_false("medfit_error_mlmv" %in% class(mm), info = nm)
  }
  # advice that works: the fixed-set refusal names options that fit, the product refusal names estimator = "MLR"
  expect_no_error(fit_sem(base, d, estimator = "MLMV", fixed_x = TRUE))
  expect_no_error(fit_sem(base, d, estimator = "MLMV", fixed_x = FALSE))
  expect_no_error(fit_sem(base, d, estimator = "MLMV", fixed_x = c("z", "x")))
  expect_no_error(suppressWarnings(fit_sem("m1 ~ x\ny ~ m1 + x + x:m1", d, estimator = "MLR")))
  # the restricted-block product warning names MLMV and advises MLR
  msgs <- character()
  withCallingHandlers(
    fit_sem("y ~ x + z + x:z\nx ~~ 0*z", d, estimator = "MLMV", fixed_x = FALSE),
    warning = function(w) {
      msgs <<- c(msgs, conditionMessage(w))
      invokeRestart("muffleWarning")
    }
  )
  expect_length(msgs, 1L)
  expect_match(msgs, "estimator = \"MLMV\"", fixed = TRUE)
  expect_match(msgs, "estimator = \"MLR\"", fixed = TRUE)
  expect_false(grepl("firstorder|se_type = \"mlm|se_type = \"sandwich\"", msgs))
})

test_that("anova() and mbco_sem() on MLMV fits are the plain ML results, as for MLM", {
  d <- qa_mlmv_chain_data(200, 5)
  mod1 <- "m1 ~ x\ny ~ m1 + x"
  mod0 <- "m1 ~ x\ny ~ m1"
  num <- function(a) unname(as.matrix(as.data.frame(a)))
  expect_warning(anova(fit_sem(mod0, d, estimator = "MLMV"), fit_sem(mod1, d, estimator = "MLMV")),
                 class = "medfit_warning_robust_difference")  # the caveat, plan D9
  expect_equal(num(suppressWarnings(anova(fit_sem(mod0, d, estimator = "MLMV"), fit_sem(mod1, d, estimator = "MLMV")),
                                    classes = "medfit_warning_robust_difference")),
               num(anova(fit_sem(mod0, d), fit_sem(mod1, d))), tolerance = 1e-12)
  syn <- "m1 ~ a*x\ny ~ b*m1 + x"
  tst <- suppressWarnings(mbco_sem(fit_sem(syn, d, estimator = "MLMV"), a = "a", b = "b"))
  ref <- suppressWarnings(mbco_sem(fit_sem(syn, d), a = "a", b = "b"))
  expect_equal(unlist(tst[c("statistic", "p.value")]), unlist(ref[c("statistic", "p.value")]), tolerance = 1e-8)
})

test_that("planted defects inside the engine fail the lavaan oracle", {
  skip_if_not_installed("lavaan")
  cells <- qa_mlmv_cells()
  gap <- function(nm, fx = FALSE) {
    g <- suppressWarnings(qa_mlmv_gaps(cells[[nm]][[1]], cells[[nm]][[2]], fx))
    max(g[c("se", "factor", "shift", "scaled", "p")])
  }
  expect_lt(gap("chain"), 1e-5)
  mocked <- function(name, pattern, replacement, cell = "chain", na_caught = FALSE) {
    fn <- sem_mutate(get(name, envir = asNamespace("medfit")), pattern, replacement)
    out <- NULL
    local({
      do.call(testthat::local_mocked_bindings, stats::setNames(list(fn), name))
      out <<- gap(cell)
    })
    # a defect that makes the scaling numerically impossible turns the statistic into NA (the degenerate guard,
    # `.sem_mlfamily_degenerate()`): the gap to lavaan is then undefined. That counts as caught only where the
    # caller says so (`na_caught`), against the finite oracle asserted above; every other defect must show a finite
    # gap, so the real statistic is still compared with lavaan's.
    if (is.na(out) && na_caught) Inf else out
  }
  rec <- ".sem_mlmv_record"
  stat_old <- "mlmv$chisq_scaled <- scale * chisq + shift"
  # (1) tr(U Gamma)^2 in place of tr((U Gamma)^2)
  expect_gt(mocked(rec, "trace_ug2 <- sum(ug * t(ug))", "trace_ug2 <- trace_ug^2"), 1e-3)
  # (2) a and b swapped in a T + b
  expect_gt(mocked(rec, stat_old, "mlmv$chisq_scaled <- shift * chisq + scale"), 1e-3)
  # (3) the shift added with the wrong sign
  expect_gt(mocked(rec, stat_old, "mlmv$chisq_scaled <- scale * chisq - shift"), 1e-3)
  # (4) the p-value on the Satterthwaite df tr(U Gamma)^2 / tr((U Gamma)^2) instead of df
  p_old <- "mlmv$p_value_scaled <- stats::pchisq(mlmv$chisq_scaled, df = df, lower.tail = FALSE)"
  p_new <- paste0("mlmv$p_value_scaled <- stats::pchisq(mlmv$chisq_scaled, df = trace_ug^2/trace_ug2, ",
                  "lower.tail = FALSE)")
  expect_gt(mocked(rec, p_old, p_new, "latent"), 1e-3)
  # (5) the Satorra-Bentler statistic reported in place of the scaled-and-shifted one
  expect_gt(mocked(rec, stat_old, "mlmv$chisq_scaled <- chisq/(trace_ug/df)"), 1e-3)
  # (6) the factor reported as a, not 1 / a
  expect_gt(mocked(rec, "mlmv$scaling_factor <- 1/scale", "mlmv$scaling_factor <- scale"), 1e-3)
  # (7) the (D'WD)^-1 term of U Gamma left out
  expect_gt(mocked(rec, "ug <- pt$w %*% pt$gamma - wd %*% ((pt$n * model_fit@vcov) %*% crossprod(wd, pt$gamma))",
                   "ug <- pt$w %*% pt$gamma", na_caught = TRUE), 1e-3)
  # (8) the robust covariance used where the model-based one belongs in U
  expect_gt(mocked(rec, "(pt$n * model_fit@vcov)", "(pt$n * fit@vcov)", na_caught = TRUE), 1e-3)
  # (9) the partial fixed_x refusal not applied to MLMV: the subset fits instead of being refused
  d <- qa_mlmv_chain_data(150, 9)
  subset_fit <- function() fit_sem("m1 ~ x + z\nm2 ~ m1 + x\ny ~ m2", d, estimator = "MLMV", fixed_x = "x")
  expect_s3_class(tryCatch(subset_fit(), error = identity), "medfit_error_mlmv_fixed_x")
  fn <- sem_mutate(medfit:::.sem_mlm_check_fixed_x, "if (!se_type %in% c(\"mlm\", \"mlmv\", \"mlmvs\")) {",
                   "if (!identical(se_type, \"mlm\")) {")
  testthat::local_mocked_bindings(.sem_mlm_check_fixed_x = fn)
  # the wrong scaling this lets through may be flagged degenerate (a classed warning); the fit still returns
  expect_s3_class(suppressWarnings(subset_fit(), classes = "medfit_warning_mlfamily_degenerate"), "medfit::SEMFit")
})
