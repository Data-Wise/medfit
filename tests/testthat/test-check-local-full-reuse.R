# The receipt-reuse rule of scripts/check-local-full.R: a receipt for an earlier commit stands for HEAD only when every
# changed path is on the allowed list. Each refusal is a planted defect the rule must catch. Skips when the scripts
# directory is absent (installed or built package).

script <- testthat::test_path("..", "..", "scripts", "check-local-full.R")
testthat::skip_if_not(file.exists(script), "scripts/ is not available (installed or built package)")
lf <- new.env()
sys.source(script, envir = lf)

git <- function(dir, ...) {
  args <- c("-C", shQuote(dir), "-c", "user.name=t", "-c", "user.email=t@example.org", ...)
  invisible(system2("git", args, stdout = TRUE, stderr = TRUE))
}

put <- function(d, path, lines) writeLines(lines, file.path(d, path))

make_repo <- function() {
  d <- withr::local_tempdir(.local_envir = parent.frame())
  for (sub in c("R", "tests/testthat", "tests/sim", "vignettes", "planning")) {
    dir.create(file.path(d, sub), recursive = TRUE)
  }
  put(d, "DESCRIPTION", c("Package: x", "Version: 0.1.0", "Date: 2026-01-01", "Imports: a"))
  put(d, "R/f.R", c("#' Title", "#' @export", "f <- function() 1"))
  put(d, "tests/testthat/test-quick.R", "test_that('a', expect_true(TRUE))")
  put(d, "tests/testthat/test-heavy.R",
      c("skip_unless_local()", "readLines('vignettes/gpa.qmd')", "readLines('R/g.R')",
        "# vignettes/b.qmd in a comment"))
  put(d, "vignettes/gpa.qmd", "old")
  put(d, "vignettes/b.qmd", "old")
  put(d, "R/g.R", c("#' G", "g <- function() 1"))
  put(d, "tests/testthat/helper-x.R", "helper <- 1")
  put(d, "tests/sim/gate.R", "g <- 1")
  put(d, "vignettes/a.qmd", "old")
  put(d, "NEWS.md", "old")
  git(d, "init", "-q")
  git(d, "add", "-A")
  git(d, "commit", "-qm", "base")
  d
}

verdict_after <- function(edit) {
  d <- make_repo()
  from <- git(d, "rev-parse", "HEAD")
  edit(d)
  git(d, "add", "-A")
  git(d, "commit", "-qm", "change")
  withr::with_dir(d, lf$lf_reuse_verdict(from, git(d, "rev-parse", "HEAD"), "test-heavy.R",
                                         corpus = lf$lf_string_corpus(d, "test-heavy.R")))
}

test_that("docs, roxygen-only R, Version/Date and non-local-only test files are reusable", {
  v <- verdict_after(function(d) {
    put(d, "vignettes/a.qmd", "new")
    put(d, "NEWS.md", "new")
    put(d, "R/f.R", c("#' A different title", "#' @export", "f <- function() 1"))
    put(d, "DESCRIPTION", c("Package: x", "Version: 0.1.1", "Date: 2026-02-02", "Imports: a"))
    put(d, "tests/testthat/test-quick.R", "test_that('a', expect_true(TRUE)) # edited")
  })
  expect_true(v$ok)
  expected <- c("vignettes/a.qmd", "NEWS.md", "R/f.R", "DESCRIPTION", "tests/testthat/test-quick.R")
  expect_identical(sort(names(v$files)), sort(expected))
})

test_that("a planted executable change, dependency, helper, gate or local-only test refuses the reuse", {
  refused <- function(path, lines) !verdict_after(function(d) put(d, path, lines))$ok
  expect_true(refused("R/f.R", c("#' Title", "#' @export", "f <- function() 2")))
  # a blank or roxygen-looking line inside a string literal changes the code and is refused
  expect_true(refused("R/f.R", c("#' Title", "#' @export", "f <- function() 'a", "#' b", "'")))
  expect_true(refused("DESCRIPTION", c("Package: x", "Version: 0.1.0", "Date: 2026-01-01", "Imports: a, b")))
  expect_true(refused("tests/testthat/helper-x.R", "helper <- 2"))
  expect_true(refused("tests/sim/gate.R", "g <- 2"))
  expect_true(refused("tests/testthat/test-heavy.R", c("skip_unless_local()", "1")))
  expect_true(refused("NAMESPACE", "x"))
  # a doc or R file that a local-only test names as a string is not reusable, a comment does not count
  expect_true(refused("vignettes/gpa.qmd", "new"))
  expect_true(refused("R/g.R", c("#' G, changed", "g <- function() 1")))
  expect_false(refused("vignettes/b.qmd", "new"))
  r <- verdict_after(function(d) put(d, "tests/sim/gate.R", "g <- 2"))
  expect_match(r$reasons, "tests/sim/gate.R: not an allowed path", fixed = TRUE)
})

test_that("a receipt is read for its commit, result and reuse flag", {
  f <- withr::local_tempfile(fileext = ".md")
  sha <- strrep("a", 40)
  writeLines(c("# r", "", sprintf("- Commit: `%s`", sha), "- **Result: GREEN**"), f)
  r <- lf$lf_read_receipt(f)
  expect_identical(r$sha, sha)
  expect_true(r$green)
  expect_false(r$reused)
  dirty <- sprintf("- Commit: `%s` (WORKING TREE DIRTY: not valid for a release)", sha)
  writeLines(c(dirty, "- **Result: green but dirty tree**"), f)
  expect_false(lf$lf_read_receipt(f)$green)
  writeLines(c(sprintf("- Commit: `%s`", sha), "- Reused from `x.md` (commit `b`)", "- **Result: GREEN**"), f)
  expect_true(lf$lf_read_receipt(f)$reused)
})

test_that("a directory a local-only file lists is named, one it only reads by file name is not", {
  listing <- list(all = c("vignettes", "x.qmd"), listing = "vignettes")
  reading <- list(all = c("vignettes", "x.qmd"), listing = character())
  expect_true(lf$lf_referenced("vignettes/a.qmd", listing, by_dir = TRUE))
  expect_false(lf$lf_referenced("vignettes/a.qmd", reading, by_dir = TRUE))
  expect_true(lf$lf_referenced("vignettes/x.qmd", reading, by_dir = TRUE))
})

test_that("a partial run is not a green receipt and cannot be reused", {
  f <- withr::local_tempfile(fileext = ".md")
  ok <- data.frame(file = "test-a.R", tests = 1, expectations = 1, failed = 0, errors = 0, skipped = 0,
                   seconds = 1, ok = TRUE)
  now <- Sys.time()
  lf$lf_receipt(f, strrep("b", 40), FALSE, ok, data.frame(), now, now)
  expect_match(paste(readLines(f), collapse = "\n"), "PARTIAL", fixed = TRUE)
  expect_false(lf$lf_read_receipt(f)$green)
})

test_that("a comment-only edit of an R file is reusable even with a trailing comment, a changed string is not", {
  tail_ok <- verdict_after(function(d) put(d, "R/f.R", c("#' Title", "#' @export", "f <- function() 1 # tail")))
  expect_true(tail_ok$ok)
  base_str <- function(d) put(d, "R/f.R", c("#' Title", "f <- function() 'a", "", "b'"))
  changed <- function(d) put(d, "R/f.R", c("#' Title", "f <- function() 'a", "#' b", "", "b'"))
  d <- make_repo()
  base_str(d)
  git(d, "add", "-A")
  git(d, "commit", "-qm", "multiline")
  from <- git(d, "rev-parse", "HEAD")
  changed(d)
  git(d, "add", "-A")
  git(d, "commit", "-qm", "insert")
  v <- withr::with_dir(d, lf$lf_reuse_verdict(from, git(d, "rev-parse", "HEAD"), "test-heavy.R",
                                              corpus = lf$lf_string_corpus(d, "test-heavy.R")))
  expect_false(v$ok)
  expect_match(v$reasons, "the code changed", fixed = TRUE)
})

test_that("untracked files other than receipts make the tree dirty", {
  d <- make_repo()
  dirty <- function() withr::with_dir(d, lf$lf_tree_dirty())
  expect_false(dirty())
  dir.create(file.path(d, "planning", "local-full-runs"), recursive = TRUE)
  put(d, "planning/local-full-runs/RECEIPT-x.md", "r")
  expect_false(dirty())
  put(d, "R/zzz-untracked.R", "z <- 1")
  expect_true(dirty())
  unlink(file.path(d, "R", "zzz-untracked.R"))
  put(d, "NEWS.md", "edited")
  expect_true(dirty())
})

test_that("a glob or a recursive listing of an ancestor directory names the path", {
  glob <- list(all = "vignettes/*.qmd", listing = "vignettes/*.qmd")
  rec <- list(all = "planning", listing = "planning")
  expect_true(lf$lf_referenced("vignettes/articles/a.qmd", glob, by_dir = TRUE))
  expect_true(lf$lf_referenced("planning/studies/few-clusters/x.csv", rec, by_dir = TRUE))
  expect_false(lf$lf_referenced("man/a.Rd", glob, by_dir = TRUE))
})

test_that("a gate script sourced by a local-only gate script is part of the corpus", {
  d <- withr::local_tempdir()
  dir.create(file.path(d, "tests", "sim"), recursive = TRUE)
  dir.create(file.path(d, "tests", "testthat"), recursive = TRUE)
  put(d, "tests/sim/run-gates.R", "x <- 1")
  put(d, "tests/sim/gates-local-only.txt", "g1")
  writeLines(c("gate,results_prefix", "g1,gate-one"), file.path(d, "tests/sim/gates.csv"))
  put(d, "tests/sim/gate-one.R", "source('tests/sim/helper-sourced.R')")
  put(d, "tests/sim/helper-sourced.R", "readLines('planning/read-by-helper.md')")
  put(d, "tests/sim/unrelated.R", "readLines('planning/unrelated.md')")
  files <- basename(lf$lf_sim_files(d))
  expect_true("helper-sourced.R" %in% files)
  expect_false("unrelated.R" %in% files)
  corpus <- lf$lf_string_corpus(d, character())
  expect_true(lf$lf_referenced("planning/read-by-helper.md", corpus, by_dir = FALSE))
  expect_false(lf$lf_referenced("planning/unrelated.md", corpus, by_dir = FALSE))
})

test_that("a receipt with a section that was not run is not reusable, and an empty change set writes a row", {
  f <- withr::local_tempfile(fileext = ".md")
  writeLines(c(sprintf("- Commit: `%s`", strrep("c", 40)), "- **Result: GREEN**", "(not run)"), f)
  expect_false(lf$lf_read_receipt(f)$green)
  lf$lf_reuse_receipt(f, strrep("d", 40), "src.md", strrep("c", 40), list(files = character()))
  expect_match(paste(readLines(f), collapse = "\n"), "| (none) |", fixed = TRUE)
})

test_that("a file name with shell characters is refused and never run through a shell", {
  d <- make_repo()
  from <- git(d, "rev-parse", "HEAD")
  put(d, "R/x$(touch pwned).R", "z <- 1")
  git(d, "add", "-A")
  git(d, "commit", "-qm", "odd")
  v <- withr::with_dir(d, lf$lf_reuse_verdict(from, git(d, "rev-parse", "HEAD"), "test-heavy.R",
                                              corpus = lf$lf_string_corpus(d, "test-heavy.R")))
  expect_false(v$ok)
  expect_false(file.exists(file.path(d, "pwned")))
})
