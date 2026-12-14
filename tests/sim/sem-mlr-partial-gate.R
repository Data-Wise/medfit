# Native partial-fixed_x scaled-statistic gate, D1 (planning/specs/GRILL-open-items-after-623-2026-12-08.md, rows D1 and
# D2): `fit_sem(estimator = "MLR" | "MLM" | "MLMV" | "MLMVS", fixed_x = <a proper subset of the exogenous variables>)`.
# The covariances between a fixed and a free exogenous variable are estimated nuisance quantities, one extra parameter
# (Jacobian column) each in the traces (R/sem-fixedx-nuisance.R). Oracles: lavaan on the recast model (each free
# exogenous variable z regressed on the fixed ones, `fixed.x = TRUE`), an independent hand derivation that shares
# no code with the engine (tests/testthat/helper-nuisance-oracle.R), and lavaan's own model where the covariances
# are fixed at 0.
# Rows (cell, check, value, limit, pass); the cell is <estimator>:<configuration> unless noted:
#   oracle cells  six configurations (two, one, another pair, all but one exogenous variable fixed; no mean structure; a
#                 linear equality constraint) x four estimators, the maximum over 5 seeds: coef and se (the parameters
#                 that mean the same in both models), factor (scaling factor), scaled (scaled statistic, relative to
#                 max(1, lavaan's)), and shift (MLMV) or df_scaled (MLMVS), all 1e-5; MLR also with the expected
#                 information
#   hand          the hand derivation (finite-difference Jacobians, explicit duplication matrix, casewise Gamma, the
#                 augmented trace) against the engine on four configurations: hand_mlr (central differences, 1e-4) and
#                 hand (MLM, MLMV, MLMVS, 1e-6)
#   zerocov       partial subsets whose covariances are fixed at 0 (a statement on the free variable): the engine equals
#                 lavaan's plain model (no recast), factor, 1e-5
#   meta          invariance (max relative change, limit 1e-6) of the factor and the scaled statistic when the rows are
#                 permuted, the columns and statements reordered, and the variables rescaled (a fixed one by 10, a free
#                 one by 0.1)
#   size, power   a reliability cell: rejection rate at alpha = 0.05 of the four scaled tests with a partial
#                 subset under a true model with heavy-tailed (lognormal scale mixture), heteroskedastic errors
#                 (n = 2000), two-sided: the distance outside [0.03, 0.08] (MLM, MLMV, MLMVS) or [0.03, 0.10] (MLR: the
#                 Yuan-Bentler test is liberal under heavy tails, 0.088 here with every exogenous variable fixed as
#                 well, the case the engine always handled), limit 0; size_ref (MLR, MLM): the partial-subset rate
#                 is within 0.03 of the same test with `fixed_x = TRUE` on the same data, i.e. the nuisance trace
#                 adds no miscalibration; the plain ML test must reject at least 0.10 more (MLR: 0.05; separation);
#                 and under an omitted path the scaled test must reject at least 0.5 (power)
#   faults        misuse and shapes outside the nuisance-saturated recursive case, count not handled right (limit 0):
#                 latent and nonrecursive partial subsets (MLM, MLMV, MLMVS refuse with their classed error, MLR reports
#                 NA with `medfit_warning_mlr_fixed_x`), a failed stationarity certificate, a degenerate MLR numerator;
#                 and the neutrality count (fixed_x TRUE, FALSE, the full vector have no nuisance setup; the ML
#                 estimates do not depend on the estimator), limit 0
# MUTANT= names alter production functions in memory only and must fail: nuisance_off (no nuisance pair found, the
# defective trace of the engine before the fix), nuisance_zero (the nuisance parameters at 0), nuisance_pos (the
# symmetric position of the entry not set), mlr_plain (the MLR record without the augmentation), no_cert (the
# stationarity certificate removed), no_projection (the constraint projection omitted from the augmented
# covariance; needs the real `==` row of the tied configuration), no_structure (the recursive observed-variable
# condition removed), no_mean_refusal (a fixed or tied mean of a free exogenous variable beside a fixed one is not
# refused), no_mlr_guard (the degenerate-numerator guard of MLR removed), wrong_df (df of the scaling
# counted without the nuisance moments).
# Run from the package root:  Rscript tests/sim/sem-mlr-partial-gate.R   (REPS=1000 by default; the committed rows
# need 1000: a run with fewer writes tests/sim/results/smoke/ instead of the baseline file. The Monte Carlo rows also
# carry attempted, completed, rejected and ref_rejected, from which run-gates.R recomputes the rates and every value)
suppressMessages(pkgload::load_all(quiet = TRUE))
helpers <- new.env(parent = globalenv())
sys.source("tests/testthat/helper-sem.R", envir = helpers)
sys.source("tests/testthat/helper-nuisance-oracle.R", envir = helpers)
sys.source("tests/testthat/helper-nuisance-matrix.R", envir = helpers)
sys.source("tests/testthat/helper-partial-refusal.R", envir = helpers)
for (nm in ls(helpers, pattern = "^(nz|pfx)")) assign(nm, get(nm, helpers))
ns <- asNamespace("medfit")
# every fit states fixed_x and meanstructure (the 0.15 defaults), so a default change cannot move this gate
fit_pinned <- function(model, data, fixed_x = TRUE, ...) {
  fit_sem(model, data, fixed_x = fixed_x, meanstructure = TRUE, ...)
}
mutant <- Sys.getenv("MUTANT", "")
swap <- function(name, pattern, replacement) {
  fn <- helpers$sem_mutate(get(name, ns), pattern, replacement)
  if (bindingIsLocked(name, ns)) unlockBinding(name, ns)
  assign(name, fn, envir = ns)
}
if (mutant == "nuisance_off") {
  swap(".sem_nuisance_pairs", "if (!any(hit)) {", "if (TRUE) {")
} else if (mutant == "nuisance_zero") {
  swap(".sem_nuisance_setup", "pairs$value, ", "0 * pairs$value, ")
} else if (mutant == "nuisance_pos") {
  swap(".sem_nuisance_ram", "out$pos_s2 <- c(ram$pos_s2, (row - 1L) * nv + col)",
       "out$pos_s2 <- c(ram$pos_s2, (col - 1L) * nv + row)")
} else if (mutant == "mlr_plain") {
  swap(".sem_mlr_record", "aug <- .sem_nuisance_prepare(fit, smp, \"MLR\")", "aug <- NULL")
} else if (mutant == "no_cert") {
  swap(".sem_nuisance_refusal", "aug$grad_nu > .sem_nuisance_grad_tol", "FALSE")
} else if (mutant == "no_structure") {
  swap(".sem_nuisance_refusal", "if (!.sem_ram_recursive_observed(fit@internals$ram)) {", "if (FALSE) {")
} else if (mutant == "no_mlr_guard") {
  swap(".sem_mlr_record", "reason <- .sem_mlfamily_degenerate(h1 - h0, NULL, h1, df)", "reason <- NULL")
} else if (mutant == "no_projection") {
  swap(".sem_nuisance_vcov", "aug$cons, ", "NULL, ")
} else if (mutant == "no_mean_refusal") {
  swap(".sem_nuisance_restricted_mean", "rows$lhs[rows$free == 0L | tied]", "character()")
} else if (mutant == "wrong_df") {
  swap(".sem_mlm_record", "mlm$scaling_factor <- trace_ug/df", "mlm$scaling_factor <- trace_ug/(df + 1)")
} else if (nzchar(mutant)) {
  stop("unknown MUTANT: ", mutant)
}

reps <- as.integer(Sys.getenv("REPS", "1000"))
limits <- c(coef = 1e-5, se = 1e-5, factor = 1e-5, scaled = 1e-5, shift = 1e-5, df_scaled = 1e-5, hand_mlr = 1e-4,
            hand = 1e-6, invariance = 1e-6, size = 0, size_ref = 0, separation = 0, power = 0, refused = 0,
            ml_neutral = 0)
records <- new.env(parent = emptyenv())
records$rows <- list()
# `counts` (the Monte Carlo rows only): attempted and completed replications and the rejection counts of the row's test
# and of the reference test it is compared with (plain ML for separation, the same test with fixed_x = TRUE for
# size_ref), so run-gates.R recomputes the rates, the replication minimum and the value from the file.
add <- function(cell, check, value, counts = c(attempted = NA, completed = NA, rejected = NA, ref_rejected = NA)) {
  records$rows[[length(records$rows) + 1L]] <- data.frame(
    cell = cell, check = check, value = value, limit = limits[[check]],
    pass = is.finite(value) && value >= 0 && value <= limits[[check]], attempted = counts[["attempted"]],
    completed = counts[["completed"]], rejected = counts[["rejected"]], ref_rejected = counts[["ref_rejected"]],
    stringsAsFactors = FALSE
  )
}
estimators <- c("MLR", "MLM", "MLMV", "MLMVS")

# ---- oracle cells: the acceptance matrix, five seeds ----
seeds <- 1:5
for (est in estimators) {
  for (cn in names(nzm_configs)) {
    gaps <- lapply(seeds, function(s) {
      tryCatch(nzm_gaps(nzm_configs[[cn]], nz_data(s), est), error = function(e) NULL)
    })
    ok <- !vapply(gaps, is.null, TRUE)
    worst <- function(k) if (all(ok)) max(vapply(gaps[ok], function(g) g[[k]], 0)) else NA_real_
    cell <- paste0(tolower(est), ":", cn)
    for (ch in c("coef", "se", "factor", "scaled", if (est == "MLMV") "shift", if (est == "MLMVS") "df_scaled")) {
      add(cell, ch, worst(ch))
    }
  }
}
gaps <- lapply(seeds, function(s) {
  tryCatch(nzm_gaps(nzm_configs$two_fixed, nz_data(s), "MLR", "expected"), error = function(e) NULL)
})
for (ch in c("coef", "se", "factor", "scaled")) {
  add("mlr:two_fixed_expected", ch,
      if (any(vapply(gaps, is.null, TRUE))) NA_real_ else max(vapply(gaps, function(g) g[[ch]], 0)))
}

# ---- hand derivation ----
eq <- list(m = c("x", "cv", "w"), y = c("m", "x", "c2"))
d_hand <- nz_data(3)
for (cn in c("two_fixed", "one_fixed", "other_two", "no_mean")) {
  cfg <- nzm_configs[[cn]]
  md <- nz_model(eq, free = cfg$free, fixed = cfg$fixed, data = d_hand, mean = cfg$mean)
  h <- nz_hand(md, nz_ols(md))
  one <- function(est) {
    tryCatch(generics::glance(fit_sem(cfg$syntax, d_hand, estimator = est, fixed_x = cfg$fixed,
                                      meanstructure = cfg$mean)), error = function(e) NULL)
  }
  cell <- paste0("hand:", cn)
  g <- lapply(stats::setNames(estimators, estimators), one)
  rel <- function(a, b) if (is.null(a)) NA_real_ else abs(a - b) / abs(b)
  add(cell, "hand_mlr", rel(g$MLR$scaling_factor, h$mlr))
  add(cell, "hand", rel(g$MLM$scaling_factor, h$mlm))
  add(paste0(cell, ":mlmv"), "hand", if (is.null(g$MLMV)) {
    NA_real_
  } else {
    max(rel(g$MLMV$scaling_factor, h$mlmv_scale), abs(g$MLMV$shift_parameter - h$mlmv_shift))
  })
  add(paste0(cell, ":mlmvs"), "hand", if (is.null(g$MLMVS)) {
    NA_real_
  } else {
    max(rel(g$MLMVS$scaling_factor, h$mlmvs_factor), rel(g$MLMVS$df_scaled, h$mlmvs_df))
  })
}

# ---- zero covariance: a statement on the free variable leaves its covariance with the fixed ones at 0 ----
set.seed(1)
n0 <- 200
dz <- data.frame(x = stats::rexp(n0) - 1, w = stats::rnorm(n0), z = stats::rnorm(n0))
dz$m <- 0.5 * dz$x + 0.3 * dz$w + stats::rexp(n0) - 1
dz$y <- 0.4 * dz$m + stats::rexp(n0) - 1
zero_models <- c(stmt = "m ~ x + w + z\ny ~ m\nx ~~ z", fixedvar = "m ~ x + w\ny ~ m\nx ~~ 1*x")
for (zn in names(zero_models)) {
  for (est in estimators) {
    fit <- tryCatch(
      suppressWarnings(suppressMessages(fit_pinned(zero_models[[zn]], dz, estimator = est, fixed_x = "w"))),
      error = function(e) NULL
    )
    ref <- tryCatch(suppressWarnings(lavaan::sem(zero_models[[zn]], dz, estimator = est, fixed.x = TRUE,
                                                 meanstructure = TRUE)), error = function(e) NULL)
    gap <- if (is.null(fit) || is.null(ref)) {
      NA_real_
    } else {
      abs(generics::glance(fit)$scaling_factor - lavaan::fitMeasures(ref, "chisq.scaling.factor")[[1L]])
    }
    add(paste0("zerocov:", zn, ":", tolower(est)), "factor", gap)
  }
}

# ---- metamorphic invariance ----
dm <- nz_data(2)
mod <- nzm_syntax
reordered <- paste(rev(strsplit(mod, "\n", fixed = TRUE)[[1L]]), collapse = "\n")
ds <- dm
ds$x <- ds$x * 10
ds$cv <- ds$cv * 0.1
fixed_set <- c("x", "w")
set.seed(1)
variants <- list(
  rows = function(est) fit_pinned(mod, dm[sample(nrow(dm)), ], estimator = est, fixed_x = fixed_set),
  columns = function(est) fit_pinned(reordered, dm[, rev(names(dm))], estimator = est, fixed_x = rev(fixed_set)),
  rescale = function(est) fit_pinned(mod, ds, estimator = est, fixed_x = fixed_set)
)
stats_of <- function(make) {
  tryCatch({
    g <- generics::glance(make())
    c(factor = g$scaling_factor, scaled = g$chisq_scaled)
  }, error = function(e) c(factor = NA_real_, scaled = NA_real_))
}
for (est in estimators) {
  base <- stats_of(function() fit_pinned(mod, dm, estimator = est, fixed_x = fixed_set))
  for (v in names(variants)) {
    other <- stats_of(function() variants[[v]](est))
    add(paste0("meta:", tolower(est), ":", v), "invariance", max(abs(other - base) / pmax(1, abs(base))))
  }
}

# ---- reliability cell: size, separation and power of the scaled tests with a partial subset ----
# errors: a normal times exp(0.8 z) over 1.4 (a lognormal scale mixture, variance 1.84, excess kurtosis about 36); the
# outcome error also has sd proportional to sqrt(1 + m^2); exogenous variables t(5). The fixed variables are x and w.
gen <- function(n, seed, omitted = 0) {
  set.seed(seed)
  e <- function() stats::rnorm(n) * exp(0.8 * stats::rnorm(n)) / 1.4
  x <- stats::rt(n, 5)
  w <- 0.3 * x + stats::rt(n, 5)
  cv <- 0.4 * x + e()
  c2 <- 0.3 * cv + e()
  m <- 0.5 * x + 0.3 * cv + 0.2 * w + e()
  y <- 0.4 * m + 0.2 * x + 0.3 * c2 + omitted * cv + e() * sqrt(1 + m^2) / 1.5
  data.frame(x = x, w = w, cv = cv, c2 = c2, m = m, y = y)
}
mc <- function(omitted) {
  p <- parallel::mclapply(seq_len(reps), function(s) {
    dat <- gen(2000L, s, omitted)
    out <- rep(NA_real_, 7L)
    one <- function(est, fx) {
      g <- tryCatch(suppressWarnings(generics::glance(fit_pinned(nzm_syntax, dat, estimator = est, fixed_x = fx))),
                    error = function(e) NULL)
      if (is.null(g)) c(NA_real_, NA_real_) else c(g$p_value_scaled, g$p_value)
    }
    for (i in seq_along(estimators)) {
      r <- one(estimators[[i]], fixed_set)
      out[i] <- r[1L]
      if (i == 2L) out[5L] <- r[2L]
    }
    out[6L] <- one("MLR", TRUE)[1L]
    out[7L] <- one("MLM", TRUE)[1L]
    out
  }, mc.cores = max(1L, min(12L, parallel::detectCores() - 1L), na.rm = TRUE))
  p <- do.call(rbind, p)
  p <- p[stats::complete.cases(p), , drop = FALSE]
  list(attempted = reps, n = nrow(p), rej = colMeans(p < 0.05), count = colSums(p < 0.05))
}
null_run <- mc(0)
alt_run <- mc(0.15)
# the production replication count and the completion rate a committed baseline needs; run-gates.R enforces both on the
# file's counts (a shorter run is a smoke run: it is written to tests/sim/results/smoke/ and never read as the baseline)
production_reps <- 1000L
enough <- null_run$n >= 0.98 * reps && alt_run$n >= 0.98 * reps
upper <- c(MLR = 0.10, MLM = 0.08, MLMV = 0.08, MLMVS = 0.08)
sep <- c(MLR = 0.05, MLM = 0.10, MLMV = 0.10, MLMVS = 0.10)
cnt <- function(run, i, ref = NA) {
  c(attempted = run$attempted, completed = run$n, rejected = run$count[[i]],
    ref_rejected = if (is.na(ref)) NA_real_ else run$count[[ref]])
}
for (i in seq_along(estimators)) {
  est <- estimators[[i]]
  r <- null_run$rej[[i]]
  cell <- paste0("size:heavy-tail:", tolower(est))
  add(cell, "size", if (enough) max(0, 0.03 - r, r - upper[[est]]) else NA_real_, cnt(null_run, i))
  add(cell, "separation", if (enough) max(0, sep[[est]] - (null_run$rej[[5L]] - r)) else NA_real_,
      cnt(null_run, i, 5L))
  add(paste0("power:omitted-path:", tolower(est)), "power", if (enough) max(0, 0.5 - alt_run$rej[[i]]) else NA_real_,
      cnt(alt_run, i))
}
for (i in 1:2) {
  add(paste0("size:heavy-tail:", tolower(estimators[[i]])), "size_ref",
      if (enough) max(0, abs(null_run$rej[[i]] - null_run$rej[[5L + i]]) - 0.03) else NA_real_,
      cnt(null_run, i, 5L + i))
}

# ---- fault injection: shapes outside the nuisance-saturated recursive case; neutrality ----
pd <- pfx_data()
pnr <- pfx_nonrec_data()
pmd <- pfx_mean_data()
caught_cls <- function(expr, cls) inherits(tryCatch(expr, error = function(e) e), cls)
caught_warn <- function(expr, cls) {
  got <- FALSE
  withCallingHandlers(tryCatch(expr, error = function(e) NULL), warning = function(w) {
    if (inherits(w, cls)) got <<- TRUE
    rlang::cnd_muffle(w)
  })
  got
}
refused_ok <- c(
  unlist(lapply(c("MLM", "MLMV", "MLMVS"), function(est) {
    cls <- paste0("medfit_error_", tolower(est), "_fixed_x")
    c(caught_cls(fit_pinned(pfx_latent, pd, estimator = est, fixed_x = "x"), cls),
      caught_cls(fit_pinned(pfx_nonrec, pnr, estimator = est, fixed_x = "x"), cls))
  })),
  caught_warn(fit_pinned(pfx_latent, pd, estimator = "MLR", fixed_x = "x"), "medfit_warning_mlr_fixed_x"),
  caught_warn(fit_pinned(pfx_nonrec, pnr, estimator = "MLR", fixed_x = "x"), "medfit_warning_mlr_fixed_x"),
  # a fixed or tied mean of a free exogenous variable beside a fixed one (C1: lavaan's recast restricts the conditional
  # mean, the engine's the marginal one)
  unlist(lapply(c(pfx_mean_fixed, pfx_mean_tied), function(mod) {
    c(unlist(lapply(c("MLM", "MLMV", "MLMVS"), function(est) {
      cls <- paste0("medfit_error_", tolower(est), "_fixed_x")
      caught_cls(fit_pinned(mod, pmd, estimator = est, fixed_x = "x"), cls)
    })), caught_warn(fit_pinned(mod, pmd, estimator = "MLR", fixed_x = "x"), "medfit_warning_mlr_fixed_x"))
  }))
)
# a failed stationarity certificate: a nuisance covariance moved off its sample value, as a constraint breaking the
# saturation would (no syntactic shape of the recursive observed-variable class does)
cert_ok <- tryCatch({
  ml_fit <- fit_pinned(nzm_syntax, dm, estimator = "ML", fixed_x = fixed_set)
  smp_fit <- medfit:::.sem_sample(ml_fit@data[, ml_fit@internals$ram$obs], ml_fit@internals$ram)
  bent <- medfit:::.sem_nuisance_setup(ml_fit, smp_fit)
  bent$theta[bent$q0 + 1L] <- bent$theta[bent$q0 + 1L] + 0.3
  g_bent <- medfit:::.sem_grad(bent$theta, bent$ram, smp_fit)
  nu <- bent$q0 + seq_len(nrow(bent$pairs))
  bent$grad_nu <- max(abs((g_bent * medfit:::.sem_step_floor(bent$ram, smp_fit))[nu]))
  !is.null(medfit:::.sem_nuisance_refusal(ml_fit, bent))
}, error = function(e) FALSE)
# a degenerate MLR numerator (the saturated trace mocked below the model trace) is NA with the classed warning
real_h1 <- get(".sem_mlr_trace_h1", ns)
if (bindingIsLocked(".sem_mlr_trace_h1", ns)) unlockBinding(".sem_mlr_trace_h1", ns)
assign(".sem_mlr_trace_h1", function(x, has_mean, fixed = integer()) 1e-3, envir = ns)
deg_ok <- caught_warn(fit_pinned(nzm_syntax, dm, estimator = "MLR", fixed_x = TRUE),
                      "medfit_warning_mlfamily_degenerate")
assign(".sem_mlr_trace_h1", real_h1, envir = ns)
add("faults:structure", "refused", sum(!c(refused_ok, cert_ok, deg_ok)))
no_nuisance <- vapply(estimators, function(est) {
  tryCatch(all(vapply(list(TRUE, FALSE, c("x", "w", "cv", "c2")), function(fx) {
    f <- fit_pinned(nzm_syntax, dm, estimator = est, fixed_x = fx)
    is.null(medfit:::.sem_nuisance_setup(f, medfit:::.sem_sample(f@data[, f@internals$ram$obs], f@internals$ram)))
  }, NA)), error = function(e) FALSE)
}, NA)
ml_sub <- fit_pinned(nzm_syntax, dm, estimator = "ML", fixed_x = fixed_set)
same_ml <- vapply(estimators, function(est) {
  tryCatch({
    f <- suppressWarnings(fit_pinned(nzm_syntax, dm, estimator = est, fixed_x = fixed_set))
    identical(f@theta, ml_sub@theta) && identical(f@f, ml_sub@f) && identical(f@df, ml_sub@df)
  }, error = function(e) FALSE)
}, NA)
add("faults:neutral", "ml_neutral", sum(!no_nuisance, !same_ml))

results <- do.call(rbind, records$rows)
rownames(results) <- NULL
dir.create("tests/sim/results", recursive = TRUE, showWarnings = FALSE)
out <- if (nzchar(mutant)) {
  tempfile("mlr-partial-mutant-", fileext = ".csv")
} else if (reps < production_reps) {
  # a smoke run (REPS below the production count): a separate, ignored directory, so it can never be read as the
  # committed baseline
  dir.create("tests/sim/results/smoke", recursive = TRUE, showWarnings = FALSE)
  file.path("tests/sim/results/smoke", paste0("sem-mlr-partial-gate-", Sys.Date(), ".csv"))
} else {
  file.path("tests/sim/results", paste0("sem-mlr-partial-gate-", Sys.Date(), ".csv"))
}
utils::write.csv(results, out, row.names = FALSE)
print(results)
cat(sprintf(paste0("size (heavy tails, null): MLR %.3f MLM %.3f MLMV %.3f MLMVS %.3f, plain ML %.3f, ",
                   "with every exogenous variable fixed: MLR %.3f MLM %.3f; power (omitted path): "),
            null_run$rej[[1L]], null_run$rej[[2L]], null_run$rej[[3L]], null_run$rej[[4L]], null_run$rej[[5L]],
            null_run$rej[[6L]], null_run$rej[[7L]]))
cat(sprintf("MLR %.3f MLM %.3f MLMV %.3f MLMVS %.3f; %d and %d replications\n", alt_run$rej[[1L]], alt_run$rej[[2L]],
            alt_run$rej[[3L]], alt_run$rej[[4L]], null_run$n, alt_run$n))
if (!all(results$pass %in% TRUE)) stop("native partial-fixed_x gate failed")
