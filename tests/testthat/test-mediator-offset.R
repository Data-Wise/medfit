# E[M | X = 0] includes the mean offset of the mediator model (#794). The oracle is predict() on
# the same fits with X set to 0, which adds the offset itself.

offset_data <- function(n = 200) {
  withr::with_seed(794, {
    d <- data.frame(X = stats::rbinom(n, 1, 0.5), C = stats::rnorm(n), o = stats::rnorm(n, 2),
                    w = stats::runif(n, 0.5, 2))
    d$G <- factor(sample(c("a", "b", "c"), n, TRUE))
    d$M <- 0.5 * d$X + 0.3 * d$C + d$o + stats::rnorm(n)
    d$M2 <- 0.4 * d$X + 0.2 * d$M + stats::rnorm(n)
    d$Y <- 0.3 * d$X + 0.4 * d$M + 0.2 * d$M2 + 0.25 * d$X * d$M + 0.1 * d$X * d$M2 + stats::rnorm(n)
    d
  })
}

at_zero <- function(model, d, w = rep(1, nrow(d))) {
  stats::weighted.mean(stats::predict(model, transform(d, X = 0)), w)
}

expect_nde <- function(x, model_m, model_y, d, w = rep(1, nrow(d))) {
  b <- stats::coef(model_y)
  want <- b[["X"]] + b[["X:M"]] * at_zero(model_m, d, w)
  testthat::expect_equal(as.numeric(nde(x)), want)
  testthat::expect_equal(as.numeric(te(x)), want + as.numeric(nie(x)))
  testthat::expect_equal(x@int_ref, b[["X:M"]] * (at_zero(model_m, d, w) - x@m_star))
}

# Standard error of an effect from numerical derivatives over the source rows.
numeric_se <- function(x, effect) {
  src <- grep("^(m[0-9]*|y)_", names(x@estimates), value = TRUE)
  g <- vapply(src, function(nm) {
    h <- 1e-5
    up <- down <- x@estimates
    up[nm] <- up[nm] + h
    down[nm] <- down[nm] - h
    (effect(up) - effect(down)) / (2 * h)
  }, numeric(1))
  sqrt(drop(g %*% x@vcov[src, src] %*% g))
}

test_that("NDE uses the mediator offset: formula term, argument, factor, weights, m_star", {
  d <- offset_data()
  y <- lm(Y ~ X * M + C, d)
  ex <- function(m, y, ...) extract_mediation(m, model_y = y, treatment = "X", mediator = "M", ...)
  for (m in list(lm(M ~ X + C + offset(o), d), glm(M ~ X + C + offset(o), data = d), lm(M ~ X + offset(o), d),
                 lm(M ~ X + G + offset(2 * o) + offset(C), d), lm(M ~ 0 + X + C + offset(o), d))) {
    expect_nde(ex(m, y), m, y, d)
    expect_nde(ex(m, y, m_star = 1.5), m, y, d)
  }
  arg <- extract_mediation(lm(M ~ X + C, d, offset = o), model_y = y, treatment = "X", mediator = "M")
  expect_nde(arg, lm(M ~ X + C + offset(o), d), y, d)
  mw <- lm(M ~ X + C + offset(o), d, weights = w)
  yw <- lm(Y ~ X * M + C, d, weights = w)
  expect_nde(ex(mw, yw), mw, yw, d, d$w)
})

test_that("fit_mediation() and rows with missing values use the offset of the fitted rows", {
  d <- offset_data()
  d$M[1:9] <- NA
  d$o[1:9] <- 50
  fit <- fit_mediation(Y ~ X * M + C, M ~ X + C + offset(o), data = d, treatment = "X", mediator = "M")
  used <- d[-(1:9), ]
  expect_nde(fit, lm(M ~ X + C + offset(o), used), lm(Y ~ X * M + C, used), used)
})

test_that("the NDE standard error uses the same mean", {
  d <- offset_data()
  m <- lm(M ~ X + C + offset(o), d)
  x <- extract_mediation(m, model_y = lm(Y ~ X * M + C, d), treatment = "X", mediator = "M")
  nde_at <- function(e) {
    e[["y_X"]] + e[["y_X:M"]] * (e[["m_(Intercept)"]] + e[["m_C"]] * mean(d$C) + mean(d$o))
  }
  expect_equal(nde_at(x@estimates), as.numeric(nde(x)))
  tt <- tidy(x)
  expect_equal(tt$std_error[tt$term == "nde"], numeric_se(x, nde_at), tolerance = 1e-6)
  # With the opt-in covariate-mean variance, the offset varies over the rows like a covariate.
  old <- options(medfit.covariate_mean_variance = TRUE)
  on.exit(options(old))
  z <- x@interaction * (coef(m)[["C"]] * d$C + d$o)
  tt <- tidy(x)
  expect_equal(tt$std_error[tt$term == "nde"]^2, numeric_se(x, nde_at)^2 + sum((z - mean(z))^2) / nrow(d)^2,
               tolerance = 1e-6)
})

test_that("the covariate-mean variance counts an offset without covariates", {
  d <- offset_data()
  m <- lm(M ~ X + offset(o), d)
  x <- extract_mediation(m, model_y = lm(Y ~ X * M, d), treatment = "X", mediator = "M")
  old <- options(medfit.covariate_mean_variance = FALSE)
  on.exit(options(old))
  se <- function() with(tidy(x), std_error[term == "nde"])
  plain <- se()
  options(medfit.covariate_mean_variance = TRUE)
  z <- x@interaction * d$o
  expect_equal(se()^2, plain^2 + sum((z - mean(z))^2) / nrow(d)^2)
})

test_that("joint effects pass a mediator offset on to later mediators", {
  d <- offset_data()
  m1 <- lm(M ~ X + C + offset(o), d)
  m2 <- lm(M2 ~ X + M + C + offset(o / 2), d)
  y <- lm(Y ~ X * M + X * M2 + C, d)
  x <- extract_mediation(m1, model_y = y, treatment = "X", mediator = c("M", "M2"), mediator_models = list(m2))
  b <- coef(y)
  m1_zero <- predict(m1, transform(d, X = 0))
  m2_zero <- predict(m2, transform(d, X = 0, M = m1_zero))
  want <- b[["X"]] + b[["X:M"]] * mean(m1_zero) + b[["X:M2"]] * mean(m2_zero)
  expect_equal(as.numeric(nde(x)), want)
  expect_equal(unname(joint_effects(x)[["nde"]]), want)
  nde_at <- function(e) joint_effects(x, e)[["nde"]]
  tt <- tidy(x)
  expect_equal(tt$std_error[tt$term == "nde"], numeric_se(x, nde_at), tolerance = 1e-6)
})

test_that("an outcome offset changes nothing here, and no offset stores nothing", {
  d <- offset_data()
  m <- lm(M ~ X + C, d)
  y <- lm(Y ~ X * M + C + offset(o), d)
  x <- extract_mediation(m, model_y = y, treatment = "X", mediator = "M")
  expect_nde(x, m, y, d)
  expect_null(attr(x@data, "medfit_mean_offset"))
})
