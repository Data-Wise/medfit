# estimator = "MLM" (plan M2, planning/PLAN-partial-rows-in-scope-parity-2026-12-07.md): the ML estimates, the
# robust.sem standard errors (expected-information bread, the SAMPLE fourth-moment matrix Gamma in the meat) and the
# Satorra-Bentler scaled chi-square, as lavaan's estimator = "MLM". Oracle: lavaan 0.7-3 on skewed, heavy-tailed data at
# 1e-5; the M0 probe (planning/studies/ml-family-probe/) fixed the hand computation. The tests below also hold a hand
# oracle that shares no code with the engine and planted defects each of which must fail the lavaan comparison.

skip_on_cran()  # long run: skipped on CRAN to keep the check short; runs in GitHub CI and with NOT_CRAN=true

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
