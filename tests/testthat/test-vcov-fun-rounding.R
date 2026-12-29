# A covariance function of the user can hide lost digits: a product Z Z' is symmetric and positive semidefinite however
# wrong Z is, so no check of the matrix itself finds it. The model's own matrix shows the near-dependence.
# Evidence: planning/EVIDENCE-bootstrap-theory-2026-12-29.md

vfr_data <- function(off, seed = 1) {
  d <- withr::with_seed(seed, {
    X <- rep(0:1, 75)
    c0 <- sample(-2:2, 150, TRUE)
    M <- 0.4 * X + 0.2 * c0 + 1 + stats::rnorm(150)
    M2 <- 0.3 * X + 0.2 * M + stats::rnorm(150)
    data.frame(X, M, M2, Y = 0.4 * M + 0.3 * M2 + 0.2 * X + 0.3 * X * M + stats::rnorm(150), day = off + c0)
  })
  d$day2 <- d$day^2
  d
}
# HC0 as users write it
vfr_hc0 <- function(m) {
  X <- stats::model.matrix(m)
  s2 <- if (inherits(m, "glm")) summary(m)$dispersion else summary(m)$sigma^2
  tcrossprod((stats::vcov(m) / s2) %*% t(X * stats::residuals(m, "response")))
}
vfr_fit <- function(off, vcov_fun = vfr_hc0, m = M ~ X + day + day2, y = Y ~ X * M + day + day2, ...) {
  d <- vfr_data(off)
  extract_mediation(stats::glm(m, data = d), model_y = stats::glm(y, data = d), treatment = "X", mediator = "M",
                    vcov_fun = vcov_fun, ...)
}
vfr_se <- function(x) {
  r <- generics::tidy(x, type = "effects")
  stats::setNames(r$std_error, r$term)
}
vfr_mark <- function(x) attr(x@vcov, "medfit_rounding")
vfr_class <- "medfit_warning_vcov_inaccurate"

test_that("a wrong matrix that looks valid is reported where it is used, and only for the effects that need it", {
  expect_no_warning(x <- vfr_fit(1e5)) # not at extraction: a refit inside a bootstrap must not warn
  expect_identical(vfr_mark(x), c("m", "y"))
  expect_warning(se <- vfr_se(x), "can be wrong: nde, te.", fixed = TRUE, class = vfr_class)
  expect_no_warning(right <- vfr_se(vfr_fit(0)))
  expect_gt(se[["nde"]] / right[["nde"]], 100) # the fault itself: without it this test shows nothing
  expect_equal(se[["nie"]], right[["nie"]], tolerance = 1e-3)
  expect_warning(.effect_se(x, "int_ref"), "can be wrong: int_ref.", fixed = TRUE, class = vfr_class)
  expect_no_warning(.effect_se(x, c("nie", "pie", "cde")))
  expect_warning(ci <- confint(x, parm = "effects"), "nde", class = vfr_class)
  # the values are kept
  expect_false(anyNA(se))
})

test_that("the parametric bootstrap warns for any statistic of a marked result, the others do not", {
  x <- vfr_fit(1e5)
  nie <- function(t) t[["a"]] * t[["b"]]
  expect_warning(bootstrap_mediation(nie, method = "parametric", mediation_data = x, n_boot = 50, seed = 1),
                 "nearly dependent covariates", class = vfr_class)
  d <- vfr_data(1e5)
  d$id <- rep(1:30, each = 5)
  refit <- function(vcov_fun) {
    function(d) {
      nie(extract_mediation(stats::glm(M ~ X + day + day2, data = d),
                            model_y = stats::glm(Y ~ X * M + day + day2, data = d),
                            treatment = "X", mediator = "M", vcov_fun = vcov_fun)@estimates)
    }
  }
  # glm() itself can fail in a resample of such data, so the default route is the reference: no replicate more is lost
  for (id in list(NULL, "id")) {
    run <- function(vcov_fun) {
      suppressWarnings(bootstrap_mediation(refit(vcov_fun), method = "nonparametric", data = d, cluster = id,
                                           n_boot = 50, seed = 1))@boot_estimates
    }
    expect_identical(run(vfr_hc0), run(stats::vcov))
  }
  expect_no_warning(refit(vfr_hc0)(d))
})

test_that("the mark names the equation, in every structure, for lm() and glm()", {
  expect_identical(vfr_mark(vfr_fit(1e5, y = Y ~ X * M)), "m")
  expect_identical(vfr_mark(vfr_fit(1e5, m = M ~ X, y = Y ~ X + M + day + day2)), "y")
  # an outcome equation alone does not touch the effects
  expect_no_warning(vfr_se(vfr_fit(1e5, m = M ~ X, y = Y ~ X * M + day + day2)))
  d <- vfr_data(1e5)
  lm_tol <- function(f, data) stats::lm(f, data = data, tol = 1e-13)
  one <- extract_mediation(lm_tol(M ~ X + day + day2, d), model_y = lm_tol(Y ~ X * M + day + day2, d), treatment = "X",
                           mediator = "M", vcov_fun = vfr_hc0)
  expect_identical(vfr_mark(one), c("m", "y"))
  for (fitter in c(stats::glm, lm_tol)) {
    several <- function(m2, structure) {
      extract_mediation(fitter(M ~ X, data = d), model_y = fitter(Y ~ X + M + M2, data = d),
                        mediator_models = list(fitter(m2, data = d)), treatment = "X", mediator = c("M", "M2"),
                        structure = structure, vcov_fun = vfr_hc0)
    }
    expect_identical(vfr_mark(several(M2 ~ X + M + day + day2, "serial")), "m2")
    expect_identical(vfr_mark(several(M2 ~ X + day + day2, "parallel")), "m2")
  }
})

test_that("nothing changes where the design is fine or the function is medfit's own", {
  expect_null(vfr_mark(vfr_fit(0)))
  expect_null(vfr_mark(vfr_fit(2018, y = Y ~ X * M)))
  for (f in list(stats::vcov, .vcov_hc3)) {
    x <- vfr_fit(1e5, f)
    expect_null(attributes(x@vcov)[["medfit_rounding"]])
    expect_named(attributes(x@vcov), c("dim", "dimnames"))
  }
  # the function is called once per model
  n <- 0
  vfr_fit(1e5, function(m) {
    n <<- n + 1
    stats::vcov(m)
  })
  expect_identical(n, 2)
})

test_that("the mark is kept in a saved result, dropped with the matrix, and not shown by vcov()", {
  x <- vfr_fit(1e5)
  f <- withr::local_tempfile(fileext = ".rds")
  saveRDS(x, f)
  expect_warning(vfr_se(readRDS(f)), "nde", class = vfr_class)
  expect_named(attributes(vcov(x)), c("dim", "dimnames"))
  y <- x
  y@vcov <- vcov(vfr_fit(0))
  expect_no_warning(vfr_se(y))
})

test_that("the limit, and models that cannot be assessed", {
  V <- function(lambda) matrix(c(1, 1 - lambda, 1 - lambda, 1), 2) # smallest eigenvalue lambda
  eps <- .Machine$double.eps
  expect_true(.nearly_dependent(V(10 * eps)))   # positive: a limit of 0 must fail here
  expect_false(.nearly_dependent(V(100 * eps)))
  scaled <- V(10 * eps) * outer(c(1e-6, 1e6), c(1e-6, 1e6))
  expect_true(.nearly_dependent(scaled))
  # a term that could not be estimated is left out, a matrix with fewer than two others is fine
  aliased <- rbind(cbind(V(10 * eps), NA), NA)
  expect_true(.nearly_dependent(aliased))
  expect_false(.nearly_dependent(matrix(1)))
  expect_false(.nearly_dependent(matrix(NA_real_, 2, 2)))
  expect_false(.nearly_dependent(NULL))
  # in a fit
  d <- vfr_data(1e5)
  d$day3 <- 2 * d$day
  x <- extract_mediation(stats::glm(M ~ X + day + day3 + day2, data = d), model_y = stats::glm(Y ~ X + M, data = d),
                         treatment = "X", mediator = "M", vcov_fun = function(m) stats::vcov(m))
  expect_identical(vfr_mark(x), "m")
})
