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
mro_fit <- function(row = "") suppressWarnings(fit_sem(paste0("m ~ a*x\ny ~ b*m + cp*x\n", row), mro_data()))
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
  # a linear and a nonlinear row that hold at the full fit with equality, so they bind there too
  for (row in c("cp + a < 0.7", "cp*a < -0.05")) {
    fit <- mro_fit(row)
    th <- as.list(coef(fit))
    lhs <- eval(str2lang(sub(" <.*", "", row)), th)
    expect_equal(lhs, as.numeric(sub(".*< ", "", row)), tolerance = 1e-5)
    seen <- mro_warnings(mbco_sem(fit, "a", "b"))$seen
    expect_length(grep("refit with `b == 0`", seen, fixed = TRUE), 0L)
  }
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

test_that("a condition active in both fits is not named beside a new one that shares its parameter", {
  refit <- mro_fit("cp > -0.5\ncp + a < 0.95\nb == 0")
  state <- list(active_bounds = "cp", constraints = refit@internals$constraints, ram = refit@internals$ram,
                theta = refit@theta)
  # the bound on cp is active in both; only the inequality is new
  new <- list(bounds = character(), ineq = 1L, nli = integer())
  expect_identical(.sem_boundary_active(state, "b", also = new), "the constraint 'cp + a < 0.95'")
  # a condition the null names and that is new as well is written once
  expect_identical(.sem_boundary_active(state, "cp", also = list(bounds = "cp", ineq = 1L)),
                   c("a bound on cp", "the constraint 'cp + a < 0.95'"))
})

test_that("a nonlinear row is judged by its distance, as anova() judges it, whatever its scale", {
  for (k in c("0.0001", "1", "10000")) {
    row <- sprintf("%s*(cp*a) < %s*0.03", k, k)
    full <- mro_fit(row)
    out <- mro_warnings(mbco_sem(full, "a", "b"))
    expect_length(out$seen, 1L)
    expect_false(mro_valid(full, mro_fit(paste0(row, "\nb == 0"))))
  }
})

test_that("the warning is part of the outcome ledger of its refit", {
  out <- mro_warnings(mbco_sem(mro_fit("cp < 0.03"), "a", "b"))$value
  notes <- unlist(lapply(out$ledger$children, function(n) vapply(n$notices$warnings, `[[`, "", "message")))
  expect_length(grep("a bound on cp is active at the refit with `b == 0`", notes, fixed = TRUE), 1L)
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
