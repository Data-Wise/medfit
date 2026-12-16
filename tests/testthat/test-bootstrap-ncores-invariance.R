skip_unless_local()
skip_if(nzchar(Sys.getenv("_R_CHECK_LIMIT_CORES_")), "R CMD check limits mclapply to 2 cores")

# C1 of planning/PLAN-numerical-conventions-checks-2026-12-15.md (ADR-numerical-conventions-2026-12.md, N-6), local part.
# The cases test-bootstrap-ncores-hosted.R cannot run on a hosted runner: ncores = 4 and the default (ncores = NULL, which
# uses every core but one), for the same five bootstrap routes. `R CMD check --as-cran` refuses more than two cores, so
# this file is local-only. Helpers: helper-bootstrap-ncores.R.

testthat::local_mocked_bindings(.fiml_source_inference_admitted = function() TRUE)

nc_local_cores <- list(4L, NULL)

# every parallel setting returns the sequential result; run(TRUE, NULL) takes the default core count
nc_expect_invariant_local <- function(run) {
  reference <- run(FALSE, NULL)
  testthat::expect_true(all(is.finite(reference)))
  testthat::expect_gt(length(unique(reference)), 1L)
  for (k in nc_local_cores) {
    testthat::expect_identical(run(TRUE, k), reference, info = paste("ncores =", if (is.null(k)) "NULL" else k))
  }
}

test_that("parametric bootstrap results do not depend on ncores = 4 or the default", {
  skip_on_os("windows")
  nc_expect_invariant_local(nc_run_parametric)
})

test_that("nonparametric bootstrap results do not depend on ncores = 4 or the default", {
  skip_on_os("windows")
  nc_expect_invariant_local(nc_run_nonparametric)
})

test_that("cluster bootstrap results do not depend on ncores = 4 or the default", {
  skip_on_os("windows")
  nc_expect_invariant_local(nc_run_cluster)
})

test_that("FIML source parametric bootstrap results do not depend on ncores = 4 or the default", {
  skip_on_os("windows")
  nc_expect_invariant_local(nc_run_fiml("parametric"))
})

test_that("FIML source nonparametric bootstrap results do not depend on ncores = 4 or the default", {
  skip_on_os("windows")
  nc_expect_invariant_local(nc_run_fiml("nonparametric"))
})
