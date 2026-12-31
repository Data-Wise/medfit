# The residual covariance signals in bootstrap_mediation(): the point estimate says them once, the draws are silent and
# none fails because of them.

signals <- c("medfit_message_residual_cov_estimated", "medfit_warning_residual_cov_not_computed",
             "medfit_warning_residual_cov_fixed_unstated")

# A statistic that raises all three, as an extraction would
rcxb_loud <- function(x) {
  rlang::inform("residual covariance singular", class = signals[1L])
  rlang::warn("not computed", class = signals[2L])
  rlang::warn("fixed, not stated", class = signals[3L])
  if (is.data.frame(x)) mean(x$v) else 1
}

test_that("draws muffle the residual covariance signals in every route, and the point estimate raises them", {
  d <- data.frame(v = seq_len(40) / 7, id = rep(1:8, each = 5))
  routes <- list(
    nonparametric = list(data = d, method = "nonparametric"),
    cluster = list(data = d, method = "nonparametric", cluster = "id"),
    parallel = list(data = d, method = "nonparametric", parallel = TRUE, ncores = 2),
    "parallel cluster" = list(data = d, method = "nonparametric", cluster = "id", parallel = TRUE, ncores = 2)
  )
  silent <- function(x) if (is.data.frame(x)) mean(x$v) else 1
  for (route in names(routes)) {
    args <- c(routes[[route]], n_boot = 40, seed = 3)
    want <- do.call(bootstrap_mediation, c(list(silent), args))
    got <- rcx_signals(do.call(bootstrap_mediation, c(list(rcxb_loud), args)))
    expect_identical(got$value@boot_estimates, want@boot_estimates, info = route)
    expect_identical(got$count, 3L, info = route)
  }
})

test_that("parametric draws are silent too, and a draw that raises a warning does not fail under warn = 2", {
  d <- data.frame(X = rep(0:1, 20), M = sin(1:40), Y = cos(1:40))
  med <- fit_mediation(Y ~ X + M, M ~ X, data = d, treatment = "X", mediator = "M")
  for (parallel in c(FALSE, TRUE)) {
    got <- rcx_signals(bootstrap_mediation(rcxb_loud, method = "parametric", mediation_data = med, n_boot = 40,
                                           seed = 3, parallel = parallel, ncores = 2))
    expect_identical(got$value@boot_estimates, rep(1, 40))
    expect_identical(got$count, 3L)
  }
  done <- 0L
  counting <- function(x) {
    rlang::warn("not computed", class = signals[2L])
    done <<- done + 1L
    1
  }
  old <- options(warn = 2)
  on.exit(options(old))
  # the point estimate, after the 40 draws, is the user's error
  expect_error(bootstrap_mediation(counting, method = "parametric", mediation_data = med, n_boot = 40, seed = 3),
               "not computed")
  expect_identical(done, 40L)
})
