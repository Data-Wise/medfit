# An offset that contains the treatment or a mediator is part of a path that no coefficient holds,
# so every lm, glm and lmer extraction refuses it (#798). Other offsets stay allowed.

path_data <- function(n = 200) {
  withr::local_seed(798)
  d <- data.frame(X = rep(0:1, length.out = n), C = rnorm(n), o = runif(n))
  d$arm <- factor(ifelse(d$X == 1, "B", "A"))
  d$M <- 0.8 * d$X + 0.3 * d$C + rnorm(n)
  d$M2 <- 0.5 * d$X + 0.4 * d$M + rnorm(n)
  d$Y <- 0.3 * d$X + 0.7 * d$M + 0.2 * d$M2 + rnorm(n)
  d$P <- exp(d$M / 4)
  d
}

refused <- function(expr, response, variable) {
  cnd <- testthat::expect_error(expr, class = "medfit_error_path_offset")
  msg <- sprintf("model for '%s' has an offset that depends on '%s'", response, variable)
  testthat::expect_match(conditionMessage(cnd), msg, fixed = TRUE)
}

test_that("one mediator: an offset with the treatment or the mediator is refused in either model", {
  d <- path_data()
  ex <- function(m, y, ...) extract_mediation(m, model_y = y, treatment = "X", mediator = "M", ...)
  m <- lm(M ~ X, d)
  y <- lm(Y ~ X + M, d)
  refused(ex(lm(M ~ X + offset(0.5 * X), d), y), "M", "X")
  refused(ex(lm(M ~ X, d, offset = 0.5 * X), y), "M", "X")
  refused(ex(lm(M ~ X, d, offset = d$X / 2), y), "M", "X")
  refused(ex(m, lm(Y ~ X + M + offset(0.3 * M), d)), "Y", "M")
  refused(ex(m, lm(Y ~ X + M + offset(0.2 * X), d)), "Y", "X")
  refused(ex(m, glm(Y ~ X + M + offset(o) + offset(X * C), data = d)), "Y", "X")
  refused(ex(m, lm(Y ~ X + M + offset(X * M), d)), "Y", "X' and 'M")
  # the product routes: four-way, and the two-way reading of the same fit
  refused(ex(m, lm(Y ~ X * M + offset(0.3 * M), d)), "Y", "M")
  refused(ex(m, lm(Y ~ X * M + offset(0.3 * M), d), decomposition = "two_way"), "Y", "M")
  refused(fit_mediation(Y ~ X + M + offset(0.3 * M), M ~ X, data = d, treatment = "X", mediator = "M"), "Y", "M")
})

test_that("a factor treatment and a transformed mediator are found behind their coefficients", {
  d <- path_data()
  y <- lm(Y ~ arm + M, d)
  refused(extract_mediation(lm(M ~ arm + offset(0.5 * (arm == "B")), d), model_y = y, treatment = "armB",
                            mediator = "M"), "M", "armB")
  refused(extract_mediation(lm(log(P) ~ X, d), model_y = lm(Y ~ X + log(P) + offset(P), d), treatment = "X",
                            mediator = "log(P)"), "Y", "log(P)")
})

test_that("several mediators: every model is checked", {
  d <- path_data()
  two <- function(m1, m2, y, structure) {
    extract_mediation(m1, model_y = y, treatment = "X", mediator = c("M", "M2"), mediator_models = list(m2),
                      structure = structure)
  }
  y <- lm(Y ~ X + M + M2, d)
  m1 <- lm(M ~ X, d)
  serial <- lm(M2 ~ X + M, d)
  parallel <- lm(M2 ~ X, d)
  refused(two(lm(M ~ X + offset(X), d), serial, y, "serial"), "M", "X")
  refused(two(m1, lm(M2 ~ X + M + offset(0.1 * M), d), y, "serial"), "M2", "M")
  refused(two(m1, lm(M2 ~ X + offset(0.1 * M), d), y, "parallel"), "M2", "M")
  refused(two(m1, parallel, lm(Y ~ X + M + M2 + offset(M2), d), "parallel"), "Y", "M2")
  refused(two(m1, parallel, lm(Y ~ X * M + M2 + offset(M2), d), "parallel"), "Y", "M2")
})

test_that("other offsets are allowed and leave the effects right", {
  d <- path_data()
  d$z <- 0.5 * d$X + rnorm(nrow(d)) # correlated with the treatment, but not made of it
  m <- lm(M ~ X + C + offset(z), d)
  y <- lm(Y ~ X + M + C + offset(o), d)
  x <- extract_mediation(m, model_y = y, treatment = "X", mediator = "M")
  at <- function(fit, ...) predict(fit, transform(d, ...))
  m0 <- at(m, X = 0)
  m1 <- at(m, X = 1)
  expect_equal(as.numeric(nie(x)), mean(at(y, X = 1, M = m1) - at(y, X = 1, M = m0)))
  expect_equal(as.numeric(nde(x)), mean(at(y, X = 1, M = m0) - at(y, X = 0, M = m0)))
  v <- d$o
  expect_no_error(extract_mediation(lm(M ~ X, d, offset = v), model_y = lm(Y ~ X + M, d), treatment = "X",
                                    mediator = "M"))
})

test_that("lmer fits are checked too, the cluster mean and within terms included", {
  skip_if_not_installed("lme4")
  withr::local_seed(799)
  g <- rep(1:60, each = 10)
  d <- data.frame(g = factor(g), X = rep(0:1, 30)[g], o = rnorm(600))
  d$M <- 0.8 * d$X + rnorm(60)[g] + rnorm(600)
  d$Y <- 0.3 * d$X + 0.5 * d$M + rnorm(60)[g] + rnorm(600)
  d$Mb <- ave(d$M, d$g)
  d$Mw <- d$M - d$Mb
  ex <- function(m, y) suppressWarnings(extract_mediation(m, model_y = y, treatment = "X", mediator = "M"))
  m <- lme4::lmer(M ~ X + (1 | g), d)
  y <- lme4::lmer(Y ~ X + Mw + Mb + (1 | g), d)
  expect_no_error(ex(m, y))
  expect_no_error(ex(lme4::lmer(M ~ X + offset(o) + (1 | g), d), y))
  refused(ex(lme4::lmer(M ~ X + offset(0.5 * X) + (1 | g), d), y), "M", "X")
  refused(ex(lme4::lmer(M ~ X + (1 | g), d, offset = 0.5 * X), y), "M", "X")
  refused(ex(m, lme4::lmer(Y ~ X + Mw + Mb + offset(0.2 * M) + (1 | g), d)), "Y", "M")
  refused(ex(m, lme4::lmer(Y ~ X + Mw + Mb + offset(0.2 * Mb) + (1 | g), d)), "Y", "Mb")
  refused(ex(m, lme4::lmer(Y ~ X + Mw + Mb + offset(0.2 * Mw) + (1 | g), d)), "Y", "Mw")
})

test_that("a covariate inside the mediator term, or named like a coefficient, does not stop the fit", {
  d <- path_data()
  d$pop <- exp(rnorm(nrow(d)))
  d$R <- log(d$P / d$pop)
  k <- 2
  rate <- function(y, m = lm(log(P / pop) ~ X, d), med = "log(P/pop)") {
    suppressWarnings(extract_mediation(m, model_y = y, treatment = "X", mediator = med))
  }
  x <- rate(lm(Y ~ X + log(P / pop) + offset(log(pop)), d))
  column <- rate(lm(Y ~ X + R + offset(log(pop)), d), lm(R ~ X, d), "R")
  expect_equal(c(nie(x)), c(nie(column)))
  expect_equal(c(nde(x)), c(nde(column)))
  refused(rate(lm(Y ~ X + log(P / pop) + offset(0.2 * log(P / pop)), d)), "Y", "log(P/pop)")
  # a constant is not a covariate: M alone decides
  scaled <- lm(I(M / k) ~ X, d)
  expect_no_error(rate(lm(Y ~ X + I(M / k) + offset(o / k), d), scaled, "I(M/k)"))
  refused(rate(lm(Y ~ X + I(M / k) + offset(0.3 * M), d), scaled, "I(M/k)"), "Y", "I(M/k)")
  # `armB` is the coefficient of `arm`, and also an unrelated column
  d$armB <- d$C
  expect_no_error(extract_mediation(lm(M ~ arm, d), model_y = lm(Y ~ arm + M + offset(armB), d), treatment = "armB",
                                    mediator = "M"))
})

test_that("the offset argument of fit_mediation() and variables named by string are checked", {
  d <- path_data()
  fit <- function(...) fit_mediation(Y ~ X + M, M ~ X, data = d, treatment = "X", mediator = "M", ...)
  expect_error(fit(offset = 0.5 * d$X), "`offset` depends on 'X'", class = "medfit_error_path_offset")
  expect_error(fit(offset = 0.3 * d[["M"]]), "`offset` depends on 'M'", class = "medfit_error_path_offset")
  expect_error(med(d, "X", "M", "Y", offset = 0.5 * d$X), class = "medfit_error_path_offset")
  expect_no_error(fit(offset = d$o))
  y <- lm(Y ~ X + M, d)
  for (m in list(lm(M ~ X + offset(0.5 * d[["X"]]), d), lm(M ~ X, d, offset = d[, "X"]))) {
    refused(extract_mediation(m, model_y = y, treatment = "X", mediator = "M"), "M", "X")
  }
  d$B <- d$o
  expect_no_error(extract_mediation(lm(M ~ X + offset(o * (arm == "X")), d), model_y = y, treatment = "X",
                                    mediator = "M"))
})

test_that("an offset that picks a row or element by the treatment or a mediator stops", {
  d <- path_data()
  d$x01 <- as.numeric(d$X > stats::median(d$X))
  y <- lm(Y ~ x01 + M, d)
  rates <- cbind(rate = c(0, 0.5), other = 0)
  table <- as.data.frame(rates)
  fits <- list(
    lm(M ~ x01 + offset(rates[x01 + 1, "rate"]), d), lm(M ~ x01 + offset(table[x01 + 1, ]$rate), d),
    lm(M ~ x01 + offset(table[["rate"]][x01 + 1]), d), lm(M ~ x01, d, offset = rates[x01 + 1, "rate"])
  )
  for (m in fits) refused(extract_mediation(m, model_y = y, treatment = "x01", mediator = "M"), "M", "x01")
  expect_error(
    fit_mediation(Y ~ x01 + M, M ~ x01, data = d, treatment = "x01", mediator = "M", offset = rates[d$x01 + 1, "rate"]),
    class = "medfit_error_path_offset"
  )
  # a row picked by a covariate is not on the path
  d$g <- rep(1:2, length.out = nrow(d))
  expect_no_error(extract_mediation(lm(M ~ x01 + offset(rates[g, "rate"]), d), model_y = y, treatment = "x01",
                                    mediator = "M"))
})

test_that("the index of a path variable is not part of its name", {
  d <- path_data()
  idx <- rev(seq_len(nrow(d)))
  fits <- function(offset) {
    list(
      list(lm(M ~ d[idx, ]$X + offset(o), transform(d, o = offset)), lm(Y ~ d[idx, ]$X + M, d), "d[idx, ]$X"),
      list(lm(M ~ X[idx] + offset(o), transform(d, o = offset)), lm(Y ~ X[idx] + M, d), "X[idx]")
    )
  }
  for (f in fits(d$o)) {
    expect_no_error(extract_mediation(f[[1L]], model_y = f[[2L]], treatment = f[[3L]], mediator = "M"))
  }
  y1 <- lm(Y ~ d[idx, ]$X + M, d)
  y2 <- lm(Y ~ X[idx] + M, d)
  y3 <- lm(Y ~ d[idx, "X"] + M, d)
  refused(extract_mediation(lm(M ~ d[idx, ]$X + offset(X), d), model_y = y1, treatment = "d[idx, ]$X", mediator = "M"),
          "M", "d[idx, ]$X")
  refused(extract_mediation(lm(M ~ X[idx] + offset(X), d), model_y = y2, treatment = "X[idx]", mediator = "M"),
          "M", "X[idx]")
  refused(extract_mediation(lm(M ~ d[idx, "X"] + offset(X), d), model_y = y3, treatment = "d[idx, \"X\"]",
                            mediator = "M"), "M", "d[idx, \"X\"]")
})
