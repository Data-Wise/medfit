# ADR N-9 (plan C3): optimizer outputs frozen as fixtures are pinned at 1e-6 or looser, because CI Linux and macOS
# differ by about 1e-9 and a tighter pin fails across platforms for no statistical reason; a fixture records its
# platform, BLAS and seed. The check is static and works on marked blocks: the comment
#
#   frozen-fixture: platform=<where>; blas=<which>; seed=<n or none>   (written as a line comment)
#
# directly above a top-level call (a test_that() block) marks it as comparing a frozen optimizer output. Every tolerance
# in the block, in both forms the suite uses, must be 1e-6 or looser: a `tolerance =` argument, and the second argument
# of expect_lt()/expect_lte() (an absolute bound such as expect_lt(max(abs(x - frozen)), 1e-6)). Deterministic pins
# (an objective or gradient at 1e-12) are not optimizer outputs and are simply not marked. An unmarked fixture is not
# seen: marking is part of adding a fixture. `platform=unrecorded` is allowed only for the files in
# `fixture_unrecorded_allowed` (fixtures recorded before this rule), so a new fixture has to say where it was made.

fixture_marker_pattern <- paste0(
  "^[[:space:]]*#[[:space:]]*frozen-fixture:[[:space:]]*platform=([^;]+);",
  "[[:space:]]*blas=([^;]+);[[:space:]]*seed=(.+)$"
)
fixture_min_tolerance <- 1e-6

# file -> why a field is unrecorded
fixture_unrecorded_allowed <- c(
  "test-twolevel-native-fit.R" = "TL-6 fixtures recorded 2026-11-18 before platform and BLAS were noted; seeds 41, 42"
)

# Numeric literals that are tolerances or bounds in the call `e`: list(form, value, readable) per occurrence.
fixture_tolerances <- function(e) {
  out <- list()
  walk <- function(x) {
    if (!is.call(x)) {
      return(invisible(NULL))
    }
    head <- x[[1L]]
    # `testthat::expect_lt()` is a call whose head is a `::` call: read the function name from it
    if (is.call(head) && identical(as.character(head[[1L]]), "::") && length(head) == 3L) head <- head[[3L]]
    fn <- if (is.name(head)) as.character(head) else ""
    args <- as.list(x)[-1L]
    nms <- names(args)
    if (is.null(nms)) nms <- rep("", length(args))
    if ("tolerance" %in% nms) {
      v <- args[[which(nms == "tolerance")[1L]]]
      out[[length(out) + 1L]] <<- list(form = "tolerance =", value = if (is.numeric(v)) v else NA_real_,
                                       readable = is.numeric(v))
    }
    if (fn %in% c("expect_lt", "expect_lte")) {
      pos <- args[nms == ""]
      # the bound is the named `expected` argument when given, else the second positional one
      v <- if ("expected" %in% nms) args[[which(nms == "expected")[1L]]] else if (length(pos) >= 2L) pos[[2L]] else NULL
      if (!is.null(v)) {
        out[[length(out) + 1L]] <<- list(form = fn, value = if (is.numeric(v)) v else NA_real_,
                                         readable = is.numeric(v))
      }
    }
    for (a in args) walk(a)
    invisible(NULL)
  }
  walk(e)
  out
}

# Problems with the marked blocks of one file text: a character vector, empty when clean.
fixture_problems <- function(text, file = "<text>") {
  lines <- strsplit(text, "\n", fixed = TRUE)[[1L]]
  loose <- grep("frozen-fixture:", lines, fixed = TRUE)
  loose <- loose[grepl("^[[:space:]]*#", lines[loose])]
  marked <- grep(fixture_marker_pattern, lines)
  problems <- character()
  for (i in setdiff(loose, marked)) {
    problems <- c(problems, sprintf("%s:%d: malformed frozen-fixture marker (platform=...; blas=...; seed=...)",
                                    file, i))
  }
  exprs <- parse(text = text, keep.source = TRUE)
  starts <- vapply(attr(exprs, "srcref"), function(r) r[1L], integer(1))
  for (m in marked) {
    fields <- sub(fixture_marker_pattern, "\\1|\\2|\\3", lines[m])
    parts <- trimws(strsplit(fields, "|", fixed = TRUE)[[1L]])
    if (length(parts) < 3L || any(!nzchar(parts))) {
      problems <- c(problems, sprintf("%s:%d: frozen-fixture marker has an empty field", file, m))
    }
    if (any(tolower(parts[1:2]) == "unrecorded") && !(basename(file) %in% names(fixture_unrecorded_allowed))) {
      problems <- c(problems, sprintf("%s:%d: platform and blas must be recorded for a new fixture", file, m))
    }
    nxt <- which(starts > m)[1L]
    between <- if (is.na(nxt) || starts[nxt] <= m + 1L) character() else lines[(m + 1L):(starts[nxt] - 1L)]
    if (is.na(nxt) || any(nzchar(trimws(between)) & !grepl("^[[:space:]]*#", between))) {
      problems <- c(problems, sprintf("%s:%d: frozen-fixture marker is not directly above a top-level call",
                                      file, m))
      next
    }
    tols <- fixture_tolerances(exprs[[nxt]])
    if (!length(tols)) {
      problems <- c(problems, sprintf("%s:%d: marked block has no tolerance or bound to check", file, m))
    }
    for (t in tols) {
      if (!t$readable) {
        problems <- c(problems, sprintf("%s:%d: %s is not a numeric literal, so the pin cannot be read",
                                        file, m, t$form))
      } else if (t$value < fixture_min_tolerance) {
        problems <- c(problems, sprintf("%s:%d: %s %g is tighter than 1e-6 (N-9)", file, m, t$form, t$value))
      }
    }
  }
  problems
}

fx_marker <- "# frozen-fixture: platform=macOS arm64; blas=Accelerate; seed=1"

test_that("a tolerance tighter than 1e-6 on a marked fixture is reported, in both forms (planted defects)", {
  tol_arg <- paste(fx_marker, 'test_that("x", { expect_equal(a, b, tolerance = 1e-10) })', sep = "\n")
  bound <- paste(fx_marker, 'test_that("x", { expect_lt(max(abs(a - b)), 1e-10) })', sep = "\n")
  expect_match(fixture_problems(tol_arg), "tolerance = 1e-10 is tighter", all = FALSE)
  expect_match(fixture_problems(bound), "expect_lt 1e-10 is tighter", all = FALSE)
  # a looser pin and the boundary itself are fine
  expect_length(fixture_problems(sub("1e-10", "1e-6", tol_arg)), 0L)
  expect_length(fixture_problems(sub("1e-10", "1e-5", bound)), 0L)
})

test_that("a namespaced expect_lt() and a named `expected` bound are scanned too (#711)", {
  ns <- paste(fx_marker, 'test_that("x", { testthat::expect_lt(max(abs(a - b)), 1e-10) })', sep = "\n")
  named <- paste(fx_marker, 'test_that("x", { expect_lt(max(abs(a - b)), expected = 1e-10) })', sep = "\n")
  expect_match(fixture_problems(ns), "expect_lt 1e-10 is tighter", all = FALSE)
  expect_match(fixture_problems(named), "expect_lt 1e-10 is tighter", all = FALSE)
  expect_length(fixture_problems(sub("1e-10", "1e-5", ns)), 0L)
  expect_length(fixture_problems(sub("1e-10", "1e-5", named)), 0L)
})

test_that("an unmarked block is not scanned, and a marker with nothing to check is reported", {
  unmarked <- 'test_that("x", { expect_equal(a, b, tolerance = 1e-12) })'
  expect_length(fixture_problems(unmarked), 0L)
  empty <- paste(fx_marker, 'test_that("x", { expect_true(TRUE) })', sep = "\n")
  expect_match(fixture_problems(empty), "no tolerance or bound", all = FALSE)
  nonliteral <- paste(fx_marker, 'test_that("x", { expect_equal(a, b, tolerance = tol) })', sep = "\n")
  expect_match(fixture_problems(nonliteral), "not a numeric literal", all = FALSE)
})

test_that("a marker must be well formed, recorded and directly above a call", {
  ok <- 'test_that("x", { expect_equal(a, b, tolerance = 1e-6) })'
  expect_match(fixture_problems(paste("# frozen-fixture: macOS", ok, sep = "\n")), "malformed", all = FALSE)
  expect_match(fixture_problems(paste("# frozen-fixture: platform=; blas=x; seed=1", ok, sep = "\n")),
               "malformed|empty field", all = FALSE)
  unrec <- "# frozen-fixture: platform=unrecorded; blas=unrecorded; seed=1"
  expect_match(fixture_problems(paste(unrec, ok, sep = "\n"), "test-new.R"), "must be recorded", all = FALSE)
  expect_length(fixture_problems(paste(unrec, ok, sep = "\n"), "test-twolevel-native-fit.R"), 0L)
  # the marker marks the next top-level call, so a call without a pin after it is reported, and a marker at the end of
  # the file marks nothing
  wrong_call <- paste(fx_marker, "x <- 1", ok, sep = "\n")
  expect_match(fixture_problems(wrong_call), "no tolerance or bound", all = FALSE)
  expect_match(fixture_problems(paste(ok, fx_marker, sep = "\n")), "not directly above", all = FALSE)
})

test_that("every marked frozen fixture in the suite is pinned at 1e-6 or looser (N-9)", {
  files <- list.files(testthat::test_path(), "^test-.*\\.R$", full.names = TRUE)
  files <- files[basename(files) != "test-fixture-tolerances.R"]
  skip_if(length(files) < 10L, "test files not available")
  texts <- vapply(files, function(f) paste(readLines(f, warn = FALSE), collapse = "\n"), character(1))
  problems <- unlist(lapply(seq_along(files), function(i) fixture_problems(texts[[i]], files[[i]])))
  expect_identical(as.character(problems), character())
  # the scan is not vacuous: at least the TL-6 fixtures are marked
  has_marker <- function(t) any(grepl(fixture_marker_pattern, strsplit(t, "\n", fixed = TRUE)[[1L]]))
  n_marked <- sum(vapply(texts, has_marker, logical(1)))
  expect_gte(n_marked, 1L)
})
