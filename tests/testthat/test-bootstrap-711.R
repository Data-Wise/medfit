# #711 review follow-ups for the bootstrap. Each test failed on dev before its fix, except the one for the stored-level
# interval, which records a decision.

b711_data <- withr::with_seed(1, {
  x <- stats::rnorm(60)
  data.frame(x = x, y = 0.4 * x + stats::rnorm(60), g = rep(1:20, each = 3))
})

# Item 1: Box-Muller keeps one normal cached outside `.Random.seed`; a task seed discards it, so a parallel run
# (whose parent never ran a task) must discard it too, or the caller's later normal draws depend on `parallel`.
test_that("the caller's normal draws after a bootstrap do not depend on parallel under Box-Muller (#711)", {
  skip_on_os("windows")
  withr::local_preserve_seed() # RNGkind() re-seeds the global stream; restored last (defers run in reverse order)
  kind <- RNGkind()
  withr::defer(RNGkind(kind[1L], kind[2L], kind[3L]))
  RNGkind(normal.kind = "Box-Muller")
  med <- create_test_mediation_data(generate_mediation_data()) # nolint: object_usage_linter.
  # `draw`: the statistic also draws one normal (times 0), leaving a cached one behind under Box-Muller
  nonpar <- function(par, draw, cluster = NULL) {
    stat <- if (draw) function(d) mean(d$y) + 0 * stats::rnorm(1) else function(d) mean(d$y)
    bootstrap_mediation(stat, method = "nonparametric", data = b711_data, n_boot = 20,
                        cluster = cluster, parallel = par, ncores = 2)
  }
  routes <- list(
    parametric = function(par, draw) {
      # nolint next: object_usage_linter.
      stat <- if (draw) function(th) indirect_effect(th) + 0 * stats::rnorm(1) else indirect_effect
      bootstrap_mediation(stat, method = "parametric", mediation_data = med, n_boot = 20, parallel = par, ncores = 2)
    },
    nonparametric = function(par, draw) nonpar(par, draw),
    cluster = function(par, draw) nonpar(par, draw, cluster = "g")
  )
  after <- function(route, par, draw) {
    withr::local_preserve_seed()
    set.seed(5)
    stats::rnorm(1) # leaves a cached normal under Box-Muller
    suppressWarnings(route(par, draw))
    stats::rnorm(3)
  }
  for (nm in names(routes)) {
    for (draw in c(FALSE, TRUE)) {
      expect_identical(after(routes[[nm]], TRUE, draw), after(routes[[nm]], FALSE, draw),
                       info = paste(nm, "draw =", draw))
    }
  }
})

# Item 2: one numeric cluster id used to sample from 1:id.
test_that("a single numeric cluster id is resampled as that one cluster (#711)", {
  d <- b711_data
  d$g <- 7
  res <- suppressWarnings(bootstrap_mediation(function(dd) mean(dd$y), method = "nonparametric", data = d,
                                              n_boot = 20, cluster = "g", seed = 1))
  expect_length(res@boot_estimates, 20L)
  expect_equal(unname(res@boot_estimates), rep(mean(d$y), 20L))
})

# Item 3: a named scalar statistic broke the cluster route (c(estimate = est) became estimate.x).
test_that("a named scalar statistic works on the cluster route, sequential and parallel (#711)", {
  skip_on_os("windows")
  named <- function(d) c(slope = unname(stats::coef(stats::lm(y ~ x, d))[2L]))
  plain <- function(d) unname(stats::coef(stats::lm(y ~ x, d))[2L])
  for (par in c(FALSE, TRUE)) {
    a <- suppressWarnings(bootstrap_mediation(named, method = "nonparametric", data = b711_data, n_boot = 30,
                                              cluster = "g", parallel = par, ncores = 2, seed = 3))
    b <- suppressWarnings(bootstrap_mediation(plain, method = "nonparametric", data = b711_data, n_boot = 30,
                                              cluster = "g", parallel = par, ncores = 2, seed = 3))
    expect_equal(unname(a@boot_estimates), unname(b@boot_estimates), info = paste("parallel", par))
  }
})

# Item 4: names from unlist(mclapply()) made the parallel result differ from the sequential one.
test_that("a named statistic gives identical boot_estimates for parallel and sequential runs (#711)", {
  skip_on_os("windows")
  named <- function(d) c(m = mean(d$y))
  run <- function(par) {
    res <- bootstrap_mediation(named, method = "nonparametric", data = b711_data, n_boot = 30,
                               parallel = par, ncores = 2, seed = 1)
    res@boot_estimates
  }
  suppressWarnings(expect_identical(run(TRUE), run(FALSE)))
  med <- create_test_mediation_data(generate_mediation_data()) # nolint: object_usage_linter.
  prun <- function(par) {
    stat <- function(theta) c(ie = indirect_effect(theta)) # nolint: object_usage_linter.
    res <- bootstrap_mediation(stat, method = "parametric", mediation_data = med, n_boot = 30,
                               parallel = par, ncores = 2, seed = 1)
    res@boot_estimates
  }
  suppressWarnings(expect_identical(prun(TRUE), prun(FALSE)))
})

# Item 5: a forged basis whose fixed_x is not atomic used to error inside as.character().
test_that("a forged medfit_basis with a non-atomic fixed_x is ignored (#711)", {
  forge <- function(fx) structure(1, medfit_basis = list(twolevel = FALSE, fixed_x = fx))
  expect_null(.sem_read_basis(forge(new.env())))
  expect_null(.sem_read_basis(forge(function() 1)))
  expect_null(.sem_read_basis(forge(list("x"))))
  expect_identical(.sem_read_basis(forge(c("b", "a")))$fixed_x, c("a", "b"))
  expect_identical(.sem_read_basis(forge(NULL))$fixed_x, character())
})

# Item 8 (decision): confint() at the stored level is silent (bootstrap_mediation() already warned); a different
# level recomputes and warns when its endpoints rest on the extreme replicates.
test_that("confint() of a BootstrapResult warns only when it recomputes an extreme-endpoint interval (#711)", {
  res <- suppressWarnings(bootstrap_mediation(function(d) mean(d$y), method = "nonparametric", data = b711_data,
                                              n_boot = 30, seed = 1))
  expect_no_warning(stats::confint(res))
  expect_warning(stats::confint(res, level = 0.99), "extreme")
})
