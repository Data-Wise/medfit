# Probe functions shared by the lavaan comparison tests (test-lavaan-comparison.R, test-sem-settings-lavaan-probe.R)
# and the monthly lavaan-drift gate (tests/sim/lavaan-drift-gate.R), which sources this file after
# helper-sem-settings.R.
# Moved out of the two test files unchanged (same names, seeds and results) so that the gate runs the same probes as the
# tests. Definitions only: nothing here runs at load time and nothing skips, so the gate works with CI=true.
#   lc_*  the estimators row of the lavaan comparison article: what medfit reports against lavaan for each estimator
#   lp_*  the settings registry against lavaan's resolved options (the D6 probe)

lc_se <- function(x) sqrt(diag(if (inherits(x, "lavaan")) lavaan::vcov(x) else vcov(x)))

# The estimators row is scope-aware (grill D8): the scope is the ML family, and each in-scope estimator is probed on its
# own against the installed lavaan, never against the formals. The same overidentified model, fitted to a skewed seeded
# data set where the plain and every scaled statistic differ and no p-value sits at 0 or 1, is fitted by the fitter and
# by lavaan under each of ML, MLR, MLF, MLM, MLMV and MLMVS, comparing what the row claims for that estimator:
#   all:            estimates, chi-square, df and its p-value
#   all:            standard errors (ML's against lavaan's `information = "observed"`, which is medfit's default;
#                   lavaan's own default is expected, the information row's "Different by design")
#   MLR to MLMVS:   chisq_scaled, scaling_factor, p_value_scaled
#   MLMV:           plus shift_parameter; MLMVS: plus df_scaled (fractional)
# The fixture is one unconstrained model; the constraint and FIML restrictions in the cell are not probed here. The
# out-of-scope estimators (GLS, ULS, WLS, DWLS; WLSMV is categorical and has no continuous reference here, its refusal
# is tested below) are not parity claims: they must be refused with a classed error. Each is "refused", "agrees"
# (estimates, standard errors and chi-square match lavaan's) or "wrong" (a number that is not lavaan's, or an unclassed
# crash). `oos_accepted` is whether any is not refused, `oos_agrees` whether none is wrong, `oos_refused` whether every
# one is refused. A wrong one is Unsupported; one that agrees leaves the status, and `oos_refused` goes FALSE so the
# cell's "refused" is visibly stale.
# Each in-scope estimator is "agrees", "refused" (a `medfit_error*` condition) or "wrong" (a number that is not
# lavaan's, or a crash); `lc_estimator_status()` turns that into Supported, Partial or Unsupported. Injecting a fitter
# lets a regression plant a wrong number, a silently ignored argument or a refusal.
lc_ml_family <- c("ML", "MLR", "MLF", "MLM", "MLMV", "MLMVS")
lc_out_of_scope <- c("GLS", "ULS", "WLS", "DWLS")
lc_estimator_model <- "m1 ~ x\nm2 ~ x\ny ~ m1 + m2"
lc_estimator_data <- function(seed = 20261211, n = 400) {
  withr::with_seed(seed, {
    x <- stats::rexp(n) - 1
    m1 <- 0.5 * x + stats::rexp(n) - 1
    m2 <- 0.3 * x + (stats::rchisq(n, 2) - 2) / 2
    data.frame(x = x, m1 = m1, m2 = m2,
               y = 0.4 * m1 + 0.3 * m2 + 0.1 * x + (stats::rexp(n) - 1) * (1 + 0.5 * abs(x)))
  }, .rng_kind = "Mersenne-Twister", .rng_normal_kind = "Inversion", .rng_sample_kind = "Rejection")
}
# Numbers agree within `tol`: same length (and not empty), no NA; when both are named, the names must be the same
# unique set and are matched by name, so a swapped label fails where a positional comparison would pass.
lc_near <- function(x, y, tol = 1e-5) {
  if (length(x) == 0L || length(x) != length(y) || anyNA(c(x, y))) return(FALSE)
  if (!is.null(names(x)) && !is.null(names(y))) {
    if (anyDuplicated(names(x)) || !setequal(names(x), names(y))) return(FALSE)
    y <- y[names(x)]
  }
  isTRUE(all(abs(unname(x) - unname(y)) < tol))
}
lc_estimator_evidence <- function(fitter = fit_sem) {
  d <- lc_estimator_data()
  lv <- function(est, ...) {
    suppressWarnings(lavaan::sem(lc_estimator_model, d, fixed.x = TRUE, meanstructure = TRUE, estimator = est, ...))
  }
  # an error of a `medfit_error*` class is a refusal; any other error is a crash and counts as a wrong result, never as
  # a refusal
  run <- function(...) {
    tryCatch(
      list(fit = suppressMessages(suppressWarnings(fitter(lc_estimator_model, d, ...))), refused = FALSE),
      error = function(e) list(fit = NULL, refused = any(startsWith(class(e), "medfit_error")))
    )
  }
  near <- lc_near
  # the claims: what lavaan reports for `est`, and what medfit's fit reports, as named numeric vectors to compare
  claims <- function(f, ref, est) {
    g <- generics::glance(f)
    pick <- function(...) unlist(g[c(...)], use.names = FALSE)
    theirs <- list(coef = lavaan::coef(ref), chisq = lavaan::fitMeasures(ref, c("chisq", "df", "pvalue")))
    ours <- list(coef = coef(f), chisq = pick("chisq", "df", "p_value"))
    theirs$se <- lc_se(if (est == "ML") lv("ML", information = "observed") else ref)
    ours$se <- lc_se(f)
    if (est %in% c("MLR", "MLM", "MLMV", "MLMVS")) {
      theirs$scaled <- lavaan::fitMeasures(ref, c("chisq.scaled", "chisq.scaling.factor", "pvalue.scaled"))
      ours$scaled <- pick("chisq_scaled", "scaling_factor", "p_value_scaled")
    }
    if (est == "MLMV") {
      # `[<- list(...)`, never `$<- NULL`: a lavaan that drops the element must fail the comparison, not skip it
      theirs["shift"] <- list(lavaan::lavInspect(ref, "test")$scaled.shifted$shift.parameter)
      ours$shift <- pick("shift_parameter")
    }
    if (est == "MLMVS") {
      theirs$df_scaled <- lavaan::fitMeasures(ref, "df.scaled")
      ours$df_scaled <- pick("df_scaled")
    }
    all(vapply(names(theirs), function(k) near(ours[[k]], theirs[[k]]), logical(1)))
  }
  agrees <- function(f, est) isTRUE(tryCatch(claims(f, lv(est), est), error = function(e) FALSE))
  # "agrees": every claimed quantity matches lavaan; "refused": a classed medfit error; "wrong": anything else
  one <- function(r, est, check) {
    if (is.null(r$fit)) return(if (r$refused) "refused" else "wrong")
    if (isTRUE(tryCatch(check(r$fit, est), error = function(e) FALSE))) "agrees" else "wrong"
  }
  combine <- function(states) {
    if (any(states == "wrong")) "wrong" else if (any(states == "refused")) "refused" else "agrees"
  }
  # ML is the fit with no `estimator` argument and with `estimator = "ML"`; both must agree
  state <- function(est) {
    runs <- if (est == "ML") list(run(), run(estimator = "ML")) else list(run(estimator = est))
    combine(vapply(runs, one, character(1), est = est, check = agrees))
  }
  oos_agrees <- function(f, e) {
    ref <- lv(e, ordered = FALSE) # lavaan asks DWLS for `ordered`; the data here are continuous
    near(coef(f), lavaan::coef(ref)) && near(lc_se(f), lc_se(ref)) &&
      near(generics::glance(f)$chisq, lavaan::fitMeasures(ref, "chisq")[[1L]])
  }
  oos <- vapply(lc_out_of_scope, function(e) one(run(estimator = e), e, oos_agrees), character(1))
  list(
    family = vapply(stats::setNames(lc_ml_family, lc_ml_family), state, character(1)),
    oos_accepted = any(oos != "refused"), oos_agrees = all(oos != "wrong"), oos_refused = all(oos == "refused")
  )
}

# The in-scope estimators that do not match lavaan, in family order (empty when all six agree).
lc_estimator_failing <- function(evidence) names(evidence$family)[evidence$family != "agrees"]

# Supported only when all six in-scope estimators match lavaan. Unsupported when an estimator returns a number that is
# not lavaan's (ML, any other in-scope estimator, or an out-of-scope one that is taken): a silently wrong result is
# worse than a missing feature (maintainer decision 2026-12-11). Partial when ML matches, nothing is wrong and an
# in-scope estimator is refused with a classed error; `lc_estimator_failing()` names the estimators that fail.
lc_estimator_status <- function(evidence) {
  fam <- evidence$family
  if (fam[["ML"]] != "agrees" || any(fam == "wrong") || (evidence$oos_accepted && !evidence$oos_agrees)) {
    "Unsupported"
  } else if (any(fam == "refused")) {
    "Partial"
  } else {
    "Supported"
  }
}

# ---- the settings registry against lavaan's resolved options (test-sem-settings-lavaan-probe.R, D6) ----

lp_keys <- function(fit) {
  o <- lavaan::lavInspect(fit, "options")
  scaled <- setdiff(o$test, c("standard", "browne.residual.nt.model", "browne.residual.nt"))
  orig <- fit@Options$estimator.orig
  pt <- lavaan::parTable(fit)
  list(
    estimator = if (is.null(orig) || identical(orig, "default")) "ML" else orig,
    test = if (length(scaled)) scaled[1L] else "standard", se = o$se, information = o$information[1L],
    fixed_x = sort(unique(pt$lhs[pt$exo == 1L]), method = "radix"), meanstructure = o$meanstructure,
    missing = o$missing,
    # additive, for the lavaan-drift gate: the estimator lavaan resolved (`estimator` above reports the call and says
    # "ML" for the default), and the full `test` and `information` vectors (`test` and `information` above keep their
    # first element, which the registry probe compares)
    estimator_effective = o$estimator, test_all = paste(o$test, collapse = "+"),
    information_all = paste(o$information, collapse = "+")
  )
}

lp_data <- function() ss_data()
lp_na_data <- function() {
  d <- ss_data()
  d$M[c(5, 40, 90)] <- NA
  d$Y[c(12, 60)] <- NA
  d
}
lp_m <- "M ~ X + C\nY ~ M + X + C"

# products, a latent outcome, sampling weights and a factor predictor (lavaan fits all four; the factor is given to
# lavaan as its dummy columns)
lp_prod_data <- function() {
  withr::local_seed(8)
  n <- 300L
  x <- stats::rnorm(n)
  z <- stats::rnorm(n)
  l <- 0.5 * x + 0.3 * z + 0.3 * x * z + stats::rnorm(n)
  d <- data.frame(y1 = l + stats::rnorm(n), y2 = 0.8 * l + stats::rnorm(n), y3 = 0.7 * l + stats::rnorm(n),
                  y4 = 0.6 * l + stats::rnorm(n), X = x, Z = z, M = 0.4 * x + stats::rnorm(n))
  d$Y <- 0.3 * d$M + 0.2 * x + 0.2 * z + 0.25 * x * z + stats::rnorm(n)
  d$w0 <- stats::runif(n, 0.5, 2)
  d
}
lp_factor_data <- function() {
  withr::local_seed(12)
  n <- 300L
  d <- data.frame(X = stats::rnorm(n), C = stats::rnorm(n))
  d$M <- 0.45 * d$X + stats::rnorm(n)
  d$Y <- 0.35 * d$M + 0.2 * d$C + stats::rnorm(n)
  d$g <- factor(sample(c("a", "b", "c"), n, TRUE))
  d
}
lp_factor_lav_data <- function() {
  d <- lp_factor_data()
  mm <- stats::model.matrix(~g, d)
  d$g_b <- mm[, "gb"]
  d$g_c <- mm[, "gc"]
  d
}
lp_lat <- "F =~ y1 + y2 + y3 + y4\nF ~ X + Z + X:Z"

# case: name, model, data, medfit args, lavaan args for "the same configuration", lavaan args for "the defaults"
lp_cases <- function() {
  d <- lp_data()
  wd <- lp_data()
  wd$w0 <- stats::runif(nrow(wd), 0.5, 2)
  tl <- ss_data_twolevel()
  list(
    list(name = "default ML", model = lp_m, data = d, medfit = list(), lav_same = list(information = "observed",
                                                                                       meanstructure = TRUE)),
    list(name = "MLR", model = lp_m, data = d, medfit = list(estimator = "MLR"),
         lav_same = list(estimator = "MLR", meanstructure = TRUE)),
    list(name = "MLM", model = lp_m, data = d, medfit = list(estimator = "MLM"),
         lav_same = list(estimator = "MLM", meanstructure = TRUE)),
    list(name = "MLMV", model = lp_m, data = d, medfit = list(estimator = "MLMV"),
         lav_same = list(estimator = "MLMV", meanstructure = TRUE)),
    list(name = "MLMVS", model = lp_m, data = d, medfit = list(estimator = "MLMVS"),
         lav_same = list(estimator = "MLMVS", meanstructure = TRUE)),
    list(name = "MLF", model = lp_m, data = d, medfit = list(estimator = "MLF"),
         lav_same = list(estimator = "MLF", meanstructure = TRUE)),
    list(name = "lavaan-like ML", model = lp_m, data = d,
         medfit = list(information = "expected", meanstructure = FALSE, fixed_x = TRUE),
         lav_same = list(information = "expected", meanstructure = FALSE, fixed.x = TRUE)),
    list(name = "fixed_x FALSE, no means", model = lp_m, data = d,
         medfit = list(fixed_x = FALSE, meanstructure = FALSE, information = "expected"),
         lav_same = list(fixed.x = FALSE, meanstructure = FALSE, information = "expected")),
    list(name = "meanstructure TRUE, fixed_x FALSE", model = lp_m, data = d,
         medfit = list(fixed_x = FALSE, meanstructure = TRUE, information = "expected"),
         lav_same = list(fixed.x = FALSE, meanstructure = TRUE, information = "expected")),
    list(name = "sandwich SEs under ML", model = lp_m, data = d, medfit = list(se_type = "sandwich"),
         lav_same = list(se = "robust.huber.white", information = "observed", meanstructure = TRUE)),
    list(name = "intercept statement", model = paste0(lp_m, "\nM ~ 1"), data = d,
         medfit = list(fixed_x = TRUE, information = "expected"),
         lav_same = list(fixed.x = TRUE, information = "expected")),
    list(name = "variance statement frees an exogenous variable", model = paste0(lp_m, "\nX ~~ X"), data = d,
         medfit = list(information = "expected", meanstructure = FALSE),
         lav_same = list(information = "expected", meanstructure = FALSE)),
    list(name = "covariance statement frees both", model = paste0(lp_m, "\nX ~~ C"), data = d,
         medfit = list(information = "expected", meanstructure = FALSE),
         lav_same = list(information = "expected", meanstructure = FALSE)),
    list(name = "FIML", model = "M ~ X\nY ~ M + X", data = lp_na_data(),
         medfit = list(missing = "fiml", fixed_x = FALSE),
         lav_same = list(missing = "fiml", fixed.x = FALSE)),
    list(name = "product of exogenous variables, ML", model = "Y ~ M + X + Z + X:Z\nM ~ X", data = lp_prod_data(),
         medfit = list(information = "observed"), lav_same = list(information = "observed", meanstructure = TRUE)),
    list(name = "product of exogenous variables, MLR", model = "Y ~ M + X + Z + X:Z\nM ~ X", data = lp_prod_data(),
         medfit = list(estimator = "MLR"), lav_same = list(estimator = "MLR", meanstructure = TRUE)),
    list(name = "latent outcome with a product, ML", model = lp_lat, data = lp_prod_data(),
         medfit = list(information = "observed"), lav_same = list(information = "observed", meanstructure = TRUE)),
    list(name = "product of an endogenous variable, sandwich", model = "M ~ X\nY ~ M + X + M:X", data = lp_prod_data(),
         # lavaan does not fix a product column with an endogenous factor (its exo set is X only), while the engine
         # holds it fixed with X, so the "used" fixed sets cannot be configured alike: the probe leaves that column out
         # of the "used" comparison; the "default" column (X only) is compared as it is, and the logLik claim has
         # its own oracle below
         drop_x = "M:X", medfit = list(se_type = "sandwich"),
         lav_same = list(se = "robust.huber.white", information = "observed", meanstructure = TRUE)),
    list(name = "sampling weights, sandwich", model = lp_m, data = wd,
         medfit = list(se_type = "sandwich", weights = wd$w0),
         lav_same = list(sampling.weights = "w0", meanstructure = TRUE)),
    list(name = "factor predictor", model = "M ~ g + C\nY ~ M + g + C", data = lp_factor_data(),
         lav_model = "M ~ g_b + g_c + C\nY ~ M + g_b + g_c + C", lav_data = lp_factor_lav_data(),
         medfit = list(information = "expected", meanstructure = FALSE),
         lav_same = list(information = "expected", meanstructure = FALSE)),
    list(name = "two-level", model = ss_model_twolevel, data = tl, medfit = list(cluster = "cluster"),
         lav_same = list(cluster = "cluster", fixed.x = FALSE, information = "observed"))
  )
}

# B5 (2026-12-11): typical default fits (`fit_sem()` with default arguments) on the bundled demo data; probed against
# lavaan's own defaults only, because medfit's defaults are the question. `fit_mediation(engine = "sem")` returns a
# MediationData and passes these same defaults to `fit_sem()`, so it is not a separate case.
lp_default_cases <- function() {
  d <- mediation_demo
  mk <- function(name, model) list(name = name, model = model, data = d, medfit = list(), default_only = TRUE)
  list(
    mk("demo simple mediation", "mediator1 ~ treatment\noutcome ~ mediator1 + treatment"),
    mk("demo labeled paths", "mediator1 ~ a*treatment\noutcome ~ b*mediator1 + treatment\nab := a*b"),
    mk("demo with covariates", paste0("mediator1 ~ treatment + covariate1 + covariate2\n",
                                      "outcome ~ mediator1 + treatment + covariate1 + covariate2")),
    mk("demo serial", paste0("mediator1 ~ treatment\nmediator2 ~ mediator1 + treatment\n",
                             "outcome ~ mediator2 + mediator1 + treatment")),
    mk("demo parallel", paste0("mediator1 ~ treatment\nmediator2 ~ treatment\n",
                               "outcome ~ mediator1 + mediator2 + treatment\nmediator1 ~~ mediator2")),
    mk("demo parallel with covariate", paste0("mediator1 ~ treatment + covariate1\n",
                                              "mediator2 ~ treatment + covariate1\n",
                                              "outcome ~ mediator1 + mediator2 + treatment + covariate1\n",
                                              "mediator1 ~~ mediator2")),
    mk("demo serial, three mediators", paste0("mediator1 ~ treatment\nmediator2 ~ mediator1 + treatment\n",
                                              "mediator3 ~ mediator2 + treatment\n",
                                              "outcome ~ mediator3 + mediator1 + treatment")),
    mk("demo over-identified", "mediator1 ~ treatment + covariate1\noutcome ~ mediator1 + covariate2"),
    mk("demo with an interaction outcome", paste0("mediator1 ~ treatment + covariate1\n",
                                                  "outcome_int ~ mediator1 + treatment + covariate1")),
    mk("demo serial with a covariate", paste0("mediator1 ~ treatment + covariate1\n",
                                              "mediator2 ~ mediator1 + treatment + covariate1\n",
                                              "outcome ~ mediator2 + treatment + covariate1")),
    mk("demo parallel, over-identified", paste0("mediator1 ~ treatment\nmediator2 ~ treatment\n",
                                                "outcome ~ mediator1 + mediator2\nmediator1 ~~ mediator2"))
  )
}

lp_lavaan <- function(model, data, args) {
  suppressWarnings(suppressMessages(do.call(lavaan::sem, c(list(model, data), args))))
}

# One data frame of comparisons for a case; `ok` is FALSE where the registry and lavaan disagree.
lp_probe <- function(case) {
  fit <- suppressWarnings(suppressMessages(do.call(fit_sem, c(list(case$model, case$data), case$medfit))))
  f <- medfit:::.sem_settings_features(fit)
  u <- medfit:::.sem_settings_used(f)
  d <- medfit:::.sem_lavaan_defaults(f)
  def_args <- if (!is.null(case$medfit$cluster)) list(cluster = case$medfit$cluster) else list()
  lav_model <- if (is.null(case$lav_model)) case$model else case$lav_model
  lav_data <- if (is.null(case$lav_data)) case$data else case$lav_data
  lav_def <- lp_keys(lp_lavaan(lav_model, lav_data, def_args))
  default_only <- isTRUE(case$default_only)
  lav_same <- if (!default_only) lp_keys(lp_lavaan(lav_model, lav_data, case$lav_same))
  set <- function(v) paste(sort(setdiff(v, case$drop_x), method = "radix"), collapse = ",")
  set_all <- function(v) paste(sort(v, method = "radix"), collapse = ",")
  row <- function(kind, field, registry, lavaan) {
    data.frame(case = case$name, kind = kind, field = field, registry = as.character(registry),
               lavaan = as.character(lavaan), ok = identical(as.character(registry), as.character(lavaan)),
               stringsAsFactors = FALSE)
  }
  out <- rbind(
    row("default", "estimator", d$estimator, lav_def$estimator),
    row("default", "test", d$test, lav_def$test), row("default", "se", d$se, lav_def$se),
    row("default", "information", d$information, lav_def$information),
    row("default", "fixed_x", set_all(d$fixed_x), set_all(lav_def$fixed_x)),
    row("default", "meanstructure", d$meanstructure, lav_def$meanstructure),
    row("default", "missing", d$missing, lav_def$missing)
  )
  if (default_only) return(out)
  rbind(
    out,
    row("used", "estimator", u$estimator, lav_same$estimator),
    if (!identical(u$test, "n/a")) row("used", "test", u$test, lav_same$test),
    row("used", "se", u$se, lav_same$se), row("used", "information", u$information, lav_same$information),
    row("used", "fixed_x", set(u$fixed_x), set(lav_same$fixed_x)),
    row("used", "meanstructure", u$meanstructure, lav_same$meanstructure),
    row("used", "missing", u$missing, switch(lav_same$missing, ml = "ml", lav_same$missing))
  )
}

lp_all <- function() do.call(rbind, lapply(c(lp_cases(), lp_default_cases()), lp_probe))

# The estimator table against lavaan fitted with each estimator; one row per estimator and field.
lp_estimator_table <- function() {
  d <- lp_data()
  reg_all <- medfit:::.sem_lavaan_estimator_options()
  do.call(rbind, lapply(names(reg_all), function(e) {
    k <- lp_keys(lp_lavaan(lp_m, d, list(estimator = e)))
    reg <- reg_all[[e]]
    data.frame(estimator = e, field = c("estimator", "test", "se", "information"),
               registry = c(e, unname(reg[c("test", "se", "information")])),
               lavaan = c(k$estimator, k$test, k$se, k$information), stringsAsFactors = FALSE)
  }))
}

# The information verdict against lavaan's own flip, on models with products (lavaan fits them): one row per model and
# estimator. `lavaan_moved` is whether lavaan's standard errors move when information goes from observed to expected;
# `registry_can_change` and `registry_measured` are the settings registry's verdict for the medfit fit with the same
# estimator. Where the registry measures, it must agree with lavaan; where the engine refuses expected information the
# row is "not measured".
lp_information_flip <- function() {
  d <- lp_prod_data()
  models <- c(exo = "Y ~ M + X + Z + X:Z\nM ~ X", latent = lp_lat)
  do.call(rbind, lapply(names(models), function(nm) {
    do.call(rbind, lapply(c("ML", "MLR"), function(est) {
      se <- function(info) {
        f <- lp_lavaan(models[[nm]], d, list(estimator = est, information = info))
        lavaan::parameterEstimates(f)$se
      }
      moved <- max(abs(se("observed") - se("expected")), na.rm = TRUE) > 1e-6
      fit <- suppressWarnings(suppressMessages(fit_sem(models[[nm]], d, estimator = est)))
      tab <- medfit:::.sem_settings_table(fit)
      row <- tab[tab$setting == "information", ]
      data.frame(model = nm, estimator = est, lavaan_moved = moved, registry_can_change = row$can_change,
                 registry_measured = row$measured, stringsAsFactors = FALSE)
    }))
  }))
}
