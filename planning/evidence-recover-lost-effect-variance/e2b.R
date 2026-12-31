# X:C and no intercept against exact (Rmpfr) arithmetic
source("proto.R"); if (!requireNamespace("Rmpfr", quietly = TRUE)) {cat("no Rmpfr\n"); quit()}
suppressMessages(library(Rmpfr)); set.seed(3)
gs <- function(X, prec = 300) { X <- mpfr(X, prec); p <- ncol(X); Q <- X; for (j in seq_len(p)) { for (pass in 1:2) for (i in seq_len(j - 1)) { s <- sum(Q[, i] * Q[, j]); Q[, j] <- Q[, j] - s * Q[, i] }; Q[, j] <- Q[, j] / sqrt(sum(Q[, j]^2)) }; Q }
exact_var <- function(m, g, prec = 300) { # var g'b = s2 g'(X'X)^-1 g with exact solve
  X <- mpfr(model.matrix(m), prec) * sqrt(mpfr(if (is.null(m$weights)) rep(1, nrow(model.matrix(m))) else m$weights, prec)); A <- crossprod(X); p <- ncol(X)
  b <- g; for (j in 1:p) { pv <- A[j, j]; for (i in seq_len(p)) if (i != j) { f <- A[i, j] / pv; A[i, ] <- A[i, ] - f * A[j, ]; b[i] <- b[i] - f * b[j] } }
  sum(g * b / diag(A)) }
res <- NULL
for (f in c("M ~ X * v + I(v^2)", "M ~ X*(v + I(v^2))", "M ~ 0 + X + v + I(v^2)")) for (off in c(2000, 20000)) for (r in 1:3) {
  n <- 100; v <- off + sample(0:4, n, TRUE); X <- rbinom(n, 1, .5); w <- rexp(n) + .2; M <- X + (v - off) + rnorm(n); d <- data.frame(X, v, M, w); m <- glm(as.formula(f), data = d, weights = w)
  if (anyNA(coef(m))) { cat("drop", f, off, "\n"); next }
  X1 <- .untreated_products(m, "X", model.matrix(m)); X1[, "X"] <- 0; wq <- mpfr(w, 300)
  g <- do.call(c, lapply(seq_len(ncol(X1)), function(j) sum(wq * mpfr(X1[, j], 300)) / sum(wq)))
  gd <- colSums(w * X1) / sum(w); F <- fac1(m); s2 <- summary(m)$dispersion
  res <- rbind(res, data.frame(f, off, k = kap(m), fac = sqrt(sum(crossprod(F, gd)^2) / (s2 * asNumeric(exact_var(m, g)))) - 1, vc = sqrt(max(0, drop(gd %*% vcov(m) %*% gd)) / (s2 * asNumeric(exact_var(m, g)))) - 1))
}
print(res, digits = 2)
