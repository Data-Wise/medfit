skip_unless_local() # local tier: about forty lavaan fits; tests/testthat/local-only-tests.txt
skip_if_not_installed("lavaan")

# Oracle QA for D5/D6 (settings registry, "qualify, then tier"). The registry says which differing settings can change
# a number this fit prints (`can_change`) and which tier they belong to. The implementer's qualification tests refit in
# medfit; here the oracle is lavaan itself: flip the one setting in lavaan and see whether an estimate, a standard
# error, the chi-square, the df or the logLik moves. The registry must say `can_change` exactly when something moved.
# Planted defects (QA run): a no-op setting made to qualify (information, mean structure, missing data), a setting that
# never qualifies, a swapped tier or order, a wrong lavaan default; each fails a block below or the registry and probe
# files.

qa_q <- function(e) suppressWarnings(suppressMessages(e))

qa_dat <- function(n = 300L, seed = 12L) {
  withr::local_seed(seed)
  x <- stats::rnorm(n)
  c1 <- stats::rnorm(n)
  m <- 0.45 * x + 0.25 * c1 + stats::rnorm(n)
  y <- 0.35 * m + 0.15 * x - 0.2 * c1 + stats::rnorm(n)
  data.frame(X = x, M = m, Y = y, C = c1)
}

qa_sur_data <- function() {
  withr::local_seed(8)
  n <- 300L
  d <- data.frame(X = stats::rnorm(n), C = stats::rnorm(n))
  d$M1 <- 0.4 * d$X + stats::rnorm(n)
  d$M2 <- 0.3 * d$X + 0.5 * d$C + stats::rnorm(n)
  d$Y <- 0.3 * d$M1 + 0.3 * d$M2 + stats::rnorm(n)
  d
}

qa_cfa_data <- function() {
  withr::local_seed(31)
  n <- 400L
  x <- stats::rnorm(n)
  eta <- 0.6 * x + stats::rnorm(n)
  data.frame(X = x, m1 = eta + stats::rnorm(n, sd = 0.7), m2 = 0.8 * eta + stats::rnorm(n, sd = 0.6),
             m3 = 1.1 * eta + stats::rnorm(n, sd = 0.8), Y = 0.5 * eta + 0.1 * x + stats::rnorm(n))
}

# What a lavaan fit prints, as one list: the estimates and standard errors of the parameters free in every fit
# compared, the chi-square, df and logLik. `qa_moved()` names the quantities that differ (relative 1e-6).
qa_lav_nums <- function(fit) {
  pe <- lavaan::parameterEstimates(fit, remove.nonfree = FALSE)
  pt <- lavaan::parTable(fit)
  key <- paste(pt$lhs, pt$op, pt$rhs)
  fm <- lavaan::fitMeasures(fit)
  list(free = key[pt$free > 0 & pt$op != "~1"], est = stats::setNames(pt$est, key),
       se = stats::setNames(pe$se, paste(pe$lhs, pe$op, pe$rhs)),
       chisq = fm[["chisq"]], df = fm[["df"]], logl = fm[["logl"]],
       chisq_scaled = if ("chisq.scaled" %in% names(fm)) fm[["chisq.scaled"]] else NA_real_,
       nobs = lavaan::lavInspect(fit, "nobs"))
}

qa_moved <- function(f1, f2, tol = 1e-6) {
  a <- qa_lav_nums(f1)
  b <- qa_lav_nums(f2)
  common <- intersect(a$free, b$free)
  rel <- function(x, y) max(abs(x - y) / (1 + abs(x)), na.rm = TRUE)
  scalar <- function(x, y) !is.na(x) && !is.na(y) && abs(x - y) > tol * (1 + abs(x))
  moved <- c(est = rel(a$est[common], b$est[common]) > tol, se = rel(a$se[common], b$se[common]) > tol,
             chisq = scalar(a$chisq, b$chisq), chisq_scaled = scalar(a$chisq_scaled, b$chisq_scaled),
             df = a$df != b$df, logl = scalar(a$logl, b$logl), nobs = a$nobs != b$nobs)
  names(moved)[moved]
}

qa_fit <- function(model, data, ...) qa_q(fit_sem(model, data, ...))
qa_tab <- function(fit) medfit:::.sem_settings_table(fit)
qa_can <- function(fit, setting) qa_tab(fit)$can_change[qa_tab(fit)$setting == setting]

test_that("information: the registry says it can move a number exactly when lavaan's standard errors move", {
  d <- qa_dat()
  cfa <- qa_cfa_data()
  cases <- list(
    list("path ML", "M ~ X + C\nY ~ M + X", d, list(), list(), FALSE),
    # a robust estimator alone does not make the information matter: the 'robust estimator' rule would qualify this
    list("path MLR", "M ~ X + C\nY ~ M + X", d, list(estimator = "MLR"), list(estimator = "MLR"), FALSE),
    list("fixed-zero path", "M ~ X\nY ~ M + 0*X", d, list(), list(), FALSE),
    list("SUR with residual covariance", "M1 ~ X\nM2 ~ X + C\nY ~ M1 + M2 + X\nM1 ~~ M2", qa_sur_data(), list(),
         list(), TRUE),
    # complete data, plain ML: the 'robust estimator or incomplete data' rule would disqualify these
    list("CFA ML", "eta =~ m1 + m2 + m3\neta ~ X\nY ~ eta + X", cfa, list(), list(), TRUE),
    list("CFA MLR", "eta =~ m1 + m2 + m3\neta ~ X\nY ~ eta + X", cfa, list(estimator = "MLR"),
         list(estimator = "MLR"), TRUE),
    list("equality a == b", "M ~ a*X\nY ~ a*M + X", d, list(), list(), TRUE),
    list("nonlinear cp == a*b", "M ~ a*X\nY ~ b*M + cp*X\ncp == a*b", d, list(), list(), TRUE)
  )
  for (cs in cases) {
    lav_args <- c(list(cs[[2]], cs[[3]]), cs[[5]])
    moved <- qa_moved(qa_q(do.call(lavaan::sem, c(lav_args, list(information = "expected")))),
                      qa_q(do.call(lavaan::sem, c(lav_args, list(information = "observed")))))
    expect_identical("se" %in% moved, cs[[6]], info = paste("lavaan:", cs[[1]]))
    # medfit's default information is "observed", lavaan's ML default "expected": the row differs and the registry
    # decides whether it can matter
    fit <- do.call(qa_fit, c(list(cs[[2]], cs[[3]]), cs[[4]]))
    expect_identical(qa_can(fit, "information"), cs[[6]], info = paste("registry:", cs[[1]]))
  }
})

test_that("information with incomplete data: FIML moves lavaan's standard errors, complete rows do not", {
  d <- qa_dat()
  dm <- d
  dm$M[c(3, 50, 99, 150, 200)] <- NA
  dm$Y[c(10, 77, 120)] <- NA
  m <- "M ~ X\nY ~ M + X"
  moved_inc <- qa_moved(qa_q(lavaan::sem(m, dm, missing = "ml", fixed.x = FALSE, information = "expected")),
                        qa_q(lavaan::sem(m, dm, missing = "ml", fixed.x = FALSE, information = "observed")))
  expect_true("se" %in% moved_inc)
  expect_true(qa_can(qa_fit(m, dm, missing = "fiml", fixed_x = FALSE), "information"))
  moved_cmp <- qa_moved(qa_q(lavaan::sem(m, d, missing = "ml", fixed.x = FALSE, information = "expected")),
                        qa_q(lavaan::sem(m, d, missing = "ml", fixed.x = FALSE, information = "observed")))
  expect_false("se" %in% moved_cmp)
  expect_false(qa_can(qa_fit(m, d, missing = "fiml", fixed_x = FALSE), "information"))
})

test_that("information with sampling weights: the registry follows lavaan's weighted standard errors (F5)", {
  w <- rep(c(1, 2, 0.5), length.out = 300L)
  cases <- list(
    list("path", "M ~ X + C\nY ~ M + X", qa_dat(), FALSE),
    list("SUR with residual covariance", "M1 ~ X\nM2 ~ X + C\nY ~ M1 + M2 + X\nM1 ~~ M2", qa_sur_data(), TRUE)
  )
  for (cs in cases) {
    dw <- cs[[3]]
    dw$w <- w
    args <- list(cs[[2]], dw, sampling.weights = "w", se = "robust.huber.white")
    moved <- qa_moved(qa_q(do.call(lavaan::sem, c(args, list(information = "expected")))),
                      qa_q(do.call(lavaan::sem, c(args, list(information = "observed")))))
    expect_identical("se" %in% moved, cs[[4]], info = paste("lavaan:", cs[[1]]))
    fit <- qa_fit(cs[[2]], cs[[3]], weights = w, se_type = "sandwich")
    expect_identical(qa_can(fit, "information"), cs[[4]], info = paste("registry:", cs[[1]]))
  }
})

test_that("mean structure: saturated means move nothing in lavaan, and the registry never qualifies them", {
  d <- qa_dat()
  for (est in c("ML", "MLR")) {
    args <- list("M ~ X + C\nY ~ M + X", d, information = "expected", estimator = est)
    expect_identical(qa_moved(qa_q(do.call(lavaan::sem, c(args, list(meanstructure = FALSE)))),
                              qa_q(do.call(lavaan::sem, c(args, list(meanstructure = TRUE))))), character(), info = est)
    tab <- qa_tab(qa_fit("M ~ X + C\nY ~ M + X", d, estimator = est))
    expect_true(tab$differs[tab$setting == "mean structure"], info = est)
    expect_false(tab$qualifies[tab$setting == "mean structure"], info = est)
  }
})

test_that("missing data: FIML on complete rows moves nothing in lavaan, on incomplete rows it moves the fit", {
  d <- qa_dat()
  dm <- d
  dm$M[c(3, 50, 99, 150)] <- NA
  m <- "M ~ X\nY ~ M + X"
  for (case in list(list(d, FALSE), list(dm, TRUE))) {
    moved <- qa_moved(qa_q(lavaan::sem(m, case[[1]], fixed.x = FALSE, meanstructure = TRUE)),
                      qa_q(lavaan::sem(m, case[[1]], fixed.x = FALSE, missing = "ml")))
    expect_identical("est" %in% moved, case[[2]])
    expect_identical(qa_can(qa_fit(m, case[[1]], missing = "fiml", fixed_x = FALSE), "missing data"), case[[2]])
  }
})

test_that("fixed_x: complete data moves only the logLik (tier 2); missing x moves the sample (tier 1)", {
  d <- qa_dat()
  m <- "M ~ X + C\nY ~ M + X"
  moved <- qa_moved(qa_q(lavaan::sem(m, d, fixed.x = TRUE)), qa_q(lavaan::sem(m, d, fixed.x = FALSE)))
  expect_identical(moved, "logl")
  tab <- qa_tab(qa_fit(m, d, fixed_x = FALSE))
  expect_identical(tab$tier[tab$setting %in% c("fixed_x", "logLik basis")], c(2L, 2L))
  expect_true(all(tab$qualifies[tab$setting %in% c("fixed_x", "logLik basis")]))
  # missing x: lavaan with fixed.x drops the incomplete rows, FIML keeps them
  dx <- d
  dx$X[c(5, 6, 70)] <- NA
  mx <- "M ~ X\nY ~ M + X"
  moved_x <- qa_moved(qa_q(lavaan::sem(mx, dx, missing = "ml", fixed.x = TRUE)),
                      qa_q(lavaan::sem(mx, dx, missing = "ml", fixed.x = FALSE)))
  expect_true(all(c("nobs", "est") %in% moved_x))
  tabx <- qa_tab(qa_fit(mx, dx, missing = "fiml", fixed_x = FALSE))
  expect_identical(tabx$tier[tabx$setting == "fixed_x"], 1L)
  # missing only in M: the same rows, so only the logLik moves (tier 2)
  dmm <- d
  dmm$M[c(5, 6, 70)] <- NA
  moved_m <- qa_moved(qa_q(lavaan::sem(mx, dmm, missing = "ml", fixed.x = TRUE)),
                      qa_q(lavaan::sem(mx, dmm, missing = "ml", fixed.x = FALSE)))
  expect_identical(moved_m, "logl")
  tabm <- qa_tab(qa_fit(mx, dmm, missing = "fiml", fixed_x = FALSE))
  expect_identical(tabm$tier[tabm$setting == "fixed_x"], 2L)
  # a listwise fit drops the same rows as lavaan: no promotion
  tabl <- qa_tab(qa_fit("M ~ X + C\nY ~ M + X", dx))
  expect_identical(tabl$tier[tabl$setting == "fixed_x"], 2L)
  expect_false(tabl$differs[tabl$setting == "fixed_x"])
})

test_that("a default fit on the demo data: the registry's verdict equals whether lavaan's numbers move (B5)", {
  dd <- mediation_demo
  models <- c(
    simple = "mediator1 ~ treatment\noutcome ~ mediator1 + treatment",
    labeled = "mediator1 ~ a*treatment\noutcome ~ b*mediator1 + treatment\nab := a*b",
    parallel = paste0("mediator1 ~ treatment\nmediator2 ~ treatment\n",
                      "outcome ~ mediator1 + mediator2 + treatment\nmediator1 ~~ mediator2"),
    serial3 = paste0("mediator1 ~ treatment\nmediator2 ~ mediator1 + treatment\nmediator3 ~ mediator2 + treatment\n",
                     "outcome ~ mediator3 + mediator1 + treatment"),
    over_id = "mediator1 ~ treatment + covariate1\noutcome ~ mediator1 + covariate2",
    outcome_int = "mediator1 ~ treatment + covariate1\noutcome_int ~ mediator1 + treatment + covariate1"
  )
  verdict <- vapply(names(models), function(nm) {
    fit <- qa_fit(models[[nm]], dd)
    tab <- qa_tab(fit)
    # lavaan's default fit against lavaan configured as medfit's default (observed information, mean structure)
    moved <- qa_moved(qa_q(lavaan::sem(models[[nm]], dd)),
                      qa_q(lavaan::sem(models[[nm]], dd, information = "observed", meanstructure = TRUE)))
    expect_identical(any(tab$qualifies), length(setdiff(moved, "nobs")) > 0L, info = nm)
    any(tab$differs) # every default fit differs from lavaan's defaults (information, mean structure)
  }, NA)
  expect_true(all(verdict))
})
