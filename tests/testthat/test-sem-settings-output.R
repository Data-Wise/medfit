# D5/D6: the `settings` argument of print() and summary() for SEMFit and the text it produces. `settings = "none"`
# must reproduce the text of origin/dev c6215370 byte for byte (helper-sem-settings.R holds verbatim copies of that
# print code, and a frozen capture of real fits is compared locally). Planted defect: dropping the lavaan column
# from the table must fail the width and content checks.

cap <- function(expr) utils::capture.output(expr)
cap_print <- function(fit, ...) cap(print(fit, ...))
cap_summary <- function(fit, ...) cap(print(summary(fit, ...)))

test_that('settings = "none" reproduces the origin/dev text byte for byte', {
  for (nm in names(cs <- ss_cases())) {
    fit <- cs[[nm]]
    old <- ss_capture(fit)
    expect_identical(cap_print(fit, settings = "none"), old$print, info = nm)
    expect_identical(cap_summary(fit, settings = "none"), old$summary, info = nm)
    # the summary object keeps the choice; its print method honors it and accepts an override
    s <- summary(fit, settings = "none")
    expect_identical(cap(print(s)), old$summary, info = nm)
    expect_identical(cap(print(summary(fit), settings = "none")), old$summary, info = nm)
  }
})

test_that("the frozen origin/dev capture of real fits equals the 'none' text", {
  skip_unless_local() # the numbers come from the optimizer on the maintainer's machine
  base <- readRDS(testthat::test_path("fixtures", "semfit-text-baseline-origin-dev.rds"))
  cs <- ss_cases()
  expect_identical(sort(names(base)), sort(names(cs)))
  for (nm in names(cs)) {
    expect_identical(cap_print(cs[[nm]], settings = "none"), base[[nm]]$print, info = nm)
    expect_identical(cap_summary(cs[[nm]], settings = "none"), base[[nm]]$summary, info = nm)
  }
})

test_that("print() defaults to auto: an unremarkable fit prints the old text, a qualifying one gets a line", {
  expect_identical(medfit:::.sem_settings_print_default, "auto")
  expect_identical(medfit:::.sem_settings_summary_default, "auto")
  ml <- ss_cases()$ml # differs from lavaan only in no-op settings: no line
  expect_identical(cap_print(ml), ss_capture(ml)$print)
  mlr <- ss_cases()$mlr
  expect_identical(cap_print(mlr), cap_print(mlr, settings = "auto"))
  expect_identical(sum(grepl("Differs from lavaan", cap_print(mlr))), 1L)
  out <- cap_summary(ml)
  expect_true("Settings:" %in% out)
  expect_lt(match("Settings:", out), match("Parameters:", out))
})

test_that('print(settings = "auto") adds one line only when a qualifying setting differs', {
  fit <- ss_cases()$mlr
  out <- cap_print(fit, settings = "auto")
  at <- grep("Differs from lavaan", out)
  expect_length(at, 1L)
  line <- out[at:(at + 2L)] # wrapped to 80 columns, continuation lines indented by four
  # the fixture is saturated (0 df): the scaled test statistic has nothing to test and is not named
  want <- paste0("Differs from lavaan (most likely to change results): estimator (MLR vs ML); std. errors ",
                 "(sandwich (robust) vs model-based); see summary() for all settings.")
  expect_identical(paste(trimws(line), collapse = " "), want)
  expect_lte(max(nchar(line)), 80L)
  expect_match(line[-1], "^    \\S")
  expect_identical(out[-(at:(at + 2L))], ss_capture(fit)$print)
  expect_false(any(grepl("Settings:", out)))
  # no-op differences only (information, mean structure), and no difference at all: the old text
  ml <- ss_cases()$ml
  expect_identical(cap_print(ml, settings = "auto"), ss_capture(ml)$print)
  same <- fit_sem(ss_model, ss_data(), information = "expected", meanstructure = FALSE, fixed_x = TRUE)
  expect_identical(cap_print(same, settings = "auto"), ss_capture(same)$print)
})

test_that('print(settings = "all") shows the whole table and the note, matching or not', {
  fit <- ss_cases()$mlr
  out <- cap_print(fit, settings = "all")
  at <- match("Settings:", out)
  expect_false(is.na(at))
  ids <- "estimator|test statistic|std. errors|information|fixed_x|mean structure|missing data|logLik basis"
  expect_length(grep(paste0("^  (", ids, ") "), out), 8L)
  expect_true(any(grepl("^Most likely to change results: estimator \\(MLR vs ML\\); std. errors ", out)))
  expect_lt(at, match("Use summary() for the parameter table and diagnostics.", out))
  ml <- cap_print(ss_cases()$ml, settings = "all")
  expect_match(paste(ml, collapse = " "), "Differs from lavaan only in settings that do not change estimates",
               fixed = TRUE)
  expect_length(grep("no effect on reported", ml), 1L)
  expect_length(grep("adds intercepts only", ml), 1L)
  same <- fit_sem(ss_model, ss_data(), information = "expected", meanstructure = FALSE, fixed_x = TRUE)
  expect_true("Matches lavaan defaults for this model." %in% cap_print(same, settings = "all"))
})

test_that("summary() lists the Settings table before Parameters, then the one note", {
  fit <- ss_cases()$mlr
  out <- cap_summary(fit)
  at <- match("Settings:", out)
  expect_match(out[at + 1], "^  setting +used +lavaan default +note$")
  expect_match(out[at + 2], "^  estimator +MLR +ML +lavaan offers MLR$")
  expect_match(out[at + 3], "^  test statistic +Yuan-Bentler +standard +")
  note <- grep("^Most likely to change results: ", out)
  expect_length(note, 1L)
  expect_gt(note, at + 9)
  expect_lt(note, match("Parameters:", out))
  # a difference that changes no number is marked in the table, never in the note
  expect_match(grep("^  information ", out, value = TRUE), " no effect on reported$")
  # the old header lines are all still there, in order
  old <- ss_capture(fit)$summary
  old <- old[nzchar(old)]
  expect_identical(out[out %in% old], old)
})

test_that("a fit that matches lavaan's defaults says so", {
  same <- fit_sem(ss_model, ss_data(), information = "expected", meanstructure = FALSE, fixed_x = TRUE)
  out <- cap_summary(same)
  expect_true("Matches lavaan defaults for this model." %in% out)
  expect_false(any(grepl("Largest difference", out)))
})

test_that("every line of the Settings block fits in 80 columns", {
  long <- paste0("covariate_with_a_long_name_", 1:3)
  d <- ss_data()
  names(d)[4] <- long[1]
  d[[long[2]]] <- d[[long[1]]]^2
  d[[long[3]]] <- d[[long[1]]] * 0.5 + stats::rnorm(nrow(d))
  m <- paste0("M ~ X + ", paste(long, collapse = " + "), "\nY ~ M + X + ", paste(long, collapse = " + "))
  fits <- c(ss_cases(), list(long = fit_sem(m, d)))
  for (nm in names(fits)) {
    out <- cap_summary(fits[[nm]])
    block <- out[seq(match("Settings:", out), match("Parameters:", out) - 1L)]
    expect_lte(max(nchar(block)), 80L, label = paste("width of the", nm, "Settings block"))
    expect_false(any(grepl("\\bNA\\b", block)), info = nm)
    out_all <- cap_print(fits[[nm]], settings = "all")
    end <- match("Use summary() for the parameter table and diagnostics.", out_all)
    blk <- out_all[seq(match("Settings:", out_all), end - 1L)]
    expect_lte(max(nchar(blk)), 80L)
  }
  # the table is clipped, the note keeps the full names
  out <- cap_summary(fits$long)
  expect_true(any(grepl("\\.\\.\\.", out[seq(match("Settings:", out), match("Parameters:", out))])))
})

test_that("options(medfit.show_settings) sets the default for both methods", {
  fit <- ss_cases()$mlr
  withr::local_options(medfit.show_settings = "all")
  expect_true("Settings:" %in% cap_print(fit))
  expect_true("Settings:" %in% cap_summary(fit))
  withr::local_options(medfit.show_settings = "none")
  expect_identical(cap_print(fit), ss_capture(fit)$print)
  expect_identical(cap_summary(fit), ss_capture(fit)$summary)
  withr::local_options(medfit.show_settings = "auto")
  expect_true(any(grepl("^  Differs from lavaan", cap_print(fit))))
  expect_true("Settings:" %in% cap_summary(fit))
  # an argument beats the option
  expect_identical(cap_print(fit, settings = "none"), ss_capture(fit)$print)
})

test_that("an invalid settings argument is an error; an invalid option warns and falls back", {
  fit <- ss_cases()$ml
  expect_error(print(fit, settings = "some"), "settings")
  expect_error(summary(fit, settings = "some"), "settings")
  expect_error(print(fit, settings = TRUE), "settings")
  expect_error(print(fit, settings = c("all", "none")), "settings")
  expect_error(print(summary(fit), settings = NA_character_), "settings")
  # settings = NULL means "the default"
  expect_identical(cap_print(fit, settings = NULL), cap_print(fit))
  withr::local_options(medfit.show_settings = "all")
  expect_identical(cap_print(fit, settings = NULL), cap_print(fit, settings = "all"))
  # a bad option (typo, NA) must not break printing: a warning, then the per-method default
  withr::local_options(rlib_warning_verbosity = "verbose")
  old <- ss_capture(fit)
  for (bad in list("nope", NA_character_, 1L)) {
    withr::local_options(medfit.show_settings = bad)
    expect_warning(out <- cap_print(fit), class = "medfit_warning_show_settings")
    expect_identical(out, old$print)
    expect_warning(sm <- cap_summary(fit), class = "medfit_warning_show_settings")
    expect_true("Settings:" %in% sm)
  }
})

test_that('summary(settings = "none") builds no table and nothing is computed for "none"', {
  fit <- ss_cases()$mlr
  old <- ss_capture(fit)
  expect_null(summary(fit, settings = "none")$settings_table)
  expect_false(is.null(summary(fit)$settings_table))
  # a summary without a table says so when asked for one
  expect_warning(cap(print(summary(fit, settings = "none"), settings = "all")),
                 class = "medfit_warning_no_settings_table")
  # "none" never reaches the registry (and so never the information matrices); the positive control does
  testthat::local_mocked_bindings(
    .sem_settings_table = function(x) stop("the registry was called"),
    .sem_info_observed = function(...) stop("the information was computed"),
    .package = "medfit"
  )
  expect_identical(cap_print(fit, settings = "none"), old$print)
  expect_identical(cap_summary(fit, settings = "none"), old$summary)
  expect_error(cap_print(fit, settings = "auto"), "the registry was called")
  expect_error(summary(fit, settings = "auto"), "the registry was called")
})

test_that("print() and summary() keep their return values", {
  fit <- ss_cases()$ml
  vis <- NULL
  cap(vis <- withVisible(print(fit, settings = "all"))$visible)
  expect_false(vis)
  expect_identical(capture.output(r <- print(fit, settings = "auto")), cap_print(fit, settings = "auto"))
  expect_identical(r, fit)
  s <- summary(fit)
  expect_s3_class(s, "summary_SEMFit")
  expect_identical(s$settings, "auto")
  expect_identical(summary(fit, settings = "none")$settings, "none")
  expect_identical(cap(r2 <- print(s)), cap_summary(fit))
  expect_identical(r2, s)
})

test_that("two-level, FIML and weighted fits print their Settings with n/a rows", {
  cs <- ss_cases()
  for (nm in c("twolevel", "fiml", "weighted")) {
    out <- cap_summary(cs[[nm]])
    ts <- grep("^  test statistic ", out, value = TRUE)
    expect_match(ts, " n/a +standard ", info = nm)
  }
  expect_match(grep("^  missing data ", cap_summary(cs$fiml), value = TRUE), "FIML +listwise")
})

test_that("hand-built SEMFit text is pinned", {
  fit <- hand_semfit(internals = list(fixed_x = character()))
  expect_snapshot(print(fit, settings = "auto"))
  expect_snapshot(print(fit, settings = "all"))
  expect_snapshot(print(summary(fit, settings = "auto")))
})

test_that("legacy summaries print silently unless a Settings table is requested", {
  fit <- ss_cases()$mlr
  s <- summary(fit)
  s$settings <- NULL
  s$settings_table <- NULL
  expect_no_warning(out <- cap(print(s)))
  expect_false("Settings:" %in% out)
  expect_identical(out, cap_summary(fit, settings = "none"))
  expect_no_warning(cap(print(s, settings = "none")))
  for (m in c("auto", "all")) {
    expect_warning(cap(print(s, settings = m)), "saved by a medfit version",
                   class = "medfit_warning_no_settings_table")
  }
  # the explicit-none summary keeps its own message
  expect_warning(cap(print(summary(fit, settings = "none"), settings = "all")), "made with `settings = \"none\"`",
                 class = "medfit_warning_no_settings_table")
})
