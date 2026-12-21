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

# An inequality or bound held active at both fits is not flagged. This is an approximation (the exact reference with a
# nuisance bound on the boundary at both fits is a chi-bar-square mixture; Opus's Gaussian check gave size 0.050 to
# 0.054), kept as the rule: the control below pins the rule, not an exact validity claim.
test_that("controls (an approximation): a bound or inequality that does not move the reference is not flagged", {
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
  expect_match(out$warned, "'restricted' fixes a at 0.4, a bound of 'full'", fixed = TRUE)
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
  # the row comparison off: the swapped-label pair is accepted as nested
  full_s <- ro_fit("b > a")
  swapped <- ro_swapped()
  accepted <- testthat::with_mocked_bindings(
    suppressWarnings(anova(full_s, swapped)), .sem_anova_ineq_row_same = function(fr, rr, a_f, b_f, a_r, b_r) TRUE
  )
  expect_equal(accepted[["Chisq diff"]][2L], 4.979428, tolerance = 1e-5)
  expect_error(anova(full_s, swapped), "does not keep the constraint 'b > a'")
})

# ---- fix round 1 (Codex and Opus reviews of aa937d31): A to D, G ---------------------------------------------------
ro_demo <- function(syntax) suppressWarnings(fit_sem(syntax, medfit::mediation_demo))
ro_no_cp <- "mediator1 ~ a*treatment\noutcome ~ b*mediator1"
# the same rows with the labels of `a` and `b` swapped
ro_swapped_base <- "mediator1 ~ b*treatment\noutcome ~ a*mediator1 + cp*treatment"

test_that("fix A: an inequality reached through a definition that changed is not the same constraint", {
  # Codex: `d := b - a` (linear) in the full fit, `d := a * b` (nonlinear) in the restricted fit, same text `d > 0`
  full <- ro_fit("d := b - a\nd > 0")
  expect_error(anova(full, ro_fit("d := a*b\nd > 0\ncp == 0")),
               "is not nested in .*does not keep the constraint 'd > 0'")
  # the reverse: nonlinear in the full fit, linear in the restricted fit
  expect_error(anova(ro_demo(paste(ro_base, "d := a*b\nd > 0", sep = "\n")), ro_fit("d := b - a\nd > 0\ncp == 0")),
               "does not keep the constraint 'd > 0'")
  # a different linear definition under the same text
  expect_error(anova(full, ro_fit("d := a - b\nd > 0\ncp == 0")), "does not keep the constraint 'd > 0'")
})

test_that("fix A: a nonlinear inequality on swapped labels is not the same constraint", {
  # Opus: `a < b*b` reads other rows when the labels are swapped
  full <- ro_demo(paste(ro_base, "a < b*b", sep = "\n"))
  swapped <- ro_demo(paste(ro_swapped_base, "a < b*b\ncp == 0", sep = "\n"))
  expect_error(anova(full, swapped), "does not keep the constraint 'a < b\\*b'")
})

test_that("fix A controls: the same nonlinear or defined inequality on the same rows is kept", {
  same_nl <- ro_flagged(ro_demo(paste(ro_base, "a < b*b", sep = "\n")),
                        ro_demo(paste(ro_base, "a < b*b\ncp == 0", sep = "\n")))
  expect_gt(same_nl$lr, 0)
  expect_true(same_nl$valid)
  same_def <- ro_flagged(ro_fit("d := b - a\nd > 0"), ro_fit("d := b - a\nd > 0\ncp == 0"))
  expect_equal(same_def$lr, 0.1334628, tolerance = 1e-6)
  same_nl_def <- ro_flagged(ro_demo(paste(ro_base, "d := a*b\nd > 0.01", sep = "\n")),
                            ro_demo(paste(ro_base, "d := a*b\nd > 0.01\ncp == 0", sep = "\n")))
  expect_true(same_nl_def$valid)
})

test_that("fix B: an omitted path is fixed at 0, so a full-model bound that excludes 0 is not kept", {
  cp_hat <- ro_fit()@theta[["cp"]]
  bound <- sprintf("cp %s %.16g", if (cp_hat > 0) ">" else "<", cp_hat / 2)
  expect_error(anova(ro_fit(bound), ro_demo(ro_no_cp)),
               "is not nested in .*does not keep the bound on outcome ~ treatment")
  # a bound that holds at 0 is kept; 0 inside the bound is an interior null
  inside <- ro_flagged(ro_fit("cp > -5"), ro_demo(ro_no_cp))
  expect_true(inside$valid)
  expect_length(inside$warned, 0L)
  # 0 equal to the bound: the null is on the boundary of the full fit's space (fixed-at-bound flag)
  at_zero <- ro_flagged(ro_fit("cp > 0"), ro_demo(ro_no_cp))
  expect_false(at_zero$valid)
  expect_match(at_zero$warned, "'restricted' fixes cp at 0, a bound of 'full'", fixed = TRUE)
})

test_that("fix C: a label tie in the restricted fit keeps an inequality of the full fit", {
  tied <- "mediator1 ~ a*treatment\noutcome ~ b*mediator1 + a*treatment"
  out <- ro_flagged(ro_fit("b > a"), ro_demo(paste(tied, "b > a", sep = "\n")))
  expect_equal(out$lr, 7.182402, tolerance = 1e-6)
  expect_true(out$valid)
  # the same model with the tie written as an equality was accepted on dev and still is
  eq <- ro_flagged(ro_fit("b > a"), ro_fit("b > a\ncp == a"))
  expect_equal(eq$lr, 7.182402, tolerance = 1e-6)
  # the swapped-label refusal still works
  expect_error(anova(ro_fit("b > a"), ro_swapped()), "does not keep the constraint 'b > a'")
})

test_that("fix G: the helper refuses on a partable that does not line up with the table", {
  full <- ro_fit("b > a")
  same <- ro_fit("b > a\ncp == 0")
  expect_no_error(suppressWarnings(anova(full, same)))
  rows_of <- .sem_anova_rows
  misaligned <- function(m) {
    rows <- rows_of(m)
    rows$aligned <- FALSE
    rows$index <- NA_integer_
    rows
  }
  expect_error(
    testthat::with_mocked_bindings(anova(full, same), .sem_anova_rows = misaligned),
    "do not line up with its rows"
  )
})

test_that("fix A, B planted defects: each new check is needed", {
  # the tree comparison off (the full fit's labels are not mapped): the swapped-label nonlinear row is accepted
  full <- ro_demo(paste(ro_base, "a < b*b", sep = "\n"))
  swapped <- ro_demo(paste(ro_swapped_base, "a < b*b\ncp == 0", sep = "\n"))
  expect_error(anova(full, swapped), "does not keep the constraint")
  accepted <- testthat::with_mocked_bindings(
    suppressWarnings(anova(full, swapped)), .sem_anova_tree_same = function(...) TRUE
  )
  expect_gt(accepted[["Chisq diff"]][2L], 0)
  # the meaning check off: a definition that changed from linear to nonlinear under the same text is accepted
  linear <- ro_fit("d := b - a\nd > 0")
  changed <- ro_fit("d := a*b\nd > 0\ncp == 0")
  expect_error(anova(linear, changed), "does not keep the constraint 'd > 0'")
  res <- testthat::with_mocked_bindings(
    suppressWarnings(anova(linear, changed)), .sem_anova_ineq_meaning = function(full, restricted) logical()
  )
  expect_equal(res[["Chisq diff"]][2L], 0.1334628, tolerance = 1e-5)
  # the omitted-row bound check off: the missing path no longer fails the bound
  cp_hat <- ro_fit()@theta[["cp"]]
  bound_full <- ro_fit(sprintf("cp %s %.16g", if (cp_hat > 0) ">" else "<", cp_hat / 2))
  skipped <- sem_mutate(.sem_anova_bounds_kept, "if (pf$free[i] && !(0 >=", "if (FALSE && !(0 >=")
  res <- testthat::with_mocked_bindings(
    suppressWarnings(anova(bound_full, ro_demo(ro_no_cp))), .sem_anova_bounds_kept = skipped
  )
  expect_true(is.finite(res[["Chisq diff"]][2L]))
})

# ---- fix round 2 (Codex and QA re-pass of 06b52dab) ----------------------------------------------------------------
test_that("fix 2: equivalent nonlinear and mixed forms of the same inequality are kept", {
  nl <- function(def, extra = "") ro_demo(paste(ro_base, paste0("d := ", def), "d > 0.01", extra, sep = "\n"))
  full <- nl("a*b")
  # commuted factors
  same <- ro_flagged(full, nl("b*a", "cp == 0"))
  expect_equal(same$lr, 0.1334628, tolerance = 1e-6)
  expect_true(same$valid)
  # a positive scale and a shifted constant: 2*(a*b) - 0.01 > 0 is a*b - 0.005 > 0 (the text is `d > 0` in both)
  f2 <- ro_demo(paste(ro_base, "d := 2*(a*b) - 0.02", "d > 0", sep = "\n"))
  r2 <- ro_demo(paste(ro_base, "d := a*b - 0.01", "d > 0", "cp == 0", sep = "\n"))
  expect_true(ro_flagged(f2, r2)$valid)
  # a factor fixed in the restricted fit turns the product into a linear row
  r3 <- ro_demo(paste("mediator1 ~ 0.5*treatment\noutcome ~ b*mediator1 + cp*treatment",
                      "d := 0.5*b", "d > 0.01", "cp == 0", sep = "\n"))
  f3 <- ro_demo(paste("mediator1 ~ a*treatment\noutcome ~ b*mediator1 + cp*treatment", "d := a*b", "d > 0.01",
                      sep = "\n"))
  expect_true(is.finite(suppressWarnings(anova(f3, r3))[["Chisq diff"]][2L]))
  # a different constraint under the same text is still refused
  expect_error(anova(full, nl("a*b + b", "cp == 0")), "does not keep the constraint 'd > 0.01'")
  expect_error(anova(full, nl("a*a", "cp == 0")), "does not keep the constraint 'd > 0.01'")
  # known over-refusal (spec section 14): the same constraint written with the sides reversed has another text
  rev <- ro_demo(paste(ro_base, "d := a*b", "0.01 < d", "cp == 0", sep = "\n"))
  expect_error(anova(full, rev), "does not keep the constraint 'd > 0.01'")
})

test_that("fix 3: a constant that differs in the ninth decimal is another constraint", {
  full <- ro_fit("d := b - a + 10\nd > 0")
  near <- ro_fit("d := b - a + 10.000000001\nd > 0\ncp == 0")
  expect_error(anova(full, near), "does not keep the constraint 'd > 0'")
  same <- ro_fit("d := b - a + 10\nd > 0\ncp == 0")
  expect_no_error(suppressWarnings(anova(full, same)))
  nl_full <- ro_demo(paste(ro_base, "d := a*b + 10", "d > 0", sep = "\n"))
  nl_near <- ro_demo(paste(ro_base, "d := a*b + 10.000000001", "d > 0", "cp == 0", sep = "\n"))
  expect_error(anova(nl_full, nl_near), "does not keep the constraint 'd > 0'")
})

test_that("fix 4: a misaligned partable refuses the box-bound route as well", {
  rows_of <- .sem_anova_rows
  misaligned <- function(m) {
    rows <- rows_of(m)
    rows$aligned <- FALSE
    rows$index <- NA_integer_
    rows$lower <- NA_real_
    rows$upper <- NA_real_
    rows
  }
  full <- ro_fit("cp > 0")
  omitted <- ro_demo(ro_no_cp)
  expect_no_error(suppressWarnings(anova(full, omitted)))
  expect_error(
    testthat::with_mocked_bindings(anova(full, omitted), .sem_anova_rows = misaligned),
    "do not line up with its rows"
  )
})
