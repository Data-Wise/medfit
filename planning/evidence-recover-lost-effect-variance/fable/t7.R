source("proto.R"); suppressMessages(library(Rmpfr)); quiet <- suppressWarnings
msolve <- function(A, b) { p <- nrow(A); b <- as(b, "mpfrMatrix"); if (is.null(dim(b))) dim(b) <- c(p, 1L); M <- cbind(A, b); for (i in 1:p) { M[i, ] <- M[i, ] / M[i, i]; for (j in setdiff(1:p, i)) M[j, ] <- M[j, ] - M[j, i] * M[i, ] }; M[, p + 1, drop = FALSE] }
cat("== closed form Var(m_ref) = sigma^2/sum(w) + xbar^2 Var(a), weights with zeros, offset; oracle = centered fit and 400-bit\n")
set.seed(31); n <- 60; X <- rbinom(n, 1, .4); c0 <- sample(0:4, n, TRUE); w <- runif(n, .2, 3); w[1:5] <- 0; o <- rnorm(n)
for (off in c(0, 2e4, 3e5)) { v <- off + c0; M <- 1 + X + .5 * c0 + o + rnorm(n); m <- quiet(glm(M ~ X + v + I(v^2), weights = w, offset = o)); if (anyNA(coef(m))) { cat("dropped\n"); next }
  xb <- sum(w * X) / sum(w); cf <- sum(w * m$residuals^2) / m$df.residual / sum(w) + xb^2 * vcov(m)["X", "X"]
  g <- c(1, 0, sum(w * v) / sum(w), sum(w * v^2) / sum(w)); F <- fac1(m); vf <- sum(crossprod(F, g)^2); vv <- drop(g %*% vcov(m) %*% g)
  # exact: weighted normal equations in 400 bits on the stored doubles
  Xm <- mpfr(cbind(1, X, v, v^2), 400); W <- mpfr(w, 400); y <- mpfr(M - o, 400); A <- t(Xm) %*% (Xm * W); bb <- msolve(A, t(Xm) %*% (W * y)); r <- y - Xm %*% bb
  s2 <- sum(W * r^2) / m$df.residual; gm <- c(mpfr(1, 400), mpfr(0, 400), sum(W * Xm[, 3]) / sum(W), sum(W * Xm[, 4]) / sum(W)); gm <- mpfr2array(gm, c(4, 1)); ve <- asNumeric(s2 * (t(gm) %*% msolve(A, gm)))
  cat(sprintf("off %g: closed form / exact - 1 = %.1e | factor %.1e | g'Vg %.1e | kappa %.1e\n", off, cf / ve - 1, vf / ve - 1, vv / ve - 1, kap(m))) }
