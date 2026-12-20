# Scale robustness of the mean structure (0.9.0 S2, GRILL G9): with distant means (mean/sd of 100 or more) the
# gate and the information are built in centered coordinates, so the fit is accepted and the standard errors
# match an independent OLS oracle at any location.

scale_data <- function(mu, n = 300, seed = 3) {
  set.seed(seed)
  x <- stats::rnorm(n, mu, 1)
  m <- 0.5 * x + stats::rnorm(n)
  y <- 0.4 * m + 0.2 * x + stats::rnorm(n)
  data.frame(x = x, m = m, y = y)
}
scale_syntax <- "m ~ a*x\ny ~ b*m + cp*x\ny ~ 1"

# ML SE of an OLS coefficient: the OLS SE times sqrt((n - k) / n), k the number of coefficients of the equation.
ols_se <- function(formula, d) {
  fit <- stats::lm(formula, d)
  summary(fit)$coefficients[, 2] * sqrt((nrow(d) - length(stats::coef(fit))) / nrow(d))
}

test_that("fits are accepted with SEs equal to the OLS oracle from mean/sd 0 to 1e5", {
  for (mu in c(0, 1e2, 1e3, 1e5)) {
    d <- scale_data(mu)
    fit <- fit_sem(scale_syntax, d)
    se <- sqrt(diag(fit@vcov))
    expect_true(fit@converged, info = mu)
    expect_false(anyNA(fit@vcov), info = mu)
    om <- ols_se(m ~ x, d)
    oy <- ols_se(y ~ m + x, d)
    expect_equal(unname(se["a"]), unname(om["x"]), tolerance = 1e-3, info = paste("a", mu))
    expect_equal(unname(se["b"]), unname(oy["m"]), tolerance = 1e-3, info = paste("b", mu))
    expect_equal(unname(se["cp"]), unname(oy["x"]), tolerance = 1e-3, info = paste("cp", mu))
    expect_equal(unname(se["y~1"]), unname(oy["(Intercept)"]), tolerance = 1e-3, info = paste("y~1", mu))
    expect_equal(unname(fit@theta["b"]), unname(stats::coef(stats::lm(y ~ m + x, d))["m"]), tolerance = 1e-5,
                 info = mu)
  }
})

test_that("expected information gives the same standard errors at a distant mean", {
  d <- scale_data(1e3)
  obs <- fit_sem(scale_syntax, d)
  exp <- fit_sem(scale_syntax, d, information = "expected")
  expect_false(anyNA(exp@vcov))
  expect_equal(sqrt(diag(exp@vcov)), sqrt(diag(obs@vcov)), tolerance = 1e-3)
})

test_that("a restricted intercept is fitted at a moderate mean, where the restriction is well conditioned", {
  # Regressing through the origin on predictors with large means is nearly collinear whatever the coordinates, so
  # the distant-mean guarantee is for free intercepts; a fixed intercept is checked where it is identified.
  for (mu in c(0, 10)) {
    d <- scale_data(mu)
    fit <- fit_sem("m ~ a*x\ny ~ b*m + cp*x\ny ~ 0*1", d)
    expect_true(fit@converged, info = mu)
    expect_false(anyNA(fit@vcov), info = mu)
    expect_identical(fit@df, 1)
  }
})

test_that("the centered coordinates are an exact affine map", {
  d <- scale_data(50)
  fit <- fit_sem(scale_syntax, d)
  ram <- fit@internals$ram
  smp <- .sem_sample(fit@data, ram)
  ctr <- .sem_center_map(ram, smp)
  phi <- .sem_to_phi(fit@theta, ctr)
  expect_equal(as.vector(ctr$t %*% phi + ctr$c0), unname(fit@theta), tolerance = 1e-10)
  # at the optimum the centered intercepts are about zero, not about the data mean
  expect_lt(max(abs(phi[ram$k_m])), 0.2)
  # the centered Hessian maps back to the plain one, H_theta = T^-T H_phi T^-1 (at moderate scale, where both are
  # accurate)
  h_phi <- .sem_hess_f_phi(fit@theta, ram, smp, ctr)
  h <- .sem_hess_f(fit@theta, ram, smp)
  tinv <- solve(ctr$t)
  expect_lt(max(abs(crossprod(tinv, h_phi %*% tinv) - h)) / max(abs(h)), 1e-4)
  expect_null(.sem_center_map(.sem_ram(c("x", "m"), c("x", "m"), sem_rows(list("m", "x")),
                                       sem_rows(list("x", "x"), list("m", "m"))), smp))
})

test_that("planted defect: a gate without the centered Hessian rejects a fit at mean/sd 100", {
  d <- scale_data(100)
  plain <- sem_mutate(.sem_gate, "ctr <- .sem_center_map(ram, smp)", "ctr <- NULL")
  fit <- fit_sem(scale_syntax, d)
  ram <- fit@internals$ram
  smp <- .sem_sample(fit@data, ram)
  ok <- .sem_gate(fit@theta, 1L, ram, smp, rep(-Inf, ram$q), rep(Inf, ram$q))
  bad <- plain(fit@theta, 1L, ram, smp, rep(-Inf, ram$q), rep(Inf, ram$q))
  expect_true(ok$accepted)
  expect_false(bad$accepted)
  expect_match(bad$reason, "nearly singular")
})

test_that("planted defect: an information without the centered path columns turns SEs to NA at mean/sd 5000", {
  d <- scale_data(5e3)
  fit <- fit_sem(scale_syntax, d)
  ram <- fit@internals$ram
  smp <- .sem_sample(fit@data, ram)
  plain <- .sem_info_observed(fit@theta, ram, smp)
  expect_null(.sem_invert_info(plain))
  ctr <- .sem_center_map(ram, smp)
  expect_false(is.null(.sem_invert_info(.sem_info_observed(fit@theta, ram, smp, ctr))))
})

# ADR numerical conventions, check C2 (plan C2): a metamorphic test on plain ML fits. Shifting every variable by k of
# its own SDs moves only the intercepts and means, so the slopes, the variances and covariances, the SEs of those
# parameters and the chi-square must not change. Fixture: x -> m -> y with the direct path x -> y fixed at zero (df 1,
# so the chi-square is a real number, 30.3 at the base data, not the 0 of a saturated model), n = 300, seed 11, every
# intercept and mean free (`fixed_x = FALSE`), shifts of 1e2, 1e4 and 1e6 SDs. At 1e7 the shipped fit still agrees to
# about 8e-9 in the statistic, so 1e6 leaves the bounds below a margin of 150 or more (measured 2026-12-20: theta
# 1.4e-11, SE 2.8e-12, chi-square 6.2e-10).
shift_fixture <- function(seed = 11, n = 300) {
  set.seed(seed)
  x <- stats::rnorm(n)
  m <- 0.5 * x + stats::rnorm(n)
  y <- 0.4 * m + 0.3 * x + stats::rnorm(n)
  data.frame(x = x, m = m, y = y)
}
shift_syntax <- "m ~ a*x\ny ~ b*m\ny ~ 1"

# Shift each column by k times its own SD.
shift_sd <- function(d, k) {
  as.data.frame(Map(function(v, s) v + k * s, d, lapply(d, stats::sd)))
}

# Largest absolute change, against the base fit, of the non-intercept parameters, their SEs and the chi-square;
# the fit's own error message when it does not run.
shift_report <- function(base, d, k) {
  fit <- tryCatch(fit_sem(shift_syntax, shift_sd(d, k), fixed_x = FALSE), error = function(e) e)
  if (inherits(fit, "error")) {
    return(list(error = conditionMessage(fit)))
  }
  keep <- !grepl("~1$", names(base@theta))
  list(converged = fit@converged, fit = fit,
       theta = max(abs(fit@theta[keep] - base@theta[keep])),
       se = max(abs(sqrt(diag(fit@vcov))[keep] - sqrt(diag(base@vcov))[keep])),
       chisq = abs(glance(fit)$chisq - glance(base)$chisq))
}

test_that("a plain-ML fit gives the same structural results when every variable is shifted by k SDs (ADR C2)", {
  d <- shift_fixture()
  base <- fit_sem(shift_syntax, d, fixed_x = FALSE)
  # non-vacuity of the model: overidentified, a real statistic, free intercepts and means on every variable
  expect_identical(base@df, 1)
  expect_gt(glance(base)$chisq, 10)
  expect_true(all(c("x~1", "m~1", "y~1") %in% names(base@theta)))
  for (k in c(1e2, 1e4, 1e6)) {
    r <- shift_report(base, d, k)
    expect_null(r$error, info = k)
    expect_true(r$converged, info = k)
    # non-vacuity of the shift: the data differ by k SDs and the intercepts and means follow them
    ds <- r$fit@data
    for (v in names(d)) {
      # every column, not only x (QA: with y left unshifted the y~1 movement check below still passed through m)
      expect_equal(mean(ds[[v]]) - mean(d[[v]]), k * stats::sd(d[[v]]), tolerance = 1e-6, info = paste(v, k))
    }
    expect_gt(abs(r$fit@theta[["x~1"]] - base@theta[["x~1"]]), 0.5 * k * stats::sd(d$x))
    expect_gt(abs(r$fit@theta[["y~1"]] - base@theta[["y~1"]]), 0.1 * k * stats::sd(d$y))
    expect_false(isTRUE(all.equal(r$fit@theta, base@theta)), info = k)
    # the metamorphic relation
    expect_lt(r$theta, 1e-8)
    expect_lt(r$se, 1e-8)
    expect_lt(r$chisq, 1e-7)
  }
})

test_that("planted defect: without the centered coordinates the shifted-mean check fails at 1e6 SDs", {
  d <- shift_fixture()
  base <- fit_sem(shift_syntax, d, fixed_x = FALSE)
  expect_null(shift_report(base, d, 1e6)$error)
  # ADR N-4: `.sem_shift_ok()` returning FALSE and `.sem_center_map()` returning NULL; plain ML at 1e5 SDs and beyond
  # then stops with "no start converged ... Hessian is nearly singular"
  testthat::local_mocked_bindings(
    .sem_shift_ok = function(...) FALSE,
    .sem_center_map = function(...) NULL
  )
  r <- shift_report(base, d, 1e6)
  detected <- !is.null(r$error) || !isTRUE(r$converged) || r$theta >= 1e-8 || r$se >= 1e-8 || r$chisq >= 1e-7
  expect_true(detected)
  expect_match(r$error, "no start converged|nearly singular")
})

# QA addition (oracle): the intercepts and means of the shifted fits against lm and the sample mean. The metamorphic
# check above leaves the `~1` rows out (they move with the shift), so a wrong centering constant in the map back that
# leaves the slopes, the SEs and the statistic alone passes it; this reads the intercepts themselves. Relative error
# measured over seeds 1 to 5 and 11 at k = 1e2, 1e4, 1e6: at most 7.3e-11 (1e6), so the bound 1e-8 keeps a margin of
# 130; a map-back constant off by a relative 1e-7 fails it.
test_that("the shifted fits' intercepts and means equal the lm and sample-mean oracles (ADR C2)", {
  d <- shift_fixture()
  for (k in c(1e2, 1e4, 1e6)) {
    ds <- shift_sd(d, k)
    th <- fit_sem(shift_syntax, ds, fixed_x = FALSE)@theta
    oracle <- c("x~1" = mean(ds$x), "m~1" = unname(stats::coef(stats::lm(m ~ x, ds))[1]),
                "y~1" = unname(stats::coef(stats::lm(y ~ m, ds))[1]))
    expect_lt(max(abs(th[names(oracle)] - oracle) / abs(oracle)), 1e-8, label = paste("k =", k))
  }
})
