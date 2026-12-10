# The classed warning `medfit_warning_robust_difference` (plan D9,
# planning/PLAN-partial-rows-in-scope-parity-2026-12-07.md section 9 item 1; decision D9 in
# planning/specs/GRILL-open-items-after-623-2026-12-08.md). `anova()` and `mbco_sem()` return the plain (unscaled)
# maximum-likelihood likelihood-ratio difference; lavaan's `lavTestLRT()` scales it for the estimators "MLR", "MLM",
# "MLMV" and "MLMVS". The warning makes that visible at run time. It adds no number: every result is the one the ML
# path gives.
# "ML" and "MLF" use the plain test by definition, so they do not warn.
#
# The hosted guard (one MLM fit, one ML fit) is in test-sem-mlfamily-guards.R; this file is not in the smoke subset
# (the prefix `sem-robust` is not matched by tests/testthat.R), and it starts with skip_unless_local() because it
# fits about twenty models.

skip_unless_local()

rd_class <- "medfit_warning_robust_difference"
rd_full <- "mediator1 ~ treatment\noutcome ~ mediator1 + treatment"
rd_restricted <- "mediator1 ~ treatment\noutcome ~ mediator1"
rd_restricted2 <- "mediator1 ~ 0*treatment\noutcome ~ mediator1"
rd_paths <- "mediator1 ~ a*treatment\noutcome ~ b*mediator1 + treatment"

# Fit once per estimator; every test reuses them.
rd_fits <- local({
  out <- list()
  for (est in c("ML", "MLR", "MLF", "MLM", "MLMV", "MLMVS")) {
    out[[est]] <- list(
      full = fit_sem(rd_full, mediation_demo, estimator = est),
      restricted = fit_sem(rd_restricted, mediation_demo, estimator = est),
      restricted2 = fit_sem(rd_restricted2, mediation_demo, estimator = est),
      paths = fit_sem(rd_paths, mediation_demo, estimator = est)
    )
  }
  out
})

# The estimator of a fit; an ML fit stores none.
rd_est <- function(m) if (is.null(m@diagnostics$estimator)) "ML" else m@diagnostics$estimator

# The robust-difference warnings a call raises, and the value it returns. Other warnings pass through.
rd_catch <- function(expr) {
  seen <- list()
  value <- withCallingHandlers(expr, warning = function(w) {
    if (inherits(w, rd_class)) {
      seen[[length(seen) + 1L]] <<- w
      invokeRestart("muffleWarning")
    }
  })
  list(value = value, warnings = seen)
}

rd_anova <- function(est) {
  f <- rd_fits[[est]]
  rd_catch(anova(f$restricted, f$full))
}

rd_mbco <- function(est) rd_catch(mbco_sem(rd_fits[[est]]$paths, a = "a", b = "b"))

test_that("anova() warns once, with the class and a message naming the estimator, for MLR, MLM, MLMV and MLMVS", {
  for (est in c("MLR", "MLM", "MLMV", "MLMVS")) {
    res <- rd_anova(est)
    expect_length(res$warnings, 1L)
    w <- res$warnings[[1L]]
    expect_s3_class(w, "warning")
    expect_match(conditionMessage(w), paste0("estimator = \"", est, "\""), fixed = TRUE, info = est)
    expect_match(conditionMessage(w), "anova()", fixed = TRUE, info = est)
    expect_match(conditionMessage(w), "unscaled", fixed = TRUE, info = est)
    expect_match(conditionMessage(w), "lavTestLRT()", fixed = TRUE, info = est)
    expect_match(conditionMessage(w), "medfit reports the unscaled difference", fixed = TRUE, info = est)
  }
})

test_that("mbco_sem() warns once, with the class and a message naming the estimator, for MLR, MLM, MLMV, MLMVS", {
  for (est in c("MLR", "MLM", "MLMV", "MLMVS")) {
    res <- rd_mbco(est)
    expect_length(res$warnings, 1L)
    w <- res$warnings[[1L]]
    expect_match(conditionMessage(w), paste0("estimator = \"", est, "\""), fixed = TRUE, info = est)
    expect_match(conditionMessage(w), "mbco_sem()", fixed = TRUE, info = est)
    expect_match(conditionMessage(w), "unscaled", fixed = TRUE, info = est)
    expect_match(conditionMessage(w), "lavTestLRT()", fixed = TRUE, info = est)
  }
})

test_that("the message recommends nothing and shows no option name or internal value", {
  msg <- conditionMessage(rd_anova("MLM")$warnings[[1L]])
  expect_false(grepl("se_type|information =|use |instead|try ", msg, ignore.case = TRUE))
  expect_false(grepl("[0-9]+\\.[0-9]+", msg))
})

test_that("ML and MLF do not warn: the plain test is their test", {
  for (est in c("ML", "MLF")) {
    expect_length(rd_anova(est)$warnings, 0L)
    expect_length(rd_mbco(est)$warnings, 0L)
  }
})

test_that("the warning is raised once per call, however many fits or refits the call makes", {
  f <- rd_fits$MLM
  three <- rd_catch(anova(f$restricted2, f$restricted, f$full))
  expect_length(three$warnings, 1L)
  expect_identical(nrow(three$value), 3L)
  # mbco_sem() refits the null model, per branch and per start; still one warning
  expect_length(rd_mbco("MLR")$warnings, 1L)
  # a repeated call warns again: once per call, not once per session
  expect_length(rd_anova("MLM")$warnings, 1L)
  expect_length(rd_anova("MLM")$warnings, 1L)
})

test_that("a comparison of an ML fit with a robust fit warns once and names the robust estimator only", {
  mixed <- rd_catch(anova(rd_fits$ML$restricted, rd_fits$MLMV$full))
  expect_length(mixed$warnings, 1L)
  msg <- conditionMessage(mixed$warnings[[1L]])
  expect_match(msg, "\"MLMV\"", fixed = TRUE)
  expect_false(grepl("\"ML\"", msg, fixed = TRUE))
  two <- rd_catch(anova(rd_fits$MLR$restricted, rd_fits$MLM$full))
  expect_length(two$warnings, 1L)
  expect_match(conditionMessage(two$warnings[[1L]]), "\"MLR\"", fixed = TRUE)
  expect_match(conditionMessage(two$warnings[[1L]]), "\"MLM\"", fixed = TRUE)
})

test_that("the warning does not fire where a refusal comes first", {
  f <- rd_fits$MLR
  # same degrees of freedom: anova() refuses, and a refused call returns nothing to caveat
  res <- rd_catch(tryCatch(anova(f$full, f$full), error = identity))
  expect_s3_class(res$value, "error")
  expect_length(res$warnings, 0L)
  res <- rd_catch(tryCatch(mbco_sem(f$paths, a = "a", b = "nope"), error = identity))
  expect_s3_class(res$value, "error")
  expect_length(res$warnings, 0L)
})

test_that("the internal caller compare_lr() does not raise it, and its reference is unchanged", {
  for (est in c("MLR", "MLM", "MLMV", "MLMVS")) {
    res <- rd_catch(medfit:::.lr_reference(rd_fits[[est]]$paths, c("a", "b")))
    expect_length(res$warnings, 0L)
    ref <- medfit:::.lr_reference(rd_fits$ML$paths, c("a", "b"))
    expect_equal(res$value$lr, ref$lr, tolerance = 1e-12)
  }
  skip_if_not_installed("lavaan")
  res <- rd_catch(suppressWarnings(compare_lr(rd_fits$MLM$paths, c("a", "b"))))
  expect_length(res$warnings, 0L)
})

test_that("the returned numbers are the ML ones, with and without the warning", {
  num <- function(a) unname(as.matrix(as.data.frame(a)))
  ref <- anova(rd_fits$ML$restricted, rd_fits$ML$full)
  ref_mbco <- mbco_sem(rd_fits$ML$paths, a = "a", b = "b")
  for (est in c("MLR", "MLM", "MLMV", "MLMVS", "MLF")) {
    f <- rd_fits[[est]]
    quiet <- suppressWarnings(anova(f$restricted, f$full), classes = rd_class)
    expect_equal(num(quiet), num(ref), tolerance = 1e-12, info = est)
    expect_identical(unname(attr(quiet, "p_valid")), unname(attr(ref, "p_valid")), info = est)
    expect_identical(class(quiet), class(ref))
    loud <- rd_anova(est)$value
    expect_identical(num(loud), num(quiet), info = est)
    mb <- suppressWarnings(mbco_sem(f$paths, a = "a", b = "b"), classes = rd_class)
    expect_equal(unlist(mb[c("statistic", "p.value")]), unlist(ref_mbco[c("statistic", "p.value")]),
                 tolerance = 1e-8, info = est)
    expect_identical(mb$unresolved, ref_mbco$unresolved, info = est)
    expect_identical(unlist(rd_mbco(est)$value[c("statistic", "p.value")]), unlist(mb[c("statistic", "p.value")]),
                     info = est)
  }
})

test_that("the warning is suppressible by class, as the other medfit warnings are", {
  f <- rd_fits$MLR
  expect_no_warning(suppressWarnings(anova(f$restricted, f$full), classes = rd_class))
  expect_no_warning(suppressWarnings(mbco_sem(f$paths, a = "a", b = "b"), classes = rd_class))
  expect_no_warning(suppressWarnings(anova(f$restricted, f$full)))
  muffled <- withCallingHandlers(
    anova(f$restricted, f$full),
    warning = function(w) if (inherits(w, rd_class)) invokeRestart("muffleWarning")
  )
  expect_s3_class(muffled, "anova")
  expect_warning(anova(f$restricted, f$full), class = rd_class)
  expect_warning(mbco_sem(f$paths, a = "a", b = "b"), class = rd_class)
})

# ---- planted defects: each must make the behavioral checks above fail ----
# The checks as one logical per property; TRUE for the real code. `medfit:::.sem_robust_difference_estimators()` is the
# one place that decides which estimators are caveated, so a defect there reaches both anova() and mbco_sem().
rd_properties <- function() {
  n_warn <- function(fn, est) length(fn(est)$warnings)
  c(
    anova_robust = all(vapply(c("MLR", "MLM", "MLMV", "MLMVS"), function(e) n_warn(rd_anova, e) == 1L, NA)),
    mbco_robust = all(vapply(c("MLR", "MLM", "MLMV", "MLMVS"), function(e) n_warn(rd_mbco, e) == 1L, NA)),
    ml_silent = n_warn(rd_anova, "ML") == 0L && n_warn(rd_mbco, "ML") == 0L,
    mlf_silent = n_warn(rd_anova, "MLF") == 0L && n_warn(rd_mbco, "MLF") == 0L
  )
}

test_that("planted defect: the real behavior satisfies every property", {
  expect_true(all(rd_properties()))
})

test_that("planted defect: the warning removed is caught", {
  testthat::local_mocked_bindings(.sem_robust_difference_estimators = function(models) character(), .package = "medfit")
  p <- rd_properties()
  expect_false(p[["anova_robust"]])
  expect_false(p[["mbco_robust"]])
})

test_that("planted defect: the condition on the estimator inverted is caught", {
  testthat::local_mocked_bindings(
    .sem_robust_difference_estimators = function(models) {
      est <- vapply(models, rd_est, character(1))
      unique(est[!(est %in% c("MLR", "MLM", "MLMV", "MLMVS"))])
    },
    .package = "medfit"
  )
  p <- rd_properties()
  expect_false(p[["anova_robust"]])
  expect_false(p[["ml_silent"]])
})

test_that("planted defect: a warning for ML or MLF is caught", {
  testthat::local_mocked_bindings(
    .sem_robust_difference_estimators = function(models) {
      est <- vapply(models, rd_est, character(1))
      unique(est[est %in% c("ML", "MLF", "MLR", "MLM", "MLMV", "MLMVS")])
    },
    .package = "medfit"
  )
  p <- rd_properties()
  expect_false(p[["ml_silent"]])
  expect_false(p[["mlf_silent"]])
})
