# Relative error of the stored fit, in SE units; the factor is kept when isTRUE(sum <= 0.01) and the working weights are current.
# design and score are measured: Q1 = X R^-1 must be orthonormal (R is right) and orthogonal to the recomputed residual (b is right).
gate1 <- function(m, hc3 = FALSE) {
  eps <- .Machine$double.eps; k <- seq_len(m$rank); p <- m$qr$pivot[k]; R <- qr.R(m$qr)[k, k, drop = FALSE]; X <- model.matrix(m)[, p, drop = FALSE]; n <- nrow(X); b <- coef(m)[p]
  w <- if (is.null(m$weights)) rep(1, n) else m$weights; o <- if (is.null(m$offset)) rep(0, n) else m$offset; e <- m$residuals; eta <- if (inherits(m, "glm")) m$linear.predictors else m$fitted.values
  s <- if (inherits(m, "glm") && m$family$family %in% c("binomial", "poisson")) 1 else sqrt(sum(w * e^2) / m$df.residual); nrm <- function(z) sqrt(sum(w * z^2)); len <- sqrt(colSums(R^2)); y <- eta + e - o
  Q1 <- sqrt(w) * X %*% backsolve(R, diag(length(k))); h <- rowSums(Q1^2)
  out <- c(signal = eps * (nrm(eta + e) + nrm(o) + sum(abs(b) * len)) / s, design = norm(crossprod(Q1) - diag(length(k)), "2"), score = sqrt(sum(crossprod(Q1, sqrt(w) * drop(y - X %*% b))^2)) / s, hc3 = 0)
  if (hc3) { r <- sqrt(w) * e; size <- sqrt(w) * (abs(eta + e) + abs(o) + drop(abs(X) %*% abs(b))); D <- r / (1 - h); dD <- eps * (size / (1 - h) + abs(r) / (1 - h)^2)
    out["hc3"] <- if (any(1 - h < 1e-13)) Inf else sqrt(sum(dD^2 * h)) / min(svd(qr.R(qr(Q1 * D, LAPACK = TRUE)))$d) }
  out
}
gateJ <- function(ms) { L <- sapply(ms, function(m) m$residuals); L <- sweep(L, 2, sqrt(colSums(L^2)), "/"); max(sapply(ms, function(m) sum(gate1(m)))) / min(svd(L)$d) }
wchk <- function(m) { if (!inherits(m, "glm")) return(0); f <- m$family; w <- m$prior.weights * f$mu.eta(m$linear.predictors)^2 / f$variance(m$fitted.values); u <- m$weights > 0 & w > 0; max(abs(w[u] / m$weights[u] - 1)) }
