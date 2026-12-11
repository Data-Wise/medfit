# D5/D6 qualification (maintainer design 2026-12-11, "qualify, then tier"): a setting that differs from lavaan is named
# in the note only if it can change a number this fit prints. Each rule is checked against a refit with the setting
# flipped: where a printed number (estimates, standard errors, chi-square, df, logLik) moves the setting must be able to
# change it (`can_change`), where nothing moves it must not be. Planted defect: a registry that lets a no-op setting
# qualify makes the default fit's note non-empty.

qz_nums <- function(fit) {
  g <- generics::glance(fit)
  list(est = coef(fit), se = stats::setNames(sqrt(diag(vcov(fit))), names(coef(fit))),
       chisq = g$chisq, df = g$df, logLik = g$logLik, aic = g$AIC)
}

# The printed quantities that differ by more than `tol` (relative) between two fits; coefficients are compared by name,
# over the names both fits have.
qz_moved <- function(a, b, tol = 1e-6) {
  na <- qz_nums(a)
  nb <- qz_nums(b)
  rel <- function(x, y) {
    if (is.na(x) || is.na(y)) return(0)
    abs(x - y) / max(abs(x), 1e-8)
  }
  n <- intersect(names(na$est), names(nb$est))
  moved <- c(
    est = max(abs(na$est[n] - nb$est[n]) / pmax(abs(na$est[n]), 1e-8)) > tol,
    se = max(abs(na$se[n] - nb$se[n]) / pmax(na$se[n], 1e-8)) > tol,
    chisq = rel(na$chisq, nb$chisq) > tol, df = !is.na(na$df) && !is.na(nb$df) && na$df != nb$df,
    logLik = rel(na$logLik, nb$logLik) > tol
  )
  names(moved)[moved]
}

qz_fit <- function(model, data, ...) suppressMessages(suppressWarnings(fit_sem(model, data, ...)))
qz_can <- function(fit, setting) {
  tab <- medfit:::.sem_settings_table(fit)
  tab$can_change[tab$setting == setting]
}

# one latent variable: the observed and the expected information differ at the estimate
qz_cfa_data <- function() {
  withr::local_seed(6)
  n <- 300L
  l <- stats::rnorm(n)
  x <- stats::rnorm(n)
  data.frame(y1 = l + 0.5 * x + stats::rnorm(n), y2 = 0.8 * l + stats::rnorm(n), y3 = 0.7 * l + stats::rnorm(n),
             y4 = 0.6 * l + stats::rnorm(n), X = x)
}
qz_cfa <- "F =~ y1 + y2 + y3 + y4\nF ~ X"

test_that("mean structure: saturated means move nothing, restricted intercepts move the fit", {
  d <- ss_data()
  expect_identical(qz_moved(qz_fit(ss_model, d, meanstructure = TRUE), qz_fit(ss_model, d, meanstructure = FALSE)),
                   character())
  expect_false(qz_can(qz_fit(ss_model, d), "mean structure"))
  free <- qz_fit(paste0(ss_model, "\nM ~ 1"), d)
  expect_false(qz_can(free, "mean structure")) # a free, unconstrained intercept is saturated
  fixed <- qz_fit(paste0(ss_model, "\nM ~ 0*1"), d)
  expect_true(all(c("est", "df", "logLik") %in% qz_moved(fixed, qz_fit(ss_model, d))))
  expect_true(qz_can(fixed, "mean structure"))
  tied <- qz_fit(paste0(ss_model, "\nM ~ a1*1\nY ~ a2*1\na1 == a2"), d)
  expect_true(qz_can(tied, "mean structure"))
  expect_true(all(c("est", "logLik") %in% qz_moved(tied, qz_fit(ss_model, d))))
})

test_that("information: no-op where the matrices coincide, a real change with a latent variable or first-order", {
  d <- ss_data()
  for (est in c("ML", "MLR")) {
    a <- qz_fit(ss_model, d, estimator = est, information = "observed")
    b <- qz_fit(ss_model, d, estimator = est, information = "expected")
    expect_identical(qz_moved(a, b), character(), info = est)
    expect_false(qz_can(a, "information"), info = est)
  }
  cd <- qz_cfa_data()
  a <- qz_fit(qz_cfa, cd, information = "observed")
  b <- qz_fit(qz_cfa, cd, information = "expected")
  expect_identical(qz_moved(a, b), "se")
  expect_true(qz_can(a, "information"))
  mlf <- qz_fit(ss_model, d, estimator = "MLF")
  expect_true("se" %in% qz_moved(mlf, qz_fit(ss_model, d)))
  expect_true(qz_can(mlf, "information"))
})

test_that("std. errors and test statistic: a robust estimator moves the standard errors and the scaled test", {
  d <- ss_data()
  ml <- qz_fit(ss_model, d)
  mlr <- qz_fit(ss_model, d, estimator = "MLR")
  expect_identical(qz_moved(ml, mlr), "se")
  expect_true(qz_can(mlr, "std. errors"))
  g <- generics::glance(mlr)
  expect_false(isTRUE(all.equal(g$chisq, g$chisq_scaled)) && g$df > 0) # df 0 here: no test to scale
  over <- qz_fit("M ~ a*X + C\nY ~ b*M + C + 0*X", d, estimator = "MLR")
  g2 <- generics::glance(over)
  expect_gt(abs(g2$chisq - g2$chisq_scaled), 1e-6)
  expect_true(qz_can(over, "test statistic"))
})

test_that("missing data: FIML on complete rows moves nothing, on incomplete rows it moves the estimates", {
  d <- ss_data()
  m <- "M ~ X\nY ~ M + X"
  fiml <- qz_fit(m, d, missing = "fiml", fixed_x = FALSE)
  expect_identical(qz_moved(fiml, qz_fit(m, d, fixed_x = FALSE)), character())
  expect_false(qz_can(fiml, "missing data"))
  expect_false(qz_can(fiml, "information"))
  dm <- d
  dm$M[c(5, 40, 90, 100, 120)] <- NA
  dm$Y[c(12, 60, 150)] <- NA
  inc <- qz_fit(m, dm, missing = "fiml", fixed_x = FALSE)
  expect_true("est" %in% qz_moved(inc, qz_fit(m, dm, fixed_x = FALSE)))
  expect_true(qz_can(inc, "missing data"))
  expect_true(qz_can(inc, "information"))
})

test_that("fixed_x: a likelihood-tier setting on complete data, an inference-tier one when FIML meets missing x", {
  d <- ss_data()
  on <- qz_fit(ss_model, d, fixed_x = TRUE)
  off <- qz_fit(ss_model, d, fixed_x = FALSE)
  expect_identical(qz_moved(on, off), "logLik")
  tab <- medfit:::.sem_settings_table(off)
  expect_identical(tab$tier[tab$setting %in% c("fixed_x", "logLik basis")], c(2L, 2L))
  expect_identical(medfit:::.sem_settings_flagged(tab)$setting, c("fixed_x", "logLik basis"))
  m <- "M ~ X\nY ~ M + X"
  dx <- d
  dx$X[c(3, 30, 77, 150)] <- NA
  fx <- qz_fit(m, dx, missing = "fiml", fixed_x = FALSE)
  # lavaan's default drops the rows with a missing x (fixed.x = TRUE, listwise): the estimates differ
  expect_true("est" %in% qz_moved(fx, qz_fit(m, dx)))
  tabx <- medfit:::.sem_settings_table(fx)
  expect_identical(tabx$tier[tabx$setting == "fixed_x"], 1L)
  expect_identical(medfit:::.sem_settings_flagged(tabx)$setting, c("information", "missing data", "fixed_x"))
  # missing values only in M: fixed_x stays a likelihood-tier item
  dm <- d
  dm$M[c(5, 40, 90)] <- NA
  tabm <- medfit:::.sem_settings_table(qz_fit(m, dm, missing = "fiml", fixed_x = FALSE))
  expect_identical(tabm$tier[tabm$setting == "fixed_x"], 2L)
})

test_that("planted defect: a no-op setting that qualifies puts a note on the default fit", {
  quiet <- function() nrow(medfit:::.sem_settings_flagged(medfit:::.sem_settings_table(ss_cases()$ml))) == 0L
  expect_true(quiet())
  testthat::local_mocked_bindings(
    .sem_settings_can_change = function(f, u) stats::setNames(rep(TRUE, 8L), medfit:::.sem_settings_ids),
    .package = "medfit"
  )
  expect_false(quiet())
})
