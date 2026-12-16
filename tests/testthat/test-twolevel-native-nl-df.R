# #671: a nonlinear equality in a native two-level fit removes a free parameter from the model df, the parameter
# count, the logLik df attribute and AIC/BIC, exactly as a linear equality does. The fitter counted only the linear
# rows (`.sem_eq_rank(cons$eq)`), so `a_w * b_w == a_b * b_b` left df and npar at their free-model values.
# Oracle: the same two-level model with the linear equality `a_w == a_b`, whose df and npar are 1 and 14 by the plain
# count (15 free parameters, one restriction, df 0 -> 1).

# nolint start: object_usage_linter. tl_data_balanced() and tl_lavaan_model are in helper-twolevel-likelihood.R.
tnd_data <- function() tl_data_balanced()
tnd_fit <- function(extra = NULL) {
  model <- paste0(tl_lavaan_model, if (!is.null(extra)) paste0("\n  ", extra, "\n"))
  fit_sem(model, tnd_data(), cluster = "cluster")
}
# nolint end

test_that("a nonlinear equality across the levels removes one parameter from df, npar, logLik, AIC and BIC (#671)", {
  free <- tnd_fit()
  lin <- tnd_fit("a_w == a_b")
  nl <- tnd_fit("a_w * b_w == a_b * b_b")
  expect_identical(c(glance(free)$df, glance(free)$npar), c(0L, 15L))
  # the linear equality is the oracle: one restriction, df 1, 14 free parameters
  expect_identical(c(glance(lin)$df, glance(lin)$npar), c(1L, 14L))
  expect_identical(c(glance(nl)$df, glance(nl)$npar), c(1L, 14L))
  expect_equal(attr(logLik(nl), "df"), 14)
  n <- nobs(nl)
  expect_equal(AIC(nl), -2 * as.numeric(logLik(nl)) + 2 * 14, tolerance = 1e-10)
  expect_equal(BIC(nl), -2 * as.numeric(logLik(nl)) + log(n) * 14, tolerance = 1e-10)
})
