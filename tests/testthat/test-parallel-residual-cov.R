# The covariance between the equations of parallel mediators (spec rules R8 and R9), and its record.

# nolint start: infix_spaces_linter. The formulas under test are written with ~~, which lintr reads as two operators.

rc_data <- function(n = 60, seed = 41) {
  set.seed(seed)
  u <- rnorm(n)
  d <- data.frame(X = rbinom(n, 1, 0.5), C = rnorm(n, 3), G = factor(sample(c("a", "b", "c"), n, TRUE)))
  d$M1 <- 0.5 * d$X + 0.3 * d$C + u + rnorm(n, sd = 0.5)
  d$M2 <- 0.4 * d$X - 0.2 * d$C + u + rnorm(n, sd = 0.7)
  d$M3 <- -0.3 * d$X - 0.8 * u + rnorm(n)
  d$Y <- 0.2 * d$X + 0.6 * d$M1 + 0.5 * d$M2 - 0.4 * d$M3 + 0.1 * d$C + rnorm(n)
  d
}

rc_extract <- function(meds, y, cross = TRUE, ...) {
  .extract_parallel_mediation_lm(meds[[1L]], meds[-1L], y, "X", vapply(meds, .get_response_var, ""), ...,
                                 cross = cross)
}

rc_reason <- function(m1, m2, y, vcov_fun = stats::vcov) {
  .mediator_residual_cov(list(m1, m2), y, vcov_fun)[[1L]]$reason
}

test_that("the block is that of the multivariate regression, for lm() and glm() fits", {
  d <- rc_data()
  joint <- vcov(lm(cbind(M1, M2, M3) ~ X + C + G, d))
  for (fit in list(lm, glm)) {
    meds <- lapply(c("M1", "M2", "M3"), function(m) fit(reformulate(c("X", "C", "G"), m), data = d))
    v <- rc_extract(meds, fit(Y ~ X + M1 + M2 + M3 + C + G, data = d))@vcov
    rows <- unlist(lapply(1:3, function(j) paste0("m", j, "_", names(coef(meds[[j]])))))
    expect_equal(unname(v[rows, rows]), unname(joint), tolerance = 1e-10)
    # the aliases are copies of their rows, and the outcome equation has no covariance with the mediators
    expect_equal(v["a1", "a3"], joint["M1:X", "M3:X"], tolerance = 1e-10)
    expect_identical(v["a2", "m1_C"], v["m2_X", "m1_C"])
    y_rows <- c(grep("^y_", rownames(v), value = TRUE), "b1", "b2", "b3", "c_prime")
    expect_true(all(v[y_rows, c(rows, "a1", "a2", "a3")] == 0))
    expect_true(isSymmetric(v, tol = 0))
  }
})

test_that("the total effect has the variance that the two regressions give", {
  d <- rc_data()
  mods <- list(lm(M1 ~ X + C, d), lm(M2 ~ X + C, d))
  y <- lm(Y ~ X + M1 + M2 + C, d)
  x <- rc_extract(mods, y)
  b <- coef(y)[c("M1", "M2")]
  gradient <- c(a1 = b[[1L]], a2 = b[[2L]], b1 = coef(mods[[1L]])[["X"]], b2 = coef(mods[[2L]])[["X"]], c_prime = 1)
  got <- drop(gradient %*% x@vcov[names(gradient), names(gradient)] %*% gradient)
  # c' + sum(a b) is the X coefficient of Y ~ X + C; with e the mediator residuals its variance has two parts
  e <- sapply(mods, residuals) %*% b
  v_xx <- solve(crossprod(model.matrix(mods[[1L]])))["X", "X"]
  right <- (sum(residuals(y)^2) / y$df.residual + sum(e^2) / mods[[1L]]$df.residual) * v_xx
  expect_equal(got, right, tolerance = 1e-10)
  expect_equal(sum(x@a_paths * x@b_paths) + x@c_prime, coef(lm(Y ~ X + C, d))[["X"]], tolerance = 1e-10)
  # without the term the variance is far too small here
  zero <- rc_extract(mods, y, cross = FALSE)@vcov
  expect_lt(drop(gradient %*% zero[names(gradient), names(gradient)] %*% gradient), 0.9 * right)
})

test_that("it agrees with fit_sem() after the change of divisor", {
  d <- rc_data()
  meds <- list(lm(M1 ~ X + C, d), lm(M2 ~ X + C, d))
  v <- rc_extract(meds, lm(Y ~ X + M1 + M2 + C, d))@vcov
  sem <- fit_sem("M1 ~ X + C\nM2 ~ X + C\nY ~ X + M1 + M2 + C\nM1 ~~ M2", d, information = "observed")
  rows <- c("M1~X", "M1~C", "M2~X", "M2~C")
  expect_equal(unname(v[c("m1_X", "m1_C", "m2_X", "m2_C"), c("m1_X", "m1_C", "m2_X", "m2_C")]) * 57 / 60,
               unname(vcov(sem)[rows, rows]), tolerance = 1e-6)
})

test_that("different covariates follow the formula, and the matrix stays a covariance matrix", {
  d <- rc_data()
  m1 <- lm(M1 ~ X + I(C^2) + log(abs(C) + 1), d) # neither design is in the other
  m2 <- lm(M2 ~ X + C + G, d)
  v <- rc_extract(list(m1, m2), lm(Y ~ X + M1 + M2, d))@vcov
  d1 <- model.matrix(m1)
  d2 <- model.matrix(m2)
  outside <- function(x) diag(nrow(x)) - x %*% solve(crossprod(x), t(x))
  divisor <- sum(diag(outside(d1) %*% outside(d2)))
  expect_false(isTRUE(all.equal(divisor, sqrt(56 * 55), tolerance = 1e-3)))
  right <- sum(residuals(m1) * residuals(m2)) / divisor * solve(crossprod(d1), t(d1)) %*% d2 %*% solve(crossprod(d2))
  expect_equal(v[paste0("m1_", colnames(d1)), paste0("m2_", colnames(d2))], right, tolerance = 1e-10,
               ignore_attr = TRUE)
  for (k in 2:5) {
    names_k <- paste0("Z", seq_len(k))
    for (seed in 1:10) {
      set.seed(100 * k + seed)
      e <- matrix(rnorm(12 * k), 12) %*% chol(diag(0.05, k) + 0.95)
      z <- data.frame(X = rep(0:1, 6), A = rnorm(12), B = rnorm(12), Y = rnorm(12), setNames(data.frame(e), names_k))
      covs <- rep(list("X", c("X", "A"), c("X", "A", "B")), length.out = k)
      meds <- Map(function(m, co) lm(reformulate(co, m), z), names_k, covs)
      v <- rc_extract(unname(meds), lm(reformulate(c("X", names_k), "Y"), z))@vcov
      src <- grep("^m[0-9]_", rownames(v))
      expect_gt(min(eigen(cov2cor(v[src, src]), symmetric = TRUE, only.values = TRUE)$values), -1e-12)
      expect_true(all(v[paste0("a", seq_len(k)), paste0("a", seq_len(k))] != 0))
    }
  }
})

test_that("with few cases and many covariates the covariance is not too small on average", {
  set.seed(3)
  n <- 40
  got <- replicate(400, {
    d <- data.frame(X = rnorm(n), A = I(matrix(rnorm(n * 8), n)), B = I(matrix(rnorm(n * 8), n)))
    e <- matrix(rnorm(2 * n), n) %*% chol(matrix(c(1, 0.8, 0.8, 1), 2))
    d$M1 <- e[, 1L]
    d$M2 <- e[, 2L]
    d$Y <- rnorm(n)
    .mediator_residual_cov(list(lm(M1 ~ X + A, d), lm(M2 ~ X + B, d)), lm(Y ~ X + M1 + M2, d))[[1L]]$covariance
  })
  # four standard errors; the divisor sqrt((n - p1)(n - p2)) gives .64
  expect_lt(abs(mean(got) - 0.8), 4 * sd(got) / 20)
  expect_gt(0.8 - 4 * sd(got) / 20, 0.7)
})

test_that("covariates that a model leaves out do not bias the covariance", {
  set.seed(4)
  n <- 5000
  d <- data.frame(X = rnorm(n), A = rnorm(n), B = rnorm(n), D = rnorm(n))
  e <- matrix(rnorm(3 * n), n) %*% chol(0.8 + diag(0.2, 3))
  # D matters to the first two mediators, whose models lack it, and is in the model of the third
  d <- transform(d, M1 = e[, 1L] + D, M2 = e[, 2L] + A + D, M3 = e[, 3L] + D)
  d$Y <- rnorm(n)
  got <- .mediator_residual_cov(list(lm(M1 ~ X + A, d), lm(M2 ~ X + B, d), lm(M3 ~ X + D, d)),
                                lm(Y ~ X + M1 + M2 + M3, d))
  expect_equal(got[["1,2"]]$covariance, 1.8, tolerance = 0.06)
  expect_equal(got[["1,3"]]$covariance, 0.8, tolerance = 0.06)
})

test_that("a matrix that is no covariance matrix is not returned", {
  # two residuals that are nearly the same, from different designs
  set.seed(6)
  d <- data.frame(X = rnorm(12), A = I(matrix(rnorm(48), 12)), B = I(matrix(rnorm(48), 12)), u = rnorm(12))
  d$M1 <- lm(u ~ X + A + B, d)$residuals
  d$M2 <- d$M1 + 1e-6 * rnorm(12)
  d$Y <- rnorm(12)
  meds <- list(lm(M1 ~ X + A, d), lm(M2 ~ X + B, d))
  v <- rc_extract(meds, lm(Y ~ X + M1 + M2, d))@vcov
  src <- grep("^m[0-9]_", rownames(v))
  expect_gt(min(eigen(cov2cor(v[src, src]), symmetric = TRUE, only.values = TRUE)$values), -1e-12)
  got <- .mediator_residual_cov(meds, lm(Y ~ X + M1 + M2, d))[[1L]]
  expect_equal(got$covariance, sigma(meds[[1L]]) * sigma(meds[[2L]]), tolerance = 1e-10)

  # with a third mediator that its model fits exactly
  parts <- c(lapply(meds, .ols_parts), list(replace(.ols_parts(lm(M2 ~ X, d)), "unit", list(numeric(12)))))
  exact <- .residual_cor(parts)
  expect_identical(exact[3L, 1:2], c(0, 0))
  expect_equal(exact[1L, 2L], 1, tolerance = 1e-10)

  # models 1 and 3 disagree on C, and each agrees with model 2: no pair is computed
  d <- rc_data()
  d$M2 <- d$M1 + 0.01 * d$M2
  d$M3 <- d$M1 + 0.01 * d$M3
  flipped <- transform(d, C = -C)
  meds <- list(lm(M1 ~ X + C, d), lm(M2 ~ X, d), lm(M3 ~ X + C, flipped))
  v <- rc_extract(meds, lm(Y ~ X + M1 + M2 + M3, d))@vcov[c("a1", "a2", "a3"), c("a1", "a2", "a3")]
  expect_true(all(v[upper.tri(v)] == 0))
})

test_that("large samples and extreme units do not overflow", {
  d <- rc_data(50000)
  y <- lm(Y ~ X + M1 + M2, d)
  got <- expect_no_warning(.mediator_residual_cov(list(lm(M1 ~ X, d), lm(M2 ~ X, d)), y))[[1L]]
  expect_equal(got$block["X", "X"], vcov(lm(cbind(M1, M2) ~ X, d))["M1:X", "M2:X"], tolerance = 1e-10)
  d <- rc_data()
  ref <- .mediator_residual_cov(list(lm(M1 ~ X, d), lm(M2 ~ X, d)), lm(Y ~ X + M1 + M2, d))[[1L]]
  for (k in c(1e80, 1e-85)) {
    z <- transform(d, M1 = k * M1, M2 = k * M2)
    got <- .mediator_residual_cov(list(lm(M1 ~ X, z), lm(M2 ~ X, z)), lm(Y ~ X + M1 + M2, z))[[1L]]
    expect_equal(got$sample, ref$sample, tolerance = 1e-10)
    expect_equal(got$covariance / k / k, ref$covariance, tolerance = 1e-10)
    expect_equal(got$block / k / k, ref$block, tolerance = 1e-10)
  }
  # the coefficients are ordinary, the parts of their covariance are not
  z <- transform(d, X = 1e-160 * X, M1 = 1e-160 * M1, M2 = 1e-160 * M2)
  got <- .mediator_residual_cov(list(lm(M1 ~ 0 + X, z), lm(M2 ~ 0 + X, z)), lm(Y ~ X + M1 + M2, z))[[1L]]
  expect_equal(got$block, vcov(lm(cbind(M1, M2) ~ 0 + X, d))[1L, 2L], tolerance = 1e-10, ignore_attr = TRUE)
})

test_that("two coefficients with one name keep their own covariances", {
  d <- rc_data()
  d$Gb <- d$C
  meds <- lapply(c("M1", "M2"), function(m) lm(reformulate(c("X", "G", "Gb"), m), d))
  v <- rc_extract(meds, lm(Y ~ X + M1 + M2, d))@vcov
  expect_equal(unname(v[1:10, 1:10]), unname(vcov(lm(cbind(M1, M2) ~ X + G + Gb, d))), tolerance = 1e-10)
})

test_that("units, a raw year and its square, a constant weight and an offset do not disturb it", {
  d <- rc_data()
  d$year <- 2000 + round(d$C, 2)
  d$z <- d$year - 2000
  y <- lm(Y ~ X + M1 + M2, d)
  far <- .mediator_residual_cov(list(lm(M1 ~ X + year + I(year^2), d), lm(M2 ~ X + year + I(year^2), d)), y)[[1L]]
  near <- .mediator_residual_cov(list(lm(M1 ~ X + z + I(z^2), d), lm(M2 ~ X + z + I(z^2), d)), y)[[1L]]
  expect_equal(far$block["X", "X"], near$block["X", "X"], tolerance = 1e-7)
  expect_equal(far$sample, near$sample, tolerance = 1e-7)

  plain <- .mediator_residual_cov(list(lm(M1 ~ X, d), lm(M2 ~ X, d)), y)[[1L]]
  d$w <- 3
  for (fit in list(lm, glm)) {
    three <- fit(M1 ~ X, data = d, weights = w)
    expect_equal(.mediator_residual_cov(list(three, lm(M2 ~ X, d)), y)[[1L]], plain, tolerance = 1e-10)
  }
  moved <- transform(d, M1 = M1 + 2 * C)
  got <- .mediator_residual_cov(list(lm(M1 ~ X + offset(2 * C), moved), lm(M2 ~ X, moved)),
                                lm(Y ~ X + M1 + M2, moved))[[1L]]
  expect_equal(got, plain, tolerance = 1e-10)
  expect_equal(plain$sample, cor(residuals(lm(M1 ~ X, d)), residuals(lm(M2 ~ X, d))), tolerance = 1e-12)
  expect_equal(plain$covariance, sum(residuals(lm(M1 ~ X, d)) * residuals(lm(M2 ~ X, d))) / 58, tolerance = 1e-12)
})

test_that("dropped columns have no covariance, and the others are as without them", {
  d <- rc_data()
  d$C2 <- 2 * d$C
  y <- lm(Y ~ X + M1 + M2, d)
  got <- .mediator_residual_cov(list(lm(M1 ~ C + C2 + X, d), lm(M2 ~ X, d)), y)[[1L]]$block
  ref <- .mediator_residual_cov(list(lm(M1 ~ C + X, d), lm(M2 ~ X, d)), y)[[1L]]$block
  expect_identical(dim(got), c(4L, 2L))
  expect_true(all(is.na(got["C2", ])))
  expect_equal(got[rownames(ref), ], ref, tolerance = 1e-10)
})

test_that("missing values: the same rows are needed in the two mediator models only", {
  d <- rc_data()
  d$M1[3] <- NA
  d$M2[3] <- NA
  d$Y[7] <- NA
  plain <- .mediator_residual_cov(list(lm(M1 ~ X, d), lm(M2 ~ X, d)), lm(Y ~ X + M1 + M2, d))[[1L]]
  expect_null(plain$reason)
  full <- d[-3, ]
  expect_equal(plain$block, .mediator_residual_cov(list(lm(M1 ~ X, full), lm(M2 ~ X, full)),
                                                   lm(Y ~ X + M1 + M2, full))[[1L]]$block)
  kept <- lapply(c("M1", "M2"), function(m) lm(reformulate("X", m), d, na.action = na.exclude))
  expect_equal(.mediator_residual_cov(kept, lm(Y ~ X + M1 + M2, d))[[1L]], plain)
  # a computed covariate has other values where the outcome model has fewer rows
  curved <- lapply(c("M1", "M2"), function(m) lm(reformulate(c("X", "poly(C, 2)", "scale(C)"), m), d))
  expect_null(rc_reason(curved[[1L]], curved[[2L]], lm(Y ~ X + M1 + M2 + poly(C, 2) + scale(C), d[-(7:20), ])))
  part <- lm(M1 ~ X + scale(C), d, subset = 1:50)
  expect_null(rc_reason(part, lm(M2 ~ X + scale(C), d[1:50, ]), lm(Y ~ X + M1 + M2, d)))
  # the outcome model lost a row, and the row names with it
  lost <- d[-1, ]
  rownames(lost) <- NULL
  expect_null(rc_reason(lm(M1 ~ X, d), lm(M2 ~ X, d), lm(Y ~ X + M1 + M2, lost)))
  # each side has a row of its own: the row names decide
  own <- d
  own$C[20] <- NA
  meds <- lapply(c("M1", "M2"), function(m) lm(reformulate(c("X", "C"), m), own))
  expect_null(rc_reason(meds[[1L]], meds[[2L]], lm(Y ~ X + M1 + M2, own)))
  d$M2[9] <- NA
  expect_match(rc_reason(lm(M1 ~ X, d), lm(M2 ~ X, d), lm(Y ~ X + M1 + M2, d)), "same rows")
})

test_that("rows in another order are found, with and without row names", {
  d <- rc_data()
  y <- lm(Y ~ X + M1 + M2, d)
  m1 <- lm(M1 ~ X, d)
  back <- d[rev(seq_len(nrow(d))), ]
  expect_match(rc_reason(m1, lm(M2 ~ X, back), y), "same rows")
  rownames(back) <- NULL
  expect_match(rc_reason(m1, lm(M2 ~ X, back), y), "same rows")
  # nothing shared by the mediator models betrays the order here; the outcome model does
  shuffled <- back
  shuffled$X <- d$X
  expect_match(rc_reason(m1, lm(M2 ~ X, shuffled), y), "same rows")
  # by position for one model and by name for the other is no order
  i <- ave(seq_len(60), d$X, FUN = rev)
  mixed <- d[i, ]
  reset <- mixed
  rownames(reset) <- NULL
  expect_match(rc_reason(m1, lm(M2 ~ X, reset), lm(Y ~ X + M1 + M2, mixed)), "same rows")
  # the same variable, written in other ways
  expect_match(rc_reason(m1, lm(I(M2) ~ X, reset), y), "same rows")
  expect_null(rc_reason(m1, lm(I(M2) ~ X, d), y))
  expect_null(rc_reason(m1, lm(d$M2 ~ d$X), y))
  named <- d
  named[["M 1"]] <- d$M1
  expect_null(rc_reason(lm(`M 1` ~ X, named), lm(M2 ~ X, named), lm(Y ~ X + `M 1` + M2, named)))
  # repeated values: every row of the shuffled mediator exists, but not as often
  few <- transform(d, M1 = as.numeric(M1 > 1), M2 = as.numeric(M2 > 0))
  few_shuffled <- few[i, ]
  rownames(few_shuffled) <- NULL
  y_few <- lm(Y ~ X + M1 + M2, few)
  expect_null(rc_reason(lm(M1 ~ X, few), lm(M2 ~ X, few), y_few))
  expect_match(rc_reason(lm(M1 ~ X, few), lm(M2 ~ X, few_shuffled), y_few), "same rows")
  # one row name that agrees is no evidence
  odd <- d
  odd$M2[c(2, 4)] <- odd$M2[c(4, 2)]
  rownames(odd) <- c("1", paste0("a", 2:60))
  expect_match(rc_reason(lm(M1 ~ X, odd), lm(M2 ~ X, odd), y), "same rows")
  # shared terms count as they are written: a recoded treatment, a changed computed covariate
  other <- transform(d, X = 1 - X, C = -C)
  y_f <- lm(Y ~ factor(X) + M1 + M2, d)
  expect_match(rc_reason(lm(M1 ~ factor(X), d), lm(M2 ~ factor(X), other), y_f), "same rows")
  expect_match(rc_reason(lm(M1 ~ I(C) + G, d), lm(M2 ~ I(C) + G, other), y), "same rows")
  expect_match(rc_reason(lm(M1 ~ log(C + 9) + G, d), lm(M2 ~ log(C + 9) + G, other), y), "same rows")
  expect_match(rc_reason(lm(d$M1 ~ d$X), lm(other$M2 ~ other$X), y), "same rows")
  # other row names: the mediator models must have the same ones, the outcome model need not
  renamed <- d
  rownames(renamed) <- paste0("id", seq_len(nrow(d)))
  expect_match(rc_reason(m1, lm(M2 ~ X, renamed), y), "same rows")
  expect_null(rc_reason(m1, lm(M2 ~ X, d), lm(Y ~ X + M1 + M2, renamed)))
  # an outcome model on the same rows in another order, with their names, does not matter
  expect_null(rc_reason(m1, lm(M2 ~ X, d), lm(Y ~ X + M1 + M2, d[rev(seq_len(nrow(d))), ])))
})

test_that("an outcome model of few rows is no evidence for the order of the others", {
  d <- rc_data()
  d <- d[order(d$X), ]
  rownames(d) <- NULL
  wrong <- d
  late <- 20:60
  wrong$M2[late] <- ave(d$M2[late], d$X[late], FUN = rev)
  m1 <- lm(M1 ~ X, d)
  few <- lm(Y ~ X + M1 + M2, d[1:12, ])
  expect_match(rc_reason(m1, lm(M2 ~ X, wrong), few), "same rows")
  expect_match(rc_reason(m1, lm(M2 ~ X, d), few), "same rows")
  most <- lm(Y ~ X + M1 + M2, d[1:40, ])
  expect_match(rc_reason(m1, lm(M2 ~ X, wrong), most), "same rows")
  expect_null(rc_reason(m1, lm(M2 ~ X, d), most))
  half <- lm(Y ~ X + M1 + M2, d[1:30, ])
  expect_match(rc_reason(m1, lm(M2 ~ X, d), half), "same rows")
  # rows of its own on both sides: the same limit for the row names
  other <- transform(d[1:20, ], M1 = M1 + 100)
  rownames(other) <- 101:120
  mixed <- function(n) lm(Y ~ X + M1 + M2, rbind(d[seq_len(n), ], other))
  expect_match(rc_reason(m1, lm(M2 ~ X, d), mixed(15)), "same rows")
  expect_match(rc_reason(m1, lm(M2 ~ X, d), mixed(30)), "same rows")
  expect_null(rc_reason(m1, lm(M2 ~ X, d), mixed(35)))
})

test_that("rows are compared by every digit and as often as they occur", {
  d <- rc_data()
  y <- lm(Y ~ X + M1 + M2, d)
  m1 <- lm(M1 ~ X, d)
  # another value in the 12th digit is another value; 0 and -0 are the same
  near <- transform(d, M2 = M2 * (1 + 1e-12))
  expect_match(rc_reason(m1, lm(M2 ~ X, near), y), "same rows")
  minus <- transform(d, X = ifelse(X == 0, -0, X))
  expect_null(rc_reason(m1, lm(M2 ~ X, minus), y))
  # all rows of one kind, but one of the two kinds more often in the outcome model
  two <- data.frame(X = rep(0:1, 10), M1 = rep(0:1, 10), M2 = rep(0:1, 10), Y = d$Y[1:20])
  more <- rbind(two[c(1, 3, 5, 7, 9, 11, 13, 15, 17, 19), ], two[c(1, 3, 5, 7, 9, 2), ])
  rownames(more) <- paste0("r", 1:16)
  two$M1[1] <- 1
  expect_match(rc_reason(lm(M1 ~ 1, two), lm(M2 ~ 1, two), lm(Y ~ M1 + M2, more)), "same rows")
  # rows that look the same to the outcome model, in an order that their names show to be another one
  same <- data.frame(X = rep(0:1, each = 4), M1 = rep(c(0, 0, 1, 1), 2), C = 1:8, M2 = c(1, 3, 2, 5, 4, 6, 5, 8),
                     Y = c(2, 4, 3, 6, 2, 5, 8, 3))
  swapped <- same[c(2, 1, 4, 3, 6, 5, 8, 7), ]
  y_same <- lm(Y ~ X + M1 + M2, same)
  expect_match(rc_reason(lm(M1 ~ X + C, same), lm(M2 ~ X, swapped), y_same), "same rows")
  expect_null(rc_reason(lm(M1 ~ X + C, same), lm(M2 ~ X, same), y_same))
  expect_null(rc_reason(lm(M1 ~ X + C, swapped), lm(M2 ~ X, swapped), y_same))
  # different rows with the same values, all of them in the outcome model, also when the row names are lost
  blocks <- data.frame(X = rep(0:1, 16), M1 = rep(c(0, 0, 1, 1), 8), Y = 1:32,
                       M2 = c(rep(c(0, 0, 1, 1), 4), rep(c(1, 1, 0, 0), 4)))
  y_blocks <- lm(Y ~ X + M1 + M2, blocks)
  upper <- lm(M1 ~ X, blocks, subset = 1:16)
  expect_match(rc_reason(upper, lm(M2 ~ X, blocks, subset = 17:32), y_blocks), "same rows")
  expect_match(rc_reason(upper, lm(M2 ~ X, data.frame(blocks[17:32, ], row.names = NULL)), y_blocks), "same rows")
  expect_null(rc_reason(upper, lm(M2 ~ X, blocks, subset = 1:16), y_blocks))
  # every kind of row is there in both orders, but not as often
  kinds <- data.frame(M1 = rep(c(0, 1, 0, 1), c(15, 15, 5, 5)), M2 = rep(c(0, 1, 1, 0), c(15, 15, 5, 5)), Y = 1:40)
  mixed_up <- transform(kinds, M2 = M2[c(20:1, 21:40)])
  expect_setequal(paste(kinds$M1, kinds$M2), paste(mixed_up$M1, mixed_up$M2))
  expect_match(rc_reason(lm(M1 ~ 1, kinds), lm(M2 ~ 1, mixed_up), lm(Y ~ M1 + M2, kinds)), "same rows")
  # a factor made in the formula counts as well
  halves <- data.frame(X = rep(0:1, 8), C = rep(0:1, each = 8), M1 = c(0, 0, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 1, 1, 1, 1),
                       M2 = c(0, 0, 1, 1, 1, 1, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1), Y = 1:16)
  turned <- data.frame(halves[c(9:16, 1:8), ], row.names = NULL)
  y_halves <- lm(Y ~ X + M1 + M2 + factor(C), halves)
  expect_match(rc_reason(lm(M1 ~ X + factor(C), halves), lm(M2 ~ X, turned), y_halves), "same rows")
  expect_null(rc_reason(lm(M1 ~ (factor(X)) + factor(C), halves), lm(M2 ~ X, halves), y_halves))
  # mediator models of different lengths with no variable in common
  expect_match(rc_reason(lm(M1 ~ 1, d), lm(M2 ~ 1, d[-60, ]), y), "same rows")
  expect_match(rc_reason(lm(M1 ~ 1, d), lm(M2 ~ 1, d[-60, ]), lm(Y ~ M1 + M2, d[-60, ])), "same rows")
})

test_that("large samples with five mediators do not take long", {
  skip_on_ci()
  n <- 1e5
  set.seed(9)
  d <- data.frame(X = rbinom(n, 1, 0.5), matrix(rnorm(5 * n), n, dimnames = list(NULL, paste0("M", 1:5))), Y = rnorm(n))
  meds <- lapply(paste0("M", 1:5), function(m) lm(reformulate("X", m), d))
  y <- lm(Y ~ ., d)
  time <- system.time(pairs <- .mediator_residual_cov(meds, y))[["user.self"]]
  expect_true(all(vapply(pairs, function(p) is.null(p$reason), NA)))
  expect_lt(time, 10)
})

test_that("extract_mediation() refuses two treatment coefficients of one name before this", {
  d <- rc_data()
  d$Gb <- d$X
  meds <- list(lm(M1 ~ G + Gb, d), lm(M2 ~ Gb, d))
  expect_error(extract_mediation(meds[[1L]], treatment = "Gb", mediator = c("M1", "M2"), mediator_models = meds[-1L],
                                 model_y = lm(Y ~ Gb + M1 + M2, d)), "Gb")
})

test_that("what cannot be computed gives its reason and leaves a zero", {
  d <- rc_data()
  d$w <- rep(1:2, length.out = nrow(d))
  d$B <- as.integer(d$M2 > 0)
  d$P <- exp(d$M2 / 3)
  m1 <- lm(M1 ~ X, d)
  m2 <- lm(M2 ~ X, d)
  y <- lm(Y ~ X + M1 + M2, d)
  expect_match(rc_reason(m1, lm(M2 ~ X, d, weights = w), y), "weights")
  expect_match(rc_reason(m1, m2, y, vcov_fun = .vcov_hc3), "covariance function")
  logit <- glm(B ~ X, binomial, d)
  expect_match(rc_reason(m1, logit, lm(Y ~ X + M1 + B, d)), "not an ordinary linear regression")
  expect_match(rc_reason(m1, glm(P ~ X, gaussian("log"), d), lm(Y ~ X + M1 + P, d)), "not an ordinary")
  expect_match(rc_reason(m1, MASS::rlm(M2 ~ X, d), y), "not an ordinary linear regression")
  tiny <- d[1:2, ]
  tiny$X <- 0:1
  expect_match(rc_reason(lm(M1 ~ X, tiny), lm(M2 ~ X, tiny), lm(Y ~ X, tiny)), "no residual degrees of freedom")

  fixed <- gaussian()
  fixed$dispersion <- 0.001
  expect_match(rc_reason(glm(M1 ~ X, fixed, d), m2, y), "fixed dispersion")
  # model = FALSE: the data read again can have changed
  expect_match(rc_reason(lm(M1 ~ X, d, model = FALSE), m2, y), "stored without")
  # the residuals of the two models have nothing in common
  small <- data.frame(X = rep(0:1, 2), A = c(1, 0.7, 0, 0.7), B = c(0, 1.3, 0, -0.7), d[1:4, c("M1", "M2", "Y")])
  expect_match(rc_reason(lm(M1 ~ X + A, small), lm(M2 ~ X + B, small), lm(Y ~ M1 + M2, small)), "too few")
  expect_null(rc_reason(lm(M1 ~ X + A, small), lm(M2 ~ X + A, small), lm(Y ~ M1 + M2, small)))

  # a mediator without residual variance has no correlation, and a covariance of 0
  d$flat <- 0
  exact <- .mediator_residual_cov(list(m1, lm(flat ~ X, d)), lm(Y ~ X + M1 + flat, d))[[1L]]
  expect_null(exact$reason)
  expect_identical(exact$sample, NA_real_)
  expect_identical(exact$used, NA_real_)
  expect_identical(exact$covariance, 0)
  expect_identical(unname(exact$block), matrix(0, 2L, 2L))

  # refused before anything is read from the decomposition
  no_qr <- lm(M1 ~ X, d, qr = FALSE)
  expect_match(rc_reason(no_qr, m2, y, vcov_fun = function(m) vcov(update(m, qr = TRUE))), "covariance function")
  expect_match(rc_reason(no_qr, m2, y), "stored without")
  empty <- transform(d, X = 0)
  nothing <- lapply(c("M1", "M2"), function(m) lm(reformulate("X - 1", m), empty))
  expect_true(is.na(.mediator_residual_cov(nothing, lm(Y ~ X + M1 + M2, empty))[[1L]]$block))

  # one pair of three can be missing
  meds <- list(m1, lm(M3 ~ X, d), logit)
  y3 <- lm(Y ~ X + M1 + M3 + B, d)
  pairs <- .mediator_residual_cov(meds, y3)
  expect_identical(vapply(pairs, function(p) is.null(p$reason), NA), c("1,2" = TRUE, "1,3" = FALSE, "2,3" = FALSE))
  x <- rc_extract(meds, y3)
  expect_true(x@vcov["a1", "a2"] != 0)
  expect_identical(unname(x@vcov["a3", c("a1", "a2")]), c(0, 0))
})

test_that("extract_mediation() uses the block", {
  d <- rc_data()
  meds <- list(lm(M1 ~ X, d), lm(M2 ~ X, d))
  y <- lm(Y ~ X + M1 + M2, d)
  x <- extract_mediation(meds[[1L]], treatment = "X", mediator = c("M1", "M2"), mediator_models = meds[-1L],
                         model_y = y)
  expect_identical(x@vcov, rc_extract(meds, y)@vcov)
  expect_true(x@vcov["a1", "a2"] != 0)
})

test_that("the used and the sample correlation differ when the covariates differ", {
  d <- rc_data(20, seed = 8)
  d$A <- rnorm(20)
  d$B <- rnorm(20)
  meds <- list(lm(M1 ~ X + A, d), lm(M2 ~ X + B + C, d))
  got <- .mediator_residual_cov(meds, lm(Y ~ X + M1 + M2, d))[[1L]]
  e1 <- residuals(meds[[1L]])
  e2 <- residuals(meds[[2L]])
  outside <- function(m) diag(20) - tcrossprod(qr.Q(qr(model.matrix(m))))
  covariance <- sum(e1 * e2) / sum(diag(outside(meds[[1L]]) %*% outside(meds[[2L]])))
  expect_equal(got$covariance, covariance, tolerance = 1e-10)
  expect_equal(got$used, covariance / sigma(meds[[1L]]) / sigma(meds[[2L]]), tolerance = 1e-10)
  expect_equal(got$sample, sum(e1 * e2) / sqrt(sum(e1^2) * sum(e2^2)), tolerance = 1e-10)
  expect_lt(abs(got$used), 0.999) # not limited to 1 here
  expect_gt(abs(got$used - got$sample), 0.02)
  expect_false(got$same_design)
})

test_that("the designs are compared as column spaces, not by name", {
  d <- rc_data()
  d$A <- 2 * d$C + 1
  y <- lm(Y ~ X + M1 + M2, d)
  one <- lm(M1 ~ X + C, d)
  same <- function(two) .mediator_residual_cov(list(one, two), y)[[1L]]$same_design
  expect_true(same(lm(M2 ~ X + C, d)))
  expect_true(same(lm(M2 ~ A + X, d)))
  expect_false(same(lm(M2 ~ X + I(C^2), d)))
  expect_false(same(lm(M2 ~ X, d)))
  expect_false(same(lm(M2 ~ X + C + G, d)))
  # not computed: nothing to compare
  expect_identical(.mediator_residual_cov(list(one, lm(M2 ~ X + C, d, qr = FALSE)), y)[[1L]]$same_design, NA)
})

test_that("an exact fit has no residual variance and no correlation", {
  d <- rc_data()
  d$flat <- 0.1 + 0.3 * d$X
  d$also <- 1e5 - 7 * d$X
  y <- lm(Y ~ X + flat + also, d)
  for (fit in list(lm, function(f, data) glm(f, data = data))) {
    got <- .mediator_residual_cov(list(fit(flat ~ X, data = d), fit(also ~ X, data = d)), y)[[1L]]
    expect_identical(c(got$used, got$sample), c(NA_real_, NA_real_))
    expect_identical(got$covariance, 0)
    expect_identical(unname(got$block), matrix(0, 2L, 2L))
  }
  # a small residual on a large value is a real one
  d$large <- 1.7e9 + 1e-3 * d$M1
  parts <- .ols_parts(lm(large ~ X, d))
  expect_equal(parts$sd, 1e-3 * sigma(lm(M1 ~ X, d)), tolerance = 1e-3)
})

test_that("`same_rows = TRUE` takes the rows as equal without comparing them", {
  d <- rc_data()
  y <- lm(Y ~ X + M1 + M2, d)
  meds <- list(lm(M1 ~ X, d), lm(M2 ~ X, d))
  expect_identical(.mediator_residual_cov(meds, y, same_rows = TRUE), .mediator_residual_cov(meds, y))
  back <- list(meds[[1L]], lm(M2 ~ X, d[rev(seq_len(nrow(d))), ]))
  expect_match(.mediator_residual_cov(back, y)[[1L]]$reason, "more than half")
  expect_null(.mediator_residual_cov(back, y, same_rows = TRUE)[[1L]]$reason)
  expect_match(rc_reason(meds[[1L]], meds[[2L]], y, .vcov_hc3), "se_type = \"sandwich\"")
})

rc_record <- function(x, meds, y, vcov_fun = stats::vcov) {
  names <- vapply(meds, .get_response_var, "")
  .residual_cov_record(.parse_residual_cov(x, names), .mediator_residual_cov(meds, y, vcov_fun), c(meds, list(y)),
                       vcov_fun)
}

test_that("the record holds what is used in `@vcov`, and the sample correlation also for a stated zero", {
  d <- rc_data()
  meds <- list(lm(M1 ~ X, d), lm(M2 ~ X, d))
  y <- lm(Y ~ X + M1 + M2, d)
  pair <- .mediator_residual_cov(meds, y)[[1L]]
  got <- rc_record("auto", meds, y)
  expect_identical(got[1:4], list(fitted = "separate", engine = "glm", se_label = "n - p", same_design = TRUE))
  expect_identical(got$pairs, data.frame(m1 = "M1", m2 = "M2", stated = FALSE, status = "estimated",
                                         covariance = pair$covariance, correlation = pair$used,
                                         sample_correlation = pair$sample, reason = NA_character_))
  got <- rc_record(M1 ~~ 0*M2, meds, y)
  expect_identical(got$pairs[c("stated", "status", "covariance", "correlation", "sample_correlation")],
                   data.frame(stated = TRUE, status = "zero", covariance = 0, correlation = 0,
                              sample_correlation = pair$sample))
  expect_identical(rc_record("auto", meds, y, .vcov_hc3)$se_label, "HC3")
  expect_identical(rc_record("auto", meds, y, function(m) vcov(m))$se_label, "custom vcov_fun")
  d$B <- as.integer(d$M2 > 0)
  logit <- list(meds[[1L]], glm(B ~ X, binomial, d))
  got <- rc_record("auto", logit, lm(Y ~ X + M1 + B, d))
  expect_identical(got$se_label, "model-based")
  expect_identical(got$pairs$status, "not_computed")
  expect_identical(c(got$pairs$covariance, got$pairs$correlation), c(0, 0))
  expect_identical(got$pairs$sample_correlation, NA_real_)
  expect_match(got$pairs$reason, "not an ordinary linear regression")
  expect_identical(got$same_design, NA)
  # a stated zero needs no computation, and has nothing to explain
  got <- rc_record(M1 ~~ 0*B, logit, lm(Y ~ X + M1 + B, d))
  expect_identical(got$pairs$status, "zero")
  expect_identical(got$pairs$reason, NA_character_)
})

test_that("a statement that separate fitting cannot hold stops, with the lines for fit_sem()", {
  d <- rc_data()
  meds <- lapply(c("M1", "M2", "M3"), function(m) lm(reformulate("X", m), d))
  y <- lm(Y ~ X + M1 + M2 + M3, d)
  joint <- "medfit_error_residual_cov_needs_joint_fit"
  error <- expect_error(rc_record(M1 ~~ 0*M2, meds, y), "not a mixture", class = joint)
  expect_match(conditionMessage(error), "Would be estimated: M1 ~~ M3, M2 ~~ M3.", fixed = TRUE)
  expect_match(conditionMessage(error), "\nM1 ~~ 0*M2\nM1 ~~ M3\nM2 ~~ M3", fixed = TRUE)
  expect_error(rc_record(M1 ~~ 0.3*M2, meds, y), "A fixed residual covariance", class = joint)
  # the advised lines are a model fit_sem() takes
  lines <- sub(".*these lines say it:\n", "", conditionMessage(error))
  model <- paste("M1 ~ X\nM2 ~ X\nM3 ~ X\nY ~ X + M1 + M2 + M3", lines, sep = "\n")
  expect_no_error(fit_sem(model, d))
  # not for models that fit_sem() cannot fit
  d$B <- as.integer(d$M3 > 0)
  logit <- list(meds[[1L]], meds[[2L]], glm(B ~ X, binomial, d))
  error <- expect_error(rc_record(M1 ~~ 0*M2, logit, lm(Y ~ X + M1 + M2 + B, d)), class = joint)
  expect_match(conditionMessage(error), "linear regressions only")
  # the pairs that cannot be computed would not be estimated
  expect_no_match(conditionMessage(error), "Would be estimated: M1 ~~ B")
  # names that SEM text cannot hold
  d[["M 1"]] <- d$M1
  spaced <- list(lm(`M 1` ~ X, d), meds[[2L]])
  expect_error(rc_record(`M 1` ~~ 0.2*M2, spaced, lm(Y ~ X + `M 1` + M2, d)), "cannot hold", class = joint)
})

test_that("a stated estimate that cannot be computed stops, and names each reason", {
  d <- rc_data()
  d$B <- as.integer(d$M2 > 0)
  logit <- list(lm(M1 ~ X, d), glm(B ~ X, binomial, d))
  y <- lm(Y ~ X + M1 + B, d)
  expect_error(rc_record(M1 ~~ B, logit, y), "M1 ~~ B \\(the model for 'B' is not an ordinary linear regression\\)",
               class = "medfit_error_residual_cov_not_computed")
})

test_that("repeated values do not hide another order where the row names of the outcome model agree", {
  d <- rc_data(80)
  d$M1 <- round(d$M1)
  i <- order(d$X, d$M1, d$M2)
  j <- order(d$X, d$M1, -d$M2)
  moved <- d
  moved[i, ] <- d[j, ]
  expect_identical(rownames(moved), rownames(d))
  m1 <- lm(M1 ~ X, d)
  for (missing_y in list(integer(0), 40L, 80L)) {
    out <- d
    out$Y[missing_y] <- NA
    y <- lm(Y ~ X + M1 + M2, out)
    expect_null(rc_reason(m1, lm(M2 ~ X, d), y))
    expect_match(rc_reason(m1, lm(M2 ~ X, moved), y), "same rows")
  }
  # an outcome model with row names of its own: the values alone decide, as before
  renamed <- d
  rownames(renamed) <- paste0("id", 1:80)
  expect_null(rc_reason(m1, lm(M2 ~ X, d), lm(Y ~ X + M1 + M2, renamed)))
  # reordered and then renumbered: with repeated values the order is not proven
  turned <- data.frame(d[80:1, ], row.names = NULL)
  expect_match(rc_reason(m1, lm(M2 ~ X, d), lm(Y ~ X + M1 + M2, turned)), "same rows")
  # and with values that do not repeat it is
  plain <- rc_data(80)
  turned <- data.frame(plain[80:1, ], row.names = NULL)
  expect_null(rc_reason(lm(M1 ~ X, plain), lm(M2 ~ X, plain), lm(Y ~ X + M1 + M2, turned)))
})

test_that("the record of a joint fit holds the covariance that is in `@vcov`", {
  d <- rc_data()
  set.seed(5)
  d$O <- rnorm(nrow(d)) * 1e14
  d$M1 <- d$M1 + d$O
  m1 <- lm(M1 ~ X + C + offset(O), d)
  m2 <- lm(M2 ~ X + C, d)
  x <- suppressMessages(extract_mediation(m1, model_y = lm(Y ~ X * M1 + M2 + C, d), treatment = "X",
                                          mediator = c("M1", "M2"), mediator_models = list(m2)))
  pair <- x@residual_cov$pairs
  e1 <- unname(residuals(m1))
  e2 <- unname(residuals(m2))
  expect_equal(pair$covariance, sum(e1 * e2) / (nrow(d) - 3))
  expect_equal(x@vcov["m1_X", "m2_X"], pair$covariance * solve(crossprod(model.matrix(m2)))["X", "X"])
  expect_equal(pair$correlation, sum(e1 * e2) / sqrt(sum(e1^2) * sum(e2^2)))
  # an exact fit of separate equations has no residual variance: covariance 0, no correlation
  apart <- suppressMessages(extract_mediation(m1, model_y = lm(Y ~ X + M1 + M2 + C, d), treatment = "X",
                                              mediator = c("M1", "M2"), mediator_models = list(m2)))
  expect_identical(apart@residual_cov$pairs$status, "estimated")
  expect_identical(apart@residual_cov$pairs$covariance, 0)
  expect_identical(apart@residual_cov$pairs$correlation, NA_real_)
})

# nolint end
