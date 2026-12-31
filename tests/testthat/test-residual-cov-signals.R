# What extract_mediation() says about residual covariances of parallel mediators that were not stated: at most one note
# (estimated) and one warning (set to 0). Every value a message advises is run.

# nolint start: infix_spaces_linter. The formulas under test are written with ~~, which lintr reads as two operators.

rcxs <- function(...) rcx_signals(rcx(...))

# The advised `residual_cov` runs without a signal; returns the object
rcxs_run <- function(value, ...) {
  got <- rcxs(..., residual_cov = value)
  expect_identical(got$count, 0L)
  got$value
}

rcxs_mixed <- function(d, ...) {
  d$M3 <- as.integer(d$M3 > median(d$M3))
  meds <- list(lm(M1 ~ X + C, d), lm(M2 ~ X + C, d), glm(M3 ~ X + C, binomial(), d))
  extract_mediation(meds[[1L]], model_y = lm(Y ~ X + M1 + M2 + M3 + C, d), treatment = "X",
                    mediator = c("M1", "M2", "M3"), mediator_models = meds[-1L], ...)
}

test_that("two mediators: one note with the correlation and the two values that can be stated", {
  d <- rcx_data()
  got <- rcxs(d)
  r <- got$value@residual_cov$pairs$correlation
  expect_identical(got$count, 1L)
  expect_match(got$notes, sprintf(
    "Residual covariance of M1 and M2 not stated: estimated (residual correlation %.2f).", r
  ), fixed = TRUE)
  expect_match(got$notes, "SEM text (lavaan, fit_sem()) that omits it assumes 0.", fixed = TRUE)
  expect_match(got$notes, "residual_cov = M1 ~~ M2 (estimate) or M1 ~~ 0*M2 (zero).", fixed = TRUE)
  expect_no_match(got$notes, "fitted separately")
  advised <- rcx_advised(got$notes)
  expect_length(advised, 2L)
  expect_identical(rcxs_run(advised[[1L]], d)@vcov, got$value@vcov)
  expect_identical(rcxs_run(advised[[2L]], d)@vcov["a1", "a2"], 0)
})

test_that("three mediators: the number of pairs, the largest correlation with its sign and pair, both complete lists", {
  d <- rcx_data()
  d$M3 <- d$M3 - 2.5 * (d$M1 - 0.2 * d$X - 0.3 * d$C)
  got <- rcxs(d, list("C", "C", "C"))
  pairs <- got$value@residual_cov$pairs
  i <- which.max(abs(pairs$correlation))
  expect_lt(pairs$correlation[i], 0)
  expect_identical(got$count, 1L)
  expect_match(got$notes, sprintf(
    paste("Residual covariances of 3 pairs of mediators not stated: estimated (largest residual correlation in",
          "absolute value %.2f, %s and %s)."), pairs$correlation[i], pairs$m1[i], pairs$m2[i]
  ), fixed = TRUE)
  expect_match(got$notes, "list(M1 ~~ M2, M1 ~~ M3, M2 ~~ M3) (estimate) or list(M1 ~~ 0*M2, ", fixed = TRUE)
  advised <- rcx_advised(got$notes)
  expect_length(advised, 2L)
  expect_identical(rcxs_run(advised[[1L]], d, list("C", "C", "C"))@vcov, got$value@vcov)
  zero <- rcxs_run(advised[[2L]], d, list("C", "C", "C"))
  expect_identical(zero@residual_cov$pairs$status, rep("zero", 3L))
})

test_that("pairs stated as estimated: only the others are named, and only the complete estimated list is offered", {
  d <- rcx_data()
  got <- rcxs(d, list("C", "C", "C"), residual_cov = M1 ~~ M2)
  expect_identical(got$count, 1L)
  expect_match(got$notes, "of 2 pairs of mediators (M1 and M3, M2 and M3) not stated", fixed = TRUE)
  expect_no_match(got$notes, "0\\*")
  advised <- rcx_advised(got$notes)
  expect_length(advised, 1L)
  expect_identical(rcxs_run(advised[[1L]], d, list("C", "C", "C"))@vcov, got$value@vcov)

  one <- rcxs(d, list("C", "C", "C"), residual_cov = list(M1 ~~ M2 + M3))
  expect_match(one$notes, "Residual covariance of M2 and M3 not stated: estimated", fixed = TRUE)
})

test_that("a fully stated call says nothing", {
  d <- rcx_data()
  expect_identical(rcxs(d, residual_cov = M1 ~~ M2)$count, 0L)
  expect_identical(rcxs(d, residual_cov = M1 ~~ 0*M2)$count, 0L)
  expect_identical(rcxs(d, vcov_fun = function(m) stats::vcov(m), residual_cov = M1 ~~ 0*M2)$count, 0L)
})

test_that("different covariates: the correlation used is shown, and fit_sem() is named where it can fit the models", {
  d <- rcx_data(30, seed = 2)
  covariates <- list(c("C", "A"), "B")
  got <- rcxs(d, covariates, outcome = c("C", "A", "B"))
  pairs <- got$value@residual_cov$pairs
  expect_false(got$value@residual_cov$same_design)
  expect_false(sprintf("%.2f", pairs$correlation) == sprintf("%.2f", pairs$sample_correlation))
  expect_match(got$notes, sprintf("residual correlation %.2f)", pairs$correlation), fixed = TRUE)
  expect_match(got$notes, paste("Each equation was fitted separately; fit_sem() fits them together and can give",
                                "other estimates."), fixed = TRUE)
  fit <- fit_sem("M1 ~ X + C + A\nM2 ~ X + B\nY ~ X + M1 + M2 + C + A + B\nM1 ~~ M2", data = d, fixed_x = TRUE,
                 meanstructure = TRUE)
  expect_s3_class(extract_mediation(fit, treatment = "X", mediator = c("M1", "M2")),
                  "medfit::ParallelMediationData")

  # a logistic outcome model: fit_sem() cannot fit it, so it is not named
  d$Yb <- as.integer(d$Y > median(d$Y))
  binary <- rcx_signals(extract_mediation(
    lm(M1 ~ X + C, d), model_y = glm(Yb ~ X + M1 + M2 + C + A, binomial(), d), treatment = "X",
    mediator = c("M1", "M2"), mediator_models = list(lm(M2 ~ X + A, d))
  ))
  expect_false(binary$value@residual_cov$same_design)
  expect_length(binary$notes, 1L)
  expect_no_match(binary$notes, "fit_sem() fits", fixed = TRUE)
})

test_that("a mixed default: the note offers nothing, and the warning says that only all-zero can be stated", {
  d <- rcx_data()
  got <- rcx_signals(rcxs_mixed(d))
  expect_identical(got$value@residual_cov$pairs$status, c("estimated", "not_computed", "not_computed"))
  expect_identical(got$count, 2L)
  expect_match(got$notes, "Residual covariance of M1 and M2 not stated: estimated", fixed = TRUE)
  expect_no_match(got$notes, "residual_cov")
  expect_match(got$warnings, paste("Residual covariances of 2 pairs of mediators (M1 and M3, M2 and M3) not stated",
                                   "and not computed: set to 0, because the model for 'M3' is not an ordinary linear",
                                   "regression."), fixed = TRUE)
  expect_match(got$warnings, "The only statement that covers every pair of these fits sets all covariances to 0",
               fixed = TRUE)
  expect_match(got$warnings, "changes the result", fixed = TRUE)
  advised <- rcx_advised(got$warnings)
  expect_length(advised, 1L)
  zero <- rcx_signals(rcxs_mixed(d, residual_cov = advised[[1L]]))
  expect_identical(zero$count, 0L)
  expect_identical(zero$value@vcov["a1", "a2"], 0)
  expect_false(isTRUE(all.equal(zero$value@vcov, got$value@vcov)))
  # the list that is not offered would not run
  expect_error(rcxs_mixed(d, residual_cov = list(M1 ~~ M2, M1 ~~ M3, M2 ~~ M3)),
               class = "medfit_error_residual_cov_not_computed")
  # a stated estimate beside the default still warns, once
  stated <- rcx_signals(rcxs_mixed(d, residual_cov = M1 ~~ M2))
  expect_identical(c(length(stated$notes), length(stated$warnings)), c(0L, 1L))
})

test_that("nothing computable: one warning with the reason, and the zero it advises gives the same result", {
  d <- rcx_data()
  user <- function(m) stats::vcov(m)
  got <- rcxs(d, vcov_fun = user)
  expect_identical(got$count, 1L)
  expect_match(got$warnings, paste("Residual covariance of M1 and M2 not stated and not computed: set to 0, because",
                                   "the standard errors come from a covariance function other than vcov()"),
               fixed = TRUE)
  expect_match(got$warnings, "Standard errors of the total indirect effect, the total effect and contrasts",
               fixed = TRUE)
  expect_match(got$warnings, "To state it: residual_cov = M1 ~~ 0*M2.", fixed = TRUE)
  expect_identical(rcxs_run(rcx_advised(got$warnings)[[1L]], d, vcov_fun = user)@vcov, got$value@vcov)

  three <- rcxs(d, list("C", "C", "C"), vcov_fun = user)
  expect_identical(three$count, 1L)
  expect_match(three$warnings, "To state them: residual_cov = list(M1 ~~ 0*M2, ", fixed = TRUE)
  expect_identical(rcxs_run(rcx_advised(three$warnings)[[1L]], d, list("C", "C", "C"), vcov_fun = user)@vcov,
                   three$value@vcov)
})

test_that("an exact fit has no correlation to show", {
  d <- rcx_data()
  d$M1 <- 2 * d$X + d$C
  got <- rcxs(d)
  expect_identical(got$value@residual_cov$pairs$correlation, NA_real_)
  expect_match(got$notes, "estimated (no correlation: a residual variance is 0)", fixed = TRUE)
  d$M2 <- d$X - d$C
  d$M3 <- d$X + 3 * d$C
  expect_match(rcxs(d, list("C", "C", "C"))$notes, "estimated (no correlation: a residual variance is 0)",
               fixed = TRUE)
})

test_that("a user's covariance function extracts twice and signals once", {
  set.seed(11)
  n <- 150
  X <- rep(0:1, n / 2)
  c0 <- sample(-2:2, n, TRUE)
  e <- rnorm(n)
  d <- data.frame(X, M1 = 0.4 * X + e, M2 = 0.4 * X + e + 1e-6 * rnorm(n), day = 1e5 + c0)
  d$day2 <- d$day^2
  d$Y <- 0.2 * X + d$M1 - d$M2 + 0.1 * c0 + rnorm(n)
  got <- rcx_signals(extract_mediation(
    glm(M1 ~ X, data = d), model_y = glm(Y ~ X + M1 + M2 + day + day2, data = d), treatment = "X",
    mediator = c("M1", "M2"), mediator_models = list(glm(M2 ~ X, data = d)), vcov_fun = function(m) stats::vcov(m)
  ))
  expect_false(is.null(attr(got$value@vcov, "medfit_own_vcov")))
  expect_identical(got$count, 1L)
})

test_that("a product model: every pair is estimated, and only the estimated form is offered", {
  d <- rcx_data()
  joint <- function(k, ...) {
    mediators <- paste0("M", seq_len(k))
    meds <- lapply(mediators, function(m) lm(reformulate(c("X", "C"), m), data = d))
    y <- lm(reformulate(c("X * M1", mediators[-1L], "C"), "Y"), data = d)
    rcx_signals(extract_mediation(meds[[1L]], model_y = y, treatment = "X", mediator = mediators,
                                  mediator_models = meds[-1L], ...))
  }
  for (k in 2:3) {
    got <- joint(k)
    expect_s3_class(got$value, "medfit::JointMediationData")
    expect_identical(got$count, 1L)
    expect_match(got$notes, "not stated: estimated", fixed = TRUE)
    expect_no_match(got$notes, "0\\*")
    advised <- rcx_advised(got$notes)
    expect_length(advised, 1L)
    again <- joint(k, residual_cov = advised[[1L]])
    expect_identical(again$count, 0L)
    expect_identical(again$value@vcov, got$value@vcov)
  }
})

test_that("a chain and a single mediator say nothing", {
  d <- rcx_data()
  expect_identical(rcx_signals(extract_mediation(
    lm(M1 ~ X, d), model_y = lm(Y ~ X + M1 + M2, d), treatment = "X", mediator = c("M1", "M2"),
    mediator_models = list(lm(M2 ~ X + M1, d))
  ))$count, 0L)
  expect_identical(rcx_signals(extract_mediation(
    lm(M1 ~ X, d), model_y = lm(Y ~ X + M1, d), treatment = "X", mediator = "M1"
  ))$count, 0L)
})


test_that("the warning names the bootstrap that needs no covariance, and that bootstrap runs", {
  d <- rcx_data()
  got <- rcx_signals(fit_mediation(Y ~ X + M1 + M2 + C, list(M1 ~ X + C, M2 ~ X + C), d, "X", c("M1", "M2"),
                                   se_type = "sandwich"))
  expect_match(got$warnings, 'bootstrap_mediation(method = "nonparametric")', fixed = TRUE)
  refit <- function(z) {
    nie(fit_mediation(Y ~ X + M1 + M2 + C, list(M1 ~ X + C, M2 ~ X + C), z, "X", c("M1", "M2"),
                      residual_cov = M1 ~~ M2))
  }
  boot <- bootstrap_mediation(refit, method = "nonparametric", data = d, n_boot = 20, seed = 1)
  expect_equal(boot@estimate, nie(got$value), ignore_attr = TRUE)
  expect_true(boot@ci_lower < boot@ci_upper)
})

test_that("names on the mediators do not reach the record", {
  d <- rcx_data()
  run <- function(m) {
    extract_mediation(lm(M1 ~ X, d), model_y = lm(Y ~ X + M1 + M2, d), treatment = "X", mediator = m,
                      mediator_models = list(b = lm(M2 ~ X, d)), residual_cov = M1 ~~ M2)
  }
  expect_identical(run(c(a = "M1", b = "M2"))@residual_cov, run(c("M1", "M2"))@residual_cov)
  fit <- function(m, f) fit_mediation(Y ~ X + M1 + M2, f, d, "X", m, residual_cov = M1 ~~ M2)
  expect_identical(fit(c(a = "M1", b = "M2"), list(p = M1 ~ X, q = M2 ~ X))@residual_cov,
                   fit(c("M1", "M2"), list(M1 ~ X, M2 ~ X))@residual_cov)
})
# nolint end
