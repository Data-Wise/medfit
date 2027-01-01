# The Troubleshooting guide quotes the messages below. Each case triggers the real
# error and checks that the guide still quotes the same fragment, so a reworded
# message or an edited page fails here before the guide goes stale.

skip_on_cran()  # long run: skipped on CRAN to keep the check short; runs in GitHub CI and with NOT_CRAN=true
guide_path <- function() {
  testthat::test_path("..", "..", "vignettes", "articles", "guide-troubleshooting.qmd")
}

mediation_demo <- medfit::mediation_demo
cv <- "covariate1 + covariate2"
fy <- stats::as.formula(paste("outcome ~ treatment + mediator1 +", cv))
fm <- stats::as.formula(paste("mediator1 ~ treatment +", cv))
fit_glm <- function(...) {
  fit_mediation(fy, fm, data = mediation_demo, treatment = "treatment", mediator = "mediator1", ...)
}
fit_regmedint <- function(formula_y, ...) {
  fit_mediation(formula_y, mediator1 ~ treatment, data = mediation_demo, treatment = "treatment",
                mediator = "mediator1", engine = "regmedint", ...)
}
lm1 <- function() lm(mediator1 ~ treatment + covariate1 + covariate2, mediation_demo)
lm_y1 <- function() lm(outcome ~ treatment + mediator1 + covariate1 + covariate2, mediation_demo)
lm_y2 <- function() {
  lm(outcome ~ treatment + mediator1 + mediator2 + covariate1 + covariate2, mediation_demo)
}

# A parametric bootstrap of two estimates with the covariance matrix `V`.
boot_with_vcov <- function(V) {
  x <- fit_glm()
  S7::props(x) <- list(estimates = stats::setNames(c(1, 1), c("p1", "p2")), vcov = V)
  bootstrap_mediation(function(theta) theta[[1]], method = "parametric", mediation_data = x, n_boot = 100, seed = 1)
}

# `pkg` names a Suggests package the case needs; the case is skipped when it is absent.
case <- function(fragment, expr, pkg = NULL) {
  list(fragment = fragment, expr = substitute(expr), pkg = pkg)
}

cases <- list(
  case(
    "Treatment variable 'treatment' must be in formula_m",
    fit_mediation(fy, mediator1 ~ covariate1,
      data = mediation_demo,
      treatment = "treatment", mediator = "mediator1"
    )
  ),
  case(
    "Mediator variable 'mediator1' must be in formula_y",
    fit_mediation(outcome ~ treatment + covariate1, fm,
      data = mediation_demo,
      treatment = "treatment", mediator = "mediator1"
    )
  ),
  case(
    "Must be element of set {'glm','regmedint','lmer','sem','native'}",
    fit_glm(engine = "foo")
  ),
  case("is only used with engine = \"sem\"", fit_glm(model = "y ~ x")),
  case("engine = \"lmer\" needs", fit_glm(engine = "lmer")),
  case("is only used with engine = \"lmer\" or engine = \"sem\"", fit_glm(cluster = "covariate1")),
  case(
    "engine = \"regmedint\" does not support",
    fit_glm(engine = "regmedint", weights = rep(1, nrow(mediation_demo))),
    pkg = "regmedint"
  ),
  case(
    "supports se_type = \"model\" only",
    fit_glm(engine = "regmedint", se_type = "sandwich"),
    pkg = "regmedint"
  ),
  case(
    "must be a numeric 0/1 variable for engine = \"regmedint\"",
    fit_mediation(outcome ~ covariate1 + mediator1 + covariate2,
      mediator1 ~ covariate1 + covariate2,
      data = mediation_demo,
      treatment = "covariate1", mediator = "mediator1", engine = "regmedint"
    ),
    pkg = "regmedint"
  ),
  case(
    "regmedint fits the mediator model with the same covariates as the outcome model",
    fit_mediation(outcome ~ treatment + mediator1 + covariate1, fm,
      data = mediation_demo, treatment = "treatment", mediator = "mediator1",
      engine = "regmedint"
    ),
    pkg = "regmedint"
  ),
  case("needs a data column as the response of", fit_regmedint(log(outcome) ~ treatment + mediator1),
       pkg = "regmedint"),
  case("cannot fit the offset in", fit_regmedint(outcome ~ treatment + mediator1 + offset(covariate1)),
       pkg = "regmedint"),
  case("always fits an intercept", fit_regmedint(outcome ~ 0 + treatment + mediator1), pkg = "regmedint"),
  case("always fits the main effects of the treatment and the mediator",
       fit_regmedint(outcome ~ treatment + treatment:mediator1), pkg = "regmedint"),
  case("it fits this family with the",
       fit_regmedint(outcome ~ treatment + mediator1, family_y = gaussian("log")), pkg = "regmedint"),
  case(
    "contains the random-effect term",
    fit_mediation(outcome ~ treatment + mediator1 + (1 | covariate1), fm,
      data = mediation_demo, treatment = "treatment", mediator = "mediator1",
      engine = "lmer", cluster = "covariate1"
    ),
    pkg = "lme4"
  ),
  case(
    "must be in data",
    med(
      data = mediation_demo, treatment = "treatmentx", mediator = "mediator1",
      outcome = "outcome"
    )
  ),
  case(
    "requires 'mediator_models'",
    extract_mediation(lm1(),
      model_y = lm_y2(), treatment = "treatment",
      mediator = c("mediator1", "mediator2")
    )
  ),
  case(
    "must be the model for mediator 2",
    extract_mediation(lm1(),
      model_y = lm_y2(), treatment = "treatment",
      mediator = c("mediator1", "mediator2"),
      mediator_models = list(lm(mediator3 ~ treatment + mediator1, mediation_demo))
    )
  ),
  case(
    "applies only when the outcome model has a treatment-by-mediator",
    extract_mediation(lm1(),
      model_y = lm_y1(), treatment = "treatment",
      mediator = "mediator1", m_star = 1
    )
  ),
  case(
    "medfit cannot use",
    extract_mediation(lm(mediator1 ~ treatment, mediation_demo),
                      model_y = lm(outcome ~ treatment + mediator1 + treatment:I(mediator1^2), mediation_demo),
                      treatment = "treatment", mediator = "mediator1")
  ),
  case(
    "has an offset that depends on",
    extract_mediation(lm(mediator1 ~ treatment, mediation_demo),
                      model_y = lm(outcome ~ treatment + mediator1 + offset(0.3 * mediator1), mediation_demo),
                      treatment = "treatment", mediator = "mediator1")
  ),
  case(
    "cannot tell the value at no treatment of the function-wrapped term(s)",
    extract_mediation(lm(mediator1 ~ treatment + I(treatment * covariate1), mediation_demo),
                      model_y = lm(outcome ~ treatment * mediator1, mediation_demo), treatment = "treatment",
                      mediator = "mediator1")
  ),
  case(
    "requires an interaction term",
    extract_mediation(lm1(),
      model_y = lm_y1(), treatment = "treatment",
      mediator = "mediator1", decomposition = "four_way"
    )
  ),
  case(
    "Four-way decomposition currently supports continuous (Gaussian)",
    {
      set.seed(1)
      d <- mediation_demo
      d$yb <- rbinom(nrow(d), 1, stats::plogis(d$outcome / 3))
      fyb <- glm(yb ~ treatment * mediator1 + covariate1 + covariate2, binomial, d)
      extract_mediation(lm1(), model_y = fyb, treatment = "treatment", mediator = "mediator1")
    }
  ),
  case("Can't find method for", nie(lm1())),
  case("The mediator model has the response", {
    extract_mediation(lm(mediator2 ~ treatment, mediation_demo), model_y = lm_y1(), treatment = "treatment",
                      mediator = "mediator1")
  }),
  case("The mediators are not parallel", {
    extract_mediation(lm1(), model_y = lm_y2(), treatment = "treatment", mediator = c("mediator1", "mediator2"),
                      mediator_models = list(lm(mediator2 ~ treatment + mediator1, mediation_demo)),
                      structure = "parallel")
  }),
  case("The mediators do not form a chain", {
    extract_mediation(lm(mediator1 ~ treatment + mediator2, mediation_demo), model_y = lm_y2(),
                      treatment = "treatment", mediator = c("mediator1", "mediator2"),
                      mediator_models = list(lm(mediator2 ~ treatment + mediator1, mediation_demo)))
  }),
  case("as a predictor. The effects would be wrong: a mediator comes before the outcome", {
    extract_mediation(lm(mediator1 ~ treatment + outcome, mediation_demo), model_y = lm_y1(),
                      treatment = "treatment", mediator = "mediator1")
  }),
  case("extract_mediation() does not use", {
    extract_mediation(lm1(), model_y = lm_y1(), treatment = "treatment", mediator = "mediator1",
                      covariance = vcov)
  }),
  case("standardized = TRUE is not supported with a treatment-by-mediator product", {
    d <- transform(mediation_demo, tm = treatment * mediator1)
    fit <- lavaan::sem("mediator1 ~ treatment\noutcome ~ mediator1 + treatment + tm", d, meanstructure = TRUE)
    extract_mediation(fit, treatment = "treatment", mediator = "mediator1", outcome = "outcome", interaction = "tm",
                      standardized = TRUE)
  }, pkg = "lavaan"),
  case("has a covariate column named", {
    d <- transform(mediation_demo, M = factor(as.integer(covariate1 > 0)), M1 = mediator1)
    fit_mediation(outcome ~ treatment + M1 + M, M1 ~ treatment, data = d, treatment = "treatment", mediator = "M1")
  }),
  case("The covariance matrix of the estimates cannot be used for the parametric bootstrap",
       boot_with_vcov(matrix(c(1, 2, 2, 1), 2))),
  case("The covariance matrix of the estimates has a negative variance", boot_with_vcov(diag(c(1, -1)))),
  case("quick() requires a MediationData", quick(1:3)),
  case("parm must be 'paths' or 'effects'", confint(fit_glm(), parm = "zzz")),
  case(
    "mediation_data is required for parametric bootstrap",
    bootstrap_mediation(function(t) t[1], method = "parametric", n_boot = 20)
  ),
  case(
    "resamples whole clusters and needs method = \"nonparametric\"",
    bootstrap_mediation(function(t) 1,
      method = "parametric",
      mediation_data = fit_glm(), n_boot = 20, cluster = "covariate1"
    )
  ),
  case(
    "Too many bootstrap samples failed",
    suppressWarnings(
      bootstrap_mediation(function(dd) stop("boom"),
        method = "nonparametric",
        data = mediation_demo, n_boot = 20, seed = 1
      )
    )
  )
)

test_that("every error the Troubleshooting guide quotes is real", {
  for (case in cases) {
    if (!is.null(case$pkg) && !requireNamespace(case$pkg, quietly = TRUE)) next
    expect_error(eval(case$expr), case$fragment, fixed = TRUE, info = case$fragment)
  }
})

test_that("the guide quotes every fragment this test triggers", {
  skip_if_not(file.exists(guide_path()), "vignettes are not available (installed or built package)")
  txt <- paste(readLines(guide_path(), warn = FALSE), collapse = "\n")
  for (case in cases) {
    expect_true(grepl(case$fragment, txt, fixed = TRUE), info = case$fragment)
  }
})

# Messages that are warnings or notes, not errors.
test_that("the few-clusters warnings and the dropped-draws warning are real", {
  skip_if_not_installed("lme4")
  set.seed(5)
  make <- function(J) {
    d <- data.frame(school = factor(rep(seq_len(J), each = 8)))
    d$X <- rep(rep(0:1, length.out = J), each = 8)
    d$M <- 0.5 * d$X + rnorm(J * 8)
    d$Y <- 0.3 * d$M + rnorm(J * 8)
    d
  }
  fit <- function(d, ...) {
    suppressMessages(fit_mediation(Y ~ X + M, M ~ X,
      data = d, treatment = "X", mediator = "M",
      engine = "lmer", cluster = "school", ...
    ))
  }
  expect_warning(fit(make(8)), "clusters: inference on the cluster-level paths is unreliable",
    fixed = TRUE
  )
  expect_warning(fit(make(14)), "fewer than 25", fixed = TRUE)
  # Draws that fail are dropped with a warning; some draws must succeed to get that far.
  n_call <- 0L
  flaky <- function(dd) {
    n_call <<- n_call + 1L
    if (n_call %% 4L == 0L) stop("boom")
    mean(dd$outcome)
  }
  expect_warning(
    muffle_extreme_endpoints(
      bootstrap_mediation(flaky, method = "nonparametric", data = mediation_demo, n_boot = 20, seed = 1)
    ),
    "bootstrap samples failed and were excluded",
    fixed = TRUE
  )
})

test_that("the native fixed_x errors the guide quotes are real", {
  d <- mediation_demo
  syn <- "mediator1 ~ a*treatment\noutcome ~ b*mediator1 + cp*treatment"
  expect_error(fit_sem(syn, d, fixed_x = "outcome"),
               "`fixed_x` names variables that are not exogenous observed variables", fixed = TRUE)
  expect_error(fit_sem(paste0(syn, "\ntreatment ~~ treatment"), d, fixed_x = TRUE),
               "`fixed_x` fixes the moments of the selected variables, but the model has a statement on them",
               fixed = TRUE)
  # 0.15.0: an unset `fixed_x` is the exogenous set, so the free fit is the explicit `fixed_x = FALSE`
  expect_error(AIC(fit_sem(syn, d, fixed_x = FALSE), fit_sem(syn, d, fixed_x = TRUE)),
               "have different `fixed_x` sets", fixed = TRUE)
  skip_if_not(file.exists(guide_path()), "vignettes are not available (installed or built package)")
  txt <- paste(readLines(guide_path(), warn = FALSE), collapse = " ")
  for (frag in c("`fixed_x` names variables that are not exogenous observed variables",
                 "`fixed_x` fixes the moments of the selected variables, but the model has a statement on them",
                 "have different `fixed_x` sets")) {
    expect_true(grepl(frag, txt, fixed = TRUE), info = frag)
  }
})

test_that("the inverse-probability weighting note is shown for weights with model SEs", {
  state <- utils::getFromNamespace(".medfit_state", "medfit")
  state[["ipw_model_se"]] <- NULL
  expect_message(
    fit_glm(weights = rep(1, nrow(mediation_demo))),
    "Model-based standard errors are not valid under inverse-probability weighting",
    fixed = TRUE
  )
})

test_that("the guide also quotes the cluster and native messages tested elsewhere", {
  skip_if_not(file.exists(guide_path()), "vignettes are not available (installed or built package)")
  txt <- paste(readLines(guide_path(), warn = FALSE), collapse = "\n")
  elsewhere <- c(
    "varies within clusters; 1-1-1 designs are not supported yet",
    "has no cluster-mean term for",
    "unknown parameter label",
    "meanstructure = FALSE, but the model writes an intercept",
    "variables in the model are not columns of",
    "Must have length 1",
    "clusters: inference on the cluster-level paths is unreliable",
    "fewer than 25",
    "bootstrap samples failed and were excluded",
    "Model-based standard errors are not valid under inverse-probability weighting"
  )
  for (frag in elsewhere) {
    expect_true(grepl(frag, txt, fixed = TRUE), info = frag)
  }
})

test_that("the 0.14.0 warnings and no option message", {
  syn <- "mediator1 ~ treatment\noutcome ~ mediator1 + treatment"
  expect_no_warning(fit_sem(syn, data = mediation_demo))
  expect_no_message(fit_sem(syn, data = mediation_demo))
  withr::local_options(medfit.native_defaults = "0.15")
  expect_no_message(fit_sem(syn, data = mediation_demo))
  skip_if_not(file.exists(guide_path()), "vignettes are not available (installed or built package)")
  txt <- paste(readLines(guide_path(), warn = FALSE), collapse = "\n")
  expect_false(grepl("fit_sem(): `fixed_x` is unset", txt, fixed = TRUE))
  expect_false(grepl("fit_sem(): `meanstructure` is unset", txt, fixed = TRUE))
})

test_that("the guide quotes the lenient fixed_x message and it is triggered by default", {
  m <- testthat::capture_messages(
    fit_sem("mediator1 ~ treatment\noutcome ~ mediator1 + treatment\ntreatment ~~ treatment",
            data = mediation_demo)
  )
  expect_true(any(grepl("fit_sem(): the `fixed_x` default leaves", m, fixed = TRUE)))
  skip_if_not(file.exists(guide_path()), "vignettes are not available (installed or built package)")
  txt <- paste(readLines(guide_path(), warn = FALSE), collapse = "\n")
  expect_true(grepl("fit_sem(): the `fixed_x` default leaves", txt, fixed = TRUE))
})

# ---- native engine: products, anova(), starts and constraints (messages quoted in the guide) ----

nt_syn <- paste0("mediator1 ~ a1*treatment\nmediator2 ~ a2*treatment\n",
                 "outcome ~ cp*treatment + b1*mediator1 + b2*mediator2")
nt_prod <- "mediator1 ~ treatment\noutcome ~ mediator1 + treatment + treatment:mediator1"
nt_bounds <- "mediator1 ~ a*treatment\noutcome ~ b*mediator1 + cp*treatment"
nt_nonlinear_data <- function() {
  set.seed(3)
  x <- stats::rnorm(300)
  m <- 0.5 * x + stats::rnorm(300, sd = 0.8)
  data.frame(X = x, M = m, Y = 0.4 * m + 0.2 * x + stats::rnorm(300, sd = 0.7))
}

# Each entry: fragment, kind ("error" or "warning"), and a function that triggers it.
nt_grp <- rep(c("low", "mid", "high"), length.out = nrow(mediation_demo))
nt_site <- rep(c("n", "s"), length.out = nrow(mediation_demo))
nt_fac <- "mediator1 ~ treatment + group\noutcome ~ mediator1 + treatment + group"
nt_fac_data <- function(group = nt_grp, ...) {
  out <- transform(mediation_demo, group = group)
  extra <- list(...)
  for (nm in names(extra)) out[[nm]] <- extra[[nm]]
  out
}

nt_cases <- function() {
  d <- mediation_demo
  list(
    list("a product ':' needs a variable name on each side", "error",
         function() fit_sem("mediator1 ~ treatment\noutcome ~ mediator1 + treatment :mediator1", d)),
    list("(rule 8: no outcome-derived regressors)", "error",
         function() fit_sem("mediator1 ~ treatment\noutcome ~ treatment + treatment:outcome", d)),
    list("has a fixed coefficient (rule 9)", "error",
         function() fit_sem("mediator1 ~ treatment\noutcome ~ 0.3*treatment + mediator1 + treatment:mediator1", d)),
    list("cannot have a residual covariance (rule 9)", "error",
         function() {
           syn <- paste0("mediator1 ~ treatment\nmediator2 ~ treatment\n",
                         "outcome ~ mediator1 + mediator2 + treatment:mediator1\n",
                         "mediator1 ~~ mediator2")
           fit_sem(syn, d)
         }),
    list("names the coefficient label", "error",
         function() fit_sem("mediator1 ~ a*treatment\noutcome ~ b*mediator1 + treatment:mediator1\na == b", d)),
    list("latent means are planned for a later release", "error",
         function() fit_sem("eta =~ 1*mediator1 + mediator2 + mediator3\neta ~ treatment\neta ~ 1", d)),
    list("no start converged", "error",
         function() fit_sem("mediator1 ~ a*treatment\noutcome ~ b*mediator1\na == 1\na == 2", d)),
    list("is violated by", "error",
         function() fit_sem("mediator1 ~ a*treatment\noutcome ~ b*mediator1\na == 1\na == 2", d)),
    list("literal zero/nonzero contradiction", "error",
         function() fit_sem("mediator1 ~ a*treatment\noutcome ~ b*mediator1\na == 0\na == 1", d)),
    list("disagree; give n_starts in one place", "error",
         function() {
           fit_sem("mediator1 ~ a*treatment\noutcome ~ b*mediator1", d, n_starts = 3L,
                   control = sem_control(n_starts = 5L))
         }),
    list("conflicts with nloptr algorithm", "error",
         function() sem_control(optimizer = "slsqp", nloptr = list(algorithm = "NLOPT_LD_MMA"))),
    list("the starts disagree", "warning",
         function() fit_sem("M ~ a*X\nY ~ b*M + cp*X\na*b > 0.4", nt_nonlinear_data())),
    list("is not nested in", "error", function() {
      full <- fit_sem(nt_syn, d)
      other <- fit_sem(paste0("mediator1 ~ a1*treatment\noutcome ~ b1*mediator1 + b2*mediator2\n",
                              "mediator2 ~~ mediator1\nmediator2 ~ 0*treatment"), d)
      anova(full, other)
    }),
    list("the null lies on the boundary of the parameter space", "warning", function() {
      anova(fit_sem(paste0(nt_bounds, "\na > 0"), d), fit_sem(paste0(nt_bounds, "\na > 0\na == 0"), d))
    }),
    list("The MBCO statistic is not available (NA)", "warning", function() {
      fit <- fit_sem("mediator1 ~ a*treatment\noutcome ~ b*mediator1 + cp*treatment\na > 0.3", d)
      mbco_sem(fit, "a", "b")
    }),
    list("zero-product branches did not converge", "error", function() {
      real <- medfit:::.sem_fit_syntax
      n <- 0L
      testthat::local_mocked_bindings(.sem_fit_syntax = function(...) {
        n <<- n + 1L
        if (n == 2L) medfit:::.sem_no_convergence("planted branch failure")
        real(...)
      })
      fit_sem("mediator1 ~ a*treatment\noutcome ~ b*mediator1 + cp*treatment\na*b == 0", d)
    }),
    list("the model test is not valid for this model", "warning",
         function() fit_sem(nt_prod, d, se_type = "sandwich")),
    list("model-based standard errors assume normality, which a product violates", "warning",
         function() fit_sem(nt_prod, d)),
    list("is an ordered factor", "error", function() fit_sem(nt_fac, nt_fac_data(group = ordered(nt_grp)))),
    list("has only one level", "error", function() fit_sem(nt_fac, nt_fac_data(group = "a"))),
    list("makes the invalid name", "error",
         function() fit_sem(nt_fac, nt_fac_data(group = ifelse(nt_grp == "mid", "mid x", "low")))),
    list("is already a column of", "error", function() fit_sem(nt_fac, nt_fac_data(group_mid = 1))),
    list("expands to 2 terms", "error",
         function() fit_sem(sub("group", "b*group", nt_fac, fixed = TRUE), nt_fac_data())),
    list("is a categorical column, which a regression expands to dummies", "error",
         function() fit_sem(paste0(nt_fac, "\ngroup == 0"), nt_fac_data())),
    list("both sides are categorical columns", "error",
         function() fit_sem(paste0(nt_fac, " + group:site"), nt_fac_data(site = nt_site))),
    list("is constant in the rows the fit uses", "error",
         function() fit_sem(nt_fac, nt_fac_data(group = factor(nt_grp, levels = c("low", "mid", "high", "unused"))))),
    list("must be numeric: group", "error", function() fit_sem("group ~ treatment\noutcome ~ group", nt_fac_data()))
  )
}

# All warnings a call raises (a native fit can raise two), so one quoted fragment is found among them.
nt_warnings <- function(expr) {
  out <- character()
  withCallingHandlers(expr, warning = function(w) {
    out <<- c(out, conditionMessage(w))
    invokeRestart("muffleWarning")
  })
  out
}

test_that("every native error and warning the Troubleshooting guide quotes is real", {
  for (cs in nt_cases()) {
    trigger <- cs[[3]]
    if (cs[[2]] == "error") {
      expect_error(trigger(), cs[[1]], fixed = TRUE, info = cs[[1]])
    } else {
      expect_true(any(grepl(cs[[1]], nt_warnings(trigger()), fixed = TRUE)), info = cs[[1]])
    }
  }
})

test_that("the guide quotes every native fragment this test triggers", {
  skip_if_not(file.exists(guide_path()), "vignettes are not available (installed or built package)")
  txt <- paste(readLines(guide_path(), warn = FALSE), collapse = " ")
  for (cs in nt_cases()) {
    expect_true(grepl(cs[[1]], txt, fixed = TRUE), info = cs[[1]])
  }
})

test_that("planted: a reworded boundary warning fails the guide's trigger", {
  fx_skip_covr()
  d <- mediation_demo
  null <- fit_sem(paste0(nt_bounds, "\na > 0\na == 0"), d)
  full <- fit_sem(paste0(nt_bounds, "\na > 0"), d)
  frag <- "the null lies on the boundary of the parameter space"
  expect_true(any(grepl(frag, nt_warnings(anova(full, null)), fixed = TRUE)))
  reworded <- sem_mutate(.sem_anova_warn_boundary, frag, "the null sits on the edge of the parameter space")
  local_mocked_bindings(.sem_anova_warn_boundary = reworded)
  expect_false(any(grepl(frag, nt_warnings(anova(full, null)), fixed = TRUE)))
})

test_that("planted: a reworded model-test warning fails the guide's trigger", {
  fx_skip_covr()
  d <- mediation_demo
  frag <- "the model test is not valid for this model"
  expect_true(any(grepl(frag, nt_warnings(fit_sem(nt_prod, d, se_type = "sandwich")), fixed = TRUE)))
  reworded <- sem_mutate(.sem_product_warn, "the model test is not valid for this model: ",
                         "the model test is unavailable: ")
  local_mocked_bindings(.sem_product_warn = reworded)
  expect_false(any(grepl(frag, nt_warnings(fit_sem(nt_prod, d, se_type = "sandwich")), fixed = TRUE)))
})

# ---- native evidence errors (the "Errors that carry evidence" section of the guide) ----

ev_syn <- "repetition ~ a1*x\nimagery ~ a2*x\nrecall ~ cp*x + b1*repetition + b2*imagery"
ev_data <- function() readRDS(testthat::test_path("fixtures", "memory_exp.rds"))
ev_base <- "mediator1 ~ a*treatment\noutcome ~ b*mediator1 + cp*treatment"

test_that("a failed zero-product branch is an error carrying $ledger and $best_survivor", {
  real <- medfit:::.sem_fit_syntax
  n <- 0L
  testthat::local_mocked_bindings(.sem_fit_syntax = function(...) {
    n <<- n + 1L
    if (n == 2L) medfit:::.sem_no_convergence("planted branch failure")
    real(...)
  })
  err <- tryCatch(fit_sem(paste0(ev_base, "\na*b == 0"), mediation_demo), error = identity)
  expect_s3_class(err, "medfit_error_no_convergence")
  expect_match(conditionMessage(err), "zero-product branches did not converge", fixed = TRUE)
  expect_false(is.null(err$ledger))
  expect_true(is.finite(err$best_survivor$f))
  expect_false(is.null(err$best_survivor$id))
})

test_that("an all-empty union is medfit_sem_empty_union and carries certified-empty children", {
  err <- tryCatch(suppressWarnings(fit_sem(paste0(ev_base, "\na*b == 0\na == 1\nb == 1"), mediation_demo)),
                  error = identity)
  expect_s3_class(err, "medfit_sem_empty_union")
  expect_s3_class(err, "medfit_error_no_convergence")
  expect_match(conditionMessage(err), "no branch of the zero-product constraints converged", fixed = TRUE)
  expect_true(all(vapply(err$ledger$children, function(x) x$feasibility == "certified_empty", TRUE)))
})

test_that("a direct literal contradiction is medfit_sem_infeasible and carries $ledger", {
  err <- tryCatch(fit_sem(paste0(ev_base, "\na == 0\na == 1"), mediation_demo), error = identity)
  expect_s3_class(err, "medfit_sem_infeasible")
  expect_match(conditionMessage(err), "literal zero/nonzero contradiction", fixed = TRUE)
  expect_identical(err$ledger$feasibility, "certified_empty")
})

test_that("the 64-branch cap is a plain error with a not_enumerated ledger, with the 2^53 and overflow text", {
  cap <- function(n) {
    tryCatch(suppressWarnings(fit_sem(paste(c(ev_base, rep("a*b == 0", n)), collapse = "\n"), mediation_demo)),
             error = identity)
  }
  err <- cap(7L)
  expect_false(inherits(err, "medfit_error_no_convergence"))
  expect_match(conditionMessage(err), "branches to fit; at most 64 are supported", fixed = TRUE)
  expect_identical(err$ledger$enumeration$state, "not_enumerated")
  expect_identical(err$ledger$enumeration$required, 128L)
  expect_identical(err$ledger$branch_map$state, "not_enumerated")
  expect_match(conditionMessage(cap(54L)), "approximately 18014398509481984", fixed = TRUE)
  expect_match(conditionMessage(cap(2000L)), "overflow (Inf)", fixed = TRUE)
})

test_that("a covariance-stage failure is medfit_sem_covariance_error with the accepted likelihood, never a fit", {
  d <- ev_data()
  testthat::local_mocked_bindings(.sem_vcov = function(...) {
    stop(.sem_covariance_diagnostic("information_not_pd", "injected covariance failure"))
  })
  err <- tryCatch(suppressMessages(fit_sem(ev_syn, d, n_starts = 1L, information = "expected")), error = identity)
  expect_s3_class(err, "medfit_sem_covariance_error")
  expect_false(inherits(err, "medfit_error_no_convergence"))
  expect_identical(err$ledger$covariance, "failed")
  expect_match(err$ledger$post_fit$condition$message, "injected covariance failure", fixed = TRUE)
  expect_null(err$partial$vcov)
})

test_that("mbco_sem() retains a null whose covariance stage failed and says so", {
  d <- ev_data()
  full <- fit_sem(ev_syn, d, n_starts = 1L, information = "expected")
  vcov <- medfit:::.sem_vcov
  calls <- 0L
  testthat::local_mocked_bindings(.sem_vcov = function(...) {
    calls <<- calls + 1L
    if (calls == 1L) stop(.sem_covariance_diagnostic("information_not_pd", "injected null covariance failure"))
    vcov(...)
  })
  w <- nt_warnings(mbco_sem(full, a = "a1", b = "b1"))
  expect_true(any(grepl("likelihood retained, covariance unavailable", w, fixed = TRUE)))
})

test_that("a fit with a missing ledger is refused with medfit_error_ledger", {
  fit <- fit_sem(ev_syn, ev_data(), n_starts = 1L)
  fit@diagnostics$ledger <- NULL
  err <- tryCatch(mbco_sem(fit, "a1", "b1"), error = identity)
  expect_s3_class(err, "medfit_error_ledger")
  expect_match(conditionMessage(err), "missing, malformed or unresolved SEM outcome ledger", fixed = TRUE)
  fit@diagnostics$ledger <- list(schema_version = 999L)
  err <- tryCatch(mbco_sem(fit, "a1", "b1"), error = identity)
  expect_s3_class(err, "medfit_error_ledger")
  expect_false(inherits(err, "medfit_error_no_convergence"))
  expect_match(conditionMessage(err), "missing, malformed or unresolved SEM outcome ledger", fixed = TRUE)
  expect_identical(err$ledger$rejected_evidence, list(schema_version = 999L))
})

test_that("the guide quotes every evidence-error class and fragment this block triggers", {
  skip_if_not(file.exists(guide_path()), "vignettes are not available (installed or built package)")
  txt <- paste(readLines(guide_path(), warn = FALSE), collapse = " ")
  quoted <- c(
    "medfit_error_no_convergence", "medfit_sem_empty_union", "medfit_sem_infeasible",
    "medfit_sem_covariance_error", "medfit_error_ledger",
    "zero-product branches did not converge", "no branch of the zero-product constraints converged",
    "literal zero/nonzero contradiction", "branches to fit; at most 64 are supported",
    "likelihood retained, covariance unavailable", "missing, malformed or unresolved SEM outcome ledger",
    "$best_survivor", "not_enumerated", "2^53", "overflow (Inf)", "rejected_evidence"
  )
  for (frag in quoted) {
    expect_true(grepl(frag, txt, fixed = TRUE), info = frag)
  }
})

# ---- the muffling recipe quoted in "Silence one message or warning" ----

test_that("the withCallingHandlers recipe silences the lenient fixed_x note by class and only by that class", {
  syn <- "mediator1 ~ treatment\noutcome ~ mediator1 + treatment\ntreatment ~~ treatment"
  # without the recipe the note is shown (the case can fail)
  shown <- testthat::capture_messages(fit_sem(syn, data = mediation_demo))
  expect_true(any(grepl("the `fixed_x` default leaves", shown, fixed = TRUE)))
  # with the recipe, as the guide writes it, nothing reaches the console
  quiet <- testthat::capture_messages(
    withCallingHandlers(
      fit_sem(syn, data = mediation_demo),
      medfit_message_fixed_x_lenient = function(m) invokeRestart("muffleMessage")
    )
  )
  expect_length(quiet, 0L)
  # a handler for a class the note does not carry leaves it printing (planted defect)
  wrong <- testthat::capture_messages(
    withCallingHandlers(
      fit_sem(syn, data = mediation_demo),
      medfit_message_not_a_class = function(m) invokeRestart("muffleMessage")
    )
  )
  expect_true(any(grepl("the `fixed_x` default leaves", wrong, fixed = TRUE)))
  skip_if_not(file.exists(guide_path()), "vignettes are not available (installed or built package)")
  txt <- paste(readLines(guide_path(), warn = FALSE), collapse = "\n")
  expect_true(grepl("medfit_message_fixed_x_lenient = function(m) invokeRestart(\"muffleMessage\")", txt, fixed = TRUE))
})

# ---- the bound warnings of a nonlinear constraint (#685), the degenerate scaled statistic, logLik() beside a fit ----

# Fixtures of test-sem-optim-floor-warning.R. Vm and Vy sit in the nonlinear row a*b/sqrt(2*(b^2*Vm+Vy)) == q, so the
# solver floors them. The ordinary-scale data leave every variance far from the floor; the extreme-scale data put Vy
# on it.
gt_bound_fixture <- function(extreme) {
  if (extreme) {
    set.seed(7)
    n <- 250
    x <- stats::rbinom(n, 1, 0.5)
    m <- 1e3 * stats::rnorm(n)
    y <- 0.3 * x + 1e-3 * m + 1e-3 * stats::rnorm(n)
    share <- 1
  } else {
    set.seed(11)
    n <- 300
    x <- stats::rnorm(n)
    m <- 0.5 * x + stats::rnorm(n)
    y <- 0.4 * m + 0.2 * x + stats::rnorm(n)
    share <- 0.8
  }
  ma <- stats::lm(m ~ x)
  ya <- stats::lm(y ~ x + m)
  a <- unname(stats::coef(ma)[2])
  b <- unname(stats::coef(ya)[3])
  vm <- mean(stats::residuals(ma)^2)
  vy <- mean(stats::residuals(ya)^2)
  list(data = data.frame(X = x, M = m, Y = y), vm = vm, vy = vy, q = share * a * b / sqrt(2 * (b^2 * vm + vy)),
       ab = share * a * b)
}
# every warning message of the fit, with an optional bound line (`Vm < 0.5`)
gt_bound_warnings <- function(fx, bound = "") {
  model <- paste0("M ~ a*X\nY ~ cp*X + b*M\nM ~~ Vm*M\nY ~~ Vy*Y\n", bound,
                  "a*b/sqrt(2*(b^2*Vm+Vy)) == ", format(fx$q, digits = 17))
  msgs <- character()
  withCallingHandlers(
    fit_sem(model, fx$data, fixed_x = FALSE, meanstructure = NULL),
    warning = function(w) {
      msgs <<- c(msgs, conditionMessage(w))
      invokeRestart("muffleWarning")
    }
  )
  msgs
}

test_that("a variance on a user bound or on the solver floor warns as the troubleshooting guide says", {
  ord <- gt_bound_fixture(FALSE)
  up <- gt_bound_warnings(ord, sprintf("Vm < %s\n", format(ord$vm / 2, digits = 17)))
  expect_true(any(grepl("variance Vm is at the user's upper bound", up, fixed = TRUE)))
  expect_false(any(grepl("solver floor", up, fixed = TRUE)))
  # two variances on a user bound: the subject is plural, as the guide quotes
  two <- gt_bound_warnings(ord, sprintf("Vm < %s\nVy < %s\n", format(ord$vm / 2, digits = 17),
                                        format(ord$vy / 2, digits = 17)))
  expect_true(any(grepl("variances Vm, Vy are at the user's upper bound", two, fixed = TRUE)))
  lo <- gt_bound_warnings(ord, sprintf("Vm > %s\n", format(ord$vm * 2, digits = 17)))
  expect_true(any(grepl("variance Vm is at the user's lower bound", lo, fixed = TRUE)))
  expect_false(any(grepl("solver floor", lo, fixed = TRUE)))
  # a fit with a variance on the real floor keeps the solver-floor wording and has no user bound in it
  fl <- gt_bound_warnings(gt_bound_fixture(TRUE))
  expect_true(any(grepl("variance Vy is at the solver floor (1e-04 x its natural unit)", fl, fixed = TRUE)))
  expect_false(any(grepl("user's", fl, fixed = TRUE)))
  # the ordinary fit without a bound warns about neither
  none <- gt_bound_warnings(ord)
  expect_false(any(grepl("solver floor|user's", none)))
  # a constraint on paths alone (`a*b == k`) floors no variance and warns about no bound, even on the data that put the
  # variance of Y on the floor in the constraint above, and even with a user bound on a variance
  ext <- gt_bound_fixture(TRUE)
  path_only <- function(fx, bound) {
    msgs <- character()
    withCallingHandlers(
      fit_sem(paste0("M ~ a*X\nY ~ cp*X + b*M\nM ~~ Vm*M\nY ~~ Vy*Y\n", bound,
                     "a*b == ", format(fx$ab, digits = 17)), fx$data, fixed_x = FALSE, meanstructure = NULL),
      warning = function(w) {
        msgs <<- c(msgs, conditionMessage(w))
        invokeRestart("muffleWarning")
      }
    )
    msgs
  }
  expect_false(any(grepl("solver floor|user's", path_only(ext, ""))))
  expect_false(any(grepl("solver floor|user's", path_only(ord, sprintf("Vm < %s\n", format(ord$vm / 2, digits = 17))))))
  skip_if_not(file.exists(guide_path()), "vignettes are not available (installed or built package)")
  txt <- paste(readLines(guide_path(), warn = FALSE), collapse = "\n")
  for (frag in c("at the solver floor (1e-04 x its natural unit)", "at the user's upper bound",
                 "at the user's lower bound", "\"variances Vm, Vy are\"", "a*b/sqrt(2*(b^2*Vm+Vy)) == q")) {
    expect_true(grepl(frag, txt, fixed = TRUE), info = frag)
  }
})

test_that("a degenerate scaled statistic warns with the classes and the message the guide quotes", {
  # `y ~ x` with `x ~~ 0.3*x` restricts the variance of a balanced binary predictor (test-sem-mlfamily-guards.R)
  set.seed(8)
  d <- data.frame(x = c(rep(0, 100L), rep(1, 100L)))
  d$y <- 0.4 * d$x + stats::rt(200, 5)
  cnd <- NULL
  withCallingHandlers(
    fit_sem("y ~ x\nx ~~ 0.3*x", d, estimator = "MLM", fixed_x = FALSE, n_starts = 1),
    warning = function(w) {
      if (inherits(w, "medfit_warning_mlfamily_degenerate")) cnd <<- w
      invokeRestart("muffleWarning")
    }
  )
  expect_s3_class(cnd, "medfit_warning_mlfamily")
  expect_true(grepl("the scaled statistic is not defined for this fit and is reported as NA", conditionMessage(cnd),
                    fixed = TRUE))
  # "MLR" reaches the same warning through its own trace check, and only for a fit with df > 0 (R/sem-mlr.R). The
  # negative control is an overidentified fit (df = 1, `y ~ m` with no direct path) whose statistic is well defined: it
  # does not warn. No small fixture makes the Yuan-Bentler numerator degenerate, so the degenerate verdict is forced
  # with a mock, and the same control fit must then warn: that shows the control can fail.
  set.seed(9)
  ov <- data.frame(x = c(rep(0, 100L), rep(1, 100L)))
  ov$m <- 0.5 * ov$x + stats::rnorm(200)
  ov$y <- 0.4 * ov$m + stats::rnorm(200)
  ctl <- function() {
    seen <- NULL
    fit <- withCallingHandlers(
      fit_sem("m ~ x\ny ~ m", ov, estimator = "MLR", fixed_x = FALSE, n_starts = 1),
      warning = function(w) {
        if (inherits(w, "medfit_warning_mlfamily")) seen <<- w
        invokeRestart("muffleWarning")
      }
    )
    list(fit = fit, warning = seen)
  }
  ok <- ctl()
  expect_equal(ok$fit@df, 1)
  expect_true(is.finite(generics::glance(ok$fit)$scaling_factor))
  expect_null(ok$warning)
  testthat::local_mocked_bindings(.sem_mlfamily_degenerate = function(...) "trace_ratio")
  expect_s3_class(ctl()$warning, "medfit_warning_mlfamily_degenerate")
  mlr <- NULL
  withCallingHandlers(
    fit_sem("y ~ x\nx ~~ 0.3*x", d, estimator = "MLR", fixed_x = FALSE, n_starts = 1),
    warning = function(w) {
      if (inherits(w, "medfit_warning_mlfamily_degenerate")) mlr <<- w
      invokeRestart("muffleWarning")
    }
  )
  expect_s3_class(mlr, "medfit_warning_mlfamily")
  expect_true(grepl("estimator = \"MLR\": the scaled statistic is not defined for this fit and is reported as NA",
                    conditionMessage(mlr), fixed = TRUE))
  skip_if_not(file.exists(guide_path()), "vignettes are not available (installed or built package)")
  txt <- paste(readLines(guide_path(), warn = FALSE), collapse = "\n")
  for (frag in c("the scaled statistic is not defined for this fit and is reported as NA",
                 "`medfit_warning_mlfamily_degenerate`", "`medfit_warning_mlfamily`", "Check that fired:")) {
    expect_true(grepl(frag, txt, fixed = TRUE), info = frag)
  }
})

test_that("MLR with a partial fixed_x subset outside the validated case warns with the second class the guide names", {
  # a fixed mean (`z ~ 0*1`) of a free exogenous variable beside the fixed `x` (helper-partial-refusal.R)
  set.seed(5)
  n <- 300
  x <- stats::rexp(n) + 1
  z <- 0.4 * x + stats::rexp(n) - 1.2
  d <- data.frame(x = x, z = z, y = 0.3 * x + 0.4 * z + stats::rexp(n) - 1)
  seen <- NULL
  fit <- withCallingHandlers(
    fit_sem("y ~ x + z\nz ~ 0*1", d, estimator = "MLR", fixed_x = "x"),
    warning = function(w) {
      if (inherits(w, "medfit_warning_mlr")) seen <<- w
      invokeRestart("muffleWarning")
    }
  )
  expect_s3_class(seen, "medfit_warning_mlr_fixed_x")
  expect_s3_class(seen, "medfit_warning_mlr")
  expect_false(inherits(seen, "medfit_warning_mlfamily"))
  expect_true(grepl("is not defined for this fit and is reported as NA (chisq_scaled, scaling_factor, p_value_scaled)",
                    conditionMessage(seen), fixed = TRUE))
  expect_true(grepl("`fixed_x` fixes only some of the exogenous observed variables and", conditionMessage(seen),
                    fixed = TRUE))
  expect_true(is.na(generics::glance(fit)$scaling_factor))
  # a negative control that reaches the same check: a valid partial subset (`x` fixed, `z` free: one nuisance
  # covariance) of an overidentified observed-variable recursive model with no statement on the exogenous variables.
  # The scaled statistic is defined and nothing warns. The control can fail: with `.sem_nuisance_refusal()` forced to
  # give a reason, the same fit warns with the class the guide names.
  m <- 0.5 * x + 0.2 * z + stats::rexp(n) - 1
  d2 <- data.frame(x = x, z = z, m = m, y = 0.3 * m + 0.4 * x + stats::rexp(n) - 1)
  partial <- function() {
    quiet <- NULL
    fit2 <- withCallingHandlers(
      fit_sem("m ~ x + z\ny ~ m + x", d2, estimator = "MLR", fixed_x = "x"),
      warning = function(w) {
        if (inherits(w, "medfit_warning_mlr")) quiet <<- w
        invokeRestart("muffleWarning")
      }
    )
    list(fit = fit2, warning = quiet)
  }
  ok <- partial()
  expect_equal(ok$fit@internals$fixed_x, "x")
  expect_false(is.null(medfit:::.sem_nuisance_pairs(ok$fit@internals$partable, ok$fit@internals$fixed_x)))
  expect_null(ok$warning)
  expect_true(is.finite(generics::glance(ok$fit)$scaling_factor))
  testthat::local_mocked_bindings(.sem_nuisance_refusal = function(...) "a forced reason")
  expect_s3_class(partial()$warning, "medfit_warning_mlr_fixed_x")
  skip_if_not(file.exists(guide_path()), "vignettes are not available (installed or built package)")
  txt <- paste(readLines(guide_path(), warn = FALSE), collapse = "\n")
  for (frag in c("`medfit_warning_mlr_fixed_x`", "`medfit_warning_mlr`",
                 "`fixed_x` fixes only some of the exogenous observed variables and")) {
    expect_true(grepl(frag, txt, fixed = TRUE), info = frag)
  }
})

test_that("AIC() of a fit and the logLik() of a fit stops as the guide says", {
  syn <- "mediator1 ~ treatment\noutcome ~ mediator1 + treatment"
  free <- fit_sem(syn, mediation_demo, fixed_x = FALSE)
  fixed <- fit_sem(syn, mediation_demo, fixed_x = TRUE)
  expect_error(stats::AIC(free, stats::logLik(fixed)), "have different `fixed_x` sets", fixed = TRUE)
  # the same fixed set is not refused, so the check can fail
  expect_no_error(stats::AIC(free, stats::logLik(free)))
  # the other direction: a fit with a fixed_x set beside the logLik() of any fit has its own refusal
  cond <- paste("a SEMFit with `fixed_x` has a conditional likelihood and cannot be compared with a model of",
                "another class")
  expect_error(stats::AIC(fixed, stats::logLik(free)), cond, fixed = TRUE)
  expect_error(stats::AIC(fixed, stats::logLik(fixed)), "conditional likelihood and cannot be compared", fixed = TRUE)
  expect_no_error(stats::AIC(fixed, fixed))
  skip_if_not(file.exists(guide_path()), "vignettes are not available (installed or built package)")
  txt <- paste(readLines(guide_path(), warn = FALSE), collapse = "\n")
  expect_true(grepl("have different `fixed_x` sets", txt, fixed = TRUE))
  expect_true(grepl("AIC(free_fit, logLik(fixed_fit))", txt, fixed = TRUE))
  expect_true(grepl("AIC(fixed_fit, logLik(fixed_fit))", txt, fixed = TRUE))
  # the advice is to pass the fits themselves, which the engine accepts
  expect_true(grepl("AIC(fit_a, fit_b)", txt, fixed = TRUE))
  expect_true(grepl("AIC(fixed_fit, other_fixed_fit)", txt, fixed = TRUE))
  expect_true(grepl(cond, txt, fixed = TRUE))
})

test_that("the parametric bootstrap warns about an inaccurate covariance matrix as the guide says", {
  frags <- c("The covariance matrix of the estimates is inaccurate",
             "The estimates or their covariance matrix have missing or infinite values",
             "The covariance matrix of the estimates is too inaccurate for some standard errors")
  expect_warning(boot_with_vcov(matrix(c(1, 1 + 1e-6, 1 + 1e-6, 1), 2)), frags[1], fixed = TRUE)
  expect_error(boot_with_vcov(matrix(c(1, NA, NA, 1), 2)), frags[2], fixed = TRUE)
  expect_warning(.warn_vcov_inaccurate("nde"), frags[3], fixed = TRUE)
  expect_no_warning(boot_with_vcov(diag(2)))
  skip_if_not(file.exists(guide_path()), "vignettes are not available (installed or built package)")
  guide <- paste(readLines(guide_path(), warn = FALSE), collapse = "\n")
  for (frag in frags) expect_true(grepl(frag, guide, fixed = TRUE), label = frag)
})

test_that("a fitted SEM that leaves out a pair of mediators warns, and a wrong residual_cov stops, as the guide says", {
  syn <- function(...) {
    paste0("mediator1 ~ treatment\nmediator3 ~ treatment\noutcome ~ treatment + mediator1 + mediator3\n", ...)
  }
  ex <- function(model, mediator = c("mediator1", "mediator3"), ...) {
    extract_mediation(fit_sem(model, mediation_demo), treatment = "treatment", mediator = mediator,
                      outcome = "outcome", ...)
  }
  unstated <- "medfit_warning_residual_cov_fixed_unstated"
  refused <- "medfit_error_residual_cov_invalid"
  frags <- c("so their residual covariance is fixed at 0", "so they are fixed at 0",
             "medfit does not change or refit a model")
  expect_warning(ex(syn()), frags[1], fixed = TRUE, class = unstated)
  three <- paste0("mediator1 ~ treatment\nmediator2 ~ treatment\nmediator3 ~ treatment\n",
                  "outcome ~ treatment + mediator1 + mediator2 + mediator3")
  expect_warning(ex(three, paste0("mediator", 1:3)), frags[2], fixed = TRUE, class = unstated)
  # the two lines that the guide offers
  expect_no_warning(ex(syn("mediator1 ~~ mediator3")))
  expect_no_warning(ex(syn("mediator1 ~~ 0*mediator3")))
  # nolint start: infix_spaces_linter.
  expect_error(ex(syn(), residual_cov = mediator1 ~~ mediator3), frags[3], fixed = TRUE, class = refused)
  expect_no_warning(ex(syn(), residual_cov = mediator1 ~~ 0*mediator3))
  # nolint end
  skip_if_not(file.exists(guide_path()), "vignettes are not available (installed or built package)")
  guide <- paste(readLines(guide_path(), warn = FALSE), collapse = "\n")
  for (frag in c(frags, unstated, refused)) expect_true(grepl(frag, guide, fixed = TRUE), label = frag)
})

test_that("a lavaan model that does not identify a path stops, and so does a fit without a covariance matrix", {
  skip_if_not_installed("lavaan")
  paths <- "mediator1 ~ treatment\noutcome ~ treatment + mediator1\n"
  ex <- function(model, ...) {
    fit <- suppressWarnings(lavaan::sem(model, mediation_demo, ...))
    extract_mediation(fit, treatment = "treatment", mediator = "mediator1", outcome = "outcome")
  }
  classes <- c("medfit_error_not_identified", "medfit_error_no_covariance")
  frags <- c("other values fit the data equally well", "has no covariance matrix of the estimates")
  expect_error(ex(paste0(paths, "mediator1 ~~ outcome")), frags[1], fixed = TRUE, class = classes[1])
  expect_error(ex(paths, se = "none"), frags[2], fixed = TRUE, class = classes[2])
  # the two ways out that the guide gives
  expect_no_error(ex(paste0(paths, "mediator1 ~~ 0*outcome")))
  expect_no_error(ex(paths))
  # the sem engine guide: fit_sem() refuses the model itself
  both <- "mediator1 ~ treatment + w*covariate1\noutcome ~ treatment + b*mediator1\nmediator1 ~~ outcome\nw == 0\n"
  expect_error(fit_sem(paste0(paths, "mediator1 ~~ outcome"), mediation_demo), "more free parameters")
  expect_error(suppressWarnings(fit_sem(both, mediation_demo)), "no start converged")
  skip_if_not(file.exists(guide_path()), "vignettes are not available (installed or built package)")
  guide <- paste(readLines(guide_path(), warn = FALSE), collapse = "\n")
  for (frag in c(frags, classes)) expect_true(grepl(frag, guide, fixed = TRUE), label = frag)
})
