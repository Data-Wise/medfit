# Standard errors of INTref, the NDE and the total effect when an object no longer holds the covariate means: NA with a
# warning, never the standard error at another mean.

missing_mean_fit <- function(b3 = 0.3, offset = FALSE) {
  set.seed(821)
  n <- 250
  d <- data.frame(X = rep(0:1, length.out = n), C = rnorm(n, 3), o = rnorm(n, 2))
  d$M <- 0.5 + 0.5 * d$X + 0.4 * d$C + offset * d$o + rnorm(n)
  d$Y <- 0.3 * d$X + 0.4 * d$M + b3 * d$X * d$M + 0.2 * d$C + rnorm(n)
  fm <- if (offset) lm(M ~ X + C + offset(o), d) else lm(M ~ X + C, d)
  list(x = extract_mediation(fm, model_y = lm(Y ~ X * M + C, d), treatment = "X", mediator = "M"), d = d)
}
mean_terms <- c("int_ref", "nde", "te")
other_terms <- c("cde", "int_med", "pie", "nie")

expect_mean_missing <- function(x, full) {
  testthat::expect_warning(se <- .effect_se(x, mean_terms), class = "medfit_warning_reference_mean_missing")
  testthat::expect_true(all(is.na(se)))
  # The other effects do not need the mean: same numbers, no warning
  testthat::expect_no_warning(rest <- .effect_se(x, other_terms))
  testthat::expect_identical(rest, .effect_se(full, other_terms))
}

test_that("removed or replaced data give NA and a warning", {
  f <- missing_mean_fit()
  x <- f$x
  expect_no_warning(se <- .effect_se(x, mean_terms))
  expect_true(all(is.finite(se)))

  y <- x
  y@data <- NULL
  expect_mean_missing(y, x)
  y@data <- transform(f$d, C = C + 5)
  expect_mean_missing(y, x)
  y@data <- f$d["Y"]
  expect_mean_missing(y, x)

  # The same rows without the attributes give the same means
  y@data <- f$d
  expect_no_warning(rebuilt <- .effect_se(y, mean_terms))
  expect_equal(rebuilt, se, tolerance = 1e-12)
})

test_that("a zero product coefficient does not hide missing means", {
  f <- missing_mean_fit()
  y <- f$x
  y@data <- NULL
  y@estimates[["theta3"]] <- 0
  S7::props(y) <- list(interaction = 0, int_ref = 0, int_med = 0, nde = y@cde, nie = y@pie,
                       total_effect = y@cde + y@pie)
  expect_warning(se <- .effect_se(y, "nde"), class = "medfit_warning_reference_mean_missing")
  expect_true(is.na(se))
})

test_that("a lost offset gives NA, and the equation record still supplies it", {
  f <- missing_mean_fit(offset = TRUE)
  y <- f$x
  y@data <- f$d
  expect_mean_missing(y, f$x)

  d <- f$d
  fm <- lm(M ~ X + offset(o), d)
  x <- extract_mediation(fm, model_y = lm(Y ~ X * M, d), treatment = "X", mediator = "M")
  y <- x
  y@data <- NULL
  expect_no_warning(se <- .effect_se(y, mean_terms))
  expect_equal(se, .effect_se(x, mean_terms), tolerance = 1e-12)
})

test_that("no covariates: the data are not needed", {
  d <- missing_mean_fit()$d
  x <- extract_mediation(lm(M ~ X, d), model_y = lm(Y ~ X * M, d), treatment = "X", mediator = "M", m_star = 2)
  y <- x
  y@data <- NULL
  expect_no_warning(se <- .effect_se(y, mean_terms))
  expect_identical(se, .effect_se(x, mean_terms))
})

test_that("tidy() and confint() show NA, with one warning", {
  y <- missing_mean_fit()$x
  y@data <- NULL
  expect_warning(td <- tidy(y, type = "effects"), class = "medfit_warning_reference_mean_missing")
  expect_true(all(is.na(td$std_error[td$term %in% c("nde", "int_ref", "te")])))
  expect_true(all(is.finite(td$std_error[td$term == "nie"])))
  expect_warning(ci <- suppressMessages(confint(y, parm = "effects")), class = "medfit_warning_reference_mean_missing")
  expect_true(all(is.na(ci["nde", ])))
  expect_true(all(is.finite(ci["nie", ])))
})

test_that("extreme scales and reference levels do not give a false NA", {
  d <- missing_mean_fit()$d
  for (k in c(1e-9, 1, 1e9)) {
    e <- transform(d, M = k * M, Y = Y / k)
    x <- extract_mediation(lm(M ~ X + C, e), model_y = lm(Y ~ X * M + C, e), treatment = "X", mediator = "M",
                           m_star = 1e4 * k)
    expect_no_warning(se <- .effect_se(x, mean_terms))
    expect_true(all(is.finite(se)), info = as.character(k))
  }
})

test_that("other data are found for an outcome in very small units", {
  d <- missing_mean_fit()$d
  x <- extract_mediation(lm(M ~ X + C, d), model_y = lm(I(1e-13 * Y) ~ X * M + C, d), treatment = "X", mediator = "M")
  y <- x
  y@data <- transform(d, C = C + 5)
  expect_mean_missing(y, x)
})

test_that("covariates without an intercept: NA with a warning, in confint() and in the full tidy() table", {
  d <- missing_mean_fit()$d
  x <- extract_mediation(lm(M ~ 0 + X + C, d), model_y = lm(Y ~ X * M + C, d), treatment = "X", mediator = "M")
  y <- x
  y@data <- NULL
  expect_mean_missing(y, x)
  expect_warning(ci <- suppressMessages(confint(y, parm = "effects")), class = "medfit_warning_reference_mean_missing")
  expect_true(all(is.na(ci["nde", ])))
  expect_true(all(is.finite(ci["nie", ])))
  expect_warning(td <- tidy(y, type = "all"), class = "medfit_warning_reference_mean_missing")
  expect_true(all(is.finite(td$std_error[td$term %in% c("cde", "nie", "pie", "int_med")])))
  expect_true(all(is.na(td$std_error[td$term %in% c("nde", "te", "int_ref")])))
})
