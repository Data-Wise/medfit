#!/usr/bin/env Rscript
# Advisory only. Run from the worktree root with Rscript --vanilla.
options(warn = 2)
args <- commandArgs(TRUE)
fail <- function(...) stop(..., call. = FALSE)
if (length(args) != 4L) fail("usage: TASK implementation|docs-only yes|no HEAD")
task <- args[1]
kind <- args[2]
docs <- args[3]
tip <- args[4]
sha <- function(x) grepl("^[0-9a-f]{40}$", x)
if (!grepl("^[A-Za-z0-9_-][A-Za-z0-9._-]*$", task) ||
      !kind %in% c("implementation", "docs-only") || !docs %in% c("yes", "no") ||
      (kind == "docs-only" && docs != "yes") || !sha(tip)) fail("Invalid run scope")
Sys.setenv(GIT_OPTIONAL_LOCKS = "0", GIT_NO_REPLACE_OBJECTS = "1")
git <- function(...) {
  out <- suppressWarnings(system2("git", shQuote(c(...)), stdout = TRUE))
  if (!is.null(attr(out, "status"))) fail("Git failed")
  out
}
clean <- function() {
  if (!identical(git("rev-parse", "HEAD"), tip) || length(git("status", "--porcelain", "-uall")) ||
        nzchar(paste(git("rev-parse", "--show-prefix"), collapse = ""))) fail("Wrong HEAD, dirty tree or wrong root")
}

qa_stale <- function(source, head) {
  length(git("diff", "--no-renames", "--name-only", source, head, "--",
             "R", "src", "data", "tests", "DESCRIPTION", "NAMESPACE")) > 0L
}

stages <- c(if (kind == "implementation") c("implementer", "qa"), if (docs == "yes") "docs", "gates")
check <- function(stage) {
  path <- file.path("_agents_workspace", task, paste0(stage, ".md"))
  if (!file.exists(path) || any(nzchar(Sys.readlink(c("_agents_workspace", dirname(path), path))))) {
    fail("missing or linked report")
  }
  x <- readLines(path, warn = FALSE)
  field <- function(key) grep(paste0("^\\s*", key, "\\s*:"), x, ignore.case = TRUE)
  n <- length(x)
  if (!identical(field("Verdict"), n) || x[n] != "Verdict: PASS") fail("invalid verdict")
  if (n < 2L || !identical(field("Source"), n - 1L) || !grepl("^Source: [0-9a-f]{40}$", x[n - 1L])) {
    fail("invalid source")
  }
  mode <- field("Mode")
  if (stage == "gates") {
    if (length(mode) != 1L || x[mode] != "Mode: final") fail("final mode required")
  } else if (length(mode)) {
    fail("unexpected mode")
  }
  source <- substring(x[n - 1L], 9L)
  if (!identical(git("cat-file", "-t", source), "commit")) fail("invalid commit")
  git("merge-base", "--is-ancestor", source, tip)
  if (stage %in% c("docs", "gates") && source != tip) fail("exact HEAD required")
  if (stage == "qa" && qa_stale(source, tip)) fail("QA inputs changed")
}
clean()
for (i in seq_along(stages)) {
  tryCatch(check(stages[i]), error = function(e) {
    scope <- paste(stages[i:length(stages)], collapse = ", ")
    fail(stages[i], ": ", conditionMessage(e), ". Rerun ", scope, " at ", tip)
  })
}
clean()
cat(tip, "Reports current for this SHA. Test execution unverified.\n")
