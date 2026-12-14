skip_unless_local() # local tier: about 4 s of latent-variable and product refits; tests/testthat/local-only-tests.txt

# D5/D6 information qualification, the measured part (companion of test-sem-settings-qualify.R): the observed-versus-
# expected comparison is scale-free, covers products of exogenous variables, reports "not measured" where the engine
# refuses expected information, and is cached. Planted defect: an absolute matrix cutoff misses a rescaled block.

qz_nums <- function(fit) {
  list(est = coef(fit), se = stats::setNames(sqrt(diag(vcov(fit))), names(coef(fit))))
}
qz_moved <- function(a, b, tol = 1e-6) {
  na <- qz_nums(a)
  nb <- qz_nums(b)
  n <- intersect(names(na$est), names(nb$est))
  moved <- c(est = max(abs(na$est[n] - nb$est[n]) / pmax(abs(na$est[n]), 1e-8)) > tol,
             se = max(abs(na$se[n] - nb$se[n]) / pmax(na$se[n], 1e-8)) > tol)
  names(moved)[moved]
}
qz_fit <- function(model, data, ...) suppressMessages(suppressWarnings(fit_sem(model, data, ...)))
qz_can <- function(fit, setting) {
  tab <- medfit:::.sem_settings_table(fit)
  tab$can_change[tab$setting == setting]
}
qz_cfa_data <- function() {
  withr::local_seed(6)
  n <- 300L
  l <- stats::rnorm(n)
  x <- stats::rnorm(n)
  data.frame(y1 = l + 0.5 * x + stats::rnorm(n), y2 = 0.8 * l + stats::rnorm(n), y3 = 0.7 * l + stats::rnorm(n),
             y4 = 0.6 * l + stats::rnorm(n), X = x)
}
qz_cfa <- "F =~ y1 + y2 + y3 + y4\nF ~ X"

# A recursive block next to a block whose information differs: a unit-dependent cutoff on the matrix would let the large
# entries of the first hide the difference in the second.
qz_scale_data <- function(scale) {
  withr::local_seed(21)
  d <- qz_cfa_data()
  d$Z <- scale * (0.5 * d$X + stats::rnorm(nrow(d)))
  d
}
qz_scale_model <- paste0(qz_cfa, "\nZ ~ X")

test_that("information: the comparison is scale-free (a tiny-variance block cannot mask or fake a difference)", {
  for (sc in c(1, 1e-3, 1e3)) {
    d <- qz_scale_data(sc)
    a <- qz_fit(qz_scale_model, d, information = "observed")
    b <- qz_fit(qz_scale_model, d, information = "expected")
    expect_true("se" %in% qz_moved(a, b), info = sc)
    expect_true(qz_can(a, "information"), info = sc)
  }
  # a path model in tiny units: no difference, and no false one either
  d <- ss_data()
  d$Y <- 1e-3 * d$Y
  a <- qz_fit(ss_model, d, information = "observed")
  expect_identical(qz_moved(a, qz_fit(ss_model, d, information = "expected")), character())
  expect_false(qz_can(a, "information"))
})

test_that("planted defect: an absolute cutoff on the information difference misses the rescaled block", {
  d <- qz_scale_data(1e-3)
  fit <- qz_fit(qz_scale_model, d, information = "observed")
  expect_true(qz_can(fit, "information"))
  testthat::local_mocked_bindings(
    .sem_settings_info_status = function(x, f) {
      smp <- medfit:::.sem_sample(x@data, x@internals$ram, x@internals$weights)
      e <- medfit:::.sem_info_expected(x@theta, x@internals$ram, smp)
      o <- medfit:::.sem_info_observed(x@theta, x@internals$ram, smp)
      if (max(abs(e - o)) > 1e-6 * max(abs(o))) "differs" else "same" # the defect: a matrix-norm cutoff
    },
    .package = "medfit"
  )
  # the difference sits in the unit-scale block, below 1e-6 of the largest entry (the tiny block's information): masked
  expect_false(qz_can(fit, "information"))
})

test_that("information on product models: measured when the engine allows expected information, else not measured", {
  withr::local_seed(8)
  n <- 300L
  x <- stats::rnorm(n)
  z <- stats::rnorm(n)
  l <- 0.5 * x + 0.3 * z + 0.3 * x * z + stats::rnorm(n)
  d <- data.frame(y1 = l + stats::rnorm(n), y2 = 0.8 * l + stats::rnorm(n), y3 = 0.7 * l + stats::rnorm(n),
                  y4 = 0.6 * l + stats::rnorm(n), X = x, Z = z, M = 0.4 * x + stats::rnorm(n))
  d$Y <- 0.3 * d$M + 0.2 * x + 0.2 * z + 0.25 * x * z + stats::rnorm(n)
  for (est in c("ML", "MLR")) {
    # a product of exogenous variables (with a latent outcome): expected information is allowed and moves the SEs
    lat <- "F =~ y1 + y2 + y3 + y4\nF ~ X + Z + X:Z"
    a <- qz_fit(lat, d, estimator = est, information = "observed")
    b <- qz_fit(lat, d, estimator = est, information = "expected")
    expect_true("se" %in% qz_moved(a, b), info = est)
    expect_true(qz_can(a, "information"), info = est)
    expect_true(medfit:::.sem_settings_table(a)$qualifies[4], info = est)
  }
  # a product of an endogenous variable: the engine refuses expected information, so nothing can be measured
  endo <- qz_fit("M ~ X\nY ~ M + X + M:X", d, se_type = "sandwich")
  tab <- medfit:::.sem_settings_table(endo)
  info <- tab[tab$setting == "information", ]
  expect_false(info$measured)
  expect_false(info$qualifies)
  expect_identical(info$note, "not measured")
  expect_true(any(grepl("effect of information on reported numbers was not measured",
                        paste(medfit:::.sem_settings_block(tab), collapse = " "), fixed = TRUE)))
  expect_false("information" %in% medfit:::.sem_settings_flagged(tab)$setting)
})

test_that("the information comparison is cached per fit and never runs for settings = \"none\"", {
  fit <- qz_fit(qz_cfa, qz_cfa_data(), information = "observed")
  cache <- medfit:::.sem_settings_cache
  rm(list = ls(cache), envir = cache)
  calls <- 0L
  orig <- medfit:::.sem_info_observed
  testthat::local_mocked_bindings(
    .sem_info_observed = function(...) {
      calls <<- calls + 1L
      orig(...)
    },
    .package = "medfit"
  )
  invisible(utils::capture.output(print(fit, settings = "none"), summary(fit, settings = "none")))
  expect_identical(calls, 0L)
  invisible(utils::capture.output(print(fit), print(fit), print(summary(fit))))
  expect_identical(calls, 1L)
})

test_that("information: a latent-variable model under plain ML moves a standard error", {
  cd <- qz_cfa_data()
  a <- qz_fit(qz_cfa, cd, information = "observed")
  b <- qz_fit(qz_cfa, cd, information = "expected")
  expect_identical(qz_moved(a, b), "se")
  expect_true(qz_can(a, "information"))
})
