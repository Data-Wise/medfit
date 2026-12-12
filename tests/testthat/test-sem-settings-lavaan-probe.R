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

lp_keys <- function(fit) {
  o <- lavaan::lavInspect(fit, "options")
  scaled <- setdiff(o$test, c("standard", "browne.residual.nt.model", "browne.residual.nt"))
  orig <- fit@Options$estimator.orig
  pt <- lavaan::parTable(fit)
  list(
    estimator = if (is.null(orig) || identical(orig, "default")) "ML" else orig,
    test = if (length(scaled)) scaled[1L] else "standard", se = o$se, information = o$information[1L],
    fixed_x = sort(unique(pt$lhs[pt$exo == 1L]), method = "radix"), meanstructure = o$meanstructure,
    missing = o$missing
  )
}

lp_data <- function() ss_data()
lp_na_data <- function() {
  d <- ss_data()
  d$M[c(5, 40, 90)] <- NA
  d$Y[c(12, 60)] <- NA
  d
}
lp_m <- "M ~ X + C\nY ~ M + X + C"

# products, a latent outcome, sampling weights and a factor predictor (lavaan fits all four; the factor is given to
# lavaan as its dummy columns)
lp_prod_data <- function() {
  withr::local_seed(8)
  n <- 300L
  x <- stats::rnorm(n)
  z <- stats::rnorm(n)
  l <- 0.5 * x + 0.3 * z + 0.3 * x * z + stats::rnorm(n)
  d <- data.frame(y1 = l + stats::rnorm(n), y2 = 0.8 * l + stats::rnorm(n), y3 = 0.7 * l + stats::rnorm(n),
                  y4 = 0.6 * l + stats::rnorm(n), X = x, Z = z, M = 0.4 * x + stats::rnorm(n))
  d$Y <- 0.3 * d$M + 0.2 * x + 0.2 * z + 0.25 * x * z + stats::rnorm(n)
  d$w0 <- stats::runif(n, 0.5, 2)
  d
}
lp_factor_data <- function() {
  withr::local_seed(12)
  n <- 300L
  d <- data.frame(X = stats::rnorm(n), C = stats::rnorm(n))
  d$M <- 0.45 * d$X + stats::rnorm(n)
  d$Y <- 0.35 * d$M + 0.2 * d$C + stats::rnorm(n)
  d$g <- factor(sample(c("a", "b", "c"), n, TRUE))
  d
}
lp_factor_lav_data <- function() {
  d <- lp_factor_data()
  mm <- stats::model.matrix(~g, d)
  d$g_b <- mm[, "gb"]
  d$g_c <- mm[, "gc"]
  d
}
lp_lat <- "F =~ y1 + y2 + y3 + y4\nF ~ X + Z + X:Z"

# case: name, model, data, medfit args, lavaan args for "the same configuration", lavaan args for "the defaults"
lp_cases <- function() {
  d <- lp_data()
  wd <- lp_data()
  wd$w0 <- stats::runif(nrow(wd), 0.5, 2)
  tl <- ss_data_twolevel()
  list(
    list(name = "default ML", model = lp_m, data = d, medfit = list(), lav_same = list(information = "observed",
                                                                                       meanstructure = TRUE)),
    list(name = "MLR", model = lp_m, data = d, medfit = list(estimator = "MLR"),
         lav_same = list(estimator = "MLR", meanstructure = TRUE)),
    list(name = "MLM", model = lp_m, data = d, medfit = list(estimator = "MLM"),
         lav_same = list(estimator = "MLM", meanstructure = TRUE)),
    list(name = "MLMV", model = lp_m, data = d, medfit = list(estimator = "MLMV"),
         lav_same = list(estimator = "MLMV", meanstructure = TRUE)),
    list(name = "MLMVS", model = lp_m, data = d, medfit = list(estimator = "MLMVS"),
         lav_same = list(estimator = "MLMVS", meanstructure = TRUE)),
    list(name = "MLF", model = lp_m, data = d, medfit = list(estimator = "MLF"),
         lav_same = list(estimator = "MLF", meanstructure = TRUE)),
    list(name = "lavaan-like ML", model = lp_m, data = d,
         medfit = list(information = "expected", meanstructure = FALSE, fixed_x = TRUE),
         lav_same = list(information = "expected", meanstructure = FALSE, fixed.x = TRUE)),
    list(name = "fixed_x FALSE, no means", model = lp_m, data = d,
         medfit = list(fixed_x = FALSE, meanstructure = FALSE, information = "expected"),
         lav_same = list(fixed.x = FALSE, meanstructure = FALSE, information = "expected")),
    list(name = "meanstructure TRUE, fixed_x FALSE", model = lp_m, data = d,
         medfit = list(fixed_x = FALSE, meanstructure = TRUE, information = "expected"),
         lav_same = list(fixed.x = FALSE, meanstructure = TRUE, information = "expected")),
    list(name = "sandwich SEs under ML", model = lp_m, data = d, medfit = list(se_type = "sandwich"),
         lav_same = list(se = "robust.huber.white", information = "observed", meanstructure = TRUE)),
    list(name = "intercept statement", model = paste0(lp_m, "\nM ~ 1"), data = d,
         medfit = list(fixed_x = TRUE, information = "expected"),
         lav_same = list(fixed.x = TRUE, information = "expected")),
    list(name = "variance statement frees an exogenous variable", model = paste0(lp_m, "\nX ~~ X"), data = d,
         medfit = list(information = "expected", meanstructure = FALSE),
         lav_same = list(information = "expected", meanstructure = FALSE)),
    list(name = "covariance statement frees both", model = paste0(lp_m, "\nX ~~ C"), data = d,
         medfit = list(information = "expected", meanstructure = FALSE),
         lav_same = list(information = "expected", meanstructure = FALSE)),
    list(name = "FIML", model = "M ~ X\nY ~ M + X", data = lp_na_data(),
         medfit = list(missing = "fiml", fixed_x = FALSE),
         lav_same = list(missing = "fiml", fixed.x = FALSE)),
    list(name = "product of exogenous variables, ML", model = "Y ~ M + X + Z + X:Z\nM ~ X", data = lp_prod_data(),
         medfit = list(information = "observed"), lav_same = list(information = "observed", meanstructure = TRUE)),
    list(name = "product of exogenous variables, MLR", model = "Y ~ M + X + Z + X:Z\nM ~ X", data = lp_prod_data(),
         medfit = list(estimator = "MLR"), lav_same = list(estimator = "MLR", meanstructure = TRUE)),
    list(name = "latent outcome with a product, ML", model = lp_lat, data = lp_prod_data(),
         medfit = list(information = "observed"), lav_same = list(information = "observed", meanstructure = TRUE)),
    list(name = "product of an endogenous variable, sandwich", model = "M ~ X\nY ~ M + X + M:X", data = lp_prod_data(),
         # lavaan does not fix a product column with an endogenous factor (its exo set is X only), while the engine
         # holds it fixed with X, so the "used" fixed sets cannot be configured alike: the probe leaves that column out
         # of the "used" comparison; the "default" column (X only) is compared as it is, and the logLik claim has
         # its own oracle below
         drop_x = "M:X", medfit = list(se_type = "sandwich"),
         lav_same = list(se = "robust.huber.white", information = "observed", meanstructure = TRUE)),
    list(name = "sampling weights, sandwich", model = lp_m, data = wd,
         medfit = list(se_type = "sandwich", weights = wd$w0),
         lav_same = list(sampling.weights = "w0", meanstructure = TRUE)),
    list(name = "factor predictor", model = "M ~ g + C\nY ~ M + g + C", data = lp_factor_data(),
         lav_model = "M ~ g_b + g_c + C\nY ~ M + g_b + g_c + C", lav_data = lp_factor_lav_data(),
         medfit = list(information = "expected", meanstructure = FALSE),
         lav_same = list(information = "expected", meanstructure = FALSE)),
    list(name = "two-level", model = ss_model_twolevel, data = tl, medfit = list(cluster = "cluster"),
         lav_same = list(cluster = "cluster", fixed.x = FALSE, information = "observed"))
  )
}

# B5 (2026-12-11): typical default fits (`fit_sem()` with default arguments) on the bundled demo data; probed against
# lavaan's own defaults only, because medfit's defaults are the question. `fit_mediation(engine = "sem")` returns a
# MediationData and passes these same defaults to `fit_sem()`, so it is not a separate case.
lp_default_cases <- function() {
  d <- mediation_demo
  mk <- function(name, model) list(name = name, model = model, data = d, medfit = list(), default_only = TRUE)
  list(
    mk("demo simple mediation", "mediator1 ~ treatment\noutcome ~ mediator1 + treatment"),
    mk("demo labeled paths", "mediator1 ~ a*treatment\noutcome ~ b*mediator1 + treatment\nab := a*b"),
    mk("demo with covariates", paste0("mediator1 ~ treatment + covariate1 + covariate2\n",
                                      "outcome ~ mediator1 + treatment + covariate1 + covariate2")),
    mk("demo serial", paste0("mediator1 ~ treatment\nmediator2 ~ mediator1 + treatment\n",
                             "outcome ~ mediator2 + mediator1 + treatment")),
    mk("demo parallel", paste0("mediator1 ~ treatment\nmediator2 ~ treatment\n",
                               "outcome ~ mediator1 + mediator2 + treatment\nmediator1 ~~ mediator2")),
    mk("demo parallel with covariate", paste0("mediator1 ~ treatment + covariate1\n",
                                              "mediator2 ~ treatment + covariate1\n",
                                              "outcome ~ mediator1 + mediator2 + treatment + covariate1\n",
                                              "mediator1 ~~ mediator2")),
    mk("demo serial, three mediators", paste0("mediator1 ~ treatment\nmediator2 ~ mediator1 + treatment\n",
                                              "mediator3 ~ mediator2 + treatment\n",
                                              "outcome ~ mediator3 + mediator1 + treatment")),
    mk("demo over-identified", "mediator1 ~ treatment + covariate1\noutcome ~ mediator1 + covariate2"),
    mk("demo with an interaction outcome", paste0("mediator1 ~ treatment + covariate1\n",
                                                  "outcome_int ~ mediator1 + treatment + covariate1")),
    mk("demo serial with a covariate", paste0("mediator1 ~ treatment + covariate1\n",
                                              "mediator2 ~ mediator1 + treatment + covariate1\n",
                                              "outcome ~ mediator2 + treatment + covariate1")),
    mk("demo parallel, over-identified", paste0("mediator1 ~ treatment\nmediator2 ~ treatment\n",
                                                "outcome ~ mediator1 + mediator2\nmediator1 ~~ mediator2"))
  )
}

lp_lavaan <- function(model, data, args) {
  suppressWarnings(suppressMessages(do.call(lavaan::sem, c(list(model, data), args))))
}

# One data frame of comparisons for a case; `ok` is FALSE where the registry and lavaan disagree.
lp_probe <- function(case) {
  fit <- suppressWarnings(suppressMessages(do.call(fit_sem, c(list(case$model, case$data), case$medfit))))
  f <- medfit:::.sem_settings_features(fit)
  u <- medfit:::.sem_settings_used(f)
  d <- medfit:::.sem_lavaan_defaults(f)
  def_args <- if (!is.null(case$medfit$cluster)) list(cluster = case$medfit$cluster) else list()
  lav_model <- if (is.null(case$lav_model)) case$model else case$lav_model
  lav_data <- if (is.null(case$lav_data)) case$data else case$lav_data
  lav_def <- lp_keys(lp_lavaan(lav_model, lav_data, def_args))
  default_only <- isTRUE(case$default_only)
  lav_same <- if (!default_only) lp_keys(lp_lavaan(lav_model, lav_data, case$lav_same))
  set <- function(v) paste(sort(setdiff(v, case$drop_x), method = "radix"), collapse = ",")
  set_all <- function(v) paste(sort(v, method = "radix"), collapse = ",")
  row <- function(kind, field, registry, lavaan) {
    data.frame(case = case$name, kind = kind, field = field, registry = as.character(registry),
               lavaan = as.character(lavaan), ok = identical(as.character(registry), as.character(lavaan)),
               stringsAsFactors = FALSE)
  }
  out <- rbind(
    row("default", "estimator", d$estimator, lav_def$estimator),
    row("default", "test", d$test, lav_def$test), row("default", "se", d$se, lav_def$se),
    row("default", "information", d$information, lav_def$information),
    row("default", "fixed_x", set_all(d$fixed_x), set_all(lav_def$fixed_x)),
    row("default", "meanstructure", d$meanstructure, lav_def$meanstructure),
    row("default", "missing", d$missing, lav_def$missing)
  )
  if (default_only) return(out)
  rbind(
    out,
    row("used", "estimator", u$estimator, lav_same$estimator),
    if (!identical(u$test, "n/a")) row("used", "test", u$test, lav_same$test),
    row("used", "se", u$se, lav_same$se), row("used", "information", u$information, lav_same$information),
    row("used", "fixed_x", set(u$fixed_x), set(lav_same$fixed_x)),
    row("used", "meanstructure", u$meanstructure, lav_same$meanstructure),
    row("used", "missing", u$missing, switch(lav_same$missing, ml = "ml", lav_same$missing))
  )
}

lp_all <- function() do.call(rbind, lapply(c(lp_cases(), lp_default_cases()), lp_probe))

test_that("the registry's lavaan column and used keys equal lavaan's resolved options", {
  res <- lp_all()
  bad <- res[!res$ok, , drop = FALSE]
  expect_identical(nrow(bad), 0L, info = paste(utils::capture.output(print(bad)), collapse = "\n"))
  expect_gt(nrow(res), 15L * 10L) # the probe really compared something
  expect_setequal(unique(res$case), vapply(c(lp_cases(), lp_default_cases()), `[[`, "", "name"))
})

# The estimator table against lavaan fitted with each estimator; one row per estimator and field.
lp_estimator_table <- function() {
  d <- lp_data()
  reg_all <- medfit:::.sem_lavaan_estimator_options()
  do.call(rbind, lapply(names(reg_all), function(e) {
    k <- lp_keys(lp_lavaan(lp_m, d, list(estimator = e)))
    reg <- reg_all[[e]]
    data.frame(estimator = e, field = c("estimator", "test", "se", "information"),
               registry = c(e, unname(reg[c("test", "se", "information")])),
               lavaan = c(k$estimator, k$test, k$se, k$information), stringsAsFactors = FALSE)
  }))
}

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
  models <- c(exo = "Y ~ M + X + Z + X:Z\nM ~ X", latent = lp_lat)
  for (nm in names(models)) {
    for (est in c("ML", "MLR")) {
      se <- function(info) {
        f <- lp_lavaan(models[[nm]], d, list(estimator = est, information = info))
        lavaan::parameterEstimates(f)$se
      }
      moved <- max(abs(se("observed") - se("expected")), na.rm = TRUE) > 1e-6
      fit <- suppressWarnings(suppressMessages(fit_sem(models[[nm]], d, estimator = est)))
      tab <- medfit:::.sem_settings_table(fit)
      row <- tab[tab$setting == "information", ]
      expect_true(row$measured, info = paste(nm, est))
      expect_identical(row$can_change, moved, info = paste(nm, est))
    }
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
