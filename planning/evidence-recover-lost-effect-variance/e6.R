# extreme condition numbers: fitter tolerance removed; reference = centered fit
source("proto.R"); set.seed(6); out <- list()
for (tiny in 0:1) for (off in 10^(3:9)) for (sp in c(1.5, 4, 30)) for (pw in 1:3) for (rep in 1:3) {
  n <- 150; c0 <- if (sp < 2) rnorm(n) else sample(0:sp, n, TRUE); v <- off + c0; cc <- v - off - mean(v - off); s <- sd(cc)
  X <- rbinom(n, 1, .5); M <- .5 * X + cc / s + rnorm(n); Y <- .2 * X + .4 * M + .3 * X * M + cc / s + rnorm(n); d <- data.frame(X, M, Y, v, cc)
  tr <- function(z) paste(sprintf("I(%s^%d)", z, seq_len(pw)), collapse = "+")
  fit <- function(z) lapply(c("M ~ X +", "Y ~ X*M +"), function(l) suppressWarnings(glm(as.formula(paste(l, tr(z))), data = d, control = glm.control(epsilon = if (tiny) 1e-14 else 1e-8, maxit = 25))))
  a <- fit("v"); b <- fit("cc"); if (anyNA(unlist(lapply(a, coef)))) { out[[length(out) + 1]] <- data.frame(tiny, k = NA, err_f = NA, est = NA, a = NA, t3 = NA, conv = NA, rf = NA, rv = NA); next }
  ex <- function(m) suppressWarnings(extract_mediation(m[[1]], model_y = m[[2]], treatment = "X", mediator = "M"))
  xa <- tryCatch(ex(a), error = function(e) NULL); if (is.null(xa)) { cat("ERR\n"); next }; xb <- ex(b); r <- se_v(xb, T3); F <- facS(a[[1]], a[[2]]); sf <- se_fac(xa, F, T3)
  gr <- .effect_gradients(xa)$nde; bnd <- sqrt(.variance_bound(gr, xa@vcov))
  out[[length(out) + 1]] <- data.frame(tiny, k = max(kap(a[[1]]), kap(a[[2]])), err_f = max(abs(sf / r - 1)), est = max(abs(c(xa@int_ref - xb@int_ref, xa@nde - xb@nde, xa@total_effect - xb@total_effect)) / r),
     a = abs(xa@a_path - xb@a_path) / sqrt(xb@vcov["a", "a"]), t3 = abs(xa@interaction - xb@interaction) / sqrt(xb@vcov["theta3", "theta3"]), conv = a[[1]]$converged && a[[2]]$converged, rf = bnd / sf[["nde"]], rv = 0)
}
o <- do.call(rbind, out); saveRDS(o, "e6.rds"); cat("NA coef by setting:", table(o$tiny, is.na(o$k)), "\n"); o <- o[!is.na(o$k), ]
o$kb <- cut(log10(o$k), c(0, 6, 8, 10, 11, 12, 13, 14, 15, 16, 20)); print(do.call(rbind, by(o, list(o$kb, o$tiny), function(z) data.frame(tiny = z$tiny[1], kb = z$kb[1], n = nrow(z), noconv = sum(!z$conv), err_f = max(z$err_f), est = max(z$est), a = max(z$a), t3 = max(z$t3), rf = log10(max(z$rf))))), digits = 2)
o$rb <- cut(log10(o$rf), c(-1, 8, 9, 10, 11, 12, 13, 14, 15, 20)); print(do.call(rbind, by(o, o$rb, function(z) data.frame(rb = z$rb[1], n = nrow(z), err_f = max(z$err_f), est = max(z$est)))), digits = 2)
