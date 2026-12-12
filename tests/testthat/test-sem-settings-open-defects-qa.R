skip_unless_local() # local tier; tests/testthat/local-only-tests.txt
skip_if_not_installed("lavaan")

# Oracle QA for D5/D6: defects found against lavaan on fits the implementer's tests did not use. Each block states the
# correct behavior and FAILS on the QA run (80cacd97); the implementer fixes `R/sem-settings.R` until they pass.

qd_q <- function(e) suppressWarnings(suppressMessages(e))

test_that("QA-1: a default two-level fit prints no spurious logLik-basis line, and no 'SEs unchanged' claim", {
  withr::local_seed(4)
  g <- 50L
  size <- 7L
  cl <- rep(seq_len(g), each = size)
  x <- stats::rnorm(g)[cl] * 0.6 + stats::rnorm(g * size)
  m <- 0.5 * x + stats::rnorm(g)[cl] * 0.5 + stats::rnorm(g * size)
  y <- 0.4 * m + 0.2 * x + stats::rnorm(g)[cl] * 0.4 + stats::rnorm(g * size)
  d <- data.frame(cluster = cl, X = x, M = m, Y = y)
  mod <- "level: 1\n  M ~ X\n  Y ~ M + X\nlevel: 2\n  M ~ X\n  Y ~ M + X\n"
  fit <- qd_q(fit_sem(mod, d, cluster = "cluster"))
  # oracle: in lavaan's two-level fit the logLik does not depend on fixed.x, and medfit's logLik equals it
  lav_t <- qd_q(lavaan::sem(mod, d, cluster = "cluster", fixed.x = TRUE))
  lav_f <- qd_q(lavaan::sem(mod, d, cluster = "cluster", fixed.x = FALSE))
  expect_equal(lavaan::fitMeasures(lav_t, "logl")[[1]], lavaan::fitMeasures(lav_f, "logl")[[1]], tolerance = 1e-8)
  expect_equal(c(stats::logLik(fit)), lavaan::fitMeasures(lav_t, "logl")[[1]], tolerance = 1e-6)
  # ... while a between-level standard error does depend on it (about 2.5% here), so a claim that standard errors
  # are unchanged is false
  se <- function(f) lavaan::parameterEstimates(f)
  s_t <- se(lav_t)
  s_f <- se(lav_f)
  pick <- s_t$level == 2 & s_t$lhs == "M" & s_t$op == "~" & s_t$rhs == "X"
  expect_gt(abs(s_t$se[pick] - s_f$se[pick]) / s_f$se[pick], 0.01)
  tab <- medfit:::.sem_settings_table(fit)
  expect_false(tab$qualifies[tab$setting == "logLik basis"])
  block <- gsub("\\s+", " ", paste(medfit:::.sem_settings_block(tab), collapse = " "))
  expect_false(grepl("standard errors are not changed", block, fixed = TRUE))
})

test_that("QA-2: a default fit with a factor predictor does not differ from lavaan in fixed_x or the logLik basis", {
  withr::local_seed(12)
  n <- 300L
  d <- data.frame(X = stats::rnorm(n), C = stats::rnorm(n))
  d$M <- 0.45 * d$X + stats::rnorm(n)
  d$Y <- 0.35 * d$M + 0.2 * d$C + stats::rnorm(n)
  d$g <- factor(sample(c("a", "b", "c"), n, TRUE))
  fit <- qd_q(fit_sem("M ~ g + C\nY ~ M + g + C", d))
  # oracle: lavaan on the same dummy columns fixes all of them and has the same logLik
  mm <- stats::model.matrix(~ g, d)
  dd <- d
  dd$g_b <- mm[, "gb"]
  dd$g_c <- mm[, "gc"]
  lav <- qd_q(lavaan::sem("M ~ g_b + g_c + C\nY ~ M + g_b + g_c + C", dd))
  pt <- lavaan::parTable(lav)
  expect_setequal(unique(pt$lhs[pt$exo == 1L]), c("g_b", "g_c", "C"))
  expect_equal(c(stats::logLik(fit)), lavaan::fitMeasures(lav, "logl")[[1]], tolerance = 1e-6)
  tab <- medfit:::.sem_settings_table(fit)
  expect_false(any(tab$qualifies))
  expect_identical(tab$lavaan[tab$setting == "fixed_x"], tab$used[tab$setting == "fixed_x"])
  expect_false(any(grepl("Differs from lavaan", utils::capture.output(print(fit)))))
  # a factor times a mediator: the product columns carry the dummy names too. The product has an endogenous factor (M),
  # which lavaan models instead of fixing, so the fixed set and the logLik basis differ (measured in the lavaan probe);
  # the dummy columns themselves must match lavaan's.
  fit2 <- qd_q(fit_sem("M ~ X + g\nY ~ M + X + g + g:M", d))
  tab2 <- medfit:::.sem_settings_table(fit2)
  expect_identical(tab2$setting[tab2$qualifies], c("fixed_x", "logLik basis"))
  prods <- fit2@internals$fixed_x[grepl(":", fit2@internals$fixed_x, fixed = TRUE)]
  expect_identical(strsplit(tab2$lavaan[tab2$setting == "fixed_x"], ", ", fixed = TRUE)[[1]],
                   setdiff(fit2@internals$fixed_x, prods))
})

test_that("QA-3: a product with a latent-variable indicator (not a regression target) is not flagged as incomparable", {
  withr::local_seed(5)
  n <- 350L
  d <- data.frame(X = stats::rnorm(n))
  eta <- 0.6 * d$X + stats::rnorm(n)
  d$m1 <- eta + stats::rnorm(n, sd = 0.7)
  d$m2 <- 0.8 * eta + stats::rnorm(n, sd = 0.6)
  d$m3 <- 1.1 * eta + stats::rnorm(n, sd = 0.8)
  d$Y <- 0.5 * eta + 0.1 * d$X + stats::rnorm(n)
  mod <- "eta =~ m1 + m2 + m3\neta ~ X\nY ~ eta + X + m1:X"
  fit <- qd_q(fit_sem(mod, d))
  lav <- qd_q(lavaan::sem(mod, d, fixed.x = TRUE, meanstructure = TRUE))
  pt <- lavaan::parTable(lav)
  # oracle: lavaan holds this product fixed (an indicator is not a regression target) and the log likelihoods are equal
  rows <- pt$exo[pt$lhs == "m1:X" & pt$op == "~~" & pt$rhs == "m1:X"]
  expect_length(rows, 1L) # the row exists (all() of nothing would pass)
  expect_true(all(rows == 1L))
  expect_equal(c(stats::logLik(fit)), lavaan::fitMeasures(lav, "logl")[[1]], tolerance = 1e-6)
  tab <- medfit:::.sem_settings_table(fit)
  expect_false(tab$qualifies[tab$setting == "logLik basis"])
  expect_false(tab$qualifies[tab$setting == "fixed_x"])
  # the contrasting case in the same kind of model: a regression target M in the product is modeled by lavaan
  d$M <- 0.5 * eta + stats::rnorm(n)
  d$Y2 <- 0.4 * d$M + 0.2 * d$X + 0.2 * d$M * d$X + stats::rnorm(n)
  mod2 <- "eta =~ m1 + m2 + m3\neta ~ X\nM ~ eta\nY2 ~ M + X + M:X"
  fit2 <- qd_q(fit_sem(mod2, d))
  lav2 <- qd_q(lavaan::sem(mod2, d, fixed.x = TRUE, meanstructure = TRUE))
  expect_gt(abs(c(stats::logLik(fit2)) - lavaan::fitMeasures(lav2, "logl")[[1]]), 10)
  tab2 <- medfit:::.sem_settings_table(fit2)
  expect_true(tab2$qualifies[tab2$setting == "logLik basis"])
  # an indicator that is ALSO a regression target (i ~ X) is endogenous: lavaan models its product with X, and the
  # log likelihoods differ, where the measurement-only indicator above is fixed and equal
  d$m1 <- d$m1 + 0.4 * d$X
  mod3 <- "eta =~ m1 + m2 + m3\neta ~ X\nm1 ~ X\nY ~ eta + X + m1:X"
  fit3 <- qd_q(fit_sem(mod3, d))
  lav3 <- qd_q(lavaan::sem(mod3, d, fixed.x = TRUE, meanstructure = TRUE))
  pt3 <- lavaan::parTable(lav3)
  rows3 <- pt3$exo[pt3$lhs == "m1:X" & pt3$op == "~~" & pt3$rhs == "m1:X"]
  expect_length(rows3, 1L)
  expect_identical(rows3, 0L)
  expect_gt(abs(c(stats::logLik(fit3)) - lavaan::fitMeasures(lav3, "logl")[[1]]), 10)
  tab3 <- medfit:::.sem_settings_table(fit3)
  expect_true(tab3$qualifies[tab3$setting == "logLik basis"])
  expect_true(tab3$qualifies[tab3$setting == "fixed_x"])
})

test_that("QA-4: an endogenous product the fit models itself still has a logLik that differs from lavaan's", {
  withr::local_seed(3)
  n <- 350L
  d <- data.frame(X = stats::rnorm(n))
  d$M <- 0.4 * d$X + stats::rnorm(n)
  d$Y <- 0.4 * d$M + 0.2 * d$X + 0.2 * d$M * d$X + stats::rnorm(n)
  mod <- "M ~ X\nY ~ M + X + M:X"
  fit <- qd_q(fit_sem(mod, d, fixed_x = "X")) # the product is modeled, as lavaan models it
  lav <- qd_q(lavaan::sem(mod, d, fixed.x = TRUE, meanstructure = TRUE))
  pt <- lavaan::parTable(lav)
  # oracle: lavaan's fixed set is X too, but it has no covariance between X and the free product column; ours does, so
  # the log likelihoods differ (3.4 here, 2.2 and 0.01 on two other seeds)
  expect_identical(unique(pt$lhs[pt$exo == 1L]), "X")
  cov_row <- pt$op == "~~" & ((pt$lhs == "X" & pt$rhs == "M:X") | (pt$lhs == "M:X" & pt$rhs == "X"))
  expect_false(any(cov_row))
  gap <- c(stats::logLik(fit)) - lavaan::fitMeasures(lav, "logl")[[1]]
  expect_gt(abs(gap), 1)
  tab <- medfit:::.sem_settings_table(fit)
  expect_true(tab$qualifies[tab$setting == "logLik basis"])
})
