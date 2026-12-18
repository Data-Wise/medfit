# Shared by test-bootstrap-ncores-hosted.R and test-bootstrap-ncores-invariance.R (ADR N-6, plan C1): one runner per
# bootstrap route, each taking (parallel, ncores) and returning the unnamed boot_estimates for a fixed seed, and the
# checks that every parallel setting reproduces the sequential run exactly and really runs in worker processes.
# Names are dropped: the parametric route returns a named vector from mclapply() (unlist keeps the parameter name)
# and an unnamed one from the sequential vapply(); that difference is cosmetic and is not tested here.

# The number of bootstrap replicates each runner asks for; a truncated result must not pass the equality.
nc_n <- c(parametric = 200L, nonparametric = 60L, cluster = 60L, fiml = 8L)

nc_slope <- function(d) unname(stats::coef(stats::lm(y ~ x, data = d))[2L])
nc_mean <- function(d) mean(d$y)
nc_data <- withr::with_seed(1, {
  x <- stats::rnorm(80)
  data.frame(x = x, y = 0.4 * x + stats::rnorm(80), g = rep(1:20, each = 4))
})

# Wrap a statistic so each call records its process id as a file in the directory `log` (NULL: no logging). One file
# per process avoids concurrent appends to a shared file.
nc_logged <- function(fn, log) {
  if (is.null(log)) return(fn)
  function(...) {
    file.create(file.path(log, Sys.getpid()))
    fn(...)
  }
}

nc_run_parametric <- function(parallel, ncores, log = NULL) {
  # nolint start: object_usage_linter. These come from helper-test-data.R.
  med_data <- create_test_mediation_data(generate_mediation_data())
  statistic <- nc_logged(indirect_effect, log)
  # nolint end
  unname(bootstrap_mediation(statistic_fn = statistic, method = "parametric", mediation_data = med_data,
                             n_boot = nc_n[["parametric"]], parallel = parallel, ncores = ncores,
                             seed = 123)@boot_estimates)
}

nc_run_nonparametric <- function(parallel, ncores, log = NULL) {
  unname(bootstrap_mediation(statistic_fn = nc_logged(nc_slope, log), method = "nonparametric", data = nc_data,
                             n_boot = nc_n[["nonparametric"]], parallel = parallel, ncores = ncores,
                             seed = 11)@boot_estimates)
}

nc_run_cluster <- function(parallel, ncores, log = NULL) {
  unname(bootstrap_mediation(statistic_fn = nc_logged(nc_mean, log), method = "nonparametric", data = nc_data,
                             n_boot = nc_n[["cluster"]], cluster = "g", parallel = parallel, ncores = ncores,
                             seed = 11)@boot_estimates)
}

# the bounded FIML source route; the caller mocks .fiml_source_inference_admitted (as test-bootstrap-fiml.R does).
# The route takes no user statistic, so its dispatch cannot be logged here: the invariance and parent-RNG checks
# cover it.
nc_fiml_fit <- local({
  fit <- NULL
  function() {
    if (is.null(fit)) {
      fit <<- fit_sem(fb_model(TRUE), fb_fixture("mar", TRUE), missing = "fiml", fixed_x = FALSE)
    }
    fit
  }
})

nc_run_fiml <- function(method) {
  function(parallel, ncores, log = NULL) {
    suppressWarnings(
      unname(bootstrap_mediation(source_fit = nc_fiml_fit(), effect = "te", method = method,
                                 n_boot = nc_n[["fiml"]], seed = 123L, parallel = parallel,
                                 ncores = ncores)@boot_estimates)
    )
  }
}

# `run(FALSE, NULL)` is the reference. It has the requested length, every value is finite, and the draws differ, or
# the equality is vacuous (a truncated result, or a statistic that ignored the resamples, would pass it). `cores` is
# a vector or a list; a NULL element is the default core count.
nc_expect_invariant <- function(run, cores, n) {
  reference <- run(FALSE, NULL)
  testthat::expect_length(reference, n)
  testthat::expect_true(all(is.finite(reference)))
  testthat::expect_gt(length(unique(reference)), 1L)
  for (k in as.list(cores)) {
    testthat::expect_identical(run(TRUE, k), reference, info = paste("ncores =", if (is.null(k)) "NULL" else k))
  }
  invisible(reference)
}

# A parallel run really uses worker processes: with `k` >= 2 cores the statistic runs in at least two processes other
# than this one (the parent also evaluates it once, for the point estimate). A route that silently fell back to
# sequential execution would pass the equality checks and fail this.
nc_expect_dispatch <- function(run, k) {
  log <- tempfile("nc-pids-")
  dir.create(log)
  on.exit(unlink(log, recursive = TRUE), add = TRUE)
  run(TRUE, k, log)
  workers <- setdiff(list.files(log), as.character(Sys.getpid()))
  testthat::expect_gte(length(workers), 2L)
}

# The parent process advances the RNG stream: a parallel run leaves the caller's RNG in the state a sequential run
# leaves it in. Draws moved into the workers would leave the parent stream where `seed` put it. This is necessary, not
# sufficient (it cannot see a redundant draw); the planted defects, and the value equality above, carry the rest.
nc_parent_rng_state <- function(run, parallel, ncores) {
  withr::local_preserve_seed()
  run(parallel, ncores)
  get(".Random.seed", envir = globalenv())
}

# Runners with a statistic that draws random numbers (#686): the replicates must still not depend on ncores.
# nolint start: object_usage_linter. indirect_effect comes from helper-test-data.R.
nc_draw_param <- function(theta) indirect_effect(theta) + stats::rnorm(1)
# nolint end
nc_draw_data <- function(d) mean(d$y) + stats::rnorm(1)

nc_run_draw_parametric <- function(parallel, ncores, log = NULL) {
  # nolint start: object_usage_linter. These come from helper-test-data.R.
  med_data <- create_test_mediation_data(generate_mediation_data())
  # nolint end
  unname(bootstrap_mediation(statistic_fn = nc_logged(nc_draw_param, log), method = "parametric",
                             mediation_data = med_data, n_boot = nc_n[["parametric"]], parallel = parallel,
                             ncores = ncores, seed = 123)@boot_estimates)
}

nc_run_draw_nonparametric <- function(parallel, ncores, log = NULL) {
  unname(bootstrap_mediation(statistic_fn = nc_logged(nc_draw_data, log), method = "nonparametric", data = nc_data,
                             n_boot = nc_n[["nonparametric"]], parallel = parallel, ncores = ncores,
                             seed = 11)@boot_estimates)
}

nc_run_draw_cluster <- function(parallel, ncores, log = NULL) {
  unname(bootstrap_mediation(statistic_fn = nc_logged(nc_draw_data, log), method = "nonparametric", data = nc_data,
                             n_boot = nc_n[["cluster"]], cluster = "g", parallel = parallel, ncores = ncores,
                             seed = 11)@boot_estimates)
}
