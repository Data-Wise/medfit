# variance of the NDE that today's eigen draws imply (no sampling), against F; is there a warning?
source("proto.R"); set.seed(8); out <- list(); rg <- list()
for (off in c(0, 500, 2000, 8000, 20000, 5e4, 1e5, 3e5)) for (sp in c(4, 10, 30, 100)) for (n in c(80, 400)) for (hc in 0:1) for (rep in 1:3) {
  c0 <- sample(0:sp, n, TRUE); v <- off + c0; X <- rbinom(n, 1, .5); M <- .5 * X + c0 / sp + rnorm(n); Y <- X + M + .3 * X * M + c0 / sp + rnorm(n); d <- data.frame(X, M, Y, v, v2 = v^2); d$cc <- v - off - sp / 2; d$cc2 <- d$cc^2
  a <- suppressWarnings(list(glm(M ~ X + v + v2, data = d), glm(Y ~ X * M + v + v2, data = d))); if (anyNA(unlist(lapply(a, coef)))) next
  x <- suppressWarnings(extract_mediation(a[[1]], model_y = a[[2]], treatment = "X", mediator = "M", vcov_fun = if (hc) .vcov_hc3 else stats::vcov)); F <- facS(a[[1]], a[[2]], hc)
  g <- .effect_gradients(x)$nde; vF <- se_fac(x, F, "nde")^2
  S <- x@vcov; s <- sqrt(diag(S)); R <- S / outer(s, s); R <- (R + t(R)) / 2; e <- eigen(R, symmetric = TRUE); L <- s * e$vectors %*% diag(sqrt(pmax(e$values, 0))); rownames(L) <- rownames(S)
  w <- FALSE; withCallingHandlers(tryCatch(.draw_parameters(10, x@estimates, S, rounding = .effects_lost_in_rounding(x)), error = function(e) w <<- NA), warning = function(c) { w <<- TRUE; invokeRestart("muffleWarning") })
  sF <- sqrt(rowSums(F^2)); lam <- min(svd(F / sF)$d)^2
  out[[length(out) + 1]] <- data.frame(hc, lam, ratio = ratio(x, "nde"), sd = sqrt(sum(crossprod(L[names(g), ], g)^2) / vF), warn = w)
  if (!hc) for (cond in 0:1) { r1 <- tryCatch(suppressWarnings(fit_mediation(Y ~ X * M + v + v2, M ~ X + v + v2, data = d, treatment = "X", mediator = "M", engine = "regmedint")), error = function(e) NULL)
    if (!is.null(r1) && !cond) { r2 <- fit_mediation(Y ~ X * M + cc + cc2, M ~ X + cc + cc2, data = d, treatment = "X", mediator = "M", engine = "regmedint"); rg[[length(rg) + 1]] <- abs(suppressWarnings(.effect_se(r1, T3)) / .effect_se(r2, T3) - 1) } }
}
o <- do.call(rbind, out); o$b <- cut(log10(abs(o$ratio)), c(-1, 8, 10, 11, 12, 13, 14, 15, 40)); o$l <- cut(log10(o$lam), c(-40, -18, -16, -15, -14, -13, -12, -10, -8, 0))
f <- function(z, k) data.frame(b = z[[k]][1], n = nrow(z), off5 = sum(abs(z$sd - 1) > .05), silent5 = sum(abs(z$sd - 1) > .05 & z$warn %in% FALSE), worst = max(abs(z$sd - 1)), worst_silent = max(c(0, abs(z$sd - 1)[z$warn %in% FALSE])), warned = sum(z$warn, na.rm = TRUE))
saveRDS(o, "e8.rds"); for (k in c("b", "l")) print(do.call(rbind, by(o, o[[k]], f, k = k)), digits = 2)
cat("regmedint fits", length(rg), "worst SE error", max(unlist(rg)), "\n")
