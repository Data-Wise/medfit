# An equality whose gradient is zero at the solution but whose curvature is not (`a^2 == 0`) still removes parameters.
# The rank of the equality gradients misses it, so such a point used to be accepted with df one too low and a positive
# standard error (#777). The acceptance gate now rejects it. A row that is constant around the solution removes nothing
# and stays.

singular_data <- function(shift = 0) {
  withr::local_seed(1)
  n <- 200
  x <- rnorm(n)
  m <- stats::resid(stats::lm(rnorm(n) ~ x)) + shift * x
  data.frame(x = x, m = m, y = 0.4 * m + 0.2 * x + rnorm(n))
}
singular_model <- function(...) paste(c("m ~ a*x", "y ~ b*m + cp*x", ...), collapse = "\n")

rows_of <- function(..., theta = c(a = 0, b = 0, cp = 0)) {
  fit <- fit_sem(singular_model(), singular_data())
  ram <- fit@internals$ram
  at <- unname(coef(fit))
  at[match(names(theta), ram$par_names)] <- theta
  cons <- .sem_constraint_rows(.sem_parse(singular_model(...))$constraints, ram)
  .sem_singular_equality(cons, at, .sem_step_floor(ram, .sem_sample(fit@data, ram)))
}

test_that("the gate rejects a^2 == 0 at a rounding-level zero and names the linear form (#777)", {
  fit <- fit_sem(singular_model(), singular_data())
  ram <- fit@internals$ram
  smp <- .sem_sample(fit@data, ram)
  at <- unname(coef(fit))
  at[ram$par_names == "a"] <- 1e-17
  gate <- function(con) {
    cons <- .sem_constraint_rows(.sem_parse(singular_model(con))$constraints, ram)
    .sem_gate_projected(at, 1L, ram, smp, rep(-Inf, ram$q), rep(Inf, ram$q), cons)
  }
  bad <- gate("a^2 == 0")
  expect_false(bad$accepted)
  expect_match(bad$reason, "constraint 'a^2 == 0' has a gradient near zero", fixed = TRUE)
  expect_match(bad$reason, "'a == 0' instead of 'a^2 == 0'", fixed = TRUE)
  expect_true(gate("a == 0")$accepted)
})

test_that("a squared zero restriction returns the linear fit or stops, never a wrong df and SE (#777)", {
  d <- singular_data()
  # Which start succeeds can differ between platforms; a returned fit must agree with the linear one.
  same_or_stops <- function(square, linear) {
    fit <- tryCatch(suppressWarnings(fit_sem(singular_model(square), d)), medfit_error_no_convergence = identity)
    if (inherits(fit, "error")) {
      return(expect_match(conditionMessage(fit), "gradient near zero|is violated by"))
    }
    ref <- fit_sem(singular_model(linear), d)
    expect_equal(glance(fit)$df, glance(ref)$df)
    expect_equal(vcov(fit), vcov(ref), tolerance = 1e-5)
  }
  same_or_stops("a^2 == 0", "a == 0")
  same_or_stops("a^2 + b^2 == 0", c("a == 0", "b == 0"))
})

test_that("rows with curvature and no gradient are singular, whatever their form or scale", {
  expect_identical(rows_of("a^2 == 0"), "a^2 == 0")
  expect_identical(rows_of("a^4 == 0"), "a^4 == 0")
  expect_identical(rows_of("1e-6*a^2 == 0"), "1e-6*a^2 == 0")
  expect_identical(rows_of("1e6*a^2 == 0"), "1e6*a^2 == 0")
  expect_identical(rows_of("1e-200*a^2 == 0"), "1e-200*a^2 == 0")
  expect_identical(rows_of("a^2 + b^2 == 0"), "a^2 + b^2 == 0")
  expect_identical(rows_of("a*b + b*cp == 0"), "a*b + b*cp == 0")
  expect_identical(rows_of("(a - b)^2 == 0", theta = c(a = 0.4, b = 0.4)), "(a - b)^2 == 0")
  # the gradients are parallel, so their rank is 1, but the two rows together pin both parameters
  expect_identical(rows_of("b == 0", "a^2 + b == 0"), "a^2 + b == 0")
  expect_identical(rows_of("cp == a*b", "cp == 0"), "cp == a*b")
  # the row named is the one that pins the uncounted parameter
  expect_identical(rows_of("b + 10*b^2 == 0", "b + a^2 == 0"), "b + a^2 == 0")
  # near the origin the gradient counts one direction, but the row removes two parameters
  expect_identical(rows_of("a^2 + b^2 == 0", theta = c(a = 1e-7, b = 1e-7)), "a^2 + b^2 == 0")
})

test_that("rows that are counted correctly are not singular", {
  expect_identical(rows_of("a*b == 0.1", theta = c(a = 0.5, b = 0.2)), character())
  expect_identical(rows_of("cp == a*b"), character())
  expect_identical(rows_of("a^2 == 0", theta = c(a = 1e-7)), character())
  expect_identical(rows_of("a^2 - b^2 == 0", theta = c(a = 0.3, b = 0.3)), character())
  # constant around the solution: no parameter is removed (the shape #763 accepts)
  expect_identical(rows_of("min(1, 10 - a) == 1"), character())
  # the linear rows already remove what the flat row pins
  expect_identical(rows_of("a == 0", "a^2 == 0"), character())
  expect_identical(rows_of("a == b", "(a - b)^2 == 0", theta = c(a = 0.4, b = 0.4)), character())
  # repeated nonlinear rows, and a nonlinear row implied by a linear one
  expect_identical(rows_of("cp == a*b", "a*b == cp", theta = c(a = 0.5, b = 0.2, cp = 0.1)), character())
  expect_identical(rows_of("a == b", "a^2 - b^2 == 0", theta = c(a = 0.3, b = 0.3)), character())
  expect_identical(rows_of("a == 0"), character())
  expect_identical(rows_of("a^2 < 0.5"), character())
})

test_that("an estimate of exactly 0 gives the linear fit or stops, never a crash (#752, #777)", {
  # x is balanced against m, so the estimate of a is exactly 0
  d <- data.frame(x = rep(c(-1, 1), 40), m = rep(c(-2, -2, 0, 0, 1, 1, 1, 1), 10))
  d$y <- withr::with_seed(4, 0.4 * d$m + 0.2 * d$x + rnorm(80))
  linear <- fit_sem(singular_model("a == 0"), d)
  fit <- tryCatch(suppressWarnings(fit_sem(singular_model("a^2 == 0"), d)), medfit_error_no_convergence = identity)
  if (inherits(fit, "error")) {
    expect_match(conditionMessage(fit), "gradient near zero|is violated by")
  } else {
    expect_equal(glance(fit)$df, glance(linear)$df)
    expect_equal(vcov(fit), vcov(linear), tolerance = 1e-5)
  }
  both <- fit_sem(singular_model("a == 0", "a^2 == 0"), d)
  expect_equal(glance(both)$df, glance(linear)$df)
  expect_equal(vcov(both), vcov(linear), tolerance = 1e-6)
})
