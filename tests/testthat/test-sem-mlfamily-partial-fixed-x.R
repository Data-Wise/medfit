# D1: the scaled statistic of MLR, MLM, MLMV and MLMVS with a partial `fixed_x` subset (R/sem-fixedx-nuisance.R).
# Released MLR (0.21.0 onward) gave the right estimates, standard errors and plain chi-square but a wrong scaling factor
# (1.911901 where lavaan's recast model gives 0.9559946, seed 1 of nz_data()-style data): the covariances of a fixed and
# a free exogenous variable are estimated nuisance quantities, and the traces did not account for it. The fix adds one
# parameter per such covariance. Oracles (helper-nuisance-oracle.R): the lavaan recast model (z ~ x for each free
# variable z, fixed.x = TRUE), and a hand derivation that shares no code with the engine. The heavier matrix (20 seeds,
# several subsets, means, a linear equality constraint) is test-sem-partial-fixed-x-oracle.R (local-only).

nzp_estimators <- c("MLR", "MLM", "MLMV", "MLMVS")
nzp_eq <- list(m = c("x", "cv", "w"), y = c("m", "x", "c2"))
nzp_syntax <- "m ~ x + cv + w\ny ~ m + x + c2"

# the engine's scaled quantities in lavaan's convention: factor, shift (MLMV), scaled df (MLMVS)
nzp_engine <- function(est, data, fixed, syntax = nzp_syntax, ...) {
  fit <- fit_sem(syntax, data, estimator = est, fixed_x = fixed, ...)
  g <- generics::glance(fit)
  list(fit = fit, df = g$df, factor = g$scaling_factor, scaled = g$chisq_scaled,
       shift = if (est == "MLMV") g$shift_parameter, df_scaled = if (est == "MLMVS") g$df_scaled)
}

test_that("the scaled statistic with a partial fixed_x subset equals lavaan's recast model (four estimators)", {
  skip_if_not_installed("lavaan")
  for (seed in 1:2) {
    d <- nz_data(seed)
    for (est in nzp_estimators) {
      e <- nzp_engine(est, d, c("x", "w"))
      r <- nz_recast(nzp_syntax, d, c("x", "w"), c("cv", "c2"), est)
      info <- paste(est, "seed", seed)
      expect_equal(e$df, r$df, info = info)
      expect_equal(e$factor, r$factor, tolerance = 1e-5, info = info)
      expect_equal(e$scaled, r$scaled, tolerance = 1e-5, info = info)
      if (est == "MLMV") expect_equal(e$shift, r$shift, tolerance = 1e-5, info = info)
      if (est == "MLMVS") expect_equal(e$df_scaled, r$df_scaled, tolerance = 1e-5, info = info)
    }
  }
})

test_that("the scaled statistic with a partial fixed_x subset equals an independent hand derivation", {
  for (seed in 1:2) {
    d <- nz_data(seed)
    md <- nz_model(nzp_eq, free = c("cv", "c2"), fixed = c("x", "w"), data = d)
    h <- nz_hand(md, nz_ols(md))
    naive <- nz_hand(md, nz_ols(md), augment = FALSE)
    # MLR: tolerance 1e-4 because the hand derivation takes the information and scores by central differences
    expect_equal(nzp_engine("MLR", d, c("x", "w"))$factor, h$mlr, tolerance = 1e-4, info = as.character(seed))
    expect_equal(nzp_engine("MLM", d, c("x", "w"))$factor, h$mlm, tolerance = 1e-6, info = as.character(seed))
    mv <- nzp_engine("MLMV", d, c("x", "w"))
    expect_equal(mv$factor, h$mlmv_scale, tolerance = 1e-6, info = as.character(seed))
    expect_equal(mv$shift, h$mlmv_shift, tolerance = 1e-6, info = as.character(seed))
    mvs <- nzp_engine("MLMVS", d, c("x", "w"))
    expect_equal(mvs$factor, h$mlmvs_factor, tolerance = 1e-6, info = as.character(seed))
    expect_equal(mvs$df_scaled, h$mlmvs_df, tolerance = 1e-6, info = as.character(seed))
    # positive control: the hand trace without the nuisance columns is the defect, and it is far from the answer
    expect_gt(abs(naive$mlm - h$mlm), 0.5)
  }
})

test_that("the hand derivation covers a mean-free model and a linear equality constraint", {
  d <- nz_data(3)
  md <- nz_model(nzp_eq, free = c("cv", "c2"), fixed = c("x", "w"), data = d, mean = FALSE)
  h <- nz_hand(md, nz_ols(md))
  for (est in c("MLM", "MLMV")) {
    e <- nzp_engine(est, d, c("x", "w"), meanstructure = FALSE)
    expect_equal(e$factor, if (est == "MLM") h$mlm else h$mlmv_scale, tolerance = 1e-6, info = est)
  }
  expect_equal(nzp_engine("MLR", d, c("x", "w"), meanstructure = FALSE)$factor, h$mlr, tolerance = 1e-4)
  # `a*x` in both equations: the same slope of x on m and on y
  syn <- "m ~ a*x + cv + w\ny ~ m + a*x + c2"
  fit <- fit_sem(syn, d, estimator = "MLM", fixed_x = c("x", "w"))
  md1 <- nz_model(nzp_eq, free = c("cv", "c2"), fixed = c("x", "w"), data = d)
  th <- nz_ols(md1)
  common <- setdiff(names(th), c("m~x", "y~x"))
  th[common] <- fit@theta[common]
  th[c("m~x", "y~x")] <- fit@theta[["a"]]
  hc <- nz_hand(md1, th, ties = list(c("m~x", "y~x")))
  expect_equal(generics::glance(fit)$scaling_factor, hc$mlm, tolerance = 1e-5)
})

# a covariance fixed at 0 is a restriction, not a nuisance quantity: a variable of E that carries a statement is left
# out of the engine's pairing, so its covariance with F is omitted (0). lavaan's plain model (fixed.x = TRUE, the same
# syntax) is the oracle there, and the unset default (the lenient subset) produces these partial subsets.
test_that("a partial subset whose covariances are fixed at 0 equals lavaan's own model, for all four estimators", {
  skip_if_not_installed("lavaan")
  set.seed(1)
  n <- 200
  d <- data.frame(x = stats::rexp(n) - 1, w = stats::rnorm(n), z = stats::rnorm(n))
  d$m <- 0.5 * d$x + 0.3 * d$w + stats::rexp(n) - 1
  d$y <- 0.4 * d$m + stats::rexp(n) - 1
  models <- c("m ~ x + w + z\ny ~ m\nx ~~ z", "m ~ x + w\ny ~ m\nx ~~ 1*x")
  for (m in models) {
    for (est in nzp_estimators) {
      fit <- suppressMessages(fit_sem(m, d, estimator = est))
      expect_null(medfit:::.sem_nuisance_pairs(fit@internals$partable, fit@internals$fixed_x))
      lv <- suppressWarnings(lavaan::sem(m, d, estimator = est, fixed.x = TRUE, meanstructure = TRUE))
      fm <- lavaan::fitMeasures(lv, c("df", "chisq.scaled", "chisq.scaling.factor"))
      g <- generics::glance(fit)
      info <- paste(gsub("\n", ";", m), est)
      expect_equal(g$df, fm[["df"]], info = info)
      expect_equal(g$scaling_factor, fm[["chisq.scaling.factor"]], tolerance = 1e-5, info = info)
      expect_equal(g$chisq_scaled, fm[["chisq.scaled"]], tolerance = 1e-5, info = info)
    }
  }
  # a `~1` statement leaves the variable paired, so its covariance with the fixed one IS a nuisance quantity, and the
  # recast model (x regressed on w) is the oracle
  m <- "m ~ x + w\ny ~ m\nx ~ 1"
  for (est in nzp_estimators) {
    fit <- suppressMessages(fit_sem(m, d, estimator = est))
    expect_false(is.null(medfit:::.sem_nuisance_pairs(fit@internals$partable, fit@internals$fixed_x)))
    r <- nz_recast("m ~ x + w\ny ~ m", d, "w", "x", est)
    expect_equal(generics::glance(fit)$scaling_factor, r$factor, tolerance = 1e-5, info = est)
  }
})

test_that("nuisance pairs are exactly the engine's added covariances between a fixed and a free variable", {
  d <- nz_data(1)
  fit <- fit_sem(nzp_syntax, d, fixed_x = c("x", "w"))
  pairs <- medfit:::.sem_nuisance_pairs(fit@internals$partable, fit@internals$fixed_x)
  key <- function(a, b) paste(pmin(a, b), pmax(a, b))
  expect_setequal(key(pairs$lhs, pairs$rhs), key(c("cv", "cv", "c2", "c2"), c("x", "w", "x", "w")))
  cov_n <- function(a, b) stats::cov(d[[a]], d[[b]]) * (nrow(d) - 1) / nrow(d)
  expect_equal(pairs$value, mapply(cov_n, pairs$lhs, pairs$rhs, USE.NAMES = FALSE), tolerance = 1e-12)
  # none for TRUE, FALSE, the full vector and a single exogenous variable
  for (fx in list(TRUE, FALSE, c("x", "w", "cv", "c2"))) {
    f <- fit_sem(nzp_syntax, d, fixed_x = fx)
    expect_null(medfit:::.sem_nuisance_pairs(f@internals$partable, f@internals$fixed_x),
                info = paste(fx, collapse = ","))
  }
})

test_that("a latent or nonrecursive partial subset: MLM-family refusal, MLR reports NA with a classed warning", {
  pd <- pfx_data()
  w <- NULL
  fit <- withCallingHandlers(fit_sem(pfx_latent, pd, estimator = "MLR", fixed_x = "x"), warning = function(cnd) {
    w <<- cnd
    rlang::cnd_muffle(cnd)
  })
  expect_s3_class(w, "medfit_warning_mlr_fixed_x")
  expect_s3_class(w, "medfit_warning_mlr")
  expect_match(conditionMessage(w), "observed-variable recursive", fixed = TRUE)
  g <- generics::glance(fit)
  expect_true(all(is.na(c(g$chisq_scaled, g$scaling_factor, g$p_value_scaled))))
  # the plain chi-square, the estimates and the standard errors are those of ML on the same model
  ml <- fit_sem(pfx_latent, pd, estimator = "ML", fixed_x = "x", se_type = "sandwich")
  expect_equal(fit@theta, ml@theta, tolerance = 1e-12)
  expect_equal(fit@vcov, ml@vcov, tolerance = 1e-12)
  expect_equal(g$chisq, generics::glance(ml)$chisq, tolerance = 1e-12)
  expect_identical(fit@diagnostics$mlr$unsupported, "fixed_x")
  # full TRUE keeps the scaled statistic on the same model
  expect_true(is.finite(generics::glance(fit_sem(pfx_latent, pd, estimator = "MLR", fixed_x = TRUE))$scaling_factor))
  # a nonrecursive model (a true feedback loop, so the fit converges): the same NA and warning for MLR, a classed error
  # before any fit for the MLM family
  pn <- pfx_nonrec_data()
  expect_warning(nr <- fit_sem(pfx_nonrec, pn, estimator = "MLR", fixed_x = "x"), class = "medfit_warning_mlr_fixed_x")
  expect_true(is.na(generics::glance(nr)$scaling_factor))
  expect_true(is.finite(generics::glance(fit_sem(pfx_nonrec, pn, estimator = "MLR", fixed_x = TRUE))$scaling_factor))
  for (est in c("MLM", "MLMV", "MLMVS")) {
    expect_error(fit_sem(pfx_nonrec, pn, estimator = est, fixed_x = "x"),
                 class = paste0("medfit_error_", tolower(est), "_fixed_x"))
  }
})

test_that("a failed stationarity certificate refuses (MLM family) or reports NA (MLR)", {
  # No syntactic shape of the engine's recursive observed-variable class moved the check in 12 tried (tied variances and
  # intercepts, fixed means, residual covariances): the gradient of the nuisance directions is 1e-16 there. The planted
  # defect moves a nuisance value off the sample covariance, as a constraint that broke the saturation would.
  d <- nz_data(1)
  real <- medfit:::.sem_nuisance_setup
  bent <- function(fit, smp) {
    aug <- real(fit, smp)
    aug$pairs$value <- aug$pairs$value + 0.3
    aug$theta[aug$q0 + seq_len(nrow(aug$pairs))] <- aug$pairs$value
    g <- medfit:::.sem_grad(aug$theta, aug$ram, smp)
    aug$grad_nu <- max(abs((g * medfit:::.sem_step_floor(aug$ram, smp))[aug$q0 + seq_len(nrow(aug$pairs))]))
    aug
  }
  testthat::local_mocked_bindings(.sem_nuisance_setup = bent)
  ml <- fit_sem(nzp_syntax, d, estimator = "ML", fixed_x = c("x", "w"))
  smp <- medfit:::.sem_sample(ml@data[, ml@internals$ram$obs], ml@internals$ram)
  expect_gt(bent(ml, smp)$grad_nu, medfit:::.sem_nuisance_grad_tol)
  for (est in c("MLM", "MLMV", "MLMVS")) {
    err <- tryCatch(fit_sem(nzp_syntax, d, estimator = est, fixed_x = c("x", "w")), error = identity)
    expect_s3_class(err, paste0("medfit_error_", tolower(est), "_fixed_x"))
    expect_match(conditionMessage(err), "sample values", fixed = TRUE)
  }
  expect_warning(fit <- fit_sem(nzp_syntax, d, estimator = "MLR", fixed_x = c("x", "w")),
                 class = "medfit_warning_mlr_fixed_x")
  expect_true(is.na(generics::glance(fit)$scaling_factor))
})

# Numeric neutrality: a fit with no nuisance covariance (fixed_x TRUE, FALSE, or a vector naming every exogenous
# variable) takes the code path it always took. The reference values were recorded at origin/dev c6215370 (the fit of
# nz_data(1), nzp_syntax, meanstructure = TRUE); a bit-for-bit comparison of 360 fits (four estimators and ML, three
# fixed_x shapes, mean structure TRUE and FALSE, three seeds, four models) against that tree was identical.
test_that("fixed_x TRUE, FALSE and a full vector reproduce the values of the tree before the fix", {
  ref <- list(
    MLR = list(`TRUE` = c(0.894700508215, 0.135032101140), `FALSE` = c(0.894700508855, 0.135032101042)),
    MLM = list(`TRUE` = c(0.892744879669, 0.135327899679), `FALSE` = c(0.893888712884, 0.135154732097)),
    MLMV = list(`TRUE` = c(0.908245793123, 0.184218887820), `FALSE` = c(0.908632153420, 0.181639633267)),
    MLMVS = list(`TRUE` = c(0.924015852134, 0.130748070215), `FALSE` = c(0.923618766328, 0.130804281938))
  )
  d <- nz_data(1)
  for (est in names(ref)) {
    for (fx in c("TRUE", "FALSE", "full")) {
      f <- fit_sem(nzp_syntax, d, estimator = est, fixed_x = switch(fx, `TRUE` = TRUE, `FALSE` = FALSE,
                                                                    full = c("x", "w", "cv", "c2")))
      expect_null(medfit:::.sem_nuisance_setup(f, medfit:::.sem_sample(f@data[, f@internals$ram$obs], f@internals$ram)))
      g <- generics::glance(f)
      want <- ref[[est]][[if (fx == "full") "TRUE" else fx]]
      expect_equal(c(g$scaling_factor, g$chisq_scaled), want, tolerance = 1e-10, info = paste(est, fx))
    }
  }
})

test_that("MLR reports a degenerate factor numerator as NA with the classed warning; ordinary fits are silent", {
  d <- nz_data(1)
  expect_no_warning(ok <- fit_sem(nzp_syntax, d, estimator = "MLR", fixed_x = TRUE))
  expect_null(ok@diagnostics$mlr$degenerate)
  for (case in list(list(1e-3, "trace_ratio"), list(NaN, "nonfinite"))) {
    testthat::local_mocked_bindings(.sem_mlr_trace_h1 = function(x, has_mean, fixed = integer()) case[[1L]])
    w <- NULL
    fit <- withCallingHandlers(fit_sem(nzp_syntax, d, estimator = "MLR", fixed_x = TRUE), warning = function(cnd) {
      w <<- cnd
      rlang::cnd_muffle(cnd)
    })
    expect_s3_class(w, "medfit_warning_mlfamily_degenerate")
    expect_match(conditionMessage(w), "estimator = \"MLR\"", fixed = TRUE)
    expect_match(conditionMessage(w), "tr(A1^-1 B1)", fixed = TRUE)
    expect_identical(fit@diagnostics$mlr$degenerate, case[[2L]])
    g <- generics::glance(fit)
    expect_true(all(is.na(c(g$chisq_scaled, g$scaling_factor, g$p_value_scaled))))
    expect_equal(g$chisq, generics::glance(ok)$chisq, tolerance = 1e-12)
  }
})

test_that("planted defects in the nuisance augmentation fail the oracle", {
  skip_if_not_installed("lavaan")
  d <- nz_data(1)
  r <- nz_recast(nzp_syntax, d, c("x", "w"), c("cv", "c2"), "MLM")
  baseline <- generics::glance(fit_sem(nzp_syntax, d, estimator = "MLM", fixed_x = c("x", "w")))$scaling_factor
  expect_equal(baseline, r$factor, tolerance = 1e-5)
  gap_with <- function(name, pattern, replacement) {
    fn <- sem_mutate(get(name, envir = asNamespace("medfit")), pattern, replacement)
    testthat::local_mocked_bindings(.package = "medfit", .env = environment(), !!name := fn)
    got <- tryCatch(generics::glance(fit_sem(nzp_syntax, d, estimator = "MLM", fixed_x = c("x", "w")))$scaling_factor,
                    error = function(e) NA_real_)
    if (is.na(got)) Inf else abs(got - r$factor)
  }
  # (1) no nuisance pair is found: the engine's earlier trace (the defect itself)
  expect_gt(gap_with(".sem_nuisance_pairs", "if (!any(hit)) {", "if (TRUE) {"), 0.1)
  # (2) the symmetric position of the nuisance entry is not set (an asymmetric implied covariance)
  expect_gt(gap_with(".sem_nuisance_ram", "out$pos_s2 <- c(ram$pos_s2, (row - 1L) * nv + col)",
                     "out$pos_s2 <- c(ram$pos_s2, (col - 1L) * nv + row)"), 1e-3)
  # (3) the nuisance parameters sit at 0 instead of the sample covariance (the stationarity certificate refuses)
  expect_gt(gap_with(".sem_nuisance_setup", "pairs$value, ", "0 * pairs$value, "), 1e-3)
  # (4) the model-based covariance of the non-augmented model (the dimensions then disagree: the fit errors)
  expect_gt(gap_with(".sem_mlfamily_parts", "v = .sem_nuisance_vcov(aug, smp, \"expected\")", "v = model_fit@vcov"),
            1e-3)
})

# Metamorphic invariance, independent of any oracle: the Yuan-Bentler factor of MLR does not depend on which saturated
# exogenous moments are fixed (every nuisance and exogenous parameter adds the same amount to both traces), so a partial
# subset must give the factor of fixed_x = TRUE and of fixed_x = FALSE (they agree to 2e-8, the solver's tolerance, over
# 5 seeds, both mean structures, five subsets). The defective trace gave 2.3 where this gives 0.89. MLM, MLMV and MLMVS
# have no such invariance (their Gamma changes with the fixed set), which is why they need the lavaan recast.
test_that("the MLR factor is the same for every fixed_x subset of a saturated exogenous block", {
  for (seed in 1:2) {
    d <- nz_data(seed)
    for (ms in c(TRUE, FALSE)) {
      f <- function(fx) {
        generics::glance(fit_sem(nzp_syntax, d, estimator = "MLR", fixed_x = fx, meanstructure = ms))$scaling_factor
      }
      base <- f(TRUE)
      for (fx in list(FALSE, c("x", "w"), "x", c("w", "cv"))) {
        expect_equal(f(fx), base, tolerance = 1e-6, info = paste(seed, ms, paste(fx, collapse = ",")))
      }
    }
  }
})
