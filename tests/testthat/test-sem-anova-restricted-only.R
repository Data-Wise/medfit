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
  skipped <- sem_mutate(.sem_anova_bounds_kept, "if (pf$free[i] && !.sem_anova_inside(0,",
                        "if (FALSE && !.sem_anova_inside(0,")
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
  # a positive factor of the whole function is dropped: 2*(a*b - 0.01) > 0 is a*b - 0.01 > 0 (the text is `d > 0`)
  f2 <- ro_demo(paste(ro_base, "d := 2*(a*b - 0.01)", "d > 0", sep = "\n"))
  r2 <- ro_demo(paste(ro_base, "d := a*b - 0.01", "d > 0", "cp == 0", sep = "\n"))
  expect_true(ro_flagged(f2, r2)$valid)
  # a factor of a part is not: 2*(a*b) - 0.02 and a*b - 0.01 round differently (round 4, spec section 14 item 6)
  f2b <- ro_demo(paste(ro_base, "d := 2*(a*b) - 0.02", "d > 0", sep = "\n"))
  expect_error(anova(f2b, r2), "does not keep the constraint 'd > 0'")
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

# ---- fix round 3 (Codex round 2 and QA re-pass of daecd454): prove equivalence or refuse --------------------------
ro_rows <- function() {
  full <- ro_fit()
  list(rows = .sem_anova_rows(full), par = full@internals$ram$par_names)
}
ro_same <- function(f, r) {
  x <- ro_rows()
  .sem_anova_tree_same(f, r, x$par, x$rows, x$rows, x$par)
}

test_that("round 3 fix 1: two functions that agree at the points near the estimate but not elsewhere are refused", {
  base <- ro_base
  full <- ro_demo(paste(base, "d := min(b + 1, 10 - a)", "d > 0", sep = "\n"))
  other <- ro_demo(paste(base, "d := min(b + 1, 11 - a)", "d > 0", "cp == 0", sep = "\n"))
  expect_error(anova(full, other), "does not keep the constraint 'd > 0'")
  # the same function written in another operand order of a + or * is the same constraint; min and max operands are not
  # swapped (round 4: only the swaps the contract names are proved, spec section 14 item 6)
  commuted <- ro_demo(paste(base, "d := min(b + 1, a + 10 - 2*a)", "d > 0", "cp == 0", sep = "\n"))
  expect_error(anova(full, commuted), "does not keep the constraint 'd > 0'")
  swapped_sum <- ro_demo(paste(base, "d := min(1 + b, 10 - a)", "d > 0", "cp == 0", sep = "\n"))
  expect_true(ro_flagged(full, swapped_sum)$valid)
  # helper level, Codex's second case: equal wherever both are defined, different domains
  expect_false(ro_same(quote(min(1, 1 + sqrt(4 - a))), quote(min(1, 1 + sqrt(5 - a)))))
  expect_false(ro_same(quote(a^2 - 1e-14), quote(a^2 + 1e-14)))
})

test_that("round 3 fix 1 (round 4 rule): a constraint is the same only as the same tree, up to swapped operands", {
  expect_true(ro_same(quote(a * b), quote(b * a)))
  expect_true(ro_same(quote(2 * (a * b) - 0.02), quote(2 * (b * a) - 0.02)))
  expect_false(ro_same(quote(a * b), quote(-(a * b))))
  expect_false(ro_same(quote(a * b), quote(a * b + 1e-13 * a)))
  expect_false(ro_same(quote(a * b), quote(a * b * (1 + 1e-8 * a))))
  # the algebraic rewrites of round 3 are not proved in floating point: refused (spec section 14 item 6)
  expect_false(ro_same(quote(2 * (a * b) - 0.02), quote(a * b - 0.01)))
  expect_false(ro_same(quote(-(a * b)), quote(-1 * b * a)))
  expect_false(ro_same(quote(a / 4 - b), quote(0.25 * a - b)))
  expect_true(ro_same(quote(exp(a * b)), quote(exp(b * a))))
  expect_true(ro_same(quote(1 / (a * b)), quote(1 / (b * a))))
  expect_true(ro_same(quote(max(a, b) + 2 * 3), quote(6 + max(a, b))))
  expect_false(ro_same(quote(max(a, b) + 2 * 3), quote(6 + max(b, a))))
  expect_false(ro_same(quote(exp(a * b)), quote(exp(2 * a * b))))
  expect_false(ro_same(quote(2 * log(a)), quote(log(a * a))))
  expect_false(ro_same(quote(sqrt(a) * sqrt(a) * b), quote(sqrt(a * a) * b)))
  expect_false(ro_same(quote(a / b), quote(b / a)))
})

test_that("round 3 fix 2: an identical constraint is the same whatever its coefficients", {
  tiny <- function(extra = "") ro_demo(paste(ro_base, "d := a + 5e-13*b", "d > 0", extra, sep = "\n"))
  out <- ro_flagged(tiny(), tiny("cp == 0"))
  expect_true(out$valid)
  expect_equal(out$lr, 0.1334628, tolerance = 1e-6)
  root <- function(extra = "") ro_demo(paste(ro_base, "d := sqrt(1 - a^2)", "d > 0.1", extra, sep = "\n"))
  expect_true(ro_flagged(root(), root("cp == 0"))$valid)
  # two functions that are identically zero are the same function
  expect_true(ro_same(quote(a * b - b * a), quote(a * b - b * a)))
  expect_false(ro_same(quote(a * b - b * a), quote(a - 1)))
  # the linear helper with a coefficient too small to matter on one side only
  full <- ro_fit()
  rows <- .sem_anova_rows(full)
  tiny_row <- c(1, 5e-13, rep(0, length(full@theta) - 2L))
  plain_row <- c(1, rep(0, length(full@theta) - 1L))
  expect_true(.sem_anova_ineq_row_same(rows, rows, tiny_row, 0, tiny_row, 0))
  expect_false(.sem_anova_ineq_row_same(rows, rows, plain_row, 0, tiny_row, 0))
})

test_that("round 3 fix 4: a bound a tiny distance from 0 is not satisfied by an omitted path", {
  expect_error(anova(ro_fit("cp > 5e-9"), ro_demo(ro_no_cp)), "does not keep the bound on outcome ~ treatment")
  # 0 inside a bound that is a tiny distance below it is kept, and 0 is not on that bound: valid, no warning
  full <- ro_fit("cp > -5e-9")
  fixed <- ro_demo("mediator1 ~ a*treatment\noutcome ~ b*mediator1 + 0*treatment")
  out <- ro_flagged(full, fixed)
  expect_true(out$valid)
  expect_length(out$warned, 0L)
  # 0 exactly on the bound is still the boundary
  on_bound <- ro_flagged(ro_fit("cp > 0"), fixed)
  expect_false(on_bound$valid)
})

test_that("round 3 fix 3: a label that ties several rows keeps one entry per row and one clause", {
  tied <- paste("mediator1 ~ v*treatment\noutcome ~ v*mediator1 + cp*treatment", "v > 0", sep = "\n")
  full <- ro_demo(tied)
  zero <- ro_demo("mediator1 ~ 0*treatment\noutcome ~ 0*mediator1 + cp*treatment")
  at_bound <- .sem_anova_fixed_at_bound(full, zero)
  expect_length(at_bound, 2L)
  expect_identical(attr(at_bound, "key"), c("mediator1 ~ treatment", "outcome ~ mediator1"))
  out <- ro_flagged(full, zero)
  expect_false(out$valid)
  expect_length(out$warned, 1L)
  expect_equal(lengths(regmatches(out$warned, gregexpr("fixes v at 0", out$warned, fixed = TRUE))), 1L)
})

test_that("round 3 planted defects: each part of the proof is needed", {
  # the structural comparison always true: the min pair of Codex is accepted
  full <- ro_demo(paste(ro_base, "d := min(b + 1, 10 - a)", "d > 0", sep = "\n"))
  other <- ro_demo(paste(ro_base, "d := min(b + 1, 11 - a)", "d > 0", "cp == 0", sep = "\n"))
  res <- testthat::with_mocked_bindings(suppressWarnings(anova(full, other)),
                                        .sem_anova_exact_same = function(x, y) TRUE)
  expect_true(is.finite(res[["Chisq diff"]][2L]))
  expect_false(ro_same(quote(a * b), quote(-(a * b))))
  # a slack on a fixed value admits the omitted path against a bound of 5e-9
  loose <- sem_mutate(.sem_anova_inside, "c(1e-08, 0)[fixed + 1L]", "1e-08")
  res2 <- testthat::with_mocked_bindings(
    suppressWarnings(anova(ro_fit("cp > 5e-9"), ro_demo(ro_no_cp))), .sem_anova_inside = loose
  )
  expect_true(is.finite(res2[["Chisq diff"]][2L]))
})

# ---- fix round 4 (Codex round 3): the fitter evaluates in floating point, so a constraint is the same only when
# its tree is the same tree under transformations that are exact in IEEE arithmetic ----------------------------------
ro_pair <- function(full_def, restricted_def, rhs = "0", extra = "cp == 0") {
  full <- ro_demo(paste(ro_base, paste0("d := ", full_def), paste("d >", rhs), sep = "\n"))
  restricted <- ro_demo(paste(ro_base, paste0("d := ", restricted_def), paste("d >", rhs), extra, sep = "\n"))
  list(full = full, restricted = restricted)
}
ro_kept <- function(x) is.finite(suppressWarnings(anova(x$full, x$restricted))[["Chisq diff"]][2L])
ro_refused_c <- function(x) {
  err <- tryCatch(anova(x$full, x$restricted), error = function(e) conditionMessage(e))
  is.character(err) && grepl("does not keep the constraint 'd > 0'", err, fixed = TRUE)
}

test_that("round 4 fix 1: a constant that differs by 5e-13 is another constraint, nonlinear and linear", {
  expect_true(ro_refused_c(ro_pair("a*b + 1", "a*b + 1.0000000000005")))
  expect_true(ro_refused_c(ro_pair("a + b + 1", "a + b + 1.0000000000005")))
  expect_false(ro_same(quote(a * b + 1), quote(a * b + 1.0000000000005)))
  # the same constant, and a constant folded the way the fitter folds it, are the same
  expect_true(ro_kept(ro_pair("a*b + 1", "a*b + 1")))
  expect_true(ro_kept(ro_pair("a*b + 1", "a*b + 0.5*2")))
  expect_true(ro_kept(ro_pair("a + b + 1", "a + b + 1")))
})

test_that("round 4 fix 2: two expansions that agree in algebra but not in floating point are refused", {
  expect_false(ro_same(quote((1e16 * a + a - 1e16 * a) * b + 1), quote(a * b - a * b + 1)))
  expect_false(ro_same(quote(a * b + b - b), quote(a * b)))
  expect_false(ro_same(quote((a + b)^2), quote(a * a + 2 * a * b + b * b)))
  expect_false(ro_same(quote(a^2), quote(a * a)))
})

test_that("round 4 fix 3: grouping is kept, only the two operands of one + or * can swap", {
  expect_false(ro_same(quote((exp(a) * exp(b)) * exp(-b)), quote(exp(a) * (exp(b) * exp(-b)))))
  expect_false(ro_same(quote((a + b) + 1), quote(a + (b + 1))))
  expect_true(ro_same(quote(exp(a) * exp(b)), quote(exp(b) * exp(a))))
  expect_true(ro_same(quote((a + b) * (b + a)), quote((a + b) * (a + b))))
  expect_true(ro_same(quote(a * b), quote(b * a)))
  expect_false(ro_same(quote(a - b), quote(b - a)))
  big <- ro_pair("(exp(a)*exp(b))*exp(-b)", "exp(a)*(exp(b)*exp(-b))")
  expect_true(ro_refused_c(big))
})

test_that("round 4 fix 4: a fixed or omitted value is compared to a bound exactly", {
  expect_error(anova(ro_fit("cp > 5e-13"), ro_demo(ro_no_cp)), "does not keep the bound on outcome ~ treatment")
  fixed <- ro_demo("mediator1 ~ a*treatment\noutcome ~ b*mediator1 + 0*treatment")
  expect_error(anova(ro_fit("cp > 5e-13"), fixed), "does not keep the bound on outcome ~ treatment")
  expect_false(.sem_anova_inside(0, 5e-13, Inf, TRUE))
  expect_true(.sem_anova_inside(0, 0, Inf, TRUE))
  expect_true(.sem_anova_inside(-1e-9, 0, Inf, FALSE)) # a free estimate keeps the optimizer's 1e-8
  # at the bound means equal to it: 1e-13 inside a bound of 0 is an interior null
  near <- ro_demo("mediator1 ~ a*treatment\noutcome ~ b*mediator1 + 1e-13*treatment")
  out <- ro_flagged(ro_fit("cp > 0"), near)
  expect_true(out$valid)
  expect_length(out$warned, 0L)
  expect_false(ro_flagged(ro_fit("cp > 0"), fixed)$valid)
})

test_that("round 4 fix 5: the active test is the distance to the boundary in parameter units, whatever the scale", {
  # `1e-11*(exp(cp) - 1) > 0` at cp == 0 is on the boundary though its gradient is 1e-11
  tiny <- ro_flagged(ro_fit(), ro_fit("d := 1e-11*(exp(cp) - 1)\nd > 0\ncp == 0"))
  expect_false(tiny$valid)
  expect_match(tiny$warned, "the constraint 'd > 0'", fixed = TRUE)
  # the same function scaled up was already flagged; scaled down at a point far from the boundary it is not
  big <- ro_flagged(ro_fit(), ro_fit("d := 1e11*(exp(cp) - 1)\nd > 0\ncp == 0"))
  expect_false(big$valid)
  far <- ro_flagged(ro_fit(), ro_fit("d := 1e-9*(exp(a) - 1)\nd > 0\ncp == 0"))
  expect_true(far$valid)
  expect_length(far$warned, 0L)
  # helper: the row's value against its gradient length, a zero gradient with a value at 0 is active
  expect_identical(.sem_nli_active(c(-1e-9, -1e-9, 0, -1, -1e-20), matrix(c(1, 1e-9, 0, 5, 1e-11), 5L, 1L)),
                   c(TRUE, FALSE, TRUE, FALSE, TRUE))
})

test_that("round 4 fix 6: a factor that folds to a positive constant on the whole function is kept", {
  full <- ro_demo(paste(ro_base, "d := sqrt(a)*b", "d > 0", sep = "\n"))
  restricted <- ro_demo("mediator1 ~ 4*treatment\noutcome ~ b*mediator1 + cp*treatment\nd := b\nd > 0")
  expect_no_error(suppressWarnings(anova(full, restricted)))
  expect_true(ro_same(quote(2 * (a * b)), quote(a * b)))
  expect_true(ro_same(quote((a * b) / 4), quote(a * b)))
  expect_true(ro_same(quote(a * b * 3), quote(a * b))) # three times the whole of a*b, not the chain (a*b)*3
  # a factor of a part, a negative or out-of-range factor, a factor against a nonzero constant: other constraints
  expect_false(ro_same(quote(2 * (a * b) - 0.02), quote(a * b - 0.01)))
  expect_false(ro_same(quote(-2 * (a * b)), quote(a * b)))
  expect_false(ro_same(quote(2^60 * (a * b)), quote(a * b)))
  expect_false(ro_same(quote(2 * a * b), quote(a * b))) # (2*a)*b is a reassociation
})

test_that("round 4 linear rows: equal coefficients or an exact power-of-two scale, no tolerance", {
  expect_true(ro_kept(ro_pair("a + b + 1", "2*a + 2*b + 2")))
  expect_true(ro_refused_c(ro_pair("a + b + 1", "3*a + 3*b + 3")))
  expect_true(ro_refused_c(ro_pair("a + b + 1", "a + b + 1 + 1e-14")))
  tied <- "mediator1 ~ a*treatment\noutcome ~ b*mediator1 + a*treatment"
  out <- ro_flagged(ro_fit("b > a"), ro_demo(paste(tied, "b > a", sep = "\n")))
  expect_equal(out$lr, 7.182402, tolerance = 1e-6)
  expect_true(out$valid)
})

test_that("round 4 planted defects: each exact rule is needed", {
  # the swap allowed for any operator: a - b is read as b - a
  swap_all <- sem_mutate(.sem_anova_exact_same, "head %in% c(\"+\", \"*\")", "TRUE")
  expect_true(testthat::with_mocked_bindings(ro_same(quote(a - b), quote(b - a)), .sem_anova_exact_same = swap_all))
  # a tolerance in the constant compare accepts 1 + 5e-13
  loose <- sem_mutate(.sem_anova_exact_same, "identical(as.numeric(x), as.numeric(y))",
                      "isTRUE(all.equal(as.numeric(x), as.numeric(y), tolerance = 1e-9))")
  expect_true(testthat::with_mocked_bindings(
    ro_same(quote(a * b + 1), quote(a * b + 1.0000000000005)), .sem_anova_exact_same = loose
  ))
  # the sign of the whole-function factor not required
  neg <- sem_mutate(.sem_anova_strip_factor, "k > 0 && k >= 2^-50 && k <= 2^50", "abs(k) >= 2^-50 && abs(k) <= 2^50")
  expect_true(testthat::with_mocked_bindings(ro_same(quote(-2 * (a * b)), quote(a * b)), .sem_anova_strip_factor = neg))
  # a floor on the fixed slack admits a bound of 5e-13 against an omitted path
  slack <- sem_mutate(.sem_anova_inside, "c(1e-08, 0)[fixed + 1L]", "c(1e-08, 1e-12)[fixed + 1L]")
  res <- testthat::with_mocked_bindings(
    suppressWarnings(anova(ro_fit("cp > 5e-13"), ro_demo(ro_no_cp))), .sem_anova_inside = slack
  )
  expect_true(is.finite(res[["Chisq diff"]][2L]))
  # activity by the raw gradient cutoff misses the 1e-11 gradient
  raw <- function(value, jac) value > -1e-6 & rowSums(abs(jac)) > 1e-10
  expect_false(raw(0, matrix(1e-11, 1L, 1L)))
  expect_true(.sem_nli_active(0, matrix(1e-11, 1L, 1L)))
})

# Round 5 (Codex round 4, maintainer: items 1, 4, 5). Item 1 is checked on the boundary check itself: no converged fit
# has an exactly flat active row (the fitter fails on `d := (a-b)^2; d < 0`), so the row is supplied to the real
# restricted fit through a mocked constraint-row builder.
ro_flat_rows <- function(value, jac) {
  function(constraints, ram) {
    list(ineq = NULL, nli = list(value = function(theta, ...) value, text = "d < 0",
                                 jac = function(theta, u) matrix(jac, 1L, length(theta))))
  }
}
ro_boundary <- function(value, jac, labels = "cp", scale_free = TRUE) {
  restricted <- ro_fit("cp == 0")
  state <- list(active_bounds = character(), constraints = restricted@internals$constraints,
                ram = restricted@internals$ram, theta = restricted@theta)
  testthat::with_mocked_bindings(.sem_boundary_active(state, labels, scale_free = scale_free),
                                 .sem_constraint_rows = ro_flat_rows(value, jac))
}
ro_valid_flat <- function(value, jac) {
  restricted <- ro_fit("cp == 0")
  warned <- character()
  valid <- withCallingHandlers(
    testthat::with_mocked_bindings(.sem_anova_warn_boundary(restricted, "cp", c("full", "restricted")),
                                   .sem_constraint_rows = ro_flat_rows(value, jac)),
    warning = function(w) {
      warned <<- c(warned, conditionMessage(w))
      invokeRestart("muffleWarning")
    }
  )
  list(valid = valid, warned = warned)
}

test_that("round 5 fix 1: an active row with a zero or non-finite gradient makes the p-value invalid", {
  zero <- ro_valid_flat(0, 0)
  expect_false(zero$valid)
  expect_match(zero$warned, "the constraint 'd < 0' is active at 'restricted'", fixed = TRUE)
  expect_match(zero$warned, "not chi-square(df)", fixed = TRUE)
  expect_false(ro_valid_flat(0, NaN)$valid)
  expect_false(ro_valid_flat(0, Inf)$valid)
  # a flat row far from the boundary is inactive and changes nothing
  far <- ro_valid_flat(-1, 0)
  expect_true(far$valid)
  expect_length(far$warned, 0L)
  # the flat row does not have to involve a tested parameter: it has no gradient to say which
  expect_length(ro_boundary(0, 0, labels = "a"), 1L)
})

test_that("round 5 fix 1: the gradient norm does not overflow", {
  expect_true(.sem_nli_active(-1, matrix(1e200, 1L, 1L)))
  expect_false(.sem_nli_active(-1, matrix(1e-200, 1L, 1L)))
  expect_true(.sem_nli_active(-1, matrix(c(1e308, 1e308), 1L, 2L)))
  expect_false(ro_valid_flat(-1, 1e200)$valid)
  expect_false(ro_valid_flat(-1, 1e308)$valid)
  expect_true(ro_valid_flat(-1, 1e-200)$valid)
})

test_that("round 5 fix 1: mbco_sem() keeps its absolute cutoffs for the same rows", {
  expect_length(ro_boundary(0, 0, scale_free = FALSE), 0L)
  expect_length(ro_boundary(-1, 1e200, scale_free = FALSE), 0L)
  expect_length(ro_boundary(0, 1, scale_free = FALSE), 1L)
})

ro_zero_left <- function(full_def, restricted_def, const = "0") {
  full <- ro_demo(paste(ro_base, paste0("d := ", full_def), paste(const, "< d"), sep = "\n"))
  restricted <- ro_demo(paste(ro_base, paste0("d := ", restricted_def), paste(const, "< d"), "cp == 0", sep = "\n"))
  list(full = full, restricted = restricted)
}
ro_refused_lt <- function(x) {
  err <- tryCatch(anova(x$full, x$restricted), error = function(e) conditionMessage(e))
  is.character(err) && grepl("does not keep the constraint", err, fixed = TRUE)
}

test_that("round 5 fix 4: a zero on the left matches a whole factor as `d > 0` does", {
  expect_true(ro_kept(ro_pair("2*(a*b)", "a*b")))
  expect_true(ro_kept(ro_zero_left("2*(a*b)", "a*b")))
  expect_true(ro_same(quote(0 - 2 * (a * b)), quote(0 - a * b)))
  expect_true(ro_same(quote(0 - (a * b) / 4), quote(0 - a * b)))
  # a nonzero constant, a negative factor and a different function still block
  expect_true(ro_refused_lt(ro_zero_left("2*(a*b)", "a*b", const = "1")))
  expect_false(ro_same(quote(1 - 2 * (a * b)), quote(1 - a * b)))
  expect_false(ro_same(quote(0 - -2 * (a * b)), quote(0 - a * b)))
  expect_false(ro_same(quote(0 - 2 * (a * b)), quote(0 - a * (b + 1))))
})

test_that("round 5 fix 5: decimal coefficients through a label tie compare as equal sums", {
  full <- ro_demo(paste(ro_base, "d := 0.1*a + 0.2*b + 0.3", "d > 0", sep = "\n"))
  tied <- function(def) {
    ro_demo(paste("mediator1 ~ a*treatment\noutcome ~ a*mediator1 + cp*treatment", paste0("d := ", def), "d > 0",
                  "cp == 0", sep = "\n"))
  }
  expect_true(ro_kept(list(full = full, restricted = tied("0.1*a + 0.2*a + 0.3"))))
  expect_true(ro_kept(list(full = full, restricted = tied("0.2*a + 0.1*a + 0.3"))))
  # a different sum is still another constraint, and no tolerance is added
  expect_true(ro_refused_c(list(full = full, restricted = tied("0.1*a + 0.21*a + 0.3"))))
  expect_true(ro_refused_c(list(full = full, restricted = tied("0.1*a + 0.2*a + 0.30000000000000004"))))
  # three decimal weights, one tied pair
  full3 <- ro_demo(paste(ro_base, "d := 0.1*a + 0.7*b + 0.2*cp + 0.3", "d > 0", sep = "\n"))
  r3 <- ro_demo(paste("mediator1 ~ a*treatment\noutcome ~ a*mediator1 + cp*treatment",
                      "d := 0.1*a + 0.7*a + 0.2*cp + 0.3", "d > 0", "cp == 0", sep = "\n"))
  expect_true(ro_kept(list(full = full3, restricted = r3)))
})

test_that("round 5 planted defects: each new rule is needed", {
  # the flat-row flag off: a zero-gradient active row disappears again
  no_flag <- function(jac) rep(FALSE, nrow(jac))
  expect_true(testthat::with_mocked_bindings(ro_valid_flat(0, 0)$valid, .sem_nli_flat = no_flag))
  # a norm that squares first overflows at 1e200
  naive <- function(value, jac) !is.finite(sqrt(rowSums(jac^2)))
  expect_true(naive(-1, matrix(1e200, 1L, 1L)))
  # the zero-left branch off: `0 < d` refuses a pair that `d > 0` accepts
  no_zero <- sem_mutate(.sem_anova_strip_factor, "is.numeric(e[[2L]]) && e[[2L]] == 0", "FALSE")
  expect_false(testthat::with_mocked_bindings(ro_same(quote(0 - 2 * (a * b)), quote(0 - a * b)),
                                              .sem_anova_strip_factor = no_zero))
  # the term reader off (each coefficient evaluated, then summed): the decimal tie is refused
  full <- ro_demo(paste(ro_base, "d := 0.1*a + 0.2*b + 0.3", "d > 0", sep = "\n"))
  tied <- ro_demo(paste("mediator1 ~ a*treatment\noutcome ~ a*mediator1 + cp*treatment",
                        "d := 0.1*a + 0.2*a + 0.3", "d > 0", "cp == 0", sep = "\n"))
  expect_true(testthat::with_mocked_bindings(ro_refused_c(list(full = full, restricted = tied)),
                                             .sem_anova_lin_terms = function(e) NULL))
})

# Round 6 (Codex final): the two ends of one interval are different bounds. The full fit sits at the lower end, the
# restricted fit at the upper end, and the restricted-only check must not read the full fit's lower bound as the same
# bound.
ro_interval_data <- function() {
  g <- expand.grid(X = c(-1, 1), U = c(-1, 1), V = c(-1, 1))[rep(1:8, each = 5), ]
  d <- data.frame(X = g$X)
  d$M <- g$X + g$U
  d$Y <- d$M - 0.25 * d$X + g$V
  d
}

test_that("round 6 fix 1: opposite ends of the same interval are different bounds", {
  d <- ro_interval_data()
  syn <- "M ~ a*X\nY ~ b*M + cp*X\ncp > 0\ncp < 0.5"
  full <- fit_sem(syn, d)
  restricted <- fit_sem(paste(syn, "b == 0", sep = "\n"), d)
  expect_lt(abs(full@theta[["cp"]]), 1e-6)
  expect_equal(restricted@theta[["cp"]], 0.5, tolerance = 1e-6)
  warned <- character()
  res <- withCallingHandlers(anova(full, restricted), warning = function(w) {
    warned <<- c(warned, conditionMessage(w))
    invokeRestart("muffleWarning")
  })
  expect_false(unname(attr(res, "p_valid")[[2L]]))
  expect_length(warned, 1L)
  expect_match(warned, "a bound on cp", fixed = TRUE)
  # control: the same end at both fits is the shared bound the rule keeps (the null `b == 0.9` leaves cp at 0 in both)
  restricted2 <- fit_sem(paste(syn, "b == 0.9", sep = "\n"), d)
  expect_lt(abs(restricted2@theta[["cp"]]), 1e-6)
  expect_no_warning(res2 <- anova(full, restricted2))
  expect_true(unname(attr(res2, "p_valid")[[2L]]))
})

test_that("round 6 fix 1: the side helper reads the end a value sits at", {
  expect_identical(.sem_anova_bound_side(0, 0, 0.5), "lower")
  expect_identical(.sem_anova_bound_side(0.5, 0, 0.5), "upper")
  expect_identical(.sem_anova_bound_side(0.1, 0, Inf), "lower")
  expect_identical(.sem_anova_bound_side(0.4, -Inf, 0.5), "upper")
  expect_identical(.sem_anova_bound_side(0.4, 0, 0.5), "upper")
})
