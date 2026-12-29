# measured errors: Q1 = X R^-1 should be orthonormal (then R is right) and orthogonal to the recomputed residual (then b is right)
source("gate-rev4.R")
gate2 <- function(m, hc3 = FALSE) {
  g <- gate1(m, hc3); k <- seq_len(m$rank); p <- m$qr$pivot[k]; R <- qr.R(m$qr)[k, k, drop = FALSE]; X <- model.matrix(m)[, p, drop = FALSE]; w <- if (is.null(m$weights)) rep(1, nrow(X)) else m$weights
  eta <- if (inherits(m, "glm")) m$linear.predictors else m$fitted.values; o <- if (is.null(m$offset)) 0 else m$offset; y <- eta + m$residuals - o
  s <- if (inherits(m, "glm") && m$family$family %in% c("binomial", "poisson")) 1 else sqrt(sum(w * m$residuals^2) / m$df.residual)
  Q1 <- sqrt(w) * X %*% backsolve(R, diag(length(k))); E <- crossprod(Q1) - diag(length(k)); r <- sqrt(w) * drop(y - X %*% coef(m)[p])
  c(signal = g[["signal"]], cond = g[["cond"]], design = norm(E, "2"), score = sqrt(sum(crossprod(Q1, r)^2)) / s, hc3 = g[["hc3"]])
}
