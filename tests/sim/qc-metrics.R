# One shard's history row, written next to its results.
#   Rscript tests/sim/qc-metrics.R <shard> [<results-dir>]
# Use a clean checkout as in qc-monthly, or a per-run results directory. A reused directory may contain
# an earlier summary if the driver exits before writing a new one.
# The results directory defaults to tests/sim/results; the newest gates-summary-*.txt in it is read. Metrics come only
# from the results files its "QC-RESULTS <gate> <basename>" lines name (qc_row()); a gate without one has NA metrics.
args <- commandArgs(trailingOnly = TRUE)
shard <- args[1L]
dir <- if (length(args) >= 2L) args[2L] else "tests/sim/results"
file_arg <- grep("^--file=", commandArgs(FALSE), value = TRUE)
here <- if (length(file_arg)) dirname(sub("^--file=", "", file_arg[1L])) else "tests/sim"
source(file.path(here, "qc-lib.R"))
sm <- sort(list.files(dir, pattern = "^gates-summary-.*\\.txt$", full.names = TRUE))
sha <- tryCatch(system2("git", c("rev-parse", "--short", "HEAD"), stdout = TRUE, stderr = FALSE),
                error = function(e) NA)
ref <- Sys.getenv("QC_REF", NA_character_)
lines <- if (length(sm)) readLines(sm[length(sm)], warn = FALSE) else character()
# only the drift shard may have no gate verdict (its gate can crash before writing one); any other shard without a gate
# line fails, so publish never accepts an empty shard
if (shard != "drift" && !length(qc_gate_status(lines))) {
  message("qc-metrics: no gate lines in the summary for shard ", shard)
  quit(save = "no", status = 1L)
}
row <- qc_row(lines, dir, sha[1L], ref)
out <- file.path(dir, sprintf("qc-metrics-%s.csv", shard))
utils::write.csv(row, out, row.names = FALSE, na = "")
cat("qc-metrics: wrote", out, "\n")
