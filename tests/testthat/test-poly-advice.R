# The messages for a raw day number and its square advise poly(x, 2) in place of x + I(x^2). It must be the same model,
# with right standard errors, and without the warning.
test_that("poly(day, 2) gives the effects and standard errors of the centered fit, without a warning", {
  set.seed(1)
  n <- 300
  d <- data.frame(shift = sample(-2:2, n, TRUE), x = rbinom(n, 1, 0.5))
  d$day <- 20002 + d$shift
  d$m <- d$x + d$shift + 0.3 * d$shift^2 + rnorm(n)
  d$y <- d$x + 0.5 * d$m + 0.4 * d$x * d$m + d$shift + rnorm(n)
  fit <- function(terms, se_type) {
    suppressWarnings(fit_mediation(reformulate(c("x * m", terms), "y"), reformulate(c("x", terms), "m"),
                                   data = d, treatment = "x", mediator = "m", se_type = se_type))
  }
  effects <- c("int_ref", "nde", "te")
  for (se_type in c("model", "sandwich")) {
    raw <- fit(c("day", "I(day^2)"), se_type)
    expect_warning(.effect_se(raw, effects), "poly(x, 2)", fixed = TRUE, class = "medfit_warning_vcov_inaccurate")
    centered <- fit(c("shift", "I(shift^2)"), se_type)
    poly_fit <- fit("poly(day, 2)", se_type)
    expect_equal(c(nde(poly_fit), te(poly_fit)), c(nde(centered), te(centered)), tolerance = 1e-8,
                 ignore_attr = TRUE)
    expect_equal(expect_no_warning(.effect_se(poly_fit, effects)), .effect_se(centered, effects), tolerance = 1e-8)
  }
})
