# extract_mediation() must not return wrong numbers in silence: the wrong mediator model, arrows against the structure,
# standardized estimates with unstandardized errors, a wrong number of rows and lost arguments (0.30.0 did all of them).

ec_data <- function(n = 300L, seed = 11L) {
  set.seed(seed)
  C <- rnorm(n)
  X <- rnorm(n)
  U <- rnorm(n)
  M1 <- 0.5 * X + 0.3 * C + U + 0.5 * rnorm(n)
  M2 <- 0.4 * X + 0.2 * C + U + 0.5 * rnorm(n)
  data.frame(X, C, M1, M2, Y = 0.2 * X + 0.3 * M1 + 0.3 * M2 + rnorm(n), B = rep(0:1, length.out = n))
}

ec_two <- function(f1 = M1 ~ X + C, f2 = M2 ~ X + C, fy = Y ~ X + M1 + M2 + C, d = ec_data(), ...) {
  extract_mediation(lm(f1, d), model_y = lm(fy, d), treatment = "X", mediator = c("M1", "M2"),
                    mediator_models = list(lm(f2, d)), ...)
}

ec_one <- function(fm, fy = Y ~ X + M1, d = ec_data(), mediator = "M1", fit = lm, ...) {
  extract_mediation(fit(fm, d), model_y = lm(fy, d), treatment = "X", mediator = mediator, ...)
}

test_that("a mediator model for another variable, or for a transform, stops", {
  d <- ec_data()
  other <- "The mediator model has the response"
  expect_error(ec_one(M2 ~ X), other)
  expect_error(ec_one(log(M1 + 20) ~ X), other)
  expect_error(ec_one(I(2 * M1) ~ X), other)
  expect_error(ec_one(M2 ~ X, Y ~ X * M1), other)
  expect_error(fit_mediation(Y ~ X + M1, M2 ~ X, d, "X", "M1"), other)
  expect_error(fit_mediation(Y ~ X + M1, log(M1 + 20) ~ X, d, "X", "M1"), other)
  # several mediators, parallel, serial and joint
  expect_error(ec_two(f1 = log(M1 + 20) ~ X + C), other)
  expect_error(ec_two(f2 = I(M2 / 2) ~ X + C), other)
  expect_error(ec_two(f1 = log(M1 + 20) ~ X, f2 = M2 ~ X + M1, fy = Y ~ X + M2), other)
  expect_error(ec_two(f1 = log(M1 + 20) ~ X, f2 = M2 ~ X, fy = Y ~ X * M1 + M2), other)
})

test_that("every way to write the mediator itself still works", {
  d <- ec_data()
  d$M <- as.integer(d$M1 > 0)
  d$F <- factor(ifelse(d$M == 1L, "yes", "no"))
  d$centered <- d$M1 - mean(d$M1)
  nie_of <- function(...) nie(ec_one(..., d = d))[[1L]]
  linear <- unname(coef(lm(M1 ~ X, d))["X"] * coef(lm(Y ~ X + M1, d))["M1"])
  expect_equal(nie_of(M1 ~ X), linear)
  expect_equal(nie_of(d[["M1"]] ~ X), linear)
  expect_equal(nie_of(d$M1 ~ X), linear)
  expect_equal(nie_of(M1 ~ X, Y ~ X + centered, mediator = "centered"), linear)
  expect_equal(nie_of(log(M1 + 20) ~ X, Y ~ X + log(M1 + 20), mediator = "log(M1 + 20)"),
               unname(coef(lm(log(M1 + 20) ~ X, d))["X"] * coef(lm(Y ~ X + log(M1 + 20), d))[3L]))
  logit <- function(f, data) glm(f, binomial(), data)
  binary <- unname(coef(logit(M ~ X, d))["X"] * coef(lm(Y ~ X + M, d))["M"])
  for (f in c(M ~ X, factor(M) ~ X, I(M == 1) ~ X, cbind(M, 1 - M) ~ X)) {
    expect_equal(nie_of(f, Y ~ X + M, mediator = "M", fit = logit), binary)
  }
  expect_equal(nie_of(F ~ X, Y ~ X + F, mediator = "Fyes", fit = logit), binary)
  expect_equal(nie_of(as.numeric(F == "yes") ~ X, Y ~ X + F, mediator = "Fyes"),
               unname(coef(lm(M ~ X, d))["X"] * coef(lm(Y ~ X + M, d))["M"]))
  # a shifted mediator moves E[M | X = 0], which the four-way effects use
  expect_error(nie_of(M1 ~ X, Y ~ X * centered, mediator = "centered"), "The mediator model has the response")
})

test_that("categories count only when both models code them the same way", {
  d <- ec_data()
  d$F <- factor(ifelse(d$M1 > 0, "yes", "no"))
  d$G <- cut(d$M1, c(-Inf, -0.5, 0.5, Inf), c("a", "b", "c"))
  d$w <- rep(c(1, 1, 0), length.out = nrow(d))
  other <- "The mediator model has the response"
  logit <- function(f) glm(f, binomial(), d)
  ex <- function(m, y, mediator) extract_mediation(m, model_y = y, treatment = "X", mediator = mediator)
  back <- transform(d, F = relevel(d$F, "yes"))
  expect_error(ex(logit(F ~ X), lm(Y ~ X + F, back), "Fno"), other)
  expect_error(ex(logit(F ~ X), lm(Y ~ X + F, d, contrasts = list(F = "contr.sum")), "F1"), other)
  expect_error(ex(logit(G ~ X), lm(Y ~ X + G, d), "Gb"), other)
  # 1 and 2 for the two categories
  d$S <- as.numeric(d$F)
  expect_equal(nie(ex(logit(F ~ X), lm(Y ~ X + S, d), "S"))[[1L]],
               nie(ex(logit(F ~ X), lm(Y ~ X + F, d), "Fyes"))[[1L]])
  d$S <- -d$S
  expect_error(ex(logit(F ~ X), lm(Y ~ X + S, d), "S"), other)
  # weights of 0, no stored response, and two samples
  expect_no_error(ex(glm(I(F == "yes") ~ X, binomial(), d, weights = w), lm(Y ~ X + F, d, weights = w), "Fyes"))
  expect_no_error(ex(glm(cbind(M1 > 0, M1 <= 0) ~ X, binomial(), d, y = FALSE), lm(Y ~ X + F, d), "Fyes"))
  halves <- split(d, rep(1:2, each = nrow(d) / 2))
  expect_no_error(suppressWarnings(ex(glm(factor(F) ~ X, binomial(), halves[[1L]]), lm(Y ~ X + F, halves[[2L]]),
                                      "Fyes")))
})

test_that("a constant difference is allowed only where it leaves the a path as it is", {
  d <- ec_data()
  d$P <- exp(d$M1)
  d$X1 <- d$X + 1
  other <- "The mediator model has the response"
  ex <- function(m, y, mediator, treatment = "X") {
    extract_mediation(m, model_y = y, treatment = treatment, mediator = mediator)
  }
  expect_error(ex(lm(I(M1 - 3) ~ X1 - 1, d), lm(Y ~ X1 + M1, d), "M1", "X1"), other)
  expect_error(ex(glm(I(P + 1) ~ X, Gamma("log"), d), lm(Y ~ X + P, d), "P"), other)
  # rounding of a large mean is no difference, another variable is
  d$big <- 1e9 + d$M1
  d$c_big <- d$big - mean(d$big)
  expect_no_error(ex(lm(big ~ X, d), lm(Y ~ X + c_big, d), "c_big"))
  d$other <- d$c_big + rnorm(nrow(d))
  expect_error(ex(lm(big ~ X, d), lm(Y ~ X + other, d), "other"), other)
  # rows in another order, and another column of a matrix
  expect_error(ex(lm(M1[300:1] ~ X, d), lm(Y ~ X + M1, d), "M1"), other)
  d$Z <- cbind(one = d$M1, two = d$M2)
  expect_error(ex(lm(Z[, 1] ~ X, d), lm(Y ~ X + Z, d), "Ztwo"), other)
  expect_no_error(ex(lm(Z[, 1] ~ X, d), lm(Y ~ X + Z, d), "Zone"))
})

test_that("the same variable cannot be treatment and mediator, and a formula needs a left side", {
  d <- ec_data()
  expect_error(fit_mediation(Y ~ X + M1, M1 ~ X, d, "X", "X"), "must be different variables")
  expect_error(ec_one(M1 ~ X, mediator = "X"), "must be different variables")
  expect_error(fit_mediation(Y ~ X + M1, ~X, d, "X", "M1"), "`formula_m` needs a variable on its left side")
  expect_error(fit_mediation(~ X + M1, M1 ~ X, d, "X", "M1"), "`formula_y` needs a variable on its left side")
})

test_that("a forced parallel structure stops on a chain, for every kind of fit", {
  d <- ec_data()
  not_parallel <- "The mediators are not parallel: the model for 'M2' uses 'M1'"
  expect_error(ec_two(f2 = M2 ~ X + M1, structure = "parallel"), not_parallel)
  chain <- "M1 ~ X\nM2 ~ X + M1\nY ~ X + M1 + M2"
  native <- fit_sem(chain, d)
  expect_error(extract_mediation(native, "X", c("M1", "M2"), structure = "parallel"), not_parallel)
  expect_s7_class(extract_mediation(native, "X", c("M1", "M2")), SerialMediationData)
  skip_if_not_installed("lavaan")
  fit <- lavaan::sem(chain, d)
  expect_error(extract_mediation(fit, treatment = "X", mediator = c("M1", "M2"), structure = "parallel"), not_parallel)
  # a path fixed at 0 is no arrow
  none <- lavaan::sem(paste0(sub("X + M1\nY", "X + 0*M1\nY", chain, fixed = TRUE), "\nM1 ~~ M2"), d)
  x <- extract_mediation(none, treatment = "X", mediator = c("M1", "M2"), structure = "parallel")
  expect_equal(te(x)[[1L]], unname(coef(lm(Y ~ X, d))["X"]), tolerance = 1e-6)
})

test_that("a transform of a mediator is an arrow too, and a removed term is not", {
  for (f in c(M2 ~ X + log(M1 + 20), M2 ~ X + I(M1^2), M2 ~ X + poly(M1, 2))) {
    expect_error(suppressWarnings(ec_two(f2 = f)), "not parallel")
  }
  expect_s7_class(ec_two(f2 = M2 ~ X + C + M1 - M1), ParallelMediationData)
})

test_that("mediators that predict each other, or a wrong order, stop", {
  d <- ec_data()
  no_chain <- "The mediators do not form a chain: the model for 'M1' uses 'M2'"
  expect_error(ec_two(f1 = M1 ~ X + M2, f2 = M2 ~ X + M1), no_chain)
  skip_if_not_installed("lavaan")
  both <- suppressWarnings(lavaan::sem("M1 ~ X + M2 + C\nM2 ~ X + M1\nY ~ X + M1 + M2\nC ~~ X", d))
  expect_error(extract_mediation(both, treatment = "X", mediator = c("M1", "M2")), no_chain)
})

test_that("the outcome as a predictor of a mediator stops", {
  d <- ec_data()
  uses_y <- "uses the outcome 'Y' as a predictor"
  expect_error(ec_two(f1 = M1 ~ X + C + Y), uses_y)
  expect_error(ec_two(f1 = M1 ~ X + C + I(Y^2)), uses_y)
  expect_error(ec_two(f2 = M2 ~ .), uses_y)
  expect_error(ec_two(M1 ~ X + Y, M2 ~ X + Y, Y ~ X * M1 + M2, d = transform(d, X = B)), "the same covariates")
  expect_error(ec_one(M1 ~ X + Y), uses_y)
  expect_error(fit_mediation(Y ~ X + M1, M1 ~ X + ., d, "X", "M1"), uses_y)
  if (requireNamespace("lme4", quietly = TRUE)) {
    d$g <- rep(1:30, each = 10)
    d$X <- rep(rep(0:1, 15), each = 10)
    d$M_bar <- ave(d$M1, d$g)
    d$M_w <- d$M1 - d$M_bar
    mixed <- function(f) suppressMessages(lme4::lmer(f, d))
    expect_error(extract_mediation(mixed(M1 ~ X + Y + (1 | g)), model_y = mixed(Y ~ X + M_w + M_bar + (1 | g)),
                                   treatment = "X", mediator = "M1"), uses_y)
  }
  loop <- "M1 ~ X + Y + C\nY ~ X + M1"
  skip_if_not_installed("lavaan")
  expect_error(extract_mediation(suppressWarnings(lavaan::sem(loop, d)), treatment = "X", mediator = "M1",
                                 outcome = "Y"), uses_y)
  expect_error(ec_one(M1 ~ X + offset(Y)), uses_y)
  expect_error(extract_mediation(lm(M1 ~ X, d, offset = Y), model_y = lm(Y ~ X + M1, d), treatment = "X",
                                 mediator = "M1"), uses_y)
  expect_error(ec_one(M1 ~ X + Y, I(Y - mean(C)) ~ X + M1), uses_y)
  expect_error(ec_one(M1 ~ X + Y, I(Y - C) ~ X + M1 + C), uses_y)
  # the baseline of a change score is a covariate
  d$Y0 <- d$C
  expect_no_error(ec_one(M1 ~ X + Y0, I(Y - Y0) ~ X + M1 + Y0, d = d))
})

test_that("standardized lavaan estimates come with their own covariance", {
  skip_if_not_installed("lavaan")
  d <- ec_data()
  d$M2 <- 5 * d$M2
  # medfit's delta method on standardized paths against lavaan's own, for effects defined with `:=`
  one <- "M1 ~ a*X\nY ~ cp*X + b*M1\nind := a*b\ntot := cp + a*b"
  two <- "M1 ~ a1*X\nM2 ~ a2*X\nY ~ cp*X + b1*M1 + b2*M2\nM1 ~~ M2\nind := a1*b1 + a2*b2\ntot := cp + a1*b1 + a2*b2"
  chain <- "M1 ~ X\nM2 ~ d*M1\nY ~ cp*X + b*M2\nM1 ~ a*X\nind := a*d*b\ntot := cp + a*d*b"
  for (se in c("standard", "robust.sem")) {
    for (case in list(list(one, "M1"), list(two, c("M1", "M2")), list(chain, c("M1", "M2")))) {
      fit <- lavaan::sem(case[[1L]], d, se = se)
      std <- lavaan::standardizedSolution(fit)
      x <- extract_mediation(fit, treatment = "X", mediator = case[[2L]], outcome = "Y", standardized = TRUE)
      got <- as.data.frame(tidy(x))
      pick <- function(term, column) got[got$term == term, column]
      expect_equal(pick("nie", "estimate"), std$est.std[std$lhs == "ind"], tolerance = 1e-6)
      expect_equal(pick("nie", "std_error"), std$se[std$lhs == "ind"], tolerance = 1e-5)
      expect_equal(pick("te", "std_error"), std$se[std$lhs == "tot"], tolerance = 1e-5)
      expect_equal(pick("c_prime", "std_error"), std$se[std$label == "cp"], tolerance = 1e-5)
      # the planted defect: the unstandardized errors are far from these
      raw <- as.data.frame(tidy(extract_mediation(fit, treatment = "X", mediator = case[[2L]], outcome = "Y")))
      expect_gt(abs(raw$std_error[raw$term == "nie"] / pick("nie", "std_error") - 1), 0.05)
    }
  }
})

test_that("paths with one label keep their own standardized errors, and a fixed path has none", {
  skip_if_not_installed("lavaan")
  d <- ec_data()
  d$M2 <- 5 * d$M2
  fit <- lavaan::sem("M1 ~ X\nM2 ~ X\nY ~ X + b*M1 + b*M2\nM1 ~~ M2", d)
  std <- lavaan::standardizedSolution(fit)
  x <- extract_mediation(fit, treatment = "X", mediator = c("M1", "M2"), standardized = TRUE)
  expect_equal(unname(x@b_paths), std$est.std[std$label == "b"], tolerance = 1e-8)
  expect_equal(unname(sqrt(diag(x@vcov)[c("b1", "b2")])), std$se[std$label == "b"], tolerance = 1e-6)
  fixed <- lavaan::sem("M1 ~ 0.5*X\nY ~ X + M1", d)
  x <- extract_mediation(fixed, treatment = "X", mediator = "M1", standardized = TRUE)
  expect_true(is.na(x@vcov["a", "a"]))
  expect_equal(x@a_path, lavaan::standardizedSolution(fixed)$est.std[1L])
})

test_that("one parameter for two paths, or no standard errors, gives NA with a warning", {
  skip_if_not_installed("lavaan")
  d <- ec_data()
  none <- "lavaan gives no covariance of the standardized estimates"
  one <- lavaan::sem("M1 ~ a*X\nY ~ X + a*M1", d, ceq.simple = TRUE)
  expect_warning(x <- extract_mediation(one, treatment = "X", mediator = "M1", standardized = TRUE), none)
  expect_equal(x@b_path, lavaan::standardizedSolution(one)$est.std[3L])
  # the usual form of the same model, with the shared label on paths that are not next to each other
  two <- lavaan::sem("M1 ~ a*X\nY ~ X + a*M1", d)
  std <- lavaan::standardizedSolution(two)
  x <- extract_mediation(two, treatment = "X", mediator = "M1", standardized = TRUE)
  expect_equal(unname(sqrt(diag(x@vcov)[c("a", "c_prime", "b")])), std$se[1:3], tolerance = 1e-6)
  # user labels of one path stay
  own <- lavaan::sem("M1 ~ aa*X\nY ~ bb*M1 + 0.1*C + X", d)
  x <- extract_mediation(own, treatment = "X", mediator = "M1", standardized = TRUE)
  expect_true(all(c("aa", "bb") %in% names(x@estimates)))
  expect_false(anyNA(x@vcov))
})

test_that("standardized four-way effects stop, for the scales of the product do not combine", {
  skip_if_not_installed("lavaan")
  d <- transform(ec_data(), XM = X * M1)
  fit <- lavaan::sem("M1 ~ X\nY ~ X + M1 + XM", d, meanstructure = TRUE)
  expect_error(extract_mediation(fit, treatment = "X", mediator = "M1", outcome = "Y", interaction = "XM",
                                 standardized = TRUE), "not supported with a treatment-by-mediator product")
})

test_that("`@n_obs` and `@data` are the rows of the fits, also after `subset`", {
  d <- ec_data()
  d$M1[c(3L, 120L)] <- NA
  use <- 21:180
  f <- function(formula, rows = use) eval(bquote(lm(.(formula), d, subset = .(rows))))
  x <- extract_mediation(f(M1 ~ X), model_y = f(Y ~ X + M1), treatment = "X", mediator = "M1", data = d)
  expect_identical(x@n_obs, 159L)
  expect_identical(x@data, d[setdiff(use, 120L), ])
  expect_equal(unname(coef(lm(M1 ~ X, x@data))["X"]), x@a_path)
  expect_identical(x@equations$m$data_rows, seq_len(159L))
  whole <- setdiff(use, 120L)
  two <- extract_mediation(f(M1 ~ X, whole), model_y = f(Y ~ X + M1 + M2, whole), treatment = "X",
                           mediator = c("M1", "M2"), mediator_models = list(f(M2 ~ X, whole)), data = d)
  expect_identical(two@n_obs, 159L)
  # different subsets fit different samples
  expect_warning(extract_mediation(f(M1 ~ X), model_y = f(Y ~ X + M1, 1:100), treatment = "X", mediator = "M1",
                                   data = d), "different sets of rows")
  expect_warning(x <- extract_mediation(f(M1 ~ X, 1:200), model_y = f(Y ~ X + M1, 101:300), treatment = "X",
                                        mediator = "M1", data = ec_data()), "different sets of rows")
  # reversed rows, and a term computed before the subset was taken
  x <- extract_mediation(f(M1 ~ X, 300:1), model_y = f(Y ~ X + M1, 300:1), treatment = "X", mediator = "M1", data = d)
  expect_identical(x@data, d[-c(3L, 120L), ])
  x <- expect_no_warning(extract_mediation(f(M1 ~ X + I(C - mean(C))), model_y = f(Y ~ X + M1), treatment = "X",
                                           mediator = "M1", data = d))
  expect_identical(x@data, d[setdiff(use, 120L), ])
  # a sorted copy without row names: the dropped rows are not those of `data`
  gap <- replace(ec_data(), 4L, replace(ec_data()$M2, 4L, NA))
  copy <- gap[order(gap$Y), ]
  rownames(copy) <- NULL
  expect_warning(extract_mediation(lm(M1 ~ X + M2, copy), model_y = lm(Y ~ X + M1 + M2, copy), treatment = "X",
                                   mediator = "M1", data = gap), "could not be found in `data`")
  # data of other people cannot be tied to the fits
  expect_warning(x <- extract_mediation(f(M1 ~ X), model_y = f(Y ~ X + M1), treatment = "X", mediator = "M1",
                                        data = ec_data(seed = 12L)), "could not be found in `data`")
  expect_identical(x@n_obs, 159L)
})

test_that("an argument the method does not use stops, with the name it may have meant", {
  d <- ec_data()
  expect_error(ec_two(structures = "parallel"), "does not use `structures`.*Did you mean `structure`")
  expect_error(ec_one(M1 ~ X, engine = "sem"), "`engine` belongs to fit_mediation")
  expect_error(ec_one(M1 ~ X, fit = function(f, d) glm(f, data = d), standardized = TRUE), "not use `standardized`")
  native <- fit_sem("M1 ~ X\nY ~ X + M1", d)
  expect_error(extract_mediation(native, "X", "M1", outcom = "Y"), "Did you mean `outcome`")
  expect_identical(extract_mediation(native, "X", "M1", "Y"), extract_mediation(native, "X", "M1", outcome = "Y"))
  expect_error(ec_one(M1 ~ X, known = 1), "does not use `known`")
  skip_if_not_installed("lavaan")
  fit <- lavaan::sem("M1 ~ X\nY ~ X + M1", d)
  expect_error(extract_mediation(fit, treatment = "X", mediator = "M1", standardised = TRUE),
               "Did you mean `standardized`")
  expect_error(extract_mediation(fit, treatment = "X", mediator = "M1", vcov_fun = vcov), "does not use `vcov_fun`")
})

test_that("names on `mediator_models` or `mediator` hide no chain", {
  d <- ec_data()
  not_parallel <- "The mediators are not parallel: the model for 'M2' uses 'M1'"
  for (fit in list(lm, function(f, data) glm(f, data = data))) {
    for (mediator in list(c("M1", "M2"), c(a = "M1", b = "M2"))) {
      expect_error(extract_mediation(fit(M1 ~ X, d), model_y = fit(Y ~ X + M1 + M2, d), treatment = "X",
                                     mediator = mediator, mediator_models = list(M2 = fit(M2 ~ X + M1, d)),
                                     structure = "parallel"), not_parallel)
    }
  }
})

test_that("a named `mediator` gives the same result as an unnamed one", {
  d <- ec_data()
  b <- transform(d, X = B)
  named <- c(a = "M1", b = "M2")
  cases <- list(parallel = list(M2 ~ X + C, Y ~ X + M1 + M2 + C, d, ParallelMediationData),
                serial = list(M2 ~ X + C + M1, Y ~ X + M1 + M2 + C, d, SerialMediationData),
                joint = list(M2 ~ X + C, Y ~ X * M1 + M2 + C, b, JointMediationData))
  for (case in cases) {
    for (fit in list(lm, function(f, data) glm(f, data = data))) {
      run <- function(mediator) {
        extract_mediation(fit(M1 ~ X + C, case[[3L]]), model_y = fit(case[[2L]], case[[3L]]), treatment = "X",
                          mediator = mediator, mediator_models = list(fit(case[[1L]], case[[3L]])))
      }
      expect_no_error(got <- run(named))
      expect_true(S7::S7_inherits(got, case[[4L]]))
      want <- run(unname(named))
      expect_identical(got@mediators, want@mediators)
      expect_identical(got@estimates, want@estimates)
      expect_identical(got@vcov, want@vcov)
    }
  }
  # one mediator, through both entry points (worked before; a control)
  expect_identical(ec_one(M1 ~ X, mediator = c(a = "M1"), d = d)@estimates, ec_one(M1 ~ X, d = d)@estimates)
  expect_identical(fit_mediation(Y ~ X + M1, M1 ~ X, d, "X", c(a = "M1"))@estimates,
                   fit_mediation(Y ~ X + M1, M1 ~ X, d, "X", "M1")@estimates)
})

test_that("names and other attributes of the roles do not matter, with every kind of model", {
  # the same call with plain and with decorated roles
  same <- function(run, mediator) {
    marked <- function(x, names) structure(stats::setNames(x, names), label = "role")
    want <- run("X", mediator, "Y")
    got <- run(marked("X", "t"), marked(mediator, letters[seq_along(mediator)]), marked("Y", "y"))
    expect_identical(got@estimates, want@estimates)
    expect_identical(got@treatment, want@treatment)
    expect_identical(got@outcome, want@outcome)
  }
  d <- ec_data()
  both <- c("M1", "M2")
  d2 <- transform(d, X = B)
  lms <- function(f2, fy) {
    function(t, m, y) {
      extract_mediation(lm(M1 ~ X, d2), model_y = lm(fy, d2), treatment = t, mediator = m, outcome = y,
                        mediator_models = list(lm(f2, d2)))
    }
  }
  same(lms(M2 ~ X, Y ~ X + M1 + M2), both)
  same(lms(M2 ~ X + M1, Y ~ X + M1 + M2), both)
  same(lms(M2 ~ X, Y ~ X * M1 + M2), both)
  four <- list(lm(M1 ~ X, d2), lm(Y ~ X * M1, d2))
  same(function(t, m, y) extract_mediation(four[[1]], four[[2]], treatment = t, mediator = m, outcome = y), "M1")
  one <- "M1 ~ X\nY ~ X + M1"
  two <- "M1 ~ X\nM2 ~ X\nY ~ X + M1 + M2\nM1 ~~ M2"
  chain <- "M1 ~ X\nM2 ~ X + M1\nY ~ X + M1 + M2"
  sem <- function(fit) function(t, m, y) extract_mediation(fit, treatment = t, mediator = m, outcome = y)
  same(sem(fit_sem(one, d)), "M1")
  same(sem(fit_sem(two, d)), both)
  same(sem(fit_sem(one, d, missing = "fiml", fixed_x = FALSE)), "M1")
  same(sem(fit_sem(two, d, missing = "fiml", fixed_x = FALSE)), both)
  zeros <- "M1 ~~ 0*M2\nM1 ~~ 0*Y\nM2 ~~ 0*Y"
  same(sem(fit_sem(paste(chain, zeros, sep = "\n"), d, missing = "fiml", fixed_x = FALSE)), both)
  skip_if_not_installed("lavaan")
  same(sem(lavaan::sem(one, d)), "M1")
  same(sem(lavaan::sem(two, d)), both)
  same(sem(lavaan::sem(chain, d)), both)
})

test_that("names of the roles do not matter for two-level, mixed and regmedint fits", {
  d <- ec_data()
  bin <- transform(d, X = B)
  if (requireNamespace("regmedint", quietly = TRUE)) {
    reg <- function(t, m) suppressWarnings(fit_mediation(Y ~ X + M1, M1 ~ X, bin, t, m, engine = "regmedint"))
    expect_identical(reg(c(t = "X"), c(a = "M1"))@estimates, reg("X", "M1")@estimates)
  }
  if (requireNamespace("lme4", quietly = TRUE)) {
    g <- withr::with_seed(3, {
      id <- rep(1:40, each = 8)
      X <- rep(0:1, each = 8, length.out = 320)
      M1 <- 0.5 * X + rnorm(40)[id] + rnorm(320)
      data.frame(id, X, M1, Mb = ave(M1, id), Y = 0.3 * X + 0.4 * M1 + rnorm(40)[id] + rnorm(320))
    })
    fm <- lme4::lmer(M1 ~ X + (1 | id), g)
    fy <- lme4::lmer(Y ~ X + M1 + Mb + (1 | id), g)
    mix <- function(t, m) extract_mediation(fm, model_y = fy, treatment = t, mediator = m)
    expect_identical(mix(c(t = "X"), c(a = "M1"))@estimates, mix("X", "M1")@estimates)
  }
  skip_if_not_installed("lavaan")
  fit <- tlp_fixture("base")
  lev <- function(t, m, y) extract_mediation(fit, treatment = t, mediator = m, outcome = y)
  expect_identical(lev(c(t = "X"), c(a = "M1", b = "M2"), c(y = "Y"))@estimates, lev("X", c("M1", "M2"), "Y")@estimates)
})

test_that("names of the list of models do not end up in the result", {
  d <- ec_data()
  run <- function(f2, fy, names = NULL) {
    models <- stats::setNames(list(lm(f2, d)), names)
    extract_mediation(lm(M1 ~ X, d), model_y = lm(fy, d), treatment = "X", mediator = c("M1", "M2"),
                      mediator_models = models)
  }
  for (f2 in list(M2 ~ X, M2 ~ X + M1)) {
    got <- run(f2, Y ~ X + M1 + M2, "second")
    want <- run(f2, Y ~ X + M1 + M2)
    # the terms in `data` and `equations` hold the environment of the formula, which has the names
    for (p in setdiff(S7::prop_names(want), c("data", "equations"))) {
      expect_identical(S7::prop(got, p), S7::prop(want, p))
    }
    expect_equal(got@data, want@data, ignore_attr = TRUE)
    expect_named(got@equations, names(want@equations))
  }
})

test_that("attributes on `mediator` do not hide a chain", {
  d <- ec_data()
  run <- function(mediator) {
    extract_mediation(lm(M1 ~ X, d), model_y = lm(Y ~ X + M1 + M2, d), treatment = "X", mediator = mediator,
                      mediator_models = list(lm(M2 ~ X + M1, d)), structure = "parallel")
  }
  expect_error(run(structure(c("M1", "M2"), label = "roles")), "not parallel")
  expect_error(run(matrix(c("M1", "M2"), 2L)), "not parallel")
})

test_that("an offset with the mediator stops when the outcome model has a copy of the mediator", {
  d <- ec_data()
  d$Mc <- d$M1 - mean(d$M1)
  one <- function(fy) extract_mediation(lm(M1 ~ X, d), model_y = lm(fy, d), treatment = "X", mediator = "Mc")
  expect_error(one(Y ~ X + Mc + offset(M1)), class = "medfit_error_path_offset")
  expect_error(one(Y ~ X + Mc + offset(0.5 * M1)), class = "medfit_error_path_offset")
  two <- function(fy, f2 = M2 ~ X) {
    extract_mediation(lm(M1 ~ X, d), model_y = lm(fy, d), treatment = "X", mediator = c("M1", "M2"),
                      mediator_models = list(lm(f2, d)))
  }
  expect_error(two(Y ~ X + M1 + M2 + offset(M2)), class = "medfit_error_path_offset")
  # an offset without the mediator is no problem
  plain <- extract_mediation(lm(M1 ~ X, d), model_y = lm(Y ~ X + M1 + offset(C), d), treatment = "X", mediator = "M1")
  expect_equal(nie(one(Y ~ X + Mc + offset(C))), nie(plain), ignore_attr = TRUE)
})
