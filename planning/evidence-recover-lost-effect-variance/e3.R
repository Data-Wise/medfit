source("proto.R"); set.seed(3); out <- list()
for (ser in 0:1) for (off in c(0, 2000, 20000, 1e5)) for (sp in c(4, 30)) for (n in c(100, 600)) for (rep in 1:3) {
  c0 <- sample(0:sp, n, TRUE); v <- off + c0; cc <- v - off - sp / 2; X <- rbinom(n, 1, .5); u <- rnorm(n)
  M1 <- .5 * X + cc / sp + rnorm(n) + u; M2 <- .3 * X + .4 * M1 * ser - (cc / sp)^2 + rnorm(n) + u; Y <- X + M1 + M2 + .3 * X * M1 + .2 * X * M2 + cc / sp + rnorm(n)
  d <- data.frame(X, M1, M2, Y, v, cc)
  fit <- function(z) { t <- sprintf("%s + I(%s^2)", z, z); list(glm(as.formula(paste("M1 ~ X +", t)), data = d), glm(as.formula(paste("M2 ~ X +", if (ser) "M1 +", t)), data = d), glm(as.formula(paste("Y ~ X*M1 + X*M2 +", t)), data = d)) }
  ex <- function(m) suppressWarnings(extract_mediation(m[[1]], mediator_models = m[2], model_y = m[[3]], treatment = "X", mediator = c("M1", "M2"), structure = if (ser) "serial" else "parallel"))
  a <- fit("v"); b <- fit("cc"); if (anyNA(unlist(lapply(a, coef)))) { cat("drop", off, sp, "\n"); next }
  xa <- ex(a); xb <- ex(b); F <- facJ(a, c("m1_", "m2_", "y_")); T <- c("nie", "nde", "te")
  V <- F %*% t(F); s <- sqrt(diag(V)); r <- se_v(xb, T)
  out[[length(out) + 1]] <- data.frame(ser, off, sp, eff = T, err_v = abs(se_v(xa, T) / r - 1), err_f = abs(se_fac(xa, F, T) / r - 1), agree = max(abs(V - xa@vcov[rownames(F), rownames(F)]) / outer(s, s)), est = abs(c(xa@nie - xb@nie, xa@nde - xb@nde, xa@total_effect - xb@total_effect)) / r)
}
o <- do.call(rbind, out); print(aggregate(cbind(err_v, err_f, agree, est) ~ ser + off + sp, o, max), digits = 2)
