# Bootstrap replicate diagnostics: the extreme-endpoint warning and the failed-replicate fraction.
# Review and oracle: planning/specs/LIT-bootstrap-diagnostics-boot-2026-12-16.md (boot::norm.inter is the rule).

bd_data <- function(n = 80) {
  set.seed(11)
  X <- rnorm(n)
  M <- 0.5 * X + rnorm(n)
  data.frame(X = X, M = M, Y = 0.4 * M + 0.2 * X + rnorm(n))
}
bd_stat <- function(d) unname(coef(lm(M ~ X, d))[2] * coef(lm(Y ~ M + X, d))[3])

# TRUE when boot::norm.inter() warns for R valid replicates and the two interval probabilities
bd_boot_warns <- function(R, level) {
  alpha <- c((1 - level) / 2, (1 + level) / 2)
  warned <- FALSE
  withCallingHandlers(
    boot:::norm.inter(seq_len(R) / R, alpha),
    warning = function(w) {
      warned <<- grepl("extreme order statistics", conditionMessage(w))
      invokeRestart("muffleWarning")
    }
  )
  warned
}

test_that("the extreme-endpoint rule agrees with boot::norm.inter on a grid", {
  skip_if_not_installed("boot")
  grid <- expand.grid(R = c(10L, 20L, 38L, 39L, 40L, 41L, 100L, 399L, 400L, 1000L), level = c(0.9, 0.95, 0.99, 0.999))
  for (i in seq_len(nrow(grid))) {
    got <- inherits(
      tryCatch(medfit:::.bootstrap_warn_extreme(seq_len(grid$R[i]) / grid$R[i], grid$level[i]),
               warning = function(w) w),
      "medfit_warning_bootstrap_extreme_endpoints"
    )
    expect_identical(got, bd_boot_warns(grid$R[i], grid$level[i]), info = paste(grid$R[i], grid$level[i]))
  }
})

test_that("the threshold is exact at 95%: 39 replicates warn and 40 do not", {
  # an off-by-one in the rule fails one of these two
  expect_warning(medfit:::.bootstrap_warn_extreme(seq_len(39), 0.95),
                 class = "medfit_warning_bootstrap_extreme_endpoints")
  expect_no_warning(medfit:::.bootstrap_warn_extreme(seq_len(40), 0.95))
})

test_that("the count is the replicates quantile() uses: NA and NaN do not count, Inf does", {
  cls <- "medfit_warning_bootstrap_extreme_endpoints"
  expect_warning(medfit:::.bootstrap_warn_extreme(c(seq_len(39), NA, NaN), 0.95), class = cls)
  expect_no_warning(medfit:::.bootstrap_warn_extreme(c(seq_len(39), Inf), 0.95))
})

test_that("a failed share below one percent is not printed as zero", {
  expect_warning(medfit:::.bootstrap_warn_failed(1L, 2000L), "(1 of 2000 replicates, <1%)", fixed = TRUE)
})

test_that("bootstrap_mediation() warns when the replicates cannot support the interval", {
  d <- bd_data()
  expect_warning(
    bootstrap_mediation(bd_stat, method = "nonparametric", data = d, n_boot = 30L, seed = 1),
    class = "medfit_warning_bootstrap_extreme_endpoints"
  )
  expect_no_warning(
    bootstrap_mediation(bd_stat, method = "nonparametric", data = d, n_boot = 100L, seed = 1)
  )
  expect_warning(
    bootstrap_mediation(bd_stat, method = "nonparametric", data = d, n_boot = 300L, seed = 1, ci_level = 0.999),
    class = "medfit_warning_bootstrap_extreme_endpoints"
  )
})

test_that("confint() at a level the stored replicates cannot support warns", {
  res <- bootstrap_mediation(bd_stat, method = "nonparametric", data = bd_data(), n_boot = 100L, seed = 1)
  expect_no_warning(confint(res))
  expect_warning(confint(res, level = 0.999), class = "medfit_warning_bootstrap_extreme_endpoints")
})

test_that("failed replicates are reported with their share, in a classed warning", {
  calls <- 0L
  flaky <- function(d) {
    calls <<- calls + 1L
    if (calls %% 10L == 0L && calls <= 100L) stop("planted failure")
    bd_stat(d)
  }
  w <- expect_warning(
    bootstrap_mediation(flaky, method = "nonparametric", data = bd_data(), n_boot = 100L, seed = 1),
    class = "medfit_warning_bootstrap_failed"
  )
  expect_match(conditionMessage(w), "10 bootstrap samples failed and were excluded (10 of 100 replicates, 10%)",
               fixed = TRUE)
})
