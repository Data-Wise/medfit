# D1 oracle QA additions (independent of the implementer's helpers on the oracle side; local-only).
# Two gaps found by planting defects in the nuisance augmentation (QA report _agents_workspace/D1/qa.md):
#  1. The "equality constraint" configuration of the acceptance matrix ties a path by a shared LABEL (`a*x` twice),
#     which the engine merges into one parameter: no constraint row exists, so dropping the constraint projection
#     from the augmented model-based covariance (`.sem_nuisance_vcov()`: `aug$cons` replaced by NULL) survived every
#     test. A real `==` row is a constraint row. Here a linear `a == b` constraint is compared with lavaan's recast
#     model, and the dropped projection must move the scaling factor far past the tolerance.
#  2. MLM, MLMV and MLMVS refuse a latent or nonrecursive partial subset before any fit (a classed error at the
#     syntax stage); the post-fit certificate raises the same class, so nothing pinned the "before any fit" claim. The
#     optimizer is replaced by a function that fails if reached.
skip_unless_local()
skip_if_not_installed("lavaan")

# lavaan's recast model, written here: each free exogenous variable regressed on the fixed ones, the free ones'
# residual covariances free, `fixed.x = TRUE`; the scaling factor, scaled statistic, shift and scaled df.
qa_recast <- function(syntax, data, fixed, free, estimator) {
  reg <- vapply(free, function(z) paste0(z, " ~ ", paste(fixed, collapse = " + ")), "")
  res <- if (length(free) > 1L) utils::combn(free, 2L, function(p) paste0(p[1L], " ~~ ", p[2L]))
  fit <- suppressWarnings(lavaan::sem(paste(c(syntax, reg, res), collapse = "\n"), data, estimator = estimator,
                                      fixed.x = TRUE, meanstructure = TRUE))
  fm <- lavaan::fitMeasures(fit, c("chisq.scaled", "chisq.scaling.factor", "df"))
  list(factor = fm[["chisq.scaling.factor"]], scaled = fm[["chisq.scaled"]], df = fm[["df"]],
       shift = if (estimator == "MLMV") lavaan::lavInspect(fit, "test")[[2L]]$shift.parameter,
       df_scaled = if (estimator == "MLMVS") unname(lavaan::fitMeasures(fit, "df.scaled")))
}
# the largest gap between one engine fit and the recast over factor, relative scaled statistic, shift and scaled df
qa_gap <- function(syntax, data, fixed, free, estimator) {
  g <- generics::glance(suppressWarnings(fit_sem(syntax, data, estimator = estimator, fixed_x = fixed)))
  r <- qa_recast(syntax, data, fixed, free, estimator)
  max(abs(g$scaling_factor - r$factor), abs(g$chisq_scaled - r$scaled) / max(1, r$scaled),
      if (estimator == "MLMV") abs(g$shift_parameter - r$shift),
      if (estimator == "MLMVS") abs(g$df_scaled - r$df_scaled))
}

qa_syntax_eq <- "m ~ a*x + b*cv + w\ny ~ m + x + c2\na == b"

test_that("a linear == constraint is a real constraint row, unlike a shared label", {
  d <- nz_data(301)
  tied <- fit_sem("m ~ a*x + a*cv + w\ny ~ m + x + c2", d, fixed_x = c("x", "w"))
  eq <- fit_sem(qa_syntax_eq, d, fixed_x = c("x", "w"))
  expect_identical(nrow(tied@internals$constraints), 0L)
  expect_identical(nrow(eq@internals$constraints), 1L)
})

test_that("with a linear a == b constraint the partial-subset scaled statistic equals lavaan's recast model", {
  for (seed in 301:304) {
    d <- nz_data(seed)
    for (est in c("MLR", "MLM", "MLMV", "MLMVS")) {
      for (fixed in list(c("x", "w"), "x")) {
        free <- setdiff(c("x", "w", "cv", "c2"), fixed)
        expect_lt(qa_gap(qa_syntax_eq, d, fixed, free, est), 5e-5,
                  label = sprintf("seed %d, %s, fixed %s", seed, est, paste(fixed, collapse = "+")))
      }
    }
  }
})

test_that("planted defect: no constraint projection in the augmented covariance fails the == constraint oracle", {
  d <- nz_data(301)
  fn <- sem_mutate(medfit:::.sem_nuisance_vcov, "aug$cons, rep(-Inf, q)", "NULL, rep(-Inf, q)")
  testthat::local_mocked_bindings(.package = "medfit", .sem_nuisance_vcov = fn)
  for (est in c("MLR", "MLM", "MLMV", "MLMVS")) {
    gap <- tryCatch(qa_gap(qa_syntax_eq, d, c("x", "w"), c("cv", "c2"), est), error = function(e) Inf)
    expect_gt(gap, 1e-2, label = paste("gap with the projection dropped,", est))
  }
})

# a latent and a nonrecursive model on the same data
qa_refusal_models <- function() {
  set.seed(11)
  d <- nz_data(305, n = 300L)
  d$u1 <- d$m + stats::rnorm(nrow(d))
  d$u2 <- 0.8 * d$m + stats::rnorm(nrow(d))
  d$u3 <- 0.7 * d$m + stats::rnorm(nrow(d))
  list(
    data = d,
    models = list(
      latent = list(syntax = "L =~ u1 + u2 + u3\nL ~ x + cv\ny ~ L + w + c2", fixed = "x"),
      nonrecursive = list(syntax = "m ~ y + x + cv\ny ~ m + w + c2", fixed = "x")
    )
  )
}

test_that("a latent or nonrecursive partial subset is refused by MLM, MLMV and MLMVS before the optimizer runs", {
  q <- qa_refusal_models()
  testthat::local_mocked_bindings(.package = "medfit", .sem_optimize = function(...) stop("the optimizer was reached"))
  for (mn in names(q$models)) {
    for (est in c("MLM", "MLMV", "MLMVS")) {
      expect_error(
        fit_sem(q$models[[mn]]$syntax, q$data, estimator = est, fixed_x = q$models[[mn]]$fixed),
        class = paste0("medfit_error_", tolower(est), "_fixed_x"), info = paste(mn, est)
      )
    }
  }
})

test_that("planted defect: a check that lets a nonrecursive model through is caught by the before-the-optimizer test", {
  q <- qa_refusal_models()
  fn <- sem_mutate(medfit:::.sem_mlm_check_fixed_x,
                   "recursive_observed <- !any(tab$op == \"=~\") && .sem_acyclic(paths$rhs, paths$lhs)",
                   "recursive_observed <- TRUE")
  testthat::local_mocked_bindings(.package = "medfit", .sem_mlm_check_fixed_x = fn,
                                  .sem_optimize = function(...) stop("the optimizer was reached"))
  got <- tryCatch(fit_sem(q$models$nonrecursive$syntax, q$data, estimator = "MLM", fixed_x = "x"),
                  error = function(e) class(e))
  expect_false("medfit_error_mlm_fixed_x" %in% got)
  expect_true("simpleError" %in% got)
})

# QA loop 3 (HEAD 406ef879) ------------------------------------------------------------------------------------------

test_that("a fixed nonzero path is refused before the optimizer by MLM, MLMV and MLMVS; the planted check is caught", {
  d <- nz_data(307)
  syntax <- "m ~ 0.3*y + x + cv\ny ~ m + w + c2"
  testthat::local_mocked_bindings(.package = "medfit", .sem_optimize = function(...) stop("the optimizer was reached"))
  for (est in c("MLM", "MLMV", "MLMVS")) {
    expect_error(fit_sem(syntax, d, estimator = est, fixed_x = "x"),
                 class = paste0("medfit_error_", tolower(est), "_fixed_x"), info = est)
  }
  # the pre-fit check treats every fixed path as no edge: the model reaches the optimizer instead of being refused
  fn <- sem_mutate(medfit:::.sem_mlm_check_fixed_x, "& !zero_path,", "& !(zero_path | !is.na(tab$fixed)),")
  testthat::local_mocked_bindings(.package = "medfit", .sem_mlm_check_fixed_x = fn)
  got <- tryCatch(fit_sem(syntax, d, estimator = "MLM", fixed_x = "x"), error = function(e) class(e))
  expect_false("medfit_error_mlm_fixed_x" %in% got)
})

test_that("evidence: a refused fixed or tied mean gives the engine's number, equal to lavaan's exact recast", {
  # The shipped code refuses these fits (`.sem_nuisance_restricted_mean()`). This test bypasses the refusal to show what
  # it would return: the augmented trace equals lavaan's recast model with the SAME restriction written exactly
  # (`i + g * xbar == c`, a nonlinear equality on the conditional intercept and the slope, xbar the fixed sample mean
  # of the fixed variable), to 1e-5 for the four estimators. The naive recast with the conditional intercept fixed
  # (`z ~ 0*1`) is a different model, which is the comparison the refusal rests on.
  d <- nz_data(308)
  d$x <- d$x + 2
  xb <- format(mean(d$x), digits = 15)
  body <- "m ~ x + cv + w\ny ~ m + x + c2"
  testthat::local_mocked_bindings(.package = "medfit",
                                  .sem_nuisance_restricted_mean = function(fit, pairs) character(0))
  free <- c("cv", "w", "c2")
  recast <- function(restriction) {
    reg <- vapply(free, function(z) if (z == "cv") "cv ~ i*1 + g*x" else paste0(z, " ~ x"), "")
    paste(c(body, reg, utils::combn(free, 2L, function(p) paste0(p[1L], " ~~ ", p[2L])), restriction), collapse = "\n")
  }
  for (est in c("MLR", "MLM", "MLMV", "MLMVS")) {
    for (case in list(list("cv ~ 0*1", paste0("i + g*", xb, " == 0")),
                      list("cv ~ a*1\na == 0.3", paste0("i + g*", xb, " == 0.3")))) {
      engine <- suppressWarnings(fit_sem(paste(body, case[[1L]], sep = "\n"), d, estimator = est, fixed_x = "x"))
      g <- generics::glance(engine)
      ex <- suppressWarnings(lavaan::sem(recast(case[[2L]]), d, estimator = est, fixed.x = TRUE, meanstructure = TRUE))
      expect_lt(abs(g$scaling_factor - lavaan::fitMeasures(ex, "chisq.scaling.factor")), 1e-5,
                label = paste(est, case[[1L]]))
      expect_lt(abs(g$chisq - lavaan::fitMeasures(ex, "chisq")), 1e-6, label = paste("chisq", est, case[[1L]]))
    }
  }
})
