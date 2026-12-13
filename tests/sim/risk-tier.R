# Called by scripts/risk-tier.sh with NUL paths, body and base manifest.
options(warn = 2)
# Exits 1 when the PR is high-risk and its checklist is incomplete; prints what to add.
args <- commandArgs(trailingOnly = TRUE)
file_arg <- grep("^--file=", commandArgs(FALSE), value = TRUE)
here <- if (length(file_arg)) dirname(sub("^--file=", "", file_arg[1L])) else "tests/sim"
source(file.path(here, "risk-lib.R"))
changed <- risk_paths(args[1L])
body <- paste(readLines(args[2L], warn = FALSE), collapse = "\n")
files <- union(risk_manifest(args[3L]), risk_manifest(file.path(here, "risk-files.txt")))
res <- risk_check(changed, files, body, Sys.getenv("HEAD_REF"), Sys.getenv("BASE_REF"),
                  Sys.getenv("HEAD_REPO_ID"), Sys.getenv("BASE_REPO_ID"))
if (!res$high) {
  cat("risk-tier: low risk (no optimizer file changed, or a release PR); no checklist needed\n")
  quit(status = 0L)
}
cat("risk-tier: HIGH risk; optimizer files changed:\n", paste0("  ", res$files, "\n"), sep = "")
if (!length(res$missing)) {
  cat("risk-tier: the admission checklist is complete\n")
  quit(status = 0L)
}
cat("risk-tier: the PR body needs a line for each of these admission checks, ticked ('- [x] N. ...') or\n",
    "'- [ ] N. n/a: <reason>':\n", sep = "")
for (n in res$missing) cat(sprintf("  %d. %s\n", n, risk_items[n]))
quit(status = 1L)
