# A saturated univariate model (y ~~ y, df 0) under MLM, MLMV and MLMVS, with and without a mean structure.
# Hand oracle for y = 1:25: n = 25, mean 13, ML variance sum((y - 13)^2) / n = 52. The robust SEs are
# sqrt(52 / n) for the mean and sqrt((m4 - 52^2) / n) for the variance, with m4 = mean((y - 13)^4).
test_that("y ~~ y fits under MLM, MLMV and MLMVS with the hand-computed estimates and robust SEs", {
  y <- as.numeric(1:25)
  d <- data.frame(y = y)
  n <- length(y)
  dev <- y - mean(y)
  v <- mean(dev^2)
  se_mean <- sqrt(v / n)
  se_var <- sqrt((mean(dev^4) - v^2) / n)
  expect_equal(v, 52)
  for (est in c("MLM", "MLMV", "MLMVS")) {
    fit <- fit_sem("y ~~ y", d, estimator = est, meanstructure = TRUE)
    expect_equal(coef(fit), c("y~~y" = 52, "y~1" = 13), tolerance = 1e-6, info = est)
    expect_equal(sqrt(diag(vcov(fit))), c("y~~y" = se_var, "y~1" = se_mean),
                 tolerance = 1e-6, info = est)
    shifted <- fit_sem("y ~~ y", data.frame(y = y + 7), estimator = est, meanstructure = TRUE)
    expect_equal(coef(shifted), coef(fit) + c(0, 7), tolerance = 1e-6)
    expect_equal(vcov(shifted), vcov(fit), tolerance = 1e-6)
    fit0 <- fit_sem("y ~~ y", d, estimator = est, meanstructure = FALSE)
    expect_equal(unname(coef(fit0)), 52, tolerance = 1e-6, info = est)
    expect_equal(unname(sqrt(diag(vcov(fit0)))), se_var, tolerance = 1e-6, info = est)
    for (obj in list(fit, fit0)) {
      g <- generics::glance(obj)
      expect_identical(g$df, 0)
      expect_identical(g$chisq_scaled, g$chisq)
      expect_true(is.na(g$scaling_factor))
    }
  }
})
