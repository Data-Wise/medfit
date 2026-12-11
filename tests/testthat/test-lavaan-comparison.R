# Consistency guard for the lavaan comparison article (T20): every row of the feature table has a probe that
# computes its status from live behavior, the status in the article equals the probe's, and a planted edit to a
# row is caught. Skips when the vignettes or lavaan are absent.

# long run: skipped on CRAN to keep the check short; runs with NOT_CRAN=true (the local full run, not the hosted smoke
# subset)
skip_on_cran()
lc_text <- function() {
  p <- testthat::test_path("..", "..", "vignettes", "articles", "lavaan-comparison.qmd")
  testthat::skip_if(!file.exists(p), "vignettes are not available (installed or built package)")
  paste(readLines(p, warn = FALSE), collapse = "\n")
}

# The rows of the table in the "Feature table" section: feature, lavaan, native, status.
lc_rows <- function(txt) {
  lines <- strsplit(sub("(?s)^.*## Feature table", "", txt, perl = TRUE), "\n", fixed = TRUE)[[1]]
  lines <- lines[startsWith(lines, "|") & !grepl("^\\|[- |]+\\|$", lines)]
  cells <- lapply(strsplit(lines, "|", fixed = TRUE), function(x) trimws(x[-1]))
  cells <- cells[vapply(cells, length, 1L) == 4L]
  tab <- as.data.frame(do.call(rbind, cells), stringsAsFactors = FALSE)
  names(tab) <- c("feature", "lavaan", "native", "status")
  tab[tab$feature != "Feature", ]
}

lc_err <- function(expr) inherits(try(expr, silent = TRUE), "try-error")
lc_se <- function(x) sqrt(diag(if (inherits(x, "lavaan")) lavaan::vcov(x) else vcov(x)))

# Partial means that the default still deletes incomplete model rows, while the
# opt-in fits the bounded random-X model and refuses unsupported settings/scope.
# Injecting a fitter lets regressions exercise real fits with one contract removed.
lc_missing_evidence <- function(fitter = fit_sem) {
  dn <- medfit::mediation_demo
  vars <- c("treatment", "mediator1", "outcome")
  dn$outcome[1:5] <- NA_real_
  dn[6L, vars] <- NA_real_
  dn$irrelevant <- NA_real_
  model <- "mediator1 ~ a*treatment\noutcome ~ b*mediator1 + cp*treatment"
  run <- function(...) tryCatch(suppressMessages(fitter(...)), error = function(e) NULL)
  default <- run(model, dn)
  listwise <- run(model, dn, missing = "listwise")
  fiml <- run(model, dn, missing = "fiml", fixed_x = FALSE, meanstructure = TRUE)
  rows <- function(f, retained, dropped) {
    !is.null(f) && nobs(f) == retained && f@n_dropped == dropped
  }
  same_default <- !is.null(default) && !is.null(listwise) &&
    isTRUE(all.equal(coef(default), coef(listwise))) &&
    isTRUE(all.equal(vcov(default), vcov(listwise)))
  full_covariance <- !is.null(fiml) && identical(dim(vcov(fiml)), rep(length(coef(fiml)), 2L)) &&
    identical(rownames(vcov(fiml)), names(coef(fiml))) && all(is.finite(vcov(fiml)))
  refuses <- function(...) {
    msg <- tryCatch({
      suppressMessages(fitter(...))
      ""
    }, error = conditionMessage)
    grepl("FIML", msg, fixed = TRUE)
  }
  c(
    default_rows = rows(default, nrow(dn) - 6L, 6L),
    listwise_rows = rows(listwise, nrow(dn) - 6L, 6L),
    same_default = same_default,
    fiml_rows = rows(fiml, nrow(dn) - 1L, 1L),
    raw_likelihood = !is.null(fiml) && is.finite(as.numeric(logLik(fiml))) &&
      identical(fiml@internals$likelihood$method, "fiml"),
    full_covariance = full_covariance,
    refuses_expected = refuses(
      model, dn, missing = "fiml", fixed_x = FALSE, meanstructure = TRUE, information = "expected"
    ),
    refuses_extra_predictor = refuses(
      paste0(model, "\nmediator1 ~ mediator2"), dn, missing = "fiml", fixed_x = FALSE, meanstructure = TRUE
    )
  )
}

lc_missing_status <- function(evidence) {
  if (all(evidence)) "Partial" else "Unsupported"
}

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

# The nested-comparison row compares anova() with lavTestLRT() under ML and under MLM on skewed data, where lavaan's
# scaled difference test and the plain difference are far apart. `ml_agrees`: the ML difference equals lavaan's.
# `mlm_plain`: medfit's difference on MLM fits is the plain ML one. `mlm_scaled`: it equals lavaan's scaled one.
# `mlm_warns`: the MLM call raises medfit_warning_robust_difference and the ML call does not.
# Injecting a fitter lets a regression plant a wrong number.
lc_nested_evidence <- function(fitter = fit_sem) {
  set.seed(20261125)
  n <- 400
  x <- stats::rexp(n) - 1
  m1 <- 0.5 * x + stats::rexp(n) - 1
  m2 <- 0.3 * x + 0.2 * m1 + (stats::rchisq(n, 2) - 2) / 2
  d <- data.frame(x = x, m1 = m1, m2 = m2,
                  y = 0.4 * m1 + 0.3 * m2 + 0.1 * x + (stats::rexp(n) - 1) * (1 + 0.5 * abs(x)))
  full <- "m1 ~ x\nm2 ~ x\ny ~ m1 + m2"
  null <- "m1 ~ x\nm2 ~ a*x\ny ~ m1 + m2\na == 0"
  # anova() on an MLM fit raises medfit_warning_robust_difference (plan D9); `warned` records it per probe call
  warned <- FALSE
  diff_of <- function(...) {
    a <- withCallingHandlers(
      anova(fitter(null, d, ...), fitter(full, d, ...)),
      medfit_warning_robust_difference = function(w) {
        warned <<- TRUE
        invokeRestart("muffleWarning")
      }
    )
    a$`Chisq diff`[2L]
  }
  lav <- function(est) {
    lv <- function(t) suppressWarnings(lavaan::sem(t, d, estimator = est, fixed.x = TRUE, meanstructure = TRUE))
    suppressWarnings(lavaan::lavTestLRT(lv(null), lv(full)))$`Chisq diff`[2L]
  }
  ml <- tryCatch(diff_of(), error = function(e) NA_real_)
  ml_warned <- warned
  mlm <- tryCatch(diff_of(estimator = "MLM"), error = function(e) NA_real_)
  near <- function(x, y) isTRUE(abs(x - y) < 1e-5 * max(1, abs(y)))
  list(ml_agrees = near(ml, lav("ML")), mlm_plain = near(mlm, ml), mlm_scaled = near(mlm, lav("MLM")),
       gap = abs(lav("MLM") - lav("ML")), mlm_warns = warned && !ml_warned)
}

# Supported only when the scaled difference matches too; Partial when ML agrees and MLM gives the plain difference;
# Unsupported when ML disagrees or MLM gives a number that is neither.
lc_nested_status <- function(evidence) {
  if (!evidence[["ml_agrees"]]) {
    "Unsupported"
  } else if (evidence[["mlm_scaled"]]) {
    "Supported"
  } else if (evidence[["mlm_plain"]]) {
    "Partial"
  } else {
    "Unsupported"
  }
}

lc_probes <- function() {
  d <- medfit::mediation_demo
  lab <- "mediator1 ~ a * treatment\noutcome ~ b * mediator1 + cp * treatment"
  over <- "mediator1 ~ treatment\nmediator2 ~ treatment\noutcome ~ mediator1 + mediator2"
  m <- "mediator1 ~ a*treatment\noutcome ~ b*mediator1"
  # 0.15.0: native defaults are fixed_x = TRUE with a mean structure, so the reference is lavaan with the same settings.
  lv <- function(text, ...) suppressWarnings(lavaan::sem(text, d, fixed.x = TRUE, meanstructure = TRUE, ...))
  # Named vectors are matched by name (the parameter sets must be identical), never recycled by position.
  close <- function(x, y, tol = 1e-6) {
    if (!is.null(names(x)) && !is.null(names(y))) {
      if (!setequal(names(x), names(y))) return(FALSE)
      y <- y[names(x)]
    } else if (length(x) != length(y)) {
      return(FALSE)
    }
    isTRUE(all(abs(x - y) < tol))
  }
  list(
    "Paths, covariances, labels, fixed values, bounds" = function() {
      f <- fit_sem(paste0(lab, "\noutcome ~~ lower(0) * outcome"), d)
      fx <- fit_sem(sub("cp \\*", "0 *", lab), d)
      ok <- close(coef(fit_sem(lab, d))[c("a", "b", "cp")], lavaan::coef(lv(lab))[c("a", "b", "cp")]) &&
        coef(f)[["outcome~~outcome"]] >= 0 && coef(fx)[["a"]] > 0
      if (ok) "Supported" else "Unsupported"
    },
    "Several modifiers on one term" = function() {
      if (lc_err(fit_sem("outcome ~ start(0.1) * lower(0) * treatment", d))) "Unsupported" else "Supported"
    },
    "Means and intercepts" = function() {
      if (lc_err(fit_sem("outcome ~ 1 + treatment", d))) "Unsupported" else "Supported"
    },
    "Fixed exogenous covariates" = function() {
      # 0.15.0: the default is the lavaan default (fixed exogenous covariates), probed on a fit with no argument.
      native <- fit_sem(lab, d)
      ref <- suppressWarnings(lavaan::sem(lab, d, fixed.x = TRUE))
      same <- native@df == lavaan::fitMeasures(ref, "df") &&
        close(native@n_obs * native@f, lavaan::fitMeasures(ref, "chisq"), 1e-5)
      guarded <- lc_err(fit_sem(paste0(lab, "\ntreatment ~~ treatment"), d, fixed_x = TRUE))
      default_fixed <- identical(generics::glance(native)$fixed_x, "treatment")
      if (same && guarded && !default_fixed) "Different by design" else "Supported"
    },
    "Product terms (`x:m`) and four-way effects" = function() {
      pm <- "mediator1 ~ a*treatment\noutcome_int ~ b*mediator1 + treatment + treatment:mediator1"
      nat <- suppressWarnings(fit_sem(pm, d, se_type = "sandwich"))
      ref <- suppressWarnings(lavaan::sem(pm, d, fixed.x = FALSE, se = "robust.huber.white"))
      pn <- sub("treatment:mediator1", "mediator1:treatment", names(lavaan::coef(ref))[1:4], fixed = TRUE)
      same <- identical(names(coef(nat)[1:4]), pn) &&
        close(unname(coef(nat)[1:4]), unname(lavaan::coef(ref)[1:4])) &&
        close(unname(lc_se(nat)[1:4]), unname(lc_se(ref)[1:4]))
      fx <- suppressWarnings(fit_sem(pm, d, se_type = "sandwich", fixed_x = TRUE))
      same <- same && close(unname(coef(fx)[1:4]), unname(lavaan::coef(ref)[1:4]))
      refuses <- function(expr) {
        msg <- tryCatch({
          expr
          ""
        }, error = conditionMessage)
        grepl("product", msg, fixed = TRUE)
      }
      no_test <- is.na(generics::glance(nat)$chisq) && refuses(anova(nat, nat)) && refuses(mbco_sem(nat, "a", "b"))
      four <- inherits(
        extract_mediation(nat, treatment = "treatment", mediator = "mediator1", outcome = "outcome_int"),
        "medfit::InteractionMediationData"
      )
      if (same && four && no_test) "Partial" else if (same && four) "Supported" else "Unsupported"
    },
    "Multiple groups" = function() {
      if ("group" %in% names(formals(fit_sem))) "Supported" else "Unsupported"
    },
    "Estimators other than ML" = function() lc_estimator_status(lc_estimator_evidence()),
    "Missing data" = function() lc_missing_status(lc_missing_evidence()),
    "Categorical outcomes" = function() {
      dc <- d
      dc$outcome <- cut(dc$outcome, 3, ordered_result = TRUE)
      if (lc_err(fit_sem("mediator1 ~ treatment\noutcome ~ mediator1", dc))) "Unsupported" else "Supported"
    },
    "Information matrix" = function() {
      obs <- lc_se(fit_sem(over, d))[3]
      exp <- lc_se(fit_sem(over, d, information = "expected"))[3]
      lav <- lc_se(lv(over))[3]
      if (!close(obs, lav, 1e-4) && close(exp, lav)) "Different by design" else "Supported"
    },
    "Robust standard errors" = function() {
      ok <- close(lc_se(fit_sem(over, d, se_type = "sandwich")), lc_se(lv(over, se = "robust.huber.white")))
      if (ok) "Supported" else "Unsupported"
    },
    "Linear constraints" = function() {
      a <- paste0(m, "\na == b")
      if (close(coef(fit_sem(a, d))[1:2], lavaan::coef(lv(a))[1:2], 1e-5)) "Supported" else "Unsupported"
    },
    "Nonlinear constraints" = function() {
      a <- paste0(lab, "\ncp == a*b")
      f <- fit_sem(a, d)
      ok <- close(coef(f)[1:3], lavaan::coef(lv(a))[1:3], 1e-4) &&
        abs(coef(f)[["cp"]] - prod(coef(f)[c("a", "b")])) < 1e-6
      if (ok) "Supported" else "Unsupported"
    },
    "Defined parameters" = function() {
      a <- paste0(lab, "\nab := a*b")
      f <- fit_sem(a, d)
      l <- lv(a)
      tn <- generics::tidy(f)
      tn <- tn[tn$term == "ab", ]
      pe <- lavaan::parameterEstimates(l)
      pe <- pe[pe$label == "ab", ]
      ok <- close(tn$estimate, pe$est) && close(tn$std_error, pe$se)
      if (ok) "Supported" else "Unsupported"
    },
    "Chi-square and df" = function() {
      g <- generics::glance(fit_sem(over, d))
      fm <- lavaan::fitMeasures(lv(over), c("chisq", "df"))
      if (close(g$chisq, fm[["chisq"]]) && g$df == fm[["df"]]) "Supported" else "Unsupported"
    },
    "CFI, RMSEA, SRMR" = function() {
      g <- names(generics::glance(fit_sem(over, d)))
      if (any(c("cfi", "rmsea", "srmr") %in% tolower(g))) "Supported" else "Unsupported"
    },
    "logLik, AIC, BIC" = function() {
      f <- fit_sem(over, d)
      l <- lv(over)
      same_ll <- close(as.numeric(logLik(f)), as.numeric(lavaan::logLik(l)))
      if (same_ll && abs(AIC(f) - AIC(l)) > 1) "Different by design" else "Supported"
    },
    "Standardized estimates, modification indices, fitted values, residuals" = function() {
      f <- fit_sem(m, d)
      none <- lc_err(fitted(f)) && lc_err(residuals(f)) && lc_err(stats::resid(f, type = "standardized")) &&
        !"standardizedSolution" %in% getNamespaceExports("medfit")
      if (none) "Unsupported" else "Supported"
    },
    "Nested model comparison" = function() lc_nested_status(lc_nested_evidence()),
    "Mediation effects and the MBCO test" = function() {
      f <- fit_sem(lab, d)
      mb <- mbco_sem(f, "a", "b")
      me <- extract_mediation(f, treatment = "treatment", mediator = "mediator1", outcome = "outcome")
      if (is.numeric(mb$p.value) && inherits(me, "medfit::MediationData")) "Supported" else "Unsupported"
    },
    "Two-level models (`level:` blocks, `cluster =`)" = function() {
      # experimental, observed variables only: agrees with lavaan under the TL-3 settings and refuses weights
      dt <- tl_sim()
      mt <- tl_model()
      nat <- fit_sem(mt, dt, cluster = "id", fixed_x = FALSE)
      lvt <- suppressWarnings(lavaan::sem(mt, dt, cluster = "id", fixed.x = FALSE, information = "observed",
                                          h1.information = "structured"))
      p <- c("a", "b", "cp", "a2", "b2", "cp2")
      agrees <- close(coef(nat)[p], lavaan::coef(lvt)[p], 1e-4)
      refuses <- lc_err(fit_sem(mt, dt, cluster = "id", fixed_x = FALSE, weights = rep(1, nrow(dt))))
      if (!agrees) "Unsupported" else if (refuses) "Partial" else "Supported"
    }
  )
}

# Rows whose status differs from the probe's, as a named character vector (empty when the table is consistent).
lc_mismatch <- function(rows, probes) {
  out <- vapply(rows$feature, function(f) probes[[f]](), character(1))
  bad <- rows$status != out
  stats::setNames(out[bad], rows$feature[bad])
}

test_that("the table's rows are exactly the probed features", {
  rows <- lc_rows(lc_text())
  expect_gt(nrow(rows), 10L)
  expect_setequal(rows$feature, names(lc_probes()))
  expect_true(all(rows$status %in% c("Supported", "Partial", "Different by design", "Unsupported")))
})

test_that("every row's status equals its live probe", {
  skip_if_not_installed("lavaan")
  expect_identical(lc_mismatch(lc_rows(lc_text()), lc_probes()), stats::setNames(character(), character()))
})

test_that("planted defect: editing a status in the article is caught", {
  skip_if_not_installed("lavaan")
  rows <- lc_rows(lc_text())
  edited <- rows
  edited$status[edited$feature == "Nonlinear constraints"] <- "Unsupported"
  edited$status[edited$feature == "Multiple groups"] <- "Supported"
  expect_setequal(names(lc_mismatch(edited, lc_probes())), c("Nonlinear constraints", "Multiple groups"))
})

test_that("the categorical outcomes row points to lavaan (WLSMV)", {
  rows <- lc_rows(lc_text())
  row <- rows[rows$feature == "Categorical outcomes", ]
  expect_match(row$native, "lavaan (WLSMV)", fixed = TRUE)
  expect_identical(row$status, "Unsupported")
})

test_that("the missing-data row checks retained rows, likelihood, covariance and bounded scope", {
  evidence <- lc_missing_evidence()
  expect_true(all(evidence[c("default_rows", "listwise_rows", "same_default", "fiml_rows")]))
  expect_true(evidence[["raw_likelihood"]])
  expect_true(evidence[["full_covariance"]])
  expect_true(evidence[["refuses_expected"]])
  expect_true(evidence[["refuses_extra_predictor"]])
  expect_identical(lc_missing_status(evidence), "Partial")
})

test_that("missing-data evidence catches removed FIML and a relaxed information guard", {
  no_fiml <- function(..., missing = "listwise") {
    if (identical(missing, "fiml")) stop("deliberately removed FIML support")
    fit_sem(..., missing = missing)
  }
  removed <- lc_missing_evidence(no_fiml)
  expect_true(removed[["same_default"]])
  expect_false(removed[["fiml_rows"]])
  expect_false(removed[["raw_likelihood"]])
  expect_identical(lc_missing_status(removed), "Unsupported")

  relaxed <- function(..., information = "observed") {
    # Deliberately accept expected information by silently using the observed path.
    fit_sem(..., information = if (identical(information, "expected")) "observed" else information)
  }
  broadened <- lc_missing_evidence(relaxed)
  expect_true(broadened[["fiml_rows"]])
  expect_true(broadened[["raw_likelihood"]])
  expect_false(broadened[["refuses_expected"]])
  expect_true(broadened[["refuses_extra_predictor"]])
  expect_identical(lc_missing_status(broadened), "Unsupported")
})

# evidence as the probe builds it, for the status rules
lc_fake_evidence <- function(..., oos = c(FALSE, TRUE, TRUE)) {
  fam <- stats::setNames(rep("agrees", 6L), lc_ml_family)
  chg <- c(...)
  fam[names(chg)] <- chg
  list(family = fam, oos_accepted = oos[[1L]], oos_agrees = oos[[2L]], oos_refused = oos[[3L]])
}

test_that("the estimators row is probed per ML-family estimator and reads Supported when all six agree with lavaan", {
  skip_if_not_installed("lavaan")
  real <- lc_estimator_evidence()
  expect_identical(names(real$family), lc_ml_family)
  expect_true(all(real$family == "agrees"))
  expect_identical(lc_estimator_failing(real), character())
  expect_false(real$oos_accepted)
  expect_true(real$oos_refused)
  expect_identical(lc_estimator_status(real), "Supported")
  row <- lc_rows(lc_text())
  row <- row[row$feature == "Estimators other than ML", ]
  expect_identical(row$status, "Supported")
  # the cell names every in-scope estimator and every out-of-scope one, and says the latter are refused
  for (e in c(lc_ml_family, lc_out_of_scope)) expect_match(row$native, e, fixed = TRUE)
  expect_match(row$native, "out of scope", fixed = TRUE)
  expect_match(row$native, "refused", fixed = TRUE)
})

test_that("the estimator probe sees a discriminating case: the scaled quantities differ from the plain ones", {
  skip_if_not_installed("lavaan")
  d <- lc_estimator_data()
  fit <- function(est) {
    generics::glance(suppressMessages(suppressWarnings(fit_sem(lc_estimator_model, d, estimator = est))))
  }
  g <- lapply(c("MLR", "MLM", "MLMV", "MLMVS"), fit)
  # the plain chi-square is far from every scaled one, the scaled ones differ across estimators, and the
  # p-values are not at 0 or 1, so a wrong factor, a wrong shift or wrong degrees of freedom moves a compared number
  expect_true(all(vapply(g, function(x) abs(x$chisq - x$chisq_scaled) > 1, logical(1))))
  expect_gt(min(dist(vapply(g, function(x) x$chisq_scaled, numeric(1)))), 0.01)
  expect_true(all(vapply(g, function(x) x$p_value_scaled > 0.05 && x$p_value_scaled < 0.95, logical(1))))
  expect_gt(abs(g[[4L]]$df_scaled - g[[4L]]$df), 0.1)
  expect_gt(g[[3L]]$shift_parameter, 0.01)
})

test_that("the estimator status rule: wrong number is Unsupported, refusal is Partial, all agreeing is Supported", {
  expect_identical(lc_estimator_status(lc_fake_evidence()), "Supported")
  for (e in lc_ml_family) {
    wrong <- lc_fake_evidence(stats::setNames("wrong", e))
    expect_identical(lc_estimator_status(wrong), "Unsupported", info = e)
    expect_identical(lc_estimator_failing(wrong), e, info = e)
  }
  for (e in setdiff(lc_ml_family, "ML")) {
    refused <- lc_fake_evidence(stats::setNames("refused", e))
    expect_identical(lc_estimator_status(refused), "Partial", info = e)
    expect_identical(lc_estimator_failing(refused), e, info = e)
  }
  # ML itself refused is not a Partial: the row has nothing to stand on
  expect_identical(lc_estimator_status(lc_fake_evidence(ML = "refused")), "Unsupported")
  # a wrong estimator outweighs a refused one; the failing set names both
  both <- lc_fake_evidence(MLF = "refused", MLMVS = "wrong")
  expect_identical(lc_estimator_status(both), "Unsupported")
  expect_identical(lc_estimator_failing(both), c("MLF", "MLMVS"))
  # an out-of-scope estimator that is taken and wrong is Unsupported; taken and right leaves the status, and
  # oos_refused goes FALSE so the cell's "refused" fails its test
  expect_identical(lc_estimator_status(lc_fake_evidence(oos = c(TRUE, FALSE, FALSE))), "Unsupported")
  expect_identical(lc_estimator_status(lc_fake_evidence(oos = c(TRUE, TRUE, FALSE))), "Supported")
})

test_that("planted defects: a wrong number is Unsupported, a refusal is Partial, each naming the estimator", {
  skip_if_not_installed("lavaan")
  # a wrapper that changes one estimator's fit
  with_estimator <- function(est, how) {
    function(..., estimator = "ML") {
      f <- fit_sem(..., estimator = estimator)
      if (identical(estimator, est)) f <- how(f, estimator)
      f
    }
  }
  diag_set <- function(field, value) {
    function(f, e) {
      d <- f@diagnostics
      d[[tolower(e)]][[field]] <- value
      f@diagnostics <- d
      f
    }
  }
  scale_wrong <- function(f, e) {
    d <- f@diagnostics
    d[[tolower(e)]]$scaling_factor <- d[[tolower(e)]]$scaling_factor * 1.01
    f@diagnostics <- d
    f
  }
  unscaled <- function(f, e) {
    d <- f@diagnostics
    d[[tolower(e)]]$chisq_scaled <- d[[tolower(e)]]$chisq
    d[[tolower(e)]]$scaling_factor <- 1
    f@diagnostics <- d
    f
  }
  expect_wrong <- function(ev, e) {
    expect_identical(ev$family[[e]], "wrong", info = e)
    expect_identical(lc_estimator_failing(ev), e, info = e)
    expect_identical(lc_estimator_status(ev), "Unsupported", info = e)
  }
  # ML estimates off by 1e-3
  shifted <- function(..., estimator = "ML") {
    f <- fit_sem(..., estimator = estimator)
    if (identical(estimator, "ML")) f@theta <- f@theta + 1e-3
    f
  }
  expect_wrong(lc_estimator_evidence(shifted), "ML")
  # a wrong scaling factor, or the unscaled statistic reported as the scaled one, in each scaled estimator
  for (e in c("MLR", "MLM", "MLMV", "MLMVS")) {
    expect_wrong(lc_estimator_evidence(with_estimator(e, scale_wrong)), e)
    expect_wrong(lc_estimator_evidence(with_estimator(e, unscaled)), e)
  }
  # MLMV's shift and MLMVS's fractional degrees of freedom are compared too
  expect_wrong(lc_estimator_evidence(with_estimator("MLMV", diag_set("shift_parameter", 0.5))), "MLMV")
  expect_wrong(lc_estimator_evidence(with_estimator("MLMVS", diag_set("df_scaled", 2))), "MLMVS")
  # standard errors: an engine that gives MLF the plain-ML (observed-information) standard errors
  mlf_as_ml <- function(..., estimator = "ML") {
    fit_sem(..., estimator = if (identical(estimator, "MLF")) "ML" else estimator)
  }
  expect_wrong(lc_estimator_evidence(mlf_as_ml), "MLF")
  # an `estimator` argument that is silently ignored: every non-ML estimator and every out-of-scope one is a wrong
  # number, never a refusal
  ignoring <- function(..., estimator = "ML") fit_sem(...)
  silent <- lc_estimator_evidence(ignoring)
  expect_true(silent$family[["ML"]] == "agrees")
  expect_true(all(silent$family[setdiff(lc_ml_family, "ML")] == "wrong"))
  expect_true(silent$oos_accepted)
  expect_false(silent$oos_agrees)
  expect_identical(lc_estimator_status(silent), "Unsupported")
  # a crash (an unclassed error) is a wrong result, not a refusal
  crash <- function(..., estimator = "ML") {
    if (identical(estimator, "MLMV")) stop("deliberate crash")
    fit_sem(..., estimator = estimator)
  }
  expect_wrong(lc_estimator_evidence(crash), "MLMV")
  # a refusal (a classed medfit error) of one in-scope estimator is Partial and names it
  for (e in setdiff(lc_ml_family, "ML")) {
    refuse <- function(..., estimator = "ML") {
      if (identical(estimator, e)) rlang::abort("deliberately refused", class = "medfit_error_estimator")
      fit_sem(..., estimator = estimator)
    }
    ev <- lc_estimator_evidence(refuse)
    expect_identical(ev$family[[e]], "refused", info = e)
    expect_identical(lc_estimator_failing(ev), e, info = e)
    expect_identical(lc_estimator_status(ev), "Partial", info = e)
  }
})

test_that("the comparison matches by name, rejects empty or missing input, and a dropped lavaan field fails", {
  expect_true(lc_near(c(a = 1, b = 2), c(b = 2, a = 1)))
  # a swapped label keeps the numeric order, so a positional comparison would pass
  expect_false(lc_near(c(b = 1, a = 2), c(a = 1, b = 2)))
  expect_false(lc_near(c(a = 1), c(b = 1)))
  expect_false(lc_near(c(a = 1, a = 2), c(a = 1, a = 2)))
  expect_false(lc_near(numeric(), numeric()))
  expect_false(lc_near(NULL, 1))
  expect_false(lc_near(1, NA_real_))
  expect_true(lc_near(c(1, 2), c(1 + 1e-7, 2)))
  expect_false(lc_near(c(1, 2), c(1 + 1e-3, 2)))
  skip_if_not_installed("lavaan")
  # lavaan no longer reports the shift parameter: MLMV cannot read as agreeing without the comparison
  testthat::local_mocked_bindings(lavInspect = function(...) list(), .package = "lavaan")
  ev <- lc_estimator_evidence()
  expect_identical(ev$family[["MLMV"]], "wrong")
  expect_identical(lc_estimator_status(ev), "Unsupported")
})

test_that("planted defects: ML is probed with and without an explicit estimator, each scaled field on its own", {
  skip_if_not_installed("lavaan")
  # a fitter that works when `estimator` is omitted and crashes on an explicit "ML"
  explicit_crash <- function(..., estimator) {
    if (!missing(estimator)) stop("deliberate crash on an explicit estimator")
    fit_sem(...)
  }
  ev <- lc_estimator_evidence(explicit_crash)
  expect_identical(ev$family[["ML"]], "wrong")
  expect_identical(lc_estimator_status(ev), "Unsupported")
  # one scaled field at a time (the bundled mutants above move the factor and the statistic together)
  for (e in c("MLR", "MLM", "MLMV", "MLMVS")) {
    for (field in c("chisq_scaled", "scaling_factor", "p_value_scaled")) {
      one_field <- function(..., estimator = "ML") {
        f <- fit_sem(..., estimator = estimator)
        if (identical(estimator, e)) {
          d <- f@diagnostics
          d[[tolower(e)]][[field]] <- d[[tolower(e)]][[field]] * 1.01
          f@diagnostics <- d
        }
        f
      }
      ev <- lc_estimator_evidence(one_field)
      expect_identical(lc_estimator_failing(ev), e, info = paste(e, field))
      expect_identical(lc_estimator_status(ev), "Unsupported", info = paste(e, field))
    }
  }
  # an out-of-scope estimator that crashes with an unclassed error is not a refusal
  gls_crash <- function(..., estimator = "ML") {
    if (identical(estimator, "GLS")) stop("deliberate crash")
    fit_sem(..., estimator = estimator)
  }
  ev <- lc_estimator_evidence(gls_crash)
  expect_false(ev$oos_refused)
  expect_identical(lc_estimator_status(ev), "Unsupported")
})

test_that("the out-of-scope estimators are refused with a classed error, as the row states", {
  d <- lc_estimator_data()
  for (e in c(lc_out_of_scope, "WLSMV")) { # WLSMV is not probed against lavaan (categorical), only refused
    expect_error(fit_sem(lc_estimator_model, d, estimator = e), class = "medfit_error_estimator", info = e)
  }
})

# S3 (V-3): compare_lr(engine = ) is the external comparison program, not a fitter of the mediation model. The Rd and
# the article both say so; a planted edit that drops the definition is caught.
lc_defines_engine <- function(txt) {
  txt <- gsub("\\s+", " ", txt)
  grepl("external comparison program", txt, fixed = TRUE) &&
    grepl("not a fitter of the mediation model", txt, fixed = TRUE)
}

test_that("compare_lr() docs define engine as the external comparison program", {
  rd <- testthat::test_path("..", "..", "man", "compare_lr.Rd")
  testthat::skip_if(!file.exists(rd), "man/ is not available (installed or built package)")
  rd_txt <- paste(readLines(rd, warn = FALSE), collapse = "\n")
  art <- lc_text()
  expect_true(lc_defines_engine(rd_txt))
  expect_true(lc_defines_engine(art))
  # Planted defect: the definition removed from the article.
  expect_false(lc_defines_engine(sub("not a fitter of the mediation model", "a fitter", art, fixed = TRUE)))
})

test_that("the nested-comparison row is Partial: ML agrees with lavTestLRT, MLM gives the plain difference", {
  skip_if_not_installed("lavaan")
  real <- lc_nested_evidence()
  expect_true(real[["ml_agrees"]])
  expect_true(real[["mlm_plain"]])
  expect_false(real[["mlm_scaled"]])
  expect_true(real[["mlm_warns"]])
  # the scaled and plain differences are far apart on these data, so the row cannot flip by rounding
  expect_gt(real[["gap"]], 10)
  expect_identical(lc_nested_status(real), "Partial")
  row <- lc_rows(lc_text())
  row <- row[row$feature == "Nested model comparison", ]
  expect_identical(row$status, "Partial")
  expect_match(row$native, "plain", fixed = TRUE)
  expect_match(row$native, "medfit_warning_robust_difference", fixed = TRUE)
  # planted defects: a fitter whose ML difference is off, and evidence that the scaled difference was implemented
  shifted <- function(model, ...) {
    f <- fit_sem(model, ...)
    if (grepl("==", model, fixed = TRUE)) f@f <- f@f + 0.1 # only the restricted model moves, so the difference does
    f
  }
  expect_false(lc_nested_evidence(shifted)[["ml_agrees"]])
  # planted defect: the warning removed, so the plain difference would pass silently
  testthat::local_mocked_bindings(.sem_robust_difference_estimators = function(models) character(), .package = "medfit")
  expect_false(lc_nested_evidence()[["mlm_warns"]])
  testthat::local_mocked_bindings(.sem_robust_difference_estimators = function(models) c("MLM"), .package = "medfit")
  expect_false(lc_nested_evidence()[["mlm_warns"]]) # an ML fit that warns too is not the MLM-only signal
  expect_identical(lc_nested_status(lc_nested_evidence(shifted)), "Unsupported")
  expect_identical(lc_nested_status(c(ml_agrees = TRUE, mlm_plain = FALSE, mlm_scaled = TRUE)), "Supported")
  expect_identical(lc_nested_status(c(ml_agrees = TRUE, mlm_plain = FALSE, mlm_scaled = FALSE)), "Unsupported")
})
