# Oracle QA for D5/D6 (settings registry): the words the registry prints for each estimator. The lavaan probe pins the
# keys; nothing else pinned the display labels of the scaled tests, so a wrong test-statistic label for MLMV (or MLM,
# MLMVS) went unnoticed. Planted defect (QA run): `scaled.shifted = "Satorra-Bentler"` in `.sem_settings_test_label()`
# must fail this file.

qlab_data <- function() {
  withr::local_seed(2024)
  n <- 240L
  x <- stats::rnorm(n)
  c1 <- stats::rnorm(n)
  m <- 0.45 * x + 0.25 * c1 + stats::rnorm(n)
  y <- 0.35 * m + 0.15 * x - 0.2 * c1 + stats::rnorm(n)
  data.frame(X = x, M = m, Y = y, C = c1)
}

test_that("each estimator prints its own test-statistic, std. errors and information labels", {
  d <- qlab_data()
  want <- list(
    ML = c(test = "standard", se = "model-based", info = "observed"),
    MLR = c(test = "Yuan-Bentler", se = "sandwich (robust)", info = "observed"),
    MLM = c(test = "Satorra-Bentler", se = "robust (SB-type)", info = "expected"),
    MLMV = c(test = "scaled-shifted", se = "robust (SB-type)", info = "expected"),
    MLMVS = c(test = "mean-var adjusted", se = "robust (SB-type)", info = "expected"),
    MLF = c(test = "standard", se = "model-based", info = "first-order")
  )
  for (est in names(want)) {
    fit <- suppressMessages(suppressWarnings(fit_sem("M ~ X + C\nY ~ M + X", d, estimator = est)))
    tab <- medfit:::.sem_settings_table(fit)
    got <- c(test = tab$used[tab$setting == "test statistic"], se = tab$used[tab$setting == "std. errors"],
             info = tab$used[tab$setting == "information"])
    expect_identical(got, want[[est]], info = est)
    # the same words reach the printed table
    out <- utils::capture.output(print(fit, settings = "all"))
    row <- grep("^  test statistic ", out, value = TRUE)
    expect_match(row, paste0("^  test statistic +", want[[est]][["test"]], " "), info = est)
    if (est %in% c("MLM", "MLMV", "MLMVS")) {
      line <- gsub("\\s+", " ", paste(utils::capture.output(print(fit)), collapse = " ")) # the line wraps at 80 columns
      expect_match(line, sprintf("test statistic (%s vs standard)", want[[est]][["test"]]), fixed = TRUE, info = est)
    }
  }
})
