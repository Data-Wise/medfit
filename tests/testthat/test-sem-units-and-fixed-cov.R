# fit_sem() must not depend on the units of the data, and must fit a covariance fixed above its start variances.
# 0.30.0 gave NA standard errors for Y x 10,000 and stopped for `M1 ~~ 2*M2`. The oracle is lavaan, and the same fit in
# other units.
skip_on_cran()

uf_data <- function(seed = 5L, n = 300L) {
  set.seed(seed)
  X <- rnorm(n)
  U <- rnorm(n)
  M <- 0.4 * X + 0.6 * U + 0.8 * matrix(rnorm(3L * n), n)
  data.frame(X, M1 = M[, 1L], M2 = M[, 2L], M3 = M[, 3L], Y = 0.2 * X + 0.3 * rowSums(M) + rnorm(n))
}

uf_two <- function(line) paste("M1 ~ X\nM2 ~ X\nY ~ X + M1 + M2", line, sep = "\n")
uf_se <- function(fit) sqrt(diag(vcov(fit)))

test_that("standard errors follow the units, for every kind and with constraints", {
  d <- uf_data()
  units <- list(c(Y = 1e4), c(Y = 1e6), c(M1 = 1e-3), c(X = 1e-4, M2 = 1e4))
  paths <- c("M1~X", "M2~X", "Y~X", "Y~M1", "Y~M2")
  settings <- list(
    model = list(), sandwich = list(se_type = "sandwich"), expected = list(information = "expected"),
    MLR = list(estimator = "MLR"), MLF = list(estimator = "MLF"), MLM = list(estimator = "MLM"),
    free_x = list(fixed_x = FALSE), covariance = list(meanstructure = FALSE)
  )
  for (nm in names(settings)) {
    fit <- function(data) do.call(fit_sem, c(list(uf_two("M1 ~~ M2"), data), settings[[nm]]))
    ref <- fit(d)
    for (u in units) {
      k <- stats::setNames(rep(1, 4L), c("X", "M1", "M2", "Y"))
      k[names(u)] <- u
      other <- d
      for (v in names(u)) other[[v]] <- other[[v]] * u[[v]]
      now <- expect_no_warning(fit(other))
      ends <- strsplit(paths, "~", fixed = TRUE)
      ratio <- vapply(ends, function(e) k[[e[1L]]] / k[[e[2L]]], numeric(1))
      expect_equal(uf_se(now)[paths], uf_se(ref)[paths] * ratio, tolerance = 1e-5, info = paste(nm, names(u)[1L]))
      if (nm == "MLR") {
        expect_equal(glance(now)$scaling_factor, glance(ref)$scaling_factor, tolerance = 1e-6)
      }
    }
  }
  # an active equality goes through the projected covariance
  equal <- "M1 ~ a*X\nM2 ~ a*X\nY ~ X + M1 + M2\nM1 ~~ M2"
  big <- transform(d, Y = Y * 1e5)
  ref <- uf_se(fit_sem(equal, d))
  now <- uf_se(fit_sem(equal, big))
  expect_equal(now[["a"]], ref[["a"]], tolerance = 1e-5)
  expect_equal(now[["Y~X"]], 1e5 * ref[["Y~X"]], tolerance = 1e-5)
})

test_that("a model that is not identified is still refused in every unit", {
  d <- uf_data()
  arrow <- "M1 ~ X\nM2 ~ X + M1 + C\nY ~ X + M1 + M2\nM1 ~~ M2"
  d$C <- rnorm(nrow(d))
  for (k in c(1, 1e4)) {
    expect_error(fit_sem(arrow, transform(d, M1 = M1 * k)), "singular|not positive definite|no start converged")
  }
})

test_that("a covariance fixed above the start variances is fitted, and equals lavaan", {
  skip_if_not_installed("lavaan")
  d <- uf_data()
  for (cov in c(0.8, 2, 5, 30, -0.9, -2)) {
    line <- paste0("M1 ~~ ", cov, "*M2")
    fit <- expect_no_warning(fit_sem(uf_two(line), d))
    ref <- suppressWarnings(lavaan::sem(uf_two(line), d, meanstructure = TRUE)) # its own start is impossible
    expect_true(lavaan::lavInspect(ref, "converged"))
    expect_equal(glance(fit)$chisq, unname(lavaan::fitMeasures(ref, "chisq")), tolerance = 1e-6, info = line)
    same <- intersect(names(coef(fit)), names(lavaan::coef(ref)))
    expect_gte(length(same), 10L)
    expect_equal(coef(fit)[same], unclass(lavaan::coef(ref))[same], tolerance = 1e-4, ignore_attr = TRUE, info = line)
  }
  # other units, a mediator with the outcome, and exogenous variables
  big <- transform(d, M1 = 1000 * M1)
  expect_equal(glance(fit_sem(uf_two("M1 ~~ 2000*M2"), big))$chisq, glance(fit_sem(uf_two("M1 ~~ 2*M2"), d))$chisq,
               tolerance = 1e-6)
  for (model in c("M1 ~ X\nM2 ~ X\nM1 ~~ 3*M2", "Y ~ X + M1\nX ~~ 4*M1")) {
    ref <- suppressWarnings(lavaan::sem(model, d, meanstructure = TRUE, fixed.x = FALSE))
    expect_equal(glance(fit_sem(model, d, fixed_x = FALSE))$chisq, unname(lavaan::fitMeasures(ref, "chisq")),
                 tolerance = 1e-6)
  }
})

test_that("three mediators with large fixed covariances reach a point where lavaan stays", {
  skip_if_not_installed("lavaan")
  d <- uf_data()
  base <- "M1 ~ X\nM2 ~ X\nM3 ~ X\nY ~ X + M1 + M2 + M3"
  for (v in list(c(2, 2, 2), c(1, -1, 1), c(-1, -1, -1))) {
    model <- paste(base, sprintf("M1 ~~ %g*M2 + %g*M3\nM2 ~~ %g*M3", v[1L], v[2L], v[3L]), sep = "\n")
    fit <- expect_no_warning(fit_sem(model, d))
    pt <- lavaan::parTable(suppressWarnings(lavaan::sem(model, d, meanstructure = TRUE, do.fit = FALSE)))
    name <- paste0(pt$lhs, pt$op, pt$rhs)
    pt$ustart <- ifelse(pt$free > 0L, coef(fit)[name], pt$ustart)
    pt$est <- pt$start <- pt$se <- NULL
    ref <- lavaan::lavaan(pt, d, meanstructure = TRUE)
    expect_true(lavaan::lavInspect(ref, "converged"))
    expect_equal(glance(fit)$chisq, unname(lavaan::fitMeasures(ref, "chisq")), tolerance = 1e-6)
  }
})

test_that("two-level fits have both corrections", {
  set.seed(8)
  g <- rep(1:80, each = 6)
  level2 <- function() rnorm(80)[g]
  X <- level2() + rnorm(480)
  u <- list(level2(), rnorm(480))
  d <- data.frame(g, X, M1 = 0.4 * X + u[[1L]] + u[[2L]] + level2() / 2, M2 = 0.3 * X + u[[1L]] + u[[2L]] + rnorm(480))
  model <- "level: 1\nM1 ~ X\nM2 ~ X\nM1 ~~ %s\nlevel: 2\nM1 ~ X\nM2 ~ X\nM1 ~~ %s"
  fit <- function(within, between, data = d) {
    suppressMessages(fit_sem(sprintf(model, within, between), data, cluster = "g"))
  }
  ref <- fit("M2", "M2")
  now <- expect_no_warning(fit("M2", "M2", transform(d, M1 = 1e5 * M1)))
  expect_equal(uf_se(now)[1L], 1e5 * uf_se(ref)[1L], tolerance = 1e-4)
  skip_if_not_installed("lavaan")
  fixed <- fit("2.5*M2", "2*M2")
  oracle <- suppressWarnings(lavaan::sem(sprintf(model, "2.5*M2", "2*M2"), d, cluster = "g", fixed.x = FALSE))
  expect_equal(as.numeric(logLik(fixed)), as.numeric(lavaan::fitMeasures(oracle, "logl")), tolerance = 1e-7)
})

test_that("an impossible covariance matrix still fails, and other starts do not move", {
  d <- uf_data()
  impossible <- uf_two("M1 ~~ 1*M1\nM2 ~~ 1*M2\nM1 ~~ 2*M2")
  expect_error(suppressWarnings(fit_sem(impossible, d)), "not positive definite")
  ram <- function(model) fit_sem(model, d)@internals$ram
  smp_start <- function(model) {
    r <- ram(model)
    r$has_mean <- FALSE
    .sem_start_above_fixed(stats::setNames(rep(0.5, r$q), r$par_names), r)
  }
  expect_true(all(smp_start(uf_two("M1 ~~ M2")) == 0.5))
  raised <- smp_start(uf_two("M1 ~~ 2*M2"))
  expect_identical(names(raised)[raised != 0.5], c("M1~~M1", "M2~~M2"))
  expect_true(all(raised[raised != 0.5] > 2))
})
