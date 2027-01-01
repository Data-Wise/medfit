# What the residual_cov record of a lavaan or sem engine fit says about each pair of mediators. The truth of each
# model is argued from its implied covariance (psi, cov.all) or from lm() residuals.

skip_if_not_installed("lavaan")

d <- rcs_data()

# model, status of the pair (M1, M2), stated, and whether fit_sem() takes the same text
case <- function(model, status, stated, native = TRUE, ...) {
  list(model = model, status = status, stated = stated, native = native, args = list(...))
}
p <- rcs_p
lab <- rcs_lab
r <- function(constraints, base = p) paste0(base, "M1 ~~ r*M2\n", constraints)
pw <- "M1 ~ X + W\nM2 ~ X + W\nY ~ X + W + M1 + M2\n"
measured <- "L =~ l1 + l2 + l3\nM1 ~ X + L\nM2 ~ X + L\nY ~ X + M1 + M2\n"

run_cases <- function(cases, data = d) {
  for (name in names(cases)) {
    x <- cases[[name]]
    engines <- c("lavaan", if (x$native) "sem")
    for (engine in engines) {
      fit <- do.call(if (engine == "lavaan") rcs_lavaan else rcs_native, c(list(x$model, data), x$args))
      pairs <- rcs_pairs(fit)
      expect_identical(pairs$status, x$status, info = paste(name, engine))
      expect_identical(pairs$stated, x$stated, info = paste(name, engine))
    }
  }
}

test_that("a written row, its order and a start value; a number written in the model", {
  run_cases(list(
    omitted = case(p, "zero", FALSE),
    free = case(paste0(p, "M1 ~~ M2"), "estimated", TRUE),
    reversed = case(paste0(p, "M2 ~~ M1"), "estimated", TRUE),
    start = case(paste0(p, "M1 ~~ start(0.3)*M2"), "estimated", TRUE),
    zero = case(paste0(p, "M1 ~~ 0*M2"), "zero", TRUE),
    tiny = case(paste0(p, "M1 ~~ 1e-10*M2"), "fixed", TRUE),
    number = case(paste0(p, "M1 ~~ 0.3*M2"), "fixed", TRUE),
    two_outcomes = case(paste0(p, "Y2 ~ X + M1 + M2\nM1 ~~ M2"), "estimated", TRUE)
  ))
})

test_that("a free row that equality constraints pin is zero or fixed, whatever the other constraints", {
  run_cases(list(
    number = case(r("r == 0.1"), "fixed", TRUE),
    linear = case(r("3*r == 0.3"), "fixed", TRUE),
    defined = case(r("q := 2*r\nq == 1"), "fixed", TRUE),
    zero = case(r("r == 0"), "zero", TRUE),
    exp0 = case(r("exp(r) == 1"), "zero", TRUE),
    defined0 = case(r("g := 3*r\ng == 0"), "zero", TRUE),
    square = case(r("r^2 == 0.09"), "fixed", TRUE),
    own_product0 = case(r("r*r == 0", lab), "zero", TRUE),
    chain = case(r("Y ~~ v*Y\nv == 0.9\nr == v/3"), "fixed", TRUE),
    joint = case(r("Y ~~ v*Y\nr + v == 1.3\nr - v == -0.7"), "fixed", TRUE),
    joint0 = case(r("M1 ~~ u*M1\nr + u == 1.3\nu - r == 1.3"), "zero", TRUE),
    other_inequality = case(r("a - 2*b < 5\nr == 0", lab), "zero", TRUE),
    other_inequality_fixed = case(r("a - 2*b < 5\n3*r == 0.3", lab), "fixed", TRUE),
    bound_and_zero = case(r("b > 0\nr == 0", lab), "zero", TRUE),
    bound_and_zero2 = case(r("b > -1\nr == 0", lab), "zero", TRUE),
    active_bound_and_number = case(r("b > 0.6\nr == 0.2", lab), "fixed", TRUE)
  ))
  # the data say which factor of a*r is 0, not the model, so r is "estimated", the documented limit
  run_cases(list(product0 = case(r("a*r == 0", lab), "estimated", TRUE)))
})

test_that("bounds and inequalities pin only where lower equals upper; ties stay estimated", {
  run_cases(list(
    active = case(r("r < 0.1"), "estimated", TRUE),
    inactive = case(r("r < 5"), "estimated", TRUE),
    both_sides = case(r("r > 0.2\nr < 0.2"), "fixed", TRUE),
    lower = case(paste0(p, "M1 ~~ lower(0.9)*M2"), "estimated", TRUE, native = FALSE),
    upper = case(paste0(p, "M1 ~~ upper(0.1)*M2"), "estimated", TRUE, native = FALSE),
    lower_upper = case(paste0(p, "M1 ~~ lower(0.2)*M2 + upper(0.2)*M2"), "fixed", TRUE, native = FALSE),
    tie = case(r("Y ~~ v*Y\nr == v"), "estimated", TRUE),
    tie_simple = case(r("Y ~~ v*Y\nr == v"), "estimated", TRUE, native = FALSE, ceq.simple = TRUE),
    number_simple = case(r("r == 0.3"), "fixed", TRUE, native = FALSE, ceq.simple = TRUE),
    mlr = case(r("2*r == 0.5"), "fixed", TRUE, native = FALSE, estimator = "MLR"),
    gls = case(r("2*r == 0.5"), "fixed", TRUE, native = FALSE, estimator = "GLS"),
    bootstrap = case(r("3*r == 0.3"), "fixed", TRUE, native = FALSE, se = "bootstrap", bootstrap = 10L)
  ))
})

test_that("predictors, covariates and variables between them leave an unstated zero", {
  run_cases(list(
    covariate = case(pw, "zero", FALSE),
    covariate_row = case(paste0(pw, "M1 ~~ M2"), "estimated", TRUE),
    covariate_one_model = case("M1 ~ X + W\nM2 ~ X\nY ~ X + M1 + M2", "zero", FALSE),
    fixed_x_false = case(p, "zero", FALSE, native = FALSE, fixed.x = FALSE),
    collider = case("Z ~ W\nM1 ~ X + Z\nM2 ~ X\nZ ~~ M1 + M2\nY ~ X + M1 + M2", "zero", FALSE, native = FALSE,
                    fixed.x = FALSE),
    between = case("M1 ~ X\nZ ~ M1\nM2 ~ X + Z\nY ~ X + M1 + M2", "zero", FALSE),
    residual_of_covariate = case("M1 ~ X + W\nM2 ~ X\nY ~ X + M1 + M2\nW ~~ M2", "zero", FALSE, native = FALSE,
                                 fixed.x = FALSE),
    after_outcome = case(paste0(p, "W ~ Y"), "zero", FALSE),
    feedback = case("M1 ~ X + W\nM2 ~ X + Z\nW ~ start(0.2)*Z + l1\nZ ~ 1*W + l2\nY ~ X + M1 + M2", "zero", FALSE,
                    native = FALSE),
    means = case(paste0(p, "M1 ~ 1\nM2 ~ 0*1\nM1 ~~ M2"), "estimated", TRUE)
  ))
})

test_that("a latent variable is a covariate when it is measured elsewhere, by ~ or by =~", {
  run_cases(list(
    measured_tilde = case(measured, "zero", FALSE),
    measured_loading = case(paste0("L =~ l1 + l2 + l3 + M1 + M2\n", p), "zero", FALSE),
    measured_row = case(paste0(measured, "M1 ~~ M2"), "estimated", TRUE),
    higher_order = case(paste0("L =~ l1 + l2\nG =~ 1*L\nL ~~ 0.1*L\nM1 ~ X + G\nM2 ~ X + G\nY ~ X + M1 + M2"),
                        "zero", FALSE, native = FALSE)
  ))
  treated <- "T =~ x1 + x2 + x3\nM1 ~ T\nM2 ~ T\nY ~ T + M1 + M2\n"
  for (text in c(treated, paste0(treated, "M1 ~~ M2"))) {
    pairs <- rcs_pairs(rcs_lavaan(text, d), treatment = "T")
    expect_identical(pairs$status, if (grepl("~~", text)) "estimated" else "zero")
  }
})

test_that("a latent cause of both mediators gives the covariance without a row, and says so", {
  causes <- list(
    loadings = paste0("U =~ 1*M1 + 1*M2\n", p),
    with_outcome = paste0("U =~ 1*M1 + 1*M2 + 1*Y\n", p),
    three = paste0("U =~ M1 + M2 + M3\n", p, "M3 ~ X"),
    half = "U =~ 1*M1\nM1 ~ X\nM2 ~ X + 1*U\nY ~ X + M1 + M2",
    phantom = "U =~ 0\nU ~~ 1*U\nM1 ~ X + start(0.6)*U\nM2 ~ X + 1*U\nY ~ X + M1 + M2",
    phantom_outcome = "U =~ 0*Y + 1*M1\nM1 ~ X\nM2 ~ X + 1*U\nY ~ X + M1 + M2",
    second_order = paste0("V1 =~ 1*M1\nV2 =~ 1*M2\nM1 ~~ 0*M1\nM2 ~~ 0*M2\nV1 ~~ V1\nV2 ~~ V2\n",
                          "U =~ 1*V1 + 1*V2\n", p),
    regressed = paste0("U =~ 1*M1 + 1*M2\nU ~ W\n", p),
    with_residual = "U =~ 1*M1\nU ~~ v*U\nM1 ~~ 0*M1\nM1 ~ X\nM2 ~ X\nY ~ X + M1 + M2\nU ~~ M2"
  )
  for (name in names(causes)) {
    pairs <- rcs_pairs(rcs_lavaan(causes[[name]], d))
    expect_identical(pairs$status, "estimated", info = name)
    expect_identical(pairs$stated, FALSE, info = name)
    expect_identical(pairs$reason, "latent variables add to this covariance", info = name)
    expect_identical(pairs$sample_correlation, NA_real_, info = name)
  }
  for (name in c("loadings", "with_outcome", "three", "half", "regressed")) {
    pairs <- rcs_pairs(rcs_native(causes[[name]], d))
    expect_identical(pairs$status, "estimated", info = name)
  }
  # causes that cancel at some values of their free parameters only
  cancel <- "U =~ 1*M1 + 1*M2\nV =~ 1*M1 + -1*M2\nU ~~ 0*V\nM1 ~~ 0*M1\nM2 ~~ 0*M2\nM1 ~ X\nM2 ~ X\nY ~ X + M1 + M2"
  pairs <- rcs_pairs(rcs_lavaan(cancel, d))
  expect_identical(pairs$status, "estimated")
})

test_that("the covariance from latent causes is the implied one without the part of X, also in lavaan's cov.all", {
  causes <- list(
    loadings = paste0("U =~ 1*M1 + 1*M2\n", p),
    # lavaan fixes the disturbance of the single indicator at 0, so U is the whole residual of M1
    half = "U =~ 1*M1\nM1 ~ X\nM2 ~ X + 1*U\nY ~ X + M1 + M2",
    regressed = paste0("U =~ 1*M1 + 1*M2\nU ~ W\n", p),
    three = paste0("U =~ M1 + M2 + M3\n", p, "M3 ~ X"),
    with_residual = "U =~ 1*M1\nU ~~ v*U\nM1 ~~ 0*M1\nM1 ~ X\nM2 ~ X\nY ~ X + M1 + M2\nU ~~ M2"
  )
  for (name in names(causes)) {
    fit <- rcs_lavaan(causes[[name]], d)
    implied <- unclass(lavaan::lavInspect(fit, "cov.all"))
    # the covariance of M1 and M2 given their predictors: X, and W where it reaches them through the cause
    m <- c("M1", "M2")
    z <- if (name == "regressed") c("X", "W") else "X"
    residual <- implied[m, m] - implied[m, z, drop = FALSE] %*% solve(implied[z, z], implied[z, m, drop = FALSE])
    expect_equal(rcs_pairs(fit)$covariance, residual[1L, 2L], tolerance = 1e-8, info = name)
  }
})

test_that("without a positive residual variance, or with an exact fit, there is no correlation", {
  # no program fits such data, so the reader is given the table
  row <- function(lhs, op, rhs, est, free = 0L, user = 1L) {
    data.frame(lhs, op, rhs, est, free = free, user = user, level = 1L, held = free == 0L,
               solved = FALSE, fit = est)
  }
  table <- rbind(row("M1", "~", "X", 1), row("M2", "~", "X", 1), row("M1", "~~", "M1", 0),
                 row("M2", "~~", "M2", 1), row("M1", "~~", "M2", 0))
  pairs <- medfit:::.sem_residual_pairs(table, c("M1", "M2"), "X", "Y")
  expect_identical(pairs$correlation, NA_real_)
  expect_identical(pairs$status, "zero")
  # a loop of two causes without an end: no covariance can be computed, and that is no error
  loop <- rbind(table, row("U", "=~", "M1", 1), row("V", "=~", "M2", 1), row("U", "~", "V", 1), row("V", "~", "U", 1),
                row("U", "~~", "U", 1))
  pairs <- medfit:::.sem_residual_pairs(loop, c("M1", "M2"), "X", "Y")
  expect_identical(pairs$status, "estimated")
  expect_identical(c(pairs$covariance, pairs$correlation), c(NA_real_, NA_real_))
  moments <- matrix(c(1, 1, 0.5, 1, 1, 0.5, 0.5, 0.5, 2), 3, dimnames = rep(list(c("X", "M1", "M2")), 2))
  expect_identical(medfit:::.sem_sample_correlation(moments, table, c("M1", "M2")), NA_real_)
})

test_that("a latent cause that the constraints switch off leaves a zero", {
  off <- list(
    loading = paste0("U =~ 1*M1 + l*M2\nU ~~ 0.3*U\nl == 0\n", p),
    variance = paste0("U =~ 1*M1 + 1*M2\nU ~~ v*U\nv == 0\n", p),
    variance_and_bound = paste0("U =~ 1*M1 + 1*M2\nU ~~ v*U\nv == 0\nY ~~ q*Y\nq > 0\n", p)
  )
  for (name in names(off)) {
    pairs <- rcs_pairs(rcs_lavaan(off[[name]], d))
    expect_identical(pairs$status, "zero", info = name)
    expect_identical(pairs$reason, NA_character_, info = name)
  }
})

test_that("a latent cause with fixed loadings and variance is a fixed covariance; with a row, estimated", {
  latent <- paste0("U =~ 1*M1 + 1*M2\nU ~~ 0.5*U\n", p)
  written <- paste0(p, "M1 ~~ 0.5*M2")
  one <- rcs_lavaan(latent, d)
  two <- rcs_lavaan(written, d)
  expect_equal(as.numeric(lavaan::logLik(one)), as.numeric(lavaan::logLik(two)), tolerance = 1e-8)
  for (fit in list(one, rcs_native(latent, d))) {
    pairs <- rcs_pairs(fit)
    expect_identical(pairs$status, "fixed")
    expect_equal(pairs$covariance, 0.5, tolerance = 1e-8)
    expect_identical(pairs$stated, FALSE)
  }
  for (row in c("M1 ~~ 0*M2", "M1 ~~ 0.1*M2")) {
    pairs <- rcs_pairs(rcs_lavaan(paste0("U =~ 1*M1 + 1*M2\n", p, row), d))
    expect_identical(pairs$status, "estimated", info = row)
    expect_identical(pairs$stated, TRUE, info = row)
    expect_identical(pairs$reason, "latent variables add to this covariance", info = row)
  }
})

test_that("higher-order causes and latent mediators", {
  measures <- "F1 =~ a1 + a2 + a3\nF2 =~ b1 + b2 + b3\n"
  paths <- "F1 ~ X\nF2 ~ X\nY ~ X + F1 + F2\n"
  status <- function(model, ...) rcs_pairs(rcs_lavaan(model, d, ...), mediators = c("F1", "F2"))$status
  expect_identical(status(paste0(measures, paths)), "zero")
  expect_identical(status(paste0(measures, paths), effect.coding = TRUE), "zero")
  expect_identical(status(paste0(measures, paths, "F1 ~~ F2")), "estimated")
  expect_identical(status(paste0(measures, paths, "a1 ~~ b1")), "zero")
  expect_identical(status(paste0(measures, "G =~ 1*F1 + 1*F2\n", paths)), "estimated")
  # G has one indicator of its own (L); two more are the mediators, so by =~ it is a cause
  expect_identical(status(paste0(measures, "L =~ l1 + l2\nG =~ 1*L + F1 + F2\n", paths)), "estimated")
  expect_identical(status(paste0(measures, paths), std.lv = TRUE), "zero")
  pairs <- rcs_pairs(rcs_native(paste0(measures, paths), d), mediators = c("F1", "F2"))
  expect_identical(pairs$status, "zero")
  expect_identical(pairs$sample_correlation, NA_real_)
})

test_that("three mediators: each pair is read on its own, in the order of `mediator`", {
  three <- "M1 ~ X\nM2 ~ X\nM3 ~ X\nY ~ X + M1 + M2 + M3\n"
  m <- c("M1", "M2", "M3")
  for (fit in list(rcs_lavaan(paste0(three, "M3 ~~ M1"), d), rcs_native(paste0(three, "M3 ~~ M1"), d))) {
    pairs <- rcs_pairs(fit, mediators = m)
    expect_identical(paste(pairs$m1, pairs$m2), c("M1 M2", "M1 M3", "M2 M3"))
    expect_identical(pairs$status, c("zero", "estimated", "zero"))
    expect_identical(pairs$stated, c(FALSE, TRUE, FALSE))
  }
})

test_that("rows that lavaan() adds itself are read by what they do, and not as stated", {
  fit <- suppressWarnings(lavaan::lavaan(paste0(p, "M1 ~~ M2"), data = d, auto.var = TRUE, auto.fix.first = TRUE))
  expect_identical(rcs_pairs(fit)$status, "estimated")
  table <- lavaan::parTable(fit)
  table$user[table$lhs == "M1" & table$rhs == "M2" & table$op == "~~"] <- 0L
  testthat::local_mocked_bindings(parTable = function(...) table, .package = "lavaan")
  pairs <- rcs_pairs(fit)
  expect_identical(pairs$status, "estimated")
  expect_identical(pairs$stated, FALSE)
})

test_that("units do not change a status", {
  small <- d
  small$M1 <- d$M1 * 1e-4
  small$M2 <- d$M2 * 1e-4
  expect_identical(rcs_pairs(rcs_lavaan(paste0(p, "M1 ~~ M2"), small))$status, "estimated")
  expect_identical(rcs_pairs(rcs_native(paste0(p, "M1 ~~ M2"), small))$status, "estimated")
  expect_identical(rcs_pairs(rcs_lavaan(r(sprintf("2*r == %.10g", 1e-8 * 0.6)), small))$status, "fixed")
  large <- d
  large$M1 <- d$M1 * 1e5
  large$M2 <- d$M2 * 1e5
  expect_identical(rcs_pairs(rcs_lavaan(p, large))$status, "zero")
  expect_identical(rcs_pairs(rcs_native(p, large))$status, "zero")
  wide <- d
  wide$W <- d$W * 1e5
  for (model in c(pw, paste0(pw, "M1 ~~ 0*M2"))) {
    pairs <- rcs_pairs(rcs_lavaan(model, wide))
    expect_identical(pairs$status, "zero")
    expect_identical(pairs$reason, NA_character_)
    expect_identical(rcs_pairs(rcs_native(model, wide))$status, "zero")
  }
})

test_that("missing data, weights, sample moments, ordered outcomes and conditional.x", {
  holes <- d
  holes$M1[1:60] <- NA
  holes$Y[50:90] <- NA
  for (h1 in c(TRUE, FALSE)) {
    pairs <- rcs_pairs(rcs_lavaan(p, holes, missing = "fiml", h1 = h1))
    expect_identical(pairs$status, "zero")
    expect_identical(pairs$sample_correlation, NA_real_)
  }
  expect_identical(rcs_pairs(rcs_lavaan(paste0(p, "M1 ~~ M2"), holes, missing = "fiml"))$status, "estimated")
  native <- rcs_native(paste0(p, "M1 ~~ M2"), holes, missing = "fiml", fixed_x = FALSE)
  pairs <- rcs_pairs(native)
  expect_identical(pairs$status, "estimated")
  expect_identical(pairs$sample_correlation, NA_real_)

  w <- d
  set.seed(11)
  w$w <- stats::runif(nrow(w), 0.5, 2)
  oracle <- function(wt) {
    e <- cbind(stats::resid(stats::lm(M1 ~ X, w, weights = wt)), stats::resid(stats::lm(M2 ~ X, w, weights = wt)))
    stats::cov.wt(e, wt = wt / sum(wt), center = FALSE)$cov
  }
  expected <- stats::cov2cor(oracle(w$w))[1L, 2L]
  expect_equal(rcs_pairs(rcs_lavaan(p, w, sampling.weights = "w"))$sample_correlation, expected, tolerance = 1e-6)
  expect_equal(rcs_pairs(rcs_native(p, w, weights = w$w))$sample_correlation, expected, tolerance = 1e-6)

  moments <- stats::cov(d[c("X", "M1", "M2", "Y")])
  fit <- suppressWarnings(lavaan::sem(p, sample.cov = moments, sample.nobs = nrow(d)))
  plain <- stats::cor(stats::resid(stats::lm(M1 ~ X, d)), stats::resid(stats::lm(M2 ~ X, d)))
  expect_equal(rcs_pairs(fit)$sample_correlation, plain, tolerance = 1e-8)

  d$Yo <- as.integer(cut(d$Y, 3))
  ordered <- "M1 ~ X\nM2 ~ X\nYo ~ X + M1 + M2\n"
  for (cx in c(TRUE, FALSE)) {
    fit <- rcs_lavaan(ordered, d, ordered = "Yo", conditional.x = cx)
    pairs <- rcs_pairs(fit, outcome = "Yo")
    expect_identical(pairs$status, "zero")
    expect_identical(is.na(pairs$sample_correlation), cx)
  }
})

test_that("ordered mediators: the sample correlation is that of the underlying responses, or absent", {
  binary <- transform(d, M1 = as.integer(M1 + 2 * X > 0))
  fit <- function(parameterization, data = binary, ...) {
    got <- rcs_signals(rcs_extract_loud(rcs_lavaan(lab, data, conditional.x = FALSE,
                                                   parameterization = parameterization, ...)))
    list(sample = got$value@residual_cov$pairs$sample_correlation, warning = got$warnings)
  }
  # with "theta" the paths are not in the units of lavaan's moments
  theta <- fit("theta", ordered = "M1")
  expect_identical(theta$sample, NA_real_)
  expect_length(theta$warning, 1L)
  expect_false(grepl("the residuals correlate", theta$warning, fixed = TRUE))
  delta <- fit("delta", ordered = "M1")
  free <- rcs_lavaan(paste0(lab, "M1 ~~ M2"), binary, ordered = "M1", conditional.x = FALSE)
  expect_equal(delta$sample, rcs_pairs(free)$correlation, tolerance = 0.02)
  expect_match(delta$warning, "the residuals correlate", fixed = TRUE)
  # without an ordered variable the option changes nothing
  expect_equal(fit("theta", d)$sample, fit("delta", d)$sample, tolerance = 1e-12)
  expect_false(is.na(fit("theta", d)$sample))
})

test_that("a free covariance estimated at exactly 0, and one on an active bound, stay estimated", {
  s0 <- diag(4) * 2
  dimnames(s0) <- rep(list(c("M1", "M2", "X", "Y")), 2)
  fit <- suppressWarnings(lavaan::sem(paste0(p, "M1 ~~ M2"), sample.cov = s0, sample.nobs = 500))
  pairs <- rcs_pairs(fit)
  expect_identical(pairs$status, "estimated")
  expect_equal(pairs$covariance, 0)
})

test_that("the record has the fields, the numbers and the labels of the contract", {
  fit <- rcs_lavaan(paste0(p, "M1 ~~ M2"), d, estimator = "MLR")
  record <- rcs_record(fit)
  expect_identical(names(record), c("fitted", "engine", "se_label", "same_design", "pairs"))
  expect_identical(names(record$pairs), c("m1", "m2", "stated", "status", "covariance", "correlation",
                                          "sample_correlation", "reason"))
  expect_identical(record$fitted, "joint")
  expect_identical(record$engine, "lavaan")
  expect_identical(record$se_label, "se = \"robust.huber.white\", observed information")
  expect_true(record$same_design)
  psi <- lavaan::lavInspect(fit, "est")$psi
  expect_equal(record$pairs$covariance, psi["M1", "M2"], tolerance = 1e-10)
  expect_equal(record$pairs$correlation, stats::cov2cor(psi[c("M1", "M2"), c("M1", "M2")])[1L, 2L],
               tolerance = 1e-10)
  plain <- stats::cor(stats::resid(stats::lm(M1 ~ X, d)), stats::resid(stats::lm(M2 ~ X, d)))
  expect_equal(record$pairs$sample_correlation, plain, tolerance = 1e-10)

  native <- rcs_record(rcs_native(paste0(p, "M1 ~~ M2"), d))
  expect_identical(native$engine, "sem")
  expect_identical(native$se_label, "se = \"model\", observed information")
  expect_equal(native$pairs$covariance, record$pairs$covariance, tolerance = 1e-5)
  expect_equal(native$pairs$sample_correlation, plain, tolerance = 1e-10)

  expect_false(rcs_record(rcs_lavaan("M1 ~ X + W\nM2 ~ X\nY ~ X + M1 + M2", d))$same_design)
  expect_true(rcs_record(rcs_lavaan("M1 ~ X + W\nM2 ~ W + X\nY ~ X + M1 + M2", d))$same_design)
  zero <- rcs_pairs(rcs_lavaan(p, d))
  expect_identical(c(zero$covariance, zero$correlation), c(0, 0))
})

test_that("a standardized extract keeps the covariance in model units, and the correlation is the standardized value", {
  fit <- rcs_lavaan(paste0(p, "M1 ~~ M2"), d)
  x <- rcs_extract(fit, standardized = TRUE)
  pairs <- x@residual_cov$pairs
  expect_identical(x@residual_cov, rcs_record(fit))
  std <- lavaan::standardizedSolution(fit)
  expect_equal(pairs$correlation, std$est.std[std$lhs == "M1" & std$rhs == "M2" & std$op == "~~"], tolerance = 1e-8)
})

test_that("a latent treatment without a real indicator is still the treatment, never a cause", {
  skip_if_not_installed("lavaan")
  d <- rcs_data()
  model <- paste0("T =~ 0*x1\nT ~~ 1*T\nx1 ~~ x1\nM1 ~ a*T\nM2 ~ b*T\nY ~ c*T + M1 + M2\n",
                  "a == 0.5\nb == 0.5\nc == 0.3\n")
  for (fit in list(rcs_lavaan(model, d), rcs_native(model, d))) {
    got <- rcs_signals(extract_mediation(fit, treatment = "T", mediator = c("M1", "M2"), outcome = "Y"))
    expect_identical(got$value@residual_cov$pairs$status, "zero")
    expect_identical(got$value@residual_cov$pairs$covariance, 0)
    expect_length(got$warnings, 1L)
  }
})


# --- code review of c553bb40 ------------------------------------------------------------------------------------------

test_that("the units of a constraint do not pin a covariance, and a nonlinear constraint on one parameter still does", {
  for (engine in c("lavaan", "sem")) {
    fit <- function(lines) {
      if (engine == "lavaan") rcs_lavaan(paste0(rcs_lab, lines), d) else rcs_native(paste0(rcs_lab, lines), d)
    }
    expect_identical(rcs_pairs(fit("M1 ~~ r*M2\n100000*r == a"))$status, "estimated", info = engine)
    pairs <- rcs_pairs(fit("M1 ~~ r*M2\n100000*r == a + 30000"))
    expect_identical(pairs$status, "estimated", info = engine)
    expect_equal(pairs$covariance, 0.300005, tolerance = 1e-5, info = engine)
    # lavaan stops short of r = 0 here
    expect_identical(rcs_pairs(fit("M1 ~~ r*M2\nr^2 == 0"))$status, "zero", info = engine)
  }
})

# what .sem_held() makes of constraints; `index` is the order of the free parameters
find_held <- function(text, index = c(r = 1L, a = 2L, c = 3L), ...) {
  side <- strsplit(sub(":=", "==", text, fixed = TRUE), "==", fixed = TRUE)
  constraints <- data.frame(lhs = vapply(side, `[`, "", 1L), op = ifelse(grepl(":=", text, fixed = TRUE), ":=", "=="),
                            rhs = vapply(side, `[`, "", 2L))
  constraints$lhs <- trimws(constraints$lhs)
  medfit:::.sem_held(max(index), constraints, index, ...)
}
# the parameters that are held, by name
held <- function(text, ...) c("r", "a", "c")[find_held(text, ...)$held]

test_that("linear constraints hold a parameter by their rank, in any units", {
  expect_identical(held("r == 0.3"), "r")
  expect_identical(held(c("r == 0.3", "2*r == 0.6")), "r")
  expect_identical(held("10000000000*r == a"), character())
  expect_identical(held(c("r + a == 0.8", "0.000001*a == 0.0000005")), c("r", "a"))
  expect_identical(held(c("r + a == 0.8", "2*r + 2*a == 1.6")), character())
  expect_identical(held(c("q := 2*r", "s := q + a", "s == 1", "q == 1")), c("r", "a"))
  expect_identical(held("r == a", bounds = data.frame(free = 2L, value = 1)), c("r", "a"))
  expect_identical(held("r == a + z", given = list(z = 2), bounds = data.frame(free = 2L, value = 1)), c("r", "a"))
  # r == k*a and a == c hold nothing, however small k is
  for (k in c("0.1", "0.00001", "0.00000001", "0.00000000000001")) {
    expect_identical(held(c(sprintf("r == %s*a", k), "a == c")), character(), info = k)
  }
  # here the small part of r is no matter of units: r moves 1e-5 as far as a and c
  expect_identical(held(c("r == a - 0.99999*c", "a == c")), character())
  expect_identical(held(character()), character())
})

test_that("a nonlinear constraint holds a parameter only when it is the one free parameter in it", {
  for (text in c("r^2 == 0.09", "r*r == 0", "exp(r) == 1", "r^2 == z", "r^2 + 0.1 == z")) {
    expect_identical(held(text, given = list(z = 0.5)), "r", info = text)
  }
  expect_identical(held(c("r^2 == 0.09", "a == r")), c("r", "a"))
  # with a known, r is known too, but a*r has two free parameters
  expect_identical(held(c("a*r == 0.15", "a == 0.5")), "a")
  for (text in c("a*r == 0", "r == a*c", "r/a == 0.5", "r == exp(-a)")) {
    expect_identical(held(text), character(), info = text)
  }
  # without a free parameter in it, abs(), min() or max() is a number
  values <- function(text, ...) find_held(text, ...)$value[1L]
  expect_identical(values("r == abs(-0.25)"), 0.25)
  expect_identical(values("r == max(0, -0.1)"), 0)
  expect_identical(values("r == abs(0.3 - 0.1 - 0.2)"), 0)
  expect_identical(values("2*r == min(0.5, abs(min(-1, 3)))"), 0.25)
  expect_identical(values("r == abs(z)", given = list(z = -2)), 2)
  expect_identical(values(c("q := abs(-0.3)", "r == q")), 0.3)
  expect_identical(held("r^2 == abs(-0.09)"), "r")
  # no derivative, or not readable: nothing is held, and no error. abs(r) == r is no value of r
  for (text in c("abs(r) == r", "abs(r) == abs(-0.2)", "max(r, 0) == r", "r == unknown", "2 r == 1", "0*r == 0")) {
    expect_identical(held(text), character(), info = text)
  }
})

test_that("a number written in the model is never solver dust", {
  big <- transform(d, M1 = 1000 * M1, M2 = 1000 * M2)
  for (engine in c("lavaan", "sem")) {
    fit <- function(model, data = d) if (engine == "lavaan") rcs_lavaan(model, data) else rcs_native(model, data)
    tiny <- rcs_signals(rcs_extract_loud(fit(paste0("U =~ 1*M1 + 1*M2\nU ~~ 0.000001*U\n", p))))
    expect_length(tiny$warnings, 0L)
    expect_identical(tiny$value@residual_cov$pairs$status, "fixed", info = engine)
    expect_identical(tiny$value@residual_cov$pairs$covariance, 1e-6, info = engine)
    # rounding is judged against the numbers in the sum, not against 1
    pairs <- rcs_pairs(fit(paste0("U =~ 1*M1 + 1*M2\nU ~~ 0.0000000000001*U\n", p)))
    expect_identical(pairs$status, "fixed", info = engine)
    expect_identical(pairs$covariance, 1e-13, info = engine)
    pairs <- rcs_pairs(fit(paste0("U =~ 1*M1 + 1*M2\nU ~~ 5*U\n", p), big))
    expect_identical(pairs$status, "fixed", info = engine)
    expect_identical(pairs$covariance, 5, info = engine)
  }
})

test_that("a row and a latent cause: the status is that of their sum", {
  cases <- list(
    both_fixed = list("U =~ 1*M1 + 1*M2\nU ~~ 0.3*U\nM1 ~~ 0*M2\n", "fixed", 0.3),
    cancel = list("U =~ 1*M1 + 1*M2\nU ~~ 0.4*U\nM1 ~~ -0.4*M2\n", "zero", 0),
    free = list("U =~ 1*M1 + 1*M2\nM1 ~~ 0*M2\n", "estimated", NA)
  )
  for (engine in c("lavaan", "sem")) {
    for (name in names(cases)) {
      model <- paste0(cases[[name]][[1L]], p)
      got <- rcs_signals(rcs_extract_loud(if (engine == "lavaan") rcs_lavaan(model, d) else rcs_native(model, d)))
      pairs <- got$value@residual_cov$pairs
      expect_identical(pairs$status, cases[[name]][[2L]], info = paste(engine, name))
      expect_true(pairs$stated, info = paste(engine, name))
      expect_length(got$warnings, 0L)
      if (!is.na(cases[[name]][[3L]])) expect_equal(pairs$covariance, cases[[name]][[3L]], tolerance = 1e-8)
    }
  }
})

test_that("a cause that has predictors brings none of them into the residual", {
  models <- list(
    on_covariate = list("U =~ 1*M1 + 1*M2\nU ~ W\n", c("X", "W")),
    on_treatment = list("U =~ 1*M1 + 1*M2 + 1*M3\nU ~ X\n", "X"),
    on_latent = list("L =~ l1 + l2 + l3\nU =~ 1*M1 + 1*M2\nU ~ L\n", c("X", "L"))
  )
  m <- c("M1", "M2")
  for (name in names(models)) {
    fit <- rcs_lavaan(paste0(models[[name]][[1L]], p), d)
    implied <- unclass(lavaan::lavInspect(fit, "cov.all"))
    z <- models[[name]][[2L]]
    given <- implied[m, m] - implied[m, z, drop = FALSE] %*% solve(implied[z, z], implied[z, m, drop = FALSE])
    pairs <- rcs_pairs(fit)
    expect_equal(pairs$covariance, given[1L, 2L], tolerance = 1e-8, info = name)
    expect_equal(pairs$correlation, stats::cov2cor(given)[1L, 2L], tolerance = 1e-8, info = name)
  }
  # a covariate in large units, through a cause without a disturbance: still the zero of the model, and a warning
  wide <- transform(d, C = 1e5 * W)
  got <- rcs_signals(rcs_extract_loud(rcs_lavaan(paste0("U =~ 1*M1 + 1*M2\nU ~~ 0*U\nU ~ C\n", p), wide)))
  expect_identical(got$value@residual_cov$pairs$status, "zero")
  expect_length(got$warnings, 1L)
})

test_that("one indicator measures a latent variable only when its own variance is not free", {
  for (engine in c("lavaan", "sem")) {
    fit <- function(model) if (engine == "lavaan") rcs_lavaan(model, d) else rcs_native(model, d)
    tilde <- "M1 ~ X + L\nM2 ~ X + L\nY ~ X + M1 + M2"
    # free variance: the model reproduces the covariance of the mediators given X, so nothing is fixed at 0
    free <- rcs_signals(rcs_extract_loud(fit(paste0("L =~ 1*l1\nl1 ~~ l1\n", tilde))))
    expect_length(free$warnings, 0L)
    expect_identical(free$value@residual_cov$pairs$status, "estimated", info = engine)
    sample <- stats::cov(stats::resid(stats::lm(M1 ~ X, d)), stats::resid(stats::lm(M2 ~ X, d)))
    sample <- sample * (nrow(d) - 1) / nrow(d)
    expect_equal(free$value@residual_cov$pairs$covariance, sample, tolerance = 1e-4, info = engine)
    # a known variance, in either spelling: a covariate
    for (model in c(paste0("L =~ 1*l1\nl1 ~~ 0.3*l1\n", tilde),
                    paste0("L =~ 1*l1 + M1 + M2\nl1 ~~ 0.3*l1\n", p))) {
      expect_identical(rcs_pairs(fit(model))$status, "zero", info = engine)
    }
  }
})

test_that("a path fixed at 0 is no predictor", {
  for (model in c("M1 ~ X + 0*W\nM2 ~ X\nY ~ X + M1 + M2",
                  "L =~ l1 + l2 + l3\nM1 ~ X + 0*L\nM2 ~ X\nY ~ X + M1 + M2")) {
    record <- rcs_record(rcs_lavaan(model, d))
    expect_true(record$same_design)
    expect_equal(record$pairs$sample_correlation, rcs_record(rcs_lavaan(p, d))$pairs$sample_correlation,
                 tolerance = 1e-8)
  }
})

test_that("only what enters the covariance of a pair makes its number a solved one", {
  # a residual variance, or the covariance of another pair, that a constraint holds: the 1e-6 is still a written number
  written <- "U =~ 1*M1 + 1*M2\nU ~~ 0.000001*U\n"
  for (engine in c("lavaan", "sem")) {
    fit <- function(model) if (engine == "lavaan") rcs_lavaan(model, d) else rcs_native(model, d)
    got <- rcs_signals(rcs_extract_loud(fit(paste0(written, p, "M1 ~~ v*M1\nv == 1.5"))))
    expect_length(got$warnings, 0L)
    expect_identical(got$value@residual_cov$pairs$covariance, 1e-6, info = engine)
    three <- fit(paste0(written, "M1 ~ X\nM2 ~ X\nM3 ~ X\nY ~ X + M1 + M2 + M3\nM1 ~~ r*M3\nr == 0.2\nM2 ~~ M3"))
    pairs <- rcs_pairs(three, mediators = c("M1", "M2", "M3"))
    expect_identical(pairs$status, c("fixed", "fixed", "estimated"), info = engine)
    expect_identical(pairs$covariance[1L], 1e-6, info = engine)
  }
})



# --- QA of e2acd4eb ---------------------------------------------------------------------------------------------------

# status, warnings and covariance of (M1, M2) in both programs
expect_read <- function(model, data, status, warnings = 0L, engines = c("lavaan", "sem"), info = NULL) {
  for (engine in engines) {
    # lavaan says in a message that it rescales badly scaled variables
    fit <- suppressMessages(if (engine == "lavaan") rcs_lavaan(model, data) else rcs_native(model, data))
    got <- rcs_signals(rcs_extract_loud(fit))
    label <- paste(engine, info)
    expect_identical(got$value@residual_cov$pairs$status, status, info = label)
    expect_length(got$warnings, warnings)
  }
}

test_that("a large or small number beside a free part does not hide that part", {
  big <- transform(d, M1 = 1e5 * M1, M2 = 1e5 * M2)
  cause <- "U =~ 1*M1 + 1*M2\nU ~~ 1000000000*U\n"
  free <- "%s =~ 1*M1 + 1*M2\nU ~~ 0*%s\n"
  expect_read(paste0(cause, p, "M1 ~~ M2"), big, "estimated", info = "free row")
  expect_read(paste0(cause, sprintf(free, "V", "V"), p), big, "estimated", info = "free cause")
  expect_read(paste0("V =~ 1*M1 + 1*M2\n", p, "M1 ~~ 500000000*M2"), big, "estimated", info = "written row")
  # two written causes that cancel, and a free one
  expect_read(paste0(cause, "V =~ 1*M1 + -1*M2\nV ~~ 1000000000*V\nU ~~ 0*V\n", sprintf(free, "V2", "V2"),
                     "V ~~ 0*V2\n", p), big, "estimated", info = "cancel and free")
  # the model is taken, and nothing else is offered
  fit <- suppressMessages(rcs_lavaan(paste0(cause, p, "M1 ~~ M2"), big))
  expect_no_error(rcs_extract(fit, residual_cov = stats::as.formula("M1 ~~ M2")))
  # a small number that ties two free variances, v == w + 2.7e-8. lavaan seldom converges in such units, so the reader
  # is given the table
  tie <- data.frame(
    lhs = c("U", "U", "V", "V", "U", "V", "M1", "M2"), op = rep(c("=~", "~~"), each = 4L),
    rhs = c("M1", "M2", "M1", "M2", "U", "V", "M1", "M2"),
    est = c(1, 1, 1, -1, 7.2e-8, 4.5e-8, 9e-8, 9e-8), free = c(0L, 0L, 0L, 0L, 1:4), user = 1L, level = 1L,
    held = rep(c(TRUE, FALSE), each = 4L), solved = FALSE
  )
  pairs <- medfit:::.sem_residual_pairs(transform(tie, fit = est), c("M1", "M2"), "X", "Y")
  expect_identical(pairs$status, "estimated")
  expect_equal(pairs$covariance, 2.7e-8, tolerance = 1e-8)
})

test_that("written numbers that almost cancel are fixed, and that do cancel are zero, in any units", {
  big <- transform(d, M1 = 1e5 * M1, M2 = 1e5 * M2)
  model <- "U =~ 1*M1 + 1*M2\nU ~~ 1000000000*U\nM1 ~~ -%s*M2\n"
  expect_read(paste0(sprintf(model, "999999999"), p), big, "fixed")
  expect_read(paste0(sprintf(model, "1000000000"), p), big, "zero")
  # 0.3 - 0.1 - 0.2 is not exactly 0 in a computer
  sum <- paste0("U =~ 1*M1 + 1*M2\nU ~~ 0.3*U\nV =~ 1*M1 + -1*M2\nV ~~ 0.1*V\nS =~ 1*M1 + -1*M2\nS ~~ 0.2*S\n",
                "U ~~ 0*V + 0*S\nV ~~ 0*S\n")
  expect_read(paste0(sum, p), d, "zero", warnings = 1L)
})

test_that("a link to other parameters in any units leaves the covariance estimated", {
  lab2 <- "M1 ~ a*X\nM2 ~ c*X\nY ~ X + M1 + M2\nM1 ~~ r*M2\n"
  for (k in c(1, 1e-3, 1e-4, 1e-5)) {
    units <- transform(d, X = k * X)
    expect_read(paste0(lab2, sprintf("r == %.12f*a*c", k^2)), units, "estimated", info = k)
  }
  # linear links: r is a small multiple of a and c, which move together
  expect_read(paste0(lab2, "r == 0.00001*a\na == c"), d, "estimated")
  expect_read(paste0(lab2, "r == 0.00001*a\na == c"), transform(d, X = 1e-5 * X), "estimated")
  expect_read(paste0(lab2, "r == 0.00000001*a\na == c"), transform(d, X = 1e-4 * X, M1 = 1e-4 * M1, M2 = 1e-4 * M2),
              "estimated")
})

test_that("an indicator whose variance a constraint holds measures, as one with a written variance does", {
  tilde <- "M1 ~ X + L\nM2 ~ X + L\nY ~ X + M1 + M2"
  for (lines in c("l1 ~~ 0.3*l1\n", "l1 ~~ v*l1\nv == 0.3\n")) {
    expect_read(paste0("L =~ 1*l1\n", lines, tilde), d, "zero", warnings = 1L, info = lines)
  }
})

test_that("a loading that constraints hold at 0 is no indicator, nor one that only a solver has a number for", {
  model <- paste0("U =~ 1*M1 + 1*M2 + %s*l1 + %s*l2\n", p)
  expect_read(sprintf(model, "0", "0"), d, "estimated")
  expect_read(paste0(sprintf(model, "k1", "k2"), "k1 == 0\nk2 == 0"), d, "estimated")
  expect_read(paste0(sprintf(model, "k", "k"), "k == 0"), d, "estimated")
  # a solver can leave them at rounding size: about 1e-190 in the sem engine, 1e-5 in both programs
  expect_read(paste0(sprintf(model, "k1", "k2"), "k1 == k2\nk2 == 0"), rcs_data(seed = 1), "estimated")
  expect_read(paste0(sprintf(model, "k1", "k2"), "k1^2 == 0\nk2^2 == 0"), d, "estimated")
  # the same without a solver; loadings that the model states as numbers other than 0 do measure
  read <- function(loading, solved) {
    table <- data.frame(
      lhs = c("U", "U", "U", "U", "U", "M1", "M2"), op = rep(c("=~", "~~"), c(4L, 3L)),
      rhs = c("M1", "M2", "l1", "l2", "U", "M1", "M2"), est = c(1, 1, loading, -loading, 0.5, 1, 1),
      free = c(0L, 0L, 1:5), user = 1L, level = 1L, held = rep(c(TRUE, FALSE), c(4L, 3L)),
      solved = c(FALSE, FALSE, solved, solved, FALSE, FALSE, FALSE)
    )
    medfit:::.sem_residual_pairs(transform(table, fit = est), c("M1", "M2"), "X", "Y")
  }
  for (pairs in list(read(2e-190, TRUE), read(0.7, TRUE), read(0, FALSE))) {
    expect_identical(pairs$status, "estimated")
    expect_equal(pairs$covariance, 0.5)
  }
  expect_identical(read(0.7, FALSE)$status, "zero")
})

test_that("the free parameter is found wherever it stands between the causes and the mediators", {
  two <- "U =~ 1*M1\nV =~ 1*M2\nU ~~ 0.5*U\nV ~~ 0.5*V\n"
  for (lines in c("U =~ 1*M2 + l*M1\nU ~~ 0.5*U\n", "U =~ 1*M1 + l*M2\nU ~~ 0.5*U\n", "U =~ 1*M1 + 1*M2\nU ~~ v*U\n",
                  paste0(two, "U ~~ v*V\n"), paste0(two, "V ~~ v*U\n"))) {
    expect_read(paste0(lines, p), d, "estimated", info = lines)
  }
  # a free cause of M1 and M3 that is held off M2
  for (lines in c("U =~ 1*M1 + 0*M2 + 1*M3\n", "U =~ 1*M1 + l*M2 + 1*M3\nl == 0\n")) {
    expect_read(paste0(lines, p), d, "zero", warnings = 1L, engines = "lavaan", info = lines)
  }
  # the label of a number is that number
  expect_read("M1 ~ X + z*W + 0.5*W\nM2 ~ X\nY ~ X + M1 + M2\nM1 ~~ r*M2\nr == 0.6*z", d, "fixed",
              engines = "lavaan")
  # causes in very different units
  units <- data.frame(
    lhs = c("V", "V", "U", "U", "M1", "M2"), op = c("~", "=~", "=~", "~~", "~~", "~~"),
    rhs = c("U", "M1", "M2", "U", "M1", "M2"), est = c(1e9, 1e-9, 1, 0.5, 1, 1), free = c(0L, 0L, 0L, 1:3),
    user = 1L, level = 1L, held = rep(c(TRUE, FALSE), each = 3L), solved = FALSE
  )
  pairs <- medfit:::.sem_residual_pairs(transform(units, fit = est), c("M1", "M2"), "X", "Y")
  expect_equal(pairs$covariance, 0.5, tolerance = 1e-12)
})

# The documented limit: a sum of free parameters is "estimated" also where they cancel or are tied so that it is
# constant. To see that, the values of the parameters would have to decide, and with them the units. It is the harmless
# side: no warning, no number that the model does not fix.
test_that("free parameters that cancel or are tied read as estimated, without a warning", {
  cause <- "U =~ 1*M1 + 1*M2\nU ~~ v*U\n"
  both <- list(
    sum = paste0(cause, "M1 ~~ r*M2\nr == 0.5-v\nM1 ~~ 1*M1\n", p),
    sum0 = paste0(cause, "M1 ~~ r*M2\nM1 ~~ 1*M1\n", rcs_lab, "b > 0\nr == -v")
  )
  for (name in names(both)) expect_read(both[[name]], d, "estimated", info = name)
  one <- list(
    same_label = paste0(cause, "V =~ 1*M1 + -1*M2\nV ~~ v*V\nU ~~ 0*V\n", p),
    product = paste0("U =~ 1*M1 + l*M2\nU ~~ v*U\nM1 ~~ 1*M1\nl*v == 0.4\n", p)
  )
  for (name in names(one)) expect_read(one[[name]], d, "estimated", engines = "lavaan", info = name)
  # a product set to 0: which factor is 0 changes with the data, so no zero and no warning
  expect_read(paste0("U =~ 1*M1 + l*M2\nU ~~ 0.3*U\n", rcs_lab, "a*l == 0"), d, "estimated")
  # the two examples of the help page: the zero is refused, and accepted once the model has it as a line
  for (lines in c("r/sqrt(v1*v2) == 0", "a*r == 0")) {
    model <- paste0(rcs_lab, "M1 ~~ v1*M1\nM2 ~~ v2*M2\nM1 ~~ r*M2\n", lines)
    expect_read(model, d, "estimated", info = lines)
    for (fit in list(rcs_lavaan(model, d), rcs_native(model, d))) {
      expect_error(rcs_extract(fit, residual_cov = stats::as.formula("M1 ~~ 0*M2")), "is estimated",
                   class = "medfit_error_residual_cov_invalid", info = lines)
    }
  }
  # the record has the constant all the same
  expect_equal(rcs_pairs(rcs_lavaan(both$sum, d))$covariance, 0.5, tolerance = 1e-8)
})

test_that("bootstrap standard errors are not said to come from an information matrix", {
  expect_identical(rcs_record(rcs_lavaan(p, d, se = "bootstrap", bootstrap = 10L))$se_label, "se = \"bootstrap\"")
})


# --- QA and code review of bc711ace -----------------------------------------------------------------------------------

# A number that linear constraints or equal bounds state is read from them, not from where a solver stopped: the model
# reads like the one with the number written in it. Compared in both programs; nothing else may differ either, except
# that a model without a ~~ line is not `stated`.
expect_as_written <- function(model, written, data = d, engines = c("lavaan", "sem"), ...) {
  for (engine in engines) {
    fit <- function(text) {
      suppressMessages(if (engine == "lavaan") rcs_lavaan(text, data, ...) else rcs_native(text, data, ...))
    }
    got <- rcs_signals(rcs_extract_loud(fit(model)))
    twin <- rcs_signals(rcs_extract_loud(fit(written)))
    one <- got$value@residual_cov
    two <- twin$value@residual_cov
    expect_identical(one$pairs[c("status", "stated", "reason")], two$pairs[c("status", "stated", "reason")],
                     info = paste(engine, model))
    expect_identical(one$same_design, two$same_design, info = paste(engine, model))
    expect_equal(one$pairs, two$pairs, tolerance = 1e-4, info = paste(engine, model))
    expect_identical(got$warnings, twin$warnings, info = paste(engine, model))
  }
  invisible(two)
}

test_that("loadings held at a number measure as loadings written as that number", {
  tail <- "L ~~ 1*L\nM1 ~ X + 0.5*L\nM2 ~ X + 0.5*L\nY ~ X + M1 + M2"
  written <- paste0("L =~ 1*l1 + 0.8*l2 + 0.8*l3\n", tail)
  held <- "L =~ 1*l1 + b*l2 + b*l3\nb == 0.8\n"
  for (model in c(held, "L =~ 1*l1 + b*l2 + k*l3\nb == k\n5*k == 4\n",
                  "L =~ 1*l1 + b*l2 + k*l3\nq := b + k\nq == 1.6\nb == 0.8\n")) {
    record <- expect_as_written(paste0(model, tail), written)
    expect_identical(record$pairs$status, "zero")
  }
  one <- "M1 ~ X + L\nM2 ~ X + L\nY ~ X + M1 + M2"
  expect_as_written(paste0("L =~ 1*l1 + b*l2 + b*l3\nb == 1\n", one), paste0("L =~ 1*l1 + 1*l2 + 1*l3\n", one))
  expect_as_written(paste0("L =~ 1*l1 + b*l2\nb == 0.8\n", tail), paste0("L =~ 1*l1 + 0.8*l2\n", tail))
  # so the zero can be stated
  for (fit in list(rcs_lavaan(paste0(held, tail), d), rcs_native(paste0(held, tail), d))) {
    expect_no_error(rcs_extract(fit, residual_cov = stats::as.formula("M1 ~~ 0*M2")))
  }
})

big <- transform(d, M1 = 1000 * M1, M2 = 1000 * M2)
cause <- "U =~ 1*M1 + 1*M2\nU ~~ v*U\n"

# the pair (M1, M2), read without a warning
read_silent <- function(model, engine, data = big, ...) {
  fit <- suppressMessages(if (engine == "lavaan") rcs_lavaan(model, data, ...) else rcs_native(model, data, ...))
  got <- rcs_signals(rcs_extract_loud(fit))
  expect_length(got$warnings, 0L)
  got$value@residual_cov$pairs
}

test_that("abs(), min() and max() of numbers read as the number", {
  tail <- "L ~~ 1*L\nM1 ~ X + 0.5*L\nM2 ~ X + 0.5*L\nY ~ X + M1 + M2"
  for (zero in c("abs(0)", "max(0, -0.1)")) {
    record <- expect_as_written(paste0("L =~ 1*l1 + b*l2\nb == ", zero, "\n", tail), paste0("L =~ 1*l1 + 0*l2\n", tail))
    expect_identical(record$pairs$status, "fixed")
  }
  for (number in c("abs(-0.25)", "max(0.25, 0.1)")) {
    for (fit in list(rcs_lavaan(r(paste("r ==", number)), d), rcs_native(r(paste("r ==", number)), d))) {
      pairs <- rcs_pairs(fit, residual_cov = stats::as.formula("M1 ~~ 0.25*M2"))
      expect_identical(pairs[c("status", "covariance")], data.frame(status = "fixed", covariance = 0.25))
      expect_error(rcs_extract(fit, residual_cov = stats::as.formula("M1 ~~ M2")),
                   class = "medfit_error_residual_cov_invalid")
    }
  }
})

test_that("a covariance that linear constraints or equal bounds hold is that number, in any units", {
  for (engine in c("lavaan", "sem")) {
    for (model in c(paste0(cause, p, "v == 5"), paste0(cause, p, "q := 2*v\nq == 10"),
                    paste0(cause, "M3 ~~ w*M3\n", p, "M3 ~ X\nv + w == 6\nw - v == -4"), r("r == 5"),
                    r("r > 5\nr < 5"))) {
      pairs <- read_silent(model, engine)
      expect_identical(pairs$status, "fixed", info = paste(engine, model))
      expect_equal(pairs$covariance, 5, tolerance = 1e-14, info = paste(engine, model))
    }
    # 5 is what the check wants, and not 5.1: no allowance for a solver
    fit <- suppressMessages(if (engine == "lavaan") rcs_lavaan(r("r == 5"), big) else rcs_native(r("r == 5"), big))
    expect_no_error(rcs_extract(fit, residual_cov = stats::as.formula("M1 ~~ 5*M2")))
    expect_error(rcs_extract(fit, residual_cov = stats::as.formula("M1 ~~ 5.1*M2")), "fixed at 5",
                 class = "medfit_error_residual_cov_invalid")
    for (lines in c("r == 0", "r == 0.3 - 0.1 - 0.2", "r + 0.1 + 0.2 == 0.3")) {
      pairs <- read_silent(r(lines), engine, d)
      expect_identical(pairs$status, "zero", info = paste(engine, lines))
      expect_identical(pairs$covariance, 0, info = paste(engine, lines))
    }
  }
})

test_that("lavaan's plabels, ceq.simple and bounds hold the same number, and a violated constraint counts as stated", {
  # lavaan ties two rows with one label by plabels, or with ceq.simple by one free parameter
  tied <- paste0(cause, "V =~ 1*M1 + 1*M2\nV ~~ v*V\nU ~~ 0*V\n", p, "v == 5")
  for (simple in c(FALSE, TRUE)) {
    pairs <- read_silent(tied, "lavaan", ceq.simple = simple)
    expect_identical(pairs$status, "fixed", info = paste("simple", simple))
    expect_equal(pairs$covariance, 10, tolerance = 1e-14, info = paste("simple", simple))
  }
  bounds <- "U =~ 1*M1 + 1*M2\nU ~~ lower(5)*U + upper(5)*U\n"
  expect_equal(read_silent(paste0(bounds, p), "lavaan")$covariance, 5, tolerance = 1e-14)
  # lavaan leaves its own r == 0 violated here
  small <- transform(d, M1 = 1e-3 * M1, M2 = 1e-3 * M2)
  pairs <- read_silent(r("b > -1\nr == 0", lab), "lavaan", small)
  expect_identical(pairs$status, "zero")
  expect_identical(pairs$covariance, 0)
})

test_that("a nonlinear constraint on one pair gives no allowance to another", {
  three <- "M1 ~ X\nM2 ~ X\nM3 ~ X\nY ~ X + M1 + M2 + M3\nM1 ~~ r*M2\nM1 ~~ t*M3\nr == 5\nt^2 == 25"
  for (fit in list(rcs_lavaan(three, big), rcs_native(three, big))) {
    pairs <- rcs_pairs(fit, mediators = c("M1", "M2", "M3"))
    expect_identical(pairs$status[1L], "fixed")
    expect_equal(pairs$covariance[1L], 5, tolerance = 1e-14)
  }
})

test_that("the record says where the fit does not meet a constraint on the covariance", {
  unmet <- "the fit does not meet a constraint on this covariance or its variances"
  latent <- "latent variables add to this covariance"
  small <- transform(d, M1 = 1e-3 * M1, M2 = 1e-3 * M2)
  cases <- list(
    list("M1 ~~ r*M2\nr == 0\nb > -1", small, "zero", 0, unmet),
    list("M1 ~~ lower(0.2)*M2 + upper(0.2)*M2", small, "fixed", 0.2, unmet),
    list("M1 ~~ lower(5)*M2 + upper(5)*M2", big, "fixed", 5, unmet),
    list("U =~ 1*M1 + 1*M2\nU ~~ lower(0)*U + upper(0)*U", big, "zero", 0, unmet),
    list("U =~ 1*M1 + 1*M2\nU ~~ lower(5)*U + upper(5)*U", big, "fixed", 5, paste0(latent, "; ", unmet))
  )
  for (case in cases) {
    fit <- rcs_lavaan(paste0(lab, case[[1L]]), case[[2L]])
    # the fit has another covariance: lavaan ignores the constraint
    pt <- lavaan::parTable(fit)
    row <- pt$lhs %in% c("M1", "U") & pt$op == "~~" & pt$rhs %in% c("M2", "U")
    sds <- sqrt(prod(pt$est[pt$op == "~~" & pt$lhs == pt$rhs & pt$lhs %in% c("M1", "M2")]))
    expect_gt(abs(pt$est[row] - case[[4L]]) / sds, 0.1)
    pairs <- rcs_pairs(fit)
    expect_identical(pairs$status, case[[3L]], info = case[[1L]])
    expect_identical(pairs$covariance, case[[4L]], info = case[[1L]])
    expect_identical(pairs$correlation, NA_real_, info = case[[1L]])
    expect_identical(pairs$reason, case[[5L]], info = case[[1L]])
  }
  # a variance: the recorded correlation would be 463 in large units, and 0.0005 in small ones
  for (data in list(big, small)) {
    pairs <- rcs_pairs(rcs_lavaan(paste0(lab, "M1 ~~ M2\nM1 ~~ lower(1)*M1 + upper(1)*M1"), data))
    expect_identical(pairs$status, "estimated")
    expect_identical(pairs$correlation, NA_real_)
    expect_identical(pairs$reason, unmet)
  }
  # the distance is judged by the residual SDs of the fit, not by the stated variances
  both <- "M1 ~~ lower(1)*M1 + upper(1)*M1\nM2 ~~ lower(1)*M2 + upper(1)*M2\nM1 ~~ lower(0)*M2 + upper(0)*M2"
  expect_identical(rcs_pairs(rcs_lavaan(paste0(lab, both), small))$reason, unmet)
  table <- data.frame(lhs = c("M1", "M2", "M1"), op = "~~", rhs = c("M1", "M2", "M2"), est = c(1, 1, 0.2), free = 1:3,
                      user = 1L, level = 1L, held = TRUE, solved = FALSE)
  gap <- function(...) {
    medfit:::.sem_residual_pairs(transform(table, fit = est + c(...)), c("M1", "M2"), "X", "Y")$reason
  }
  expect_identical(gap(0, 0, 0.01), unmet)
  expect_identical(gap(0.01, 0, 0), unmet)
  expect_identical(gap(0, 0.01, 0), unmet)
  expect_identical(gap(1e-4, 1e-4, 1e-4), NA_character_)
  # a variance held at 0 that a solver left at rounding size is met
  table$est <- c(0, 1, 0)
  expect_identical(gap(2e-7, 0, 0), NA_character_)
  # three mediators: only the pair it is about. The sem engine and ordinary units meet their constraints, or stop
  # within a solver's distance
  three <- "M1 ~ X\nM2 ~ X\nM3 ~ X\nY ~ X + M1 + M2 + M3\nM1 ~~ lower(0.2)*M2 + upper(0.2)*M2\nM1 + M2 ~~ M3"
  pairs <- rcs_pairs(rcs_lavaan(three, small), mediators = c("M1", "M2", "M3"))
  expect_identical(pairs$reason, c(unmet, NA, NA))
  expect_identical(is.na(pairs$correlation), c(TRUE, FALSE, FALSE))
  for (fit in list(rcs_lavaan(r("r == 0.2\nb > -1", lab), d), rcs_native(r("r == 0.2\nb > -1", lab), d),
                   rcs_native(r("r == 0\nb > -1", lab), small), rcs_native(r("r > 5\nr < 5"), big))) {
    pairs <- rcs_pairs(fit)
    expect_identical(pairs$reason, NA_character_)
    expect_false(is.na(pairs$correlation))
  }
})

test_that("constraints with almost equal coefficients leave the covariance estimated", {
  for (lines in c("M1 ~~ r*M2\nr == a-b", "M1 ~~ r*M2\nr == 0.3+a-b", "U =~ 1*M1 + 1*M2\nU ~~ v*U\nv == a-b")) {
    model <- paste0(lab, lines, "\na == 1.00000001*b")
    expect_read(model, d, "estimated", info = lines)
    for (fit in list(rcs_lavaan(model, d), rcs_native(model, d))) {
      expect_no_error(rcs_extract(fit, residual_cov = stats::as.formula("M1 ~~ M2")))
    }
  }
  expect_identical(held(c("r == a - c", "a == 1.00000001*c")), character())
  expect_identical(held(c("r == a - c", "a == 1.0000000001*c")), character())
  # the documented limit: coefficients that agree to about 1e-12 are equal
  expect_identical(held(c("r == a - c", "a == 1.0000000000001*c")), "r")
})

test_that("a path that constraints hold at 0 is no predictor", {
  plain <- "M1 ~ X + %s*W\nM2 ~ X + %s*Z\nY ~ X + M1 + M2\n"
  for (lines in c("c1 == c2\nc2 == 0", "c1 == 0\nc2 == 0", "c1 + c2 == 0\nc1 - c2 == 0")) {
    record <- expect_as_written(paste0(sprintf(plain, "c1", "c2"), lines), sprintf(plain, "0", "0"))
    expect_true(record$same_design)
    expect_false(is.na(record$pairs$sample_correlation))
  }
  latent <- "L =~ l1 + l2 + l3\nM1 ~ X + %s*L\nM2 ~ X + %s*L\nY ~ X + M1 + M2\n"
  record <- expect_as_written(paste0(sprintf(latent, "c1", "c2"), "c1 == c2\nc2 == 0"), sprintf(latent, "0", "0"))
  expect_true(record$same_design)
  expect_false(is.na(record$pairs$sample_correlation))
})

test_that(".sem_held() returns the numbers that linear constraints state, and none that it cannot know", {
  values <- function(...) find_held(...)$value
  expect_identical(values("r == 0.3"), c(0.3, NA, NA))
  expect_equal(values(c("r + a == 0.8", "0.000001*a == 0.0000005")), c(0.3, 0.5, NA), tolerance = 1e-14)
  expect_equal(values(c("q := 2*r", "s := q + a", "s == 1", "q == 1")), c(0.5, 0, NA), tolerance = 1e-14)
  expect_identical(values("r == a + z", given = list(z = 2), bounds = data.frame(free = 2L, value = 1)), c(3, 1, NA))
  # a 0 stays 0 beside a large number
  expect_identical(values(c("a == 1000000", "r == c", "c == 0")), c(0, 1e6, 0))
  # terms that cancel but for rounding
  expect_identical(values(c("r == 0.3 - 0.1 - 0.2", "a + 0.1 + 0.2 == 0.3", "c == 3*(0.1 + 0.2 - 0.3)/0.7")),
                   c(0, 0, 0))
  expect_identical(values(c("r == 0", "r == 0.1 + 0.2 - 0.3")), c(0, NA, NA))
  expect_identical(values("r == a - 0.3*a - 0.7*a"), c(0, NA, NA))
  # the third constraint is the second twice less a million times the first: it holds nothing. What is left of it after
  # two steps is judged against the terms it came from, a million, and not against those of the last step
  expect_identical(values(c("r + 0.999997*a == c", "0.999997*r - a == c",
                            "-999998.000006*r - 999999*a + 999998*c == 0")), c(NA_real_, NA_real_, NA_real_))
  # two labels of one parameter, and one label of two, as in lavaan's table
  expect_identical(values(c("r + s == 1", "a == 2"), index = c(r = 1L, s = 1L, a = 2L)), c(0.5, 2))
  expect_identical(values(c("b == 0.8", ".p3. == .p4."), index = c(b = 1L, b = 2L, .p3. = 1L, .p4. = 2L)), c(0.8, 0.8))
  # a nonlinear constraint holds without a number, also what depends on it
  found <- find_held(c("r^2 == 0.09", "a == 2*r", "c == 1"))
  expect_identical(found$held, c(TRUE, TRUE, TRUE))
  expect_identical(found$value, c(NA, NA, 1))
  expect_identical(values(c("r == 0.3", "r^2 == 0.09")), c(0.3, NA, NA))
  # constraints that contradict each other have no solution: the solver's numbers stay
  found <- find_held(c("r == 0.1", "r == 0.2", "a == 1"))
  expect_identical(found$held, c(TRUE, TRUE, FALSE))
  expect_identical(found$value, c(NA_real_, NA_real_, NA_real_))
  table <- medfit:::.sem_hold(data.frame(est = c(0.1, 1, 7, 8), free = c(1L, 2L, 3L, 0L)), found)
  expect_identical(table$est, c(0.1, 1, 7, 8))
  expect_identical(table$solved, c(TRUE, TRUE, FALSE, FALSE))
  expect_identical(nrow(medfit:::.sem_held(0L, data.frame(lhs = "1", op = "==", rhs = "1"), c(r = 1L)[0L])), 0L)
})

# Gauss-Jordan elimination without division (Bareiss), exact for small integers
integer_solution <- function(rows) {
  q <- ncol(rows) - 1L
  column <- integer()
  last <- 1
  for (j in seq_len(q)) {
    i <- length(column) + 1L
    below <- which(rows[, j] != 0 & seq_len(nrow(rows)) >= i)
    if (!length(below)) next
    rows[c(i, below[1L]), ] <- rows[c(below[1L], i), ]
    for (k in setdiff(seq_len(nrow(rows)), i)) rows[k, ] <- (rows[k, ] * rows[i, j] - rows[k, j] * rows[i, ]) / last
    last <- rows[i, j]
    column <- c(column, j)
  }
  stopifnot(rows == round(rows), abs(rows) < 2^50)
  value <- rep(NA_real_, q)
  rank <- seq_along(column)
  alone <- rank[rowSums(rows[rank, seq_len(q), drop = FALSE] != 0) == 1L]
  value[column[alone]] <- -rows[alone, q + 1L] / rows[cbind(alone, column[alone])]
  list(held = !is.na(value), value = value, solvable = all(rows[seq_len(nrow(rows)) > length(rank), q + 1L] == 0))
}

test_that("random constraints in badly scaled units: what is held, and where, is as in exact arithmetic", {
  set.seed(20270101)
  seen <- c(held = 0, free = 0, zero = 0, unsolvable = 0)
  for (trial in 1:300) {
    q <- sample(2:6, 1L)
    m <- sample(1:6, 1L)
    a <- matrix(sample(-3:3, m * q, TRUE) * (stats::runif(m * q) < 0.5), m)
    a <- a[rowSums(a != 0) > 0, , drop = FALSE]
    m <- nrow(a)
    if (m == 0L) next
    k <- -drop(a %*% sample(c(0, 0, -5:5), q, TRUE)) + (stats::runif(m) < 0.05)
    truth <- integer_solution(cbind(a, k))
    unit <- sample(-6:6, q, TRUE)
    text <- vapply(seq_len(m), function(i) {
      row <- sample(-6:6, 1L)
      paste(c(sprintf("(%d*1e%d)*p%d", a[i, ], row - unit, seq_len(q)), sprintf("(%d*1e%d) == 0", k[i], row)),
            collapse = " + ")
    }, "")
    found <- find_held(text, index = stats::setNames(seq_len(q), paste0("p", seq_len(q))))
    expect_identical(found$held, truth$held, info = paste(text, collapse = "\n"))
    value <- if (truth$solvable) truth$value * 10^unit else rep(NA_real_, q)
    expect_equal(found$value, value, tolerance = 1e-12, info = paste(text, collapse = "\n"))
    # an exact 0, and no other number
    expect_identical(found$value == 0, value == 0, info = paste(text, collapse = "\n"))
    seen <- seen + c(sum(truth$held), sum(!truth$held), sum(value == 0, na.rm = TRUE), !truth$solvable)
  }
  expect_true(all(seen > 10))
})

test_that("predictors that reach a mediator through a latent cause count for same_design", {
  off <- "U ~~ 0*U\nU ~~ 0*Y\n"
  models <- list(
    direct = list("M1 ~ 0.4*W", FALSE),
    through = list(paste0("U =~ 1*M1 + 0*M2\nU ~ 0.4*W\n", off), FALSE),
    both = list(paste0("U =~ 1*M1 + 1*M2\nU ~ 0.4*W\n", off), TRUE),
    other_way = list(paste0("U =~ 1*M1 + 0*M2\nU ~ 0.4*W\n", off, "M2 ~ 0.4*W"), TRUE),
    treatment = list(paste0("U =~ 1*M1 + 0*M2\nU ~ 0.4*X\n", off), TRUE),
    no_path = list(paste0("U =~ 1*M1 + 0*M2\nU ~ 0*W\n", off), TRUE)
  )
  for (name in names(models)) {
    model <- paste0(p, models[[name]][[1L]])
    for (fit in list(rcs_lavaan(model, d), rcs_native(model, d))) {
      expect_identical(rcs_record(fit)$same_design, models[[name]][[2L]], info = name)
    }
  }
  # two causes of each other: no endless search
  loop <- data.frame(lhs = c("U", "V", "U", "V", "V"), op = c("=~", "=~", "~", "~", "~"),
                     rhs = c("M1", "M2", "V", "U", "W"), est = 0.5, held = TRUE)
  expect_identical(medfit:::.sem_mediator_predictors(loop, c("M1", "M2"), c("U", "V")), list(M1 = "W", M2 = "W"))
})
