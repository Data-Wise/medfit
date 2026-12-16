# Shared by test-bootstrap-ncores-hosted.R and test-bootstrap-ncores-invariance.R (ADR N-6, plan C1): one runner per
# bootstrap route, each taking (parallel, ncores) and returning the unnamed boot_estimates for a fixed seed, and the
# check that every parallel setting reproduces the sequential run exactly.
# Names are dropped: the parametric route returns a named vector from mclapply() (unlist keeps the parameter name)
# and an unnamed one from the sequential vapply(); that difference is cosmetic and is not tested here.

nc_slope <- function(d) unname(stats::coef(stats::lm(y ~ x, data = d))[2L])
nc_mean <- function(d) mean(d$y)
nc_data <- local({
  set.seed(1)
  x <- stats::rnorm(80)
  data.frame(x = x, y = 0.4 * x + stats::rnorm(80), g = rep(1:20, each = 4))
})

nc_run_parametric <- function(parallel, ncores) {
  # nolint start: object_usage_linter. These come from helper-test-data.R.
  med_data <- create_test_mediation_data(generate_mediation_data())
  unname(bootstrap_mediation(statistic_fn = indirect_effect, method = "parametric", mediation_data = med_data,
                             n_boot = 200, parallel = parallel, ncores = ncores, seed = 123)@boot_estimates)
  # nolint end
}

nc_run_nonparametric <- function(parallel, ncores) {
  unname(bootstrap_mediation(statistic_fn = nc_slope, method = "nonparametric", data = nc_data, n_boot = 60,
                             parallel = parallel, ncores = ncores, seed = 11)@boot_estimates)
}

nc_run_cluster <- function(parallel, ncores) {
  unname(bootstrap_mediation(statistic_fn = nc_mean, method = "nonparametric", data = nc_data, n_boot = 60,
                             cluster = "g", parallel = parallel, ncores = ncores, seed = 11)@boot_estimates)
}

# the bounded FIML source route; the caller mocks .fiml_source_inference_admitted (as test-bootstrap-fiml.R does)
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
  function(parallel, ncores) {
    suppressWarnings(
      unname(bootstrap_mediation(source_fit = nc_fiml_fit(), effect = "te", method = method, n_boot = 8L, seed = 123L,
                                 parallel = parallel, ncores = ncores)@boot_estimates)
    )
  }
}

# `run(FALSE, NULL)` is the reference. Every value must be finite and the draws must differ, or the equality is vacuous
# (a statistic that ignored the resamples would pass it).
nc_expect_invariant <- function(run, cores) {
  reference <- run(FALSE, NULL)
  testthat::expect_true(all(is.finite(reference)))
  testthat::expect_gt(length(unique(reference)), 1L)
  for (k in cores) {
    testthat::expect_identical(run(TRUE, k), reference, info = paste("ncores =", k))
  }
  invisible(reference)
}

# The parent process makes the draws: a parallel run leaves the caller's RNG in the state a sequential run leaves it in.
# If the draws moved into the workers, the parent stream would not advance and the states would differ.
nc_parent_rng_state <- function(run, parallel, ncores) {
  run(parallel, ncores)
  get(".Random.seed", envir = globalenv())
}
