# #686 (ADR N-6): a statistic_fn that draws random numbers gives the same replicates for any ncores. Each task runs
# under a seed drawn in the parent, so the stream a task sees does not depend on which worker ran it. ncores stays at 2
# or below here (R CMD check refuses more); ncores = 4 is in test-bootstrap-ncores-invariance.R (local-only).
# Helpers (including the drawing runners): helper-bootstrap-ncores.R.

test_that("a drawing statistic gives the same replicates for any ncores: parametric", {
  skip_on_os("windows")
  nc_expect_invariant(nc_run_draw_parametric, c(1L, 2L), nc_n[["parametric"]])
})

test_that("a drawing statistic gives the same replicates for any ncores: nonparametric", {
  skip_on_os("windows")
  nc_expect_invariant(nc_run_draw_nonparametric, c(1L, 2L), nc_n[["nonparametric"]])
})

test_that("a drawing statistic gives the same replicates for any ncores: cluster", {
  skip_on_os("windows")
  nc_expect_invariant(nc_run_draw_cluster, c(1L, 2L), nc_n[["cluster"]])
})

test_that("the caller's RNG state after a bootstrap does not depend on ncores", {
  skip_on_os("windows")
  after <- function(run, parallel, ncores) {
    set.seed(5)
    run(parallel, ncores)
    stats::runif(1)
  }
  seq_state <- after(nc_run_draw_nonparametric, FALSE, NULL)
  expect_identical(after(nc_run_draw_nonparametric, TRUE, 2L), seq_state)
  # the replicates ran under task seeds, not on the caller's stream: the state is the one after the parent's draws
  # (resamples and task seeds) and the point estimate's own draw, so a statistic that draws only there changes it
  expect_false(identical(after(nc_run_nonparametric, FALSE, NULL), seq_state))
})
