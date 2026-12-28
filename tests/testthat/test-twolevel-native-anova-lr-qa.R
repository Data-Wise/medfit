# Oracle QA of the S2b two-level anova() (#708): cells the implementer's file leaves open, on a data set it does not use
# (unbalanced, seed 42), with lavTestLRT() and the O8 hand likelihood (helper-twolevel-likelihood.R) as oracles.
# Gaps closed: the p-value with a full fit of df > 0 (ddf, not df), rule 1 (a row only the restricted fit has), rule 6
# (an inequality of the full fit on other rows under the same text), a real near-boundary fit (no mock), the clamp of a
# tiny negative difference, and the absence of any warning on clean nested pairs.

skip_unless_local() # local tier; tests/testthat/local-only-tests.txt

# nolint start: object_usage_linter. tl_simulate(), tl_sigma(), tl_stats(), tl_loglik(), tl_mu_hat(), sem_mutate() and
# the expect_*() functions are helpers or testthat functions this file does not attach for the linter.
qa_data <- function() tl_simulate(rep(c(3, 5, 8, 12, 4), 9), seed = 42)
qa_fit <- function(model, data = qa_data()) {
  suppressMessages(suppressWarnings(fit_sem(model, data, cluster = "cluster")))
}
qa_lav <- function(model, data = qa_data()) {
  suppressWarnings(lavaan::sem(model, data, cluster = "cluster", fixed.x = FALSE))
}
qa_hand <- function(fit, data) {
  tab <- fit@table
  get <- function(l, o, r, lv) tab$est[tab$lhs == l & tab$op == o & tab$rhs == r & tab$level == lv]
  sig <- function(lv) {
    tl_sigma(get("M", "~", "X", lv), get("Y", "~", "M", lv), get("Y", "~", "X", lv),
             vx = get("X", "~~", "X", lv), vm = get("M", "~~", "M", lv), vy = get("Y", "~~", "Y", lv))
  }
  st <- tl_stats(data)
  sw <- sig(1L)
  sb <- sig(2L)
  tl_loglik(st, sw, sb, tl_mu_hat(st, sw, sb))
}
qa_mutated <- function(fn_name, pattern, replacement, expr) {
  mutant <- sem_mutate(get(fn_name, envir = asNamespace("medfit")), pattern, replacement)
  do.call(with_mocked_bindings, c(list(substitute(expr)), stats::setNames(list(mutant), fn_name),
                                  list(.package = "medfit")), envir = parent.frame())
}
# nolint end

test_that("QA O1: a chain with a full fit of df > 0 matches lavTestLRT() and the hand likelihood, p uses df diff", {
  skip_if_not_installed("lavaan")
  d <- qa_data()
  m_tie <- paste0(tl_lavaan_model, "\n  a_w == a_b\n")
  m_two <- paste0(tl_lavaan_model, "\n  a_w == a_b\n  b_w == b_b\n")
  m_cp <- paste0(tl_lavaan_model, "\n  a_w == a_b\n  b_w == b_b\n  cp_w == 0\n")
  fits <- list(f0 = qa_fit(tl_lavaan_model, d), f1 = qa_fit(m_tie, d), f2 = qa_fit(m_two, d), f3 = qa_fit(m_cp, d))
  lavs <- list(qa_lav(tl_lavaan_model, d), qa_lav(m_tie, d), qa_lav(m_two, d), qa_lav(m_cp, d))
  res <- expect_no_warning(anova(fits$f0, fits$f1, fits$f2, fits$f3))
  lav <- suppressWarnings(do.call(lavaan::lavTestLRT, lavs))
  expect_identical(rownames(res), c("fits$f0", "fits$f1", "fits$f2", "fits$f3"))
  expect_equal(res[["Df"]], c(0, 1, 2, 3))
  expect_equal(res[["Df diff"]][-1L], lav[["Df diff"]][-1L])
  expect_equal(res[["Chisq diff"]][-1L], lav[["Chisq diff"]][-1L], tolerance = 1e-6)
  # the p-value uses the step's df difference (the third row: df 2 -> 3 is one df, but the row's own df is 3)
  expect_equal(res[["Pr(>Chisq)"]][-1L], lav[["Pr(>Chisq)"]][-1L], tolerance = 1e-6)
  hand <- -2 * diff(vapply(fits, qa_hand, numeric(1), data = d))
  expect_equal(res[["Chisq diff"]][-1L], unname(hand), tolerance = 1e-6)
  # a clean nested chain is valid everywhere
  expect_identical(unname(attr(res, "p_valid")), c(NA, TRUE, TRUE, TRUE))
  # planted defect: p from the row's own df instead of the difference
  mutated <- qa_mutated(".sem_anova_twolevel", "p = stats::pchisq(diff, df = ddf",
                        "p = stats::pchisq(diff, df = df[[i]]",
                        anova(fits$f0, fits$f1, fits$f2, fits$f3)[["Pr(>Chisq)"]])
  expect_failure(expect_equal(mutated[-1L], lav[["Pr(>Chisq)"]][-1L], tolerance = 1e-6))
})

test_that("QA O2: reversed order and an equality in the full fit (eq -> both zero) agree with lavaan", {
  skip_if_not_installed("lavaan")
  d <- qa_data()
  m_eq <- paste0(tl_lavaan_model, "\n  a_w == a_b\n")
  m_zero <- "level: 1\n  M ~ 0*X\n  Y ~ b_w*M + cp_w*X\nlevel: 2\n  M ~ 0*X\n  Y ~ b_b*M + cp_b*X\n"
  f_eq <- qa_fit(m_eq, d)
  f_zero <- qa_fit(m_zero, d)
  lav <- suppressWarnings(lavaan::lavTestLRT(qa_lav(m_eq, d), qa_lav(m_zero, d)))
  for (res in list(anova(f_eq, f_zero), anova(f_zero, f_eq))) {
    expect_equal(res[["Chisq diff"]][2L], lav[["Chisq diff"]][2L], tolerance = 1e-6)
    expect_equal(res[["Df diff"]][2L], 1)
  }
  # only the within slope fixed (the between slope stays free): the tie is not kept, so not nested (df 2 against 1)
  f_w <- qa_fit("level: 1\n  M ~ 0*X\n  Y ~ b_w*M + 0*X\nlevel: 2\n  M ~ a_b*X\n  Y ~ b_b*M + cp_b*X\n", d)
  err <- tryCatch(anova(f_eq, f_w), error = function(e) e)
  expect_s3_class(err, "medfit_error_twolevel_incomparable")
  expect_identical(err$check, "nesting")
})

test_that("QA O3, rule 1: a row only the restricted fit has and leaves free is refused; rule 1 off accepts it", {
  d <- qa_data()
  # the full fit omits the level-2 Y ~ X row (fixed at 0); the restricted fit frees it and drops three level-1 rows
  f <- qa_fit("level: 1\n  M ~ a_w*X\n  Y ~ b_w*M + cp_w*X\nlevel: 2\n  M ~ a_b*X\n  Y ~ b_b*M\n", d)
  r <- qa_fit("level: 1\n  M ~ 0*X\n  Y ~ 0*M + 0*X\nlevel: 2\n  M ~ a_b*X\n  Y ~ b_b*M + cp_b*X\n", d)
  expect_gt(r@df, f@df)
  err <- tryCatch(anova(f, r), error = function(e) e)
  expect_s3_class(err, "medfit_error_twolevel_incomparable")
  expect_identical(err$check, "nesting")
  expect_match(conditionMessage(err), "level 2: Y ~ X", fixed = TRUE)
  mutated <- qa_mutated(".sem_anova_twolevel_nested",
                        "fixed_keys <- unique(c(fr$key[!fr$free], setdiff(rr$key, fr$key)))",
                        "fixed_keys <- unique(fr$key[!fr$free])", anova(f, r)[["Chisq diff"]][2L])
  expect_true(is.finite(mutated))
})

test_that("QA O4, rule 6: the same inequality text on swapped rows is not the full fit's inequality", {
  d <- qa_data()
  f <- qa_fit(paste0(tl_lavaan_model, "\n  a_b > a_w\n"), d)
  # the labels swap their rows: the text 'a_b > a_w' is the reverse inequality here
  swapped <- paste0("level: 1\n  M ~ a_b*X\n  Y ~ b_w*M + cp_w*X\nlevel: 2\n  M ~ a_w*X\n  Y ~ b_b*M + cp_b*X\n",
                    "  a_b > a_w\n  cp_w == 0\n")
  r <- qa_fit(swapped, d)
  err <- tryCatch(anova(f, r), error = function(e) e)
  expect_s3_class(err, "medfit_error_twolevel_incomparable")
  expect_identical(err$check, "nesting")
  expect_match(conditionMessage(err), "the constraint 'a_b > a_w'", fixed = TRUE)
  mutated <- qa_mutated(".sem_anova_twolevel_nested", "if (is.na(k) || !same_rows(i, k)) {", "if (is.na(k)) {",
                        anova(f, r)[["Chisq diff"]][2L])
  expect_true(is.finite(mutated))
})

test_that("QA O4 planted defect: the union-of-keys comparison of rule 6 accepts the swapped-label pair (3.2637)", {
  d <- qa_data()
  f <- qa_fit(paste0(tl_lavaan_model, "\n  a_b > a_w\n"), d)
  swapped <- paste0("level: 1\n  M ~ a_b*X\n  Y ~ b_w*M + cp_w*X\nlevel: 2\n  M ~ a_w*X\n  Y ~ b_b*M + cp_b*X\n",
                    "  a_b > a_w\n  cp_w == 0\n")
  r <- qa_fit(swapped, d)
  # the old comparison: which level-aware keys a row touches, as a set, without which key carries which sign
  union_sig <- function(rows, a, b) sort(unique(rows$key[rows$index %in% which(abs(a) > 0)]))
  union_same <- function(fr, rr, a_f, b_f, a_r, b_r) identical(union_sig(fr, a_f, b_f), union_sig(rr, a_r, b_r))
  res <- with_mocked_bindings(anova(f, r), .sem_anova_ineq_row_same = union_same, .package = "medfit")
  expect_equal(res[["Chisq diff"]][2L], 3.2637, tolerance = 1e-3)
})

test_that("QA O4b, D-A: a swapped-label inequality only the restricted fit has is a boundary, not a kept row", {
  d <- qa_data()
  f <- qa_fit(tl_lavaan_model, d)
  swapped <- paste0("level: 1\n  M ~ a_b*X\n  Y ~ b_w*M + cp_w*X\nlevel: 2\n  M ~ a_w*X\n  Y ~ b_b*M + cp_b*X\n",
                    "  a_w > a_b\n  cp_w == 0\n")
  r <- qa_fit(swapped, d)
  # `a_w > a_b` reads level 2 above level 1 here and binds (a tie). The full fit has no inequality, so the pair is
  # nested by rules 1 to 5 and the restricted inequality is a restriction the test adds
  res <- NULL
  expect_warning(res <- anova(f, r), "the constraint 'a_w > a_b'", fixed = TRUE)
  expect_identical(unname(attr(res, "p_valid")), c(NA, FALSE))
})

test_that("QA O5, K8b: a real near-zero level-2 variance warns without a mock and leaves p_valid TRUE", {
  withr::local_seed(36L)
  sizes <- rep(6, 40)
  sw <- tl_sigma(0.5, 0.4, 0.2, 1.0, 0.8, 0.9)
  sb <- tl_sigma(0.3, 0.6, 0.1, 0.7, 0.5, 0.03)
  cl <- rep(seq_along(sizes), sizes)
  u <- matrix(stats::rnorm(40 * 3), ncol = 3) %*% chol(sb)
  e <- matrix(stats::rnorm(length(cl) * 3), ncol = 3) %*% chol(sw)
  d <- data.frame(cluster = cl, sweep(u[cl, ] + e, 2, c(1.5, -0.8, 2.2), `+`))
  names(d)[2:4] <- c("X", "M", "Y")
  f <- qa_fit(tl_lavaan_model, d)
  r <- qa_fit(paste0(tl_lavaan_model, "\n  a_w == a_b\n"), d)
  vy <- r@table$est[r@table$level == 2L & r@table$lhs == "Y" & r@table$op == "~~" & r@table$rhs == "Y"]
  skip_if_not(vy > 0 && vy < 0.01, "the simulated level-2 variance is not near zero")
  res <- NULL
  expect_warning(res <- anova(f, r), class = "medfit_warning_twolevel_near_boundary")
  expect_no_warning(suppressWarnings(anova(f, r)), class = "medfit_warning_twolevel_boundary")
  expect_identical(unname(attr(res, "p_valid")), c(NA, TRUE))
  # the statistic is untouched by the warning: the hand likelihood
  expect_equal(res[["Chisq diff"]][2L], -2 * (qa_hand(r, d) - qa_hand(f, d)), tolerance = 1e-6)
  # planted defect: the check read at a shifted theta no longer sees the near-zero variance
  expect_no_warning(qa_mutated(".sem_anova_twolevel_boundary", "theta = restricted@theta, par_map",
                               "theta = restricted@theta + 0.5, par_map", anova(f, r)))
})

test_that("QA O6: a difference between -1e-6 and 0 is a zero statistic with p 1; clamp off gives a negative one", {
  d <- qa_data()
  f <- qa_fit(tl_lavaan_model, d)
  r <- qa_fit(paste0(tl_lavaan_model, "\n  a_w == a_b\n"), d)
  r@f <- f@f - 1e-9 # n_obs * 1e-9 is far inside the -1e-6 tolerance
  res <- anova(f, r)
  expect_identical(res[["Chisq diff"]][2L], 0)
  expect_identical(res[["Pr(>Chisq)"]][2L], 1)
  mutated <- qa_mutated(".sem_anova_twolevel", "diff <- max(diff, 0)", "diff <- diff",
                        anova(f, r)[["Chisq diff"]][2L])
  expect_lt(mutated, 0)
})

# rule 6, other writings of the same inequality: the rows are matched by text first and compared by (coefficient,
# level-aware key) pairs second, so every rewrite that changes the text is a refusal (never a number) and only the
# same text on the same rows is accepted. Rewrites that mean the same (`a_w < a_b`, `2*a_b > 2*a_w`) are false
# refusals, the safe direction.
qa_rule6_swapped <- function(extra) {
  paste0("level: 1\n  M ~ a_b*X\n  Y ~ b_w*M + cp_w*X\nlevel: 2\n  M ~ a_w*X\n  Y ~ b_b*M + cp_b*X\n", extra)
}

test_that("QA O7, rule 6: rewrites of an inequality are refused, the same text on the same rows is accepted", {
  d <- qa_data()
  f <- qa_fit(paste0(tl_lavaan_model, "\n  a_b > a_w\n"), d)
  refused <- c("a_w < a_b", "2*a_b > 2*a_w", "a_b - a_w > 0", "a_b > a_w + 0.2")
  for (ineq in refused) {
    r <- qa_fit(paste0(tl_lavaan_model, "\n  ", ineq, "\n  cp_w == 0\n"), d)
    err <- tryCatch(anova(f, r), error = function(e) e)
    expect_s3_class(err, "medfit_error_twolevel_incomparable")
    expect_identical(err$check, "nesting")
  }
  # a constant that differs is refused; the same constant on the same text is a number
  f_c <- qa_fit(paste0(tl_lavaan_model, "\n  a_b > a_w + 0.1\n"), d)
  r_c <- qa_fit(paste0(tl_lavaan_model, "\n  a_b > a_w + 0.1\n  cp_w == 0\n"), d)
  expect_true(is.finite(anova(f_c, r_c)[["Chisq diff"]][2L]))
  r_c2 <- qa_fit(paste0(tl_lavaan_model, "\n  a_b > a_w + 0.2\n  cp_w == 0\n"), d)
  expect_s3_class(tryCatch(anova(f_c, r_c2), error = function(e) e), "medfit_error_twolevel_incomparable")
  # the same meaning with the labels on swapped rows and the text reversed is still a refusal (a false refusal)
  r_e <- qa_fit(qa_rule6_swapped("  a_w > a_b\n  cp_w == 0\n"), d)
  expect_s3_class(tryCatch(anova(f, r_e), error = function(e) e), "medfit_error_twolevel_incomparable")
})

test_that("QA O7b, rule 6: a multi-label row on swapped rows is refused; the union-of-keys comparison accepts it", {
  d <- qa_data()
  row <- "  a_b + b_b > a_w + b_w\n"
  f <- qa_fit(paste0(tl_lavaan_model, "\n", row), d)
  r_same <- qa_fit(paste0(tl_lavaan_model, "\n", row, "  cp_w == 0\n"), d)
  expect_true(is.finite(anova(f, r_same)[["Chisq diff"]][2L]))
  r_swap <- qa_fit(qa_rule6_swapped(paste0(row, "  cp_w == 0\n")), d)
  err <- tryCatch(anova(f, r_swap), error = function(e) e)
  expect_s3_class(err, "medfit_error_twolevel_incomparable")
  expect_match(conditionMessage(err), "the constraint 'a_b + b_b > a_w + b_w'", fixed = TRUE)
  # the labels b_w and b_b kept their rows but the text pairs them with the other a: a different row
  r_mix <- qa_fit(paste0(tl_lavaan_model, "\n  a_b + b_w > a_w + b_b\n  cp_w == 0\n"), d)
  expect_s3_class(tryCatch(anova(f, r_mix), error = function(e) e), "medfit_error_twolevel_incomparable")
  # planted defect: the union of keys is the same set on both sides of the swap
  union_sig <- function(rows, a, b) sort(unique(rows$key[rows$index %in% which(abs(a) > 0)]))
  union_same <- function(fr, rr, a_f, b_f, a_r, b_r) identical(union_sig(fr, a_f, b_f), union_sig(rr, a_r, b_r))
  res <- with_mocked_bindings(anova(f, r_swap), .sem_anova_ineq_row_same = union_same, .package = "medfit")
  expect_true(is.finite(res[["Chisq diff"]][2L]))
})

test_that("QA O8: the two-level bound-active warning is classed; the single-level one stays unclassed", {
  d <- qa_data()
  f <- qa_fit(tl_lavaan_model, d)
  r <- qa_fit(paste0(tl_lavaan_model, "\n  a_b > 0.9\n  cp_w == 0\n"), d)
  skip_if_not(abs(r@theta[["a_b"]] - 0.9) < 1e-6, "the bound is not active on this data")
  w <- NULL
  res <- withCallingHandlers(anova(f, r), warning = function(x) {
    w <<- c(w, list(x))
    invokeRestart("muffleWarning")
  })
  expect_true(any(vapply(w, inherits, logical(1), what = "medfit_warning_twolevel_boundary")))
  expect_identical(unname(attr(res, "p_valid")), c(NA, FALSE))
  # single level: the same warning text, no class beyond the base ones
  set.seed(11)
  s <- data.frame(X = stats::rnorm(500))
  s$M <- 0.5 * s$X + stats::rnorm(500)
  s$Y <- 0.4 * s$M + 0.2 * s$X + stats::rnorm(500)
  base <- "M ~ a*X\nY ~ b*M + cp*X"
  sf <- suppressMessages(fit_sem(paste0(base, "\na > 0"), s, fixed_x = FALSE, meanstructure = NULL))
  sn <- suppressMessages(fit_sem(paste0(base, "\na > 0\na == 0"), s, fixed_x = FALSE, meanstructure = NULL))
  ws <- NULL
  withCallingHandlers(anova(sf, sn), warning = function(x) {
    ws <<- x
    invokeRestart("muffleWarning")
  })
  expect_false(is.null(ws))
  expect_identical(class(ws), c("simpleWarning", "warning", "condition"))
})

test_that("QA fix B/D (two levels): an omitted path at a full-model bound of 0 is the boundary, warned once", {
  d <- tl_data_balanced()
  fit2 <- function(s) suppressMessages(suppressWarnings(fit_sem(s, d, cluster = "cluster")))
  full <- fit2(paste0(tl_lavaan_model, "\n  cp_b > 0\n"))
  expect_gt(full@theta[["cp_b"]], 1e-3)  # inactive at the full fit: the null (cp_b = 0) sits on its bound
  omitted <- fit2(sub(" + cp_b*X", "", tl_lavaan_model, fixed = TRUE))
  w <- NULL
  res <- withCallingHandlers(anova(full, omitted), warning = function(x) {
    w <<- c(w, list(x))
    invokeRestart("muffleWarning")
  })
  # the same null written as a fixed 0 in the syntax is the same boundary null, with the same LR; both are flagged
  # (the K8a dedupe of `.sem_anova_twolevel_nested()` must drop only a level-2 variance fixed at 0, not every zero row)
  fixed0 <- fit2(sub("cp_b*X", "0*X", tl_lavaan_model, fixed = TRUE))
  res0 <- suppressWarnings(anova(full, fixed0))
  expect_equal(res[["Chisq diff"]][2L], res0[["Chisq diff"]][2L], tolerance = 1e-6)
  expect_identical(unname(attr(res0, "p_valid")), c(NA, FALSE))
  expect_identical(unname(attr(res, "p_valid")), c(NA, FALSE))
  expect_length(w, 1L)
  expect_s3_class(w[[1L]], "medfit_warning_twolevel_boundary")
  # control: a bound that holds well away from 0 is an interior null
  inside <- fit2(paste0(tl_lavaan_model, "\n  cp_b > -5\n"))
  expect_no_warning(res_in <- anova(inside, omitted))
  expect_identical(unname(attr(res_in, "p_valid")), c(NA, TRUE))
})

test_that("QA fix D (two levels): one cause is one clause; the K8a variance row is not named again", {
  d <- tl_data_balanced()
  fit2 <- function(s) suppressMessages(suppressWarnings(fit_sem(s, d, cluster = "cluster")))
  f2 <- fit2(paste0(tl_lavaan_model, "  Y ~~ vy*Y\n  vy > 0\n  vy < 50\n"))
  r2 <- fit2(paste0(tl_lavaan_model, "  Y ~~ 0*Y\n"))
  w <- NULL
  res <- withCallingHandlers(anova(f2, r2), warning = function(x) {
    w <<- c(w, conditionMessage(x))
    invokeRestart("muffleWarning")
  })
  expect_length(w, 1L)
  expect_match(w, "fixes the level-2 variance of Y at 0", fixed = TRUE)
  expect_no_match(w, "a bound of", fixed = TRUE)
  expect_no_match(w, "at 0 and ", fixed = TRUE)
  expect_identical(unname(attr(res, "p_valid")), c(NA, FALSE))
})

# ---- QA re-pass of daecd454 (fix round 2) ---------------------------------------------------------------------------
test_that("QA r2: a two-level slope at a full bound of 0 is flagged once however the restricted fit zeroes it", {
  d <- tl_data_balanced()
  fit2 <- function(s) suppressMessages(suppressWarnings(fit_sem(s, d, cluster = "cluster")))
  collect <- function(full, restricted) {
    w <- NULL
    res <- withCallingHandlers(anova(full, restricted), warning = function(x) {
      w <<- c(w, list(x))
      invokeRestart("muffleWarning")
    })
    list(res = res, w = w)
  }
  one_warning <- function(full, restricted) {
    out <- collect(full, restricted)
    expect_length(out$w, 1L)
    expect_s3_class(out$w[[1L]], "medfit_warning_twolevel_boundary")
    expect_identical(unname(attr(out$res, "p_valid")), c(NA, FALSE))
  }
  full_a <- fit2(paste0(tl_lavaan_model, "\n  a_b > 0\n"))
  one_warning(full_a, fit2(sub("a_b*X", "0*X", tl_lavaan_model, fixed = TRUE)))
  full_c <- fit2(paste0(tl_lavaan_model, "\n  cp_b > 0\n"))
  one_warning(full_c, fit2(sub("cp_b*X", "0*X", tl_lavaan_model, fixed = TRUE)))
  one_warning(full_c, fit2(sub(" + cp_b*X", "", tl_lavaan_model, fixed = TRUE)))
  # control: a bound that does not touch 0 gives an interior null
  loose <- fit2(paste0(tl_lavaan_model, "\n  a_b > -5\n"))
  out <- collect(loose, fit2(sub("a_b*X", "0*X", tl_lavaan_model, fixed = TRUE)))
  expect_length(out$w, 0L)
  expect_identical(unname(attr(out$res, "p_valid")), c(NA, TRUE))
})

test_that("round 6 fix 1 (two levels): opposite ends of the same interval are different bounds", {
  d <- tl_data_balanced()
  fit2 <- function(s) suppressMessages(suppressWarnings(fit_sem(s, d, cluster = "cluster")))
  bounds <- "\n  cp_b > 0.28\n  cp_b < 0.33\n"
  full <- fit2(paste0(tl_lavaan_model, bounds))
  # the full fit sits at the lower end, the restricted fit at the upper end
  restricted <- fit2(paste0(tl_lavaan_model, bounds, "  b_b == 0\n"))
  expect_equal(full@theta[["cp_b"]], 0.28, tolerance = 1e-6)
  expect_equal(restricted@theta[["cp_b"]], 0.33, tolerance = 1e-6)
  w <- NULL
  res <- withCallingHandlers(anova(full, restricted), warning = function(x) {
    w <<- c(w, list(x))
    invokeRestart("muffleWarning")
  })
  expect_identical(unname(attr(res, "p_valid")), c(NA, FALSE))
  expect_length(w, 1L)
  expect_s3_class(w[[1L]], "medfit_warning_twolevel_boundary")
  expect_match(conditionMessage(w[[1L]]), "a bound on cp_b", fixed = TRUE)
  # control: the same end at both fits is the shared bound the rule keeps
  same_end <- fit2(paste0(tl_lavaan_model, bounds, "  b_b == 0.9\n"))
  expect_equal(same_end@theta[["cp_b"]], 0.28, tolerance = 1e-6)
  expect_no_warning(res2 <- anova(full, same_end), class = "medfit_warning_twolevel_boundary")
  expect_identical(unname(attr(res2, "p_valid")), c(NA, TRUE))
})
