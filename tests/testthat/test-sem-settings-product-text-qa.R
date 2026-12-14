# Oracle QA for D5/D6b: which of the two product sentences a fit gets. A product the engine holds fixed (the default,
# `fixed_x` naming it) is "modeled by lavaan instead of held fixed"; a product the fit models itself (`fixed_x = "X"`,
# `FALSE`) differs from lavaan by the covariance to the fixed variables. Each sentence must appear only for its case
# (planted defect: the modeled-product list set to every endogenous product shows both on the default fit).

test_that("the two product sentences are exclusive: a fixed product and a modeled product", {
  withr::local_seed(88)
  n <- 300L
  d <- data.frame(X = stats::rnorm(n))
  d$M <- 0.4 * d$X + stats::rnorm(n)
  d$Y <- 0.4 * d$M + 0.2 * d$X + 0.2 * d$M * d$X + stats::rnorm(n)
  text <- function(...) {
    fit <- suppressWarnings(suppressMessages(fit_sem("M ~ X\nY ~ M + X + M:X", d, ...)))
    tab <- medfit:::.sem_settings_table(fit)
    list(tab = tab, text = gsub("\\s+", " ", paste(medfit:::.sem_settings_block(tab), collapse = " ")))
  }
  held <- "instead of holding it fixed"
  modeled <- "without a covariance to the fixed exogenous variables"
  default <- text()
  expect_match(default$text, held, fixed = TRUE)
  expect_false(grepl(modeled, default$text, fixed = TRUE))
  for (args in list(list(fixed_x = "X"), list(fixed_x = FALSE))) {
    b <- do.call(text, args)
    expect_true(b$tab$qualifies[b$tab$setting == "logLik basis"])
    expect_match(b$text, modeled, fixed = TRUE)
    expect_false(grepl(held, b$text, fixed = TRUE))
  }
  # both products named: the product is fixed again
  both <- text(fixed_x = c("X", "M:X"))
  expect_match(both$text, held, fixed = TRUE)
  expect_false(grepl(modeled, both$text, fixed = TRUE))
})
