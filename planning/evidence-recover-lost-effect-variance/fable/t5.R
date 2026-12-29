# does the gate refuse recoverable fits as n grows? cond = eps * kappa * sqrt(df)
source("proto.R"); source("gate.R"); quiet <- suppressWarnings
ex <- function(a, b) quiet(extract_mediation(a, model_y = b, treatment = "X", mediator = "M"))
set.seed(5)
for (off in c(2e4, 1e5, 3e5)) for (n in c(600, 1e4, 1e5, 1e6)) { c0 <- sample(0:4, n, TRUE); v <- off + c0; cc <- c0 - 2; X <- rbinom(n, 1, .5); M <- 1 + X + .5 * cc + rnorm(n); Y <- X + M + .3 * X * M + .2 * cc + rnorm(n); d <- data.frame(X, M, Y, v, cc)
  a <- list(quiet(glm(M ~ X + v + I(v^2), data = d)), quiet(glm(Y ~ X * M + v + I(v^2), data = d))); b <- list(glm(M ~ X + cc + I(cc^2), data = d), glm(Y ~ X * M + cc + I(cc^2), data = d))
  if (anyNA(unlist(lapply(a, coef)))) { cat("off", off, "n", n, "column dropped\n"); next }
  xa <- ex(a[[1]], a[[2]]); xb <- ex(b[[1]], b[[2]]); r <- se_v(xb, T3); F <- facS(a[[1]], a[[2]]); sf <- se_fac(xa, F, T3); g <- rbind(gate1(a[[1]]), gate1(a[[2]]))
  fl <- any(sapply(.effect_gradients(xa)[T3], function(q) .lost_in_rounding(.gradient_var(q, xa@vcov), .variance_bound(q, xa@vcov), .least_part(q, xa@vcov), TRUE)))
  cat(sprintf("off %g n %g | flagged today %s | delta %.2g (cond %.2g) -> %s | factor SE err %.1e | est err in SE %.1e\n", off, n, fl, max(rowSums(g)), max(g[, 2]), if (max(rowSums(g)) <= .01) "kept" else "REFUSED",
    max(abs(sf / r - 1)), max(abs(c(xa@int_ref - xb@int_ref, xa@nde - xb@nde, xa@total_effect - xb@total_effect)) / r))) }
