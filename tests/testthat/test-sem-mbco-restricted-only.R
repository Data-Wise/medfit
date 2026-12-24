# Issue 748: mbco_sem() warns when a bound or inequality on an untested parameter is active only at a refit, as anova()
# does (#746). The statistic and the p-value do not change.

skip_unless_local() # local tier; tests/testthat/local-only-tests.txt

mro_data <- function() {
  withr::with_seed(4, {
    x <- rnorm(300)
    m <- .9 * x + rnorm(300, 0, .6)
    data.frame(x, m, y = .16 * m + .1 * x + rnorm(300))
  })
}
mro_fit <- function(row = "") fit_sem(paste0("m ~ a*x\ny ~ b*m + cp*x\n", row), mro_data())
mro_warnings <- function(expr) {
  seen <- character()
  value <- withCallingHandlers(expr, warning = function(w) {
    seen <<- c(seen, conditionMessage(w))
    invokeRestart("muffleWarning")
  })
  list(value = value, seen = seen)
}
mro_valid <- function(full, restricted) unname(attr(suppressWarnings(anova(full, restricted)), "p_valid"))[2L]

test_that("a bound or inequality active only at a refit warns, and the numbers do not change", {
  # cp is .012 in the full fit and .177 with b = 0, so each row binds only once b is 0
  for (row in c("cp < 0.03", "cp + a < 0.95", "cp*a < 0.03")) {
    full <- mro_fit(row)
    out <- mro_warnings(mbco_sem(full, "a", "b"))
    expect_length(out$seen, 1L)
    expect_match(out$seen, "is active at the refit with `b == 0`", fixed = TRUE)
    expect_match(out$seen, "p-value is not valid", fixed = TRUE)
    # the same verdict and the same number as anova() of the pair
    restricted <- mro_fit(paste0(row, "\nb == 0"))
    expect_false(mro_valid(full, restricted))
    lr <- suppressWarnings(anova(full, restricted))[["Chisq diff"]][2L]
    expect_equal(unname(out$value$statistic), lr, tolerance = 1e-6)
    expect_equal(unname(out$value$p.value), pchisq(lr, 1, lower.tail = FALSE), tolerance = 1e-6)
  }
})

test_that("a row that is active in both fits, or in neither, stays silent", {
  both <- mro_fit("cp < -0.05")
  expect_true("cp" %in% both@diagnostics$active_bounds)
  expect_length(mro_warnings(mbco_sem(both, "a", "b"))$seen, 0L)
  expect_true(mro_valid(both, mro_fit("cp < -0.05\nb == 0")))
  expect_length(mro_warnings(mbco_sem(mro_fit("cp < 5"), "a", "b"))$seen, 0L)
  expect_length(mro_warnings(mbco_sem(mro_fit("cp + a < 0.8"), "a", "b"))$seen, 0L)
  expect_length(mro_warnings(mbco_sem(mro_fit(), "a", "b"))$seen, 0L)
})

test_that("a bound active at the other end of its interval at the refit warns", {
  full <- mro_fit("cp > 0.02\ncp < 0.05")
  expect_true("cp" %in% full@diagnostics$active_bounds)
  out <- mro_warnings(mbco_sem(full, "a", "b"))
  expect_length(out$seen, 1L)
  expect_match(out$seen, "a bound on cp is active at the refit with `b == 0`", fixed = TRUE)
})

test_that("a row on a tested and an untested parameter is named once", {
  out <- mro_warnings(mbco_sem(mro_fit("cp - b < 0.1"), "a", "b"))
  expect_length(out$seen, 1L)
  expect_match(out$seen, "the constraint 'cp - b < 0.1' is active at the refit with `b == 0`", fixed = TRUE)
})

test_that("a two-level fit compares each bound at its own level", {
  d <- tl_data_balanced()
  full <- suppressWarnings(fit_sem(tl_lavaan_model, d, cluster = "cluster"))
  null <- suppressWarnings(fit_sem(paste0(tl_lavaan_model, "\n  b_b == 0\n"), d, cluster = "cluster"))
  cp <- c(coef(full)[["cp_b"]], coef(null)[["cp_b"]])
  row <- sprintf("\n  cp_b %s %.6f\n", if (cp[2L] > cp[1L]) "<" else ">", mean(cp))
  bounded <- suppressWarnings(fit_sem(paste0(tl_lavaan_model, row), d, cluster = "cluster"))
  seen <- mro_warnings(mbco_sem(bounded, "a_b", "b_b"))$seen
  expect_length(grep("a bound on cp_b is active at the refit with `b_b == 0`", seen, fixed = TRUE), 1L)
  seen <- mro_warnings(mbco_sem(full, "a_b", "b_b"))$seen
  expect_length(grep("is active at the refit", seen, fixed = TRUE), 0L)
})
