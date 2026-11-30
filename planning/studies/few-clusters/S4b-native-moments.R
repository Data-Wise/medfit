# Convert the two-level path coefficients and intercepts to marginal moments.
s4b_native_moments <- function(theta) {
  mat <- function(keys) do.call(tl_sigma, as.list(unname(theta[keys])))
  u <- unname(theta[c("X~1.l2", "M~1.l2", "Y~1.l2")])
  u[2] <- u[2] + theta["a_b"] * u[1]
  u[3] <- u[3] + theta["cp_b"] * u[1] + theta["b_b"] * u[2]
  list(sw = mat(c("a_w", "b_w", "cp_w", "X~~X", "M~~M", "Y~~Y")), sb = mat(c("a_b", "b_b", "cp_b", "X~~X.l2", "M~~M.l2", "Y~~Y.l2")), mu = u)
}
