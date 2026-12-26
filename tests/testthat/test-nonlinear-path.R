# A transform of the treatment or a mediator next to its main term changes with it, but the effects read
# the main coefficient only (#807). medfit warns; where the NDE is wrong too, it stops.

curved_data <- function(n = 300) {
  withr::local_seed(807)
  d <- data.frame(X = rep(0:1, length.out = n), T = rnorm(n), C = rnorm(n))
  d$arm <- factor(ifelse(d$X == 1, "B", "A"))
  d$M <- 1 + 0.6 * d$X + 0.2 * d$C + rnorm(n)
  d$M2 <- 0.5 * d$X + 0.4 * d$M + rnorm(n)
  d$N <- 1 + 0.5 * d$T + 0.3 * d$T^2 + rnorm(n)
  d$P <- exp(d$M / 4)
  d$pop <- exp(rnorm(n))
  d$Y <- 0.3 * d$X + 0.4 * d$M + 0.3 * d$M^2 + 0.3 * d$M2 + 0.2 * d$X * d$M + rnorm(n)
  d$Q <- 0.3 * d$T + 0.4 * d$N + 0.3 * d$T * d$N + rnorm(n)
  d
}

warns <- function(expr, ...) {
  found <- character()
  value <- withCallingHandlers(expr, warning = function(w) {
    found <<- c(found, class(w)[1L], conditionMessage(w))
    invokeRestart("muffleWarning")
  })
  testthat::expect_true("medfit_nonlinear_path" %in% found)
  for (text in c(...)) testthat::expect_match(paste(found, collapse = " "), text, fixed = TRUE)
  invisible(value)
}

one <- function(fm, fy, d, treatment = "X", mediator = "M") {
  extract_mediation(lm(fm, d), model_y = lm(fy, d), treatment = treatment, mediator = mediator)
}

test_that("a transform of the mediator in the outcome model warns, and the paths and NDE stay right", {
  d <- curved_data()
  x <- warns(one(M ~ X, Y ~ X + M + I(M^2), d), "`I(M^2)` in the model for 'Y'")
  y <- lm(Y ~ X + M + I(M^2), d)
  expect_equal(x@b_path, coef(y)[["M"]])
  at <- function(v) mean(predict(y, transform(d, X = v)))
  expect_equal(as.numeric(nde(x)), at(1) - at(0))
  for (fy in list(Y ~ X + M + log(M + 9), Y ~ X + M + I(M > 1), Y ~ X + M + splines::ns(M, 3), Y ~ X + M + C:I(M^2))) {
    warns(one(M ~ X, fy, d))
  }
  # centering does not make it exact, so the warning stays
  warns(one(M ~ X, Y ~ X + M + I(M^2), transform(d, M = M - mean(M))))
  warns(one(M ~ X, Y ~ X * M + I(M^2), d))
  warns(fit_mediation(Y ~ X + M + I(M^2), M ~ X, data = d, treatment = "X", mediator = "M"))
  # a covariate inside the transform: centering it would not help, so this is not the covariate warning
  warns(one(M ~ X, Y ~ X + M + C + log(M + C + 20), d), "`log(M + C + 20)`")
  # the mediator itself is a transform
  warns(one(log(P) ~ X, Y ~ X + log(P) + P, d, mediator = "log(P)"), "`P` in the model for 'Y'")
})

test_that("a transform of the treatment warns in either model", {
  d <- curved_data()
  warns(one(N ~ T + I(T^2), Q ~ T + N, d, "T", "N"), "`I(T^2)` in the model for 'N'")
  warns(one(N ~ T, Q ~ T + I(T^2) + N, d, "T", "N"), "`I(T^2)` in the model for 'Q'")
})

test_that("models without a live transform of a path variable give no warning", {
  d <- curved_data()
  expect_no_warning(one(M ~ X + I(C^2) + log(C + 9), Y ~ X * M + I(C^2), d))
  # terms that the main term already spans are aliased and have no coefficient
  expect_no_warning(one(M ~ X + I(X^2), Y ~ X + M + I(M / 10) + factor(X), d))
  expect_no_warning(one(M ~ arm + I(arm == "B"), Y ~ arm + M, d, treatment = "armB"))
  expect_no_warning(one(log(P) ~ X, Y ~ X + log(P), d, mediator = "log(P)"))
  # `pop` is a covariate inside the mediator term
  expect_no_warning(one(log(P / pop) ~ X, Y ~ X + log(P / pop) + pop + log(pop), d, mediator = "log(P/pop)"))
  # a product that is linear in the mediator keeps the covariate warning
  classes <- character()
  for (fy in list(Y ~ X + M + C + I(M * C), Y ~ X + M + C + I(2 * M * exp(C)))) {
    withCallingHandlers(one(M ~ X, fy, d), warning = function(w) {
      classes <<- c(classes, class(w)[1L])
      invokeRestart("muffleWarning")
    })
  }
  expect_identical(classes, rep("medfit_moderated_path", 2L))
})

test_that("a product with a transformed treatment or mediator stops", {
  d <- curved_data()
  for (fy in list(Y ~ X + M + X:I(M^2), Y ~ X + M + I(M^2):X, Y ~ X * M + X:log(M + 9))) {
    expect_error(one(M ~ X, fy, d), "of the treatment with a transformed mediator",
                 class = "medfit_error_nonlinear_path")
  }
  expect_error(one(N ~ T, Q ~ T + N + I(T^2):N, d, "T", "N"), class = "medfit_error_nonlinear_path")
})

test_that("the four-way route stops when E[M | X = 0] would use the observed treatment", {
  d <- curved_data()
  expect_error(one(N ~ T + I(T^2), Q ~ T * N, d, "T", "N"), "`I(T^2)` in the model for 'N'", fixed = TRUE,
               class = "medfit_error_nonlinear_path")
})

test_that("several mediators: warn, and stop on the joint route", {
  d <- curved_data()
  two <- function(m2, y, structure, m1 = M ~ X) {
    extract_mediation(lm(m1, d), model_y = lm(y, d), treatment = "X", mediator = c("M", "M2"),
                      mediator_models = list(lm(m2, d)), structure = structure)
  }
  warns(two(M2 ~ X, Y ~ X + M + M2 + I(M^2), "parallel"), "`I(M^2)` in the model for 'Y'")
  warns(two(M2 ~ X + M + I(M^2), Y ~ X + M + M2, "serial"), "`I(M^2)` in the model for 'M2'")
  warns(two(M2 ~ X, Y ~ X * M + M2 + I(M2^2), "parallel"), "`I(M2^2)` in the model for 'Y'")
  expect_error(two(M2 ~ X + M + I(M^2), Y ~ X * M + M2, "serial"), class = "medfit_error_nonlinear_path")
  expect_no_warning(two(M2 ~ X + M, Y ~ X + M + M2, "serial"))
})

test_that("lmer fits warn; the cluster mean and within terms do not", {
  skip_if_not_installed("lme4")
  withr::local_seed(808)
  g <- rep(1:60, each = 10)
  d <- data.frame(g = g, X = rep(0:1, 30)[g])
  d$M <- 0.5 * d$X + rnorm(60)[g] + rnorm(600)
  d$Y <- 0.3 * d$X + 0.4 * d$M + 0.2 * d$M^2 + rnorm(60)[g] + rnorm(600)
  d$Mb <- ave(d$M, d$g)
  ex <- function(fy) {
    extract_mediation(lme4::lmer(M ~ X + (1 | g), d), model_y = lme4::lmer(fy, d), treatment = "X", mediator = "M")
  }
  expect_no_warning(ex(Y ~ X + I(M - Mb) + Mb + (1 | g)))
  expect_no_warning(ex(Y ~ X + I(M - ave(M, g)) + ave(M, g) + (1 | g)))
  d$Mw <- d$M - d$Mb
  warns(ex(Y ~ X + Mw + Mb + I(M^2) + (1 | g)), "`I(M^2)` in the model for 'Y'")
})

test_that("the bootstraps give the warning once and keep their replicates", {
  d <- curved_data(120)
  stat <- function(data) as.numeric(nde(one(M ~ X, Y ~ X + M + I(M^2), data)))
  n_warn <- 0L
  count <- function(w) {
    if (inherits(w, "medfit_nonlinear_path")) n_warn <<- n_warn + 1L
    invokeRestart("muffleWarning")
  }
  b <- withCallingHandlers(
    bootstrap_mediation(stat, method = "nonparametric", data = d, n_boot = 60, seed = 1), warning = count
  )
  expect_identical(n_warn, 1L)
  expect_false(anyNA(b@boot_estimates))
  d$g <- rep(1:30, each = 4)
  k <- withCallingHandlers(
    bootstrap_mediation(stat, method = "nonparametric", data = d, n_boot = 60, seed = 1, cluster = "g"), warning = count
  )
  expect_false(anyNA(k@boot_estimates))
})

warning_classes <- function(expr) {
  classes <- character()
  withCallingHandlers(expr, warning = function(w) {
    classes <<- c(classes, class(w)[1L])
    invokeRestart("muffleWarning")
  })
  classes
}

test_that("a ratio mediator: its numerator counts, its denominator is a covariate", {
  d <- curved_data()
  ratio <- function(fy) one(log(P / pop) ~ X, fy, d, mediator = "log(P/pop)")
  warns(ratio(Y ~ X + log(P / pop) + P), "`P` in the model for 'Y'")
  warns(ratio(Y ~ X + log(P / pop) + I(P^2)), "`I(P^2)`")
  expect_error(ratio(Y ~ X + log(P / pop) + offset(0.1 * P)), class = "medfit_error_path_offset")
  expect_no_warning(ratio(Y ~ X + log(P / pop) + offset(log(pop))))
  change <- function(fy) one(I(P - pop) ~ X, fy, d, mediator = "I(P - pop)")
  expect_no_warning(change(Y ~ X + I(P - pop) + pop))
})

test_that("a product of the treatment and the mediator stops however it is written", {
  d <- curved_data()
  for (fy in list(Y ~ X + M + X:I(2 * M), Y ~ X + M + I(1 * X):M, Y ~ X + M + C + X:I(M * C),
                  Y ~ X + M + C + I(X * M):C)) {
    expect_error(one(M ~ X, fy, d), class = "medfit_error_nonlinear_path")
  }
})

test_that("columns named through the data frame are told apart", {
  d <- curved_data()
  a <- extract_mediation(lm(d[["M"]] ~ d[["X"]] + d[["C"]]), model_y = lm(d[["Y"]] ~ d[["X"]] + d[["M"]] + d[["C"]]),
                         treatment = 'd[["X"]]', mediator = 'd[["M"]]')
  b <- one(M ~ X + C, Y ~ X + M + C, d)
  expect_equal(c(nie(a)), c(nie(b)))
  warns(extract_mediation(lm(d$M ~ d$X), model_y = lm(d$Y ~ d$X + d$M + I(d$M^2)), treatment = "d$X", mediator = "d$M"))
  warns(one(M ~ X, Y ~ X + M + I(d[["M"]]^2), d))
  expect_no_warning(extract_mediation(lm(d$M ~ d$X + d$C), model_y = lm(d$Y ~ d$X + d$M + log(d$C + 9)),
                                      treatment = "d$X", mediator = "d$M"))
})

test_that("arms written as indicators are not transforms of each other", {
  d <- curved_data()
  d$arm3 <- factor(rep(c("A", "B", "C"), length.out = nrow(d)))
  ind <- function(fy) one(M ~ I(arm3 == "B") + I(arm3 == "C"), fy, d, treatment = 'I(arm3 == "B")TRUE')
  expect_no_warning(x <- ind(Y ~ I(arm3 == "B") + I(arm3 == "C") + M))
  ref <- one(M ~ arm3, Y ~ arm3 + M, d, treatment = "arm3B")
  expect_equal(c(nie(x)), c(nie(ref)))
  expect_no_error(suppressWarnings(ind(Y ~ I(arm3 == "B") * M + I(arm3 == "C") * M)))
})

test_that("a term that is linear in the mediator gets the covariate warning, not this one", {
  d <- curved_data()
  for (fy in list(Y ~ X + M + C + I(M * C / 2), Y ~ X + M + C + I(-M * C), Y ~ X + M + C + C:scale(M),
                  Y ~ X + M + C + C:I(M - 1))) {
    expect_identical(warning_classes(one(M ~ X, fy, d)), "medfit_moderated_path", info = deparse(fy))
  }
  centered <- transform(d, C = C - mean(C))
  expect_identical(warning_classes(one(M ~ X, Y ~ X + M + C + C:scale(M), centered)), character())
  # linear, but its coefficient is left out at every covariate value
  expect_identical(warning_classes(one(M ~ X, Y ~ X + M + I(M - C), d)), "medfit_nonlinear_path")
})

test_that("matrix terms: a named column is the mediator; a basis is a transform of itself", {
  d <- curved_data()
  x <- function(fy) one(M ~ X, fy, d, mediator = "cbind(M, C)M")
  warns(x(Y ~ X + cbind(M, C) + I(M^2)), "`I(M^2)`")
  expect_no_warning(x(Y ~ X + cbind(M, C)))
  warns(one(N ~ poly(T, 2), Q ~ poly(T, 2) + N, d, "poly(T, 2)1", "N"), "`poly(T, 2)` in the model for 'N'")
})

test_that("lmer: a product with a transformed mediator stops", {
  skip_if_not_installed("lme4")
  withr::local_seed(809)
  g <- rep(1:60, each = 10)
  d <- data.frame(g = g, X = rep(0:1, 30)[g])
  d$M <- 0.5 * d$X + rnorm(60)[g] + rnorm(600)
  d$Y <- 0.3 * d$X + 0.4 * d$M + 0.2 * d$X * d$M^2 + rnorm(60)[g] + rnorm(600)
  d$Mb <- ave(d$M, d$g)
  d$Mw <- d$M - d$Mb
  expect_error(extract_mediation(lme4::lmer(M ~ X + (1 | g), d), treatment = "X", mediator = "M",
                                 model_y = lme4::lmer(Y ~ X + Mw + Mb + X:I(M^2) + (1 | g), d)),
               class = "medfit_error_nonlinear_path")
})

test_that("a transform written as an interaction of the variable with itself warns", {
  d <- curved_data()
  # M:I(M - 1) is M^2 - M
  x <- warns(one(M ~ X, Y ~ X + M + M:I(M - 1), d), "`M:I(M - 1)` in the model for 'Y'")
  square <- lm(Y ~ X + M + I(M^2), d)
  expect_equal(x@b_path, coef(square)[["M"]] + coef(square)[["I(M^2)"]])
  for (fy in list(Y ~ X + M + C + M:I(M * C), Y ~ X + M + C + C:M:I(M + 2), Y ~ X + M + I(M - 1):I(M + 1))) {
    warns(one(M ~ X, fy, d))
  }
  warns(one(N ~ T + T:I(T - 1), Q ~ T + N, d, "T", "N"), "in the model for 'N'")
  # for a 0/1 treatment the term is 0 and has no coefficient; with a covariate the product is linear in M
  expect_no_warning(one(M ~ X + X:I(X - 1), Y ~ X + M, d))
  expect_no_warning(one(M ~ X, Y ~ X + M + C + I(C - 1):C, d), class = "medfit_nonlinear_path")
  expect_no_warning(suppressWarnings(one(M ~ X, Y ~ X + M + C + C:I(M * 2), d), classes = "medfit_moderated_path"),
                    class = "medfit_nonlinear_path")
})
