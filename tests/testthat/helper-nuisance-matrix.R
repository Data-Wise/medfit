# The acceptance matrix of D1 (test-sem-partial-fixed-x-oracle.R, tests/sim/sem-mlr-partial-gate.R): configurations of
# the partial fixed_x subset, the comparison of one engine fit with lavaan's recast model (estimates and standard
# errors of the parameters that mean the same thing in both models, the scaling factor, the scaled statistic, and for
# MLMV the shift, for MLMVS the scaled df), and the maximum absolute gaps.
nzm_syntax <- "m ~ x + cv + w\ny ~ m + x + c2"
# a REAL `==` constraint row (a shared label `a*x` twice gives no row at all, so it never exercises the projection)
nzm_syntax_tied <- "m ~ a*x + cv + w\ny ~ m + b*x + c2\na == b"
nzm_configs <- list(
  two_fixed = list(syntax = nzm_syntax, fixed = c("x", "w"), free = c("cv", "c2"), mean = TRUE),
  one_fixed = list(syntax = nzm_syntax, fixed = "x", free = c("w", "cv", "c2"), mean = TRUE),
  other_two = list(syntax = nzm_syntax, fixed = c("w", "cv"), free = c("x", "c2"), mean = TRUE),
  one_free = list(syntax = nzm_syntax, fixed = c("x", "cv", "c2"), free = "w", mean = TRUE),
  no_mean = list(syntax = nzm_syntax, fixed = c("x", "w"), free = c("cv", "c2"), mean = FALSE),
  tied = list(syntax = nzm_syntax_tied, fixed = c("x", "w"), free = c("cv", "c2"), mean = TRUE)
)

# parameters that mean the same thing in the engine's model and in the recast: the paths into, the intercepts of and the
# residual variances of the endogenous variables (the exogenous moments of the free variables are marginal in the
# engine and conditional on the fixed ones in the recast)
nzm_matched <- function(tab, endo) {
  tab$lhs %in% endo & (tab$op == "~" | tab$op == "~1" | (tab$op == "~~" & tab$rhs == tab$lhs))
}

# Max absolute gaps between an engine fit and the recast. `coef` and `se` over the matched parameters.
nzm_gaps <- function(config, data, estimator, information = "observed") {
  endo <- c("m", "y")
  args <- list(config$syntax, data, estimator = estimator, fixed_x = config$fixed, meanstructure = config$mean)
  if (estimator == "MLR") args$information <- information
  fit <- suppressWarnings(suppressMessages(do.call(fit_sem, args)))
  g <- generics::glance(fit)
  rec <- nz_recast(config$syntax, data, config$fixed, config$free, estimator, meanstructure = config$mean,
                   information = if (estimator == "MLR") information else "default")
  pe <- lavaan::parameterEstimates(rec$fit)
  et <- fit@table[fit@table$free & nzm_matched(fit@table, endo), ]
  key <- function(t) paste(t$lhs, t$op, t$rhs)
  lp <- pe[match(key(et), key(pe)), ]
  out <- c(df = abs(g$df - rec$df), coef = max(abs(et$est - lp$est)), se = max(abs(et$se - lp$se)),
           factor = abs(g$scaling_factor - rec$factor), scaled = abs(g$chisq_scaled - rec$scaled) / max(1, rec$scaled))
  if (estimator == "MLMV") out[["shift"]] <- abs(g$shift_parameter - rec$shift)
  if (estimator == "MLMVS") out[["df_scaled"]] <- abs(g$df_scaled - rec$df_scaled)
  out
}

# the engine's scaled quantities in lavaan's convention (factor, shift for MLMV, scaled df for MLMVS), on the model used
# by test-sem-mlfamily-partial-fixed-x.R and test-sem-partial-fixed-x-oracle.R
nzp_estimators <- c("MLR", "MLM", "MLMV", "MLMVS")
nzp_eq <- list(m = c("x", "cv", "w"), y = c("m", "x", "c2"))
nzp_syntax <- "m ~ x + cv + w\ny ~ m + x + c2"
nzp_engine <- function(est, data, fixed, syntax = nzp_syntax, ...) {
  fit <- fit_sem(syntax, data, estimator = est, fixed_x = fixed, ...)
  g <- generics::glance(fit)
  list(fit = fit, df = g$df, factor = g$scaling_factor, scaled = g$chisq_scaled,
       shift = if (est == "MLMV") g$shift_parameter, df_scaled = if (est == "MLMVS") g$df_scaled)
}
