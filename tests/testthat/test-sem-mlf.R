# estimator = "MLF" (plan M1, planning/PLAN-partial-rows-in-scope-parity-2026-12-07.md): the ML estimates and the
# ordinary chi-square, with standard errors from the first-order information (the inverse of the cross product of the
# casewise model scores), as lavaan's estimator = "MLF" (se = "standard", information = "first.order"). Oracle: lavaan
# 0.7-3 on skewed, heavy-tailed data at 1e-5; the M0 probe is planning/studies/ml-family-probe/.

skip_unless_local()  # local-only tier (CLAUDE.md): about 2 to 6 s, so not in the hosted smoke subset
mlf_data <- function(n = 400, seed = 20261125) {
  set.seed(seed)
  x <- stats::rexp(n) - 1
  m1 <- 0.5 * x + stats::rexp(n) - 1
  m2 <- 0.3 * x + 0.2 * m1 + (stats::rchisq(n, 2) - 2) / 2
  y <- 0.4 * m1 + 0.3 * m2 + 0.1 * x + (stats::rexp(n) - 1) * (1 + 0.5 * abs(x))
  data.frame(x = x, m1 = m1, m2 = m2, y = y, z = stats::rnorm(n))
}

mlf_latent_data <- function() {
  set.seed(7)
  n <- 500
  f <- stats::rexp(n) - 1
  d <- data.frame(y1 = f + stats::rexp(n) - 1, y2 = 0.8 * f + stats::rexp(n) - 1, y3 = 1.1 * f + stats::rexp(n) - 1,
                  x = stats::rnorm(n))
  d$y1 <- d$y1 + 0.3 * d$x
  d
}

mlf_models <- list(
  over = "m1 ~ x\nm2 ~ x\ny ~ m1 + m2",
  chain = "m1 ~ x\nm2 ~ m1 + x\ny ~ m2",
  cov = "m1 ~ x + z\nm2 ~ x\ny ~ m1 + m2 + z",
  equal = "m1 ~ a*x\nm2 ~ a*x\ny ~ m1 + m2"
)
mlf_latent_model <- "f =~ y1 + y2 + y3\nf ~ x"

mlf_lavaan <- function(model, d, fixed_x, meanstructure = TRUE) {
  suppressWarnings(lavaan::sem(model, d, estimator = "MLF", fixed.x = fixed_x, meanstructure = meanstructure))
}

# Largest absolute gap between the fit's standard errors (or estimates) and lavaan's, matched by parameter name
# (lavaan lists a shared label once per occurrence; the fit lists it once).
mlf_gap <- function(fit, ref, what = c("se", "est")) {
  what <- match.arg(what)
  keep <- !duplicated(names(lavaan::coef(ref)))
  ref_v <- if (what == "se") sqrt(diag(lavaan::vcov(ref))) else lavaan::coef(ref)
  ref_v <- ref_v[keep]
  fit_v <- if (what == "se") sqrt(diag(vcov(fit))) else coef(fit)
  if (!setequal(names(fit_v), names(ref_v)) || length(fit_v) != length(ref_v)) return(Inf)
  max(abs(unname(fit_v[names(ref_v)]) - unname(ref_v)))
}

# TRUE when the fit equals lavaan's MLF at 1e-5: estimates, standard errors, chi-square, df, p-value and, with a mean
# structure, logLik, AIC and BIC (without one the information criteria count parameters differently in the two
# packages for ML as well, so they are not part of the MLF comparison there).
mlf_agrees <- function(fit, ref, tol = 1e-5, ic = TRUE) {
  g <- generics::glance(fit)
  fm <- lavaan::fitMeasures(ref, c("chisq", "df", "pvalue", "logl", "aic", "bic"))
  mlf_gap(fit, ref, "est") < tol && mlf_gap(fit, ref, "se") < tol &&
    abs(g$chisq - fm[["chisq"]]) < tol * max(1, fm[["chisq"]]) && g$df == fm[["df"]] &&
    abs(g$p_value - fm[["pvalue"]]) < tol &&
    (!ic || (abs(g$logLik - fm[["logl"]]) < tol * max(1, abs(fm[["logl"]])) &&
               abs(g$AIC - fm[["aic"]]) < tol * max(1, abs(fm[["aic"]])) &&
               abs(g$BIC - fm[["bic"]]) < tol * max(1, abs(fm[["bic"]]))))
}

test_that("MLF equals lavaan's MLF across models, fixed_x and meanstructure (1e-5)", {
  skip_if_not_installed("lavaan")
  d <- mlf_data()
  for (nm in names(mlf_models)) {
    for (fx in c(TRUE, FALSE)) {
      for (ms in c(TRUE, FALSE)) {
        fit <- fit_sem(mlf_models[[nm]], d, estimator = "MLF", fixed_x = fx, meanstructure = ms)
        ref <- mlf_lavaan(mlf_models[[nm]], d, fx, ms)
        expect_true(mlf_agrees(fit, ref, ic = ms),
                    info = sprintf("%s, fixed_x = %s, meanstructure = %s", nm, fx, ms))
      }
    }
  }
})

test_that("MLF on a latent-variable model equals lavaan's MLF (fixed_x TRUE and FALSE)", {
  skip_if_not_installed("lavaan")
  d <- mlf_latent_data()
  for (fx in c(TRUE, FALSE)) {
    fit <- fit_sem(mlf_latent_model, d, estimator = "MLF", fixed_x = fx)
    expect_true(mlf_agrees(fit, mlf_lavaan(mlf_latent_model, d, fx)), info = paste("fixed_x =", fx))
  }
})

test_that("MLF is not trivially ML: its standard errors differ from the model-based ones on these data", {
  d <- mlf_data()
  ml <- fit_sem(mlf_models$over, d)
  mlf <- fit_sem(mlf_models$over, d, estimator = "MLF")
  expect_gt(max(abs(sqrt(diag(vcov(mlf))) - sqrt(diag(vcov(ml))))), 1e-3)
})

test_that("MLF keeps the ML estimates, chi-square, logLik, AIC and BIC bit for bit", {
  d <- mlf_data()
  for (m in c(mlf_models$over, mlf_models$equal)) {
    ml <- fit_sem(m, d)
    mlf <- fit_sem(m, d, estimator = "MLF")
    expect_identical(mlf@theta, ml@theta)
    expect_identical(mlf@f, ml@f)
    expect_identical(mlf@df, ml@df)
    gl_ml <- generics::glance(ml)
    gl_mlf <- generics::glance(mlf)
    expect_identical(names(gl_mlf), names(gl_ml))
    expect_identical(gl_mlf, gl_ml)
    expect_false(any(c("chisq_scaled", "scaling_factor", "p_value_scaled") %in% names(gl_mlf)))
    expect_identical(stats::logLik(mlf), stats::logLik(ml))
    expect_identical(mlf@diagnostics$estimator, "MLF")
    expect_identical(mlf@diagnostics$se_type, "firstorder")
  }
})

test_that("an explicit se_type = 'model' is the default of MLF; the first-order covariance is symmetric and PD", {
  d <- mlf_data()
  dflt <- fit_sem(mlf_models$over, d, estimator = "MLF")
  explicit <- fit_sem(mlf_models$over, d, estimator = "MLF", se_type = "model")
  expect_identical(explicit@vcov, dflt@vcov)
  expect_true(isSymmetric(dflt@vcov))
  expect_true(all(eigen(dflt@vcov, symmetric = TRUE, only.values = TRUE)$values > 0))
  # the table's standard errors and a defined parameter come from the same covariance
  m <- "m1 ~ a*x\ny ~ b*m1 + x\nab := a*b"
  fit <- fit_sem(m, d, estimator = "MLF")
  tab <- generics::tidy(fit)
  expect_equal(tab$std_error[match(c("m1~x", "y~m1"), tab$term)], unname(sqrt(diag(vcov(fit)))[c("m1~x", "y~m1")]),
               tolerance = 1e-10)
  expect_true(all(is.finite(fit@defined$se)))
})

test_that("MLF refuses what it has no oracle for, with classed errors and the reason", {
  d <- mlf_data()
  m <- mlf_models$over
  fail <- function(..., class) expect_error(fit_sem(m, d, estimator = "MLF", ...), class = class)
  fail(information = "expected", class = "medfit_error_mlf_information")
  fail(information = "observed", class = "medfit_error_mlf_information")
  fail(information = "expected", class = "medfit_error_mlf")
  expect_error(fit_sem(m, d, estimator = "MLF", information = "expected"), "first-order", fixed = TRUE)
  fail(se_type = "sandwich", class = "medfit_error_mlf_se_type")
  expect_error(fit_sem(m, d, estimator = "MLF", se_type = "sandwich"), "se_type", fixed = TRUE)
  fail(weights = rep(1, nrow(d)), class = "medfit_error_mlf_weights")
  fail(missing = "fiml", class = "medfit_error_mlf_missing")
  d$id <- rep(1:40, each = 10)
  expect_error(fit_sem("level: 1\nm1 ~ x\nlevel: 2\nm1 ~ z", d, estimator = "MLF", cluster = "id"),
               class = "medfit_error_mlf_twolevel")
  expect_error(fit_sem(paste0("m1 ~ a*x\ny ~ b*m1 + cp*x\n", "cp == a*b"), d, estimator = "MLF"),
               class = "medfit_error_mlf_constraints")
  expect_error(fit_sem("m1 ~ a*x\ny ~ b*m1 + x\na*b > 0.1", d, estimator = "MLF"),
               class = "medfit_error_mlf_constraints")
  b <- data.frame(x = stats::rnorm(200))
  b$y <- 0.01 * b$x + stats::rnorm(200)
  expect_error(fit_sem("y ~ x\ny ~~ lower(1.5)*y", b, estimator = "MLF"), class = "medfit_error_mlf_bounds")
  expect_error(fit_sem("y ~ x\ny ~~ lower(1.5)*y", b, estimator = "MLF"), "y~~y", fixed = TRUE)
  # the other lavaan estimators stay refused, and the message now offers MLF
  expect_error(fit_sem(m, d, estimator = "WLSMV"), class = "medfit_error_estimator")
  expect_error(fit_sem(m, d, estimator = "WLSMV"), "MLF", fixed = TRUE)
})

test_that("MLR and ML refusals and the MLF classes do not overlap", {
  d <- mlf_data()
  err <- tryCatch(fit_sem(mlf_models$over, d, estimator = "MLF", weights = rep(1, nrow(d))), error = identity)
  expect_false(inherits(err, "medfit_error_mlr"))
  err <- tryCatch(fit_sem(mlf_models$over, d, estimator = "MLR", weights = rep(1, nrow(d))), error = identity)
  expect_false(inherits(err, "medfit_error_mlf"))
})

test_that("fit_mediation(engine = 'sem') forwards estimator = 'MLF' and keeps its first-order covariance", {
  d <- mlf_data()
  m <- "m1 ~ x\ny ~ m1 + x"
  args <- list(estimator = "MLF", outcome = "y")
  fm <- fit_mediation(model = m, data = d, treatment = "x", mediator = "m1", engine = "sem", engine_args = args)
  direct <- extract_mediation(fit_sem(m, d, estimator = "MLF"), treatment = "x", mediator = "m1", outcome = "y")
  expect_equal(fm@vcov, direct@vcov, tolerance = 0)
  ml <- fit_mediation(model = m, data = d, treatment = "x", mediator = "m1", engine = "sem",
                      engine_args = list(outcome = "y"))
  expect_gt(max(abs(fm@vcov - ml@vcov)), 1e-6)
  expect_equal(fm@estimates, ml@estimates, tolerance = 0)
  expect_error(fit_mediation(model = m, data = d, treatment = "x", mediator = "m1", engine = "sem",
                             se_type = "sandwich", engine_args = args), class = "medfit_error_mlf_se_type")
})

test_that("mbco_sem() accepts an MLF fit (the refits are model-based; only the likelihood is used)", {
  d <- mlf_data()
  m <- "m1 ~ a*x\ny ~ b*m1 + x"
  tst <- suppressWarnings(mbco_sem(fit_sem(m, d, estimator = "MLF"), a = "a", b = "b"))
  ref <- suppressWarnings(mbco_sem(fit_sem(m, d), a = "a", b = "b"))
  expect_equal(unlist(tst[c("chisq", "df")]), unlist(ref[c("chisq", "df")]), tolerance = 1e-8)
})

test_that("planted defect: the model information in place of the outer product fails the oracle", {
  skip_if_not_installed("lavaan")
  d <- mlf_data()
  ref <- mlf_lavaan(mlf_models$over, d, TRUE)
  expect_true(mlf_agrees(fit_sem(mlf_models$over, d, estimator = "MLF"), ref))
  testthat::local_mocked_bindings(
    .sem_info_firstorder = function(theta, ram, smp, ctr = NULL) .sem_info_observed(theta, ram, smp, ctr)
  )
  expect_false(mlf_agrees(fit_sem(mlf_models$over, d, estimator = "MLF"), ref))
})

test_that("planted defect: the fixed exogenous block freed (fixed_x ignored) fails the fixed.x = TRUE oracle", {
  skip_if_not_installed("lavaan")
  d <- mlf_data()
  ref <- mlf_lavaan(mlf_models$over, d, TRUE)
  expect_true(mlf_agrees(fit_sem(mlf_models$over, d, estimator = "MLF", fixed_x = TRUE), ref))
  orig <- medfit:::.sem_fit_syntax
  testthat::local_mocked_bindings(
    .sem_fit_syntax = function(...) {
      a <- list(...)
      a$fixed_x <- FALSE
      do.call(orig, a)
    }
  )
  expect_false(mlf_agrees(fit_sem(mlf_models$over, d, estimator = "MLF", fixed_x = TRUE), ref))
})

test_that("planted defect: MLF silently treated as ML fails the oracle", {
  skip_if_not_installed("lavaan")
  d <- mlf_data()
  ref <- mlf_lavaan(mlf_models$over, d, TRUE)
  bad <- sem_mutate(fit_sem, "se_type <- \"firstorder\"", "se_type <- se_type")
  expect_true(mlf_agrees(fit_sem(mlf_models$over, d, estimator = "MLF"), ref))
  expect_false(mlf_agrees(bad(mlf_models$over, d, estimator = "MLF"), ref))
})

test_that("planted defect: dropping the information refusal lets MLF + information through (the test catches it)", {
  d <- mlf_data()
  bad <- sem_mutate(medfit:::.sem_mlf_guard, "if (!info_unset) {", "if (FALSE) {")
  testthat::local_mocked_bindings(.sem_mlf_guard = bad)
  fit <- suppressWarnings(fit_sem(mlf_models$over, d, estimator = "MLF", information = "expected"))
  expect_true(S7::S7_inherits(fit, SEMFit))
})

# The product-term warnings name what the user can do: on the MLF path the internal se_type value "firstorder" is not
# an argument value and se_type = "sandwich" is refused, so the advice is estimator = "MLR". The ML and MLR texts are
# pinned byte for byte.
mlf_product_warnings <- function(estimator, ...) {
  set.seed(20261125)
  n <- 400
  x <- stats::rexp(n) - 1
  m1 <- 0.5 * x + stats::rexp(n) - 1
  d <- data.frame(x = x, m1 = m1, y = 0.4 * m1 + 0.1 * x + stats::rexp(n) - 1)
  msgs <- character()
  withCallingHandlers(
    fit_sem("m1 ~ x\ny ~ m1 + x + x:m1", d, estimator = estimator, ...),
    warning = function(w) {
      msgs <<- c(msgs, conditionMessage(w))
      invokeRestart("muffleWarning")
    }
  )
  msgs
}

test_that("a product term under MLF warns with advice the user can follow (estimator = 'MLR'), not internals", {
  w <- mlf_product_warnings("MLF")
  expect_length(w, 2L)
  expect_match(w[1L], "the model test is not valid for this model", fixed = TRUE)
  expect_match(w[1L], "first-order information", fixed = TRUE)
  expect_match(w[2L], "estimator = \"MLR\"", fixed = TRUE)
  expect_match(w[2L], "product term (m1:x)", fixed = TRUE)
  for (msg in w) {
    expect_false(grepl("firstorder", msg, fixed = TRUE))
    expect_false(grepl("sandwich standard errors (observed", msg, fixed = TRUE))
  }
  expect_false(grepl("se_type = \"sandwich\"", w[2L], fixed = TRUE))
  # the first warning keeps its class
  fit_it <- function() {
    withCallingHandlers(
      fit_sem("m1 ~ x\ny ~ m1 + x + x:m1", mlf_data(), estimator = "MLF"),
      warning = function(w) {
        if (inherits(w, "medfit_warning_product_modeltest")) stop("classed")
        invokeRestart("muffleWarning")
      }
    )
  }
  cls <- tryCatch(fit_it(), error = conditionMessage)
  expect_identical(cls, "classed")
})

test_that("the ML and MLR product-term warning texts are unchanged (pinned byte for byte)", {
  modeltest <- paste0("the model test is not valid for this model: the product 'm1:x' has an endogenous factor ",
                      "('m1'). `glance()` and `summary()` report the chi-square, df and p-value as NA, and ",
                      "`anova()` and `mbco_sem()` refuse. The coefficients equal equation-wise OLS, and the sandwich ",
                      "standard errors (observed information) are unaffected.")
  ml <- mlf_product_warnings("ML")
  expect_identical(ml, c(modeltest, paste0("the model has a product term (m1:x) and `se_type = \"model\"`: ",
                                           "model-based standard errors assume normality, which a product violates. ",
                                           "`se_type = \"sandwich\"` is recommended.")))
  expect_identical(mlf_product_warnings("MLR"), modeltest)
  expect_identical(mlf_product_warnings("ML", se_type = "sandwich"), modeltest)
})

# print() and summary() (and its `information` field) show the information the standard errors come from:
# first-order for MLF (the slot keeps the optimizer gate's "observed"), and the ML, MLR, MLM and MLMV lines are pinned
# byte for byte.
mlf_info_lines <- function(fit) {
  pr <- utils::capture.output(print(fit))
  sm <- utils::capture.output(print(summary(fit)))
  c(print = grep("Information:", pr, value = TRUE), summary = grep("Information:", sm, value = TRUE),
    se_print = grep("Std. errors:", pr, value = TRUE), se_summary = grep("Standard errors:", sm, value = TRUE))
}

test_that("print() and summary() say first-order information for MLF and keep the other lines", {
  d <- mlf_data()
  model <- mlf_models$over
  info <- function(est, ...) unname(mlf_info_lines(fit_sem(model, d, estimator = est, ...)))
  expect_identical(info("MLF"), c("  Information:   first-order", "Information: first-order",
                                  "  Std. errors:   first-order information (MLF)",
                                  "Standard errors: first-order information (MLF)"))
  # pinned: the text of the other estimators does not change
  expect_identical(info("ML"), c("  Information:   observed", "Information: observed",
                                 "  Std. errors:   model-based", "Standard errors: model-based"))
  expect_identical(info("MLR"), c("  Information:   observed", "Information: observed",
                                  "  Std. errors:   sandwich (robust)", "Standard errors: sandwich (robust)"))
  expect_identical(info("ML", information = "expected")[1:2], c("  Information:   expected", "Information: expected"))
  expect_identical(info("MLM")[1:2], c("  Information:   expected", "Information: expected"))
  expect_identical(info("MLMV")[1:2], c("  Information:   expected", "Information: expected"))
  expect_identical(info("MLMVS")[1:2], c("  Information:   expected", "Information: expected"))
  # the slot keeps the optimizer gate's information; the summary field names the information of the standard errors
  fit <- fit_sem(model, d, estimator = "MLF")
  expect_identical(fit@information, "observed")
  expect_identical(summary(fit)$information, "first-order")
  expect_identical(fit@diagnostics$se_type, "firstorder")
})
