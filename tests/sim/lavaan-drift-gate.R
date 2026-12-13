# The monthly lavaan-drift gate (roadmap "Reconciliation 2026-12-11", Open item 2; monthly-only, see
# tests/sim/gates-monthly.txt). lavaan releases can change a default or a number without notice, and medfit's
# Estimators parity row (Supported) and the settings registry (observed against expected information) assume
# today's lavaan. This gate fits what the CURRENT CRAN lavaan resolves and computes, compares it with the recorded
# expectations in tests/sim/lavaan-drift-expected.csv, and fails on any item that moved. The qc-monthly workflow
# turns the failing items into ONE GitHub issue naming each drifted item and the lavaan version (tests/sim/qc-lib.R,
# qc-collect.R); no drift, no issue. The logic is in tests/sim/lavaan-drift-lib.R, the probes in
# tests/testthat/helper-lavaan-drift.R (the same functions the lavaan comparison tests and the settings probe call).
# The gate never skips: it runs with CI=true.
#
# What is compared (items, tolerances and the family list: the header of tests/sim/lavaan-drift-lib.R):
#   lavaan_version: the installed version, exact; a version change is a drift item, and the fix is --record.
#   claims, live: the Estimators status and per-estimator families (medfit against lavaan), the refusal of
#     GLS/ULS/WLS/DWLS, the settings registry against lavaan (0 mismatches), and the registry's information verdict
#     against lavaan's own observed-to-expected flip.
#   lavaan's facts, recorded: its resolved default keys per probe case, its keys per estimator, whether its SEs move
#     with the information, and its chi-square, df, p, scaled statistics and SEs on the fixed-seed estimator fixture
#     (1e-4 and 5e-5 relative). Recorded on macOS and compared on ubuntu-24.04, where lavaan stops about 1e-6 short
#     of the optimum, so 1e-6 would alert at once.
#
# Re-recording (after a lavaan release whose new behavior is intended; review the diff of the expectations file, then
# rerun the gate and commit its results file, which run-gates.R --mutants uses as the control):
#   Rscript tests/sim/lavaan-drift-gate.R --record
# --record refuses to run with MUTANT set, and refuses when a claim item is not met live (it never records a broken
# claim). It prints a reminder when expected_rows in gates.csv no longer equals the item count; the unit test
# (test-lavaan-drift.R) fails until that number is edited.
#
# Known limits, by design: (1) the driver re-derives each pass from value and limit but takes `value` as written, so a
# results file whose value column was edited by hand passes (the gate script is the source of the numbers; the file is
# not an audit trail). (2) A lavaan version bump is itself a drift item and also fires the environment-change issue of
# qc-monthly (the `lavaan` fingerprint key), so a new release can open two issues: one for the environment, one naming
# the moved items.
#
# Planted defects (each must exit 1 and name its item):
#   MUTANT=perturb_number  lavaan's MLR scaled chi-square moved by twice its tolerance
#   MUTANT=flip_default    lavaan's resolved information in the "default ML" case flipped
#   MUTANT=bump_version    the observed lavaan version string changed
#   MUTANT=lavaan_error    every lavaan call of the probes throws: the items read "ERROR: ..." and fail, the results
#                          file is still complete (a lavaan error is drift, never an aborted run)
#   MUTANT=wrong_fitter    a fitter whose MLR scaling factor is 1% off, injected through
#                          lc_estimator_evidence(fitter =): the MLR family goes "wrong" and the Estimators status
#                          Unsupported
# A lavaan error in any probe is not an aborted run: the affected items read "ERROR: <message>", fail, and the results
# file stays complete. Provenance: the qc-monthly job installs the current CRAN lavaan through setup-r-dependencies;
# the lavaan_version item records which release that was.
# Run from the package root:  Rscript tests/sim/lavaan-drift-gate.R
# Results: tests/sim/results/lavaan-drift-gate-<date>.csv (cell, check, value, limit, pass, expected, observed; one
# row per recorded item); a mutant run writes to the temporary directory.

suppressMessages(pkgload::load_all(quiet = TRUE))
if (!requireNamespace("lavaan", quietly = TRUE)) stop("this gate needs lavaan (Suggests)", call. = FALSE)
if (!requireNamespace("withr", quietly = TRUE)) stop("this gate needs withr (Suggests)", call. = FALSE)
source("tests/testthat/helper-sem-settings.R") # ss_data(), ss_data_twolevel(), ss_model_twolevel
source("tests/testthat/helper-lavaan-drift.R") # lc_* and lp_*: the probes shared with the tests
source("tests/sim/lavaan-drift-lib.R")
args <- commandArgs(trailingOnly = TRUE)
record <- "--record" %in% args
mutant <- Sys.getenv("MUTANT", "")
if (nzchar(mutant) && !mutant %in% ld_mutants) stop("unknown mutant '", mutant, "'", call. = FALSE)
if (record && nzchar(mutant)) stop("--record refuses to run with MUTANT set", call. = FALSE)
if (identical(mutant, "lavaan_error")) {
  # planted defect: every lavaan call of the probes throws; the gate must still write a complete results file, with
  # the ERROR text in the affected items, and fail
  lp_lavaan <- ld_sem <- function(...) stop("planted lavaan error: sem() is unavailable", call. = FALSE)
}
set.seed(1) # lp_cases() draws sampling weights from the session RNG; only keys are recorded, never those numbers

t0 <- Sys.time()
observed <- ld_observe(if (identical(mutant, "wrong_fitter")) ld_wrong_fitter else ld_fitter)
if (record) {
  rec <- ld_record(observed)
  if (length(rec$unmet)) {
    cat("REFUSED: these items are not met or not valid (a broken claim, or a fact that is NA, empty or an ERROR),",
        "so nothing is recorded:\n")
    cat(paste0("  ", rec$unmet, " (observed ", observed$observed[match(rec$unmet, observed$item)], ")\n"), sep = "")
    quit(status = 1)
  }
  utils::write.csv(rec$expected, ld_expected_path, row.names = FALSE)
  cat(sprintf("recorded %d items for lavaan %s: %s\n", nrow(rec$expected), observed$observed[1L], ld_expected_path))
  # expected_rows in gates.csv must equal the item count (test-lavaan-drift.R fails otherwise): say so, never edit it
  listed <- utils::read.csv("tests/sim/gates.csv", stringsAsFactors = FALSE)
  listed <- listed$expected_rows[listed$gate == "lavaan-drift"]
  if (!identical(as.integer(listed), nrow(rec$expected))) {
    cat(sprintf("REMINDER: set expected_rows to %d in the lavaan-drift row of tests/sim/gates.csv (it says %s)\n",
                nrow(rec$expected), paste(listed, collapse = ",")))
  }
  cat("REMINDER: rerun the gate and commit tests/sim/results/lavaan-drift-gate-<date>.csv (the --mutants control)\n")
  quit(status = 0)
}

expected <- utils::read.csv(ld_expected_path, stringsAsFactors = FALSE, na.strings = character())
res <- ld_compare(expected, ld_mutate(observed, mutant))
out_dir <- if (nzchar(mutant)) tempdir() else "tests/sim/results"
dir.create(out_dir, showWarnings = FALSE)
f <- file.path(out_dir, sprintf("lavaan-drift-gate-%s.csv", Sys.Date()))
utils::write.csv(res, f, row.names = FALSE)

spec <- utils::read.csv("tests/sim/gates.csv", stringsAsFactors = FALSE)
spec <- spec[spec$gate == "lavaan-drift", , drop = FALSE]
cat(sprintf("lavaan %s: %d items, %d pass, %d drifted; %.0f s\n", as.character(utils::packageVersion("lavaan")),
            nrow(res), sum(res$pass), sum(!res$pass), as.numeric(difftime(Sys.time(), t0, units = "secs"))))
bad <- res[!res$pass, c("check", "value", "limit", "expected", "observed")]
if (nrow(bad)) print(bad, row.names = FALSE)
v <- ld_gate_checks(res, spec, expected)
for (j in seq_len(nrow(v))) cat(sprintf("  %-4s %-20s %s\n", if (v$pass[j]) "ok" else "FAIL", v$check[j], v$detail[j]))
cat(sprintf("\nresults: %s\n", f))
if (!all(v$pass)) {
  cat("\nRULE NOT MET\n")
  quit(status = 1)
}
cat("\nRULE MET\n")
