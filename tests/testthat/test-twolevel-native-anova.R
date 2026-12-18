skip_if_not_installed("lavaan")

# Issue 670: anova, AIC and BIC of several fits compared two native two-level fits fitted to different data (a
# different cluster partition, other retained rows, another observed set) and tested swapped or dropped level
# restrictions: the two-level RAM has no top-level `obs`, so the same-data helpers read NULL, and the nesting keys
# carry no level. Stage 1 refuses every multi-fit comparison that involves a native two-level fit, with the existing
# `medfit_error_twolevel_unsupported`; single-fit AIC(), BIC() and logLik() and every single-level comparison stay.
# The same-data statistic is correct (hand -2 * delta logLik = lavaan lavTestLRT = 1.5762, p = .2093), so a later
# stage can lift the refusal behind a data, partition and level-aware nesting check.

tla_frag <- "is not available for a native two-level fit yet"
tla_cls <- "medfit_error_twolevel_unsupported"
tla_c <- "\n  a_w == a_b\n"
# stable fragments of the comparison hint (R/sem-mbco.R) and of the default per-level-effects hint
tla_hint <- "use mbco_sem() or twolevel_equal_indirect()"
tla_default_hint <- "use extract_mediation() for the per-level effects"

# nolint start: object_usage_linter. tl_data_balanced() and tl_lavaan_model are in helper-twolevel-likelihood.R;
# expect_*() are testthat functions this file does not attach for the linter.
tla_fit <- function(model = tl_lavaan_model, data = tla_data()) fit_sem(model, data, cluster = "cluster")

tla_data <- function() tl_data_balanced()

# 20 merged clusters: the issue's reproduction
tla_merged <- function() {
  d <- tla_data()
  d$cluster <- (as.integer(factor(d$cluster)) + 1L) %/% 2L
  d
}

# The message starts with the operation's own prefix (R/sem-anova.R, R/methods-aic.R). The comparison hint after it
# also names anova(), AIC() and BIC(), so an unanchored match would pass on the wrong operation.
tla_prefix <- c(
  "anova()" = paste0("anova() ", tla_frag, "; "),
  "AIC()" = paste0("AIC() or BIC() of several fits ", tla_frag, "; "),
  "BIC()" = paste0("AIC() or BIC() of several fits ", tla_frag, "; ")
)

tla_expect_refused <- function(expr, operation) {
  err <- tryCatch({
    expr
    NULL
  }, error = function(e) e)
  expect_s3_class(err, tla_cls)
  if (inherits(err, "condition")) {
    prefix <- tla_prefix[[operation]]
    expect_identical(substr(conditionMessage(err), 1L, nchar(prefix)), prefix)
  }
  invisible(err)
}
# nolint end

test_that("the issue's reproduction (merged clusters) is refused by anova(), AIC() and BIC()", {
  fit0 <- tla_fit()
  fitm <- tla_fit(paste0(tl_lavaan_model, tla_c), tla_merged())
  tla_expect_refused(anova(fit0, fitm), "anova()")
  tla_expect_refused(AIC(fit0, fitm), "AIC()")
  tla_expect_refused(BIC(fit0, fitm), "BIC()")
})

test_that("two rows that swap clusters (same labels, sizes and data) are refused", {
  fit0 <- tla_fit()
  d <- tla_data()
  d$cluster[c(1L, 7L)] <- tla_data()$cluster[c(7L, 1L)]
  fits <- tla_fit(paste0(tl_lavaan_model, tla_c), d)
  tla_expect_refused(anova(fit0, fits), "anova()")
  tla_expect_refused(AIC(fit0, fits), "AIC()")
})

test_that("swapped level-specific restrictions are refused", {
  d <- tla_data()
  # F fixes the level-1 direct effect; R fixes the level-2 mediator and direct slopes and frees the level-1 one
  f_full <- tla_fit("level: 1\n  M ~ a_w*X\n  Y ~ b_w*M + 0*X\nlevel: 2\n  M ~ a_b*X\n  Y ~ b_b*M + cp_b*X\n", d)
  f_restr <- tla_fit("level: 1\n  M ~ a_w*X\n  Y ~ b_w*M + cp_w*X\nlevel: 2\n  M ~ a_b*X\n  Y ~ 0*M + 0*X\n", d)
  tla_expect_refused(anova(f_full, f_restr), "anova()")
  tla_expect_refused(anova(f_restr, f_full), "anova()")
})

test_that("a dropped cross-level label tie is refused", {
  d <- tla_data()
  tied <- "
level: 1
  M ~ a*X
  Y ~ b_w*M + cp_w*X
level: 2
  M ~ a*X
  Y ~ b_b*M + cp_b*X
"
  f_tie <- tla_fit(tied, d)
  f_sep <- tla_fit(paste0(tl_lavaan_model, "\n  cp_w == 0\n  cp_b == 0\n"), d)
  tla_expect_refused(anova(f_tie, f_sep), "anova()")
  tla_expect_refused(anova(f_sep, f_tie), "anova()")
})

test_that("fits with the same n but different retained rows are refused", {
  d_a <- tla_data()
  d_a$Y[1L] <- NA
  d_b <- tla_data()
  d_b$Y[2L] <- NA
  f_a <- suppressWarnings(tla_fit(tl_lavaan_model, d_a))
  f_b <- suppressWarnings(tla_fit(paste0(tl_lavaan_model, tla_c), d_b))
  expect_identical(f_a@n_obs, f_b@n_obs)
  tla_expect_refused(anova(f_a, f_b), "anova()")
  tla_expect_refused(BIC(f_a, f_b), "BIC()")
})

test_that("AIC() across different observed sets is refused", {
  # a fixed seed makes the extra observed column, and so the fit, the same on every run; the caller's RNG state
  # is restored when the test ends
  withr::local_seed(670L)
  d <- tla_data()
  d$W <- stats::ave(stats::rnorm(nrow(d)), d$cluster)
  f_w <- tla_fit(paste0(tl_lavaan_model, "  W ~ X\n"), d)
  fit0 <- tla_fit()
  tla_expect_refused(AIC(f_w, fit0), "AIC()")
  tla_expect_refused(AIC(fit0, f_w), "AIC()")
})

test_that("a single-level and a two-level fit are refused with the two-level class, in either order", {
  d <- tla_data()
  fit0 <- tla_fit()
  fs <- fit_sem("M ~ X\nY ~ M + X", d, fixed_x = FALSE)
  tla_expect_refused(anova(fs, fit0), "anova()")
  tla_expect_refused(anova(fit0, fs), "anova()")
  tla_expect_refused(AIC(fit0, fs), "AIC()")
  tla_expect_refused(AIC(fs, fit0), "AIC()")
  tla_expect_refused(BIC(fit0, fs), "BIC()")
  tla_expect_refused(BIC(fs, fit0), "BIC()")
  # a two-level fit first, a non-SEMFit second: still the two-level refusal (an lm first dispatches to stats, not here)
  fl <- stats::lm(Y ~ X, d)
  tla_expect_refused(anova(fit0, fl), "anova()")
  tla_expect_refused(AIC(fit0, fl), "AIC()")
  # not the product-term class the old accident raised
  err <- tryCatch(AIC(fs, fit0), error = function(e) e)
  expect_false(inherits(err, "medfit_error_product_observed"))
})

test_that("even a valid same-data pair is refused for now (stage 1 scope)", {
  fit0 <- tla_fit()
  fitc <- tla_fit(paste0(tl_lavaan_model, tla_c))
  tla_expect_refused(anova(fit0, fitc), "anova()")
  tla_expect_refused(AIC(fit0, fitc), "AIC()")
  tla_expect_refused(BIC(fit0, fitc), "BIC()")
  # the correct same-data statistic that a later stage can return
  expect_equal(-2 * (as.numeric(logLik(fitc)) - as.numeric(logLik(fit0))), 1.576246, tolerance = 1e-6)
})

test_that("a lone two-level fit passed to anova() is refused, not left to the 'at least two fits' error", {
  tla_expect_refused(anova(tla_fit()), "anova()")
})

test_that("single-fit AIC(), BIC(), logLik(), nobs() and summary() of a two-level fit still work", {
  fit0 <- tla_fit()
  ll <- logLik(fit0)
  expect_equal(AIC(fit0), -2 * as.numeric(ll) + 2 * attr(ll, "df"))
  expect_equal(BIC(fit0), -2 * as.numeric(ll) + log(attr(ll, "nobs")) * attr(ll, "df"))
  expect_equal(nobs(fit0), fit0@n_obs)
  expect_no_error(utils::capture.output(summary(fit0)))
  expect_true(is.finite(glance(fit0)$logLik))
})

test_that("single-level anova(), AIC() and BIC() of several fits are unchanged", {
  d <- tla_data()
  full <- fit_sem("M ~ X\nY ~ M + X", d, fixed_x = FALSE)
  restr <- fit_sem("M ~ X\nY ~ M", d, fixed_x = FALSE)
  an <- anova(restr, full)
  expect_equal(an[["Df diff"]][2L], 1)
  expect_equal(an[["Chisq diff"]][2L], restr@n_obs * (restr@f - full@f), tolerance = 1e-8)
  ai <- AIC(restr, full)
  expect_equal(ai$AIC, c(AIC(restr), AIC(full)), ignore_attr = TRUE)
  bi <- BIC(restr, full)
  expect_equal(bi$BIC, c(BIC(restr), BIC(full)), ignore_attr = TRUE)
})

test_that("the anova(), AIC() and BIC() refusals carry the comparison hint; compare_lr() keeps the default hint", {
  fit0 <- tla_fit()
  fitc <- tla_fit(paste0(tl_lavaan_model, tla_c))
  for (err in list(
    tryCatch(anova(fit0, fitc), error = function(e) e),
    tryCatch(AIC(fit0, fitc), error = function(e) e),
    tryCatch(BIC(fit0, fitc), error = function(e) e)
  )) {
    expect_s3_class(err, tla_cls)
    expect_match(conditionMessage(err), tla_hint, fixed = TRUE)
    expect_false(grepl(tla_default_hint, conditionMessage(err), fixed = TRUE))
  }
  err <- tryCatch(compare_lr(fit0, c("a_w", "b_w")), error = function(e) e)
  expect_s3_class(err, tla_cls)
  expect_match(conditionMessage(err), tla_default_hint, fixed = TRUE)
  expect_false(grepl(tla_hint, conditionMessage(err), fixed = TRUE))
})

# Guard order (#670 follow-up): a native two-level fit paired with a bounded-FIML fit gets the classed two-level
# refusal from anova(), as AIC() and BIC() already do, not the unclassed FIML refusal that used to run first. Two
# single-level bounded-FIML fits keep the FIML refusal.
tla_fiml_fit <- function(model) {
  d <- tla_data()
  d$M[seq(5L, nrow(d), by = 20L)] <- NA_real_
  fit_sem(model, d, missing = "fiml", fixed_x = FALSE)
}

test_that("anova(two-level, bounded FIML) is refused with the two-level class, in either argument order", {
  fit0 <- tla_fit()
  ff <- tla_fiml_fit("M ~ X\nY ~ M + X")
  tla_expect_refused(anova(fit0, ff), "anova()")
  tla_expect_refused(anova(ff, fit0), "anova()")
})

test_that("anova() of two single-level bounded-FIML fits still raises the FIML refusal", {
  ff <- tla_fiml_fit("M ~ X\nY ~ M + X")
  ff2 <- tla_fiml_fit("M ~ X\nY ~ M")
  err <- tryCatch(anova(ff, ff2), error = function(e) e)
  expect_s3_class(err, "error")
  expect_false(inherits(err, tla_cls))
  expect_match(conditionMessage(err), "anova() is not supported for bounded FIML objects", fixed = TRUE)
})
