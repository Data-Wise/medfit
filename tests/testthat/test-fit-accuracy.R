# Internal check of the accuracy of a stored lm()/glm() fit (.fit_accuracy(), .fit_accuracy_joint()).
# Spec: planning/specs/SPEC-recover-lost-effect-variance-2026-12-29.md, 3.2 and 5.
# Expected values come from centered fits and exact reparametrizations, never from the functions under test.

# The sum of the five terms; never 0 for a check that did not run
delta <- function(model, hc3 = FALSE) {
  acc <- .fit_accuracy(model, hc3)
  stopifnot(!is.null(acc))
  sum(acc)
}
terms_of <- c("signal", "design", "score", "weights", "hc3")

# Standard error of g'b from the stored R factor of a full-rank fit: sigma * ||R^-T g||
se_from_r <- function(m, g) {
  p <- m$qr$pivot
  w <- if (is.null(m$weights)) 1 else m$weights
  s <- sqrt(sum(w * m$residuals^2) / m$df.residual)
  s * sqrt(sum(backsolve(qr.R(m$qr), g[p], transpose = TRUE)^2))
}

# Largest error of the raw fit against the centered fit: estimates in standard errors, and relative in the SE itself
true_error <- function(raw, centered, contrasts) {
  max(vapply(contrasts, function(k) {
    se <- se_from_r(centered, k$centered)
    c(abs(sum(k$raw * coef(raw)) - sum(k$centered * coef(centered))) / se, abs(se_from_r(raw, k$raw) / se - 1))
  }, numeric(2)))
}

# v = c0 + shift: the raw coefficients of v, v^2 map to those of the centered covariate
square_contrasts <- function(shift) {
  k <- function(raw, centered) list(raw = raw, centered = centered)
  list(
    k(c(0, 1, 0, 0), c(0, 1, 0, 0)), k(c(0, 0, 0, 1), c(0, 0, 0, 1)),
    k(c(0, 0, 1, 2 * shift), c(0, 0, 1, 0)), k(c(1, 0, shift, shift^2), c(1, 0, 0, 0))
  )
}

# Three chained predictors: u = 1 + h z and v = z + h q, so (1, X, u, v) spans (1, X, z, q) exactly
chain_data <- function(h, n = 256, seed = 314) {
  set.seed(seed)
  x <- rbinom(n, 1, 0.5)
  z <- sample(-2:2, n, TRUE)
  q <- sample(-2:2, n, TRUE)
  data.frame(x = x, z = z, q = q, u = 1 + h * z, v = z + h * q, m = 1 + x + z + q + rnorm(n))
}

chain_contrasts <- function(h) {
  k <- function(raw, centered) list(raw = raw, centered = centered)
  list(
    k(c(0, 1, 0, 0), c(0, 1, 0, 0)), k(c(0, 0, 0, h), c(0, 0, 0, 1)),
    k(c(1, 0, 1, 0), c(1, 0, 0, 0)), k(c(0, 0, h, 1), c(0, 0, 1, 0))
  )
}

example_data <- function(n = 80, seed = 1) {
  set.seed(seed)
  d <- data.frame(
    x = rbinom(n, 1, 0.5), z = rnorm(n), f = factor(sample(c("a", "b", "c"), n, TRUE)), w = rexp(n), o = rnorm(n)
  )
  d$y <- 1 + d$x + d$z + as.integer(d$f) + rnorm(n)
  d
}

test_that("the value is a named sum of five terms and hc3 is zero unless asked for", {
  a <- glm(y ~ x + z, data = example_data())
  acc <- .fit_accuracy(a)
  expect_named(acc, terms_of)
  expect_true(all(is.finite(acc)) && all(acc >= 0))
  expect_identical(acc[["hc3"]], 0)
  expect_identical(acc[["weights"]], 0)
  expect_gt(.fit_accuracy(a, hc3 = TRUE)[["hc3"]], 0)
  expect_lt(delta(a, hc3 = TRUE), 1e-8)
})

test_that("signal and HC3 terms agree with the hand calculation for an intercept-only fit", {
  # y = (0, 0, 3): b = 1, e = (-1, -1, 2), sigma = sqrt(3), h = 1/3, D = 1.5 e, S = sqrt(4.5)
  # sizes (1, 1, 4); a fitted value is off by sqrt(h) sigma signal = signal; all in units of eps
  d <- data.frame(y = c(0, 0, 3), w = 4, o = 2)
  eps <- .Machine$double.eps
  signal <- sqrt(3) + 1
  for (a in list(lm(y ~ 1, data = d), glm(y ~ 1, data = d), lm(y ~ 1, data = d, weights = w))) {
    expect_equal(.fit_accuracy(a)[["signal"]] / eps, signal, tolerance = 1e-8)
    # the score is rounding here, about one eps
    dd <- 1.5 * (c(1, 1, 4) + signal + .fit_accuracy(a)[["score"]] / eps) + 2.25 * c(1, 1, 2)
    acc <- .fit_accuracy(a, hc3 = TRUE)
    expect_equal(acc[["signal"]] / eps, signal * sqrt(3 / 4.5), tolerance = 1e-8)
    expect_equal(acc[["hc3"]] / eps, sqrt(sum(dd^2) / 3 / 4.5), tolerance = 1e-8)
  }
  # offset 2: b = -1, so ||o|| = 2 sqrt(3) and |b| ||1|| = sqrt(3) join ||y|| = 3
  a <- lm(y ~ 1, data = d, offset = o)
  expect_equal(.fit_accuracy(a)[["signal"]] / eps, sqrt(3) + 3, tolerance = 1e-8)
})

# ---- counterexamples, each on the stated side of 0.01 ----

test_that("a strong quadratic effect at a large offset is above the limit", {
  set.seed(9)
  n <- 400
  d <- data.frame(x = rbinom(n, 1, 0.5), z = sample(-7:7, n, TRUE))
  noise <- rnorm(n)
  d$u <- d$z + 1e5
  d$m <- 2 + 0.5 * d$x + 1e5 * (d$z^2 - mean(d$z^2)) + noise
  a <- glm(m ~ x + u + I(u^2), data = d)
  expect_identical(a$rank, 4L)
  expect_gt(delta(a), 0.01)
  d$m <- 2 + 0.5 * d$x + noise
  expect_lt(delta(glm(m ~ x + u + I(u^2), data = d)), 0.01)
})

test_that("chained predictors are above the limit at h = 2^-27 and below it at h = 2^-14", {
  lost <- glm(m ~ x + u + v, data = chain_data(2^-27))
  kept <- glm(m ~ x + u + v, data = chain_data(2^-14))
  expect_identical(c(lost$rank, kept$rank), c(4L, 4L))
  expect_gt(delta(lost), 0.01)
  expect_lt(delta(kept), 0.01)
})

test_that("an offset of 2^52 is above the limit through the signal term", {
  d <- data.frame(x = rep(0:1, each = 100), o = 2^52)
  d$m <- d$o + 2 * (seq_len(200) %% 4 == 0) + 2 * d$x
  acc <- .fit_accuracy(glm(m ~ x + offset(o), data = d))
  expect_gt(acc[["signal"]], 0.01)
  d$o <- 2^30
  d$m <- d$o + 2 * (seq_len(200) %% 4 == 0) + 2 * d$x
  expect_lt(delta(glm(m ~ x + offset(o), data = d)), 0.01)
})

test_that("one weight of 1e10 is above the limit under HC3 only", {
  set.seed(24)
  d <- data.frame(x = rep(0:1, each = 100), w = 1)
  d$m <- 1e7 + d$x + rnorm(200)
  d$w[1] <- 1e10
  a <- glm(m ~ x, weights = w, data = d)
  expect_gt(delta(a, hc3 = TRUE), 0.01)
  expect_lt(delta(a), 0.01)
  d$w[1] <- 1e4
  expect_lt(delta(glm(m ~ x, weights = w, data = d), hc3 = TRUE), 0.01)
})

test_that("a row with leverage 1 gives Inf under HC3", {
  set.seed(2)
  d <- data.frame(x = rnorm(30), only = c(1, rep(0, 29)))
  d$y <- d$x + rnorm(30)
  a <- lm(y ~ x + only, data = d)
  expect_identical(.fit_accuracy(a, hc3 = TRUE)[["hc3"]], Inf)
  expect_lt(delta(a), 0.01)
})

test_that("a residual standard deviation of 0 is never accepted", {
  x <- 1:10
  zero <- list(
    lm(rep(0, 10) ~ x), glm(rep(0, 10) ~ x), lm(rep(3, 8) ~ 1), lm(I(2 * x) ~ x),
    lm(c(1, 2) ~ c(0, 1)) # no residual degrees of freedom
  )
  for (m in zero) expect_false(isTRUE(delta(m) <= 0.01))
  # no degrees of freedom but residuals left by rounding: an infinite sigma must not hide the error
  none <- lm(c(1, 2) ~ c(0, 1))
  none$residuals[] <- c(1e-17, -1e-17)
  expect_false(isTRUE(delta(none) <= 0.01))
})

test_that("ordinary raw-date fits are below the limit: unweighted, weighted and under HC3", {
  for (seed in 1:4) {
    set.seed(seed)
    n <- c(60, 300)[seed %% 2 + 1]
    day <- as.numeric(as.Date("2026-01-01")) + sample(0:30, n, TRUE)
    d <- data.frame(x = rbinom(n, 1, 0.5), day = day, w = rlnorm(n, 0, 1.5))
    cc <- d$day - median(d$day)
    d$m <- d$x + cc / 15 + (cc / 15)^2 + rnorm(n)
    d$y <- d$x + d$m + d$x * d$m + cc / 15 + rnorm(n) * (1 + d$x)
    fits <- list(
      glm(m ~ x + day + I(day^2), data = d), glm(y ~ x * m + day + I(day^2), data = d),
      glm(m ~ x + day + I(day^2), data = d, weights = w), glm(y ~ x * m + day, data = d, weights = w)
    )
    for (a in fits) {
      expect_false(anyNA(coef(a)))
      expect_lt(delta(a), 0.01)
      expect_lt(delta(a, hc3 = TRUE), 0.01)
    }
  }
})

# ---- several mediators ----

test_that("two ordinary mediators at a raw date are below the limit", {
  set.seed(17)
  n <- 300
  d <- data.frame(x = rbinom(n, 1, 0.5), day = 20000 + sample(0:4, n, TRUE))
  u <- rnorm(n)
  d$m1 <- 0.5 * d$x + d$day - 20002 + rnorm(n) + u
  d$m2 <- 0.3 * d$x + d$day - 20002 + rnorm(n) + u
  d$y <- d$x + d$m1 + d$m2 + rnorm(n)
  fits <- list(
    glm(m1 ~ x + day + I(day^2), data = d), glm(m2 ~ x + day + I(day^2), data = d),
    glm(y ~ x * m1 + x * m2 + day + I(day^2), data = d)
  )
  expect_false(anyNA(unlist(lapply(fits, coef))))
  expect_lt(.fit_accuracy_joint(fits), 0.01)
})

test_that("near-identical mediators whose contrast is lost are above the limit, though each fit is below", {
  set.seed(24)
  n <- 200
  x <- rep(0:1, each = 100)
  z <- sample(-2:2, n, TRUE)
  m1 <- 2^32 + x + z + rnorm(n)
  m2 <- m1
  m2[1] <- m2[1] + 2^(32 - 51)
  fits <- list(glm(m1 ~ x + z), glm(m2 ~ x + z))
  for (a in fits) expect_lt(delta(a), 0.01)
  expect_gt(.fit_accuracy_joint(fits), 0.01)
})

test_that("two near-identical mediators told apart by an offset stay below the limit", {
  set.seed(123)
  n <- 160
  x <- rbinom(n, 1, 0.4)
  m <- sample(-5:5, n, TRUE)
  o <- sample(-2:2, n, TRUE)
  y <- rnorm(n)
  m2 <- m + o + 1e-9 * rnorm(n)
  expect_lt(.fit_accuracy_joint(list(lm(m ~ x), lm(m2 ~ x + offset(o)), lm(y ~ x * (m + m2)))), 0.01)
})

test_that("the joint value divides by the smallest singular value of the residual columns of length 1", {
  # residuals (1, -1, 0, 0) and (1, 0, -1, 0): correlation 1/2, smallest singular value sqrt(1/2)
  d <- data.frame(m1 = c(3, 1, 2, 2), m2 = c(6, 5, 4, 5))
  for (scale in c(1, 1e-8, 1e8)) {
    fits <- list(lm(m1 ~ 1, data = d), lm(I(scale * m2) ~ 1, data = d))
    # a ratio: expect_equal() compares values near 1e-15 absolutely, which cannot fail
    expect_equal(.fit_accuracy_joint(fits) / max(vapply(fits, delta, numeric(1))), sqrt(2), tolerance = 1e-8)
  }
})

test_that("the residual columns are weighted: rows of weight zero cannot hide identical mediators", {
  d <- example_data()
  d$w <- c(rep(0, 10), rep(1, 70))
  d$y2 <- d$y
  d$y2[1:10] <- d$y2[1:10] + rnorm(10, sd = 5)
  fits <- list(lm(y ~ x + z, data = d, weights = w), lm(y2 ~ x + z, data = d, weights = w))
  for (a in fits) expect_lt(delta(a), 0.01)
  expect_false(isTRUE(.fit_accuracy_joint(fits) <= 0.01))
})

test_that("the joint value is Inf for an all-zero residual column and NULL when a model cannot be checked", {
  d <- example_data()
  a <- lm(y ~ x, data = d)
  d$zero <- 0
  expect_false(isTRUE(.fit_accuracy_joint(list(a, lm(zero ~ x, data = d))) <= 0.01))
  expect_null(.fit_accuracy_joint(list(a, lm(z ~ x, data = d, model = FALSE))))
  expect_null(.fit_accuracy_joint(list(a, lm(z ~ x, data = d[-1, ]))))
})

# ---- working weights ----

test_that("working weights are current in ordinary binary fits and out of date with prior weights of 1e-12", {
  set.seed(45)
  n <- 200
  d <- data.frame(x = rep(0:1, each = 100), z = rnorm(n))
  d$m <- rbinom(n, 1, plogis(-3 + 5 * d$x + d$z))
  d$v <- d$z + 10000
  d$tiny <- 1e-12
  stale <- suppressWarnings(glm(m ~ x + v, data = d, weights = tiny, family = binomial()))
  expect_gt(.fit_accuracy(stale)[["weights"]], 0.01)
  for (link in c("logit", "probit", "cloglog")) {
    a <- suppressWarnings(glm(m ~ x + v, data = d, family = binomial(link)))
    expect_lt(delta(a), 0.01)
  }
  counts <- glm(rpois(n, exp(0.2 + 0.3 * d$x)) ~ d$x, family = poisson())
  expect_gt(.fit_accuracy(counts)[["weights"]], 0)
  expect_lt(delta(counts), 0.01)
})

# ---- the value covers the true error ----

test_that("the value covers the error of a raw covariate and its square, for lm and glm", {
  for (shift in c(2, 2002, 20002)) {
    for (weighted in c(FALSE, TRUE)) {
      set.seed(shift + weighted)
      n <- 100
      cc <- sample(-2:2, n, TRUE)
      d <- data.frame(x = rbinom(n, 1, 0.5), cc = cc, v = shift + cc, w = if (weighted) rexp(n) else 1)
      d$m <- 1 + d$x + cc + 0.5 * cc^2 + rnorm(n)
      for (fit in list(lm, glm)) {
        raw <- fit(m ~ x + v + I(v^2), data = d, weights = w)
        centered <- fit(m ~ x + cc + I(cc^2), data = d, weights = w)
        if (anyNA(coef(raw))) next # lm() drops the column at the largest shift: another model
        expect_lte(true_error(raw, centered, square_contrasts(shift)), delta(raw) + 1e-10)
      }
    }
  }
  expect_false(anyNA(coef(raw)))
})

test_that("the value covers the error of an exact reparametrization, small and large", {
  cases <- list(list(lm, 14), list(glm, 14), list(glm, 22), list(glm, 27))
  for (case in cases) {
    h <- 2^-case[[2]]
    d <- chain_data(h)
    raw <- case[[1]](m ~ x + u + v, data = d)
    centered <- case[[1]](m ~ x + z + q, data = d)
    expect_identical(raw$rank, 4L)
    expect_lte(true_error(raw, centered, chain_contrasts(h)), delta(raw) + 1e-10)
  }
})

# ---- planted defects: each term sees its own error ----

test_that("a wrong stored R raises the design term and leaves the score term small", {
  d <- example_data()
  for (a in list(lm(y ~ x + z, data = d), glm(y ~ x + z, data = d))) {
    r <- qr.R(a$qr)
    wrong <- r
    wrong[, 3] <- 1.05 * wrong[, 3]
    block <- a$qr$qr[1:3, 1:3]
    block[upper.tri(block, TRUE)] <- wrong[upper.tri(wrong, TRUE)]
    a$qr$qr[1:3, 1:3] <- block
    expect_equal(qr.R(a$qr), wrong, ignore_attr = TRUE)
    acc <- .fit_accuracy(a)
    expect_gt(acc[["design"]], 0.05)
    expect_lt(acc[["score"]], 1e-8)
  }
})

test_that("coefficients moved by one standard error raise the score term and leave the design term small", {
  d <- example_data()
  for (a in list(lm(y ~ x + z, data = d), glm(y ~ x + z, data = d))) {
    a$coefficients[["z"]] <- a$coefficients[["z"]] + sqrt(vcov(a)["z", "z"])
    acc <- .fit_accuracy(a)
    expect_gt(acc[["score"]], 0.99)
    expect_lt(acc[["design"]], 1e-8)
  }
})

# ---- designs the check has to rebuild ----

test_that("designs are rebuilt from the model frame: offsets, factors, weights, poly(), X:C, no intercept", {
  d <- example_data()
  d$s <- as.character(d$f)
  zeroed <- d
  zeroed$w[1:12] <- 0
  fits <- list(
    lm(y ~ x + f, data = d), lm(y ~ x + s, data = d), lm(y ~ 0 + x + f, data = d), lm(y ~ 0 + x + z, data = d),
    lm(y ~ x * f, data = d), lm(y ~ x * z, data = d), lm(y ~ x + poly(z, 2), data = d),
    lm(y ~ x + z + offset(o), data = d, offset = 2 * o), glm(y ~ x + z + offset(o), data = d, offset = 2 * o),
    lm(y ~ x + z, data = zeroed, weights = w), glm(y ~ x + f, data = zeroed, weights = w), lm(y ~ 1, data = d)
  )
  for (a in fits) {
    expect_lt(delta(a), 1e-8)
    expect_lt(delta(a, hc3 = TRUE), 1e-8)
  }
})

test_that("a character column is coded with the stored levels, not with the sort order of today", {
  d <- example_data()
  d$s <- factor(as.character(d$f), levels = c("c", "b", "a"))
  a <- lm(y ~ x + s, data = d)
  a$model$s <- as.character(a$model$s) # as fitted from a character column under another collation
  expect_false(is.null(.fit_accuracy(a)))
  expect_lt(delta(a), 1e-8)
})

test_that("rows of weight zero take no part, whatever their values", {
  d <- example_data()
  d$w[1:12] <- 0
  d$z[1:12] <- 1e300
  for (hc3 in c(FALSE, TRUE)) expect_lt(delta(lm(y ~ x + z, data = d, weights = w), hc3), 1e-8)
})

test_that("na.exclude gives the same value as na.omit", {
  d <- example_data()
  d$y[c(3, 7)] <- NA
  expect_identical(
    .fit_accuracy(glm(y ~ x + z, data = d, na.action = na.exclude)),
    .fit_accuracy(glm(y ~ x + z, data = d, na.action = na.omit))
  )
})

test_that("a rank-deficient fit uses the estimated columns in pivot order", {
  d <- example_data()
  for (a in list(lm(y ~ x + I(2 * x) + z, data = d), glm(y ~ x + I(2 * x) + z, data = d))) {
    expect_identical(a$rank, 3L)
    expect_false(identical(a$qr$pivot, 1:4))
    expect_lt(delta(a), 1e-8)
  }
})

test_that("data, call, stored x and contrast options changed after the fit do not change the result", {
  make <- function() {
    d <- example_data()
    list(a = lm(y ~ x + f + z, data = d, x = TRUE), env = environment())
  }
  fit <- make()
  a <- fit$a
  before <- .fit_accuracy(a)
  assign("d", NULL, envir = fit$env)
  expect_identical(.fit_accuracy(a), before)
  rm("d", envir = fit$env)
  expect_identical(.fit_accuracy(a), before)
  b <- a
  b$call <- quote(stop("the call was evaluated"))
  b$x[, "z"] <- 100 * b$x[, "z"]
  expect_identical(.fit_accuracy(b), before)
  old <- options(contrasts = c("contr.sum", "contr.poly"))
  on.exit(options(old), add = TRUE)
  expect_identical(.fit_accuracy(a), before)
})

test_that("a check that cannot run returns NULL", {
  d <- example_data()
  cannot <- list(
    lm(y ~ x, data = d, model = FALSE), glm(y ~ x, data = d, model = FALSE),
    lm(y ~ x, data = d, qr = FALSE), lm(y ~ 0, data = d), lm(cbind(y, z) ~ x, data = d),
    aov(y ~ f, data = d), structure(glm(y ~ x, data = d), class = c("negbin", "glm", "lm")), 1:3
  )
  for (m in cannot) expect_null(.fit_accuracy(m))
  # a contrast function of the user is not run again
  own_contrasts <- function(n, ...) stop("run again")
  coded <- lm(y ~ f, data = d, contrasts = list(f = "contr.sum"))
  expect_false(is.null(.fit_accuracy(coded)))
  coded$contrasts$f <- "own_contrasts"
  expect_null(.fit_accuracy(coded))
  mismatch <- lm(y ~ x + f, data = d)
  mismatch$coefficients <- mismatch$coefficients[1:3]
  expect_null(.fit_accuracy(mismatch))
})

# ---- hand calculations and planted values that fix single formulas ----

test_that("the HC3 term uses the smallest singular value, weighs rows by their leverage and counts the offset", {
  # groups (0, 0, 3) and (10, 16), offset 2: h = 1/3 and 1/2, D = 1.5 e and 2 e, S'S = diag(4.5, 36)
  d <- data.frame(y = c(0, 0, 3, 10, 16), g = gl(2, 3)[-6], o = 2)
  # b = (-1, 11), sizes |y| + |o| + |b|, sigma = sqrt(8); a fitted value is off by sqrt(h) times
  # ||y|| + ||o|| + sum |b_j| ||x_j|| and sigma times the score, which is rounding here
  a <- lm(y ~ 0 + g, data = d, offset = o)
  h <- rep(c(1 / 3, 1 / 2), c(3, 2))
  score <- .fit_accuracy(a)[["score"]] / .Machine$double.eps
  fitted <- sqrt(h) * (sqrt(365) + 2 * sqrt(5) + sqrt(3) + 11 * sqrt(2) + sqrt(8) * score)
  dd <- (c(3, 3, 6, 23, 29) + fitted) / (1 - h) + c(1, 1, 2, 3, 3) / (1 - h)^2
  by_hand <- sqrt(sum(dd^2 * h)) / sqrt(4.5)
  expect_equal(.fit_accuracy(a, hc3 = TRUE)[["hc3"]] / .Machine$double.eps, by_hand, tolerance = 1e-8)
})

test_that("the dispersion is 1 for binomial and poisson and estimated for the quasi families", {
  eps <- .Machine$double.eps
  tight <- list(epsilon = 1e-14)
  signal <- function(m) .fit_accuracy(m)[["signal"]] / eps
  # poisson, mean 1: b = 0, working response (-1, -1, 2) with weights 1, dispersion 3 when estimated
  counts <- c(0, 0, 3)
  expect_equal(signal(glm(counts ~ 1, family = poisson(), control = tight)), sqrt(6), tolerance = 1e-6)
  expect_equal(signal(glm(counts ~ 1, family = quasipoisson(), control = tight)), sqrt(2), tolerance = 1e-6)
  # binomial, p = 3/4: weights 3/16, working residuals -4 and 4/3 (three times)
  binary <- c(0, 1, 1, 1)
  b <- log(3)
  by_hand <- sqrt(3 / 16 * ((b - 4)^2 + 3 * (b + 4 / 3)^2)) + b * sqrt(3) / 2
  expect_equal(signal(glm(binary ~ 1, family = binomial(), control = tight)), by_hand, tolerance = 1e-6)
})

test_that("the joint value takes the worst model, wherever it stands in the list", {
  set.seed(9)
  d <- data.frame(x = rbinom(400, 1, 0.5), z = sample(-7:7, 400, TRUE))
  d$u <- d$z + 1e5
  d$lost <- 1e5 * (d$z^2 - mean(d$z^2)) + rnorm(400)
  d$kept <- d$x + rnorm(400)
  lost <- glm(lost ~ x + u + I(u^2), data = d)
  kept <- glm(kept ~ x, data = d)
  expect_gt(delta(lost), 0.01)
  expect_lt(delta(kept), 0.01)
  for (fits in list(list(lost, kept), list(kept, lost))) expect_gte(.fit_accuracy_joint(fits), delta(lost))
})

test_that("an outdated working weight counts by the leverage of its row", {
  set.seed(45)
  d <- data.frame(x = rep(0:1, 50), z = rnorm(100))
  d$y <- rbinom(100, 1, plogis(d$x + d$z))
  weights_term <- function(m) .fit_accuracy(m)[["weights"]]
  for (family in list(binomial(), gaussian("log"))) {
    a <- glm(y ~ x + z, data = d, family = family, mustart = rep(0.5, 100), epsilon = 1e-14, maxit = 100)
    expect_lt(weights_term(a), 1e-5)
    # Q1' diag(change) Q1 has one term, (1 / factor - 1) factor h q q'
    for (row in c(5, which.min(hatvalues(a)))) for (factor in c(1.5, 0.5)) {
      b <- a
      b$weights[row] <- factor * b$weights[row]
      expect_equal(weights_term(b), abs(1 - factor) * hatvalues(a)[[row]], tolerance = 1e-3)
    }
  }
  # prior weights (numbers of trials) are part of the working weights
  d$trials <- rep(c(3, 20), 50)
  d$share <- rbinom(100, d$trials, plogis(d$x + d$z)) / d$trials
  a <- glm(share ~ x + z, data = d, family = binomial(), weights = trials, epsilon = 1e-14)
  expect_lt(weights_term(a), 1e-5)
})

test_that("a robust standard error far below the model-based one is not accepted with a lost residual", {
  # Three rows with x = 1 and a residual SD of 1e-3 next to an effect of 1e5: the HC3 standard error of their slope is
  # 175% off. The model is saturated in x, so those rows alone give the right one.
  set.seed(1)
  n <- 1000
  d <- data.frame(x = rep(c(1, 0), c(3, n - 3)))
  d$v <- rnorm(n) * ifelse(d$x == 1, 1, 1e5)
  d$y <- d$x + d$v * 1e5 * (1 - d$x) + rnorm(n) * ifelse(d$x == 1, 1e-3, 1)
  a <- glm(y ~ x * v, data = d)
  alone <- glm(y ~ v, data = d, subset = x == 1)
  slope <- c(0, 0, 1, 1)
  wrong <- sqrt(drop(slope %*% .vcov_hc3(a) %*% slope) / .vcov_hc3(alone)["v", "v"])
  expect_gt(abs(wrong - 1), 0.5)
  expect_gt(delta(a, hc3 = TRUE), 1)
  expect_lt(delta(a), 0.01)
  # Unequal spread alone is no reason to refuse
  d$y <- d$x + d$v / 1e5 + rnorm(n) * ifelse(d$x == 1, 0.1, 1)
  expect_lt(delta(glm(y ~ x * v, data = d), hc3 = TRUE), 0.01)
})

test_that("an off-diagonal error in the stored R raises the design term", {
  a <- lm(y ~ x + z, data = example_data())
  shear <- diag(3)
  shear[1, 2] <- 0.05
  wrong <- shear %*% qr.R(a$qr)
  block <- a$qr$qr[1:3, 1:3]
  block[upper.tri(block, TRUE)] <- wrong[upper.tri(wrong, TRUE)]
  a$qr$qr[1:3, 1:3] <- block
  expect_gt(.fit_accuracy(a)[["design"]], 0.04)
})

test_that("a leverage within 1e-13 of 1 gives Inf under HC3", {
  set.seed(2)
  d <- data.frame(x = rnorm(30), w = c(1e15, rep(1, 29)))
  d$y <- d$x + rnorm(30)
  a <- lm(y ~ x, data = d, weights = w)
  gap <- 1 - sum(qr.Q(a$qr)[1, ]^2)
  expect_true(gap > 0 && gap < 1e-13)
  expect_identical(.fit_accuracy(a, hc3 = TRUE)[["hc3"]], Inf)
})

test_that("a zero on the diagonal of the stored R is never accepted", {
  a <- lm(y ~ x + z, data = example_data())
  a$qr$qr[2, 2] <- 0
  expect_false(isTRUE(delta(a) <= 0.01))
})

test_that("under HC3 an error of R counts by the spread of the robust standard errors", {
  # groups (0, 0, 3) and (10, 16); column 2 of R scaled by 1.01, so h = 0.5 / k and S'S = diag(4.5, 9 / (k (1 - h)^2))
  d <- data.frame(y = c(0, 0, 3, 10, 16), g = gl(2, 3)[-6])
  a <- lm(y ~ 0 + g, data = d)
  a$qr$qr[2, 2] <- 1.01 * a$qr$qr[2, 2]
  k <- 1.01^2
  expect_equal(.fit_accuracy(a)[["design"]], 1 - 1 / k, tolerance = 1e-8)
  spread <- sqrt(9 / (k * (1 - 0.5 / k)^2) / 4.5)
  expect_equal(.fit_accuracy(a, hc3 = TRUE)[["design"]], (1 - 1 / k) * spread, tolerance = 1e-8)
})

test_that("working weights that are not finite at the final coefficients are never accepted", {
  set.seed(45)
  d <- data.frame(x = rep(0:1, 50))
  d$y <- rpois(100, 2 + d$x)
  a <- glm(y ~ x, data = d, family = poisson())
  a$fitted.values[5] <- 0 # variance 0, so the final weight of the row is infinite
  expect_identical(.fit_accuracy(a)[["weights"]], Inf)
})

test_that("a contrast function of the user is not run again, even when it would still work", {
  assign("medfit_test_contrasts", function(n, ...) stats::contr.sum(n), envir = globalenv())
  on.exit(rm("medfit_test_contrasts", envir = globalenv()), add = TRUE)
  a <- lm(y ~ f, data = example_data(), contrasts = list(f = "medfit_test_contrasts"))
  expect_null(.fit_accuracy(a))
})
