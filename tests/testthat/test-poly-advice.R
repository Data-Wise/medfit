# The messages for a raw day number and its square name poly(day, 2) for a covariate used only as day + I(day^2). There
# it must be the same model, with right standard errors, and without the warning.
poly_advice_data <- function(start) {
  set.seed(1)
  n <- 300
  d <- data.frame(shift = sample(-2:2, n, TRUE), x = rbinom(n, 1, 0.5))
  d$day <- start + d$shift
  d$m <- d$x + d$shift + 0.3 * d$shift^2 + rnorm(n)
  d$y <- d$x + 0.5 * d$m + 0.4 * d$x * d$m + d$shift + rnorm(n)
  d
}
poly_advice_fit <- function(terms, d, se_type = "model", weights = NULL) {
  fit_mediation(reformulate(c("x * m", terms), "y"), reformulate(c("x", terms), "m"),
                data = d, treatment = "x", mediator = "m", se_type = se_type, weights = weights)
}

test_that("poly(day, 2) gives the effects and standard errors of the centered fit, without a warning", {
  d <- poly_advice_data(20002)
  effects <- c("int_ref", "nde", "te")
  for (se_type in c("model", "sandwich")) {
    raw <- suppressWarnings(poly_advice_fit(c("day", "I(day^2)"), d, se_type))
    expect_warning(.effect_se(raw, effects), "poly(day, 2)", fixed = TRUE, class = "medfit_warning_vcov_inaccurate")
    centered <- expect_no_warning(poly_advice_fit(c("shift", "I(shift^2)"), d, se_type))
    poly_fit <- expect_no_warning(poly_advice_fit("poly(day, 2)", d, se_type))
    expect_equal(c(nde(poly_fit), te(poly_fit)), c(nde(centered), te(centered)), tolerance = 1e-8,
                 ignore_attr = TRUE)
    se <- expect_no_warning(.effect_se(poly_fit, effects))
    expect_true(all(is.finite(se) & se > 0))
    expect_equal(se, .effect_se(centered, effects), tolerance = 1e-8)
  }
})

test_that("a square that the mediator model drops is refused, and poly(day, 2) repairs it", {
  d <- poly_advice_data(2e7)
  expect_error(poly_advice_fit(c("day", "I(day^2)"), d), "poly(day, 2) also works", fixed = TRUE)
  centered <- poly_advice_fit(c("shift", "I(shift^2)"), d)
  expect_equal(as.numeric(te(poly_advice_fit("poly(day, 2)", d))), as.numeric(te(centered)), tolerance = 1e-8)
})

# poly() centers without the weights, so the weighted means of its columns are not 0 and the effects must use them.
test_that("poly(day, 2) agrees with the centered fit when the fit has weights", {
  d <- poly_advice_data(20002)
  w <- ifelse(d$shift > 0, 3, 0.5)
  centered <- poly_advice_fit(c("shift", "I(shift^2)"), d, "sandwich", w)
  poly_fit <- poly_advice_fit("poly(day, 2)", d, "sandwich", w)
  expect_gt(abs(nde(centered) - nde(poly_advice_fit(c("shift", "I(shift^2)"), d, "sandwich"))), 0.01)
  expect_equal(as.numeric(nde(poly_fit)), as.numeric(nde(centered)), tolerance = 1e-8)
  expect_equal(.effect_se(poly_fit, c("nde", "te")), .effect_se(centered, c("nde", "te")), tolerance = 1e-8)
})
