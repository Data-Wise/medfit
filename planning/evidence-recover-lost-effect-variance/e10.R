source("proto.R"); set.seed(10); res <- NULL
cat("== options (b), (d) and the closed form, SE of the reference mean, relative error against exact arithmetic\n"); suppressMessages(library(Rmpfr))
ev <- function(X, w, g) { X <- mpfr(X, 400) * sqrt(mpfr(w, 400)); A <- crossprod(X); p <- ncol(X); b <- g; for (j in 1:p) { pv <- A[j, j]; for (i in seq_len(p)) if (i != j) { f <- A[i, j] / pv; A[i, ] <- A[i, ] - f * A[j, ]; b[i] <- b[i] - f * b[j] } }; asNumeric(sum(g * b / diag(A))) }
for (off in c(2000, 20000, 3e5)) for (r in 1:4) { n <- 100; v <- off + sample(0:4, n, TRUE); X <- rbinom(n, 1, .5); w <- rexp(n) + .2; M <- X + (v - off) + rnorm(n); Y <- X * M + X + rnorm(n); d <- data.frame(X, v, M, Y, w)
  m <- glm(M ~ X + v + I(v^2), data = d, weights = w); my <- glm(Y ~ X * M + v + I(v^2), data = d, weights = w); D <- model.matrix(m); x <- suppressWarnings(extract_mediation(m, model_y = my, treatment = "X", mediator = "M"))
  wq <- mpfr(w, 400); g <- do.call(c, lapply(1:4, function(j) if (j == 2) mpfr(0, 400) else sum(wq * mpfr(D[, j], 400)) / sum(wq))); gd <- asNumeric(g); tr <- sqrt(ev(D, w, g)); s <- sqrt(summary(m)$dispersion)
  eq <- x@equations$m; mf <- model.frame(eq$terms, x@data, xlev = eq$xlevels); Db <- model.matrix(eq$terms, mf); qb <- qr(Db * sqrt(eq$weights), tol = 0); b <- sqrt(sum(backsolve(qr.R(qb), gd[qb$pivot], transpose = TRUE)^2))
  Dc <- D; for (j in 3:4) Dc[, j] <- D[, j] - gd[j]; dd <- sqrt(solve(crossprod(Dc * sqrt(w)), tol = 0)[1, 1])
  xb <- sum(w * X) / sum(w); cf <- sqrt(1 / sum(w) + xb^2 * vcov(m)["X", "X"] / s^2)
  res <- rbind(res, data.frame(off, today = sqrt(max(0, drop(gd %*% vcov(m) %*% gd))) / s / tr - 1, factor = sqrt(sum(crossprod(fac1(m), gd)^2)) / s / tr - 1, recompute = b / tr - 1, centered_columns = dd / tr - 1, closed = cf / tr - 1)) }
print(aggregate(. ~ off, res, function(z) max(abs(z))), digits = 2)
cat("== a statistic that is not an effect of the object: E[Y | X = 1, M = 0, mean covariates]; raw covariates in the outcome model only\n")
for (prod in 1:0) for (off in c(20000, 1e5)) { n <- 200; cc <- sample(0:4, n, TRUE); v <- off + cc; X <- rbinom(n, 1, .5); M <- X + cc + rnorm(n); Y <- X + M + prod * X * M + rnorm(n); d <- data.frame(X, M, Y, v, cc)
  fy <- if (prod) Y ~ X * M + v + I(v^2) else Y ~ X + M + v + I(v^2); x <- fit_mediation(fy, M ~ X + cc, data = d, treatment = "X", mediator = "M"); my <- glm(fy, data = d); m <- glm(M ~ X + cc, data = d)
  g <- c("y_(Intercept)" = 1, y_X = 1, y_v = mean(v), "y_I(v^2)" = mean(v^2)); w <- character()
  b <- withCallingHandlers(bootstrap_mediation(function(th) sum(th[names(g)] * g), method = "parametric", mediation_data = x, n_boot = 2000, seed = 1), warning = function(c) { w <<- c(w, class(c)[1]); invokeRestart("muffleWarning") })
  F <- facS(m, my); cat("product", prod, "offset", off, "SD today / right:", round(sd(b@boot_estimates) / sqrt(sum(crossprod(F[names(g), ], g)^2)), 2), "warning:", length(w), "\n") }
cat("== binary mediator and outcome, linear predictor at the means, against centered\n")
for (off in c(2000, 20000, 1e5)) { n <- 400; cc <- sample(0:4, n, TRUE); v <- off + cc; X <- rbinom(n, 1, .5); M <- rbinom(n, 1, plogis(X + .3 * cc - 1)); d <- data.frame(X, M, v, cc); m <- glm(M ~ X + v + I(v^2), binomial, d); b <- glm(M ~ X + cc + I(cc^2), binomial, d)
  f <- function(m, z) { r <- backsolve(qr.R(m$qr)[1:4, 1:4], diag(4)); F <- r; F[m$qr$pivot, ] <- r; sqrt(sum(crossprod(F, c(1, 0, mean(z), mean(z^2)))^2)) }; g <- c(1, 0, mean(v), mean(v^2)); r <- f(b, cc)
  cat(off, "factor", signif(f(m, v) / r - 1, 2), " vcov", signif(sqrt(max(0, drop(g %*% vcov(m) %*% g))) / r - 1, 2), "\n") }
