# Local full run: the local-only tier that hosted CI and CRAN no longer run.
#   tests/testthat/local-only-tests.txt  testthat files over ~300 s hosted (each starts with skip_unless_local())
#   tests/sim/gates-local-only.txt       simulation gates over ~300 s hosted (run-gates.R --local-only)
# Writes planning/local-full-runs/RECEIPT-<date>-<sha>.md (commit, list, pass counts, seconds) and exits 1 on any
# failure, error or missing result. Called by scripts/check-local-full.sh. Run from the package root.
# Options: --workers N (concurrent test files, default min(5, cores)), --tests-only, --gates-only, --dry-run (print the
# list, run nothing, write nothing), --gates-wait-file F [--gates-wait-pid PID] (start the gates only once F holds exit
# status 0, so a suite running at the same time finishes first; stop waiting when PID is gone), --receipt-dir DIR, --reuse-from RECEIPT.md (run nothing: verify that nothing between
# the receipt's commit and HEAD can change a local-only test or gate, then write a REUSED receipt for HEAD).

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


# --- Receipt reuse (docs-only releases) ------------------------------------------------------------------------------
# A receipt for an earlier commit stands for HEAD only when every changed path is on the allowed list below and no
# local-only test, helper or local-only gate script names it. Anything else (executable R, tests/sim, helpers, data, src,
# NAMESPACE, DESCRIPTION other than Version/Date, inst/, workflows) needs a fresh run. The reused receipt covers the
# local-only tier only; the rest of the suite still runs.
lf_reuse_docs_paths <- function(p) {
  grepl("^(vignettes|man|planning|pkgdown|docs)/", p) ||
    p %in% c("README.md", "NEWS.md", "CLAUDE.md", "CONTRIBUTING.md", ".STATUS", "_pkgdown.yml")
}

# Every argument is shell-quoted (system2 goes through a shell): a file name from a commit cannot inject a command.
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

# The simulation scripts the local-only gates run: run-gates.R, the shared libraries, the script of each local-only
# gate (results_prefix in gates.csv) and every tests/sim script those name as a string (the ones they source). Every
# script in tests/sim when a gate's script cannot be found.
lf_sim_files <- function(root) {
  sim <- file.path(root, "tests/sim")
  all <- list.files(sim, "\\.[rR]$", full.names = TRUE)
  shared <- all[grepl("(-lib|-common)\\.[rR]$", all) | basename(all) == "run-gates.R"]
  has <- file.exists(file.path(sim, c("gates-local-only.txt", "gates.csv")))
  ids <- if (has[1L]) lf_read_list(file.path(sim, "gates-local-only.txt")) else character()
  csv <- if (has[2L]) utils::read.csv(file.path(sim, "gates.csv"), stringsAsFactors = FALSE) else NULL
  prefixes <- if (is.null(csv)) character() else csv$results_prefix[match(ids, csv$gate)]
  scripts <- file.path(sim, paste0(prefixes, ".R"))
  if (!length(ids) || anyNA(prefixes) || !all(file.exists(scripts))) return(all)
  found <- unique(c(shared, scripts))
  repeat {
    # run-gates.R names every gate script, so it is not followed; the gate scripts and libraries are
    named <- unlist(lapply(found[basename(found) != "run-gates.R"], function(f) basename(lf_strings(f)$all)), use.names = FALSE)
    more <- setdiff(all[basename(all) %in% named], found)
    if (!length(more)) break
    found <- c(found, more)
  }
  found
}

# String constants of one file (the value of each literal, raw strings included), and the ones used where the file lists
# directories (list.files, dir, list.dirs, Sys.glob). A file that does not parse is read as text (the conservative side).
lf_strings <- function(f) {
  pd <- tryCatch(utils::getParseData(parse(f, keep.source = TRUE)), error = function(e) NULL)
  if (is.null(pd)) return(list(all = readLines(f, warn = FALSE), listing = readLines(f, warn = FALSE)))
  lit <- pd$text[pd$token == "STR_CONST"]
  strings <- vapply(lit, function(t) tryCatch(eval(parse(text = t)), error = function(e) t), character(1), USE.NAMES = FALSE)
  lists <- any(pd$token == "SYMBOL_FUNCTION_CALL" & pd$text %in% c("list.files", "dir", "list.dirs", "Sys.glob"))
  list(all = strings, listing = if (lists) strings else character())
}

# What the files that decide the local-only tier name: the local-only test files, helpers, setup files and the
# simulation scripts above.
lf_string_corpus <- function(root = ".", local_only_tests) {
  files <- c(file.path(root, "tests/testthat", local_only_tests),
             list.files(file.path(root, "tests/testthat"), "^(helper|setup).*\\.[rR]$", full.names = TRUE),
             lf_sim_files(root))
  parts <- lapply(files[file.exists(files)], lf_strings)
  list(all = unlist(lapply(parts, `[[`, "all"), use.names = FALSE),
       listing = unlist(lapply(parts, `[[`, "listing"), use.names = FALSE))
}

# A path is named when its file name is a string in the corpus (the whole string or its last path component). A doc path
# is also named when a file that lists directories names one of its directories, or an ancestor of it (a glob such as
# "vignettes/*.qmd" counts as "vignettes").
lf_referenced <- function(p, corpus, by_dir) {
  bn <- basename(p)
  named <- any(corpus$all == bn | endsWith(corpus$all, paste0("/", bn)))
  if (named || !by_dir) return(named)
  listed <- sub("/+$", "", sub("/?[^/]*[*?\\[].*$", "", corpus$listing))
  dirs <- character(); d <- dirname(p)
  while (d != ".") { dirs <- c(dirs, d, basename(d)); d <- dirname(d) }
  any(listed %in% dirs)
}

# TRUE when the R file parses to the same expressions before and after: only comments (roxygen lines) and layout changed.
lf_same_code <- function(from, to, path) {
  old <- lf_git(c("show", paste0(from, ":", path)))
  new <- lf_git(c("show", paste0(to, ":", path)))
  if (!old$ok || !new$ok) return(FALSE)
  same <- tryCatch(identical(parse(text = old$out, keep.source = FALSE), parse(text = new$out, keep.source = FALSE)),
                   error = function(e) FALSE)
  isTRUE(same)
}

# Lines a diff adds or removes in one path, headers dropped; NULL when git failed.
lf_diff_body <- function(from, to, path) {
  d <- lf_git(c("diff", "-U0", "--no-color", "--no-renames", from, to, "--", path))
  if (!d$ok) return(NULL)
  d$out[grepl("^[+-]", d$out) & !grepl("^(\\+\\+\\+|---) ", d$out)]
}

# Returns list(ok, files, reasons): files = every changed path with the rule that admitted it; reasons = why not ok.
lf_reuse_verdict <- function(from, to, local_only_tests, diff_body = lf_diff_body, same_code = lf_same_code,
                             corpus = lf_string_corpus(".", local_only_tests)) {
  ch <- lf_git(c("diff", "--name-only", "--no-renames", from, to))
  if (!ch$ok) return(list(ok = FALSE, files = character(), reasons = "git diff failed"))
  rule <- character()
  reasons <- character()
  for (p in ch$out[nzchar(ch$out)]) {
    is_r <- grepl("^R/[A-Za-z0-9._-]+\\.R$", p)
    docs <- lf_reuse_docs_paths(p)
    if ((docs || is_r) && lf_referenced(p, corpus, by_dir = docs)) {
      reasons <- c(reasons, sprintf("%s: named by a local-only test, helper or simulation script", p))
    } else if (docs) {
      rule[p] <- "docs"
    } else if (is_r) {
      if (same_code(from, to, p)) rule[p] <- "roxygen comments only"
      else reasons <- c(reasons, sprintf("%s: the code changed (not only comments)", p))
    } else if (identical(p, "DESCRIPTION")) {
      b <- diff_body(from, to, p)
      if (length(b) && all(grepl("^[+-](Version|Date): ", b))) rule[p] <- "Version/Date only"
      else reasons <- c(reasons, "DESCRIPTION: a line other than Version or Date changed")
    } else if (grepl("^tests/testthat/test-[^/]+\\.R$", p) && !(basename(p) %in% local_only_tests)) {
      rule[p] <- "test file outside the local-only tier"
    } else {
      reasons <- c(reasons, sprintf("%s: not an allowed path", p))
    }
  }
  list(ok = !length(reasons), files = rule, reasons = reasons)
}

# Reads commit and result from a receipt written by lf_receipt(). Only a full GREEN run counts: a receipt with a
# section that was not run, or a dirty one, is not.
lf_read_receipt <- function(path) {
  x <- readLines(path, warn = FALSE)
  sha <- sub("^- Commit: `([0-9a-f]{40})`.*$", "\\1", grep("^- Commit: `[0-9a-f]{40}`", x, value = TRUE))
  list(sha = if (length(sha)) sha[[1L]] else NA_character_,
       green = any(x == "- **Result: GREEN**") && !any(x == "(not run)"),
       reused = any(grepl("^- Reused from", x)))
}

lf_reuse_receipt <- function(path, head, src_path, src_sha, verdict) {
  rows <- if (length(verdict$files)) paste0("| ", names(verdict$files), " | ", unname(verdict$files), " |") else "| (none) | no changed path |"
  writeLines(c(
    sprintf("# Local full-run receipt (REUSED): %s", substr(head, 1, 12)), "",
    sprintf("- Commit: `%s`", head),
    sprintf("- Reused from `%s` (commit `%s`): every path changed since then is on the allowed list; nothing was re-run", basename(src_path), src_sha),
    sprintf("- Date: %s", format(Sys.time(), "%F %T")),
    "- **Result: GREEN**", "", "## Paths changed since the reused receipt", "",
    "| path | rule |", "|---|---|", rows, "",
    "This receipt covers the local-only tier only (local-only testthat files and gates). The rest of the suite is run",
    "separately for HEAD (`scripts/check-local.sh --full-tests --exclude-local-only`)."), path)
}

lf_receipt <- function(path, sha, dirty, tests, gates, started, finished) {
  tbl <- function(d, cols) c(paste0("| ", paste(cols, collapse = " | "), " |"), paste0("|", strrep("---|", length(cols))),
    apply(d[, cols, drop = FALSE], 1, function(r) paste0("| ", paste(r, collapse = " | "), " |")))
  all_ok <- nrow(tests) > 0 && nrow(gates) > 0 && all(tests$ok) && all(gates$ok)
  partial <- !nrow(tests) || !nrow(gates)
  writeLines(c(
    sprintf("# Local full-run receipt: %s", substr(sha, 1, 12)),
    "", sprintf("- Commit: `%s`%s", sha, if (dirty) " (WORKING TREE DIRTY: not valid for a release)" else ""),
    sprintf("- Started: %s, finished: %s, total %.0f s", format(started, "%F %T"), format(finished, "%F %T"),
            as.numeric(difftime(finished, started, units = "secs"))),
    sprintf("- Machine: %s, %d cores, R %s", Sys.info()[["nodename"]], parallel::detectCores(), getRversion()),
    sprintf("- **Result: %s**", if (partial && all(tests$ok) && all(gates$ok)) "PARTIAL (tests or gates not run): not a release receipt"
            else if (all_ok && !dirty) "GREEN" else if (all_ok) "green but dirty tree" else "RED"),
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
  if ("--reuse-from" %in% a) {
    src_path <- opt("--reuse-from", NA_character_)
    stopifnot(!is.na(src_path), file.exists(src_path))
    head <- system2("git", c("rev-parse", "HEAD"), stdout = TRUE)
    if (lf_tree_dirty()) {
      cat("reuse refused: working tree dirty (tracked changes, or untracked files other than receipts)\n"); quit(status = 1L)
    }
    src <- lf_read_receipt(src_path)
    why <- character()
    if (is.na(src$sha)) why <- c(why, "the receipt names no commit")
    if (!src$green) why <- c(why, "the receipt is not GREEN")
    if (src$reused) why <- c(why, "the receipt is itself a reused one (reuse only from a real run)")
    if (identical(src$sha, head)) why <- c(why, "the receipt is for HEAD itself: nothing to reuse")
    if (!is.na(src$sha) && system2("git", c("merge-base", "--is-ancestor", src$sha, head)) != 0L) why <- c(why, "the receipt's commit is not an ancestor of HEAD")
    if (!length(why)) {
      v <- lf_reuse_verdict(src$sha, head, basename(lf_read_list("tests/testthat/local-only-tests.txt")))
      why <- v$reasons
    }
    if (length(why)) { cat("reuse refused:\n", paste0("  - ", why, "\n"), sep = ""); quit(status = 1L) }
    rdir <- opt("--receipt-dir", "planning/local-full-runs"); dir.create(rdir, showWarnings = FALSE, recursive = TRUE)
    rp <- file.path(rdir, sprintf("RECEIPT-%s-%s-reused.md", format(Sys.Date()), substr(head, 1, 10)))
    lf_reuse_receipt(rp, head, src_path, src$sha, v)
    cat(sprintf("reused %s for %s (%d changed path(s))\nreceipt: %s\nLOCAL FULL RUN: GREEN (REUSED)\n", basename(src_path), substr(head, 1, 10), length(v$files), rp))
    quit(status = 0L)
  }
  Sys.setenv(NOT_CRAN = "true"); Sys.unsetenv("CI")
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
  rdir <- opt("--receipt-dir", "planning/local-full-runs"); dir.create(rdir, showWarnings = FALSE, recursive = TRUE)
  rp <- file.path(rdir, sprintf("RECEIPT-%s-%s.md", format(Sys.Date()), substr(sha, 1, 10)))
  lf_receipt(rp, sha, dirty, tests, gres, started, finished)
  cat(sprintf("\nreceipt: %s\nlogs: %s\n", rp, work))
  ok <- (!nrow(tests) || all(tests$ok)) && (!nrow(gres) || all(gres$ok))
  if (!ok) { cat("LOCAL FULL RUN: RED\n"); quit(status = 1L) }
  cat("LOCAL FULL RUN: GREEN\n")
}
