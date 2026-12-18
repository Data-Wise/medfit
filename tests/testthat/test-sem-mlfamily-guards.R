# Hosted structural guard for the ML-family estimators (MLF, MLM, MLMV, MLMVS; plan M1 to M3 and grill D8). The
# numerical oracle tests (test-sem-mlf.R, test-sem-mlm.R, test-sem-mlmv.R, test-sem-mlmvs.R and their -qa files) are
# local-only, so this file keeps the cheap checks on the hosted smoke subset: the refusals below are raised before any
# optimization, and the fit-using tests (the D9 warning, the degenerate-scaling guard on real near-degenerate fits, one
# MLMVS fit against lavaan's numbers) run about 50 small fits, about 2.7 s in hosted mode (CI=true NOT_CRAN=true,
# measured 2026-12-10). The class family of each estimator is the contract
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

test_that("MLM, MLMV and MLMVS refuse a latent or nonrecursive partial fixed_x and an endogenous product", {
  for (est in c("MLM", "MLMV", "MLMVS")) {
    cls <- function(what) paste0("medfit_error_", tolower(est), "_", what)
    expect_error(fit_sem(pfx_latent, pfx_data(), estimator = est, fixed_x = "x"), class = cls("fixed_x"))
    expect_error(fit_sem(pfx_nonrec, pfx_nonrec_data(), estimator = est, fixed_x = "x"), class = cls("fixed_x"))
    # a recursive observed-variable subset runs (nuisance covariances, test-sem-mlfamily-partial-fixed-x.R)
    expect_no_error(fit_sem("mediator1 ~ treatment + covariate1\noutcome ~ mediator1 + treatment", mf_data,
                            estimator = est, fixed_x = "treatment"))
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

# The numerically degenerate scaled statistic (finding 1 of the Codex review of PR #625). `y ~ x` with `x ~~ 0.3*x`
# restricts the variance of a balanced binary predictor, whose centered squared deviations are constant, so the
# fourth-moment variance of the restricted moment is zero and tr(U Gamma) is roundoff (about 1e-16 against a scale of
# 4 to 6, never 0 exactly). Dividing by it gave scaled statistics of 1e15 with either sign, a p-value of 0 or 1, and a
# scaled df of 0.33 to 2.2 at df = 1. lavaan 0.7-3 reports NA. The guard (.sem_mlfamily_degenerate()) calls the scaling
# degenerate when tr(U Gamma) is at most 1e-10 times tr(W Gamma): the three seeds below sit at 1e-16 of it (six orders
# under the line), an ordinary fit at 0.05 or more and a near-balanced fit at 2e-5 (five and nine orders over it).
mf_degenerate <- function(est, seed, n0 = 100L) {
  set.seed(seed)
  d <- data.frame(x = c(rep(0, n0), rep(1, 200L - n0)))
  d$y <- 0.4 * d$x + stats::rt(200, 5)
  n <- 0L
  msg <- NULL
  fit <- withCallingHandlers(
    fit_sem("y ~ x\nx ~~ 0.3*x", d, estimator = est, fixed_x = FALSE, n_starts = 1),
    warning = function(cnd) {
      if (inherits(cnd, "medfit_warning_mlfamily_degenerate")) {
        n <<- n + 1L
        msg <<- cnd
        invokeRestart("muffleWarning")
      }
    }
  )
  list(fit = fit, n = n, cnd = msg, g = generics::glance(fit))
}

test_that("a degenerate fourth-moment projection gives NA scaled fields and one classed warning (MLM, MLMV, MLMVS)", {
  for (est in c("MLM", "MLMV", "MLMVS")) {
    for (seed in c(8, 1, 2)) {
      info <- paste(est, "seed", seed)
      r <- mf_degenerate(est, seed)
      expect_identical(r$n, 1L, info = info)
      expect_s3_class(r$cnd, "medfit_warning_mlfamily")
      msg <- if (is.null(r$cnd)) "" else conditionMessage(r$cnd)
      expect_match(msg, paste0("estimator = \"", est, "\""), fixed = TRUE, info = info)
      g <- r$g
      expect_equal(g$df, 1, info = info)
      expect_true(is.finite(g$chisq) && g$chisq > 0 && g$chisq < 20, info = info)
      expect_true(is.na(g$chisq_scaled), info = info)
      expect_true(is.na(g$scaling_factor), info = info)
      expect_true(is.na(g$p_value_scaled), info = info)
      if (est == "MLMV") expect_true(is.na(g$shift_parameter), info = info)
      if (est == "MLMVS") expect_true(is.na(g$df_scaled), info = info)
      # the fit records which check fired, for every estimator
      expect_identical(r$fit@diagnostics[[tolower(est)]]$degenerate, "trace_ratio", info = info)
      # the plain test, the estimates and the standard errors are untouched
      ml <- fit_sem("y ~ x\nx ~~ 0.3*x", r$fit@data, estimator = "ML", fixed_x = FALSE, n_starts = 1)
      expect_equal(g$chisq, generics::glance(ml)$chisq, tolerance = 1e-8, info = info)
      expect_equal(unname(coef(r$fit)), unname(coef(ml)), tolerance = 1e-6, info = info)
      expect_true(all(is.finite(sqrt(diag(vcov(r$fit))))), info = info)
    }
  }
})

test_that("a near-balanced binary predictor with a small but real trace keeps its scaled statistic (no warning)", {
  # 99 / 101: tr(U Gamma) is 1.4e-4 (2e-5 of tr(W Gamma)), roundoff is 1e-16, so the statistic is large and valid
  stat <- numeric()
  for (est in c("MLM", "MLMV", "MLMVS")) {
    r <- mf_degenerate(est, 1, n0 = 99L)
    expect_identical(r$n, 0L, info = est)
    expect_null(r$fit@diagnostics[[tolower(est)]]$degenerate, info = est)
    g <- r$g
    expect_true(is.finite(g$chisq_scaled) && g$chisq_scaled > 1e3, info = est)
    expect_true(is.finite(g$scaling_factor) && g$scaling_factor > 0 && g$scaling_factor < 0.01, info = est)
    expect_true(g$p_value_scaled >= 0 && g$p_value_scaled <= 1, info = est)
    if (est == "MLMVS") expect_equal(g$df_scaled, 1, tolerance = 1e-8)
    stat[[est]] <- g$chisq_scaled
  }
  # at df = 1 the three scaled statistics coincide
  expect_equal(stat[["MLMV"]], stat[["MLM"]], tolerance = 1e-6)
  expect_equal(stat[["MLMVS"]], stat[["MLM"]], tolerance = 1e-6)
})

# The guard itself, on synthetic traces (no fit): each branch of `.sem_mlfamily_degenerate()` and the boundary of each
# tolerance, so a removed branch or a mistuned constant (1e-12 or 1e-8 for the trace ratio, 1e-6 or 1e-10 for the df
# excess) turns one of these red on every host. NULL means usable; otherwise the reason string.
test_that(".sem_mlfamily_degenerate(): the trace-ratio line sits at 1e-10 of tr(W Gamma)", {
  dg <- medfit:::.sem_mlfamily_degenerate
  expect_identical(medfit:::.sem_mlfamily_zero_tol, 1e-10)
  # just below and just above the line, MLM (no second trace), scale 10, df 1
  expect_identical(dg(0.5e-9, NULL, 10, 1), "trace_ratio")
  expect_null(dg(2e-9, NULL, 10, 1))
  # exactly on the line (C7, ADR N-11): the cutoff is inclusive, so t1 = 1e-10 * scale is degenerate; the products
  # below are exact in double precision (checked), so a `<=` turned into `<` fails here and nowhere else
  expect_identical(dg(1e-9, NULL, 10, 1), "trace_ratio")
  expect_identical(dg(1e-10, NULL, 1, 1), "trace_ratio")
  expect_identical(dg(1e-8, 1e-16, 100, 1), "trace_ratio")
  expect_identical(1e-10 * 10, 1e-9)
  expect_identical(1e-10 * 100, 1e-8)
  expect_identical(dg(0, NULL, 10, 1), "trace_ratio")
  expect_identical(dg(-3e-16, NULL, 10, 1), "trace_ratio")
  # a clearly negative t1 (not roundoff: an impossible state for a PSD trace) is degenerate too, never usable
  expect_identical(dg(-1, NULL, 10, 1), "trace_ratio")
  expect_identical(dg(-1, 1, 10, 1), "trace_ratio")
  expect_identical(dg(-5, 25, 10, 1), "trace_ratio")
  expect_null(dg(1e-5 * 10, NULL, 10, 1))
  expect_null(dg(1, NULL, 10, 1))
  # the same line with a second trace that is consistent (t1^2 / t2 = df)
  expect_identical(dg(0.5e-9, 0.25e-18, 10, 1), "trace_ratio")
  expect_null(dg(2e-9, 4e-18, 10, 1))
  # a larger scale moves the line with it
  expect_identical(dg(0.5e-8, NULL, 100, 1), "trace_ratio")
  expect_null(dg(2e-8, NULL, 100, 1))
})

test_that(".sem_mlfamily_degenerate(): a trace that is not finite, or a scale that is not positive, is degenerate", {
  dg <- medfit:::.sem_mlfamily_degenerate
  expect_identical(dg(NaN, NULL, 10, 1), "nonfinite")
  expect_identical(dg(NA_real_, NULL, 10, 1), "nonfinite")
  expect_identical(dg(Inf, NULL, 10, 1), "nonfinite")
  expect_identical(dg(1, NULL, NA_real_, 1), "nonfinite")
  expect_identical(dg(1, NULL, Inf, 1), "nonfinite")
  expect_identical(dg(1, NULL, 0, 1), "nonfinite")
  expect_identical(dg(1, NULL, -2, 1), "nonfinite")
  expect_identical(dg(NaN, 1, 10, 1), "nonfinite")
})

test_that(".sem_mlfamily_degenerate(): a second trace that is not positive or not finite is degenerate", {
  dg <- medfit:::.sem_mlfamily_degenerate
  expect_null(dg(1, 1, 10, 1))
  expect_identical(dg(1, 0, 10, 1), "second_trace")
  expect_identical(dg(1, -1e-3, 10, 1), "second_trace")
  expect_identical(dg(1, NaN, 10, 1), "second_trace")
  expect_identical(dg(1, NA_real_, 10, 1), "second_trace")
  expect_identical(dg(1, Inf, 10, 1), "second_trace")
  # the second trace is not read for MLM
  expect_null(dg(1, NULL, 10, 1))
  # a second trace above t1^2 / df is an effective df below df: usable
  expect_null(dg(1, 0.5, 10, 2))
})

test_that(".sem_mlfamily_degenerate(): an effective df above df beyond 1e-8 is degenerate, rounding below is not", {
  dg <- medfit:::.sem_mlfamily_degenerate
  expect_identical(medfit:::.sem_mlfamily_df_tol, 1e-8)
  # t1^2 / t2 = df * (1 + excess); excess 2e-8 and 9.17e-7 (the review's MLMV case: effective df 1.000000917)
  for (df in c(1, 3)) {
    t1 <- df
    expect_identical(dg(t1, t1^2 / (df * (1 + 2e-8)), 10, df), "df_excess", info = paste("df =", df))
    expect_identical(dg(t1, t1^2 / (df * (1 + 9.17e-7)), 10, df), "df_excess", info = paste("df =", df))
    expect_null(dg(t1, t1^2 / (df * (1 + 4e-9)), 10, df))
    expect_null(dg(t1, t1^2 / (df * (1 + 3e-14)), 10, df))
    expect_null(dg(t1, t1^2 / df, 10, df))
  }
  # an effective df between 1 and df is fine (df = 3: t1^2 / t2 = 2.1); the same ratio at df = 1 is below 1, see the
  # df_low test
  expect_null(dg(3, 9 / 2.1, 10, 3))
  # the excess is relative to df, not absolute: df = 40 with an effective df 40 + 4e-7 (excess 1e-8 is the line)
  expect_null(dg(40, 1600 / 40.0000002, 1000, 40))
  expect_identical(dg(40, 1600 / 40.0000008, 1000, 40), "df_excess")
})

test_that(".sem_mlfamily_degenerate(): an effective df below 1 beyond 1e-8 is degenerate (df_low), rounding is not", {
  # Cauchy-Schwarz the other way: for nonnegative eigenvalues with a positive trace t2 <= t1^2, so t1^2 / t2 >= 1. The
  # review's case, t1 = 1, t2 = 5, df = 2 (effective df 0.2), was accepted before this check existed.
  dg <- medfit:::.sem_mlfamily_degenerate
  expect_identical(dg(1, 5, 10, 2), "df_low")
  expect_identical(dg(1, 5, 10, 1), "df_low")
  for (df in c(1, 2)) {
    # t1^2 / t2 = 1 - gap, tolerance line at a gap of 1e-8 (absolute: the bound is 1 at every df)
    expect_identical(dg(1, 1 / (1 - 2e-8), 10, df), "df_low", info = paste("df =", df))
    expect_identical(dg(1, 1 / (1 - 1e-6), 10, df), "df_low", info = paste("df =", df))
    expect_identical(dg(1, 1 / (1 - 0.3), 10, df), "df_low", info = paste("df =", df))
    expect_null(dg(1, 1 / (1 - 4e-9), 10, df))
    expect_null(dg(1, 1 / (1 - 3.5e-14), 10, df))
    expect_null(dg(1, 1, 10, df))
  }
  # the scale of t1 does not matter, only the ratio t1^2 / t2
  expect_identical(dg(7, 49 / 0.9, 1000, 2), "df_low")
  expect_null(dg(7, 49 / 1.5, 1000, 2))
  # the upper side is unchanged and the sides do not overlap: df = 1 sits between them
  expect_identical(dg(1, 1 / (1 + 2e-8), 10, 1), "df_excess")
  expect_null(dg(1, 1 / (1 + 4e-9), 10, 1))
  # MLM has no second trace and is not affected
  expect_null(dg(1, NULL, 10, 2))
  # the warning names it, and says what it is
  m <- conditionMessage(expect_warning(medfit:::.sem_mlfamily_warn_degenerate("MLMV", "df_low", 1, 5, 10, 2),
                                       class = "medfit_warning_mlfamily_degenerate"))
  expect_match(m, "is below 1 beyond rounding", fixed = TRUE)
  expect_match(m, "= 0.2", fixed = TRUE)
  expect_no_match(m, "exceeds df", fixed = TRUE)
})

test_that("an effective df above df is a negative MLMV shift: the excess line is a shift of about -5e-9 df", {
  # b = df - t1 * sqrt(df / t2) = df * (1 - sqrt(t1^2 / (df * t2))). By Cauchy-Schwarz t1^2 <= df * t2 for df
  # nonnegative eigenvalues, so a shift below zero beyond rounding is not a projection's trace.
  shift <- function(t1, t2, df) df - t1 * sqrt(df / t2)
  dg <- medfit:::.sem_mlfamily_degenerate
  t2_bad <- 1 / (1 + 9.17e-7)
  expect_lt(shift(1, t2_bad, 1), -4e-7)
  expect_identical(dg(1, t2_bad, 10, 1), "df_excess")
  t2_ok <- 1 / (1 + 4e-9)
  expect_gt(shift(1, t2_ok, 1), -3e-9)
  expect_null(dg(1, t2_ok, 10, 1))
  # whatever passes the guard has a shift of at least -5e-9 df; ordinary fits sit at a shift of 0 or above
  for (excess in c(0, 1e-14, 1e-9, 9e-9)) {
    expect_null(dg(2, 4 / (2 * (1 + excess)), 10, 2))
    expect_gt(shift(2, 4 / (2 * (1 + excess)), 2), -1e-8 * 2)
  }
})

test_that("the degenerate warning names the check that fired", {
  warn <- medfit:::.sem_mlfamily_warn_degenerate
  msg <- function(...) conditionMessage(expect_warning(warn(...), class = "medfit_warning_mlfamily_degenerate"))
  m1 <- msg("MLM", "trace_ratio", 1e-17, NULL, 10, 1)
  expect_match(m1, "roundoff level", fixed = TRUE)
  expect_match(m1, "at or below 1e-10 times tr(W Gamma)", fixed = TRUE)
  expect_match(m1, "cannot be told from rounding error or is too small to scale reliably", fixed = TRUE)
  expect_no_match(m1, "built from rounding error", fixed = TRUE)
  expect_match(m1, "estimator = \"MLM\"", fixed = TRUE)
  expect_no_match(m1, "shift", fixed = TRUE)
  m2 <- msg("MLMV", "second_trace", 1, -1e-20, 10, 1)
  expect_match(m2, "second trace", fixed = TRUE)
  expect_match(m2, "not finite or not positive", fixed = TRUE)
  expect_no_match(m2, "variance of the restricted moments is numerically zero", fixed = TRUE)
  m3 <- msg("MLMVS", "df_excess", 1, 1 / (1 + 9.17e-7), 10, 1)
  expect_match(m3, "exceeds df = 1", fixed = TRUE)
  expect_no_match(m3, "numerically zero", fixed = TRUE)
  m3b <- msg("MLMV", "df_low", 1, 5, 10, 2)
  expect_match(m3b, "below 1", fixed = TRUE)
  expect_no_match(m3b, "numerically zero", fixed = TRUE)
  m4 <- msg("MLM", "nonfinite", NA_real_, NULL, 10, 1)
  expect_match(m4, "is not finite", fixed = TRUE)
  expect_match(msg("MLMV", "trace_ratio", 1e-17, 1e-34, 10, 1), "shift_parameter", fixed = TRUE)
  expect_match(msg("MLMVS", "trace_ratio", 1e-17, 1e-34, 10, 1), "df_scaled", fixed = TRUE)
})

test_that("a real degenerate fit reports the trace-ratio check in its warning", {
  r <- mf_degenerate("MLMV", 8)
  expect_identical(r$n, 1L)
  expect_match(conditionMessage(r$cnd), "roundoff level", fixed = TRUE)
  expect_identical(r$fit@diagnostics$mlmv$degenerate, "trace_ratio")
})

# Real fits next to the boundary (the review's near-threshold family): `x ~~ v0*x` with v0 one standard error above the
# sample variance of a balanced binary x jittered by +-e. The traces are then at 1e-10 to 1e-11 of tr(W Gamma) and
# their roundoff decides the outcome, which differs by host. The invariant does not: a shift below zero beyond
# rounding, or an effective df above df beyond rounding, is never reported; the statistic is NA or valid.
# The trace-ratio line is relative to tr(W Gamma) (about 4 here), not absolute. A balanced binary x jittered by +-e has
# tr(U Gamma) of about 2e-10 (e = 5e-6) and 2.9e-10 (e = 6e-6): above 1e-10 in absolute terms, so a guard that forgot
# the scale would keep a scaled statistic made of rounding error, yet under 1e-10 of tr(W Gamma), so the right guard
# flags it. Roundoff (1e-16) is three orders under tr(U Gamma) here, so the outcome does not depend on the host.
test_that("a jittered balanced predictor with tr(U Gamma) above 1e-10 but under 1e-10 of tr(W Gamma) is flagged", {
  for (seed in c(42, 7)) {
    for (e in c(5e-6, 6e-6)) {
      set.seed(seed)
      x <- rep(0:1, each = 100)
      y <- 0.4 * x + stats::rt(200, 3)
      x <- x + e * rep(c(-1, 1), 100)
      q <- (x - mean(x))^2
      v <- mean(q)
      v0 <- v + 2 * sqrt(mean((q - v)^2) / 200)
      m <- paste0("y ~ x\nx ~~ ", sprintf("%.17f", v0), "*x")
      for (est in c("MLM", "MLMV", "MLMVS")) {
        info <- paste(est, "seed", seed, "e", e)
        n <- 0L
        fit <- withCallingHandlers(
          fit_sem(m, data.frame(x = x, y = y), estimator = est, fixed_x = FALSE, n_starts = 1),
          warning = function(cnd) {
            if (inherits(cnd, "medfit_warning_mlfamily_degenerate")) {
              n <<- n + 1L
              invokeRestart("muffleWarning")
            }
          }
        )
        dg <- fit@diagnostics[[tolower(est)]]
        # where the fit sits: tr(U Gamma) in (1e-10, 4e-10), under 1e-10 of tr(W Gamma) (4 to 6)
        expect_gt(dg$trace_ug, 1e-10, label = info)
        expect_lt(dg$trace_ug, 4e-10, label = info)
        expect_identical(dg$degenerate, "trace_ratio", info = info)
        expect_identical(n, 1L, info = info)
        g <- generics::glance(fit)
        expect_true(is.na(g$chisq_scaled), info = info)
        expect_true(is.na(g$scaling_factor), info = info)
        expect_true(is.na(g$p_value_scaled), info = info)
        if (est == "MLMV") expect_true(is.na(g$shift_parameter), info = info)
        if (est == "MLMVS") expect_true(is.na(g$df_scaled), info = info)
      }
    }
  }
})

test_that("near-degenerate fits never report a negative shift or an effective df outside [1, df]", {
  for (e in c(9e-6, 9.5e-6, 1e-5, 1.077411765e-5, 1.5e-5, 3e-5, 1e-4)) {
    set.seed(42)
    x <- rep(0:1, each = 100)
    y <- 0.4 * x + stats::rt(200, 3)
    x <- x + e * rep(c(-1, 1), 100)
    q <- (x - mean(x))^2
    v <- mean(q)
    v0 <- v + 2 * sqrt(mean((q - v)^2) / 200)
    m <- paste0("y ~ x\nx ~~ ", sprintf("%.17f", v0), "*x")
    for (est in c("MLMV", "MLMVS")) {
      info <- paste(est, e)
      n <- 0L
      fit <- withCallingHandlers(
        fit_sem(m, data.frame(x = x, y = y), estimator = est, fixed_x = FALSE, n_starts = 1),
        warning = function(cnd) {
          if (inherits(cnd, "medfit_warning_mlfamily_degenerate")) {
            n <<- n + 1L
            invokeRestart("muffleWarning")
          }
        }
      )
      g <- generics::glance(fit)
      expect_lte(n, 1L)
      if (is.na(g$chisq_scaled)) {
        expect_identical(n, 1L, info = info)
        reason <- fit@diagnostics[[tolower(est)]]$degenerate
        expect_true(reason %in% c("trace_ratio", "df_excess", "df_low"), info = info)
      } else {
        expect_identical(n, 0L, info = info)
        expect_true(is.finite(g$chisq_scaled) && g$p_value_scaled >= 0 && g$p_value_scaled <= 1, info = info)
        # df = 1 here: the effective df t1^2 / t2 is within 1e-8 of 1 on either side (the roundoff sign differs by
        # host, so which of df_excess and df_low fires does too)
        if (est == "MLMV") {
          expect_gte(g$shift_parameter, -1e-8, label = info)
          expect_lte(g$shift_parameter, 1e-8, label = info)
        }
        if (est == "MLMVS") {
          expect_lte(g$df_scaled, g$df * (1 + 1e-8), label = info)
          expect_gte(g$df_scaled, 1 - 1e-8, label = info)
        }
      }
    }
  }
})

test_that("an ordinary fit is not flagged: the guard's ratio sits orders of magnitude above its tolerance", {
  fit <- fit_sem(mf_model, mf_data[1:150, ], estimator = "MLMVS")
  g <- generics::glance(fit)
  expect_false(is.na(g$chisq_scaled))
  expect_false(is.na(g$df_scaled))
  expect_null(fit@diagnostics$mlmvs$degenerate)
  fit_mlm <- fit_sem(mf_model, mf_data[1:150, ], estimator = "MLM")
  expect_null(fit_mlm@diagnostics$mlm$degenerate)
  expect_silent(fit_sem(mf_model, mf_data[1:150, ], estimator = "MLM"))
})

# The hosted `mbco_sem()` caveat for the newest estimator (the hosted D9 test above covers `anova()`; the full matrix is
# in test-sem-robust-difference.R, local).
test_that("mbco_sem() on an MLMVS fit raises medfit_warning_robust_difference exactly once", {
  f <- fit_sem("mediator1 ~ a*treatment\noutcome ~ b*mediator1 + treatment", mf_data[1:150, ], estimator = "MLMVS")
  n <- 0L
  msg <- NULL
  withCallingHandlers(
    mbco_sem(f, a = "a", b = "b"),
    warning = function(cnd) {
      if (inherits(cnd, "medfit_warning_robust_difference")) {
        n <<- n + 1L
        msg <<- conditionMessage(cnd)
        invokeRestart("muffleWarning")
      }
    }
  )
  expect_identical(n, 1L)
  expect_match(msg, "estimator = \"MLMVS\"", fixed = TRUE)
  expect_match(msg, "mbco_sem()", fixed = TRUE)
})
