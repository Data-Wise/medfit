# Products of the treatment or the mediator with a covariate, one mediator (#797). The effects use
# the main coefficients, so they hold where the covariate is 0. The oracle is predict() on the
# same fits, at chosen covariate values or averaged over the rows.

mod_data <- function(n = 300) {
  withr::with_seed(797, {
    d <- data.frame(X = stats::rbinom(n, 1, 0.5), C = stats::rnorm(n, 1), G = factor(sample(c("a", "b"), n, TRUE)))
    d$M <- 0.5 * d$X + 0.3 * d$C + 0.4 * d$X * d$C + stats::rnorm(n)
    d$Y <- 0.3 * d$X + 0.4 * d$M + 0.2 * d$C + 0.3 * d$M * d$C + 0.25 * d$X * d$M + stats::rnorm(n)
    d$Cc <- d$C - mean(d$C)
    d
  })
}

mod_fit <- function(fm, fy, d, ...) {
  extract_mediation(lm(fm, d), model_y = lm(fy, d), treatment = "X", mediator = "M", ...)
}

by_hand <- function(fm, fy, d, at = d) {
  m <- lm(fm, d)
  y <- lm(fy, d)
  pm <- function(v) predict(m, transform(at, X = v))
  py <- function(v, med) predict(y, transform(at, X = v, M = med))
  c(nde = mean(py(1, pm(0)) - py(0, pm(0))), nie = mean(py(1, pm(1)) - py(1, pm(0))))
}

both <- function(x) c(nde = as.numeric(nde(x)), nie = as.numeric(nie(x)))

# expect_warning() returns the condition; the tests need the object.
expect_moderated <- function(object, ...) {
  testthat::expect_warning(value <- object, ..., class = "medfit_moderated_path")
  value
}

test_that("a product with a covariate warns, and the effects are those at 0", {
  d <- mod_data()
  zero <- transform(d, C = 0)
  cases <- list(list(M ~ X * C, Y ~ X + M + C, "`X:C` in the model for 'M'"),
                list(M ~ X + C, Y ~ X + M * C, "`M:C` in the model for 'Y'"),
                list(M ~ X + C, Y ~ X * C + M, "`X:C` in the model for 'Y'"),
                list(M ~ C * X, Y ~ X + M * C, "`C:X` in the model for 'M', `M:C` in the model for 'Y'"))
  for (case in cases) {
    x <- expect_moderated(mod_fit(case[[1]], case[[2]], d), case[[3]], fixed = TRUE)
    expect_equal(both(x), by_hand(case[[1]], case[[2]], d, zero))
  }
  expect_moderated(mod_fit(M ~ X + C + I(X * C), Y ~ X + M + C, d), "`I(X * C)` in the model for 'M'", fixed = TRUE)
  x <- expect_moderated(mod_fit(M ~ X * G, Y ~ X + M + G, d), "`X:G`")
  expect_equal(both(x), by_hand(M ~ X * G, Y ~ X + M + G, d, transform(d, G = factor("a", c("a", "b")))))
})

test_that("a centered covariate gives the average effect without a warning", {
  d <- mod_data()
  for (case in list(list(M ~ X * Cc, Y ~ X + M + Cc), list(M ~ X + Cc, Y ~ X + M * Cc),
                    list(M ~ X + Cc, Y ~ X * Cc + M), list(M ~ X * poly(C, 2), Y ~ X + M + C))) {
    x <- expect_no_warning(mod_fit(case[[1]], case[[2]], d))
    expect_equal(both(x), by_hand(case[[1]], case[[2]], d))
  }
  w <- stats::weighted.mean(d$C, d$M^2)
  d$Cw <- d$C - w
  expect_no_warning(extract_mediation(lm(M ~ X * Cw, d, weights = M^2), model_y = lm(Y ~ X + M + Cw, d, weights = M^2),
                                      treatment = "X", mediator = "M"))
})

test_that("models without such a product do not warn", {
  d <- mod_data()
  for (case in list(list(M ~ X + C, Y ~ X + M + C), list(M ~ X + C, Y ~ X * M + C),
                    list(M ~ X + C * G, Y ~ M:X + X + M), list(M ~ X + log(C + 9), Y ~ X + M + I(C^2)))) {
    expect_no_warning(mod_fit(case[[1]], case[[2]], d))
  }
})

test_that("the NDE leaves the treatment-by-covariate term out of E[M | X = 0]", {
  d <- mod_data()
  nde_se <- function(x) with(tidy(x), std_error[term == "nde"])
  for (case in list(list(M ~ X * C, Y ~ X * M + C), list(M ~ C + X + C:X + G, Y ~ X * M + C),
                    list(M ~ X * G + C, Y ~ X * M + G))) {
    x <- expect_moderated(mod_fit(case[[1]], case[[2]], d))
    expect_equal(both(x)[["nde"]], by_hand(case[[1]], case[[2]], d)[["nde"]])
    expect_equal(as.numeric(te(x)), sum(both(x)))
  }
  x <- expect_no_warning(mod_fit(M ~ X * Cc, Y ~ X * M + Cc, d))
  expect_equal(both(x), by_hand(M ~ X * Cc, Y ~ X * M + Cc, d))

  # Standard error: gradient written out by hand, X:C has none.
  x <- suppressWarnings(mod_fit(M ~ X * C, Y ~ X * M + C, d))
  e <- x@estimates
  g <- c(y_X = 1, "y_X:M" = e[["m_(Intercept)"]] + e[["m_C"]] * mean(d$C), "m_(Intercept)" = e[["y_X:M"]],
         m_C = e[["y_X:M"]] * mean(d$C))
  se <- sqrt(drop(g %*% x@vcov[names(g), names(g)] %*% g))
  expect_equal(nde_se(x), se)
  old <- options(medfit.covariate_mean_variance = TRUE)
  on.exit(options(old))
  z <- e[["y_X:M"]] * e[["m_C"]] * d$C
  expect_equal(nde_se(x)^2, se^2 + sum((z - mean(z))^2) / nrow(d)^2)

  # The value of a function-wrapped term at X = 0 is not known from its column.
  expect_error(suppressWarnings(mod_fit(M ~ X + C + I(X * C), Y ~ X * M + C, d)), "X:C")
})

test_that("a factor treatment is recognized", {
  d <- mod_data()
  d$arm <- factor(ifelse(d$X == 1, "B", "A"))
  x <- expect_moderated(extract_mediation(lm(M ~ arm * C, d), model_y = lm(Y ~ arm * M + C, d), treatment = "armB",
                                          mediator = "M"), "`arm:C`")
  expect_equal(both(x)[["nde"]], by_hand(M ~ X * C, Y ~ X * M + C, d)[["nde"]])
  expect_no_warning(extract_mediation(lm(M ~ arm + C, d), model_y = lm(Y ~ arm * M + C, d), treatment = "armB",
                                      mediator = "M"))
})

test_that("the treatment is found by the design, not by its name", {
  d <- mod_data()
  d$arm <- factor(ifelse(d$X == 1, "B", "A"))
  d[["my arm"]] <- d$arm
  d$on <- d$X == 1
  d$chr <- as.character(d$arm)
  d$FS <- stats::C(factor(d$X), stats::contr.sum)
  d[["c:1"]] <- d$Cc
  want <- by_hand(M ~ X * C, Y ~ X * M + C, d)[["nde"]]
  # Without the main effect of C, lm() codes a column for each arm; the fit is the same.
  for (case in list(list(M ~ arm + arm:C, Y ~ arm * M + C, "armB"), list(M ~ on + on:C, Y ~ on * M + C, "onTRUE"),
                    list(M ~ on * C, Y ~ on * M + C, "onTRUE"), list(M ~ chr * C, Y ~ chr * M + C, "chrB"),
                    list(M ~ `my arm` * C, Y ~ `my arm` * M + C, "`my arm`B"))) {
    x <- expect_moderated(extract_mediation(lm(case[[1]], d), model_y = lm(case[[2]], d), treatment = case[[3]],
                                            mediator = "M"))
    expect_equal(both(x)[["nde"]], want)
  }
  sum_fit <- function(fm, fy) extract_mediation(lm(fm, d), model_y = lm(fy, d), treatment = "FS1", mediator = "M")
  expect_moderated(sum_fit(M ~ FS * C, Y ~ FS + M + C))
  expect_no_warning(sum_fit(M ~ FS + C, Y ~ FS * M + C))
  # With sum contrasts, the treatment column is 0 at the unweighted mean of the arms.
  x <- expect_moderated(sum_fit(M ~ FS * C, Y ~ FS * M + C))
  b <- coef(lm(M ~ FS * C, d))
  y <- coef(lm(Y ~ FS * M + C, d))
  expect_equal(both(x)[["nde"]], y[["FS1"]] + y[["FS1:M"]] * (b[["(Intercept)"]] + b[["C"]] * mean(d$C)))
  # The reference arm need not be the first level.
  d$last <- stats::C(factor(1 - d$X), stats::contr.SAS)
  x <- expect_moderated(extract_mediation(lm(M ~ last * C, d), model_y = lm(Y ~ last * M + C, d), treatment = "last0",
                                          mediator = "M"))
  expect_equal(both(x)[["nde"]], want)
  expect_no_warning(mod_fit(M ~ X * `c:1`, Y ~ X + M, d))
  d$H <- factor(ifelse(d$G == "a", "q", "a:X"), levels = c("q", "a:X"))
  x <- expect_no_warning(mod_fit(M ~ X + H, Y ~ X * M + C, d))
  expect_equal(both(x)[["nde"]], by_hand(M ~ X + H, Y ~ X * M + C, d)[["nde"]])
})

test_that("a third arm keeps its values", {
  d <- mod_data()
  d$arm <- factor(ifelse(d$X == 1, "B", ifelse(d$G == "a", "A", "D")))
  m <- lm(M ~ arm * C, d)
  y <- lm(Y ~ arm * M + C, d)
  x <- expect_moderated(extract_mediation(m, model_y = y, treatment = "armB", mediator = "M"))
  untreated <- transform(d, arm = replace(arm, arm == "B", "A"))
  expect_equal(both(x)[["nde"]], coef(y)[["armB"]] + coef(y)[["armB:M"]] * mean(predict(m, untreated)))
})

test_that("a centered covariate still warns without its main effect and in a three-way product", {
  d <- mod_data()
  expect_moderated(mod_fit(M ~ X + X:Cc, Y ~ X + M, d))
  d$Dc <- d$M^2 - mean(d$M^2)
  expect_moderated(mod_fit(M ~ X + Cc + Dc + X:Cc:Dc, Y ~ X + M, d), "`X:Cc:Dc`")
})

test_that("bootstraps keep their replicates and warn once", {
  d <- mod_data(80)
  d$id <- rep(1:40, 2)
  stat <- function(data) as.numeric(nie(mod_fit(M ~ X * C, Y ~ X + M + C, data)))
  count <- function(...) {
    n <- 0L
    boot <- withCallingHandlers(
      bootstrap_mediation(stat, method = "nonparametric", data = d, n_boot = 20, seed = 1, parallel = FALSE, ...),
      medfit_moderated_path = function(w) {
        n <<- n + 1L
        invokeRestart("muffleWarning")
      },
      medfit_warning_bootstrap_extreme_endpoints = function(w) invokeRestart("muffleWarning")
    )
    c(warnings = n, kept = length(boot@boot_estimates))
  }
  expect_identical(count(), c(warnings = 1L, kept = 20L))
  expect_identical(count(cluster = "id"), c(warnings = 1L, kept = 20L))
})

test_that("fit_mediation() warns too", {
  d <- mod_data()
  expect_moderated(fit_mediation(Y ~ X + M + C, M ~ X * C, data = d, treatment = "X", mediator = "M"))
})

test_that("the troubleshooting guide quotes the warning", {
  guide <- test_path("..", "..", "vignettes", "articles", "guide-troubleshooting.qmd")
  skip_if_not(file.exists(guide), "articles are not in the built package")
  quoted <- "The paths are those where the covariate is 0"
  expect_true(grepl(paste0("`", quoted, "` (a warning"), paste(readLines(guide), collapse = "\n"), fixed = TRUE))
  expect_moderated(mod_fit(M ~ X * C, Y ~ X + M + C, mod_data()), quoted)
})
