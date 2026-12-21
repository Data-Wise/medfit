# Issue 746 (#708 review, spec row F24): single-level anova() reported p_valid = TRUE, with no warning, when the
# restricted fit carries a bound or an inequality that is active at its solution and absent from the full fit or
# inactive there. The statistic is then not chi-square(df), so the p-value is not valid. Design: Opus, 2026-12-21.
# Hole (a): an inequality of the full fit counted as kept when the text matched, though swapped labels reverse it.
# Oracles: the same restricted fit with the bound replaced by a fixed value gives the same LR (df differs); lavaan
# lavTestLRT on the fixed-value pair; the LR and p-value of every case are unchanged, only p_valid and the warning move.
# Planted defects: the helper returns nothing; the "active at the full fit" clause is dropped; the signature check off.

skip_on_cran()

ro_base <- "mediator1 ~ a*treatment\noutcome ~ b*mediator1 + cp*treatment"
ro_fit <- function(extra = "") {
  syntax <- if (nzchar(extra)) paste(ro_base, extra, sep = "\n") else ro_base
  fit_sem(syntax, medfit::mediation_demo)
}
# the same labels on the other rows: `b > a` now reads the reverse constraint
ro_swapped <- function() {
  syntax <- "mediator1 ~ b*treatment\noutcome ~ a*mediator1 + cp*treatment\nb > a\ncp == 0"
  fit_sem(syntax, medfit::mediation_demo)
}
ro_flagged <- function(full, restricted) {
  warned <- character()
  res <- withCallingHandlers(anova(full, restricted), warning = function(w) {
    warned <<- c(warned, conditionMessage(w))
    invokeRestart("muffleWarning")
  })
  list(res = res, valid = unname(attr(res, "p_valid")[[2L]]), warned = warned,
       lr = res[["Chisq diff"]][2L], p = res[["Pr(>Chisq)"]][2L])
}

test_that("#746 case 1: a one-label bound only the restricted fit has, active there, is flagged", {
  out <- ro_flagged(ro_fit(), ro_fit("a > 0.9\ncp == 0"))
  expect_equal(out$lr, 16.79824, tolerance = 1e-6)
  expect_false(out$valid)
  expect_length(out$warned, 1L)
  expect_match(out$warned, "a bound on a is active at 'restricted'", fixed = TRUE)
  expect_match(out$warned, "not chi-square(df)", fixed = TRUE)
})

test_that("#746 case 2: a shared bound inactive at the full fit and active at the restricted fit is flagged", {
  full <- ro_fit("cp < 0.05")
  expect_lt(full@theta[["cp"]], 0.05 - 1e-3)
  out <- ro_flagged(full, ro_fit("cp < 0.05\nb == 0"))
  expect_equal(out$lr, 167.6522, tolerance = 1e-6)
  expect_false(out$valid)
  expect_length(out$warned, 1L)
  expect_match(out$warned, "a bound on cp", fixed = TRUE)
})

test_that("#746 case 3: a two-label inequality only the restricted fit has, active there, is flagged", {
  out <- ro_flagged(ro_fit(), ro_fit("b < a\ncp == 0"))
  expect_equal(out$lr, 4.979428, tolerance = 1e-6)
  expect_false(out$valid)
  expect_length(out$warned, 1L)
  expect_match(out$warned, "the constraint 'b < a'", fixed = TRUE)
})

test_that("controls: a bound or inequality that does not move the reference distribution is not flagged", {
  base_lr <- 0.1334628
  # no bound at all
  clean <- ro_flagged(ro_fit(), ro_fit("cp == 0"))
  expect_equal(clean$lr, base_lr, tolerance = 1e-6)
  expect_true(clean$valid)
  expect_length(clean$warned, 0L)
  # a bound active at both fits, the same bound
  both <- ro_flagged(ro_fit("a > 0.9"), ro_fit("a > 0.9\ncp == 0"))
  expect_true(both$valid)
  expect_length(both$warned, 0L)
  # a bound only the restricted fit has, inactive there
  inactive <- ro_flagged(ro_fit(), ro_fit("a > 0.1\ncp == 0"))
  expect_equal(inactive$lr, base_lr, tolerance = 1e-6)
  expect_true(inactive$valid)
  expect_length(inactive$warned, 0L)
  # an inequality row of the full fit, active there, kept as it is
  full_row <- ro_fit("a - b > -0.2")
  expect_equal(full_row@theta[["a"]] - full_row@theta[["b"]], -0.2, tolerance = 1e-5)
  kept <- ro_flagged(full_row, ro_fit("a - b > -0.2\ncp == 0"))
  expect_true(kept$valid)
  expect_length(kept$warned, 0L)
  # an inequality row only the restricted fit has, inactive there
  slack <- ro_flagged(ro_fit(), ro_fit("a - b > -5\ncp == 0"))
  expect_equal(slack$lr, base_lr, tolerance = 1e-6)
  expect_true(slack$valid)
  expect_length(slack$warned, 0L)
})

test_that("a nonlinear inequality only the restricted fit has, active there, is flagged; one held at both is not", {
  fit <- function(extra) suppressWarnings(ro_fit(extra))  # a nonlinear row tries several starts and may say so
  r_only <- ro_flagged(fit(""), fit("a*b > 0.5\ncp == 0"))
  expect_false(r_only$valid)
  expect_match(r_only$warned, "the constraint 'a*b > 0.5'", fixed = TRUE)
  both <- ro_flagged(fit("a*b > 0.5"), fit("a*b > 0.5\ncp == 0"))
  expect_true(both$valid)
  expect_length(both$warned, 0L)
})

test_that("LR and p never change, only p_valid and the warning, against the same fit without the bound", {
  bounded <- suppressWarnings(anova(ro_fit(), ro_fit("a > 0.9\ncp == 0")))
  # the flagged pair differs from the plain pair only through the bound's effect on the restricted fit; the
  # discrepancy and the df difference are those of the fits, so the chi-square p-value is computed as before
  expect_equal(bounded[["Df diff"]][2L], 1)
  expect_equal(bounded[["Pr(>Chisq)"]][2L], stats::pchisq(bounded[["Chisq diff"]][2L], 1, lower.tail = FALSE))
})

test_that("oracle: the bound replaced by its value gives the same LR, and lavaan gives it too", {
  flagged <- suppressWarnings(anova(ro_fit(), ro_fit("a > 0.9\ncp == 0")))
  fixed_pair <- ro_flagged(ro_fit(), ro_fit("a == 0.9\ncp == 0"))
  expect_equal(fixed_pair$lr, flagged[["Chisq diff"]][2L], tolerance = 1e-6)
  expect_equal(fixed_pair$res[["Df diff"]][2L], 2)
  expect_true(fixed_pair$valid)
  expect_length(fixed_pair$warned, 0L)
  skip_if_not_installed("lavaan")
  d <- medfit::mediation_demo
  lav <- function(extra) lavaan::sem(paste(ro_base, extra, sep = "\n"), d, fixed.x = TRUE, meanstructure = TRUE)
  lr <- lavaan::lavTestLRT(lav(""), lav("a == 0.9\ncp == 0"))
  expect_equal(fixed_pair$lr, lr[["Chisq diff"]][2L], tolerance = 1e-6)
})

test_that("hole (a): an inequality of the full fit is not kept by the same text on swapped labels", {
  full <- ro_fit("b > a")
  swapped <- ro_swapped()
  expect_error(anova(full, swapped), "is not nested in .*does not keep the constraint 'b > a'")
  # the same labels on the same rows are kept
  same <- fit_sem(paste(ro_base, "b > a\ncp == 0", sep = "\n"), medfit::mediation_demo)
  expect_no_error(suppressWarnings(anova(full, same)))
})

test_that("Codex T2: a restricted fit that fixes a parameter at the full fit's bound is on the boundary", {
  full <- ro_fit("a > 0.4")
  expect_gt(full@theta[["a"]], 0.4 + 1e-3)  # the bound is inactive at the full fit
  at_bound <- fit_sem("mediator1 ~ 0.4*treatment\noutcome ~ b*mediator1 + cp*treatment", medfit::mediation_demo)
  out <- ro_flagged(full, at_bound)
  expect_equal(out$lr, 0.270566, tolerance = 1e-5)
  expect_false(out$valid)
  expect_length(out$warned, 1L)
  expect_match(out$warned, "a fixed at 0.4, a bound of 'full', is active at 'restricted'", fixed = TRUE)
  # control: a value strictly inside the bound is an interior null
  inside <- fit_sem("mediator1 ~ 0.5*treatment\noutcome ~ b*mediator1 + cp*treatment", medfit::mediation_demo)
  ok <- ro_flagged(full, inside)
  expect_true(ok$valid)
  expect_length(ok$warned, 0L)
  # control: the full fit has no bound
  free <- ro_flagged(ro_fit(), at_bound)
  expect_true(free$valid)
  expect_length(free$warned, 0L)
})

test_that("planted defect: without the fixed-at-bound check the boundary null passes silently", {
  full <- ro_fit("a > 0.4")
  at_bound <- fit_sem("mediator1 ~ 0.4*treatment\noutcome ~ b*mediator1 + cp*treatment", medfit::mediation_demo)
  expect_false(ro_flagged(full, at_bound)$valid)
  res <- testthat::with_mocked_bindings(
    ro_flagged(full, at_bound), .sem_anova_fixed_at_bound = function(full, restricted) character()
  )
  expect_true(res$valid)
  expect_length(res$warned, 0L)
})

test_that("planted defects: each part of the rule is needed", {
  full_p <- ro_fit()
  r1 <- ro_fit("a > 0.9\ncp == 0")
  # the helper returns nothing: the R-only bound is silent and p_valid is TRUE
  res <- testthat::with_mocked_bindings(
    ro_flagged(full_p, r1), .sem_anova_restricted_only = function(full, restricted) character()
  )
  expect_true(res$valid)
  expect_length(res$warned, 0L)
  expect_false(ro_flagged(full_p, r1)$valid)
  # the "active at the full fit" clause dropped: an inequality kept and active at both fits is flagged
  full_row <- ro_fit("a - b > -0.2")
  r_row <- ro_fit("a - b > -0.2\ncp == 0")
  expect_true(ro_flagged(full_row, r_row)$valid)
  loose <- sem_mutate(.sem_anova_restricted_only, "ineq_f$b[i] > -1e-06", "ineq_f$b[i] > 1e+06")
  mutated <- testthat::with_mocked_bindings(
    ro_flagged(full_row, r_row), .sem_anova_restricted_only = loose
  )
  expect_false(mutated$valid)
  # the signature check off: the swapped-label pair is accepted as nested
  full_s <- ro_fit("b > a")
  swapped <- ro_swapped()
  accepted <- testthat::with_mocked_bindings(
    suppressWarnings(anova(full_s, swapped)), .sem_anova_ineq_signature = function(rows, a, b) "same"
  )
  expect_equal(accepted[["Chisq diff"]][2L], 4.979428, tolerance = 1e-5)
  expect_error(anova(full_s, swapped), "does not keep the constraint 'b > a'")
})
