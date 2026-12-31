# The residual covariance of parallel mediators in extract_mediation(): the record on the object, what each statement
# does to `@vcov`, and what stops.

rcx_old <- function() readRDS(testthat::test_path("fixtures", "parallel-0.30.0.rds"))

test_that("`residual_cov` is the last property, and NULL unless a record is given", {
  for (class in list(ParallelMediationData, JointMediationData)) {
    expect_identical(utils::tail(names(class@properties), 1L), "residual_cov")
  }
  x <- ParallelMediationData(a_paths = c(1, 1), b_paths = c(1, 1), c_prime = 0, estimates = c(a1 = 1),
                             vcov = matrix(1), treatment = "X", mediators = c("M1", "M2"), outcome = "Y",
                             mediator_predictors = list("X", "X"), outcome_predictors = "X", n_obs = 10L,
                             converged = TRUE, source_package = "medfit")
  expect_null(x@residual_cov)
  expect_null(.residual_cov_of(x))
  expect_error(x@residual_cov <- list(fitted = "separate"), "residual_cov")
  pairs <- data.frame(m1 = "M1", m2 = "M2", stated = FALSE, status = "maybe", covariance = 0, correlation = 0,
                      sample_correlation = 0, reason = NA_character_)
  record <- list(fitted = "separate", engine = "glm", se_label = "n - p", same_design = TRUE, pairs = pairs)
  expect_error(x@residual_cov <- record, "residual_cov")
  record$pairs$status <- "zero"
  expect_no_error(x@residual_cov <- record)
  record$fitted <- "other"
  expect_error(x@residual_cov <- record, "residual_cov")
})

test_that("objects saved by 0.30.0 have no record, and still print, tidy and bootstrap", {
  old <- rcx_old()
  for (x in old[c("parallel", "joint")]) {
    expect_false(S7::prop_exists(x, "residual_cov"))
    expect_null(.residual_cov_of(x))
    expect_no_error(utils::capture.output(print(x)))
    expect_false(anyNA(generics::tidy(x, type = "effects")$std_error))
    expect_no_error(bootstrap_mediation(function(theta) theta[["a1"]] * theta[["b1"]], method = "parametric",
                                        mediation_data = x, n_boot = 20, seed = 1))
    # a changed property is validated as before
    expect_no_error(x@vcov <- 2 * x@vcov)
  }
})
