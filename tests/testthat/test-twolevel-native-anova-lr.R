# Issue 708, stage S2b: anova() of several native two-level fits (the likelihood-ratio test), behind the same-data
# checks of S2a and a level-by-level nesting check. Spec: planning/specs/SPEC-twolevel-comparisons-708-2026-12-18.md (D2
# to D7, sections 6, 8.1 and 8.2; tests T5 to T11, T16 to T18, M2 to M5, the anova() half of M7). Oracles: lavaan
# lavTestLRT() (TL-4, 1e-6) and the O8 hand likelihood of helper-twolevel-likelihood.R built from each fit's own table;
# the false accepts the Stage 1 `.sem_anova()` made on the same pairs (5.170473, 3.264676, 91.373510, 11.614595) must
# now be refusals.

skip_unless_local() # local tier (6 s hosted-mode on the maintainer's machine); tests/testthat/local-only-tests.txt

# source text of two checks, as the planted defects below match it (deparsed)
tlr_rule2 <- "fixed_keys <- unique(c(fr$key[!fr$free], setdiff(rr$key, fr$key)))"
tlr_at_zero <- "at_zero <- zero$lhs[zero$level == 2L & zero$op == \"~~\" & zero$lhs == zero$rhs]"
tlr_cls <- "medfit_error_twolevel_incomparable"
tlr_parent <- "medfit_error_twolevel_unsupported"
tlr_tie <- "\n  a_w == a_b\n"
tlr_shared <- "
level: 1
  M ~ a*X
  Y ~ b_w*M + cp_w*X
level: 2
  M ~ a*X
  Y ~ b_b*M + cp_b*X
"

# nolint start: object_usage_linter. tl_data_balanced(), tl_lavaan_model and the hand likelihood are in
# helper-twolevel-likelihood.R; expect_*() are testthat functions this file does not attach for the linter.
tlr_data <- function() tl_data_balanced()
tlr_fit <- function(model = tl_lavaan_model, data = tlr_data()) {
  suppressMessages(suppressWarnings(fit_sem(model, data, cluster = "cluster")))
}
tlr_error <- function(expr) {
  tryCatch({
    expr
    NULL
  }, error = function(e) e)
}

tlr_expect_incomparable <- function(expr, check, fragment = NULL) {
  err <- tlr_error(expr)
  expect_s3_class(err, tlr_cls)
  expect_s3_class(err, tlr_parent)
  expect_identical(err$check, check)
  prefix <- "anova(): "
  expect_identical(substr(conditionMessage(err), 1L, nchar(prefix)), prefix)
  if (!is.null(fragment)) expect_match(conditionMessage(err), fragment, fixed = TRUE)
  invisible(err)
}

# the same hand likelihood as test-twolevel-native-compare.R: paths and variances from the fit's table, no package code
tlr_hand_loglik <- function(fit, data) {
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

# models of the false-accept pairs (the Stage 1 `.sem_anova()` returned a number for each)
tlr_five_a <- function() {
  list(
    f_tie = tlr_fit("
level: 1
  M ~ a*X
  Y ~ b_w*M + cp_w*X
level: 2
  M ~ a*X
  Y ~ b_b*M + cp_b*X
"),
    f_sep = tlr_fit(paste0(tl_lavaan_model, "\n  cp_w == 0\n  cp_b == 0\n"))
  )
}
tlr_five_b <- function() {
  list(
    f_full = tlr_fit("level: 1\n  M ~ a_w*X\n  Y ~ b_w*M + 0*X\nlevel: 2\n  M ~ a_b*X\n  Y ~ b_b*M + cp_b*X\n"),
    f_restr = tlr_fit("level: 1\n  M ~ a_w*X\n  Y ~ b_w*M + cp_w*X\nlevel: 2\n  M ~ a_b*X\n  Y ~ 0*M + 0*X\n")
  )
}
tlr_five_c <- function() {
  list(
    f_tie = tlr_fit(tlr_shared),
    f_restr = tlr_fit("level: 1\n  M ~ 0*X\n  Y ~ 0*M + cp_w*X\nlevel: 2\n  M ~ a_b*X\n  Y ~ b_b*M + cp_b*X\n")
  )
}
tlr_five_d <- function() {
  list(
    f_full = tlr_fit("level: 1\n  M ~ a_w*X\n  Y ~ b_w*M + cp_w*X\nlevel: 2\n  M ~ a_b*X\n  Y ~ b_b*M + 0*X\n"),
    f_restr = tlr_fit("level: 1\n  M ~ a_w*X\n  Y ~ b_w*M + 0*X\nlevel: 2\n  M ~ a_b*X\n  Y ~ 0*M + cp_b*X\n")
  )
}
# nolint end

test_that("T6: a valid nested pair returns the likelihood-ratio table, equal to lavTestLRT() and the hand likelihood", {
  skip_if_not_installed("lavaan")
  d <- tlr_data()
  fit0 <- tlr_fit()
  fitc <- tlr_fit(paste0(tl_lavaan_model, tlr_tie))
  res <- anova(fit0, fitc)
  expect_s3_class(res, "anova")
  expect_identical(rownames(res), c("fit0", "fitc"))
  expect_equal(res[["Df"]], c(0, 1))
  expect_true(all(is.na(res[["Chisq"]])))
  expect_true(is.na(res[["Chisq diff"]][1L]))
  expect_equal(res[["Chisq diff"]][2L], 1.576246, tolerance = 1e-6)
  expect_equal(res[["Df diff"]][2L], 1)
  expect_equal(res[["Pr(>Chisq)"]][2L], 0.2093, tolerance = 1e-4)
  expect_identical(unname(attr(res, "p_valid")), c(NA, TRUE))
  # oracle (a): lavaan on the same two models
  l0 <- tl_fit_lavaan(d)
  lc <- suppressWarnings(lavaan::sem(paste0(tl_lavaan_model, tlr_tie), d, cluster = "cluster", fixed.x = FALSE))
  lav <- suppressWarnings(lavaan::lavTestLRT(l0, lc))
  expect_equal(res[["Chisq diff"]][2L], lav[["Chisq diff"]][2L], tolerance = 1e-6)
  expect_equal(res[["Df diff"]][2L], lav[["Df diff"]][2L])
  # oracle (b): -2 times the difference of the O8 hand likelihoods, 1e-6 absolute (TL-4)
  hand <- -2 * (tlr_hand_loglik(fitc, d) - tlr_hand_loglik(fit0, d))
  expect_equal(res[["Chisq diff"]][2L], hand, tolerance = 1e-6)
  # the heading says what Chisq is
  expect_match(paste(attr(res, "heading"), collapse = ""), "240 rows in 40 clusters", fixed = TRUE)
  expect_match(paste(attr(res, "heading"), collapse = ""), "Chisq is NA", fixed = TRUE)
  expect_no_error(utils::capture.output(print(res)))
})

test_that("T6 planted defect: a difference scaled by n_obs - 1 misses the pin", {
  fit0 <- tlr_fit()
  fitc <- tlr_fit(paste0(tl_lavaan_model, tlr_tie))
  mutant <- sem_mutate(.sem_anova_twolevel, "diff <- n * (restricted@f - full@f)",
                       "diff <- (n - 1) * (restricted@f - full@f)")
  mutated <- with_mocked_bindings(anova(fit0, fitc)[["Chisq diff"]][2L], .sem_anova_twolevel = mutant,
                                  .package = "medfit")
  expect_failure(expect_equal(mutated, 1.576246, tolerance = 1e-6))
})

test_that("T7, M4: the shared label gives the same statistic as the equality constraint", {
  skip_if_not_installed("lavaan")
  d <- tlr_data()
  fit0 <- tlr_fit()
  f_eq <- tlr_fit(paste0(tl_lavaan_model, tlr_tie))
  f_shared <- tlr_fit(tlr_shared)
  r_eq <- anova(fit0, f_eq)
  r_shared <- anova(fit0, f_shared)
  expect_equal(r_shared[["Chisq diff"]][2L], 1.576246, tolerance = 1e-6)
  expect_equal(r_shared[["Chisq diff"]][2L], r_eq[["Chisq diff"]][2L], tolerance = 1e-8)
  expect_equal(r_shared[["Df diff"]][2L], 1)
  ls <- suppressWarnings(lavaan::sem(tlr_shared, d, cluster = "cluster", fixed.x = FALSE))
  lav <- suppressWarnings(lavaan::lavTestLRT(tl_fit_lavaan(d), ls))
  expect_equal(r_shared[["Chisq diff"]][2L], lav[["Chisq diff"]][2L], tolerance = 1e-6)
})

test_that("M2, M3: argument order and label names do not change the statistic", {
  fit0 <- tlr_fit()
  fitc <- tlr_fit(paste0(tl_lavaan_model, tlr_tie))
  expect_equal(anova(fitc, fit0)[["Chisq diff"]], anova(fit0, fitc)[["Chisq diff"]])
  expect_identical(rownames(anova(fitc, fit0)), c("fit0", "fitc"))
  # renamed labels at every row, in both models
  ren <- function(s) {
    for (p in c("a_w", "b_w", "cp_w", "a_b", "b_b", "cp_b")) s <- gsub(p, paste0("z", p), s, fixed = TRUE)
    s
  }
  r0 <- tlr_fit(ren(tl_lavaan_model))
  rc <- tlr_fit(ren(paste0(tl_lavaan_model, tlr_tie)))
  expect_equal(anova(r0, rc)[["Chisq diff"]][2L], 1.576246, tolerance = 1e-6)
})

test_that("M1: relabeled and retyped cluster ids give the same comparison", {
  d <- tlr_data()
  d2 <- d
  d2$cluster <- paste0("k", 1000L - as.integer(factor(d$cluster)))
  a <- tlr_fit(tl_lavaan_model, d)
  b <- tlr_fit(paste0(tl_lavaan_model, tlr_tie), d2)
  expect_equal(anova(a, b)[["Chisq diff"]][2L], 1.576246, tolerance = 1e-6)
})

test_that("T5a to T5d: the four pairs the level-free check accepted are refused level by level", {
  p <- tlr_five_a()
  err <- tlr_expect_incomparable(anova(p$f_tie, p$f_sep), "nesting", "is not nested in")
  expect_match(conditionMessage(err), "level by level", fixed = TRUE)
  expect_match(conditionMessage(err), "level 1: M ~ X", fixed = TRUE)
  expect_match(conditionMessage(err), "level 2: M ~ X", fixed = TRUE)
  tlr_expect_incomparable(anova(p$f_sep, p$f_tie), "nesting")
  p <- tlr_five_b()
  tlr_expect_incomparable(anova(p$f_full, p$f_restr), "nesting", "level by level")
  tlr_expect_incomparable(anova(p$f_restr, p$f_full), "nesting", "level by level")
  p <- tlr_five_c()
  tlr_expect_incomparable(anova(p$f_tie, p$f_restr), "nesting", "level by level")
  p <- tlr_five_d()
  tlr_expect_incomparable(anova(p$f_full, p$f_restr), "nesting", "level by level")
  tlr_expect_incomparable(anova(p$f_restr, p$f_full), "nesting", "level by level")
})

test_that("T5: the level-free numbers the Stage 1 check returned are what the refusals prevent", {
  # the discrepancy difference of each pair, read directly: this is the number a level-free check would report
  chi <- function(p) abs(p[[1L]]@n_obs * (p[[2L]]@f - p[[1L]]@f))
  expect_equal(chi(tlr_five_a()), 5.170473, tolerance = 1e-5)
  expect_equal(chi(tlr_five_b()), 3.264676, tolerance = 1e-5)
  expect_equal(chi(tlr_five_c()), 91.373510, tolerance = 1e-5)
  expect_equal(chi(tlr_five_d()), 11.614595, tolerance = 1e-5)
})

test_that("T8: equal degrees of freedom are refused with the df check, a fit against itself included", {
  fit0 <- tlr_fit()
  fitc <- tlr_fit(paste0(tl_lavaan_model, tlr_tie))
  f_shared <- tlr_fit(tlr_shared)
  tlr_expect_incomparable(anova(fit0, fit0), "df", "have the same degrees of freedom")
  # an equivalent reparameterization passes the nesting check and then meets K6
  tlr_expect_incomparable(anova(fitc, f_shared), "df", "have the same degrees of freedom")
  tlr_expect_incomparable(anova(f_shared, fitc), "df", "have the same degrees of freedom")
})

test_that("M7: the same model with its lines reordered is refused with the df check, not the data check", {
  fit0 <- tlr_fit()
  f_reord <- tlr_fit("
level: 1
  Y ~ b_w*M + cp_w*X
  M ~ a_w*X
level: 2
  Y ~ b_b*M + cp_b*X
  M ~ a_b*X
")
  expect_false(identical(names(fit0@data), names(f_reord@data)))
  tlr_expect_incomparable(anova(fit0, f_reord), "df")
  # against a restriction, the reordered fit is a valid full model
  fitc <- tlr_fit(paste0(tl_lavaan_model, tlr_tie))
  expect_equal(anova(f_reord, fitc)[["Chisq diff"]][2L], 1.576246, tolerance = 1e-6)
})

test_that("M5: rows permuted together with their ids are a documented false refusal", {
  d <- tlr_data()
  perm <- c(rev(seq_len(120L)), 121:nrow(d))
  d2 <- d[perm, ]
  a <- tlr_fit(tl_lavaan_model, d)
  b <- tlr_fit(paste0(tl_lavaan_model, tlr_tie), d2)
  tlr_expect_incomparable(anova(a, b), "data")
})

test_that("anova() applies the same-data checks of S2a: partition, rows, data and observed variables", {
  fit0 <- tlr_fit()
  d <- tlr_data()
  dm <- d
  dm$cluster <- (as.integer(factor(d$cluster)) + 1L) %/% 2L
  fitm <- tlr_fit(paste0(tl_lavaan_model, tlr_tie), dm)
  tlr_expect_incomparable(anova(fit0, fitm), "partition", "assign the rows to different clusters")
  tlr_expect_incomparable(anova(fitm, fit0), "partition")
  d_a <- d
  d_a$Y[1L] <- NA
  d_b <- d
  d_b$Y[2L] <- NA
  f_a <- tlr_fit(tl_lavaan_model, d_a)
  f_b <- tlr_fit(paste0(tl_lavaan_model, tlr_tie), d_b)
  tlr_expect_incomparable(anova(f_a, f_b), "data", "were fitted to different data")
})

test_that("T9: a level-2 variance fixed at 0 warns with the classed boundary warning and invalidates the p-value", {
  fit0 <- tlr_fit()
  f_y0 <- tlr_fit(paste0(tl_lavaan_model, "  Y ~~ 0*Y\n"))
  expect_warning(res <- anova(fit0, f_y0), class = "medfit_warning_twolevel_boundary")
  expect_equal(res[["Chisq diff"]][2L], 18.20265, tolerance = 1e-6)
  expect_equal(res[["Df diff"]][2L], 1)
  expect_identical(unname(attr(res, "p_valid")), c(NA, FALSE))
  w <- tryCatch(anova(fit0, f_y0), warning = function(w) w)
  expect_match(conditionMessage(w), "fixes the level-2 variance of", fixed = TRUE)
  expect_match(conditionMessage(w), "Y", fixed = TRUE)
  # a level-1 variance is not the boundary of the level-2 rule
  expect_no_warning(anova(fit0, tlr_fit(paste0(tl_lavaan_model, tlr_tie))), class = "medfit_warning_twolevel_boundary")
})

test_that("T10: a near-zero level-2 variance at the restricted fit warns and leaves p_valid unchanged", {
  fit0 <- tlr_fit()
  fitc <- tlr_fit(paste0(tl_lavaan_model, tlr_tie))
  local_mocked_bindings(.mbco_level2_near_zero = function(refit, threshold = 0.01) "Y")
  expect_warning(res <- anova(fit0, fitc), class = "medfit_warning_twolevel_near_boundary")
  expect_identical(unname(attr(res, "p_valid")), c(NA, TRUE))
  w <- tryCatch(anova(fit0, fitc), warning = function(w) w)
  expect_match(conditionMessage(w), "a level-2 variance is near zero at", fixed = TRUE)
  expect_match(conditionMessage(w), "p_valid is not changed", fixed = TRUE)
})

test_that("T11: a pair that differs by the equal-products constraint is refused and names twolevel_equal_indirect()", {
  fit0 <- tlr_fit()
  f_prod <- tlr_fit(paste0(tl_lavaan_model, "\n  a_w*b_w == a_b*b_b\n"))
  for (err in list(tlr_error(anova(fit0, f_prod)), tlr_error(anova(f_prod, fit0)))) {
    expect_s3_class(err, tlr_parent)
    expect_false(inherits(err, tlr_cls))
    expect_null(err$check)
    expect_match(conditionMessage(err), "twolevel_equal_indirect()", fixed = TRUE)
  }
  # the statistic a nested test would have reported
  expect_equal(f_prod@n_obs * (f_prod@f - fit0@f), 0.079023, tolerance = 1e-5)
})

test_that("T16: a bound of the full fit that the restricted fit does not keep is refused; kept, the pair passes", {
  f_bound <- tlr_fit(paste0(tl_lavaan_model, "\n  a_b > 0.1\n"))
  # the restricted fit fixes a_b at 0: it leaves the bound
  r_out <- tlr_fit(paste0(tl_lavaan_model, "\n  a_b == 0\n"))
  tlr_expect_incomparable(anova(f_bound, r_out), "nesting", "the bound on level 2: M ~ X")
  # the restricted fit keeps the bound (same bound, extra restriction)
  r_in <- tlr_fit(paste0(tl_lavaan_model, "\n  a_b > 0.1\n  cp_w == 0\n"))
  res <- anova(f_bound, r_in)
  expect_equal(res[["Df diff"]][2L], 1)
  expect_identical(unname(attr(res, "p_valid")), c(NA, TRUE))
  # a restricted fit whose own bound is looser keeps nothing
  r_loose <- tlr_fit(paste0(tl_lavaan_model, "\n  a_b > 0.01\n  cp_w == 0\n"))
  tlr_expect_incomparable(anova(f_bound, r_loose), "nesting", "the bound on level 2: M ~ X")
})

test_that("T17: a bound only the restricted fit has, active there, warns as a boundary and sets p_valid FALSE", {
  fit0 <- tlr_fit()
  r <- tlr_fit(paste0(tl_lavaan_model, "\n  a_b > 0.6\n  cp_w == 0\n"))
  expect_equal(r@theta[["a_b"]], 0.6, tolerance = 1e-6)
  expect_warning(res <- anova(fit0, r), "a bound on a_b", fixed = TRUE)
  # a classed warning, as the K8a and K8b warnings are (the same class as K8a: the null lies on the boundary)
  expect_warning(anova(fit0, r), class = "medfit_warning_twolevel_boundary")
  expect_equal(res[["Chisq diff"]][2L], 8.016127, tolerance = 1e-6)
  expect_identical(unname(attr(res, "p_valid")), c(NA, FALSE))
  # control: the same pair without the bound
  r0 <- tlr_fit(paste0(tl_lavaan_model, "\n  cp_w == 0\n"))
  expect_no_warning(res0 <- anova(fit0, r0))
  expect_equal(res0[["Chisq diff"]][2L], 5.370708, tolerance = 1e-6)
  expect_identical(unname(attr(res0, "p_valid")), c(NA, TRUE))
})

test_that("T17b: a shared bound inactive at the full fit and active at the restricted fit is the boundary too", {
  f <- tlr_fit(paste0(tl_lavaan_model, "\n  a_b > 0.22\n"))
  expect_equal(f@theta[["a_b"]], 0.2264506, tolerance = 1e-6)
  r <- tlr_fit(paste0(tl_lavaan_model, "\n  a_b > 0.22\n  b_b == 0\n"))
  expect_equal(r@theta[["a_b"]], 0.22, tolerance = 1e-6)
  expect_warning(res <- anova(f, r), "a bound on a_b", fixed = TRUE)
  expect_equal(res[["Chisq diff"]][2L], 7.406987, tolerance = 1e-6)
  expect_identical(unname(attr(res, "p_valid")), c(NA, FALSE))
  # a bound active at both fits is not a restriction the test adds
  f_act <- tlr_fit(paste0(tl_lavaan_model, "\n  a_b > 0.6\n"))
  r_act <- tlr_fit(paste0(tl_lavaan_model, "\n  a_b > 0.6\n  cp_w == 0\n"))
  expect_no_warning(res2 <- anova(f_act, r_act))
  expect_identical(unname(attr(res2, "p_valid")), c(NA, TRUE))
})

test_that("T18: an inequality only the restricted fit has, active there, is the boundary", {
  fit0 <- tlr_fit()
  r <- tlr_fit(paste0(tl_lavaan_model, "\n  a_b > a_w\n  cp_w == 0\n"))
  expect_warning(res <- anova(fit0, r), "the constraint 'a_b > a_w'", fixed = TRUE)
  expect_equal(res[["Chisq diff"]][2L], 6.946954, tolerance = 1e-6)
  expect_identical(unname(attr(res, "p_valid")), c(NA, FALSE))
  # an inequality of the full fit that the restricted fit lacks is refused
  f <- tlr_fit(paste0(tl_lavaan_model, "\n  a_b > a_w\n"))
  r2 <- tlr_fit(paste0(tl_lavaan_model, "\n  cp_w == 0\n"))
  tlr_expect_incomparable(anova(f, r2), "nesting", "the constraint 'a_b > a_w'")
})

test_that("a lone two-level fit gets the 'needs at least two fits' error", {
  err <- tlr_error(anova(tlr_fit()))
  expect_s3_class(err, "error")
  expect_false(inherits(err, tlr_parent))
  expect_match(conditionMessage(err), "needs at least two fits", fixed = TRUE)
})

test_that("a fit that did not converge is refused after the same-data checks", {
  fit0 <- tlr_fit()
  fitc <- tlr_fit(paste0(tl_lavaan_model, tlr_tie))
  fitc@converged <- FALSE
  err <- tlr_error(anova(fit0, fitc))
  expect_s3_class(err, "error")
  expect_false(inherits(err, tlr_parent))
  expect_match(conditionMessage(err), "'fitc' did not converge, so its discrepancy cannot be compared", fixed = TRUE)
  # a fit that fails a same-data check and did not converge reports the data first
  d <- tlr_data()
  d$cluster <- (as.integer(factor(d$cluster)) + 1L) %/% 2L
  fitm <- tlr_fit(paste0(tl_lavaan_model, tlr_tie), d)
  fitm@converged <- FALSE
  tlr_expect_incomparable(anova(fit0, fitm), "partition")
})

test_that("a restricted fit with a smaller discrepancy than the full fit is refused as at a local optimum", {
  fit0 <- tlr_fit()
  fitc <- tlr_fit(paste0(tl_lavaan_model, tlr_tie))
  fitc@f <- fit0@f - 1
  err <- tlr_error(anova(fit0, fitc))
  expect_s3_class(err, "error")
  expect_match(conditionMessage(err), "has a smaller discrepancy than", fixed = TRUE)
})

test_that("three fits are tested in a chain, each against the previous", {
  fit0 <- tlr_fit()
  fitc <- tlr_fit(paste0(tl_lavaan_model, tlr_tie))
  fit3 <- tlr_fit(paste0(tl_lavaan_model, tlr_tie, "  cp_w == 0\n"))
  res <- anova(fit3, fit0, fitc)
  expect_identical(rownames(res), c("fit0", "fitc", "fit3"))
  expect_equal(res[["Df"]], c(0, 1, 2))
  expect_equal(res[["Chisq diff"]][2L], anova(fit0, fitc)[["Chisq diff"]][2L])
  expect_equal(res[["Chisq diff"]][3L], anova(fitc, fit3)[["Chisq diff"]][2L])
})

test_that("a robust-difference caveat is raised once per call for a robust estimator (not reachable on two-level)", {
  fit0 <- tlr_fit()
  fitc <- tlr_fit(paste0(tl_lavaan_model, tlr_tie))
  expect_no_warning(anova(fit0, fitc))
})

# ---- planted defects (spec 8.1): each disabled check lets the pair through with the Stage 1 number ----------------

# anova() of two fits with one of the helpers replaced by a mutant
# nolint start: object_usage_linter. sem_mutate() is in helper-sem.R, with_mocked_bindings() a testthat function.
tlr_mutated <- function(fn_name, pattern, replacement, expr) {
  mutant <- sem_mutate(get(fn_name, envir = asNamespace("medfit")), pattern, replacement)
  do.call(with_mocked_bindings, c(list(substitute(expr)), stats::setNames(list(mutant), fn_name),
                                  list(.package = "medfit")), envir = parent.frame())
}
# nolint end

test_that("T5 planted defects: rule 3 off accepts the dropped tie, rule 2 off the swapped restrictions", {
  p <- tlr_five_a()
  mutated <- tlr_mutated(".sem_anova_twolevel_nested", "if (length(ks) < 2L)", "if (TRUE)",
                         anova(p$f_tie, p$f_sep)[["Chisq diff"]][2L])
  expect_equal(mutated, 5.170473, tolerance = 1e-5)
  p <- tlr_five_c()
  mutated <- tlr_mutated(".sem_anova_twolevel_nested", "if (length(ks) < 2L)", "if (TRUE)",
                         anova(p$f_tie, p$f_restr)[["Chisq diff"]][2L])
  expect_equal(mutated, 91.373510, tolerance = 1e-5)
  p <- tlr_five_b()
  mutated <- tlr_mutated(".sem_anova_twolevel_nested", tlr_rule2, "fixed_keys <- character()",
                         anova(p$f_full, p$f_restr)[["Chisq diff"]][2L])
  expect_equal(mutated, 3.264676, tolerance = 1e-5)
})

test_that("T5d planted defect: rule 2 off accepts the unlabeled swap", {
  p <- tlr_five_d()
  mutated <- tlr_mutated(".sem_anova_twolevel_nested", tlr_rule2, "fixed_keys <- character()",
                         anova(p$f_full, p$f_restr)[["Chisq diff"]][2L])
  expect_equal(mutated, 11.614595, tolerance = 1e-5)
})

test_that("T5a and T5c planted defect: level-free keys accept both pairs the level-by-level keys refuse", {
  # the keys of the parameter table with the level removed: the Stage 1 key (`lhs op rhs`)
  rows_of <- get(".sem_twolevel_rows", envir = asNamespace("medfit"))
  level_free <- function(m) {
    rows <- rows_of(m)
    rows$key <- sub("^[0-9]+\\|", "", rows$key)
    rows
  }
  p <- tlr_five_a()
  res <- with_mocked_bindings(anova(p$f_tie, p$f_sep), .sem_twolevel_rows = level_free, .package = "medfit")
  expect_equal(res[["Chisq diff"]][2L], 5.170473, tolerance = 1e-5)
  p <- tlr_five_c()
  res <- with_mocked_bindings(anova(p$f_tie, p$f_restr), .sem_twolevel_rows = level_free, .package = "medfit")
  expect_equal(res[["Chisq diff"]][2L], 91.373510, tolerance = 1e-5)
})

test_that("a covariance written in the opposite order in the two fits is refused, not matched (a safe false refusal)", {
  cov_model <- function(cov, extra = "") {
    paste0("level: 1\n  M ~ a_w*X\n  Y ~ c_w*X\n  ", cov, "\nlevel: 2\n  M ~ a_b*X\n  Y ~ c_b*X\n  ", cov, "\n",
           extra)
  }
  f <- tlr_fit(cov_model("M ~~ Y"))
  # the same order: nested, a number
  r_same <- tlr_fit(cov_model("M ~~ Y", "c_w == 0\n"))
  expect_true(is.finite(anova(f, r_same)[["Chisq diff"]][2L]))
  # the opposite order is another key (`Y ~~ M`) that the full fit lacks: refused with the nesting check, never a number
  r_flip <- tlr_fit(cov_model("Y ~~ M", "c_w == 0\n"))
  err <- tlr_expect_incomparable(anova(f, r_flip), "nesting", "is not nested in")
  expect_match(conditionMessage(err), "Y ~~ M fixed at 0", fixed = TRUE)
})

test_that("rule 4 and rule 6: a constraint or an inequality of the full fit that the restricted fit lacks is refused", {
  f_tie <- tlr_fit(paste0(tl_lavaan_model, tlr_tie))
  # the restricted fit drops the equality a_w == a_b and adds another restriction
  r_free <- tlr_fit(paste0(tl_lavaan_model, "\n  cp_w == 0\n  cp_b == 0\n"))
  tlr_expect_incomparable(anova(f_tie, r_free), "nesting", "the constraint 'a_w == a_b'")
  mutated <- tlr_mutated(".sem_anova_twolevel_nested", "if (!is.null(know_f)) {", "if (FALSE) {",
                         anova(f_tie, r_free)[["Chisq diff"]][2L])
  expect_true(is.finite(mutated))
  f_ineq <- tlr_fit(paste0(tl_lavaan_model, "\n  a_b > a_w\n"))
  r2 <- tlr_fit(paste0(tl_lavaan_model, "\n  cp_w == 0\n"))
  mutated <- tlr_mutated(".sem_anova_twolevel_nested", "if (!is.null(ineq_f)) {", "if (FALSE) {",
                         anova(f_ineq, r2)[["Chisq diff"]][2L])
  expect_true(is.finite(mutated))
  # an equality the restricted fit implies by other equalities is kept
  r_imp <- tlr_fit(paste0(tl_lavaan_model, "\n  a_w == a_b\n  a_b == 0.5\n"))
  expect_equal(anova(f_tie, r_imp)[["Df diff"]][2L], 1)
})

test_that("T16 planted defect: rule 5 off accepts the pair that leaves a bound", {
  f_bound <- tlr_fit(paste0(tl_lavaan_model, "\n  a_b > 0.1\n"))
  r_out <- tlr_fit(paste0(tl_lavaan_model, "\n  a_b == 0\n"))
  mutated <- tlr_mutated(".sem_anova_twolevel_nested", "for (i in which(is.finite(fr$lower) | is.finite(fr$upper))) {",
                         "for (i in integer()) {", anova(f_bound, r_out)[["Chisq diff"]][2L])
  expect_true(is.finite(mutated))
})

test_that("T9 planted defect: a level-free tested set raises no boundary warning and keeps p_valid TRUE", {
  fit0 <- tlr_fit()
  f_y0 <- tlr_fit(paste0(tl_lavaan_model, "  Y ~~ 0*Y\n"))
  res <- NULL
  expect_no_warning(res <- tlr_mutated(".sem_anova_twolevel_boundary",
                                       tlr_at_zero, "at_zero <- zero$lhs[FALSE]", anova(fit0, f_y0)))
  expect_identical(unname(attr(res, "p_valid")), c(NA, TRUE))
  expect_equal(res[["Chisq diff"]][2L], 18.20265, tolerance = 1e-6)
})

test_that("T10 planted defect: without the near-boundary branch there is no warning", {
  fit0 <- tlr_fit()
  fitc <- tlr_fit(paste0(tl_lavaan_model, tlr_tie))
  local_mocked_bindings(.mbco_level2_near_zero = function(refit, threshold = 0.01) "Y")
  expect_no_warning(tlr_mutated(".sem_anova_twolevel_boundary", "if (length(near)) {", "if (FALSE) {",
                                anova(fit0, fitc)))
})

test_that("T11 planted defect: K9 off lets the equal-products pair return 0.079023", {
  fit0 <- tlr_fit()
  f_prod <- tlr_fit(paste0(tl_lavaan_model, "\n  a_w*b_w == a_b*b_b\n"))
  mutated <- tlr_mutated(".sem_anova_twolevel", "!is.null(cons) && nrow(cons) && .sem_has_nonlinear_constraint(cons)",
                         "FALSE", anova(fit0, f_prod)[["Chisq diff"]][2L])
  expect_equal(mutated, 0.079023, tolerance = 1e-5)
})

test_that("T17, T17b, T18 planted defects: each addition to the tested set is needed for p_valid FALSE", {
  fit0 <- tlr_fit()
  r17 <- tlr_fit(paste0(tl_lavaan_model, "\n  a_b > 0.6\n  cp_w == 0\n"))
  res <- NULL
  expect_no_warning(res <- tlr_mutated(".sem_anova_twolevel_nested", "if (!same)", "if (FALSE)", anova(fit0, r17)))
  expect_identical(unname(attr(res, "p_valid")), c(NA, TRUE))
  f <- tlr_fit(paste0(tl_lavaan_model, "\n  a_b > 0.22\n"))
  r17b <- tlr_fit(paste0(tl_lavaan_model, "\n  a_b > 0.22\n  b_b == 0\n"))
  expect_no_warning(res <- tlr_mutated(".sem_anova_twolevel_nested",
                                       "full@internals$ram$par_names[fr$index[j]] %in% active_f", "TRUE",
                                       anova(f, r17b)))
  expect_identical(unname(attr(res, "p_valid")), c(NA, TRUE))
  r18 <- tlr_fit(paste0(tl_lavaan_model, "\n  a_b > a_w\n  cp_w == 0\n"))
  expect_no_warning(res <- tlr_mutated(".sem_anova_twolevel_nested",
                                       "if (!kept_active)", "if (FALSE)", anova(fit0, r18)))
  expect_identical(unname(attr(res, "p_valid")), c(NA, TRUE))
})

test_that("T2, K4 planted defect: the partition check off lets anova() report 103.1225 for the merged-cluster pair", {
  fit0 <- tlr_fit()
  d <- tlr_data()
  d$cluster <- (as.integer(factor(d$cluster)) + 1L) %/% 2L
  fitm <- tlr_fit(paste0(tl_lavaan_model, tlr_tie), d)
  mutated <- tlr_mutated(".sem_twolevel_same_data", "if (!same_part)", "if (FALSE)",
                         anova(fit0, fitm)[["Chisq diff"]][2L])
  expect_equal(mutated, 103.1225, tolerance = 1e-5)
})

test_that("T3 (#746): the shared boundary check warns once on the two-level path, not once per route", {
  fit0 <- tlr_fit()
  r <- tlr_fit(paste0(tl_lavaan_model, "\n  a_b > 0.6\n  cp_w == 0\n"))
  warned <- character()
  withCallingHandlers(anova(fit0, r), warning = function(w) {
    warned <<- c(warned, class(w)[1L])
    invokeRestart("muffleWarning")
  })
  expect_identical(warned, "medfit_warning_twolevel_boundary")
})

test_that("Codex T2: a restricted fit that fixes a parameter at the full fit's bound is the boundary (two levels)", {
  full <- tlr_fit(paste0(tl_lavaan_model, "\n  a_b > 0.22\n"))
  expect_gt(full@theta[["a_b"]], 0.22 + 1e-3)  # inactive at the full fit
  at_bound <- tlr_fit(sub("a_b*X", "0.22*X", tl_lavaan_model, fixed = TRUE))
  warned <- character()
  res <- withCallingHandlers(anova(full, at_bound), warning = function(w) {
    warned <<- c(warned, class(w)[1L])
    invokeRestart("muffleWarning")
  })
  expect_equal(res[["Chisq diff"]][2L], 0.000799, tolerance = 1e-2)
  expect_identical(unname(attr(res, "p_valid")), c(NA, FALSE))
  expect_identical(warned, "medfit_warning_twolevel_boundary")
  # control: a value strictly inside the bound is an interior null
  inside <- tlr_fit(sub("a_b*X", "0.3*X", tl_lavaan_model, fixed = TRUE))
  expect_no_warning(res_in <- anova(full, inside))
  expect_identical(unname(attr(res_in, "p_valid")), c(NA, TRUE))
  # planted defect: the fixed-at-bound set is empty
  silent <- testthat::with_mocked_bindings(
    suppressWarnings(anova(full, at_bound)), .sem_anova_fixed_at_bound = function(full, restricted) character()
  )
  expect_identical(unname(attr(silent, "p_valid")), c(NA, TRUE))
})

# ---- fix round 1 (Codex and Opus reviews of aa937d31) ---------------------------------------------------------------
tlr_collect <- function(expr) {
  warned <- character()
  res <- withCallingHandlers(expr, warning = function(w) {
    warned <<- c(warned, conditionMessage(w))
    invokeRestart("muffleWarning")
  })
  list(res = res, warned = warned)
}

test_that("fix D: one pair raises one boundary warning that names every cause", {
  # level-2 variance of Y fixed at 0 (K8a) and a slope fixed at its full-model bound: two causes
  full <- tlr_fit(paste0(tl_lavaan_model, "\n  b_b > 0.404\n"))
  r <- tlr_fit(paste0(sub("b_b*M", "0.404*M", tl_lavaan_model, fixed = TRUE), "  Y ~~ 0*Y\n"))
  out <- tlr_collect(anova(full, r))
  expect_length(out$warned, 1L)
  expect_match(out$warned, "fixes the level-2 variance of Y at 0", fixed = TRUE)
  expect_match(out$warned, "fixes b_b at 0.404, a bound of 'full'", fixed = TRUE)
  expect_identical(unname(attr(out$res, "p_valid")), c(NA, FALSE))
  w <- tryCatch(anova(full, r), warning = function(w) w)
  expect_s3_class(w, "medfit_warning_twolevel_boundary")
  # Opus: an explicit level-2 variance bound in the full fit and `Y ~~ 0*Y` in the restricted fit are one cause (the
  # upper bound keeps the pair out of the 50:50 mixture, test-twolevel-zero-variance.R)
  f2 <- tlr_fit(paste0(tl_lavaan_model, "  Y ~~ vy*Y\n  vy > 0\n  vy < 50\n"))
  r2 <- tlr_fit(paste0(tl_lavaan_model, "  Y ~~ 0*Y\n"))
  out2 <- tlr_collect(anova(f2, r2))
  expect_length(out2$warned, 1L)
  expect_match(out2$warned, "fixes the level-2 variance of Y at 0", fixed = TRUE)
  expect_identical(unname(attr(out2$res, "p_valid")), c(NA, FALSE))
})

test_that("fix B (two levels): an omitted path is fixed at 0, so a full-model bound that excludes 0 is refused", {
  cp_b <- tlr_fit()@theta[["cp_b"]]
  full <- tlr_fit(paste0(tl_lavaan_model, sprintf("\n  cp_b %s %.16g\n", if (cp_b > 0) ">" else "<", cp_b / 2)))
  r <- tlr_fit(sub(" + cp_b*X", "", tl_lavaan_model, fixed = TRUE))
  tlr_expect_incomparable(anova(full, r), "nesting", "the bound on level 2: Y ~ X")
})

test_that("fix C (two levels): a label tie in the restricted fit keeps an inequality of the full fit", {
  full <- tlr_fit(paste0(tl_lavaan_model, "\n  a_w > a_b\n"))
  tied <- tlr_fit(paste0(sub("cp_w*X", "a_w*X", tl_lavaan_model, fixed = TRUE), "\n  a_w > a_b\n"))
  res <- suppressWarnings(anova(full, tied))
  expect_equal(res[["Df diff"]][2L], 1)
  expect_identical(unname(attr(res, "p_valid")), c(NA, TRUE))
  # swapped labels on the same text are still refused
  swapped <- tlr_fit("
level: 1
  M ~ a_b*X
  Y ~ b_w*M + cp_w*X
level: 2
  M ~ a_w*X
  Y ~ b_b*M + cp_b*X
  a_w > a_b
  cp_w == 0
")
  tlr_expect_incomparable(anova(full, swapped), "nesting", "the constraint 'a_w > a_b'")
})

# ---- fix round 2 (Codex and QA re-pass of 06b52dab) ----------------------------------------------------------------
test_that("fix 1 (two levels): a slope fixed at a full-model bound of 0 is the boundary, with the classed warning", {
  full <- tlr_fit(paste0(tl_lavaan_model, "\n  a_b > 0\n"))
  expect_gt(full@theta[["a_b"]], 1e-3)  # inactive at the full fit
  at_zero <- tlr_fit(sub("a_b*X", "0*X", tl_lavaan_model, fixed = TRUE))
  out <- tlr_collect(anova(full, at_zero))
  expect_length(out$warned, 1L)
  expect_match(out$warned, "fixes a_b at 0, a bound of 'full'", fixed = TRUE)
  expect_identical(unname(attr(out$res, "p_valid")), c(NA, FALSE))
  w <- tryCatch(anova(full, at_zero), warning = function(w) w)
  expect_s3_class(w, "medfit_warning_twolevel_boundary")
})

test_that("fix 3 (two levels): a constant that differs in the ninth decimal is another constraint", {
  with_def <- function(c0, extra = "") {
    tlr_fit(paste0(tl_lavaan_model, "  d := a_b - a_w + ", c0, "\n  d > 0\n", extra))
  }
  full <- with_def("10")
  tlr_expect_incomparable(anova(full, with_def("10.000000001", "  cp_w == 0\n")), "nesting",
                          "the constraint 'd > 0'")
  expect_no_error(suppressWarnings(anova(full, with_def("10", "  cp_w == 0\n"))))
})

test_that("fix 5 (two levels): a reused label does not hide a fixed-at-bound cause", {
  full <- tlr_fit(paste0(tl_lavaan_model, "\n  a_b > 0.22\n"))
  # the level-2 slope that was a_b is fixed at 0.22; its label is reused on the other level-2 slope, which carries a
  # bound that only the restricted fit has and that is active there
  reused <- sub("b_b*M", "a_b*M", sub("a_b*X", "0.22*X", tl_lavaan_model, fixed = TRUE), fixed = TRUE)
  r <- tlr_fit(paste0(reused, "\n  a_b > 0.9\n"))
  skip_if_not(abs(r@theta[["a_b"]] - 0.9) < 1e-6, "the reused-label bound is not active on this data")
  out <- tlr_collect(anova(full, r))
  expect_length(out$warned, 1L)
  expect_match(out$warned, "a bound on a_b is active at 'r'", fixed = TRUE)
  expect_match(out$warned, "fixes a_b at 0.22, a bound of 'full'", fixed = TRUE)
})

# ---- fix round 3 ---------------------------------------------------------------------------------------------------
test_that("round 3 fix 4 (two levels): a bound a tiny distance from 0 is not satisfied by an omitted path", {
  full <- tlr_fit(paste0(tl_lavaan_model, "\n  cp_b > 5e-9\n"))
  omitted <- tlr_fit(sub(" + cp_b*X", "", tl_lavaan_model, fixed = TRUE))
  tlr_expect_incomparable(anova(full, omitted), "nesting", "the bound on")
  # 0 inside a bound a tiny distance below it, fixed there: valid, no warning
  inside <- tlr_fit(paste0(tl_lavaan_model, "\n  cp_b > -5e-9\n"))
  zero <- tlr_fit(sub("cp_b*X", "0*X", tl_lavaan_model, fixed = TRUE))
  out <- tlr_collect(anova(inside, zero))
  expect_length(out$warned, 0L)
  expect_identical(unname(attr(out$res, "p_valid")), c(NA, TRUE))
})

test_that("round 3 fix 3 (two levels): a label that ties several rows keeps one entry per row and one clause", {
  # the level-2 slopes share the label `v`, bounded below by 0 and positive on this data; the restricted fit fixes both
  # at 0 (two rows, one label)
  tied <- "
level: 1
  M ~ a_w*X
  Y ~ b_w*M + cp_w*X
level: 2
  M ~ v*X
  Y ~ v*M + cp_b*X
  v > 0
"
  full <- tlr_fit(tied)
  untied <- sub("  v > 0\n", "", tied, fixed = TRUE)
  untied <- sub("M ~ v*X", "M ~ 0*X", untied, fixed = TRUE)
  zero <- tlr_fit(sub("Y ~ v*M", "Y ~ 0*M", untied, fixed = TRUE))
  at_bound <- .sem_anova_fixed_at_bound(full, zero)
  expect_length(at_bound, length(attr(at_bound, "key")))
  expect_length(at_bound, 2L)
  out <- tlr_collect(anova(full, zero))
  expect_length(out$warned, 1L)
  expect_equal(lengths(regmatches(out$warned, gregexpr("fixes v at 0", out$warned, fixed = TRUE))), 1L)
  expect_identical(unname(attr(out$res, "p_valid")), c(NA, FALSE))
})

test_that("round 4 fix 7 (two levels): K8a drops only the level-2 variance entry, never a slope at the same bound", {
  # a level-2 variance bounded at 0 and a slope bounded at 0, both fixed at 0 by the restricted fit: the variance is
  # reported by K8a, the slope is a cause of its own
  full <- tlr_fit(paste0(tl_lavaan_model, "  Y ~~ vy*Y\n  vy > 0\n  a_b > 0\n"))
  expect_gt(full@theta[["a_b"]], 1e-3)
  r <- tlr_fit(paste0(sub("a_b*X", "0*X", tl_lavaan_model, fixed = TRUE), "  Y ~~ 0*Y\n"))
  all_entries <- .sem_anova_fixed_at_bound(full, r)
  expect_length(all_entries, 2L) # the variance of Y and the slope, one entry per row and bound
  nested <- .sem_anova_twolevel_nested(full, r, c("full", "r"))
  expect_length(nested$at_bound, 1L)
  expect_identical(attr(nested$at_bound, "key"), "2|M ~ X")
  expect_setequal(nested$zero$lhs, c("M", "Y"))
  out <- tlr_collect(anova(full, r))
  expect_length(out$warned, 1L)
  expect_match(out$warned, "fixes the level-2 variance of Y at 0", fixed = TRUE)
  expect_equal(lengths(regmatches(out$warned, gregexpr("a bound of 'full'", out$warned, fixed = TRUE))), 1L)
  expect_match(out$warned, "fixes a_b at 0, a bound of 'full'", fixed = TRUE)
  # planted defect: the K8a row filter dropped, the slope entry goes with the variance
  all_drop <- sem_mutate(.sem_anova_twolevel_nested, "zero_rows$op == \"~~\" & zero_rows$lhs == zero_rows$rhs",
                         "TRUE")
  expect_length(all_drop(full, r, c("full", "r"))$at_bound, 0L)
})

test_that("round 4 fix 4 (two levels): a bound of 5e-13 is not satisfied by an omitted path", {
  full <- tlr_fit(paste0(tl_lavaan_model, "\n  cp_b > 5e-13\n"))
  omitted <- tlr_fit(sub(" + cp_b*X", "", tl_lavaan_model, fixed = TRUE))
  tlr_expect_incomparable(anova(full, omitted), "nesting", "the bound on")
  expect_false(.sem_anova_inside(0, 5e-13, Inf, TRUE))
})
