source("proto.R"); set.seed(4); out <- list(); B <- 4000
q <- function(z) unname(quantile(z, c(.025, .975)))
for (off in c(0, 2000, 20000, 1e5, 3e5)) for (sp in c(4, 30)) for (hc in 0:1) for (rep in 1:3) {
  n <- 200; c0 <- sample(0:sp, n, TRUE); v <- off + c0; X <- rbinom(n, 1, .5); M <- .5 * X + c0 / sp + rnorm(n); Y <- X + M + .3 * X * M + c0 / sp + rnorm(n)
  d <- data.frame(X, M, Y, v); d$cc <- v - off - sp / 2
  fit <- function(z) list(glm(as.formula(sprintf("M ~ X + %s + I(%s^2)", z, z)), data = d), glm(as.formula(sprintf("Y ~ X*M + %s + I(%s^2)", z, z)), data = d))
  ex <- function(m) suppressWarnings(extract_mediation(m[[1]], model_y = m[[2]], treatment = "X", mediator = "M", vcov_fun = if (hc) .vcov_hc3 else stats::vcov))
  a <- fit("v"); b <- fit("cc"); xa <- ex(a); xb <- ex(b); F <- facS(a[[1]], a[[2]], hc); Fb <- facS(b[[1]], b[[2]], hc)
  ref <- mediator_reference_mean(xa); refb <- mediator_reference_mean(xb)
  src <- rownames(F); z <- matrix(rnorm(B * ncol(F)), ncol(F)); th <- xa@estimates[src] + F %*% z; thb <- xb@estimates[rownames(Fb)] + Fb %*% z
  st <- function(th, ref) { nm <- sub("^b0$", "m_(Intercept)", names(ref$weights)); mr <- drop(crossprod(th[nm, ], ref$weights)) + ref$constant; th["y_X", ] + th["y_X:M", ] * mr }
  # user statistic written with raw predictions: E[Y|1,M(0)]-E[Y|0,M(0)] averaged at three rows, differencing full predictions
  P <- function(th, D, m) { xm <- model.matrix(delete.response(terms(a[[1]])), transform(D, X = 0)); m0 <- xm %*% th[paste0("m_", names(coef(a[[1]]))), ]
     f <- function(x) { n1 <- nrow(D); b <- th[paste0("y_", names(coef(a[[2]]))), ]; rep(b[1, ] + b["y_X", ] * x, each = n1) + t(t(m0) * b["y_M", ]) + outer(D$v, b["y_v", ]) + outer(D$v^2, b["y_I(v^2)", ]) + x * t(t(m0) * b["y_X:M", ]) }
     colMeans(f(1) - f(0)) }
  old <- suppressWarnings(tryCatch(t(.draw_parameters(B, xa@estimates, xa@vcov)), error = function(e) NULL))
  s0 <- xb; se0 <- sqrt(.gradient_var(.effect_gradients(xb)$nde, xb@vcov)); sF <- st(th, ref); sb <- st(thb, refb)
  # candidate (c): one extra row m_ref with accurate variance and covariances, drawn with today's eigen method
  g <- setNames(rep(0, nrow(F)), src); g[sub("^b0$", "m_(Intercept)", names(ref$weights))] <- ref$weights; Fc <- rbind(F, m_ref = drop(crossprod(g, F)))
  Vc <- rbind(cbind(xa@vcov[src, src], tcrossprod(F, Fc["m_ref", , drop = FALSE])), c(tcrossprod(Fc["m_ref", , drop = FALSE], F), sum(Fc["m_ref", ]^2))); dimnames(Vc) <- list(rownames(Fc), rownames(Fc)); Vc <- (Vc + t(Vc)) / 2
  mu <- c(xa@estimates[src], m_ref = sum(g * xa@estimates[src])); dc <- suppressWarnings(tryCatch(t(.draw_parameters(B, mu, Vc)), error = function(e) NULL)); sc <- if (is.null(dc)) NA else sd(dc["y_X", ] + dc["y_X:M", ] * dc["m_ref", ]) / sd(sb)
  # paired size of the loss inside the statistic: recompute with long arithmetic of the same draws is Rmpfr; use spread and quantiles
  out[[length(out) + 1]] <- data.frame(off, sp, hc, k = kap(a[[1]]), sd_old = if (is.null(old)) NA else sd(st(old, ref)) / sd(sb), sd_c = sc, sd_F = sd(sF) / sd(sb), sd_pred = sd(P(th, d, a)) / sd(sb), ciF = max(abs(q(sF) - q(sb))) / diff(q(sb)), ciP = max(abs(q(P(th, d, a)) - q(sb))) / diff(q(sb)), eps = .Machine$double.eps * max(abs(th)) / sd(sb))
}
print(aggregate(. ~ off + sp + hc, na.action = na.pass, do.call(rbind, out), function(z) c(min(z), max(z))), digits = 3)
