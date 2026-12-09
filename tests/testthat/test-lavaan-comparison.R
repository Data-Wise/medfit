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

# The estimators row compares behavior with lavaan, never the formals: the same overidentified model fitted by the
# fitter and by lavaan under ML, MLR and one estimator the engine does not offer (GLS, lavaan's generalized least
# squares: MLM came with M2, MLMV with M3 and MLMVS with the grill-D8 slice, so the probe moved on each time; if GLS is
# ever offered it needs the next unoffered one), comparing estimates, standard errors and the scaled chi-square with
# its scaling factor. Injecting a fitter lets a regression plant a wrong number or a silently ignored argument.
# `other_accepted` is whether that estimator is taken at all; accepted, it must agree.
lc_estimator_evidence <- function(fitter = fit_sem) {
  d <- medfit::mediation_demo
  model <- "mediator1 ~ treatment\nmediator2 ~ treatment\noutcome ~ mediator1 + mediator2"
  lv <- function(est) suppressWarnings(lavaan::sem(model, d, fixed.x = TRUE, meanstructure = TRUE, estimator = est))
  run <- function(...) tryCatch(suppressMessages(suppressWarnings(fitter(model, d, ...))), error = function(e) NULL)
  near <- function(x, y, tol = 1e-5) {
    length(x) == length(y) && !anyNA(c(x, y)) && isTRUE(all(abs(unname(x) - unname(y)) < tol))
  }
  agrees <- function(f, est) {
    if (is.null(f)) return(FALSE)
    ref <- lv(est)
    g <- generics::glance(f)
    same <- near(coef(f), lavaan::coef(ref)) && near(g$chisq, lavaan::fitMeasures(ref, "chisq")[[1L]])
    # lavaan's GLS has no scaled statistic to compare, so an estimator that is not even the ML point estimate stops here
    if (est == "ML" || !same) return(same)
    sc <- lavaan::fitMeasures(ref, c("chisq.scaled", "chisq.scaling.factor"))
    same && near(lc_se(f), lc_se(lv(est))) && !is.null(g$chisq_scaled) && !is.null(g$scaling_factor) &&
      near(c(g$chisq_scaled, g$scaling_factor), unname(sc))
  }
  other <- run(estimator = "GLS")
  c(
    ml_agrees = agrees(run(), "ML"),
    mlr_agrees = agrees(run(estimator = "MLR"), "MLR"),
    other_accepted = !is.null(other),
    other_agrees = agrees(other, "GLS")
  )
}

# Supported only when every lavaan estimator matches; Partial when ML agrees and the unmatched estimators are refused;
# Unsupported when ML disagrees or an estimator is taken and gives another number than lavaan's.
lc_estimator_status <- function(evidence) {
  if (!evidence[["ml_agrees"]] || (evidence[["other_accepted"]] && !evidence[["other_agrees"]])) {
    "Unsupported"
  } else if (evidence[["mlr_agrees"]] && evidence[["other_agrees"]]) {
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

test_that("the estimators row compares behavior with lavaan; a wrong number or an ignored argument is caught", {
  skip_if_not_installed("lavaan")
  real <- lc_estimator_evidence()
  expect_true(real[["ml_agrees"]])
  expect_identical(lc_estimator_status(real), "Partial")
  # planted defect: a fitter whose ML estimates are off by 1e-3 is no longer Partial
  shifted <- function(...) {
    f <- fit_sem(...)
    f@theta <- f@theta + 1e-3
    f
  }
  expect_false(lc_estimator_evidence(shifted)[["ml_agrees"]])
  expect_identical(lc_estimator_status(lc_estimator_evidence(shifted)), "Unsupported")
  # planted defect: an `estimator` that is silently ignored (every value fits ML) is a wrong number, not a refusal
  ignoring <- function(..., estimator = "ML") fit_sem(...)
  silent <- lc_estimator_evidence(ignoring)
  expect_true(silent[["other_accepted"]])
  expect_false(silent[["other_agrees"]])
  expect_identical(lc_estimator_status(silent), "Unsupported")
})

test_that("the estimators row names MLR only because MLR agrees with lavaan; planted wrong factors are caught", {
  skip_if_not_installed("lavaan")
  real <- lc_estimator_evidence()
  expect_true(real[["mlr_agrees"]])
  expect_false(real[["other_accepted"]])
  expect_identical(lc_estimator_status(real), "Partial")
  row <- lc_rows(lc_text())
  row <- row[row$feature == "Estimators other than ML", ]
  expect_match(row$native, "MLR", fixed = TRUE)
  expect_identical(row$status, "Partial")
  # planted defect: the Satorra-Bentler factor in place of the Yuan-Bentler one
  sb <- function(..., estimator = "ML") {
    f <- fit_sem(..., estimator = estimator)
    if (estimator == "MLR") {
      mlm <- suppressWarnings(lavaan::sem(..1, ..2, estimator = "MLM", fixed.x = TRUE, meanstructure = TRUE))
      dg <- f@diagnostics
      dg$mlr$scaling_factor <- lavaan::fitMeasures(mlm, "chisq.scaling.factor")[[1L]]
      dg$mlr$chisq_scaled <- dg$mlr$chisq / dg$mlr$scaling_factor
      f@diagnostics <- dg
    }
    f
  }
  wrong <- lc_estimator_evidence(sb)
  expect_false(wrong[["mlr_agrees"]])
  # planted defect: an engine that returns the unscaled statistic as the scaled one
  unscaled <- function(..., estimator = "ML") {
    f <- fit_sem(..., estimator = estimator)
    if (estimator == "MLR") {
      dg <- f@diagnostics
      dg$mlr$chisq_scaled <- dg$mlr$chisq
      dg$mlr$scaling_factor <- 1
      f@diagnostics <- dg
    }
    f
  }
  expect_false(lc_estimator_evidence(unscaled)[["mlr_agrees"]])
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
