skip_unless_local()

# C1 of planning/PLAN-numerical-conventions-checks-2026-12-15.md (ADR-numerical-conventions-2026-12.md, N-6).
# A fixed seed gives identical boot_estimates for a sequential run and for ncores 1, 2 and 4, on every bootstrap route:
# parametric, nonparametric, cluster, and the bounded FIML source route (parametric and nonparametric). Random indices and
# draws are made in the parent before dispatch; workers run deterministic code. This file is local-only because
# `R CMD check --as-cran` refuses more than two cores (parallel::mclapply errors under _R_CHECK_LIMIT_CORES_), so the
# ncores = 4 cases cannot run in the hosted or CRAN tiers; ncores <= 2 stays in test-bootstrap-reproducibility.R.
#
# Planted defect (see the control below and the PR body): drawing the resamples inside the workers must break the
# equality at ncores 4 as well as at 2, which is what this file asserts for every route.

nc_cores <- c(1L, 2L, 4L)

# every parallel setting returns exactly the sequential values. Names are dropped: the parametric route returns a
# named vector from mclapply() (unlist keeps the parameter name) and an unnamed one from the sequential vapply();
# that difference is cosmetic and is reported in the PR, not tested here.
nc_expect_invariant <- function(run) {
  reference <- unname(run(FALSE, NULL))
  # an all-NA result would make the equality vacuous
  expect_true(sum(is.finite(reference)) >= length(reference) / 2)
  for (k in nc_cores) {
    expect_identical(unname(run(TRUE, k)), reference, info = paste("ncores =", k))
  }
  invisible(reference)
}

nc_slope <- function(d) unname(stats::coef(stats::lm(y ~ x, data = d))[2L])
nc_mean <- function(d) mean(d$y)
nc_data <- local({
  set.seed(1)
  x <- stats::rnorm(80)
  data.frame(x = x, y = 0.4 * x + stats::rnorm(80), g = rep(1:20, each = 4))
})

test_that("parametric bootstrap results do not depend on ncores", {
  skip_on_os("windows")
  med_data <- create_test_mediation_data(generate_mediation_data())
  run <- function(parallel, ncores) {
    bootstrap_mediation(statistic_fn = indirect_effect, method = "parametric", mediation_data = med_data,
                        n_boot = 200, parallel = parallel, ncores = ncores, seed = 123)@boot_estimates
  }
  expect_length(nc_expect_invariant(run), 200L)
})

test_that("nonparametric bootstrap results do not depend on ncores", {
  skip_on_os("windows")
  run <- function(parallel, ncores) {
    bootstrap_mediation(statistic_fn = nc_slope, method = "nonparametric", data = nc_data, n_boot = 60,
                        parallel = parallel, ncores = ncores, seed = 11)@boot_estimates
  }
  expect_length(nc_expect_invariant(run), 60L)
})

test_that("cluster bootstrap results do not depend on ncores", {
  skip_on_os("windows")
  run <- function(parallel, ncores) {
    bootstrap_mediation(statistic_fn = nc_mean, method = "nonparametric", data = nc_data, n_boot = 60,
                        cluster = "g", parallel = parallel, ncores = ncores, seed = 11)@boot_estimates
  }
  expect_length(nc_expect_invariant(run), 60L)
})

# the bounded FIML source route (the fixture follows test-bootstrap-fiml.R)
testthat::local_mocked_bindings(.fiml_source_inference_admitted = function() TRUE)
source(testthat::test_path("helper-fiml-bootstrap.R"), local = TRUE)
nc_fiml_fit <- local({
  model <- fb_model(TRUE)
  data <- fb_fixture("mar", TRUE)
  function() fit_sem(model, data, missing = "fiml", fixed_x = FALSE)
})

test_that("FIML source bootstrap results do not depend on ncores, parametric and nonparametric", {
  skip_on_os("windows")
  fit <- nc_fiml_fit()
  for (method in c("parametric", "nonparametric")) {
    run <- function(parallel, ncores) {
      suppressWarnings(
        bootstrap_mediation(source_fit = fit, effect = "te", method = method, n_boot = 8L, seed = 123L,
                            parallel = parallel, ncores = ncores)@boot_estimates
      )
    }
    expect_length(nc_expect_invariant(run), 8L)
  }
})

test_that("the check can fail: drawing inside the workers breaks the equality at ncores 2 and 4", {
  skip_on_os("windows")
  # the old layout: each replicate draws its own resample inside mclapply()
  worker_draw <- function(ncores) {
    set.seed(11)
    unlist(parallel::mclapply(seq_len(60), function(i) {
      nc_slope(nc_data[sample.int(80, 80, replace = TRUE), ])
    }, mc.cores = ncores))
  }
  expect_false(identical(worker_draw(2L), worker_draw(1L)))
  expect_false(identical(worker_draw(4L), worker_draw(1L)))
})
