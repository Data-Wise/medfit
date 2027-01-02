# Rscript sim.R <task 1..24> <reps> <cores> <outdir> [lib]
a <- commandArgs(TRUE)
task <- as.integer(a[1]); reps <- as.integer(a[2]); cores <- as.integer(a[3]); out <- a[4]
if (length(a) > 4) .libPaths(c(a[5], .libPaths()))
suppressPackageStartupMessages(library(medfit))
grid <- expand.grid(rho = c(-.5, 0, .5, .8), n = c(50, 100, 400), design = c("base", "cov"), stringsAsFactors = FALSE)
g <- grid[task, ]
truth <- c(nie = .4 * .4 + .3 * .3, te = .2 + .4 * .4 + .3 * .3)
z <- qnorm(.975)
row1 <- function(x) {
  t <- summary(x)$effects
  if (is.null(t)) stop("no effects table")
  pick <- function(r) c(t[r, "estimate"], t[r, "std_error"], t[r, "conf_low"], t[r, "conf_high"])
  c(pick("NIE"), pick("Total"))
}
one <- function(i) {
  set.seed(1e6 * task + i)
  n <- g$n; X <- rbinom(n, 1, .5); e1 <- rnorm(n); e2 <- g$rho * e1 + sqrt(1 - g$rho^2) * rnorm(n)
  C1 <- rnorm(n); C2 <- .5 * C1 + sqrt(.75) * rnorm(n); k <- if (g$design == "cov") .5 else 0
  M1 <- .4 * X + k * C1 + e1; M2 <- .3 * X + k * C2 + e2
  d <- data.frame(X, M1, M2, C1, C2, Y = .2 * X + .4 * M1 + .3 * M2 + rnorm(n))
  cv <- g$design == "cov"
  fm <- if (cv) list(M1 ~ X + C1, M2 ~ X + C2) else list(M1 ~ X, M2 ~ X)
  fy <- if (cv) Y ~ X + M1 + M2 + C1 + C2 else Y ~ X + M1 + M2
  fit <- function(...) fit_mediation(formula_y = fy, formula_m = fm, data = d, treatment = "X", mediator = c("M1", "M2"), ...)
  safe <- function(e) tryCatch(suppressMessages(suppressWarnings(row1(e))), error = function(err) rep(NA_real_, 8))
  mod <- if (cv) "M1 ~ X + C1\nM2 ~ X + C2\nY ~ X + M1 + M2 + C1 + C2\nM1 ~~ M2" else "M1 ~ X\nM2 ~ X\nY ~ X + M1 + M2\nM1 ~~ M2"
  s <- summary(lm(Y ~ X, d))$coefficients["X", 1:2]
  c(safe(fit()), safe(fit(residual_cov = M1 ~~ 0 * M2)),
    safe(extract_mediation(fit_sem(mod, data = d), treatment = "X", mediator = c("M1", "M2"), outcome = "Y")),
    s[[1]], s[[2]])
}
t0 <- Sys.time()
r <- do.call(rbind, parallel::mclapply(seq_len(reps), one, mc.cores = cores))
res <- list()
sm <- function(m, eff, est, se, lo, hi) {
  ok <- is.finite(est) & is.finite(se) & is.finite(lo) & is.finite(hi); tr <- truth[[eff]]
  data.frame(design = g$design, n = g$n, rho = g$rho, method = m, effect = eff, reps = length(ok), failed = sum(!ok),
    coverage = mean(lo[ok] <= tr & tr <= hi[ok]), bias = mean(est[ok]) - tr, se_ratio = mean(se[ok]) / sd(est[ok]))
}
for (k in 0:2) for (j in 0:1) {
  b <- 8 * k + 4 * j
  res[[length(res) + 1]] <- sm(c("default", "zero", "fit_sem")[k + 1], c("nie", "te")[j + 1], r[, b + 1], r[, b + 2], r[, b + 3], r[, b + 4])
}
res[[length(res) + 1]] <- sm("lm_total", "te", r[, 25], r[, 26], r[, 25] - z * r[, 26], r[, 25] + z * r[, 26])
res <- do.call(rbind, res); res$seconds <- as.numeric(difftime(Sys.time(), t0, units = "secs")); res$medfit <- as.character(packageVersion("medfit"))
dir.create(out, FALSE, TRUE); write.csv(res, file.path(out, sprintf("cell-%02d.csv", task)), row.names = FALSE)
print(res, digits = 3)
