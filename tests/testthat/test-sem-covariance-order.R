# `X ~~ C` and `C ~~ X` are one parameter. `anova()` used to compare the rows as written, so it refused a nested pair
# when the two models wrote a covariance in the other order, or listed the predictors in another order (the implicit
# covariance row follows it). Oracle: the same pair written in one order.

ro_data <- function() {
  withr::local_seed(1)
  n <- 300
  x <- rnorm(n)
  c1 <- 0.4 * x + rnorm(n)
  m <- 0.5 * x + 0.3 * c1 + rnorm(n)
  data.frame(X = x, C = c1, M = m, Y = 0.4 * m + 0.2 * x + rnorm(n))
}
ro_fit <- function(..., first = "M ~ a*X + C", data = ro_data(), means = NULL) {
  suppressMessages(fit_sem(paste(c(first, "Y ~ b*M + cp*X", ...), collapse = "\n"), data, fixed_x = FALSE,
                           meanstructure = means))
}
expect_same_test <- function(restricted, reference, full) {
  # the same argument name in both calls: the table names its rows after the arguments
  test <- function(small) suppressWarnings(anova(small, full))
  got <- test(restricted)
  want <- test(reference)
  testthat::expect_equal(as.data.frame(got), as.data.frame(want), tolerance = 1e-6)
  testthat::expect_identical(attr(got, "p_valid"), attr(want, "p_valid"))
}

test_that("a covariance written in the other order is the same parameter", {
  full <- ro_fit("X ~~ C")
  expect_same_test(ro_fit("C ~~ X", "a == 0"), ro_fit("X ~~ C", "a == 0"), full)
  expect_same_test(ro_fit("C ~~ 0*X"), ro_fit("X ~~ 0*C"), full)
  resid <- ro_fit("M ~~ Y", "b == 0")
  expect_same_test(ro_fit("Y ~~ M", "a == 0", "b == 0"), ro_fit("M ~~ Y", "a == 0", "b == 0"), resid)
})

test_that("the order of the predictors does not matter", {
  full <- ro_fit()
  expect_same_test(ro_fit("a == 0", first = "M ~ C + a*X"), ro_fit("a == 0"), full)
})

test_that("ties, labels, fixed values and bounds are matched across the two orders", {
  # a constraint of the full model on a covariance label
  full <- ro_fit("X ~~ s*C", "s == 0.3")
  expect_same_test(ro_fit("C ~~ s*X", "s == 0.3", "a == 0"), ro_fit("X ~~ s*C", "s == 0.3", "a == 0"), full)
  expect_error(anova(ro_fit("C ~~ s*X", "s == 0.2", "a == 0"), full), "does not keep")
  # fixed values
  fixed <- ro_fit("X ~~ 0.3*C")
  expect_same_test(ro_fit("C ~~ 0.3*X", "a == 0"), ro_fit("X ~~ 0.3*C", "a == 0"), fixed)
  expect_error(anova(ro_fit("C ~~ 0.2*X", "a == 0"), fixed), "the fixed value of X ~~ C", fixed = TRUE)
  # a bound of the full model
  bound <- ro_fit("X ~~ lower(0)*C")
  expect_same_test(ro_fit("C ~~ lower(0)*X", "a == 0"), ro_fit("X ~~ lower(0)*C", "a == 0"), bound)
  expect_error(anova(ro_fit("C ~~ X", "a == 0"), bound), "the bound on X ~~ C", fixed = TRUE)
})

test_that("a regression is not matched to its reverse, and a refusal names the row as written", {
  forward <- ro_fit()
  reverse <- suppressMessages(fit_sem("X ~ a*M\nM ~ C\nY ~ b*M + cp*X", ro_data(), fixed_x = FALSE))
  expect_error(anova(reverse, forward), "nested")
  expect_error(anova(ro_fit("Y ~~ C", "a == 0", "cp == 0"), forward), "(Y ~~ C)", fixed = TRUE)
})

test_that("the row key orders covariances only, the same way in every locale", {
  key <- .sem_row_key(c("X", "C", "b", "Y", "Y"), c("~~", "~~", "~~", "~", "~1"), c("C", "X", "A", "A", ""))
  expect_identical(key, c("C ~~ X", "C ~~ X", "A ~~ b", "Y ~ A", "Y ~1 "))
})

test_that("two-level fits match a covariance in either order at each level", {
  withr::local_seed(3)
  g <- rep(1:60, each = 8)
  u <- matrix(rnorm(180), 60)[g, ]
  x <- u[, 1] + rnorm(480)
  c1 <- 0.4 * x + u[, 2] + rnorm(480)
  y <- 0.4 * x + 0.3 * c1 + u[, 3] + rnorm(480)
  d <- data.frame(g = g, X = x, C = c1, Y = y)
  fit <- function(w, b, ...) {
    model <- paste(c("level: 1", "Y ~ a*X + C", w, "level: 2", "Y ~ a2*X + C", b, ...), collapse = "\n")
    suppressMessages(fit_sem(model, d, cluster = "g"))
  }
  full <- fit("X ~~ C", "X ~~ C")
  expect_same_test(fit("C ~~ X", "C ~~ X", "a == 0"), fit("X ~~ C", "X ~~ C", "a == 0"), full)
  expect_same_test(fit("X ~~ C", "C ~~ 0*X"), fit("X ~~ C", "X ~~ 0*C"), full)
})

test_that("a tie written as a shared label is judged like the same tie written as an equality", {
  # `s < cp` is active in both fits, and the null moves `s`: the p-value is not valid, however the tie is written
  full <- ro_fit("X ~~ s*C", "s < cp")
  by_equality <- ro_fit("X ~~ s*C", "s < cp", "a == s")
  by_label <- ro_fit("X ~~ s*C", "s < cp", first = "M ~ s*X + C")
  expect_warning(anova(by_label, full), "boundary of the parameter space")
  expect_same_test(by_label, by_equality, full)
  expect_identical(unname(attr(suppressWarnings(anova(by_label, full)), "p_valid"))[2L], FALSE)
  # a tie the full fit already implies is not a new restriction
  tied <- ro_fit("X ~~ s*C", "a == s", "s < cp")
  small <- ro_fit("X ~~ s*C", "s < cp", "b == 0.3", first = "M ~ s*X + C")
  expect_same_test(small, ro_fit("X ~~ s*C", "a == s", "s < cp", "b == 0.3"), tied)
})

test_that("a label shared with an intercept the full fit leaves implicit is a new tie", {
  # an intercept near 0.6 keeps `a < cp` active in both fits
  d <- transform(ro_data(), M = M + 0.6)
  full <- ro_fit("a < cp", data = d, means = FALSE)
  expect_false(full@internals$ram$has_mean)
  by_equality <- ro_fit("a < cp", "M ~ i*1", "i == a", data = d)
  by_label <- ro_fit("a < cp", "M ~ a*1", data = d)
  expect_identical(full@diagnostics$active_constraints, "a < cp")
  expect_equal(glance(by_label)$df, glance(by_equality)$df)
  expect_identical(attr(suppressWarnings(anova(by_equality, full)), "p_valid")[[2L]], FALSE)
  expect_same_test(by_label, by_equality, full)
})

test_that("reusing the label of a dropped covariance does not change the verdict", {
  full <- ro_fit("X ~~ s*C", "a < 0")
  expect_same_test(ro_fit("C ~~ 0*X", "s < 0", first = "M ~ s*X + C"), ro_fit("X ~~ 0*C", "a < 0"), full)
})
