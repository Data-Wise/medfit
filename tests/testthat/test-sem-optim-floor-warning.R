# The "at the solver floor" warning of .sem_optimize() (ADR N-2, #685): a floored variance at a bound the USER set
# (an upper bound, or a lower bound stricter than the solver floor) is reported as the user's bound, not as the solver
# floor. The warning is the only change: the estimates are the ones the solver always returned.

skip_unless_local() # local tier (3.8 s hosted-mode on the maintainer's machine); tests/testthat/local-only-tests.txt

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

# The cases below read the floor and the unit from the data, the solver's own rule (the floor is .sem_var_floor times
# the natural unit of a variance, here the divisor-n variance of the variable). A user bound EXACTLY equal to the floor
# is not tested: whether the two doubles agree to the last bit depends on how each side rounds.
.fw_unit <- function(fx, var) mean((fx$data[[var]] - mean(fx$data[[var]]))^2)

test_that("a user lower bound just below, or far below, the solver floor leaves the active bound the solver floor", {
  fx <- .fw_extreme()
  fl <- .sem_var_floor * .fw_unit(fx, "Y")
  for (lb in c(fl * (1 - 1e-3), 0, -1)) {
    r <- .fw_fit(fx, sprintf("Vy > %s\n", format(lb, digits = 17)))
    expect_identical(r$active, "Vy")
    expect_equal(unname(r$coef["Vy"]), fl, tolerance = 1e-6)
    expect_identical(grep("solver floor", r$warnings, value = TRUE), sprintf(.fw_floor_msg, "Vy"))
    expect_false(any(grepl("user's", r$warnings, fixed = TRUE)))
  }
})

test_that("a user lower bound just above the solver floor is the user's bound", {
  fx <- .fw_extreme()
  fl <- .sem_var_floor * .fw_unit(fx, "Y")
  r <- .fw_fit(fx, sprintf("Vy > %s\n", format(fl * (1 + 1e-3), digits = 17)))
  expect_identical(r$active, "Vy")
  expect_equal(unname(r$coef["Vy"]), fl * (1 + 1e-3), tolerance = 1e-6)
  expect_false(any(grepl("solver floor", r$warnings, fixed = TRUE)))
  expect_length(grep("variance Vy is at the user's lower bound", r$warnings, fixed = TRUE), 1L)
})

test_that("a user upper bound far above the floor does not hide a variance that sits on the solver floor", {
  fx <- .fw_extreme()
  fl <- .sem_var_floor * .fw_unit(fx, "Y")
  r <- .fw_fit(fx, sprintf("Vy < %s\n", format(3 * fl, digits = 17)))
  expect_identical(r$active, "Vy")
  expect_equal(unname(r$coef["Vy"]), fl, tolerance = 1e-6)
  expect_identical(grep("solver floor", r$warnings, value = TRUE), sprintf(.fw_floor_msg, "Vy"))
  expect_false(any(grepl("user's", r$warnings, fixed = TRUE)))
})

test_that("a variance within the bound window of its user upper bound is the user's bound", {
  fx <- .fw_ordinary()
  free <- .fw_fit(fx)
  expect_identical(free$active, character())
  # the free optimum lies 5e-7 natural units below the bound: inside the solver's window, so the bound is active
  ub <- unname(free$coef["Vm"]) + 5e-7 * .fw_unit(fx, "M")
  r <- .fw_fit(fx, sprintf("Vm < %s\n", format(ub, digits = 17)))
  expect_identical(r$active, "Vm")
  expect_false(any(grepl("solver floor", r$warnings, fixed = TRUE)))
  expect_length(grep("variance Vm is at the user's upper bound", r$warnings, fixed = TRUE), 1L)
})

test_that("a user bound on a variance that is not floored, or an unrelated active constraint, adds no floor wording", {
  fx <- .fw_ordinary()
  bound <- sprintf("Vm < %s\n", format(fx$vm / 2, digits = 17))
  # no nonlinear row: nothing is floored, the bound is active and silent, as before
  fit <- withCallingHandlers(
    fit_sem(paste0("M ~ a*X\nY ~ cp*X + b*M\nM ~~ Vm*M\nY ~~ Vy*Y\n", bound), fx$data, fixed_x = FALSE,
            meanstructure = NULL),
    warning = function(w) fail(paste("unexpected warning:", conditionMessage(w)))
  )
  expect_identical(fit@diagnostics$active_bounds, "Vm")
  # a nonlinear row that does not contain the variances: Vm is not floored, so a bound on it is silent
  msgs <- character()
  fit2 <- withCallingHandlers(
    fit_sem(paste0("M ~ a*X\nY ~ cp*X + b*M\nM ~~ Vm*M\nY ~~ Vy*Y\n", bound, "a*b == 0.1\n"), fx$data,
            fixed_x = FALSE, meanstructure = NULL),
    warning = function(w) {
      msgs <<- c(msgs, conditionMessage(w))
      invokeRestart("muffleWarning")
    }
  )
  expect_true("Vm" %in% fit2@diagnostics$active_bounds)
  expect_false(any(grepl("solver floor|user's", msgs)))
  # an unrelated active linear row beside the user's upper bound: still the user's bound, and the estimates are those
  # of origin/dev dcce5abb
  r <- .fw_fit(fx, paste0(bound, "cp > 0.3\n"))
  expect_setequal(r$active, c("cp", "Vm"))
  expect_false(any(grepl("solver floor", r$warnings, fixed = TRUE)))
  expect_length(grep("variance Vm is at the user's upper bound", r$warnings, fixed = TRUE), 1L)
  expect_equal(unname(r$coef[c("a", "cp", "b", "Vm", "Vy")]),
               c(0.48066437212399676, 0.29999999999999999, 0.2532682497823675, 0.53710934974860114,
                 0.97358979949785662), tolerance = 1e-6)
})

# Review follow-up (#685): the tie rule, the unit of the window, the `floor_active` field and the grammar.

# `.fw_fit()` plus the `floor_active` field of `.sem_optimize()`'s internal return (the list `fit_sem()` does not keep).
.fw_capture <- function(fx, bound = "") {
  orig <- .sem_optimize
  got <- NULL
  r <- testthat::with_mocked_bindings(
    .fw_fit(fx, bound),
    .sem_optimize = function(...) {
      out <- orig(...)
      got <<- out
      out
    },
    .package = "medfit"
  )
  c(r, list(floor_active = got$floor_active))
}

# The ordinary fixture with the mediator on a scale of `scale` (Vm's natural unit is then about scale^2 times larger).
# The row is scale free, so the constrained optimum keeps its shape.
.fw_ordinary_scaled <- function(scale) {
  set.seed(11)
  n <- 300
  x <- stats::rnorm(n)
  m0 <- 0.5 * x + stats::rnorm(n)
  y <- 0.4 * m0 + 0.2 * x + stats::rnorm(n)
  m <- scale * m0
  ma <- stats::lm(m ~ x)
  ya <- stats::lm(y ~ x + m)
  a <- unname(stats::coef(ma)[2])
  b <- unname(stats::coef(ya)[3])
  vm <- mean(stats::residuals(ma)^2)
  vy <- mean(stats::residuals(ya)^2)
  list(data = data.frame(X = x, M = m, Y = y), vm = vm,
       q = 0.8 * a * b / sqrt(2 * (b^2 * vm + vy)))
}

test_that("a user upper bound within the window above the solver floor does not hide the floor", {
  fx <- .fw_extreme()
  fl <- .sem_var_floor * .fw_unit(fx, "Y")
  # the bound is 0.5% (5e-7 natural units) above the floor, inside the window: the variance sits on the floor, as with
  # no bound, so the floor message must appear (the user's bound is named as well, it is also within the window)
  r <- .fw_capture(fx, sprintf("Vy < %s\n", format(fl * 1.005, digits = 17)))
  expect_identical(r$active, "Vy")
  expect_equal(unname(r$coef["Vy"]), fl, tolerance = 1e-6)
  expect_identical(grep("solver floor", r$warnings, value = TRUE), sprintf(.fw_floor_msg, "Vy"))
  expect_length(grep("variance Vy is at the user's upper bound", r$warnings, fixed = TRUE), 1L)
  expect_identical(r$floor_active, "Vy")
})

test_that("the window of the bound is in natural units, whatever the scale of the variable", {
  fx <- .fw_ordinary_scaled(1e3)
  unit <- .fw_unit(fx, "M")
  expect_gt(unit, 1e5)
  free <- .fw_fit(fx)
  expect_identical(free$active, character())
  # 5e-7 natural units is 0.65 in absolute terms here, far outside an absolute window of 1e-6
  ub <- unname(free$coef["Vm"]) + 5e-7 * unit
  r <- .fw_capture(fx, sprintf("Vm < %s\n", format(ub, digits = 17)))
  expect_identical(r$active, "Vm")
  expect_gt(ub - unname(r$coef["Vm"]), 1e-3)
  expect_false(any(grepl("solver floor", r$warnings, fixed = TRUE)))
  expect_length(grep("variance Vm is at the user's upper bound", r$warnings, fixed = TRUE), 1L)
  expect_identical(r$floor_active, character())
})

test_that("floor_active lists only the variances at the solver floor, not those at a user bound", {
  fx <- .fw_ordinary()
  r <- .fw_capture(fx, sprintf("Vm < %s\n", format(fx$vm / 2, digits = 17)))
  expect_identical(r$active, "Vm")
  expect_identical(r$floor_active, character())
  r2 <- .fw_capture(fx, sprintf("Vm > %s\n", format(fx$vm * 2, digits = 17)))
  expect_identical(r2$active, "Vm")
  expect_identical(r2$floor_active, character())
  # the real floor and a user bound in one fit: only Vy is the floor
  fe <- .fw_extreme()
  r3 <- .fw_capture(fe, sprintf("Vm < %s\n", format(fe$vm / 2, digits = 17)))
  expect_setequal(r3$active, c("Vm", "Vy"))
  expect_identical(r3$floor_active, "Vy")
})

test_that("the user-bound messages are grammatical for one name and for several", {
  fx <- .fw_ordinary()
  one <- .fw_fit(fx, sprintf("Vm < %s\n", format(fx$vm / 2, digits = 17)))
  expect_length(grep("^variance Vm is at the user's upper bound;", one$warnings), 1L)
  two <- .fw_fit(fx, sprintf("Vm < %s\nVy < 0.5\n", format(fx$vm / 2, digits = 17)))
  expect_setequal(two$active, c("Vm", "Vy"))
  expect_length(grep("^variances Vm, Vy are at the user's upper bound;", two$warnings), 1L)
  expect_false(any(grepl("variance Vm, Vy is", two$warnings, fixed = TRUE)))
})

# Re-QA additions (#685): a variance squeezed between two user bounds is reported once; the upper window has an edge.

test_that("a variance pinned by lb == ub is reported once, as the upper bound", {
  fx <- .fw_ordinary()
  pin <- format(fx$vm * 1.5, digits = 17)
  r <- .fw_capture(fx, sprintf("Vm > %s\nVm < %s\n", pin, pin))
  expect_identical(r$active, "Vm")
  expect_equal(unname(r$coef["Vm"]), fx$vm * 1.5, tolerance = 1e-8)
  expect_length(grep("user's", r$warnings, fixed = TRUE), 1L)
  expect_length(grep("variance Vm is at the user's upper bound", r$warnings, fixed = TRUE), 1L)
  expect_false(any(grepl("solver floor|lower bound", r$warnings)))
  expect_identical(r$floor_active, character())
})

test_that("the upper window is 1e-6 natural units: 0.8e-6 above the floor ties, 2e-6 above does not", {
  fx <- .fw_extreme()
  fl <- .sem_var_floor * .fw_unit(fx, "Y")
  inside <- .fw_fit(fx, sprintf("Vy < %s\n", format(fl * 1.008, digits = 17)))
  expect_length(grep("solver floor", inside$warnings, fixed = TRUE), 1L)
  expect_length(grep("variance Vy is at the user's upper bound", inside$warnings, fixed = TRUE), 1L)
  outside <- .fw_fit(fx, sprintf("Vy < %s\n", format(fl * 1.02, digits = 17)))
  expect_identical(outside$active, "Vy")
  expect_identical(grep("solver floor", outside$warnings, value = TRUE), sprintf(.fw_floor_msg, "Vy"))
  expect_false(any(grepl("user's", outside$warnings, fixed = TRUE)))
})

# Review fixes v2 (#685): a near tie goes to the nearer user bound; the bound subject is built by one helper.

test_that("a variance within both user-bound windows is reported at the nearer bound (lower)", {
  fx <- .fw_ordinary()
  pin <- fx$vm * 1.5
  # the upper bound is 2e-7 natural units above the lower one: inside both windows, and the variance sits on the lower
  r <- .fw_capture(fx, sprintf("Vm > %s\nVm < %s\n", format(pin, digits = 17),
                               format(pin + 2e-7 * .fw_unit(fx, "M"), digits = 17)))
  expect_identical(r$active, "Vm")
  expect_equal(unname(r$coef["Vm"]), pin, tolerance = 1e-8)
  expect_length(grep("user's", r$warnings, fixed = TRUE), 1L)
  expect_length(grep("variance Vm is at the user's lower bound", r$warnings, fixed = TRUE), 1L)
  expect_false(any(grepl("upper bound|solver floor", r$warnings)))
  expect_identical(r$floor_active, character())
})

test_that("a variance within both user-bound windows is reported at the nearer bound (upper)", {
  fx <- .fw_ordinary()
  ub <- fx$vm / 2
  r <- .fw_capture(fx, sprintf("Vm < %s\nVm > %s\n", format(ub, digits = 17),
                               format(ub - 2e-7 * .fw_unit(fx, "M"), digits = 17)))
  expect_identical(r$active, "Vm")
  expect_equal(unname(r$coef["Vm"]), ub, tolerance = 1e-8)
  expect_length(grep("user's", r$warnings, fixed = TRUE), 1L)
  expect_length(grep("variance Vm is at the user's upper bound", r$warnings, fixed = TRUE), 1L)
  expect_false(any(grepl("lower bound|solver floor", r$warnings)))
})

test_that(".sem_var_subject() agrees in number with one name and with several", {
  expect_identical(.sem_var_subject("Vy"), "variance Vy is")
  expect_identical(.sem_var_subject(c("Vm", "Vy")), "variances Vm, Vy are")
})

test_that("the solver-floor message is grammatical for several floored variances", {
  fx <- .fw_extreme()
  msgs <- character()
  testthat::with_mocked_bindings(
    {
      msgs <- .fw_fit(fx, sprintf("Vm < %s\n", format(fx$vm / 2, digits = 17)))$warnings
    },
    .sem_floored_bound_kind = function(theta, lb, ub, lb_user, u, ids) {
      list(floor = ids, lower = integer(), upper = integer())
    },
    .package = "medfit"
  )
  floor_msgs <- grep("solver floor", msgs, value = TRUE)
  expect_length(floor_msgs, 1L)
  expect_match(floor_msgs, "^variances Vm, Vy are at the solver floor \\(1e-04 x its natural unit\\); ")
  expect_false(any(grepl("variance Vm, Vy is", msgs, fixed = TRUE)))
})
