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

# nolint start: infix_spaces_linter. The formulas under test are written with ~~.

# Refits two parallel mediators on each draw. Named "singular": a note that names it must not count as a singular fit.
rcxb_data <- function() {
  d <- rcx_data()
  names(d)[names(d) == "M1"] <- "singular"
  d$id <- rep(1:16, each = 5)
  d
}

rcxb_total <- function(...) {
  args <- list(...)
  function(data) {
    x <- do.call(extract_mediation, c(list(
      lm(singular ~ X + C, data), model_y = lm(Y ~ X + singular + M2 + C, data), treatment = "X",
      mediator = c("singular", "M2"), mediator_models = list(lm(M2 ~ X + C, data))
    ), args))
    generics::tidy(x, type = "effects")$std_error[3L]
  }
}

test_that("refits of parallel mediators signal once, and no draw fails for it, also under warn = 2", {
  d <- rcxb_data()
  routes <- list(
    sequential = list(), cluster = list(cluster = "id"), parallel = list(parallel = TRUE, ncores = 2),
    "parallel cluster" = list(cluster = "id", parallel = TRUE, ncores = 2)
  )
  user <- function(m) stats::vcov(m)
  cases <- list(
    note = list(loud = rcxb_total(), quiet = rcxb_total(residual_cov = singular ~~ M2), class = "notes"),
    warning = list(loud = rcxb_total(vcov_fun = user), class = "warnings",
                   quiet = rcxb_total(vcov_fun = user, residual_cov = singular ~~ 0*M2))
  )
  for (route in names(routes)) {
    for (case in names(cases)) {
      for (warn in c(0, 2)) {
        info <- paste(route, case, "warn", warn)
        args <- c(list(method = "nonparametric", data = d, n_boot = 40, seed = 8), routes[[route]])
        want <- rcx_signals(do.call(bootstrap_mediation, c(list(cases[[case]]$quiet), args)))
        expect_identical(want$count, 0L, info = info)
        old <- options(warn = warn)
        # warn = 2 makes the one warning of the point estimate the user's error, after the draws
        if (warn == 2 && case == "warning") {
          tryCatch(
            expect_error(do.call(bootstrap_mediation, c(list(cases[[case]]$loud), args)), "not computed", info = info),
            finally = options(old)
          )
          next
        }
        got <- tryCatch(rcx_signals(do.call(bootstrap_mediation, c(list(cases[[case]]$loud), args))),
                        finally = options(old))
        expect_identical(got$value@n_boot, 40L, info = info)
        expect_identical(got$value@boot_estimates, want$value@boot_estimates, info = info)
        expect_identical(got$count, 1L, info = info)
        expect_length(got[[cases[[case]]$class]], 1L)
      }
    }
  }
})

test_that("the draws of the warning case complete under warn = 2", {
  d <- rcxb_data()
  statistic <- rcxb_total(vcov_fun = function(m) stats::vcov(m))
  done <- 0L
  counting <- function(data) {
    value <- statistic(data)
    done <<- done + 1L
    value
  }
  old <- options(warn = 2)
  on.exit(options(old))
  for (cluster in list(NULL, "id")) {
    done <- 0L
    expect_error(bootstrap_mediation(counting, method = "nonparametric", data = d, cluster = cluster, n_boot = 40,
                                     seed = 8), "not computed")
    expect_identical(done, 40L)
  }
})

test_that("parallel draws complete under warn = 2 when only the draws raise the condition", {
  d <- rcxb_data()
  drawn <- function(data) {
    if (!identical(data, d)) rlang::warn("not computed", class = "medfit_warning_residual_cov_not_computed")
    mean(data$M2)
  }
  old <- options(warn = 2)
  on.exit(options(old))
  for (cluster in list(NULL, "id")) {
    got <- bootstrap_mediation(drawn, method = "nonparametric", data = d, cluster = cluster, n_boot = 40, seed = 8,
                               parallel = TRUE, ncores = 2)
    expect_identical(got@n_boot, 40L)
    expect_false(anyNA(got@boot_estimates))
  }
})

test_that("the plugin and the parametric route signal at the point estimate", {
  d <- rcxb_data()
  med <- suppressMessages(extract_mediation(
    lm(singular ~ X + C, d), model_y = lm(Y ~ X + singular + M2 + C, d), treatment = "X",
    mediator = c("singular", "M2"), mediator_models = list(lm(M2 ~ X + C, d))
  ))
  refit <- rcxb_total()
  statistic <- function(theta) refit(d)
  for (method in c("parametric", "plugin")) {
    got <- rcx_signals(bootstrap_mediation(statistic, method = method, mediation_data = med, n_boot = 40, seed = 8))
    expect_identical(c(length(got$notes), got$count), c(1L, 1L), info = method)
  }
})

# nolint end
