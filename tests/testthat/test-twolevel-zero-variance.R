# A level-2 variance fixed at 0, and the 50:50 mixture p-value of the anova() that tests it. Spec:
# planning/specs/SPEC-level2-zero-variance-2026-12-24.md (rules R1 to R6, conditions C1 to C6, section 6).

skip_unless_local() # local tier; tests/testthat/local-only-tests.txt

tlz_data <- function(seed, J = 30, n = 10, vy = 0) {
  withr::with_seed(seed, {
    g <- rep(seq_len(J), each = n)
    N <- J * n
    X <- rnorm(J, 0, .7)[g]
    xb <- X
    X <- xb + rnorm(N)
    M <- .4 * X + .3 * xb + rnorm(J, 0, .6)[g] + rnorm(N)
    Y <- .3 * M + .2 * X + rnorm(J, 0, sqrt(vy))[g] + rnorm(N)
    data.frame(X, M, Y, g)
  })
}
tlz_model <- function(extra = "", between = "M ~ ab*X\nY ~ bb*M + cb*X") {
  paste0("level: 1\nM ~ a*X\nY ~ b*M + cp*X\nlevel: 2\n", between, "\n", extra)
}
tlz_fit <- function(extra = "", data = tlz_data(24, vy = .15), labels = FALSE, ...) {
  model <- tlz_model(extra, ...)
  if (labels) { # the labels twolevel_equal_indirect() reads by default
    model <- sub("a*X", "a_w*X", sub("b*M", "b_w*M", model, fixed = TRUE), fixed = TRUE)
    model <- sub("ab*X", "a_b*X", sub("bb*M", "b_b*M", model, fixed = TRUE), fixed = TRUE)
  }
  fit_sem(model, data, cluster = "g")
}
tlz_quiet <- function(expr) suppressWarnings(suppressMessages(expr))
tlz_p <- function(tab, i = 2L) tab[["Pr(>Chisq)"]][i]
tlz_valid <- function(tab) unname(attr(tab, "p_valid"))
tlz_bound <- "Y ~~ lower(0)*Y"
tlz_zero <- "Y ~~ 0*Y"

# an ineligible pair keeps the ordinary p-value and is not marked as a mixture
# nolint start: object_usage_linter. expect_*() are testthat functions this file does not attach for the linter.
tlz_expect_ordinary <- function(full, restricted, valid = FALSE) {
  tab <- tlz_quiet(anova(full, restricted))
  expect_equal(tlz_p(tab), pchisq(tab[["Chisq diff"]][2L], tab[["Df diff"]][2L], lower.tail = FALSE))
  expect_identical(tlz_valid(tab)[2L], valid)
  expect_false(any(grepl("50:50", attr(tab, "heading"), fixed = TRUE)))
  invisible(tab)
}
# nolint end

# ---- admissibility ----------------------------------------------------------------------------------------------

test_that("the residual rule accepts an exact zero and refuses every impossible matrix", {
  ok <- .sem_level2_residual_ok
  expect_true(ok(diag(2)))
  expect_true(ok(diag(c(0, 1))))
  expect_true(ok(diag(c(0, 0))))
  expect_true(ok(diag(c(1e-19, 1))))                       # a bound reached up to rounding
  expect_false(ok(diag(c(-5e-9, 1))))                      # a negative variance, however small
  expect_false(ok(matrix(c(0, 1e-5, 1e-5, 1), 2)))         # zero variance with a covariance
  expect_false(ok(matrix(c(0, -.6, -.6, 0), 2)))
  expect_false(ok(matrix(c(1, 1.1, 1.1, 1), 2)))           # indefinite with positive variances
  expect_false(ok(matrix(c(NA, 0, 0, 1), 2)))
  # units do not matter
  s <- matrix(c(1, .999, .999, 1), 2)
  expect_true(ok(s))
  expect_true(ok(s * tcrossprod(c(1e-6, 1e6))))
})

test_that("a variance fixed at 0 or at its bound of 0 returns a fit, in any units of the outcome", {
  # today's sign-of-rounding check refused these data sets (seeds 24, 26, 40: variance .15; 1, 26, 28: variance 0)
  for (d in list(tlz_data(24, vy = .15), tlz_data(26, vy = .15), tlz_data(1), tlz_data(26), tlz_data(28))) {
    lr <- vapply(c(1, 10), function(k) {
      d$Y <- d$Y * k
      r <- tlz_fit(tlz_zero, d)
      b <- tlz_fit(tlz_bound, d)
      expect_identical(r@diagnostics$ledger$admissibility$between$state, "admissible")
      expect_true(all(is.finite(vcov(r))))
      nrow(d) * (r@f - b@f)
    }, numeric(1))
    expect_gt(lr[1], -1e-6)
    expect_equal(lr[1], lr[2], tolerance = 1e-6)
  }
})

test_that("negative and impossible level-2 solutions still stop, and the message names lower(0)", {
  err <- tryCatch(tlz_fit("", tlz_data(1)), error = identity)
  expect_s3_class(err, "medfit_error_twolevel_inadmissible")
  expect_match(conditionMessage(err), "`Y ~~ lower(0)*Y`", fixed = TRUE)
  expect_error(tlz_fit("Y ~~ -0.01*Y"), class = "medfit_error_twolevel_inadmissible")
  expect_error(tlz_fit("Y ~~ -0.000000005*Y"), class = "medfit_error_twolevel_inadmissible")
  # a cluster-level outcome with zero variance keeps its covariance with Y: impossible
  d <- tlz_data(24, vy = .15)
  d$Z <- withr::with_seed(2, rnorm(30))[d$g] + ave(d$X, d$g)
  expect_error(tlz_quiet(tlz_fit("Z ~ X\nZ ~~ 0*Z", d)), class = "medfit_error_twolevel_inadmissible")
})

test_that("a zero variance that leaves slopes undefined is named in the convergence error", {
  err <- tryCatch(tlz_fit("M ~~ 0*M"), error = identity)
  expect_s3_class(err, "medfit_error_no_convergence")
  expect_match(conditionMessage(err), "level-2 variance of M is fixed at 0", fixed = TRUE)
  # without the direct between path the slope is identified and the model fits
  expect_true(tlz_fit("M ~~ 0*M", between = "M ~ ab*X\nY ~ bb*M")@converged)
  # an unrelated failure is not blamed on a zero variance
  expect_identical(.sem_level2_zero_hint(list(twolevel = FALSE)), "")
})

test_that("a perturbed start of a model with a variance fixed at 0 is valid", {
  r <- tlz_fit(tlz_zero)
  tl <- r@internals$ram
  expect_true(.sem_start_valid(unname(r@theta), tl))
  # an impossible level-2 residual matrix is no start, whatever the within part adds
  neg <- unname(r@theta)
  neg[r@internals$par_map[r@table$level == 2 & r@table$lhs == "M" & r@table$op == "~~"]] <- -1e-3
  expect_false(.sem_start_valid(neg, tl))
  # Y between is an exact function of X and M between, so only Sigma_W / n keeps the cluster marginal from being
  # singular: with tiny within variances it is numerically singular at the largest cluster, not at n = 1
  tiny <- unname(r@theta)
  tiny[r@internals$par_map[r@table$level == 1 & r@table$op == "~~"]] <- 1e-8
  tiny[r@internals$par_map[r@table$level == 1 & r@table$op == "~"]] <- 0
  expect_true(.sem_start_valid(tiny, tl))
  expect_false(.sem_start_valid(tiny, tl, list(sizes = list(list(n = 2), list(n = 1000)))))
})

test_that("the statistic at the zero variance matches OpenMx", {
  skip_if_not_installed("OpenMx")
  mx <- function(d, fixed) {
    d <- data.frame(cluster = d$g, d[c("X", "M", "Y")])
    fit <- tl_mx_fit(d)
    fit <- if (fixed) {
      OpenMx::omxSetParameters(fit, "vy_b", free = FALSE, values = 0)
    } else {
      OpenMx::omxSetParameters(fit, "vy_b", lbound = 0, values = .1)
    }
    out <- suppressWarnings(suppressMessages(OpenMx::mxRun(fit, silent = TRUE)))$output
    expect_lte(out$status$code, 1)
    out$Minus2LogLikelihood
  }
  for (d in list(tlz_data(24, vy = .15), tlz_data(1))) {
    m2_r <- -2 * as.numeric(logLik(tlz_fit(tlz_zero, d)))
    m2_b <- -2 * as.numeric(logLik(tlz_fit(tlz_bound, d)))
    mx_r <- mx(d, TRUE)
    mx_b <- mx(d, FALSE)
    # absolute gaps: the statistic is a small difference of two large numbers
    expect_lt(abs(m2_r - mx_r), 1e-5)
    expect_lt(abs(m2_b - mx_b), 1e-5)
    expect_lt(abs((m2_r - m2_b) - (mx_r - mx_b)), 1e-5)
  }
})

test_that("twolevel_equal_indirect() on a zero-variance fit matches OpenMx under the same constraint", {
  skip_if_not_installed("OpenMx")
  d <- tlz_data(24, vy = .15)
  q <- tlz_quiet(twolevel_equal_indirect(tlz_fit(tlz_zero, d, labels = TRUE)))
  base <- tl_mx_fit(data.frame(cluster = d$g, d[c("X", "M", "Y")]))
  base <- OpenMx::omxSetParameters(base, "vy_b", free = FALSE, values = 0)
  run <- function(m) {
    out <- suppressWarnings(suppressMessages(OpenMx::mxRun(m, silent = TRUE)))$output
    expect_lte(out$status$code, 1)
    out$Minus2LogLikelihood
  }
  con <- OpenMx::mxConstraint(a_w * b_w == a_b * b_b, name = "equal") # nolint: object_usage_linter.
  expect_lt(abs(unname(q$statistic) - (run(OpenMx::mxModel(base, con)) - run(base))), 1e-4)
})

test_that("accepted boundary fits reach extraction, AIC(), BIC(), mbco_sem() and twolevel_equal_indirect()", {
  r <- tlz_fit(tlz_zero)
  b <- tlz_fit(tlz_bound)
  e <- tlz_quiet(extract_mediation(r, treatment = "X", mediator = "M", outcome = "Y"))
  expect_equal(e@a_between, unname(coef(r)[["ab"]]))
  expect_equal(nrow(AIC(r, b)), 2L)
  expect_equal(BIC(r, b)$BIC[2L] - AIC(r, b)$AIC[2L], length(coef(b)) * (log(nobs(b)) - 2), tolerance = 1e-8)
  q <- tlz_quiet(twolevel_equal_indirect(tlz_fit("Y ~~ 0*Y", labels = TRUE)))
  expect_true(all(is.finite(c(q$statistic, q$p.value))))
  expect_gte(q$statistic, 0)
  m <- tlz_quiet(mbco_sem(r, "ab", "bb"))
  expect_true(all(is.finite(m$statistic)))
  expect_gte(m$statistic, 0)
})

# ---- the mixture p-value ----------------------------------------------------------------------------------------

test_that("an eligible pair gets half the chi-square tail, marked valid, with no boundary warning", {
  b <- tlz_fit(tlz_bound)
  r <- tlz_fit(tlz_zero)
  expect_no_warning(tab <- anova(b, r), class = "medfit_warning_twolevel_boundary")
  t <- tab[["Chisq diff"]][2L]
  expect_equal(t, 3.948549, tolerance = 1e-5)
  expect_equal(tlz_p(tab), 0.5 * pchisq(t, 1, lower.tail = FALSE))
  expect_identical(tlz_valid(tab), c(NA, TRUE))
  expect_match(paste(attr(tab, "heading"), collapse = " "), "50:50 mixture", fixed = TRUE)
  expect_match(paste(attr(tab, "heading"), collapse = " "), "few clusters", fixed = TRUE)
  # argument order does not matter; a label on the tested variance, or `v > 0`, is the same bound
  expect_equal(tlz_p(anova(r, b)), tlz_p(tab))
  expect_equal(tlz_p(anova(tlz_fit("Y ~~ v*Y\nv > 0"), r)), tlz_p(tab), tolerance = 1e-6)
  # a defined effect restricts nothing
  def <- tlz_quiet(anova(tlz_fit(paste0(tlz_bound, "\nind := ab*bb")), tlz_fit(paste0(tlz_zero, "\nind := ab*bb"))))
  expect_equal(tlz_p(def), tlz_p(tab), tolerance = 1e-6)
  expect_identical(tlz_valid(def), c(NA, TRUE))
})

test_that("the p-value is 1 when the full fit sits at its bound", {
  tab <- anova(tlz_fit(tlz_bound, tlz_data(1)), tlz_fit(tlz_zero, tlz_data(1)))
  expect_identical(tab[["Chisq diff"]][2L], 0)
  expect_identical(tlz_p(tab), 1)
  # a positive gap within rounding is 0 there, not half a tail
  r <- tlz_fit(tlz_zero, tlz_data(1))
  r@f <- r@f + 5e-7 / 300
  tab2 <- anova(tlz_fit(tlz_bound, tlz_data(1)), r)
  expect_identical(c(tab2[["Chisq diff"]][2L], tlz_p(tab2)), c(0, 1))
  expect_identical(tlz_valid(tab), c(NA, TRUE))
})

test_that("at the bound with a statistic above rounding, the fits disagree and the p-value is not valid", {
  b <- tlz_fit(tlz_bound, tlz_data(1))
  r <- tlz_fit(tlz_zero, tlz_data(1))
  r@f <- r@f + 1e-3
  expect_warning(tab <- anova(b, r), "sits at its bound", class = "medfit_warning_twolevel_boundary")
  expect_identical(tlz_valid(tab), c(NA, FALSE))
})

test_that("unequal cluster sizes qualify", {
  d <- tlz_data(24, vy = .15)
  d <- d[-c(1:6, 11:13, 21:25), ]
  tab <- tlz_quiet(anova(tlz_fit(tlz_bound, d), tlz_fit(tlz_zero, d)))
  expect_identical(tlz_valid(tab), c(NA, TRUE))
  expect_equal(tlz_p(tab), 0.5 * pchisq(tab[["Chisq diff"]][2L], 1, lower.tail = FALSE))
})

test_that("a free full fit is never halved, even with a positive estimate (C1)", {
  r <- tlz_fit(tlz_zero)
  f <- tlz_fit()
  expect_gt(f@table$est[f@table$level == 2 & f@table$lhs == "Y" & f@table$op == "~~"], 0)
  tlz_expect_ordinary(f, r)
  expect_warning(anova(f, r), class = "medfit_warning_twolevel_boundary")
  tlz_expect_ordinary(tlz_fit("Y ~~ lower(-0.01)*Y"), r)
  tlz_expect_ordinary(tlz_fit("Y ~~ v*Y\nv > 0\nv < 50"), r)
  # the parameter shared with another variance, and nothing else changed
  shared <- tlz_fit(tlz_bound)
  expect_type(.sem_anova_zero_variance(shared, r), "list")
  own <- function(v) which(shared@table$level == 2 & shared@table$lhs == v & shared@table$op == "~~")
  shared@internals$par_map[own("M")] <- shared@internals$par_map[own("Y")]
  expect_null(.sem_anova_zero_variance(shared, r))
  # the label shared with another variance
  tlz_expect_ordinary(tlz_fit("Y ~~ v*Y\nM ~~ v*M\nv > 0"),
                      tlz_fit("Y ~~ 0*Y\nM ~~ 0*M", between = "M ~ ab*X\nY ~ bb*M"))
})

test_that("any other difference between the two models is refused (C2)", {
  b <- tlz_fit(tlz_bound)
  # two restrictions
  tlz_expect_ordinary(b, tlz_fit(tlz_zero, between = "M ~ ab*X\nY ~ bb*M"))
  # a changed inactive bound on another parameter
  tlz_expect_ordinary(b, tlz_fit("Y ~~ 0*Y\nM ~~ lower(0)*M"))
  tlz_expect_ordinary(b, tlz_fit("Y ~~ 0*Y\nM ~~ upper(50)*M"))
  # a constraint row in the restricted fit only
  tlz_expect_ordinary(b, tlz_fit("Y ~~ 0*Y\nab < bb + 50"))
  # an extra inequality that is not active
  tlz_expect_ordinary(b, tlz_fit("Y ~~ 0*Y\nab > -50"))
  # not a literal 0
  expect_null(.sem_anova_zero_variance(b, tlz_fit("Y ~~ 0.000000005*Y")))
})

test_that("a residual covariance with the tested variance is refused (C3)", {
  d <- tlz_data(24, vy = .15)
  d$Z <- withr::with_seed(2, rnorm(30))[d$g] + ave(d$X, d$g)
  full <- tlz_quiet(tlz_fit("Z ~ X\nY ~~ lower(0)*Y\nY ~~ Z", d))
  # the table pair is built by hand: a zero variance with a free covariance has no admissible fit
  restricted <- full
  i <- which(full@table$level == 2 & full@table$lhs == "Y" & full@table$op == "~~" & full@table$rhs == "Y")
  restricted@table$free[i] <- FALSE
  restricted@table$est[i] <- 0
  restricted@internals$partable$lower[i] <- NA
  restricted@internals$par_map[i] <- NA
  expect_null(.sem_anova_zero_variance(full, restricted))
  # positive control: with the covariance fixed at 0 in both fits the pair qualifies
  tab <- tlz_quiet(anova(tlz_fit("Z ~ X\nY ~~ 0*Z\nY ~~ lower(0)*Y", d), tlz_fit("Z ~ X\nY ~~ 0*Z\nY ~~ 0*Y", d)))
  expect_identical(tlz_valid(tab), c(NA, TRUE))
})

test_that("a tested variable that predicts another is refused (C4)", {
  b <- "M ~ ab*X\nY ~ bb*M"
  tlz_expect_ordinary(tlz_fit("M ~~ lower(0)*M", between = b), tlz_fit("M ~~ 0*M", between = b))
  # a variable with no level-2 regression is no outcome there
  free <- "M ~ ab*X\nY ~~ 0*X\nY ~~ 0*M"
  tlz_expect_ordinary(tlz_quiet(tlz_fit(tlz_bound, between = free)), tlz_quiet(tlz_fit(tlz_zero, between = free)))
  # a path out of Y that is fixed at 0 is no path; a fixed nonzero one is
  d <- tlz_data(24, vy = .15)
  d$Z <- withr::with_seed(2, rnorm(30))[d$g] + ave(d$X, d$g)
  pair <- function(k) {
    lapply(c("lower(0)", "0"), function(v) {
      tlz_quiet(tlz_fit(sprintf("Z ~ X + %s*Y\nY ~~ %s*Y\nY ~~ 0*Z", k, v), d))
    })
  }
  p0 <- pair("0")
  expect_identical(tlz_valid(tlz_quiet(anova(p0[[1]], p0[[2]]))), c(NA, TRUE))
  p1 <- pair("0.1")
  tlz_expect_ordinary(p1[[1]], p1[[2]])
})

test_that("another variance at or near 0 is refused (C5)", {
  b <- "M ~ ab*X\nY ~ bb*M"
  tlz_expect_ordinary(tlz_fit("M ~~ 0*M\nY ~~ lower(0)*Y", between = b), tlz_fit("M ~~ 0*M\nY ~~ 0*Y", between = b))
  full <- tlz_fit(tlz_bound)
  r <- tlz_fit(tlz_zero)
  k <- r@internals$par_map[r@table$level == 2 & r@table$lhs == "M" & r@table$op == "~~"]
  r@theta[k] <- 1e-4
  expect_null(.sem_anova_zero_variance(full, r))
  # a bound of another parameter that is active in both fits
  tlz_expect_ordinary(tlz_fit("Y ~~ lower(0)*Y\ncb > 1"), tlz_fit("Y ~~ 0*Y\ncb > 1"))
  # the other residuals nearly collinear (theta set by hand)
  d <- tlz_data(24, vy = .15)
  d$Z <- withr::with_seed(2, rnorm(30))[d$g] + ave(d$X, d$g)
  p <- lapply(c(tlz_bound, tlz_zero), function(v) tlz_quiet(tlz_fit(paste0("Z ~ X\nM ~~ Z\nY ~~ 0*Z\n", v), d)))
  expect_type(.sem_anova_zero_variance(p[[1]], p[[2]]), "list")
  near <- p[[2]]
  tab <- near@table
  at <- function(l, r) {
    near@internals$par_map[tab$level == 2 & tab$op == "~~" & tab$lhs %in% c(l, r) & tab$rhs %in% c(l, r)]
  }
  m_z <- setdiff(at("M", "Z"), c(at("M", "M"), at("Z", "Z")))
  near@theta[m_z] <- 0.995 * sqrt(near@theta[at("M", "M")] * near@theta[at("Z", "Z")])
  expect_null(.sem_anova_zero_variance(p[[1]], near))
  # a variance fixed at a small positive value has no parameter, and is as near 0 as an estimated one
  tlz_expect_ordinary(tlz_fit("M ~~ 0.001*M\nY ~~ lower(0)*Y"), tlz_fit("M ~~ 0.001*M\nY ~~ 0*Y"))
})

test_that("only a table of two models qualifies (C6)", {
  tab <- tlz_quiet(anova(tlz_fit(tlz_bound), tlz_fit(tlz_zero), tlz_fit(tlz_zero, between = "M ~ ab*X\nY ~ bb*M")))
  expect_identical(tlz_valid(tab)[2L], FALSE)
  expect_equal(tlz_p(tab), pchisq(tab[["Chisq diff"]][2L], 1, lower.tail = FALSE))
})
