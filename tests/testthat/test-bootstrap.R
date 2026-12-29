# Tests for bootstrap_mediation()
#
# Test categories:
# 1. Parametric bootstrap
# 2. Nonparametric bootstrap
# 3. Plugin method
# 4. Parallel processing
# 5. Reproducibility and seed handling
# 6. Input validation / error handling
# 7. CI coverage properties

# --- Test Data Generators ---

# Generate simple mediation data
skip_on_cran() # Windows check time (0.21.3): runs in CI and the local full run

generate_mediation_data <- function(n = 200, a = 0.5, b = 0.3, c_prime = 0.2, seed = 123) {
  set.seed(seed)
  X <- rnorm(n)
  M <- a * X + rnorm(n)
  Y <- b * M + c_prime * X + rnorm(n)
  data.frame(X = X, M = M, Y = Y)
}

# Create a MediationData object from lm fits
create_test_mediation_data <- function(data) {
  fit_m <- lm(M ~ X, data = data)
  fit_y <- lm(Y ~ X + M, data = data)

  extract_mediation(
    fit_m,
    model_y = fit_y,
    treatment = "X",
    mediator = "M"
  )
}

# Simple indirect effect function (uses parameter names from extract_mediation)
indirect_effect <- function(theta) {
  theta["m_X"] * theta["y_M"]
}


# ==============================================================================
# Parametric Bootstrap
# ==============================================================================

test_that("parametric bootstrap returns BootstrapResult object", {


  data <- generate_mediation_data()
  med_data <- create_test_mediation_data(data)

  result <- bootstrap_mediation(
    statistic_fn = indirect_effect,
    method = "parametric",
    mediation_data = med_data,
    n_boot = 1000,
    seed = 123
  )

  expect_true(S7::S7_inherits(result, BootstrapResult))
  expect_equal(result@method, "parametric")
  expect_equal(result@n_boot, 1000L)
})


test_that("parametric bootstrap computes reasonable point estimate", {


  data <- generate_mediation_data(a = 0.5, b = 0.4, c_prime = 0.1)
  med_data <- create_test_mediation_data(data)

  result <- bootstrap_mediation(
    statistic_fn = indirect_effect,
    method = "parametric",
    mediation_data = med_data,
    n_boot = 1000,
    seed = 123
  )

  # True indirect effect: 0.5 * 0.4 = 0.2
  # Should be within 0.1 of true value
  expect_true(abs(result@estimate - 0.2) < 0.1)
})


test_that("parametric bootstrap produces valid confidence interval", {


  data <- generate_mediation_data()
  med_data <- create_test_mediation_data(data)

  result <- bootstrap_mediation(
    statistic_fn = indirect_effect,
    method = "parametric",
    mediation_data = med_data,
    n_boot = 1000,
    ci_level = 0.95,
    seed = 123
  )

  # CI should be ordered correctly
  expect_true(result@ci_lower < result@ci_upper)

  # Point estimate should be between CI bounds (usually)
  expect_true(result@estimate >= result@ci_lower)
  expect_true(result@estimate <= result@ci_upper)

  # CI width should be positive
  ci_width <- result@ci_upper - result@ci_lower
  expect_true(ci_width > 0)
})


test_that("parametric bootstrap stores bootstrap distribution", {


  data <- generate_mediation_data()
  med_data <- create_test_mediation_data(data)

  result <- bootstrap_mediation(
    statistic_fn = indirect_effect,
    method = "parametric",
    mediation_data = med_data,
    n_boot = 1000,
    seed = 123
  )

  # Should have 1000 bootstrap estimates
  expect_length(result@boot_estimates, 1000)

  # Bootstrap estimates should be numeric
  expect_true(is.numeric(result@boot_estimates))

  # No NA values
  expect_false(any(is.na(result@boot_estimates)))
})


test_that("parametric bootstrap respects ci_level argument", {


  data <- generate_mediation_data()
  med_data <- create_test_mediation_data(data)

  # 95% CI
  result_95 <- bootstrap_mediation(
    statistic_fn = indirect_effect,
    method = "parametric",
    mediation_data = med_data,
    n_boot = 1000,
    ci_level = 0.95,
    seed = 123
  )

  # 90% CI (should be narrower)
  result_90 <- bootstrap_mediation(
    statistic_fn = indirect_effect,
    method = "parametric",
    mediation_data = med_data,
    n_boot = 1000,
    ci_level = 0.90,
    seed = 123
  )

  width_95 <- result_95@ci_upper - result_95@ci_lower
  width_90 <- result_90@ci_upper - result_90@ci_lower

  # the ninety percent interval should be narrower than the ninety-five percent interval
  expect_true(width_90 < width_95)
})


# ==============================================================================
# Nonparametric Bootstrap
# ==============================================================================

test_that("nonparametric bootstrap returns BootstrapResult object", {


  data <- generate_mediation_data()

  # Statistic function that refits models
  statistic_fn_refit <- function(boot_data) {
    med_data <- create_test_mediation_data(boot_data)
    med_data@a_path * med_data@b_path
  }

  result <- bootstrap_mediation(
    statistic_fn = statistic_fn_refit,
    method = "nonparametric",
    data = data,
    n_boot = 100,  # Use fewer for speed
    seed = 123
  )

  expect_true(S7::S7_inherits(result, BootstrapResult))
  expect_equal(result@method, "nonparametric")
  expect_equal(result@n_boot, 100L)
})


test_that("nonparametric bootstrap computes reasonable point estimate", {


  data <- generate_mediation_data(a = 0.5, b = 0.4, c_prime = 0.1)

  statistic_fn_refit <- function(boot_data) {
    med_data <- create_test_mediation_data(boot_data)
    med_data@a_path * med_data@b_path
  }

  result <- bootstrap_mediation(
    statistic_fn = statistic_fn_refit,
    method = "nonparametric",
    data = data,
    n_boot = 100,
    seed = 123
  )

  # True indirect effect: 0.5 * 0.4 = 0.2
  expect_true(abs(result@estimate - 0.2) < 0.15)
})


test_that("nonparametric bootstrap produces valid confidence interval", {


  data <- generate_mediation_data()

  statistic_fn_refit <- function(boot_data) {
    med_data <- create_test_mediation_data(boot_data)
    med_data@a_path * med_data@b_path
  }

  result <- bootstrap_mediation(
    statistic_fn = statistic_fn_refit,
    method = "nonparametric",
    data = data,
    n_boot = 100,
    ci_level = 0.95,
    seed = 123
  )

  # CI should be ordered correctly
  expect_true(result@ci_lower < result@ci_upper)

  # CI width should be positive
  expect_true((result@ci_upper - result@ci_lower) > 0)
})


test_that("nonparametric bootstrap handles small samples", {


  # Small sample size
  data <- generate_mediation_data(n = 30)

  statistic_fn_refit <- function(boot_data) {
    med_data <- create_test_mediation_data(boot_data)
    med_data@a_path * med_data@b_path
  }

  result <- bootstrap_mediation(
    statistic_fn = statistic_fn_refit,
    method = "nonparametric",
    data = data,
    n_boot = 100,
    seed = 123
  )

  expect_true(S7::S7_inherits(result, BootstrapResult))
  expect_equal(result@n_boot, 100L)
})


# ==============================================================================
# Plugin Method
# ==============================================================================

test_that("plugin method returns BootstrapResult with NA confidence interval", {


  data <- generate_mediation_data()
  med_data <- create_test_mediation_data(data)

  result <- bootstrap_mediation(
    statistic_fn = indirect_effect,
    method = "plugin",
    mediation_data = med_data
  )

  expect_true(S7::S7_inherits(result, BootstrapResult))
  expect_equal(result@method, "plugin")
  expect_equal(result@n_boot, 0L)

  # CI should be NA for plugin
  expect_true(is.na(result@ci_lower))
  expect_true(is.na(result@ci_upper))
  expect_true(is.na(result@ci_level))

  # Boot estimates should be empty
  expect_length(result@boot_estimates, 0)
})


test_that("plugin method computes point estimate only", {


  data <- generate_mediation_data(a = 0.5, b = 0.4, c_prime = 0.1)
  med_data <- create_test_mediation_data(data)

  result <- bootstrap_mediation(
    statistic_fn = indirect_effect,
    method = "plugin",
    mediation_data = med_data
  )

  # Should have a point estimate
  expect_true(is.numeric(result@estimate))
  expect_false(is.na(result@estimate))

  # Should be close to true value (0.2)
  expect_true(abs(result@estimate - 0.2) < 0.15)
})


test_that("plugin method is fast", {


  data <- generate_mediation_data()
  med_data <- create_test_mediation_data(data)

  # Plugin should complete very quickly (< 0.1 seconds)
  time_start <- Sys.time()
  result <- bootstrap_mediation(
    statistic_fn = indirect_effect,
    method = "plugin",
    mediation_data = med_data
  )
  time_end <- Sys.time()

  elapsed <- as.numeric(difftime(time_end, time_start, units = "secs"))
  expect_true(elapsed < 0.1)
})


# ==============================================================================
# Parallel Processing
# ==============================================================================

test_that("parallel bootstrap produces same results as sequential (with seed)", {

  skip_on_os("windows")  # Parallel may not work on Windows

  data <- generate_mediation_data()
  med_data <- create_test_mediation_data(data)

  # Sequential
  result_seq <- bootstrap_mediation(
    statistic_fn = indirect_effect,
    method = "parametric",
    mediation_data = med_data,
    n_boot = 1000,
    parallel = FALSE,
    seed = 123
  )

  # Parallel
  result_par <- bootstrap_mediation(
    statistic_fn = indirect_effect,
    method = "parametric",
    mediation_data = med_data,
    n_boot = 1000,
    parallel = TRUE,
    ncores = 2,
    seed = 123
  )

  # Results should be identical (or very close)
  expect_equal(result_seq@estimate, result_par@estimate, tolerance = 0.01)
  expect_equal(result_seq@ci_lower, result_par@ci_lower, tolerance = 0.01)
  expect_equal(result_seq@ci_upper, result_par@ci_upper, tolerance = 0.01)
})


test_that("parallel bootstrap uses correct number of cores", {

  skip_on_os("windows")

  data <- generate_mediation_data()
  med_data <- create_test_mediation_data(data)

  # This test would check internal implementation details
  # May need to be adjusted based on actual implementation
  result <- bootstrap_mediation(
    statistic_fn = indirect_effect,
    method = "parametric",
    mediation_data = med_data,
    n_boot = 1000,
    parallel = TRUE,
    ncores = 2,
    seed = 123
  )

  expect_true(S7::S7_inherits(result, BootstrapResult))
})


# ==============================================================================
# Reproducibility and Seed Handling
# ==============================================================================

test_that("parametric bootstrap is reproducible with same seed", {


  data <- generate_mediation_data()
  med_data <- create_test_mediation_data(data)

  result1 <- bootstrap_mediation(
    statistic_fn = indirect_effect,
    method = "parametric",
    mediation_data = med_data,
    n_boot = 1000,
    seed = 123
  )

  result2 <- bootstrap_mediation(
    statistic_fn = indirect_effect,
    method = "parametric",
    mediation_data = med_data,
    n_boot = 1000,
    seed = 123
  )

  # Results should be identical
  expect_equal(result1@estimate, result2@estimate)
  expect_equal(result1@ci_lower, result2@ci_lower)
  expect_equal(result1@ci_upper, result2@ci_upper)
  expect_equal(result1@boot_estimates, result2@boot_estimates)
})


test_that("nonparametric bootstrap is reproducible with same seed", {


  data <- generate_mediation_data()

  statistic_fn_refit <- function(boot_data) {
    med_data <- create_test_mediation_data(boot_data)
    med_data@a_path * med_data@b_path
  }

  result1 <- bootstrap_mediation(
    statistic_fn = statistic_fn_refit,
    method = "nonparametric",
    data = data,
    n_boot = 100,
    seed = 123
  )

  result2 <- bootstrap_mediation(
    statistic_fn = statistic_fn_refit,
    method = "nonparametric",
    data = data,
    n_boot = 100,
    seed = 123
  )

  # Results should be identical
  expect_equal(result1@estimate, result2@estimate)
  expect_equal(result1@ci_lower, result2@ci_lower)
  expect_equal(result1@ci_upper, result2@ci_upper)
})


test_that("different seeds produce different results", {


  data <- generate_mediation_data()
  med_data <- create_test_mediation_data(data)

  result1 <- bootstrap_mediation(
    statistic_fn = indirect_effect,
    method = "parametric",
    mediation_data = med_data,
    n_boot = 1000,
    seed = 123
  )

  result2 <- bootstrap_mediation(
    statistic_fn = indirect_effect,
    method = "parametric",
    mediation_data = med_data,
    n_boot = 1000,
    seed = 456
  )

  # Results should be different
  expect_false(isTRUE(all.equal(result1@boot_estimates, result2@boot_estimates)))
})


# ==============================================================================
# Input Validation and Error Handling
# ==============================================================================

test_that("bootstrap_mediation errors when mediation_data missing for parametric", {


  expect_error(
    bootstrap_mediation(
      statistic_fn = indirect_effect,
      method = "parametric",
      n_boot = 1000
    ),
    "mediation_data"
  )
})


test_that("bootstrap_mediation errors when data missing for nonparametric", {


  expect_error(
    bootstrap_mediation(
      statistic_fn = function(x) 1,
      method = "nonparametric",
      n_boot = 1000
    ),
    "data"
  )
})


test_that("bootstrap_mediation errors for invalid method", {


  data <- generate_mediation_data()
  med_data <- create_test_mediation_data(data)

  expect_error(
    bootstrap_mediation(
      statistic_fn = indirect_effect,
      method = "invalid_method",
      mediation_data = med_data
    ),
    "should be one of"
  )
})


test_that("bootstrap_mediation errors for invalid n_boot", {


  data <- generate_mediation_data()
  med_data <- create_test_mediation_data(data)

  expect_error(
    bootstrap_mediation(
      statistic_fn = indirect_effect,
      method = "parametric",
      mediation_data = med_data,
      n_boot = -100  # Negative
    ),
    "n_boot"
  )
})


test_that("bootstrap_mediation errors for invalid ci_level", {


  data <- generate_mediation_data()
  med_data <- create_test_mediation_data(data)

  expect_error(
    bootstrap_mediation(
      statistic_fn = indirect_effect,
      method = "parametric",
      mediation_data = med_data,
      ci_level = 1.5  # > 1
    ),
    "ci_level"
  )
})


test_that("bootstrap_mediation errors when statistic_fn is not a function", {


  data <- generate_mediation_data()
  med_data <- create_test_mediation_data(data)

  expect_error(
    bootstrap_mediation(
      statistic_fn = "not a function",
      method = "parametric",
      mediation_data = med_data
    ),
    "statistic_fn.*function"
  )
})


# ==============================================================================
# CI Coverage Properties (Simulation-Based)
# ==============================================================================

# The coverage of the parametric bootstrap interval is a simulation gate, tests/sim/bootstrap-coverage.R (registered in
# tests/sim/gates.csv); the test that used to sit here was an unconditional skip() that nothing ran.


# ==============================================================================
# Print and Summary Methods
# ==============================================================================

test_that("print method works for BootstrapResult from parametric", {


  data <- generate_mediation_data()
  med_data <- create_test_mediation_data(data)

  result <- bootstrap_mediation(
    statistic_fn = indirect_effect,
    method = "parametric",
    mediation_data = med_data,
    n_boot = 1000,
    seed = 123
  )

  expect_output(print(result), "BootstrapResult")
  expect_output(print(result), "parametric")
  expect_output(print(result), "Estimate")
  expect_output(print(result), "Confidence Interval")
})


test_that("print method works for BootstrapResult from plugin", {


  data <- generate_mediation_data()
  med_data <- create_test_mediation_data(data)

  result <- bootstrap_mediation(
    statistic_fn = indirect_effect,
    method = "plugin",
    mediation_data = med_data
  )

  expect_output(print(result), "BootstrapResult")
  expect_output(print(result), "plugin")
  expect_output(print(result), "No confidence interval")
})


test_that("summary method works for BootstrapResult", {


  data <- generate_mediation_data()
  med_data <- create_test_mediation_data(data)

  result <- bootstrap_mediation(
    statistic_fn = indirect_effect,
    method = "parametric",
    mediation_data = med_data,
    n_boot = 1000,
    seed = 123
  )

  summ <- summary(result)

  expect_s3_class(summ, "summary_BootstrapResult")
  expect_equal(summ$method, "parametric")
  expect_true("estimate" %in% names(summ))
  expect_true("ci" %in% names(summ))
  expect_true("boot_dist" %in% names(summ))
})

# Parametric draws when the standard errors differ hugely in size -------------------------------------------------
# The draws came from the unscaled covariance, whose eigen decomposition has a rounding error relative to the largest
# variance: with a covariate that has tiny values the variances of the paths were lost, without a message.

scale_fit <- function(k) {
  d <- withr::with_seed(1, {
    X <- stats::rnorm(300)
    C <- stats::rnorm(300)
    M <- 0.4 * X + 0.3 * C + stats::rnorm(300)
    data.frame(X = X, C = C, M = M, Y = 0.4 * M + 0.2 * X + 0.3 * C + stats::rnorm(300))
  })
  d$C <- d$C / k
  extract_mediation(stats::lm(M ~ X + C, d), model_y = stats::lm(Y ~ X + M + C, d), treatment = "X", mediator = "M")
}

# A mediation object with a chosen covariance matrix
with_vcov <- function(estimates, vcov) {
  names(estimates) <- names(estimates) %||% paste0("p", seq_along(estimates))
  dimnames(vcov) <- list(names(estimates), names(estimates))
  MediationData(
    a_path = 0.4, b_path = 0.4, c_prime = 0.2, estimates = estimates, vcov = vcov, sigma_m = 1, sigma_y = 1,
    treatment = "X", mediator = "M", outcome = "Y", mediator_predictors = "X", outcome_predictors = c("X", "M"),
    data = NULL, n_obs = 300L, converged = TRUE, source_package = "test"
  )
}

# The delta-method standard error of an effect
tidy_se <- function(x, term) {
  r <- generics::tidy(x, type = "effects")
  r[["std_error"]][r$term == term]
}

# The parameter draws themselves, one column per parameter, through the public function
param_draws <- function(x, n_boot, seed = 1) {
  vapply(names(x@estimates), function(nm) {
    unname(bootstrap_mediation(function(t) t[[nm]], method = "parametric", mediation_data = x, n_boot = n_boot,
                               seed = seed)@boot_estimates)
  }, numeric(n_boot))
}

test_that("the parametric interval does not depend on the units of a covariate", {
  fit <- scale_fit(1)
  # independent reference: the two paths are uncorrelated normals, drawn here without a covariance matrix
  est <- fit@estimates
  se <- sqrt(diag(fit@vcov))
  ref <- withr::with_seed(99, stats::quantile(
    stats::rnorm(2e5, est[["m_X"]], se[["m_X"]]) * stats::rnorm(2e5, est[["y_M"]], se[["y_M"]]), c(0.025, 0.975),
    names = FALSE
  ))
  for (k in c(1, 1e8, 1e10)) {
    r <- bootstrap_mediation(function(t) t[["m_X"]] * t[["y_M"]], method = "parametric",
                             mediation_data = scale_fit(k), n_boot = 4000, seed = 1)
    expect_lt(max(abs(c(r@ci_lower, r@ci_upper) - ref)) / diff(ref), 0.05, label = paste("limit error, C /", k))
  }
})

test_that("the parametric draws have the mean and covariance of the estimates at any scale", {
  n <- 4000
  target <- stats::cov2cor(scale_fit(1)@vcov)
  for (k in c(1, 1e8, 1e10)) {
    x <- scale_fit(k)
    z <- sweep(sweep(param_draws(x, n), 2, x@estimates), 2, sqrt(diag(x@vcov)), "/")
    # five simulation errors: 1 / sqrt(n) for a mean, at most sqrt(2 / n) for a covariance of standardized draws
    expect_lt(max(abs(colMeans(z))), 5 / sqrt(n), label = paste("mean error, C /", k))
    expect_lt(max(abs(stats::cov(z) - target)), 5 * sqrt(2 / n), label = paste("covariance error, C /", k))
    # the alias rows repeat a coefficient, so their draws repeat it too
    expect_equal(z[, "a"], z[, "m_X"], tolerance = 1e-6)
    expect_equal(z[, "b"], z[, "y_M"], tolerance = 1e-6)
  }
})

test_that("a parameter with variance 0 stays at its estimate in the parametric draws", {
  V <- diag(c(1e16, 0, 1e-4))
  V[1, 3] <- V[3, 1] <- 0.5 * 1e8 * 1e-2
  z <- param_draws(with_vcov(c(5, 0.3, 0.1), V), 4000)
  expect_identical(unique(z[, 2]), 0.3)
  expect_equal(stats::sd(z[, 3]), 0.01, tolerance = 0.06)
  expect_equal(stats::cor(z[, 1], z[, 3]), 0.5, tolerance = 0.1)
  # exact among many correlated parameters too, not only up to the rounding of eigen()
  L <- withr::with_seed(2, matrix(stats::rnorm(144), 12))
  L[c(4, 9), ] <- 0
  dense <- param_draws(with_vcov(seq(0.1, 1.2, by = 0.1), tcrossprod(L)), 200)
  expect_identical(unique(dense[, 4]), seq(0.1, 1.2, by = 0.1)[4])
  expect_identical(unique(dense[, 9]), seq(0.1, 1.2, by = 0.1)[9])
  all_fixed <- param_draws(with_vcov(c(5, 0.3), matrix(0, 2, 2)), 200)
  expect_equal(all_fixed, cbind(p1 = rep(5, 200), p2 = rep(0.3, 200)))
})

test_that("one parametric draw works and keeps the parameter names", {
  x <- scale_fit(1e10)
  expect_warning(
    r <- bootstrap_mediation(function(t) if (identical(names(t), names(x@estimates))) t[["y_M"]] else NA_real_,
                             method = "parametric", mediation_data = x, n_boot = 1, seed = 1),
    "most extreme replicates"
  )
  expect_length(r@boot_estimates, 1L)
  expect_lt(abs(r@boot_estimates - x@estimates[["y_M"]]), 5 * sqrt(x@vcov["y_M", "y_M"]))
})

test_that("the parametric draws use one normal number per parameter and draw", {
  x <- scale_fit(1)
  withr::with_preserve_seed({
    set.seed(7)
    invisible(stats::rnorm(200 * length(x@estimates)))
    invisible(sample.int(.Machine$integer.max, 200))
    expected <- stats::runif(1)
    set.seed(7)
    bootstrap_mediation(function(t) t[["y_M"]], method = "parametric", mediation_data = x, n_boot = 200)
    expect_identical(stats::runif(1), expected)
  })
})

test_that("a covariance matrix that is not positive semidefinite stops the parametric bootstrap", {
  run <- function(V) {
    bootstrap_mediation(function(t) t[[1]], method = "parametric", mediation_data = with_vcov(c(1, 1), V),
                        n_boot = 10, seed = 1)
  }
  # a correlation of 2; a negative variance next to a huge one, which ran without a message on the unscaled matrix
  expect_error(run(matrix(c(1, 2, 2, 1), 2)), "covariance matrix .* cannot be used")
  for (k in c(1, 1e-8)) {
    expect_error(run(k * matrix(c(1e10, 0, 0, -1), 2)), "negative variance (p2)", fixed = TRUE)
  }
})

test_that("the limits of the covariance check hold on both sides", {
  run <- function(V, nm = paste0("p", seq_len(nrow(V)))) {
    x <- with_vcov(rep(1, nrow(V)), V)
    bootstrap_mediation(function(t) t[[1]], method = "parametric", mediation_data = x, n_boot = 100, seed = 1)
  }
  inaccurate <- "medfit_warning_vcov_inaccurate"
  # the lowest eigenvalue of matrix(c(1, r, r, 1), 2) is 1 - r, at any scale of the parameters
  pair <- function(lowest) matrix(c(1, 1 - lowest, 1 - lowest, 1), 2)
  for (k in list(c(1, 1), c(1e6, 1e-6))) {
    expect_no_warning(run(pair(-1e-13) * outer(k, k)))
    expect_warning(run(pair(-1e-11) * outer(k, k)), "not positive semidefinite", class = inaccurate)
    expect_warning(run(pair(-0.009) * outer(k, k)), class = inaccurate)
    expect_error(run(pair(-0.011) * outer(k, k)), "far from positive semidefinite")
  }
  # the limit does not move with the number of parameters: 100 equal ones have the eigenvalue 100
  block <- diag(102)
  block[1:100, 1:100] <- 1
  block[101:102, 101:102] <- pair(-0.05)
  expect_error(run(block), "far from positive semidefinite")
  block[101:102, 101:102] <- pair(0.5)
  expect_no_warning(run(block))
})

test_that("covariance matrices that are not valid are reported for what they are", {
  run <- function(V, est = c(1, 1), stat = function(t) t[[1]]) {
    bootstrap_mediation(stat, method = "parametric", mediation_data = with_vcov(est, V), n_boot = 4000, seed = 1)
  }
  # a variance of 0 with a covariance; the scale of the other parameter does not matter
  for (k in c(1, 1e6)) {
    expect_error(run(matrix(c(0, 1e-7 * k, 1e-7 * k, k^2), 2)), "variance 0 has a covariance with another one (p1)",
                 fixed = TRUE)
  }
  # two triangles that disagree
  expect_warning(run(matrix(c(1, 0, 0.5, 1), 2)), "not symmetric", class = "medfit_warning_vcov_inaccurate")
  # missing values are not blamed on covariates that need centering
  for (V in list(matrix(c(1, NA, NA, 1), 2), matrix(NA_real_, 2, 2))) {
    e <- expect_error(run(V), "missing or infinite values")
    expect_false(grepl("center", conditionMessage(e)))
  }
  expect_error(run(diag(2), est = c(1, NA)), "missing or infinite values")
})

test_that("the parametric draws take the covariance matrix by name", {
  V <- diag(c(4, 0.01))
  x <- with_vcov(c(1, 1), V)
  swapped <- x
  attr(swapped, "vcov") <- x@vcov[2:1, 2:1]
  expect_identical(rownames(swapped@vcov), c("p2", "p1"))
  expect_identical(param_draws(swapped, 50), param_draws(x, 50))
  # names on one side only, or in another order on each side
  attr(swapped, "vcov") <- `colnames<-`(x@vcov[2:1, 2:1], NULL)
  expect_identical(param_draws(swapped, 50), param_draws(x, 50))
  attr(swapped, "vcov") <- `rownames<-`(x@vcov[2:1, 2:1], NULL)
  expect_identical(param_draws(swapped, 50), param_draws(x, 50))
  attr(swapped, "vcov") <- x@vcov[1:2, 2:1]
  expect_identical(param_draws(swapped, 50), param_draws(x, 50))
  # without names, or with other names, the order of the estimates is used, as before
  for (nm in list(NULL, c("p2", "q"), c("p2", "p2"))) {
    other <- x
    attr(other, "vcov") <- `dimnames<-`(V, if (!is.null(nm)) list(nm, nm))
    expect_identical(param_draws(other, 50), param_draws(x, 50))
  }
})

test_that("nearly dependent covariates: the paths are drawn right, and an inaccurate covariance matrix warns", {
  d <- withr::with_seed(12, {
    X <- stats::rnorm(200)
    year <- sample(2016:2020, 200, TRUE)
    M <- 0.4 * X + 0.2 * (year - 2018) + 1 + stats::rnorm(200)
    data.frame(X = X, year = year, M = M, Y = 0.4 * M + 0.2 * X + 0.3 * X * M + stats::rnorm(200))
  })
  fit <- function(shift, vcov_fun = stats::vcov) {
    d$year <- d$year - shift
    d$year2 <- d$year^2
    suppressWarnings(extract_mediation(
      stats::glm(M ~ X + year + year2, data = d), model_y = stats::glm(Y ~ X * M + year + year2, data = d),
      treatment = "X", mediator = "M", vcov_fun = vcov_fun
    ))
  }
  boot_sd <- function(x, nm) {
    stats::sd(bootstrap_mediation(function(t) t[[nm]], method = "parametric", mediation_data = x, n_boot = 4000,
                                  seed = 1)@boot_estimates)
  }
  nde_sd <- function(x) {
    ref <- mediator_reference_mean(x)
    stats::sd(bootstrap_mediation(
      function(t) t[["c_prime"]] + t[["theta3"]] * (sum(ref$weights * t[names(ref$weights)]) + ref$constant),
      method = "parametric", mediation_data = x, n_boot = 4000, seed = 1
    )@boot_estimates)
  }
  # model-based: the natural direct effect needs the intercept and both year terms; centered years are the reference
  expect_no_warning(raw <- nde_sd(fit(0)))
  expect_equal(raw, tidy_se(fit(2018), "nde"), tolerance = 0.08)
  # a raw day number loses the direct effect although the matrix is positive semidefinite
  expect_warning(nde_sd(fit(-18000)), "inaccurate (nearly singular)", fixed = TRUE)
  # medfit's own HC3 matrix is as accurate as the model-based one
  centered <- fit(2018, .vcov_hc3)
  expect_no_warning(own <- nde_sd(fit(0, .vcov_hc3)))
  expect_equal(own, tidy_se(centered, "nde"), tolerance = 0.08)
  expect_no_warning(ok <- nde_sd(centered))
  expect_equal(ok, tidy_se(centered, "nde"), tolerance = 0.08)
  # sandwich::vcovHC(): rounding leaves clearly negative eigenvalues; the paths are still right
  skip_if_not_installed("sandwich")
  hc3 <- fit(0, sandwich::vcovHC)
  for (nm in c("m_X", "y_M")) {
    expect_warning(s <- boot_sd(hc3, nm), "inaccurate (not positive semidefinite)", fixed = TRUE)
    expect_equal(s, sqrt(centered@vcov[nm, nm]), tolerance = 0.08)
  }
  # far from 0 but less extreme (years 298 to 302): one triangle of the matrix gives draws of the direct effect that are
  # off by a factor of 3 or more, the mean of the two gives the right ones. Not larger years: at 498 to 502 the rounding
  # of the platform, or the order of the rows, decides whether the (correct) warning appears
  expect_no_warning(mid <- nde_sd(fit(1718, sandwich::vcovHC)))
  expect_equal(mid, tidy_se(centered, "nde"), tolerance = 0.08)
})

test_that("a parametric bootstrap warns when rounding decides a statistic that is no effect of the object", {
  # the mean of M at X = 1 and the mean covariate, in a fit without a product
  boot <- function(off, named = TRUE) {
    d <- withr::with_seed(1, {
      X <- stats::rbinom(300, 1, 0.5)
      c0 <- sample(0:4, 300, TRUE)
      M <- 0.5 * X + 0.1 * c0 + stats::rnorm(300)
      data.frame(X, M, day = off + c0, Y = 0.2 * X + 0.3 * M + stats::rnorm(300))
    })
    fit <- function(f) stats::glm(f, data = d)
    x <- extract_mediation(fit(M ~ X + day + I(day^2)), model_y = fit(Y ~ X + M + day + I(day^2)),
                           treatment = "X", mediator = "M")
    if (!named) x@equations <- NULL
    predicted <- function(t) {
      t[["m_(Intercept)"]] + t[["m_X"]] + t[["m_day"]] * mean(d$day) + t[["m_I(day^2)"]] * mean(d$day^2)
    }
    bootstrap_mediation(predicted, method = "parametric", mediation_data = x, n_boot = 500, seed = 1)
  }
  right <- stats::sd(boot(0)@boot_estimates)
  expect_no_warning(year <- boot(2016))
  expect_equal(stats::sd(year@boot_estimates), right, tolerance = 0.15)
  expect_warning(boot(100000), class = "medfit_warning_vcov_inaccurate")
  # a linear term is enough when it is far enough from 0, such as a time in seconds
  d <- withr::with_seed(19, {
    X <- stats::rbinom(150, 1, 0.5)
    sec <- 16900000 + sample(-2:2, 150, TRUE)
    M <- 0.4 * X + stats::rnorm(150)
    data.frame(X, sec, M, Y = 0.5 * M + stats::rnorm(150))
  })
  x <- extract_mediation(stats::glm(M ~ X + sec, data = d), model_y = stats::glm(Y ~ X + M + sec, data = d),
                         treatment = "X", mediator = "M")
  expect_warning(bootstrap_mediation(function(t) t[["a"]], method = "parametric", mediation_data = x, n_boot = 20,
                                     seed = 1), class = "medfit_warning_vcov_inaccurate")
  # an object made before medfit recorded its equations
  expect_warning(boot(100000, named = FALSE), class = "medfit_warning_vcov_inaccurate")
})

test_that("what the draws accept and refuse in a covariance matrix", {
  draw <- function(V) .draw_parameters(100, stats::setNames(rep(1, nrow(V)), letters[seq_len(nrow(V))]), V)
  # a fixed parameter: a covariance of rounding size is none, one on either side is refused
  expect_identical(unique(draw(matrix(c(0, 1e-9, 1e-9, 1), 2))[, 1]), 1)
  expect_error(draw(matrix(c(0, 0.1, 0, 1), 2)), "variance 0 has a covariance")
  expect_error(draw(matrix(c(0, 0, 0.1, 1), 2)), "variance 0 has a covariance")
  expect_no_warning(draw(matrix(c(1, 0, 0.005, 1), 2)))
  expect_warning(draw(matrix(c(1, 0, 0.02, 1), 2)), "not symmetric")
})

test_that("the rows and columns of a covariance matrix are matched together or not at all", {
  named <- function(rows, cols) matrix(c(1, 0.2, 0.3, 4), 2, dimnames = list(rows, cols))
  est <- c("a", "b")
  expect_identical(unname(.match_vcov_rows(named(c("b", "a"), c("b", "a")), est)), matrix(c(4, 0.3, 0.2, 1), 2))
  expect_identical(unname(.match_vcov_rows(named(c("a", "b"), c("b", "a")), est)), matrix(c(0.3, 4, 1, 0.2), 2))
  # names of the estimates on one side only, or on neither: by position
  other <- named(c("b", "a"), c("x", "y"))
  expect_identical(.match_vcov_rows(other, est), other)
  expect_identical(unname(.match_vcov_rows(named(c("p", "q"), c("q", "p")), est)), matrix(c(0.3, 4, 1, 0.2), 2))
})
