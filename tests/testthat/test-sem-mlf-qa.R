# Independent oracle QA for estimator = "MLF" (plan M1): cells the implementer did not use and planted defects inside
# the engine. Oracles: a hand first-order information (finite differences of the casewise log likelihood, no
# `.sem_scores()` and no lavaan), lavaan 0.7-3 estimator = "MLF" at 1e-5, and the metamorphic invariances.

skip_on_cran()  # long run: skipped on CRAN to keep the check short; runs in GitHub CI and with NOT_CRAN=true

qa_mlf_data <- function(n = 150, seed = 31337) {
  set.seed(seed)
  x <- stats::rexp(n) - 1
  m <- 0.5 * x + stats::rchisq(n, 3) / 2 - 1.5
  y <- 0.4 * m + 0.2 * x + (stats::rexp(n) - 1) * (1 + 0.4 * abs(x))
  data.frame(x = x, m = m, y = y)
}

# Hand model x -> m -> y: x = mx + ex; m = im + a x + em; y = iy + b m + ey, variables in the order (x, m, y). `shared`
# ties b to a (the label equality or the `==` row), `mu_fixed` replaces the implied means (no mean structure).
qa_mlf_casell <- function(p, X, shared = FALSE, mu_fixed = NULL) {
  b_slope <- if (shared) p[["a"]] else p[["b"]]
  bmat <- matrix(0, 3, 3)
  bmat[2, 1] <- p[["a"]]
  bmat[3, 2] <- b_slope
  ib <- solve(diag(3) - bmat)
  sig <- ib %*% diag(c(p[["vx"]], p[["vm"]], p[["vy"]])) %*% t(ib)
  mu <- if (is.null(mu_fixed)) drop(ib %*% c(p[["mx"]], p[["im"]], p[["iy"]])) else mu_fixed
  dev <- sweep(X, 2L, mu)
  -0.5 * (3 * log(2 * pi) + as.numeric(determinant(sig)$modulus) + rowSums((dev %*% solve(sig)) * dev))
}

# Hand first-order covariance: the inverse of the cross product of the central-difference casewise scores.
qa_mlf_hand_vcov <- function(p0, free, X, ...) {
  h <- 1e-6
  s <- vapply(free, function(k) {
    up <- p0
    dn <- p0
    up[[k]] <- up[[k]] + h
    dn[[k]] <- dn[[k]] - h
    (qa_mlf_casell(up, X, ...) - qa_mlf_casell(dn, X, ...)) / (2 * h)
  }, numeric(nrow(X)))
  v <- solve(crossprod(s))
  dimnames(v) <- list(free, free)
  v
}

qa_mlf_names <- c(a = "m~x", b = "y~m", vx = "x~~x", vm = "m~~m", vy = "y~~y", mx = "x~1", im = "m~1", iy = "y~1")

test_that("MLF equals a hand first-order information (finite-difference scores) with and without means and fixed x", {
  d <- qa_mlf_data()
  x_mat <- as.matrix(d[, c("x", "m", "y")])
  mod <- "m ~ x\ny ~ m"
  # fixed_x = FALSE with means: every moment is a parameter
  f1 <- fit_sem(mod, d, estimator = "MLF", fixed_x = FALSE, meanstructure = TRUE)
  p1 <- stats::setNames(coef(f1)[qa_mlf_names], names(qa_mlf_names))
  v1 <- qa_mlf_hand_vcov(p1, names(qa_mlf_names), x_mat)
  nm <- qa_mlf_names[colnames(v1)]
  expect_lt(max(abs(unname(v1) - unname(vcov(f1)[nm, nm]))), 1e-6)
  # fixed_x = TRUE: the exogenous mean and variance sit at the sample values and are not parameters
  f2 <- fit_sem(mod, d, estimator = "MLF", fixed_x = TRUE, meanstructure = TRUE)
  free2 <- c("a", "b", "vm", "vy", "im", "iy")
  p2 <- c(stats::setNames(coef(f2)[qa_mlf_names[free2]], free2), mx = mean(d$x), vx = mean((d$x - mean(d$x))^2))
  v2 <- qa_mlf_hand_vcov(p2, free2, x_mat)
  nm <- qa_mlf_names[free2]
  expect_lt(max(abs(unname(v2) - unname(vcov(f2)[nm, nm]))), 1e-6)
  # no mean structure: deviations from the sample mean
  f3 <- fit_sem(mod, d, estimator = "MLF", fixed_x = FALSE, meanstructure = FALSE)
  free3 <- c("a", "b", "vx", "vm", "vy")
  p3 <- c(stats::setNames(coef(f3)[qa_mlf_names[free3]], free3), mx = 0, im = 0, iy = 0)
  v3 <- qa_mlf_hand_vcov(p3, free3, x_mat, mu_fixed = colMeans(x_mat))
  nm <- qa_mlf_names[free3]
  expect_lt(max(abs(unname(v3) - unname(vcov(f3)[nm, nm]))), 1e-6)
})

test_that("the projection under a linear `==` row is Z (Z'BZ)^-1 Z' (hand reduced parameterization)", {
  d <- qa_mlf_data()
  x_mat <- as.matrix(d[, c("x", "m", "y")])
  f <- fit_sem("m ~ a*x\ny ~ c*m\na == c", d, estimator = "MLF", fixed_x = FALSE, meanstructure = TRUE)
  rest <- c("vx", "vm", "vy", "mx", "im", "iy")
  p0 <- c(a = unname(coef(f)[["a"]]), stats::setNames(coef(f)[qa_mlf_names[rest]], rest))
  vr <- qa_mlf_hand_vcov(p0, c("a", rest), x_mat, shared = TRUE)
  # J maps the single shared slope to the two labeled rows (a, c) and the rest to themselves
  rn <- c("a", "c", qa_mlf_names[rest])
  jmat <- matrix(0, length(rn), 1L + length(rest), dimnames = list(rn, c("a", rest)))
  jmat[c("a", "c"), "a"] <- 1
  for (k in rest) jmat[qa_mlf_names[[k]], k] <- 1
  expect_lt(max(abs(jmat %*% vr %*% t(jmat) - vcov(f)[rn, rn])), 1e-6)
})

test_that("MLF with an `==` row, a binary treatment and n = 60 agree with lavaan's MLF at 1e-5", {
  skip_if_not_installed("lavaan")
  gap <- function(fit, ref) {
    keep <- !duplicated(names(lavaan::coef(ref)))
    nm <- names(lavaan::coef(ref))[keep]
    stopifnot(setequal(nm, names(coef(fit))))
    se_ref <- sqrt(diag(lavaan::vcov(ref)))[keep]
    max(abs(coef(fit)[nm] - lavaan::coef(ref)[keep]), abs(sqrt(diag(vcov(fit)))[nm] - se_ref))
  }
  set.seed(9106)
  n <- 220
  x <- stats::rnorm(n)
  m1 <- 0.4 * x + stats::rexp(n) - 1
  m2 <- 0.4 * x + 0.2 * m1 + stats::rnorm(n)
  y <- 0.3 * m1 + 0.3 * m2 + 0.1 * x + stats::rchisq(n, 3) / 3 - 1
  de <- data.frame(x, m1, m2, y)
  eq <- "m1 ~ a*x\nm2 ~ c*x + m1\ny ~ m1 + m2 + x\na == c"
  set.seed(9101)
  n <- 250
  xb <- stats::rbinom(n, 1, 0.45)
  w <- stats::rnorm(n)
  mb <- 0.6 * xb + 0.3 * w + stats::rexp(n) - 1
  db <- data.frame(x = xb, w = w, m = mb, y = 0.5 * mb + 0.2 * xb + 0.1 * w + stats::rt(n, 5) * 0.8)
  bin <- "m ~ x + w\ny ~ m + x + w"
  set.seed(9105)
  n <- 60
  xs <- stats::rnorm(n)
  ms <- 0.5 * xs + stats::rt(n, 4)
  ds <- data.frame(x = xs, m = ms, y = 0.4 * ms + 0.2 * xs + stats::rexp(n) - 1)
  small <- "m ~ x\ny ~ m + x"
  for (fx in c(TRUE, FALSE)) {
    for (cell in list(list(eq, de), list(small, ds), list(bin, db))) {
      # a binary exogenous variable with free moments makes the first-order information singular (its mean and variance
      # scores are collinear); lavaan reports the same, which the next test pins
      if (identical(cell[[1]], bin) && !fx) next
      fit <- fit_sem(cell[[1]], cell[[2]], estimator = "MLF", fixed_x = fx, meanstructure = TRUE)
      ref <- suppressWarnings(lavaan::sem(cell[[1]], cell[[2]], estimator = "MLF", fixed.x = fx, meanstructure = TRUE))
      expect_lt(gap(fit, ref), 1e-5)
    }
  }
})

test_that("a binary exogenous variable with free moments gives NA standard errors and a warning, as lavaan does", {
  skip_if_not_installed("lavaan")
  set.seed(9101)
  n <- 250
  x <- stats::rbinom(n, 1, 0.45)
  d <- data.frame(x = x, y = 0.5 * x + stats::rt(n, 5))
  expect_warning(fit <- fit_sem("y ~ x", d, estimator = "MLF", fixed_x = FALSE, meanstructure = TRUE), "singular")
  expect_true(all(is.na(vcov(fit))))
  ref <- suppressWarnings(lavaan::sem("y ~ x", d, estimator = "MLF", fixed.x = FALSE, meanstructure = TRUE))
  expect_true(all(is.na(lavaan::parameterTable(ref)$se) | lavaan::parameterTable(ref)$se == 0))
})

test_that("MLF is invariant to row, column and statement order and scales with the variables", {
  set.seed(4242)
  n <- 160
  x <- stats::rexp(n) - 1
  z <- stats::rnorm(n)
  m1 <- 0.5 * x + stats::rexp(n) - 1
  m2 <- 0.3 * x + 0.2 * m1 + stats::rnorm(n)
  d <- data.frame(x = x, z = z, m1 = m1, m2 = m2, y = 0.4 * m1 + 0.3 * m2 + 0.1 * x + 0.2 * z + stats::rexp(n) - 1)
  mod <- "m1 ~ x + z\nm2 ~ m1 + x\ny ~ m2 + m1"
  se <- function(f) sqrt(diag(vcov(f)))
  gap <- function(a, b) max(abs(a[sort(names(a))] - b[sort(names(a))]))
  for (fx in c(TRUE, FALSE)) {
    f0 <- fit_sem(mod, d, estimator = "MLF", fixed_x = fx)
    rows <- fit_sem(mod, d[rev(seq_len(n)), ], estimator = "MLF", fixed_x = fx)
    cols <- fit_sem(mod, d[, rev(names(d))], estimator = "MLF", fixed_x = fx)
    stmts <- fit_sem(paste(rev(strsplit(mod, "\n")[[1]]), collapse = "\n"), d, estimator = "MLF", fixed_x = fx)
    for (other in list(rows, cols, stmts)) expect_lt(gap(se(f0), se(other)), 1e-8)
    d2 <- d
    d2$y <- 10 * d$y
    d2$x <- 3 * d$x
    f2 <- fit_sem(mod, d2, estimator = "MLF", fixed_x = fx)
    scale <- c(`m1~x` = 1 / 3, `m1~z` = 1, `m2~m1` = 1, `m2~x` = 1 / 3, `y~m2` = 10, `y~m1` = 10, `y~~y` = 100,
               `m1~~m1` = 1)
    expect_equal(unname(se(f2)[names(scale)] / se(f0)[names(scale)]), unname(scale), tolerance = 1e-7)
    expect_equal(unname((coef(f2) / se(f2))[names(scale)]), unname((coef(f0) / se(f0))[names(scale)]), tolerance = 1e-7)
    # a shift of every mean leaves the slope and variance standard errors alone (intercepts legitimately move)
    f3 <- fit_sem(mod, d + 1000, estimator = "MLF", fixed_x = fx)
    keep <- grep("~1$", names(se(f0)), invert = TRUE, value = TRUE)
    expect_lt(gap(se(f0)[keep], se(f3)[keep]), 1e-7)
  }
})

test_that("extract_mediation() effect SEs on an MLF fit are the delta method through the first-order covariance", {
  skip_if_not_installed("lavaan")
  d <- qa_mlf_data(250, 6161)
  syn <- "m ~ a*x\ny ~ b*m + cp*x"
  for (fx in c(TRUE, FALSE)) {
    fm <- fit_mediation(model = syn, data = d, treatment = "x", mediator = "m", engine = "sem",
                        engine_args = list(estimator = "MLF", fixed_x = fx))
    ref <- suppressWarnings(lavaan::sem(paste0(syn, "\nab := a*b\nnde := cp\nte := ab + cp"), d, estimator = "MLF",
                                        fixed.x = fx, meanstructure = TRUE))
    pe <- lavaan::parameterEstimates(ref)
    tt <- generics::tidy(fm)
    labels <- c(nie = "ab", nde = "nde", te = "te")
    for (eff in names(labels)) {
      row <- pe[pe$label == labels[[eff]], ]
      expect_equal(tt$std_error[tt$term == eff], row$se[1], tolerance = 1e-6)
      expect_equal(tt$estimate[tt$term == eff], row$est[1], tolerance = 1e-6)
    }
    # and it is not the ML (model-based) covariance
    ml <- fit_mediation(model = syn, data = d, treatment = "x", mediator = "m", engine = "sem",
                        engine_args = list(fixed_x = fx))
    tt_ml <- generics::tidy(ml)
    expect_gt(abs(tt$std_error[tt$term == "nie"] - tt_ml$std_error[tt_ml$term == "nie"]), 1e-3)
  }
})

test_that("planted defects inside the engine fail the oracles above", {
  skip_if_not_installed("lavaan")
  d <- qa_mlf_data()
  syn <- "m ~ a*x\ny ~ c*m\na == c"
  ref <- suppressWarnings(lavaan::sem(syn, d, estimator = "MLF", fixed.x = FALSE, meanstructure = TRUE))
  base_gap <- function() {
    fit <- suppressWarnings(fit_sem(syn, d, estimator = "MLF", fixed_x = FALSE, meanstructure = TRUE))
    nm <- names(lavaan::coef(ref))
    gap <- max(abs(sqrt(diag(vcov(fit)))[nm] - sqrt(diag(lavaan::vcov(ref)))))
    if (is.na(gap)) Inf else gap  # a singular information (NA covariance) is also a detected defect
  }
  expect_lt(base_gap(), 1e-5)
  # (1) the active-set projection skipped for the first-order information (an `==` row is then ignored)
  proj <- sem_mutate(medfit:::.sem_vcov, "pinned <- !all(act$free) || any(act$active_row)",
                     "pinned <- !all(act$free) || (any(act$active_row) && se_type != \"firstorder\")")
  local({
    testthat::local_mocked_bindings(.sem_vcov = proj)
    expect_gt(base_gap(), 1e-4)
  })
  # (2) division by n - 1 (information scaled by n / (n - 1))
  nm1 <- sem_mutate(medfit:::.sem_info_firstorder, "crossprod(.sem_scores(theta, ram, smp))",
                    "crossprod(.sem_scores(theta, ram, smp)) * smp$n/(smp$n - 1)")
  local({
    testthat::local_mocked_bindings(.sem_info_firstorder = nm1)
    expect_gt(base_gap(), 1e-4)
  })
  # (3) scores evaluated at the wrong theta
  wrong <- sem_mutate(medfit:::.sem_info_firstorder, "crossprod(.sem_scores(theta, ram, smp))",
                      "crossprod(.sem_scores(theta * 1.02, ram, smp))")
  local({
    testthat::local_mocked_bindings(.sem_info_firstorder = wrong)
    expect_gt(base_gap(), 1e-4)
  })
  # (4) the mean part of the casewise scores dropped (the mean structure's scores)
  nomean <- sem_mutate(medfit:::.sem_scores, "sc + drop(z %*% dmu[, k])", "sc")
  local({
    testthat::local_mocked_bindings(.sem_scores = nomean)
    expect_gt(base_gap(), 1e-4)
  })
  # (5) the expected information (the expectation of the cross product) in place of the casewise cross product
  expected <- function(theta, ram, smp, ctr = NULL) medfit:::.sem_info_expected(theta, ram, smp, ctr)
  local({
    testthat::local_mocked_bindings(.sem_info_firstorder = expected)
    expect_gt(base_gap(), 1e-4)
  })
})

test_that("MLF refusals match the MLR ones one for one, and nothing else is refused", {
  set.seed(808)
  n <- 150
  x <- stats::rexp(n) - 1
  m1 <- 0.5 * x + stats::rexp(n) - 1
  d <- data.frame(x = x, m1 = m1, y = 0.4 * m1 + 0.1 * x + stats::rexp(n) - 1)
  cases <- list(
    ineq_two_label = "m1 ~ a*x\ny ~ b*m1\na > -5*b",
    nonlinear_eq = "m1 ~ a*x\ny ~ b*m1\nab := a*b\nab == 0.1",
    nonlinear_ineq = "m1 ~ a*x\ny ~ b*m1\nab := a*b\nab > 0",
    active_bound = "m1 ~ a*x\ny ~ b*m1\na < 0.05",
    lower_bound = "m1 ~ x\ny ~ m1 + x\nm1 ~~ lower(5)*m1"
  )
  for (nm in names(cases)) {
    cls <- function(est) {
      err <- tryCatch(fit_sem(cases[[nm]], d, estimator = est), error = identity)
      if (inherits(err, "error")) sub("^medfit_error_ml[rf]_", "", class(err)[1]) else "ok"
    }
    expect_identical(cls("MLF"), cls("MLR"), info = nm)
    expect_false(identical(cls("MLF"), "ok"), info = nm)
  }
  # accepted without a warning or a message
  for (syn in c("m1 ~ a*x\ny ~ b*m1 + cp*x\nab := a*b", "m1 ~ a*x\ny ~ c*m1\na == c", "m1 ~ a*x\ny ~ m1\na == 0.2",
                "m1 ~ x\ny ~ m1")) {
    expect_no_condition(fit_sem(syn, d, estimator = "MLF", se_type = "model"))
    expect_no_condition(fit_sem(syn, d, estimator = "MLF", fixed_x = FALSE, meanstructure = FALSE))
  }
})
