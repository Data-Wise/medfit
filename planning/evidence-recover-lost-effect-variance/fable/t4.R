# HC3 units: a noisy subgroup with its own dummy (X = 0, M and covariate constant there) makes sigma large and the HC3 SE small
source("proto.R"); source("gate.R"); quiet <- suppressWarnings
ex <- function(a, b, hc) quiet(extract_mediation(a, model_y = b, treatment = "X", mediator = "M", vcov_fun = if (hc) .vcov_hc3 else stats::vcov))
set.seed(11); n <- 400; k <- 40
for (big in c(1, 1e3, 1e5)) for (off in c(2e4, 1e5, 3e5)) { G <- rep(0:1, c(n, k)); X <- c(rbinom(n, 1, .5), rep(0, k)); c0 <- c(sample(-2:2, n, TRUE), rep(0, k)); v <- off + c0
  M <- c(1 + X[1:n] + .5 * c0[1:n] + rnorm(n), rep(1, k)); e <- c(1e-3 * rnorm(n), big * rnorm(k)); Y <- X + M + .3 * X * M + .2 * c0 + e
  d <- data.frame(X, M, v, c0, Y, G)
  a <- list(quiet(glm(M ~ X + v + I(v^2) + G, data = d)), quiet(glm(Y ~ X * M + v + I(v^2) + G, data = d)))
  b <- list(glm(M ~ X + c0 + I(c0^2) + G, data = d), glm(Y ~ X * M + c0 + I(c0^2) + G, data = d))
  if (anyNA(unlist(lapply(a, coef)))) { cat("dropped\n"); next }
  xa <- tryCatch(ex(a[[1]], a[[2]], TRUE), error = function(e) NULL); if (is.null(xa)) { cat("extract failed\n"); next }; xb <- ex(b[[1]], b[[2]], TRUE)
  r <- se_v(xb, T3); F <- facS(a[[1]], a[[2]], TRUE); sf <- se_fac(xa, F, T3); g <- rbind(gate1(a[[1]], TRUE), gate1(a[[2]], TRUE))
  cat(sprintf("big %g off %g | delta m %.2g y %.2g (y terms: %s) | est err in HC3 SE %.2g | factor SE err %.2g | HC3/model SE %.2g\n", big, off, sum(g[1, ]), sum(g[2, ]), paste(signif(g[2, ], 2), collapse = " "),
    max(abs(c(xa@int_ref - xb@int_ref, xa@nde - xb@nde, xa@total_effect - xb@total_effect)) / r), max(abs(sf / r - 1)), min(r / se_v(ex(b[[1]], b[[2]], FALSE), T3)))) }
