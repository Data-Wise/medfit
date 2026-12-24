# Oracle QA for T3 (#746, the swapped-label inequality signature, the fixed-at-bound flag). Own simulated data (seed
# 4242, n = 400) apart from the shipped test file's mediation_demo cases. Oracles: lavaan lavTestLRT on the same pair
# with each bound replaced by its value (1e-6); the same pair against a restricted fit written with fixed values.
# Planted defects: the upper bound dropped from the fixed-at-bound scan; the same-bounds clause of the restricted-only
# rule dropped.

skip_on_cran()

roq_data <- function() {
  set.seed(4242)
  n <- 400
  x <- stats::rnorm(n)
  m <- 0.5 * x + stats::rnorm(n)
  y <- 0.4 * m + 0.1 * x + stats::rnorm(n)
  data.frame(treatment = x, mediator1 = m, outcome = y)
}
roq_base <- "mediator1 ~ a*treatment\noutcome ~ b*mediator1 + cp*treatment"
roq_fit <- function(extra = "", syntax = roq_base) {
  if (nzchar(extra)) syntax <- paste(syntax, extra, sep = "\n")
  suppressWarnings(fit_sem(syntax, roq_data()))
}
roq_fixed_a <- function(value) {
  suppressWarnings(fit_sem(sprintf("mediator1 ~ %s*treatment\noutcome ~ b*mediator1 + cp*treatment", value),
                           roq_data()))
}
roq_run <- function(full, restricted) {
  warned <- character()
  res <- withCallingHandlers(anova(full, restricted), warning = function(w) {
    warned <<- c(warned, conditionMessage(w))
    invokeRestart("muffleWarning")
  })
  list(res = res, valid = unname(attr(res, "p_valid")[[2L]]), warned = warned, lr = res[["Chisq diff"]][2L])
}
roq_lav_lr <- function(extra_full, extra_restr) {
  lav <- function(e) {
    syntax <- if (nzchar(e)) paste(roq_base, e, sep = "\n") else roq_base
    lavaan::sem(syntax, roq_data(), fixed.x = TRUE, meanstructure = TRUE)
  }
  lavaan::lavTestLRT(lav(extra_full), lav(extra_restr))[["Chisq diff"]][2L]
}

test_that("own data: the three #746 shapes are flagged, LR equals lavaan on the bound replaced by its value", {
  skip_if_not_installed("lavaan")
  a <- roq_run(roq_fit(), roq_fit("a > 0.9\ncp == 0"))
  expect_false(a$valid)
  expect_length(a$warned, 1L)
  expect_equal(a$lr, roq_lav_lr("", "a == 0.9\ncp == 0"), tolerance = 1e-6)
  full_b <- roq_fit("cp < 0.2")
  expect_lt(full_b@theta[["cp"]], 0.2 - 1e-3)
  b <- roq_run(full_b, roq_fit("cp < 0.2\nb == 0"))
  expect_false(b$valid)
  expect_length(b$warned, 1L)
  expect_equal(b$lr, roq_lav_lr("", "cp == 0.2\nb == 0"), tolerance = 1e-6)
  cc <- roq_run(roq_fit(), roq_fit("b < a\ncp == 0"))
  expect_false(cc$valid)
  expect_length(cc$warned, 1L)
  expect_equal(cc$lr, roq_lav_lr("", "b == a\ncp == 0"), tolerance = 1e-6)
})

test_that("own data: controls stay valid and quiet", {
  for (pair in list(
    list(roq_fit(), roq_fit("cp == 0")),
    list(roq_fit("a > 0.9"), roq_fit("a > 0.9\ncp == 0")),
    list(roq_fit(), roq_fit("a > 0.1\ncp == 0")),
    list(roq_fit("a - b > -0.2"), roq_fit("a - b > -0.2\ncp == 0")),
    list(roq_fit(), roq_fit("a - b > -5\ncp == 0")),
    list(roq_fit("cp < 0.2"), roq_fit("cp < 0.2\ncp == 0"))
  )) {
    out <- roq_run(pair[[1L]], pair[[2L]])
    expect_true(out$valid)
    expect_length(out$warned, 0L)
  }
})

test_that("fixed at a bound: a lower bound, an upper bound, and a bound kept with an equality that pins it", {
  skip_if_not_installed("lavaan")
  low <- roq_fit("a > 0.3")
  expect_gt(low@theta[["a"]], 0.3 + 1e-3)
  at_low <- roq_run(low, roq_fixed_a(0.3))
  expect_false(at_low$valid)
  expect_length(at_low$warned, 1L)
  expect_match(at_low$warned, "'restricted' fixes a at 0.3, a bound of 'full'", fixed = TRUE)
  expect_equal(at_low$lr, roq_lav_lr("", "a == 0.3"), tolerance = 1e-6)
  expect_true(roq_run(low, roq_fixed_a(0.4))$valid)
  up <- roq_fit("a < 0.7")
  expect_lt(up@theta[["a"]], 0.7 - 1e-3)
  at_up <- roq_run(up, roq_fixed_a(0.7))
  expect_false(at_up$valid)
  expect_match(at_up$warned, "fixes a at 0.7", fixed = TRUE)
  expect_equal(at_up$lr, roq_lav_lr("", "a == 0.7"), tolerance = 1e-6)
  expect_true(roq_run(up, roq_fixed_a(0.6))$valid)
  # the bound kept and an equality that pins the parameter at it: flagged once; an interior pin is valid
  pinned <- roq_run(low, roq_fit("a > 0.3\na == 0.3"))
  expect_false(pinned$valid)
  expect_length(pinned$warned, 1L)
  # reported as the active bound, not twice (the fixed-at-bound wording is for a bound the restricted fit lacks)
  expect_match(pinned$warned, "a bound on a is active", fixed = TRUE)
  expect_no_match(pinned$warned, "fixes a at", fixed = TRUE)
  expect_true(roq_run(low, roq_fit("a > 0.3\na == 0.4"))$valid)
})

test_that("fixed at a bound through an equality or a definition is refused as not nested, never accepted valid", {
  low <- roq_fit("a > 0.3")
  expect_error(anova(low, roq_fit("a == 0.3")), "does not keep the bound")
  expect_error(anova(low, roq_fit("a0 := a - 0.3\na0 == 0")), "does not keep the bound")
})

test_that("a bound on the same row with a different value is a boundary the full fit does not share", {
  full <- roq_fit("a > 0.5")
  expect_equal(full@theta[["a"]], 0.5, tolerance = 1e-4)  # active at the full fit
  same <- roq_run(full, roq_fit("a > 0.5\ncp == 0"))
  expect_true(same$valid)
  expect_length(same$warned, 0L)
  moved <- roq_run(full, roq_fit("a > 0.6\ncp == 0"))
  expect_false(moved$valid)
  expect_length(moved$warned, 1L)
})

test_that("swapped labels on own data: refused; the same rows accepted", {
  swapped <- "mediator1 ~ b*treatment\noutcome ~ a*mediator1 + cp*treatment\nb > a\ncp == 0"
  full <- roq_fit("b > a")
  expect_error(anova(full, roq_fit(syntax = swapped)), "does not keep the constraint 'b > a'")
  expect_true(roq_run(full, roq_fit("b > a\ncp == 0"))$valid)
})

test_that("robust estimators: a clean pair stays valid; the only warning is the unscaled-test note (as on dev)", {
  fit <- function(extra, est) suppressWarnings(fit_sem(paste(roq_base, extra, sep = "\n"), roq_data(), estimator = est))
  for (est in c("MLR", "MLM")) {
    clean <- roq_run(fit("", est), fit("cp == 0", est))
    expect_true(clean$valid)
    expect_length(clean$warned, 1L)
    expect_match(clean$warned, "unscaled maximum-likelihood likelihood-ratio difference", fixed = TRUE)
  }
})

test_that("two levels: an upper bound and a kept bound pinned by an equality are the boundary", {
  tl <- function(model) suppressMessages(suppressWarnings(fit_sem(model, tl_data_balanced(), cluster = "cluster")))
  full_up <- tl(paste0(tl_lavaan_model, "\n  a_b < 0.6\n"))
  expect_lt(full_up@theta[["a_b"]], 0.6 - 1e-3)
  at_up <- tl(sub("a_b*X", "0.6*X", tl_lavaan_model, fixed = TRUE))
  res <- withCallingHandlers(anova(full_up, at_up), warning = function(w) {
    expect_s3_class(w, "medfit_warning_twolevel_boundary")
    invokeRestart("muffleWarning")
  })
  expect_identical(unname(attr(res, "p_valid")), c(NA, FALSE))
  inside <- tl(sub("a_b*X", "0.5*X", tl_lavaan_model, fixed = TRUE))
  expect_identical(unname(attr(suppressWarnings(anova(full_up, inside)), "p_valid")), c(NA, TRUE))
  full_lo <- tl(paste0(tl_lavaan_model, "\n  a_b > 0.22\n"))
  pinned <- tl(paste0(tl_lavaan_model, "\n  a_b > 0.22\n  a_b == 0.22\n"))
  expect_identical(unname(attr(suppressWarnings(anova(full_lo, pinned)), "p_valid")), c(NA, FALSE))
})

test_that("a kept inequality, inactive at the full fit and active at the restricted fit, is flagged", {
  # the null names b only, so the inequality on cp and a is reached by the restricted-only rule alone
  full <- roq_fit("cp - a < -0.2")
  expect_lt(full@theta[["cp"]] - full@theta[["a"]], -0.2 - 1e-3)
  out <- roq_run(full, roq_fit("cp - a < -0.2\nb == 0"))
  expect_false(out$valid)
  expect_length(out$warned, 1L)
  expect_match(out$warned, "the constraint 'cp - a < -0.2'", fixed = TRUE)
  # control: the same inequality stays inactive at the restricted fit
  expect_true(roq_run(full, roq_fit("cp - a < -0.2\ncp == 0"))$valid)
})

test_that("planted defects: the upper bound dropped from the scan, the same-bounds clause dropped", {
  skip_if_not_installed("lavaan")
  up <- roq_fit("a < 0.7")
  at_up <- roq_fixed_a(0.7)
  expect_false(roq_run(up, at_up)$valid)
  no_upper <- sem_mutate(.sem_anova_fixed_at_bound, "unique(c(fr$lower[i], fr$upper[i]))", "unique(c(fr$lower[i]))")
  res <- testthat::with_mocked_bindings(roq_run(up, at_up), .sem_anova_fixed_at_bound = no_upper)
  expect_true(res$valid)
  full <- roq_fit("a > 0.5")
  moved <- roq_fit("a > 0.6\ncp == 0")
  expect_false(roq_run(full, moved)$valid)
  loose <- sem_mutate(.sem_anova_restricted_only, "identical(unname(lo(fr$lower[j])), unname(lo(rr$lower[i])))", "TRUE")
  res2 <- testthat::with_mocked_bindings(roq_run(full, moved), .sem_anova_restricted_only = loose)
  expect_true(res2$valid)
  dedupe <- paste0("at_bound <- .sem_anova_drop_reported(at_bound, restricted, ",
                   "intersect(restricted@diagnostics$active_bounds, tested))")
  dup <- sem_mutate(.sem_anova_warn_boundary, dedupe, "at_bound <- at_bound")
  pinned <- roq_run(roq_fit("a > 0.3"), roq_fit("a > 0.3\na == 0.3"))
  res3 <- testthat::with_mocked_bindings(roq_run(roq_fit("a > 0.3"), roq_fit("a > 0.3\na == 0.3")),
                                         .sem_anova_warn_boundary = dup)
  expect_no_match(pinned$warned, "fixes a at", fixed = TRUE)
  expect_match(res3$warned, "fixes a at", fixed = TRUE)
})

# ---- oracle QA, fix round 1 (A to C): expanded-form meaning check, omitted path, label ties ------------------------
roq_nocp <- "mediator1 ~ a*treatment\noutcome ~ b*mediator1"
roq_swp <- "mediator1 ~ b*treatment\noutcome ~ a*mediator1 + cp*treatment"
roq_tied <- "mediator1 ~ a*treatment\noutcome ~ b*mediator1 + a*treatment"
roq_refused <- function(full, restricted, constraint) {
  err <- tryCatch(anova(full, restricted), error = function(e) conditionMessage(e))
  is.character(err) && grepl(paste0("does not keep the constraint '", constraint, "'"), err, fixed = TRUE)
}

test_that("fix A (own data): swapped rows are refused for every expanded form; the same rows are kept", {
  # constants, unary minus, a positive scale, and a nested `:=` chain: each reads the reverse constraint on swapped rows
  # and is the same constraint, inactive at both fits, on the same rows (LR equals the pair without the inequality)
  forms <- list("b > a - 0.3", "-a < -b + 0.3", "2*b > a", "d := b - a\ne := d + 1\ne > 0")
  target <- c("b > a - 0.3", "-a < -b + 0.3", "2*b > a", "e > 0")
  lr0 <- roq_run(roq_fit(), roq_fit("cp == 0"))$lr
  for (i in seq_along(forms)) {
    full <- roq_fit(forms[[i]])
    expect_true(roq_refused(full, roq_fit(paste0(forms[[i]], "\ncp == 0"), roq_swp), target[i]), info = forms[[i]])
    same <- roq_run(full, roq_fit(paste0(forms[[i]], "\ncp == 0")))
    expect_equal(same$lr, lr0, tolerance = 1e-8, info = forms[[i]])
    expect_true(same$valid, info = forms[[i]])
    expect_length(same$warned, 0L)
  }
  # a changed definition or constant under the same final text is another constraint
  chain <- roq_fit("d := b - a\ne := d + 1\ne > 0")
  expect_true(roq_refused(chain, roq_fit("d := b - a\ne := d - 1\ne > 0\ncp == 0"), "e > 0"))
  expect_true(roq_refused(roq_fit("d := b - a + 1\nd > 0"), roq_fit("d := b - a + 2\nd > 0\ncp == 0"), "d > 0"))
})

test_that("fix A (own data): nonlinear rows, swapped labels and a changed definition are refused; same rows are kept", {
  nl <- c("a < b*b", "a*a > b*b", "a/b > 0.5")
  for (row in nl) {
    full <- roq_fit(row)
    expect_true(roq_refused(full, roq_fit(paste0(row, "\ncp == 0"), roq_swp), row), info = row)
    same <- roq_run(full, roq_fit(paste0(row, "\ncp == 0")))
    expect_true(is.finite(same$lr), info = row)
  }
  # a product is symmetric in its factors: on swapped rows `a*b` is the same function of the rows, so it is kept
  # (round 2, numeric identity test); `a*b` against the difference is another constraint
  prod_row <- "-(a*b) < -0.01"
  swapped_prod <- roq_run(roq_fit(prod_row), roq_fit(paste0(prod_row, "\ncp == 0"), roq_swp))
  expect_true(is.finite(swapped_prod$lr))
  expect_true(roq_refused(roq_fit("d := b - a\nd > 0"), roq_fit("d := a*b\nd > 0\ncp == 0"), "d > 0"))
  expect_true(roq_refused(roq_fit("d := a*b\nd > 0.01"), roq_fit("d := b - a\nd > 0.01\ncp == 0"), "d > 0.01"))
})

test_that("fix B (own data): an omitted path is fixed at 0: a bound excluding 0 refused, inside valid, at 0 flagged", {
  skip_if_not_installed("lavaan")
  cp_hat <- roq_fit()@theta[["cp"]]
  half <- sprintf("cp %s %.16g", if (cp_hat > 0) ">" else "<", cp_hat / 2)
  err <- tryCatch(anova(roq_fit(half), roq_fit(syntax = roq_nocp)), error = function(e) conditionMessage(e))
  expect_match(err, "does not keep the bound on outcome ~ treatment", fixed = TRUE)
  lav <- function(m) lavaan::sem(m, roq_data(), fixed.x = TRUE, meanstructure = TRUE)
  lr_oracle <- lavaan::lavTestLRT(lav(roq_base), lav(roq_nocp))[["Chisq diff"]][2L]
  inside <- roq_run(roq_fit("cp > -5"), roq_fit(syntax = roq_nocp))
  expect_equal(inside$lr, lr_oracle, tolerance = 1e-6)
  expect_true(inside$valid)
  expect_length(inside$warned, 0L)
  expect_gt(cp_hat, 0)
  at <- roq_run(roq_fit("cp > 0"), roq_fit(syntax = roq_nocp))
  expect_equal(at$lr, lr_oracle, tolerance = 1e-6)
  expect_false(at$valid)
  expect_match(at$warned, "fixes cp at 0, a bound of 'full'", fixed = TRUE)
})

test_that("fix C (own data): a label tie in the restricted fit is the same inequality; LR equals lavaan", {
  skip_if_not_installed("lavaan")
  full <- roq_fit("b > a")
  out <- roq_run(full, roq_fit("b > a", roq_tied))
  lav <- function(m) lavaan::sem(m, roq_data(), fixed.x = TRUE, meanstructure = TRUE)
  lav_lr <- lavaan::lavTestLRT(lav(roq_base), lav(paste(roq_base, "cp == a", sep = "\n")))[["Chisq diff"]][2L]
  expect_equal(out$lr, lav_lr, tolerance = 1e-6)
  expect_true(out$valid)
  expect_equal(roq_run(full, roq_fit("b > a\ncp == a"))$lr, out$lr, tolerance = 1e-8)
  # swapped labels with a tie on top is still refused
  swapped_tie <- "mediator1 ~ b*treatment\noutcome ~ a*mediator1 + b*treatment"
  expect_true(roq_refused(full, roq_fit("b > a", swapped_tie), "b > a"))
})

test_that("fix A to C planted defects: each check is needed (own data)", {
  full <- roq_fit("2*b > a")
  swapped <- roq_fit("2*b > a\ncp == 0", roq_swp)
  expect_true(roq_refused(full, swapped, "2*b > a"))
  off <- testthat::with_mocked_bindings(suppressWarnings(anova(full, swapped)),
                                        .sem_anova_ineq_moved = function(...) character())
  expect_true(is.finite(off[["Chisq diff"]][2L]))
  # the tie mapping off: the full fit's own signature is compared with the restricted fit's, and the tie is refused
  tie_off <- sem_mutate(.sem_anova_ineq_row_same, ".sem_anova_ineq_signature(rr, mapped$a/k, mapped$b/k)",
                        ".sem_anova_ineq_signature(fr, a_f, b_f)")
  err <- tryCatch(testthat::with_mocked_bindings(anova(roq_fit("b > a"), roq_fit("b > a", roq_tied)),
                                                 .sem_anova_ineq_row_same = tie_off), error = identity)
  expect_s3_class(err, "error")
})

# ---- QA re-pass of daecd454 (fix round 2) ---------------------------------------------------------------------------
roq_nl <- function(def, rhs = "0.01", extra = "") {
  roq_fit(paste0("d := ", def, "\nd > ", rhs, if (nzchar(extra)) paste0("\n", extra) else ""))
}
roq_same <- function(full, restricted) unname(.sem_anova_ineq_meaning(full, restricted)) # nolint: object_usage_linter.

test_that("QA r2: the numeric identity test draws no random numbers and leaves the user's seed alone", {
  full <- roq_nl("a*b")
  restricted <- roq_nl("b*a", extra = "cp == 0")
  set.seed(77)
  before <- .Random.seed
  out <- roq_run(full, restricted)
  expect_true(out$valid)
  expect_identical(.Random.seed, before)
  # no seed exists: none is created
  old <- if (exists(".Random.seed", globalenv())) get(".Random.seed", globalenv()) else NULL
  rm(".Random.seed", envir = globalenv())
  withr::defer(if (!is.null(old)) assign(".Random.seed", old, globalenv())) # nolint: object_name_linter.
  roq_run(full, restricted)
  expect_false(exists(".Random.seed", globalenv()))
})

test_that("QA r2: equivalent forms are kept and different ones refused at every parameter scale", {
  base_data <- roq_data()
  scaled <- list(small_a = list(treatment = 1e3, mediator1 = 1e-3), big_a = list(treatment = 1e-3, mediator1 = 1e3),
                 big_b = list(outcome = 1e3), small_b = list(outcome = 1e-3))
  for (nm in names(scaled)) {
    dat <- base_data
    for (v in names(scaled[[nm]])) dat[[v]] <- dat[[v]] * scaled[[nm]][[v]]
    fit <- function(def, extra = "") {
      suppressWarnings(fit_sem(paste(roq_base, paste0("d := ", def), "d > 0", extra, sep = "\n"), dat))
    }
    full <- fit("a*b")
    info <- paste("scale", nm)
    expect_true(roq_same(full, fit("b*a", "cp == 0")), info = info)
    expect_true(roq_same(full, fit("2*(a*b)", "cp == 0")), info = info)
    expect_false(roq_same(full, fit("a*b + 1e-6*a*a", "cp == 0")), info = info)
    expect_false(roq_same(full, fit("b*b", "cp == 0")), info = info)
    expect_false(roq_same(full, fit("-(a*b)", "cp == 0")), info = info)
  }
})

test_that("QA r2: near-equal nonlinear constants, a shifted constant and a sign flip are other constraints", {
  full <- roq_nl("a*b")
  expect_false(roq_same(full, roq_nl("a*b + 1e-9*a", extra = "cp == 0")))
  expect_false(roq_same(full, roq_nl("a*b*(1 + 1e-8*a)", extra = "cp == 0")))
  expect_false(roq_same(full, roq_nl("a*b + 1e-11", extra = "cp == 0")))
  expect_false(roq_same(full, roq_nl("a*b + 1", extra = "cp == 0")))
  expect_false(roq_same(full, roq_nl("3*a*b", extra = "cp == 0")))
  expect_false(roq_same(full, roq_nl("-(a*b)", extra = "cp == 0")))
  # round 4: algebraic rewrites are not proved in floating point (a*b + b - b rounds, an expansion rounds differently)
  expect_false(roq_same(full, roq_nl("a*b + b - b", extra = "cp == 0")))
  expect_false(roq_same(roq_nl("(a + b)^2"), roq_nl("a*a + 2*a*b + b*b", extra = "cp == 0")))
  expect_true(roq_same(roq_nl("(a + b)^2"), roq_nl("(b + a)^2", extra = "cp == 0")))
  # a*b is symmetric under swapped labels: the same constraint, and the LR is the unconstrained pair's
  swapped <- roq_fit("d := a*b\nd > 0.01\ncp == 0", roq_swp)
  out <- roq_run(roq_nl("a*b"), swapped)
  expect_true(out$valid)
  expect_equal(out$lr, roq_run(roq_fit(), roq_fit("cp == 0"))$lr, tolerance = 1e-8)
  # a*a - b*b changes sign under the swap
  expect_true(roq_refused(roq_fit("a*a > b*b"), roq_fit("a*a > b*b\ncp == 0", roq_swp), "a*a > b*b"))
})

test_that("QA r2: a restricted constraint defined at points where the full fit's is undefined is not the same", {
  # sqrt(a)*sqrt(a)*b is undefined for a < 0, sqrt(a*a)*b is not: the restricted region is larger, so not nested
  full <- roq_nl("sqrt(a)*sqrt(a)*b")
  wider <- roq_nl("sqrt(a*a)*b", extra = "cp == 0")
  expect_false(roq_same(full, wider))
  expect_false(roq_same(roq_fit("d := 2*log(a)\nd > -1"), roq_fit("d := log(a*a)\nd > -1\ncp == 0")))
  # the other direction is nested (the restricted region is smaller), but the two forms are not the same tree and
  # equivalence is proved or refused, never probed: a known over-refusal (spec section 14, item 6F)
  expect_false(roq_same(wider, full))
})

test_that("QA r2: equivalence is proved, not probed: an identical narrow-domain tree is kept, a rewrite is not", {
  full <- roq_nl("a*b")
  rows <- .sem_anova_rows(full)
  par <- full@internals$ram$par_names
  est <- full@theta[["a"]]
  narrow <- bquote(sqrt(1e-6 - (a - .(est))^2))
  # the same tree is the same function (no point has to be usable); a rewrite of it is not established
  expect_true(.sem_anova_tree_same(narrow, narrow, par, rows, rows, par))
  expect_false(.sem_anova_tree_same(narrow, bquote(sqrt(1e-6 - (.(est) - a)^2)), par, rows, rows, par))
  expect_true(.sem_anova_tree_same(quote(a * b), quote(b * a), par, rows, rows, par))
})

test_that("QA r2: a real (unmocked) misaligned partable refuses the box-bound and the inequality routes", {
  rows_swap <- function(m) {
    pt <- m@internals$partable
    i <- which(pt$op == "~")[1:2]
    pt[i, ] <- pt[rev(i), ]
    m@internals$partable <- pt
    m
  }
  bound <- roq_fit("cp > 0")
  omitted <- roq_fit("", roq_nocp)
  expect_no_error(suppressWarnings(anova(bound, omitted)))
  expect_error(suppressWarnings(anova(rows_swap(bound), omitted)), "do not line up")
  expect_error(suppressWarnings(anova(bound, rows_swap(omitted))), "do not line up")
  shared <- roq_fit("a - b > -0.2")
  expect_error(suppressWarnings(anova(rows_swap(shared), roq_fit("a - b > -0.2\ncp == 0"))), "do not line up")
})

# ---- QA re-pass of 8b718a31 (fix round 3): the proof must not accept a different function --------------------
roq_proof <- function(f, r) {
  full <- roq_fit()
  rows <- .sem_anova_rows(full) # nolint: object_usage_linter.
  par <- full@internals$ram$par_names
  .sem_anova_tree_same(f, r, par, rows, rows, par) # nolint: object_usage_linter.
}

test_that("QA r3: forms that look alike but are other functions are refused", {
  # Codex round 2: equal on every probe, different elsewhere
  expect_false(roq_proof(quote(min(1, 10 - a)), quote(min(1, 11 - a))))
  # a product with zero is not its other factor (0 * sqrt(a) is NaN for a < 0, and 0 elsewhere): never folded away
  expect_false(roq_proof(quote(0 * sqrt(a)), quote(sqrt(a))))
  expect_false(roq_proof(quote(0 * sqrt(a) + b), quote(b)))
  # only + * min max are order free; subtraction, division, power and a log difference are not
  expect_false(roq_proof(quote(log(a) - log(b)), quote(log(b) - log(a))))
  expect_false(roq_proof(quote(sqrt(a) - sqrt(b)), quote(sqrt(b) - sqrt(a))))
  expect_false(roq_proof(quote(a^b), quote(b^a)))
  expect_false(roq_proof(quote(a / b), quote(b / a)))
  expect_false(roq_proof(quote(max(a, b)), quote(min(a, b))))
  # a constant differing in the last bits is another constraint (round 4: no tolerance)
  expect_false(roq_proof(quote(a * b - 1e-5), quote(a * b - 1e-5 * (1 + 1e-9))))
  expect_false(roq_proof(quote(a * b - 1e-5), quote(a * b - 1e-5 * (1 + 1e-13))))
  expect_true(roq_proof(quote(a * b - 1e-5), quote(a * b - 1e-5 * (1 + 0))))
  # a scale must be positive and a constant is only the same constant up to a positive scale
  expect_false(roq_proof(quote(a * b - 1), quote(1 - a * b)))
  expect_true(roq_proof(quote(5), quote(5)))
  expect_false(roq_proof(quote(5), quote(2))) # two different constants: a known over-refusal
  expect_false(roq_proof(quote(5), quote(-2)))
  expect_false(roq_proof(quote(0), quote(2)))
  # the same tree up to a swapped operand, nothing else
  expect_true(roq_proof(quote((a + b)^9), quote((b + a)^9)))
  expect_false(roq_proof(quote((a + b)^9), quote((a + b)^8 * (a + b))))
  # zero polynomial against a function that is zero only where it is defined
  expect_false(roq_proof(quote(a - a), quote(sqrt(a) - sqrt(a))))
})

test_that("QA r3: ordinary equivalent forms are still kept, with the LR of the pair without the inequality", {
  lr0 <- roq_run(roq_fit(), roq_fit("cp == 0"))$lr
  keep <- function(full, restricted) {
    out <- roq_run(full, restricted)
    expect_true(out$valid)
    expect_length(out$warned, 0L)
    expect_equal(out$lr, lr0, tolerance = 1e-8)
  }
  keep(roq_nl("a*b"), roq_nl("b*a", extra = "cp == 0"))
  keep(roq_nl("2*(a*b)", rhs = "0"), roq_nl("a*b", rhs = "0", extra = "cp == 0")) # positive scale of the whole of g
  keep(roq_fit("e := a*b\nd := e*2\nd > 0"), roq_nl("2*(a*b)", rhs = "0", extra = "cp == 0"))
  # (2*a)*b is a regrouping of 2*(a*b): not the same tree, refused (round 4, spec section 14 item 6)
  expect_true(roq_refused(roq_nl("2*a*b", rhs = "0"), roq_nl("a*b", rhs = "0", extra = "cp == 0"), "d > 0"))
  keep(roq_nl("-(a*b)", rhs = "-5"), roq_nl("-(b*a)", rhs = "-5", extra = "cp == 0"))
  keep(roq_nl("exp(a*b)", rhs = "1"), roq_nl("exp(b*a)", rhs = "1", extra = "cp == 0"))
  keep(roq_nl("a + 5e-13*b", rhs = "0"), roq_nl("a + 5e-13*b", rhs = "0", extra = "cp == 0"))
  # a positive scale of a nonzero bound is another constraint
  expect_true(roq_refused(roq_nl("2*(a*b)"), roq_nl("a*b", extra = "cp == 0"), "d > 0.01"))
})

roq_refused_bound <- function(full, restricted, text) {
  err <- tryCatch(anova(full, restricted), error = function(e) conditionMessage(e))
  is.character(err) && grepl(text, err, fixed = TRUE)
}

test_that("QA r3: a free restricted estimate within 1e-8 below a bound is not admitted when its own bound is looser", {
  a_hat <- roq_fit()@theta[["a"]]
  for (shift in c(5e-9, -5e-9)) {
    full <- roq_fit(sprintf("a > %.17g", a_hat + shift))
    expect_true(roq_refused_bound(full, roq_fit("cp == 0"), "the bound on mediator1 ~ treatment"))
  }
})

test_that("QA r3: an omitted path against a bound a hair above or below 0, single and two level", {
  full <- roq_fit("cp > 5e-9")
  expect_true(roq_refused_bound(full, roq_fit("", roq_nocp), "the bound on outcome ~ treatment"))
  expect_true(roq_refused_bound(roq_fit("cp < -5e-9"), roq_fit("", roq_nocp), "the bound on outcome ~ treatment"))
  below <- roq_run(roq_fit("cp > -5e-9"), roq_fit("", roq_nocp))
  expect_true(below$valid)
  expect_length(below$warned, 0L)
  d <- tl_data_balanced()
  fit2 <- function(s) suppressMessages(suppressWarnings(fit_sem(s, d, cluster = "cluster")))
  omit <- fit2(sub(" + cp_b*X", "", tl_lavaan_model, fixed = TRUE))
  expect_error(anova(fit2(paste0(tl_lavaan_model, "\n  cp_b > 5e-9\n")), omit), "not nested")
  res <- suppressWarnings(anova(fit2(paste0(tl_lavaan_model, "\n  cp_b > -5e-9\n")), omit))
  expect_identical(unname(attr(res, "p_valid")), c(NA, TRUE))
})

# ---- QA re-pass of b999e11a (fix round 4): exact trees, exact bounds, scale-free activity --------------------
test_that("QA r4: Codex round 3 items 1 to 3 are refused end to end, the identical pairs kept", {
  lr0 <- roq_run(roq_fit(), roq_fit("cp == 0"))$lr
  pair <- function(f, r) roq_refused(roq_nl(f, rhs = "0"), roq_nl(r, rhs = "0", extra = "cp == 0"), "d > 0")
  expect_true(pair("a*b + 1", "a*b + 1.0000000000005")) # item 1, nonlinear
  expect_true(pair("a + b + 1", "a + b + 1.0000000000005")) # item 1, linear
  # item 2: equal in algebra, not in doubles. A helper-level check: the restricted `a*b - a*b + 1` has a zero gradient
  # and fit_sem() errors on it (the same fit-time NaN as `min(1, 10 - a)`, also on dev)
  expect_false(roq_proof(quote((1e16 * a + a - 1e16 * a) * b + 1), quote(a * b - a * b + 1)))
  expect_true(pair("(exp(a)*exp(b))*exp(-b)", "exp(a)*(exp(b)*exp(-b))")) # item 3: regrouped, overflows differently
  for (def in c("a*b + 1", "a + b + 1", "(exp(a)*exp(b))*exp(-b)")) {
    out <- roq_run(roq_nl(def, rhs = "0"), roq_nl(def, rhs = "0", extra = "cp == 0"))
    expect_true(out$valid)
    expect_length(out$warned, 0L)
    expect_equal(out$lr, lr0, tolerance = 1e-8)
  }
})

test_that("QA r4: a fixed factor that folds to a positive constant keeps the pair; the LR is lavaan's", {
  skip_if_not_installed("lavaan")
  full <- roq_fit("d := sqrt(a)*b\nd > 0")
  restricted <- suppressWarnings(fit_sem("mediator1 ~ 4*treatment\noutcome ~ b*mediator1 + cp*treatment\nd := b\nd > 0",
                                         roq_data()))
  out <- roq_run(full, restricted)
  expect_true(out$valid)
  expect_equal(out$lr, roq_lav_lr("", "a == 4"), tolerance = 1e-6)
  # the same fold with another fixed value is another function: sqrt(9)*b is 3*b, a factor of the whole function, kept
  # too, while d := 2*b against it is not the same text
  expect_false(roq_proof(quote(sqrt(a) * b - 0.1), quote(b - 0.1))) # a part of the function, not the whole
})

test_that("QA r4: a path fixed at 1 or omitted (0) folds out of the function: x * 1 and x + 0 are x", {
  skip_if_not_installed("lavaan")
  # fixed at 1: the full `a*b` reads `1*b`, the restricted `b` (fold x * 1); the LR is lavaan's with a == 1
  one <- suppressWarnings(fit_sem("mediator1 ~ 1*treatment\noutcome ~ b*mediator1 + cp*treatment\nd := b\nd > 0",
                                  roq_data()))
  out <- roq_run(roq_nl("a*b", rhs = "0"), one)
  expect_true(out$valid)
  expect_equal(out$lr, roq_lav_lr("", "a == 1"), tolerance = 1e-6)
  # omitted: the full `a*b + cp` reads `a*b + 0`, the restricted `a*b` (fold x + 0); LR equals the pair without `d`
  omitted <- roq_fit("d := a*b\nd > 0", roq_nocp)
  out <- roq_run(roq_nl("a*b + cp", rhs = "0"), omitted)
  expect_true(out$valid)
  expect_equal(out$lr, roq_run(roq_fit(), roq_fit("", roq_nocp))$lr, tolerance = 1e-8)
  # the same against a nonzero bound, where the factor 1 is not the whole function and strip_factor cannot drop it
  syntax <- "mediator1 ~ 1*treatment\noutcome ~ b*mediator1 + cp*treatment\nd := b\nd > 0.1"
  one_bound <- suppressWarnings(fit_sem(syntax, roq_data()))
  out <- roq_run(roq_nl("a*b", rhs = "0.1"), one_bound)
  expect_true(out$valid)
  expect_equal(out$lr, roq_lav_lr("", "a == 1"), tolerance = 1e-6)
  expect_true(roq_proof(quote(a * b * 1), quote(a * b)))
  expect_true(roq_proof(quote(a * b * 1 - 0.1), quote(a * b - 0.1)))
  expect_true(roq_proof(quote(a * b + 0), quote(a * b)))
  expect_true(roq_proof(quote(0 + a * b), quote(a * b)))
  # 0 * x is not folded: it is NaN where x is not finite, and the two sides are different functions
  expect_false(roq_proof(quote(0 * sqrt(a) + b), quote(b)))
})

test_that("QA r4: a linear row that is constant on both sides is the same only for one sign of the constant", {
  full <- roq_fit()
  rows <- .sem_anova_rows(full) # nolint: object_usage_linter.
  zero <- numeric(length(full@internals$ram$par_names))
  same <- function(b_f, b_r) .sem_anova_ineq_row_same(rows, rows, zero, b_f, zero, b_r) # nolint: object_usage_linter.
  expect_true(same(0.5, 0.7)) # both rows are `c <= 0` violated everywhere
  expect_true(same(-0.5, -2)) # both satisfied everywhere
  expect_true(same(0, 0))
  expect_false(same(0.5, -0.5)) # one always satisfied, the other never
  expect_false(same(0, 1e-300))
  expect_false(same(-1e-300, 0))
})

test_that("QA r4: bounds that exclude 0 refuse an omitted or zero path whatever their size", {
  for (bound in c("cp > 5e-13", "cp > 1e-300", "cp < -1e-300")) {
    expect_true(roq_refused_bound(roq_fit(bound), roq_fit("", roq_nocp), "the bound on outcome ~ treatment"))
    zero_cp <- roq_fit("", sub("cp*treatment", "0*treatment", roq_base, fixed = TRUE))
    expect_true(roq_refused_bound(roq_fit(bound), zero_cp, "the bound on outcome ~ treatment"))
  }
  # a bound that holds 0 is kept; at exactly 0 it is the boundary (flagged), not refused
  for (bound in c("cp > -5e-13", "cp < 1e-300")) {
    out <- roq_run(roq_fit(bound), roq_fit("", roq_nocp))
    expect_true(out$valid)
    expect_length(out$warned, 0L)
  }
  zero <- roq_run(roq_fit("cp > 0"), roq_fit("", roq_nocp))
  expect_false(zero$valid)
  expect_length(zero$warned, 1L)
})

test_that("QA r4: nonlinear activity is the distance in parameter units: invariant to the scale of the row", {
  for (s in c(1e-12, 1e-8, 1e-3, 1, 1e3, 1e6)) {
    def <- sprintf("d := %.1e*(exp(cp) - 1)\nd > 0", s)
    active <- roq_run(roq_fit(def), roq_fit(paste0(def, "\ncp == 0"))) # cp pinned on the boundary of d > 0
    expect_false(active$valid, info = sprintf("scale %g active", s))
    expect_length(active$warned, 1L)
    inside <- roq_run(roq_fit(def), roq_fit(paste0(def, "\ncp == 0.5"))) # d = s * 0.65, far from 0 in cp units
    expect_true(inside$valid, info = sprintf("scale %g inside", s))
    expect_length(inside$warned, 0L)
  }
})

test_that("QA r4: mbco_sem() keeps its absolute cutoffs: the numbers and warnings of dev b60320ac", {
  fit <- function(extra) suppressWarnings(fit_sem(paste(roq_base, extra, sep = "\n"), medfit::mediation_demo))
  run <- function(extra) {
    warned <- character()
    res <- withCallingHandlers(mbco_sem(fit(extra), "a", "b"), warning = function(w) {
      warned <<- c(warned, conditionMessage(w))
      invokeRestart("muffleWarning")
    })
    list(stat = unname(res$statistic), n = sum(grepl("is active at the refit", warned, fixed = TRUE)))
  }
  # values read off the clean copy of dev b60320ac
  expect_equal(run("a*b > 0")$stat, 17.5574053831, tolerance = 1e-9)
  expect_identical(run("a*b > 0")$n, 2L)
  expect_identical(run("d := 1e-11*(exp(cp) - 1)\nd > 0")$n, 0L) # the absolute 1e-10 gradient cutoff, as on dev
  expect_identical(run("ab := a*b\nab > -0.5")$n, 0L)
  expect_identical(run("a > 0")$n, 1L)
})

test_that("QA r4: ordinary mediation constraints keep their dev behavior and the LR of the pair without them", {
  lr0 <- roq_run(roq_fit(), roq_fit("cp == 0"))$lr
  for (def in c("a*b > 0.1", "ab := a*b\nab > 0", "a + b > 0.5", "a - b > -0.5")) {
    out <- roq_run(roq_fit(def), roq_fit(paste0(def, "\ncp == 0")))
    expect_true(out$valid, info = def)
    expect_length(out$warned, 0L)
    expect_equal(out$lr, lr0, tolerance = 1e-8, info = def)
  }
})

# A random expression and a random rewrite of it; when the proof says "same", the fitter must read the same feasibility
# (error, `<= 0`, `> 0`) at every grid point. The grid has no exact zeros (a signed zero under `1 / x` is the one
# known gap of the `x + 0` identity, see the QA report).
roq_gen <- function(depth) {
  vars <- c("a", "b", "cp")
  if (depth == 0 || stats::runif(1) < 0.2) {
    return(if (stats::runif(1) < 0.7) as.symbol(sample(vars, 1)) else sample(c(0, 0.5, 1, 2, 3, 0.1, 4, 10), 1))
  }
  op <- sample(c("+", "-", "*", "/", "^", "sqrt", "exp", "log", "abs", "min", "max", "neg"), 1,
               prob = c(3, 2, 3, 1, 1, 1, 1, 1, 1, 1, 1, 1))
  if (op %in% c("sqrt", "exp", "log", "abs")) {
    return(call(op, roq_gen(depth - 1)))
  }
  if (op == "neg") {
    return(call("-", roq_gen(depth - 1)))
  }
  if (op == "^") {
    return(call("^", roq_gen(depth - 1), sample(c(2, 3, 0.5), 1)))
  }
  call(op, roq_gen(depth - 1), roq_gen(depth - 1))
}
roq_paths <- function(e, p = integer()) {
  out <- list(p)
  if (is.call(e)) {
    for (i in seq_along(e)[-1L]) out <- c(out, roq_paths(e[[i]], c(p, i)))
  }
  out
}
roq_get <- function(e, p) if (!length(p)) e else roq_get(e[[p[1L]]], p[-1L])
roq_put <- function(e, p, v) {
  if (!length(p)) {
    return(v)
  }
  e[[p[1L]]] <- roq_put(e[[p[1L]]], p[-1L], v)
  e
}
roq_rewrite <- function(e) {
  ps <- roq_paths(e)
  p <- ps[[sample(length(ps), 1L)]]
  s <- roq_get(e, p)
  binary <- is.call(s) && length(s) == 3L
  head <- if (binary) as.character(s[[1L]]) else ""
  nested_product <- binary && head == "*" && is.call(s[[2L]]) && as.character(s[[2L]][[1L]]) == "*"
  swap <- if (head %in% c("+", "*", "-", "min", "max", "/")) call(head, s[[3L]], s[[2L]]) else s
  assoc <- if (nested_product) call("*", s[[2L]][[2L]], call("*", s[[2L]][[3L]], s[[3L]])) else s
  number <- is.numeric(s)
  options <- list(
    swap = swap, plus0 = call("+", s, 0), times1 = call("*", 1, s),
    const = if (number) call("-", s + 1, 1) else s, tiny = if (number) s * (1 + 1e-15) else s,
    scale = call("*", sample(c(2, 0.5, 3, -1, 1e3, 1e-3), 1L), s), assoc = assoc,
    negneg = call("-", call("-", s)), sub = call("-", s, 0), wrap = call("(", s)
  )
  v <- options[[sample(length(options), 1L)]]
  roq_put(e, p, v)
}
roq_grid <- expand.grid(a = c(-3, -0.3, 0.2, 1, 40), b = c(-2, 0.7, 3, 400), cp = c(-1, 0.5, 400))
roq_feas <- function(e) {
  vapply(seq_len(nrow(roq_grid)), function(i) {
    v <- tryCatch(.sem_expr_value(e, unlist(roq_grid[i, ])), error = function(err) NULL) # nolint: object_usage_linter.
    if (is.null(v)) "E" else if (v <= 0) "F" else "I"
  }, "")
}
roq_fuzz <- function(n, seed, same) {
  set.seed(seed)
  accepted <- 0L
  false <- character()
  for (i in seq_len(n)) {
    f <- roq_gen(3L)
    r <- f
    for (k in seq_len(sample(1:2, 1L))) r <- roq_rewrite(r)
    if (identical(f, r) || !isTRUE(same(f, r))) next
    accepted <- accepted + 1L
    if (!identical(roq_feas(f), roq_feas(r))) false <- c(false, paste(deparse(f), "VS", deparse(r)))
  }
  list(accepted = accepted, false = false)
}

test_that("QA r4: differential check: a pair the proof accepts is read the same by the fitter's evaluator", {
  skip_on_cran()
  full <- roq_fit()
  rows <- .sem_anova_rows(full) # nolint: object_usage_linter.
  par <- full@internals$ram$par_names
  same <- function(f, r) .sem_anova_tree_same(f, r, par, rows, rows, par) # nolint: object_usage_linter.
  out <- roq_fuzz(400L, 20261221L, same)
  expect_gt(out$accepted, 100L) # the generator reaches the accepting branch often
  expect_length(out$false, 0L)
  # positive control: the swap allowed for every operator is a false accept this check sees
  swap_all <- sem_mutate(.sem_anova_exact_same, "head %in% c(\"+\", \"*\")", "TRUE") # nolint: object_usage_linter.
  bad <- testthat::with_mocked_bindings(roq_fuzz(400L, 20261221L, same), .sem_anova_exact_same = swap_all)
  expect_gt(length(bad$false), 0L)
})

# ---- QA re-pass of d81afb05 (fix round 5): flat rows, a zero on the left, decimal coefficients through a tie -------
roq_btie <- "mediator1 ~ a*treatment\noutcome ~ a*mediator1 + cp*treatment" # b tied to a, no b
roq_def <- function(def, syntax = roq_base, op = "d > 0") roq_fit(paste0("d := ", def, "\n", op), syntax)
# does the restricted fit's row mean the full fit's? (a named logical by text), without running anova()
roq_tie_same <- function(full_def, restricted_def) {
  unname(.sem_anova_ineq_meaning(roq_def(full_def), roq_def(restricted_def, roq_btie))) # nolint: object_usage_linter.
}

test_that("QA r5: decimal coefficients through a tie are one sum, whatever the order, sign or grouping of the terms", {
  lr_tie <- roq_run(roq_fit(), roq_fit(syntax = roq_btie))$lr
  # a kept pair: valid, quiet, and the LR is the pair without the inequality (the row is far from active)
  for (def in list(c("0.1*a + 0.2*b + 0.3", "0.1*a + 0.2*a + 0.3"), c("0.1*a + 0.2*b + 0.3", "0.2*a + 0.3 + 0.1*a"),
                   c("0.1*a + 0.2*b + 0.3*a", "0.3*a + 0.2*a + 0.1*a"))) {
    out <- roq_run(roq_def(def[1]), roq_def(def[2], roq_btie))
    expect_true(out$valid, info = paste(def, collapse = " vs "))
    expect_length(out$warned, 0L)
    expect_equal(out$lr, lr_tie, tolerance = 1e-8, info = paste(def, collapse = " vs "))
  }
  # another decimal is another row: refused end to end
  expect_true(roq_refused(roq_def("0.1*a + 0.2*b + 0.3"), roq_def("0.1*a + 0.21*a + 0.3", roq_btie), "d > 0"))
  # the sum of three terms is the same double in any order (the canonical ascending sum), and a sign flip is not
  expect_true(roq_tie_same("0.1*a + 0.2*b + 0.3*a", "0.3*a + 0.2*a + 0.1*a"))
  expect_true(roq_tie_same("0.1*a - 0.2*b + 0.3", "0.1*a - 0.2*a + 0.3"))
  expect_true(roq_tie_same("0.3 - 0.2*b - 0.1*a", "0.3 - 0.1*a - 0.2*a"))
  expect_true(roq_tie_same("-(0.1*a + 0.2*b)", "-(0.1*a) - (0.2*a)"))
  expect_true(roq_tie_same("a/3 + b/3 + a/3", "a"))
  expect_true(roq_tie_same("a + b + a", "3*a"))
  expect_false(roq_tie_same("0.1*a - 0.2*b + 0.3", "0.1*a + 0.2*a + 0.3"))
  expect_false(roq_tie_same("0.1*a + 0.2*b + 0.3", "0.1*a + 0.2*a + 0.30000000000000004"))
  expect_false(roq_tie_same("0.1*a + 0.2*b + 0.3", "0.3*a + 0.3")) # 0.1 + 0.2 is not 0.3 in doubles: no tolerance
  expect_false(roq_tie_same("0.1*a + 0.1*b + 0.1*a", "0.3*a"))
  expect_false(roq_tie_same("0.1*a + 0.2*b", "0.3*a"))
})

test_that("QA r5: a value fixed in the restricted fit multiplies each literal term of the row", {
  skip_if_not_installed("lavaan")
  fixed <- function(def) {
    suppressWarnings(fit_sem(paste0("mediator1 ~ 0.5*treatment\noutcome ~ b*mediator1 + cp*treatment\nd := ", def,
                                    "\nd > 0"), roq_data()))
  }
  full <- roq_def("0.1*a + b")
  out <- roq_run(full, fixed("0.05 + b")) # 0.1 * 0.5 is the constant 0.05
  expect_true(out$valid)
  expect_length(out$warned, 0L)
  expect_equal(out$lr, roq_lav_lr("", "a == 0.5"), tolerance = 1e-6)
  expect_true(roq_refused(full, fixed("0.1 + b"), "d > 0"))
  expect_true(roq_refused(full, fixed("0.06 + b"), "d > 0"))
})

test_that("QA r5: a zero on the left is looked through for a positive factor only, end to end", {
  skip_if_not_installed("lavaan")
  lr0 <- roq_lav_lr("", "cp == 0")
  for (pair in list(c("2*(a*b)", "a*b"), c("(a*b)/4", "a*b"), c("0 - 0 + 2*(a*b)", "(a*b)/4"))) {
    out <- roq_run(roq_def(pair[1], op = "0 < d"), roq_fit(paste0("d := ", pair[2], "\n0 < d\ncp == 0")))
    expect_true(out$valid, info = paste(pair, collapse = " vs "))
    expect_length(out$warned, 0L)
    expect_equal(out$lr, lr0, tolerance = 1e-6, info = paste(pair, collapse = " vs "))
  }
  refused <- function(full_def, restricted_def, op = "0 < d") {
    roq_refused(roq_def(full_def, op = op), roq_fit(paste0("d := ", restricted_def, "\n", op, "\ncp == 0")), op)
  }
  expect_true(refused("-2*(a*b)", "a*b")) # a negative factor flips the sign of the row
  expect_true(refused("a*b", "-(a*b)"))
  expect_true(refused("2*(a*b)", "a*b", op = "0.5 < d")) # 0.5 is not the zero the factor may hide behind
  expect_true(refused("2*(a*b)", "a*b", op = "0 < d - 0.01"))
  # the two spellings of one inequality are two texts: not the same constraint, as on dev
  expect_true(roq_refused(roq_def("a*b", op = "d > 0"), roq_fit("d := a*b\n0 < d\ncp == 0"), "d > 0"))
  # the function level: only a whole positive factor under `0 - `, nothing under another left constant
  expect_true(roq_proof(quote(0 - 2 * a), quote(0 - a)))
  expect_true(roq_proof(quote(0 - 2 * (a * b)), quote(0 - 3 * (a * b))))
  expect_true(roq_proof(quote(0 - 2 * (a * b)), quote(0 - (a * b) * 2)))
  expect_true(roq_proof(quote(0L - 2 * (a * b)), quote(0 - a * b)))
  expect_true(roq_proof(quote(0 - -2 * -1 * (a * b)), quote(0 - a * b))) # (-2) * (-1) folds to 2
  expect_false(roq_proof(quote(0 - (-2) * (a * b)), quote(0 - a * b)))
  expect_false(roq_proof(quote(0 - 2 * (a * b)), quote(a * b - 0))) # opposite sign
  expect_false(roq_proof(quote(0 - 2 * (a * b)), quote(2 * (a * b) - 0)))
  expect_false(roq_proof(quote(0 - a * b), quote(a * b)))
  expect_false(roq_proof(quote(0 - 2 * (a * b)), quote(-(a * b)))) # not the same tree
  expect_false(roq_proof(quote(0 - 0 * (a * b)), quote(0 - a * b))) # a zero factor is no factor
  expect_false(roq_proof(quote(0 - 1e20 * (a * b)), quote(0 - a * b))) # a factor beyond 2^50 is not dropped
  expect_false(roq_proof(quote(0.5 - 2 * (a * b)), quote(0.5 - a * b)))
  expect_false(roq_proof(quote(-1 - 2 * (a * b)), quote(-1 - a * b)))
  expect_false(roq_proof(quote(0 - 2 * (a * b) + 1), quote(0 - a * b + 1)))
  expect_false(roq_proof(quote(0 - (0 - 2 * (a * b))), quote(0 - (0 - (-2) * (a * b))))) # nested zeros, opposite signs
  expect_false(roq_proof(quote(0 - (1 - 2 * (a * b))), quote(0 - (1 - a * b))))
})

test_that("QA r5: the gradient size is overflow safe, and a row with no usable gradient is flat", {
  size <- .sem_nli_size(rbind(c(3, 4), c(3e200, 4e200), c(1e-200, 1e-200), c(0, 0))) # nolint: object_usage_linter.
  expect_equal(size[1:3], c(5, 5e200, sqrt(2) * 1e-200), tolerance = 1e-12)
  expect_identical(size[4L], 0)
  rows <- rbind(c(0, 0), c(1e300, 1e300), c(1, NaN), c(Inf, 1), c(1e-300, 0), c(1.7e308, 1.7e308))
  flat <- .sem_nli_flat(rows) # nolint: object_usage_linter.
  expect_identical(flat, c(TRUE, FALSE, TRUE, TRUE, FALSE, TRUE)) # the last length is beyond the double range
  # a zero gradient is active exactly when the row value is within 1e-6 of 0 (or not a number)
  jac <- matrix(0, 4L, 2L)
  active <- .sem_nli_active(c(0, -1e-7, -1e-5, NaN), jac) # nolint: object_usage_linter.
  expect_identical(active, c(TRUE, TRUE, FALSE, TRUE))
  expect_length(.sem_nli_active(numeric(0), matrix(numeric(0), 0L, 3L)), 0L) # nolint: object_usage_linter.
  # the first-order distance: the same value is active under a long gradient and inactive under a short one
  expect_true(.sem_nli_active(-1e-5, rbind(c(100, 0)))) # nolint: object_usage_linter.
  expect_false(.sem_nli_active(-1e-5, rbind(c(1, 0)))) # nolint: object_usage_linter.
})

test_that("QA r5: a restricted-only row with a non-finite gradient entry names that parameter, never NA", {
  full <- roq_fit()
  restricted <- roq_fit("cp == 0")
  par <- restricted@internals$ram$par_names
  p <- length(restricted@theta)
  rows <- function(constraints, ram) {
    list(ineq = NULL, nli = list(value = function(theta, ...) 0, text = "d < 0",
                                 jac = function(theta, u) matrix(c(NaN, Inf, 2, rep(0, p - 3L)), 1L, p)))
  }
  named <- testthat::with_mocked_bindings(.sem_anova_restricted_only(full, restricted), # nolint: object_usage_linter.
                                          .sem_constraint_rows = rows)
  expect_false(anyNA(named))
  expect_setequal(named, par[1:3])
})

test_that("QA r5: mbco_sem() is unchanged from dev b60320ac on rows the anova path now treats differently", {
  fit <- function(extra) suppressWarnings(fit_sem(paste(roq_base, extra, sep = "\n"), medfit::mediation_demo))
  run <- function(extra) {
    warned <- character()
    res <- withCallingHandlers(mbco_sem(fit(extra), "a", "b"), warning = function(w) {
      warned <<- c(warned, conditionMessage(w))
      invokeRestart("muffleWarning")
    })
    list(stat = unname(res$statistic), n = sum(grepl("is active at the refit", warned, fixed = TRUE)))
  }
  # values read off the clean copy of dev b60320ac (statistic, count of the active-at-the-refit warnings); the count of
  # `cp < 0.1` was 0 there and is 1 since #748 (active only at the refit with b == 0)
  for (spec in list(list("d := (a-b)^2\nd > 0", 17.5574053831, 0L), list("b > a", 17.5574053831, 1L),
                    list("cp < 0.1", 17.5574053831, 1L), list("d := 0 - 2*a*b\n0 < d", 0, 2L))) {
    got <- run(spec[[1L]])
    expect_equal(got$stat, spec[[2L]], tolerance = 1e-9, info = spec[[1L]])
    expect_identical(got$n, spec[[3L]], info = spec[[1L]])
  }
})

# ---- QA re-pass of 25cf9f7e (fix round 6, the end of an interval a bound binds at) ----------------------------------
# Oracle: lavaan on the same data with the bound replaced by its value at each fit (the likelihood-ratio statistic
# is the difference of the two fixed-value fits), and a closed-form Monte Carlo (QA report) that the opposite-end
# statistic rejects at 9.0% against the 5% nominal, where the same-end statistic rejects at 4.9%.
roq6_data <- function(cp, b) {
  g <- expand.grid(X = c(-1, 1), U = c(-1, 1), V = c(-1, 1))[rep(1:8, each = 5), ]
  d <- data.frame(X = g$X)
  d$M <- g$X + g$U
  d$Y <- b * d$M + cp * g$X + g$V
  d
}
# `restricted` writes the null by removing b from the syntax (`0*M`): one parameter fewer, so every index after b moves
roq6_pair <- function(d, extra, b_syntax = "0*M") {
  full <- fit_sem(paste0("M ~ a*X\nY ~ b*M + cp*X", extra), d)
  restricted <- fit_sem(paste0("M ~ a*X\nY ~ ", b_syntax, " + cp*X", extra), d)
  list(full = full, restricted = restricted)
}
roq6_lr <- function(d, cp_full, cp_restricted) {
  testthat::skip_if_not_installed("lavaan")
  chi <- function(fixed) {
    unname(lavaan::fitMeasures(lavaan::sem(paste0("M ~ a*X\nY ~ b*M + cp*X", fixed), d, fixed.x = TRUE,
                                           meanstructure = TRUE), "chisq"))
  }
  chi(sprintf("\ncp == %s\nb == 0", cp_restricted)) - chi(sprintf("\ncp == %s", cp_full))
}

test_that("QA r6: the end is read at each fit's own parameter index, whichever direction the fits sit at", {
  interval <- "\ncp > 0\ncp < 0.5"
  # same lower end, b removed in the restricted fit: kept (a wrong index reads another parameter and flags it)
  d <- roq6_data(-0.5, 0.1)
  p <- roq6_pair(d, interval)
  expect_lt(abs(p$full@theta[["cp"]]), 1e-6)
  expect_lt(abs(p$restricted@theta[["cp"]]), 1e-6)
  expect_lt(length(p$restricted@theta), length(p$full@theta))
  out <- roq_run(p$full, p$restricted)
  expect_true(out$valid)
  expect_length(out$warned, 0L)
  expect_equal(out$lr, roq6_lr(d, 0, 0), tolerance = 1e-5)
  # full at the upper end, restricted at the lower: the reverse of the shipped case, flagged (a wrong index accepts it)
  d <- roq6_data(0.8, -1.2)
  p <- roq6_pair(d, interval)
  expect_equal(p$full@theta[["cp"]], 0.5, tolerance = 1e-6)
  expect_lt(abs(p$restricted@theta[["cp"]]), 1e-6)
  out <- roq_run(p$full, p$restricted)
  expect_false(out$valid)
  expect_length(out$warned, 1L)
  expect_match(out$warned, "a bound on cp", fixed = TRUE)
  expect_equal(out$lr, roq6_lr(d, 0.5, 0), tolerance = 1e-5)
  # same upper end: kept
  d <- roq6_data(0.8, 0)
  p <- roq6_pair(d, interval)
  expect_equal(p$restricted@theta[["cp"]], 0.5, tolerance = 1e-6)
  out <- roq_run(p$full, p$restricted)
  expect_true(out$valid)
  expect_length(out$warned, 0L)
  expect_equal(out$lr, roq6_lr(d, 0.5, 0.5), tolerance = 1e-5)
})

test_that("QA r6: a one-sided bound has one end; shared, it is kept, and an interval that is a point is kept", {
  # the record writes an open end as NA, not Inf
  expect_identical(.sem_anova_bound_side(0.4, NA_real_, 0.5), "upper")
  expect_identical(.sem_anova_bound_side(0.1, 0, NA_real_), "lower")
  expect_identical(.sem_anova_bound_side(0.1, NA_real_, 0.5), "upper")
  # upper only, active at both fits (a missing lower end must not reach the comparison as NA)
  d <- roq6_data(0.8, 0)
  p <- roq6_pair(d, "\ncp < 0.5")
  expect_equal(p$full@theta[["cp"]], 0.5, tolerance = 1e-6)
  out <- roq_run(p$full, p$restricted)
  expect_true(out$valid)
  expect_length(out$warned, 0L)
  expect_equal(out$lr, roq6_lr(d, 0.5, 0.5), tolerance = 1e-5)
  # lower only, active at both fits
  d <- roq6_data(-0.5, 0.1)
  p <- roq6_pair(d, "\ncp > 0")
  out <- roq_run(p$full, p$restricted)
  expect_true(out$valid)
  expect_length(out$warned, 0L)
  # an interval whose two ends are equal pins the value in both fits: the same bound, no warning
  d <- roq6_data(-0.25, 1)
  point <- "\ncp > 0.3\ncp < 0.3"
  full <- fit_sem(paste0("M ~ a*X\nY ~ b*M + cp*X", point), d)
  restricted <- fit_sem(paste0("M ~ a*X\nY ~ b*M + cp*X", point, "\nb == 0"), d)
  out <- roq_run(full, restricted)
  expect_true(out$valid)
  expect_length(out$warned, 0L)
  expect_equal(out$lr, roq6_lr(d, 0.3, 0.3), tolerance = 1e-5)
})

test_that("QA r6 (two levels): the end is read at each fit's own index, both directions, against lavaan", {
  skip_if_not_installed("lavaan")
  d <- tl_data_balanced()
  fit2 <- function(s) suppressMessages(suppressWarnings(fit_sem(s, d, cluster = "cluster")))
  fixed_b <- function(value, bounds) {
    fit2(sub("Y ~ b_b*M", sprintf("Y ~ %s*M", value), paste0(tl_lavaan_model, bounds), fixed = TRUE))
  }
  ll <- function(extra) {
    unname(lavaan::fitMeasures(suppressWarnings(lavaan::sem(paste0(tl_lavaan_model, extra), d, cluster = "cluster",
                                                            fixed.x = FALSE)), "logl"))
  }
  run <- function(full, restricted) {
    w <- NULL
    res <- withCallingHandlers(anova(full, restricted), warning = function(x) {
      w <<- c(w, list(x))
      invokeRestart("muffleWarning")
    })
    list(valid = unname(attr(res, "p_valid"))[[2L]], w = w, lr = res[["Chisq diff"]][2L])
  }
  # full at the upper end 0.06, restricted (b_b = -1, one parameter fewer) at the lower end 0.02:
  # flagged. The interval is chosen so that the parameter a wrong index would read (a level-2 variance, 0.097) is
  # nearer the upper end.
  bounds <- "\n  cp_b > 0.02\n  cp_b < 0.06\n"
  full <- fit2(paste0(tl_lavaan_model, bounds))
  restricted <- fixed_b(-1, bounds)
  expect_equal(full@theta[["cp_b"]], 0.06, tolerance = 1e-6)
  expect_equal(restricted@theta[["cp_b"]], 0.02, tolerance = 1e-6)
  expect_lt(length(restricted@theta), length(full@theta))
  out <- run(full, restricted)
  expect_false(out$valid)
  expect_length(out$w, 1L)
  expect_s3_class(out$w[[1L]], "medfit_warning_twolevel_boundary")
  expect_equal(out$lr, 2 * (ll("\n  cp_b == 0.06\n") - ll("\n  cp_b == 0.02\n  b_b == -1\n")), tolerance = 1e-5)
  # same upper end (b_b = 0): kept
  restricted <- fixed_b(0, bounds)
  expect_equal(restricted@theta[["cp_b"]], 0.06, tolerance = 1e-6)
  out <- run(full, restricted)
  expect_true(out$valid)
  expect_length(out$w, 0L)
  expect_equal(out$lr, 2 * (ll("\n  cp_b == 0.06\n") - ll("\n  cp_b == 0.06\n  b_b == 0\n")), tolerance = 1e-5)
  # same lower end, restricted with one parameter fewer: kept
  bounds <- "\n  cp_b > 0.28\n  cp_b < 0.33\n"
  full <- fit2(paste0(tl_lavaan_model, bounds))
  restricted <- fixed_b(-1, bounds)
  expect_equal(full@theta[["cp_b"]], 0.28, tolerance = 1e-6)
  expect_equal(restricted@theta[["cp_b"]], 0.28, tolerance = 1e-6)
  out <- run(full, restricted)
  expect_true(out$valid)
  expect_length(out$w, 0L)
  expect_equal(out$lr, 2 * (ll("\n  cp_b == 0.28\n") - ll("\n  cp_b == 0.28\n  b_b == -1\n")), tolerance = 1e-5)
})
