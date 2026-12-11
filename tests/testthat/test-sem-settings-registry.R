# D5/D6: the internal settings registry behind the `Settings:` table, the `Differs from lavaan` line and the
# `Largest difference from lavaan` note of print() and summary() of SEMFit (R/sem-settings.R). Pure functions of the
# fitted object: no lavaan call (the lavaan column is static; test-sem-settings-lavaan-probe.R checks it against
# lavaan). Planned defect: a registry whose severity order is reversed must pick a different top difference.

ss_ids <- c("estimator", "test statistic", "std. errors", "information", "fixed_x", "mean structure",
            "missing data", "logLik basis")

ss_tab <- function(fit) medfit:::.sem_settings_table(fit)
ss_row <- function(tab, id) as.list(tab[tab$setting == id, , drop = FALSE])

test_that("the registry has one row per setting, in severity order", {
  tab <- ss_tab(ss_cases()$ml)
  expect_identical(tab$setting, ss_ids)
  expect_identical(tab$rank, c(1L, 2L, 3L, 3L, 4L, 5L, 6L, 7L))
  expect_false(is.unsorted(tab$rank))
  expect_true(all(c("used", "lavaan", "differs", "note", "effect") %in% names(tab)))
  expect_false(anyNA(tab$used))
  expect_false(anyNA(tab$lavaan))
  expect_true(all(nzchar(tab$used)) && all(nzchar(tab$lavaan)))
})

test_that("a default fit differs from lavaan in information and mean structure", {
  tab <- ss_tab(ss_cases()$ml)
  expect_identical(tab$setting[tab$differs], c("information", "mean structure"))
  expect_identical(ss_row(tab, "information")$used, "observed")
  expect_identical(ss_row(tab, "information")$lavaan, "expected")
  expect_identical(ss_row(tab, "mean structure")$used, "yes")
  expect_identical(ss_row(tab, "mean structure")$lavaan, "no")
  expect_identical(ss_row(tab, "estimator")$used, "ML")
  expect_identical(ss_row(tab, "fixed_x")$used, "X, C")
  expect_identical(ss_row(tab, "fixed_x")$lavaan, "X, C")
  expect_identical(medfit:::.sem_settings_top(tab)$setting, "information")
})

test_that("a fit set to lavaan's defaults matches on every row", {
  fit <- fit_sem(ss_model, ss_data(), information = "expected", meanstructure = FALSE, fixed_x = TRUE)
  tab <- ss_tab(fit)
  expect_false(any(tab$differs))
  expect_null(medfit:::.sem_settings_top(tab))
  expect_true(all(tab$note == "-"))
})

test_that("the estimator rows carry the lavaan values of the same estimator", {
  cs <- ss_cases()
  mlr <- ss_tab(cs$mlr)
  expect_identical(ss_row(mlr, "estimator")$used, "MLR")
  expect_identical(ss_row(mlr, "test statistic")$used, "Yuan-Bentler")
  expect_identical(ss_row(mlr, "std. errors")$used, "sandwich (robust)")
  expect_identical(ss_row(mlr, "std. errors")$note, "= lavaan MLR")
  expect_identical(ss_row(mlr, "test statistic")$note, "= lavaan MLR")
  expect_identical(medfit:::.sem_settings_top(mlr)$setting, "estimator")
  expect_identical(ss_row(ss_tab(cs$mlm), "test statistic")$used, "Satorra-Bentler")
  mlf <- ss_tab(cs$mlf)
  expect_identical(ss_row(mlf, "information")$used, "first-order")
  expect_identical(ss_row(mlf, "information")$note, "= lavaan MLF")
  expect_identical(ss_row(mlf, "std. errors")$differs, FALSE)
})

test_that("a user override of the SEs under MLR is not reported as lavaan's MLR", {
  fit <- fit_sem(ss_model, ss_data(), estimator = "MLR", se_type = "model")
  r <- ss_row(ss_tab(fit), "std. errors")
  expect_identical(r$used, "model-based")
  expect_false(r$note == "= lavaan MLR")
})

test_that("rows that do not apply print n/a, never blank", {
  cs <- ss_cases()
  for (nm in c("twolevel", "fiml", "weighted")) {
    expect_identical(ss_row(ss_tab(cs[[nm]]), "test statistic")$used, "n/a", info = nm)
  }
  expect_identical(ss_row(ss_tab(cs$weighted), "logLik basis")$used, "n/a")
  fiml <- ss_tab(cs$fiml)
  expect_identical(ss_row(fiml, "missing data")$used, "FIML")
  expect_identical(ss_row(fiml, "missing data")$lavaan, "listwise")
  expect_identical(ss_row(fiml, "mean structure")$used, "yes")
  two <- ss_tab(cs$twolevel)
  expect_identical(ss_row(two, "std. errors")$used, "model-based")
  expect_identical(ss_row(two, "information")$lavaan, "observed")
  expect_identical(ss_row(two, "mean structure")$lavaan, "yes")
  expect_identical(ss_row(two, "fixed_x")$used, "none")
  for (nm in names(cs)) expect_false(any(ss_tab(cs[[nm]])$used == ""), info = nm)
})

test_that("a model that writes an intercept turns lavaan's mean structure on", {
  fit <- fit_sem(paste0(ss_model, "\nM ~ 1"), ss_data(), fixed_x = TRUE)
  expect_identical(ss_row(ss_tab(fit), "mean structure")$lavaan, "yes")
  expect_false(ss_row(ss_tab(fit), "mean structure")$differs)
})

test_that("the top difference is the first differing row by severity; ties go to the first row", {
  mk <- function(differs) {
    tab <- data.frame(setting = ss_ids, rank = c(1L, 2L, 3L, 3L, 4L, 5L, 6L, 7L), differs = differs,
                      stringsAsFactors = FALSE)
    tab
  }
  d <- rep(FALSE, 8L)
  expect_null(medfit:::.sem_settings_top(mk(d)))
  d[8] <- TRUE
  expect_identical(medfit:::.sem_settings_top(mk(d))$setting, "logLik basis")
  d[c(5, 6)] <- TRUE
  expect_identical(medfit:::.sem_settings_top(mk(d))$setting, "fixed_x")
  d[c(4, 3)] <- TRUE # std. errors and information tie at rank 3: the first row wins
  expect_identical(medfit:::.sem_settings_top(mk(d))$setting, "std. errors")
  d[1] <- TRUE
  expect_identical(medfit:::.sem_settings_top(mk(d))$setting, "estimator")
  # rank decides before row position: a lower rank later in the table still wins
  tab <- mk(rep(FALSE, 8L))
  tab$rank <- rev(tab$rank)
  tab$differs[c(2, 7)] <- TRUE
  expect_identical(medfit:::.sem_settings_top(tab)$setting, "missing data")
})

test_that("planted defect: reversing the severity order changes the top difference", {
  tab <- ss_tab(ss_cases()$ml)
  expect_identical(medfit:::.sem_settings_top(tab)$setting, "information")
  tab$rank <- rev(tab$rank)
  expect_identical(medfit:::.sem_settings_top(tab)$setting, "mean structure")
})

test_that("a hand-built SEMFit resolves without an engine record", {
  tab <- ss_tab(hand_semfit())
  expect_identical(tab$setting, ss_ids)
  expect_identical(ss_row(tab, "estimator")$used, "ML")
  expect_identical(ss_row(tab, "mean structure")$used, "no")
  expect_identical(ss_row(tab, "fixed_x")$used, "none")
})

test_that("every row has an effect sentence that names no number", {
  for (nm in c("ml", "mlr", "twolevel", "fiml")) {
    tab <- ss_tab(ss_cases()[[nm]])
    eff <- tab$effect[tab$differs]
    expect_true(all(nzchar(eff)), info = nm)
    expect_false(any(grepl("[0-9]", eff)), info = nm)
    expect_true(all(grepl("\\.$", eff)), info = nm)
  }
})
