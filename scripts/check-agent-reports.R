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

# Only equal-length replacements of plain descriptions can preserve QA.
plain_edit <- function(source, head, path) {
  before <- git("cat-file", "blob", paste0(source, ":", path))
  after <- git("cat-file", "blob", paste0(head, ":", path))
  if (length(before) != length(after)) return(FALSE)
  changed <- which(before != after)
  if (!length(changed)) return(FALSE)
  plain <- function(x) {
    roxy <- grepl("^\\s*#'", x)
    group <- cumsum(c(TRUE, diff(roxy) != 0))
    all(roxy[changed]) &&
      all(grepl("^\\s*#' +[[:alnum:]][[:alnum:] .,()-]*$", x[changed])) &&
      !any(grepl("[@\\\\\x60]", x[group %in% group[changed]]))
  }
  plain(before) && plain(after) &&
    identical(parse(text = before, keep.source = FALSE), parse(text = after, keep.source = FALSE))
}

# Whole-blob text check for the guide. Fail closed: TRUE only for a complete, NUL-free, valid UTF-8 blob
# of at most 16 MiB. cat-file reads raw bytes, so .gitattributes and diff drivers cannot change the answer.
text_blob <- function(oid, path) {
  if (!sha(oid) || !identical(path, "scripts/README.md")) return(FALSE)
  cap <- 16L * 1024L * 1024L
  con <- tryCatch(pipe(paste0("git cat-file blob ", oid, ":", path), "rb"),
                  error = function(e) NULL, warning = function(w) NULL)
  if (is.null(con)) return(FALSE)
  bytes <- tryCatch(readBin(con, "raw", cap + 1L), error = function(e) NULL, warning = function(w) NULL)
  status <- tryCatch(close(con), error = function(e) 1L, warning = function(w) 1L)
  !is.null(bytes) && (is.null(status) || identical(as.integer(status), 0L)) &&
    length(bytes) <= cap && !any(bytes == as.raw(0L)) && validUTF8(rawToChar(bytes))
}

qa_stale <- function(source, head) {
  # Both arguments are validated full commit IDs. Keep raw paths until split.
  cmd <- paste("git diff --no-ext-diff --no-renames --raw -z", source, head, "--")
  con <- pipe(cmd, "rb")
  bytes <- readBin(con, "raw", 16L * 1024L * 1024L)
  status <- close(con)
  if (!is.null(status) && status != 0L) fail("diff failed")
  if (!length(bytes)) return(FALSE)
  end <- which(bytes == as.raw(0))
  if (length(bytes) >= 16777216L || length(end) %% 2L != 0L || utils::tail(end, 1L) != length(bytes)) fail("bad diff")
  start <- c(1L, end[-length(end)] + 1L)
  field <- function(i) rawToChar(bytes[start[i]:(end[i] - 1L)])
  for (i in seq.int(1L, length(end), 2L)) {
    path <- field(i + 1L)
    if (!validUTF8(path) || grepl("[[:cntrl:]]", path)) return(TRUE)
    # Skip only in-place text edits to the guide. Keep scanning mixed diffs.
    if (identical(path, "scripts/README.md") &&
          grepl("^:100644 100644 [[:xdigit:]]+ [[:xdigit:]]+ M$", field(i))) {
      # Both entire blobs must be text; a binary or unreadable side falls through to invalidation.
      if (text_blob(source, path) && text_blob(head, path)) next
    }
    if (grepl("^(R|src|data|tests|scripts|inst|man|vignettes|[.]github|renv)/", path) ||
          path %in% c("DESCRIPTION", "NAMESPACE", ".Rprofile", ".Renviron", "renv.lock", ".Rbuildignore") ||
          grepl("(^|/)(configure|Makevars)", path)) {
      if (!grepl("^R/[^/]+[.][Rr]$", path) ||
            !grepl("^:100644 100644 [[:xdigit:]]+ [[:xdigit:]]+ M$", field(i)) ||
            !plain_edit(source, head, path)) return(TRUE)
    }
  }
  FALSE
}

# Tier rule (gates final, implementation runs). Recompute the path and content triggers of the tier-2 rule from
# the diff of the checked commit against its merge base with origin/dev (this script has no other base notion).
# The mock-signature and bundle triggers need judgment and are not recomputed. Fail closed: any git problem, or a
# path git had to quote, is a trigger.
# A release bump edits DESCRIPTION's Version (and Date) line only. Fail closed: anything else, a mode change included,
# keeps the trigger.
version_only <- function(base, source) {
  tryCatch({
    raw <- git("diff", "--no-ext-diff", "--no-renames", "--raw", "--abbrev=40", base, source, "--", "DESCRIPTION")
    if (length(raw) != 1L || !grepl("^:100644 100644 [0-9a-f]+ [0-9a-f]+ M\tDESCRIPTION$", raw)) return(FALSE)
    text <- lapply(c(base, source), function(rev) git("cat-file", "blob", paste0(rev, ":DESCRIPTION")))
    version <- "^Version: [0-9]+([.-][0-9]+)+$"
    date <- "^Date: [0-9]{4}-[0-9]{2}-[0-9]{2}$"
    if (any(vapply(text, function(x) sum(grepl("^Version:", x)) != 1L || sum(grepl(version, x)) != 1L, NA))) return(FALSE)
    same <- lapply(text, function(x) sub(date, "\001Date", sub(version, "\001Version", x)))
    identical(same[[1]], same[[2]])
  }, error = function(e) FALSE)
}

tier_triggers <- function(source) {
  tryCatch({
    base <- git("merge-base", "origin/dev", source)[1]
    if (!sha(base)) fail("no base")
    revs <- c(base, source)
    risk <- unlist(lapply(revs, function(rev) {
      path <- "tests/sim/risk-files.txt"
      if (!length(git("ls-tree", "--name-only", rev, "--", path))) return(character())
      trimws(git("cat-file", "blob", paste0(rev, ":", path)))
    }))
    changed <- git("-c", "core.quotepath=off", "diff", "--no-renames", "--name-only", paste0(base, "..", source))
    if ("DESCRIPTION" %in% changed && version_only(base, source)) changed[changed == "DESCRIPTION"] <- "version bump"
    patterns <- c("^R/sem-.*[.][Rr]$", "^R/classes.*[.][Rr]$", "^tests/sim/", "^(DESCRIPTION|NAMESPACE)$",
                  "^tests/testthat[.]R$", "^tests/testthat/local-only-tests[.]txt$",
                  "^tests/testthat/helper.*[.][Rr]$", "^tests/testthat/setup.*[.][Rr]$",
                  "^planning/specs/CRITERIA-.*[.]csv$")
    # An empty diff is no evidence for tier 1: after a merge the checked commit is its own merge base.
    empty <- !any(nzchar(changed))
    by_path <- changed[nzchar(changed) &
                         (grepl('^"', changed) | changed %in% risk[nzchar(risk)] |
                            Reduce(`|`, lapply(patterns, grepl, x = changed)))]
    # git -G takes a POSIX regex: the paren is escaped, or git exits 128 with empty output. --text keeps a file
    # with a -diff attribute (treated as binary) in the search.
    by_content <- git("diff", "--no-renames", "--text", "-G", "medfit_(error|warning|message)_|S7::new_class\\(",
                      "--name-only", paste0(base, "..", source), "--", "R")
    c(if (empty) "empty diff", if (length(by_path)) paste("path", by_path),
      if (length(by_content)) paste("content", by_content))
  }, error = function(e) NA_character_)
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
  if (stage == "gates" && kind == "implementation") {
    tier <- grep("^\\s*Tier\\s*:", x, ignore.case = TRUE, value = TRUE)
    if (length(tier) != 1L || !grepl("^Tier: [12]$", tier)) fail("invalid tier")
    triggers <- grep("^\\s*Tier triggers\\s*:", x, ignore.case = TRUE, value = TRUE)
    if (length(triggers) != 1L || !grepl("^Tier triggers: [^ ].*$", triggers)) fail("invalid tier triggers")
    if (tier == "Tier: 1") {
      hits <- tier_triggers(source)
      if (anyNA(hits)) fail("Tier: 1 but the triggers could not be recomputed (git error counts as tier 2)")
      if (length(hits)) {
        fail("Tier: 1 conflicts with trigger ", paste(utils::head(hits, 5L), collapse = ", "), "; tier 2 required")
      }
    }
  }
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
