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
      "are latent or have different predictors, values are missing or paths are constrained. Add M1 ~~ M2 to the ",
      "model to estimate it, or M1 ~~ 0*M2 to state the zero."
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
  # not with ask(), which would take the warning itself
  got <- rcs_signals(try(extract_mediation(fit, treatment = "X", mediator = c("M1", "M2"), outcome = "Y",
                                           residual_cov = M1 ~~ M2), silent = TRUE))
  expect_s3_class(got$value, "try-error")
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
    "not change or refit a model: write M1 ~~ M2 in the model, in place of any line, constraint or `:=` ",
    "definition that uses this covariance, or state what the model has: residual_cov = M1 ~~ 0*M2."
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
  expect_equal(got$value@residual_cov$pairs$covariance, 0.3, tolerance = 1e-12)
  std <- lavaan::standardizedSolution(fit)
  expect_equal(got$value@residual_cov$pairs$correlation,
               std$est.std[std$lhs == "M1" & std$rhs == "M2" & std$op == "~~"], tolerance = 1e-8)
})

test_that("a latent cause: estimated or fixed is what the model has; a statement is about the sum with a written row", {
  fixed <- rcs_lavaan(paste0("U =~ 1*M1 + 1*M2\nU ~~ 0.5*U\n", p), d)
  expect_identical(ask(fixed, residual_cov = M1 ~~ 0.5*M2)$count, 0L)
  expect_error(ask(fixed, residual_cov = M1 ~~ M2), "latent variables add to this covariance")
  free <- rcs_lavaan(paste0("U =~ 1*M1 + 1*M2\n", p), d)
  expect_identical(ask(free, residual_cov = M1 ~~ M2)$count, 0L)
  expect_error(ask(free, residual_cov = M1 ~~ 0*M2), class = "medfit_error_residual_cov_invalid")
  # the statement is about the covariance of the record, not about the row
  written <- rcs_lavaan(paste0("U =~ 1*M1 + 1*M2\n", p, "M1 ~~ 0*M2"), d)
  got <- ask(written, residual_cov = M1 ~~ M2)
  expect_identical(got$value@residual_cov$pairs$status, "estimated")
  expect_error(ask(written, residual_cov = M1 ~~ 0*M2), "the covariance of M1 and M2 is estimated (latent",
               fixed = TRUE)
  both <- rcs_lavaan(paste0("U =~ 1*M1 + 1*M2\nU ~~ 0.5*U\n", p, "M1 ~~ 0.3*M2"), d)
  expect_identical(ask(both, residual_cov = M1 ~~ 0.8*M2)$value@residual_cov$pairs$status, "fixed")
  expect_error(ask(both, residual_cov = M1 ~~ 0.3*M2), "the covariance of M1 and M2 is fixed at 0.8 (latent",
               fixed = TRUE)
})

test_that("a number that a solver found is compared and shown within the solver's slack", {
  for (lines in c("M1 ~~ r*M2\nr^2 == 0.09\nr > 0", "M1 ~~ r*M2\nr*r == 0.09\nr > 0")) {
    fit <- rcs_lavaan(paste0(p, lines), d)
    expect_identical(ask(fit, residual_cov = M1 ~~ 0.3*M2)$count, 0L)
    message <- tryCatch(ask(fit, residual_cov = M1 ~~ 0.31*M2), error = conditionMessage)
    expect_match(message, "is fixed at 0.3. ", fixed = TRUE)
    expect_match(message, "residual_cov = M1 ~~ 0.3*M2.", fixed = TRUE)
  }
  bound <- rcs_lavaan(paste0(rcs_lab, "M1 ~~ r*M2\nb > 0\nr == 0.2"), d)
  expect_identical(ask(bound, residual_cov = M1 ~~ 0.2*M2)$count, 0L)
  # a written number keeps the tight comparison
  expect_error(ask(rcs_lavaan(paste0(p, "M1 ~~ 0.2*M2"), d), residual_cov = M1 ~~ 0.200001*M2),
               class = "medfit_error_residual_cov_invalid")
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
      expect_error(rcs_extract(fit, residual_cov = value),
                   if (grepl("chain", name)) "reads the mediators as a chain" else "model syntax",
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

test_that("a latent cause: the error offers no model line, and says that one sets only the rest", {
  free <- rcs_lavaan(paste0("U =~ 1*M1 + 1*M2\n", p), d)
  written <- rcs_lavaan(paste0("U =~ 1*M1 + 1*M2\n", p, "M1 ~~ 0*M2"), d)
  fixed <- rcs_native(paste0("U =~ 1*M1 + 1*M2\nU ~~ 0.5*U\n", p), d)
  for (case in list(list(free, M1 ~~ 0*M2, "the covariance of M1 and M2 is estimated", "M1 ~~ M2."),
                    list(written, M1 ~~ 0*M2, "the covariance of M1 and M2 is estimated", "M1 ~~ M2."),
                    list(fixed, M1 ~~ 0.2*M2, "the covariance of M1 and M2 is fixed at 0.5", "M1 ~~ 0.5*M2."))) {
    message <- tryCatch(ask(case[[1L]], residual_cov = case[[2L]]), error = conditionMessage)
    expect_match(message, paste(case[[3L]], "(latent variables add to this covariance)"), fixed = TRUE)
    expect_false(grepl("write M1", message, fixed = TRUE))
    expect_match(message, "a line on a pair sets only the rest of its covariance, beside what latent variables add",
                 fixed = TRUE)
    expect_match(message, paste0("state what the model has: residual_cov = ", case[[4L]]), fixed = TRUE)
  }
  # which is so: 0.5 from U and 0.2 from the line
  for (fit in list(rcs_lavaan, rcs_native)) {
    both <- fit(paste0("U =~ 1*M1 + 1*M2\nU ~~ 0.5*U\n", p, "M1 ~~ 0.2*M2"), d)
    expect_identical(rcs_pairs(both, residual_cov = M1 ~~ 0.7*M2)$status, "fixed")
  }
})

test_that("a constraint that the fit does not meet is not taken for a latent cause in the error", {
  small <- transform(d, M1 = 1e-3 * M1, M2 = 1e-3 * M2)
  fit <- rcs_lavaan(paste0(rcs_lab, "M1 ~~ lower(0.2)*M2 + upper(0.2)*M2"), small)
  expect_no_error(ask(fit, residual_cov = M1 ~~ 0.2*M2))
  message <- tryCatch(ask(fit, residual_cov = M1 ~~ M2), error = conditionMessage)
  expect_match(message, fixed = TRUE,
               "is fixed at 0.2 (the fit does not meet a constraint on this covariance or its variances)")
  expect_match(message, "write M1 ~~ M2 in the model", fixed = TRUE)
  expect_false(grepl("latent", message, fixed = TRUE))
  # with both, the latent cause still counts
  large <- transform(d, M1 = 1000 * M1, M2 = 1000 * M2)
  fit <- rcs_lavaan(paste0(rcs_lab, "U =~ 1*M1 + 1*M2\nU ~~ lower(5)*U + upper(5)*U"), large)
  message <- tryCatch(ask(fit, residual_cov = M1 ~~ M2), error = conditionMessage)
  expect_match(message, "beside what latent variables add", fixed = TRUE)
  expect_false(grepl("write M1", message, fixed = TRUE))
})

test_that("latent variables that each load one mediator are not called a cause of both", {
  model <- paste0("e1 =~ 1*M1\ne2 =~ 1*M2\nM1 ~~ 0*M1\nM2 ~~ 0*M2\ne1 ~~ e2\n", p)
  expect_identical(rcs_pairs(rcs_lavaan(model, d))$reason, "latent variables add to this covariance")
})

test_that("a FIML fit is not told to fix a number in its model, which it refuses", {
  holes <- d
  holes$M1[1:40] <- NA
  fit <- rcs_native(paste0(p, "M1 ~~ M2"), holes, missing = "fiml", fixed_x = FALSE)
  message <- tryCatch(ask(fit, residual_cov = M1 ~~ 0.3*M2), error = conditionMessage)
  expect_false(grepl("write M1", message, fixed = TRUE))
  expect_match(message, "a FIML fit takes only M1 ~~ M2 or M1 ~~ 0*M2 in the model", fixed = TRUE)
  expect_match(message, "residual_cov = M1 ~~ M2.", fixed = TRUE)
  message <- tryCatch(ask(fit, residual_cov = M1 ~~ 0*M2), error = conditionMessage)
  expect_match(message, "write M1 ~~ 0*M2 in the model", fixed = TRUE)
})

test_that("the FIML advice names the mediators of the fit", {
  holes <- d
  names(holes)[match(c("M1", "M2"), names(holes))] <- c("stress", "sleep")
  holes$stress[1:40] <- NA
  model <- "stress ~ X\nsleep ~ X\nY ~ X + stress + sleep\nstress ~~ sleep"
  fit <- rcs_native(model, holes, missing = "fiml", fixed_x = FALSE)
  message <- tryCatch(rcs_extract(fit, mediators = c("stress", "sleep"), residual_cov = stress ~~ 0.3*sleep),
                      error = conditionMessage)
  expect_match(message, "a FIML fit takes only stress ~~ sleep or stress ~~ 0*sleep in the model", fixed = TRUE)
  expect_false(grepl("M1", message, fixed = TRUE))
})

test_that("every disagreeing statement is reported at once, and the offered residual_cov is accepted", {
  fit <- rcs_lavaan(paste0(p3, "M1 ~~ M2"), d)
  run <- function(value) {
    rcs_signals(extract_mediation(fit, treatment = "X", mediator = m3, outcome = "Y", residual_cov = value))
  }
  message <- tryCatch(run(list(M1 ~~ M2, M1 ~~ M3, M2 ~~ M3)), error = conditionMessage)
  expect_match(message, "the covariance of M1 and M3 is fixed at 0", fixed = TRUE)
  expect_match(message, "the covariance of M2 and M3 is fixed at 0", fixed = TRUE)
  expect_match(message, "write M1 ~~ M3 and M2 ~~ M3 in the model", fixed = TRUE)
  offered <- list(M1 ~~ M2, M1 ~~ 0*M3, M2 ~~ 0*M3)
  expect_match(message, "residual_cov = list(M1 ~~ M2, M1 ~~ 0*M3, M2 ~~ 0*M3).", fixed = TRUE)
  expect_identical(run(offered)$count, 0L)
})

test_that("for a standardized extract the error says that its numbers are in model units", {
  fit <- rcs_lavaan(paste0(p, "M1 ~~ 0.3*M2"), d)
  expect_error(ask(fit, residual_cov = M1 ~~ 0.19*M2, standardized = TRUE), "in model units",
               class = "medfit_error_residual_cov_invalid")
  message <- tryCatch(ask(fit, residual_cov = M1 ~~ 0.19*M2), error = conditionMessage)
  expect_match(message, "the covariance of M1 and M2 is fixed at 0.3.", fixed = TRUE)
  expect_false(grepl("model units", message, fixed = TRUE))
})

test_that("a route that takes \"auto\" only gives its own reason", {
  one <- rcs_lavaan("M1 ~ X\nY ~ X + M1", d)
  expect_error(extract_mediation(one, "X", "M1", outcome = "Y", residual_cov = M1 ~~ M2), "names one mediator",
               class = "medfit_error_residual_cov_invalid")
  chain <- rcs_native("M1 ~ X\nM2 ~ M1 + X\nY ~ X + M1 + M2\n", d)
  expect_error(rcs_extract(chain, residual_cov = M1 ~~ M2), "reads the mediators as a chain",
               class = "medfit_error_residual_cov_invalid")
  # the reason holds for a parallel model too: the call names one of its mediators, or asks for a chain
  for (fit in list(rcs_lavaan(p, d), rcs_native(p, d))) {
    expect_error(extract_mediation(fit, "X", "M1", outcome = "Y", residual_cov = M1 ~~ M2),
                 "name all parallel mediators", class = "medfit_error_residual_cov_invalid")
    expect_error(rcs_extract(fit, residual_cov = M1 ~~ M2, structure = "serial"), "structure = \"serial\"",
                 class = "medfit_error_residual_cov_invalid")
  }
  two <- suppressWarnings(lavaan::sem(tlp_model(), data = tlp_sim(J = 200L, n = 8L, seed = 3L), cluster = "id"))
  expect_error(rcs_extract(two, residual_cov = M1 ~~ M2), "a two-level fit",
               class = "medfit_error_residual_cov_invalid")
})

test_that("a disagreement inside a bootstrap statistic is the error that the user sees", {
  clustered <- d
  clustered$id <- rep(seq_len(60L), each = 10L)
  fun <- function(data) {
    fit <- rcs_lavaan(p, data)
    nie(extract_mediation(fit, "X", c("M1", "M2"), outcome = "Y", residual_cov = M1 ~~ M2))
  }
  run <- function(...) {
    bootstrap_mediation(fun, method = "nonparametric", data = clustered, n_boot = 12L, ...)
  }
  old <- options(warn = 0)
  on.exit(options(old))
  set.seed(1)
  # under warn = 2 a warning about failed draws would be the error that the user sees
  for (warn in c(0, 2)) {
    options(warn = warn)
    expect_error(run(), "medfit does not change", class = "medfit_error_residual_cov_invalid")
    expect_error(run(parallel = TRUE, ncores = 2L), class = "medfit_error_residual_cov_invalid")
    expect_error(run(cluster = "id"), class = "medfit_error_residual_cov_invalid")
  }
  options(warn = 0)
  # another failure keeps the general message
  expect_error(suppressWarnings(bootstrap_mediation(function(data) stop("other"), method = "nonparametric",
                                                    data = clustered, n_boot = 12L)),
               "Too many bootstrap samples failed")
})

test_that("the other errors of `residual_cov` also reach the user from a bootstrap", {
  binary <- transform(d, B = as.integer(M2 > 0))
  boot <- function(fun) bootstrap_mediation(fun, method = "nonparametric", data = binary, n_boot = 12L, seed = 1)
  expect_error(boot(function(data) {
    nie(extract_mediation(stats::lm(M1 ~ X, data), model_y = stats::lm(Y ~ X + M1 + M2, data), treatment = "X",
                          mediator = c("M1", "M2"), mediator_models = list(stats::lm(M2 ~ X, data)),
                          residual_cov = M1 ~~ 0.3*M2))
  }), class = "medfit_error_residual_cov_needs_joint_fit")
  expect_error(boot(function(data) {
    nie(extract_mediation(stats::lm(M1 ~ X, data), model_y = stats::lm(Y ~ X + M1 + B, data), treatment = "X",
                          mediator = c("M1", "B"),
                          mediator_models = list(stats::glm(B ~ X, stats::binomial(), data)),
                          residual_cov = M1 ~~ B))
  }), class = "medfit_error_residual_cov_not_computed")
})

test_that("a quoted argument is not evaluated on the way through the sem engine's method", {
  for (fit in list(rcs_lavaan(p, d), rcs_native(p, d))) {
    for (value in list(quote(stop("evaluated")), quote(M1 ~~ 0*M2), quote(undefined_name))) {
      expect_error(extract_mediation(fit, "X", c("M1", "M2"), outcome = "Y", residual_cov = value),
                   class = "medfit_error_residual_cov_invalid")
    }
    expect_error(extract_mediation(fit, "X", c("M1", "M2"), outcome = quote(stop("evaluated"))), "outcome")
  }
})

test_that("the number that the error offers is accepted", {
  cases <- list(
    solved = list("M1 ~~ r*M2\nr == 1.23456", "1.23456"),
    written = list("M1 ~~ 0.123456789*M2", "0.1234568"),
    chained = list("M1 ~~ r*M2\nU2 := 2*r\nU2 == 0.4", "0.2"),
    sum = list("U =~ 1*M1 + 1*M2\nU ~~ 0.1*U\nM1 ~~ 0.2*M2", "0.3")
  )
  for (name in names(cases)) {
    for (fit_as in list(rcs_lavaan, rcs_native)) {
      fit <- fit_as(paste0(p, cases[[name]][[1L]]), d)
      message <- tryCatch(ask(fit, residual_cov = M1 ~~ M2), error = conditionMessage)
      offered <- paste0("M1 ~~ ", cases[[name]][[2L]], "*M2")
      expect_match(message, paste0("is fixed at ", cases[[name]][[2L]], "[. ]"), info = name)
      expect_match(message, paste0("residual_cov = ", offered, "."), fixed = TRUE, info = name)
      expect_identical(ask(fit, residual_cov = stats::as.formula(offered))$count, 0L, info = name)
    }
  }
})

test_that("a small written covariance from a latent cause counts beside an estimated row", {
  big <- transform(d, M1 = 1000 * M1, M2 = 1000 * M2)
  for (fit_as in list(rcs_lavaan, rcs_native)) {
    for (case in list(list("U ~~ 0.000001*U\n", d), list("U ~~ 5*U\n", big))) {
      fit <- fit_as(paste0("U =~ 1*M1 + 1*M2\n", case[[1L]], p, "M1 ~~ M2"), case[[2L]])
      pairs <- rcs_pairs(fit)
      expect_identical(pairs$status, "estimated")
      expect_identical(pairs$reason, "latent variables add to this covariance")
      # so no model line is offered: M1 ~~ 0*M2 would leave the covariance at the written number
      message <- tryCatch(rcs_extract(fit, residual_cov = M1 ~~ 0*M2), error = conditionMessage)
      expect_match(message, "is estimated (latent variables add to this covariance)", fixed = TRUE)
      expect_false(grepl("write M1", message, fixed = TRUE))
    }
  }
})

test_that("a correlation that is rounding is shown without a sign", {
  pairs <- data.frame(m1 = "M1", m2 = "M2", sample_correlation = -8e-17)
  expect_warning(medfit:::.signal_unstated_zero(pairs, "lavaan"), "correlate 0.00.", fixed = TRUE)
})

test_that("the sem engine fits no parallel FIML model that leaves the pair out, so no such zero goes unsaid", {
  holes <- d
  holes$M1[1:40] <- NA
  expect_error(fit_sem(p, holes, missing = "fiml", fixed_x = FALSE), "written as M1 ~~ 0*M2", fixed = TRUE)
})

# nolint end

test_that("the covariance matrix is the program's own, also when the model leaves the pair out", {
  d <- rcs_data()
  rows <- c("a1", "a2", "b1", "b2")
  model <- "M1 ~ a1*X\nM2 ~ a2*X\nY ~ X + b1*M1 + b2*M2\n"
  for (line in c("", "M1 ~~ 0*M2", "M1 ~~ M2")) {
    for (fit in list(rcs_lavaan(paste0(model, line), d), rcs_native(paste0(model, line), d))) {
      own <- if (isS4(fit)) lavaan::lavInspect(fit, "vcov") else stats::vcov(fit)
      own <- unclass(own)[rows, rows]
      expect_equal(rcs_extract(fit)@vcov[rows, rows], own, tolerance = 1e-12, ignore_attr = TRUE, info = line)
    }
  }
})
