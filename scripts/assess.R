# assess(): build the package from this checkout and assess the tarball the way CRAN would, from an R session.
#   source("scripts/assess.R"); assess()
# Arguments are passed to scripts/assess.sh: assess("--offline"), assess("--skip-suggests-only"),
# assess("--keep-going"). Output streams live; the return value (invisible) is a list with `ok`, `status`, the
# per-phase `results` data frame (phase, verdict, seconds, detail) and `run_dir` (logs, 00check.log files).
# Needs a POSIX shell, git and R on the PATH. The checkout is never modified.
assess <- function(..., root = ".") {
  root <- normalizePath(root, mustWork = TRUE)
  sh <- file.path(root, "scripts", "assess.sh")
  if (!file.exists(sh)) stop("scripts/assess.sh not found under ", root, call. = FALSE)
  run_dir <- tempfile("assess-run-")
  old <- Sys.getenv("ASSESS_RUN_DIR", unset = NA)
  Sys.setenv(ASSESS_RUN_DIR = run_dir)
  on.exit(if (is.na(old)) Sys.unsetenv("ASSESS_RUN_DIR") else Sys.setenv(ASSESS_RUN_DIR = old), add = TRUE)
  status <- system2("sh", c(shQuote(sh), as.character(c(...))), stdout = "", stderr = "")
  result_path <- file.path(run_dir, "result.tsv")
  results <- if (file.exists(result_path)) utils::read.delim(result_path, stringsAsFactors = FALSE) else NULL
  invisible(structure(
    list(ok = identical(as.integer(status), 0L), status = status, results = results, run_dir = run_dir),
    class = "assess"
  ))
}

print.assess <- function(x, ...) {
  cat("assess:", if (x$ok) "PASS" else "FAIL", "(exit", x$status, "), logs in", x$run_dir, "\n")
  if (!is.null(x$results)) print(x$results[, c("phase", "verdict", "seconds", "detail")], row.names = FALSE)
  invisible(x)
}
