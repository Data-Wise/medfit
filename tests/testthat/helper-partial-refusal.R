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
# a feedback loop between y1 and y2 (refused before any fit, so identification does not matter)
pfx_nonrec <- "y1 ~ x + y2\ny2 ~ y1 + w + z"
# the completed-table columns `.sem_mlm_check_fixed_x()` reads, for a latent model with exogenous x, w and the product
# column w:x
pfx_tab <- function() {
  data.frame(lhs = c("f", "f", "f", "f", "f"), op = c("=~", "=~", "~", "~", "~"),
             rhs = c("y1", "y2", "x", "w", "w:x"), user = 1L, stringsAsFactors = FALSE)
}
