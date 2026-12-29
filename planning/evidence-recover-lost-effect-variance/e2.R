source("proto.R"); set.seed(2); out <- list()
# special designs: raw v against v - off
designs <- list(
  plain = list("M ~ X + v + I(v^2)", "Y ~ X*M + v + I(v^2)"),
  noint_m = list("M ~ 0 + X + v + I(v^2)", "Y ~ X*M + v + I(v^2)"),   # not centering-invariant: skip ref
  factor = list("M ~ X + g + v + I(v^2)", "Y ~ X*M + g + v + I(v^2)"),
  nointfac = list("M ~ 0 + g + X + v + I(v^2)", "Y ~ X*M + g + v + I(v^2)"),
  inter = list("M ~ X * v + I(v^2) ", "Y ~ X*M + X*v + I(v^2)"),
  inter2 = list("M ~ X * (v + I(v^2))", "Y ~ X*M + v + I(v^2)"),
  offset = list("M ~ X + v + I(v^2) + offset(o)", "Y ~ X*M + v + I(v^2)"))
for (nm in names(designs)) for (off in c(2000, 20000)) for (wt in 0:2) for (hc in 0:1) for (eng in c("glm", "lm")) {
  n <- 200; c0 <- sample(0:4, n, TRUE); v <- off + c0; g <- factor(sample(letters[1:3], n, TRUE)); X <- rbinom(n, 1, .5); o <- 5 + rnorm(n)
  M <- .5 * X + .3 * c0 - .1 * c0^2 + rnorm(n) + o * (nm == "offset"); Y <- .2 * X + .4 * M + .3 * X * M + c0 + rnorm(n)
  w <- switch(wt + 1, rep(1, n), rexp(n) + .2, sample(0:3, n, TRUE))
  D <- data.frame(X, M, Y, v, g, o, w); Dc <- D; Dc$v <- D$v - off - 2
  f <- function(D) lapply(designs[[nm]], function(z) if (eng == "glm") glm(as.formula(z), data = D, weights = w) else lm(as.formula(z), data = D, weights = w, tol = 1e-13))
  a <- f(D); b <- f(Dc); if (a[[1]]$rank < length(coef(a[[1]])) || a[[2]]$rank < length(coef(a[[2]]))) { cat("drop", nm, off, eng, "\n"); next }
  ex <- function(m) suppressWarnings(extract_mediation(m[[1]], model_y = m[[2]], treatment = "X", mediator = "M", m_star = 1, vcov_fun = if (hc) .vcov_hc3 else stats::vcov))
  xa <- tryCatch(ex(a), error = function(e) {cat("ERR", nm, off, conditionMessage(e), "\n"); NULL}); if (is.null(xa)) next
  F <- facS(a[[1]], a[[2]], hc); sf <- se_fac(xa, F, T3)
  inv <- !nm %in% c("noint_m", "inter", "inter2")
  # reference: same model centered; for X:v the a,cde change with centering but NDE at X=0 .. compare to 100x more exact: refit with F on centered when invariant
  r <- if (inv) se_v(ex(b), T3) else rep(NA, 3)
  # Q form of the reference mean (X'W1/sum w minus treated columns)
  m <- a[[1]]; X0 <- model.matrix(m); ww <- if (is.null(m$weights)) rep(1, n) else m$weights
  dl <- colSums(ww * (X0 - .untreated_products(m, "X", X0))) / sum(ww); dl["X"] <- sum(ww * X0[, "X"]) / sum(ww)
  k <- seq_len(m$rank); Q <- qr.Q(m$qr)[, k]; R <- qr.R(m$qr)[k, k]; piv <- m$qr$pivot[k]
  tQ <- colSums(Q * sqrt(ww[ww != 0])) / sum(ww) - backsolve(R, dl[piv], transpose = TRUE)
  mr <- .reference_mean_value(attr(xa@data, "medfit_reference_mean"), xa@estimates)
  gm <- rep(0, length(coef(m))); names(gm) <- names(coef(m)); wts <- attr(xa@data, "medfit_reference_mean")$weights; names(wts) <- sub("^b0$", "(Intercept)", sub("^m_", "", names(wts))); gm[names(wts)] <- wts
  tR <- backsolve(R, gm[piv], transpose = TRUE)
  out[[length(out) + 1]] <- data.frame(nm, off, wt, hc, eng, eff = T3, k = kap(m), err_v = se_v(xa, T3) / (if (inv) r else sf) - 1, err_f = sf / r - 1, QvsR = sqrt(sum((tQ - tR)^2) / sum(tR^2)))
}
o <- do.call(rbind, out)
print(aggregate(cbind(k, err_v = abs(err_v), err_f = abs(err_f), QvsR) ~ nm + off, data = transform(o, err_f = ifelse(is.na(err_f), 0, err_f)), max), digits = 2)
