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
  # hand-built stream: resamples, task seeds, then the point estimate's one normal draw; the replicates add nothing
  set.seed(11)
  n_boot <- nc_n[["nonparametric"]]
  invisible(lapply(seq_len(n_boot), function(i) sample.int(nrow(nc_data), nrow(nc_data), replace = TRUE)))
  invisible(sample.int(.Machine$integer.max, n_boot))
  invisible(stats::rnorm(1))
  replayed <- stats::runif(1)
  set.seed(11)
  nc_run_draw_nonparametric(FALSE, NULL)
  expect_identical(stats::runif(1), replayed)
})

with_task_seed_fn <- .with_task_seed

test_that(".with_task_seed() restores the caller's RNG state, and its absence", {
  withr::with_seed(3, {
    before <- get(".Random.seed", envir = globalenv())
    expect_error(with_task_seed_fn(9L, stop("boom")), "boom")
    expect_identical(get(".Random.seed", envir = globalenv()), before)
  })
  # no seed in the caller's session: none is left behind
  withr::with_preserve_seed({
    rm(".Random.seed", envir = globalenv())
    expect_identical(with_task_seed_fn(9L, stats::runif(1)), withr::with_seed(9L, stats::runif(1)))
    expect_false(exists(".Random.seed", envir = globalenv(), inherits = FALSE))
  })
})

# Pre-#686 values (computed on origin/dev a6ab9716, ncores 1 and 2): a statistic that does not draw must keep its
# results, so the task seeds must stay drawn after the resamples. Comparing runs only with each other cannot see that.
# The parametric pin was recomputed when the draws moved to the scale of the standard errors (after 0.29.0): with the
# former draws put back the run still gave the old pin, and mean, SD and limits moved within simulation error.
test_that("a non-drawing statistic keeps its pinned replicates", {
  skip_on_os("windows")
  skip_on_cran() # pins computed on macOS; MASS::mvrnorm() eigen output is not guaranteed to 1e-8 across BLAS
  pinned <- list(
    parametric = list(run = nc_run_parametric, first = c(0.0872572882924, 0.1129536366557, 0.0915218508626)),
    nonparametric = list(run = nc_run_nonparametric, first = c(0.0016846719357, 0.0404824270947, 0.0918173398633)),
    cluster = list(run = nc_run_cluster, first = c(0.131311612546, 0.0507853844901, -0.226598923571))
  )
  # The parametric draw goes through MASS::mvrnorm(), whose eigen decomposition differs in sign and order on the hosted
  # macOS runner (release PR #713, run 50270724975), so that pin is checked on the maintainer's machine only; the
  # nonparametric and cluster pins use the data, not an eigen output.
  if (isTRUE(as.logical(Sys.getenv("CI")))) pinned$parametric <- NULL
  for (route in names(pinned)) {
    expect_equal(pinned[[route]]$run(FALSE, NULL)[1:3], pinned[[route]]$first, tolerance = 1e-8, info = route)
    expect_equal(pinned[[route]]$run(TRUE, 2L)[1:3], pinned[[route]]$first, tolerance = 1e-8, info = route)
  }
})
