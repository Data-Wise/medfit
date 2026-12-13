skip_unless_local() # local tier: about two dozen lavaan fits; tests/testthat/local-only-tests.txt
skip_if_not_installed("lavaan")

# D6: the registry's lavaan column (R/sem-settings.R, static, no lavaan call at print time) must equal what lavaan
# itself resolves. For each case this fits the model in medfit and in lavaan and compares, field by field:
#   - the "default" column: `.sem_lavaan_defaults()` against `lavaan::sem(model, data)` with no option set;
#   - the "used" keys: what the registry reports for the medfit fit against a lavaan fit configured the same way
#     (estimator, fixed.x, meanstructure, information, missing, cluster), which checks the mapping of medfit's settings
#     onto lavaan's vocabulary.
# Fields: estimator (lavaan keeps the call in `Options$estimator.orig`), test, se, information, fixed.x as the set of
# exogenous variables lavaan actually fixes (parameter-table `exo`), meanstructure, missing. Planted defect: flipping
# one registry default must make the probe report a mismatch.

# lp_keys(), the case lists, lp_lavaan(), lp_probe(), lp_all(), lp_estimator_table() and lp_information_flip() live in
# helper-lavaan-drift.R, where the monthly lavaan-drift gate (tests/sim/lavaan-drift-gate.R) runs them too.

test_that("the registry's lavaan column and used keys equal lavaan's resolved options", {
  res <- lp_all()
  bad <- res[!res$ok, , drop = FALSE]
  expect_identical(nrow(bad), 0L, info = paste(utils::capture.output(print(bad)), collapse = "\n"))
  expect_gt(nrow(res), 15L * 10L) # the probe really compared something
  expect_setequal(unique(res$case), vapply(c(lp_cases(), lp_default_cases()), `[[`, "", "name"))
})

test_that("the estimator table equals what lavaan resolves for each estimator", {
  res <- lp_estimator_table()
  expect_identical(res$registry, res$lavaan)
  expect_setequal(res$estimator, c("ML", "MLR", "MLM", "MLMV", "MLMVS", "MLF"))
})

test_that("the logLik basis claim holds: a lavaan-like medfit fit has lavaan's logLik", {
  d <- lp_data()
  fit <- fit_sem(lp_m, d, information = "expected", meanstructure = FALSE, fixed_x = TRUE)
  lav <- lp_lavaan(lp_m, d, list())
  expect_equal(as.numeric(logLik(fit)), as.numeric(lavaan::logLik(lav)), tolerance = 1e-8)
  tab <- medfit:::.sem_settings_table(fit)
  expect_identical(tab$used[tab$setting == "logLik basis"], "conditional on X, C")
  expect_false(tab$differs[tab$setting == "logLik basis"])
  free <- fit_sem(lp_m, d, information = "expected", meanstructure = FALSE, fixed_x = FALSE)
  expect_true(medfit:::.sem_settings_table(free)$differs[tab$setting == "logLik basis"])
  expect_gt(abs(as.numeric(logLik(free)) - as.numeric(lavaan::logLik(lav))), 1)
})

test_that("planted defect: a wrong registry default makes the probe report a mismatch", {
  case <- lp_cases()[[1]]
  expect_true(all(lp_probe(case)$ok))
  orig <- medfit:::.sem_lavaan_defaults
  testthat::local_mocked_bindings(
    .sem_lavaan_defaults = function(f) {
      out <- orig(f)
      out$information <- "observed"
      out
    },
    .package = "medfit"
  )
  res <- lp_probe(case)
  expect_identical(res$field[!res$ok], "information")
  expect_identical(res$kind[!res$ok], "default")
})

test_that("planted defect: a wrong estimator row makes the probes report a mismatch", {
  orig <- medfit:::.sem_lavaan_estimator_options
  testthat::local_mocked_bindings(
    .sem_lavaan_estimator_options = function() {
      out <- orig()
      out$MLR["se"] <- "standard"
      out$MLR["test"] <- "standard"
      out
    },
    .package = "medfit"
  )
  res <- lp_estimator_table()
  expect_identical(res$field[res$registry != res$lavaan], c("test", "se"))
  # the used key of a fit takes its test from the same table
  case <- lp_cases()[[2]]
  res2 <- lp_probe(case)
  expect_true(any(!res2$ok & res2$field == "test" & res2$kind == "used"))
})

# B5: how often does a default medfit fit differ from lavaan's own defaults? Measured against lavInspect, not the
# registry's lavaan column: the fields where what the medfit fit used differs from `lavaan::sem(model, data)`. The old
# rate (no qualification) is 11 of 11; under qualification (a difference counts only if it can change a printed number)
# it is 2 of 11: the two over-identified fits where the observed and the expected information differ. Saturated
# models (df 0) never qualify (test-sem-settings-qualify.R, QA cell 3c).
test_that("every typical default fit differs from lavaan's defaults in information and mean structure only", {
  differing <- 0L
  qualifying <- 0L
  for (case in lp_default_cases()) {
    fit <- suppressWarnings(suppressMessages(do.call(fit_sem, c(list(case$model, case$data), case$medfit))))
    u <- medfit:::.sem_settings_used(medfit:::.sem_settings_features(fit))
    lav <- lp_keys(lp_lavaan(case$model, case$data, list()))
    set <- function(v) paste(sort(v, method = "radix"), collapse = ",")
    used <- c(estimator = u$estimator, test = u$test, se = u$se, information = u$information,
              fixed_x = set(u$fixed_x), meanstructure = as.character(u$meanstructure), missing = u$missing)
    ref <- c(estimator = lav$estimator, test = lav$test, se = lav$se, information = lav$information,
             fixed_x = set(lav$fixed_x), meanstructure = as.character(lav$meanstructure), missing = lav$missing)
    expect_identical(names(used)[used != ref], c("information", "meanstructure"), info = case$name)
    tab <- medfit:::.sem_settings_table(fit)
    expect_identical(tab$setting[tab$differs], c("information", "mean structure"), info = case$name)
    differing <- differing + any(tab$differs)
    qualifying <- qualifying + (nrow(medfit:::.sem_settings_flagged(tab)) > 0L)
  }
  expect_identical(differing, length(lp_default_cases())) # the old rate: every default fit differs
  expect_identical(qualifying, 2L) # the rate under qualification
})

# The information verdict against lavaan's own flip, on models with products (lavaan fits them): where the registry
# measures (the engine allows expected information) it agrees with whether lavaan's standard errors move when
# information goes from observed to expected; where the engine refuses expected information the row is "not measured".
test_that("information on product models: the registry's verdict equals lavaan's flip, or the row is not measured", {
  d <- lp_prod_data()
  flip <- lp_information_flip()
  for (i in seq_len(nrow(flip))) {
    info <- paste(flip$model[i], flip$estimator[i])
    expect_true(flip$registry_measured[i], info = info)
    expect_identical(flip$registry_can_change[i], flip$lavaan_moved[i], info = info)
  }
  endo <- suppressWarnings(suppressMessages(fit_sem("M ~ X\nY ~ M + X + M:X", d, se_type = "sandwich")))
  row <- medfit:::.sem_settings_table(endo)
  row <- row[row$setting == "information", ]
  expect_false(row$measured)
  expect_false(row$qualifies)
  expect_identical(row$note, "not measured")
})

# The logLik of a fit with a product term against lavaan's, measured: where the product has only exogenous factors
# (or there is no product) lavaan fixes the product column like the engine does and the two log likelihoods are
# equal; with an endogenous factor lavaan models the product column (free variance, `exo` 0) and the log likelihoods
# differ. lavaan on the same product as a plain data column holds it fixed and reproduces ours, which isolates the
# cause. The registry flags the logLik basis for the last kind only.
test_that("logLik against lavaan: equal without a product and with an exogenous product, not with an endogenous one", {
  d <- lp_prod_data()
  d$MX <- d$M * d$X
  lav_logl <- function(model, data = d) {
    f <- lp_lavaan(model, data, list(information = "observed", meanstructure = TRUE))
    lavaan::fitMeasures(f, "logl")[[1]]
  }
  logl <- function(model) {
    as.numeric(stats::logLik(suppressWarnings(suppressMessages(fit_sem(model, d, se_type = "sandwich")))))
  }
  flagged <- function(model) {
    fit <- suppressWarnings(suppressMessages(fit_sem(model, d, se_type = "sandwich")))
    tab <- medfit:::.sem_settings_table(fit)
    tab$qualifies[tab$setting == "logLik basis"]
  }
  none <- "M ~ X\nY ~ M + X + Z"
  exo <- "M ~ X\nY ~ M + X + Z + X:Z"
  endo <- "M ~ X\nY ~ M + X + M:X"
  expect_equal(logl(none), lav_logl(none), tolerance = 1e-6)
  expect_equal(logl(exo), lav_logl(exo), tolerance = 1e-6)
  # a latent outcome with an exogenous product, and a product with a latent-variable indicator: lavaan fixes both
  expect_equal(logl(lp_lat), lav_logl(lp_lat), tolerance = 1e-6)
  ind <- "F =~ y1 + y2 + y3 + y4\nF ~ X\nY ~ F + X + y1:X"
  expect_equal(logl(ind), lav_logl(ind), tolerance = 1e-6)
  expect_false(flagged(lp_lat))
  expect_false(flagged(ind))
  expect_gt(abs(logl(endo) - lav_logl(endo)), 10)
  # the cause: lavaan frees the variance of the product column; as a plain data column it is fixed and the values agree
  pt <- lavaan::parTable(lp_lavaan(endo, d, list(information = "observed", meanstructure = TRUE)))
  expect_false("M:X" %in% pt$lhs[pt$exo == 1L])
  expect_true(any(pt$lhs == "M:X" & pt$op == "~~" & pt$rhs == "M:X" & pt$free > 0))
  expect_equal(logl(endo), lav_logl("M ~ X\nY ~ M + X + MX"), tolerance = 1e-6)
  # the registry says exactly this much
  expect_false(flagged(none))
  expect_false(flagged(exo))
  expect_true(flagged(endo))
})

# The standard-error claim of the endogenous-product wording, measured: the estimates equal lavaan's, the standard
# errors equal lavaan's under observed information, and differ from lavaan's default (expected) information, so
# "unchanged under observed information" is the true statement. The same holds when our fit models the product too
# (fixed_x subset, fixed_x = FALSE), where our logLik differs from lavaan's default.
test_that("endogenous product: estimates and observed-information SEs equal lavaan's, expected ones do not", {
  withr::local_seed(1)
  n <- 400L
  x <- stats::rbinom(n, 1, 0.5)
  cv <- stats::rnorm(n)
  m <- 0.5 * x + 0.3 * cv + stats::rnorm(n)
  d <- data.frame(X = x, C = cv, M = m, Y = 0.3 * x + 0.4 * m + 0.2 * x * m + 0.2 * cv + stats::rnorm(n))
  model <- "M ~ X + C\nY ~ M + X + C + M:X"
  reg <- function(f) {
    p <- lavaan::parameterEstimates(f)
    p <- p[p$op == "~", ]
    list(est = stats::setNames(p$est, paste0(p$lhs, "~", p$rhs)), se = stats::setNames(p$se, paste0(p$lhs, "~", p$rhs)))
  }
  lav_obs <- reg(lp_lavaan(model, d, list(information = "observed", meanstructure = TRUE)))
  lav_def <- reg(lp_lavaan(model, d, list(meanstructure = TRUE)))
  lav_ll <- lavaan::fitMeasures(lp_lavaan(model, d, list(meanstructure = TRUE)), "logl")[[1]]
  for (args in list(list(), list(fixed_x = "X"), list(fixed_x = FALSE))) {
    fit <- suppressWarnings(suppressMessages(do.call(fit_sem, c(list(model, d), args))))
    nm <- names(lav_obs$est)
    se <- sqrt(diag(vcov(fit)))[nm]
    expect_lt(max(abs(coef(fit)[nm] - lav_obs$est)), 1e-8)
    expect_lt(max(abs(se - lav_obs$se)), 1e-8)
    expect_gt(max(abs(se - lav_def$se)), 1e-3)
    # our logLik is not lavaan's default one in any of the three, so the rows are right to differ
    expect_gt(abs(as.numeric(stats::logLik(fit)) - lav_ll), 1)
    tab <- medfit:::.sem_settings_table(fit)
    expect_true(tab$qualifies[tab$setting == "logLik basis"])
  }
})

# Two limits of the endogenous-product statement, measured so the documentation says no more than is true:
# (1) an indicator that is also a regression target counts as endogenous, a measurement-only indicator does not;
# (2) a product of exogenous variables with SEVERAL outcomes: the engine fixes the auto-added residual covariance
# between outcomes at zero (lavaan frees it), so the log likelihoods differ slightly; with a single outcome they agree.
# The settings note does not flag (2).
test_that("indicator targets and multi-outcome exogenous products: what is flagged and what is documented as a limit", {
  d <- lp_prod_data()
  d$y1 <- d$y1 + 0.4 * d$X
  lav_logl <- function(model) lavaan::fitMeasures(lp_lavaan(model, d, list(meanstructure = TRUE)), "logl")[[1]]
  fit <- function(model) suppressWarnings(suppressMessages(fit_sem(model, d)))
  flagged <- function(f) {
    tab <- medfit:::.sem_settings_table(f)
    tab$qualifies[tab$setting == "logLik basis"]
  }
  exo <- function(model, col) {
    pt <- lavaan::parTable(lp_lavaan(model, d, list(meanstructure = TRUE)))
    pt$exo[pt$lhs == col & pt$op == "~~" & pt$rhs == col]
  }
  meas <- "F =~ y1 + y2 + y3 + y4\nF ~ X\nY ~ F + X + y2:X"
  both <- "F =~ y1 + y2 + y3 + y4\nF ~ X\ny2 ~ X\nY ~ F + X + y2:X"
  expect_identical(exo(meas, "y2:X"), 1L)
  expect_equal(as.numeric(stats::logLik(fit(meas))), lav_logl(meas), tolerance = 1e-6)
  expect_false(flagged(fit(meas)))
  expect_identical(exo(both, "y2:X"), 0L)
  expect_gt(abs(as.numeric(stats::logLik(fit(both))) - lav_logl(both)), 10)
  expect_true(flagged(fit(both)))
  one <- "Y ~ X + Z + X:Z"
  two <- "Y ~ X + Z + X:Z\nW ~ X"
  expect_equal(as.numeric(stats::logLik(fit(one))), lav_logl(one), tolerance = 1e-8)
  # the gap depends on the draw of the second outcome: seeded, five draws, bounded relative to the log likelihood
  # (measured over twelve seeds: 1e-5 to 3.5e-3 of |logLik|)
  for (seed in 1:5) {
    d$W <- withr::with_seed(100L + seed, 0.3 * d$X + stats::rnorm(nrow(d)))
    ll <- as.numeric(stats::logLik(fit(two)))
    gap <- abs(ll - lav_logl(two)) / abs(ll)
    expect_gt(gap, 1e-8)
    expect_lt(gap, 1e-2)
    expect_false(flagged(fit(two)))
  }
})

# A product with an endogenous factor that the fit models itself (a fixed_x subset without it, or fixed_x = FALSE)
# has a log likelihood that still differs from lavaan's: lavaan's product column has no covariance to the fixed
# exogenous variables and the engine's likelihood carries one. Measured on three draws and four configurations; the
# logLik basis is flagged for every one of them, and an exogenous product stays unflagged.
test_that("a modeled endogenous product still differs from lavaan's logLik and is flagged; exogenous ones not", {
  for (seed in c(3L, 88L, 19L)) {
    d <- withr::with_seed(seed, {
      n <- 350L
      x <- stats::rnorm(n)
      cv <- stats::rnorm(n)
      m <- 0.4 * x + 0.2 * cv + stats::rnorm(n)
      data.frame(X = x, C = cv, M = m, Y = 0.4 * m + 0.2 * x + 0.2 * cv + 0.2 * m * x + stats::rnorm(n))
    })
    cases <- list(
      list("M ~ X\nY ~ M + X + M:X", list(), list()),
      list("M ~ X\nY ~ M + X + M:X", list(fixed_x = "X"), list()),
      list("M ~ X\nY ~ M + X + M:X", list(fixed_x = FALSE), list(fixed.x = FALSE)),
      list("M ~ X + C\nY ~ M + X + C + M:X", list(fixed_x = c("X", "C")), list())
    )
    for (cs in cases) {
      fit <- suppressWarnings(suppressMessages(do.call(fit_sem, c(list(cs[[1]], d), cs[[2]]))))
      lav <- lp_lavaan(cs[[1]], d, c(list(meanstructure = TRUE), cs[[3]]))
      gap <- abs(as.numeric(stats::logLik(fit)) - lavaan::fitMeasures(lav, "logl")[[1]])
      tab <- medfit:::.sem_settings_table(fit)
      info <- paste(seed, cs[[1]], paste(names(cs[[2]]), collapse = ","))
      expect_gt(gap, 1e-3, label = info)
      expect_true(tab$qualifies[tab$setting == "logLik basis"], info = info)
    }
    exo <- "M ~ X\nY ~ M + X + C + X:C"
    fit <- suppressWarnings(suppressMessages(fit_sem(exo, d)))
    expect_equal(as.numeric(stats::logLik(fit)),
                 lavaan::fitMeasures(lp_lavaan(exo, d, list(meanstructure = TRUE)), "logl")[[1]], tolerance = 1e-8)
    expect_false(any(medfit:::.sem_settings_table(fit)$qualifies[medfit:::.sem_settings_ids == "logLik basis"]))
  }
})
