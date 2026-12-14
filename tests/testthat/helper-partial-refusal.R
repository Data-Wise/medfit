# Fixtures for the partial `fixed_x` refusals (D1). A fixed_x subset that leaves an exogenous variable free is defined
# for MLM, MLMV and MLMVS in an observed-variable recursive model (the covariances of the fixed and the free variables
# are estimated nuisance quantities, R/sem-fixedx-nuisance.R); a latent variable or a nonrecursive path is refused
# before any fit with `medfit_error_<estimator>_fixed_x`.
pfx_data <- function(n = 250, seed = 41) {
  set.seed(seed)
  x <- stats::rexp(n) - 1
  w <- stats::rnorm(n)
  z <- 0.3 * x + stats::rnorm(n)
  f <- 0.5 * x + 0.3 * w + 0.2 * z + stats::rexp(n) - 1
  data.frame(x = x, w = w, z = z, y1 = f + stats::rexp(n) - 1, y2 = 0.8 * f + stats::rexp(n) - 1,
             y3 = 1.1 * f + stats::rexp(n) - 1)
}
pfx_latent <- "f =~ y1 + y2 + y3\nf ~ x + w + z"
# a feedback loop between y1 and y2, each with an exogenous variable the other lacks (identified); pfx_nonrec_data() has
# a true loop, so the maximum likelihood fit converges (MLR then reports NA with a classed warning)
pfx_nonrec <- "y1 ~ x + y2\ny2 ~ y1 + w"
pfx_nonrec_data <- function(n = 400, seed = 17) {
  set.seed(seed)
  x <- stats::rexp(n) - 1
  w <- stats::rnorm(n)
  e1 <- stats::rnorm(n)
  e2 <- stats::rnorm(n)
  b <- matrix(c(0, 0.3, 0.2, 0), 2, 2)
  y <- t(solve(diag(2) - b, rbind(0.6 * x + e1, 0.5 * w + e2)))
  data.frame(x = x, w = w, y1 = y[, 1L], y2 = y[, 2L], z = stats::rnorm(n))
}
# the completed-table columns `.sem_mlm_check_fixed_x()` reads, for a latent model with exogenous x, w and the product
# column w:x
pfx_tab <- function() {
  data.frame(lhs = c("f", "f", "f", "f", "f"), op = c("=~", "=~", "~", "~", "~"),
             rhs = c("y1", "y2", "x", "w", "w:x"), user = 1L, stringsAsFactors = FALSE)
}
# C1: a free exogenous variable z with a fixed or constrained mean beside a fixed exogenous x whose sample mean is not
# zero. The engine's model (the marginal moments of z fixed or constrained, the covariance with x estimated) and the
# recast model (z regressed on x, the intercept of z fixed or constrained) impose different restrictions, so the scaled
# statistic differs from lavaan's recast (MLR 0.882 against 0.808, MLM 0.714 against 0.793 on this data).
pfx_mean_data <- function(n = 300, seed = 5) {
  set.seed(seed)
  x <- stats::rexp(n) + 1
  z <- 0.4 * x + stats::rexp(n) - 1.2
  y <- 0.3 * x + 0.4 * z + stats::rexp(n) - 1
  data.frame(x = x, z = z, y = y)
}
pfx_mean_fixed <- "y ~ x + z\nz ~ 0*1"
pfx_mean_tied <- "y ~ x + z\nz ~ a*1\ny ~ b*1\na == b"
