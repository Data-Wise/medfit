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
vfr_mark <- function(x) !is.null(attr(x@vcov, "medfit_own_vcov"))
# a valid matrix with no rounding at all: only the mark can cause a warning, on every platform
vfr_plain <- function(m) {
  nm <- names(stats::coef(m))
  `dimnames<-`(diag(0.01, length(nm)), list(nm, nm))
}
vfr_class <- "medfit_warning_vcov_inaccurate"

test_that("a wrong matrix that looks valid is reported where it is used, and only for the effects that need it", {
  expect_no_warning(x <- vfr_fit(1e5)) # not at extraction: a refit inside a bootstrap must not warn
  expect_true(vfr_mark(x))
  expect_warning(se <- vfr_se(x), "can be wrong: nde, te.", fixed = TRUE, class = vfr_class)
  expect_no_warning(right <- vfr_se(vfr_fit(0)))
  expect_gt(se[["nde"]] / right[["nde"]], 5) # the fault itself: without it this test shows nothing
  expect_equal(se[["nie"]], right[["nie"]], tolerance = 1e-3)
  # the values are kept
  expect_false(anyNA(se))
})

test_that("the mark alone causes the warning, for the effects that lose digits in the model's own matrix", {
  x <- vfr_fit(1e5, vfr_plain)
  expect_warning(vfr_se(x), "can be wrong: nde, te.", fixed = TRUE, class = vfr_class)
  expect_warning(.effect_se(x, "int_ref"), "can be wrong: int_ref.", fixed = TRUE, class = vfr_class)
  expect_no_warning(.effect_se(x, c("nie", "pie", "cde")))
  expect_warning(confint(x, parm = "effects"), "can be wrong: nde, te.", fixed = TRUE, class = vfr_class)
  expect_no_warning(vfr_se(vfr_fit(0, vfr_plain)))
  # near-dependence in the outcome model that the effects do not use
  y <- vfr_fit(1e5, vfr_plain, m = M ~ X, y = Y ~ X * M + day + day2)
  expect_true(vfr_mark(y))
  expect_no_warning(vfr_se(y))
  # a mediator far from 0, such as a time in seconds: the outcome model alone, and only through the product
  d <- vfr_data(0)
  d$M <- d$M + 5e9
  far <- extract_mediation(stats::glm(M ~ X, data = d), model_y = stats::glm(Y ~ X * M, data = d), treatment = "X",
                           mediator = "M", m_star = 5e9, vcov_fun = vfr_plain)
  expect_warning(.effect_se(far, c("nie", "cde", "nde", "te")), "can be wrong: cde, nde, te.", fixed = TRUE,
                 class = vfr_class)
  # models that a single mediator does not use change nothing
  d <- vfr_data(1e5)
  for (fitter in c(stats::glm, function(f, data) stats::lm(f, data = data, tol = 1e-13))) {
    extra <- extract_mediation(fitter(M ~ X + day + day2, data = d), model_y = fitter(Y ~ X * M, data = d),
                               treatment = "X", mediator = "M", mediator_models = list(fitter(M2 ~ X, data = d)),
                               vcov_fun = vfr_plain)
    expect_warning(vfr_se(extra), "can be wrong: nde, te.", fixed = TRUE, class = vfr_class)
  }
})

test_that("the check gives no warning of its own, so that a cluster bootstrap keeps its replicates", {
  d <- vfr_data(0)
  d$M <- d$X + d$day # a perfect fit: summary.lm() warns
  d$id <- rep(1:30, each = 5)
  fit <- function(d) {
    extract_mediation(stats::lm(M ~ X + day, data = d), model_y = stats::lm(Y ~ X + M, data = d), treatment = "X",
                      mediator = "M", vcov_fun = vfr_plain)
  }
  expect_no_warning(fit(d))
  expect_no_warning(b <- bootstrap_mediation(function(d) fit(d)@a_path, method = "nonparametric", data = d,
                                             cluster = "id", n_boot = 50, seed = 1))
  expect_length(b@boot_estimates, 50L)
})

test_that("the parametric bootstrap warns for any statistic of a marked result, the others do not", {
  x <- vfr_fit(1e5, vfr_plain)
  nie <- function(t) t[["a"]] * t[["b"]]
  expect_warning(bootstrap_mediation(nie, method = "parametric", mediation_data = x, n_boot = 50, seed = 1),
                 "terms of a model are nearly dependent", class = vfr_class)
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

test_that("every structure is marked with the matrices of its models, for lm() and glm()", {
  d <- vfr_data(1e5)
  lm_tol <- function(f, data) stats::lm(f, data = data, tol = 1e-13)
  boot <- function(x) {
    bootstrap_mediation(function(t) t[["c_prime"]], method = "parametric", mediation_data = x, n_boot = 50, seed = 1)
  }
  for (fitter in c(stats::glm, lm_tol)) {
    m <- fitter(M ~ X + day + day2, data = d)
    y <- fitter(Y ~ X + M + M2, data = d)
    near <- fitter(M2 ~ X + M + day + day2, data = d)
    one <- function(outcome) {
      extract_mediation(m, model_y = fitter(outcome, data = d), treatment = "X", mediator = "M", vcov_fun = vfr_plain)
    }
    several <- function(m2, structure) {
      extract_mediation(fitter(M ~ X, data = d), model_y = y, mediator_models = list(m2), treatment = "X",
                        mediator = c("M", "M2"), structure = structure, vcov_fun = vfr_plain)
    }
    objects <- list(
      one(Y ~ X + M),
      one(Y ~ X * M),
      several(near, "serial"),
      several(fitter(M2 ~ X + day + day2, data = d), "parallel")
    )
    for (x in objects) {
      expect_true(vfr_mark(x))
      expect_warning(boot(x), class = vfr_class)
      expect_named(attributes(vcov(x)), c("dim", "dimnames"))
    }
    # the rows of the kept matrix are those of `@vcov`, the aliases included
    own <- attr(objects[[3]]@vcov, "medfit_own_vcov")
    expect_identical(dimnames(own), dimnames(objects[[3]]@vcov))
    rows <- paste0("m2_", names(stats::coef(near)))
    expect_equal(unname(own[rows, rows]), unname(stats::vcov(near)))
    expect_equal(own["d1", "d1"], stats::vcov(near)["M", "M"])
    expect_equal(own["b", "c_prime"], stats::vcov(y)["M2", "X"])
  }
})

test_that("nothing changes where the design is fine or the function is medfit's own", {
  expect_false(vfr_mark(vfr_fit(0)))
  expect_false(vfr_mark(vfr_fit(0, y = Y ~ X * M)))
  for (f in list(stats::vcov, .vcov_hc3, .regmedint_model_vcov)) {
    x <- vfr_fit(1e5, f)
    expect_named(attributes(x@vcov), c("dim", "dimnames"))
  }
  # a function whose matrices have equal rows cannot confuse the rows of the kept matrix
  zero <- function(m) `[<-`(vfr_plain(m), 1:2, , 0)
  x <- vfr_fit(1e5, function(m) t(`[<-`(t(zero(m)), 1:2, , 0)))
  expect_equal(attr(x@vcov, "medfit_own_vcov"), vfr_fit(1e5, stats::vcov)@vcov)
  # the function is called once per model
  n <- 0
  vfr_fit(1e5, function(m) {
    n <<- n + 1
    stats::vcov(m)
  })
  expect_identical(n, 2)
})

test_that("the mark is kept in a saved result and dropped with the matrix; an older result has none", {
  x <- vfr_fit(1e5, vfr_plain)
  f <- withr::local_tempfile(fileext = ".rds")
  saveRDS(x, f)
  expect_warning(vfr_se(readRDS(f)), "nde", class = vfr_class)
  y <- x
  y@vcov <- vcov(x)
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
  expect_true(vfr_mark(x))
})
