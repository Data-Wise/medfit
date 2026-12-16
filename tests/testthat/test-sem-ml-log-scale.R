# C6 of planning/PLAN-numerical-conventions-checks-2026-12-15.md (ADR-numerical-conventions-2026-12.md, N-1).
# Products and determinants of quantities that can over- or underflow are decided on the log scale. Two real internal
# functions carry that rule, and this file calls both at inputs whose raw product or raw determinant leaves the double
# range:
#   .sem_sign_bounds()  (R/sem-nonzero.R): the sign-branch feasibility test, on the log scale with margin
#                       16 * .Machine$double.eps * max(1, abs(log_ratio)).
#   .sem_logdet()       (R/sem-ml.R): log|M| from a Cholesky factor, never det().
# N-1 has no medfit incident behind it; this is a regression guard with a planted defect, not a bug fix.
#
# What separates the log test from a raw product (checked 2026-12-15):
# * A two-factor product that underflows to 0 or overflows to Inf gives the same empty/non-empty answer as the log
#   test, because rounding to nearest is monotone. The "full underflow and overflow" test is therefore a
#   non-discriminating control.
# * A product that lands in the subnormal range and rounds onto the ratio makes a truly empty branch look feasible
#   (the "subnormal" tests), and a product that rounds up to Inf within roundoff of the ratio makes a branch look
#   empty (the "overflow" test). These are the cases found so far, not a complete list of what a raw product gets
#   wrong; the margin tests and the known issue below are further cases.
# * The margin tests pin the margin formula from both sides (see below) and fail under a raw product too.
# * A known issue (Data-Wise/medfit#667) shows the margin does not scale with the cancelling logs of a huge and a tiny
#   factor: it proves a feasible point box empty at extreme scale. That test skips while the code is wrong.
#
# Planted defects (scratch script, quoted in the PR body, never committed to R/): log(prod(lo)) and log(prod(hi)) in
# place of the log sums, or a raw prod() comparison, in .sem_sign_bounds(); log(det(m)) in place of .sem_logdet(); and
# eight changes to the margin (0, x100, x0.01, x0.5, x2, 1e-3, no |log_ratio| scaling, no max(1, .)).
#
# Oracles and tolerances (ADR N-7):
# * Every .sem_sign_bounds() decision is a logical. The factors are dyadic (mantissa * 2^k, short mantissa), so the
#   true log of each product is exact up to the rounding of log() (about 1e-16 relative). Each case sits either
#   exactly on the ratio (log gap 0) or at least 0.2 from it on the log scale, except the margin tests, which sit at
#   about 0.6 and 1.4 times the margin (distance from the threshold at least 5e-13 where the logs are 173 or more, and
#   4 eps where they are near 0), many times the rounding error of the logs (about 5e-14 at log 173). Tolerance: none.
# * .sem_logdet(): closed form p * log(s) + (p - 1) * log1p(-rho^2). Measured relative error 4.4e-16 at p = 8 and
#   3.3e-15 at p = 400 (R 4.6.2, arm64 macOS, one machine). Worst-case bound n * eps * cond (cond 7.5 for the AR(1)
#   matrix) is 1.3e-14 at p = 8 and 8.9e-14 at p = 400. The tolerance 1e-12 is 11 times the larger bound and set before
#   the comparison; it is not widened to absorb a disagreement.

dy <- function(m, k) list(m = m, k = k, value = m * 2^k)

# log of the exact product of dyadic factors, by hand
dy_log <- function(f) sum(log(vapply(f, `[[`, 0, "m"))) + sum(vapply(f, `[[`, 0, "k")) * log(2)

# The fixtures need IEEE gradual underflow and overflow to Inf. A platform that flushes subnormals to zero (or rounds
# them differently) cannot reproduce them, so the affected tests skip with the reason instead of failing or passing
# vacuously.
subnormal_ok <- function() {
  identical(2^-1074 > 0, TRUE) &&
    identical(2^-664 * (1.375 * 2^-410), 2^-1074) && identical(2^-664 * (0.625 * 2^-410), 2^-1074)
}
subnormal_reason <- "this platform does not round subnormal products to 2^-1074 (flush-to-zero or no gradual underflow)"
overflow_ok <- function() identical(2^512 * 2^512, Inf) && is.finite(.Machine$double.xmax)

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

test_that("subnormal product: a truly empty branch is proved empty on the log scale", {
  skip_if_not(subnormal_ok(), subnormal_reason)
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
  skip_if_not(subnormal_ok(), subnormal_reason)
  # ratio inside [0.75, 1.25] * 2^-1074 (log gaps -0.288 and +0.223)
  expect_false(any(sign_box_empty(c(2^-664, 0.75 * 2^-410), c(2^-664, 1.25 * 2^-410), ratio_min$value)))
  # product exactly on the ratio at both bounds (log gap 0): the margin must not prove it empty
  expect_false(any(sign_box_empty(c(2^-600, 2^-474), c(2^-600, 2^-474), ratio_min$value)))
})

test_that("full underflow and overflow: non-discriminating controls with a known answer", {
  skip_if_not(identical(1e-200 * 1e-200, 0) && overflow_ok(), "this platform does not under- or overflow as IEEE")
  # factors near 1e-200: the box product spans 1e-400 to 1e-380, below every positive double
  expect_true(all(sign_box_empty(c(1e-200, 1e-200), c(1e-190, 1e-190), 1e-300)))
  # the same lower bound with a high upper bound brackets 1e-300: feasible
  expect_false(any(sign_box_empty(c(1e-200, 1e-200), c(1, 1), 1e-300)))
  # factors near 1e200: the box product spans 1e400 and up, above every double
  expect_true(all(sign_box_empty(c(1e200, 1e200), c(1e250, 1e250), 1e300)))
  expect_false(any(sign_box_empty(c(1, 1), c(1e200, 1e200), 1e300)))
})

test_that("a product that overflows to Inf within roundoff of the ratio is not proved empty", {
  skip_if_not(overflow_ok(), "this platform does not overflow 2^1024 to Inf")
  # lower product is exactly 2^1024, one ulp (2^971) above .Machine$double.xmax (log gap 1.1e-16, below the spacing of
  # doubles near log 709, so the computed logs are identical). A raw product overflows to Inf and would drop the branch.
  # This case does not pin the margin: it also passes with the margin set to 0.
  expect_false(any(sign_box_empty(c(2^512, 2^512), c(2^513, 2^513), .Machine$double.xmax)))
  # one binary order above, the branch is empty on either scale
  expect_true(all(sign_box_empty(c(2^513, 2^512), c(2^514, 2^513), .Machine$double.xmax)))
})

test_that("the margin is pinned from both sides, near log 0 and at large |log ratio|", {
  eps <- .Machine$double.eps
  # (a) |log ratio| = 0: margin 16 eps. Gaps of 12 eps (inside) and 20 eps (outside); all values exact doubles.
  expect_false(any(sign_box_empty(c(1, 1 + 12 * eps), c(Inf, Inf), 1))) # lower bound 12 eps above the ratio
  expect_true(all(sign_box_empty(c(1, 1 + 20 * eps), c(Inf, Inf), 1))) #  20 eps above: empty
  expect_false(any(sign_box_empty(c(0, 0), c(1, 1 - 12 * eps), 1))) # upper bound 12 eps below the ratio
  expect_true(all(sign_box_empty(c(0, 0), c(1, 1 - 20 * eps), 1))) #  20 eps below: empty
  # (a2) exact boundary where the computed logs disagree: log(a * b) differs from log(a) + log(b) by 1.1e-16 (checked
  # 2026-12-15), so a margin of 0 proves the feasible point box empty. Product of the bounds is exactly the ratio.
  a2 <- 3.6788965350707964e-17
  b2 <- 1.5915544308999752e+16
  expect_false(any(sign_box_empty(c(a2, b2), c(a2, b2), a2 * b2)))
  # (b) |log ratio| = 346.6 (ratio 2^500, margin 16 eps * 346.6 = 1.23e-12, 5546 eps): gaps of 3328 eps (0.6 of the
  # margin) and 7800 eps (1.4 of it). This pins the scaling with |log ratio|.
  big <- 2^250
  expect_false(any(sign_box_empty(c(big, big * (1 + 3328 * eps)), c(Inf, Inf), 2^500)))
  expect_true(all(sign_box_empty(c(big, big * (1 + 7800 * eps)), c(Inf, Inf), 2^500)))
  expect_false(any(sign_box_empty(c(0, 0), c(big, big * (1 - 3328 * eps)), 2^500)))
  expect_true(all(sign_box_empty(c(0, 0), c(big, big * (1 - 7800 * eps)), 2^500)))
  # the same at |log ratio| = 346.6 on the small side (ratio 2^-500)
  small <- 2^-250
  expect_false(any(sign_box_empty(c(small, small * (1 + 3328 * eps)), c(Inf, Inf), 2^-500)))
  expect_true(all(sign_box_empty(c(small, small * (1 + 7800 * eps)), c(Inf, Inf), 2^-500)))
})

test_that("KNOWN ISSUE Data-Wise/medfit#667: the margin ignores cancellation in the bound logs", {
  # The product of the bounds is exactly the ratio 7, so the branch is feasible at every k. The log test computes
  # sum(log(lo)) from two logs of size about 0.69 * k, whose rounding error exceeds the margin
  # 16 * eps * log(7) = 6.9e-15 once k is about 200 or more (observed 2026-12-15: TRUE at k = 200, 300, 664, 1000).
  # R/ is not changed in this check. The decision is asserted in two parts so that a skip can never hide a regression:
  # * working scales (observed FALSE with a gap of at least 5e-15 to the margin; k = 100 is left out, 1.8e-15 from the
  #   edge and libm-sensitive) are asserted unconditionally, so a new failure there is a failure, not a skip;
  # * the scales that fail today sit behind a temporary guard that names the issue and exactly those k. The guard
  #   covers only that list. When #667 is fixed all four assertions pass and the guard (and the skip) is deleted.
  feasible <- function(k) {
    b <- c(2^k, 7 * 2^-k)
    !any(sign_box_empty(b, b, 7))
  }
  for (k in c(1, 10, 50)) expect_true(feasible(k), info = paste("k =", k))
  known_failing <- c(200, 300, 664, 1000) # delete with the fix for #667
  still_wrong <- known_failing[!vapply(known_failing, feasible, NA)]
  reason <- paste0("known issue Data-Wise/medfit#667: a feasible point box is proved empty for k = ",
                   paste(still_wrong, collapse = ", "))
  skip_if(length(still_wrong) > 0L, reason)
  expect_true(all(vapply(known_failing, feasible, NA)))
})

test_that(".sem_logdet is exact on the log scale where det() under- or overflows", {
  # AR(1) matrix A[i, j] = rho^|i - j| has det(A) = (1 - rho^2)^(p - 1), so
  # log det(s * A) = p log s + (p - 1) log(1 - rho^2). The tolerance 1e-12 is derived in the header.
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
