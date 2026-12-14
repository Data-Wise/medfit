# estimator = "MLMVS" (planning/PLAN-partial-rows-in-scope-parity-2026-12-07.md, grill D8): the ML estimates, the same
# robust.sem standard errors as MLM and MLMV, and lavaan's mean-and-variance adjusted statistic with Satterthwaite
# degrees of freedom. With t1 = tr(U Gamma) and t2 = tr((U Gamma)^2): df* = t1^2 / t2 (fractional), scaling factor
# t1 / df* (= t2 / t1), statistic T / factor referred to a chi-square with df* degrees of freedom. It needs no solver of
# its own: the pieces of MLM (W, D, Gamma) and the trace of the square. Oracle: lavaan 0.7-3 at 1e-5 on skewed,
# heavy-tailed data, an independent hand check from the eigenvalues of U Gamma (no code shared with R/), limit checks
# (S3: MLMVS = MLM = MLMV at df = 1, factor and df* tend to 1 and df under normality), and planted defects each of
# which must fail the comparison.

skip_unless_local()  # local-only tier (CLAUDE.md): a few seconds, so not in the hosted smoke subset

vs_data <- function(n = 400, seed = 20261125) {
  set.seed(seed)
  x <- stats::rexp(n) - 1
  m1 <- 0.5 * x + stats::rexp(n) - 1
  m2 <- 0.3 * x + 0.2 * m1 + (stats::rchisq(n, 2) - 2) / 2
  y <- 0.4 * m1 + 0.3 * m2 + 0.1 * x + (stats::rexp(n) - 1) * (1 + 0.5 * abs(x))
  data.frame(x = x, m1 = m1, m2 = m2, y = y, z = stats::rnorm(n))
}

# t(3) errors and a skewed exposure: the Satterthwaite statistic is far from the Satorra-Bentler one here.
vs_heavy_data <- function(n = 400, seed = 7311) {
  set.seed(seed)
  x <- stats::rexp(n) - 1
  m1 <- 0.5 * x + stats::rt(n, 3)
  m2 <- 0.3 * x + 0.2 * m1 + stats::rt(n, 3) * (1 + 0.5 * abs(x))
  y <- 0.4 * m1 + 0.3 * m2 + 0.1 * x + stats::rt(n, 3)
  data.frame(x = x, m1 = m1, m2 = m2, y = y, z = stats::rnorm(n))
}

vs_latent_data <- function(n = 400, seed = 7) {
  set.seed(seed)
  f <- stats::rexp(n) - 1
  d <- data.frame(y1 = f + stats::rexp(n) - 1, y2 = 0.8 * f + stats::rexp(n) - 1, y3 = 1.1 * f + stats::rexp(n) - 1,
                  x = stats::rnorm(n))
  d$y1 <- d$y1 + 0.3 * d$x
  d
}

vs_models <- list(
  over = "m1 ~ x\nm2 ~ x\ny ~ m1 + m2",
  chain = "m1 ~ x\nm2 ~ m1 + x\ny ~ m2",
  cov = "m1 ~ x + z\nm2 ~ x\ny ~ m1 + m2 + z",
  equal = "m1 ~ a*x\nm2 ~ a*x\ny ~ m1 + m2",
  eqrow = "m1 ~ a*x\nm2 ~ c*x\ny ~ m1 + m2\na == c"
)
vs_latent_model <- "f =~ y1 + y2 + y3\nf ~ x"

vs_lavaan <- function(model, d, fixed_x, meanstructure = TRUE, estimator = "MLMVS") {
  suppressWarnings(lavaan::sem(model, d, estimator = estimator, fixed.x = fixed_x, meanstructure = meanstructure))
}

# Largest absolute gap between the fit's standard errors (or estimates) and lavaan's, matched by parameter name
# (lavaan lists a shared label once per occurrence; the fit lists it once).
vs_gap <- function(fit, ref, what = c("se", "est")) {
  what <- match.arg(what)
  keep <- !duplicated(names(lavaan::coef(ref)))
  ref_v <- if (what == "se") sqrt(diag(lavaan::vcov(ref))) else lavaan::coef(ref)
  ref_v <- ref_v[keep]
  fit_v <- if (what == "se") sqrt(diag(vcov(fit))) else coef(fit)
  if (!setequal(names(fit_v), names(ref_v)) || length(fit_v) != length(ref_v)) return(Inf)
  max(abs(unname(fit_v[names(ref_v)]) - unname(ref_v)))
}

# The gaps to lavaan's MLMVS: estimates, standard errors, scaling factor, scaled df (df.scaled, fractional), scaled
# statistic (relative to max(1, lavaan's): lavaan stops its optimizer about 1e-6 from the optimum), its p-value (on the
# scaled df), the plain chi-square and df.
vs_gaps <- function(fit, ref) {
  g <- generics::glance(fit)
  fm <- lavaan::fitMeasures(ref, c("chisq", "df", "chisq.scaled", "df.scaled", "chisq.scaling.factor",
                                   "pvalue.scaled"))
  c(est = vs_gap(fit, ref, "est"), se = vs_gap(fit, ref, "se"),
    factor = abs(g$scaling_factor - fm[["chisq.scaling.factor"]]), df_scaled = abs(g$df_scaled - fm[["df.scaled"]]),
    scaled = abs(g$chisq_scaled - fm[["chisq.scaled"]]) / max(1, fm[["chisq.scaled"]]),
    p = abs(g$p_value_scaled - fm[["pvalue.scaled"]]),
    chisq = abs(g$chisq - fm[["chisq"]]) / max(1, fm[["chisq"]]), df = abs(g$df - fm[["df"]]))
}

vs_agrees <- function(fit, ref, tol = 1e-5) {
  gp <- vs_gaps(fit, ref)
  isTRUE(all(is.finite(gp))) && all(gp < tol)
}

vs_info <- function(gp, label) {
  sprintf("%s: %s", label, paste(names(gp), signif(gp, 2), collapse = ", "))
}

test_that("MLMVS equals lavaan's MLMVS on the five gate cells, an == row and fixed_x TRUE/FALSE (1e-5)", {
  skip_if_not_installed("lavaan")
  d <- vs_data()
  cells <- c(lapply(vs_models, function(m) list(m = m, d = d)),
             list(latent = list(m = vs_latent_model, d = vs_latent_data())))
  for (nm in names(cells)) {
    for (fx in c(TRUE, FALSE)) {
      fit <- fit_sem(cells[[nm]]$m, cells[[nm]]$d, estimator = "MLMVS", fixed_x = fx)
      gp <- vs_gaps(fit, vs_lavaan(cells[[nm]]$m, cells[[nm]]$d, fx))
      expect_true(isTRUE(all(is.finite(gp))) && all(gp < 1e-5), info = vs_info(gp, paste(nm, "fixed_x =", fx)))
    }
  }
})

test_that("MLMVS equals lavaan's MLMVS without a mean structure and on heavy-tailed data", {
  skip_if_not_installed("lavaan")
  d <- vs_data()
  for (nm in c("over", "equal")) {
    for (fx in c(TRUE, FALSE)) {
      fit <- fit_sem(vs_models[[nm]], d, estimator = "MLMVS", fixed_x = fx, meanstructure = FALSE)
      gp <- vs_gaps(fit, vs_lavaan(vs_models[[nm]], d, fx, meanstructure = FALSE))
      expect_true(isTRUE(all(is.finite(gp))) && all(gp < 1e-5),
                  info = vs_info(gp, paste(nm, "ms FALSE, fixed_x =", fx)))
    }
  }
  h <- vs_heavy_data()
  for (fx in c(TRUE, FALSE)) {
    fit <- fit_sem(vs_models$over, h, estimator = "MLMVS", fixed_x = fx)
    expect_true(vs_agrees(fit, vs_lavaan(vs_models$over, h, fx)), info = paste("heavy, fixed_x =", fx))
  }
})

test_that("MLMVS is neither MLM nor MLMV: statistic and p-value differ in several cells, and df* is fractional", {
  d <- vs_data()
  h <- vs_heavy_data()
  vs_mlm <- vs_mlmv <- c()
  dfs <- c()
  for (cell in list(list(vs_models$over, d, TRUE), list(vs_models$chain, d, FALSE), list(vs_models$over, h, TRUE),
                    list(vs_models$over, h, FALSE), list(vs_models$cov, d, FALSE))) {
    a <- generics::glance(fit_sem(cell[[1L]], cell[[2L]], estimator = "MLMVS", fixed_x = cell[[3L]]))
    for (other in c("MLM", "MLMV")) {
      b <- generics::glance(fit_sem(cell[[1L]], cell[[2L]], estimator = other, fixed_x = cell[[3L]]))
      row <- c(stat = abs(a$chisq_scaled - b$chisq_scaled), p = abs(a$p_value_scaled - b$p_value_scaled))
      if (other == "MLM") vs_mlm <- rbind(vs_mlm, row) else vs_mlmv <- rbind(vs_mlmv, row)
    }
    dfs <- c(dfs, a$df_scaled / a$df)
  }
  # a swap of the MLM or MLMV statistic for the MLMVS one (or the reverse) fails a 1e-5 comparison in every cell
  for (gaps in list(vs_mlm, vs_mlmv)) {
    expect_true(all(gaps[, "stat"] > 1e-3))
    expect_true(all(gaps[, "p"] > 1e-5))
  }
  expect_gt(max(vs_mlm[, "stat"]), 0.05)
  expect_gt(max(vs_mlmv[, "stat"]), 0.005)
  # df* is not the integer df and is below it (Cauchy-Schwarz: t2 >= t1^2 / df)
  expect_true(all(dfs < 1 - 1e-4))
})

test_that("MLMVS keeps the ML estimates and the MLM standard errors bit for bit, and adds the scaled columns", {
  d <- vs_data()
  for (m in c(vs_models$over, vs_models$equal)) {
    ml <- fit_sem(m, d)
    mlmvs <- fit_sem(m, d, estimator = "MLMVS")
    mlm <- fit_sem(m, d, estimator = "MLM")
    expect_identical(mlmvs@theta, ml@theta)
    expect_identical(mlmvs@f, ml@f)
    expect_identical(mlmvs@df, ml@df)
    expect_identical(mlmvs@vcov, mlm@vcov)
    expect_identical(mlmvs@information, "expected")
    expect_identical(mlmvs@diagnostics$estimator, "MLMVS")
    gl_ml <- generics::glance(ml)
    gl <- generics::glance(mlmvs)
    extra <- c("chisq_scaled", "scaling_factor", "p_value_scaled", "df_scaled")
    expect_identical(names(gl), append(names(gl_ml), extra, after = match("p_value", names(gl_ml))))
    expect_identical(as.data.frame(gl)[names(gl_ml)], as.data.frame(gl_ml))
    expect_identical(stats::logLik(mlmvs), stats::logLik(ml))
    # the df_scaled column is MLMVS's alone, and the shift column is MLMV's alone
    for (est in c("MLR", "MLF", "MLM", "MLMV")) {
      expect_false("df_scaled" %in% names(generics::glance(fit_sem(m, d, estimator = est))))
    }
    expect_false("shift_parameter" %in% names(gl))
  }
  shown <- utils::capture.output(print(summary(fit_sem(vs_models$over, d, estimator = "MLMVS"))))
  expect_match(paste(shown, collapse = "\n"), "robust (Satorra-Bentler, MLMVS)", fixed = TRUE)
})

test_that("a saturated model has df 0: the scaled statistic is the plain one, df_scaled 0, factor and p are NA", {
  g <- generics::glance(fit_sem("m1 ~ x\ny ~ m1 + x", vs_data(), estimator = "MLMVS"))
  expect_identical(g$df, 0)
  expect_identical(g$chisq_scaled, g$chisq)
  expect_identical(g$df_scaled, 0)
  expect_true(all(is.na(c(g$scaling_factor, g$p_value_scaled))))
})

test_that("MLMVS refuses what it has no oracle for, with classed errors that recommend only options that work", {
  d <- vs_data()
  m <- vs_models$over
  fail <- function(..., class) expect_error(fit_sem(m, d, estimator = "MLMVS", ...), class = class)
  fail(information = "expected", class = "medfit_error_mlmvs_information")
  fail(information = "observed", class = "medfit_error_mlmvs")
  fail(se_type = "sandwich", class = "medfit_error_mlmvs_se_type")
  fail(se_type = "sandwich", class = "medfit_error_mlmvs")
  expect_error(fit_sem(m, d, estimator = "MLMVS", se_type = "sandwich"), "estimator = \"MLR\"", fixed = TRUE)
  fail(weights = rep(1, nrow(d)), class = "medfit_error_mlmvs_weights")
  fail(missing = "fiml", class = "medfit_error_mlmvs_missing")
  d$id <- rep(1:40, each = 10)
  expect_error(fit_sem("level: 1\nm1 ~ x\nlevel: 2\nm1 ~ z", d, estimator = "MLMVS", cluster = "id"),
               class = "medfit_error_mlmvs_twolevel")
  expect_error(fit_sem("m1 ~ a*x\ny ~ b*m1 + cp*x\ncp == a*b", d, estimator = "MLMVS"),
               class = "medfit_error_mlmvs_constraints")
  expect_error(fit_sem("m1 ~ a*x\ny ~ b*m1 + x\na*b > 0.1", d, estimator = "MLMVS"),
               class = "medfit_error_mlmvs_constraints")
  b <- data.frame(x = stats::rnorm(200))
  b$y <- 0.01 * b$x + stats::rnorm(200)
  expect_error(fit_sem("y ~ x\ny ~~ lower(1.5)*y", b, estimator = "MLMVS"), class = "medfit_error_mlmvs_bounds")
  expect_error(fit_sem("y ~ x\ny ~~ lower(1.5)*y", b, estimator = "MLMVS"),
               "estimator = \"MLMVS\" is not defined when an estimate sits on a bound", fixed = TRUE)
  expect_error(fit_sem(m, d, estimator = "WLSMV"), class = "medfit_error_estimator")
  expect_error(fit_sem(m, d, estimator = "mlmvs"), class = "medfit_error_estimator")
  expect_error(fit_sem(m, d, estimator = "GLS"), class = "medfit_error_estimator")
  expect_error(fit_sem(m, d, estimator = "WLSMV"), "MLMVS", fixed = TRUE)
})

test_that("each refusal belongs to its own estimator's class family and no other", {
  d <- vs_data()
  all_est <- c("MLR", "MLF", "MLM", "MLMV", "MLMVS")
  for (est in all_est) {
    err <- tryCatch(fit_sem(vs_models$over, d, estimator = est, weights = rep(1, nrow(d))), error = identity)
    expect_s3_class(err, paste0("medfit_error_", tolower(est), "_weights"))
    for (o in setdiff(tolower(all_est), tolower(est))) {
      expect_false(inherits(err, paste0("medfit_error_", o)), info = paste(est, o))
    }
  }
})

test_that("MLMVS runs a recursive fixed_x subset and refuses a latent or nonrecursive one", {
  d <- vs_data()
  m <- "m1 ~ x + z\ny ~ m1 + x"
  expect_true(is.finite(generics::glance(fit_sem(m, d, estimator = "MLMVS", fixed_x = "x"))$scaling_factor))
  pd <- pfx_data()
  for (model in c(pfx_latent, pfx_nonrec)) {
    expect_error(fit_sem(model, pd, estimator = "MLMVS", fixed_x = "x"), class = "medfit_error_mlmvs_fixed_x")
    expect_error(fit_sem(model, pd, estimator = "MLMVS", fixed_x = "x"), class = "medfit_error_mlmvs")
    err <- tryCatch(fit_sem(model, pd, estimator = "MLMVS", fixed_x = "x"), error = identity)
    expect_match(conditionMessage(err), "estimator = \"MLMVS\"", fixed = TRUE)
    expect_match(conditionMessage(err), "estimator = \"ML\"", fixed = TRUE)
    expect_false(inherits(err, "medfit_error_mlm"))
    expect_false(inherits(err, "medfit_error_mlmv"))
  }
  expect_error(suppressMessages(fit_sem(paste0(pfx_latent, "\nz ~~ z"), pd, estimator = "MLMVS")),
               class = "medfit_error_mlmvs_fixed_x")
  for (fx in list(TRUE, FALSE, c("x", "z"), c("z", "x"))) {
    fit <- fit_sem(m, d, estimator = "MLMVS", fixed_x = fx)
    expect_true(is.finite(generics::glance(fit)$scaling_factor), info = paste(fx, collapse = ","))
  }
  single <- fit_sem(vs_models$over, d, estimator = "MLMVS", fixed_x = "x")
  expect_true(is.finite(generics::glance(single)$df_scaled))
})

test_that("a product of an endogenous variable is refused for MLMVS, advice recommends MLR", {
  d <- vs_data()
  err <- tryCatch(fit_sem("m1 ~ x\ny ~ m1 + x + x:m1", d, estimator = "MLMVS"), error = identity)
  expect_s3_class(err, "medfit_error_mlmvs_product")
  expect_s3_class(err, "medfit_error_mlmvs")
  expect_s3_class(err, "medfit_error_product")
  expect_false(inherits(err, "medfit_error_mlm"))
  expect_false(inherits(err, "medfit_error_mlmv"))
  msg <- conditionMessage(err)
  expect_match(msg, "estimator = \"MLMVS\"", fixed = TRUE)
  expect_match(msg, "estimator = \"MLR\"", fixed = TRUE)
  expect_false(grepl("se_type", msg, fixed = TRUE))
})

test_that("MLMVS with a restricted exogenous block and a product: the test is NA with advice to use MLR", {
  d <- vs_data()
  msgs <- character()
  fit <- withCallingHandlers(
    suppressMessages(fit_sem("m1 ~ x + z + x:z\ny ~ m1\nx ~~ 0.5*z", d, estimator = "MLMVS", fixed_x = FALSE)),
    warning = function(w) {
      msgs <<- c(msgs, conditionMessage(w))
      invokeRestart("muffleWarning")
    }
  )
  test_msg <- grep("the model test is not valid", msgs, value = TRUE, fixed = TRUE)
  expect_length(test_msg, 1L)
  expect_match(test_msg, "estimator = \"MLMVS\"", fixed = TRUE)
  expect_match(test_msg, "estimator = \"MLR\"", fixed = TRUE)
  for (msg in msgs) expect_false(grepl("mlmvs\"", msg, fixed = TRUE))
  g <- generics::glance(fit)
  expect_true(all(is.na(c(g$chisq, g$chisq_scaled, g$scaling_factor, g$df_scaled, g$p_value_scaled))))
  expect_false(is.null(attr(g, "note")))
})

test_that("MLMVS on an exogenous product column equals lavaan's MLMVS on the same column", {
  skip_if_not_installed("lavaan")
  d <- vs_data()
  d$xz <- d$x * d$z
  for (fx in c(TRUE, FALSE)) {
    fit <- fit_sem("m1 ~ x + z + x:z\ny ~ m1", d, estimator = "MLMVS", fixed_x = fx)
    ref <- vs_lavaan("m1 ~ x + z + xz\ny ~ m1", d, fx)
    g <- generics::glance(fit)
    fm <- lavaan::fitMeasures(ref, c("chisq.scaled", "chisq.scaling.factor", "pvalue.scaled", "df.scaled"))
    expect_equal(g$scaling_factor, fm[["chisq.scaling.factor"]], tolerance = 1e-6)
    expect_equal(g$df_scaled, fm[["df.scaled"]], tolerance = 1e-6)
    expect_equal(g$chisq_scaled, fm[["chisq.scaled"]], tolerance = 1e-5)
    expect_equal(g$p_value_scaled, fm[["pvalue.scaled"]], tolerance = 1e-5)
  }
})

test_that("fit_mediation(engine = 'sem') forwards estimator = 'MLMVS' and refuses se_type = 'sandwich' with it", {
  d <- vs_data()
  args <- list(estimator = "MLMVS", outcome = "y")
  m <- "m1 ~ x\ny ~ m1 + x"
  fm <- fit_mediation(model = m, data = d, treatment = "x", mediator = "m1", engine = "sem", engine_args = args)
  direct <- extract_mediation(fit_sem(m, d, estimator = "MLMVS"), treatment = "x", mediator = "m1", outcome = "y")
  expect_equal(fm@vcov, direct@vcov, tolerance = 0)
  mlm <- fit_mediation(model = m, data = d, treatment = "x", mediator = "m1", engine = "sem",
                       engine_args = list(estimator = "MLM", outcome = "y"))
  expect_equal(fm@vcov, mlm@vcov, tolerance = 0)
  expect_error(fit_mediation(model = m, data = d, treatment = "x", mediator = "m1", engine = "sem",
                             se_type = "sandwich", engine_args = args), class = "medfit_error_mlmvs_se_type")
})

test_that("the Satterthwaite statistic is invariant to row order, column order, statement order and rescaling", {
  d <- vs_data()
  base <- generics::glance(fit_sem(vs_models$over, d, estimator = "MLMVS"))
  same <- function(fit, tol = 1e-6) {
    g <- generics::glance(fit)
    abs(g$scaling_factor - base$scaling_factor) < tol && abs(g$df_scaled - base$df_scaled) < tol &&
      abs(g$chisq_scaled - base$chisq_scaled) < tol * 10 && abs(g$p_value_scaled - base$p_value_scaled) < tol
  }
  set.seed(5)
  expect_true(same(fit_sem(vs_models$over, d[sample(nrow(d)), ], estimator = "MLMVS")))
  expect_true(same(fit_sem(vs_models$over, d[, c("y", "m2", "z", "x", "m1")], estimator = "MLMVS")))
  expect_true(same(fit_sem("y ~ m1 + m2\nm2 ~ x\nm1 ~ x", d, estimator = "MLMVS")))
  r <- d
  r$x <- r$x * 3
  r$y <- r$y * 10
  expect_true(same(fit_sem(vs_models$over, r, estimator = "MLMVS")))
  base_free <- generics::glance(fit_sem(vs_models$over, d, estimator = "MLMVS", fixed_x = FALSE))
  g <- generics::glance(fit_sem(vs_models$over, r, estimator = "MLMVS", fixed_x = FALSE))
  expect_equal(g$scaling_factor, base_free$scaling_factor, tolerance = 1e-6)
  expect_equal(g$df_scaled, base_free$df_scaled, tolerance = 1e-6)
  expect_equal(g$chisq_scaled, base_free$chisq_scaled, tolerance = 1e-6)
})

# S3 limit checks. At df = 1, U Gamma has one nonzero eigenvalue, so t2 = t1^2: df* = 1 = df, the Satterthwaite
# factor is t1 = the Satorra-Bentler factor, and the scaled-and-shifted pair is a = 1 / t1, b = 0. All three scaled
# statistics coincide (to rounding, not bit for bit: they sum the same eigenvalues in different orders).
test_that("at df = 1 MLMVS equals MLM and MLMV; under multivariate normality factor and df* approach 1 and df", {
  d <- vs_data()
  for (fx in c(TRUE, FALSE)) {
    f1 <- fit_sem("m1 ~ x\ny ~ m1", d, estimator = "MLMVS", fixed_x = fx)
    expect_identical(f1@df, 1)
    g <- generics::glance(f1)
    gm <- generics::glance(fit_sem("m1 ~ x\ny ~ m1", d, estimator = "MLM", fixed_x = fx))
    gv <- generics::glance(fit_sem("m1 ~ x\ny ~ m1", d, estimator = "MLMV", fixed_x = fx))
    expect_equal(g$df_scaled, 1, tolerance = 1e-10)
    for (col in c("scaling_factor", "chisq_scaled", "p_value_scaled")) {
      expect_equal(g[[col]], gm[[col]], tolerance = 1e-10, info = paste("MLM", col, fx))
      expect_equal(g[[col]], gv[[col]], tolerance = 1e-10, info = paste("MLMV", col, fx))
    }
    expect_equal(gv$shift_parameter, 0, tolerance = 1e-10)
  }
  # a large normal sample from the fitted model (so it is not misspecified): the sample fourth moments approach the
  # normal-theory ones, so every U Gamma eigenvalue is near 1
  set.seed(99)
  n <- 40000
  x <- stats::rnorm(n)
  m1 <- 0.5 * x + stats::rnorm(n)
  m2 <- 0.3 * x + stats::rnorm(n)
  y <- 0.4 * m1 + 0.3 * m2 + stats::rnorm(n)
  g <- generics::glance(fit_sem(vs_models$over, data.frame(x = x, m1 = m1, m2 = m2, y = y, z = stats::rnorm(n)),
                                estimator = "MLMVS"))
  expect_equal(g$scaling_factor, 1, tolerance = 0.02)
  expect_equal(g$df_scaled, g$df, tolerance = 0.02)
  # and on the skewed data the same quantities are far from those limits
  gs <- generics::glance(fit_sem(vs_models$over, vs_data(), estimator = "MLMVS"))
  expect_gt(abs(gs$scaling_factor - 1), 0.05)
})

# A hand check that shares no code with the engine: the model x -> (m1, m2) -> y with df = 2 (so U Gamma has several
# nonzero eigenvalues and tr(U Gamma)^2 differs from tr((U Gamma)^2)). Explicit moments, a central-difference Jacobian,
# the duplication matrix with a Kronecker weight, the sample fourth-moment matrix straight from the data (the
# fixed-regressor form for fixed_x = TRUE), and t1, t2 from the EIGENVALUES of U Gamma.
vs_hand <- function(d, fit, fixed_x) {
  y <- as.matrix(d[, c("x", "m1", "m2", "y")])
  n <- nrow(y)
  p <- 4L
  idx <- which(lower.tri(diag(p), diag = TRUE), arr.ind = TRUE)
  th <- coef(fit)
  free <- c("m1~x", "m2~x", "y~m1", "y~m2", "m1~~m1", "m2~~m2", "y~~y", "m1~1", "m2~1", "y~1",
            if (!fixed_x) c("x~~x", "x~1"))
  sx <- if (fixed_x) mean((y[, 1] - mean(y[, 1]))^2) else NA
  mx <- if (fixed_x) mean(y[, 1]) else NA
  mom <- function(v) {
    sxx <- if (fixed_x) sx else v[["x~~x"]]
    mxx <- if (fixed_x) mx else v[["x~1"]]
    # variables x, m1, m2, y: m1 = a1 x + e1, m2 = a2 x + e2, y = b1 m1 + b2 m2 + e3 (m1 and m2 uncorrelated residuals)
    a1 <- v[["m1~x"]]
    a2 <- v[["m2~x"]]
    b1 <- v[["y~m1"]]
    b2 <- v[["y~m2"]]
    c11 <- a1^2 * sxx + v[["m1~~m1"]]
    c22 <- a2^2 * sxx + v[["m2~~m2"]]
    c12 <- a1 * a2 * sxx
    s <- matrix(0, 4, 4)
    s[1, 1] <- sxx
    s[1, 2] <- s[2, 1] <- a1 * sxx
    s[1, 3] <- s[3, 1] <- a2 * sxx
    s[2, 2] <- c11
    s[3, 3] <- c22
    s[2, 3] <- s[3, 2] <- c12
    s[1, 4] <- s[4, 1] <- b1 * a1 * sxx + b2 * a2 * sxx
    s[2, 4] <- s[4, 2] <- b1 * c11 + b2 * c12
    s[3, 4] <- s[4, 3] <- b1 * c12 + b2 * c22
    s[4, 4] <- b1^2 * c11 + 2 * b1 * b2 * c12 + b2^2 * c22 + v[["y~~y"]]
    m1m <- v[["m1~1"]] + a1 * mxx
    m2m <- v[["m2~1"]] + a2 * mxx
    c(mxx, m1m, m2m, v[["y~1"]] + b1 * m1m + b2 * m2m, s[idx])
  }
  v0 <- th[free]
  jac <- vapply(seq_along(v0), function(k) {
    h <- 1e-6 * max(abs(v0[[k]]), 1)
    up <- dn <- v0
    up[[k]] <- up[[k]] + h
    dn[[k]] <- dn[[k]] - h
    (mom(up) - mom(dn)) / (2 * h)
  }, numeric(p + nrow(idx)))
  sigma <- matrix(0, p, p)
  sigma[idx] <- mom(v0)[-(1:p)]
  sigma <- sigma + t(sigma) - diag(diag(sigma))
  si <- solve(sigma)
  dup <- matrix(0, p * p, nrow(idx))
  for (k in seq_len(nrow(idx))) {
    dup[(idx[k, 2] - 1) * p + idx[k, 1], k] <- 1
    dup[(idx[k, 1] - 1) * p + idx[k, 2], k] <- 1
  }
  w <- matrix(0, p + nrow(idx), p + nrow(idx))
  w[1:p, 1:p] <- si
  w[-(1:p), -(1:p)] <- 0.5 * t(dup) %*% kronecker(si, si) %*% dup
  g_of <- function(v) {
    dd <- sweep(v, 2, colMeans(v))
    cbind(v, dd[, idx[, 1]] * dd[, idx[, 2]])
  }
  g <- g_of(y)
  if (fixed_x) {
    yhat <- y
    yhat[, 2:4] <- stats::lm.fit(cbind(1, y[, 1]), y[, 2:4])$fitted.values
    g <- g - g_of(yhat)
  }
  gam <- crossprod(sweep(g, 2, colMeans(g))) / n
  keep <- if (fixed_x) !(c(TRUE, FALSE, FALSE, FALSE, idx[, 1] == 1 & idx[, 2] == 1)) else rep(TRUE, p + nrow(idx))
  w <- w[keep, keep]
  gam <- gam[keep, keep]
  jac <- jac[keep, ]
  e <- t(jac) %*% w %*% jac
  u <- w - w %*% jac %*% solve(e) %*% t(jac) %*% w
  df <- sum(keep) - length(free)
  eig <- Re(eigen(u %*% gam, only.values = TRUE)$values)
  t1 <- sum(eig)
  t2 <- sum(eig^2)
  list(df = df, df_star = t1^2 / t2, factor = t2 / t1, tr1 = t1, tr2 = t2)
}


test_that("MLMVS equals a hand check of df*, the factor, the statistic and the p-value (eigenvalues of U Gamma)", {
  set.seed(311)
  n <- 220
  x <- stats::rexp(n) - 1
  m1 <- 0.5 * x + stats::rexp(n) - 1
  m2 <- -0.3 * x + stats::rt(n, 5)
  d <- data.frame(x = x, m1 = m1, m2 = m2, y = 0.4 * m1 + 0.3 * m2 + stats::rexp(n) - 1 + 0.3 * (x^2 - 1))
  m <- "m1 ~ x\nm2 ~ x\ny ~ m1 + m2"
  for (fx in c(TRUE, FALSE)) {
    fit <- fit_sem(m, d, estimator = "MLMVS", fixed_x = fx)
    hand <- vs_hand(d, fit, fx)
    g <- generics::glance(fit)
    info <- paste("fixed_x =", fx)
    expect_equal(g$df, hand$df, info = info)
    expect_equal(g$df_scaled, hand$df_star, tolerance = 1e-6, info = info)
    expect_equal(g$scaling_factor, hand$factor, tolerance = 1e-6, info = info)
    expect_equal(g$chisq_scaled, g$chisq / hand$factor, tolerance = 1e-6, info = info)
    expect_equal(g$p_value_scaled, stats::pchisq(g$chisq / hand$factor, hand$df_star, lower.tail = FALSE),
                 tolerance = 1e-6, info = info)
    # the model is overidentified by more than one degree of freedom, df* is fractional and tr((U Gamma)^2) is not
    # tr(U Gamma)^2 (so the statistic is not Satorra-Bentler's)
    expect_gt(hand$df, 1)
    expect_gt(abs(hand$tr1^2 - hand$tr2) / hand$tr2, 0.02)
    expect_gt(abs(hand$df_star - round(hand$df_star)), 0.005)
  }
})

# ---- planted defects: each wrong construction must fail the lavaan comparison it is a plausible slip for ----
vs_over_ref <- function(fx = TRUE, d = vs_data()) vs_lavaan(vs_models$over, d, fx)

# the MLMVS fit of the `over` model with `.sem_mlmvs_record()` replaced by a mutated copy
vs_with_record <- function(bad_record, d = vs_data(), fx = TRUE) {
  testthat::local_mocked_bindings(.sem_mlmvs_record = bad_record, .env = parent.frame())
  fit_sem(vs_models$over, d, estimator = "MLMVS", fixed_x = fx)
}

# the mutant must change the function (a pattern that no longer matches fails inside sem_mutate), and the oracle must
# agree before the mutation and disagree after it
vs_caught <- function(pattern, replacement, gap = NULL, min_gap = 1e-4, mutate = NULL) {
  testthat::skip_if_not_installed("lavaan")
  ref <- vs_over_ref()
  testthat::expect_true(vs_agrees(fit_sem(vs_models$over, vs_data(), estimator = "MLMVS"), ref))
  bad <- vs_with_record(mutate(medfit:::.sem_mlmvs_record, pattern, replacement), fx = TRUE)
  testthat::expect_false(vs_agrees(bad, ref))
  if (!is.null(gap)) testthat::expect_gt(unname(vs_gaps(bad, ref)[[gap]]), min_gap)
  invisible(bad)
}

test_that("planted defect: the scaled-and-shifted form a T + b in place of T / factor fails the lavaan comparison", {
  vs_caught("mlmvs$chisq_scaled <- chisq/mlmvs$scaling_factor",
            "mlmvs$chisq_scaled <- sqrt(df/trace_ug2) * chisq + (df - sqrt(df/trace_ug2) * trace_ug)", "scaled",
            mutate = sem_mutate)
})

test_that("planted defect: the Satorra-Bentler factor and integer df in place of the Satterthwaite pair fails", {
  vs_caught("df_scaled <- trace_ug^2/trace_ug2", "df_scaled <- df", "df_scaled", mutate = sem_mutate)
})

test_that("planted defect: df* rounded to an integer fails the lavaan comparison (the scaled df and the p-value)", {
  bad <- vs_caught("df_scaled <- trace_ug^2/trace_ug2", "df_scaled <- round(trace_ug^2/trace_ug2)", "df_scaled", 5e-3,
                   mutate = sem_mutate)
  expect_identical(generics::glance(bad)$df_scaled, round(generics::glance(bad)$df_scaled))
})

test_that("planted defect: the p-value on the integer df fails the lavaan comparison", {
  vs_caught("df = df_scaled, lower.tail = FALSE", "df = df, lower.tail = FALSE", "p", 1e-5, mutate = sem_mutate)
})

test_that("planted defect: the factor inverted (df* / t1 in place of t1 / df*) fails the lavaan comparison", {
  vs_caught("mlmvs$scaling_factor <- trace_ug/df_scaled", "mlmvs$scaling_factor <- df_scaled/trace_ug", "factor",
            mutate = sem_mutate)
})

test_that("planted defect: tr(U Gamma)^2 in place of tr((U Gamma)^2) fails the lavaan comparison", {
  vs_caught("trace_ug2 <- sum(ug * t(ug))", "trace_ug2 <- trace_ug^2", "df_scaled", mutate = sem_mutate)
})

test_that("planted defect: the scaled statistic left at the plain chi-square fails the lavaan comparison", {
  vs_caught("mlmvs$chisq_scaled <- chisq/mlmvs$scaling_factor", "mlmvs$chisq_scaled <- chisq", "scaled",
            mutate = sem_mutate)
})

test_that("planted defects: a normal-theory Gamma (factor 1) and fixed.x by dropping rows both fail", {
  skip_if_not_installed("lavaan")
  d <- vs_data()
  ref <- vs_over_ref()
  orig <- medfit:::.sem_mlm_parts
  testthat::local_mocked_bindings(
    .sem_mlm_parts = function(...) {
      pt <- orig(...)
      pt$gamma <- solve(pt$w)
      pt
    }
  )
  bad <- fit_sem(vs_models$over, d, estimator = "MLMVS")
  expect_false(vs_agrees(bad, ref))
  expect_equal(generics::glance(bad)$chisq_scaled, generics::glance(bad)$chisq, tolerance = 1e-6)
  expect_equal(generics::glance(bad)$df_scaled, generics::glance(bad)$df, tolerance = 1e-6)
  og <- medfit:::.sem_mlm_gamma
  testthat::local_mocked_bindings(.sem_mlm_parts = orig,
                                  .sem_mlm_gamma = function(x, fixed = integer()) og(x, integer()))
  expect_false(vs_agrees(fit_sem(vs_models$over, d, estimator = "MLMVS", fixed_x = TRUE), ref))
})

test_that("planted defect: the fixed-set refusal removed lets a partial fixed_x through (the test catches it)", {
  d <- vs_data()
  bad <- sem_mutate(medfit:::.sem_mlm_check_fixed_x, "length(fixed_set) &&", "FALSE &&")
  testthat::local_mocked_bindings(.sem_mlm_check_fixed_x = bad)
  # the wrong scaling this lets through may be flagged degenerate (a classed warning); the fit still returns
  res <- tryCatch(suppressWarnings(fit_sem("m1 ~ x + z\ny ~ m1 + x", d, estimator = "MLMVS", fixed_x = "x"),
                                   classes = "medfit_warning_mlfamily_degenerate"), error = identity)
  expect_false(inherits(res, "medfit_error_mlmvs_fixed_x"))
  # the bypass must give a fit, not an unrelated error that the refusal assertion would also accept
  expect_s3_class(res, "medfit::SEMFit")
})

test_that("planted defect: the fixed-set refusal raising the MLMV class for MLMVS is caught by the class check", {
  d <- vs_data()
  bad <- sem_mutate(medfit:::.sem_mlm_check_fixed_x, ".sem_mlmvs_abort", ".sem_mlmv_abort")
  testthat::local_mocked_bindings(.sem_mlm_check_fixed_x = bad)
  err <- tryCatch(fit_sem("m1 ~ x + z\ny ~ m1 + x", d, estimator = "MLMVS", fixed_x = "x"), error = identity)
  expect_false(inherits(err, "medfit_error_mlmvs_fixed_x"))
})

test_that("planted defect: the information refusal removed lets MLMVS + information through", {
  d <- vs_data()
  bad <- sem_mutate(medfit:::.sem_mlmvs_guard, "if (!info_unset) {", "if (FALSE) {")
  testthat::local_mocked_bindings(.sem_mlmvs_guard = bad)
  res <- tryCatch(suppressWarnings(fit_sem(vs_models$over, d, estimator = "MLMVS", information = "observed")),
                  error = identity)
  expect_false(inherits(res, "medfit_error_mlmvs"))
})

test_that("a degenerate fourth-moment projection: lavaan 0.7-3 and medfit both give NA (PR #625 review)", {
  skip_if_not_installed("lavaan")
  set.seed(8)
  d <- data.frame(x = rep(0:1, 100))
  d$y <- 0.4 * d$x + stats::rt(200, 5)
  m <- "y ~ x\nx ~~ 0.3*x"
  l <- lavaan::sem(m, d, estimator = "MLMVS", fixed.x = FALSE, meanstructure = TRUE)
  expect_true(is.na(lavaan::lavInspect(l, "test")$mean.var.adjusted$stat))
  expect_true(is.na(lavaan::lavInspect(l, "test")$mean.var.adjusted$pvalue))
  f <- suppressWarnings(fit_sem(m, d, estimator = "MLMVS", fixed_x = FALSE, n_starts = 1),
                        classes = "medfit_warning_mlfamily_degenerate")
  g <- generics::glance(f)
  expect_true(is.na(g$chisq_scaled) && is.na(g$p_value_scaled) && is.na(g$df_scaled) && is.na(g$scaling_factor))
  expect_equal(g$chisq, lavaan::fitMeasures(l, "chisq")[[1]], tolerance = 1e-4)
})
