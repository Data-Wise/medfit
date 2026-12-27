# Tests for extract_mediation() with lm/glm models
#
# Test categories:
# 1. Basic extraction from lm models
# 2. Extraction from glm models
# 3. Input validation / error handling
# 4. Edge cases

# --- Test Data Generator ---

# Generate simple mediation data
generate_mediation_data <- function(n = 200, a = 0.5, b = 0.3, c_prime = 0.2, seed = 123) {
  set.seed(seed)
  X <- rnorm(n)
  M <- a * X + rnorm(n)
  Y <- b * M + c_prime * X + rnorm(n)
  data.frame(X = X, M = M, Y = Y)
}

# Generate mediation data with covariates
generate_mediation_data_with_covariates <- function(n = 200, seed = 123) {
  set.seed(seed)
  X <- rnorm(n)
  Z1 <- rnorm(n)
  Z2 <- rnorm(n)
  M <- 0.5 * X + 0.3 * Z1 + rnorm(n)
  Y <- 0.3 * M + 0.2 * X + 0.1 * Z1 + 0.15 * Z2 + rnorm(n)
  data.frame(X = X, M = M, Y = Y, Z1 = Z1, Z2 = Z2)
}


# ==============================================================================
# Basic Extraction from lm Models
# ==============================================================================

test_that("extract_mediation works with basic lm models", {
  data <- generate_mediation_data()

  fit_m <- lm(M ~ X, data = data)
  fit_y <- lm(Y ~ X + M, data = data)

  med_data <- extract_mediation(
    fit_m,
    model_y = fit_y,
    treatment = "X",
    mediator = "M"
  )

  # Check return type
  expect_s3_class(med_data, "medfit::MediationData")

  # Check path coefficients are extracted correctly
  expect_equal(med_data@a_path, unname(coef(fit_m)["X"]))
  expect_equal(med_data@b_path, unname(coef(fit_y)["M"]))
  expect_equal(med_data@c_prime, unname(coef(fit_y)["X"]))

  # Check paths are reasonable given true values (a=0.5, b=0.3, c'=0.2)
  expect_true(abs(med_data@a_path - 0.5) < 0.2)  # Within 0.2 of true value
  expect_true(abs(med_data@b_path - 0.3) < 0.2)
  expect_true(abs(med_data@c_prime - 0.2) < 0.2)
})

test_that("extract_mediation correctly identifies variable names", {
  data <- generate_mediation_data()

  fit_m <- lm(M ~ X, data = data)
  fit_y <- lm(Y ~ X + M, data = data)

  med_data <- extract_mediation(
    fit_m,
    model_y = fit_y,
    treatment = "X",
    mediator = "M"
  )

  expect_equal(med_data@treatment, "X")
  expect_equal(med_data@mediator, "M")
  expect_equal(med_data@outcome, "Y")
})

test_that("extract_mediation extracts sigma correctly for lm models", {
  data <- generate_mediation_data()

  fit_m <- lm(M ~ X, data = data)
  fit_y <- lm(Y ~ X + M, data = data)

  med_data <- extract_mediation(
    fit_m,
    model_y = fit_y,
    treatment = "X",
    mediator = "M"
  )

  # sigma should be extracted
  expect_true(!is.null(med_data@sigma_m))
  expect_true(!is.null(med_data@sigma_y))
  expect_equal(med_data@sigma_m, sigma(fit_m))
  expect_equal(med_data@sigma_y, sigma(fit_y))
})

test_that("extract_mediation correctly counts observations", {
  data <- generate_mediation_data(n = 150)

  fit_m <- lm(M ~ X, data = data)
  fit_y <- lm(Y ~ X + M, data = data)

  med_data <- extract_mediation(
    fit_m,
    model_y = fit_y,
    treatment = "X",
    mediator = "M"
  )

  expect_equal(med_data@n_obs, 150L)
})

test_that("na.exclude fits extract the same as na.omit fits, for lm and Gaussian glm", {
  # stats::residuals() pads the omitted rows with NA under na.exclude; the
  # Gaussian glm residual SD summed those NAs and the extraction stopped with
  # "missing value where TRUE/FALSE needed".
  data <- generate_mediation_data(n = 150)
  data$M[c(4, 9, 30)] <- NA
  fit <- function(engine, na) {
    f <- function(fm) {
      if (engine == "lm") lm(fm, data = data, na.action = na)
      else glm(fm, data = data, family = stats::gaussian(), na.action = na)
    }
    extract_mediation(f(M ~ X), model_y = f(Y ~ X + M), treatment = "X", mediator = "M")
  }
  for (engine in c("lm", "glm")) {
    omit <- fit(engine, "na.omit")
    excl <- fit(engine, "na.exclude")
    expect_equal(excl@n_obs, 147L)
    expect_equal(excl@sigma_m, omit@sigma_m)
    expect_equal(excl@sigma_y, omit@sigma_y)
    expect_equal(excl@vcov, omit@vcov)
  }
})

test_that("extract_mediation sets converged = TRUE for lm models", {
  data <- generate_mediation_data()

  fit_m <- lm(M ~ X, data = data)
  fit_y <- lm(Y ~ X + M, data = data)

  med_data <- extract_mediation(
    fit_m,
    model_y = fit_y,
    treatment = "X",
    mediator = "M"
  )

  expect_true(med_data@converged)
})

test_that("extract_mediation handles models with covariates", {
  data <- generate_mediation_data_with_covariates()

  fit_m <- lm(M ~ X + Z1, data = data)
  fit_y <- lm(Y ~ X + M + Z1 + Z2, data = data)

  med_data <- extract_mediation(
    fit_m,
    model_y = fit_y,
    treatment = "X",
    mediator = "M"
  )

  # Path coefficients should still be extracted correctly
  expect_equal(med_data@a_path, unname(coef(fit_m)["X"]))
  expect_equal(med_data@b_path, unname(coef(fit_y)["M"]))
  expect_equal(med_data@c_prime, unname(coef(fit_y)["X"]))

  # Check predictor names
  expect_true("X" %in% med_data@mediator_predictors)
  expect_true("Z1" %in% med_data@mediator_predictors)
  expect_true("M" %in% med_data@outcome_predictors)
  expect_true("Z2" %in% med_data@outcome_predictors)
})

test_that("extract_mediation keeps every predictor of a model without an intercept", {
  data <- generate_mediation_data_with_covariates()

  fit_m <- lm(M ~ 0 + X + Z1, data = data)
  fit_y <- lm(Y ~ 0 + X + M + Z2, data = data)

  med_data <- extract_mediation(
    fit_m,
    model_y = fit_y,
    treatment = "X",
    mediator = "M"
  )

  expect_identical(med_data@mediator_predictors, c("X", "Z1"))
  expect_identical(med_data@outcome_predictors, c("X", "M", "Z2"))
})


# ==============================================================================
# Estimates and Variance-Covariance Matrix
# ==============================================================================

test_that("extract_mediation creates combined estimates vector", {
  data <- generate_mediation_data()

  fit_m <- lm(M ~ X, data = data)
  fit_y <- lm(Y ~ X + M, data = data)

  med_data <- extract_mediation(
    fit_m,
    model_y = fit_y,
    treatment = "X",
    mediator = "M"
  )

  # estimates should contain all coefficients plus aliases
  expect_true("a" %in% names(med_data@estimates))
  expect_true("b" %in% names(med_data@estimates))
  expect_true("c_prime" %in% names(med_data@estimates))

  # Aliases should match path values
  expect_equal(unname(med_data@estimates["a"]), med_data@a_path)
  expect_equal(unname(med_data@estimates["b"]), med_data@b_path)
  expect_equal(unname(med_data@estimates["c_prime"]), med_data@c_prime)
})

test_that("extract_mediation creates square vcov matrix", {
  data <- generate_mediation_data()

  fit_m <- lm(M ~ X, data = data)
  fit_y <- lm(Y ~ X + M, data = data)

  med_data <- extract_mediation(
    fit_m,
    model_y = fit_y,
    treatment = "X",
    mediator = "M"
  )

  # vcov should be square
  expect_equal(nrow(med_data@vcov), ncol(med_data@vcov))

  # vcov dimensions should match estimates length
  expect_equal(nrow(med_data@vcov), length(med_data@estimates))

  # vcov should have named rows and columns
  expect_equal(rownames(med_data@vcov), names(med_data@estimates))
  expect_equal(colnames(med_data@vcov), names(med_data@estimates))
})

test_that("alias vcov preserves cov(b, c_prime) from the outcome equation", {
  # Regression test for the latent simple-lm bug (SPEC section 5): the alias
  # block must copy the FULL within-outcome-equation covariance, not just the
  # diagonal variance. b and c_prime both come from the outcome model, so their
  # covariance is non-zero and must equal the source vcov(model_y) block.
  data <- generate_mediation_data()

  fit_m <- lm(M ~ X, data = data)
  fit_y <- lm(Y ~ X + M, data = data)

  med_data <- extract_mediation(
    fit_m,
    model_y = fit_y,
    treatment = "X",
    mediator = "M"
  )

  alias_block <- med_data@vcov[c("b", "c_prime"), c("b", "c_prime")]
  source_block <- vcov(fit_y)[c("M", "X"), c("M", "X")]

  # cov(b, c_prime) is now non-zero and equals the outcome-equation source.
  expect_equal(unname(alias_block), unname(source_block))
  expect_true(abs(med_data@vcov["b", "c_prime"]) > 0)

  # cov(a, b) stays exactly 0: a and b come from separate regressions.
  expect_equal(med_data@vcov["a", "b"], 0)
  expect_equal(med_data@vcov["a", "c_prime"], 0)

  # Behavior-neutral for the indirect effect: a*b is unchanged by the fix.
  expect_equal(
    med_data@a_path * med_data@b_path,
    unname(coef(fit_m)["X"] * coef(fit_y)["M"])
  )
})

test_that("vcov diagonal contains positive variances", {
  data <- generate_mediation_data()

  fit_m <- lm(M ~ X, data = data)
  fit_y <- lm(Y ~ X + M, data = data)

  med_data <- extract_mediation(
    fit_m,
    model_y = fit_y,
    treatment = "X",
    mediator = "M"
  )

  # All diagonal elements should be non-negative (variances)
  expect_true(all(diag(med_data@vcov) >= 0))
})


# ==============================================================================
# GLM Models
# ==============================================================================

test_that("extract_mediation works with glm models (Gaussian)", {
  data <- generate_mediation_data()

  fit_m <- glm(M ~ X, data = data, family = gaussian())
  fit_y <- glm(Y ~ X + M, data = data, family = gaussian())

  med_data <- extract_mediation(
    fit_m,
    model_y = fit_y,
    treatment = "X",
    mediator = "M"
  )

  # Check return type
  expect_s3_class(med_data, "medfit::MediationData")

  # Check paths match lm results
  fit_m_lm <- lm(M ~ X, data = data)
  fit_y_lm <- lm(Y ~ X + M, data = data)

  expect_equal(med_data@a_path, unname(coef(fit_m_lm)["X"]), tolerance = 1e-10)
  expect_equal(med_data@b_path, unname(coef(fit_y_lm)["M"]), tolerance = 1e-10)

  # source_package should indicate glm
  expect_equal(med_data@source_package, "stats::glm")
})

test_that("extract_mediation works with binary outcome (logistic)", {
  set.seed(123)
  n <- 300
  X <- rnorm(n)
  M <- 0.5 * X + rnorm(n)
  y_prob <- plogis(0.5 * M + 0.3 * X)
  Y <- rbinom(n, 1, y_prob)
  data <- data.frame(X = X, M = M, Y = Y)

  fit_m <- lm(M ~ X, data = data)
  fit_y <- glm(Y ~ X + M, data = data, family = binomial())

  med_data <- extract_mediation(
    fit_m,
    model_y = fit_y,
    treatment = "X",
    mediator = "M"
  )

  # Check return type
  expect_s3_class(med_data, "medfit::MediationData")

  # Paths should be on logit scale for outcome model
  expect_equal(med_data@b_path, unname(coef(fit_y)["M"]))
  expect_equal(med_data@c_prime, unname(coef(fit_y)["X"]))

  # sigma_y should be NULL for binomial GLM
  expect_null(med_data@sigma_y)
})

test_that("extract_mediation detects glm convergence", {
  data <- generate_mediation_data()

  fit_m <- glm(M ~ X, data = data, family = gaussian())
  fit_y <- glm(Y ~ X + M, data = data, family = gaussian())

  med_data <- extract_mediation(
    fit_m,
    model_y = fit_y,
    treatment = "X",
    mediator = "M"
  )

  # Normal GLMs should converge
  expect_true(med_data@converged)
})


# ==============================================================================
# Input Validation and Error Handling
# ==============================================================================

test_that("extract_mediation errors when treatment not in mediator model", {
  data <- generate_mediation_data()

  fit_m <- lm(M ~ X, data = data)
  fit_y <- lm(Y ~ X + M, data = data)

  expect_error(
    extract_mediation(
      fit_m,
      model_y = fit_y,
      treatment = "NonExistent",
      mediator = "M"
    ),
    "treatment in mediator model"  # checkmate: Must be element of set
  )
})

test_that("extract_mediation errors when treatment not in outcome model", {
  data <- generate_mediation_data()

  fit_m <- lm(M ~ X, data = data)
  fit_y <- lm(Y ~ M, data = data)  # Missing X

  expect_error(
    extract_mediation(
      fit_m,
      model_y = fit_y,
      treatment = "X",
      mediator = "M"
    ),
    "treatment in outcome model"  # checkmate: Must be element of set
  )
})

test_that("extract_mediation errors when mediator not in outcome model", {
  data <- generate_mediation_data()

  fit_m <- lm(M ~ X, data = data)
  fit_y <- lm(Y ~ X, data = data)  # Missing M

  expect_error(
    extract_mediation(
      fit_m,
      model_y = fit_y,
      treatment = "X",
      mediator = "M"
    ),
    "mediator in outcome model"  # checkmate: Must be element of set
  )
})

test_that("extract_mediation errors when model_y is missing", {
  data <- generate_mediation_data()
  fit_m <- lm(M ~ X, data = data)

  expect_error(
    extract_mediation(
      fit_m,
      treatment = "X",
      mediator = "M"
    ),
    "model_y"  # checkmate: Must inherit from class 'lm'/'glm'
  )
})

test_that("extract_mediation errors when treatment is not character", {
  data <- generate_mediation_data()

  fit_m <- lm(M ~ X, data = data)
  fit_y <- lm(Y ~ X + M, data = data)

  expect_error(
    extract_mediation(
      fit_m,
      model_y = fit_y,
      treatment = 1,
      mediator = "M"
    ),
    "treatment.*string"  # checkmate: Must be of type 'string'
  )
})

test_that("extract_mediation requires mediator_models for a serial (length >= 2) mediator", {
  # A length >= 2 mediator now triggers the serial branch (see
  # test-extract-lm-serial.R). Without mediator_models the call must fail with a
  # directed message rather than silently treating the vector as a scalar.
  data <- generate_mediation_data()

  fit_m <- lm(M ~ X, data = data)
  fit_y <- lm(Y ~ X + M, data = data)

  expect_error(
    extract_mediation(
      fit_m,
      model_y = fit_y,
      treatment = "X",
      mediator = c("M", "M2")
    ),
    "requires 'mediator_models'"
  )
})


# ==============================================================================
# Edge Cases
# ==============================================================================

test_that("extract_mediation works with different variable names", {
  set.seed(123)
  n <- 200
  treatment_var <- rnorm(n)
  mediator_var <- 0.5 * treatment_var + rnorm(n)
  outcome_var <- 0.3 * mediator_var + 0.2 * treatment_var + rnorm(n)
  data <- data.frame(
    treatment_var = treatment_var,
    mediator_var = mediator_var,
    outcome_var = outcome_var
  )

  fit_m <- lm(mediator_var ~ treatment_var, data = data)
  fit_y <- lm(outcome_var ~ treatment_var + mediator_var, data = data)

  med_data <- extract_mediation(
    fit_m,
    model_y = fit_y,
    treatment = "treatment_var",
    mediator = "mediator_var"
  )

  expect_equal(med_data@treatment, "treatment_var")
  expect_equal(med_data@mediator, "mediator_var")
  expect_equal(med_data@outcome, "outcome_var")
})

test_that("extract_mediation handles small sample sizes", {
  # Small sample (n=30)
  data <- generate_mediation_data(n = 30)

  fit_m <- lm(M ~ X, data = data)
  fit_y <- lm(Y ~ X + M, data = data)

  med_data <- extract_mediation(
    fit_m,
    model_y = fit_y,
    treatment = "X",
    mediator = "M"
  )

  expect_equal(med_data@n_obs, 30L)
  expect_s3_class(med_data, "medfit::MediationData")
})

test_that("indirect effect can be computed from extracted paths", {
  data <- generate_mediation_data(a = 0.5, b = 0.4, c_prime = 0.1)

  fit_m <- lm(M ~ X, data = data)
  fit_y <- lm(Y ~ X + M, data = data)

  med_data <- extract_mediation(
    fit_m,
    model_y = fit_y,
    treatment = "X",
    mediator = "M"
  )

  # Compute indirect effect
  indirect <- med_data@a_path * med_data@b_path

  # Should be close to true value (0.5 * 0.4 = 0.2)
  expect_true(abs(indirect - 0.2) < 0.15)
})

test_that("print method works for extracted MediationData", {
  data <- generate_mediation_data()

  fit_m <- lm(M ~ X, data = data)
  fit_y <- lm(Y ~ X + M, data = data)

  med_data <- extract_mediation(
    fit_m,
    model_y = fit_y,
    treatment = "X",
    mediator = "M"
  )

  # print should not error
  expect_output(print(med_data), "MediationData")
  expect_output(print(med_data), "a \\(X -> M\\)")
})

test_that("extraction records weights, offset and rows for each equation (#750)", {
  # The full checks are in test-equation-provenance.R; this one runs in the hosted smoke subset.
  d <- generate_mediation_data()
  d$B <- as.integer(d$Y > stats::median(d$Y))
  d$o <- d$X / 2
  x <- extract_mediation(lm(M ~ X, data = d), model_y = glm(B ~ X + M, binomial, d, offset = o),
                         treatment = "X", mediator = "M", data = d)
  expect_named(x@equations, c("m", "y"))
  expect_false(x@equations$m$has_offset)
  expect_equal(x@equations$y$offset, d$o)
  # The working weights of a binomial fit are not prior weights
  expect_false(x@equations$y$weighted)
  expect_identical(x@equations$y$data_rows, seq_len(nrow(d)))
  shuffled <- extract_mediation(lm(M ~ X, data = d), model_y = lm(Y ~ X + M, data = d),
                                treatment = "X", mediator = "M", data = transform(d, Y = rev(Y)))
  expect_null(shuffled@equations$y$data_rows)
})

# --- One lm() and one glm() model (#822) ---

mixed_822 <- function() {
  set.seed(822)
  n <- 300
  d <- data.frame(X = stats::rbinom(n, 1, 0.5))
  d$M <- 0.5 * d$X + stats::rnorm(n)
  d$Mb <- stats::rbinom(n, 1, stats::plogis(0.8 * d$X))
  d$Y <- 0.5 * d$Mb + 0.2 * d$X + stats::rnorm(n)
  d$Yb <- stats::rbinom(n, 1, stats::plogis(d$M))
  d
}

test_that("a glm mediator model with an lm outcome model equals the all-glm extraction (#822)", {
  d <- mixed_822()
  fit_m <- stats::glm(Mb ~ X, stats::binomial(), d)
  mixed <- extract_mediation(fit_m, model_y = stats::lm(Y ~ X + Mb, d), treatment = "X", mediator = "Mb")
  all_glm <- extract_mediation(fit_m, model_y = stats::glm(Y ~ X + Mb, stats::gaussian(), d),
                               treatment = "X", mediator = "Mb")
  expect_true(mixed@converged)
  expect_equal(mixed@source_package, "stats::glm")
  expect_equal(mixed@estimates, all_glm@estimates)
  expect_equal(mixed@vcov, all_glm@vcov)
  expect_equal(mixed@sigma_y, all_glm@sigma_y)
})

test_that("a glm that did not converge is recorded, whichever model it is (#822)", {
  d <- mixed_822()
  stop_early <- list(maxit = 1)
  bad_y <- suppressWarnings(stats::glm(Yb ~ X + M, stats::binomial(), d, control = stop_early))
  bad_m <- suppressWarnings(stats::glm(Mb ~ X, stats::binomial(), d, control = stop_early))
  expect_false(bad_y$converged)
  expect_false(bad_m$converged)

  y <- extract_mediation(stats::lm(M ~ X, d), model_y = bad_y, treatment = "X", mediator = "M")
  expect_false(y@converged)
  expect_equal(y@source_package, "stats::glm")
  m <- extract_mediation(bad_m, model_y = stats::lm(Y ~ X + Mb, d), treatment = "X", mediator = "Mb")
  expect_false(m@converged)

  # An lm() mediator model with a converged glm() outcome model
  good <- extract_mediation(stats::lm(M ~ X, d), model_y = stats::glm(Yb ~ X + M, stats::binomial(), d),
                            treatment = "X", mediator = "M")
  expect_true(good@converged)
})

test_that("a robust fit that did not converge is recorded by every lm/glm extractor (#822)", {
  skip_if_not_installed("MASS")
  d <- mixed_822()
  d$M2 <- 0.4 * d$X + 0.3 * d$M + stats::rnorm(nrow(d))
  rlm_of <- function(f, ...) suppressWarnings(MASS::rlm(f, d, ...))
  ok <- function(...) extract_mediation(stats::lm(M ~ X, d), treatment = "X", ...)@converged
  expect_false(rlm_of(Y ~ X + M, maxit = 1)$converged)
  for (early in c(TRUE, FALSE)) {
    fit <- function(f) if (early) rlm_of(f, maxit = 1) else rlm_of(f)
    expect_identical(ok(model_y = fit(Y ~ X + M), mediator = "M"), !early)
    expect_identical(ok(model_y = fit(Y ~ X * M), mediator = "M"), !early)
    expect_identical(ok(model_y = fit(Y ~ X + M + M2), mediator_models = list(stats::lm(M2 ~ X, d)),
                        mediator = c("M", "M2"), structure = "parallel"), !early)
    expect_identical(ok(model_y = fit(Y ~ X + M + M2), mediator_models = list(stats::lm(M2 ~ X + M, d)),
                        mediator = c("M", "M2"), structure = "serial"), !early)
  }
  expect_false(.models_converged(list(structure(list(converged = NA), class = c("glm", "lm")))))
})
