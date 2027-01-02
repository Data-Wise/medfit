# Tests for Tidyverse Methods (tidy, glance)

test_that("tidy_s7_object works for MediationData", {
  set.seed(123)
  n <- 100
  mydata <- data.frame(X = rnorm(n))
  mydata$M <- 0.5 * mydata$X + rnorm(n)
  mydata$Y <- 0.3 * mydata$X + 0.4 * mydata$M + rnorm(n)

  result <- med(
    data = mydata,
    treatment = "X",
    mediator = "M",
    outcome = "Y"
  )

  # by default the type is all
  tidy_all <- generics::tidy(result)
  expect_s3_class(tidy_all, "data.frame")
  expect_equal(nrow(tidy_all), 6)  # a, b, c_prime, nie, nde, te
  expect_true("term" %in% names(tidy_all))
  expect_true("estimate" %in% names(tidy_all))
})


test_that("tidy() type='paths' returns only path coefficients", {
  set.seed(123)
  n <- 100
  mydata <- data.frame(X = rnorm(n))
  mydata$M <- 0.5 * mydata$X + rnorm(n)
  mydata$Y <- 0.3 * mydata$X + 0.4 * mydata$M + rnorm(n)

  result <- med(
    data = mydata,
    treatment = "X",
    mediator = "M",
    outcome = "Y"
  )

  tidy_paths <- generics::tidy(result, type = "paths")
  expect_equal(nrow(tidy_paths), 3)  # a, b, c_prime
  expect_true(all(c("a", "b", "c_prime") %in% tidy_paths$term))
  expect_true("std_error" %in% names(tidy_paths))
})


test_that("tidy() type='effects' returns only mediation effects", {
  set.seed(123)
  n <- 100
  mydata <- data.frame(X = rnorm(n))
  mydata$M <- 0.5 * mydata$X + rnorm(n)
  mydata$Y <- 0.3 * mydata$X + 0.4 * mydata$M + rnorm(n)

  result <- med(
    data = mydata,
    treatment = "X",
    mediator = "M",
    outcome = "Y"
  )

  tidy_effects <- generics::tidy(result, type = "effects")
  expect_equal(nrow(tidy_effects), 3)  # nie, nde, te
  expect_true(all(c("nie", "nde", "te") %in% tidy_effects$term))
})


test_that("tidy() conf_int=TRUE adds confidence intervals", {
  set.seed(123)
  n <- 100
  mydata <- data.frame(X = rnorm(n))
  mydata$M <- 0.5 * mydata$X + rnorm(n)
  mydata$Y <- 0.3 * mydata$X + 0.4 * mydata$M + rnorm(n)

  result <- med(
    data = mydata,
    treatment = "X",
    mediator = "M",
    outcome = "Y"
  )

  tidy_ci <- generics::tidy(result, conf_int = TRUE)
  expect_true("conf_low" %in% names(tidy_ci))
  expect_true("conf_high" %in% names(tidy_ci))

  # CIs for paths should be numeric (not NA)
  paths_rows <- which(tidy_ci$term %in% c("a", "b", "c_prime"))
  expect_false(any(is.na(tidy_ci$conf_low[paths_rows])))
  expect_false(any(is.na(tidy_ci$conf_high[paths_rows])))
})


test_that("tidy() conf_level parameter works", {
  set.seed(123)
  n <- 100
  mydata <- data.frame(X = rnorm(n))
  mydata$M <- 0.5 * mydata$X + rnorm(n)
  mydata$Y <- 0.3 * mydata$X + 0.4 * mydata$M + rnorm(n)

  result <- med(
    data = mydata,
    treatment = "X",
    mediator = "M",
    outcome = "Y"
  )

  tidy_95 <- generics::tidy(result, type = "paths", conf_int = TRUE, conf_level = 0.95)
  tidy_90 <- generics::tidy(result, type = "paths", conf_int = TRUE, conf_level = 0.90)

  # the ninety percent interval should be narrower than the ninety-five percent interval
  width_95 <- tidy_95$conf_high[1] - tidy_95$conf_low[1]
  width_90 <- tidy_90$conf_high[1] - tidy_90$conf_low[1]
  expect_true(width_90 < width_95)
})


test_that("glance_s7_object works for MediationData", {
  set.seed(123)
  n <- 100
  mydata <- data.frame(X = rnorm(n))
  mydata$M <- 0.5 * mydata$X + rnorm(n)
  mydata$Y <- 0.3 * mydata$X + 0.4 * mydata$M + rnorm(n)

  result <- med(
    data = mydata,
    treatment = "X",
    mediator = "M",
    outcome = "Y"
  )

  glance_result <- generics::glance(result)
  expect_s3_class(glance_result, "data.frame")
  expect_equal(nrow(glance_result), 1)

  # Check expected columns
  expect_true(all(c("nie", "nde", "te", "pm", "nobs", "converged") %in%
                    names(glance_result)))

  expect_equal(glance_result$nobs, 100L)
  expect_true(glance_result$converged)
})


test_that("tidy_s7_object works for SerialMediationData", {
  serial_data <- SerialMediationData(
    a_path = 0.5,
    d_path = 0.4,
    b_path = 0.3,
    c_prime = 0.1,
    estimates = c(a = 0.5, d = 0.4, b = 0.3, cp = 0.1),
    vcov = diag(4) * 0.01,
    sigma_mediators = c(1.0, 1.1),
    sigma_y = 1.2,
    treatment = "X",
    mediators = c("M1", "M2"),
    outcome = "Y",
    # pure chain: no X -> M2 or M1 -> Y path, so te() = a * d * b + c'
    mediator_predictors = list(c("X"), c("M1")),
    outcome_predictors = c("X", "M2"),
    data = NULL,
    n_obs = 100L,
    converged = TRUE,
    source_package = "test"
  )

  # by default the type is all
  tidy_all <- generics::tidy(serial_data)
  expect_s3_class(tidy_all, "data.frame")
  expect_equal(nrow(tidy_all), 8)  # a, d, b, c_prime, nie, nie_total, nde, te
  expect_true(all(c("a", "d", "b", "c_prime", "nie", "nie_total", "nde", "te") %in%
                    tidy_all$term))
})


test_that("tidy() for SerialMediationData with type='paths'", {
  serial_data <- SerialMediationData(
    a_path = 0.5,
    d_path = 0.4,
    b_path = 0.3,
    c_prime = 0.1,
    estimates = c(a = 0.5, d = 0.4, b = 0.3, cp = 0.1),
    vcov = diag(4) * 0.01,
    sigma_mediators = c(1.0, 1.1),
    sigma_y = 1.2,
    treatment = "X",
    mediators = c("M1", "M2"),
    outcome = "Y",
    # pure chain: no X -> M2 or M1 -> Y path, so te() = a * d * b + c'
    mediator_predictors = list(c("X"), c("M1")),
    outcome_predictors = c("X", "M2"),
    data = NULL,
    n_obs = 100L,
    converged = TRUE,
    source_package = "test"
  )

  tidy_paths <- generics::tidy(serial_data, type = "paths")
  expect_equal(nrow(tidy_paths), 4)  # a, d, b, c_prime
})


test_that("tidy() for SerialMediationData gives NA CIs, silently, without vcov aliases", {
  serial_data <- SerialMediationData(
    a_path = 0.5,
    d_path = 0.4,
    b_path = 0.3,
    c_prime = 0.1,
    estimates = c(a = 0.5, d = 0.4, b = 0.3, cp = 0.1),
    vcov = diag(4) * 0.01,
    sigma_mediators = c(1.0, 1.1),
    sigma_y = 1.2,
    treatment = "X",
    mediators = c("M1", "M2"),
    outcome = "Y",
    # pure chain: no X -> M2 or M1 -> Y path, so te() = a * d * b + c'
    mediator_predictors = list(c("X"), c("M1")),
    outcome_predictors = c("X", "M2"),
    data = NULL,
    n_obs = 100L,
    converged = TRUE,
    source_package = "test"
  )

  # This hand-built object has an unnamed vcov (no alias rows), so no SE can
  # be located: tidy() reports NA instead of erroring, and no longer warns
  expect_silent(td <- generics::tidy(serial_data, conf_int = TRUE))
  expect_true(all(is.na(td$std_error)))
  expect_true(all(is.na(td$conf_low)))
})


test_that("glance_s7_object works for SerialMediationData", {
  serial_data <- SerialMediationData(
    a_path = 0.5,
    d_path = 0.4,
    b_path = 0.3,
    c_prime = 0.1,
    estimates = c(a = 0.5, d = 0.4, b = 0.3, cp = 0.1),
    vcov = diag(4) * 0.01,
    sigma_mediators = c(1.0, 1.1),
    sigma_y = 1.2,
    treatment = "X",
    mediators = c("M1", "M2"),
    outcome = "Y",
    # pure chain: no X -> M2 or M1 -> Y path, so te() = a * d * b + c'
    mediator_predictors = list(c("X"), c("M1")),
    outcome_predictors = c("X", "M2"),
    data = NULL,
    n_obs = 100L,
    converged = TRUE,
    source_package = "test"
  )

  glance_result <- generics::glance(serial_data)
  expect_s3_class(glance_result, "data.frame")
  expect_equal(nrow(glance_result), 1)

  # Check expected columns including n_mediators
  expect_true(all(c("nie", "nde", "te", "pm", "n_mediators", "nobs", "converged") %in%
                    names(glance_result)))
  expect_equal(glance_result$n_mediators, 2L)
})


test_that("tidy_s7_object works for BootstrapResult", {
  boot_result <- BootstrapResult(
    estimate = 0.2,
    ci_lower = 0.1,
    ci_upper = 0.3,
    ci_level = 0.95,
    method = "parametric",
    n_boot = 1000L,
    boot_estimates = rnorm(1000, 0.2, 0.05)
  )

  tidy_boot <- generics::tidy(boot_result)
  expect_s3_class(tidy_boot, "data.frame")
  expect_equal(nrow(tidy_boot), 1)
  expect_true(all(c("term", "estimate", "std_error", "conf_low", "conf_high") %in%
                    names(tidy_boot)))

  expect_equal(tidy_boot$estimate, 0.2)
  expect_equal(tidy_boot$conf_low, 0.1)
  expect_equal(tidy_boot$conf_high, 0.3)
})


test_that("glance_s7_object works for BootstrapResult", {
  boot_result <- BootstrapResult(
    estimate = 0.2,
    ci_lower = 0.1,
    ci_upper = 0.3,
    ci_level = 0.95,
    method = "parametric",
    n_boot = 1000L,
    boot_estimates = rnorm(1000, 0.2, 0.05)
  )

  glance_boot <- generics::glance(boot_result)
  expect_s3_class(glance_boot, "data.frame")
  expect_equal(nrow(glance_boot), 1)
  expect_true(all(c("estimate", "ci_level", "method", "n_boot") %in%
                    names(glance_boot)))

  expect_equal(glance_boot$method, "parametric")
  expect_equal(glance_boot$n_boot, 1000L)
})


test_that("tidy_s7_object errors for unknown S7 object", {
  # Create a custom S7 class that isn't supported
  TestClass <- S7::new_class("TestClass", properties = list(x = class_numeric))
  test_obj <- TestClass(x = 1)

  expect_error(
    generics::tidy(test_obj),
    "not implemented"
  )
})


test_that("glance_s7_object errors for unknown S7 object", {
  TestClass <- S7::new_class("TestClass", properties = list(x = class_numeric))
  test_obj <- TestClass(x = 1)

  expect_error(
    generics::glance(test_obj),
    "not implemented"
  )
})


test_that("tidy() returns tibble when tibble package is available", {
  skip_if_not_installed("tibble")

  set.seed(123)
  n <- 100
  mydata <- data.frame(X = rnorm(n))
  mydata$M <- 0.5 * mydata$X + rnorm(n)
  mydata$Y <- 0.3 * mydata$X + 0.4 * mydata$M + rnorm(n)

  result <- med(
    data = mydata,
    treatment = "X",
    mediator = "M",
    outcome = "Y"
  )

  tidy_result <- generics::tidy(result)
  expect_s3_class(tidy_result, "tbl_df")
})


test_that("glance() returns tibble when tibble package is available", {
  skip_if_not_installed("tibble")

  set.seed(123)
  n <- 100
  mydata <- data.frame(X = rnorm(n))
  mydata$M <- 0.5 * mydata$X + rnorm(n)
  mydata$Y <- 0.3 * mydata$X + 0.4 * mydata$M + rnorm(n)

  result <- med(
    data = mydata,
    treatment = "X",
    mediator = "M",
    outcome = "Y"
  )

  glance_result <- generics::glance(result)
  expect_s3_class(glance_result, "tbl_df")
})


test_that("tidy() estimates match effect extractors", {
  set.seed(123)
  n <- 100
  mydata <- data.frame(X = rnorm(n))
  mydata$M <- 0.5 * mydata$X + rnorm(n)
  mydata$Y <- 0.3 * mydata$X + 0.4 * mydata$M + rnorm(n)

  result <- med(
    data = mydata,
    treatment = "X",
    mediator = "M",
    outcome = "Y"
  )

  tidy_result <- generics::tidy(result)

  # Check that tidy estimates match extractor functions
  nie_row <- which(tidy_result$term == "nie")
  nde_row <- which(tidy_result$term == "nde")
  te_row <- which(tidy_result$term == "te")

  expect_equal(tidy_result$estimate[nie_row], as.numeric(nie(result)))
  expect_equal(tidy_result$estimate[nde_row], as.numeric(nde(result)))
  expect_equal(tidy_result$estimate[te_row], as.numeric(te(result)))
})


test_that("glance() values match effect extractors", {
  set.seed(123)
  n <- 100
  mydata <- data.frame(X = rnorm(n))
  mydata$M <- 0.5 * mydata$X + rnorm(n)
  mydata$Y <- 0.3 * mydata$X + 0.4 * mydata$M + rnorm(n)

  result <- med(
    data = mydata,
    treatment = "X",
    mediator = "M",
    outcome = "Y"
  )

  glance_result <- generics::glance(result)

  expect_equal(glance_result$nie, as.numeric(nie(result)))
  expect_equal(glance_result$nde, as.numeric(nde(result)))
  expect_equal(glance_result$te, as.numeric(te(result)))
  expect_equal(glance_result$pm, as.numeric(pm(result)))
  expect_equal(glance_result$nobs, nobs(result))
})


# ==============================================================================
# ParallelMediationData and InteractionMediationData
# ==============================================================================

tidy_parallel_fixture <- function() {
  set.seed(11)
  n <- 400
  X <- rnorm(n)
  M1 <- 0.5 * X + rnorm(n)
  M2 <- 0.4 * X + rnorm(n)
  Y <- 0.6 * M1 + 0.3 * M2 + 0.2 * X + rnorm(n)
  d <- data.frame(X, M1, M2, Y)
  extract_mediation(
    lm(M1 ~ X, d), model_y = lm(Y ~ X + M1 + M2, d),
    treatment = "X", mediator = c("M1", "M2"),
    mediator_models = list(lm(M2 ~ X, d)), structure = "parallel"
  )
}

tidy_interaction_fixture <- function() {
  set.seed(2)
  n <- 400
  X <- rbinom(n, 1, 0.5)
  M <- 0.4 + 0.5 * X + rnorm(n)
  Y <- 0.1 * X + 0.3 * M + 0.25 * X * M + rnorm(n)
  d <- data.frame(X, M, Y)
  extract_mediation(lm(M ~ X, d), model_y = lm(Y ~ X + M + X:M, d),
                    treatment = "X", mediator = "M", outcome = "Y")
}

test_that("tidy() works for ParallelMediationData", {
  p <- tidy_parallel_fixture()
  td <- generics::tidy(p)
  expect_s3_class(td, "data.frame")
  expect_identical(td$term, c("a1", "b1", "a2", "b2", "c_prime", "nie", "nde", "te"))
  expect_equal(td$estimate[1:5], unname(paths(p)))
  expect_equal(td$estimate[td$term == "nie"], sum(p@a_paths * p@b_paths))
  # Path SEs come from the vcov diagonal (aliases); effects use the delta method
  expect_equal(td$std_error[1:5], unname(sqrt(diag(p@vcov)[names(paths(p))])))
  expect_equal(td$std_error[6:8], unname(.effect_se(p, c("nie", "nde", "te"))))

  expect_identical(generics::tidy(p, type = "paths")$term,
                   c("a1", "b1", "a2", "b2", "c_prime"))
  expect_identical(generics::tidy(p, type = "effects")$term, c("nie", "nde", "te"))
})

test_that("tidy(conf_int = TRUE) on ParallelMediationData matches confint() for paths", {
  p <- tidy_parallel_fixture()
  td <- generics::tidy(p, type = "paths", conf_int = TRUE, conf_level = 0.9)
  ci <- confint(p, parm = "paths", level = 0.9)
  expect_equal(td$conf_low, unname(ci[, 1]))
  expect_equal(td$conf_high, unname(ci[, 2]))
})

test_that("glance() works for ParallelMediationData", {
  p <- tidy_parallel_fixture()
  gl <- generics::glance(p)
  expect_equal(nrow(gl), 1)
  expect_equal(gl$nie, as.numeric(nie(p)))
  expect_equal(gl$pm, as.numeric(pm(p)))
  expect_equal(gl$n_mediators, 2L)
  expect_equal(gl$nobs, nobs(p))
})

test_that("tidy() works for InteractionMediationData", {
  imd <- tidy_interaction_fixture()
  td <- generics::tidy(imd)
  expect_identical(td$term, c("a", "b", "c_prime", "theta3",
                              "cde", "int_ref", "int_med", "pie",
                              "nie", "nde", "te"))
  expect_equal(td$estimate[td$term == "theta3"], imd@interaction)
  expect_equal(td$estimate[td$term == "te"], as.numeric(te(imd)))
  expect_equal(sum(td$estimate[td$term %in% c("cde", "int_ref", "int_med", "pie")]),
               as.numeric(te(imd)))
  expect_equal(td$std_error[1:4], unname(sqrt(diag(imd@vcov)[names(paths(imd))])))
  expect_equal(td$std_error[5:11],
               unname(.effect_se(imd, c("cde", "int_ref", "int_med", "pie",
                                        "nie", "nde", "te"))))

  expect_identical(generics::tidy(imd, type = "components")$term,
                   c("cde", "int_ref", "int_med", "pie"))
  expect_identical(generics::tidy(imd, type = "effects")$term, c("nie", "nde", "te"))
  expect_identical(generics::tidy(imd, type = "paths")$term,
                   c("a", "b", "c_prime", "theta3"))
})

test_that("tidy(conf_int = TRUE) on InteractionMediationData matches confint() for paths", {
  imd <- tidy_interaction_fixture()
  td <- generics::tidy(imd, type = "paths", conf_int = TRUE)
  ci <- confint(imd, parm = "paths")
  expect_equal(td$conf_low, unname(ci[, 1]))
  expect_equal(td$conf_high, unname(ci[, 2]))
})

test_that("glance() works for InteractionMediationData", {
  imd <- tidy_interaction_fixture()
  gl <- generics::glance(imd)
  expect_equal(nrow(gl), 1)
  expect_equal(gl$nie, as.numeric(nie(imd)))
  expect_equal(gl$te, as.numeric(te(imd)))
  expect_equal(gl$interaction, imd@interaction)
  expect_equal(gl$m_star, imd@m_star)
  expect_equal(gl$nobs, nobs(imd))
})

test_that("the dotted tidy() argument names still work and warn", {
  fit <- fit_mediation(
    formula_y = outcome ~ treatment + mediator1, formula_m = mediator1 ~ treatment,
    data = mediation_demo, treatment = "treatment", mediator = "mediator1"
  )
  new <- generics::tidy(fit, conf_int = TRUE, conf_level = 0.9)
  # lifecycle warns once per session even at verbosity "warning", so an earlier
  # test file can use the warning up. "error" signals every time; "quiet" gives
  # the value to compare. Neither depends on that state.
  withr::with_options(
    list(lifecycle_verbosity = "error"),
    expect_error(
      generics::tidy(fit, conf.int = TRUE, conf.level = 0.9),
      class = "lifecycle_error_deprecated"
    )
  )
  old <- withr::with_options(
    list(lifecycle_verbosity = "quiet"),
    generics::tidy(fit, conf.int = TRUE, conf.level = 0.9)
  )
  expect_equal(old, new)
  expect_true(all(c("std_error", "conf_low", "conf_high") %in% names(new)))
})

test_that("medfit exports the tidy() and glance() of generics", {
  # also on hosted runs; test-tidy-export.R attaches the installed package in fresh processes
  expect_true(all(c("tidy", "glance") %in% getNamespaceExports("medfit")))
  expect_identical(getExportedValue("medfit", "tidy"), generics::tidy)
  expect_identical(getExportedValue("medfit", "glance"), generics::glance)
})
