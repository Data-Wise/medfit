# The "at the solver floor" warning of .sem_optimize() (ADR N-2, #685): a floored variance at a bound the USER set
# (an upper bound, or a lower bound stricter than the solver floor) is reported as the user's bound, not as the solver
# floor. The warning is the only change: the estimates are the ones the solver always returned.

# Ordinary-scale fixture: Vm and Vy sit in a nonlinear row (so the solver floors them) with no variance near the floor.
.fw_ordinary <- function() {
  set.seed(11)
  n <- 300
  x <- stats::rnorm(n)
  m <- 0.5 * x + stats::rnorm(n)
  y <- 0.4 * m + 0.2 * x + stats::rnorm(n)
  ma <- stats::lm(m ~ x)
  ya <- stats::lm(y ~ x + m)
  a <- unname(stats::coef(ma)[2])
  b <- unname(stats::coef(ya)[3])
  vm <- mean(stats::residuals(ma)^2)
  vy <- mean(stats::residuals(ya)^2)
  list(data = data.frame(X = x, M = m, Y = y), vm = vm,
       q = 0.8 * a * b / sqrt(2 * (b^2 * vm + vy)))
}

# Extreme-scale fixture (the D4 one): Vy lands on the real solver floor.
.fw_extreme <- function() {
  set.seed(7)
  n <- 250
  x <- stats::rbinom(n, 1, 0.5)
  m <- 1e3 * stats::rnorm(n)
  y <- 0.3 * x + 1e-3 * m + 1e-3 * stats::rnorm(n)
  ma <- stats::lm(m ~ x)
  ya <- stats::lm(y ~ x + m)
  a <- unname(stats::coef(ma)[2])
  b <- unname(stats::coef(ya)[3])
  vm <- mean(stats::residuals(ma)^2)
  vy <- mean(stats::residuals(ya)^2)
  list(data = data.frame(X = x, M = m, Y = y), vm = vm,
       q = a * b / sqrt(2 * (b^2 * vm + vy)))
}

# Fit with the nonlinear row a*b/sqrt(2*(b^2*Vm+Vy)) == q and an optional bound line; returns the coefficients, the
# active bounds and every warning message.
.fw_fit <- function(fx, bound = "") {
  model <- paste0("M ~ a*X\nY ~ cp*X + b*M\nM ~~ Vm*M\nY ~~ Vy*Y\n", bound,
                  "a*b/sqrt(2*(b^2*Vm+Vy)) == ", format(fx$q, digits = 17))
  msgs <- character()
  fit <- withCallingHandlers(
    fit_sem(model, fx$data, fixed_x = FALSE, meanstructure = NULL),
    warning = function(w) {
      msgs <<- c(msgs, conditionMessage(w))
      invokeRestart("muffleWarning")
    }
  )
  list(coef = coef(fit), active = fit@diagnostics$active_bounds, warnings = msgs)
}

.fw_floor_msg <- paste0("variance %s is at the solver floor (1e-04 x its natural unit); the constrained optimum ",
                        "may be improper or on the boundary, so the likelihood-ratio statistic and the standard ",
                        "errors treat it as a bound")

test_that("a variance at a user upper bound is reported as the user's bound, not the solver floor", {
  fx <- .fw_ordinary()
  r <- .fw_fit(fx, sprintf("Vm < %s\n", format(fx$vm / 2, digits = 17)))
  expect_identical(r$active, "Vm")
  expect_equal(unname(r$coef["Vm"]), fx$vm / 2, tolerance = 1e-8)
  expect_false(any(grepl("solver floor", r$warnings, fixed = TRUE)))
  expect_length(grep("variance Vm is at the user's upper bound", r$warnings, fixed = TRUE), 1L)
  # numeric neutrality: the estimates are those of the unchanged solver (frozen from origin/dev dcce5abb)
  expect_equal(unname(r$coef[c("a", "cp", "b", "Vy")]),
               c(0.48017872134277345, 0.29617448981987993, 0.25357397894284089, 0.97390083901858482),
               tolerance = 1e-6)
})

test_that("a variance at a user lower bound stricter than the solver floor is reported as the user's bound", {
  fx <- .fw_ordinary()
  r <- .fw_fit(fx, sprintf("Vm > %s\n", format(fx$vm * 2, digits = 17)))
  expect_identical(r$active, "Vm")
  expect_equal(unname(r$coef["Vm"]), fx$vm * 2, tolerance = 1e-8)
  expect_false(any(grepl("solver floor", r$warnings, fixed = TRUE)))
  expect_length(grep("variance Vm is at the user's lower bound", r$warnings, fixed = TRUE), 1L)
  expect_equal(unname(r$coef[c("a", "cp", "b", "Vy")]),
               c(0.45164488463293528, 0.27966327218164300, 0.28655039896796253, 0.96286744586914574),
               tolerance = 1e-6)
})

test_that("a variance at the real solver floor keeps the existing message unchanged", {
  r <- .fw_fit(.fw_extreme())
  expect_identical(r$active, "Vy")
  expect_identical(grep("solver floor", r$warnings, value = TRUE), sprintf(.fw_floor_msg, "Vy"))
  expect_false(any(grepl("user's", r$warnings, fixed = TRUE)))
  expect_equal(unname(r$coef[c("a", "cp", "b", "Vm", "Vy", "X~~X")]),
               c(-111.04913459028998, 0.30000053753455014, 9.9997794121119404e-04, 1060282.6537930649,
                 1.0691268232164398e-04, 0.24897599999999237),
               tolerance = 1e-6)
})

test_that("a floored variance and a user-bounded variance in one fit are reported separately", {
  fx <- .fw_extreme()
  r <- .fw_fit(fx, sprintf("Vm < %s\n", format(fx$vm / 2, digits = 17)))
  expect_setequal(r$active, c("Vm", "Vy"))
  floor_msg <- grep("solver floor", r$warnings, value = TRUE)
  expect_identical(floor_msg, sprintf(.fw_floor_msg, "Vy"))
  expect_length(grep("variance Vm is at the user's upper bound", r$warnings, fixed = TRUE), 1L)
  expect_equal(unname(r$coef["Vm"]), fx$vm / 2, tolerance = 1e-8)
  expect_equal(unname(r$coef[c("a", "cp", "b", "Vy")]),
               c(-78.527560390169313, 0.30000053753192157, 9.9997794118894708e-04, 1.0691268232164398e-04),
               tolerance = 1e-6)
})
