skip_unless_local()

# .fit_accuracy() at n = 1e6 (spec 5, item 8). Local only: see local-only-tests.txt.

test_that("a chained lm() fit at h = 2^-22 and n = 1e6 is above the limit", {
  set.seed(25)
  n <- 1e6
  h <- 2^-22
  x <- rbinom(n, 1, 0.5)
  z <- sample(-2:2, n, TRUE)
  q <- sample(-2:2, n, TRUE)
  d <- data.frame(x = x, u = 1 + h * z, v = z + h * q, m = rnorm(n))
  a <- lm(m ~ x + u + v, data = d)
  expect_identical(a$rank, 4L)
  acc <- .fit_accuracy(a)
  expect_length(acc, 5L)
  expect_gt(sum(acc), 0.01)
})

test_that("a raw day at offset 3e5 and its square at n = 1e6 is below the limit", {
  set.seed(5)
  n <- 1e6
  c0 <- sample(0:4, n, TRUE)
  d <- data.frame(v = 3e5 + c0, x = rbinom(n, 1, 0.5))
  d$m <- 1 + d$x + 0.5 * (c0 - 2) + rnorm(n)
  d$y <- d$x + d$m + 0.3 * d$x * d$m + 0.2 * (c0 - 2) + rnorm(n)
  for (a in list(glm(m ~ x + v + I(v^2), data = d), glm(y ~ x * m + v + I(v^2), data = d))) {
    expect_false(anyNA(coef(a)))
    acc <- .fit_accuracy(a)
    expect_length(acc, 5L)
    expect_lt(sum(acc), 0.01)
  }
})
