# A test that changes the locale must guard against platforms that accept the locale but do not honor it.
# CRAN's macOS builders accept Sys.setlocale("LC_COLLATE", "en_US.UTF-8") and still sort in C order, which made one
# planted-defect test fail there (0.21.3, #594, #595). testthat pins collation to C inside tests, so rerunning the
# suite under other locales cannot find this; hosted CI runs Apple-silicon macOS only. This test makes the rule
# automatic: every test file that changes the locale references collation_is_c() (helper-locale.R) or is listed
# below with the reason it needs no guard.

locale_change_pattern <- paste(
  "Sys\\.setlocale\\(", "local_collate\\(", "with_collate\\(", "local_locale\\(", "with_locale\\(",
  "Sys\\.setenv\\([^)]*LC_",
  sep = "|"
)

# file -> why no guard is needed
locale_guard_exempt <- c(
  "test-sem-factor-expand.R" = paste(
    "asserts the result is the same under every locale it can set,",
    "so a locale that is accepted but not honored still passes"
  )
)

# Files (named character vector name -> text) that change the locale but neither use collation_is_c() nor are exempt.
unguarded_locale_files <- function(texts, exempt = locale_guard_exempt) {
  # Comment lines count for neither side: a comment that mentions Sys.setlocale() is not a change, and a comment that
  # mentions collation_is_c() is not a guard.
  code_lines <- function(t) {
    lines <- strsplit(t, "\n", fixed = TRUE)[[1L]]
    lines[!grepl("^[[:space:]]*#", lines)]
  }
  has_change <- vapply(texts, function(t) any(grepl(locale_change_pattern, code_lines(t))), logical(1))
  guarded <- vapply(texts, function(t) any(grepl("collation_is_c(", code_lines(t), fixed = TRUE)), logical(1))
  setdiff(names(texts)[has_change & !guarded], names(exempt))
}

test_that("every test file that changes the locale is guarded or exempt", {
  files <- list.files(testthat::test_path(), "^test-.*\\.R$", full.names = TRUE)
  files <- files[basename(files) != "test-locale-guard.R"]
  skip_if(length(files) < 10L, "test files not available")
  texts <- stats::setNames(
    vapply(files, function(f) paste(readLines(f, warn = FALSE), collapse = "\n"), character(1)),
    basename(files)
  )
  expect_identical(unguarded_locale_files(texts), character())
})

test_that("every exemption names a test file that still changes the locale", {
  files <- list.files(testthat::test_path(), "^test-.*\\.R$", full.names = TRUE)
  skip_if(length(files) < 10L, "test files not available")
  for (nm in names(locale_guard_exempt)) {
    f <- testthat::test_path(nm)
    expect_true(file.exists(f), info = paste(nm, "is exempt but missing"))
    lines <- readLines(f, warn = FALSE)
    lines <- lines[!grepl("^[[:space:]]*#", lines)]
    changes <- any(grepl(locale_change_pattern, lines))
    expect_true(changes, info = paste(nm, "is exempt but no longer changes the locale"))
  }
})

test_that("planted defects: the guard rule flags an unguarded locale change and accepts the other cases", {
  unguarded <- c("test-a.R" = 'test_that("x", { Sys.setlocale("LC_COLLATE", "en_US.UTF-8"); succeed() })')
  guarded <- c("test-b.R" = 'skip_if(collation_is_c()); Sys.setlocale("LC_COLLATE", "en_US.UTF-8")')
  commented <- c("test-c.R" = '# Sys.setlocale("LC_COLLATE", "C") is only mentioned here')
  env_style <- c("test-d.R" = 'Sys.setenv(LC_ALL = "de_DE.UTF-8")')
  local_style <- c("test-e.R" = 'withr::local_collate("C")')
  plain <- c("test-f.R" = "expect_equal(1, 1)")
  # a comment that mentions the guard is not a guard
  comment_guard <- c(
    "test-g.R" = '# skip_if(collation_is_c()) would belong here\nSys.setlocale("LC_COLLATE", "en_US.UTF-8")'
  )
  expect_identical(unguarded_locale_files(unguarded, exempt = character()), "test-a.R")
  expect_identical(unguarded_locale_files(guarded, exempt = character()), character())
  expect_identical(unguarded_locale_files(commented, exempt = character()), character())
  expect_identical(unguarded_locale_files(env_style, exempt = character()), "test-d.R")
  expect_identical(unguarded_locale_files(local_style, exempt = character()), "test-e.R")
  expect_identical(unguarded_locale_files(plain, exempt = character()), character())
  expect_identical(unguarded_locale_files(comment_guard, exempt = character()), "test-g.R")
  # exempt files are not flagged
  expect_identical(unguarded_locale_files(unguarded, exempt = c("test-a.R" = "reason")), character())
  # the rule would have caught the 0.21.3 test: the old shape (a locale change, no collation_is_c()) is flagged
  old_shape <- c(
    "test-sem-product-token.R" = 'Sys.setlocale("LC_COLLATE", "en_US.UTF-8")\nexpect_identical(bad("a", "B"), "a:B")'
  )
  expect_identical(unguarded_locale_files(old_shape, exempt = character()), "test-sem-product-token.R")
})
