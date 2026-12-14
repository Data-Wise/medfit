# MLMVS probe (grill D8, 2026-12-09): lavaan 0.7-3 estimator = "MLMVS" on the five cells of probe-lavaan-mlfamily.R
# (same data, fixed.x TRUE and FALSE, meanstructure = TRUE), against a hand computation that shares no code with R/.
#
# lavaan's MLMVS = ML estimates, se = "robust.sem", test = "mean.var.adjusted" (Satterthwaite), expected information.
# With t1 = tr(U Gamma), t2 = tr((U Gamma)^2): df* = t1^2 / t2 (lavaan's `df.scaled`, fractional), scaling factor
# t1 / df* (= t2 / t1), statistic T / factor, p-value on df*. The hand pieces (W, D, Gamma, U Gamma and its
# eigenvalues) are the M0 script's `hand_*` functions, loaded from it unchanged (the text before its lavaan loop).
# Writes oracle-mlmvs-2026-12-09.csv (lavaan values and the medfit values) and checks-mlmvs-2026-12-09.csv (gaps).
# Run from the package root:  Rscript planning/studies/ml-family-probe/probe-lavaan-mlmvs.R
# Stop rule: any hand-versus-lavaan gap above 1e-8, or a medfit-versus-lavaan gap above 1e-5, fails the script.
suppressMessages(pkgload::load_all(quiet = TRUE))
suppressMessages(library(lavaan))
stamp <- "2026-12-09"
outdir <- "planning/studies/ml-family-probe"
m0 <- readLines(file.path(outdir, "probe-lavaan-mlfamily.R"))
stopifnot(any(m0 == "# ---- run lavaan on every cell and estimator ----"))
mutant <- ""
env <- new.env(parent = globalenv())
eval(parse(text = m0[seq_len(which(m0 == "# ---- run lavaan on every cell and estimator ----") - 1L)]), envir = env)
state <- new.env()
state$chk <- list()
state$orc <- list()
gap <- function(cell, fx, check, value, limit) {
  state$chk[[length(state$chk) + 1L]] <- data.frame(cell = cell, fixed_x = fx, check = check, value = value,
                                                    limit = limit, pass = is.finite(value) && value <= limit,
                                                    stringsAsFactors = FALSE)
}
for (nm in names(env$cells)) {
  for (fx in c(TRUE, FALSE)) {
    cl <- env$cells[[nm]]
    ref <- suppressWarnings(lavaan::sem(cl$m, cl$d, estimator = "MLMVS", fixed.x = fx, meanstructure = TRUE))
    opt <- lavInspect(ref, "options")
    stopifnot(opt$se == "robust.sem", "mean.var.adjusted" %in% opt$test)
    fm <- fitMeasures(ref, c("chisq", "df", "chisq.scaled", "df.scaled", "pvalue.scaled", "chisq.scaling.factor"))
    tst <- lavInspect(ref, "test")$mean.var.adjusted
    h <- env$hand_all(lavaan::parTable(ref), cl$d)
    df_star <- h$trace_ug^2 / h$trace_ug2
    factor <- h$trace_ug2 / h$trace_ug
    stat <- h$chisq / factor
    gap(nm, fx, "hand_trace_ug", abs(h$trace_ug - tst$trace.UGamma), 1e-8)
    gap(nm, fx, "hand_trace_ug2", abs(h$trace_ug2 - tst$trace.UGamma2), 1e-8)
    gap(nm, fx, "hand_df_scaled", abs(df_star - fm[["df.scaled"]]), 1e-8)
    gap(nm, fx, "hand_factor", abs(factor - fm[["chisq.scaling.factor"]]), 1e-8)
    gap(nm, fx, "hand_factor_is_t1_over_dfstar", abs(h$trace_ug / df_star - factor), 1e-10)
    gap(nm, fx, "hand_stat", abs(stat - fm[["chisq.scaled"]]) / max(1, stat), 1e-8)
    gap(nm, fx, "hand_pvalue_on_dfstar", abs(stats::pchisq(stat, df_star, lower.tail = FALSE) - fm[["pvalue.scaled"]]),
        1e-8)
    gap(nm, fx, "hand_eig_trace2", abs(h$eig_sum2 - h$trace_ug2) / h$trace_ug2, 1e-10)
    mf <- suppressWarnings(fit_sem(cl$m, cl$d, fixed_x = fx, meanstructure = TRUE, estimator = "MLMVS"))
    g <- generics::glance(mf)
    gap(nm, fx, "medfit_df_scaled", abs(g$df_scaled - fm[["df.scaled"]]), 1e-5)
    gap(nm, fx, "medfit_factor", abs(g$scaling_factor - fm[["chisq.scaling.factor"]]), 1e-5)
    gap(nm, fx, "medfit_stat", abs(g$chisq_scaled - fm[["chisq.scaled"]]) / max(1, fm[["chisq.scaled"]]), 1e-5)
    gap(nm, fx, "medfit_pvalue", abs(g$p_value_scaled - fm[["pvalue.scaled"]]), 1e-5)
    put <- function(source, name, value) {
      state$orc[[length(state$orc) + 1L]] <- data.frame(cell = nm, fixed_x = fx, source = source, name = name,
                                                        value = value)
    }
    for (k in names(fm)) put("lavaan", k, fm[[k]])
    put("lavaan", "trace_ug", tst$trace.UGamma)
    put("lavaan", "trace_ug2", tst$trace.UGamma2)
    for (k in c("df_scaled", "scaling_factor", "chisq_scaled", "p_value_scaled")) put("medfit", k, g[[k]])
  }
}
chk <- do.call(rbind, state$chk)
orc <- do.call(rbind, state$orc)
utils::write.csv(orc, file.path(outdir, paste0("oracle-mlmvs-", stamp, ".csv")), row.names = FALSE)
utils::write.csv(chk, file.path(outdir, paste0("checks-mlmvs-", stamp, ".csv")), row.names = FALSE)
print(chk[!chk$pass, ])
hand <- chk[grepl("^hand_", chk$check), ]
cat(sprintf("checks %d, failed %d; hand-versus-lavaan max gap %.2e (limit 1e-8)\n", nrow(chk), sum(!chk$pass),
            max(hand$value)))
if (!all(chk$pass)) stop("MLMVS probe: at least one check failed (see the table above)")
