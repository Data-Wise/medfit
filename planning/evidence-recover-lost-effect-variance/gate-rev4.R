# relative error of the stored fit, in units of the SE of the worst linear contrast; the factor is kept when it is <= 0.01
gate1 <- function(m, hc3 = FALSE) {
  eps <- .Machine$double.eps; k <- seq_len(m$rank); piv <- m$qr$pivot[k]; R <- qr.R(m$qr)[k, k, drop = FALSE]; Q <- qr.Q(m$qr)[, k, drop = FALSE]
  n <- length(m$residuals); w <- if (is.null(m$weights)) rep(1, n) else m$weights; r <- m$residuals; o <- if (is.null(m$offset)) rep(0, n) else m$offset
  eta <- if (inherits(m, "glm")) m$linear.predictors else m$fitted.values; X <- model.matrix(m)[, piv, drop = FALSE]; b <- abs(coef(m)[piv]); use <- w != 0
  if (nrow(Q) == n) use[] <- TRUE
  fam <- if (inherits(m, "glm")) m$family$family else "gaussian"; s <- if (fam %in% c("binomial", "poisson")) 1 else sqrt(sum(w * r^2) / m$df.residual)
  nrm <- function(z) sqrt(sum(w * z^2)); len <- sqrt(colSums(R^2)); ks <- 1 / min(svd(sweep(R, 2, len, "/"))$d)
  size <- abs(eta + r) + abs(o) + drop(abs(X) %*% b)
  out <- c(signal = eps * (nrm(eta + r) + nrm(o) + sum(b * len)) / s, cond = eps * ks, score = sqrt(sum(crossprod(Q, (sqrt(w) * r)[use])^2)) / s, hc3 = 0)
  if (hc3) { h <- rowSums(Q^2); e <- (sqrt(w) * r)[use]; D <- e / (1 - h); dD <- eps * ((sqrt(w) * size)[use] / (1 - h) + abs(e) / (1 - h)^2)
    out["hc3"] <- if (any(1 - h < 1e-13)) Inf else sqrt(sum(dD^2 * h)) / min(svd(qr.R(qr(Q * D, LAPACK = TRUE)))$d) }
  out
}
gateJ <- function(ms) { L <- sapply(ms, function(m) m$residuals); L <- sweep(L, 2, sqrt(colSums(L^2)), "/"); max(sapply(ms, function(m) sum(gate1(m)))) / min(svd(L)$d) }
