# A lavaan or sem engine fit whose text leaves a residual covariance of two mediators at 0: one warning, whose lines can
# be pasted into the model. `residual_cov` on such a fit only checks what the model says.

skip_if_not_installed("lavaan")

# nolint start: infix_spaces_linter. The formulas under test are written with ~~, which lintr reads as two operators.

d <- rcs_data()
p <- rcs_p
m3 <- c("M1", "M2", "M3")
p3 <- "M1 ~ X\nM2 ~ X\nM3 ~ X\nY ~ X + M1 + M2 + M3\n"

ask <- function(fit, ...) {
  rcs_signals(extract_mediation(fit, treatment = "X", mediator = c("M1", "M2"), outcome = "Y", ...))
}
plain_cor <- function(a, b) stats::cor(stats::resid(stats::lm(a, d)), stats::resid(stats::lm(b, d)))

test_that("one warning names the pair, the residual correlation and both lines, for both programs", {
  r <- sprintf("%.2f", plain_cor(M1 ~ X, M2 ~ X))
  for (engine in c("lavaan", "fit_sem()")) {
    fit <- if (engine == "lavaan") rcs_lavaan(p, d) else rcs_native(p, d)
    got <- ask(fit)
    expect_identical(got$count, 1L)
    expect_identical(got$warnings, paste0(
      "The ", engine, " model does not state M1 ~~ M2, so their residual covariance is fixed at 0; the residuals ",
      "correlate ", r, ". The model was not changed. Standard errors can depend on this zero, above all those of the ",
      "total indirect effect, the total effect and contrasts; the estimates can depend on it too when the mediators ",
      "have different predictors, values are missing or paths are constrained. Add M1 ~~ M2 to the model to estimate ",
      "it, or M1 ~~ 0*M2 to state the zero."
    ), info = engine)
  }
  # no complete-data correlation, no clause
  holes <- d
  holes$M1[1:40] <- NA
  got <- ask(rcs_lavaan(p, holes, missing = "fiml"))
  expect_match(got$warnings, "fixed at 0. The model was not changed.", fixed = TRUE)
  got <- ask(rcs_lavaan(p, d), standardized = TRUE)
  expect_identical(got$count, 1L)
})

test_that("each offered line, pasted into the model, fits and is silent", {
  for (engine in c("lavaan", "sem")) {
    fit_as <- if (engine == "lavaan") rcs_lavaan else rcs_native
    one <- ask(fit_as(p, d))$warnings
    lines <- regmatches(one, gregexpr("M1 ~~ (0\\*)?M2", one))[[1L]]
    lines <- lines[-1L]
    expect_identical(lines, c("M1 ~~ M2", "M1 ~~ 0*M2"))
    for (line in lines) {
      got <- ask(fit_as(paste0(p, line), d))
      expect_identical(got$count, 0L, info = paste(engine, line))
      expect_true(got$value@converged)
    }

    got <- rcs_signals(extract_mediation(fit_as(p3, d), treatment = "X", mediator = m3, outcome = "Y"))
    expect_identical(got$count, 1L)
    text <- got$warnings
    e <- cbind(stats::resid(stats::lm(M1 ~ X, d)), stats::resid(stats::lm(M2 ~ X, d)),
               stats::resid(stats::lm(M3 ~ X, d)))
    r <- stats::cor(e)
    expect_match(text, "does not state the residual covariances of 3 pairs of mediators, so they are fixed at 0",
                 fixed = TRUE)
    expect_match(text, sprintf("largest residual correlation in absolute value is %.2f (M1 and M2)", r[1L, 2L]),
                 fixed = TRUE)
    parts <- strsplit(text, "\nTo state the zeros, add:\n", fixed = TRUE)[[1L]]
    blocks <- c(sub(".*To estimate, add to the model:\n", "", parts[1L]), parts[2L])
    expect_identical(blocks, c("M1 ~~ M2\nM1 ~~ M3\nM2 ~~ M3", "M1 ~~ 0*M2\nM1 ~~ 0*M3\nM2 ~~ 0*M3"))
    for (block in blocks) {
      got <- rcs_signals(extract_mediation(fit_as(paste0(p3, block), d), treatment = "X", mediator = m3,
                                           outcome = "Y"))
      expect_identical(got$count, 0L, info = paste(engine, block))
    }
  }
})

test_that("nothing is said when the row is written, named in residual_cov, or the covariance is not 0", {
  quiet <- list(
    written = paste0(p, "M1 ~~ M2"),
    zero = paste0(p, "M1 ~~ 0*M2"),
    latent = paste0("U =~ 1*M1 + 1*M2\n", p),
    latent_fixed = paste0("U =~ 1*M1 + 1*M2\nU ~~ 0.5*U\n", p)
  )
  for (name in names(quiet)) {
    expect_identical(ask(rcs_lavaan(quiet[[name]], d))$count, 0L, info = name)
    expect_identical(ask(rcs_native(quiet[[name]], d))$count, 0L, info = name)
  }
  for (fit in list(rcs_lavaan(p, d), rcs_native(p, d))) {
    got <- ask(fit, residual_cov = M1 ~~ 0*M2)
    expect_identical(got$count, 0L)
    expect_true(got$value@residual_cov$pairs$stated)
    expect_identical(got$value@residual_cov$pairs$status, "zero")
  }
  holes <- d
  holes$M1[1:40] <- NA
  fit <- rcs_native(paste0(p, "M1 ~~ M2"), holes, missing = "fiml", fixed_x = FALSE)
  expect_identical(ask(fit)$count, 0L)
  # mbco_sem() and compare_lr() read the fit, not the extract
  free <- rcs_native(rcs_lab, d)
  expect_identical(rcs_signals(mbco_sem(free, "a", "b"))$count, 0L)
  expect_identical(rcs_signals(compare_lr(free, c("a", "b")))$count, 0L)
})

test_that("an extraction that fails gives no warning", {
  fit <- rcs_lavaan(p, d)
  got <- rcs_signals(try(extract_mediation(fit, treatment = "X", mediator = c("M1", "nope"), outcome = "Y"),
                         silent = TRUE))
  expect_s3_class(got$value, "try-error")
  expect_identical(got$count, 0L)
  got <- rcs_signals(try(ask(fit, residual_cov = M1 ~~ M2)$value, silent = TRUE))
  expect_identical(got$count, 0L)
})

test_that("refits in bootstrap draws do not fail for the warning under warn = 2", {
  statistic <- function(data) {
    fit <- rcs_lavaan(p, data)
    nie(extract_mediation(fit, treatment = "X", mediator = c("M1", "M2"), outcome = "Y"))
  }
  old <- options(warn = 2)
  on.exit(options(old))
  run <- function() bootstrap_mediation(statistic, method = "nonparametric", data = d, n_boot = 12, seed = 2)
  # the one warning of the point estimate is the user's error; muffled here, the draws must still raise nothing
  expect_error(run(), "does not state M1 ~~ M2")
  got <- rcs_signals(run())
  expect_length(got$warnings, 1L)
  expect_identical(got$value@n_boot, 12L)
  expect_false(anyNA(got$value@boot_estimates))
  expect_length(got$value@boot_estimates, 12L)
})

# residual_cov against each status (spec R11) ------------------------------------------------------------------------

models <- list(
  omitted = list(line = "", status = "zero", value = 0),
  estimated = list(line = "M1 ~~ M2", status = "estimated"),
  zero = list(line = "M1 ~~ 0*M2", status = "zero", value = 0),
  fixed = list(line = "M1 ~~ 0.3*M2", status = "fixed", value = 0.3)
)
statements <- list(
  estimated = list(M1 ~~ M2, "estimated"),
  zero = list(M1 ~~ 0*M2, "zero"),
  number = list(M2 ~~ 0.3*M1, "fixed"),
  other = list(M1 ~~ 0.5*M2, "other")
)
agrees <- function(model, statement) {
  switch(model,
    omitted = , zero = statement == "zero",
    estimated = statement == "estimated",
    fixed = statement == "fixed"
  )
}

test_that("each statement is accepted by the status it names and stops the others", {
  for (model in names(models)) {
    for (fit in list(rcs_lavaan(paste0(p, models[[model]]$line), d),
                     rcs_native(paste0(p, models[[model]]$line), d))) {
      for (statement in names(statements)) {
        info <- paste(class(fit)[1L], model, statement)
        value <- statements[[statement]][[1L]]
        if (agrees(model, statements[[statement]][[2L]])) {
          got <- ask(fit, residual_cov = value)
          expect_identical(got$count, 0L, info = info)
          expect_true(got$value@residual_cov$pairs$stated, info = info)
        } else {
          expect_error(ask(fit, residual_cov = value), "medfit does not change or refit",
                       class = "medfit_error_residual_cov_invalid", info = info)
        }
      }
    }
  }
})

test_that("the error says what the model has and which line to write, and that line is accepted", {
  fit <- rcs_lavaan(p, d)
  message <- tryCatch(ask(fit, residual_cov = M1 ~~ M2), error = conditionMessage)
  expect_identical(message, paste0(
    "`residual_cov` states M1 ~~ M2, but in the lavaan model the covariance of M1 and M2 is fixed at 0. medfit does ",
    "not change or refit a model: write M1 ~~ M2 in the model, in place of any line or constraint on this ",
    "covariance, or state what the model has: residual_cov = M1 ~~ 0*M2."
  ))
  expect_identical(ask(rcs_lavaan(paste0(p, "M1 ~~ M2"), d), residual_cov = M1 ~~ M2)$count, 0L)
  fixed <- rcs_native(paste0(p, "M1 ~~ 0.3*M2"), d)
  message <- tryCatch(ask(fixed, residual_cov = M1 ~~ M2), error = conditionMessage)
  expect_match(message, "in the fit_sem() model the covariance of M1 and M2 is fixed at 0.3.", fixed = TRUE)
  expect_match(message, "residual_cov = M1 ~~ 0.3*M2.", fixed = TRUE)
  free <- rcs_lavaan(paste0(p, "M1 ~~ M2"), d)
  # a free covariance is not "fixed at" its estimate
  estimate <- signif(lavaan::coef(free)[["M1~~M2"]], 10)
  statement <- stats::as.formula(paste0("M1 ~~ ", format(estimate, digits = 10), "*M2"))
  expect_error(ask(free, residual_cov = statement), "is estimated", class = "medfit_error_residual_cov_invalid")
  # within 1e-6 of the number
  expect_identical(ask(fixed, residual_cov = M1 ~~ 0.3000000001*M2)$count, 0L)
  expect_error(ask(fixed, residual_cov = M1 ~~ 0.3001*M2), class = "medfit_error_residual_cov_invalid")
})

test_that("standardized extracts are compared in model units", {
  fit <- rcs_lavaan(paste0(p, "M1 ~~ 0.3*M2"), d)
  got <- ask(fit, residual_cov = M1 ~~ 0.3*M2, standardized = TRUE)
  expect_true(got$value@residual_cov$pairs$stated)
  expect_identical(got$value@residual_cov$pairs$covariance, got$value@residual_cov$pairs$correlation)
})

test_that("a latent cause: estimated or fixed is what the model has; a written row counts by itself", {
  fixed <- rcs_lavaan(paste0("U =~ 1*M1 + 1*M2\nU ~~ 0.5*U\n", p), d)
  expect_identical(ask(fixed, residual_cov = M1 ~~ 0.5*M2)$count, 0L)
  expect_error(ask(fixed, residual_cov = M1 ~~ M2), "a latent variable causes both mediators")
  free <- rcs_lavaan(paste0("U =~ 1*M1 + 1*M2\n", p), d)
  expect_identical(ask(free, residual_cov = M1 ~~ M2)$count, 0L)
  expect_error(ask(free, residual_cov = M1 ~~ 0*M2), class = "medfit_error_residual_cov_invalid")
  written <- rcs_lavaan(paste0("U =~ 1*M1 + 1*M2\n", p, "M1 ~~ 0*M2"), d)
  got <- ask(written, residual_cov = M1 ~~ 0*M2)
  expect_identical(got$value@residual_cov$pairs$status, "estimated")
  expect_error(ask(written, residual_cov = M1 ~~ M2), "fixed at 0 (a latent variable", fixed = TRUE)
})

test_that("only the pairs named are compared", {
  fit <- rcs_lavaan(paste0(p3, "M1 ~~ M2"), d)
  got <- rcs_signals(extract_mediation(fit, treatment = "X", mediator = m3, outcome = "Y", residual_cov = M2 ~~ M1))
  expect_identical(got$count, 1L)
  expect_identical(got$value@residual_cov$pairs$stated, c(TRUE, FALSE, FALSE))
  expect_match(got$warnings, "2 pairs", fixed = TRUE)
  expect_error(extract_mediation(fit, treatment = "X", mediator = m3, outcome = "Y", residual_cov = M1 ~~ M3),
               class = "medfit_error_residual_cov_invalid")
})

test_that("sem engine fits by FIML check parallel statements and refuse them elsewhere", {
  holes <- d
  holes$M1[1:40] <- NA
  for (line in c("M1 ~~ M2", "M1 ~~ 0*M2")) {
    fit <- rcs_native(paste0(p, line), holes, missing = "fiml", fixed_x = FALSE)
    right <- stats::as.formula(line)
    wrong <- if (grepl("0", line)) M1 ~~ M2 else M1 ~~ 0*M2
    got <- ask(fit, residual_cov = right)
    expect_true(got$value@residual_cov$pairs$stated)
    expect_identical(got$count, 0L)
    expect_error(ask(fit, residual_cov = wrong), class = "medfit_error_residual_cov_invalid")
    expect_identical(extract_mediation(fit, "X", c("M1", "M2"), residual_cov = "auto"),
                     extract_mediation(fit, "X", c("M1", "M2")))
  }
})

test_that("every other route takes \"auto\" only", {
  chain <- "M1 ~ X\nM2 ~ M1 + X\nY ~ X + M1 + M2\n"
  holes <- d
  holes$M1[1:40] <- NA
  two <- tlp_sim(J = 200L, n = 8L, seed = 3L)
  model <- tlp_model()
  fits <- list(
    lavaan_chain = rcs_lavaan(chain, d),
    native_chain = rcs_native(chain, d),
    fiml_chain = rcs_native(paste0(chain, "M1 ~~ 0*M2\nM1 ~~ 0*Y\nM2 ~~ 0*Y"), holes, missing = "fiml",
                            fixed_x = FALSE),
    lavaan_two_level = suppressWarnings(lavaan::sem(model, data = two, cluster = "id")),
    native_two_level = rcs_native(model, two, cluster = "id")
  )
  for (name in names(fits)) {
    fit <- fits[[name]]
    plain <- rcs_extract(fit)
    expect_identical(rcs_extract(fit, residual_cov = "auto"), plain, info = name)
    for (value in list(M1 ~~ M2, NULL)) {
      expect_error(rcs_extract(fit, residual_cov = value), "model syntax",
                   class = "medfit_error_residual_cov_invalid", info = name)
    }
  }
  one <- rcs_native("M1 ~ X\nY ~ X + M1", d)
  fiml <- rcs_native("M1 ~ X\nY ~ X + M1", holes, missing = "fiml", fixed_x = FALSE)
  for (fit in list(one, fiml, rcs_lavaan("M1 ~ X\nY ~ X + M1", d))) {
    expect_error(extract_mediation(fit, "X", "M1", outcome = "Y", residual_cov = NULL),
                 class = "medfit_error_residual_cov_invalid")
  }
  # parallel fits read the argument, and NULL is none of its values
  parallel <- list(
    rcs_lavaan(p, d), rcs_native(p, d), rcs_native(paste0(p, "M1 ~~ M2"), holes, missing = "fiml", fixed_x = FALSE)
  )
  for (fit in parallel) {
    expect_error(rcs_extract(fit, residual_cov = NULL), "is NULL", class = "medfit_error_residual_cov_invalid")
  }
})

test_that("the help names the warning", {
  page <- testthat::test_path("..", "..", "man", "extract_mediation.Rd")
  testthat::skip_if_not(file.exists(page), "package sources not available")
  expect_true(any(grepl("medfit_warning_residual_cov_fixed_unstated", readLines(page), fixed = TRUE)))
  boot <- readLines(testthat::test_path("..", "..", "man", "bootstrap_mediation.Rd"))
  expect_false(any(grepl("a class that no", boot, fixed = TRUE)))
})

# nolint end
