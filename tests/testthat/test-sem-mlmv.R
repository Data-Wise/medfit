# estimator = "MLMV" (plan M3, planning/PLAN-partial-rows-in-scope-parity-2026-12-07.md): the ML estimates, the same
# robust.sem standard errors as MLM, and the scaled-and-shifted statistic a T + b with a = sqrt(df / tr((U Gamma)^2)),
# b = df - a tr(U Gamma), as lavaan's estimator = "MLMV" (scaling.factor 1 / a, shift.parameter b, df unchanged). It
# needs no solver of its own: only the pieces of MLM (W, D, Gamma) and the trace of the square. Oracle: lavaan 0.7-3 at
# 1e-5 on skewed, heavy-tailed data, an independent hand check of a, b and the statistic from the eigenvalues of
# U Gamma, and planted defects each of which must fail the comparison.

skip_unless_local()  # local-only tier (CLAUDE.md): about 2 to 6 s, so not in the hosted smoke subset

mv_data <- function(n = 400, seed = 20261125) {
  set.seed(seed)
  x <- stats::rexp(n) - 1
  m1 <- 0.5 * x + stats::rexp(n) - 1
  m2 <- 0.3 * x + 0.2 * m1 + (stats::rchisq(n, 2) - 2) / 2
  y <- 0.4 * m1 + 0.3 * m2 + 0.1 * x + (stats::rexp(n) - 1) * (1 + 0.5 * abs(x))
  data.frame(x = x, m1 = m1, m2 = m2, y = y, z = stats::rnorm(n))
}

# t(3) errors and a skewed exposure: the scaled-and-shifted statistic is far from the Satorra-Bentler one here.
mv_heavy_data <- function(n = 400, seed = 7311) {
  set.seed(seed)
  x <- stats::rexp(n) - 1
  m1 <- 0.5 * x + stats::rt(n, 3)
  m2 <- 0.3 * x + 0.2 * m1 + stats::rt(n, 3) * (1 + 0.5 * abs(x))
  y <- 0.4 * m1 + 0.3 * m2 + 0.1 * x + stats::rt(n, 3)
  data.frame(x = x, m1 = m1, m2 = m2, y = y, z = stats::rnorm(n))
}

mv_latent_data <- function(n = 400, seed = 7) {
  set.seed(seed)
  f <- stats::rexp(n) - 1
  d <- data.frame(y1 = f + stats::rexp(n) - 1, y2 = 0.8 * f + stats::rexp(n) - 1, y3 = 1.1 * f + stats::rexp(n) - 1,
                  x = stats::rnorm(n))
  d$y1 <- d$y1 + 0.3 * d$x
  d
}

mv_models <- list(
  over = "m1 ~ x\nm2 ~ x\ny ~ m1 + m2",
  chain = "m1 ~ x\nm2 ~ m1 + x\ny ~ m2",
  cov = "m1 ~ x + z\nm2 ~ x\ny ~ m1 + m2 + z",
  equal = "m1 ~ a*x\nm2 ~ a*x\ny ~ m1 + m2",
  eqrow = "m1 ~ a*x\nm2 ~ c*x\ny ~ m1 + m2\na == c"
)
mv_latent_model <- "f =~ y1 + y2 + y3\nf ~ x"

mv_lavaan <- function(model, d, fixed_x, meanstructure = TRUE, estimator = "MLMV") {
  suppressWarnings(lavaan::sem(model, d, estimator = estimator, fixed.x = fixed_x, meanstructure = meanstructure))
}

# Largest absolute gap between the fit's standard errors (or estimates) and lavaan's, matched by parameter name
# (lavaan lists a shared label once per occurrence; the fit lists it once).
mv_gap <- function(fit, ref, what = c("se", "est")) {
  what <- match.arg(what)
  keep <- !duplicated(names(lavaan::coef(ref)))
  ref_v <- if (what == "se") sqrt(diag(lavaan::vcov(ref))) else lavaan::coef(ref)
  ref_v <- ref_v[keep]
  fit_v <- if (what == "se") sqrt(diag(vcov(fit))) else coef(fit)
  if (!setequal(names(fit_v), names(ref_v)) || length(fit_v) != length(ref_v)) return(Inf)
  max(abs(unname(fit_v[names(ref_v)]) - unname(ref_v)))
}

# The gaps to lavaan's MLMV: estimates, standard errors, scaling factor (1 / a), shift (b), scaled statistic (relative
# to max(1, lavaan's): lavaan stops its optimizer about 1e-6 from the optimum), its p-value, the plain chi-square and
# df.
mv_gaps <- function(fit, ref) {
  g <- generics::glance(fit)
  fm <- lavaan::fitMeasures(ref, c("chisq", "df", "chisq.scaled", "chisq.scaling.factor", "pvalue.scaled"))
  shift <- lavaan::lavInspect(ref, "test")$scaled.shifted$shift.parameter
  c(est = mv_gap(fit, ref, "est"), se = mv_gap(fit, ref, "se"),
    factor = abs(g$scaling_factor - fm[["chisq.scaling.factor"]]), shift = abs(g$shift_parameter - shift),
    scaled = abs(g$chisq_scaled - fm[["chisq.scaled"]]) / max(1, fm[["chisq.scaled"]]),
    p = abs(g$p_value_scaled - fm[["pvalue.scaled"]]),
    chisq = abs(g$chisq - fm[["chisq"]]) / max(1, fm[["chisq"]]), df = abs(g$df - fm[["df"]]))
}

mv_agrees <- function(fit, ref, tol = 1e-5) {
  gp <- mv_gaps(fit, ref)
  isTRUE(all(is.finite(gp))) && all(gp < tol)
}

mv_info <- function(gp, label) {
  sprintf("%s: %s", label, paste(names(gp), signif(gp, 2), collapse = ", "))
}

test_that("MLMV equals lavaan's MLMV on the five gate cells, an == row and fixed_x TRUE/FALSE (1e-5)", {
  skip_if_not_installed("lavaan")
  d <- mv_data()
  cells <- c(lapply(mv_models, function(m) list(m = m, d = d)),
             list(latent = list(m = mv_latent_model, d = mv_latent_data())))
  for (nm in names(cells)) {
    for (fx in c(TRUE, FALSE)) {
      fit <- fit_sem(cells[[nm]]$m, cells[[nm]]$d, estimator = "MLMV", fixed_x = fx)
      gp <- mv_gaps(fit, mv_lavaan(cells[[nm]]$m, cells[[nm]]$d, fx))
      expect_true(isTRUE(all(is.finite(gp))) && all(gp < 1e-5), info = mv_info(gp, paste(nm, "fixed_x =", fx)))
    }
  }
})

test_that("MLMV equals lavaan's MLMV without a mean structure and on heavy-tailed data", {
  skip_if_not_installed("lavaan")
  d <- mv_data()
  for (nm in c("over", "equal")) {
    for (fx in c(TRUE, FALSE)) {
      fit <- fit_sem(mv_models[[nm]], d, estimator = "MLMV", fixed_x = fx, meanstructure = FALSE)
      gp <- mv_gaps(fit, mv_lavaan(mv_models[[nm]], d, fx, meanstructure = FALSE))
      expect_true(isTRUE(all(is.finite(gp))) && all(gp < 1e-5),
                  info = mv_info(gp, paste(nm, "ms FALSE, fixed_x =", fx)))
    }
  }
  h <- mv_heavy_data()
  for (fx in c(TRUE, FALSE)) {
    fit <- fit_sem(mv_models$over, h, estimator = "MLMV", fixed_x = fx)
    expect_true(mv_agrees(fit, mv_lavaan(mv_models$over, h, fx)), info = paste("heavy, fixed_x =", fx))
  }
})

test_that("MLMV is not MLM: the statistic and its p-value differ by more than the tolerance in several cells", {
  d <- mv_data()
  h <- mv_heavy_data()
  gaps <- c()
  for (cell in list(list(mv_models$over, d, TRUE), list(mv_models$chain, d, FALSE), list(mv_models$over, h, TRUE),
                    list(mv_models$over, h, FALSE), list(mv_models$cov, d, FALSE))) {
    a <- generics::glance(fit_sem(cell[[1L]], cell[[2L]], estimator = "MLMV", fixed_x = cell[[3L]]))
    b <- generics::glance(fit_sem(cell[[1L]], cell[[2L]], estimator = "MLM", fixed_x = cell[[3L]]))
    gaps <- rbind(gaps, c(stat = abs(a$chisq_scaled - b$chisq_scaled), p = abs(a$p_value_scaled - b$p_value_scaled)))
  }
  # a swap of the MLM statistic for the MLMV one (or the reverse) fails a 1e-5 comparison in every cell
  expect_true(all(gaps[, "stat"] > 1e-2))
  expect_gt(max(gaps[, "stat"]), 0.3)
  expect_true(all(gaps[, "p"] > 1e-5))
  expect_gt(max(gaps[, "p"]), 5e-4)
})

test_that("MLMV keeps the ML estimates and the MLM standard errors bit for bit, and adds the scaled columns", {
  d <- mv_data()
  for (m in c(mv_models$over, mv_models$equal)) {
    ml <- fit_sem(m, d)
    mlmv <- fit_sem(m, d, estimator = "MLMV")
    mlm <- fit_sem(m, d, estimator = "MLM")
    expect_identical(mlmv@theta, ml@theta)
    expect_identical(mlmv@f, ml@f)
    expect_identical(mlmv@df, ml@df)
    expect_identical(mlmv@vcov, mlm@vcov)
    expect_identical(mlmv@information, "expected")
    expect_identical(mlmv@diagnostics$estimator, "MLMV")
    gl_ml <- generics::glance(ml)
    gl <- generics::glance(mlmv)
    extra <- c("chisq_scaled", "scaling_factor", "p_value_scaled", "shift_parameter")
    expect_identical(names(gl), append(names(gl_ml), extra, after = match("p_value", names(gl_ml))))
    expect_identical(as.data.frame(gl)[names(gl_ml)], as.data.frame(gl_ml))
    expect_identical(stats::logLik(mlmv), stats::logLik(ml))
    # the shift column is MLMV's alone: ML, MLF, MLR and MLM fits do not have it
    for (est in c("MLR", "MLF", "MLM")) {
      expect_false("shift_parameter" %in% names(generics::glance(fit_sem(m, d, estimator = est))))
    }
  }
  shown <- utils::capture.output(print(summary(fit_sem(mv_models$over, d, estimator = "MLMV"))))
  expect_match(paste(shown, collapse = "\n"), "robust (Satorra-Bentler, MLMV)", fixed = TRUE)
})

test_that("a saturated model has df 0: the scaled statistic is the plain one, factor, shift and p are NA", {
  g <- generics::glance(fit_sem("m1 ~ x\ny ~ m1 + x", mv_data(), estimator = "MLMV"))
  expect_identical(g$df, 0)
  expect_identical(g$chisq_scaled, g$chisq)
  expect_true(all(is.na(c(g$scaling_factor, g$shift_parameter, g$p_value_scaled))))
})

test_that("MLMV refuses what it has no oracle for, with classed errors that recommend only options that work", {
  d <- mv_data()
  m <- mv_models$over
  fail <- function(..., class) expect_error(fit_sem(m, d, estimator = "MLMV", ...), class = class)
  fail(information = "expected", class = "medfit_error_mlmv_information")
  fail(information = "observed", class = "medfit_error_mlmv")
  fail(se_type = "sandwich", class = "medfit_error_mlmv_se_type")
  fail(se_type = "sandwich", class = "medfit_error_mlmv")
  expect_error(fit_sem(m, d, estimator = "MLMV", se_type = "sandwich"), "estimator = \"MLR\"", fixed = TRUE)
  fail(weights = rep(1, nrow(d)), class = "medfit_error_mlmv_weights")
  fail(missing = "fiml", class = "medfit_error_mlmv_missing")
  d$id <- rep(1:40, each = 10)
  expect_error(fit_sem("level: 1\nm1 ~ x\nlevel: 2\nm1 ~ z", d, estimator = "MLMV", cluster = "id"),
               class = "medfit_error_mlmv_twolevel")
  expect_error(fit_sem("m1 ~ a*x\ny ~ b*m1 + cp*x\ncp == a*b", d, estimator = "MLMV"),
               class = "medfit_error_mlmv_constraints")
  expect_error(fit_sem("m1 ~ a*x\ny ~ b*m1 + x\na*b > 0.1", d, estimator = "MLMV"),
               class = "medfit_error_mlmv_constraints")
  b <- data.frame(x = stats::rnorm(200))
  b$y <- 0.01 * b$x + stats::rnorm(200)
  expect_error(fit_sem("y ~ x\ny ~~ lower(1.5)*y", b, estimator = "MLMV"), class = "medfit_error_mlmv_bounds")
  expect_error(fit_sem(m, d, estimator = "WLSMV"), class = "medfit_error_estimator")
  expect_error(fit_sem(m, d, estimator = "mlmv"), class = "medfit_error_estimator")
  expect_error(fit_sem(m, d, estimator = "WLSMV"), "MLMV", fixed = TRUE)
})

test_that("each refusal belongs to its own estimator's class family and no other", {
  d <- mv_data()
  for (est in c("MLR", "MLF", "MLM", "MLMV")) {
    err <- tryCatch(fit_sem(mv_models$over, d, estimator = est, weights = rep(1, nrow(d))), error = identity)
    expect_s3_class(err, paste0("medfit_error_", tolower(est), "_weights"))
    for (o in setdiff(c("mlr", "mlf", "mlm", "mlmv"), tolower(est))) {
      expect_false(inherits(err, paste0("medfit_error_", o)))
    }
  }
})

test_that("MLMV runs a recursive fixed_x subset and refuses a latent or nonrecursive one", {
  d <- mv_data()
  m <- "m1 ~ x + z\ny ~ m1 + x"
  expect_true(is.finite(generics::glance(fit_sem(m, d, estimator = "MLMV", fixed_x = "x"))$scaling_factor))
  pd <- pfx_data()
  for (model in c(pfx_latent, pfx_nonrec)) {
    expect_error(fit_sem(model, pd, estimator = "MLMV", fixed_x = "x"), class = "medfit_error_mlmv_fixed_x")
    expect_error(fit_sem(model, pd, estimator = "MLMV", fixed_x = "x"), class = "medfit_error_mlmv")
    err <- tryCatch(fit_sem(model, pd, estimator = "MLMV", fixed_x = "x"), error = identity)
    expect_match(conditionMessage(err), "estimator = \"MLMV\"", fixed = TRUE)
    expect_match(conditionMessage(err), "estimator = \"ML\"", fixed = TRUE)
    expect_false(inherits(err, "medfit_error_mlm"))
  }
  expect_error(suppressMessages(fit_sem(paste0(pfx_latent, "\nz ~~ z"), pd, estimator = "MLMV")),
               class = "medfit_error_mlmv_fixed_x")
  for (fx in list(TRUE, FALSE, c("x", "z"), c("z", "x"))) {
    fit <- fit_sem(m, d, estimator = "MLMV", fixed_x = fx)
    expect_true(is.finite(generics::glance(fit)$scaling_factor), info = paste(fx, collapse = ","))
  }
  single <- fit_sem(mv_models$over, d, estimator = "MLMV", fixed_x = "x")
  expect_true(is.finite(generics::glance(single)$shift_parameter))
})

test_that("a product of an endogenous variable is refused for MLMV, advice recommends MLR", {
  d <- mv_data()
  err <- tryCatch(fit_sem("m1 ~ x\ny ~ m1 + x + x:m1", d, estimator = "MLMV"), error = identity)
  expect_s3_class(err, "medfit_error_mlmv_product")
  expect_s3_class(err, "medfit_error_mlmv")
  expect_s3_class(err, "medfit_error_product")
  expect_false(inherits(err, "medfit_error_mlm"))
  msg <- conditionMessage(err)
  expect_match(msg, "estimator = \"MLMV\"", fixed = TRUE)
  expect_match(msg, "estimator = \"MLR\"", fixed = TRUE)
  expect_false(grepl("se_type", msg, fixed = TRUE))
})

test_that("MLMV with a restricted exogenous block and a product: the test is NA with advice to use MLR", {
  d <- mv_data()
  msgs <- character()
  fit <- withCallingHandlers(
    suppressMessages(fit_sem("m1 ~ x + z + x:z\ny ~ m1\nx ~~ 0.5*z", d, estimator = "MLMV", fixed_x = FALSE)),
    warning = function(w) {
      msgs <<- c(msgs, conditionMessage(w))
      invokeRestart("muffleWarning")
    }
  )
  test_msg <- grep("the model test is not valid", msgs, value = TRUE, fixed = TRUE)
  expect_length(test_msg, 1L)
  expect_match(test_msg, "estimator = \"MLMV\"", fixed = TRUE)
  expect_match(test_msg, "estimator = \"MLR\"", fixed = TRUE)
  for (msg in msgs) expect_false(grepl("mlmv\"", msg, fixed = TRUE))
  g <- generics::glance(fit)
  expect_true(all(is.na(c(g$chisq, g$chisq_scaled, g$scaling_factor, g$shift_parameter, g$p_value_scaled))))
  expect_false(is.null(attr(g, "note")))
})

test_that("MLMV on an exogenous product column equals lavaan's MLMV on the same column", {
  skip_if_not_installed("lavaan")
  d <- mv_data()
  d$xz <- d$x * d$z
  for (fx in c(TRUE, FALSE)) {
    fit <- fit_sem("m1 ~ x + z + x:z\ny ~ m1", d, estimator = "MLMV", fixed_x = fx)
    ref <- mv_lavaan("m1 ~ x + z + xz\ny ~ m1", d, fx)
    g <- generics::glance(fit)
    fm <- lavaan::fitMeasures(ref, c("chisq.scaled", "chisq.scaling.factor", "pvalue.scaled"))
    expect_equal(g$scaling_factor, fm[["chisq.scaling.factor"]], tolerance = 1e-6)
    expect_equal(g$chisq_scaled, fm[["chisq.scaled"]], tolerance = 1e-5)
    expect_equal(g$p_value_scaled, fm[["pvalue.scaled"]], tolerance = 1e-5)
  }
})

test_that("fit_mediation(engine = 'sem') forwards estimator = 'MLMV' and refuses se_type = 'sandwich' with it", {
  d <- mv_data()
  args <- list(estimator = "MLMV", outcome = "y")
  m <- "m1 ~ x\ny ~ m1 + x"
  fm <- fit_mediation(model = m, data = d, treatment = "x", mediator = "m1", engine = "sem", engine_args = args)
  direct <- extract_mediation(fit_sem(m, d, estimator = "MLMV"), treatment = "x", mediator = "m1", outcome = "y")
  expect_equal(fm@vcov, direct@vcov, tolerance = 0)
  mlm <- fit_mediation(model = m, data = d, treatment = "x", mediator = "m1", engine = "sem",
                       engine_args = list(estimator = "MLM", outcome = "y"))
  expect_equal(fm@vcov, mlm@vcov, tolerance = 0)
  expect_error(fit_mediation(model = m, data = d, treatment = "x", mediator = "m1", engine = "sem",
                             se_type = "sandwich", engine_args = args), class = "medfit_error_mlmv_se_type")
})

test_that("the scaled-and-shifted statistic is invariant to row order, column order, statement order and rescaling", {
  d <- mv_data()
  base <- generics::glance(fit_sem(mv_models$over, d, estimator = "MLMV"))
  same <- function(fit, tol = 1e-6) {
    g <- generics::glance(fit)
    abs(g$scaling_factor - base$scaling_factor) < tol && abs(g$shift_parameter - base$shift_parameter) < tol &&
      abs(g$chisq_scaled - base$chisq_scaled) < tol * 10 && abs(g$p_value_scaled - base$p_value_scaled) < tol
  }
  set.seed(5)
  expect_true(same(fit_sem(mv_models$over, d[sample(nrow(d)), ], estimator = "MLMV")))
  expect_true(same(fit_sem(mv_models$over, d[, c("y", "m2", "z", "x", "m1")], estimator = "MLMV")))
  expect_true(same(fit_sem("y ~ m1 + m2\nm2 ~ x\nm1 ~ x", d, estimator = "MLMV")))
  r <- d
  r$x <- r$x * 3
  r$y <- r$y * 10
  expect_true(same(fit_sem(mv_models$over, r, estimator = "MLMV")))
  base_free <- generics::glance(fit_sem(mv_models$over, d, estimator = "MLMV", fixed_x = FALSE))
  g <- generics::glance(fit_sem(mv_models$over, r, estimator = "MLMV", fixed_x = FALSE))
  expect_equal(g$scaling_factor, base_free$scaling_factor, tolerance = 1e-6)
  expect_equal(g$shift_parameter, base_free$shift_parameter, tolerance = 1e-6)
  expect_equal(g$chisq_scaled, base_free$chisq_scaled, tolerance = 1e-6)
})

# A hand check that shares no code with the engine: the model x -> (m1, m2) -> y with df = 2 (so U Gamma has several
# nonzero eigenvalues and tr(U Gamma)^2 differs from tr((U Gamma)^2)). Explicit moments, a central-difference Jacobian,
# the duplication matrix with a Kronecker weight, the sample fourth-moment matrix straight from the data (the
# fixed-regressor form for fixed_x = TRUE), and a, b from the EIGENVALUES of U Gamma.
mv_hand <- function(d, fit, fixed_x) {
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
  a <- sqrt(df / sum(eig^2))
  list(df = df, a = a, b = df - a * sum(eig), tr1 = sum(eig), tr2 = sum(eig^2))
}

test_that("MLMV equals a hand check of a, b and the statistic from the eigenvalues of U Gamma", {
  set.seed(311)
  n <- 220
  x <- stats::rexp(n) - 1
  m1 <- 0.5 * x + stats::rexp(n) - 1
  m2 <- -0.3 * x + stats::rt(n, 5)
  d <- data.frame(x = x, m1 = m1, m2 = m2, y = 0.4 * m1 + 0.3 * m2 + stats::rexp(n) - 1 + 0.3 * (x^2 - 1))
  m <- "m1 ~ x\nm2 ~ x\ny ~ m1 + m2"
  for (fx in c(TRUE, FALSE)) {
    fit <- fit_sem(m, d, estimator = "MLMV", fixed_x = fx)
    hand <- mv_hand(d, fit, fx)
    g <- generics::glance(fit)
    info <- paste("fixed_x =", fx)
    expect_equal(g$df, hand$df, info = info)
    expect_equal(g$scaling_factor, 1 / hand$a, tolerance = 1e-6, info = info)
    expect_equal(g$shift_parameter, hand$b, tolerance = 1e-6, info = info)
    expect_equal(g$chisq_scaled, hand$a * g$chisq + hand$b, tolerance = 1e-6, info = info)
    expect_equal(g$p_value_scaled, stats::pchisq(hand$a * g$chisq + hand$b, hand$df, lower.tail = FALSE),
                 tolerance = 1e-6, info = info)
    # the model is overidentified by more than one degree of freedom and tr((U Gamma)^2) is not tr(U Gamma)^2
    expect_gt(hand$df, 1)
    expect_gt(abs(hand$tr1^2 - hand$tr2) / hand$tr2, 0.02)
  }
})

# ---- planted defects: each wrong construction must fail the lavaan comparison it is a plausible slip for ----
mv_over_ref <- function(fx = TRUE, d = mv_data()) mv_lavaan(mv_models$over, d, fx)

# the MLMV fit of the `over` model with `.sem_mlmv_record()` replaced by a mutated copy
mv_with_record <- function(bad_record, d = mv_data(), fx = TRUE) {
  testthat::local_mocked_bindings(.sem_mlmv_record = bad_record, .env = parent.frame())
  fit_sem(mv_models$over, d, estimator = "MLMV", fixed_x = fx)
}

test_that("planted defect: a and b swapped fails the lavaan comparison", {
  skip_if_not_installed("lavaan")
  ref <- mv_over_ref()
  expect_true(mv_agrees(fit_sem(mv_models$over, mv_data(), estimator = "MLMV"), ref))
  mutant <- sem_mutate(medfit:::.sem_mlmv_record, "mlmv$chisq_scaled <- scale * chisq + shift",
                       "mlmv$chisq_scaled <- shift * chisq + scale")
  bad <- mv_with_record(mutant)
  expect_false(mv_agrees(bad, ref))
})

test_that("planted defect: the shift b omitted fails the lavaan comparison", {
  skip_if_not_installed("lavaan")
  ref <- mv_over_ref()
  mutant <- sem_mutate(medfit:::.sem_mlmv_record, "mlmv$chisq_scaled <- scale * chisq + shift",
                       "mlmv$chisq_scaled <- scale * chisq")
  bad <- mv_with_record(mutant)
  expect_false(mv_agrees(bad, ref))
  expect_gt(unname(mv_gaps(bad, ref)[["scaled"]]), 1e-3)
})

test_that("planted defect: the p-value on a different df fails the lavaan comparison", {
  skip_if_not_installed("lavaan")
  ref <- mv_over_ref()
  mutant <- sem_mutate(
    medfit:::.sem_mlmv_record,
    "mlmv$p_value_scaled <- stats::pchisq(mlmv$chisq_scaled, df = df, lower.tail = FALSE)",
    "mlmv$p_value_scaled <- stats::pchisq(mlmv$chisq_scaled, df = df * scale, lower.tail = FALSE)"
  )
  bad <- mv_with_record(mutant)
  expect_false(mv_agrees(bad, ref))
  expect_gt(unname(mv_gaps(bad, ref)[["p"]]), 1e-4)
})

test_that("planted defect: tr(U Gamma)^2 in place of tr((U Gamma)^2) fails the lavaan comparison", {
  skip_if_not_installed("lavaan")
  ref <- mv_over_ref()
  mutant <- sem_mutate(medfit:::.sem_mlmv_record, "trace_ug2 <- sum(ug * t(ug))", "trace_ug2 <- trace_ug^2")
  bad <- mv_with_record(mutant)
  expect_false(mv_agrees(bad, ref))
})

test_that("planted defect: the Satorra-Bentler (MLM) statistic in place of the scaled-and-shifted one fails", {
  skip_if_not_installed("lavaan")
  d <- mv_data()
  ref <- mv_over_ref()
  testthat::local_mocked_bindings(
    .sem_mlmv_record = function(fit, model_fit) {
      sb <- medfit:::.sem_mlm_record(fit, model_fit)@diagnostics$mlm
      dg <- fit@diagnostics
      dg$estimator <- "MLMV"
      dg$mlmv <- c(sb, list(shift_parameter = 0))
      fit@diagnostics <- dg
      fit
    }
  )
  bad <- fit_sem(mv_models$over, d, estimator = "MLMV")
  expect_false(mv_agrees(bad, ref))
  expect_gt(unname(mv_gaps(bad, ref)[["scaled"]]), 1e-3)
})

test_that("planted defects: a normal-theory Gamma (a = 1, b = 0) and fixed.x by dropping rows both fail", {
  skip_if_not_installed("lavaan")
  d <- mv_data()
  ref <- mv_over_ref()
  orig <- medfit:::.sem_mlm_parts
  testthat::local_mocked_bindings(
    .sem_mlm_parts = function(...) {
      pt <- orig(...)
      pt$gamma <- solve(pt$w)
      pt
    }
  )
  bad <- fit_sem(mv_models$over, d, estimator = "MLMV")
  expect_false(mv_agrees(bad, ref))
  expect_equal(generics::glance(bad)$chisq_scaled, generics::glance(bad)$chisq, tolerance = 1e-6)
  og <- medfit:::.sem_mlm_gamma
  testthat::local_mocked_bindings(.sem_mlm_parts = orig,
                                  .sem_mlm_gamma = function(x, fixed = integer()) og(x, integer()))
  expect_false(mv_agrees(fit_sem(mv_models$over, d, estimator = "MLMV", fixed_x = TRUE), ref))
})

test_that("planted defect: the fixed-set refusal removed lets a partial fixed_x through (the test catches it)", {
  d <- mv_data()
  bad <- sem_mutate(medfit:::.sem_mlm_check_fixed_x, "length(fixed_set) &&", "FALSE &&")
  testthat::local_mocked_bindings(.sem_mlm_check_fixed_x = bad)
  # the wrong scaling this lets through may be flagged degenerate (a classed warning); the fit still returns
  res <- tryCatch(suppressWarnings(fit_sem("m1 ~ x + z\ny ~ m1 + x", d, estimator = "MLMV", fixed_x = "x"),
                                   classes = "medfit_warning_mlfamily_degenerate"), error = identity)
  expect_false(inherits(res, "medfit_error_mlmv_fixed_x"))
  # the bypass must give a fit, not an unrelated error that the refusal assertion would also accept
  expect_s3_class(res, "medfit::SEMFit")
})

test_that("planted defect: the information refusal removed lets MLMV + information through", {
  d <- mv_data()
  bad <- sem_mutate(medfit:::.sem_mlmv_guard, "if (!info_unset) {", "if (FALSE) {")
  testthat::local_mocked_bindings(.sem_mlmv_guard = bad)
  res <- tryCatch(suppressWarnings(fit_sem(mv_models$over, d, estimator = "MLMV", information = "observed")),
                  error = identity)
  expect_false(inherits(res, "medfit_error_mlmv"))
})
