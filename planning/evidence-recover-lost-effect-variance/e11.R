source("proto.R"); set.seed(11); out <- list()
for (off in c(0, 2000, 5000, 20000, 5e4, 1e5)) for (sp in c(4, 30)) for (prod in 0:1) for (extra in c(0, 8)) for (rep in 1:8) {
  n <- 200; cc <- sample(0:sp, n, TRUE); v <- off + cc; X <- rbinom(n, 1, .5); M <- X + cc / sp + rnorm(n); Y <- X + M + prod * X * M + rnorm(n); d <- data.frame(X, M, Y, v, cc); Z <- matrix(rnorm(n * 8), n); colnames(Z) <- paste0("z", 1:8); d <- cbind(d, Z)
  ex <- if (extra) paste("+", paste(colnames(Z), collapse = "+")) else ""
  fy <- as.formula(paste(if (prod) "Y ~ X * M + v + I(v^2)" else "Y ~ X + M + v + I(v^2)", ex)); fm <- as.formula(paste("M ~ X + cc", ex))
  x <- suppressWarnings(fit_mediation(fy, fm, data = d, treatment = "X", mediator = "M")); my <- suppressWarnings(glm(fy, data = d)); m <- glm(fm, data = d); if (anyNA(coef(my))) next
  F <- facS(m, my); g <- c("y_(Intercept)" = 1, y_X = 1, y_v = mean(v), "y_I(v^2)" = mean(v^2)); tr <- sum(crossprod(F[names(g), ], g)^2)
  imp <- function(S) { s <- sqrt(diag(S)); R <- S / outer(s, s); R <- (R + t(R)) / 2; e <- eigen(R, symmetric = TRUE); L <- s * e$vectors %*% diag(sqrt(pmax(e$values, 0))); rownames(L) <- rownames(S); L }
  w <- FALSE; withCallingHandlers(tryCatch(.draw_parameters(5, x@estimates, x@vcov, rounding = .effects_lost_in_rounding(x)), error = function(e) w <<- NA), warning = function(c) { w <<- TRUE; invokeRestart("muffleWarning") })
  s <- sqrt(rowSums(F^2)); sv <- svd(F / s); lam <- min(sv$d)^2; L <- imp(x@vcov); gw <- sv$u[, which.min(sv$d)] / s; names(gw) <- rownames(F)
  out[[length(out) + 1]] <- data.frame(prod, lam, sd = abs(sqrt(sum(crossprod(L[names(g), ], g)^2) / tr) - 1), worst = abs(sqrt(sum(crossprod(L[names(gw), ], gw)^2) / sum(crossprod(F, gw)^2)) - 1), w)
}
o <- do.call(rbind, out); o$l <- cut(log10(o$lam), c(-40, -18, -16, -15, -14, -13, -12, -10, 0)); print(do.call(rbind, by(o, list(o$l, o$prod), function(z) data.frame(l = z$l[1], product = z$prod[1], n = nrow(z), off5 = sum(z$sd > .05), max_sd = max(z$sd), max_worst_dir = max(z$worst), warned = sum(z$w, na.rm = TRUE)))), digits = 2)
