# HC3 term: leverage depends on the column space, which rounding moves by eps * kappa, not eps
source("proto.R"); source("gate.R"); quiet <- suppressWarnings
ex <- function(a, b) quiet(extract_mediation(a, model_y = b, treatment = "X", mediator = "M", vcov_fun = .vcov_hc3))
set.seed(21); out <- NULL
for (i in 1:300) { n <- sample(c(100, 400), 1); off <- 10^runif(1, 3, 5.5); c0 <- sample(0:4, n, TRUE); v <- off + c0; cc <- c0 - 2; X <- rbinom(n, 1, .5); sp <- 10^runif(1, -3.5, -1)
  z <- sp * rnorm(n); z[1] <- 1; M <- 1 + X + .5 * cc + rnorm(n); Y <- X + M + .3 * X * M + .2 * cc + z + rnorm(n) * (1 + 2 * (seq_len(n) == 1)); d <- data.frame(X, M, Y, v, cc, z)
  a <- list(quiet(glm(M ~ X + v + I(v^2) + z, data = d)), quiet(glm(Y ~ X * M + v + I(v^2) + z, data = d))); b <- list(glm(M ~ X + cc + I(cc^2) + z, data = d), glm(Y ~ X * M + cc + I(cc^2) + z, data = d))
  if (anyNA(unlist(lapply(a, coef)))) next
  xa <- tryCatch(ex(a[[1]], a[[2]]), error = function(e) NULL); if (is.null(xa)) next; xb <- ex(b[[1]], b[[2]]); r <- se_v(xb, T3)
  F <- facS(a[[1]], a[[2]], TRUE); sf <- se_fac(xa, F, T3); g <- rbind(gate1(a[[1]], TRUE), gate1(a[[2]], TRUE)); h1 <- 1 - max(rowSums(qr.Q(b[[2]]$qr)^2))
  out <- rbind(out, data.frame(delta = max(rowSums(g)), hc = max(g[, 4]), cond = max(g[, 2]), se_err = max(abs(sf / r - 1)), est = max(abs(c(xa@int_ref - xb@int_ref, xa@nde - xb@nde, xa@total_effect - xb@total_effect)) / r), rest = h1, kap = kap(a[[2]]))) }
out$b <- cut(log10(out$delta), c(-20, -4, -3, -2, -1, 0, 30)); print(aggregate(cbind(se_err, est) ~ b, out, function(z) c(n = length(z), max = signif(max(z), 2))), digits = 3)
k <- out[out$delta <= .01, ]; print(head(k[order(-k$se_err), ], 6), digits = 3)
