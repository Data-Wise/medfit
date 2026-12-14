# estimator = "MLM" (plan M2, planning/PLAN-partial-rows-in-scope-parity-2026-12-07.md): the ML estimates, the
# robust.sem standard errors (expected-information bread, the SAMPLE fourth-moment matrix Gamma in the meat) and the
# Satorra-Bentler scaled chi-square, as lavaan's estimator = "MLM". Oracle: lavaan 0.7-3 on skewed, heavy-tailed data at
# 1e-5; the M0 probe (planning/studies/ml-family-probe/) fixed the hand computation. The tests below also hold a hand
# oracle that shares no code with the engine and planted defects each of which must fail the lavaan comparison.

skip_unless_local()  # local-only tier (CLAUDE.md): about 2 to 6 s, so not in the hosted smoke subset

mlm_data <- function(n = 400, seed = 20261125) {
  set.seed(seed)
  x <- stats::rexp(n) - 1
  m1 <- 0.5 * x + stats::rexp(n) - 1
  m2 <- 0.3 * x + 0.2 * m1 + (stats::rchisq(n, 2) - 2) / 2
  y <- 0.4 * m1 + 0.3 * m2 + 0.1 * x + (stats::rexp(n) - 1) * (1 + 0.5 * abs(x))
  data.frame(x = x, m1 = m1, m2 = m2, y = y, z = stats::rnorm(n))
}

# Heavier tails than the gate data: t(3) errors with a skewed exposure, so the MLM and MLR factors are far apart.
mlm_heavy_data <- function(n = 400, seed = 7311) {
  set.seed(seed)
  x <- stats::rexp(n) - 1
  m1 <- 0.5 * x + stats::rt(n, 3)
  m2 <- 0.3 * x + 0.2 * m1 + stats::rt(n, 3) * (1 + 0.5 * abs(x))
  y <- 0.4 * m1 + 0.3 * m2 + 0.1 * x + stats::rt(n, 3)
  data.frame(x = x, m1 = m1, m2 = m2, y = y, z = stats::rnorm(n))
}

mlm_latent_data <- function(n = 400, seed = 7) {
  set.seed(seed)
  f <- stats::rexp(n) - 1
  d <- data.frame(y1 = f + stats::rexp(n) - 1, y2 = 0.8 * f + stats::rexp(n) - 1, y3 = 1.1 * f + stats::rexp(n) - 1,
                  x = stats::rnorm(n))
  d$y1 <- d$y1 + 0.3 * d$x
  d
}

mlm_models <- list(
  over = "m1 ~ x\nm2 ~ x\ny ~ m1 + m2",
  chain = "m1 ~ x\nm2 ~ m1 + x\ny ~ m2",
  cov = "m1 ~ x + z\nm2 ~ x\ny ~ m1 + m2 + z",
  equal = "m1 ~ a*x\nm2 ~ a*x\ny ~ m1 + m2"
)
mlm_latent_model <- "f =~ y1 + y2 + y3\nf ~ x"

mlm_lavaan <- function(model, d, fixed_x, meanstructure = TRUE, estimator = "MLM") {
  suppressWarnings(lavaan::sem(model, d, estimator = estimator, fixed.x = fixed_x, meanstructure = meanstructure))
}

# Largest absolute gap between the fit's standard errors (or estimates) and lavaan's, matched by parameter name
# (lavaan lists a shared label once per occurrence; the fit lists it once).
mlm_gap <- function(fit, ref, what = c("se", "est")) {
  what <- match.arg(what)
  keep <- !duplicated(names(lavaan::coef(ref)))
  ref_v <- if (what == "se") sqrt(diag(lavaan::vcov(ref))) else lavaan::coef(ref)
  ref_v <- ref_v[keep]
  fit_v <- if (what == "se") sqrt(diag(vcov(fit))) else coef(fit)
  if (!setequal(names(fit_v), names(ref_v)) || length(fit_v) != length(ref_v)) return(Inf)
  max(abs(unname(fit_v[names(ref_v)]) - unname(ref_v)))
}

# The gaps to lavaan's MLM, one named vector: estimates, standard errors, scaling factor, scaled chi-square (relative to
# max(1, lavaan's): lavaan stops its optimizer about 1e-6 from the optimum, which moves a statistic near 24 by about
# 2e-5 while everything else agrees to 1e-5 absolute), p-value, the unscaled chi-square and df.
mlm_gaps <- function(fit, ref) {
  g <- generics::glance(fit)
  fm <- lavaan::fitMeasures(ref, c("chisq", "df", "chisq.scaled", "chisq.scaling.factor", "pvalue.scaled"))
  c(est = mlm_gap(fit, ref, "est"), se = mlm_gap(fit, ref, "se"),
    factor = abs(g$scaling_factor - fm[["chisq.scaling.factor"]]),
    scaled = abs(g$chisq_scaled - fm[["chisq.scaled"]]) / max(1, fm[["chisq.scaled"]]),
    p = abs(g$p_value_scaled - fm[["pvalue.scaled"]]),
    chisq = abs(g$chisq - fm[["chisq"]]) / max(1, fm[["chisq"]]), df = abs(g$df - fm[["df"]]))
}

mlm_agrees <- function(fit, ref, tol = 1e-5) {
  gp <- mlm_gaps(fit, ref)
  isTRUE(all(is.finite(gp))) && all(gp < tol)
}

test_that("MLM equals lavaan's MLM on the five gate cells x fixed_x (est, SE, factor, scaled chi-square, p; 1e-5)", {
  skip_if_not_installed("lavaan")
  d <- mlm_data()
  dl <- mlm_latent_data()
  cells <- c(lapply(mlm_models, function(m) list(m = m, d = d)), list(latent = list(m = mlm_latent_model, d = dl)))
  for (nm in names(cells)) {
    for (fx in c(TRUE, FALSE)) {
      fit <- fit_sem(cells[[nm]]$m, cells[[nm]]$d, estimator = "MLM", fixed_x = fx)
      ref <- mlm_lavaan(cells[[nm]]$m, cells[[nm]]$d, fx)
      gp <- mlm_gaps(fit, ref)
      expect_true(isTRUE(all(is.finite(gp))) && all(gp < 1e-5),
                  info = sprintf("%s, fixed_x = %s: %s", nm, fx, paste(names(gp), signif(gp, 2), collapse = ", ")))
    }
  }
})

test_that("MLM equals lavaan's MLM without a mean structure (meanstructure = FALSE)", {
  skip_if_not_installed("lavaan")
  d <- mlm_data()
  for (nm in c("over", "equal")) {
    for (fx in c(TRUE, FALSE)) {
      fit <- fit_sem(mlm_models[[nm]], d, estimator = "MLM", fixed_x = fx, meanstructure = FALSE)
      ref <- mlm_lavaan(mlm_models[[nm]], d, fx, meanstructure = FALSE)
      gp <- mlm_gaps(fit, ref)
      expect_true(isTRUE(all(is.finite(gp))) && all(gp < 1e-5),
                  info = sprintf("%s, fixed_x = %s: %s", nm, fx, paste(names(gp), signif(gp, 2), collapse = ", ")))
    }
  }
})

test_that("MLM equals lavaan's MLM on heavy-tailed data, where its factor is far from the MLR one", {
  skip_if_not_installed("lavaan")
  d <- mlm_heavy_data()
  for (fx in c(TRUE, FALSE)) {
    fit <- fit_sem(mlm_models$over, d, estimator = "MLM", fixed_x = fx)
    ref <- mlm_lavaan(mlm_models$over, d, fx)
    expect_true(mlm_agrees(fit, ref), info = paste("fixed_x =", fx))
    mlr <- fit_sem(mlm_models$over, d, estimator = "MLR", fixed_x = fx)
    gap <- abs(generics::glance(fit)$scaling_factor - generics::glance(mlr)$scaling_factor)
    # the MLM and MLR factors differ by far more than the comparison tolerance, so substituting one is detectable
    expect_gt(gap, 0.02)
  }
})

test_that("MLM keeps the ML estimates, chi-square, logLik, AIC and BIC bit for bit and adds the scaled columns", {
  d <- mlm_data()
  for (m in c(mlm_models$over, mlm_models$equal)) {
    ml <- fit_sem(m, d)
    mlm <- fit_sem(m, d, estimator = "MLM")
    expect_identical(mlm@theta, ml@theta)
    expect_identical(mlm@f, ml@f)
    expect_identical(mlm@df, ml@df)
    gl_ml <- generics::glance(ml)
    gl_mlm <- generics::glance(mlm)
    scaled <- c("chisq_scaled", "scaling_factor", "p_value_scaled")
    expect_identical(names(gl_mlm), append(names(gl_ml), scaled, after = match("p_value", names(gl_ml))))
    expect_identical(as.data.frame(gl_mlm)[names(gl_ml)], as.data.frame(gl_ml))
    expect_identical(stats::logLik(mlm), stats::logLik(ml))
    expect_identical(mlm@diagnostics$estimator, "MLM")
    expect_identical(mlm@diagnostics$se_type, "mlm")
    expect_identical(mlm@information, "expected")
  }
})

test_that("an explicit se_type = 'model' is the default of MLM; its covariance is symmetric and PD", {
  d <- mlm_data()
  dflt <- fit_sem(mlm_models$over, d, estimator = "MLM")
  expect_identical(fit_sem(mlm_models$over, d, estimator = "MLM", se_type = "model")@vcov, dflt@vcov)
  expect_true(isSymmetric(dflt@vcov))
  expect_true(all(eigen(dflt@vcov, symmetric = TRUE, only.values = TRUE)$values > 0))
  # not the model-based or the MLR covariance
  expect_gt(max(abs(sqrt(diag(dflt@vcov)) - sqrt(diag(fit_sem(mlm_models$over, d, information = "expected")@vcov)))),
            1e-3)
  expect_gt(max(abs(sqrt(diag(dflt@vcov)) - sqrt(diag(fit_sem(mlm_models$over, d, estimator = "MLR")@vcov)))), 1e-4)
})

test_that("MLM with a linear `==` row equals lavaan's MLM (the active-set projection of bread, meat and trace)", {
  skip_if_not_installed("lavaan")
  d <- mlm_data()
  m <- "m1 ~ a*x\nm2 ~ c*x\ny ~ m1 + m2\na == c"
  for (fx in c(TRUE, FALSE)) {
    fit <- fit_sem(m, d, estimator = "MLM", fixed_x = fx)
    expect_true(mlm_agrees(fit, mlm_lavaan(m, d, fx)), info = paste("fixed_x =", fx))
    # the constrained coefficients are one parameter: equal estimates and a covariance that carries the equality
    expect_equal(unname(coef(fit)["m1~x"]), unname(coef(fit)["m2~x"]), tolerance = 1e-6)
  }
})

test_that("MLM on an exogenous product column equals lavaan's MLM on the same column", {
  skip_if_not_installed("lavaan")
  d <- mlm_data()
  d$xz <- d$x * d$z
  for (fx in c(TRUE, FALSE)) {
    fit <- fit_sem("m1 ~ x + z + x:z\ny ~ m1", d, estimator = "MLM", fixed_x = fx)
    ref <- mlm_lavaan("m1 ~ x + z + xz\ny ~ m1", d, fx)
    g <- generics::glance(fit)
    fm <- lavaan::fitMeasures(ref, c("chisq.scaled", "chisq.scaling.factor"))
    expect_equal(g$scaling_factor, fm[["chisq.scaling.factor"]], tolerance = 1e-6)
    expect_equal(g$chisq_scaled, fm[["chisq.scaled"]], tolerance = 1e-5)
    se_fit <- stats::setNames(sqrt(diag(vcov(fit))), gsub(":", "", names(coef(fit)), fixed = TRUE))
    se_ref <- sqrt(diag(lavaan::vcov(ref)))
    expect_equal(unname(se_fit[names(se_ref)]), unname(se_ref), tolerance = 1e-5)
  }
})

test_that("a saturated model has df 0: the scaled statistic is the plain one and the factor is NA", {
  d <- mlm_data()
  g <- generics::glance(fit_sem("m1 ~ x\ny ~ m1 + x", d, estimator = "MLM"))
  expect_identical(g$df, 0)
  expect_identical(g$chisq_scaled, g$chisq)
  expect_true(is.na(g$scaling_factor))
  expect_true(is.na(g$p_value_scaled))
})

test_that("MLM refuses what it has no oracle for, with classed errors and the reason", {
  d <- mlm_data()
  m <- mlm_models$over
  fail <- function(..., class) expect_error(fit_sem(m, d, estimator = "MLM", ...), class = class)
  fail(information = "expected", class = "medfit_error_mlm_information")
  fail(information = "observed", class = "medfit_error_mlm_information")
  fail(information = "observed", class = "medfit_error_mlm")
  expect_error(fit_sem(m, d, estimator = "MLM", information = "observed"), "expected information", fixed = TRUE)
  fail(se_type = "sandwich", class = "medfit_error_mlm_se_type")
  fail(se_type = "sandwich", class = "medfit_error_mlm")
  # the refusal names the way to a sandwich: estimator = "MLR"
  expect_error(fit_sem(m, d, estimator = "MLM", se_type = "sandwich"), "estimator = \"MLR\"", fixed = TRUE)
  fail(weights = rep(1, nrow(d)), class = "medfit_error_mlm_weights")
  fail(missing = "fiml", class = "medfit_error_mlm_missing")
  d$id <- rep(1:40, each = 10)
  expect_error(fit_sem("level: 1\nm1 ~ x\nlevel: 2\nm1 ~ z", d, estimator = "MLM", cluster = "id"),
               class = "medfit_error_mlm_twolevel")
  expect_error(fit_sem("m1 ~ a*x\ny ~ b*m1 + cp*x\ncp == a*b", d, estimator = "MLM"),
               class = "medfit_error_mlm_constraints")
  expect_error(fit_sem("m1 ~ a*x\ny ~ b*m1 + x\na*b > 0.1", d, estimator = "MLM"),
               class = "medfit_error_mlm_constraints")
  b <- data.frame(x = stats::rnorm(200))
  b$y <- 0.01 * b$x + stats::rnorm(200)
  expect_error(fit_sem("y ~ x\ny ~~ lower(1.5)*y", b, estimator = "MLM"), class = "medfit_error_mlm_bounds")
  expect_error(fit_sem("y ~ x\ny ~~ lower(1.5)*y", b, estimator = "MLM"), "y~~y", fixed = TRUE)
  # an unknown estimator is still refused and the message lists what is offered
  expect_error(fit_sem(m, d, estimator = "WLSMV"), class = "medfit_error_estimator")
  expect_error(fit_sem(m, d, estimator = "mlm"), class = "medfit_error_estimator")
  expect_error(fit_sem(m, d, estimator = "WLSMV"), "MLM", fixed = TRUE)
})

test_that("each refusal gives the same outcome as MLR and MLF on the same input, in its own class family", {
  d <- mlm_data()
  m <- mlm_models$over
  for (est in c("MLR", "MLF", "MLM")) {
    err <- tryCatch(fit_sem(m, d, estimator = est, weights = rep(1, nrow(d))), error = identity)
    expect_s3_class(err, paste0("medfit_error_", tolower(est), "_weights"))
    others <- setdiff(c("mlr", "mlf", "mlm"), tolower(est))
    for (o in others) expect_false(inherits(err, paste0("medfit_error_", o)))
  }
})

test_that("a product of an endogenous variable is refused for MLM with advice the user can follow", {
  d <- mlm_data()
  err <- tryCatch(fit_sem("m1 ~ x\ny ~ m1 + x + x:m1", d, estimator = "MLM"), error = identity)
  expect_s3_class(err, "medfit_error_mlm_product")
  expect_s3_class(err, "medfit_error_mlm")
  expect_s3_class(err, "medfit_error_product")
  msg <- conditionMessage(err)
  expect_match(msg, "estimator = \"MLR\"", fixed = TRUE)
  expect_match(msg, "m1:x", fixed = TRUE)
  # no internal value and no argument value MLM itself refuses
  expect_false(grepl("se_type", msg, fixed = TRUE))
  expect_false(grepl("information = \"expected\"", msg, fixed = TRUE))
  # ML and MLR are untouched: the same model fits (with their warnings) under both
  expect_true(S7::S7_inherits(suppressWarnings(fit_sem("m1 ~ x\ny ~ m1 + x + x:m1", d)), SEMFit))
  expect_true(S7::S7_inherits(suppressWarnings(fit_sem("m1 ~ x\ny ~ m1 + x + x:m1", d, estimator = "MLR")), SEMFit))
})

test_that("MLM with a restricted exogenous block and a product: the test is NA with advice to use MLR", {
  d <- mlm_data()
  msgs <- character()
  fit <- withCallingHandlers(
    suppressMessages(fit_sem("m1 ~ x + z + x:z\ny ~ m1\nx ~~ 0.5*z", d, estimator = "MLM", fixed_x = FALSE)),
    warning = function(w) {
      msgs <<- c(msgs, conditionMessage(w))
      invokeRestart("muffleWarning")
    }
  )
  test_msg <- grep("the model test is not valid", msgs, value = TRUE, fixed = TRUE)
  expect_length(test_msg, 1L)
  expect_match(test_msg, "Satorra-Bentler", fixed = TRUE)
  expect_match(test_msg, "estimator = \"MLR\"", fixed = TRUE)
  for (msg in msgs) expect_false(grepl("se_type = \"mlm\"|mlm\"", msg))
  g <- generics::glance(fit)
  expect_true(all(is.na(c(g$chisq, g$chisq_scaled, g$scaling_factor, g$p_value_scaled))))
  expect_false(is.null(attr(g, "note")))
})

test_that("fit_mediation(engine = 'sem') forwards estimator = 'MLM'; effect SEs equal lavaan's under MLM", {
  skip_if_not_installed("lavaan")
  d <- mlm_data()
  m <- "m1 ~ a*x\ny ~ b*m1 + cp*x\nab := a*b"
  fm <- fit_mediation(model = "m1 ~ a*x\ny ~ b*m1 + cp*x", data = d, treatment = "x", mediator = "m1", engine = "sem",
                      engine_args = list(estimator = "MLM", outcome = "y", a_label = "a", b_label = "b",
                                         cp_label = "cp"))
  direct <- extract_mediation(fit_sem(m, d, estimator = "MLM"), treatment = "x", mediator = "m1", outcome = "y",
                              a_label = "a", b_label = "b", cp_label = "cp")
  expect_equal(fm@vcov, direct@vcov, tolerance = 0)
  ml <- fit_mediation(model = "m1 ~ a*x\ny ~ b*m1 + cp*x", data = d, treatment = "x", mediator = "m1",
                      engine = "sem", engine_args = list(outcome = "y", a_label = "a", b_label = "b", cp_label = "cp"))
  expect_gt(max(abs(fm@vcov - ml@vcov)), 1e-6)
  expect_equal(fm@estimates, ml@estimates, tolerance = 0)
  expect_error(fit_mediation(model = "m1 ~ x\ny ~ m1 + x", data = d, treatment = "x", mediator = "m1", engine = "sem",
                             se_type = "sandwich", engine_args = list(estimator = "MLM", outcome = "y")),
               class = "medfit_error_mlm_se_type")
  # the delta-method SE of the indirect effect under MLM equals lavaan's `:=` SE under MLM
  ref <- suppressWarnings(lavaan::sem(m, d, estimator = "MLM", fixed.x = TRUE, meanstructure = TRUE))
  pe <- lavaan::parameterEstimates(ref)
  se_lav <- pe$se[pe$label == "ab"]
  fit <- fit_sem(m, d, estimator = "MLM")
  expect_equal(fit@defined$se[fit@defined$name == "ab"], se_lav, tolerance = 1e-5)
})

test_that("MLM leaves the diagnostics of ML and MLR alone: no mlm record, no scaled columns on an ML fit", {
  d <- mlm_data()
  ml <- fit_sem(mlm_models$over, d)
  expect_null(ml@diagnostics$mlm)
  expect_false(any(c("chisq_scaled", "scaling_factor", "p_value_scaled") %in% names(generics::glance(ml))))
  mlr <- fit_sem(mlm_models$over, d, estimator = "MLR")
  expect_null(mlr@diagnostics$mlm)
  expect_identical(mlr@diagnostics$estimator, "MLR")
  mlm <- fit_sem(mlm_models$over, d, estimator = "MLM")
  expect_null(mlm@diagnostics$mlr)
  expect_identical(mlm@diagnostics$mlm$test, "satorra.bentler")
})

test_that("the scaled statistic is invariant to row order, column order, statement order and rescaling", {
  d <- mlm_data()
  base <- generics::glance(fit_sem(mlm_models$over, d, estimator = "MLM"))
  same <- function(fit, tol = 1e-6) {
    g <- generics::glance(fit)
    abs(g$scaling_factor - base$scaling_factor) < tol && abs(g$chisq_scaled - base$chisq_scaled) < tol * 10
  }
  set.seed(5)
  expect_true(same(fit_sem(mlm_models$over, d[sample(nrow(d)), ], estimator = "MLM")))
  expect_true(same(fit_sem(mlm_models$over, d[, c("y", "m2", "z", "x", "m1")], estimator = "MLM")))
  expect_true(same(fit_sem("y ~ m1 + m2\nm2 ~ x\nm1 ~ x", d, estimator = "MLM")))
  r <- d
  r$x <- r$x * 3
  r$y <- r$y * 10
  expect_true(same(fit_sem(mlm_models$over, r, estimator = "MLM")))
  # and with fixed_x = FALSE, whose Gamma has no fixed-regressor correction
  base_free <- generics::glance(fit_sem(mlm_models$over, d, estimator = "MLM", fixed_x = FALSE))
  g <- generics::glance(fit_sem(mlm_models$over, r, estimator = "MLM", fixed_x = FALSE))
  expect_equal(g$scaling_factor, base_free$scaling_factor, tolerance = 1e-6)
  expect_equal(g$chisq_scaled, base_free$chisq_scaled, tolerance = 1e-6)
  # a standard error scales with its variable
  se <- sqrt(diag(vcov(fit_sem(mlm_models$over, d, estimator = "MLM"))))
  se_r <- sqrt(diag(vcov(fit_sem(mlm_models$over, r, estimator = "MLM"))))
  expect_equal(unname(se_r["m1~x"] / se["m1~x"]), 1 / 3, tolerance = 1e-6)
  expect_equal(unname(se_r["y~m1"] / se["y~m1"]), 10, tolerance = 1e-6)
})

# A hand oracle that shares no code with the engine: the model x -> m -> y (y has no direct path from x, df = 1) written
# as explicit moments, a central-difference Jacobian, the duplication matrix and Kronecker products for the
# normal-theory weight, and the sample fourth-moment matrix straight from the data. The fixed-regressor Gamma
# (fixed_x = TRUE) is the casewise g(y_i) - g(yhat_i), yhat_i the OLS fit of (m, y) on (1, x).
mlm_hand <- function(d, fit, fixed_x) {
  y <- as.matrix(d[, c("x", "m", "y")])
  n <- nrow(y)
  p <- 3L
  idx <- which(lower.tri(diag(p), diag = TRUE), arr.ind = TRUE)
  th <- coef(fit)
  free <- c("m~x", "y~m", "m~~m", "y~~y", "m~1", "y~1", if (!fixed_x) c("x~~x", "x~1"))
  sx <- if (fixed_x) mean((y[, 1] - mean(y[, 1]))^2) else NA
  mx <- if (fixed_x) mean(y[, 1]) else NA
  mom <- function(v) {
    a <- v[["m~x"]]
    b <- v[["y~m"]]
    sxx <- if (fixed_x) sx else v[["x~~x"]]
    mxx <- if (fixed_x) mx else v[["x~1"]]
    vm <- a^2 * sxx + v[["m~~m"]]
    s <- matrix(c(sxx, a * sxx, a * b * sxx,
                  a * sxx, vm, b * vm,
                  a * b * sxx, b * vm, b^2 * vm + v[["y~~y"]]), 3, 3)
    mm <- v[["m~1"]] + a * mxx
    c(mxx, mm, v[["y~1"]] + b * mm, s[idx])
  }
  v0 <- th[free]
  jac <- vapply(seq_along(v0), function(k) {
    h <- 1e-6 * max(abs(v0[[k]]), 1)
    up <- dn <- v0
    up[[k]] <- up[[k]] + h
    dn[[k]] <- dn[[k]] - h
    (mom(up) - mom(dn)) / (2 * h)
  }, numeric(3L + nrow(idx)))
  sigma <- matrix(0, p, p)
  sigma[idx] <- mom(v0)[-(1:3)]
  sigma <- sigma + t(sigma) - diag(diag(sigma))
  si <- solve(sigma)
  dup <- matrix(0, p * p, nrow(idx))
  for (k in seq_len(nrow(idx))) {
    dup[(idx[k, 2] - 1) * p + idx[k, 1], k] <- 1
    dup[(idx[k, 1] - 1) * p + idx[k, 2], k] <- 1
  }
  w <- matrix(0, 3 + nrow(idx), 3 + nrow(idx))
  w[1:3, 1:3] <- si
  w[-(1:3), -(1:3)] <- 0.5 * t(dup) %*% kronecker(si, si) %*% dup
  g_of <- function(v) {
    dd <- sweep(v, 2, colMeans(v))
    cbind(v, dd[, idx[, 1]] * dd[, idx[, 2]])
  }
  g <- g_of(y)
  if (fixed_x) {
    yhat <- y
    yhat[, 2:3] <- stats::lm.fit(cbind(1, y[, 1]), y[, 2:3])$fitted.values
    g <- g - g_of(yhat)
  }
  gam <- crossprod(sweep(g, 2, colMeans(g))) / n
  keep <- if (fixed_x) !(c(TRUE, FALSE, FALSE, idx[, 1] == 1 & idx[, 2] == 1)) else rep(TRUE, 3 + nrow(idx))
  w <- w[keep, keep]
  gam <- gam[keep, keep]
  jac <- jac[keep, ]
  e <- t(jac) %*% w %*% jac
  u <- w - w %*% jac %*% solve(e) %*% t(jac) %*% w
  list(se = stats::setNames(sqrt(diag(solve(e) %*% t(jac) %*% w %*% gam %*% w %*% jac %*% solve(e) / n)), free),
       factor = sum(diag(u %*% gam)) / (sum(keep) - length(free)),
       factor_nt = sum(diag(u %*% solve(w))) / (sum(keep) - length(free)))
}

test_that("MLM equals a hand computation that shares no code with the engine (fixed_x TRUE and FALSE)", {
  set.seed(311)
  n <- 150
  x <- stats::rexp(n) - 1
  m <- 0.5 * x + stats::rexp(n) - 1
  d <- data.frame(x = x, m = m, y = 0.4 * m + stats::rexp(n) - 1 + 0.3 * (x^2 - 1))
  for (fx in c(TRUE, FALSE)) {
    fit <- fit_sem("m ~ x\ny ~ m", d, estimator = "MLM", fixed_x = fx)
    hand <- mlm_hand(d, fit, fx)
    se_fit <- sqrt(diag(vcov(fit)))
    expect_equal(unname(se_fit[names(hand$se)]), unname(hand$se), tolerance = 1e-6, info = paste("fixed_x =", fx))
    expect_equal(generics::glance(fit)$scaling_factor, hand$factor, tolerance = 1e-6, info = paste("fixed_x =", fx))
    # a normal-theory Gamma gives a factor of one: the factor is not that, and the oracle knows the difference
    expect_equal(hand$factor_nt, 1, tolerance = 1e-8)
    expect_gt(abs(hand$factor - 1), 0.01)
  }
})

# ---- planted defects: each wrong construction must fail the lavaan comparison it is a plausible slip for ----
mlm_over_ref <- function(fx = TRUE) mlm_lavaan(mlm_models$over, mlm_data(), fx)

test_that("planted defect: a normal-theory Gamma (a factor of exactly 1) fails the lavaan comparison", {
  skip_if_not_installed("lavaan")
  d <- mlm_data()
  ref <- mlm_over_ref()
  expect_true(mlm_agrees(fit_sem(mlm_models$over, d, estimator = "MLM"), ref))
  orig <- medfit:::.sem_mlm_parts
  testthat::local_mocked_bindings(
    .sem_mlm_parts = function(...) {
      pt <- orig(...)
      pt$gamma <- solve(pt$w)
      pt
    }
  )
  bad <- fit_sem(mlm_models$over, d, estimator = "MLM")
  expect_false(mlm_agrees(bad, ref))
  expect_equal(generics::glance(bad)$scaling_factor, 1, tolerance = 1e-6)
})

test_that("planted defect: fixed.x handled by dropping rows of the plain Gamma fails the fixed_x = TRUE comparison", {
  skip_if_not_installed("lavaan")
  d <- mlm_data()
  ref <- mlm_over_ref(TRUE)
  expect_true(mlm_agrees(fit_sem(mlm_models$over, d, estimator = "MLM", fixed_x = TRUE), ref))
  orig <- medfit:::.sem_mlm_gamma
  testthat::local_mocked_bindings(.sem_mlm_gamma = function(x, fixed = integer()) orig(x, integer()))
  bad <- fit_sem(mlm_models$over, d, estimator = "MLM", fixed_x = TRUE)
  expect_false(mlm_agrees(bad, ref))
  expect_gt(unname(mlm_gaps(bad, ref)[["factor"]]), 1e-3)
  # with fixed_x = FALSE there is nothing to fix, so the same slip is invisible there (the comparison is not vacuous)
  expect_true(mlm_agrees(fit_sem(mlm_models$over, d, estimator = "MLM", fixed_x = FALSE), mlm_over_ref(FALSE)))
})

test_that("planted defect: the weight restricted by inverting the kept block fails the fixed_x = TRUE comparison", {
  skip_if_not_installed("lavaan")
  d <- mlm_data()
  ref <- mlm_over_ref(TRUE)
  bad_parts <- sem_mutate(
    medfit:::.sem_mlm_parts,
    ".sem_mlm_weight(.sem_implied(ram, theta), has_mean)[keep, keep, drop = FALSE]",
    "solve(solve(.sem_mlm_weight(.sem_implied(ram, theta), has_mean))[keep, keep, drop = FALSE])"
  )
  testthat::local_mocked_bindings(.sem_mlm_parts = bad_parts)
  expect_false(mlm_agrees(fit_sem(mlm_models$over, d, estimator = "MLM", fixed_x = TRUE), ref))
})

test_that("planted defect: the factor divided by df + 1 (or Gamma with divisor n - 1) fails the comparison", {
  skip_if_not_installed("lavaan")
  d <- mlm_data()
  ref <- mlm_over_ref()
  bad_record <- sem_mutate(medfit:::.sem_mlm_record, "mlm$scaling_factor <- trace_ug/df",
                           "mlm$scaling_factor <- trace_ug/(df + 1)")
  testthat::local_mocked_bindings(.sem_mlm_record = bad_record)
  expect_false(mlm_agrees(fit_sem(mlm_models$over, d, estimator = "MLM"), ref))
  testthat::local_mocked_bindings(
    .sem_mlm_record = medfit:::.sem_mlm_record,
    .sem_mlm_gamma = sem_mutate(medfit:::.sem_mlm_gamma, "/nrow(x)", "/(nrow(x) - 1)")
  )
  bad <- fit_sem(mlm_models$over, d, estimator = "MLM")
  expect_false(mlm_agrees(bad, ref))
})

test_that("planted defect: the MLR factor in place of the Satorra-Bentler one fails the comparison", {
  skip_if_not_installed("lavaan")
  d <- mlm_data()
  ref <- mlm_over_ref()
  testthat::local_mocked_bindings(
    .sem_mlm_record = function(fit, model_fit) {
      dg <- fit@diagnostics
      dg$estimator <- "MLM"
      dg$mlm <- fit_sem(mlm_models$over, d, estimator = "MLR")@diagnostics$mlr
      fit@diagnostics <- dg
      fit
    }
  )
  expect_false(mlm_agrees(fit_sem(mlm_models$over, d, estimator = "MLM"), ref))
})

test_that("planted defect: observed-information sandwich SEs in place of robust.sem fail the SE comparison", {
  skip_if_not_installed("lavaan")
  d <- mlm_data()
  ref <- mlm_over_ref()
  expect_lt(mlm_gap(fit_sem(mlm_models$over, d, estimator = "MLM"), ref, "se"), 1e-5)
  bad_fit <- sem_mutate(sem_mutate(fit_sem, "se_type <- \"mlm\"", "se_type <- \"sandwich\""),
                        "information <- \"expected\"", "information <- \"observed\"")
  bad <- bad_fit(mlm_models$over, d, estimator = "MLM")
  expect_gt(mlm_gap(bad, ref, "se"), 1e-5)
  expect_false(mlm_agrees(bad, ref))
  # and the expected-information sandwich with the casewise-score meat (the MLR meat) is not it either
  bad_info <- sem_mutate(fit_sem, "se_type <- \"mlm\"", "se_type <- \"sandwich\"; information <- \"expected\"")
  expect_gt(mlm_gap(bad_info(mlm_models$over, d, estimator = "MLM"), ref, "se"), 1e-5)
})

test_that("planted defect: MLM silently treated as ML (model-based SEs) fails the SE comparison", {
  skip_if_not_installed("lavaan")
  d <- mlm_data()
  ref <- mlm_over_ref()
  bad_fit <- sem_mutate(fit_sem, "se_type <- \"mlm\"", "se_type <- se_type")
  bad <- bad_fit(mlm_models$over, d, estimator = "MLM")
  expect_gt(mlm_gap(bad, ref, "se"), 1e-4)
  expect_false(mlm_agrees(bad, ref))
})

test_that("planted defects: the mean structure dropped from the moments, and the meat without the factor n", {
  skip_if_not_installed("lavaan")
  d <- mlm_data()
  ref <- mlm_over_ref()
  # a Gamma with the means block zeroed (the fourth moments of the covariances only)
  orig <- medfit:::.sem_mlm_gamma
  testthat::local_mocked_bindings(
    .sem_mlm_gamma = function(x, fixed = integer()) {
      g <- orig(x, fixed)
      g[seq_len(ncol(x)), ] <- 0
      g[, seq_len(ncol(x))] <- 0
      g
    }
  )
  expect_false(mlm_agrees(fit_sem(mlm_models$over, d, estimator = "MLM"), ref))
  testthat::local_mocked_bindings(
    .sem_mlm_gamma = orig,
    .sem_mlm_meat_of = function(pt) {
      wd <- pt$w %*% pt$d
      crossprod(wd, pt$gamma %*% wd)
    }
  )
  expect_false(mlm_agrees(fit_sem(mlm_models$over, d, estimator = "MLM"), ref))
})

test_that("planted defects: each guard removed lets its refused call through, which the refusal test would catch", {
  d <- mlm_data()
  for (what in list(list("if (!info_unset) {", "if (FALSE) {", list(information = "observed")),
                    list("if (!is.null(weights)) {", "if (FALSE) {", list(weights = rep(1, 400))))) {
    bad <- sem_mutate(medfit:::.sem_mlm_guard, what[[1L]], what[[2L]])
    testthat::local_mocked_bindings(.sem_mlm_guard = bad)
    res <- tryCatch(suppressWarnings(do.call(fit_sem, c(list(mlm_models$over, d, estimator = "MLM"), what[[3L]]))),
                    error = identity)
    expect_false(inherits(res, "medfit_error_mlm"))
  }
})

# A fixed_x subset that leaves an exogenous variable free fixes the moments of the chosen variables at sample values.
# The covariances between a fixed and a free variable are estimated nuisance quantities: the scaled statistic of an
# observed-variable recursive model accounts for them (one extra Jacobian column each) and equals lavaan's recast model
# (test-sem-mlfamily-partial-fixed-x.R). Before the fix the factor was wrong (QA: 1.635 against lavaan's 0.692) and the
# request was refused. A latent variable or a nonrecursive path is still refused, before any fit.
test_that("MLM runs a recursive fixed_x subset and refuses a latent or nonrecursive one", {
  d <- mlm_data()
  m <- "m1 ~ x + z\ny ~ m1 + x"
  expect_true(is.finite(generics::glance(fit_sem(m, d, estimator = "MLM", fixed_x = "x"))$scaling_factor))
  # the unset default is also a proper subset when the model writes a statement on one exogenous variable
  stated <- suppressMessages(fit_sem("m1 ~ x + z\ny ~ m1\nz ~~ z", d, estimator = "MLM"))
  expect_true(is.finite(generics::glance(stated)$scaling_factor))
  pd <- pfx_data()
  for (model in c(pfx_latent, pfx_nonrec)) {
    expect_error(fit_sem(model, pd, estimator = "MLM", fixed_x = "x"), class = "medfit_error_mlm_fixed_x")
    expect_error(fit_sem(model, pd, estimator = "MLM", fixed_x = "x"), class = "medfit_error_mlm")
    err <- tryCatch(fit_sem(model, pd, estimator = "MLM", fixed_x = "x"), error = identity)
    expect_match(conditionMessage(err), "fixed_x", fixed = TRUE)
    expect_match(conditionMessage(err), "estimator = \"ML\"", fixed = TRUE)
    expect_match(conditionMessage(err), "observed-variable recursive", fixed = TRUE)
    expect_match(conditionMessage(err), "x fixed", fixed = TRUE)
  }
  # the unset default is also a proper subset when a latent model writes a statement on one exogenous variable
  expect_error(suppressMessages(fit_sem(paste0(pfx_latent, "\nz ~~ z"), pd, estimator = "MLM")),
               class = "medfit_error_mlm_fixed_x")
  # a full set (in any order), TRUE and FALSE are accepted, as is a model with a single exogenous variable
  for (fx in list(TRUE, FALSE, c("x", "z"), c("z", "x"))) {
    fit <- fit_sem(m, d, estimator = "MLM", fixed_x = fx)
    expect_true(is.finite(generics::glance(fit)$scaling_factor), info = paste(fx, collapse = ","))
  }
  expect_true(is.finite(generics::glance(fit_sem(mlm_models$over, d, estimator = "MLM", fixed_x = "x"))$scaling_factor))
  # ML keeps accepting the subset; MLR reports the scaled statistic as NA with a classed warning on a latent model
  expect_true(S7::S7_inherits(fit_sem(m, d, fixed_x = "x"), SEMFit))
  expect_true(S7::S7_inherits(fit_sem(m, d, estimator = "MLR", fixed_x = "x"), SEMFit))
})

test_that("planted defect: the fixed_x refusal removed lets the latent subset past the pre-fit check", {
  orig <- medfit:::.sem_mlm_check_fixed_x
  bad <- sem_mutate(orig, "length(fixed_set) &&", "FALSE &&")
  testthat::local_mocked_bindings(.sem_mlm_check_fixed_x = bad)
  # the pre-fit check is skipped; the post-fit check of the record still refuses the shape, with the same class
  res <- tryCatch(fit_sem(pfx_latent, pfx_data(), estimator = "MLM", fixed_x = "x"), error = identity)
  expect_true(inherits(res, "medfit_error_mlm_fixed_x"))
  tab <- pfx_tab()
  expect_no_error(bad(tab, c("x", "w"), "mlm"))
  expect_error(orig(tab, c("x", "w"), "mlm"), class = "medfit_error_mlm_fixed_x")
})

# The covariance call of every estimator but MLM and MLMV keeps its original eight-argument shape (the meat is passed
# only on the MLM route), so a stub with the fixed signature still works for them (test-sem-d4-covariance.R has one).
test_that("ML, MLR and MLF call .sem_vcov() with the eight original arguments", {
  d <- mlm_data()
  real <- medfit:::.sem_vcov
  testthat::local_mocked_bindings(
    .sem_vcov = function(theta, ram, smp, information, cons, lb, ub, se_type) {
      real(theta, ram, smp, information, cons, lb, ub, se_type)
    }
  )
  for (est in c("ML", "MLR", "MLF")) {
    expect_no_error(fit_sem(mlm_models$over, d, estimator = est))
  }
})

# The refusal advice must name only options that work on the same model. With the unset default and a statement on an
# exogenous variable (`x ~ 1`, `x ~~ z`), `fixed_x = TRUE` and a full vector error ("the model has a statement on
# them"), so only `fixed_x = FALSE` (or ML) is advice that works. A latent model, since a recursive one runs.
test_that("the partial-fixed_x refusal recommends only options that fit on the same model", {
  d <- pfx_data()
  models <- paste0(pfx_latent, c("\nx ~ 1", "\nx ~~ z", "\nx ~~ 1*x"))
  for (m in models) {
    for (est in c("MLM", "MLMV", "MLMVS")) {
      err <- tryCatch(suppressMessages(fit_sem(m, d, estimator = est)), error = identity)
      expect_s3_class(err, paste0("medfit_error_", tolower(est), "_fixed_x"))
      msg <- conditionMessage(err)
      expect_match(msg, "`fixed_x = FALSE`", fixed = TRUE, info = m)
      # TRUE and the full vector are named only as refused, never recommended
      expect_match(msg, "are refused too", fixed = TRUE, info = m)
      expect_false(grepl("Use `fixed_x = TRUE`", msg, fixed = TRUE), info = m)
      # every option the message names fits, and the options it does not name are the ones that error
      expect_no_error(suppressMessages(fit_sem(m, d, estimator = est, fixed_x = FALSE)))
      expect_no_error(suppressMessages(fit_sem(m, d)))
      expect_error(suppressMessages(fit_sem(m, d, estimator = est, fixed_x = TRUE)), "statement on them")
    }
  }
  # an explicit subset on a model with no statement: TRUE, FALSE and a full vector all fit, and the message says so
  err <- tryCatch(fit_sem(pfx_latent, d, estimator = "MLM", fixed_x = "x"), error = identity)
  expect_match(conditionMessage(err), "`fixed_x = TRUE`", fixed = TRUE)
  expect_match(conditionMessage(err), "vector naming every exogenous variable", fixed = TRUE)
  for (fx in list(TRUE, FALSE, c("x", "w", "z"))) {
    expect_no_error(fit_sem(pfx_latent, d, estimator = "MLM", fixed_x = fx))
  }
})

# A product column (`w:x`) is an observed exogenous variable: in a latent model a fixed_x vector that names x and w but
# not the product leaves it free and is refused, and the message says the product column belongs in a full vector. In an
# observed-variable recursive model the same subset runs (the product column is a free exogenous variable whose
# covariances with the fixed ones are nuisance quantities; the value is checked against lavaan's recast model in
# test-sem-mlfamily-partial-fixed-x.R), as do TRUE and the full vector (with the engine's name `w:x`).
test_that("a product column counts as an exogenous variable in the fixed_x subset check", {
  err <- tryCatch(medfit:::.sem_mlm_check_fixed_x(pfx_tab(), c("x", "w"), "mlm"), error = identity)
  expect_s3_class(err, "medfit_error_mlm_fixed_x")
  expect_match(conditionMessage(err), "w:x free", fixed = TRUE)
  expect_match(conditionMessage(err), "product column", fixed = TRUE)
  set.seed(3)
  n <- 250
  d <- data.frame(x = stats::rnorm(n), w = stats::rnorm(n))
  d$m <- 0.4 * d$x + 0.3 * d$w + stats::rexp(n) - 1
  d$y <- 0.4 * d$m + 0.2 * d$x * d$w + stats::rexp(n) - 1
  m <- "m ~ x + w\ny ~ m + x + w + x:w"
  expect_no_error(fit_sem(m, d, estimator = "MLM", fixed_x = c("x", "w")))
  expect_no_error(fit_sem(m, d, estimator = "MLM", fixed_x = TRUE))
  expect_no_error(fit_sem(m, d, estimator = "MLM", fixed_x = c("x", "w", "w:x")))
})
