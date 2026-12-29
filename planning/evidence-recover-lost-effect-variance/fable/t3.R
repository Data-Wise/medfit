# HC3: is delta a bound in units of the HC3 standard error? oracle = same fit with centered covariate / shifted outcome
source("proto.R"); source("gate.R"); quiet <- suppressWarnings
ex <- function(a, b, hc) quiet(extract_mediation(a, model_y = b, treatment = "X", mediator = "M", vcov_fun = if (hc) .vcov_hc3 else stats::vcov))
set.seed(7); out <- NULL
for (i in 1:400) { n <- sample(c(200, 1000), 1); off <- 10^runif(1, 2, 6); c0 <- sample(-2:2, n, TRUE); v <- off + c0; X <- rbinom(n, 1, .5)
  M <- 1 + X + .5 * c0 + rnorm(n); far <- abs(M - 1.5) > 1.5; s0 <- 10^runif(1, -7, -2); big <- 10^runif(1, 0, 3)
  e <- ifelse(far, big, s0) * rnorm(n); Yoff <- 10^runif(1, 0, 6) * sample(0:1, 1)
  Yc <- X + M + .3 * X * M + .2 * c0 + e; d <- data.frame(X, M, v, c0, Y = Yoff + Yc, Yc)
  a <- list(quiet(glm(M ~ X + v + I(v^2), data = d)), quiet(glm(Y ~ X * M + v + I(v^2), data = d)))
  b <- list(glm(M ~ X + c0 + I(c0^2), data = d), glm(Yc ~ X * M + c0 + I(c0^2), data = d))
  if (anyNA(unlist(lapply(a, coef)))) next
  xa <- tryCatch(ex(a[[1]], a[[2]], TRUE), error = function(e) NULL); if (is.null(xa)) next; xb <- ex(b[[1]], b[[2]], TRUE)
  r <- se_v(xb, T3); F <- facS(a[[1]], a[[2]], TRUE); sf <- tryCatch(se_fac(xa, F, T3), error = function(e) rep(NA, 3))
  dl <- max(sum(gate1(a[[1]], TRUE)), sum(gate1(a[[2]], TRUE)))
  mb <- se_v(ex(b[[1]], b[[2]], FALSE), T3)
  out <- rbind(out, data.frame(delta = dl, se_err = max(abs(sf / r - 1)), est = max(abs(c(xa@int_ref - xb@int_ref, xa@nde - xb@nde, xa@total_effect - xb@total_effect)) / r), hc_over_mb = min(r / mb), off, Yoff, s0)) }
out$b <- cut(log10(out$delta), c(-20, -4, -3, -2, -1, 0, 30))
print(aggregate(cbind(se_err, est, hc_over_mb) ~ b, out, function(z) c(n = length(z), max = signif(max(z), 2), min = signif(min(z), 2))), digits = 3)
k <- out[out$delta <= .01, ]; print(head(k[order(-k$est), ], 5), digits = 3); print(head(k[order(-k$se_err), ], 3), digits = 3)
