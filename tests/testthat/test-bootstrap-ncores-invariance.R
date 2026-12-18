skip_unless_local()
skip_if(nzchar(Sys.getenv("_R_CHECK_LIMIT_CORES_")), "R CMD check limits mclapply to 2 cores")

# C1 of planning/PLAN-numerical-conventions-checks-2026-12-15.md (ADR N-6), local part.
# The cases test-bootstrap-ncores-hosted.R cannot run on a hosted runner: ncores = 4 and the default
# (ncores = NULL, which uses every core but one), for the same five bootstrap routes. `R CMD check --as-cran`
# refuses more than two cores, so this file is local-only. Helpers: helper-bootstrap-ncores.R.

testthat::local_mocked_bindings(.fiml_source_inference_admitted = function() TRUE)

nc_local_cores <- list(4L, NULL)

test_that("parametric bootstrap results do not depend on ncores = 4 or the default", {
  skip_on_os("windows")
  nc_expect_invariant(nc_run_parametric, nc_local_cores, nc_n[["parametric"]])
})

test_that("nonparametric bootstrap results do not depend on ncores = 4 or the default", {
  skip_on_os("windows")
  nc_expect_invariant(nc_run_nonparametric, nc_local_cores, nc_n[["nonparametric"]])
})

test_that("cluster bootstrap results do not depend on ncores = 4 or the default", {
  skip_on_os("windows")
  nc_expect_invariant(nc_run_cluster, nc_local_cores, nc_n[["cluster"]])
})

test_that("FIML source parametric bootstrap results do not depend on ncores = 4 or the default", {
  skip_on_os("windows")
  nc_expect_invariant(nc_run_fiml("parametric"), nc_local_cores, nc_n[["fiml"]])
})

test_that("FIML source nonparametric bootstrap results do not depend on ncores = 4 or the default", {
  skip_on_os("windows")
  nc_expect_invariant(nc_run_fiml("nonparametric"), nc_local_cores, nc_n[["fiml"]])
})

test_that("ncores = 4 and the default use worker processes on the routes that take a statistic", {
  skip_on_os("windows")
  skip_if(parallel::detectCores() < 3L, "the default core count is below 2 on this machine")
  for (run in list(nc_run_parametric, nc_run_nonparametric, nc_run_cluster)) {
    nc_expect_dispatch(run, 4L)
    nc_expect_dispatch(run, NULL)
  }
})

test_that("a drawing statistic does not depend on ncores = 4 or the default (#686)", {
  skip_on_os("windows")
  nc_expect_invariant(nc_run_draw_parametric, nc_local_cores, nc_n[["parametric"]])
  nc_expect_invariant(nc_run_draw_nonparametric, nc_local_cores, nc_n[["nonparametric"]])
  nc_expect_invariant(nc_run_draw_cluster, nc_local_cores, nc_n[["cluster"]])
})
