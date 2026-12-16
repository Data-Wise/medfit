# C6 of planning/PLAN-numerical-conventions-checks-2026-12-15.md (ADR-numerical-conventions-2026-12.md, N-1).
# Products and determinants of quantities that can over- or underflow are decided on the log scale. Two real internal
# functions carry that rule, and this file calls both at inputs whose raw product or raw determinant leaves the double
# range:
#   .sem_sign_bounds()  (R/sem-nonzero.R): the sign-branch feasibility test, on the log scale with margin
#                       16 * .Machine$double.eps * max(1, abs(log_ratio)).
#   .sem_logdet()       (R/sem-ml.R): log|M| from a Cholesky factor, never det().
# N-1 has no medfit incident behind it; this is a regression guard with a planted defect, not a bug fix.
#
# Which inputs can fail a raw product (checked 2026-12-15; this is why the cases are not simply "factors of 1e-200"):
# a product that underflows to 0 or overflows to Inf gives the same empty/non-empty answer as the log test for every
# ratio a double can hold, because rounding to nearest is monotone. So full under/overflow (the "full underflow and
# overflow" test) is a non-discriminating control. Two situations do separate the raw product from the log scale:
#   1. the product lands in the subnormal range and rounds onto the ratio, so a branch that is truly empty looks
#      feasible;
#   2. the product rounds up to Inf although it is within roundoff of the ratio, so a branch that the margin keeps alive
#      (never proved empty on a roundoff-sized gap) looks empty.
#
# Planted defect (scratch script, quoted in the PR body, never committed to R/): replace log_lo, log_hi and the
# comparison in .sem_sign_bounds() with log(prod(lo)), log(prod(hi)), or with a raw prod() comparison; the "subnormal"
# and "overflow margin" tests must fail. Replace .sem_logdet() with log(det(m)); the log-determinant test must fail.
#
# Oracle: exact dyadic arithmetic. Every factor is mantissa * 2^k with a short mantissa, so the true product is
# prod(mantissa) * 2^sum(k) exactly and its log is sum(log(mantissa)) + sum(k) * log(2). No dependence on Rmpfr.
# Tolerance: every decision is either exactly on the ratio (log gap 0) or at least 0.2 away on the log scale, about
# 1e11 times the margin (2.5e-12), so no case depends on the margin's size except the one labeled "margin contract".

dy <- function(m, k) list(m = m, k = k, value = m * 2^k)

# log of the exact product of dyadic factors, by hand
dy_log <- function(f) sum(log(vapply(f, `[[`, 0, "m"))) + sum(vapply(f, `[[`, 0, "k")) * log(2)

# For a magnitude box [lo, hi] and |ratio|, build the lb/ub/sign/ratio of each of the four branch signs
# (sign of the first factor, sign of the ratio) the way .sem_sign_bounds() reads them: a negative factor has
# lower bound -hi and upper bound -lo.
sign_box_empty <- function(lo, hi, ratio_mag) {
  vapply(list(c(1, 1), c(1, -1), c(-1, 1), c(-1, -1)), function(s) {
    sgn <- s[1L]
    rs <- s[2L]
    signs <- c(sgn, sgn * rs)
    lb <- ifelse(signs > 0, lo, -hi)
    ub <- ifelse(signs > 0, hi, -lo)
    .sem_sign_bounds(list(idx = 1:2, ratio = rs * ratio_mag), lb, ub, sgn)$empty
  }, NA)
}

ratio_min <- dy(1, -1074) # the smallest positive double, 2^-1074, exactly

test_that("fixture arithmetic is what the comments say (raw products collapse here)", {
  expect_identical(ratio_min$value, 2^-1074)
  expect_true(ratio_min$value > 0)
  # subnormal rounding: 1.375 * 2^-1074 and 0.625 * 2^-1074 both round to 2^-1074
  expect_identical(2^-664 * (1.375 * 2^-410), 2^-1074)
  expect_identical(2^-664 * (0.625 * 2^-410), 2^-1074)
  # full underflow and overflow
  expect_identical(1e-200 * 1e-200, 0)
  expect_identical(1e200 * 1e200, Inf)
  # 2^1024 is not a double
  expect_identical(2^512 * 2^512, Inf)
  expect_true(is.finite(.Machine$double.xmax))
})

test_that("subnormal product: a truly empty branch is proved empty on the log scale", {
  # lower bound above the ratio by a factor of 1.375 (log gap 0.318); the raw product rounds onto the ratio
  lo <- list(dy(1, -664), dy(1.375, -410))
  expect_gt(dy_log(lo) - dy_log(list(ratio_min)), 0.3)
  expect_true(all(sign_box_empty(c(2^-664, 1.375 * 2^-410), c(Inf, Inf), ratio_min$value)))
  # upper bound below the ratio by a factor of 0.625 (log gap -0.470); the raw product rounds up onto the ratio
  hi <- list(dy(1, -664), dy(0.625, -410))
  expect_lt(dy_log(hi) - dy_log(list(ratio_min)), -0.4)
  expect_true(all(sign_box_empty(c(0, 0), c(2^-664, 0.625 * 2^-410), ratio_min$value)))
})

test_that("subnormal product: a feasible branch and an exact boundary stay open", {
  # ratio inside [0.75, 1.25] * 2^-1074 (log gaps -0.288 and +0.223)
  expect_false(any(sign_box_empty(c(2^-664, 0.75 * 2^-410), c(2^-664, 1.25 * 2^-410), ratio_min$value)))
  # product exactly on the ratio at both bounds (log gap 0): the margin must not prove it empty
  expect_false(any(sign_box_empty(c(2^-600, 2^-474), c(2^-600, 2^-474), ratio_min$value)))
  expect_identical(dy_log(list(dy(1, -600), dy(1, -474))), dy_log(list(ratio_min)))
})

test_that("full underflow and overflow: non-discriminating controls with a known answer", {
  # factors near 1e-200: the box product spans 1e-400 to 1e-380, below every positive double
  expect_true(all(sign_box_empty(c(1e-200, 1e-200), c(1e-190, 1e-190), 1e-300)))
  # the same lower bound with a high upper bound brackets 1e-300: feasible
  expect_false(any(sign_box_empty(c(1e-200, 1e-200), c(1, 1), 1e-300)))
  # factors near 1e200: the box product spans 1e400 and up, above every double
  expect_true(all(sign_box_empty(c(1e200, 1e200), c(1e250, 1e250), 1e300)))
  expect_false(any(sign_box_empty(c(1, 1), c(1e200, 1e200), 1e300)))
})

test_that("overflow margin contract: a product within roundoff of the ratio is never proved empty", {
  # lower product is exactly 2^1024, one half-ulp above .Machine$double.xmax (log gap 1.1e-16, inside the margin
  # 16 * eps * 709.8 = 2.5e-12). The log test keeps the branch; a raw product overflows to Inf and would drop it.
  expect_false(any(sign_box_empty(c(2^512, 2^512), c(2^513, 2^513), .Machine$double.xmax)))
  # one binary order above the margin's reach, the branch is empty on either scale
  expect_true(all(sign_box_empty(c(2^513, 2^512), c(2^514, 2^513), .Machine$double.xmax)))
})

test_that(".sem_logdet is exact on the log scale where det() under- or overflows", {
  # AR(1) matrix A[i, j] = rho^|i - j| has det(A) = (1 - rho^2)^(p - 1), so
  # log det(s * A) = p log s + (p - 1) log(1 - rho^2).
  p <- 8L
  rho <- 0.5
  a <- rho^abs(outer(seq_len(p), seq_len(p), "-"))
  closed <- function(log_s) p * log_s + (p - 1L) * log1p(-rho^2)
  for (e in c(-200, 0, 200)) { # det(s * A) is 1e-1600, 1 and 1e1600 times det(A)
    m <- 10^e * a
    expect_equal(.sem_logdet(m), closed(e * log(10)), tolerance = 1e-12)
  }
  expect_identical(det(1e-200 * a), 0) # the raw determinant has already lost the answer
  expect_identical(det(1e200 * a), Inf)
  # a covariance with many small factors: 400 variables of variance 0.01, determinant 1e-800
  big <- diag(0.01, 400L)
  expect_equal(.sem_logdet(big), 400 * log(0.01), tolerance = 1e-12)
  expect_identical(det(big), 0)
  # not positive definite is NA, not a number made from the sign of a determinant
  expect_identical(.sem_logdet(-diag(2)), NA_real_)
})
