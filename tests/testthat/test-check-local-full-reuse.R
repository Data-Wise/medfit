# The receipt-reuse rule of scripts/check-local-full.R: a receipt for an earlier commit stands for HEAD only when every
# changed path is on the allowed list. Each refusal is a planted defect the rule must catch. Skips when the scripts
# directory is absent (installed or built package).

script <- testthat::test_path("..", "..", "scripts", "check-local-full.R")
testthat::skip_if_not(file.exists(script), "scripts/ is not available (installed or built package)")
lf <- new.env()
sys.source(script, envir = lf)

git <- function(dir, ...) {
  out <- system2("git", c("-C", shQuote(dir), "-c", "user.name=t", "-c", "user.email=t@example.org", ...), stdout = TRUE, stderr = TRUE)
  invisible(out)
}

make_repo <- function() {
  d <- withr::local_tempdir(.local_envir = parent.frame())
  dir.create(file.path(d, "R")); dir.create(file.path(d, "tests", "testthat"), recursive = TRUE)
  dir.create(file.path(d, "tests", "sim")); dir.create(file.path(d, "vignettes")); dir.create(file.path(d, "planning"))
  writeLines(c("Package: x", "Version: 0.1.0", "Date: 2026-01-01", "Imports: a"), file.path(d, "DESCRIPTION"))
  writeLines(c("#' Title", "#' @export", "f <- function() 1"), file.path(d, "R", "f.R"))
  writeLines("test_that('a', expect_true(TRUE))", file.path(d, "tests", "testthat", "test-quick.R"))
  writeLines("skip_unless_local()", file.path(d, "tests", "testthat", "test-heavy.R"))
  writeLines("helper <- 1", file.path(d, "tests", "testthat", "helper-x.R"))
  writeLines("g <- 1", file.path(d, "tests", "sim", "gate.R"))
  writeLines("old", file.path(d, "vignettes", "a.qmd")); writeLines("old", file.path(d, "NEWS.md"))
  git(d, "init", "-q"); git(d, "add", "-A"); git(d, "commit", "-qm", "base")
  d
}

verdict_after <- function(edit) {
  d <- make_repo()
  from <- git(d, "rev-parse", "HEAD")
  edit(d)
  git(d, "add", "-A"); git(d, "commit", "-qm", "change")
  withr::with_dir(d, lf$lf_reuse_verdict(from, git(d, "rev-parse", "HEAD"), "test-heavy.R"))
}

test_that("docs, roxygen-only R, Version/Date and non-local-only test files are reusable", {
  v <- verdict_after(function(d) {
    writeLines("new", file.path(d, "vignettes", "a.qmd")); writeLines("new", file.path(d, "NEWS.md"))
    writeLines(c("#' A different title", "#' @export", "f <- function() 1"), file.path(d, "R", "f.R"))
    writeLines(c("Package: x", "Version: 0.1.1", "Date: 2026-02-02", "Imports: a"), file.path(d, "DESCRIPTION"))
    writeLines("test_that('a', expect_true(TRUE)); 1", file.path(d, "tests", "testthat", "test-quick.R"))
  })
  expect_true(v$ok)
  expect_identical(sort(names(v$files)), sort(c("vignettes/a.qmd", "NEWS.md", "R/f.R", "DESCRIPTION", "tests/testthat/test-quick.R")))
})

test_that("a planted executable change, dependency, helper, gate or local-only test refuses the reuse", {
  expect_false(verdict_after(function(d) writeLines(c("#' Title", "#' @export", "f <- function() 2"), file.path(d, "R", "f.R")))$ok)
  expect_false(verdict_after(function(d) writeLines(c("#' Title", "#' @export", "f <- function() 1 # tail"), file.path(d, "R", "f.R")))$ok)
  expect_false(verdict_after(function(d) writeLines(c("Package: x", "Version: 0.1.0", "Date: 2026-01-01", "Imports: a, b"), file.path(d, "DESCRIPTION")))$ok)
  expect_false(verdict_after(function(d) writeLines("helper <- 2", file.path(d, "tests", "testthat", "helper-x.R")))$ok)
  expect_false(verdict_after(function(d) writeLines("g <- 2", file.path(d, "tests", "sim", "gate.R")))$ok)
  expect_false(verdict_after(function(d) writeLines("skip_unless_local(); 1", file.path(d, "tests", "testthat", "test-heavy.R")))$ok)
  expect_false(verdict_after(function(d) writeLines("x", file.path(d, "NAMESPACE")))$ok)
  r <- verdict_after(function(d) writeLines("g <- 2", file.path(d, "tests", "sim", "gate.R")))
  expect_match(r$reasons, "tests/sim/gate.R: not an allowed path", fixed = TRUE)
})

test_that("a receipt is read for its commit, result and reuse flag", {
  f <- withr::local_tempfile(fileext = ".md")
  sha <- strrep("a", 40)
  writeLines(c("# r", "", sprintf("- Commit: `%s`", sha), "- **Result: GREEN**"), f)
  r <- lf$lf_read_receipt(f)
  expect_identical(r$sha, sha); expect_true(r$green); expect_false(r$reused)
  writeLines(c(sprintf("- Commit: `%s` (WORKING TREE DIRTY: not valid for a release)", sha), "- **Result: green but dirty tree**"), f)
  expect_false(lf$lf_read_receipt(f)$green)
  writeLines(c(sprintf("- Commit: `%s`", sha), "- Reused from `x.md` (commit `b`)", "- **Result: GREEN**"), f)
  expect_true(lf$lf_read_receipt(f)$reused)
})
