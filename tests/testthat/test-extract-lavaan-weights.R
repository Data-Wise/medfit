# extract_mediation() on lavaan fits with sampling weights.
#
# lavaan normalizes sampling weights to sum to N, so lavInspect(fit, "nobs")
# can read N - 1e-13 (e.g. 355.99999999999994 for N = 356). n_obs must be the
# rounded count, not the truncated one, or the MediationData validator rejects
# the object (rows of data != n_obs).

skip_if_not_installed("lavaan")

weighted_fit <- function(seed, n) {
  set.seed(seed)
  d <- data.frame(X = rnorm(n), C = rnorm(n))
  d$M <- 0.5 * d$X + 0.3 * d$C + rnorm(n)
  d$Y <- 0.4 * d$M + 0.2 * d$X + 0.3 * d$C + rnorm(n)
  d$w <- runif(n, 0.5, 2)
  list(
    fit = lavaan::sem("M ~ a * X + C\nY ~ b * M + cp * X + C", d,
      sampling.weights = "w"
    ),
    n = n
  )
}

test_that("n_obs is the rounded sample size for weighted lavaan fits", {
  # Several draws: the floating-point error in the normalized weights depends on
  # the data, and at least one of these reads below N (checked below).
  below <- 0L
  for (seed in 1:12) {
    wf <- weighted_fit(seed, n = 300 + seed)
    nobs <- lavaan::lavInspect(wf$fit, "nobs")
    if (nobs < wf$n) below <- below + 1L
    med <- extract_mediation(wf$fit, treatment = "X", mediator = "M", outcome = "Y")
    expect_identical(med@n_obs, as.integer(wf$n), info = paste("seed", seed))
    expect_equal(nrow(med@data), wf$n, info = paste("seed", seed))
  }
  # Guard against the test passing for the wrong reason: if lavaan ever stops
  # producing a sub-N reading, this fixture no longer exercises the bug.
  skip_if(below == 0L, "lavaan did not produce a sub-N weighted nobs on these draws")
})

# --- lavaan 2.0 changes the slots of a fitted object: medfit reads them through lavaan's exported functions ---

test_that("the weights and the call of a lavaan fit equal its slots", {
  wf <- weighted_fit(1, n = 200)
  slot_or_skip <- function(expr) tryCatch(expr, error = function(e) skip("this lavaan has no such slot"))
  expect_identical(.lavaan_weights(wf$fit), slot_or_skip(wf$fit@Data@weights))
  expect_identical(.lavaan_call(wf$fit), slot_or_skip(wf$fit@call))
})

test_that("a fit without weights gives NULL, and a weights error of a weighted fit is raised, not read as no weights", {
  wf <- weighted_fit(1, n = 200)
  plain <- lavaan::sem("M ~ X", data.frame(X = c(1, 2, 4, 3, 6), M = c(2, 1, 5, 3, 4)))
  expect_null(.lavaan_weights(plain))
  expect_true(is.call(.lavaan_call(plain)))
  # planted: lavTech() fails for both fits; only the fit without weights may give NULL
  testthat::local_mocked_bindings(lavTech = function(...) stop("planted"), .package = "lavaan")
  expect_null(.lavaan_weights(plain))
  expect_error(.lavaan_weights(wf$fit), "planted")
})

# Lines of R code that read a slot of a lavaan object. `@call` and `@version` count only on `fit` and `object`, the
# names medfit gives a lavaan fit in its adapters, because medfit's own classes have a `call` property. The one such
# read of a `SEMFit` (the native provenance record, which has no lavaan version) is left out.
lavaan_slot_reads <- function(lines) {
  code <- sub("#.*$", "", lines)
  slots <- "@(Data|SampleStats|Model|Options|ParTable|Fit|Cache|optim|pta|loglik|implied|h1|baseline|timing)\\b"
  native <- grepl("lavaan_version = character(0), call = paste(deparse(object@call)", code, fixed = TRUE)
  code[grepl(slots, code) | grepl("\\bslot\\(", code) | (grepl("\\b(fit|object)@(call|version)\\b", code) & !native)]
}

test_that("no R file reads a slot of a lavaan object", {
  planted <- c("w <- object@Data@weights", "call <- fit@call", "numeric_version(fit@version[1L])",
               "call = paste(deparse(object@call), collapse = \" \"),", "slot(fit, \"Data\")")
  expect_identical(lavaan_slot_reads(planted), planted)
  expect_length(lavaan_slot_reads(c("object@vcov", "# fit@call", "x@call")), 0L)
  src <- testthat::test_path("..", "..", "R")
  skip_if_not(dir.exists(src), "package sources not available")
  files <- list.files(src, pattern = "[.]R$", full.names = TRUE)
  skip_if(length(files) == 0L, "package sources not available")
  hits <- unlist(lapply(files, function(f) lavaan_slot_reads(readLines(f, warn = FALSE))))
  expect_identical(as.character(hits), character(0))
})
