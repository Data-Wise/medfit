# fit_mediation() with `residual_cov` and with a list of mediator formulas (parallel mediators, each equation fitted
# separately). Every call that a message advises is run.

# nolint start: infix_spaces_linter. The formulas under test are written with ~~, which lintr reads as two operators.

rcxf <- function(data, formula_y = Y ~ X + M1 + M2 + C, formula_m = list(M1 ~ X + C, M2 ~ X + C),
                 mediator = c("M1", "M2"), ...) {
  fit_mediation(formula_y, formula_m, data = data, treatment = "X", mediator = mediator, ...)
}

rcxf_quiet <- function(...) suppressMessages(rcxf(...))

# The numbers that two routes to the same models share
rcxf_expect_same <- function(x, y) {
  for (property in c("estimates", "vcov", "a_paths", "b_paths", "c_prime", "n_obs", "residual_cov", "data")) {
    testthat::expect_equal(S7::prop(x, property), S7::prop(y, property), info = property)
  }
}

test_that("a list of formulas fits parallel mediators as extraction from the fits does", {
  d <- rcx_data()
  got <- rcx_signals(rcxf(d))
  expect_s3_class(got$value, "medfit::ParallelMediationData")
  expect_identical(c(length(got$notes), got$count), c(1L, 1L))
  want <- suppressMessages(extract_mediation(
    glm(M1 ~ X + C, data = d), model_y = glm(Y ~ X + M1 + M2 + C, data = d), treatment = "X",
    mediator = c("M1", "M2"), mediator_models = list(glm(M2 ~ X + C, data = d)), data = d
  ))
  rcxf_expect_same(got$value, want)
  expect_identical(got$value@residual_cov$engine, "glm")
  expect_identical(got$value@residual_cov$se_label, "n - p")
  # a named vector of mediators, a named list, and `.` in the outcome formula
  named <- rcxf_quiet(d, formula_m = list(a = M1 ~ X + C, b = M2 ~ X + C), mediator = c(a = "M1", b = "M2"))
  expect_identical(named@vcov, got$value@vcov)
  dot <- rcxf_quiet(d[c("X", "C", "M1", "M2", "Y")], formula_y = Y ~ .)
  expect_equal(dot@vcov[c("a1", "a2"), c("a1", "a2")], got$value@vcov[c("a1", "a2"), c("a1", "a2")])
})

test_that("`residual_cov` states the pairs", {
  d <- rcx_data()
  estimated <- rcx_signals(rcxf(d, residual_cov = M1 ~~ M2))
  expect_identical(estimated$count, 0L)
  expect_identical(estimated$value@vcov, rcxf_quiet(d)@vcov)
  zero <- rcx_signals(rcxf(d, residual_cov = M1 ~~ 0*M2))
  expect_identical(zero$count, 0L)
  expect_identical(zero$value@vcov["a1", "a2"], 0)
  # three mediators, one pair fixed: stops, and the fit_sem() lines of the message run
  error <- expect_error(rcxf(d, Y ~ X + M1 + M2 + M3 + C, list(M1 ~ X + C, M2 ~ X + C, M3 ~ X + C),
                             c("M1", "M2", "M3"), residual_cov = M1 ~~ 0.3*M2),
                        class = "medfit_error_residual_cov_needs_joint_fit")
  lines <- grep("^M[0-9] ~~ ", strsplit(conditionMessage(error), "\n")[[1L]], value = TRUE)
  expect_length(lines, 3L)
  model <- paste(c("M1 ~ X + C", "M2 ~ X + C", "M3 ~ X + C", "Y ~ X + M1 + M2 + M3 + C", lines), collapse = "\n")
  expect_no_error(fit_sem(model, data = d, fixed_x = TRUE, meanstructure = TRUE))
  expect_error(rcxf(d, residual_cov = rho ~~ M2), class = "medfit_error_residual_cov_invalid")
})

test_that("weights and sandwich errors are not computed, once, and the value of a not-computed error runs", {
  d <- rcx_data()
  w <- seq(1, 2, length.out = nrow(d))
  for (args in list(list(se_type = "sandwich"), list(weights = w, se_type = "sandwich"))) {
    got <- rcx_signals(do.call(rcxf, c(list(d), args)))
    expect_length(got$warnings, 1L)
    expect_identical(length(got$notes), 0L)
    expect_identical(got$value@residual_cov$se_label, "HC3")
    expect_identical(got$value@vcov["a1", "a2"], 0)
    zero <- rcx_signals(do.call(rcxf, c(list(d), args, list(residual_cov = rcx_advised(got$warnings)[[1L]]))))
    expect_identical(zero$count, 0L)
    expect_identical(zero$value@vcov, got$value@vcov)
  }
  error <- expect_error(rcxf(d, se_type = "sandwich", residual_cov = M1 ~~ M2),
                        class = "medfit_error_residual_cov_not_computed")
  expect_match(conditionMessage(error), "residual_cov = \"auto\"", fixed = TRUE)
  auto <- rcx_signals(rcxf(d, se_type = "sandwich", residual_cov = "auto"))
  expect_length(auto$warnings, 1L)
  # weights with model standard errors
  weighted <- rcx_signals(rcxf(d, weights = w))
  expect_identical(weighted$value@residual_cov$pairs$status, "not_computed")
  expect_identical(weighted$value@equations$m1$weights, w)
})

test_that("all equations are fitted to the rows complete on the variables of every formula", {
  d <- rcx_data()
  d$A[c(2, 9)] <- NA
  d$M2[5] <- NA
  complete <- d[stats::complete.cases(d[c("X", "C", "A", "M1", "M2", "Y")]), ]
  # `A` is in one mediator formula only
  formulas <- list(M1 ~ X + C, M2 ~ X + A)
  got <- rcxf_quiet(d, formula_m = formulas)
  expect_identical(got@n_obs, nrow(d) - 3L)
  rcxf_expect_same(got, rcxf_quiet(complete, formula_m = formulas))
  expect_identical(got@residual_cov$pairs$status, "estimated")

  sub <- rcxf_quiet(d, formula_m = formulas, subset = d$C > 2.5)
  rcxf_expect_same(sub, rcxf_quiet(complete[complete$C > 2.5, ], formula_m = formulas))
  # rows 2, 5 and 9 are incomplete, row 2 also in the repeat
  repeated <- rcxf_quiet(d, formula_m = formulas, subset = c(1:60, 1:4))
  expect_identical(repeated@n_obs, 60L)
  expect_identical(repeated@residual_cov$pairs$status, "estimated")

  w <- seq(1, 2, length.out = nrow(d))
  keep <- which(stats::complete.cases(d[c("X", "C", "A", "M1", "M2", "Y")]) & d$C > 2.5)
  weighted <- suppressWarnings(rcxf(d, formula_m = formulas, subset = d$C > 2.5, weights = w, se_type = "sandwich"))
  expect_equal(weighted@estimates, suppressWarnings(rcxf(d[keep, ], formula_m = formulas, weights = w[keep],
                                                         se_type = "sandwich"))@estimates)
  offset <- rcxf_quiet(d, formula_m = formulas, offset = d$B, etastart = rep(0, nrow(d)))
  rows <- which(stats::complete.cases(d[c("X", "C", "A", "M1", "M2", "Y")]))
  rcxf_expect_same(offset, rcxf_quiet(d[rows, ], formula_m = formulas, offset = d$B[rows]))
  expect_error(rcxf(d, formula_m = formulas, offset = 1:3), "'offset' has length 3")
  expect_error(rcxf(d, formula_m = formulas, subset = d$C > 100), "No rows remain")
})

test_that("a term that drops a row from one model only stops", {
  d <- rcx_data()
  d$B[4] <- -100
  formulas <- list(M1 ~ X + C, M2 ~ X + log(B + 10))
  expect_error(suppressWarnings(rcxf(d, formula_m = formulas)), "same rows")
  # what the message advises
  expect_identical(rcxf_quiet(d[-4, ], formula_m = formulas)@n_obs, nrow(d) - 1L)
})

test_that("binary mediators are fitted with `family_m`, and their covariance is not computed", {
  d <- rcx_data()
  d$M1 <- as.integer(d$M1 > median(d$M1))
  d$M2 <- as.integer(d$M2 > median(d$M2))
  got <- rcx_signals(rcxf(d, family_m = binomial()))
  expect_identical(c(length(got$warnings), got$count), c(1L, 1L))
  expect_identical(got$value@residual_cov$se_label, "model-based")
  expect_identical(got$value@residual_cov$pairs$status, "not_computed")
})

test_that("a chain or the outcome in a mediator formula stops, and the route the message gives runs", {
  d <- rcx_data()
  for (chain in list(list(M1 ~ X + C, M2 ~ X + M1 + C), list(M1 ~ X + C, M2 ~ X + offset(M1)),
                     list(M1 ~ X + C, M2 ~ X + I(M1^2)), list(M1 ~ X + M2, M2 ~ X + C))) {
    error <- expect_error(rcxf(d, formula_m = chain), "The mediators are not parallel")
    expect_no_match(conditionMessage(error), "structure")
    expect_match(conditionMessage(error), "fit_mediation() takes parallel mediators only", fixed = TRUE)
    expect_match(conditionMessage(error), "extract_mediation()", fixed = TRUE)
  }
  # the route: models fitted with lm(), the mediators in causal order
  serial <- extract_mediation(lm(M1 ~ X + C, d), model_y = lm(Y ~ X + M1 + M2 + C, d), treatment = "X",
                              mediator = c("M1", "M2"), mediator_models = list(lm(M2 ~ X + M1 + C, d)))
  expect_s3_class(serial, "medfit::SerialMediationData")
  expect_error(rcxf(d, formula_m = list(M1 ~ X + C, M2 ~ X + Y)), "uses the outcome 'Y'")
  # `M2 ~ .` would use the outcome and the other mediator
  expect_error(rcxf(d[c("X", "C", "M1", "M2", "Y")], formula_m = list(M1 ~ X, M2 ~ .)), "uses the outcome")
})

test_that("products give a joint fit, with `m_star` a scalar or named by the interacting mediators", {
  d <- rcx_data()
  formula_y <- Y ~ X * M1 + X * M2 + C
  for (m_star in list(0.5, c(M2 = 1, M1 = -1))) {
    got <- rcx_signals(rcxf(d, formula_y, m_star = m_star))
    expect_s3_class(got$value, "medfit::JointMediationData")
    expect_identical(c(length(got$notes), got$count), c(1L, 1L))
    want <- suppressMessages(extract_mediation(
      glm(M1 ~ X + C, data = d), model_y = glm(formula_y, data = d), treatment = "X", mediator = c("M1", "M2"),
      mediator_models = list(glm(M2 ~ X + C, data = d)), data = d, m_star = m_star
    ))
    expect_equal(got$value@m_star, want@m_star)
    expect_equal(got$value@vcov, want@vcov)
  }
  expect_identical(rcxf_quiet(d, formula_y)@m_star, c(M1 = 0, M2 = 0))
  expect_error(rcxf(d, m_star = 0.5), "`m_star` applies only")
  expect_error(rcxf(d, formula_y, residual_cov = M1 ~~ 0*M2), class = "medfit_error_residual_cov_needs_joint_fit")
})

test_that("every other engine and one mediator refuse a statement before fitting", {
  d <- rcx_data()
  one <- function(...) fit_mediation(Y ~ X + M1, M1 ~ X, data = d, treatment = "X", mediator = "M1", ...)
  for (engine in c("glm", "regmedint", "lmer")) {
    expect_error(one(engine = engine, residual_cov = M1 ~~ M2), "one mediator",
                 class = "medfit_error_residual_cov_invalid")
  }
  expect_identical(one(residual_cov = "auto")@vcov, one()@vcov)
  for (engine in c("sem", "native")) {
    error <- expect_error(fit_mediation(data = d, treatment = "X", mediator = "M1", engine = engine,
                                        model = "M1 ~ X\nY ~ X + M1", residual_cov = M1 ~~ M2),
                          class = "medfit_error_residual_cov_invalid")
    expect_match(conditionMessage(error), "in `model`", fixed = TRUE)
    expect_match(conditionMessage(error), "fit_sem()", fixed = TRUE)
  }
  # what that message advises: the line in the model, for several mediators with fit_sem()
  fit <- fit_sem("M1 ~ X + C\nM2 ~ X + C\nY ~ X + M1 + M2 + C\nM1 ~~ M2", data = d, fixed_x = TRUE,
                 meanstructure = TRUE)
  expect_s3_class(extract_mediation(fit, treatment = "X", mediator = c("M1", "M2")),
                  "medfit::ParallelMediationData")
  for (engine in c("regmedint", "lmer", "sem")) {
    expect_error(rcxf(d, engine = engine), "engine = \"glm\"|engine = \"sem\"")
  }
})

test_that("`~~` in `formula_m` has its own error, which offers no call that could stop", {
  d <- rcx_data()
  lines <- list(list(M1 ~ X + C, M2 ~ X + C, M1 ~~ 0*M2), M1 ~~ M2, list(M1 ~ X, M2 ~ X, M1 ~~ rho*M2))
  for (formula_m in lines) {
    error <- expect_error(rcxf(d, formula_m = formula_m), "stated in `residual_cov`",
                          class = "medfit_error_residual_cov_invalid")
    expect_no_match(conditionMessage(error), "residual_cov =", fixed = TRUE)
  }
  # what the message says: one formula per mediator, the statement in `residual_cov`
  expect_identical(rcx_signals(rcxf(d, residual_cov = M1 ~~ 0*M2))$count, 0L)
})

test_that("a product model refuses sandwich errors in terms of fit_mediation(), and the advised routes run", {
  d <- rcx_data()
  formula_y <- Y ~ X * M1 + M2 + C
  error <- expect_error(rcxf(d, formula_y, se_type = "sandwich"), "se_type = \"sandwich\" is not supported")
  expect_no_match(conditionMessage(error), "vcov_fun|structure|decomposition")
  expect_s3_class(rcxf_quiet(d, formula_y, se_type = "model"), "medfit::JointMediationData")
  refit <- function(data) rcxf(data, formula_y)@nie
  got <- rcx_signals(bootstrap_mediation(refit, method = "nonparametric", data = d, n_boot = 40, seed = 2))
  expect_identical(c(got$value@n_boot, got$count), c(40L, 1L))
  # weights are refused in terms of the argument that was given
  expect_error(rcxf(d, formula_y, weights = seq(1, 2, length.out = nrow(d))), "weighted")
})

test_that("the formulas must match the mediators", {
  d <- rcx_data()
  expect_error(rcxf(d, formula_m = list(M2 ~ X, M1 ~ X)), "mediator 1 is 'M1'")
  expect_error(rcxf(d, formula_m = list(log(M1 + 20) ~ X, M2 ~ X)), "has the response")
  expect_error(rcxf(d, formula_m = list(M1 + C ~ X, M2 ~ X)), "mediator 1 is 'M1'")
  expect_error(rcxf(d, mediator = "M1"), "mediator")
  expect_error(rcxf(d, mediator = c("M1", "M1")), "mediator")
  expect_error(rcxf(d, mediator = c("M1", "X")), "different variables")
  expect_error(rcxf(d, formula_m = list(M1 ~ X, M2 ~ C)), "'X' must be in formula 2 of `formula_m`")
  expect_error(rcxf(d, formula_y = Y ~ X + M1 + C), "'M2' must be in formula_y")
  expect_error(rcxf(d, formula_y = Y ~ M1 + M2 + C), "'X' must be in formula_y")
  expect_error(rcxf(d, formula_m = list(M1 ~ X, ~ X + C)), "left side")
  expect_error(rcxf(d, formula_m = list(M1 ~ X, "M2 ~ X")), "formula")
  expect_error(rcxf(d, cluster = "C"), "`cluster`")
  expect_error(rcxf(d, se_type = "kr"), "Kenward-Roger")
  expect_error(rcxf(d, weights = 1:3), "weights")
  expect_error(rcxf(d, engine = "none"), "engine")
  expect_error(rcxf(d, offset = d$M2), "offset")
  # a single formula with two mediators stays the error of the one-mediator route
  expect_error(rcxf(d, formula_m = M1 ~ X), "mediator")
})

test_that("a formula variable that is not a column of `data` follows the rows that are used", {
  d <- rcx_data()
  d$G <- as.integer(d$A > 0) + 1L
  z <- d$A
  other <- data.frame(z = d$A)
  wide <- cbind(d$A, d$B)
  shift <- c(5, 7) # a table looked up by a column
  k <- 2
  dropped <- d
  dropped$M1[5] <- NA
  pairs <- list(
    vector = list(M1 ~ X + z, M1 ~ X + A),
    `data frame` = list(M1 ~ X + other$z, M1 ~ X + A),
    matrix = list(M1 ~ X + wide, M1 ~ X + A + B),
    `matrix column` = list(M1 ~ X + wide[, 2], M1 ~ X + B),
    table = list(M1 ~ X + I(C * k + shift[G]), M1 ~ X + I(C * 2 + c(5, 7)[G]))
  )
  for (data in list(d, dropped)) {
    for (rows in list(80:1, c(80:1, 1:4), d$C > 2.5, seq_len(80))) {
      for (case in names(pairs)) {
        got <- rcxf_quiet(data, formula_m = list(pairs[[case]][[1L]], M2 ~ X + C), subset = rows)
        want <- rcxf_quiet(data, formula_m = list(pairs[[case]][[2L]], M2 ~ X + C), subset = rows)
        expect_equal(unname(got@estimates), unname(want@estimates), info = case)
        expect_equal(unname(got@vcov), unname(want@vcov), info = case)
        expect_identical(got@n_obs, want@n_obs, info = case)
      }
      one <- fit_mediation(Y ~ X + M1 + C, M1 ~ X + z, data, "X", "M1", subset = rows)
      want <- fit_mediation(Y ~ X + M1 + C, M1 ~ X + A, data, "X", "M1", subset = rows)
      expect_equal(unname(one@estimates), unname(want@estimates))
    }
  }
})

test_that("a value per row that cannot follow the rows stops, and the column the message asks for runs", {
  d <- rcx_data()
  lst <- list(z = d$A)
  env <- list2env(list(z = d$A))
  idx <- 80:1
  z <- d$A
  getz <- function() d$A
  refused <- list(M1 ~ X + lst$z, M1 ~ X + env$z, M1 ~ X + getz(), M1 ~ X + I(C - lst$z), M1 ~ X + z[idx])
  for (formula_m in refused) {
    expect_error(rcxf(d, formula_m = list(formula_m, M2 ~ X), subset = 80:1), "cannot follow the rows")
    expect_error(fit_mediation(Y ~ X + M1 + C, formula_m, d, "X", "M1", subset = 80:1), "cannot follow the rows")
  }
  inside <- transform(d, z = d$A)
  expect_identical(rcxf_quiet(inside, formula_m = list(M1 ~ X + z, M2 ~ X), subset = 80:1)@n_obs, 80L)
  # values that are not one per row stay as they are
  pars <- list(center = 3)
  knots <- c(2, 3, 4)
  got <- rcxf_quiet(d, formula_m = list(M1 ~ X + I(C - pars$center), M2 ~ X + cut(C, knots, include.lowest = TRUE)),
                    subset = d$C > 2.1 & d$C < 3.9)
  expect_gt(got@n_obs, 40L)
})

test_that("an abbreviated glm() argument that depends on rows stops and names the argument", {
  d <- rcx_data()
  one <- function(...) fit_mediation(Y ~ X + M1 + C, M1 ~ X + C, d, "X", "M1", ...)
  given <- list(off = d$X, subs = 80:1, etast = d$C, mus = d$C, sta = c(0, 0, 0), na.a = stats::na.omit)
  full <- c("offset", "subset", "etastart", "mustart", "start", "na.action")
  for (i in seq_along(given)) {
    message <- sprintf("write `%s` in full", full[i])
    expect_error(do.call(one, given[i]), message)
    expect_error(do.call(rcxf, c(list(d), given[i])), message)
  }
  # an argument of glm.control(), and an abbreviation that fit_mediation() itself takes
  expect_identical(rcxf_quiet(d, maxit = 50)@n_obs, 80L)
  expect_identical(rcxf_quiet(d, weig = rep(1, 80))@n_obs, 80L)
})

test_that("an `offset` with the outcome stops; a baseline or a number of trials that the outcome uses does not", {
  d <- rcx_data()
  d$Y0 <- d$B
  one <- function(formula_y, ...) fit_mediation(formula_y, M1 ~ X + C, d, "X", "M1", ...)
  expect_error(one(Y ~ X + M1 + C, offset = d$Y), "outcome 'Y'", class = "medfit_error_path_offset")
  expect_error(rcxf(d, offset = d$Y, residual_cov = M1 ~~ M2), "outcome 'Y'", class = "medfit_error_path_offset")
  expect_error(rcxf(d, offset = log(abs(d$Y))), "outcome 'Y'", class = "medfit_error_path_offset")
  expect_no_error(suppressWarnings(one(Y - Y0 ~ X + M1 + C, offset = d$Y0)))
  expect_no_error(rcxf_quiet(d, Y - Y0 ~ X + M1 + M2 + C, offset = d$Y0))
  d$trials <- rep(10, 80)
  d$s <- rep(1:8, 10)
  expect_no_error(suppressWarnings(one(cbind(s, trials - s) ~ X + M1 + C, family_y = binomial(),
                                       offset = log(d$trials))))
})

test_that("a `~` inside a call is no residual covariance line", {
  d <- rcx_data()
  got <- fit_mediation(Y ~ X + M1 + C, M1 ~ X + I(C + length(~A)), d, "X", "M1")
  expect_equal(got@a_path, unname(coef(lm(M1 ~ X + I(C + 2), d))["X"]))
  for (formula_m in list(M1 ~ X + C + ~M2, M1 ~ X + (~M2))) {
    expect_error(rcxf(d, formula_m = list(formula_m, M2 ~ X)), class = "medfit_error_residual_cov_invalid")
  }
})

test_that("a treatment that a formula removes is not in it, also with a product in the outcome model", {
  d <- rcx_data()
  removed <- list(M1 ~ X + C, M2 ~ X - X + C)
  for (formula_y in list(Y ~ X * M1 + M2 + C, Y ~ X + M1 + M2 + C)) {
    expect_error(rcxf(d, formula_y, removed), "'X' must be in formula 2 of `formula_m`")
  }
})

test_that("sandwich errors with a product are advised against only when the advised fit runs", {
  d <- rcx_data()
  d$B01 <- as.integer(d$Y > median(d$Y))
  product <- Y ~ X * M1 + M2 + C
  cases <- list(
    weighted = list(product, weights = seq(1, 2, length.out = 80)),
    binomial = list(B01 ~ X * M1 + M2 + C, family_y = binomial()),
    `same covariates` = list(product, list(M1 ~ X + A, M2 ~ X + B)),
    `M1:M2` = list(Y ~ X + M1 * M2 + C)
  )
  for (case in names(cases)) {
    error <- expect_error(do.call(rcxf, c(list(d), cases[[case]], se_type = "sandwich")), case, info = case)
    expect_no_match(conditionMessage(error), "se_type = \"model\"", fixed = TRUE)
  }
})

test_that("`subset`, `etastart` and `mustart` reach every glm() call on the same rows", {
  d <- rcx_data()
  d$A[c(2, 9)] <- NA
  seen <- new.env()
  testthat::local_mocked_bindings(.extract_lm_entry = function(object, model_y, mediator_models, ...) {
    seen$fits <- c(list(object), mediator_models, list(model_y))
    NULL
  })
  s <- c(80:61, 1:20, 3, 3)
  rows <- s[!s %in% c(2, 9)]
  rcxf(d, formula_m = list(M1 ~ X + C, M2 ~ X + A), subset = s, etastart = d$C, mustart = d$B)
  expect_length(seen$fits, 3L)
  for (fit in seen$fits) {
    expect_identical(unname(getCall(fit)$etastart), d$C[rows])
    expect_identical(unname(getCall(fit)$mustart), d$B[rows])
    expect_identical(rownames(model.frame(fit)), rownames(d[rows, ]))
  }
})

test_that("a lookup into a table with one entry per row stays right when rows change", {
  d <- rcx_data()
  set.seed(3)
  d$id <- sample(80)
  key <- sample(80)
  score <- rnorm(80)
  tab <- data.frame(id = key, score = score)
  by_row <- data.frame(score = score)
  columns <- transform(d, matched = score[match(id, key)], picked = score[id])
  dropped <- d
  dropped$M1[5] <- NA
  columns_dropped <- columns
  columns_dropped$M1[5] <- NA
  pairs <- list(
    match = list(M1 ~ X + score[match(id, key)], M1 ~ X + matched),
    `data frame` = list(M1 ~ X + tab$score[match(id, tab$id)], M1 ~ X + matched),
    `by number` = list(M1 ~ X + by_row$score[id], M1 ~ X + picked),
    `by name` = list(M1 ~ X + by_row[id, "score"], M1 ~ X + picked)
  )
  same <- function(data, outside, inside, column_data, ...) {
    got <- rcxf_quiet(data, formula_m = list(outside, M2 ~ X + C), ...)
    want <- rcxf_quiet(column_data, formula_m = list(inside, M2 ~ X + C), ...)
    expect_equal(unname(got@estimates), unname(want@estimates))
    got <- fit_mediation(Y ~ X + M1 + C, outside, data, "X", "M1", ...)
    want <- fit_mediation(Y ~ X + M1 + C, inside, column_data, "X", "M1", ...)
    expect_equal(unname(got@estimates), unname(want@estimates))
  }
  for (pair in pairs) {
    same(dropped, pair[[1L]], pair[[2L]], columns_dropped)
    for (rows in list(80:1, c(80:1, 1:4), d$C > 2.5)) same(d, pair[[1L]], pair[[2L]], columns, subset = rows)
  }
  # one vector that has to stay whole and be selected at the same time
  z <- rnorm(80)
  for (data_rows in list(list(dropped, NULL), list(d, 80:1))) {
    expect_error(fit_mediation(Y ~ X + M1 + C, M1 ~ X + I(z + z[id]), data_rows[[1L]], "X", "M1",
                               subset = data_rows[[2L]]), "cannot follow the rows")
    expect_error(rcxf(data_rows[[1L]], formula_m = list(M1 ~ X + I(z + z[id]), M2 ~ X), subset = data_rows[[2L]]),
                 "cannot follow the rows")
  }
})

test_that("a transform that depends on the rows keeps working on a value from outside `data`", {
  d <- rcx_data()
  set.seed(3)
  d$id <- sample(80)
  key <- sample(80)
  score <- rnorm(80)
  d$M1[5] <- NA
  columns <- transform(d, matched = score[match(id, key)], z = A)
  z <- d$A
  pairs <- list(
    list(M1 ~ X + scale(score[match(id, key)]), M1 ~ X + scale(matched)),
    list(M1 ~ X + poly(score[match(id, key)], 2), M1 ~ X + poly(matched, 2)),
    list(M1 ~ X + stats::poly(z, degree = 2), M1 ~ X + stats::poly(z, degree = 2)),
    list(M1 ~ X + cut(x = z, breaks = 3), M1 ~ X + cut(x = z, breaks = 3)),
    list(M1 ~ X + scale(splines::ns(z, df = 3)), M1 ~ X + scale(splines::ns(z, df = 3)))
  )
  for (pair in pairs) {
    for (rows in list(NULL, 80:1)) {
      got <- fit_mediation(Y ~ X + M1 + C, pair[[1L]], d, "X", "M1", subset = rows)
      want <- fit_mediation(Y ~ X + M1 + C, pair[[2L]], columns, "X", "M1", subset = rows)
      expect_equal(unname(got@estimates), unname(want@estimates))
    }
  }
})

# nolint end
