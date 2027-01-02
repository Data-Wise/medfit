skip_unless_local()
# tidy() and glance() exported by medfit (SPEC-tidy-generics-2026-12-29, part B). Inside the test environment the
# functions are found whether or not medfit exports them, so each case runs in a fresh Rscript process against an
# installed copy of medfit: the one under R CMD check, or one installed from the source tree into a temporary library.

# The library that holds the installed medfit under test
tidy_export_lib <- local({
  lib <- NULL
  function() {
    if (!is.null(lib)) return(lib)
    path <- getNamespaceInfo("medfit", "path")
    if (file.exists(file.path(path, "Meta", "package.rds"))) {
      lib <<- dirname(path)
      return(lib)
    }
    new_lib <- tempfile("medfit-lib-")
    dir.create(new_lib)
    out <- suppressWarnings(system2(
      file.path(R.home("bin"), "R"),
      c("CMD", "INSTALL", "--no-multiarch", paste0("--library=", shQuote(new_lib)), shQuote(path)),
      stdout = TRUE, stderr = TRUE, env = paste0("R_LIBS=", shQuote(paste(.libPaths(), collapse = .Platform$path.sep)))
    ))
    if (!file.exists(file.path(new_lib, "medfit", "Meta", "package.rds"))) {
      stop("installing medfit from the source tree failed:\n", paste(utils::tail(out, 20L), collapse = "\n"))
    }
    lib <<- new_lib
    lib
  }
})

# Run `body` in a fresh process after attaching `packages` in that order; the process ends with the line "OK"
tidy_in_process <- function(packages, body) {
  lib <- tidy_export_lib()
  script <- tempfile(fileext = ".R")
  on.exit(unlink(script), add = TRUE)
  writeLines(c(
    sprintf(".libPaths(c(%s, %s))", deparse(lib), paste(deparse(.libPaths()), collapse = "")),
    sprintf("for (p in c(%s)) library(p, character.only = TRUE)", paste(sprintf("\"%s\"", packages), collapse = ", ")),
    "options(warn = 2)",
    sprintf("stopifnot(normalizePath(find.package(\"medfit\")) == normalizePath(file.path(%s, \"medfit\")))",
            deparse(lib)),
    body,
    "cat(\"OK\\n\")"
  ), script)
  suppressWarnings(system2(file.path(R.home("bin"), "Rscript"), c("--vanilla", shQuote(script)),
                           stdout = TRUE, stderr = TRUE, env = "R_TESTS="))
}

expect_process_ok <- function(out) {
  testthat::expect_identical(utils::tail(out, 1L), "OK", info = paste(out, collapse = "\n"))
}

# What a user who attached medfit can do with tidy() and glance(), whatever else is attached
tidy_export_body <- c(
  "stopifnot(all(c(\"tidy\", \"glance\") %in% getNamespaceExports(\"medfit\")))",
  "stopifnot(identical(medfit::tidy, generics::tidy), identical(medfit::glance, generics::glance))",
  "stopifnot(identical(tidy, generics::tidy), identical(glance, generics::glance))",
  "fit <- med(data = mediation_demo, treatment = \"treatment\", mediator = \"mediator1\", outcome = \"outcome\")",
  "stopifnot(nrow(tidy(fit)) == 6L, nrow(glance(fit)) == 1L, \"conf_low\" %in% names(tidy(fit, conf_level = 0.9)))",
  "b <- BootstrapResult(estimate = 50, ci_lower = 2.5, ci_upper = 97.5, ci_level = 0.95,",
  "                     boot_estimates = as.numeric(0:100), n_boot = 101L, method = \"parametric\", call = NULL)",
  "stopifnot(tidy(b)$conf_low == 2.5, !\"conf_low\" %in% names(tidy(b, conf_int = FALSE)), nrow(glance(b)) == 1L)"
)

test_that("medfit alone: tidy() and glance() are found and are the ones from generics", {
  expect_process_ok(tidy_in_process("medfit", tidy_export_body))
})

test_that("with broom attached before or after medfit, one tidy() serves both", {
  skip_if_not_installed("broom")
  body <- c(
    tidy_export_body,
    "stopifnot(identical(tidy, broom::tidy), nrow(tidy(lm(outcome ~ treatment, mediation_demo))) == 2L)",
    "stopifnot(nrow(broom::tidy(fit)) == 6L, nrow(broom::glance(fit)) == 1L)"
  )
  expect_process_ok(tidy_in_process(c("broom", "medfit"), body))
  expect_process_ok(tidy_in_process(c("medfit", "broom"), body))
})

test_that("the warning about an old name does not say that medfit used it", {
  body <- c(
    "options(warn = 0)",
    tidy_export_body[4L],
    "msg <- tryCatch(tidy(fit, conf.level = 0.9), warning = conditionMessage)",
    "stopifnot(grepl(\"conf_level\", msg), !grepl(\"medfit package|medfit/issues\", msg))"
  )
  expect_process_ok(tidy_in_process("medfit", body))
})

test_that("the help aliases tidy and glance exist in the installed package", {
  aliases <- readRDS(file.path(tidy_export_lib(), "medfit", "help", "aliases.rds"))
  expect_true(all(c("tidy", "glance") %in% names(aliases)))
})
