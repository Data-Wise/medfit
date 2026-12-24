# Issue 708, stage S2a: information criteria of several native two-level fits behind the same-data checks (K1
# estimator and weights, K7 admissibility, K2 observed variables per level, K3 rows, K4 cluster assignment). Spec:
# planning/specs/SPEC-twolevel-comparisons-708-2026-12-18.md (D1 to D5, D8; tests T1 to T4b, T12 to T15, M1, M6, M7).
# Oracles: lavaan AIC()/BIC() on the same models (TL-4, 1e-6 relative) and the O8 hand likelihood of
# helper-twolevel-likelihood.R built from each fit's own table. anova() (S2b) is in test-twolevel-native-anova-lr.R.

tcm_cls <- "medfit_error_twolevel_incomparable"
tcm_parent <- "medfit_error_twolevel_unsupported"
tcm_tie <- "\n  a_w == a_b\n"

# nolint start: object_usage_linter. tl_data_balanced(), tl_lavaan_model and the hand likelihood are in
# helper-twolevel-likelihood.R; expect_*() are testthat functions this file does not attach for the linter.
tcm_data <- function() tl_data_balanced()
tcm_fit <- function(model = tl_lavaan_model, data = tcm_data()) {
  suppressMessages(suppressWarnings(fit_sem(model, data, cluster = "cluster")))
}

# 20 merged clusters: the issue's reproduction
tcm_merged <- function() {
  d <- tcm_data()
  d$cluster <- (as.integer(factor(d$cluster)) + 1L) %/% 2L
  d
}

# a between-only variable (a fixed seed makes the extra column, and so the fit, the same on every run)
tcm_with_w <- function() {
  withr::local_seed(670L, .local_envir = parent.frame())
  d <- tcm_data()
  d$W <- stats::ave(stats::rnorm(nrow(d)), d$cluster)
  d
}

# the same model as tl_lavaan_model with the lines written the other way round at both levels (F25)
tcm_reordered <- "
level: 1
  Y ~ b_w*M + cp_w*X
  M ~ a_w*X
level: 2
  Y ~ b_b*M + cp_b*X
  M ~ a_b*X
"

# the classed error of a call, or NULL
tcm_error <- function(expr) {
  tryCatch({
    expr
    NULL
  }, error = function(e) e)
}

tcm_expect_incomparable <- function(expr, check, fragment = NULL, prefix = "AIC() or BIC() of several fits: ") {
  err <- tcm_error(expr)
  expect_s3_class(err, tcm_cls)
  expect_s3_class(err, tcm_parent)
  expect_identical(err$check, check)
  expect_identical(substr(conditionMessage(err), 1L, nchar(prefix)), prefix)
  if (!is.null(fragment)) expect_match(conditionMessage(err), fragment, fixed = TRUE)
  invisible(err)
}

# a hand-computed log-likelihood from a fit's own estimates: the table rows give the paths and variances of each
# level, tl_sigma() builds the covariances, tl_mu_hat() the profile mean (no package likelihood code)
tcm_hand_loglik <- function(fit, data) {
  tab <- fit@table
  get <- function(lhs, op, rhs, level) tab$est[tab$lhs == lhs & tab$op == op & tab$rhs == rhs & tab$level == level]
  sig <- function(level) {
    tl_sigma(get("M", "~", "X", level), get("Y", "~", "M", level), get("Y", "~", "X", level),
             vx = get("X", "~~", "X", level), vm = get("M", "~~", "M", level), vy = get("Y", "~~", "Y", level))
  }
  st <- tl_stats(data)
  sw <- sig(1L)
  sb <- sig(2L)
  tl_loglik(st, sw, sb, tl_mu_hat(st, sw, sb))
}
# nolint end

test_that("T1: AIC() and BIC() of two native two-level fits on the same rows and clusters return the table", {
  skip_if_not_installed("lavaan")
  d <- tcm_data()
  fit0 <- tcm_fit()
  fitc <- tcm_fit(paste0(tl_lavaan_model, tcm_tie))
  ai <- AIC(fit0, fitc)
  bi <- BIC(fit0, fitc)
  expect_identical(names(ai), c("df", "AIC"))
  expect_identical(names(bi), c("df", "BIC"))
  expect_identical(rownames(ai), c("fit0", "fitc"))
  expect_equal(ai$df, c(15, 14))
  # lavaan oracle on the same two models (TL-4: 1e-6 relative)
  l0 <- tl_fit_lavaan(d)
  lc <- suppressWarnings(lavaan::sem(paste0(tl_lavaan_model, tcm_tie), d, cluster = "cluster", fixed.x = FALSE))
  expect_equal(ai$AIC, c(stats::AIC(l0), stats::AIC(lc)), tolerance = 1e-6)
  expect_equal(bi$BIC, c(stats::BIC(l0), stats::BIC(lc)), tolerance = 1e-6)
  expect_equal(ai$AIC, c(2152.8305716, 2152.4068175), tolerance = 1e-6)
  expect_equal(bi$BIC, c(2205.0401554, 2201.1357624), tolerance = 1e-6)
  # the O8 hand likelihood: AIC = -2 logL + 2 df, BIC = -2 logL + log(n) df, n the level-1 rows
  hand0 <- tcm_hand_loglik(fit0, d)
  expect_equal(ai$AIC[1L], -2 * hand0 + 2 * 15, tolerance = 1e-6)
  expect_equal(bi$BIC[1L], -2 * hand0 + log(240) * 15, tolerance = 1e-6)
  # a single fit is unchanged
  expect_equal(AIC(fit0), ai$AIC[1L])
})

test_that("T1 planted defect: a mutated AIC/BIC computation breaks the lavaan pins", {
  skip_if_not_installed("lavaan")
  fit0 <- tcm_fit()
  fitc <- tcm_fit(paste0(tl_lavaan_model, tcm_tie))
  base <- AIC(fit0, fitc)
  expect_equal(base$AIC, c(2152.8305716, 2152.4068175), tolerance = 1e-6)
  # the sign of the log likelihood, the penalty and the df each go wrong in turn
  for (m in list(c("-2 * vapply", "2 * vapply"), c("penalty(lls) * df", "penalty(lls) * (df - 1)"),
                 c("penalty(lls) * df", "penalty(lls) * 0"))) {
    mutant <- sem_mutate(.sem_ic_values, m[1L], m[2L])
    mutated <- with_mocked_bindings(AIC(fit0, fitc)$AIC, .sem_ic_values = mutant, .package = "medfit")
    expect_failure(expect_equal(mutated, c(2152.8305716, 2152.4068175), tolerance = 1e-6))
  }
})

test_that("T2: merged clusters are refused with the partition check, never ranked", {
  skip_if_not_installed("lavaan")
  fit0 <- tcm_fit()
  fitm <- tcm_fit(paste0(tl_lavaan_model, tcm_tie), tcm_merged())
  tcm_expect_incomparable(AIC(fit0, fitm), "partition", "assign the rows to different clusters")
  tcm_expect_incomparable(BIC(fit0, fitm), "partition", "assign the rows to different clusters")
  # the independent oracle: lavaan says the same pair is not comparable (the sample statistics differ)
  l0 <- tl_fit_lavaan(tcm_data())
  lm <- suppressWarnings(lavaan::sem(paste0(tl_lavaan_model, tcm_tie), tcm_merged(), cluster = "cluster",
                                     fixed.x = FALSE))
  w <- tryCatch(lavaan::lavTestLRT(l0, lm), warning = function(w) conditionMessage(w))
  expect_match(w, "sample statistics differ")
})

test_that("T2 planted defect: K4 replaced by TRUE ranks the merged-cluster pair", {
  fit0 <- tcm_fit()
  fitm <- tcm_fit(paste0(tl_lavaan_model, tcm_tie), tcm_merged())
  mutant <- sem_mutate(.sem_twolevel_same_data, "if (!same_part)", "if (FALSE)")
  local_mocked_bindings(.sem_twolevel_same_data = mutant, .package = "medfit")
  expect_identical(names(AIC(fit0, fitm)), c("df", "AIC"))
})

test_that("T3: two rows that swap clusters are refused by the partition check", {
  fit0 <- tcm_fit()
  d <- tcm_data()
  d$cluster[c(1L, 7L)] <- tcm_data()$cluster[c(7L, 1L)]
  fits <- tcm_fit(tl_lavaan_model, d)
  # the data are identical, only the assignment differs: the codes differ although the labels, sizes and rows match
  expect_false(identical(match(fit0@internals$cluster_ids, unique(fit0@internals$cluster_ids)),
                         match(fits@internals$cluster_ids, unique(fits@internals$cluster_ids))))
  tcm_expect_incomparable(AIC(fit0, fits), "partition", "assign the rows to different clusters")
  tcm_expect_incomparable(BIC(fit0, fits), "partition")
  mutant <- sem_mutate(.sem_twolevel_same_data, "if (!same_part)", "if (FALSE)")
  local_mocked_bindings(.sem_twolevel_same_data = mutant, .package = "medfit")
  expect_identical(names(AIC(fit0, fits)), c("df", "AIC"))
})

test_that("T4: same n, different retained rows, is refused by the data check", {
  d_a <- tcm_data()
  d_a$Y[1L] <- NA
  d_b <- tcm_data()
  d_b$Y[2L] <- NA
  f_a <- tcm_fit(tl_lavaan_model, d_a)
  f_b <- tcm_fit(tl_lavaan_model, d_b)
  expect_identical(f_a@n_obs, f_b@n_obs)
  tcm_expect_incomparable(AIC(f_a, f_b), "data", "were fitted to different data")
  tcm_expect_incomparable(BIC(f_a, f_b), "data")
  mutant <- sem_mutate(.sem_twolevel_same_data, "if (!all(same_data))", "if (FALSE)")
  local_mocked_bindings(.sem_twolevel_same_data = mutant, .package = "medfit")
  expect_identical(names(AIC(f_a, f_b)), c("df", "AIC"))
})

test_that("K3: different numbers of rows are refused by the rows check", {
  d_a <- tcm_data()
  d_a$Y[1L] <- NA
  f_a <- tcm_fit(tl_lavaan_model, d_a)
  fit0 <- tcm_fit()
  expect_false(identical(f_a@n_obs, fit0@n_obs))
  tcm_expect_incomparable(AIC(fit0, f_a), "rows", "different numbers of rows")
})

test_that("T4b: a between-only variable in one fit is refused by the observed-variables check (this order)", {
  f_w <- tcm_fit(paste0(tl_lavaan_model, "  W ~ X\n"), tcm_with_w())
  fit0 <- tcm_fit()
  tcm_expect_incomparable(AIC(fit0, f_w), "observed", "use different observed variables")
  tcm_expect_incomparable(AIC(f_w, fit0), "observed")
  tcm_expect_incomparable(BIC(fit0, f_w), "observed")
  # K2 disabled: K3 indexes both fits by fit0's names (M, X, Y), which f_w also has with equal values: a table
  mutant <- sem_mutate(.sem_twolevel_same_data, "if (!same_obs)", "if (FALSE)")
  local_mocked_bindings(.sem_twolevel_same_data = mutant, .package = "medfit")
  expect_identical(names(AIC(fit0, f_w)), c("df", "AIC"))
})

# Cluster ids that differ below as.character() precision: the likelihood groups rows with factor(), which merges them
# (`.sem_sample_ml2()`), so the K4 codes must follow the same grouping, not the raw values.
tcm_eps_data <- function(merge_exact = FALSE) {
  d <- tcm_data()
  d$cluster <- as.numeric(d$cluster)
  second <- d$cluster == 2
  d$cluster[second] <- if (merge_exact) 1 else 1 + .Machine$double.eps
  d
}

test_that("K4: ids that factor() merges are one cluster: a fit that merged them is refused against one that did not", {
  expect_identical(nlevels(factor(tcm_eps_data()$cluster)), 39L)
  d0 <- tcm_data()
  d0$cluster <- as.numeric(d0$cluster)
  fit0 <- tcm_fit(tl_lavaan_model, d0)
  fite <- tcm_fit(paste0(tl_lavaan_model, tcm_tie), tcm_eps_data())
  # the likelihood of `fite` merged clusters 1 and 2 (39 clusters), so the pair is not comparable
  tcm_expect_incomparable(AIC(fit0, fite), "partition", "assign the rows to different clusters")
  tcm_expect_incomparable(BIC(fite, fit0), "partition")
  # the stored basis agrees with the likelihood's grouping
  expect_identical(length(unique(attr(logLik(fite), "medfit_basis")$partition)), 39L)
})

test_that("K4: the same partition under factor() is comparable whatever the raw ids look like", {
  fite <- tcm_fit(tl_lavaan_model, tcm_eps_data())
  fitx <- tcm_fit(paste0(tl_lavaan_model, tcm_tie), tcm_eps_data(merge_exact = TRUE))
  expect_identical(names(AIC(fite, fitx)), c("df", "AIC"))
  # a pure relabeling of every cluster (same partition) is accepted too
  d <- tcm_data()
  d$cluster <- d$cluster * 10 + 0.5
  expect_identical(names(AIC(tcm_fit(), tcm_fit(tl_lavaan_model, d))), c("df", "AIC"))
})

test_that("K4 planted defect: codes from the raw ids (match(i, unique(i))) accept the merged-cluster pair", {
  d0 <- tcm_data()
  d0$cluster <- as.numeric(d0$cluster)
  fit0 <- tcm_fit(tl_lavaan_model, d0)
  fite <- tcm_fit(paste0(tl_lavaan_model, tcm_tie), tcm_eps_data())
  mutant <- sem_mutate(.sem_twolevel_same_data, ".sem_cluster_codes(i)", "match(i, unique(i))")
  local_mocked_bindings(.sem_twolevel_same_data = mutant, .package = "medfit")
  expect_identical(names(AIC(fit0, fite)), c("df", "AIC"))
})

test_that("K4: a missing or wrong-length cluster assignment is refused as 'no cluster assignment on record'", {
  fit0 <- tcm_fit()
  fitc <- tcm_fit(paste0(tl_lavaan_model, tcm_tie))
  no_ids <- fitc
  no_ids@internals$cluster_ids <- NULL
  tcm_expect_incomparable(AIC(fit0, no_ids), "partition", "'no_ids' has no cluster assignment on record")
  short <- fitc
  short@internals$cluster_ids <- fitc@internals$cluster_ids[-1L]
  tcm_expect_incomparable(AIC(fit0, short), "partition", "has no cluster assignment on record")
})

test_that("T12: K1 refuses weights and a non-ML estimator on a hand-edited fit", {
  fit0 <- tcm_fit()
  fitc <- tcm_fit(paste0(tl_lavaan_model, tcm_tie))
  weighted <- fitc
  weighted@internals$weights <- rep(1, fitc@n_obs)
  tcm_expect_incomparable(AIC(fit0, weighted), "weights", "carries sampling weights")
  robust <- fitc
  robust@diagnostics$estimator <- "MLR"
  tcm_expect_incomparable(AIC(fit0, robust), "estimator", "compared only with the ML likelihood")
  # an ML estimator on record is accepted
  ml <- fitc
  ml@diagnostics$estimator <- "ML"
  expect_identical(names(AIC(fit0, ml)), c("df", "AIC"))
  mutant <- sem_mutate(.sem_twolevel_same_data, "if (length(bad_weights))", "if (FALSE)")
  local_mocked_bindings(.sem_twolevel_same_data = mutant, .package = "medfit")
  # without K1 the table is reached: logLik() itself is the last refusal of a weighted fit (not the comparison class)
  err <- tcm_error(AIC(fit0, weighted))
  expect_false(inherits(err, tcm_cls))
  expect_match(conditionMessage(err), "sampling weights", fixed = TRUE)
})

test_that("T12 planted defect: K1 estimator check removed accepts a non-ML fit", {
  fit0 <- tcm_fit()
  robust <- tcm_fit(paste0(tl_lavaan_model, tcm_tie))
  robust@diagnostics$estimator <- "MLR"
  mutant <- sem_mutate(.sem_twolevel_same_data, "if (length(bad_estimator))", "if (FALSE)")
  local_mocked_bindings(.sem_twolevel_same_data = mutant, .package = "medfit")
  expect_identical(names(AIC(fit0, robust)), c("df", "AIC"))
})

test_that("T13: K7 refuses a fit without an admissible two-level record", {
  fit0 <- tcm_fit()
  fitc <- tcm_fit(paste0(tl_lavaan_model, tcm_tie))
  bad <- fitc
  bad@diagnostics$ledger$admissibility$between$state <- "inadmissible"
  tcm_expect_incomparable(AIC(fit0, bad), "admissibility", "no admissible two-level solution on record")
  err <- tcm_error(AIC(fit0, bad))
  expect_match(conditionMessage(err), "between: inadmissible", fixed = TRUE)
  none <- fitc
  none@diagnostics$ledger$admissibility <- NULL
  tcm_expect_incomparable(AIC(fit0, none), "admissibility", "no admissible two-level solution on record")
  mutant <- sem_mutate(.sem_twolevel_same_data, "if (length(bad_level))", "if (FALSE)")
  local_mocked_bindings(.sem_twolevel_same_data = mutant, .package = "medfit")
  expect_identical(names(AIC(fit0, bad)), c("df", "AIC"))
})

test_that("T14: mixed calls keep the plain two-level refusal with the reworded hint", {
  d <- tcm_data()
  fit0 <- tcm_fit()
  fs <- fit_sem("M ~ X\nY ~ M + X", d, fixed_x = FALSE)
  fl <- stats::lm(Y ~ X, d)
  prefix <- "AIC() or BIC() of several fits is not available for a native two-level fit; "
  for (call in list(quote(AIC(fit0, fs)), quote(AIC(fs, fit0)), quote(BIC(fit0, fs)), quote(AIC(fit0, fl)))) {
    err <- tcm_error(eval(call))
    expect_s3_class(err, tcm_parent)
    expect_false(inherits(err, tcm_cls))
    expect_null(err$check)
    expect_identical(substr(conditionMessage(err), 1L, nchar(prefix)), prefix)
    expect_match(conditionMessage(err), "use mbco_sem() or twolevel_equal_indirect()", fixed = TRUE)
    expect_match(conditionMessage(err), "a native two-level fit is compared only with other native two-level fits",
                 fixed = TRUE)
    expect_false(grepl("fit yet", conditionMessage(err), fixed = TRUE))
    expect_false(grepl("are not checked for the same rows", conditionMessage(err), fixed = TRUE))
  }
})

test_that("T15: a two-level logLik() beside a two-level fit is refused as a mixed call", {
  fit0 <- tcm_fit()
  fitc <- tcm_fit(paste0(tl_lavaan_model, tcm_tie))
  prefix <- "AIC() or BIC() of several fits is not available for a native two-level fit; "
  # a logLik first dispatches to stats, not to medfit's AIC()
  for (err in list(tcm_error(AIC(fit0, logLik(fitc))), tcm_error(BIC(fit0, logLik(fitc))))) {
    expect_s3_class(err, tcm_parent)
    expect_false(inherits(err, tcm_cls))
    expect_identical(substr(conditionMessage(err), 1L, nchar(prefix)), prefix)
  }
  # a two-level logLik() beside a single-level fit keeps its refusal (byte-identical path)
  fs <- fit_sem("M ~ X\nY ~ M + X", tcm_data(), fixed_x = FALSE)
  err <- tcm_error(AIC(fs, logLik(fit0)))
  expect_s3_class(err, tcm_parent)
  expect_match(conditionMessage(err), "use mbco_sem() or twolevel_equal_indirect()", fixed = TRUE)
})

test_that("M1: relabeled clusters (a different type and order) give the same table", {
  fit0 <- tcm_fit()
  fitc <- tcm_fit(paste0(tl_lavaan_model, tcm_tie))
  base <- AIC(fit0, fitc)
  d <- tcm_data()
  relabeled <- list(
    paste0("k", 1000 - as.integer(factor(d$cluster))),
    factor(paste0("k", 1000 - as.integer(factor(d$cluster)))),
    as.character(d$cluster)
  )
  for (ids in relabeled) {
    d2 <- d
    d2$cluster <- ids
    f2 <- tcm_fit(paste0(tl_lavaan_model, tcm_tie), d2)
    expect_equal(AIC(fit0, f2)$AIC[2L], base$AIC[2L], tolerance = 1e-8)
    expect_identical(names(AIC(fit0, f2)), c("df", "AIC"))
  }
})

test_that("M6: AIC(a, b)$AIC and BIC(a, b)$BIC equal the single-fit values exactly", {
  fit0 <- tcm_fit()
  fitc <- tcm_fit(paste0(tl_lavaan_model, tcm_tie))
  expect_identical(AIC(fit0, fitc)$AIC, c(AIC(fit0), AIC(fitc)))
  expect_identical(BIC(fit0, fitc)$BIC, c(BIC(fit0), BIC(fitc)))
  # the penalty argument k is honored
  expect_equal(AIC(fit0, fitc, k = 4)$AIC, c(AIC(fit0, k = 4), AIC(fitc, k = 4)))
})

test_that("M7: the same model with its lines reordered is compared by sorted names, not column order", {
  fit0 <- tcm_fit()
  f_reord <- tcm_fit(tcm_reordered)
  # the premise: different column order, the same likelihood
  expect_false(identical(names(fit0@data), names(f_reord@data)))
  expect_equal(f_reord@f, fit0@f, tolerance = 1e-8)
  ai <- AIC(fit0, f_reord)
  expect_equal(ai$AIC[1L], ai$AIC[2L], tolerance = 1e-6)
  expect_identical(ai$df, c(15, 15))
  # planted defect: K3 indexed by each fit's own column order refuses with "data"
  mutant <- sem_mutate(.sem_twolevel_same_data, "m@data[, v, drop = FALSE]", "m@data[, names(m@data), drop = FALSE]")
  local_mocked_bindings(.sem_twolevel_same_data = mutant, .package = "medfit")
  tcm_expect_incomparable(AIC(fit0, f_reord), "data")
})

test_that("anova() of a valid same-data pair is the likelihood-ratio table (S2b)", {
  fit0 <- tcm_fit()
  fitc <- tcm_fit(paste0(tl_lavaan_model, tcm_tie))
  res <- anova(fit0, fitc)
  expect_equal(res[["Chisq diff"]][2L], -2 * (as.numeric(logLik(fitc)) - as.numeric(logLik(fit0))), tolerance = 1e-8)
  expect_equal(res[["Chisq diff"]][2L], 1.576246, tolerance = 1e-6)
})

test_that("single-level AIC() and BIC() of several fits are unchanged", {
  d <- tcm_data()
  full <- fit_sem("M ~ X\nY ~ M + X", d, fixed_x = FALSE)
  restr <- fit_sem("M ~ X\nY ~ M", d, fixed_x = FALSE)
  expect_equal(AIC(restr, full)$AIC, c(AIC(restr), AIC(full)), ignore_attr = TRUE)
  expect_equal(BIC(restr, full)$BIC, c(BIC(restr), BIC(full)), ignore_attr = TRUE)
})

test_that("D3, D9: the single-level same-data and comparability checks are not reached for two-level fits", {
  skip_if_not_installed("lavaan")
  fit0 <- tcm_fit()
  fitc <- tcm_fit(paste0(tl_lavaan_model, tcm_tie))
  local_mocked_bindings(
    .sem_check_same_observed = function(...) stop("reached: .sem_check_same_observed"),
    .sem_check_comparable = function(...) stop("reached: .sem_check_comparable"),
    .package = "medfit"
  )
  expect_no_error(ai <- AIC(fit0, fitc))
  expect_no_error(bi <- BIC(fit0, fitc))
  expect_equal(ai$AIC, c(2152.8305716, 2152.4068175), tolerance = 1e-6)
  expect_equal(bi$BIC, c(2205.0401554, 2201.1357624), tolerance = 1e-6)
})
