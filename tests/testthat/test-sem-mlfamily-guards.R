# Hosted structural guard for the ML-family estimators (MLF, MLM, MLMV, MLMVS; plan M1 to M3 and grill D8). The
# numerical oracle tests (test-sem-mlf.R, test-sem-mlm.R, test-sem-mlmv.R, test-sem-mlmvs.R and their -qa files) are
# local-only, so this file keeps the cheap checks on the hosted smoke subset: every refusal below is raised before any
# optimization, and the fit-using tests (the D9 warning, two small MLM fits, and one MLMVS fit against lavaan's
# numbers) cost about a second. The class family of each estimator is the contract
# (medfit_error_<estimator>_<what>, also medfit_error_<estimator>), and the families do not overlap.

mf_data <- medfit::mediation_demo
mf_model <- "mediator1 ~ treatment\noutcome ~ mediator1 + treatment"

mf_refusals <- function(est) {
  cls <- function(what) paste0("medfit_error_", tolower(est), "_", what)
  list(
    list(quote(fit_sem(mf_model, mf_data, estimator = est, information = "observed")), cls("information")),
    list(quote(fit_sem(mf_model, mf_data, estimator = est, se_type = "sandwich")), cls("se_type")),
    list(quote(fit_sem(mf_model, mf_data, estimator = est, weights = rep(1, nrow(mf_data)))), cls("weights")),
    list(quote(fit_sem(mf_model, mf_data, estimator = est, missing = "fiml")), cls("missing")),
    list(quote(fit_sem(paste("level: 1", mf_model, "level: 2", "mediator1 ~ covariate2", sep = "\n"),
                       transform(mf_data, id = rep(1:40, each = 10)), estimator = est, cluster = "id")),
         cls("twolevel")),
    list(quote(fit_sem("mediator1 ~ a*treatment\noutcome ~ b*mediator1 + cp*treatment\ncp == a*b", mf_data,
                       estimator = est)), cls("constraints")),
    list(quote(fit_sem("mediator1 ~ a*treatment\noutcome ~ b*mediator1 + treatment\na - b > 0.1", mf_data,
                       estimator = est)), cls("constraints"))
  )
}

test_that("each ML-family estimator refuses what it has no oracle for, with its own classed error", {
  for (est in c("MLF", "MLM", "MLMV", "MLMVS")) {
    for (r in mf_refusals(est)) {
      expect_error(eval(r[[1L]]), class = r[[2L]], info = paste(est, r[[2L]]))
      expect_error(eval(r[[1L]]), class = paste0("medfit_error_", tolower(est)), info = est)
    }
  }
})

test_that("the refusal families do not overlap and the MLR one is untouched", {
  for (est in c("MLF", "MLM", "MLMV", "MLMVS")) {
    err <- tryCatch(fit_sem(mf_model, mf_data, estimator = est, weights = rep(1, nrow(mf_data))), error = identity)
    for (other in setdiff(c("mlr", "mlf", "mlm", "mlmv", "mlmvs"), tolower(est))) {
      expect_false(inherits(err, paste0("medfit_error_", other)), info = paste(est, other))
    }
  }
  expect_error(fit_sem(mf_model, mf_data, estimator = "MLR", weights = rep(1, nrow(mf_data))),
               class = "medfit_error_mlr_weights")
})

test_that("MLM, MLMV and MLMVS refuse a partial fixed_x and an endogenous product before any fit", {
  for (est in c("MLM", "MLMV", "MLMVS")) {
    cls <- function(what) paste0("medfit_error_", tolower(est), "_", what)
    expect_error(fit_sem("mediator1 ~ treatment + covariate1\noutcome ~ mediator1 + treatment", mf_data,
                         estimator = est, fixed_x = "treatment"), class = cls("fixed_x"))
    expect_error(fit_sem("mediator1 ~ treatment\noutcome ~ mediator1 + treatment + treatment:mediator1", mf_data,
                         estimator = est), class = cls("product"))
  }
})

test_that("an unknown estimator is refused and the message lists the six offered values", {
  err <- tryCatch(fit_sem(mf_model, mf_data, estimator = "WLSMV"), error = identity)
  expect_s3_class(err, "medfit_error_estimator")
  for (est in c("ML", "MLR", "MLF", "MLM", "MLMV", "MLMVS")) expect_match(conditionMessage(err), est, fixed = TRUE)
  expect_identical(eval(formals(fit_sem)$estimator), c("ML", "MLR", "MLF", "MLM", "MLMV", "MLMVS"))
  for (e in c("GLS", "ULS", "WLS", "DWLS")) {
    expect_error(fit_sem(mf_model, mf_data, estimator = e), class = "medfit_error_estimator")
  }
})

# The `information` the summary reports is the one the standard errors use: first-order for MLF. The S7 slot
# `@information` keeps the optimizer gate's setting ("observed" or "expected": the validator allows only those, and
# mbco_sem() and compare_lr() refit with it), so the slot and the summary list can differ for an MLF fit.
test_that("summary()$information names the information the standard errors use, and the slot is unchanged", {
  small <- mf_data[1:150, ]
  mlf <- fit_sem(mf_model, small, estimator = "MLF")
  expect_identical(summary(mlf)$information, "first-order")
  expect_match(paste(utils::capture.output(print(summary(mlf))), collapse = "\n"), "Information: first-order",
               fixed = TRUE)
  expect_identical(mlf@information, "observed")
  expect_identical(summary(fit_sem(mf_model, small))$information, "observed")
  expect_identical(summary(fit_sem(mf_model, small, information = "expected"))$information, "expected")
  expect_identical(summary(fit_sem(mf_model, small, estimator = "MLM"))$information, "expected")
  expect_identical(summary(fit_sem(mf_model, small, estimator = "MLR"))$information, "observed")
})

# MLF with fixed_x = FALSE, the mean structure (the default) and a 0/1 exogenous variable: the first-order information
# is singular (as in lavaan), which the docs state with the workarounds; they must work.
test_that("MLF with a free 0/1 exogenous variable has NA standard errors; fixed_x = TRUE and MLR work", {
  set.seed(2)
  d <- data.frame(x = stats::rnorm(300), w = stats::rbinom(300, 1, 0.5))
  d$m1 <- 0.4 * d$x + 0.3 * d$w + stats::rexp(300) - 1
  d$y <- 0.4 * d$m1 + stats::rexp(300) - 1
  m <- "m1 ~ x + w\ny ~ m1"
  expect_warning(f <- fit_sem(m, d, estimator = "MLF", fixed_x = FALSE), "singular", fixed = TRUE)
  expect_true(all(is.na(sqrt(diag(vcov(f))))))
  expect_true(all(is.finite(sqrt(diag(vcov(fit_sem(m, d, estimator = "MLF", fixed_x = TRUE)))))))
  expect_true(all(is.finite(sqrt(diag(vcov(fit_sem(m, d, estimator = "MLR", fixed_x = FALSE)))))))
  # without the mean structure the information is not singular
  no_mean <- fit_sem(m, d, estimator = "MLF", fixed_x = FALSE, meanstructure = FALSE)
  expect_true(all(is.finite(sqrt(diag(vcov(no_mean))))))
})

# The run-time caveat on the plain difference (plan D9): anova() on a robust fit warns with a classed warning, once.
# The ML-silent case and the full matrix (MLR, MLM, MLMV, mbco_sem(), planted defects) are in
# test-sem-robust-difference.R.
test_that("anova() on an MLM fit raises medfit_warning_robust_difference once", {
  small <- mf_data[1:150, ]
  m0 <- "mediator1 ~ treatment\noutcome ~ mediator1"
  w <- NULL
  n <- 0L
  withCallingHandlers(
    anova(fit_sem(m0, small, estimator = "MLM"), fit_sem(mf_model, small, estimator = "MLM")),
    warning = function(cnd) {
      if (inherits(cnd, "medfit_warning_robust_difference")) {
        n <<- n + 1L
        w <<- cnd
        invokeRestart("muffleWarning")
      }
    }
  )
  expect_identical(n, 1L)
  expect_match(conditionMessage(w), "estimator = \"MLM\"", fixed = TRUE)
})

# The one hosted MLMVS number (finding 1 of the PR #625 review: both numeric MLMVS files are local-only, so a hosted
# run would otherwise pass with a broken statistic). The constants are lavaan 0.7-3 output for
# lavaan::sem(model, d, estimator = "MLMVS", fixed.x = TRUE, meanstructure = TRUE) on the data below (seed 20261209,
# n = 150, t(3) errors and a skewed exposure), pasted to 6 significant digits. The model has df = 2, not 1: at df = 1
# df* is exactly 1 and the statistic equals the MLM one, so the Satterthwaite step would go untested. Here df* = 1.3415
# (fractional) and the MLM statistic is 7.90358, so a swap of the MLM factor or a rounded df* fails the comparison.
test_that("MLMVS equals lavaan 0.7-3's scaled statistic, factor, scaled df and p-value at df = 2 (1e-5)", {
  set.seed(20261209)
  n <- 150
  x <- stats::rexp(n) - 1
  m1 <- 0.5 * x + stats::rt(n, 3)
  m2 <- 0.3 * x + 0.2 * m1 + stats::rt(n, 3)
  y <- 0.4 * m1 + 0.3 * m2 + 0.1 * x + stats::rt(n, 3)
  d <- data.frame(x = x, m1 = m1, m2 = m2, y = y)
  m_vs <- "m1 ~ x\nm2 ~ x\ny ~ m1 + m2"
  g <- generics::glance(fit_sem(m_vs, d, estimator = "MLMVS"))
  expect_equal(g$df, 2)
  expect_equal(g$chisq, 19.8081, tolerance = 1e-5)
  expect_equal(g$chisq_scaled, 5.30135, tolerance = 1e-5)
  expect_equal(g$scaling_factor, 3.73642, tolerance = 1e-5)
  expect_equal(g$df_scaled, 1.34151, tolerance = 1e-5)
  expect_equal(g$p_value_scaled, 0.0346706, tolerance = 1e-5)
  # and anova() against a nested model carries the D9 caveat, once, naming the estimator
  n_warn <- 0L
  withCallingHandlers(
    anova(fit_sem("m1 ~ x\nm2 ~ 0*x\ny ~ m1 + m2", d, estimator = "MLMVS"), fit_sem(m_vs, d, estimator = "MLMVS")),
    warning = function(cnd) {
      if (inherits(cnd, "medfit_warning_robust_difference")) {
        n_warn <<- n_warn + 1L
        expect_match(conditionMessage(cnd), "estimator = \"MLMVS\"", fixed = TRUE)
        invokeRestart("muffleWarning")
      }
    }
  )
  expect_identical(n_warn, 1L)
})
