# Two-sided Monte Carlo calibration of the scaled tests with a partial `fixed_x` subset (ledger D2, criterion 3).
# Local-only study, not a gate (the gate tests/sim/sem-mlr-partial-gate.R carries one heavy-tail size cell and one power
# cell): rejection rate at alpha = 0.05 of the MLR, MLM, MLMV and MLMVS scaled tests and of the plain ML test, with a
# Wilson 95 percent interval, under a TRUE model (size) and under an omitted path (power), for three error laws
# (lognormal scale mixture with excess kurtosis about 36, t(3) rescaled to unit variance, centered chi-square(1)
# rescaled to unit variance: skewed) at n = 500 and 2000. The fixed variables are x and w; cv and c2 are free; the
# outcome error also has sd proportional to sqrt(1 + m^2). A two-sided check: the interval must not lie wholly above or
# below the nominal 0.05 by more than the small-sample slack of a scaled test, and the power must be reported. Two
# reference columns run the same data with `fixed_x = TRUE` (no nuisance covariance: the case the engine always
# handled), MLR and MLM, so that a finite-sample bias of the scaled test itself (the Yuan-Bentler test is liberal under
# heavy tails) is told from an error of the partial-subset trace.
# Run from the package root:  REPS=1000 Rscript tests/sim/sem-mlr-partial-calibration.R
# Writes tests/sim/results/sem-mlr-partial-calibration-<date>.csv (the study record; not read by run-gates.R).
suppressMessages(pkgload::load_all(quiet = TRUE))
# every fit states fixed_x and meanstructure (the 0.15 defaults), so a default change cannot move this study
fit_pinned <- function(model, data, fixed_x = TRUE, ...) {
  fit_sem(model, data, fixed_x = fixed_x, meanstructure = TRUE, ...)
}
reps <- as.integer(Sys.getenv("REPS", "1000"))
syn <- "m ~ x + cv + w\ny ~ m + x + c2"
fixed <- c("x", "w")
estimators <- c("MLR", "MLM", "MLMV", "MLMVS")
gen <- function(n, seed, law, omitted) {
  set.seed(seed)
  e <- switch(law,
              mixture = function() stats::rnorm(n) * exp(0.8 * stats::rnorm(n)) / 1.4,
              t3 = function() stats::rt(n, 3) / sqrt(3),
              skewed = function() (stats::rchisq(n, 1) - 1) / sqrt(2))
  x <- stats::rt(n, 5)
  w <- 0.3 * x + stats::rt(n, 5)
  cv <- 0.4 * x + e()
  c2 <- 0.3 * cv + e()
  m <- 0.5 * x + 0.3 * cv + 0.2 * w + e()
  y <- 0.4 * m + 0.2 * x + 0.3 * c2 + omitted * cv + e() * sqrt(1 + m^2) / 1.5
  data.frame(x = x, w = w, cv = cv, c2 = c2, m = m, y = y)
}
wilson <- function(k, n) {
  z <- stats::qnorm(0.975)
  p <- k / n
  centre <- (p + z^2 / (2 * n)) / (1 + z^2 / n)
  half <- z * sqrt(p * (1 - p) / n + z^2 / (4 * n^2)) / (1 + z^2 / n)
  c(lower = centre - half, upper = centre + half)
}
cores <- max(1L, min(12L, parallel::detectCores() - 1L), na.rm = TRUE)
one_cell <- function(n, law, omitted) {
  p <- parallel::mclapply(seq_len(reps), function(s) {
    dat <- gen(n, s, law, omitted)
    out <- rep(NA_real_, 7L)
    for (i in seq_along(estimators)) {
      g <- tryCatch(
        suppressWarnings(generics::glance(fit_pinned(syn, dat, estimator = estimators[[i]], fixed_x = fixed))),
        error = function(e) NULL
      )
      if (!is.null(g)) {
        out[i] <- g$p_value_scaled
        if (i == 2L) out[5L] <- g$p_value
      }
    }
    for (i in 1:2) {
      g <- tryCatch(
        suppressWarnings(generics::glance(fit_pinned(syn, dat, estimator = estimators[[i]], fixed_x = TRUE))),
        error = function(e) NULL
      )
      if (!is.null(g)) out[5L + i] <- g$p_value_scaled
    }
    out
  }, mc.cores = cores)
  p <- do.call(rbind, p)
  p <- p[stats::complete.cases(p), , drop = FALSE]
  k <- colSums(p < 0.05)
  rows <- lapply(seq_len(7L), function(i) {
    ci <- wilson(k[[i]], nrow(p))
    data.frame(n = n, law = law, omitted = omitted, test = c(estimators, "ML", "MLR_fixed_all", "MLM_fixed_all")[[i]],
               reps = nrow(p),
               reject = k[[i]] / nrow(p), lower = ci[["lower"]], upper = ci[["upper"]])
  })
  do.call(rbind, rows)
}
res <- do.call(rbind, lapply(c(500L, 2000L), function(n) {
  do.call(rbind, lapply(c("mixture", "t3", "skewed"), function(law) {
    rbind(one_cell(n, law, 0), one_cell(n, law, 0.15))
  }))
}))
dir.create("tests/sim/results", recursive = TRUE, showWarnings = FALSE)
utils::write.csv(res, file.path("tests/sim/results", paste0("sem-mlr-partial-calibration-", Sys.Date(), ".csv")),
                 row.names = FALSE)
print(res, digits = 3)
