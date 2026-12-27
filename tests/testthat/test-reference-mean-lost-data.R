# Standard errors of a treatment-by-mediator result whose `@data`, which holds the covariate means, was removed or
# replaced: NA with a warning, never a wrong number (#820).

mrm_data <- function(n = 250) {
  set.seed(820)
  d <- data.frame(X = rbinom(n, 1, 0.5), C = rnorm(n, 2), o = rnorm(n, 1), w = runif(n, 0.5, 2),
                  G = factor(sample(letters[1:3], n, TRUE)))
  d$M <- 0.5 + 0.5 * d$X + 0.3 * d$C + rnorm(n)
  d$Y <- 0.2 + 0.4 * d$M + 0.3 * d$X + 0.5 * d$X * d$M + 0.2 * d$C + rnorm(n)
  d$Yb <- rbinom(n, 1, stats::plogis(d$Y - 2))
  d$XM <- d$X * d$M
  d
}

mrm_lm <- function(fm, d, ...) {
  extract_mediation(fm, model_y = stats::lm(Y ~ X * M + C, d), treatment = "X", mediator = "M", ...)
}

mrm_se <- function(x) {
  t <- as.data.frame(tidy(x, type = "all"))
  t <- t[t$term %in% c("cde", "int_ref", "int_med", "pie", "nie", "nde", "te"), ]
  stats::setNames(t$std_error, t$term)
}

mrm_missing <- "medfit_warning_reference_mean_missing"

test_that("standard errors that need lost covariate means are NA with one warning", {
  d <- mrm_data()
  x <- mrm_lm(stats::lm(M ~ X + C, d), d)
  full <- mrm_se(x)
  need <- c("int_ref", "nde", "te")
  expect_no_warning(mrm_se(x))
  gone <- x
  gone@data <- NULL
  expect_warning(se <- mrm_se(gone), class = mrm_missing)
  expect_true(all(is.na(se[need])))
  expect_identical(se[setdiff(names(se), need)], full[setdiff(names(full), need)])
  expect_warning(ci <- suppressMessages(confint(gone, parm = "effects")), class = mrm_missing)
  expect_true(all(is.na(ci[c("nde", "total"), ])))
  expect_identical(ci["nie", ], suppressMessages(confint(x, parm = "effects"))["nie", ])
  # Effects that do not need the means give no warning.
  expect_no_warning(medfit:::.effect_se(gone, c("nie", "pie", "cde", "int_med")))
  # Estimates are untouched.
  expect_identical(tidy(gone, type = "paths"), tidy(x, type = "paths"))
  expect_identical(as.numeric(nde(gone)), as.numeric(nde(x)))
})

test_that("a replaced @data gives NA only when the means do not reproduce the effects", {
  d <- mrm_data()
  x <- mrm_lm(stats::lm(M ~ X + C, d), d)
  same <- x
  same@data <- d
  expect_no_warning(se <- mrm_se(same))
  expect_identical(se, mrm_se(x))
  other <- x
  other@data <- d[1:100, ]
  expect_warning(se <- mrm_se(other), class = mrm_missing)
  expect_true(is.na(se[["nde"]]))
  unusable <- x
  unusable@data <- d["X"]
  expect_warning(se <- mrm_se(unusable), class = mrm_missing)
  expect_identical(se[["nie"]], mrm_se(x)[["nie"]])
  # Without covariates, @data only holds the offset.
  plain <- mrm_lm(stats::lm(M ~ X, d), d)
  bare <- plain
  bare@data <- NULL
  expect_no_warning(se <- mrm_se(bare))
  expect_identical(se, mrm_se(plain))
  off <- mrm_lm(stats::lm(M ~ X + offset(0.5 * o), d), d)
  se_off <- mrm_se(off)
  off@data <- NULL
  # The equation record holds the offset, so nothing is lost.
  expect_no_warning(se <- mrm_se(off))
  expect_equal(se, se_off, tolerance = 1e-14)
  off@data <- d
  expect_warning(mrm_se(off), class = mrm_missing)
})

test_that("the check follows the scale of theta3, of the means and of m_star", {
  d <- mrm_data()
  # A tiny theta3 next to a large direct effect: the means of other data must still be refused.
  d$Y <- 1e3 * d$X + d$M + 1e-6 * d$X * d$M + 1e-7 * d$o
  x <- mrm_lm(stats::lm(M ~ X + C, d), d)
  expect_type(mediator_reference_mean(x), "list")
  shifted <- d
  shifted$C <- d$C + 10
  y <- x
  y@data <- mrm_lm(stats::lm(M ~ X + C, shifted), shifted)@data
  expect_null(mediator_reference_mean(y))
  expect_warning(mrm_se(y), class = mrm_missing)

  d <- mrm_data()
  fm <- stats::lm(M ~ X + C, d)
  expect_type(mediator_reference_mean(mrm_lm(fm, d, m_star = 1e8)), "list")

  # Covariate means near 1e6 that differ only by rounding are the same means.
  d$C <- d$C + 1e6
  x <- mrm_lm(stats::lm(M ~ X + C, d), d)
  dat <- x@data
  attr(dat, "medfit_covariate_means") <- attr(dat, "medfit_covariate_means") * (1 + 1e-12)
  x@data <- dat
  expect_no_warning(mrm_se(x))
})

test_that("regmedint results store the standard errors of the effects and need no means", {
  skip_if_not_installed("regmedint")
  d <- mrm_data()
  x <- fit_mediation(formula_y = Y ~ X * M + C, formula_m = M ~ X + C, data = d, treatment = "X", mediator = "M",
                     engine = "regmedint")
  gone <- x
  gone@data <- NULL
  expect_no_warning(se <- mrm_se(gone))
  expect_identical(se, mrm_se(x))
})

test_that("an object made by hand without covariates keeps its standard errors, with rounded inputs too", {
  nm <- c("a", "b", "c_prime", "theta3", "b0")
  x <- InteractionMediationData(
    a_path = 0.5, b_path = 0.3, c_prime = 0.1, interaction = 0.2, cde = 0.1, int_ref = 0.04, int_med = 0.1, pie = 0.15,
    nde = 0.14, nie = 0.25, total_effect = 0.39, m_star = 0,
    estimates = stats::setNames(c(0.5, 0.3, 0.1, 0.2, 0.2013), nm), vcov = diag(0.01, 5, names = TRUE),
    treatment = "X", mediator = "M", outcome = "Y", mediator_predictors = "X", outcome_predictors = c("X", "M", "X:M"),
    n_obs = 200L, converged = TRUE, source_package = "medfit"
  )
  vc <- x@vcov
  dimnames(vc) <- list(nm, nm)
  x@vcov <- vc
  expect_no_warning(se <- mrm_se(x))
  # INTref is the product of two independent estimates here
  expect_equal(se[["int_ref"]], 0.1 * sqrt(0.2013^2 + 0.2^2), tolerance = 1e-12)
})
