# Independent QA for the classed warning `medfit_warning_robust_difference` (plan D9). Properties the implementer's file
# does not state: a refusal is never preceded by the warning, the order in which the warning meets other warnings, a
# refit path that raises it once, an unresolved MBCO result that raises none, the internal-caller exemption that muffles
# this class only, warnings-as-errors, and a message with no wrong advice. Each property was also run against a mutated
# copy of the source (the planted defects are listed in _agents_workspace/D9/qa.md); the checks here are the ones that
# fail on those mutants.

skip_unless_local() # local tier: about 10 s

rq_class <- "medfit_warning_robust_difference"
rq_robust <- c("MLR", "MLM", "MLMV", "MLMVS")
rq_models <- list(
  full = "mediator1 ~ treatment\noutcome ~ mediator1 + treatment",
  rest = "mediator1 ~ treatment\noutcome ~ mediator1",
  rest0 = "mediator1 ~ treatment\noutcome ~ 0*mediator1",
  paths = "mediator1 ~ a*treatment\noutcome ~ b*mediator1 + treatment",
  paths_lr = "mediator1 ~ a*treatment\noutcome ~ b*mediator1 + cp*treatment"
)
rq_fits <- local({
  out <- list()
  for (est in c("ML", "MLR", "MLF", "MLM", "MLMV", "MLMVS")) {
    out[[est]] <- lapply(rq_models, function(m) {
      if (identical(m, rq_models$paths_lr)) {
        fit_sem(m, mediation_demo, estimator = est, fixed_x = FALSE, meanstructure = NULL)
      } else {
        fit_sem(m, mediation_demo, estimator = est)
      }
    })
  }
  out
})

# What a call signals, in order: "new" (this class), "other" (any other warning), "error".
rq_trace <- function(expr) {
  trace <- character()
  other <- list()
  value <- tryCatch(
    withCallingHandlers(
      expr,
      warning = function(w) {
        trace <<- c(trace, if (inherits(w, rq_class)) "new" else "other")
        if (!inherits(w, rq_class)) other[[length(other) + 1L]] <<- w
        invokeRestart("muffleWarning")
      },
      message = function(m) invokeRestart("muffleMessage")
    ),
    error = function(e) {
      trace <<- c(trace, "error")
      e
    }
  )
  list(value = value, trace = trace, n_new = sum(trace == "new"), other = other)
}

test_that("the tables and statistics of robust fits are bit-identical to the ML ones (the warning adds no number)", {
  # row names come from the argument expressions, so the same local names are used on both sides
  nested <- function(f) {
    rest <- f$rest
    full <- f$full
    anova(rest, full)
  }
  ref_a <- nested(rq_fits$ML)
  ref_m <- mbco_sem(rq_fits$ML$paths, "a", "b")
  for (est in c("MLR", "MLF", "MLM", "MLMV", "MLMVS")) {
    f <- rq_fits[[est]]
    a <- suppressWarnings(nested(f), classes = rq_class)
    expect_identical(unclass(a), unclass(ref_a), info = est)
    expect_identical(attr(a, "p_valid"), attr(ref_a, "p_valid"), info = est)
    expect_identical(utils::capture.output(print(a)), utils::capture.output(print(ref_a)), info = est)
    m <- suppressWarnings(mbco_sem(f$paths, "a", "b"), classes = rq_class)
    expect_identical(m$statistic, ref_m$statistic, info = est)
    expect_identical(m$p.value, ref_m$p.value, info = est)
    expect_identical(m$tests[c("constraint", "f", "diff_ll", "converged")],
                     ref_m$tests[c("constraint", "f", "diff_ll", "converged")], info = est)
  }
})

test_that("a refused call is never preceded by the warning, for every robust estimator", {
  for (est in rq_robust) {
    f <- rq_fits[[est]]
    calls <- list(
      anova_one_fit = function() anova(f$full),
      anova_same_df = function() anova(f$full, f$full),
      anova_not_a_fit = function() anova(f$full, 1),
      mbco_bad_path = function() mbco_sem(f$paths, "a", "zz"),
      mbco_no_paths = function() mbco_sem(f$paths),
      mbco_not_a_fit = function() mbco_sem(1, "a", "b")
    )
    for (nm in names(calls)) {
      tr <- rq_trace(calls[[nm]]())
      expect_identical(tr$trace, "error", info = paste(est, nm))
    }
  }
})

test_that("each call raises the warning exactly once, however many fits, nulls or refits it makes", {
  for (est in rq_robust) {
    f <- rq_fits[[est]]
    expect_identical(rq_trace(anova(f$rest, f$full))$n_new, 1L, info = est)
    expect_identical(rq_trace(anova(f$rest0, f$rest, f$full))$n_new, 1L, info = est)
    # two null refits (a = 0 and b = 0), several starts: still one
    expect_identical(rq_trace(mbco_sem(f$paths, "a", "b", n_starts = 3))$n_new, 1L, info = est)
  }
  mixed <- rq_trace(anova(rq_fits$MLR$rest0, rq_fits$ML$rest, rq_fits$MLMV$full))
  expect_identical(mixed$n_new, 1L)
})

test_that("a mixed comparison names the robust estimators present and no other", {
  text <- function(a, b) {
    w <- NULL
    withCallingHandlers(anova(a, b), warning = function(c) {
      if (inherits(c, rq_class)) w <<- conditionMessage(c)
      invokeRestart("muffleWarning")
    })
    w
  }
  expect_match(text(rq_fits$ML$rest, rq_fits$MLMV$full), "\"MLMV\"", fixed = TRUE)
  expect_false(grepl("\"MLM\"|\"MLR\"|\"ML\"|\"MLF\"", text(rq_fits$ML$rest, rq_fits$MLMV$full)))
  expect_false(grepl("\"MLF\"", text(rq_fits$MLF$rest, rq_fits$MLM$full), fixed = TRUE))
  both <- text(rq_fits$MLR$rest, rq_fits$MLM$full)
  expect_true(grepl("\"MLR\"", both, fixed = TRUE) && grepl("\"MLM\"", both, fixed = TRUE))
  expect_false(grepl("\"MLMV\"", both, fixed = TRUE))
})

test_that("an unresolved MBCO result raises no warning, a resolved robust one raises it", {
  f <- rq_fits$MLM$paths
  real <- medfit:::.sem_fit_syntax
  res <- testthat::with_mocked_bindings(
    rq_trace(mbco_sem(f, "a", "b", n_starts = 1L)),
    .sem_fit_syntax = function(model, ...) {
      if (!is.null(model) && grepl("== 0", model, fixed = TRUE)) stop(medfit:::.sem_no_convergence("injected"))
      real(model, ...)
    },
    .package = "medfit"
  )
  expect_true(res$value$unresolved)
  expect_identical(res$n_new, 0L)
  expect_identical(rq_trace(mbco_sem(f, "a", "b", n_starts = 1L))$n_new, 1L)
})

test_that("the compare_lr() exemption muffles this class only: another warning from the same call still surfaces", {
  real <- medfit:::mbco_sem
  planted <- function(...) {
    warning("planted other warning", call. = FALSE)
    rlang::warn("planted classed warning", class = "rq_other_class")
    real(...)
  }
  for (est in rq_robust) {
    res <- testthat::with_mocked_bindings(
      rq_trace(medfit:::.lr_reference(rq_fits[[est]]$paths_lr, c("a", "b"))),
      mbco_sem = planted, .package = "medfit"
    )
    expect_identical(res$n_new, 0L, info = est)
    expect_identical(vapply(res$other, conditionMessage, ""), c("planted other warning", "planted classed warning"),
                     info = est)
  }
  # the user-facing call right after it is not exempt: the handler does not leak out of .lr_reference()
  expect_identical(rq_trace({
    medfit:::.lr_reference(rq_fits$MLM$paths_lr, c("a", "b"))
    mbco_sem(rq_fits$MLM$paths_lr, "a", "b")
  })$n_new, 1L)
})

test_that("public entry points that use mbco_sem() internally raise nothing of this class", {
  skip_if_not_installed("lavaan")
  for (est in rq_robust) {
    tr <- rq_trace(compare_lr(rq_fits[[est]]$paths_lr, c("a", "b"), engine = "lavaan"))
    expect_s3_class(tr$value, "medfit_lr_comparison")
    expect_identical(tr$n_new, 0L, info = est)
    expect_identical(tr$value$verdict, "agree", info = est)
  }
})

test_that("options(warn = 2) turns the warning into an error only for the user-facing call", {
  withr::local_options(warn = 2)
  f <- rq_fits$MLM
  expect_error(anova(f$rest, f$full), "converted from warning")
  expect_error(mbco_sem(f$paths, "a", "b"), "converted from warning")
  expect_s3_class(anova(rq_fits$ML$rest, rq_fits$ML$full), "anova")
  expect_s3_class(anova(rq_fits$MLF$rest, rq_fits$MLF$full), "anova")
  expect_s3_class(mbco_sem(rq_fits$MLF$paths, "a", "b"), "mbco_sem")
  skip_if_not_installed("lavaan")
  expect_s3_class(compare_lr(f$paths_lr, c("a", "b")), "medfit_lr_comparison")
})

test_that("the class is caught by tryCatch and muffled by class, and suppressWarnings() without a class still works", {
  f <- rq_fits$MLR
  cnd <- tryCatch(anova(f$rest, f$full), medfit_warning_robust_difference = function(w) w)
  expect_s3_class(cnd, c(rq_class, "rlang_warning", "warning"))
  expect_no_warning(suppressWarnings(mbco_sem(f$paths, "a", "b"), classes = rq_class))
  expect_no_warning(suppressWarnings(mbco_sem(f$paths, "a", "b")))
})

test_that("the message is accurate, names the function and the estimator, and gives no advice or internal value", {
  skip_if_not_installed("lavaan")
  expect_true(is.function(lavaan::lavTestLRT)) # the one function the message names besides medfit's own
  grab <- function(expr) {
    w <- NULL
    withCallingHandlers(expr, warning = function(c) {
      if (inherits(c, rq_class)) w <<- conditionMessage(c)
      invokeRestart("muffleWarning")
    })
    w
  }
  for (est in rq_robust) {
    f <- rq_fits[[est]]
    for (what in c("anova()", "mbco_sem()")) {
      msg <- if (what == "anova()") grab(anova(f$rest, f$full)) else grab(mbco_sem(f$paths, "a", "b"))
      info <- paste(est, what)
      expect_match(msg, paste0("estimator = \"", est, "\""), fixed = TRUE, info = info)
      expect_match(msg, paste0("tested by ", what), fixed = TRUE, info = info)
      other <- setdiff(c("anova()", "mbco_sem()"), what)
      expect_false(grepl(other, msg, fixed = TRUE), info = info)
      expect_match(msg, "\\.$", info = info)
      expect_false(grepl("[0-9]", msg), info = info) # no value, count or version
      expect_false(grepl("@|\\.sem_|medfit:::|internal", msg), info = info)
      expect_false(grepl("\\b(instead|should|try|use|set|option|se_type|information|bootstrap)\\b", msg,
                         ignore.case = TRUE), info = info)
      expect_false(grepl("colour|behaviour|normalis|scalar|analys[ei]", msg), info = info) # British forms
    }
  }
})

test_that("the warning is the only signal of a clean call: ML raises nothing, a robust fit raises this class alone", {
  d <- mediation_demo
  tr <- function(est) {
    f0 <- fit_sem("mediator1 ~ treatment\noutcome ~ mediator1", d, estimator = est)
    f1 <- fit_sem("mediator1 ~ treatment\noutcome ~ mediator1 + treatment", d, estimator = est)
    rq_trace(anova(f0, f1))
  }
  for (est in rq_robust) {
    expect_identical(tr(est)$trace, "new", info = est)
  }
  expect_identical(tr("ML")$trace, character())
  expect_identical(tr("MLF")$trace, character())
})
