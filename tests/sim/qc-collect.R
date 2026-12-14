# Called by the publish job of .github/workflows/qc-monthly.yaml.
#   Rscript tests/sim/qc-collect.R <shard-dir>... --history <csv or none> --out <csv> --alerts <txt> [--planted]
# Each <shard-dir> holds a `qc-metrics-<shard>.csv` row. Merges them into one row, appends it to the history, writes
# the new history to --out, and writes one line per alert to --alerts ("gate: <name>", "env: <key>: <old> -> <new>" or
# "drift: <item>: recorded <x> -> now <y>", one per item the lavaan-drift gate found moved).
args <- commandArgs(trailingOnly = TRUE)
opt <- function(flag) if (flag %in% args) args[which(args == flag) + 1L] else NA_character_
dirs <- setdiff(args, c("--history", opt("--history"), "--out", opt("--out"), "--alerts", opt("--alerts"), "--planted"))
file_arg <- grep("^--file=", commandArgs(FALSE), value = TRUE)
here <- if (length(file_arg)) dirname(sub("^--file=", "", file_arg[1L])) else "tests/sim"
source(file.path(here, "qc-lib.R"))
# fail closed: every shard directory given must contribute a metrics row, or a missing artifact reads as a clean run
files <- lapply(dirs, list.files, pattern = "^qc-metrics-.*\\.csv$", full.names = TRUE)
empty <- dirs[lengths(files) == 0L]
if (length(empty)) {
  stop("no qc-metrics-*.csv in the shard director", if (length(empty) > 1L) "ies" else "y", ": ",
       paste(empty, collapse = ", "), call. = FALSE)
}
rows <- lapply(unlist(files), utils::read.csv, stringsAsFactors = FALSE, check.names = FALSE)
stopifnot(length(rows) > 0L)
# Publication needs an explicit verdict. The single-shard drift-issue job
# still needs the incomplete row to alert when the gate never ran.
if (length(dirs) > 1L) {
  drift <- which(basename(unlist(files)) == "qc-metrics-drift.csv")
  for (i in drift) {
    verdict <- rows[[i]][["gate_lavaan-drift"]]
    if (length(verdict) != 1L || !verdict %in% c("PASS", "FAIL")) {
      stop("missing or invalid gate_lavaan-drift in ", unlist(files)[i], call. = FALSE)
    }
  }
}
new <- qc_merge(rows)
hist <- if (!is.na(opt("--history")) && file.exists(opt("--history"))) {
  utils::read.csv(opt("--history"), stringsAsFactors = FALSE, check.names = FALSE)
}
al <- qc_alerts(new, hist, planted = "--planted" %in% args)
utils::write.csv(qc_append(hist, new), opt("--out"), row.names = FALSE, na = "")
# paste0("gate: ", character(0)) is "gate: ", not character(0): build each prefix only for a non-empty set, or a clean
# run writes a bare `gate: ` line and the workflow's final `grep -q '^gate: '` fails it.
lines <- c(if (length(al$gate_failures)) paste0("gate: ", al$gate_failures),
           if (length(al$env_changes)) paste0("env: ", al$env_changes),
           if (length(al$drift)) paste0("drift: ", al$drift))
writeLines(qc_clean(lines), opt("--alerts")) # one line per alert, whatever the values held
cat(sprintf("qc-collect: %d shard row(s), %d gate failure(s), %d environment change(s), %d lavaan drift item(s)\n",
            length(rows), length(al$gate_failures), length(al$env_changes), length(al$drift)))
