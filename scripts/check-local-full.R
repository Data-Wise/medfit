# Local full run: the local-only tier that hosted CI and CRAN no longer run.
#   tests/testthat/local-only-tests.txt  testthat files over ~300 s hosted (each starts with skip_unless_local())
#   tests/sim/gates-local-only.txt       simulation gates over ~300 s hosted (run-gates.R --local-only)
# Writes planning/local-full-runs/RECEIPT-<date>-<sha>.md (commit, list, pass counts, seconds) and exits 1 on any
# failure, error or missing result. Called by scripts/check-local-full.sh. Run from the package root.
# Options: --workers N (concurrent test files, default min(5, cores)), --tests-only, --gates-only, --dry-run (print the
# list, run nothing, write nothing), --gates-wait-file F [--gates-wait-pid PID] (start the gates only once F holds exit
# status 0, so a suite running at the same time finishes first; stop waiting when PID is gone), --receipt-dir DIR.

lf_read_list <- function(path) {
  x <- trimws(sub("#.*$", "", readLines(path, warn = FALSE)))
  x[nzchar(x)]
}

# One test file in its own R process; returns one row of counts and seconds.
lf_run_test_file <- function(f, out_dir) {
  out <- file.path(out_dir, paste0(sub("\\.R$", "", f), ".csv"))
  log <- file.path(out_dir, paste0(sub("\\.R$", "", f), ".log"))
  code <- paste(
    "suppressMessages(devtools::load_all(quiet = TRUE))",
    sprintf("r <- as.data.frame(testthat::test_file('tests/testthat/%s', reporter = 'summary', stop_on_failure = FALSE))", f),
    paste0("write.csv(data.frame(tests = nrow(r), expectations = sum(r$nb), failed = sum(r$failed), errors = sum(r$error), ",
           "skipped = sum(r$skipped), warnings = sum(r$warning), seconds = sum(r$real)), '", out, "', row.names = FALSE)"),
    sep = "\n")
  t0 <- Sys.time()
  status <- system2("Rscript", c("-e", shQuote(code)), stdout = log, stderr = log)
  secs <- as.numeric(difftime(Sys.time(), t0, units = "secs"))
  if (file.exists(out)) {
    d <- utils::read.csv(out)
    d$seconds <- secs
  } else {
    d <- data.frame(tests = NA, expectations = NA, failed = NA, errors = NA, skipped = NA, warnings = NA, seconds = secs)
  }
  d$file <- f; d$exit <- status
  d$ok <- identical(status, 0L) && !is.na(d$tests) && d$failed == 0 && d$errors == 0 && d$expectations > 0 &&
    d$skipped < d$tests
  d
}

lf_run_gate <- function(g, log_dir) {
  log <- file.path(log_dir, paste0("gate-", g, ".log"))
  t0 <- Sys.time()
  status <- system2("Rscript", c("tests/sim/run-gates.R", "--sim", "--local-only", "--only", g), stdout = log, stderr = log)
  secs <- as.numeric(difftime(Sys.time(), t0, units = "secs"))
  txt <- readLines(log, warn = FALSE)
  overall <- grep("^OVERALL:", txt, value = TRUE)
  data.frame(gate = g, seconds = secs, exit = status, verdict = if (length(overall)) overall[length(overall)] else "no OVERALL line",
             ok = identical(status, 0L) && length(overall) > 0 && grepl("^OVERALL: PASS", overall[length(overall)]))
}


# --- Helpers ----------------------------------------------------------------------------------------------------------
# Every argument is shell-quoted (system2 goes through a shell).
lf_git <- function(args) {
  out <- suppressWarnings(system2("git", shQuote(args), stdout = TRUE, stderr = TRUE))
  st <- attr(out, "status")
  list(out = as.character(out), ok = is.null(st) || identical(st, 0L))
}

# Tracked changes and untracked files that are not receipts: either can change what a test or a gate loads.
lf_tree_dirty <- function() {
  x <- lf_git(c("status", "--porcelain", "--untracked-files=all"))
  !x$ok || any(!grepl("^\\?\\? planning/local-full-runs/", x$out) & nzchar(x$out))
}

# Tracked files only: a run writes untracked results (tests/sim/results), so the end-of-run check ignores them.
lf_tracked_dirty <- function() {
  x <- lf_git(c("status", "--porcelain", "--untracked-files=no"))
  !x$ok || any(nzchar(x$out))
}

# The ordinary suite's result, read from the output of `check-local.sh --full-tests --exclude-local-only`, which names its
# run log. Anything missing or different from a passing run of this commit in that mode is not ok.
lf_suite <- function(out_log, sha) {
  bad <- function(why) list(ok = FALSE, text = why)
  if (!file.exists(out_log)) return(bad("no suite output"))
  run_log <- sub("^check-local: .*, log: ", "", grep("^check-local: .*, log: ", readLines(out_log, warn = FALSE), value = TRUE))
  if (length(run_log) != 1L || !file.exists(run_log)) return(bad("no suite run log"))
  x <- readLines(run_log, warn = FALSE)
  one <- function(pattern) {
    hit <- grep(pattern, x, value = TRUE)
    if (length(hit) == 1L) hit else ""
  }
  totals <- one("^test_totals ")
  if (!nzchar(totals)) return(bad("no single test_totals line"))
  count <- function(key) as.numeric(sub(paste0("^.* ", key, "=([0-9]+).*$"), "\\1", totals))
  # source_eligible=yes: check-local.sh ran from this checkout, serially, clean at the same commit and tree throughout.
  ok <- nzchar(one("^run finish .* status=passed exit=0$")) && nzchar(one("^run start .* mode=--full-tests ")) &&
    startsWith(one("^commit="), paste0("commit=", sha, " ")) && endsWith(one("^commit="), " source_state=clean") &&
    startsWith(one("^source_end "), paste0("source_end commit=", sha, " ")) &&
    endsWith(one("^source_end "), " source_eligible=yes") &&
    identical(one("^exclude_local_only="), "exclude_local_only=yes") &&
    isTRUE(count("files") > 0) && isTRUE(count("passed") > 0) && isTRUE(count("failed") == 0) &&
    isTRUE(count("errors") == 0)
  list(ok = ok, text = totals)
}

# testthat passes a new snapshot outside CI, and a personal ignore rule can hide it from git status.
lf_new_snapshots <- function() {
  x <- lf_git(c("ls-files", "--others", "--", "tests/testthat/_snaps"))
  !x$ok || any(nzchar(x$out))
}

lf_receipt <- function(path, sha, dirty, tests, gates, started, finished, suite = NULL, tree = NA_character_) {
  tbl <- function(d, cols) c(paste0("| ", paste(cols, collapse = " | "), " |"), paste0("|", strrep("---|", length(cols))),
    apply(d[, cols, drop = FALSE], 1, function(r) paste0("| ", paste(r, collapse = " | "), " |")))
  items_ok <- all(tests$ok) && all(gates$ok) && (is.null(suite) || isTRUE(suite$ok))
  partial <- !nrow(tests) || !nrow(gates) || is.null(suite)
  writeLines(c(
    sprintf("# Local full-run receipt: %s", substr(sha, 1, 12)),
    "", sprintf("- Commit: `%s`%s", sha, if (dirty) " (WORKING TREE DIRTY: not valid for a release)" else ""),
    sprintf("- Tree: `%s`", tree),
    sprintf("- Started: %s, finished: %s, total %.0f s", format(started, "%F %T"), format(finished, "%F %T"),
            as.numeric(difftime(finished, started, units = "secs"))),
    sprintf("- Machine: %s, %d cores, R %s", Sys.info()[["nodename"]], parallel::detectCores(), getRversion()),
    sprintf("- **Result: %s**", if (!items_ok) "RED"
            else if (partial) "PARTIAL (suite, tests or gates not run): not a release receipt"
            else if (dirty) "green but dirty tree" else "GREEN"),
    "", "## Ordinary suite (check-local.sh --full-tests --exclude-local-only)", "",
    if (is.null(suite)) "(not run)" else sprintf("%s: `%s`", if (isTRUE(suite$ok)) "ok" else "FAIL", suite$text),
    "", "## Local-only testthat files (tests/testthat/local-only-tests.txt)", "",
    if (nrow(tests)) tbl(transform(tests, seconds = round(seconds), ok = ifelse(ok, "ok", "FAIL")),
      c("file", "tests", "expectations", "failed", "errors", "skipped", "seconds", "ok")) else "(not run)",
    "", "## Local-only gates (tests/sim/gates-local-only.txt)", "",
    if (nrow(gates)) tbl(transform(gates, seconds = round(seconds), ok = ifelse(ok, "ok", "FAIL")),
      c("gate", "verdict", "seconds", "ok")) else "(not run)", ""), path)
}

if (sys.nframe() == 0L) {
  a <- commandArgs(trailingOnly = TRUE)
  opt <- function(f, d) { i <- match(f, a); if (is.na(i) || i == length(a)) d else a[i + 1L] }
  stopifnot(file.exists("DESCRIPTION"), file.exists("tests/testthat/local-only-tests.txt"))
  files <- if ("--gates-only" %in% a) character() else lf_read_list("tests/testthat/local-only-tests.txt")
  gates <- if ("--tests-only" %in% a) character() else lf_read_list("tests/sim/gates-local-only.txt")
  cat(sprintf("local-only tier: %d test file(s), %d gate(s)\n", length(files), length(gates)))
  cat(paste0("  test ", files, "\n"), paste0("  gate ", gates, "\n"), sep = "")
  if ("--dry-run" %in% a) quit(status = 0L)
  workers <- as.integer(opt("--workers", min(5L, parallel::detectCores())))
  sha <- system2("git", c("rev-parse", "HEAD"), stdout = TRUE)
  dirty <- lf_tree_dirty()
  work <- file.path(Sys.getenv("TMPDIR", "/tmp"), paste0("medfit-local-full-", substr(sha, 1, 10))); dir.create(work, showWarnings = FALSE)
  started <- Sys.time()
  tests <- if (length(files)) do.call(rbind, parallel::mclapply(files, lf_run_test_file, out_dir = work, mc.cores = workers,
                                                               mc.preschedule = FALSE)) else data.frame()
  if (nrow(tests)) { cat("\ntestthat:\n"); print(tests[, c("file", "tests", "expectations", "failed", "errors", "skipped", "seconds", "ok")]) }
  wf <- opt("--gates-wait-file", NA_character_)
  wpid <- opt("--gates-wait-pid", NA_character_)
  if (!is.na(wpid) && !grepl("^[0-9]+$", wpid)) stop("--gates-wait-pid must be a process id")
  if (!is.na(wf) && length(gates)) {
    cat(sprintf("waiting for %s before the gates\n", wf))
    alive <- function() is.na(wpid) || system2("kill", c("-0", wpid), stdout = FALSE, stderr = FALSE) == 0L
    waited <- 0
    while (!file.exists(wf) && alive() && waited < 7200) { Sys.sleep(2); waited <- waited + 2 }
    suite_rc <- if (file.exists(wf)) trimws(paste(readLines(wf, warn = FALSE), collapse = "")) else ""
    if (!identical(suite_rc, "0")) {
      cat(sprintf("gates not started: the suite did not finish green (exit file: '%s')\n", suite_rc)); quit(status = 1L)
    }
  }
  # the gate scripts parallelize inside (detectCores() - 1), so the gates run one after another
  gres <- if (length(gates)) do.call(rbind, lapply(gates, function(g) { r <- lf_run_gate(g, work); cat(sprintf("gate %s: %s (%.0f s)\n", g, r$verdict, r$seconds)); r })) else data.frame()
  finished <- Sys.time()
  # a tracked file or the commit changed during the run: the result no longer belongs to the commit it names
  if (lf_tracked_dirty() || lf_new_snapshots() || !identical(sha, lf_git(c("rev-parse", "HEAD"))$out)) dirty <- TRUE
  sl <- opt("--suite-log", NA_character_)
  suite <- if (!is.na(sl)) lf_suite(sl, sha)
  tree <- lf_git(c("rev-parse", paste0(sha, "^{tree}")))$out
  rdir <- opt("--receipt-dir", "planning/local-full-runs"); dir.create(rdir, showWarnings = FALSE, recursive = TRUE)
  rp <- file.path(rdir, sprintf("RECEIPT-%s-%s.md", format(Sys.Date()), substr(sha, 1, 10)))
  lf_receipt(rp, sha, dirty, tests, gres, started, finished, suite, tree)
  cat(sprintf("\nreceipt: %s\nlogs: %s\n", rp, work))
  ok <- (!nrow(tests) || all(tests$ok)) && (!nrow(gres) || all(gres$ok)) && (is.null(suite) || isTRUE(suite$ok))
  if (!ok) { cat("LOCAL FULL RUN: RED\n"); quit(status = 1L) }
  if (dirty) cat("the tree is not clean: the receipt is not valid for a release\n")
  cat(if (is.null(suite)) "LOCAL-ONLY TIER: GREEN (without the ordinary suite, not a release receipt)\n" else "LOCAL FULL RUN: GREEN\n")
}
