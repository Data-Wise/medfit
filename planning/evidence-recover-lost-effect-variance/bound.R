# first-order backward error of the least-squares solve, relative to the SE of the worst linear contrast of the equation
fit_error <- function(m) {
  k <- seq_len(m$rank); p <- m$qr$pivot[k]; R <- qr.R(m$qr)[k, k, drop = FALSE]; len <- sqrt(colSums(R^2)); b <- coef(m)[p]
  r <- m$residuals; w <- if (is.null(m$weights)) rep(1, length(r)) else m$weights; rss <- sum(w * r^2); s <- sqrt(rss / m$df.residual)
  y <- (if (inherits(m, "glm")) m$linear.predictors else m$fitted.values) + r; o <- if (is.null(m$offset)) 0 else m$offset
  ks <- 1 / min(svd(sweep(R, 2, len, "/"))$d)
  c(signal = .Machine$double.eps * (sqrt(sum(w * (y - o)^2)) + sum(abs(b) * len)) / s, cond = .Machine$double.eps * ks * sqrt(rss) / s, kappa = ks)
}
