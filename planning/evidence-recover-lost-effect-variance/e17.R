source("proto.R"); source("gate.R"); quiet <- suppressWarnings; set.seed(17); G <- NULL
for (i in 1:160) { ser <- i %% 2; off <- c(0, 2000, 20000, 1e5)[i %% 4 + 1]; if (i > 80) off <- 10^runif(1, 0, 5.3); n <- sample(c(80, 300), 1); rho <- runif(1, 0, 3); c0 <- sample(0:4, n, TRUE); v <- off + c0; cc <- c0 - 2; X <- rbinom(n, 1, .5); u <- rnorm(n) * rho
  M1 <- .5 * X + cc + rnorm(n) + u; M2 <- .3 * X + .4 * M1 * ser + rnorm(n) + u; Y <- X + M1 + M2 + .3 * X * M1 + .2 * X * M2 + cc + rnorm(n); d <- data.frame(X, M1, M2, Y, v, cc)
  fit <- function(z) { t <- sprintf("%s + I(%s^2)", z, z); lapply(c(paste("M1 ~ X +", t), paste("M2 ~ X +", if (ser) "M1 +", t), paste("Y ~ X*M1 + X*M2 +", t)), function(f) quiet(glm(as.formula(f), data = d))) }
  a <- fit("v"); if (anyNA(unlist(lapply(a, coef)))) next
  ex <- function(m) quiet(extract_mediation(m[[1]], mediator_models = m[2], model_y = m[[3]], treatment = "X", mediator = c("M1", "M2"), structure = if (ser) "serial" else "parallel"))
  xa <- ex(a); xb <- ex(fit("cc")); r <- ratio(xa, "nde"); se <- se_v(xb, "nde"); G <- rbind(G, data.frame(flagged = r > 1e14 | r < 0, all = gateJ(a), meds = gateJ(a[1:2]), est = abs(xa@nde - xb@nde) / se, err = abs(se_fac(xa, facJ(a, c("m1_", "m2_", "y_")), "nde") / se - 1))) }
print(aggregate(cbind(all, meds, est, err) ~ flagged, G, function(z) c(n = length(z), max = max(z))), digits = 2); cat("above 0.01:", sum(G$all > .01), "\n")
set.seed(123); n <- 160; x <- rbinom(n, 1, .4); m <- sample(-5:5, n, TRUE); o <- sample(-2:2, n, TRUE); y <- rnorm(n); e <- rnorm(n); m2 <- m + o + 1e-9 * e
ms <- list(lm(m ~ x), lm(m2 ~ x + offset(o)), lm(y ~ x * (m + m2))); cat("roots.R near-identical, gate:", gateJ(ms), "\n")
