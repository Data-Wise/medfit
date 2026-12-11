# D1 acceptance matrix (ledger D2, criterion 1), local-only: the scaled statistic with a partial `fixed_x` subset equals
# lavaan's recast model on 20 seeds, six configurations (two, one, one other pair and all but one exogenous variable
# fixed; no mean structure; a linear equality constraint) and four estimators (MLR also with the expected
# information): the estimates and standard errors of the parameters that mean the same thing in both models, the
# scaling factor, the scaled statistic, and for MLMV the shift, for MLMVS the scaled df. Measured maximum gaps at the
# time of writing: coefficients 5e-9, SEs 4e-7, factor 1.5e-6, scaled statistic 1.5e-6 (lavaan stops its optimizer about
# 1e-6 from the optimum, the same band as the 1e-5 tolerance of the other lavaan comparisons of this file's family).
skip_unless_local()
skip_if_not_installed("lavaan")

test_that("partial fixed_x scaled statistic equals the lavaan recast on 20 seeds x 6 configurations x 4 estimators", {
  for (seed in 1:20) {
    d <- nz_data(seed)
    for (cn in names(nzm_configs)) {
      for (est in c("MLR", "MLM", "MLMV", "MLMVS")) {
        for (inf in if (est == "MLR" && cn == "two_fixed") c("observed", "expected") else "observed") {
          gp <- nzm_gaps(nzm_configs[[cn]], d, est, inf)
          info <- sprintf("seed %d, %s, %s, %s information", seed, cn, est, inf)
          expect_identical(unname(gp[["df"]]), 0, info = info)
          expect_lt(gp[["coef"]], 1e-5, label = paste("coef gap", info))
          expect_lt(gp[["se"]], 1e-5, label = paste("se gap", info))
          expect_lt(gp[["factor"]], 1e-5, label = paste("factor gap", info))
          expect_lt(gp[["scaled"]], 1e-5, label = paste("scaled gap", info))
          if (est == "MLMV") expect_lt(gp[["shift"]], 1e-5, label = paste("shift gap", info))
          if (est == "MLMVS") expect_lt(gp[["df_scaled"]], 1e-5, label = paste("df* gap", info))
        }
      }
    }
  }
})

test_that("the hand derivation agrees with the engine across seeds, subsets, a mean-free model and a tie", {
  eq <- list(m = c("x", "cv", "w"), y = c("m", "x", "c2"))
  for (seed in c(3, 7, 11)) {
    d <- nz_data(seed)
    for (cn in c("two_fixed", "one_fixed", "other_two", "no_mean")) {
      cfg <- nzm_configs[[cn]]
      md <- nz_model(eq, free = cfg$free, fixed = cfg$fixed, data = d, mean = cfg$mean)
      h <- nz_hand(md, nz_ols(md))
      f <- function(est) {
        generics::glance(fit_sem(cfg$syntax, d, estimator = est, fixed_x = cfg$fixed, meanstructure = cfg$mean))
      }
      info <- paste(seed, cn)
      expect_equal(f("MLR")$scaling_factor, h$mlr, tolerance = 1e-4, info = info)
      expect_equal(f("MLM")$scaling_factor, h$mlm, tolerance = 1e-6, info = info)
      expect_equal(f("MLMV")$scaling_factor, h$mlmv_scale, tolerance = 1e-6, info = info)
      expect_equal(f("MLMV")$shift_parameter, h$mlmv_shift, tolerance = 1e-6, info = info)
      expect_equal(f("MLMVS")$df_scaled, h$mlmvs_df, tolerance = 1e-6, info = info)
      expect_equal(f("MLMVS")$scaling_factor, h$mlmvs_factor, tolerance = 1e-6, info = info)
    }
  }
})

test_that("a product column left free by the subset equals the recast model with the product as a data column", {
  set.seed(3)
  n <- 250
  d <- data.frame(x = stats::rnorm(n), w = stats::rnorm(n))
  d$m <- 0.4 * d$x + 0.3 * d$w + stats::rexp(n) - 1
  d$y <- 0.4 * d$m + 0.2 * d$x * d$w + stats::rexp(n) - 1
  d$xw <- d$x * d$w
  for (est in c("MLR", "MLM", "MLMV", "MLMVS")) {
    g <- generics::glance(fit_sem("m ~ x + w\ny ~ m + x + w + x:w", d, estimator = est, fixed_x = c("x", "w")))
    lv <- suppressWarnings(lavaan::sem("m ~ x + w\ny ~ m + x + w + xw\nxw ~ x + w", d, estimator = est, fixed.x = TRUE,
                                       meanstructure = TRUE))
    fm <- lavaan::fitMeasures(lv, c("df", "chisq.scaled", "chisq.scaling.factor"))
    expect_equal(g$df, fm[["df"]], info = est)
    expect_equal(g$scaling_factor, fm[["chisq.scaling.factor"]], tolerance = 1e-5, info = est)
    expect_equal(g$chisq_scaled, fm[["chisq.scaled"]], tolerance = 1e-5, info = est)
  }
})

# Finding, not a gate (unchanged by D1: the standard errors are bit-identical to origin/dev): the engine holds the
# covariances of the fixed and the free exogenous variables as known, so the standard error of a free exogenous
# variable's own mean is the one conditional on them, about sqrt(1 - R^2) times the marginal sd / sqrt(n) (R^2 of the
# variable on the fixed ones), i.e. understated for a free variable that is correlated with the fixed ones (5 percent
# here: 0.0607 against 0.0640). The paths, intercepts and residual variances of the endogenous variables, which the
# acceptance matrix compares with the recast, are not affected. Variances and means of the free exogenous variables
# are not comparable one to one with the recast's (there they are conditional on the fixed variables).
test_that("the SE of a free exogenous mean is conditional on the fixed covariances (a finding)", {
  d <- nz_data(1)
  fit <- fit_sem(nzm_syntax, d, estimator = "ML", fixed_x = c("x", "w"))
  se_engine <- fit@table$se[fit@table$lhs == "cv" & fit@table$op == "~1"]
  marginal <- stats::sd(d$cv) / sqrt(nrow(d))
  r2 <- summary(stats::lm(cv ~ x + w, d))$r.squared
  expect_lt(se_engine, 0.97 * marginal)
  expect_equal(se_engine, sqrt(1 - r2) * marginal, tolerance = 0.01)
})
