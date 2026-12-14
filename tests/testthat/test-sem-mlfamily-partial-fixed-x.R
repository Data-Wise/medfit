# D1: the scaled statistic of MLR, MLM, MLMV and MLMVS with a partial `fixed_x` subset (R/sem-fixedx-nuisance.R).
# Released MLR (0.21.0 onward) gave the right estimates, standard errors and plain chi-square but a wrong scaling factor
# (2.3 where lavaan's recast model gives 0.8947 on nz_data(1)): the covariances of a fixed and a free exogenous variable
# are estimated nuisance quantities, and the traces did not account for it. The fix adds one parameter per such
# covariance. This hosted file is the cheap guard (2.3 s measured, CI mode and CRAN mode): the classed refusals and
# warnings, the nuisance pairs, one cheap oracle cell and the neutrality of the shapes without nuisance covariances.
# The oracles in full (lavaan recast, hand derivation, 20 seeds, six configurations, planted defects, frozen reference
# values) are test-sem-partial-fixed-x-oracle.R (local-only; helper-nuisance-oracle.R, helper-nuisance-matrix.R).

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

test_that("one cell of the lavaan recast oracle: MLR and MLM with a partial subset (the full matrix is local-only)", {
  skip_if_not_installed("lavaan")
  d <- nz_data(1)
  for (est in c("MLR", "MLM")) {
    e <- nzp_engine(est, d, c("x", "w"))
    r <- nz_recast(nzp_syntax, d, c("x", "w"), c("cv", "c2"), est)
    expect_equal(e$df, r$df, info = est)
    expect_equal(e$factor, r$factor, tolerance = 1e-5, info = est)
    expect_equal(e$scaled, r$scaled, tolerance = 1e-5, info = est)
  }
})

test_that("a fit with no nuisance covariance (fixed_x TRUE, FALSE, the full vector) takes the plain path", {
  d <- nz_data(1)
  for (fx in list(TRUE, FALSE, c("x", "w", "cv", "c2"))) {
    f <- fit_sem(nzp_syntax, d, estimator = "MLM", fixed_x = fx)
    expect_null(medfit:::.sem_nuisance_setup(f, medfit:::.sem_sample(f@data[, f@internals$ram$obs], f@internals$ram)),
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
  # the diagnostic names the reason (the text of the warning), not a bare tag
  expect_match(fit@diagnostics$mlr$unsupported, "observed-variable recursive", fixed = TRUE)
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

test_that("a fixed or constrained mean of a free exogenous variable beside a fixed one is refused (C1)", {
  # lavaan's recast model (z ~ x, z ~ 0*1) restricts the conditional mean of z, the engine's model the marginal one: on
  # this data (x has a nonzero mean) MLR gives 0.882 against 0.808 and MLM 0.714 against 0.793, df 1 in both. The
  # stationarity certificate does not see it (the mean does not enter the nuisance directions), so the refusal is
  # structural: a `~1` row of a nuisance-paired free variable that is fixed or tied by a constraint.
  d <- pfx_mean_data()
  for (m in c(pfx_mean_fixed, pfx_mean_tied, "y ~ x + z\nz ~ 2*1")) {
    w <- NULL
    fit <- withCallingHandlers(fit_sem(m, d, estimator = "MLR", fixed_x = "x"), warning = function(cnd) {
      w <<- cnd
      rlang::cnd_muffle(cnd)
    })
    expect_s3_class(w, "medfit_warning_mlr_fixed_x")
    expect_match(conditionMessage(w), "mean of z", fixed = TRUE)
    expect_match(conditionMessage(w), "outside the validated case (leave the mean free)", fixed = TRUE)
    expect_no_match(conditionMessage(w), "does not impose", fixed = TRUE)
    expect_match(fit@diagnostics$mlr$unsupported, "mean of z", fixed = TRUE)
    g <- generics::glance(fit)
    expect_true(all(is.na(c(g$chisq_scaled, g$scaling_factor, g$p_value_scaled))), info = m)
    expect_true(is.finite(g$chisq))
    for (est in c("MLM", "MLMV", "MLMVS")) {
      err <- tryCatch(fit_sem(m, d, estimator = est, fixed_x = "x"), error = identity)
      expect_s3_class(err, paste0("medfit_error_", tolower(est), "_fixed_x"))
      expect_match(conditionMessage(err), "mean of z", fixed = TRUE)
    }
  }
  # a free (and unconstrained) mean of z and a labeled mean that no constraint uses run (a fixed zero path from x gives
  # the model a degree of freedom)
  for (m in c("y ~ 0*x + z", "y ~ 0*x + z\nz ~ a*1")) {
    for (est in c("MLR", "MLM")) {
      expect_no_warning(fit <- fit_sem(m, d, estimator = est, fixed_x = "x"))
      expect_true(is.finite(generics::glance(fit)$scaling_factor), info = paste(m, est))
    }
  }
  expect_true(is.finite(generics::glance(fit_sem("y ~ 0*x + z", d, estimator = "MLM", fixed_x = TRUE))$scaling_factor))
})

test_that("MLMV and MLMVS with a partial subset equal pinned lavaan recast values (R4; lavaan 0.7.3)", {
  # the recast model values were computed with lavaan on nz_data(1); the engine is compared with the constants, so the
  # hosted guard needs no lavaan (the local oracle file compares with a live lavaan fit on 20 seeds)
  d <- nz_data(1)
  v <- nzp_engine("MLMV", d, c("x", "w"))
  expect_equal(c(v$df, v$scaled, v$shift), c(3, 0.1811284665, 0.0486402858), tolerance = 1e-6)
  s <- nzp_engine("MLMVS", d, c("x", "w"))
  expect_equal(c(s$df, s$scaled, s$df_scaled), c(3, 0.1303400931, 2.9035080542), tolerance = 1e-6)
})

test_that("a path fixed at 0 is not an edge of the pre-fit recursion check; a fixed nonzero path is (R2)", {
  d <- nz_data(1)
  zero <- "m ~ x + cv + w + 0*y\ny ~ m + x + c2"
  for (est in c("MLM", "MLMV", "MLMVS")) {
    expect_no_error(e <- nzp_engine(est, d, c("x", "w"), syntax = zero))
    expect_equal(e$df, 3)
    expect_true(is.finite(e$factor), info = est)
  }
  # the pre-fit check and the post-fit RAM check agree: a fixed nonzero path closes the cycle and refuses before any fit
  cyc <- "m ~ x + cv + w + 0.3*y\ny ~ m + x + c2"
  for (est in c("MLM", "MLMV", "MLMVS")) {
    expect_error(fit_sem(cyc, d, estimator = est, fixed_x = c("x", "w")),
                 class = paste0("medfit_error_", tolower(est), "_fixed_x"))
  }
  # MLR: the zero path leaves the scaled factor equal to lavaan's recast (0.8947005; every estimator against a live
  # lavaan fit: the local oracle file)
  expect_no_warning(r <- nzp_engine("MLR", d, c("x", "w"), syntax = zero))
  expect_equal(r$factor, 0.8947005, tolerance = 1e-6)
})
