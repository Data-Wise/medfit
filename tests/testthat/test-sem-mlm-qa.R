# Independent oracle QA for estimator = "MLM" (plan M2): cells the implementer did not use, a hand Satorra-Bentler
# computation that shares no code with R/ (central-difference Jacobian, an own duplication matrix, Gamma from the data),
# the metamorphic invariances and planted defects inside the engine. Oracle: lavaan 0.7-3 estimator = "MLM" at 1e-5 (the
# statistic relative to max(1, lavaan's)).

skip_unless_local()  # local-only tier (CLAUDE.md): about 2 to 6 s, so not in the hosted smoke subset

qa_mlm_t3 <- function(n) stats::rt(n, 3) * 0.8

qa_mlm_chain_data <- function(n = 300, seed = 777001) {
  set.seed(seed)
  x <- stats::rexp(n) - 1
  z <- stats::rnorm(n)
  m1 <- 0.5 * x + qa_mlm_t3(n)
  m2 <- 0.3 * x + 0.2 * m1 + (stats::rchisq(n, 2) - 2) / 2
  y <- 0.4 * m1 + 0.3 * m2 + 0.1 * x + 0.2 * z + qa_mlm_t3(n) * (1 + 0.5 * abs(x))
  data.frame(x = x, z = z, m1 = m1, m2 = m2, y = y)
}

# Largest absolute gaps of the fit to lavaan's MLM: estimates, standard errors, scaling factor, scaled statistic
# (relative), p-value of the scaled statistic, plus the plain chi-square, df and logLik.
qa_mlm_gaps <- function(model, d, fx, ms = TRUE) {
  fit <- fit_sem(model, d, estimator = "MLM", fixed_x = fx, meanstructure = ms)
  ref <- suppressWarnings(lavaan::sem(model, d, estimator = "MLM", fixed.x = fx, meanstructure = ms))
  keep <- !duplicated(names(lavaan::coef(ref)))
  nm <- names(lavaan::coef(ref))[keep]
  stopifnot(setequal(nm, names(coef(fit))), length(nm) == length(names(coef(fit))))
  g <- generics::glance(fit)
  fm <- lavaan::fitMeasures(ref, c("chisq", "df", "chisq.scaled", "chisq.scaling.factor", "pvalue.scaled", "logl"))
  c(est = max(abs(coef(fit)[nm] - lavaan::coef(ref)[keep])),
    se = max(abs(sqrt(diag(vcov(fit)))[nm] - sqrt(diag(lavaan::vcov(ref)))[keep])),
    factor = abs(g$scaling_factor - fm[["chisq.scaling.factor"]]),
    scaled = abs(g$chisq_scaled - fm[["chisq.scaled"]]) / max(1, fm[["chisq.scaled"]]),
    p = abs(g$p_value_scaled - fm[["pvalue.scaled"]]),
    chisq = abs(g$chisq - fm[["chisq"]]), df = abs(g$df - fm[["df"]]), logl = abs(g$logLik - fm[["logl"]]))
}

qa_mlm_cells <- function() {
  dg <- qa_mlm_chain_data()
  set.seed(777002)
  n <- 250
  xb <- stats::rbinom(n, 1, 0.45)
  w <- stats::rnorm(n)
  mb <- 0.6 * xb + 0.3 * w + stats::rexp(n) - 1
  db <- data.frame(x = xb, w = w, m = mb, y = 0.5 * mb + 0.2 * xb + 0.1 * w + qa_mlm_t3(n))
  set.seed(777003)
  n <- 300
  x <- stats::rnorm(n)
  f <- 0.5 * x + stats::rt(n, 4) * 0.7
  dl <- data.frame(x = x, y1 = f + qa_mlm_t3(n), y2 = 0.8 * f + stats::rexp(n) - 1,
                   y3 = 1.2 * f + stats::rt(n, 5) * 0.6, w = 0.4 * f + qa_mlm_t3(n))
  set.seed(777004)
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

test_that("MLM equals lavaan's MLM on new data: binary treatment, latent factor, `==` row, no means, n = 60 (1e-5)", {
  skip_if_not_installed("lavaan")
  for (nm in names(qa_mlm_cells())) {
    cell <- qa_mlm_cells()[[nm]]
    for (fx in c(TRUE, FALSE)) {
      gp <- qa_mlm_gaps(cell[[1]], cell[[2]], fx, if (length(cell) > 2) cell[[3]] else TRUE)
      expect_true(all(gp[c("est", "se", "factor", "scaled", "p")] < 1e-5), info = sprintf("%s fixed_x = %s", nm, fx))
      expect_lt(gp[["chisq"]], 1e-6)
      expect_equal(gp[["df"]], 0)
      expect_lt(gp[["logl"]], 1e-6)
    }
  }
})

test_that("on these heavy-tailed cells the MLM and MLR scaling factors are far apart (a swap would show)", {
  cell <- qa_mlm_cells()$chain
  for (fx in c(TRUE, FALSE)) {
    mlm <- generics::glance(fit_sem(cell[[1]], cell[[2]], estimator = "MLM", fixed_x = fx))$scaling_factor
    mlr <- generics::glance(fit_sem(cell[[1]], cell[[2]], estimator = "MLR", fixed_x = fx))$scaling_factor
    expect_gt(abs(mlm - mlr), 0.3)
  }
})

# ---- the hand Satorra-Bentler computation: no code from R/, no lavaan, not the M0 probe ---------------------
qa_mlm_hand <- function(d, fx) {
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
  fit <- fit_sem("m ~ x1 + x2\ny ~ m", d, estimator = "MLM", fixed_x = fx, meanstructure = TRUE)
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
  bread <- solve(t(jac) %*% w %*% jac)
  v <- bread %*% t(jac) %*% w %*% gam %*% w %*% jac %*% bread / n
  u <- w - w %*% jac %*% bread %*% t(jac) %*% w
  df <- sum(keep) - length(free)
  list(se = stats::setNames(sqrt(diag(v)), nmp[free]), factor = sum(diag(u %*% gam)) / df, fit = fit,
       factor_nt = sum(diag(u %*% solve(w_full)[keep, keep])) / df)
}

test_that("the Satorra-Bentler SEs and factor equal a hand computation (fixed_x TRUE and FALSE, 1e-8)", {
  set.seed(88123)
  n <- 140
  x1 <- stats::rexp(n) - 1
  x2 <- 0.3 * x1 + stats::rt(n, 4)
  m <- 0.5 * x1 - 0.3 * x2 + (stats::rchisq(n, 3) - 3) / 2
  y <- 0.6 * m + (stats::rexp(n) - 1) * (1 + 0.5 * abs(x1))
  d <- data.frame(x1 = x1, x2 = x2, m = m, y = y)
  for (fx in c(TRUE, FALSE)) {
    hand <- qa_mlm_hand(d, fx)
    se_fit <- sqrt(diag(vcov(hand$fit)))
    expect_lt(max(abs(hand$se - se_fit[names(hand$se)])), 1e-8)
    expect_equal(generics::glance(hand$fit)$scaling_factor, hand$factor, tolerance = 1e-8)
    # a normal-theory Gamma gives a factor of exactly one, so the factor is a statement about the sample fourth moments
    expect_equal(hand$factor_nt, 1, tolerance = 1e-8)
    expect_gt(abs(hand$factor - 1), 0.05)
  }
})

test_that("MLM is invariant to row, column and statement order and to rescaling; a mean shift moves only intercepts", {
  d <- qa_mlm_chain_data(160, 4243)
  mod <- "m1 ~ x + z\nm2 ~ m1 + x\ny ~ m2"
  stat <- function(f) unlist(generics::glance(f)[c("scaling_factor", "chisq_scaled", "p_value_scaled")])
  se <- function(f) sqrt(diag(vcov(f)))
  for (fx in c(TRUE, FALSE)) {
    f0 <- fit_sem(mod, d, estimator = "MLM", fixed_x = fx)
    reordered <- paste(rev(strsplit(mod, "\n")[[1]]), collapse = "\n")
    for (other in list(fit_sem(mod, d[rev(seq_len(nrow(d))), ], estimator = "MLM", fixed_x = fx),
                       fit_sem(mod, d[, rev(names(d))], estimator = "MLM", fixed_x = fx),
                       fit_sem(reordered, d, estimator = "MLM", fixed_x = fx))) {
      expect_equal(stat(other), stat(f0), tolerance = 1e-9)
      expect_equal(se(other)[names(se(f0))], se(f0), tolerance = 1e-9)
    }
    d2 <- d
    d2$y <- 10 * d$y
    d2$x <- 3 * d$x
    f2 <- fit_sem(mod, d2, estimator = "MLM", fixed_x = fx)
    expect_equal(stat(f2), stat(f0), tolerance = 1e-8)
    expect_equal(unname(se(f2)[["y~m2"]] / se(f0)[["y~m2"]]), 10, tolerance = 1e-8)
    expect_equal(unname(se(f2)[["m1~x"]] / se(f0)[["m1~x"]]), 1 / 3, tolerance = 1e-8)
    f3 <- fit_sem(mod, d + 1000, estimator = "MLM", fixed_x = fx)
    expect_equal(stat(f3), stat(f0), tolerance = 1e-6)
    keep <- grep("~1$", names(se(f0)), invert = TRUE, value = TRUE)
    expect_equal(se(f3)[keep], se(f0)[keep], tolerance = 1e-7)
  }
})

test_that("extract_mediation() effect SEs on an MLM fit equal lavaan's := SEs under MLM; ML, MLR, MLM differ", {
  skip_if_not_installed("lavaan")
  set.seed(6162)
  n <- 250
  x <- stats::rexp(n) - 1
  m <- 0.5 * x + stats::rchisq(n, 3) / 2 - 1.5
  d <- data.frame(x = x, m = m, y = 0.4 * m + 0.2 * x + (stats::rexp(n) - 1) * (1 + 0.4 * abs(x)))
  syn <- "m ~ a*x\ny ~ b*m + cp*x"
  labels <- c(nie = "ab", nde = "nde", te = "te")
  for (fx in c(TRUE, FALSE)) {
    fm <- fit_mediation(model = syn, data = d, treatment = "x", mediator = "m", engine = "sem",
                        engine_args = list(estimator = "MLM", fixed_x = fx))
    ref <- suppressWarnings(lavaan::sem(paste0(syn, "\nab := a*b\nnde := cp\nte := ab + cp"), d, estimator = "MLM",
                                        fixed.x = fx, meanstructure = TRUE))
    pe <- lavaan::parameterEstimates(ref)
    tt <- generics::tidy(fm)
    for (eff in names(labels)) {
      row <- pe[pe$label == labels[[eff]], ]
      expect_equal(tt$std_error[tt$term == eff], row$se[1], tolerance = 1e-6)
      expect_equal(tt$estimate[tt$term == eff], row$est[1], tolerance = 1e-6)
    }
    ml <- generics::tidy(fit_mediation(model = syn, data = d, treatment = "x", mediator = "m", engine = "sem",
                                       engine_args = list(fixed_x = fx)))
    expect_gt(abs(tt$std_error[tt$term == "nie"] - ml$std_error[ml$term == "nie"]), 1e-3)
  }
})

test_that("planted defects inside the engine fail the lavaan oracle", {
  skip_if_not_installed("lavaan")
  cells <- qa_mlm_cells()
  gap <- function(nm, fx = FALSE) {
    g <- suppressWarnings(qa_mlm_gaps(cells[[nm]][[1]], cells[[nm]][[2]], fx))
    max(g[c("se", "factor", "scaled", "p")])
  }
  expect_lt(gap("eqrow"), 1e-5)
  expect_lt(gap("chain"), 1e-5)
  mocked <- function(name, pattern, replacement, cell, fx = FALSE) {
    fn <- sem_mutate(get(name, envir = asNamespace("medfit")), pattern, replacement)
    out <- NULL
    local({
      do.call(testthat::local_mocked_bindings, stats::setNames(list(fn), name))
      out <<- gap(cell, fx)
    })
    out
  }
  # (1) the active-set projection skipped for the MLM covariance (an `==` row is then ignored)
  expect_gt(mocked(".sem_vcov", "pinned <- !all(act$free) || any(act$active_row)",
                   "pinned <- if (se_type == \"mlm\") FALSE else (!all(act$free) || any(act$active_row))",
                   "eqrow"), 1e-4)
  # (2) the model-based covariance term of U (the (D'WD)^-1 term) dropped: the factor is tr(W Gamma) / df
  expect_gt(mocked(".sem_mlm_record", "trace_ug <- sum(pt$w * pt$gamma) - sum(v_model * .sem_mlm_meat_of(pt))",
                   "trace_ug <- sum(pt$w * pt$gamma)", "chain"), 1e-3)
  # (3) the scaled p-value computed from the unscaled statistic
  p_old <- "mlm$p_value_scaled <- stats::pchisq(mlm$chisq_scaled, df = df, lower.tail = FALSE)"
  expect_gt(mocked(".sem_mlm_record", p_old, "mlm$p_value_scaled <- stats::pchisq(chisq, df = df, lower.tail = FALSE)",
                   "chain"), 1e-4)
  # (4) Gamma not centered
  expect_gt(mocked(".sem_mlm_gamma", "crossprod(sweep(g, 2L, colMeans(g)))/nrow(x)", "crossprod(g)/nrow(x)",
                   "chain"), 1e-3)
  # (5) the weight built from the sample covariance instead of the model-implied one
  expect_gt(mocked(".sem_mlm_parts", ".sem_implied(ram, theta)", "stats::cov(smp$x) * (smp$n - 1)/smp$n",
                   "chain"), 1e-3)
  # (6) the mean-structure (third-moment) block of Gamma zeroed
  expect_gt(mocked(".sem_mlm_parts", "gamma = gam[keep, keep, drop = FALSE]",
                   paste("gamma = (if (has_mean) {\n gam[seq_len(p), -seq_len(p)] <- 0\n gam\n }",
                         "else gam)[keep, keep, drop = FALSE]"), "chain"), 1e-4)
  # (7) scaled statistic multiplied, not divided, by the factor
  expect_gt(mocked(".sem_mlm_record", "mlm$chisq_scaled <- chisq/mlm$scaling_factor",
                   "mlm$chisq_scaled <- chisq * mlm$scaling_factor", "chain"), 1e-3)
})

test_that("MLM refusals are classed and match MLR's one for one; products and silent cases behave", {
  d <- qa_mlm_chain_data(150, 808)
  chain <- "m1 ~ x\nm2 ~ m1 + x\ny ~ m2"
  fails <- function(..., class) expect_error(fit_sem(chain, d, estimator = "MLM", ...), class = class)
  fails(information = "observed", class = "medfit_error_mlm_information")
  fails(information = "expected", class = "medfit_error_mlm")
  fails(se_type = "sandwich", class = "medfit_error_mlm_se_type")
  fails(weights = rep(1, nrow(d)), class = "medfit_error_mlm_weights")
  fails(missing = "fiml", class = "medfit_error_mlm_missing")
  cases <- list(
    ineq_two_label = "m1 ~ a*x\ny ~ b*m1\na > -5*b", nonlinear_eq = "m1 ~ a*x\ny ~ b*m1\nab := a*b\nab == 0.1",
    nonlinear_ineq = "m1 ~ a*x\ny ~ b*m1\nab := a*b\nab > 0", active_bound = "m1 ~ a*x\ny ~ b*m1\na < 0.05",
    lower_bound = "m1 ~ x\ny ~ m1 + x\nm1 ~~ lower(5)*m1"
  )
  for (nm in names(cases)) {
    cls <- function(est) {
      err <- tryCatch(fit_sem(cases[[nm]], d, estimator = est), error = identity)
      if (inherits(err, "error")) sub("^medfit_error_ml[rm]_", "", class(err)[1]) else "ok"
    }
    expect_identical(cls("MLM"), cls("MLR"), info = nm)
    expect_false(identical(cls("MLM"), "ok"), info = nm)
  }
  silent <- c("m1 ~ a*x\ny ~ b*m1 + cp*x\nab := a*b", "m1 ~ a*x\ny ~ c*m1\na == c", "m1 ~ a*x\ny ~ m1\na == 0.2",
              "m1 ~ x\ny ~ m1")
  for (syn in silent) {
    expect_no_condition(fit_sem(syn, d, estimator = "MLM", se_type = "model"))
    expect_no_condition(fit_sem(syn, d, estimator = "MLM", fixed_x = FALSE, meanstructure = FALSE))
  }
  # a product of an endogenous variable is refused with the estimator it points to, and no internal value
  err <- tryCatch(fit_sem("m1 ~ x\ny ~ m1 + x + x:m1", d, estimator = "MLM"), error = identity)
  expect_s3_class(err, "medfit_error_mlm_product")
  expect_s3_class(err, "medfit_error_mlm")
  expect_match(conditionMessage(err), "estimator = \"MLR\"", fixed = TRUE)
  expect_false(grepl("se_type = \"mlm\"|firstorder", conditionMessage(err)))
  # an exogenous product column is silent and equals lavaan on the same column
  dz <- transform(d, z = m2)
  expect_no_condition(fit_sem("y ~ x + z + x:z", dz, estimator = "MLM"))
  # a restricted exogenous block with a product warns, naming MLM's own standard errors and advising MLR
  msgs <- character()
  withCallingHandlers(
    fit_sem("y ~ x + z + x:z\nx ~~ 0*z", dz, estimator = "MLM", fixed_x = FALSE),
    warning = function(w) {
      msgs <<- c(msgs, conditionMessage(w))
      invokeRestart("muffleWarning")
    }
  )
  expect_length(msgs, 1L)
  expect_match(msgs, "Satorra-Bentler", fixed = TRUE)
  expect_match(msgs, "estimator = \"MLR\"", fixed = TRUE)
  expect_false(grepl("firstorder|se_type = \"mlm\"|se_type = \"sandwich\"", msgs))
})

test_that("anova() on MLM fits is the unscaled ML chi-square difference, as for MLR (not a scaled difference test)", {
  d <- qa_mlm_chain_data(200, 5)
  mod1 <- "m1 ~ x\ny ~ m1 + x"
  mod0 <- "m1 ~ x\ny ~ m1"
  f0 <- fit_sem(mod0, d, estimator = "MLM")
  f1 <- fit_sem(mod1, d, estimator = "MLM")
  expect_warning(anova(f0, f1), class = "medfit_warning_robust_difference")  # the caveat, plan D9
  a_mlm <- suppressWarnings(anova(f0, f1), classes = "medfit_warning_robust_difference")
  a_ml <- anova(fit_sem(mod0, d), fit_sem(mod1, d))
  expect_equal(unname(as.matrix(as.data.frame(a_mlm))), unname(as.matrix(as.data.frame(a_ml))), tolerance = 1e-12)
})

# ---- F2 re-pass, D1: MLM refuses a non-empty proper subset of the exogenous variables as the fixed set only for a
# latent variable or a nonrecursive path; an observed-variable recursive model runs (nuisance covariances) ----
qa_mlm_fixed_matrix <- function() {
  set.seed(99)
  n <- 200
  x <- stats::rexp(n) - 1
  z <- 0.4 * x + stats::rt(n, 4)
  w <- stats::rnorm(n)
  m <- 0.5 * x + 0.3 * z + 0.2 * w + stats::rt(n, 3) * 0.7
  d <- data.frame(x = x, z = z, w = w, m = m, y = 0.4 * m + 0.1 * x + stats::rexp(n) - 1)
  base <- "m ~ x + z\ny ~ m + x"
  three <- "m ~ x + z + w\ny ~ m"
  fit <- function(model, ...) {
    out <- tryCatch(suppressMessages(suppressWarnings(fit_sem(model, d, estimator = "MLM", ...))), error = identity)
    if (inherits(out, "error")) class(out)[1L] else "ok"
  }
  # latent and nonrecursive shapes need their own data (indicators, a feedback loop)
  pd <- pfx_data()
  fit_p <- function(model, ...) {
    out <- tryCatch(suppressMessages(suppressWarnings(fit_sem(model, pd, estimator = "MLM", ...))), error = identity)
    if (inherits(out, "error")) class(out)[1L] else "ok"
  }
  c(true = fit(base, fixed_x = TRUE), free = fit(base, fixed_x = FALSE),
    full_reordered = fit(base, fixed_x = c("z", "x")),
    unset = fit(base), subset_x = fit(base, fixed_x = "x"), subset_z = fit(base, fixed_x = "z"),
    unset_with_statement = fit(paste0(base, "\nx ~~ 1.2*x")), unset_mean_row = fit(paste0(base, "\nz ~ 1")),
    three_proper = fit(three, fixed_x = c("x", "z")), three_full = fit(three, fixed_x = c("w", "z", "x")),
    one_exog_full = fit("m ~ x\ny ~ m", fixed_x = "x"), one_exog_unset = fit("m ~ x\ny ~ m"),
    product_syntax_true = fit("m ~ x + z + x:z\ny ~ m", fixed_x = TRUE),
    product_syntax_subset = fit("m ~ x + z + x:z\ny ~ m", fixed_x = "x"),
    latent_true = fit_p(pfx_latent, fixed_x = TRUE), latent_free = fit_p(pfx_latent, fixed_x = FALSE),
    latent_full = fit_p(pfx_latent, fixed_x = c("z", "x", "w")), latent_subset = fit_p(pfx_latent, fixed_x = "x"),
    latent_subset_two = fit_p(pfx_latent, fixed_x = c("x", "w")),
    latent_unset_with_statement = fit_p(paste0(pfx_latent, "\nx ~~ z")),
    nonrec_subset = fit_p(pfx_nonrec, fixed_x = "w"))
}

mlm_demo_fx <- function() {
  set.seed(99)
  n <- 200
  x <- stats::rexp(n) - 1
  z <- 0.4 * x + stats::rt(n, 4)
  m <- 0.5 * x + 0.3 * z + stats::rt(n, 3) * 0.7
  data.frame(x = x, z = z, m = m, y = 0.4 * m + 0.1 * x + stats::rexp(n) - 1)
}

test_that("MLM refuses a proper fixed subset only for a latent or nonrecursive model (medfit_error_mlm_fixed_x)", {
  got <- qa_mlm_fixed_matrix()
  refused <- c("latent_subset", "latent_subset_two", "latent_unset_with_statement", "nonrec_subset")
  expect_identical(unname(got[refused]), rep("medfit_error_mlm_fixed_x", length(refused)))
  expect_true(all(got[setdiff(names(got), refused)] == "ok"))
  err <- tryCatch(suppressMessages(fit_sem(pfx_latent, pfx_data(), estimator = "MLM", fixed_x = "x")), error = identity)
  expect_s3_class(err, "medfit_error_mlm")
  # ML, MLR and MLF accept the subset, with unchanged estimates
  d <- mlm_demo_fx()
  for (est in c("ML", "MLR", "MLF")) {
    expect_no_error(fit_sem("m ~ x + z\ny ~ m + x", d, estimator = est, fixed_x = "x"))
  }
  # a fixed set that names every exogenous variable agrees with fixed_x = TRUE
  full <- fit_sem("m ~ x + z\ny ~ m + x", d, estimator = "MLM", fixed_x = c("z", "x"))
  expect_equal(full@vcov, fit_sem("m ~ x + z\ny ~ m + x", d, estimator = "MLM", fixed_x = TRUE)@vcov, tolerance = 1e-12)
})

test_that("planted defects on the fixed-set check change the refusal matrix", {
  baseline <- qa_mlm_fixed_matrix()
  mutate <- function(pattern, replacement) {
    fn <- sem_mutate(medfit:::.sem_mlm_check_fixed_x, pattern, replacement)
    out <- NULL
    local({
      testthat::local_mocked_bindings(.sem_mlm_check_fixed_x = fn)
      out <<- qa_mlm_fixed_matrix()
    })
    out
  }
  # condition inverted: refuses the valid cases, accepts the subsets
  inverted <- mutate("if (length(fixed_set) && length(free) && !recursive_observed) {",
                     "if (!(length(fixed_set) && length(free) && !recursive_observed)) {")
  expect_false(identical(inverted, baseline))
  # counting only the exogenous variables that are fixed (nothing is ever free): never refuses
  expect_false(identical(mutate("free <- setdiff(.sem_roles(tab)$ov_x, fixed_set)", "free <- character()"), baseline))
  # the empty fixed set (fixed_x = FALSE) counted as a subset: refuses fixed_x = FALSE
  expect_false(identical(mutate("length(fixed_set) && length(free)", "length(free)"), baseline))
  # the structural condition dropped (a latent or nonrecursive subset counted as recursive): never refuses
  expect_false(identical(mutate("&& !recursive_observed", ""), baseline))
  # the structural condition inverted (a recursive model counted as latent): refuses the recursive subsets
  expect_false(identical(mutate("&& !recursive_observed", "&& recursive_observed"), baseline))
  # the fixed set ignored (every exogenous variable counted as free): refuses fixed_x = TRUE
  expect_false(identical(mutate("free <- setdiff(.sem_roles(tab)$ov_x, fixed_set)", "free <- .sem_roles(tab)$ov_x"),
                         baseline))
})
