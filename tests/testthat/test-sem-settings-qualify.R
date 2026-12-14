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
qz_moved_nums <- function(na, nb, tol = 1e-6) {
  rel <- function(x, y) {
    if (is.na(x) || is.na(y)) return(0)
    abs(x - y) / max(abs(x), 1e-8)
  }
  # Allow for cancellation in the ML discrepancy only when both zero-df fits have near-zero chi-square.
  tiny <- function(x) !is.na(x) && abs(x) <= 1e-10
  roundoff <- isTRUE(na$df == 0) && isTRUE(nb$df == 0) && tiny(na$chisq) && tiny(nb$chisq)
  n <- intersect(names(na$est), names(nb$est))
  moved <- c(
    est = max(abs(na$est[n] - nb$est[n]) / pmax(abs(na$est[n]), 1e-8)) > tol,
    se = max(abs(na$se[n] - nb$se[n]) / pmax(na$se[n], 1e-8)) > tol,
    chisq = !roundoff && rel(na$chisq, nb$chisq) > tol,
    df = !is.na(na$df) && !is.na(nb$df) && na$df != nb$df,
    logLik = rel(na$logLik, nb$logLik) > tol
  )
  names(moved)[moved]
}
qz_moved <- function(a, b, tol = 1e-6) qz_moved_nums(qz_nums(a), qz_nums(b), tol)

qz_fit <- function(model, data, ...) suppressMessages(suppressWarnings(fit_sem(model, data, ...)))
qz_can <- function(fit, setting) {
  tab <- medfit:::.sem_settings_table(fit)
  tab$can_change[tab$setting == setting]
}

test_that("only near-zero chi-square in two zero-df fits gets an absolute tolerance", {
  syn <- function(chisq, df, log_lik = -10) {
    list(est = c(a = 1, b = 2), se = c(a = 0.1, b = 0.2), chisq = chisq, df = df, logLik = log_lik)
  }
  both <- function(x, y) list(qz_moved_nums(x, y), qz_moved_nums(y, x)) # both directions
  for (r in both(syn(0, 0), syn(1e-10, 0))) expect_identical(r, character())
  for (r in both(syn(0, 0), syn(1e-11, 1))) expect_identical(r, c("chisq", "df"))
  for (r in both(syn(0, 1), syn(1e-11, 1))) expect_identical(r, "chisq")
  for (r in both(syn(0, 0), syn(1e-9, 0))) expect_identical(r, "chisq")
  for (r in both(syn(0, 0), syn(1e-11, 0, log_lik = -11))) expect_identical(r, "logLik")
  for (r in both(syn(NA_real_, NA_real_), syn(1e-11, 0))) expect_identical(r, character())
  for (r in both(syn(0, NA_real_), syn(1e-11, 0))) expect_identical(r, "chisq")
  for (r in both(syn(10, 3), syn(10 * (1 + 1e-5), 3))) expect_identical(r, "chisq")
  expect_identical(qz_moved_nums(syn(10, 3), syn(10 * (1 + 1e-8), 3)), character())
})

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

test_that("information: no-op where the matrices coincide, a real change with first-order information", {
  d <- ss_data()
  for (est in c("ML", "MLR")) {
    a <- qz_fit(ss_model, d, estimator = est, information = "observed")
    b <- qz_fit(ss_model, d, estimator = est, information = "expected")
    expect_identical(qz_moved(a, b), character(), info = est)
    expect_false(qz_can(a, "information"), info = est)
  }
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
  # a saturated fit (0 df) has no model test: the scaled statistic equals the plain one, so it cannot change a number
  expect_identical(mlr@df, 0)
  g <- generics::glance(mlr)
  expect_equal(g$chisq_scaled, g$chisq)
  expect_false(qz_can(mlr, "test statistic"))
  over <- qz_fit("M ~ a*X + C\nY ~ b*M + C + 0*X", d, estimator = "MLR")
  g2 <- generics::glance(over)
  expect_gt(over@df, 0)
  expect_gt(abs(g2$chisq - g2$chisq_scaled), 1e-6)
  expect_true(qz_can(over, "test statistic"))
})

test_that("planted defect: a test-statistic rule that ignores the degrees of freedom is caught", {
  sat <- function() {
    qz_can(qz_fit(ss_model, ss_data(), estimator = "MLR"), "test statistic")
  }
  expect_false(sat())
  testthat::local_mocked_bindings(
    .sem_settings_can_change = function(f, u) {
      out <- stats::setNames(rep(TRUE, 8L), medfit:::.sem_settings_ids)
      out[["test statistic"]] <- !identical(u$test, "n/a") # the defect: no `df > 0`
      out
    },
    .package = "medfit"
  )
  expect_true(sat())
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
  quiet <- function() {
    nrow(medfit:::.sem_settings_flagged(medfit:::.sem_settings_table(qz_fit(ss_model, ss_data())))) == 0L
  }
  expect_true(quiet())
  testthat::local_mocked_bindings(
    .sem_settings_can_change = function(f, u) stats::setNames(rep(TRUE, 8L), medfit:::.sem_settings_ids),
    .package = "medfit"
  )
  expect_false(quiet())
})

# A product with an endogenous factor: lavaan models the product column (free variance) instead of holding it fixed, so
# its log likelihood is not comparable with ours (measured against lavaan in test-sem-settings-lavaan-probe.R). The
# registry flags the logLik basis and the fixed set for that kind of fit only.
qz_ll_flags <- function() {
  d <- ss_data()
  fit <- function(model) {
    tab <- medfit:::.sem_settings_table(qz_fit(model, d, se_type = "sandwich"))
    c(fixed_x = tab$qualifies[tab$setting == "fixed_x"], logLik = tab$qualifies[tab$setting == "logLik basis"])
  }
  rbind(none = fit("M ~ X\nY ~ M + X + C"), exogenous = fit("M ~ X\nY ~ M + X + C + X:C"),
        endogenous = fit("M ~ X\nY ~ M + X + C + M:X"))
}

test_that("logLik comparability: flagged for a product with an endogenous factor, never for the other fits", {
  flags <- qz_ll_flags()
  expect_identical(flags[, "logLik"], c(none = FALSE, exogenous = FALSE, endogenous = TRUE))
  expect_identical(flags[, "fixed_x"], c(none = FALSE, exogenous = FALSE, endogenous = TRUE))
  fit <- qz_fit("M ~ X\nY ~ M + X + C + M:X", ss_data(), se_type = "sandwich")
  tab <- medfit:::.sem_settings_table(fit)
  expect_identical(tab$tier[tab$setting %in% c("fixed_x", "logLik basis")], c(2L, 2L))
  expect_identical(tab$lavaan[tab$setting == "fixed_x"], "X, C") # lavaan does not fix the product column M:X
  expect_identical(tab$used[tab$setting == "fixed_x"], "X, C, M:X")
  expect_identical(tab$note[tab$setting == "logLik basis"], "not comparable")
  expect_match(gsub("\\s+", " ", paste(medfit:::.sem_settings_block(tab), collapse = " ")),
               paste("lavaan models the product M:X instead of holding it fixed, so logLik, AIC, BIC and",
                     "likelihood-ratio tests"),
               fixed = TRUE)
  # the same fit without the product, and the exogenous product, say nothing about it
  for (m in c("M ~ X\nY ~ M + X + C", "M ~ X\nY ~ M + X + C + X:C")) {
    tab0 <- medfit:::.sem_settings_table(qz_fit(m, ss_data(), se_type = "sandwich"))
    block <- paste(medfit:::.sem_settings_block(tab0), collapse = " ")
    expect_false(grepl("lavaan models the product", block, fixed = TRUE), info = m)
  }
})

test_that("planted defect: a flag that shows for an exogenous product, or vanishes for an endogenous one, is caught", {
  want <- qz_ll_flags()[, "logLik"]
  expect_identical(want, c(none = FALSE, exogenous = FALSE, endogenous = TRUE))
  testthat::local_mocked_bindings(
    .sem_settings_endo_products = function(tab) unique(tab$rhs[tab$op == "~" & grepl(":", tab$rhs, fixed = TRUE)]),
    .package = "medfit"
  )
  expect_true(qz_ll_flags()[["exogenous", "logLik"]]) # the defect: every product counts as endogenous
  testthat::local_mocked_bindings(.sem_settings_endo_products = function(tab) character(), .package = "medfit")
  expect_false(qz_ll_flags()[["endogenous", "logLik"]]) # the defect: the endogenous product is not seen
})

# The wording follows the case. The product sentence ("lavaan models the product ... instead of holding it fixed")
# is true only when our fit holds the product fixed; a fit that models it too (a fixed_x subset without the product,
# or fixed_x = FALSE) still differs from lavaan's default in the fixed set and the logLik basis, and the table says
# so, without that sentence. The tier-2 sentence about standard errors is "unchanged under observed information"
# with an endogenous product (lavaan's default, expected, information gives other ones there) and the plain claim
# otherwise.
test_that("the product sentence and the standard-error wording follow the fit", {
  d <- ss_data()
  block <- function(model, ...) {
    tab <- medfit:::.sem_settings_table(qz_fit(model, d, ...))
    list(tab = tab, text = gsub("\\s+", " ", paste(medfit:::.sem_settings_block(tab), collapse = " ")))
  }
  m4 <- "M ~ X + C\nY ~ M + X + C + M:X"
  fixed <- block(m4)
  expect_match(fixed$text, "lavaan models the product M:X instead of holding it fixed", fixed = TRUE)
  expect_match(fixed$text, "the standard errors are not changed under observed information", fixed = TRUE)
  expect_false(grepl("paths and standard errors are not changed", fixed$text, fixed = TRUE))
  for (args in list(list(fixed_x = "X"), list(fixed_x = FALSE))) {
    b <- do.call(block, c(list(m4), args))
    # the rows stay truthful: our likelihood differs from lavaan's default (other variables are fixed there) ...
    expect_true(all(b$tab$qualifies[b$tab$setting %in% c("fixed_x", "logLik basis")]))
    # ... but the product is not held fixed here, so the sentence about lavaan modeling it instead is not said; the
    # likelihoods still differ (lavaan has no covariance between the fixed exogenous variables and the product column)
    expect_false(grepl("instead of holding it fixed", b$text, fixed = TRUE))
    expect_match(b$text, "without a covariance to the fixed exogenous variables", fixed = TRUE)
    expect_match(b$text, "the standard errors are not changed under observed information", fixed = TRUE)
  }
  # no product: the plain tier-2 sentence
  plain <- block("M ~ X + C\nY ~ M + X + C", fixed_x = FALSE)
  expect_match(plain$text, "paths and standard errors are not changed by these settings", fixed = TRUE)
  expect_false(grepl("under observed information", plain$text, fixed = TRUE))
})

test_that("an indicator that is also a regression target is endogenous; a measurement-only one is not", {
  withr::local_seed(5)
  n <- 300L
  x <- stats::rnorm(n)
  eta <- 0.6 * x + stats::rnorm(n)
  d <- data.frame(X = x, i1 = eta + 0.4 * x + stats::rnorm(n, sd = 0.7), i2 = 0.8 * eta + stats::rnorm(n, sd = 0.6),
                  i3 = 1.1 * eta + stats::rnorm(n, sd = 0.8))
  d$Y <- 0.5 * eta + 0.1 * x + stats::rnorm(n)
  endo <- function(model) attr(medfit:::.sem_settings_table(qz_fit(model, d)), "endo_products")
  expect_identical(endo("F =~ i1 + i2 + i3\nF ~ X\nY ~ F + X + i1:X"), character())
  expect_identical(endo("F =~ i1 + i2 + i3\nF ~ X\ni1 ~ X\nY ~ F + X + i1:X"), "X:i1")
  tab <- medfit:::.sem_settings_table(qz_fit("F =~ i1 + i2 + i3\nF ~ X\ni1 ~ X\nY ~ F + X + i1:X", d))
  expect_true(all(tab$qualifies[tab$setting %in% c("fixed_x", "logLik basis")]))
  expect_identical(tab$lavaan[tab$setting == "fixed_x"], "X")
})

test_that("a weighted fit gets neither row nor the product sentence", {
  d <- ss_data()
  w <- rep(c(1, 2), length.out = nrow(d))
  tab <- medfit:::.sem_settings_table(qz_fit("M ~ X\nY ~ M + X + C + M:X", d, weights = w, se_type = "sandwich"))
  expect_false(any(tab$qualifies[tab$setting %in% c("fixed_x", "logLik basis")]))
  text <- paste(medfit:::.sem_settings_block(tab), collapse = " ")
  expect_false(grepl("instead of holding it fixed", text, fixed = TRUE))
})

test_that("the settings text stays within 80 columns for the longest product names", {
  d <- ss_data()
  x <- strrep("x", 40L)
  m <- strrep("m", 40L)
  names(d)[names(d) == "X"] <- x
  names(d)[names(d) == "M"] <- m
  fit <- qz_fit(paste0(m, " ~ ", x, "\nY ~ ", m, " + ", x, " + ", m, ":", x), d)
  expect_gte(nchar(paste0(m, ":", x)), 81L)
  tab <- medfit:::.sem_settings_table(fit)
  expect_true(all(tab$qualifies[tab$setting %in% c("fixed_x", "logLik basis")]))
  lines <- c(medfit:::.sem_settings_block(tab), medfit:::.sem_settings_print_line(tab))
  expect_lte(max(nchar(lines)), 80L)
  out <- utils::capture.output(print(summary(fit)))
  block <- out[seq(match("Settings:", out), match("Parameters:", out) - 1L)]
  expect_lte(max(nchar(block)), 80L)
  at <- grep("Differs from lavaan", utils::capture.output(print(fit)))
  expect_length(at, 1L)
})
