# C1 of planning/PLAN-numerical-conventions-checks-2026-12-15.md (ADR N-6), hosted part.
# A fixed seed gives identical boot_estimates for a sequential run and for ncores 1 and 2 on every bootstrap route:
# parametric, nonparametric, cluster, and the bounded FIML source route (parametric and nonparametric).
# ncores stays at 2 or below: R CMD check --as-cran refuses more (parallel::mclapply errors under
# _R_CHECK_LIMIT_CORES_). The ncores = 4 and default-ncores cases are in test-bootstrap-ncores-invariance.R
# (local-only). Helpers: helper-bootstrap-ncores.R.

testthat::local_mocked_bindings(.fiml_source_inference_admitted = function() TRUE)

test_that("parametric bootstrap results do not depend on ncores", {
  skip_on_os("windows")
  nc_expect_invariant(nc_run_parametric, c(1L, 2L), nc_n[["parametric"]])
})

test_that("nonparametric bootstrap results do not depend on ncores", {
  skip_on_os("windows")
  nc_expect_invariant(nc_run_nonparametric, c(1L, 2L), nc_n[["nonparametric"]])
})

test_that("cluster bootstrap results do not depend on ncores", {
  skip_on_os("windows")
  nc_expect_invariant(nc_run_cluster, c(1L, 2L), nc_n[["cluster"]])
})

test_that("FIML source parametric bootstrap results do not depend on ncores", {
  skip_on_os("windows")
  skip_on_cran() # Windows check time (0.21.3): runs in CI and the local full run, as test-bootstrap-fiml.R does
  nc_expect_invariant(nc_run_fiml("parametric"), c(1L, 2L), nc_n[["fiml"]])
})

test_that("FIML source nonparametric bootstrap results do not depend on ncores", {
  skip_on_os("windows")
  skip_on_cran()
  nc_expect_invariant(nc_run_fiml("nonparametric"), c(1L, 2L), nc_n[["fiml"]])
})

test_that("a parallel run uses worker processes on the routes that take a statistic", {
  skip_on_os("windows")
  for (run in list(nc_run_parametric, nc_run_nonparametric, nc_run_cluster)) {
    nc_expect_dispatch(run, 2L)
  }
})

test_that("the parent process advances the RNG: parallel and sequential runs leave the same state", {
  skip_on_os("windows")
  # (run, the seed the runner passes): the final state must equal across modes and differ from the state right after
  # set.seed(seed), which is what a run that drew nothing in the parent would leave (equality alone cannot show that)
  routes <- list(list(nc_run_parametric, 123L), list(nc_run_nonparametric, 11L), list(nc_run_cluster, 11L))
  for (r in routes) {
    run <- r[[1L]]
    final <- nc_parent_rng_state(run, TRUE, 2L)
    expect_identical(final, nc_parent_rng_state(run, FALSE, NULL))
    withr::local_preserve_seed()
    set.seed(r[[2L]])
    expect_false(identical(final, get(".Random.seed", envir = globalenv())))
  }
})

test_that("the parent process advances the RNG on both FIML routes", {
  skip_on_os("windows")
  skip_on_cran()
  for (run in list(nc_run_fiml("parametric"), nc_run_fiml("nonparametric"))) {
    expect_identical(nc_parent_rng_state(run, TRUE, 2L), nc_parent_rng_state(run, FALSE, NULL))
  }
})
