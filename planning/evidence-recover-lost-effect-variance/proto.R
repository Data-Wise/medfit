suppressMessages(pkgload::load_all(Sys.getenv("MEDFIT_SRC", "../.."), quiet = TRUE, export_all = TRUE))
# factor of one lm/glm: V = F F'
fac1 <- function(m, hc3 = FALSE) {
  k <- seq_len(m$rank); p <- m$qr$pivot[k]
  R <- qr.R(m$qr)[k, k, drop = FALSE]
  Ri <- backsolve(R, diag(length(k)))
  if (!hc3) {
    r <- m$residuals; w <- if (is.null(m$weights)) rep(1, length(r)) else m$weights
    C <- sqrt(sum(w * r^2) / m$df.residual) * diag(length(k))
  } else {
    q <- qr.Q(m$qr)[, k, drop = FALSE]; w <- if (is.null(m$weights)) 1 else m$weights
    e <- sqrt(w) * m$residuals; if (length(w) > 1) e <- e[w != 0]
    B <- q * (e / (1 - rowSums(q^2)))
    qb <- qr(B, LAPACK = TRUE); Rb <- qr.R(qb); Rb[, qb$pivot] <- Rb; C <- t(Rb)
  }
  F <- matrix(0, length(k), length(k)); F[p, ] <- Ri %*% C
  rownames(F) <- names(coef(m)); F
}
facS <- function(mm, my, hc3 = FALSE) {
  A <- fac1(mm, hc3); B <- fac1(my, hc3)
  F <- rbind(cbind(A, matrix(0, nrow(A), ncol(B))), cbind(matrix(0, nrow(B), ncol(A)), B))
  rownames(F) <- c(paste0("m_", rownames(A)), paste0("y_", rownames(B))); F
}
facJ <- function(ms, pre) { # root from the residual columns, both pivots undone
  Q <- lapply(ms, function(m) qr.Q(m$qr)[, seq_len(m$rank), drop = FALSE]); L <- sapply(ms, function(m) as.numeric(m$residuals) / sqrt(m$df.residual))
  q0 <- qr(L, LAPACK = TRUE); T <- t(qr.R(q0))[order(q0$pivot), , drop = FALSE]
  B <- do.call(rbind, lapply(seq_len(ncol(T)), function(l) do.call(cbind, lapply(seq_along(ms), function(e) T[e, l] * Q[[e]])))); u <- qr(B, LAPACK = TRUE); C <- t(qr.R(u))[order(u$pivot), , drop = FALSE]
  at <- 0; do.call(rbind, lapply(seq_along(ms), function(i) { m <- ms[[i]]; k <- seq_len(m$rank); b <- matrix(0, length(k), ncol(C)); b[m$qr$pivot[k], ] <- backsolve(qr.R(m$qr)[k, k, drop = FALSE], C[at + k, , drop = FALSE]); at <<- at + length(k); rownames(b) <- paste0(pre[i], names(coef(m))); b })) }
# gradient over alias rows -> source rows of the factor
alias_of <- function(x, nm, src) { # map alias to source by treatment etc
  if (nm %in% src) return(nm)
  if (inherits(x, "medfit::InteractionMediationData")) switch(nm, a = paste0("m_", x@treatment), b = paste0("y_", x@mediator),
     c_prime = paste0("y_", x@treatment), b0 = "m_(Intercept)",
     theta3 = intersect(paste0("y_", c(paste0(x@treatment, ":", x@mediator), paste0(x@mediator, ":", x@treatment))), src)) else stop(nm)
}
se_fac <- function(x, F, terms) sapply(.effect_gradients(x)[terms], function(g) {
  i <- sapply(names(g), alias_of, x = x, src = rownames(F)); sqrt(sum(crossprod(F[i, , drop = FALSE], g)^2)) })
se_v <- function(x, terms) sapply(.effect_gradients(x)[terms], function(g) sqrt(max(.gradient_var(g, x@vcov), 0)))
ratio <- function(x, terms) sapply(.effect_gradients(x)[terms], function(g) .variance_bound(g, x@vcov) / .gradient_var(g, x@vcov))
kap <- function(m) { X <- model.matrix(m); if (!is.null(m$weights)) X <- X * sqrt(m$weights); kappa(scale(X, FALSE, sqrt(colSums(X^2))), exact = TRUE) }
T3 <- c("int_ref", "nde", "te")
