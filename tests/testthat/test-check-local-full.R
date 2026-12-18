# The parts of scripts/check-local-full.R that decide whether a run counts as release evidence: a partial run is not a
# green receipt, and the tree checks see untracked files that a test or a gate could load. Skips when scripts/ is absent
# (installed or built package).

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
  dir.create(file.path(d, "R"))
  dir.create(file.path(d, "planning"))
  put(d, "R/f.R", "f <- function() 1")
  put(d, "NEWS.md", "old")
  git(d, "init", "-q")
  git(d, "add", "-A")
  git(d, "commit", "-qm", "base")
  d
}

test_that("untracked files other than receipts make the tree dirty, tracked-only ignores untracked", {
  d <- make_repo()
  dirty <- function() withr::with_dir(d, lf$lf_tree_dirty())
  tracked <- function() withr::with_dir(d, lf$lf_tracked_dirty())
  expect_false(dirty())
  dir.create(file.path(d, "planning", "local-full-runs"), recursive = TRUE)
  put(d, "planning/local-full-runs/RECEIPT-x.md", "r")
  expect_false(dirty())
  put(d, "R/zzz-untracked.R", "z <- 1")
  expect_true(dirty())
  expect_false(tracked())
  unlink(file.path(d, "R", "zzz-untracked.R"))
  put(d, "NEWS.md", "edited")
  expect_true(dirty())
  expect_true(tracked())
})

test_that("a git argument is quoted, so a file name cannot run a command", {
  d <- make_repo()
  put(d, "R/x$(touch pwned).R", "z <- 1")
  withr::with_dir(d, lf$lf_git(c("status", "--porcelain", "--untracked-files=all", "--", "R/x$(touch pwned).R")))
  expect_false(file.exists(file.path(d, "pwned")))
})

test_that("a partial run is a PARTIAL receipt, not a GREEN one", {
  f <- withr::local_tempfile(fileext = ".md")
  ok <- data.frame(file = "test-a.R", tests = 1, expectations = 1, failed = 0, errors = 0, skipped = 0,
                   seconds = 1, ok = TRUE)
  now <- Sys.time()
  lf$lf_receipt(f, strrep("b", 40), FALSE, ok, data.frame(), now, now)
  txt <- paste(readLines(f), collapse = "\n")
  expect_match(txt, "PARTIAL", fixed = TRUE)
  expect_no_match(txt, "**Result: GREEN**", fixed = TRUE)
})

test_that("a dirty or red run is not GREEN", {
  f <- withr::local_tempfile(fileext = ".md")
  ok <- data.frame(file = "test-a.R", tests = 1, expectations = 1, failed = 0, errors = 0, skipped = 0,
                   seconds = 1, ok = TRUE)
  gate <- data.frame(gate = "g", verdict = "OVERALL: PASS", seconds = 1, ok = TRUE)
  now <- Sys.time()
  lf$lf_receipt(f, strrep("b", 40), TRUE, ok, gate, now, now)
  expect_match(paste(readLines(f), collapse = "\n"), "green but dirty tree", fixed = TRUE)
  lf$lf_receipt(f, strrep("b", 40), FALSE, ok, gate, now, now)
  expect_match(paste(readLines(f), collapse = "\n"), "**Result: GREEN**", fixed = TRUE)
  gate$ok <- FALSE
  lf$lf_receipt(f, strrep("b", 40), FALSE, ok, gate, now, now)
  expect_match(paste(readLines(f), collapse = "\n"), "RED", fixed = TRUE)
})
