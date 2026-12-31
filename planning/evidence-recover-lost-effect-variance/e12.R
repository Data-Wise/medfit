# fills kappa 1e11..1e14 (1e13 limit) : tighter grid, tolerance lowered
source("proto.R"); set.seed(12); out <- list()
for (i in 1:700) { off <- 10^runif(1, 4, 8); sp <- sample(c(4, 10, 30), 1); pw <- sample(1:3, 1); n <- sample(c(80, 300), 1); hc <- rbinom(1, 1, .5)
  v <- off + sample(0:sp, n, TRUE); cc <- v - mean(v); cc <- v - round(off + sp / 2); s <- sd(cc); X <- rbinom(n, 1, .5); M <- .5 * X + cc / s + rnorm(n); Y <- X + M + .3 * X * M + cc / s + rnorm(n); d <- data.frame(X, M, Y, v, cc)
  tr <- function(z) paste(sprintf("I(%s^%d)", z, seq_len(pw)), collapse = "+"); fit <- function(z) lapply(c("M ~ X +", "Y ~ X*M +"), function(l) suppressWarnings(glm(as.formula(paste(l, tr(z))), data = d, control = glm.control(epsilon = 1e-14))))
  a <- fit("v"); b <- fit("cc"); if (anyNA(unlist(lapply(c(a, b), coef)))) next
  k <- max(kap(a[[1]]), kap(a[[2]])); if (k < 1e10 || k > 1e16) next
  ex <- function(m) suppressWarnings(extract_mediation(m[[1]], model_y = m[[2]], treatment = "X", mediator = "M", vcov_fun = if (hc) .vcov_hc3 else stats::vcov))
  xa <- tryCatch(ex(a), error = function(e) NULL); if (is.null(xa)) next; xb <- ex(b); r <- se_v(xb, T3); F <- facS(a[[1]], a[[2]], hc); sf <- se_fac(xa, F, T3); g <- .effect_gradients(xa)$nde
  sg <- rowSums(F^2)^.5; ii <- sapply(names(g), alias_of, x = xa, src = rownames(F)); bd <- sum(abs(g) * sg[ii])
  out[[length(out) + 1]] <- data.frame(k, rf = bd / sf[["nde"]], err = max(abs(sf / r - 1)), est = max(abs(c(xa@int_ref - xb@int_ref, xa@nde - xb@nde, xa@total_effect - xb@total_effect)) / r)) }
o <- do.call(rbind, out); o$b <- cut(log10(o$rf), c(0, 9, 10, 11, 12, 12.5, 13, 13.5, 14, 20)); print(do.call(rbind, by(o, o$b, function(z) data.frame(b = z$b[1], n = nrow(z), kmin = min(z$k), kmax = max(z$k), err = max(z$err), est = max(z$est)))), digits = 2)
