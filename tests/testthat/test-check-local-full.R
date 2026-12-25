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

test_that("a new snapshot is seen even when an ignore rule hides it from git status", {
  d <- make_repo()
  new <- function() withr::with_dir(d, lf$lf_new_snapshots())
  expect_false(new())
  dir.create(file.path(d, "tests", "testthat", "_snaps"), recursive = TRUE)
  put(d, "tests/testthat/_snaps/x.md", "new")
  put(d, ".git/info/exclude", "*.md")
  expect_false(withr::with_dir(d, lf$lf_tree_dirty()))
  expect_true(new())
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

good_suite <- list(ok = TRUE, text = "test_totals files=231 blocks=1 passed=1 failed=0 errors=0 warnings=0 skipped=0")

test_that("a dirty or red run is not GREEN", {
  f <- withr::local_tempfile(fileext = ".md")
  ok <- data.frame(file = "test-a.R", tests = 1, expectations = 1, failed = 0, errors = 0, skipped = 0,
                   seconds = 1, ok = TRUE)
  gate <- data.frame(gate = "g", verdict = "OVERALL: PASS", seconds = 1, ok = TRUE)
  now <- Sys.time()
  write <- function(dirty, suite = good_suite) {
    lf$lf_receipt(f, strrep("b", 40), dirty, ok, gate, now, now, suite, strrep("c", 40))
    paste(readLines(f), collapse = "\n")
  }
  expect_match(write(TRUE), "green but dirty tree", fixed = TRUE)
  txt <- write(FALSE)
  expect_match(txt, "**Result: GREEN**", fixed = TRUE)
  expect_match(txt, good_suite$text, fixed = TRUE)
  expect_match(txt, strrep("c", 40), fixed = TRUE)
  # Planted: the local-only tier alone used to write the same GREEN receipt.
  txt <- write(FALSE, NULL)
  expect_match(txt, "PARTIAL", fixed = TRUE)
  expect_no_match(txt, "GREEN", fixed = TRUE)
  expect_match(write(FALSE, list(ok = FALSE, text = "no suite run log")), "**Result: RED**", fixed = TRUE)
  gate$ok <- FALSE
  expect_match(write(FALSE), "**Result: RED**", fixed = TRUE)
})

test_that("the suite result is read from its run log, and any mismatch is not ok", {
  d <- withr::local_tempdir()
  sha <- strrep("a", 40)
  good <- c("run start time=t mode=--full-tests root=/r", paste0("commit=", sha, " tree=x source_state=clean"),
            "exclude_local_only=yes", good_suite$text,
            paste0("source_end commit=", sha, " tree=x source_state=clean source_eligible=yes"),
            "run finish time=t seconds=9 status=passed exit=0")
  read <- function(lines, id = sha) {
    writeLines(lines, file.path(d, "run.log"))
    writeLines(paste0("check-local: medfit (NOT_CRAN=true), log: ", file.path(d, "run.log")), file.path(d, "suite.log"))
    lf$lf_suite(file.path(d, "suite.log"), id)
  }
  expect_true(read(good)$ok)
  expect_identical(read(good)$text, good_suite$text)
  expect_false(read(good, strrep("b", 40))$ok)
  plant <- function(from, to) read(sub(from, to, good, fixed = TRUE))$ok
  expect_false(plant("failed=0", "failed=1"))
  expect_false(plant("errors=0", "errors=2"))
  expect_false(plant("passed=1", "passed=0"))
  expect_false(plant("status=passed exit=0", "status=failed exit=1"))
  expect_false(plant("source_state=clean", "source_state=dirty"))
  expect_false(plant("source_eligible=yes", "source_eligible=no"))
  expect_false(plant("mode=--full-tests", "mode=--tests-only"))
  expect_false(plant("exclude_local_only=yes", "exclude_local_only=no"))
  expect_false(read(good[-4])$ok)
  expect_false(lf$lf_suite(file.path(d, "absent.log"), sha)$ok)
})
