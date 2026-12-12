# D5/D6: the internal settings registry behind the `Settings:` table, the `Differs from lavaan` line and the `Most
# likely to change results` note of print() and summary() of SEMFit (R/sem-settings.R). Pure functions of the fitted
# object: no lavaan call (the lavaan column is static; test-sem-settings-lavaan-probe.R checks it against lavaan, and
# test-sem-settings-qualify.R checks the qualification rules against refits). Planted defect: a registry that lets a
# no-op setting qualify, or reverses the tier order, must change the settings the note names.

ss_ids <- c("estimator", "test statistic", "std. errors", "information", "fixed_x", "mean structure",
            "missing data", "logLik basis")

ss_tab <- function(fit) medfit:::.sem_settings_table(fit)
ss_row <- function(tab, id) as.list(tab[tab$setting == id, , drop = FALSE])
ss_flag <- function(tab) medfit:::.sem_settings_flagged(tab)$setting

test_that("the registry has one row per setting, with a tier and an order", {
  tab <- ss_tab(ss_cases()$ml)
  expect_identical(tab$setting, ss_ids)
  expect_identical(tab$tier, c(1L, 1L, 1L, 1L, 2L, 1L, 1L, 2L))
  expect_identical(sort(tab$order), 1:8)
  expect_true(all(c("used", "lavaan", "differs", "can_change", "qualifies", "note") %in% names(tab)))
  expect_false(anyNA(tab$used))
  expect_false(anyNA(tab$lavaan))
  expect_true(all(nzchar(tab$used)) && all(nzchar(tab$lavaan)))
  # inside a tier: std. errors before test statistic, fixed_x before logLik basis
  o <- stats::setNames(tab$order, tab$setting)
  expect_lt(o[["std. errors"]], o[["test statistic"]])
  expect_lt(o[["fixed_x"]], o[["logLik basis"]])
})

test_that("a default fit differs from lavaan only in settings that change no reported number", {
  tab <- ss_tab(ss_cases()$ml)
  expect_identical(tab$setting[tab$differs], c("information", "mean structure"))
  expect_identical(ss_row(tab, "information")$used, "observed")
  expect_identical(ss_row(tab, "information")$lavaan, "expected")
  expect_identical(ss_row(tab, "mean structure")$used, "yes")
  expect_identical(ss_row(tab, "mean structure")$lavaan, "no")
  expect_identical(ss_row(tab, "estimator")$used, "ML")
  expect_identical(ss_row(tab, "fixed_x")$used, "X, C")
  expect_identical(ss_row(tab, "fixed_x")$lavaan, "X, C")
  expect_false(any(tab$qualifies))
  expect_identical(nrow(medfit:::.sem_settings_flagged(tab)), 0L)
  expect_identical(tab$note[tab$differs], c("no effect on reported numbers", "adds intercepts only"))
})

test_that("a fit set to lavaan's defaults matches on every row", {
  fit <- fit_sem(ss_model, ss_data(), information = "expected", meanstructure = FALSE, fixed_x = TRUE)
  tab <- ss_tab(fit)
  expect_false(any(tab$differs))
  expect_false(any(tab$qualifies))
  expect_true(all(tab$note == "-"))
})

test_that("the estimator rows carry the lavaan values of the same estimator", {
  cs <- ss_cases()
  mlr <- ss_tab(cs$mlr)
  expect_identical(ss_row(mlr, "estimator")$used, "MLR")
  expect_identical(ss_row(mlr, "test statistic")$used, "Yuan-Bentler")
  expect_identical(ss_row(mlr, "std. errors")$used, "sandwich (robust)")
  expect_identical(ss_row(mlr, "std. errors")$note, "= lavaan MLR")
  # a saturated fit has no model test: the scaled statistic differs in name only and stays out of the note
  expect_identical(ss_row(mlr, "test statistic")$note, "no effect on reported numbers")
  expect_identical(ss_flag(mlr), c("estimator", "std. errors"))
  # with degrees of freedom the scaled test counts; tier 1 in static order (information is a no-op in a path model)
  over <- ss_tab(fit_sem("M ~ a*X + C\nY ~ b*M + C + 0*X", ss_data(), estimator = "MLR"))
  expect_identical(ss_row(over, "test statistic")$note, "= lavaan MLR")
  expect_identical(ss_flag(over), c("estimator", "std. errors", "test statistic"))
  expect_true(ss_row(mlr, "information")$differs)
  expect_false(ss_row(mlr, "information")$qualifies)
  expect_identical(ss_row(ss_tab(cs$mlm), "test statistic")$used, "Satorra-Bentler")
  mlf <- ss_tab(cs$mlf)
  expect_identical(ss_row(mlf, "information")$used, "first-order")
  expect_identical(ss_row(mlf, "information")$note, "= lavaan MLF")
  expect_identical(ss_row(mlf, "std. errors")$differs, FALSE)
  expect_identical(ss_flag(mlf), c("estimator", "information"))
})

test_that("a user override of the SEs under MLR is not reported as lavaan's MLR", {
  fit <- fit_sem(ss_model, ss_data(), estimator = "MLR", se_type = "model")
  r <- ss_row(ss_tab(fit), "std. errors")
  expect_identical(r$used, "model-based")
  expect_false(r$note == "= lavaan MLR")
})

test_that("rows that do not apply print n/a, stay out of qualification, and are never blank", {
  cs <- ss_cases()
  for (nm in c("twolevel", "fiml", "weighted")) {
    tab <- ss_tab(cs[[nm]])
    r <- ss_row(tab, "test statistic")
    expect_identical(r$used, "n/a", info = nm)
    expect_false(r$can_change, info = nm)
    expect_false(r$qualifies, info = nm)
    expect_identical(r$note, "not reported", info = nm)
  }
  w <- ss_tab(cs$weighted)
  expect_identical(ss_row(w, "logLik basis")$used, "n/a")
  expect_false(ss_row(w, "logLik basis")$qualifies)
  fiml <- ss_tab(cs$fiml)
  expect_identical(ss_row(fiml, "missing data")$used, "FIML")
  expect_identical(ss_row(fiml, "missing data")$lavaan, "listwise")
  expect_identical(ss_row(fiml, "mean structure")$used, "yes")
  two <- ss_tab(cs$twolevel)
  expect_identical(ss_row(two, "std. errors")$used, "model-based")
  expect_identical(ss_row(two, "information")$lavaan, "observed")
  expect_identical(ss_row(two, "mean structure")$lavaan, "yes")
  expect_identical(ss_row(two, "fixed_x")$used, "none")
  # lavaan's two-level logLik does not depend on fixed.x: the basis never differs; fixed_x is a tier-1 item there
  expect_false(ss_row(two, "logLik basis")$differs)
  expect_identical(ss_flag(two), "fixed_x")
  expect_identical(ss_row(two, "fixed_x")$tier, 1L)
  for (nm in names(cs)) expect_false(any(ss_tab(cs[[nm]])$used == ""), info = nm)
})

test_that("a model that writes an intercept turns lavaan's mean structure on", {
  fit <- fit_sem(paste0(ss_model, "\nM ~ 1"), ss_data(), fixed_x = TRUE)
  expect_identical(ss_row(ss_tab(fit), "mean structure")$lavaan, "yes")
  expect_false(ss_row(ss_tab(fit), "mean structure")$differs)
})

test_that("the note names the lowest tier with a qualifying setting, all of it, in static order", {
  mk <- function(qualifies) {
    data.frame(setting = ss_ids, tier = c(1L, 1L, 1L, 1L, 2L, 1L, 1L, 2L), order = c(1L, 4L, 2L, 3L, 6L, 7L, 5L, 8L),
               qualifies = qualifies, stringsAsFactors = FALSE)
  }
  q <- rep(FALSE, 8L)
  expect_identical(nrow(medfit:::.sem_settings_flagged(mk(q))), 0L)
  q[8] <- TRUE
  expect_identical(ss_flag(mk(q)), "logLik basis")
  q[5] <- TRUE
  expect_identical(ss_flag(mk(q)), c("fixed_x", "logLik basis")) # fixed_x before logLik basis
  q[c(2, 3)] <- TRUE # tier 1 outranks tier 2, and std. errors goes before test statistic
  expect_identical(ss_flag(mk(q)), c("std. errors", "test statistic"))
  q[1] <- TRUE
  expect_identical(ss_flag(mk(q)), c("estimator", "std. errors", "test statistic"))
  # a tier-2 setting promoted to tier 1 (fixed_x with missing exogenous values) joins the tier-1 list in its order
  tab <- mk(c(FALSE, FALSE, TRUE, FALSE, TRUE, FALSE, TRUE, TRUE))
  tab$tier[tab$setting == "fixed_x"] <- 1L
  expect_identical(ss_flag(tab), c("std. errors", "missing data", "fixed_x"))
})

test_that("planted defect: reversing the tiers or letting a no-op qualify changes the note", {
  tab <- ss_tab(fit_sem("M ~ a*X + C\nY ~ b*M + C + 0*X", ss_data(), estimator = "MLR"))
  tab$qualifies[tab$setting %in% c("fixed_x", "logLik basis")] <- TRUE
  expect_identical(ss_flag(tab), c("estimator", "std. errors", "test statistic"))
  tab$tier <- 3L - tab$tier # the defect: the tiers reversed
  expect_identical(ss_flag(tab), c("fixed_x", "logLik basis"))
  # the mock makes every setting able to change a number: the default ML fit then has a note
  testthat::local_mocked_bindings(
    .sem_settings_can_change = function(f, u) stats::setNames(rep(TRUE, 8L), medfit:::.sem_settings_ids),
    .package = "medfit"
  )
  expect_identical(ss_flag(ss_tab(ss_cases()$ml)), c("information", "mean structure"))
})

test_that("a hand-built SEMFit resolves without an engine record, and unknown records never qualify", {
  tab <- ss_tab(hand_semfit())
  expect_identical(tab$setting, ss_ids)
  expect_identical(ss_row(tab, "estimator")$used, "ML")
  expect_identical(ss_row(tab, "mean structure")$used, "no")
  # no fixed_x record: the fixed set and the logLik basis are unknown (n/a), not "none"
  expect_identical(ss_row(tab, "fixed_x")$used, "n/a")
  expect_identical(ss_row(tab, "logLik basis")$used, "n/a")
  expect_identical(nrow(medfit:::.sem_settings_flagged(tab)), 0L)
  # no engine record: the information matrices cannot be compared; the row says so and is not called harmless
  info <- ss_row(tab, "information")
  expect_false(info$measured)
  expect_identical(info$note, "not measured")
  block <- paste(medfit:::.sem_settings_block(tab), collapse = " ")
  expect_match(block, "The effect of information on reported numbers was not measured.", fixed = TRUE)
  expect_false(grepl("do not change", block, fixed = TRUE))
  # a record of "no fixed variables" is known: the sets then differ
  known <- ss_tab(hand_semfit(internals = list(fixed_x = character())))
  expect_identical(ss_row(known, "fixed_x")$used, "none")
  expect_identical(ss_flag(known), c("fixed_x", "logLik basis"))
})
