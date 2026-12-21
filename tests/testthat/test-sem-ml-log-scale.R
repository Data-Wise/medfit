# C6 of planning/PLAN-numerical-conventions-checks-2026-12-15.md (ADR-numerical-conventions-2026-12.md, N-1).
# Products and determinants of quantities that can over- or underflow are decided on the log scale. Two real internal
# functions carry that rule, and this file calls both at inputs whose raw product or raw determinant leaves the double
# range:
#   .sem_sign_bounds()  (R/sem-nonzero.R): the sign-branch feasibility test, on the log scale with margin
#                       16 * .Machine$double.eps * max(1, abs(log_ratio), lg), lg the finite abs() of the bound logs.
#   .sem_logdet()       (R/sem-ml.R): log|M| from a Cholesky factor, never det().
# The medfit incident behind N-1 is #667 (a bug fix: the margin ignored the size of the bound logs); this file guards
# that fix and the rule with planted defects.
#
# What separates the log test from a raw product (checked 2026-12-15):
# * A two-factor product that underflows to 0 or overflows to Inf gives the same empty/non-empty answer as the log
#   test whenever the true product is clearly (more than the margin) on one side of the ratio, because rounding to
#   nearest is monotone. The "full underflow and overflow" test uses such cases and is a non-discriminating control.
#   It is not true for every ratio: the "overflow" test below has a product within roundoff of the ratio.
# * A product that lands in the subnormal range and rounds onto the ratio makes a truly empty branch look feasible
#   (the "subnormal" tests), and a product that rounds up to Inf within roundoff of the ratio makes a branch look
#   empty (the "overflow" test). These are the cases found so far, not a complete list of what a raw product gets
#   wrong; the margin tests and the #667 tests below are further cases.
# * The margin tests pin the margin formula from both sides (see below) and fail under a raw product too.
# * The "indices, clipping and returned fields" test reads the returned lower, upper, signs and empty for a non-trivial
#   index pair and all four sign combinations; the "singular" cases keep .sem_logdet from accepting a singular matrix.
# * Data-Wise/medfit#667 (fixed): the margin once did not scale with the cancelling logs of a huge and a tiny factor, so
#   it proved a feasible point box empty at extreme scale, intermittently (not monotone in the scale). The margin now
#   includes the finite bound logs, and the #667 tests run unconditionally.
#
# Planted defects (scratch scripts, tables in the PR body, never committed to R/): log(prod(lo)) and log(prod(hi)) in
# place of the log sums, or a raw prod() comparison, in .sem_sign_bounds(); log(det(m)) in place of .sem_logdet(); nine
# changes to the margin (0, x100, x0.01, x0.5, x2, 1e-3, no |log_ratio| scaling, no max(1, .), max(10, .)); hardcoded
# indices 1:2; no sign clipping; swapped returned bounds; corrupted returned signs; lb >= ub; a pivoted chol().
# Platform robustness: every .sem_sign_bounds() decision is checked to survive a one-ulp change of any single log
# (log_ratio, lo[1], lo[2], hi[1], hi[2]; scratch script, table in the PR body). A case is kept only if its distance to
# the margin is several ulps of the largest log involved, because libm log() may differ by an ulp between platforms.
#
# Oracles and tolerances (ADR N-7):
# * Every .sem_sign_bounds() decision is a logical. The factors are dyadic (mantissa * 2^k, short mantissa), so the
#   true log of each product is exact up to the rounding of log() (about 1e-16 relative). Each case sits either
#   exactly on the ratio (log gap 0, products that are exact in binary) or at least 0.2 from it on the log scale,
#   except the margin tests, which sit at about 0.6 and 1.4 times the margin (distance from the threshold at least
#   5e-13 where the logs are 173 or more, and 4 eps where they are near 0) and the #667 scales k = 1, 10, 20
#   (distance to the margin at least 6.7e-15, which is 3.8 ulps of the largest log at k = 20). Tolerance: none.
# * .sem_logdet(): closed form p * log(s) + (p - 1) * log1p(-rho^2). Measured relative error 4.4e-16 at p = 8 and
#   3.3e-15 at p = 400 (R 4.6.2, arm64 macOS, one machine). The scale n * eps * cond (cond 7.5 for the AR(1) matrix) is
#   1.3e-14 at p = 8 and 8.9e-14 at p = 400; this is a heuristic for the size of the error, not a demonstrated
#   worst-case bound on a log determinant. The tolerance 1e-12 is 11 times the larger scale and about 300 times the
#   largest measured error, set before the comparison and not widened to absorb a disagreement.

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

test_that("Data-Wise/medfit#667: a feasible point box is never proved empty, at any scale or ratio", {
  # The product of the bounds is exactly the ratio, so the branch is feasible at every k. The log test sums two logs
  # of size about 0.69 * k whose rounding errors cancel only partly, so the margin must scale with the size of the
  # individual logs and not only with |log ratio|. Before the fix (ratio 7, point box c(2^k, 7 * 2^-k)) the branch
  # was proved empty at k = 95, then intermittently, and at every k from 184 to 300.
  feasible <- function(k, r) {
    b <- c(2^k, r * 2^-k)
    !any(sign_box_empty(b, b, r))
  }
  expect_true(feasible(300, 7)) # the reproduction in the issue
  expect_true(feasible(1000, 7))
  expect_true(feasible(664, 7))
  for (r in c(7, 1.5, 3, 1)) {
    bad <- Filter(function(k) !feasible(k, r), 1:300)
    expect_true(length(bad) == 0L, info = paste("ratio", r, "wrongly empty at k =", paste(bad, collapse = ", ")))
  }
  # a box of relative half-width 1e-12 around the ratio is feasible too (the issue's wider-box scan)
  w <- 1e-12
  for (k in c(100, 300, 664)) {
    expect_false(any(sign_box_empty(c(2^k, 7 * 2^-k * (1 - w)), c(2^k, 7 * 2^-k * (1 + w)), 7)), info = paste("k =", k))
  }
})

test_that("Data-Wise/medfit#667: a one-sided box whose bound product equals the ratio is never proved empty", {
  # QA: only the lower bounds (upper bounds infinite) or only the upper bounds (lower bounds 0) carry finite logs, so a
  # margin that reads the logs of one side only (or of the wrong side) falls back to the old formula here.
  for (r in c(7, 1.5, 3)) {
    bad <- Filter(function(k) {
      b <- c(2^k, r * 2^-k)
      any(sign_box_empty(b, c(Inf, Inf), r)) || any(sign_box_empty(c(0, 0), b, r))
    }, c(1:300, 400, 500, 664, 800, 1000))
    expect_true(length(bad) == 0L, info = paste("ratio", r, "wrongly empty at k =", paste(bad, collapse = ", ")))
  }
})

test_that("Data-Wise/medfit#667: a box infeasible by a clear margin is still proved empty at every scale", {
  # The widened margin is 16 * eps * (the largest |log|), 2.5e-12 at k = 1000; gaps of 1e-6 and 0.14 are far outside.
  for (k in c(1, 50, 300, 1000)) {
    for (gap in c(1e-6, 1e-3, 0.14)) {
      above <- c(2^k, 7 * 2^-k * (1 + gap)) # product above the ratio: lower bound above it
      below <- c(2^k, 7 * 2^-k * (1 - gap)) # product below the ratio: upper bound below it
      info <- paste("k =", k, "gap =", gap)
      expect_true(all(sign_box_empty(above, above, 7)), info = info)
      expect_true(all(sign_box_empty(below, below, 7)), info = info)
      expect_true(all(sign_box_empty(above, c(Inf, Inf), 7)), info = info)
      expect_true(all(sign_box_empty(c(0, 0), below, 7)), info = info)
    }
  }
})

test_that("Data-Wise/medfit#667: the bound-log term of the margin scales with |log(bound)|", {
  # Cancellation-heavy point boxes c(2^k, b): |log(bound)| is 208 to 693, far above |log ratio| = 1.95. The screen
  # error is at most E = 7 eps S, the margin M = 16 eps S (S = the largest |log| involved), so a gap of 0.5 M < M - E
  # must be kept and a gap of 1.5 M > M + E must be pruned. A cap on lg (at 100) or its removal shrinks M and prunes
  # the first case.
  skip_if_not_installed("Rmpfr")
  eps <- .Machine$double.eps
  exact_gap <- function(b) { # log(a * b / 7) to 200 bits, a = b[1], b = b[2]
    as.numeric(log(Rmpfr::mpfr(b[1], 200) * Rmpfr::mpfr(b[2], 200) / 7))
  }
  for (k in c(300, 664, 1000)) {
    s_k <- max(1, log(7), abs(log(2^k)), abs(log(7 * 2^-k)))
    margin <- 16 * eps * s_k
    for (side in c(1, -1)) {
      for (mult in c(0.5, 1.5)) {
        b <- c(2^k, 7 * 2^-k * (1 + side * mult * margin))
        achieved <- abs(exact_gap(b)) / margin
        info <- paste("k =", k, "side =", side, "gap / margin =", signif(achieved, 4))
        expect_true(abs(achieved - mult) < 0.01, info = info) # the constructed gap is the intended one
        empty <- sign_box_empty(b, b, 7)
        if (mult < 1) expect_false(any(empty), info = info) else expect_true(all(empty), info = info)
      }
    }
  }
})

test_that("Data-Wise/medfit#667: planted defects are caught (the old margin, the margin without the finite filter)", {
  old_margin <- sem_mutate(.sem_sign_bounds, "max(1, abs(log_ratio), lg)", "max(1, abs(log_ratio))")
  b <- c(2^300, 7 * 2^-300)
  spec <- list(idx = 1:2, ratio = 7)
  expect_false(.sem_sign_bounds(spec, b, b, 1)$empty)
  expect_true(old_margin(spec, b, b, 1)$empty) # the old formula reproduces the bug
  # without the finite filter a 0 or Inf bound makes the margin Inf and no branch is ever proved empty
  no_filter <- sem_mutate(.sem_sign_bounds, "lg <- abs(lg[is.finite(lg)])", "lg <- abs(lg)")
  expect_true(.sem_sign_bounds(spec, c(10, 10), c(Inf, Inf), 1)$empty)
  expect_false(no_filter(spec, c(10, 10), c(Inf, Inf), 1)$empty)
})

test_that("a factor bounded away from every finite value makes the branch empty, not NA", {
  # lb = Inf on a positive factor (or ub = -Inf on a negative one) leaves no finite value; before the guard the log
  # sums were Inf + -Inf = NaN and `empty` came back NA
  spec <- list(idx = 1:2, ratio = 1)
  expect_identical(.sem_sign_bounds(spec, c(Inf, 0), c(Inf, Inf), 1)$empty, TRUE)
  expect_identical(.sem_sign_bounds(spec, c(0, Inf), c(Inf, Inf), 1)$empty, TRUE)
  expect_identical(.sem_sign_bounds(spec, c(-Inf, -Inf), c(-Inf, 0), -1)$empty, TRUE)
  # a finite box next to it is unaffected
  expect_identical(.sem_sign_bounds(spec, c(0, 0), c(Inf, Inf), 1)$empty, FALSE)
  # planted defect: without the guard the first case is NA again
  no_guard <- sem_mutate(.sem_sign_bounds, "ub[k] <= 0 || lb[k] == Inf", "ub[k] <= 0")
  expect_true(is.na(no_guard(spec, c(Inf, 0), c(Inf, Inf), 1)$empty))
  no_guard_neg <- sem_mutate(.sem_sign_bounds, "lb[k] >= 0 || ub[k] == -Inf", "lb[k] >= 0")
  expect_true(is.na(no_guard_neg(spec, c(-Inf, -Inf), c(-Inf, 0), -1)$empty))
})

test_that("indices, clipping and returned fields are right for a non-trivial index pair and every sign combination", {
  # positions 3 and 1 carry the factors; position 2 holds unrelated bounds that a hardcoded 1:2 would pick up
  sb <- function(lb, ub, ratio, sign, idx = c(3L, 1L)) .sem_sign_bounds(list(idx = idx, ratio = ratio), lb, ub, sign)
  lb <- c(-2, 7, -3)
  ub <- c(5, 9, 4)
  # (sign of factor 1, sign of the ratio) -> signs, and the clipped bounds: a positive factor gets lb >= 0 and a
  # negative one ub <= 0, at the index positions only
  out <- sb(lb, ub, 0.4, 1)
  expect_identical(out$signs, c(1, 1))
  expect_identical(out$lower, c(0, 7, 0))
  expect_identical(out$upper, c(5, 9, 4))
  expect_false(out$empty)
  out <- sb(lb, ub, 0.4, -1)
  expect_identical(out$signs, c(-1, -1))
  expect_identical(out$lower, c(-2, 7, -3))
  expect_identical(out$upper, c(0, 9, 0))
  expect_false(out$empty)
  out <- sb(lb, ub, -0.4, 1)
  expect_identical(out$signs, c(1, -1))
  expect_identical(out$lower, c(-2, 7, 0))
  expect_identical(out$upper, c(0, 9, 4))
  expect_false(out$empty)
  out <- sb(lb, ub, -0.4, -1)
  expect_identical(out$signs, c(-1, 1))
  expect_identical(out$lower, c(0, 7, -3))
  expect_identical(out$upper, c(5, 9, 0))
  expect_false(out$empty)
  # the decision reads the index positions: factors at 3 and 1 are [10, 20] x [10, 20], product 100 or more > 0.4
  # (empty), while a hardcoded 1:2 would read position 2, [0, Inf], and call it feasible
  expect_true(sb(c(10, 0, 10), c(20, Inf, 20), 0.4, 1)$empty)
  # the reverse: factors at 3 and 1 are [0, Inf] x [10, 20] (feasible); a hardcoded 1:2 would read [10, 20] x [10, 20]
  expect_false(sb(c(10, 10, 0), c(20, 20, Inf), 0.4, 1)$empty)
  # a point box is not empty (lb == ub is allowed): 2 * 3 = 6
  expect_false(sb(c(2, 3), c(2, 3), 6, 1, idx = 1:2)$empty)
})

test_that(".sem_logdet rejects singular and indefinite matrices instead of returning a number", {
  expect_identical(.sem_logdet(matrix(1, 3, 3)), NA_real_) # rank 1
  expect_identical(.sem_logdet(diag(c(1, 0))), NA_real_) # exactly singular
  expect_identical(.sem_logdet(matrix(c(1, 2, 2, 1), 2, 2)), NA_real_) # indefinite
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
