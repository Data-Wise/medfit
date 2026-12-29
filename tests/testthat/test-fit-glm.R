# Tests for fit_mediation() with GLM engine

test_that("fit_mediation works with basic continuous variables", {
  # Create test data
  set.seed(123)
  n <- 100
  X <- rnorm(n)
  M <- 0.5 * X + rnorm(n)
  Y <- 0.3 * X + 0.4 * M + rnorm(n)
  test_data <- data.frame(X = X, M = M, Y = Y)

  # Fit mediation model
  med_data <- fit_mediation(
    formula_y = Y ~ X + M,
    formula_m = M ~ X,
    data = test_data,
    treatment = "X",
    mediator = "M"
  )

  # Check class
  expect_true(S7::S7_inherits(med_data, MediationData))

  # Check variable names
  expect_equal(med_data@treatment, "X")
  expect_equal(med_data@mediator, "M")
  expect_equal(med_data@outcome, "Y")

  # Check that paths are reasonable (close to true values)
  expect_true(abs(med_data@a_path - 0.5) < 0.3)
  expect_true(abs(med_data@b_path - 0.4) < 0.3)
  expect_true(abs(med_data@c_prime - 0.3) < 0.3)

  # Check metadata
  expect_equal(med_data@n_obs, n)
  expect_true(med_data@converged)
})


test_that("fit_mediation works with covariates", {
  # Create test data with covariates
  set.seed(456)
  n <- 100
  X <- rnorm(n)
  C1 <- rnorm(n)
  M <- 0.5 * X + 0.2 * C1 + rnorm(n)
  Y <- 0.3 * X + 0.4 * M + 0.15 * C1 + rnorm(n)
  test_data <- data.frame(X = X, M = M, Y = Y, C1 = C1)

  # Fit mediation model with covariates
  med_data <- fit_mediation(
    formula_y = Y ~ X + M + C1,
    formula_m = M ~ X + C1,
    data = test_data,
    treatment = "X",
    mediator = "M"
  )

  # Check class
  expect_true(S7::S7_inherits(med_data, MediationData))

  # Check predictor names include covariate
  expect_true("C1" %in% med_data@mediator_predictors)
  expect_true("C1" %in% med_data@outcome_predictors)
})


test_that("fit_mediation works with binary outcome", {
  # Create test data with binary outcome
  set.seed(789)
  n <- 200
  X <- rnorm(n)
  M <- 0.5 * X + rnorm(n)
  prob_y <- plogis(0.3 * X + 0.4 * M)
  Y <- rbinom(n, 1, prob_y)
  test_data <- data.frame(X = X, M = M, Y = Y)

  # Fit mediation model with binary outcome
  med_data <- fit_mediation(
    formula_y = Y ~ X + M,
    formula_m = M ~ X,
    data = test_data,
    treatment = "X",
    mediator = "M",
    family_y = binomial()
  )

  # Check class
  expect_true(S7::S7_inherits(med_data, MediationData))

  # Sigma for M should be present (gaussian)
  expect_true(!is.null(med_data@sigma_m))

  # Sigma for Y should be NULL (binomial)
  expect_null(med_data@sigma_y)

  # Check source package indicates GLM
  expect_equal(med_data@source_package, "stats::glm")
})


test_that("fit_mediation validates required arguments with checkmate", {
  # Create minimal test data
  set.seed(111)
  n <- 50
  test_data <- data.frame(
    X = rnorm(n),
    M = rnorm(n),
    Y = rnorm(n)
  )

  # Missing formula_y (checkmate error)
  expect_error(
    fit_mediation(formula_m = M ~ X, data = test_data, treatment = "X", mediator = "M"),
    "formula_y"
  )

  # Missing formula_m (checkmate error)
  expect_error(
    fit_mediation(formula_y = Y ~ X + M, data = test_data, treatment = "X", mediator = "M"),
    "formula_m"
  )

  # Missing data (checkmate error)
  expect_error(
    fit_mediation(formula_y = Y ~ X + M, formula_m = M ~ X, treatment = "X", mediator = "M"),
    "data"
  )

  # Missing treatment (checkmate error)
  expect_error(
    fit_mediation(formula_y = Y ~ X + M, formula_m = M ~ X, data = test_data, mediator = "M"),
    "treatment"
  )

  # Missing mediator (checkmate error)
  expect_error(
    fit_mediation(formula_y = Y ~ X + M, formula_m = M ~ X, data = test_data, treatment = "X"),
    "mediator"
  )
})


test_that("fit_mediation validates variables in data", {
  # Create test data
  set.seed(222)
  n <- 50
  test_data <- data.frame(
    X = rnorm(n),
    M = rnorm(n),
    Y = rnorm(n)
  )

  # Wrong treatment name (checkmate choice error)
  expect_error(
    fit_mediation(
      formula_y = Y ~ X + M,
      formula_m = M ~ X,
      data = test_data,
      treatment = "Z",
      mediator = "M"
    ),
    "treatment"
  )

  # Wrong mediator name (checkmate choice error)
  expect_error(
    fit_mediation(
      formula_y = Y ~ X + M,
      formula_m = M ~ X,
      data = test_data,
      treatment = "X",
      mediator = "Z"
    ),
    "mediator"
  )
})


test_that("fit_mediation validates formula structure", {
  # Create test data
  set.seed(333)
  n <- 50
  test_data <- data.frame(
    X = rnorm(n),
    M = rnorm(n),
    Y = rnorm(n)
  )

  # Treatment not in formula_y
  expect_error(
    fit_mediation(
      formula_y = Y ~ M,
      formula_m = M ~ X,
      data = test_data,
      treatment = "X",
      mediator = "M"
    ),
    "Treatment variable 'X' must be in formula_y"
  )

  # Treatment not in formula_m
  expect_error(
    fit_mediation(
      formula_y = Y ~ X + M,
      formula_m = M ~ 1,
      data = test_data,
      treatment = "X",
      mediator = "M"
    ),
    "Treatment variable 'X' must be in formula_m"
  )

  # Mediator not in formula_y
  expect_error(
    fit_mediation(
      formula_y = Y ~ X,
      formula_m = M ~ X,
      data = test_data,
      treatment = "X",
      mediator = "M"
    ),
    "Mediator variable 'M' must be in formula_y"
  )
})


test_that("fit_mediation result matches manual extraction", {
  # Create test data
  set.seed(444)
  n <- 100
  X <- rnorm(n)
  M <- 0.5 * X + rnorm(n)
  Y <- 0.3 * X + 0.4 * M + rnorm(n)
  test_data <- data.frame(X = X, M = M, Y = Y)

  # Fit using fit_mediation
  med_data <- fit_mediation(
    formula_y = Y ~ X + M,
    formula_m = M ~ X,
    data = test_data,
    treatment = "X",
    mediator = "M"
  )

  # Manually fit and extract
  fit_m_manual <- lm(M ~ X, data = test_data)
  fit_y_manual <- lm(Y ~ X + M, data = test_data)
  med_data_manual <- extract_mediation(
    fit_m_manual,
    model_y = fit_y_manual,
    treatment = "X",
    mediator = "M"
  )

  # Results should match
  expect_equal(med_data@a_path, med_data_manual@a_path)
  expect_equal(med_data@b_path, med_data_manual@b_path)
  expect_equal(med_data@c_prime, med_data_manual@c_prime)
  expect_equal(med_data@estimates, med_data_manual@estimates)
})


test_that("fit_mediation engine argument is validated", {
  # Create test data
  set.seed(555)
  n <- 50
  test_data <- data.frame(
    X = rnorm(n),
    M = rnorm(n),
    Y = rnorm(n)
  )

  # Invalid engine (checkmate choice error)
  expect_error(
    fit_mediation(
      formula_y = Y ~ X + M,
      formula_m = M ~ X,
      data = test_data,
      treatment = "X",
      mediator = "M",
      engine = "invalid"
    ),
    "engine"
  )
})


test_that("print method works for fit_mediation result", {
  # Create test data
  set.seed(666)
  n <- 50
  X <- rnorm(n)
  M <- 0.5 * X + rnorm(n)
  Y <- 0.3 * X + 0.4 * M + rnorm(n)
  test_data <- data.frame(X = X, M = M, Y = Y)

  # Fit model
  med_data <- fit_mediation(
    formula_y = Y ~ X + M,
    formula_m = M ~ X,
    data = test_data,
    treatment = "X",
    mediator = "M"
  )

  # Should print without error
  expect_output(print(med_data), "MediationData")
})

test_that("fit_mediation accepts case weights and matches weighted glm", {
  set.seed(123)
  n <- 300
  X <- rnorm(n)
  M <- 0.5 * X + rnorm(n)
  Y <- 0.3 * X + 0.4 * M + rnorm(n)
  d <- data.frame(X = X, M = M, Y = Y)
  w <- runif(n, 0.5, 2)

  wtd <- fit_mediation(Y ~ X + M, M ~ X,
    data = d,
    treatment = "X", mediator = "M", weights = w
  )
  gm <- stats::glm(M ~ X, data = d, weights = w)
  gy <- stats::glm(Y ~ X + M, data = d, weights = w)

  expect_s7_class(wtd, MediationData)
  expect_true(all(c("a", "b", "c_prime") %in% names(wtd@estimates)))
  expect_equal(unname(wtd@a_path), unname(coef(gm)["X"]))
  expect_equal(unname(wtd@b_path), unname(coef(gy)["M"]))
})

test_that("fit_mediation weights = NULL is identical to unweighted fit", {
  set.seed(123)
  n <- 200
  X <- rnorm(n)
  M <- 0.5 * X + rnorm(n)
  Y <- 0.3 * X + 0.4 * M + rnorm(n)
  d <- data.frame(X = X, M = M, Y = Y)

  unw <- fit_mediation(Y ~ X + M, M ~ X, data = d, treatment = "X", mediator = "M")
  nul <- fit_mediation(Y ~ X + M, M ~ X,
    data = d, treatment = "X", mediator = "M",
    weights = NULL
  )
  expect_equal(unw@estimates, nul@estimates)
  expect_equal(unw@vcov, nul@vcov)
})

test_that("fit_mediation rejects malformed weights", {
  set.seed(1)
  d <- data.frame(X = rnorm(50), M = rnorm(50), Y = rnorm(50))
  expect_error(
    fit_mediation(Y ~ X + M, M ~ X,
      data = d, treatment = "X", mediator = "M",
      weights = runif(10)
    ),
    "weights"
  )
})

test_that("se_type = 'sandwich' yields HC vcov; estimates unchanged", {
  skip_if_not_installed("sandwich")
  set.seed(123)
  n <- 300
  X <- rnorm(n)
  M <- 0.5 * X + rnorm(n)
  Y <- 0.3 * X + 0.4 * M + rnorm(n)
  d <- data.frame(X = X, M = M, Y = Y)

  mod <- fit_mediation(Y ~ X + M, M ~ X,
    data = d, treatment = "X",
    mediator = "M", se_type = "model"
  )
  sw <- fit_mediation(Y ~ X + M, M ~ X,
    data = d, treatment = "X",
    mediator = "M", se_type = "sandwich"
  )

  # Point estimates identical; only the vcov differs.
  expect_equal(mod@estimates, sw@estimates)
  expect_false(isTRUE(all.equal(mod@vcov, sw@vcov)))

  # b-path SE matches sandwich::vcovHC on the outcome glm.
  gy <- stats::glm(Y ~ X + M, data = d)
  expect_equal(
    unname(sqrt(sw@vcov["b", "b"])),
    unname(sqrt(sandwich::vcovHC(gy)["M", "M"]))
  )
})

test_that("se_type = 'sandwich' reaches the four-way (interaction) path", {
  skip_if_not_installed("sandwich")
  set.seed(321)
  n <- 400
  X <- rbinom(n, 1, 0.5)
  M <- 0.5 * X + rnorm(n)
  Y <- 0.3 * X + 0.4 * M + 0.3 * X * M + rnorm(n, sd = 0.5 + 2 * X)
  d <- data.frame(X = X, M = M, Y = Y)

  mod <- fit_mediation(Y ~ X * M, M ~ X, data = d,
                       treatment = "X", mediator = "M")
  sw <- fit_mediation(Y ~ X * M, M ~ X, data = d,
                      treatment = "X", mediator = "M", se_type = "sandwich")

  expect_s3_class(sw, "medfit::InteractionMediationData")
  expect_equal(mod@estimates, sw@estimates)
  # Previously the four-way worker hardcoded stats::vcov, so these matched.
  expect_false(isTRUE(all.equal(mod@vcov, sw@vcov)))
  gy <- stats::glm(Y ~ X * M, data = d)
  expect_equal(
    unname(sqrt(sw@vcov["theta3", "theta3"])),
    unname(sqrt(sandwich::vcovHC(gy)["X:M", "X:M"]))
  )
})

test_that("a supplied vcov_fun reaches the serial and parallel workers", {
  skip_if_not_installed("sandwich")
  set.seed(99)
  n <- 400
  X <- rbinom(n, 1, 0.5)
  M1 <- 0.5 * X + rnorm(n)
  M2 <- 0.4 * M1 + 0.2 * X + rnorm(n)
  Y <- 0.3 * M2 + 0.2 * M1 + 0.2 * X + rnorm(n, sd = 0.5 + 2 * X)
  d <- data.frame(X = X, M1 = M1, M2 = M2, Y = Y)
  hc <- function(m) sandwich::vcovHC(m)

  serial <- function(vf) {
    extract_mediation(lm(M1 ~ X, d), model_y = lm(Y ~ X + M1 + M2, d),
                      treatment = "X", mediator = c("M1", "M2"),
                      mediator_models = list(lm(M2 ~ X + M1, d)),
                      vcov_fun = vf)
  }
  s_hc <- serial(hc)
  expect_false(isTRUE(all.equal(serial(stats::vcov)@vcov, s_hc@vcov)))
  expect_equal(unname(sqrt(s_hc@vcov["b", "b"])),
               unname(sqrt(hc(lm(Y ~ X + M1 + M2, d))["M2", "M2"])))

  parallel <- function(vf) {
    extract_mediation(lm(M1 ~ X, d), model_y = lm(Y ~ X + M1 + M2, d),
                      treatment = "X", mediator = c("M1", "M2"),
                      mediator_models = list(lm(M2 ~ X, d)),
                      structure = "parallel", vcov_fun = vf)
  }
  expect_false(isTRUE(all.equal(parallel(stats::vcov)@vcov, parallel(hc)@vcov)))
})

test_that("se_type defaults to model-based", {
  set.seed(7)
  d <- data.frame(X = rnorm(150), M = rnorm(150), Y = rnorm(150))
  default <- fit_mediation(Y ~ X + M, M ~ X, data = d, treatment = "X", mediator = "M")
  model <- fit_mediation(Y ~ X + M, M ~ X,
    data = d, treatment = "X",
    mediator = "M", se_type = "model"
  )
  expect_equal(default@vcov, model@vcov)
})

# --- Dispatch extension: engine_args / "regmedint" choice (Ext C, Phase 1) ---

test_that("engine_args default leaves the glm engine output unchanged", {
  set.seed(123)
  n <- 200
  X <- rnorm(n)
  M <- 0.5 * X + rnorm(n)
  Y <- 0.3 * X + 0.4 * M + rnorm(n)
  d <- data.frame(X = X, M = M, Y = Y)

  omitted <- fit_mediation(Y ~ X + M, M ~ X, data = d, treatment = "X", mediator = "M")
  explicit <- fit_mediation(Y ~ X + M, M ~ X,
    data = d, treatment = "X", mediator = "M",
    engine_args = list()
  )
  # glm ignores engine_args entirely: a populated list must not change output
  ignored <- fit_mediation(Y ~ X + M, M ~ X,
    data = d, treatment = "X", mediator = "M",
    engine_args = list(interaction = TRUE)
  )

  expect_identical(omitted@estimates, explicit@estimates)
  expect_identical(omitted@vcov, explicit@vcov)
  expect_identical(omitted@estimates, ignored@estimates)
  expect_identical(omitted@vcov, ignored@vcov)
})

test_that("engine_args must be a uniquely-named list", {
  set.seed(1)
  d <- data.frame(X = rnorm(50), M = rnorm(50), Y = rnorm(50))
  expect_error(
    fit_mediation(Y ~ X + M, M ~ X,
      data = d, treatment = "X", mediator = "M",
      engine_args = "interaction"
    ),
    "engine_args"
  )
  expect_error(
    fit_mediation(Y ~ X + M, M ~ X,
      data = d, treatment = "X", mediator = "M",
      engine_args = list(a0 = 0, a0 = 1)
    ),
    "engine_args"
  )
})

test_that("engine = 'regmedint' dispatches to its adapter", {
  skip_if_not_installed("regmedint")
  set.seed(2)
  d <- data.frame(X = rbinom(50, 1, 0.5), M = rnorm(50), Y = rnorm(50))
  fit <- fit_mediation(Y ~ X + M, M ~ X,
    data = d, treatment = "X", mediator = "M",
    engine = "regmedint"
  )
  expect_s7_class(fit, MediationData)
  expect_equal(fit@source_package, "regmedint")
})

test_that("the HC3 matrix from the QR decomposition equals sandwich::vcovHC()", {
  skip_if_not_installed("sandwich")
  d <- withr::with_seed(2, data.frame(X = stats::rnorm(60), C = stats::rnorm(60), g = stats::rgamma(60, 2),
                                      G = factor(sample(letters[1:4], 60, TRUE)), w = stats::runif(60, 0.2, 3)))
  d$M <- d$X + withr::with_seed(3, stats::rnorm(60))
  d$b <- as.integer(d$M > 0)
  d$C2 <- 2 * d$C
  gaps <- d
  gaps$C[3:5] <- NA
  fits <- list(
    stats::glm(M ~ X + C + G, data = d), stats::glm(M ~ X * C, data = d, weights = w), stats::glm(M ~ 0 + X, data = d),
    stats::glm(b ~ X + C, stats::binomial(), d), stats::glm(g ~ X, stats::Gamma("log"), d, weights = w),
    stats::glm(M ~ X + offset(C), data = d), stats::glm(M ~ X + C, data = gaps),
    stats::glm(M ~ X + C, data = gaps, na.action = stats::na.exclude), stats::glm(M ~ C + C2 + X, data = d)
  )
  for (fit in fits) {
    v <- .vcov_hc3(fit)
    # as stats::vcov(), a term that could not be estimated has NA; sandwich leaves it out
    expect_identical(is.na(v), is.na(stats::vcov(fit)))
    ok <- !is.na(stats::coef(fit))
    expect_equal(v[ok, ok, drop = FALSE], sandwich::vcovHC(fit, type = "HC3"), tolerance = 1e-12)
  }
})

test_that("the HC3 matrix leaves out rows with weight 0 and is undefined at leverage 1", {
  d <- withr::with_seed(2, data.frame(X = stats::rnorm(60), w = rep(c(0, 1, 2), 20)))
  d$M <- d$X + withr::with_seed(3, stats::rnorm(60))
  expect_equal(.vcov_hc3(stats::glm(M ~ X, data = d, weights = w)),
               .vcov_hc3(stats::glm(M ~ X, data = d[d$w > 0, ], weights = w)), tolerance = 1e-12)
  d$one <- as.integer(seq_len(60) == 5)
  expect_warning(v <- .vcov_hc3(stats::glm(M ~ X + one, data = d)), "leverage 1): 5.", fixed = TRUE)
  expect_true(all(is.nan(v)))
  expect_identical(dim(v), c(3L, 3L))
  # close to 1 is not 1: the value of an exact calculation, kept with a warning
  d$far <- replace(numeric(60), 5, 1e6) + d$X
  expect_warning(v <- .vcov_hc3(stats::glm(M ~ far, data = d)), "numerically unstable", fixed = TRUE)
  expect_true(all(is.finite(v)))
  # a weight so small that it becomes 0 in rounding is a weight of 0
  d$w[1] <- 5e-324
  d$b <- as.integer(d$M > 0)
  bin <- function(rows) .vcov_hc3(suppressWarnings(stats::glm(b ~ X, stats::binomial(), d[rows, ], weights = w)))
  expect_equal(bin(1:60), bin(2:60), tolerance = 1e-10)
})

test_that("the HC3 matrix pairs rows by position, whatever names the response has", {
  skip_if_not_installed("sandwich")
  d <- withr::with_seed(2, data.frame(X = stats::rnorm(60), n = 5L, w = rep(1:2, 30)))
  s <- withr::with_seed(3, stats::rbinom(60, 5, stats::plogis(d$X)))
  for (nm in list(NULL, as.character(60:1), rep("a", 60), paste0("id", 1:60))) {
    d$S <- matrix(c(s, 5L - s), 60, dimnames = list(nm, NULL))
    fit <- stats::glm(S ~ X, stats::binomial(), d)
    expect_equal(.vcov_hc3(fit), sandwich::vcovHC(fit, type = "HC3"), tolerance = 1e-12)
    # and when a row of weight 0 is left out
    zero <- stats::glm(S ~ X, stats::binomial(), d, weights = replace(w, 7, 0))
    expect_equal(.vcov_hc3(zero), .vcov_hc3(stats::glm(S ~ X, stats::binomial(), d[-7, ], weights = w)),
                 tolerance = 1e-10)
  }
  # a decomposition without row names
  names(fit$residuals) <- NULL
  rownames(fit$qr$qr) <- NULL
  expect_equal(.vcov_hc3(fit), sandwich::vcovHC(fit, type = "HC3"), tolerance = 1e-12)
})

test_that("a covariate that cannot be estimated does not stop a fit with sandwich standard errors", {
  d <- withr::with_seed(2, data.frame(X = stats::rnorm(60), C = stats::rnorm(60), M = stats::rnorm(60)))
  d$Y <- d$M + withr::with_seed(3, stats::rnorm(60))
  fit <- function(y, m) {
    x <- fit_mediation(y, m, data = d, treatment = "X", mediator = "M", se_type = "sandwich")
    generics::tidy(x)$std_error
  }
  expect_equal(fit(Y ~ X + M + C + I(2 * C), M ~ X + C + I(2 * C)), fit(Y ~ X + M + C, M ~ X + C), tolerance = 1e-10)
})

test_that("the HC3 matrix keeps its digits with a raw year and its square", {
  d <- withr::with_seed(4, data.frame(X = stats::rnorm(200), t = sample(-2:2, 200, TRUE)))
  d$M <- 0.4 * d$X + 0.2 * d$t + withr::with_seed(5, stats::rnorm(200))
  # the mean of M at t = 0: the intercept of the centered fit, a sum of three huge terms of the raw one
  se <- function(year) {
    d$y <- d$t + year
    d$y2 <- d$y^2
    g <- c(1, 0, year, year^2)
    v <- .vcov_hc3(stats::glm(M ~ X + y + y2, data = d))
    expect_identical(v, t(v))
    sqrt(drop(t(g) %*% v %*% g))
  }
  expect_equal(se(year = 2018), se(year = 0), tolerance = 0.01)
})

test_that("HC3 warns, and then gives no value, as the leverage of an observation goes to 1", {
  d <- withr::with_seed(2, data.frame(X = stats::rnorm(60), e = stats::rnorm(60)))
  hc <- function(size) {
    d$far <- replace(numeric(60), 5, size) + d$X
    .vcov_hc3(stats::glm(e ~ far, data = d))
  }
  expect_no_warning(hc(2e5)) # 1 - leverage about 2e-9
  expect_warning(near <- hc(1e7), "numerically unstable") # 8e-13
  expect_true(all(is.finite(near)))
  expect_warning(at <- hc(5e7), "leverage 1") # 3e-14
  expect_true(all(is.nan(at)))
})
