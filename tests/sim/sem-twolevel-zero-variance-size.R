# Size of the test that an outcome's level-2 variance is 0 (planning/specs/SPEC-level2-zero-variance-2026-12-24.md,
# section 6.1): anova() of a two-level fit with `Y ~~ lower(0)*Y` against one with `Y ~~ 0*Y`, whose p-value uses the
# 50:50 mixture of chi-square(0) and chi-square(1). Both fits are made; nothing is truncated.
# Model: two-level (1-1-1, observed) X -> M -> Y, clusters of size 10, true level-2 variance of Y equal to 0.
#
# One driver, two uses:
#   local gate   Rscript tests/sim/sem-twolevel-zero-variance-size.R   (CELLS="30 80", REPS=1000)
#   Hopper       one shard per task: CELLS=80 REP_START=1 REPS=500 OUT=shard.csv, then SUMMARIZE=<directory of shards>
#                (planning/studies/zero-variance-size/)
# Rules (nonzero exit when any fails):
#   size:     over all data sets, the rejection rate at alpha = 0.05 is at most alpha + 3 MC standard errors
#   lower:    with 2,000 clusters the rate is also at least 0.035 (the test is conservative with fewer clusters: maximum
#             likelihood underestimates the variance, by an amount that fades like 1 / sqrt(clusters))
#   oracle:   p equals half the chi-square(1) tail for a positive statistic and 1 at 0, and `p_valid` is TRUE
#   failures: at most 1% of the data sets give no valid test; they stay in the denominator
#   complete: every cell has the replications asked for, each once
# MUTANT=halved_free halves the p-value of the raw free-variance statistic, negative estimates included: the size rule
# must fail at 80 clusters.
# Seeds: 1e5 * clusters + replication. Results: tests/sim/results/sem-twolevel-zero-variance-size-<date>.csv

# INSTALLED=<library>: use the medfit installed there, and nothing else
installed <- Sys.getenv("INSTALLED")
suppressMessages(if (nzchar(installed)) library(medfit, lib.loc = installed) else pkgload::load_all(quiet = TRUE))
run_id <- Sys.getenv("RUN_ID", "local")

cells <- as.integer(strsplit(trimws(Sys.getenv("CELLS", "30 80")), "\\s+")[[1]])
reps <- as.integer(Sys.getenv("REPS", "1000"))
rep_start <- as.integer(Sys.getenv("REP_START", "1"))
cores <- as.integer(Sys.getenv("CORES", max(1L, parallel::detectCores() - 1L)))
mutant <- Sys.getenv("MUTANT", "")
out <- Sys.getenv("OUT", "")
shards <- Sys.getenv("SUMMARIZE", "")
stopifnot(mutant %in% c("", "halved_free"), rep_start + reps - 1L < 1e5, rep_start == 1L || nzchar(out))
alpha <- 0.05
n_j <- 10L

model <- function(extra) {
  paste0("level: 1\nM ~ a*X\nY ~ b*M + cp*X\nlevel: 2\nM ~ ab*X\nY ~ bb*M + cb*X\n", extra)
}
simulate <- function(n_cl) {
  g <- rep(seq_len(n_cl), each = n_j)
  n <- n_cl * n_j
  xb <- stats::rnorm(n_cl, 0, 0.7)[g]
  x <- xb + stats::rnorm(n)
  m <- 0.4 * x + 0.3 * xb + stats::rnorm(n_cl, 0, 0.6)[g] + stats::rnorm(n)
  data.frame(X = x, M = m, Y = 0.3 * m + 0.2 * x + stats::rnorm(n), g = g)
}
fit <- function(extra, d) fit_sem(model(extra), d, cluster = "g", fixed_x = FALSE, meanstructure = TRUE)
# the discrepancy of a fit, or of the inadmissible fit its error carries (the raw free optimum)
raw_f <- function(extra, d) {
  r <- tryCatch(fit(extra, d), error = identity)
  if (inherits(r, "medfit_error_twolevel_inadmissible")) r$fit$f else if (inherits(r, "error")) stop(r) else r@f
}
one <- function(n_cl, rep) {
  set.seed(1e5 * n_cl + rep, kind = "Mersenne-Twister", normal.kind = "Inversion", sample.kind = "Rejection")
  d <- simulate(n_cl)
  row <- data.frame(run = run_id, mode = mutant, J = n_cl, rep = rep, stat = NA_real_, p = NA_real_, valid = NA,
                    err = "")
  tryCatch(suppressWarnings({
    if (mutant == "halved_free") {
      row$stat <- nrow(d) * (raw_f("Y ~~ 0*Y", d) - raw_f("", d))
      row$p <- 0.5 * stats::pchisq(row$stat, 1, lower.tail = FALSE)
      row$valid <- TRUE
    } else {
      tab <- anova(fit("Y ~~ lower(0)*Y", d), fit("Y ~~ 0*Y", d))
      row$stat <- tab[["Chisq diff"]][2L]
      row$p <- tab[["Pr(>Chisq)"]][2L]
      row$valid <- unname(attr(tab, "p_valid")[2L])
    }
    row
  }), error = function(e) {
    row$err <- substr(gsub("[\r\n,\"]+", " ", paste(class(e)[1L], conditionMessage(e))), 1L, 160L)
    row
  })
}

t0 <- Sys.time()
if (nzchar(shards)) {
  runs <- do.call(rbind, lapply(sort(list.files(shards, "[.]csv$", full.names = TRUE)), utils::read.csv))
  runs$err[is.na(runs$err)] <- ""
  runs$mode[is.na(runs$mode)] <- ""
  # shards of one commit, all in the mode asked for
  stopifnot(length(unique(runs$run)) == 1L, runs$mode == mutant, setequal(runs$J, cells))
  cat("run:", runs$run[1L], "\n")
} else {
  grid <- expand.grid(rep = seq(rep_start, length.out = reps), J = cells)
  runs <- parallel::mclapply(seq_len(nrow(grid)), function(i) one(grid$J[i], grid$rep[i]), mc.cores = cores)
  stopifnot(all(vapply(runs, is.data.frame, TRUE)))
  runs <- do.call(rbind, runs)
}
minutes <- as.numeric(difftime(Sys.time(), t0, units = "mins"))
if (nzchar(out)) {
  # one shard: rows only, written whole or not at all; the rules are judged on all shards together
  utils::write.csv(runs, paste0(out, ".tmp"), row.names = FALSE)
  stopifnot(file.rename(paste0(out, ".tmp"), out))
  cat(sprintf("%d rows in %.1f minutes\n", nrow(runs), minutes))
  quit(status = 0)
}

summ <- do.call(rbind, lapply(cells, function(j) {
  g <- runs[runs$J == j, ]
  ok <- g$err == "" & !is.na(g$p) & g$valid %in% TRUE
  want <- ifelse(g$stat[ok] > 0, 0.5, 1) * stats::pchisq(pmax(g$stat[ok], 0), 1, lower.tail = FALSE)
  se <- sqrt(alpha * (1 - alpha) / reps)
  data.frame(J = j, n_j = n_j, reps = nrow(g), fails = sum(!ok), reject = sum(g$p[ok] < alpha) / nrow(g), mc_se = se,
             limit = alpha + 3 * se, zero_share = mean(g$stat[ok] <= 0), mean_stat = mean(g$stat[ok]),
             oracle_gap = max(abs(g$p[ok] - want), 0), complete = setequal(g$rep, seq_len(reps)) && nrow(g) == reps)
}))
summ$pass <- summ$reject <= summ$limit & summ$fails / summ$reps <= 0.01 & (summ$J != 2000L | summ$reject >= 0.035) &
  (nzchar(mutant) | summ$oracle_gap < 1e-12) & summ$complete
checks <- c(
  size = all(summ$reject <= summ$limit),
  lower = all(summ$reject[summ$J == 2000L] >= 0.035),
  oracle = nzchar(mutant) || all(summ$oracle_gap < 1e-12),
  failures = all(summ$fails / summ$reps <= 0.01),
  complete = all(summ$complete)
)
summ$mutant <- mutant
tag <- paste0(if (nzchar(mutant)) paste0(mutant, "-") else "", if (nzchar(shards)) "hopper-" else "")
dir.create("tests/sim/results", showWarnings = FALSE)
result <- file.path("tests/sim/results", sprintf("sem-twolevel-zero-variance-size-%s%s.csv", tag, Sys.Date()))
utils::write.csv(summ, result, row.names = FALSE)
print(summ, digits = 3, row.names = FALSE)
if (any(runs$err != "")) print(utils::head(sort(table(substr(runs$err, 1L, 60L)), decreasing = TRUE), 10L))
cat(sprintf("\n%.1f minutes on %d cores\n\n", minutes, cores))
for (nm in names(checks)) cat(sprintf("%-9s %s\n", nm, if (checks[[nm]]) "PASS" else "FAIL"))
cat(if (all(checks)) "\nRULE MET\n" else "\nRULE NOT MET\n")
if (!all(checks)) quit(status = 1)
