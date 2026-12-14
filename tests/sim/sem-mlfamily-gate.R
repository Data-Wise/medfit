# Native ML-family estimator gate, plan M5a (planning/PLAN-partial-rows-in-scope-parity-2026-12-07.md): the estimators
# `fit_sem(estimator = "MLF")`, `"MLM"`, `"MLMV"` and `"MLMVS"` (R/sem-mlr.R, R/sem-sandwich.R): the ML estimates with
# the first-order information standard errors (MLF), the robust.sem standard errors and the Satorra-Bentler scaled
# chi-square (MLM), the same standard errors with the scaled-and-shifted chi-square (MLMV), and the same standard
# errors with the mean-and-variance adjusted chi-square on Satterthwaite degrees of freedom df* (MLMVS, grill D8).
# Oracle: lavaan `estimator = "MLF"`, `"MLM"`, `"MLMV"`, `"MLMVS"`, complete data, skewed and heavy-tailed data so
# every scaling factor is far from 1 (the data and seed of tests/sim/sem-mlr-gate.R; the M0 probe and the MLMVS probe
# are in planning/studies/ml-family-probe/).
# Rows (cell, check, value, limit, pass); the cell is <estimator>:<model>:<fx|free>:
#   oracle cells  five models (over, chain, cov, equal = a labeled equality, latent) x fixed_x TRUE/FALSE x four
#                 estimators. MLF: est (max absolute gap of the estimates) and se (of the standard errors). MLM: est,
#                 se, factor (the scaling factor), scaled (the scaled chi-square, relative to max(1, lavaan's)) and p
#                 (its p-value). MLMV: the same five and shift (the shift parameter). MLMVS: the same five and
#                 df_scaled (the fractional scaled df, lavaan's df.scaled; the p-value is on it). All at 1e-5;
#                 lavaan stops its optimizer about 1e-6 from the optimum, which moves a statistic near 24 by about
#                 2e-5, hence the relative scale for the statistic
#   meta          invariance (max relative change, limit 1e-6) when the data rows are permuted, the columns and model
#                 statements are reordered, and the variables are rescaled (x by 10, m1 by 0.1): the factor, the
#                 shift (MLMV), the scaled df (MLMVS) and the scaled chi-square of MLM, MLMV and MLMVS, and the z
#                 statistics of the MLF standard errors
#   size          a reliability cell: rejection rate of the scaled tests (MLM, MLMV and MLMVS) at alpha = 0.05
#                 under a true model with heavy-tailed (a lognormal scale mixture of normals, excess kurtosis about
#                 36) and heteroskedastic errors (n = 2000, REPS = 1000, df = 2), limit 0.08 (the nominal rate plus the
#                 Monte Carlo band plus the small-sample slack of a scaled test); and the separation check: the
#                 plain ML test must reject at least 0.10 more often (it rejects about 0.23), so a scaling that
#                 does nothing fails both rows on its own
#   faults        injected misuse, per estimator, refused with the right classed error (an explicit `information`,
#                 `se_type = "sandwich"`, weights, fiml, cluster, a nonlinear equality, an inequality, an estimate on a
#                 bound; for MLM, MLMV and MLMVS also a partial `fixed_x` in a nonrecursive model and a product of an
#                 endogenous variable): the number not refused, limit 0; and the ML neutrality count (the ML
#                 estimates, f and df identical across the estimators, MLMV and MLMVS covariance identical to MLM's,
#                 the scaled columns only where they belong), limit 0
# MUTANT= names alter production functions in memory only and must fail the gate: gamma_normal (a normal-theory Gamma,
# factor exactly 1), gamma_nofx (fixed.x handled by dropping rows of the plain Gamma), sfac_df1 (MLM factor divided by
# df + 1), mlr_factor (the MLR factor in place of the Satorra-Bentler one), ab_swap (a and b swapped in a T + b),
# shift_sign (the sign of the shift b), shift_omitted (b dropped), p_df (the p-value on df * a), trace_sq
# (tr(U Gamma)^2 in place of tr((U Gamma)^2)), mlf_model_info (the model information in place of the outer
# product), no_fixed_refusal (the partial fixed_x refusal of a nonrecursive model removed, before and after the fit),
# no_scaling_mlm and no_scaling_mlmv (the scaled
# statistic left at the plain chi-square: the size cell rejects these on its own, besides the oracle cells). MLMVS:
# mlmvs_shift_form (the MLMV form a T + b in place of T / factor), mlmvs_sb_factor (df* = df, so the Satorra-Bentler
# factor and the integer df: the MLM statistic reported as MLMVS), mlmvs_round_df (df* rounded to an integer),
# mlmvs_p_df (the p-value on the integer df), mlmvs_trace_sq (tr(U Gamma)^2 in place of tr((U Gamma)^2)) and
# no_scaling_mlmvs (the statistic left at the plain chi-square, caught by the size cell too).
# Run from the package root:  Rscript tests/sim/sem-mlfamily-gate.R
# (REPS=1000 by default; the committed rows need 1000)
suppressMessages(pkgload::load_all(quiet = TRUE))
# every fit states fixed_x and meanstructure (the 0.15 defaults), so a default change cannot move this gate
fit_pinned <- function(model, data, fixed_x = TRUE, ...) {
  fit_sem(model, data, fixed_x = fixed_x, meanstructure = TRUE, ...)
}
helpers <- new.env(parent = globalenv())
sys.source("tests/testthat/helper-sem.R", envir = helpers)
ns <- asNamespace("medfit")
mutant <- Sys.getenv("MUTANT", "")
swap <- function(name, pattern, replacement) {
  fn <- helpers$sem_mutate(get(name, ns), pattern, replacement)
  if (bindingIsLocked(name, ns)) unlockBinding(name, ns)
  assign(name, fn, envir = ns)
}
if (mutant == "gamma_normal") {
  swap(".sem_mlm_parts", "gamma = gam[keep, keep, drop = FALSE]",
       "gamma = solve(.sem_mlm_weight(.sem_implied(ram, theta), has_mean)[keep, keep, drop = FALSE])")
} else if (mutant == "gamma_nofx") {
  swap(".sem_mlm_gamma", "if (length(fixed)) {", "if (FALSE) {")
} else if (mutant == "sfac_df1") {
  swap(".sem_mlm_record", "mlm$scaling_factor <- trace_ug/df", "mlm$scaling_factor <- trace_ug/(df + 1)")
} else if (mutant == "mlr_factor") {
  mlr_record <- get(".sem_mlr_record", ns)
  fn <- function(fit, model_fit) {
    out <- mlr_record(fit, model_fit)
    dg <- out@diagnostics
    dg$estimator <- "MLM"
    dg$mlm <- dg$mlr
    out@diagnostics <- dg
    out
  }
  environment(fn) <- ns
  if (bindingIsLocked(".sem_mlm_record", ns)) unlockBinding(".sem_mlm_record", ns)
  assign(".sem_mlm_record", fn, envir = ns)
} else if (mutant == "ab_swap") {
  swap(".sem_mlmv_record", "mlmv$chisq_scaled <- scale * chisq + shift", "mlmv$chisq_scaled <- shift * chisq + scale")
} else if (mutant == "shift_sign") {
  swap(".sem_mlmv_record", "shift <- df - scale * trace_ug", "shift <- scale * trace_ug - df")
} else if (mutant == "shift_omitted") {
  swap(".sem_mlmv_record", "mlmv$chisq_scaled <- scale * chisq + shift", "mlmv$chisq_scaled <- scale * chisq")
} else if (mutant == "p_df") {
  swap(".sem_mlmv_record", "mlmv$p_value_scaled <- stats::pchisq(mlmv$chisq_scaled, df = df, lower.tail = FALSE)",
       "mlmv$p_value_scaled <- stats::pchisq(mlmv$chisq_scaled, df = df * scale, lower.tail = FALSE)")
} else if (mutant == "trace_sq") {
  swap(".sem_mlmv_record", "trace_ug2 <- sum(ug * t(ug))", "trace_ug2 <- trace_ug^2")
} else if (mutant == "mlf_model_info") {
  swap(".sem_info_firstorder", "info <- crossprod(.sem_scores(theta, ram, smp))",
       "info <- .sem_info_observed(theta, ram, smp)")
} else if (mutant == "no_fixed_refusal") {
  swap(".sem_mlm_check_fixed_x", "length(fixed_set) &&", "FALSE &&")
  # the record's own check of the nuisance-saturated recursive case, which would refuse the same shape after the fit
  swap(".sem_nuisance_refusal", "if (!.sem_ram_recursive_observed(fit@internals$ram)) {", "if (FALSE) {")
} else if (mutant == "no_scaling_mlm") {
  swap(".sem_mlm_record", "mlm$chisq_scaled <- chisq/mlm$scaling_factor", "mlm$chisq_scaled <- chisq")
} else if (mutant == "no_scaling_mlmv") {
  swap(".sem_mlmv_record", "mlmv$chisq_scaled <- scale * chisq + shift", "mlmv$chisq_scaled <- chisq")
} else if (mutant == "mlmvs_shift_form") {
  swap(".sem_mlmvs_record", "mlmvs$chisq_scaled <- chisq/mlmvs$scaling_factor",
       "mlmvs$chisq_scaled <- sqrt(df/trace_ug2) * chisq + (df - sqrt(df/trace_ug2) * trace_ug)")
} else if (mutant == "mlmvs_sb_factor") {
  swap(".sem_mlmvs_record", "df_scaled <- trace_ug^2/trace_ug2", "df_scaled <- df")
} else if (mutant == "mlmvs_round_df") {
  swap(".sem_mlmvs_record", "df_scaled <- trace_ug^2/trace_ug2", "df_scaled <- round(trace_ug^2/trace_ug2)")
} else if (mutant == "mlmvs_p_df") {
  swap(".sem_mlmvs_record", "df = df_scaled, lower.tail = FALSE", "df = df, lower.tail = FALSE")
} else if (mutant == "mlmvs_trace_sq") {
  swap(".sem_mlmvs_record", "trace_ug2 <- sum(ug * t(ug))", "trace_ug2 <- trace_ug^2")
} else if (mutant == "no_scaling_mlmvs") {
  swap(".sem_mlmvs_record", "mlmvs$chisq_scaled <- chisq/mlmvs$scaling_factor", "mlmvs$chisq_scaled <- chisq")
} else if (nzchar(mutant)) {
  stop("unknown MUTANT: ", mutant)
}

reps <- as.integer(Sys.getenv("REPS", "1000"))
limits <- c(est = 1e-5, se = 1e-5, factor = 1e-5, scaled = 1e-5, shift = 1e-5, df_scaled = 1e-5, p = 1e-5,
            invariance = 1e-6, reject = 0.08, separation = 0, refused = 0, ml_neutral = 0)
records <- new.env(parent = emptyenv())
records$rows <- list()
add <- function(cell, check, value) {
  records$rows[[length(records$rows) + 1L]] <- data.frame(
    cell = cell, check = check, value = value, limit = limits[[check]],
    pass = is.finite(value) && value >= 0 && value <= limits[[check]], stringsAsFactors = FALSE
  )
}

# ---- oracle cells: skewed data, five models, fixed_x TRUE/FALSE, four estimators ----
set.seed(20261125)
n <- 400
x <- stats::rexp(n) - 1
m1 <- 0.5 * x + stats::rexp(n) - 1
m2 <- 0.3 * x + 0.2 * m1 + (stats::rchisq(n, 2) - 2) / 2
y <- 0.4 * m1 + 0.3 * m2 + 0.1 * x + (stats::rexp(n) - 1) * (1 + 0.5 * abs(x))
d <- data.frame(x = x, m1 = m1, m2 = m2, y = y, z = stats::rnorm(n))
f <- stats::rexp(n) - 1
dl <- data.frame(y1 = f + stats::rexp(n) - 1, y2 = 0.8 * f + stats::rexp(n) - 1, y3 = 1.1 * f + stats::rexp(n) - 1,
                 x = stats::rnorm(n))
dl$y1 <- dl$y1 + 0.3 * dl$x
cells <- list(
  over = list(m = "m1 ~ x\nm2 ~ x\ny ~ m1 + m2", d = d),
  chain = list(m = "m1 ~ x\nm2 ~ m1 + x\ny ~ m2", d = d),
  cov = list(m = "m1 ~ x + z\nm2 ~ x\ny ~ m1 + m2 + z", d = d),
  equal = list(m = "m1 ~ a*x\nm2 ~ a*x\ny ~ m1 + m2", d = d),
  latent = list(m = "f =~ y1 + y2 + y3\nf ~ x", d = dl)
)
# the gaps of one fit to lavaan's fit of the same estimator; the scaled checks only for MLM, MLMV and MLMVS, the shift
# for MLMV and the scaled df for MLMVS
family_gap <- function(fit, ref, est) {
  keep <- !duplicated(names(lavaan::coef(ref)))
  est_ref <- lavaan::coef(ref)[keep]
  se_ref <- sqrt(diag(lavaan::vcov(ref)))[keep]
  nm <- names(coef(fit))
  ok <- setequal(nm, names(est_ref)) && length(nm) == length(est_ref)
  out <- c(est = if (ok) max(abs(unname(coef(fit)) - unname(est_ref[nm]))) else NA_real_,
           se = if (ok) max(abs(unname(sqrt(diag(vcov(fit)))) - unname(se_ref[nm]))) else NA_real_)
  if (est == "MLF") return(out)
  g <- generics::glance(fit)
  fm <- lavaan::fitMeasures(ref, c("chisq.scaled", "chisq.scaling.factor", "pvalue.scaled", "df.scaled"))
  out <- c(out, factor = abs(g$scaling_factor - fm[["chisq.scaling.factor"]]),
           scaled = abs(g$chisq_scaled - fm[["chisq.scaled"]]) / max(1, fm[["chisq.scaled"]]),
           p = abs(g$p_value_scaled - fm[["pvalue.scaled"]]))
  if (est == "MLMV") {
    out <- c(out, shift = abs(g$shift_parameter - lavaan::lavInspect(ref, "test")$scaled.shifted$shift.parameter))
  }
  if (est == "MLMVS") out <- c(out, df_scaled = abs(g$df_scaled - fm[["df.scaled"]]))
  out
}
checks_of <- list(MLF = c("est", "se"), MLM = c("est", "se", "factor", "scaled", "p"),
                  MLMV = c("est", "se", "factor", "scaled", "p", "shift"),
                  MLMVS = c("est", "se", "factor", "scaled", "p", "df_scaled"))
for (est in names(checks_of)) {
  for (nm in names(cells)) {
    for (fx in c(TRUE, FALSE)) {
      cell <- paste0(tolower(est), ":", nm, if (fx) ":fx" else ":free")
      fit <- tryCatch(suppressWarnings(fit_pinned(cells[[nm]]$m, cells[[nm]]$d, estimator = est, fixed_x = fx)),
                      error = function(e) NULL)
      ref <- tryCatch(suppressWarnings(lavaan::sem(cells[[nm]]$m, cells[[nm]]$d, estimator = est, fixed.x = fx,
                                                   meanstructure = TRUE)), error = function(e) NULL)
      gap <- if (is.null(fit) || is.null(ref)) NULL else tryCatch(family_gap(fit, ref, est), error = function(e) NULL)
      for (ch in checks_of[[est]]) add(cell, ch, if (is.null(gap)) NA_real_ else unname(gap[[ch]]))
    }
  }
}

# ---- metamorphic invariance: factor, shift, scaled df and scaled chi-square (MLM, MLMV, MLMVS), MLF z statistics ----
mod <- cells$cov$m
scaled_stats <- function(fit, est) {
  g <- generics::glance(fit)
  c(factor = g$scaling_factor, scaled = g$chisq_scaled, if (est == "MLMV") c(shift = g$shift_parameter),
    if (est == "MLMVS") c(df_scaled = g$df_scaled))
}
z_stats <- function(fit) coef(fit) / sqrt(diag(vcov(fit)))
stat_of <- function(fit, est) if (est == "MLF") z_stats(fit) else scaled_stats(fit, est)
set.seed(1)
reordered <- paste(rev(strsplit(mod, "\n", fixed = TRUE)[[1L]]), collapse = "\n")
ds <- d
ds$x <- ds$x * 10
ds$m1 <- ds$m1 * 0.1
variants <- list(
  rows = function(est) fit_pinned(mod, d[sample(nrow(d)), ], estimator = est),
  columns = function(est) fit_pinned(reordered, d[, rev(names(d))], estimator = est),
  rescale = function(est) fit_pinned(mod, ds, estimator = est)
)
for (est in names(checks_of)) {
  base <- stat_of(fit_pinned(mod, d, estimator = est), est)
  for (v in names(variants)) {
    other <- stat_of(variants[[v]](est), est)
    other <- other[names(base)]
    add(paste0("meta:", tolower(est), ":", v), "invariance", max(abs(other - base) / pmax(1, abs(base))))
  }
}

# ---- reliability cell: size of the scaled tests under heavy tails and heteroskedastic errors ----
# errors: a normal times exp(0.8 z), z standard normal, over 1.4 (a lognormal scale mixture: variance exp(1.28) / 1.96
# = 1.84, excess kurtosis 3 exp(5.12) / (1.4^4 * 1.84^2) - 3 = 35.8); the outcome error also has sd proportional to
# sqrt(1 + m1^2) (strong heteroskedasticity)
gen <- function(n, seed) {
  set.seed(seed)
  e <- function() stats::rnorm(n) * exp(0.8 * stats::rnorm(n)) / 1.4
  x <- stats::rt(n, 5)
  m1 <- 0.5 * x + e()
  m2 <- 0.3 * x + e()
  y <- 0.4 * m1 + 0.3 * m2 + e() * sqrt(1 + m1^2) / 1.5
  data.frame(x = x, m1 = m1, m2 = m2, y = y)
}
p <- parallel::mclapply(seq_len(reps), function(s) {
  dat <- gen(2000L, s)
  one <- function(est) {
    fit <- tryCatch(suppressWarnings(fit_pinned("m1 ~ x\nm2 ~ x\ny ~ m1 + m2", dat, estimator = est)),
                    error = function(e) NULL)
    if (is.null(fit)) {
      return(c(NA_real_, NA_real_))
    }
    g <- generics::glance(fit)
    c(g$p_value, g$p_value_scaled)
  }
  mlm <- one("MLM")
  mlmv <- one("MLMV")
  mlmvs <- one("MLMVS")
  c(mlm[1L], mlm[2L], mlmv[2L], mlmvs[2L])
}, mc.cores = max(1L, min(12L, parallel::detectCores() - 1L), na.rm = TRUE))
p <- do.call(rbind, p)
p <- p[stats::complete.cases(p), , drop = FALSE]
rej <- colMeans(p < 0.05)
enough <- nrow(p) >= 0.98 * reps
add("size:heavy-tail:mlm", "reject", if (enough) rej[[2L]] else NA_real_)
add("size:heavy-tail:mlmv", "reject", if (enough) rej[[3L]] else NA_real_)
add("size:heavy-tail:mlmvs", "reject", if (enough) rej[[4L]] else NA_real_)
add("size:heavy-tail:mlm", "separation", if (enough) max(0, 0.1 - (rej[[1L]] - rej[[2L]])) else NA_real_)
add("size:heavy-tail:mlmv", "separation", if (enough) max(0, 0.1 - (rej[[1L]] - rej[[3L]])) else NA_real_)
add("size:heavy-tail:mlmvs", "separation", if (enough) max(0, 0.1 - (rej[[1L]] - rej[[4L]])) else NA_real_)

# ---- fault injection: misuse refused with the right classed error; ML neutrality ----
caught <- function(expr, cls) inherits(tryCatch(expr, error = function(e) e), cls)
dm <- d
dm$id <- rep(1:40, each = 10)
b <- data.frame(x = stats::rnorm(200))
b$y <- 0.01 * b$x + stats::rnorm(200)
m <- cells$over$m
refusals <- function(est) {
  cls <- function(what) paste0("medfit_error_", tolower(est), "_", what)
  r <- c(
    caught(fit_pinned(m, d, estimator = est, information = "expected"), cls("information")),
    caught(fit_pinned(m, d, estimator = est, se_type = "sandwich"), cls("se_type")),
    caught(fit_pinned(m, d, estimator = est, weights = rep(1, nrow(d))), cls("weights")),
    caught(fit_pinned(m, d, estimator = est, missing = "fiml"), cls("missing")),
    caught(fit_pinned(m, dm, estimator = est, cluster = "id"), cls("twolevel")),
    caught(fit_pinned("m1 ~ a*x\ny ~ b*m1 + cp*x\ncp == a*b", d, estimator = est), cls("constraints")),
    caught(fit_pinned("m1 ~ a*x\ny ~ b*m1 + x\na - b > 0.1", d, estimator = est), cls("constraints")),
    caught(suppressWarnings(fit_pinned("y ~ x\ny ~~ lower(1.5)*y", b, estimator = est)), cls("bounds"))
  )
  if (est != "MLF") {
    r <- c(r,
           caught(suppressWarnings(fit_pinned("m1 ~ x + m2\nm2 ~ m1 + z", d, estimator = est, fixed_x = "x")),
                  cls("fixed_x")),
           caught(suppressWarnings(fit_pinned("m1 ~ x\ny ~ m1 + x + x:m1", d, estimator = est)), cls("product")))
  }
  r
}
for (est in names(checks_of)) add(paste0("faults:", tolower(est)), "refused", sum(!refusals(est)))
add("faults:other", "refused", sum(!caught(fit_pinned(m, d, estimator = "WLSMV"), "medfit_error_estimator")))
ml_a <- fit_pinned(m, d)
ml_b <- fit_pinned(m, d, estimator = "ML")
fits <- lapply(stats::setNames(names(checks_of), names(checks_of)), function(e) fit_pinned(m, d, estimator = e))
same <- function(a, b) {
  identical(coef(a), coef(b)) && identical(vcov(a), vcov(b)) &&
    identical(generics::glance(a), generics::glance(b)) && identical(generics::tidy(a), generics::tidy(b))
}
scaled_cols <- c("chisq_scaled", "scaling_factor", "p_value_scaled")
has <- function(fit, cols) all(cols %in% names(generics::glance(fit)))
add("faults:neutral", "ml_neutral", sum(
  !same(ml_a, ml_b),
  any(c(scaled_cols, "shift_parameter") %in% names(generics::glance(ml_a))),
  vapply(fits, function(a) !identical(a@theta, ml_a@theta) || !identical(a@f, ml_a@f) || !identical(a@df, ml_a@df), NA),
  !identical(generics::glance(fits$MLF), generics::glance(ml_a)),
  !has(fits$MLM, scaled_cols), "shift_parameter" %in% names(generics::glance(fits$MLM)),
  !has(fits$MLMV, c(scaled_cols, "shift_parameter")), "df_scaled" %in% names(generics::glance(fits$MLMV)),
  !has(fits$MLMVS, c(scaled_cols, "df_scaled")), "shift_parameter" %in% names(generics::glance(fits$MLMVS)),
  any(c("df_scaled", "shift_parameter") %in% names(generics::glance(fits$MLM))),
  !identical(fits$MLMV@vcov, fits$MLM@vcov), !identical(fits$MLMVS@vcov, fits$MLM@vcov),
  identical(fits$MLM@vcov, ml_a@vcov)
))

results <- do.call(rbind, records$rows)
rownames(results) <- NULL
dir.create("tests/sim/results", recursive = TRUE, showWarnings = FALSE)
out <- if (nzchar(mutant)) {
  tempfile("mlfamily-mutant-", fileext = ".csv")
} else {
  file.path("tests/sim/results", paste0("sem-mlfamily-gate-", Sys.Date(), ".csv"))
}
utils::write.csv(results, out, row.names = FALSE)
print(results[!results$pass | grepl("^(size|faults|meta)", results$cell), ])
cat(sprintf("%d rows, %d pass; size: ML rejects %.4f, MLM %.4f, MLMV %.4f, MLMVS %.4f over %d replications\n",
            nrow(results), sum(results$pass), rej[[1L]], rej[[2L]], rej[[3L]], rej[[4L]], nrow(p)))
if (!all(results$pass %in% TRUE)) stop("native ML-family gate failed")
