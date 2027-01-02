# Delta-method effect standard errors (SPEC-tidy-effect-se-2026-09-23.md)
#
# Regression pins were captured from dev (2f882a5) before the helper refactor.
# Every confint() number must survive the refactor unchanged, except the Simple
# TE interval, which the old formula computed without Cov(ab, c') (GRILL D2).

# Explicit binding so lintr's object_usage_linter sees the lazy-loaded data
skip_on_cran() # Windows check time (0.21.3): runs in CI and the local full run

mediation_demo <- medfit::mediation_demo

demo_formula <- function(lhs_rhs) {
  stats::as.formula(paste(lhs_rhs, "+ covariate1 + covariate2"))
}

demo_simple <- function() {
  extract_mediation(
    lm(demo_formula("mediator1 ~ treatment"), data = mediation_demo),
    model_y = lm(demo_formula("outcome ~ treatment + mediator1"), data = mediation_demo),
    treatment = "treatment", mediator = "mediator1"
  )
}

demo_parallel <- function() {
  extract_mediation(
    lm(demo_formula("mediator1 ~ treatment"), data = mediation_demo),
    model_y = lm(demo_formula("outcome ~ treatment + mediator1 + mediator3"),
                 data = mediation_demo),
    treatment = "treatment", mediator = c("mediator1", "mediator3"),
    mediator_models = list(lm(demo_formula("mediator3 ~ treatment"), data = mediation_demo))
  )
}

demo_interaction <- function() {
  extract_mediation(
    lm(demo_formula("mediator1 ~ treatment"), data = mediation_demo),
    model_y = lm(demo_formula("outcome_int ~ treatment * mediator1"), data = mediation_demo),
    treatment = "treatment", mediator = "mediator1"
  )
}

demo_regmedint <- function() {
  fit_mediation(
    formula_y = demo_formula("outcome_int ~ treatment * mediator1"),
    formula_m = demo_formula("mediator1 ~ treatment"),
    data = mediation_demo, treatment = "treatment", mediator = "mediator1",
    engine = "regmedint"
  )
}

quiet_confint <- function(...) suppressWarnings(suppressMessages(confint(...)))

# Pinned values are column-major: all lower bounds, then all upper bounds.
expect_pinned_ci <- function(ci, rows, values) {
  expect_identical(rownames(ci), rows) # nolint: object_usage_linter.
  expect_equal(as.vector(ci), values, tolerance = 1e-10) # nolint: object_usage_linter.
}

# ==============================================================================
# Regression pins (T1)
# ==============================================================================

test_that("Simple confint() NIE and NDE intervals are unchanged", {
  ci <- quiet_confint(demo_simple(), parm = "effects")
  expect_identical(rownames(ci), c("nie", "nde", "te"))
  expect_equal(unname(ci["nie", ]), c(0.20635638474977949, 0.45918261323975096),
               tolerance = 1e-10)
  expect_equal(unname(ci["nde", ]), c(-0.0093614097508007699, 0.42095792516676489),
               tolerance = 1e-10)
})

test_that("Simple confint() TE SE includes Cov(ab, c') (GRILL D2)", {
  ci <- quiet_confint(demo_simple(), parm = "effects")
  te_se <- unname(ci["te", 2] - ci["te", 1]) / (2 * stats::qnorm(0.975))
  # Full delta-method gradient: 0.1194. The old formula gave 0.1273.
  expect_equal(te_se, 0.1194, tolerance = 5e-4 / 0.1194)
})

test_that("Parallel confint() effects are unchanged", {
  # The indirect and total rows carry the covariance of the two `a` paths, that of the multivariate regression
  expect_pinned_ci(
    quiet_confint(demo_parallel(), parm = "effects"),
    c("indirect", "direct", "total"),
    c(0.29168583714058238, -0.10943170422557466, 0.30424628021897987,
      0.57309145965527464, 0.32178992083521207, 0.77288923318651470)
  )
})

test_that("Interaction (glm) confint() effects and components are unchanged", {
  med <- demo_interaction()
  expect_pinned_ci(
    quiet_confint(med, parm = "effects"),
    c("nde", "nie", "total"),
    c(0.026845486714029226, 0.39612312661770732, 0.61128241699995989,
      0.49065825829040755, 0.83810302010039461, 1.1404474747225786)
  )
  expect_pinned_ci(
    quiet_confint(med, parm = "components"),
    c("cde", "int_ref", "int_med", "pie"),
    c(-0.012427515752339385, -0.023784091779779783, 0.13266954660767988,
      0.19952256747799985, 0.44285307516846495, 0.1108622773680909,
      0.42152143721103291, 0.4805125954213893)
  )
})

test_that("Interaction (regmedint) confint() effects and components are unchanged", {
  skip_if_not_installed("regmedint")
  med <- demo_regmedint()
  expect_pinned_ci(
    quiet_confint(med, parm = "effects"),
    c("nde", "nie", "total"),
    c(0.026845486714029254, 0.39612312661770732, 0.61128241699995989,
      0.49065825829040749, 0.83810302010039461, 1.1404474747225786)
  )
  expect_pinned_ci(
    quiet_confint(med, parm = "components"),
    c("cde", "int_ref", "int_med", "pie"),
    c(-0.012427515752339385, -0.023784091779779762, 0.13266954660767988,
      0.19952256747799985, 0.44285307516846495, 0.11086227736809091,
      0.42152143721103291, 0.4805125954213893)
  )
})

# ==============================================================================
# Oracle A: lavaan := defined-parameter SEs (T2)
# ==============================================================================
#
# lavaan's := SEs are delta-method SEs on the same joint vcov, so the helper
# must match them. Extraction and the oracle share one labeled fit, which also
# exercises the extractor's alias rows under custom path labels.

lavaan_defined_se <- function(labeled_fit, label) {
  pe <- lavaan::parameterEstimates(labeled_fit)
  pe$se[pe$label == label]
}

expect_lavaan_oracle <- function(labeled, treatment, mediator, outcome, data) {
  fit_l <- lavaan::sem(labeled, data = data)
  med <- extract_mediation(fit_l, treatment = treatment, mediator = mediator,
                           outcome = outcome)
  expect_equal( # nolint: object_usage_linter.
    unname(.effect_se(med, c("nie", "nde", "te"))),
    c(lavaan_defined_se(fit_l, "ind"), lavaan_defined_se(fit_l, "cp"),
      lavaan_defined_se(fit_l, "tot")),
    tolerance = 1e-6
  )
}

test_that("helper matches lavaan := SEs for simple mediation", {
  skip_if_not_installed("lavaan")
  expect_lavaan_oracle(
    "mediator1 ~ aa*treatment + covariate1 + covariate2
     outcome ~ cp*treatment + bb*mediator1 + covariate1 + covariate2
     ind := aa*bb
     tot := aa*bb + cp",
    "treatment", "mediator1", "outcome", mediation_demo
  )
})

# tot sums every X -> Y path (te() for serial is the full total effect)
test_that("helper matches lavaan := SEs for serial mediation (2 mediators)", {
  skip_if_not_installed("lavaan")
  expect_lavaan_oracle(
    "mediator1 ~ aa*treatment + covariate1 + covariate2
     mediator2 ~ dd*mediator1 + sa2*treatment + covariate1 + covariate2
     outcome ~ cp*treatment + sb1*mediator1 + bb*mediator2 + covariate1 + covariate2
     ind := aa*dd*bb
     tot := aa*dd*bb + aa*sb1 + sa2*bb + cp",
    "treatment", c("mediator1", "mediator2"), "outcome", mediation_demo
  )
})

serial3_data <- function() {
  set.seed(7)
  n <- 500
  X <- stats::rbinom(n, 1, 0.5)
  M1 <- 0.5 * X + stats::rnorm(n)
  M2 <- 0.4 * M1 + 0.2 * X + stats::rnorm(n)
  M3 <- 0.4 * M2 + 0.1 * X + stats::rnorm(n)
  Y <- 0.3 * M3 + 0.2 * M1 + 0.2 * X + stats::rnorm(n)
  data.frame(X, M1, M2, M3, Y)
}

test_that("helper matches lavaan := SEs for serial mediation (3 mediators)", {
  skip_if_not_installed("lavaan")
  expect_lavaan_oracle(
    "M1 ~ aa*X
     M2 ~ sa2*X + d1*M1
     M3 ~ sa3*X + s13*M1 + d2*M2
     Y ~ cp*X + sb1*M1 + sb2*M2 + bb*M3
     ind := aa*d1*d2*bb
     tot := cp + aa*sb1 + sa2*sb2 + sa3*bb + aa*d1*sb2 + aa*s13*bb +
            sa2*d2*bb + aa*d1*d2*bb",
    "X", c("M1", "M2", "M3"), "Y", serial3_data()
  )
})

test_that("helper matches lavaan := SEs for parallel mediation", {
  skip_if_not_installed("lavaan")
  expect_lavaan_oracle(
    "mediator1 ~ a1*treatment + covariate1 + covariate2
     mediator3 ~ a2*treatment + covariate1 + covariate2
     outcome ~ cp*treatment + b1*mediator1 + b2*mediator3 + covariate1 + covariate2
     mediator1 ~~ mediator3
     ind := a1*b1 + a2*b2
     tot := a1*b1 + a2*b2 + cp",
    "treatment", c("mediator1", "mediator3"), "outcome", mediation_demo
  )
})

# ==============================================================================
# Oracle B: parametric bootstrap SDs (T2, T3)
# ==============================================================================

boot_sd <- function(med, statistic) {
  r <- bootstrap_mediation(statistic, method = "parametric",
                           mediation_data = med, n_boot = 20000, seed = 1)
  stats::sd(r@boot_estimates)
}

test_that("helper matches parametric-bootstrap SDs for lm-extracted objects", {
  simple <- demo_simple()
  expect_equal(.effect_se(simple, "te")[["te"]],
               boot_sd(simple, function(t) unname(t["a"] * t["b"] + t["c_prime"])),
               tolerance = 0.03)

  serial <- extract_mediation(
    lm(demo_formula("mediator1 ~ treatment"), data = mediation_demo),
    model_y = lm(demo_formula("outcome ~ treatment + mediator1 + mediator2"),
                 data = mediation_demo),
    treatment = "treatment", mediator = c("mediator1", "mediator2"),
    mediator_models = list(lm(demo_formula("mediator2 ~ treatment + mediator1"),
                              data = mediation_demo))
  )
  expect_equal(.effect_se(serial, "nie")[["nie"]],
               boot_sd(serial, function(t) unname(t["a"] * t["d1"] * t["b"])),
               tolerance = 0.03)

  parallel <- demo_parallel()
  expect_equal(.effect_se(parallel, "te")[["te"]],
               boot_sd(parallel, function(t) {
                 unname(t["a1"] * t["b1"] + t["a2"] * t["b2"] + t["c_prime"])
               }),
               tolerance = 0.03)
})

test_that("helper matches parametric-bootstrap SDs for interaction components", {
  med <- demo_interaction()
  # NIE = INTmed + PIE = a * (theta3 + b); CDE at m_star = 0 is c'
  expect_equal(.effect_se(med, "nie")[["nie"]],
               boot_sd(med, function(t) unname(t["a"] * (t["theta3"] + t["b"]))),
               tolerance = 0.03)
  expect_equal(.effect_se(med, "int_med")[["int_med"]],
               boot_sd(med, function(t) unname(t["a"] * t["theta3"])),
               tolerance = 0.03)
})

# ==============================================================================
# Interaction helper reproduces the pinned confint() SEs (T3)
# ==============================================================================

ci_half_width_se <- function(ci) {
  unname(ci[, 2] - ci[, 1]) / (2 * stats::qnorm(0.975))
}

test_that("interaction helper SEs equal the pinned confint() SEs (glm engine)", {
  med <- demo_interaction()
  expect_equal(unname(.effect_se(med, c("nde", "nie", "te"))),
               ci_half_width_se(quiet_confint(med, parm = "effects")),
               tolerance = 1e-10)
  expect_equal(unname(.effect_se(med, c("cde", "int_ref", "int_med", "pie"))),
               ci_half_width_se(quiet_confint(med, parm = "components")),
               tolerance = 1e-10)
})

test_that("interaction helper SEs equal the pinned confint() SEs (regmedint engine)", {
  skip_if_not_installed("regmedint")
  med <- demo_regmedint()
  expect_equal(unname(.effect_se(med, c("nde", "nie", "te"))),
               ci_half_width_se(quiet_confint(med, parm = "effects")),
               tolerance = 1e-10)
  expect_equal(unname(.effect_se(med, c("cde", "int_ref", "int_med", "pie"))),
               ci_half_width_se(quiet_confint(med, parm = "components")),
               tolerance = 1e-10)
})

test_that(".effect_se() rejects keys the class does not provide", {
  expect_error(.effect_se(demo_simple(), "cde"), "terms")
  expect_error(.effect_se(demo_simple(), character(0)), "terms")
})

test_that("confint(parm = 'effects') works for lavaan-extracted MediationData", {
  skip_if_not_installed("lavaan")
  fit <- lavaan::sem(
    "mediator1 ~ treatment + covariate1 + covariate2
     outcome ~ treatment + mediator1 + covariate1 + covariate2",
    data = mediation_demo
  )
  med <- extract_mediation(fit, treatment = "treatment", mediator = "mediator1",
                           outcome = "outcome")
  # Previously stopped: the method located a/b/c' by lm-style m_/y_ names
  ci <- quiet_confint(med, parm = "effects")
  expect_identical(rownames(ci), c("nie", "nde", "te"))
  expect_equal(ci_half_width_se(ci), unname(.effect_se(med, c("nie", "nde", "te"))),
               tolerance = 1e-12)
})

# ==============================================================================
# confint() for SerialMediationData (T5)
# ==============================================================================

demo_serial <- function() {
  extract_mediation(
    lm(demo_formula("mediator1 ~ treatment"), data = mediation_demo),
    model_y = lm(demo_formula("outcome ~ treatment + mediator1 + mediator2"),
                 data = mediation_demo),
    treatment = "treatment", mediator = c("mediator1", "mediator2"),
    mediator_models = list(lm(demo_formula("mediator2 ~ treatment + mediator1"),
                              data = mediation_demo))
  )
}

serial3_lm <- function() {
  d <- serial3_data()
  extract_mediation(
    lm(M1 ~ X, data = d), model_y = lm(Y ~ X + M1 + M2 + M3, data = d),
    treatment = "X", mediator = c("M1", "M2", "M3"),
    mediator_models = list(lm(M2 ~ X + M1, data = d), lm(M3 ~ X + M1 + M2, data = d))
  )
}

test_that("Serial confint() paths use paths() names and the alias SEs", {
  for (med in list(demo_serial(), serial3_lm())) {
    ci <- confint(med)
    k <- length(med@d_path)
    expect_identical(rownames(ci), names(paths(med)))
    alias <- c("a", paste0("d", seq_len(k)), "b", "c_prime")
    expect_equal(ci_half_width_se(ci), unname(sqrt(diag(med@vcov)[alias])),
                 tolerance = 1e-12)
    expect_equal(unname(rowMeans(ci)), unname(paths(med)), tolerance = 1e-12)
  }
  expect_identical(rownames(confint(serial3_lm()))[2:3], c("d21", "d32"))
})

test_that("Serial confint() effects equal estimate +/- z * helper SE", {
  for (med in list(demo_serial(), serial3_lm())) {
    expect_warning(ci <- confint(med, parm = "effects", level = 0.90),
                   "Normal approximation")
    expect_identical(rownames(ci), c("nie", "nde", "te"))
    est <- c(unname(nie(med)), unname(nde(med)), unname(te(med)))
    half <- stats::qnorm(0.95) * unname(.effect_se(med, c("nie", "nde", "te")))
    expect_equal(unname(ci[, 1]), est - half, tolerance = 1e-12)
    expect_equal(unname(ci[, 2]), est + half, tolerance = 1e-12)
    expect_identical(colnames(ci), c("5 %", "95 %"))
  }
})

test_that("Serial confint() validates its arguments", {
  med <- demo_serial()
  expect_error(confint(med, parm = "components"), "parm")
  expect_error(confint(med, level = 2), "level")
  expect_error(confint(med, method = "boot"), "bootstrap_mediation")
})

# ==============================================================================
# tidy() through the helper (T6)
# ==============================================================================

all_demo_objects <- function() {
  list(simple = demo_simple(), serial = demo_serial(),
       parallel = demo_parallel(), interaction = demo_interaction())
}

tidy_rows <- function(tt, terms) tt[match(terms, tt$term), , drop = FALSE]

test_that("tidy() effect CIs equal confint(parm = 'effects') for all classes", {
  objs <- all_demo_objects()
  # confint() row names per class, in tidy()'s nie/nde/te order
  ci_rows <- list(simple = c("nie", "nde", "te"), serial = c("nie", "nde", "te"),
                  parallel = c("indirect", "direct", "total"),
                  interaction = c("nie", "nde", "total"))
  for (nm in names(objs)) {
    tt <- tidy_rows(generics::tidy(objs[[nm]], conf_int = TRUE), c("nie", "nde", "te"))
    ci <- quiet_confint(objs[[nm]], parm = "effects")[ci_rows[[nm]], , drop = FALSE]
    expect_equal(tt$conf_low, unname(ci[, 1]), tolerance = 1e-12, info = nm)
    expect_equal(tt$conf_high, unname(ci[, 2]), tolerance = 1e-12, info = nm)
  }
  comp <- c("cde", "int_ref", "int_med", "pie")
  tt <- tidy_rows(generics::tidy(objs$interaction, conf_int = TRUE), comp)
  ci <- quiet_confint(objs$interaction, parm = "components")
  expect_equal(tt$conf_low, unname(ci[comp, 1]), tolerance = 1e-12)
})

test_that("tidy() is silent and reports numeric SEs for every row", {
  for (obj in all_demo_objects()) {
    expect_silent(tt <- generics::tidy(obj))
    expect_silent(generics::tidy(obj, conf_int = TRUE))
    expect_true(is.numeric(tt$std_error))
    expect_false(anyNA(tt$std_error))
    expect_false("pm" %in% tt$term)
  }
})

test_that("tidy() serial path SEs use the vcov aliases", {
  med <- serial3_lm()
  tt <- generics::tidy(med, type = "paths")
  expect_identical(tt$term, names(paths(med)))
  expect_equal(tt$std_error,
               unname(sqrt(diag(med@vcov)[c("a", "d1", "d2", "b", "c_prime")])),
               tolerance = 1e-12)
})

test_that("tidy() gives SEs for lavaan-extracted MediationData", {
  skip_if_not_installed("lavaan")
  fit <- lavaan::sem(
    "mediator1 ~ treatment + covariate1 + covariate2
     outcome ~ treatment + mediator1 + covariate1 + covariate2",
    data = mediation_demo
  )
  med <- extract_mediation(fit, treatment = "treatment", mediator = "mediator1",
                           outcome = "outcome")
  tt <- generics::tidy(med)
  expect_false(anyNA(tt$std_error))
})

test_that("glance() output is unchanged in shape", {
  g <- generics::glance(demo_simple())
  expect_named(g, c("nie", "nde", "te", "pm", "nobs", "converged"))
})

# A covariate `day` = `off` + 0..4 and its square; centering it (off = 0) is a change of parameters, so the fit with
# off = 0 is the reference for every effect and path
day_models <- function(off, product = TRUE, seed = 1) {
  d <- withr::with_seed(seed, {
    X <- stats::rnorm(200)
    c0 <- sample(0:4, 200, TRUE) - 2
    M <- 0.4 * X + 0.2 * c0 + 1 + stats::rnorm(200)
    data.frame(X = X, M = M, Y = 0.4 * M + 0.2 * X + 0.3 * X * M + stats::rnorm(200), day = c0 + off)
  })
  d$day2 <- d$day^2
  list(data = d, y = if (product) Y ~ X * M + day + day2 else Y ~ X + M + day + day2, m = M ~ X + day + day2)
}
day_fit <- function(off, se_type = "model", ...) {
  m <- day_models(off, ...)
  fit_mediation(m$y, m$m, data = m$data, treatment = "X", mediator = "M", se_type = se_type)
}
# the same fits with the covariance matrix of a function the user gives
day_extract <- function(off, vcov_fun, ...) {
  m <- day_models(off, ...)
  extract_mediation(stats::glm(m$m, data = m$data), model_y = stats::glm(m$y, data = m$data), treatment = "X",
                    mediator = "M", vcov_fun = vcov_fun)
}
day_se <- function(x, type = "all") {
  r <- generics::tidy(x, type = type)
  stats::setNames(r$std_error, r$term)
}
# the value and the messages of the vcov_inaccurate warnings
vcov_inaccurate <- "medfit_warning_vcov_inaccurate"
with_messages <- function(expr) {
  msg <- character()
  value <- withCallingHandlers(expr, warning = function(w) {
    # glm() itself can say this for a raw day number; the rounding of the platform decides
    if (identical(conditionMessage(w), "glm.fit: algorithm did not converge")) invokeRestart("muffleWarning")
    testthat::expect_s3_class(w, vcov_inaccurate)
    msg <<- c(msg, conditionMessage(w))
    invokeRestart("muffleWarning")
  })
  list(value = value, msg = msg)
}
mean_effects <- c("int_ref", "nde", "te")

test_that("a raw year is right and silent, with model-based and with sandwich standard errors", {
  for (se_type in c("model", "sandwich")) for (seed in 1:3) {
    expect_no_warning(raw <- day_se(day_fit(2018, se_type, seed = seed)))
    expect_equal(raw, day_se(day_fit(0, se_type, seed = seed)), tolerance = 0.01)
  }
})

test_that("standard errors that rounding decides are NA, with one warning that names them", {
  for (se_type in c("model", "sandwich")) {
    ref <- day_se(day_fit(0, se_type))
    x <- day_fit(20000, se_type)
    got <- with_messages(day_se(x))
    expect_length(got$msg, 1L)
    expect_match(got$msg, "These are NA: int_ref, nde, te. ", fixed = TRUE)
    expect_setequal(names(ref)[is.na(got$value)], mean_effects)
    # the paths and the indirect effect do not use the intercept: still right
    ok <- setdiff(names(ref), mean_effects)
    expect_equal(got$value[ok], ref[ok], tolerance = 1e-4)
  }
  # planted defect: without the check the values are wrong or NaN; the rounding of a platform can hit one by chance
  local({
    local_mocked_bindings(.lost_in_rounding = function(...) FALSE)
    raw <- vapply(1:6, function(s) suppressWarnings(day_se(day_fit(20000, seed = s))[["nde"]]), numeric(1))
    right <- vapply(1:6, function(s) day_se(day_fit(0, seed = s))[["nde"]], numeric(1))
    expect_gte(sum(is.na(raw) | abs(raw / right - 1) > 0.05), 3)
  })
  expect_warning(ci <- confint(x, parm = "effects"), class = vcov_inaccurate)
  expect_true(all(is.na(ci["nde", ])))
  expect_false(anyNA(ci["nie", ]))
})

test_that("a less accurate matrix from the user keeps its values with a warning, unless they are impossible", {
  skip_if_not_installed("sandwich")
  expect_no_warning(day_se(day_extract(0, sandwich::vcovHC)))
  year <- with_messages(day_se(day_extract(2018, sandwich::vcovHC)))
  expect_length(year$msg, 1L)
  expect_match(year$msg, "nde")
  ref <- day_se(day_fit(0, "sandwich"))
  expect_equal(year$value[c("a", "b", "c_prime", "nie")], ref[c("a", "b", "c_prime", "nie")], tolerance = 1e-3)
  # without a product the direct effect is a path, so a raw year does no harm
  expect_no_warning(day_se(day_extract(2018, sandwich::vcovHC, product = FALSE)))
  # no wrong value may pass unnamed, also with a raw day number, when the variances of the coefficients are negative
  # next to a huge positive one of the effect (a hole found in review)
  for (off in c(1000, 2018, 1e5)) for (seed in 1:12) {
    far <- with_messages(day_se(day_extract(off, sandwich::vcovHC, seed = seed)))
    right <- day_se(day_fit(0, "sandwich", seed = seed))
    wrong <- names(right)[!is.na(far$value) & abs(far$value / right - 1) > 0.05]
    named <- sub(".*can be wrong: ([^.]*)[.].*", "\\1", grep("can be wrong", far$msg, value = TRUE))
    named <- unlist(strsplit(named, ", "))
    expect_identical(setdiff(wrong, named), character(), label = paste("unnamed, offset", off, "seed", seed))
  }
})

test_that("what counts as lost in rounding", {
  lost <- .lost_in_rounding
  # beyond the largest value a covariance matrix allows, or negative, in every class
  for (regressions in c(TRUE, FALSE)) {
    expect_true(lost(1.01, 1, regressions))
    expect_true(lost(-0.01, 1, regressions))
    expect_false(lost(1 + 1e-12, 1, regressions))
    expect_false(lost(NA_real_, 1, regressions))
    expect_false(lost(0, 0, regressions))
  }
  expect_true(lost(-1e-11, 1, FALSE))
  expect_false(lost(-1e-13, 1, FALSE))
  expect_true(lost(1 + 1e-7, 1, FALSE))
  expect_false(lost(1 + 1e-9, 1, FALSE))
  # cancellation: only in separate regressions, where a constraint cannot fix the effect
  expect_true(lost(1e-15 / 1.1, 1, TRUE))
  expect_false(lost(1e-15 * 1.1, 1, TRUE))
  expect_true(lost(0, 1, TRUE))
  expect_false(lost(0, 1, FALSE))
  expect_false(lost(-1e-16, 1, FALSE))
})

test_that("a standard error near the limit is kept and named", {
  # CDE = c_prime + m_star * theta3, with a correlation that cancels all but a part of the variance
  m <- day_models(0)
  x <- fit_mediation(m$y, m$m, data = m$data, treatment = "X", mediator = "M", m_star = -1)
  local_mocked_bindings(.vcov_noise = function(vc) 0) # the alias rows no longer agree with the block set here
  near <- function(left) {
    v <- x@vcov
    p <- c("c_prime", "theta3")
    v[p, p] <- matrix(c(1, 1 - left, 1 - left, 1), 2)
    attr(x, "vcov") <- v
    with_messages(.effect_se(x, "cde"))
  }
  expect_match(near(2^-47)$msg, "These can be wrong: cde.", fixed = TRUE) # bound / variance 2.8e14
  expect_equal(unname(near(2^-47)$value), sqrt(2 * 2^-47))
  expect_match(near(2^-50)$msg, "These are NA: cde.", fixed = TRUE)       # 2.3e15
  expect_length(near(2^-44)$msg, 0L)                                      # 3.5e13
})

test_that("an effect that a constraint fixes has the standard error 0, not NA", {
  d <- withr::with_seed(5, {
    X <- stats::rnorm(150)
    M <- 0.4 * X + stats::rnorm(150)
    data.frame(X = X, M = M, Y = 0.3 * M - 0.1 * X + stats::rnorm(150))
  })
  x <- extract_mediation(fit_sem("M ~ a*X\nY ~ b*M + cp*X\ncp + a*b == 0", d), treatment = "X", mediator = "M")
  # the rounding of the variance is 0 or of either sign, so both are set here
  for (tiny in c(-1e-16, 1e-16)) {
    y <- x
    v <- x@vcov
    v["c_prime", "c_prime"] <- v["c_prime", "c_prime"] + tiny * max(diag(v))
    attr(y, "vcov") <- v
    expect_no_warning(se <- .effect_se(y, "te"))
    expect_lt(se, 1e-7)
  }
})

test_that("noise and asymmetry are measured on the scale of the standard errors", {
  V <- function(r) matrix(c(1, r, r, 1), 2, dimnames = list(c("p", "q"), c("p", "q")))
  k <- outer(c(1e5, 1e-5), c(1e5, 1e-5))
  expect_identical(.vcov_noise(V(0.5)), 0)
  expect_equal(.vcov_noise(V(1.1) * k), 0.1)
  three <- diag(3)
  three[1, 2] <- 0.3
  expect_equal(.vcov_noise(three), 0.3)
  expect_equal(.row_asymmetry(three), c(0.3, 0.3, 0))
  # a missing entry elsewhere does not switch the check off
  three[3, 3] <- NA
  expect_equal(.row_asymmetry(three)[1:2], c(0.3, 0.3))
})

test_that("one bad block does not touch the standard errors that do not use it", {
  x <- demo_simple()
  v <- x@vcov
  ref <- day_se(x)
  nm <- c("m_(Intercept)", "y_(Intercept)")
  v[nm[1], nm[2]] <- 0.5 * sqrt(prod(diag(v)[nm]))
  attr(x, "vcov") <- v
  expect_no_warning(got <- day_se(x))
  expect_identical(got, ref)
  v["a", "b"] <- 0.5 * sqrt(v["a", "a"] * v["b", "b"])
  attr(x, "vcov") <- v
  got <- with_messages(day_se(x))
  expect_match(got$msg[1], "These can be wrong: a, b.", fixed = TRUE)
  expect_identical(got$value[c("a", "b", "c_prime")], ref[c("a", "b", "c_prime")])
})

test_that("a noisy matrix is no reason to doubt an effect that does not cancel", {
  skip_if_not_installed("sandwich")
  x <- day_extract(200, sandwich::vcovHC)
  expect_gt(.vcov_noise(x@vcov), 1e-12)
  expect_no_warning(.effect_se(x, c("nie", "cde")))
})

test_that("several mediators: a raw year gives the standard errors of the centered year", {
  joint <- function(off, seed) {
    d <- withr::with_seed(seed, {
      X <- stats::rbinom(200, 1, 0.5)
      c0 <- sample(0:4, 200, TRUE) - 2
      M1 <- 0.4 * X + 0.2 * c0 + 1 + stats::rnorm(200)
      M2 <- 0.3 * X + 0.2 * c0 + 0.5 * M1 + stats::rnorm(200)
      data.frame(X, M1, M2, year = c0 + off, Y = 0.4 * M1 + 0.3 * M2 + 0.3 * X * M1 + stats::rnorm(200))
    })
    fit <- function(f) stats::glm(f, data = d)
    extract_mediation(fit(M1 ~ X + year + I(year^2)), model_y = fit(Y ~ X * M1 + M2 + year + I(year^2)),
                      treatment = "X", mediator = c("M1", "M2"), mediator_models = list(fit(M2 ~ X + year + I(year^2))))
  }
  for (seed in 1:3) {
    raw <- joint(2018, seed)
    expect_lt(.vcov_noise(raw@vcov), 1e-12)
    expect_no_warning(se <- day_se(raw))
    expect_equal(se, day_se(joint(0, seed)), tolerance = 0.01)
  }
})

test_that("a covariance matrix with names on one side only, or columns in another order, gives the same results", {
  d <- withr::with_seed(1, {
    X <- stats::rbinom(200, 1, 0.5)
    C <- stats::rnorm(200)
    M <- 0.5 * X + 0.3 * C + stats::rnorm(200)
    data.frame(X, C, M, Y = 0.2 * X + 0.3 * M + 0.2 * X * M + stats::rnorm(200))
  })
  boot <- function(x) {
    bootstrap_mediation(function(t) t[["a"]] * t[["b"]], method = "parametric", mediation_data = x, n_boot = 50,
                        seed = 1)
  }
  for (y in list(Y ~ X * M + C, Y ~ X + M + C)) {
    x <- extract_mediation(stats::lm(M ~ X + C, d), model_y = stats::lm(y, d), treatment = "X", mediator = "M")
    v <- x@vcov
    n <- ncol(v)
    changed <- list(
      rows = `colnames<-`(v, NULL),
      columns = `rownames<-`(v, NULL),
      order = v[, c(2, 1, n, 3:(n - 1))]
    )
    for (vc in changed) {
      other <- x
      other@vcov <- vc
      expect_no_warning(got <- tidy(other, conf_int = TRUE))
      expect_equal(got, tidy(x, conf_int = TRUE))
      expect_equal(suppressWarnings(confint(other, parm = "effects")), suppressWarnings(confint(x, parm = "effects")))
      expect_equal(boot(other)@boot_estimates, boot(x)@boot_estimates)
    }
  }
})

test_that("INTref with a raw day number is NA at every m_star", {
  # where m_star is the mean of the mediator without treatment, only the terms of that mean are left
  m <- day_models(20000)
  fit <- function(at) {
    fit_mediation(m$y, m$m, data = m$data, treatment = "X", mediator = "M", m_star = at)
  }
  at <- .effect_gradients(fit(0))$int_ref[["theta3"]]
  for (m_star in c(0, at)) {
    expect_warning(se <- .effect_se(fit(m_star), "int_ref"), class = "medfit_warning_vcov_inaccurate")
    expect_true(is.na(se))
  }
})

test_that("a constraint that fixes an effect of a lavaan fit with a product gives 0 and no warning", {
  skip_if_not_installed("lavaan")
  d <- withr::with_seed(1, {
    X <- stats::rnorm(300)
    M <- 0.4 * X + stats::rnorm(300)
    data.frame(X, M, XM = X * M, Y = 0.3 * M + 0.2 * X + 0.2 * X * M + stats::rnorm(300))
  })
  for (case in list(c("cp == t", "cde"), c("b + t == 0", "nie"))) {
    fit <- lavaan::sem(paste("M ~ a*X; Y ~ b*M + cp*X + t*XM;", case[1]), d, meanstructure = TRUE)
    x <- extract_mediation(fit, treatment = "X", mediator = "M", interaction = "XM", m_star = -1)
    expect_no_warning(se <- .effect_se(x, case[2]))
    expect_lt(se[[1]], 1e-6)
    expect_no_warning(bootstrap_mediation(function(t) t[["a"]], method = "parametric", mediation_data = x, n_boot = 50,
                                          seed = 1))
  }
})

test_that("which matrices and fits count as inaccurate", {
  expect_true(.effects_lost_in_rounding(day_fit(20000)))
  expect_false(.effects_lost_in_rounding(day_fit(0)))
  # sem engine labels that look like coefficients, with a constraint that makes the matrix singular
  d <- withr::with_seed(5, {
    X <- stats::rnorm(150)
    M <- 0.4 * X + stats::rnorm(150)
    data.frame(X, M, Y = 0.3 * M - 0.1 * X + stats::rnorm(150))
  })
  x <- extract_mediation(fit_sem("M ~ a*X\nY ~ b*M + cp*X\na == b", d), treatment = "X", mediator = "M")
  expect_false(.coefficients_nearly_dependent(x))
  # a small difference between the triangles is no reason to doubt a path or an effect
  x <- demo_simple()
  v <- x@vcov
  v["a", "b"] <- v["b", "a"] + 0.004 * sqrt(v["a", "a"] * v["b", "b"])
  attr(x, "vcov") <- v
  expect_no_warning(.effect_se(x, "nie"))
  expect_no_warning(.path_se(x, c("a", "b")))
  # the limit for nearly dependent coefficients, from both sides
  for (case in list(list(2^-48, TRUE), list(2^-47, FALSE))) {
    nm <- c("m_(Intercept)", "m_X")
    attr(x, "vcov") <- matrix(c(1, 1 - case[[1]], 1 - case[[1]], 1), 2, dimnames = list(nm, nm))
    expect_identical(.coefficients_nearly_dependent(x), case[[2]])
  }
})

test_that("the total effect of a mediator nearly equal to the treatment is NA, not 0", {
  d <- withr::with_seed(1, {
    X <- stats::rnorm(300)
    M <- X + 1e-9 * stats::rnorm(300)
    data.frame(X, M, Y = X + M + stats::rnorm(300))
  })
  x <- extract_mediation(stats::glm(M ~ X, data = d), model_y = stats::glm(Y ~ X + M, data = d),
                         treatment = "X", mediator = "M")
  expect_warning(se <- .effect_se(x, "te"), class = "medfit_warning_vcov_inaccurate")
  expect_true(is.na(se))
})

test_that("an effect that uses a path with a negative variance is NA", {
  x <- demo_simple()
  v <- x@vcov
  v["a", "a"] <- -v["a", "a"] / 5
  attr(x, "vcov") <- v
  expect_warning(se <- .effect_se(x, c("nie", "nde")), "These are NA: nie.", fixed = TRUE)
  expect_true(is.na(se[["nie"]]))
  expect_false(is.na(se[["nde"]]))
})

test_that("a term that was not estimated does not hide the noise of a covariance matrix", {
  v <- matrix(c(1, 0.5, 0.501, 1), 2)
  wide <- matrix(NA_real_, 3, 3)
  wide[1:2, 1:2] <- v
  expect_equal(.vcov_noise(wide), .vcov_noise(v))
  expect_gt(.vcov_noise(v), 1e-4)
})
