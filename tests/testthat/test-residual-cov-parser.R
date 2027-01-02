# The `residual_cov` statement: every accepted and refused form, and the printed lines read back.

# nolint start: infix_spaces_linter. The formulas under test are written with ~~, which lintr reads as two operators.

rcp_meds <- c("M1", "M2", "M3")

rcp <- function(x, mediators = rcp_meds) .parse_residual_cov(x, mediators)

rcp_refused <- function(x, message, mediators = rcp_meds) {
  expect_error(rcp(x, mediators), message, class = "medfit_error_residual_cov_invalid")
}

test_that("\"auto\" states nothing: every pair is estimated, in mediator order", {
  got <- rcp("auto")
  expect_identical(got, data.frame(m1 = c("M1", "M1", "M2"), m2 = c("M2", "M3", "M3"), stated = FALSE,
                                   status = "estimated", value = NA_real_))
  expect_identical(nrow(rcp("auto", rcp_meds[1:2])), 1L)
})

test_that("one formula or a list of formulas states pairs, in either order", {
  got <- rcp(M2 ~~ M1)
  expect_identical(got$stated, c(TRUE, FALSE, FALSE))
  expect_identical(got$status, rep("estimated", 3L))

  got <- rcp(list(M1 ~~ M2 + 0*M3, M3 ~~ -0.3*M2))
  expect_identical(got$stated, c(TRUE, TRUE, TRUE))
  expect_identical(got$status, c("estimated", "zero", "fixed"))
  expect_identical(got$value, c(NA, 0, -0.3))
  # a named list is a list
  expect_identical(rcp(list(a = M1 ~~ M2 + 0*M3, b = M3 ~~ -0.3*M2)), got)
})

test_that("a number is a finite literal with signs and parentheses, and any zero is a zero", {
  for (f in c(M1 ~~ 0*M2, M1 ~~ 0L*M2, M1 ~~ -0*M2, M1 ~~ (0)*M2, M1 ~~ +0.0*M2, M1 ~~ -(0)*M2)) {
    got <- rcp(f, rcp_meds[1:2])
    expect_identical(got$status, "zero", label = deparse(f))
    expect_identical(1 / got$value, Inf, label = deparse(f)) # not -0
  }
  values <- list(M1 ~~ 2L*M2, M1 ~~ -(0.3)*M2, M1 ~~ (-0.3)*M2, M1 ~~ -(-1.5)*M2, M1 ~~ 1e-10*M2)
  expect_identical(vapply(values, function(f) rcp(f, rcp_meds[1:2])$value, 0), c(2, -0.3, -0.3, 1.5, 1e-10))
})

test_that("every other value of the argument is refused with its own message", {
  rcp_refused(NULL, "is NULL")
  rcp_refused(0, "must be \"auto\", a formula")
  rcp_refused("zero", "\"zero\" is not a value")
  rcp_refused(c("auto", "auto"), "takes one \"auto\"")
  rcp_refused("M1 ~~ M2", "remove the quotes")
  rcp_refused(list(), "is an empty list")
  rcp_refused(list("auto"), "Every element")
  rcp_refused(list(M1 ~~ M2, NULL), "Every element")
  rcp_refused(data.frame(x = 1), "must be \"auto\", a formula")
})

test_that("every other shape of formula is refused with its own message", {
  rcp_refused(M1 ~ M2, "that is a path")
  rcp_refused(~~M2, "nothing on the left")
  rcp_refused(M1 ~~ M2 ~~ M3, "one ~~ per formula")
  rcp_refused(M1 ~~~ M2, "~~~ is not an operator")
  rcp_refused(M1 + M2 ~~ M3, "one mediator on the left")
  rcp_refused(log(M1) ~~ M2, "name of one mediator")
  rcp_refused(M1 ~~ M1, "with itself")
  rcp_refused(M1 ~~ M2 + M1, "with itself")
  rcp_refused(Z ~~ M2, "'Z' is not a mediator")
  rcp_refused(M1 ~~ Z, "'Z' is not a mediator")
  rcp_refused(M1 ~~ 0*Z, "'Z' is not a mediator")
  rcp_refused(M1 ~~ M2 + M2, "more than once")
  rcp_refused(list(M1 ~~ M2, M2 ~~ 0*M1), "more than once")
})

test_that("every other term is refused with its own message", {
  rcp_refused(M1 ~~ rho*M2, "rho is a label in SEM text")
  rcp_refused(M1 ~~ "0"*M2, "without quotes")
  rcp_refused(M1 ~~ start(0.3)*M2, "starting value")
  for (f in c(M1 ~~ NA*M2, M1 ~~ NA_real_*M2, M1 ~~ NA_integer_*M2, M1 ~~ NA_character_*M2, M1 ~~ -NA*M2,
              M1 ~~ NA)) {
    rcp_refused(f, "NA\\* frees a parameter")
  }
  rcp_refused(M1 ~~ Inf*M2, "finite number")
  rcp_refused(M1 ~~ -Inf*M2, "finite number")
  rcp_refused(M1 ~~ NaN*M2, "finite number")
  rcp_refused(M1 ~~ TRUE*M2, "is a number")
  rcp_refused(M1 ~~ M2*0, "the number comes before")
  rcp_refused(M1 ~~ -M2, "takes no sign")
  rcp_refused(M1 ~~ +M2, "takes no sign")
  rcp_refused(M1 ~~ M2 - M3, "does not join terms")
  rcp_refused(M1 ~~ 0 * (M2 + M3), "each mediator its own number")
  rcp_refused(M1 ~~ 0, "needs a mediator after it")
  rcp_refused(M1 ~~ -0.3, "needs a mediator after it")
  rcp_refused(M1 ~~ 2*3*M2, "one number")
  rcp_refused(M1 ~~ (M2 + M3), "come mediators")
  rcp_refused(M1 ~~ M2:M3, "come mediators")
})

test_that("a label or start() in place of a number also names the form for an estimated covariance", {
  for (value in list(M1 ~~ r*M2, M1 ~~ start(0.1)*M2)) {
    rcp_refused(value, "or no factor at all if the covariance is estimated")
  }
})

test_that("a message shows the formula as it was written", {
  rcp_refused(M1 ~~ rho*M2, "`M1 ~~ rho \\* M2`")
  rcp_refused(M1 ~~~ M2, "`M1 ~~~ M2`")
})

test_that("printed statements read back by residual_cov, fit_sem() and lavaan", {
  meds <- c("M1", "M2", "M.3")
  values <- c(0.3, -0.3, 1e5, 1e-10, 0.1 + 0.2, 1 / 3, 2)
  for (v in values) {
    pairs <- rcp("auto", meds)
    pairs$status <- c("estimated", "zero", "fixed")
    pairs$value <- c(NA, 0, v)

    text <- .format_residual_cov(pairs, "r")
    expect_false(any(grepl("[eL(]", text)), label = paste(text, collapse = "; "))
    back <- rcp(lapply(text, function(s) stats::as.formula(str2lang(s))), meds)
    expect_identical(back$status, pairs$status)
    expect_identical(back$value, pairs$value)

    lines <- .format_residual_cov(pairs, "sem")
    model <- paste(c("M1 ~ X", "M2 ~ X", "M.3 ~ X", "Y ~ X + M1 + M2 + M.3", lines), collapse = "\n")
    parsed <- .sem_parse(model)$parameters
    parsed <- parsed[parsed$op == "~~", ]
    expect_identical(parsed$lhs, pairs$m1)
    expect_identical(parsed$rhs, pairs$m2)
    expect_identical(parsed$fixed, c(NA, 0, v))
    if (requireNamespace("lavaan", quietly = TRUE)) {
      flat <- lavaan::lavaanify(paste(lines, collapse = "\n"))
      flat <- flat[flat$lhs != flat$rhs, ] # lavaanify() adds the variances
      expect_identical(flat$op, rep("~~", 3L))
      expect_identical(flat$free > 0L, c(TRUE, FALSE, FALSE))
      expect_equal(flat$ustart[2:3], c(0, v), tolerance = 0)
    }
  }
  expect_identical(.format_residual_cov(rcp("auto", meds)[0L, ]), character(0))
})

test_that("names that need backticks have them, and read back", {
  meds <- c("M 1", "log(M2 + 20)")
  pairs <- rcp("auto", meds)
  text <- .format_residual_cov(pairs)
  expect_identical(text, "`M 1` ~~ `log(M2 + 20)`")
  expect_identical(rcp(stats::as.formula(str2lang(text)), meds)$stated, TRUE)
})

test_that("a number that a program put into the call has length 1", {
  for (value in list(c(0, 1), numeric(0), NULL, c(NA_real_, 1))) {
    formula <- eval(substitute(M1 ~~ k * M2, list(k = value)))
    rcp_refused(formula, "one finite number", rcp_meds[1:2])
  }
})

# nolint end
