# Consistency guard for the lavaan comparison article (T20): every row of the feature table has a probe that
# computes its status from live behavior, the status in the article equals the probe's, and a planted edit to a
# row is caught. Skips when the vignettes or lavaan are absent.

skip_on_cran()  # long run: skipped on CRAN to keep the check short; runs in GitHub CI and with NOT_CRAN=true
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
#   all but ML:     standard errors (ML is left out: medfit's default information is observed and lavaan's expected,
#                   "Different by design" in the information row; MLF is first-order and so agrees)
#   MLR to MLMVS:   chisq_scaled, scaling_factor, p_value_scaled
#   MLMV:           plus shift_parameter; MLMVS: plus df_scaled (fractional)
# The out-of-scope estimators (GLS, ULS, WLS, DWLS; WLSMV is categorical and has no continuous reference here) are not
# parity claims: they must be refused. `oos_accepted` is whether any is taken, `oos_agrees` whether every one taken
# matches lavaan's estimates and chi-square (TRUE when none is), `oos_refused` whether every one is refused. A taken
# estimator that disagrees is a silently wrong number (Unsupported); one that agrees leaves the status, and
# `oos_refused` goes FALSE so the cell's "refused" is visibly stale. Injecting a fitter lets a regression plant a wrong
# number, a silently ignored argument or a refusal.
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
  })
}
lc_estimator_evidence <- function(fitter = fit_sem) {
  d <- lc_estimator_data()
  lv <- function(est, ...) {
    suppressWarnings(lavaan::sem(lc_estimator_model, d, fixed.x = TRUE, meanstructure = TRUE, estimator = est, ...))
  }
  run <- function(...) tryCatch(suppressMessages(suppressWarnings(fitter(lc_estimator_model, d, ...))), error = function(e) NULL)
  near <- function(x, y, tol = 1e-5) {
    length(x) == length(y) && !anyNA(c(x, y)) && isTRUE(all(abs(unname(x) - unname(y)) < tol))
  }
  # the claims: what lavaan reports for `est`, and what medfit's fit reports, as named numeric vectors to compare
  claims <- function(f, ref, est) {
    g <- generics::glance(f)
    pick <- function(...) unlist(g[c(...)], use.names = FALSE)
    theirs <- list(coef = unname(lavaan::coef(ref)), chisq = lavaan::fitMeasures(ref, c("chisq", "df", "pvalue")))
    ours <- list(coef = unname(coef(f)), chisq = pick("chisq", "df", "p_value"))
    if (est != "ML") {
      theirs$se <- unname(lc_se(ref))
      ours$se <- unname(lc_se(f))
    }
    if (est %in% c("MLR", "MLM", "MLMV", "MLMVS")) {
      theirs$scaled <- lavaan::fitMeasures(ref, c("chisq.scaled", "chisq.scaling.factor", "pvalue.scaled"))
      ours$scaled <- pick("chisq_scaled", "scaling_factor", "p_value_scaled")
    }
    if (est == "MLMV") {
      theirs$shift <- lavaan::lavInspect(ref, "test")$scaled.shifted$shift.parameter
      ours$shift <- pick("shift_parameter")
    }
    if (est == "MLMVS") {
      theirs$df_scaled <- lavaan::fitMeasures(ref, "df.scaled")
      ours$df_scaled <- pick("df_scaled")
    }
    all(vapply(names(theirs), function(k) near(ours[[k]], theirs[[k]]), logical(1)))
  }
  agrees <- function(f, est) {
    if (is.null(f)) return(FALSE)
    isTRUE(tryCatch(claims(f, lv(est), est), error = function(e) FALSE))
  }
  oos <- lapply(stats::setNames(lc_out_of_scope, lc_out_of_scope), function(e) run(estimator = e))
  taken <- !vapply(oos, is.null, logical(1))
  oos_ok <- vapply(lc_out_of_scope[taken], function(e) {
    isTRUE(tryCatch({
      ref <- lv(e, ordered = FALSE) # lavaan asks DWLS for `ordered`; the data here are continuous
      g <- generics::glance(oos[[e]])
      near(coef(oos[[e]]), lavaan::coef(ref)) && near(g$chisq, lavaan::fitMeasures(ref, "chisq")[[1L]])
    }, error = function(e) FALSE))
  }, logical(1))
  fam <- vapply(lc_ml_family, function(e) agrees(if (e == "ML") run() else run(estimator = e), e), logical(1))
  c(fam, oos_accepted = any(taken), oos_agrees = all(oos_ok), oos_refused = !any(taken))
}

# The in-scope estimators that do not match lavaan (ML excluded: its failure is Unsupported, not a named Partial).
lc_estimator_failing <- function(evidence) {
  fam <- setdiff(lc_ml_family, "ML")
  fam[!evidence[fam]]
}

# Supported when ML and every other in-scope estimator match lavaan; Partial when ML matches and one or more in-scope
# estimators do not (`lc_estimator_failing()` names them); Unsupported when ML disagrees, or an out-of-scope estimator
# is taken and gives another number than lavaan's.
lc_estimator_status <- function(evidence) {
  if (!evidence[["ML"]] || (evidence[["oos_accepted"]] && !evidence[["oos_agrees"]])) {
    "Unsupported"
  } else if (length(lc_estimator_failing(evidence)) == 0L) {
    "Supported"
  } else {
    "Partial"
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

test_that("the estimators row is probed per ML-family estimator and reads Supported when all six agree with lavaan", {
  skip_if_not_installed("lavaan")
  real <- lc_estimator_evidence()
  expect_identical(names(real), c(lc_ml_family, "oos_accepted", "oos_agrees", "oos_refused"))
  expect_true(all(real[lc_ml_family]))
  expect_identical(lc_estimator_failing(real), character())
  expect_false(real[["oos_accepted"]])
  expect_true(real[["oos_refused"]])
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
  fit <- function(est) suppressMessages(suppressWarnings(fit_sem(lc_estimator_model, d, estimator = est)))
  g <- lapply(c("MLR", "MLM", "MLMV", "MLMVS"), function(e) generics::glance(fit(e)))
  # the plain chi-square is far from every scaled one, the scaled ones differ across estimators, and the
  # p-values are not at 0 or 1, so a wrong factor, a wrong shift or wrong degrees of freedom moves a compared number
  expect_true(all(vapply(g, function(x) abs(x$chisq - x$chisq_scaled) > 1, logical(1))))
  expect_gt(min(dist(vapply(g, function(x) x$chisq_scaled, numeric(1)))), 0.01)
  expect_true(all(vapply(g, function(x) x$p_value_scaled > 0.05 && x$p_value_scaled < 0.95, logical(1))))
  expect_gt(abs(generics::glance(fit("MLMVS"))$df_scaled - generics::glance(fit("MLMVS"))$df), 0.1)
  expect_gt(generics::glance(fit("MLMV"))$shift_parameter, 0.01)
})

test_that("the estimator status is scope-aware: ML failing or a silent out-of-scope estimator is Unsupported, an in-scope failure is Partial", {
  ok <- c(stats::setNames(rep(TRUE, 6L), lc_ml_family), oos_accepted = FALSE, oos_agrees = TRUE, oos_refused = TRUE)
  expect_identical(lc_estimator_status(ok), "Supported")
  for (e in setdiff(lc_ml_family, "ML")) {
    bad <- ok
    bad[[e]] <- FALSE
    expect_identical(lc_estimator_status(bad), "Partial")
    expect_identical(lc_estimator_failing(bad), e)
  }
  two <- ok
  two[c("MLF", "MLMVS")] <- FALSE
  expect_identical(lc_estimator_failing(two), c("MLF", "MLMVS"))
  bad_ml <- ok
  bad_ml[["ML"]] <- FALSE
  expect_identical(lc_estimator_status(bad_ml), "Unsupported")
  silent <- ok
  silent[c("oos_accepted", "oos_agrees", "oos_refused")] <- c(TRUE, FALSE, FALSE)
  expect_identical(lc_estimator_status(silent), "Unsupported")
  # an out-of-scope estimator that is accepted and matches lavaan does not change the status (the cell's "refused"
  # then goes stale, which the evidence's oos_refused entry exposes)
  accepted <- ok
  accepted[c("oos_accepted", "oos_agrees", "oos_refused")] <- c(TRUE, TRUE, FALSE)
  expect_identical(lc_estimator_status(accepted), "Supported")
})

test_that("planted defects: a wrong number, an ignored argument or a refused in-scope estimator in any one estimator is caught", {
  skip_if_not_installed("lavaan")
  # ML estimates off by 1e-3: Unsupported
  shifted <- function(...) {
    f <- fit_sem(...)
    f@theta <- f@theta + 1e-3
    f
  }
  bad <- lc_estimator_evidence(shifted)
  expect_false(bad[["ML"]])
  expect_identical(lc_estimator_status(bad), "Unsupported")
  # an `estimator` that is silently ignored: every non-ML estimator fits ML, so MLR to MLMVS and MLF disagree
  ignoring <- function(..., estimator = "ML") fit_sem(...)
  silent <- lc_estimator_evidence(ignoring)
  expect_true(silent[["ML"]])
  expect_false(any(silent[setdiff(lc_ml_family, "ML")]))
  expect_true(silent[["oos_accepted"]])
  expect_false(silent[["oos_agrees"]])
  expect_identical(lc_estimator_status(silent), "Unsupported")
  # one estimator's probe broken at a time: the row falls back to Partial and names that estimator
  broken <- function(est, how) {
    function(..., estimator = "ML") {
      f <- fit_sem(..., estimator = estimator)
      if (identical(estimator, est)) f <- how(f, estimator)
      f
    }
  }
  dg <- function(field, value) function(f, e) {
    d <- f@diagnostics
    d[[tolower(e)]][[field]] <- value
    f@diagnostics <- d
    f
  }
  scale_wrong <- function(f, e) {
    d <- f@diagnostics
    d[[tolower(e)]]$scaling_factor <- d[[tolower(e)]]$scaling_factor * 1.01
    f@diagnostics <- d
    f
  }
  for (e in c("MLR", "MLM", "MLMV", "MLMVS")) {
    ev <- lc_estimator_evidence(broken(e, scale_wrong))
    expect_false(ev[[e]], info = e)
    expect_identical(lc_estimator_failing(ev), e, info = e)
    expect_identical(lc_estimator_status(ev), "Partial", info = e)
  }
  # MLMV's shift and MLMVS's fractional degrees of freedom are compared too
  ev <- lc_estimator_evidence(broken("MLMV", dg("shift_parameter", 0.5)))
  expect_identical(lc_estimator_failing(ev), "MLMV")
  ev <- lc_estimator_evidence(broken("MLMVS", dg("df_scaled", 2)))
  expect_identical(lc_estimator_failing(ev), "MLMVS")
  # MLF's first-order standard errors: an engine that returns the expected-information ones for MLF
  ev <- lc_estimator_evidence(function(..., estimator = "ML") {
    fit_sem(..., estimator = if (identical(estimator, "MLF")) "ML" else estimator)
  })
  expect_identical(lc_estimator_failing(ev), "MLF")
  expect_identical(lc_estimator_status(ev), "Partial")
  # an in-scope estimator that is refused: Partial, named
  refused <- function(..., estimator = "ML") {
    if (identical(estimator, "MLMVS")) stop("deliberately refused")
    fit_sem(..., estimator = estimator)
  }
  ev <- lc_estimator_evidence(refused)
  expect_identical(lc_estimator_failing(ev), "MLMVS")
  expect_identical(lc_estimator_status(ev), "Partial")
})

test_that("planted defect: the unscaled statistic reported as the scaled one is caught for every scaled estimator", {
  skip_if_not_installed("lavaan")
  for (e in c("MLR", "MLM", "MLMV", "MLMVS")) {
    unscaled <- function(..., estimator = "ML") {
      f <- fit_sem(..., estimator = estimator)
      if (identical(estimator, e)) {
        d <- f@diagnostics
        d[[tolower(e)]]$chisq_scaled <- d[[tolower(e)]]$chisq
        d[[tolower(e)]]$scaling_factor <- 1
        f@diagnostics <- d
      }
      f
    }
    expect_identical(lc_estimator_failing(lc_estimator_evidence(unscaled)), e, info = e)
  }
})

test_that("the out-of-scope estimators are refused with a classed error, as the row states", {
  d <- lc_estimator_data()
  for (e in lc_out_of_scope) {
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
