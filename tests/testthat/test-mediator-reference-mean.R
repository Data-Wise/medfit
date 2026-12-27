# mediator_reference_mean() (#820): E[M | X = 0] as weights on `@estimates` plus a constant.
#
# Three checks per design: against the prediction of the mediator model at no treatment (an oracle that does not use
# medfit's covariate means), against the fit's own NDE and total effect, and against its delta-method SE of the NDE,
# which needs the weights to be on the right rows of `@vcov`.

ref_data <- function(n = 240, seed = 820) {
  set.seed(seed)
  d <- data.frame(X = rep(0:1, length.out = n), C = rnorm(n, 2), G = factor(rep(c("a", "b", "c"), length.out = n)),
                  w = runif(n, 0.2, 3), off = rnorm(n, 1.5, 0.4))
  d$M <- 1 + 0.5 * d$X + 0.4 * d$C + 0.6 * (d$G == "b") + d$off + rnorm(n)
  d$Y <- 0.2 + 0.3 * d$X + 0.4 * d$M + 0.35 * d$X * d$M + 0.2 * d$C + rnorm(n)
  d$XM <- d$X * d$M
  d
}

ref_value <- function(x) {
  ref <- mediator_reference_mean(x)
  sum(ref$weights * x@estimates[names(ref$weights)]) + ref$constant
}

# (Weighted) mean prediction with the treatment set to 0
predicted_at_0 <- function(model, d, w = NULL) {
  p <- stats::predict(model, transform(d, X = 0))
  if (is.null(w)) mean(p) else stats::weighted.mean(p, w)
}

expect_reference_mean <- function(x, oracle) {
  ref <- mediator_reference_mean(x)
  # Not NULL first: a wrong weight makes the accessor return NULL
  testthat::expect_named(ref, c("weights", "constant"))
  if (is.null(ref)) return(invisible())
  nms <- names(ref$weights)
  testthat::expect_type(ref$weights, "double")
  testthat::expect_length(ref$constant, 1L)
  for (nm in nms) {
    testthat::expect_identical(sum(names(x@estimates) == nm), 1L, info = nm)
    testthat::expect_identical(sum(rownames(x@vcov) == nm), 1L, info = nm)
    testthat::expect_identical(sum(colnames(x@vcov) == nm), 1L, info = nm)
  }
  est <- x@estimates
  m_ref <- ref_value(x)
  nde <- est[["c_prime"]] + est[["theta3"]] * m_ref
  testthat::expect_equal(m_ref, oracle, tolerance = 1e-7)
  testthat::expect_equal(nde, as.numeric(nde(x)), tolerance = 1e-10)
  testthat::expect_equal(nde + est[["a"]] * (est[["b"]] + est[["theta3"]]), as.numeric(te(x)), tolerance = 1e-10)

  g <- stats::setNames(numeric(length(est)), names(est))
  g[["c_prime"]] <- 1
  g[["theta3"]] <- m_ref
  g[nms] <- est[["theta3"]] * ref$weights
  testthat::expect_equal(sqrt(drop(g %*% x@vcov %*% g)), unname(.effect_se(x, "nde")), tolerance = 1e-8)
}

extract_lm <- function(fm, fy, ...) extract_mediation(fm, model_y = fy, treatment = "X", mediator = "M", ...)
extract_sem_xm <- function(fit, ...) {
  extract_mediation(fit, treatment = "X", mediator = "M", outcome = "Y", interaction = "XM", ...)
}

test_that("lm and gaussian glm: the weights give m_ref, the NDE, the total effect and the SE", {
  d <- ref_data()
  fy <- lm(Y ~ X * M + C, d)
  fm <- lm(M ~ X + C, d)
  x <- extract_lm(fm, fy)
  expect_reference_mean(x, predicted_at_0(fm, d))
  expect_identical(mediator_reference_mean(x), list(weights = c(b0 = 1, m_C = mean(d$C)), constant = 0))

  gm <- glm(M ~ X + C, data = d)
  expect_reference_mean(extract_lm(gm, glm(Y ~ X * M + C, data = d)), predicted_at_0(gm, d))
  expect_reference_mean(
    fit_mediation(Y ~ X * M + C, M ~ X + C, data = d, treatment = "X", mediator = "M"), predicted_at_0(fm, d)
  )
})

test_that("factor and transformed covariates, a treatment-by-covariate term and rows with missing values", {
  d <- ref_data()
  fy <- lm(Y ~ X * M + C, d)
  fm <- lm(M ~ X + G + exp(C / 4), d)
  x <- extract_lm(fm, fy)
  expect_reference_mean(x, predicted_at_0(fm, d))
  expect_named(mediator_reference_mean(x)$weights, c("b0", "m_Gb", "m_Gc", "m_exp(C/4)"))

  fm <- lm(M ~ X * C, d)
  x <- suppressWarnings(extract_lm(fm, fy))
  expect_reference_mean(x, predicted_at_0(fm, d))
  expect_identical(mediator_reference_mean(x)$weights[["m_X:C"]], 0)

  d$C[1:15] <- NA
  fm <- lm(M ~ X + C, d)
  used <- d[!is.na(d$C), ]
  expect_reference_mean(extract_lm(fm, lm(Y ~ X * M + C, d), data = d), predicted_at_0(fm, used))
})

test_that("weights and offsets are part of the mean", {
  d <- ref_data()
  fy <- lm(Y ~ X * M + C, d, weights = w)
  fm <- lm(M ~ X + C, d, weights = w)
  x <- extract_lm(fm, fy)
  expect_reference_mean(x, predicted_at_0(fm, d, d$w))
  # The weighted and the plain mean differ, so an unweighted one would fail
  expect_gt(abs(weighted.mean(d$C, d$w) - mean(d$C)), 1e-3)

  fm <- lm(M ~ X + C + offset(off), d)
  x <- extract_lm(fm, lm(Y ~ X * M + C, d))
  expect_reference_mean(x, predicted_at_0(fm, d))
  expect_equal(mediator_reference_mean(x)$constant, mean(d$off))

  fm <- lm(M ~ X + C + offset(off), d, weights = w)
  x <- extract_lm(fm, fy)
  expect_reference_mean(x, predicted_at_0(fm, d, d$w))
  expect_equal(mediator_reference_mean(x)$constant, weighted.mean(d$off, d$w))
})

test_that("no covariates and no intercept", {
  d <- ref_data()
  fy <- lm(Y ~ X * M, d)
  x <- extract_lm(lm(M ~ X, d), fy)
  expect_reference_mean(x, mean(d$M[d$X == 0]))
  expect_identical(mediator_reference_mean(x), list(weights = c(b0 = 1), constant = 0))

  fm <- lm(M ~ 0 + X + C, d)
  x <- extract_lm(fm, fy)
  expect_reference_mean(x, predicted_at_0(fm, d))
  expect_named(mediator_reference_mean(x)$weights, "m_C")

  empty <- stats::setNames(numeric(0), character(0))
  x <- extract_lm(lm(M ~ 0 + X, d), fy)
  expect_reference_mean(x, 0)
  expect_identical(mediator_reference_mean(x), list(weights = empty, constant = 0))
  x <- extract_lm(lm(M ~ 0 + X + offset(off), d), fy)
  expect_reference_mean(x, mean(d$off))
  expect_identical(mediator_reference_mean(x)$weights, empty)
})

test_that("a treatment coded 0/2: the mean at 0 and the contrast 0 to 1", {
  d <- ref_data()
  d$X <- 2 * d$X
  fm <- lm(M ~ X + C, d)
  expect_reference_mean(extract_lm(fm, lm(Y ~ X * M + C, d)), predicted_at_0(fm, d))
})

test_that("m_star changes neither the result nor the NDE and the total effect", {
  d <- ref_data()
  fm <- lm(M ~ X + C, d)
  fy <- lm(Y ~ X * M + C, d)
  x0 <- extract_lm(fm, fy)
  x3 <- extract_lm(fm, fy, m_star = 3)
  expect_reference_mean(x3, predicted_at_0(fm, d))
  expect_identical(mediator_reference_mean(x3), mediator_reference_mean(x0))
  expect_equal(x3@nde, x0@nde)
  expect_gt(abs(x3@cde - x0@cde), 0.1)
})

test_that("lavaan: labeled parameters, fixed.x = FALSE, sampling weights and a fixed intercept", {
  skip_if_not_installed("lavaan")
  d <- ref_data()
  oracle <- predicted_at_0(lm(M ~ X + C, d), d)
  plain <- "M ~ X + C\nY ~ X + M + XM + C"
  labeled <- "M ~ aa*X + g*C\nM ~ b0*1\nY ~ cc*X + bb*M + t3*XM + C"
  fit <- function(model, ...) lavaan::sem(model, d, meanstructure = TRUE, ...)

  expect_reference_mean(extract_sem_xm(fit(plain)), oracle)
  expect_reference_mean(extract_sem_xm(fit(labeled)), oracle)
  expect_reference_mean(extract_sem_xm(fit(plain, fixed.x = FALSE)), oracle)
  expect_reference_mean(extract_sem_xm(fit("M ~ X\nY ~ X + M + XM")), mean(d$M[d$X == 0]))

  x <- extract_sem_xm(suppressWarnings(fit(plain, sampling.weights = "w")))
  expect_reference_mean(x, predicted_at_0(lm(M ~ X + C, d, weights = w), d, d$w))

  x <- extract_sem_xm(fit("M ~ X + C + 0*1\nY ~ X + M + XM + C"))
  expect_reference_mean(x, predicted_at_0(lm(M ~ 0 + X + C, d), d))
})

test_that("a sem engine fit gives the reference mean", {
  d <- ref_data()
  fit <- suppressWarnings(fit_sem("M ~ X + C\nY ~ X + M + X:M + C", d))
  x <- extract_mediation(fit, treatment = "X", mediator = "M")
  expect_reference_mean(x, predicted_at_0(lm(M ~ X + C, d), d))
})

test_that("regmedint with a linear outcome, also at given covariate values", {
  skip_if_not_installed("regmedint")
  d <- ref_data()
  fm <- lm(M ~ X + C, d)
  fit <- function(formula_y = Y ~ X * M + C, formula_m = M ~ X + C, ...) {
    fit_mediation(formula_y, formula_m, data = d, treatment = "X", mediator = "M", engine = "regmedint", ...)
  }
  expect_reference_mean(fit(), predicted_at_0(fm, d))
  expect_reference_mean(fit(m_star = 2), predicted_at_0(fm, d))
  expect_reference_mean(fit(Y ~ X * M, M ~ X), mean(d$M[d$X == 0]))

  x <- fit(engine_args = list(c_cond = 0.5))
  expect_reference_mean(x, predict(fm, data.frame(X = 0, C = 0.5))[[1L]])
  expect_identical(mediator_reference_mean(x)$weights, c(b0 = 1, m_C = 0.5))
})

test_that("NULL for a nonlinear model or standardized estimates", {
  d <- ref_data()
  d$B <- as.integer(d$Y > median(d$Y))
  skip_if_not_installed("lavaan")
  model <- "M ~ X + C\nY ~ X + M + XM + C"
  x <- extract_sem_xm(lavaan::sem(model, d, meanstructure = TRUE), standardized = TRUE)
  expect_null(mediator_reference_mean(x))
  ordered_fit <- lavaan::sem("M ~ X + C\nB ~ X + M + XM + C", d, ordered = "B", meanstructure = TRUE)
  x <- extract_mediation(ordered_fit, treatment = "X", mediator = "M", outcome = "B", interaction = "XM")
  expect_null(mediator_reference_mean(x))

  skip_if_not_installed("regmedint")
  fit <- function(data) {
    fit_mediation(B ~ X * M + C, M ~ X + C, data = data, treatment = "X", mediator = "M", engine = "regmedint",
                  family_y = binomial())
  }
  expect_null(mediator_reference_mean(fit(d)))
  # The data of a linear fit carry its record, which must not survive in the next object
  linear <- extract_lm(lm(M ~ X + C, d), lm(Y ~ X * M + C, d), data = d)
  expect_false(is.null(mediator_reference_mean(linear)))
  x <- fit(linear@data)
  # Near theta3 = 0 the comparison with the NDE cannot tell the models apart
  expect_null(attr(x@data, "medfit_reference_mean"))
  expect_null(mediator_reference_mean(x))
})

test_that("NULL when a name occurs twice", {
  skip_if_not_installed("lavaan")
  fit <- lavaan::sem("M ~ X + C + b0*1\nY ~ X + M + XM + C + b0*1", ref_data())
  x <- extract_sem_xm(fit)
  expect_identical(sum(names(x@estimates) == "b0"), 2L)
  expect_null(mediator_reference_mean(x))

  # In the estimates only, and in each dimname of the covariance only
  d <- ref_data()
  x <- extract_lm(lm(M ~ X + C, d), lm(Y ~ X * M + C, d))
  twice <- x
  names(twice@estimates)[1L] <- "b0"
  expect_null(mediator_reference_mean(twice))
  for (i in 1:2) {
    twice <- x
    v <- twice@vcov
    dimnames(v)[[i]][1L] <- "b0"
    twice@vcov <- v
    expect_null(mediator_reference_mean(twice))
  }
})

test_that("NULL when the object no longer holds what is needed, and for one built by hand", {
  d <- ref_data()
  x <- extract_lm(lm(M ~ X + C, d), lm(Y ~ X * M + C, d))
  expect_false(is.null(mediator_reference_mean(x)))

  no_data <- x
  no_data@data <- NULL
  expect_null(mediator_reference_mean(no_data))
  other_data <- x
  other_data@data <- d
  expect_null(mediator_reference_mean(other_data))
  # `b` is part of the total effect only
  for (nm in c("b0", "m_C", "c_prime", "a", "b", "theta3")) {
    edited <- x
    edited@estimates[[nm]] <- edited@estimates[[nm]] * (1 + 1e-5)
    expect_null(mediator_reference_mean(edited), info = nm)
  }
  # The same with an outcome in very small units
  small <- extract_lm(lm(M ~ X + C, d), lm(I(1e-9 * Y) ~ X * M + C, d))
  expect_false(is.null(mediator_reference_mean(small)))
  small@estimates[["b0"]] <- small@estimates[["b0"]] + 1
  expect_null(mediator_reference_mean(small))
  missing_value <- x
  missing_value@estimates[["m_C"]] <- NA_real_
  expect_null(mediator_reference_mean(missing_value))

  by_hand <- InteractionMediationData(
    a_path = 0.5, b_path = 0.3, c_prime = 0.1, interaction = 0.2, cde = 0.1, int_ref = 0.04, int_med = 0.10,
    pie = 0.15, nde = 0.14, nie = 0.25, total_effect = 0.39, m_star = 0,
    estimates = c(a = 0.5, b = 0.3, c_prime = 0.1, theta3 = 0.2), vcov = diag(0.01, 4),
    treatment = "X", mediator = "M", outcome = "Y", mediator_predictors = "X",
    outcome_predictors = c("X", "M", "X:M"), n_obs = 200L, converged = TRUE, source_package = "medfit"
  )
  expect_null(mediator_reference_mean(by_hand))
})

test_that("another class is an error, not NULL", {
  d <- ref_data()
  simple <- extract_lm(lm(M ~ X + C, d), lm(Y ~ X + M + C, d))
  expect_error(mediator_reference_mean(simple), "must be an InteractionMediationData object")
  expect_error(mediator_reference_mean(list()), "must be an InteractionMediationData object")
})

test_that("NULL with the data of another extraction, also for a small product coefficient or outcome", {
  d <- ref_data()
  other <- transform(d, C = C + 10)
  noise <- d$Y - 0.4 * d$M
  outcomes <- list(1e3 * d$X + d$M + 1e-6 * d$X * d$M + 1e-7 * noise, 1e-9 * d$Y)
  for (i in seq_along(outcomes)) {
    d$Y <- other$Y <- outcomes[[i]]
    x <- extract_lm(lm(M ~ X + C, d), lm(Y ~ X * M + C, d))
    y <- extract_lm(lm(M ~ X + C, other), lm(Y ~ X * M + C, other))
    expect_false(is.null(mediator_reference_mean(x)), info = as.character(i))
    x@data <- y@data
    expect_null(mediator_reference_mean(x), info = as.character(i))
  }
})
