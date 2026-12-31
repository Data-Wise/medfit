source("proto.R"); set.seed(1); out <- list(); drops <- 0
for (off in c(0, 100, 2000, 5000, 20000, 1e5, 3e5)) for (sp in c(4, 30)) for (pw in 2:3) for (n in c(100, 600)) for (wt in 0:1) for (rep in 1:2) {
  c0 <- sample(0:sp, n, TRUE); v <- off + c0; cc <- v - off - sp / 2
  X <- rbinom(n, 1, plogis((cc) / sp)); M <- .5 * X + .3 * cc / sp - .4 * (cc / sp)^2 + rnorm(n)
  Y <- .2 * X + .4 * M + .3 * X * M + .5 * cc / sp + rnorm(n) * (1 + X); w <- if (wt) rexp(n) + .2 else rep(1, n)
  d <- data.frame(X, M, Y, v, cc, w)
  tr <- function(z) paste(sprintf("I(%s^%d)", z, seq_len(pw)), collapse = "+")
  fit <- function(z) list(glm(as.formula(paste("M ~ X +", tr(z))), data = d, weights = w), glm(as.formula(paste("Y ~ X*M +", tr(z))), data = d, weights = w))
  a <- fit("v"); b <- fit("cc")
  if (a[[1]]$rank < b[[1]]$rank || a[[2]]$rank < b[[2]]$rank) { drops <- drops + 1; cat("dropped", off, sp, pw, n, "\n"); next }
  for (hc in 0:1) {
    ex <- function(m) suppressWarnings(extract_mediation(m[[1]], model_y = m[[2]], treatment = "X", mediator = "M", vcov_fun = if (hc) .vcov_hc3 else stats::vcov))
    xa <- tryCatch(ex(a), error = function(e) {cat("ERR", off, sp, pw, conditionMessage(e), "\n"); NULL}); if (is.null(xa)) next
    xb <- ex(b); r <- se_v(xb, T3); F <- facS(a[[1]], a[[2]], hc); V <- F %*% t(F); Vs <- xa@vcov[rownames(F), rownames(F)]; s <- sqrt(diag(V))
    out[[length(out) + 1]] <- data.frame(off, sp, pw, n, wt, hc, eff = T3, ratio = ratio(xa, T3), err_v = se_v(xa, T3) / r - 1, err_f = se_fac(xa, F, T3) / r - 1,
      agree = max(abs(V - Vs) / outer(s, s)), est = (c(xa@int_ref, xa@nde, xa@total_effect) - c(xb@int_ref, xb@nde, xb@total_effect)) / r, k = max(kap(a[[1]]), kap(a[[2]])),
      a = abs(xa@a_path - xb@a_path) / sqrt(xb@vcov["a", "a"]), t3 = abs(xa@interaction - xb@interaction) / sqrt(xb@vcov["theta3", "theta3"]))
  }
}
o <- do.call(rbind, out); saveRDS(o, "e1.rds"); cat("dropped", drops, "effects", nrow(o), "\n")
o$rb <- cut(log10(abs(o$ratio)), c(-1, 6, 8, 10, 12, 13, 14, 15, 16, 40)); print(do.call(rbind, by(o, list(o$rb, o$hc), function(z) data.frame(rb = z$rb[1], hc = z$hc[1], n = nrow(z), maxk = max(z$k), err_v = max(abs(z$err_v)), err_f = max(abs(z$err_f)), agree = max(z$agree), est = max(abs(z$est)), a = max(z$a), t3 = max(z$t3)))), digits = 2)
