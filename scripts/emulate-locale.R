# Run a package's tests the way CRAN's macOS builders see the locale: Sys.setlocale() ACCEPTS a locale but does not
# change it. testthat pins collation to C inside tests, so rerunning a suite under other LC_* values finds nothing;
# a test that sets a locale itself and then asserts a locale-aware result is what fails there (medfit 0.21.3,
# test-sem-product-token.R). Masking Sys.setlocale() under a C collation reproduces that.
#
# Usage: Rscript scripts/emulate-locale.R <package> <tests-dir>
#   <package>    an installed package (put its library on R_LIBS)
#   <tests-dir>  the package's tests/ directory (tests/testthat is run)
# The caller sets the locale environment: scripts/assess.sh uses LC_COLLATE=C with LC_CTYPE=en_US.UTF-8 (a plain
# LC_ALL=C makes README and docs reading tests fail for an unrelated reason; CRAN's farm uses UTF-8 locales).
# Prints `FAIL <n> | SKIP <n> | PASS <n>` (errors count as failures) and one `  FAILED <file>: <test>` line per
# failing test. Exit status 0 when nothing failed, 1 otherwise, 2 on a usage error.
# Limit: this emulates only "accepted but not honored"; it does not prove anything about CRAN's real builders.
args <- commandArgs(trailingOnly = TRUE)
if (length(args) != 2L) {
  message("Usage: Rscript emulate-locale.R <package> <tests-dir>")
  quit(status = 2L)
}
pkg <- args[[1L]]
test_path <- file.path(args[[2L]], "testthat")
if (!dir.exists(test_path)) {
  message("emulate-locale: no tests/testthat in ", args[[2L]])
  quit(status = 2L)
}

# Accept any locale and change nothing, as the macOS builders do for LC_COLLATE.
unlockBinding("Sys.setlocale", baseenv())
accept_only <- function(category = "LC_ALL", locale = "") invisible(locale)
assign("Sys.setlocale", accept_only, envir = baseenv()) # nolint: object_name_linter.

res <- testthat::test_dir(
  test_path,
  package = pkg,
  load_package = "installed",
  reporter = testthat::ListReporter$new(),
  stop_on_failure = FALSE,
  stop_on_warning = FALSE
)
df <- as.data.frame(res)
failed <- df$failed > 0L | df$error
skipped <- df$skipped & !failed
cat(sprintf("FAIL %d | SKIP %d | PASS %d\n", sum(failed), sum(skipped), sum(!failed & !skipped)))
for (i in which(failed)) {
  cat(sprintf("  FAILED %s: %s\n", df$file[[i]], df$test[[i]]))
}
quit(status = as.integer(any(failed)))
