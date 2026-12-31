source("proto.R"); source("gate.R"); fit_error <- function(m) c(sum(gate1(m)), 0)
set.seed(3); wm <- 0; wg <- 0; cat("joint, new root: ")
for (ser in 0:1) for (off in c(0, 20000, 1e5)) for (r in 1:8) { n <- 200; c0 <- sample(0:4, n, TRUE); v <- off + c0; cc <- c0 - 2; X <- rbinom(n, 1, .5); u <- rnorm(n); M1 <- .5 * X + cc + rnorm(n) + u; M2 <- .3 * X + .4 * M1 * ser + rnorm(n) + u; Y <- X + M1 + M2 + .3 * X * M1 + .2 * X * M2 + cc + rnorm(n); d <- data.frame(X, M1, M2, Y, v, cc)
  fit <- function(z) { t <- sprintf("%s + I(%s^2)", z, z); lapply(c(paste("M1 ~ X +", t), paste("M2 ~ X +", if (ser) "M1 +", t), paste("Y ~ X*M1 + X*M2 +", t)), function(f) glm(as.formula(f), data = d)) }
  ex <- function(m) suppressWarnings(extract_mediation(m[[1]], mediator_models = m[2], model_y = m[[3]], treatment = "X", mediator = c("M1", "M2"), structure = if (ser) "serial" else "parallel"))
  a <- fit("v"); xa <- ex(a); xb <- ex(fit("cc")); F <- facJ(a, c("m1_", "m2_", "y_")); T <- c("nie", "nde", "te"); wm <- max(wm, abs(se_fac(xa, F, T) / se_v(xb, T) - 1)); V <- F %*% t(F); s <- sqrt(diag(V)); wg <- max(wg, abs(V - xa@vcov[rownames(F), rownames(F)]) / outer(s, s)) }
cat("SE", wm, " F F' against @vcov", wg, "\n")
n <- 400; set.seed(9); x <- rbinom(n, 1, .5); z <- sample(-7:7, n, TRUE); e <- rnorm(n); ey <- rnorm(n)
for (A in c(0, 1e3, 1e5, 1e6)) { u <- z + 1e5; m <- 2 + .5 * x + A * (z^2 - mean(z^2)) + e; d <- data.frame(x, m, u); cat("Codex point, A", A, "bound", sum(fit_error(glm(m ~ x + u + I(u^2), data = d))[1:2]), "\n") }
set.seed(314); n <- 256; x <- rbinom(n, 1, .5); z <- sample(-2:2, n, TRUE); w <- sample(-2:2, n, TRUE); m <- 1 + x + z + w + rnorm(n); for (i in c(20, 22, 24, 27)) { h <- 2^-i; u <- 1 + h * z; v <- z + h * w; a <- glm(m ~ x + u + v); if (a$rank == 4) cat("Codex chain, i", i, "bound", sum(fit_error(a)[1:2]), "\n") }
cat("binary: coefficient of X, linear predictor at the means, raw against centered\n"); set.seed(5); res <- NULL
for (i in 1:300) { n <- 400; off <- 10^runif(1, 2, 8); cc <- sample(-2:2, n, TRUE); v <- off + cc; X <- rbinom(n, 1, .5); M <- rbinom(n, 1, plogis(X + .3 * cc)); d <- data.frame(X, M, v, cc); lk <- sample(c("logit", "probit"), 1); pw <- sample(1:2, 1); f <- function(z) as.formula(paste("M ~ X +", paste(sprintf("I(%s^%d)", z, 1:pw), collapse = "+")))
  g <- function(fo) suppressWarnings(glm(fo, binomial(lk), d, control = glm.control(epsilon = sample(c(1e-8, 1e-14), 1)))); a <- g(f("v")); b <- g(f("cc")); if (anyNA(coef(a)) || !b$converged) next
  s <- function(m, z) { p <- ncol(model.matrix(m)); r <- backsolve(qr.R(m$qr)[1:p, 1:p], diag(p)); r[m$qr$pivot, ] <- r; q <- c(1, 0, sapply(1:pw, function(j) mean(z^j))); c(sum(q * coef(m)), sqrt(sum(crossprod(r, q)^2))) }
  A <- s(a, v); B <- s(b, cc); res <- rbind(res, data.frame(conv = a$converged, bound = sum(fit_error(a)[1:2]), est = abs(A[1] - B[1]) / B[2], se = abs(A[2] / B[2] - 1))) }
res$b <- cut(log10(res$bound), c(-20, -6, -4, -3, -2, -1, 20)); print(aggregate(cbind(est, se) ~ b + conv, res, function(z) c(n = length(z), max = max(z))), digits = 2)
