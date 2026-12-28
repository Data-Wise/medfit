# Issue 670: anova, AIC and BIC of several fits compared two native two-level fits fitted to different data (a
# different cluster partition, other retained rows, another observed set) and tested swapped or dropped level
# restrictions: the two-level RAM has no top-level `obs`, so the same-data helpers read NULL, and the nesting keys
# carry no level. Stage 1 refused every multi-fit comparison that involves a native two-level fit, with the existing
# `medfit_error_twolevel_unsupported`; single-fit AIC(), BIC() and logLik() and every single-level comparison stay.
# Issue 708 lifts the refusal for native two-level fits compared with each other: stage S2a for information criteria
# (test-twolevel-native-compare.R), stage S2b for anova() (test-twolevel-native-anova-lr.R), both behind the same-data
# checks (the new class `medfit_error_twolevel_incomparable`, a child of `_unsupported`, with a `check` field). A mixed
# call (a single-level fit, another class, a logLik()) keeps the plain `_unsupported` refusal, so this file pins the
# refusals; the passing cases are in the two files above.
# The same-data statistic is correct (hand -2 * delta logLik = lavaan lavTestLRT = 1.5762, p = .2093).

tla_frag <- "is not available for a native two-level fit"
tla_cls <- "medfit_error_twolevel_unsupported"
tla_c <- "\n  a_w == a_b\n"
# stable fragments of the comparison hint (R/sem-mbco.R) and of the default per-level-effects hint
tla_hint <- "use mbco_sem() or twolevel_equal_indirect()"
tla_hint_head <-
  "a native two-level fit is compared only with other native two-level fits of the same rows and clusters"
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

# AIC(), BIC() and anova() of two-level fits are checked, not refused (#708): the refusal is the child class with its
# check; `prefix` is the operation's own
tla_expect_incomparable <- function(expr, check, prefix = "AIC() or BIC() of several fits: ") {
  err <- tryCatch({
    expr
    NULL
  }, error = function(e) e)
  expect_s3_class(err, "medfit_error_twolevel_incomparable")
  expect_s3_class(err, tla_cls)
  expect_identical(err$check, check)
  expect_identical(substr(conditionMessage(err), 1L, nchar(prefix)), prefix)
  invisible(err)
}
# nolint end

test_that("the issue's reproduction (merged clusters) is refused by anova(), AIC() and BIC()", {
  fit0 <- tla_fit()
  fitm <- tla_fit(paste0(tl_lavaan_model, tla_c), tla_merged())
  tla_expect_incomparable(anova(fit0, fitm), "partition", "anova(): ")
  tla_expect_incomparable(AIC(fit0, fitm), "partition")
  tla_expect_incomparable(BIC(fit0, fitm), "partition")
})

test_that("two rows that swap clusters (same labels, sizes and data) are refused", {
  fit0 <- tla_fit()
  d <- tla_data()
  d$cluster[c(1L, 7L)] <- tla_data()$cluster[c(7L, 1L)]
  fits <- tla_fit(paste0(tl_lavaan_model, tla_c), d)
  tla_expect_incomparable(anova(fit0, fits), "partition", "anova(): ")
  tla_expect_incomparable(AIC(fit0, fits), "partition")
})

test_that("swapped level-specific restrictions are refused", {
  d <- tla_data()
  # F fixes the level-1 direct effect; R fixes the level-2 mediator and direct slopes and frees the level-1 one
  f_full <- tla_fit("level: 1\n  M ~ a_w*X\n  Y ~ b_w*M + 0*X\nlevel: 2\n  M ~ a_b*X\n  Y ~ b_b*M + cp_b*X\n", d)
  f_restr <- tla_fit("level: 1\n  M ~ a_w*X\n  Y ~ b_w*M + cp_w*X\nlevel: 2\n  M ~ a_b*X\n  Y ~ 0*M + 0*X\n", d)
  tla_expect_incomparable(anova(f_full, f_restr), "nesting", "anova(): ")
  tla_expect_incomparable(anova(f_restr, f_full), "nesting", "anova(): ")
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
  tla_expect_incomparable(anova(f_tie, f_sep), "nesting", "anova(): ")
  tla_expect_incomparable(anova(f_sep, f_tie), "nesting", "anova(): ")
})

test_that("fits with the same n but different retained rows are refused", {
  d_a <- tla_data()
  d_a$Y[1L] <- NA
  d_b <- tla_data()
  d_b$Y[2L] <- NA
  f_a <- suppressWarnings(tla_fit(tl_lavaan_model, d_a))
  f_b <- suppressWarnings(tla_fit(paste0(tl_lavaan_model, tla_c), d_b))
  expect_identical(f_a@n_obs, f_b@n_obs)
  tla_expect_incomparable(anova(f_a, f_b), "data", "anova(): ")
  tla_expect_incomparable(BIC(f_a, f_b), "data")
})

test_that("AIC() across different observed sets is refused", {
  # a fixed seed makes the extra observed column, and so the fit, the same on every run; the caller's RNG state
  # is restored when the test ends
  withr::local_seed(670L)
  d <- tla_data()
  d$W <- stats::ave(stats::rnorm(nrow(d)), d$cluster)
  f_w <- tla_fit(paste0(tl_lavaan_model, "  W ~ X\n"), d)
  fit0 <- tla_fit()
  tla_expect_incomparable(AIC(f_w, fit0), "observed")
  tla_expect_incomparable(AIC(fit0, f_w), "observed")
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

test_that("a valid same-data pair is compared by anova() (S2b), AIC() and BIC() (S2a)", {
  fit0 <- tla_fit()
  fitc <- tla_fit(paste0(tl_lavaan_model, tla_c))
  expect_equal(anova(fit0, fitc)[["Chisq diff"]][2L], 1.576246, tolerance = 1e-6)
  expect_identical(names(AIC(fit0, fitc)), c("df", "AIC"))
  expect_identical(names(BIC(fit0, fitc)), c("df", "BIC"))
  # the same statistic from the log-likelihoods
  expect_equal(-2 * (as.numeric(logLik(fitc)) - as.numeric(logLik(fit0))), 1.576246, tolerance = 1e-6)
})

test_that("a lone two-level fit passed to anova() gets the 'at least two fits' error of the single-level test", {
  err <- tryCatch(anova(tla_fit()), error = function(e) e)
  expect_s3_class(err, "error")
  expect_false(inherits(err, tla_cls))
  expect_match(conditionMessage(err), "needs at least two fits", fixed = TRUE)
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

test_that("the mixed-call refusals of anova(), AIC() and BIC() carry the comparison hint; compare_lr() the default", {
  fit0 <- tla_fit()
  # a mixed pair (a single-level fit beside a two-level one); a valid two-level pair is compared, not refused
  fs <- fit_sem("M ~ X\nY ~ M + X", tla_data(), fixed_x = FALSE)
  for (err in list(
    tryCatch(anova(fit0, fs), error = function(e) e),
    tryCatch(AIC(fit0, fs), error = function(e) e),
    tryCatch(BIC(fit0, fs), error = function(e) e)
  )) {
    expect_s3_class(err, tla_cls)
    expect_match(conditionMessage(err), tla_hint, fixed = TRUE)
    expect_match(conditionMessage(err), tla_hint_head, fixed = TRUE)
    expect_false(grepl("fit yet", conditionMessage(err), fixed = TRUE))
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

# F3 (#670 follow-up): logLik(<SEMFit>) carries a `medfit_basis` attribute (two-level flag, sorted fixed set, n,
# cluster-partition codes) that AIC() and BIC() read when a logLik is passed as a later argument next to a SEMFit.
# The attribute is not the estimator or se_type: an ML and a robust fit of the same data keep identical logLik().
tla_basis_fx <- function(fixed_x, d = tla_data()) fit_sem("M ~ X\nY ~ M + X", d, fixed_x = fixed_x)

# the refusal text starts with the operation prefix; the hint repeats "AIC()" and "BIC()", so anchor the check
tla_expect_basis_twolevel <- function(expr) tla_expect_refused(expr, "AIC()")

test_that("B1: AIC() and BIC() of a SEMFit and the logLik of a two-level fit are refused with the two-level class", {
  fit0 <- tla_fit()
  fs <- tla_basis_fx(FALSE)
  tla_expect_basis_twolevel(AIC(fs, logLik(fit0)))
  tla_expect_refused(BIC(fs, logLik(fit0)), "BIC()")
  tla_expect_basis_twolevel(AIC(fs, logLik(fs), logLik(fit0)))
  # the same text as the fit-argument refusal, hint included
  err <- tryCatch(AIC(fs, logLik(fit0)), error = function(e) e)
  expect_match(conditionMessage(err), tla_hint, fixed = TRUE)
})

test_that("B2: AIC() and BIC() of a SEMFit and a logLik with another fixed_x set are refused", {
  fs <- tla_basis_fx(FALSE)
  fs1 <- tla_basis_fx(TRUE)
  for (err in list(
    tryCatch(AIC(fs, logLik(fs1)), error = function(e) e),
    tryCatch(BIC(fs, logLik(fs1)), error = function(e) e)
  )) {
    expect_s3_class(err, "error")
    expect_match(conditionMessage(err), "the fits have different `fixed_x` sets", fixed = TRUE)
  }
  # the same fixed set passes, and the table is the one the fits give
  ok <- AIC(fs, logLik(tla_basis_fx(FALSE)))
  expect_equal(ok$AIC, c(AIC(fs), AIC(fs)), ignore_attr = TRUE)
  # a fixed_x SEMFit next to any logLik keeps its older refusal (a conditional likelihood and another class),
  # whatever the logLik's own fixed set
  expect_error(AIC(fs1, logLik(tla_basis_fx(TRUE))), "conditional likelihood and cannot be compared", fixed = TRUE)
  expect_error(AIC(fs1, logLik(fs)), "conditional likelihood and cannot be compared", fixed = TRUE)
})

test_that("a plain stats logLik (no medfit_basis) next to a SEMFit keeps its behavior", {
  d <- tla_data()
  fs <- tla_basis_fx(FALSE)
  ll <- stats::logLik(stats::lm(Y ~ X, d))
  expect_null(attr(ll, "medfit_basis"))
  out <- AIC(fs, ll)
  expect_s3_class(out, "data.frame")
  expect_equal(out$df, c(attr(logLik(fs), "df"), attr(ll, "df")), ignore_attr = TRUE)
  expect_equal(out$AIC[2L], -2 * as.numeric(ll) + 2 * attr(ll, "df"), ignore_attr = TRUE)
  expect_equal(BIC(fs, ll)$BIC[2L], -2 * as.numeric(ll) + log(attr(ll, "nobs")) * attr(ll, "df"),
               ignore_attr = TRUE)
})

test_that("B3: the attribute leaves the single-fit values, df and nobs unchanged", {
  fit0 <- tla_fit()
  ll <- logLik(fit0)
  # values recorded before the attribute existed
  expect_equal(as.numeric(ll), -1061.415286, tolerance = 1e-6)
  expect_identical(attr(ll, "df"), 15L)
  expect_identical(attr(ll, "nobs"), 240L)
  expect_equal(AIC(fit0), 2152.8305716, tolerance = 1e-6)
  expect_equal(BIC(fit0), 2205.0401554, tolerance = 1e-6)
  expect_equal(glance(fit0)$logLik, -1061.415286, tolerance = 1e-6)
  # and against the single-fit formula on the same session's value
  expect_equal(AIC(fit0), -2 * as.numeric(ll) + 2 * attr(ll, "df"))
  # the single-level fixed_x fit, same
  fs1 <- tla_basis_fx(TRUE)
  expect_equal(as.numeric(logLik(fs1)), -758.895809024, tolerance = 1e-6)
  expect_identical(attr(logLik(fs1), "df"), 7L)
  # the default print and as.numeric do not show the attribute
  expect_false(grepl("medfit_basis", paste(utils::capture.output(print(ll)), collapse = "\n"), fixed = TRUE))
  expect_null(attributes(as.numeric(ll)))
})

test_that("B4: the basis partition is the cluster codes and differs for merged clusters", {
  fit0 <- tla_fit()
  fitm <- tla_fit(paste0(tl_lavaan_model, tla_c), tla_merged())
  b0 <- attr(logLik(fit0), "medfit_basis")
  bm <- attr(logLik(fitm), "medfit_basis")
  ids <- fit0@internals$cluster_ids
  expect_identical(b0$partition, match(ids, unique(ids)))
  expect_true(b0$twolevel)
  expect_identical(b0$fixed_x, character())
  expect_identical(b0$n_obs, 240L)
  expect_false(identical(b0$partition, bm$partition))
  expect_identical(bm$partition, match(fitm@internals$cluster_ids, unique(fitm@internals$cluster_ids)))
  # single-level: no partition, flagged single-level, fixed set sorted
  b1 <- attr(logLik(tla_basis_fx(TRUE)), "medfit_basis")
  expect_false(b1$twolevel)
  expect_null(b1$partition)
  expect_identical(b1$fixed_x, "X")
  # the fixed set is stored sorted: name two fixed variables in unsorted order
  withr::local_seed(707L)
  d <- tla_data()
  d$C <- stats::rnorm(nrow(d))
  f2 <- fit_sem("M ~ X + C\nY ~ M + X", d, fixed_x = c("X", "C"))
  expect_identical(attr(logLik(f2), "medfit_basis")$fixed_x, c("C", "X"))
})

test_that("B5: the basis carries no estimator, so an ML and a robust fit of the same data keep identical logLik()", {
  d <- tla_data()
  ml <- fit_sem("M ~ X\nY ~ M + X", d, fixed_x = FALSE)
  mlm <- fit_sem("M ~ X\nY ~ M + X", d, fixed_x = FALSE, estimator = "MLM")
  expect_identical(logLik(mlm), logLik(ml))
  expect_identical(attr(logLik(mlm), "medfit_basis"), attr(logLik(ml), "medfit_basis"))
})

test_that("the bounded-FIML branch of logLik() carries the basis too", {
  ff <- tla_fiml_fit("M ~ X\nY ~ M + X")
  b <- attr(logLik(ff), "medfit_basis")
  expect_false(is.null(b))
  expect_false(b$twolevel)
  expect_null(b$partition)
  expect_identical(b$fixed_x, character())
  expect_identical(b$n_obs, attr(logLik(ff), "nobs"))
  expect_identical(b$n_obs, as.integer(nrow(tla_data())))
})

test_that("guard order: an input that errored before keeps its exact error (FIML other class, product observed)", {
  d <- tla_data()
  fs <- tla_basis_fx(FALSE)
  fs1 <- tla_basis_fx(TRUE)
  ff <- tla_fiml_fit("M ~ X\nY ~ M + X")
  # a FIML fit with a logLik of another fixed set: the FIML refusal, as with any other logLik
  msg_plain <- tryCatch(AIC(ff, stats::logLik(stats::lm(Y ~ X, d))), error = conditionMessage)
  msg_fx <- tryCatch(AIC(ff, logLik(fs1)), error = conditionMessage)
  expect_match(msg_fx, "FIML likelihood comparisons require supported SEMFit contexts", fixed = TRUE)
  expect_false(grepl("different `fixed_x` sets", msg_fx, fixed = TRUE))
  expect_identical(sub("logLik\\(fs1\\)", "X", msg_fx), sub("stats::logLik\\(.*\\)$", "X", msg_plain))
  # two fits over different observed variables (a product) plus a logLik of another fixed set: the classed
  # product-observed refusal, not the unclassed fixed_x one
  # the two expected product notices (model test not valid, se_type = "model" with a product) are not under test
  fp <- suppressWarnings(fit_sem("M ~ X\nY ~ M + X + X:M", d, fixed_x = FALSE))
  err <- tryCatch(AIC(fs, fp, logLik(fs1)), error = function(e) e)
  expect_s3_class(err, "medfit_error_product_observed")
})

test_that("a forged or malformed medfit_basis is ignored without error", {
  fs <- tla_basis_fx(FALSE)
  base <- logLik(fs)
  # not a list
  for (junk in list("junk", 1:3, NA, TRUE)) {
    ll <- base
    attr(ll, "medfit_basis") <- junk
    expect_no_error(out <- AIC(fs, ll))
    expect_s3_class(out, "data.frame")
  }
  # a list with fixed_x NULL is the empty set: no spurious fixed_x refusal against a free fit
  ll <- base
  attr(ll, "medfit_basis") <- list(twolevel = FALSE, fixed_x = NULL, n_obs = 240L, partition = NULL)
  expect_no_error(out <- BIC(fs, ll))
  expect_s3_class(out, "data.frame")
  # a list without any field
  attr(ll, "medfit_basis") <- list()
  expect_no_error(AIC(fs, ll))
  # a partial name does not match (exact lookup): `medfit_basis_x` is not the basis. Built on a logLik with no
  # `medfit_basis` of its own (an exact attribute would win over a partial match and make this vacuous)
  ll <- stats::logLik(stats::lm(Y ~ X, tla_data()))
  expect_null(attr(ll, "medfit_basis", exact = TRUE))
  attr(ll, "medfit_basis_x") <- list(twolevel = TRUE, fixed_x = character())
  expect_s3_class(AIC(fs, ll), "data.frame")
})

test_that("a two-level object without cluster ids gives no partition", {
  fit0 <- tla_fit()
  fit0@internals$cluster_ids <- NULL
  expect_null(attr(logLik(fit0), "medfit_basis")$partition)
})
