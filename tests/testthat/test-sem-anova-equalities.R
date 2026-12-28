# Equality constraints are compared by the rows they constrain, not by label name (#747). Before, a restricted fit that
# reused a label on another path passed as nested and got a p-value.

eqm <- function(a = "a", b = "b", cp = "cp", extra = "") {
  model <- paste0("mediator1 ~ ", a, "*treatment\noutcome ~ ", b, "*mediator1 + ", cp, "*treatment\n", extra)
  # the nonlinear fits may warn that their sign-branch starts disagree in the last digits; not what is tested here
  suppressWarnings(suppressMessages(fit_sem(model, mediation_demo))) # nolint: object_usage_linter.
}

test_that("a linear equality on swapped labels is not the same constraint", {
  full <- eqm(extra = "a == 0.3")
  expect_error(anova(full, eqm("b", "a", "0", "a == 0.3")), "not nested.*a == 0.3")
  tied <- eqm(extra = "a == cp")
  expect_error(anova(tied, eqm("a", "cp", "b", "a == cp\nb == 0.1")), "not nested.*a == cp")
  # the label moves to another path and its own path is free
  expect_error(anova(full, eqm("k", "a", "0", "a == 0.3")), "not nested")
})

test_that("a nonlinear equality on swapped labels or a changed definition is not the same constraint", {
  full <- eqm(extra = "a*b == 0.1")
  expect_error(anova(full, eqm("a", "cp", "b", "a*b == 0.1\ncp == 0.2")), "not nested.*a\\*b == 0.1")
  def <- eqm(extra = "s := a*b\ns == 0.1")
  expect_error(anova(def, eqm(cp = "0", extra = "s := a*b*b\ns == 0.1")), "not nested")
  # a commuted product on swapped labels is the same constraint
  expect_no_error(anova(full, eqm("b", "a", "0", "a*b == 0.1")))
})

test_that("a kept equality is accepted however the restricted fit writes it, with the same statistic", {
  full <- eqm(extra = "a == 0.3")
  plain <- anova(full, eqm(cp = "0", extra = "a == 0.3"))
  for (other in list(eqm("q", cp = "0", extra = "q == 0.3"), eqm("0.3", cp = "0"), eqm("k", "a", "0", "k == 0.3"),
                     eqm(cp = "0", extra = "2*a == 0.6"))) {
    got <- anova(full, other)
    expect_equal(got[["Chisq diff"]][2L], plain[["Chisq diff"]][2L], tolerance = 1e-6)
    expect_identical(got[["Df diff"]][2L], 1)
  }
  tied <- eqm(extra = "a == b")
  expect_equal(anova(tied, eqm("a", "a", "0"))[["Chisq diff"]][2L],
               anova(tied, eqm(cp = "0", extra = "a == b"))[["Chisq diff"]][2L], tolerance = 1e-6)
  # an omitted path is fixed at 0, so it keeps `a == 0` and does not keep `a == 0.3`
  omit <- suppressMessages(fit_sem("mediator1 ~~ mediator1\noutcome ~ b*mediator1 + 0*treatment", mediation_demo))
  expect_identical(anova(eqm(extra = "a == 0"), omit)[["Df diff"]][2L], 1)
  expect_error(anova(full, omit), "not nested")
})

test_that("an intercept a covariance-only fit leaves implicit is free, not 0", {
  model <- "mediator1 ~ a*treatment\noutcome ~ b*mediator1 + cp*treatment"
  full <- fit_sem(paste0(model, "\nmediator1 ~ i*1\ni == 0"), mediation_demo, fixed_x = FALSE)
  cov_only <- fit_sem(paste0(model, "\na == 0.3\ncp == 0"), mediation_demo, fixed_x = FALSE, meanstructure = FALSE)
  expect_gt(length(.sem_anova_kept(full, cov_only)), 0L)
})

test_that("an added equality is found by meaning, not by text", {
  full <- eqm(extra = "a == 0.3")
  # `a` sits on the outcome path here and the treatment path is fixed at 0.3: nested, and `a` is what is tested
  moved <- eqm("0.3", "a", "cp", "a == 0.3")
  expect_identical(.sem_anova_added(full, moved), "a")
  expect_identical(.sem_anova_added(full, eqm("q", extra = "q == 0.3\ncp == 0")), "cp")
})

test_that("planted defects: comparing equalities by text or by label name accepts the swapped pairs", {
  full <- eqm(extra = "a == 0.3")
  swapped <- eqm("b", "a", "0", "a == 0.3")
  by_name <- function(from, to, a, b, p_to, implicit_means) list(a = a[c(2, 1, 3, 4, 5, 6)[seq_len(p_to)]], b = b)
  names_same <- identical(full@internals$ram$par_names[1:2], rev(swapped@internals$ram$par_names[1:2]))
  expect_true(names_same)
  testthat::with_mocked_bindings(
    expect_length(.sem_anova_kept(full, swapped), 0L),
    .sem_anova_eq_in = by_name
  )
  nl <- eqm(extra = "a*b == 0.1")
  nl_swapped <- eqm("a", "cp", "b", "a*b == 0.1\ncp == 0.2")
  expect_length(.sem_anova_kept(nl, nl_swapped), 1L)
  testthat::with_mocked_bindings(
    expect_length(.sem_anova_kept(nl, nl_swapped), 0L),
    .sem_anova_eq_moved = function(...) character()
  )
})

test_that("a bound on an intercept is not kept by a covariance-only fit, whose intercepts are free", {
  model <- "mediator1 ~ a*treatment\noutcome ~ b*mediator1 + cp*treatment\n"
  bounded <- function(row) {
    fit_sem(paste0(model, "outcome ~ i*1\n", row), mediation_demo, fixed_x = FALSE)
  }
  cov_only <- fit_sem(paste0(model, "cp == 0"), mediation_demo, fixed_x = FALSE, meanstructure = FALSE)
  # 0 is inside the first bound and on the second: the implicit intercept was read as fixed at 0 and the pair tested
  expect_error(anova(bounded("i < 0.05"), cov_only), "not nested.*bound on outcome ~1")
  expect_error(anova(bounded("i > 0"), cov_only), "not nested.*bound on outcome ~1")
  # with the mean structure and the bound kept, the pair is nested
  expect_no_error(suppressWarnings(anova(bounded("i < 0.05"), bounded("i < 0.05\ncp == 0"))))
})
