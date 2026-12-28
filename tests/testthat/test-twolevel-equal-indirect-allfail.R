# #672: when no bootstrap replicate resolves, the p-value must not read as a valid result. Before the fix
# (1 + 0) / (0 + 1) = 1 was reported with n_valid = 0.

skip_unless_local()  # about 7 s in hosted mode: local-only tier (tests/testthat/local-only-tests.txt)

# The model and simulator come from helper-twolevel-likelihood.R.
# nolint start: object_usage_linter.
tle_allfail_base <- function() {
  fit_sem(tl_lavaan_model, tl_simulate(rep(5, 20), seed = 8), cluster = "cluster")
}
# nolint end

# The observed refit is real; every replicate refit reports a failure, so all replicates are dropped.
tle_allfail_fit <- function(n_boot = 4L) {
  fit <- tle_allfail_base()
  real <- .tle_refit
  calls <- 0L
  testthat::local_mocked_bindings(
    .tle_refit = function(...) {
      calls <<- calls + 1L
      if (calls == 1L) real(...) else list(failure = "error")
    },
    .env = parent.frame()
  )
  twolevel_equal_indirect(fit, n_boot = n_boot, seed = 1)
}

test_that("a bootstrap with no resolved replicate gives NA p.value and a classed warning (#672)", {
  res <- NULL
  expect_warning(res <- tle_allfail_fit(), class = "medfit_warning_twolevel_equal_bootstrap_failed")
  expect_identical(res$boot$n_valid, 0L)
  expect_identical(res$boot$n_dropped, 4L)
  expect_identical(res$boot$n_boot, 4L)
  expect_true(is.na(res$boot$p.value))
  # the asymptotic result is untouched
  expect_false(is.na(res$p.value))
})

test_that("print() says that no replicate resolved instead of printing a p-value of 1 (#672)", {
  res <- suppressWarnings(tle_allfail_fit())
  out <- paste(utils::capture.output(print(res)), collapse = "\n")
  expect_match(out, "0 of 4 replications resolved")
  expect_match(out, "no replication resolved")
  expect_false(grepl("p-value: 1 ", out, fixed = TRUE))
})

test_that("a bootstrap with resolved replicates keeps the (1 + exceed) / (n_valid + 1) p-value (#672)", {
  fit <- tle_allfail_base()
  res <- expect_no_warning(
    twolevel_equal_indirect(fit, n_boot = 3, seed = 1),
    class = "medfit_warning_twolevel_equal_bootstrap_failed"
  )
  expect_gt(res$boot$n_valid, 0L)
  ok <- !is.na(res$boot$statistic)
  expect_equal(res$boot$p.value, (1 + sum(res$boot$statistic[ok] >= res$statistic[["LR"]])) / (res$boot$n_valid + 1))
})
