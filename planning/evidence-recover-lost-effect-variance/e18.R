source("proto.R"); source("gate.R"); quiet <- suppressWarnings
cat("2. parallel mediators, M2 = M1 + d * Z: NIE SE today / right, warning, gate\n"); set.seed(18); n <- 300
for (d0 in 10^-(4:9)) { X <- rbinom(n, 1, .5); M1 <- X + rnorm(n); Z <- rnorm(n); M2 <- M1 + d0 * Z; Y <- X + M1 + rnorm(n); d <- data.frame(X, M1, M2, Z, Y)
  my <- glm(Y ~ X + M1 + M2, data = d); if (anyNA(coef(my))) { cat(d0, "column dropped\n"); next }; ma <- list(glm(M1 ~ X, data = d), glm(M2 ~ X, data = d))
  x <- quiet(extract_mediation(ma[[1]], mediator_models = ma[2], model_y = my, treatment = "X", mediator = c("M1", "M2"), structure = "parallel")); w <- 0
  se <- withCallingHandlers(.effect_se(x, "nie"), warning = function(c) { w <<- w + 1; invokeRestart("muffleWarning") })
  a <- x@a_paths; b <- x@b_paths; Fy <- fac1(my); F1 <- fac1(ma[[1]]); F2 <- fac1(ma[[2]]); right <- sqrt(sum(crossprod(Fy[c("M1", "M2"), ], a)^2) + b[1]^2 * sum(F1["X", ]^2) + b[2]^2 * sum(F2["X", ]^2))
  g <- a; vy <- sum(crossprod(Fy[c("M1", "M2"), ], g)^2); vt <- drop(g %*% vcov(my)[c("M1", "M2"), c("M1", "M2")] %*% g); o <- glm(Y ~ X + M1 + Z, data = d); vo <- drop(c(sum(a) * 0 + a[1] + a[2], 0) %*% c(1, 0))
  # oracle: reparametrize M2 -> Z: b1 + b2 = coef of M1, b2 = coef of Z / d0
  go <- c(a[1], (a[2] - a[1]) / d0); vO <- drop(go %*% vcov(o)[c("M1", "Z"), c("M1", "Z")] %*% go)
  cat(d0, " whole NIE", se / right, " b part: today/oracle", sqrt(max(vt, 0) / vO), " factor/oracle", sqrt(vy / vO), " warnings", w, " gate", sum(gate1(my)), "\n") }
cat("5. draw error of the worst direction, by lambda and by lambda_min / lambda_max, 40 extra coefficients\n"); o <- NULL
for (i in 1:400) { n <- 400; p <- c(0, 40)[i %% 2 + 1]; rho <- c(0, .95)[(i %/% 2) %% 2 + 1]; if (i > 240) rho <- .999; u <- rnorm(n); W <- if (p) sqrt(1 - rho) * matrix(rnorm(n * p), n) + sqrt(rho) * u else matrix(0, n, 0); v <- 10^runif(1, 1, 5) + sample(0:4, n, TRUE); y <- rnorm(n); m <- if (p) quiet(glm(y ~ W + v + I(v^2))) else quiet(glm(y ~ v + I(v^2))); if (anyNA(coef(m))) next
  F <- fac1(m); s <- sqrt(rowSums(F^2)); sv <- svd(F / s); S <- vcov(m); q <- sqrt(diag(S)); e <- eigen(S / outer(q, q), symmetric = TRUE); L <- q * e$vectors %*% diag(sqrt(pmax(e$values, 0))); g <- sv$u[, which.min(sv$d)] / s
  o <- rbind(o, data.frame(p, lam = min(sv$d)^2, cond = (min(sv$d) / max(sv$d))^2, err = abs(sqrt(sum(crossprod(L, g)^2) / sum(crossprod(F, g)^2)) - 1))) }
for (k in c("lam", "cond")) { o$b <- cut(log10(o[[k]]), c(-40, -16, -15, -14, -13, -12, 0)); cat("by", k, "\n"); print(aggregate(err ~ b + p, o, function(z) c(n = length(z), max = max(z))), digits = 2) }
z <- readRDS("e1.rds"); tr <- z$ratio * (1 + z$err_v)^2 / (1 + z$err_f)^2; un <- !is.na(z$ratio) & z$ratio > 0 & z$ratio <= 1e14
cat("1. unflagged effects in e1:", sum(un), "with true ratio above 1e14:", sum(un & tr > 1e14), "worst SE error among unflagged", max(abs(z$err_v[un])), "\n")
