# D1 acceptance matrix (ledger D2, criterion 1), local-only: the scaled statistic with a partial `fixed_x` subset equals
# lavaan's recast model on 20 seeds, six configurations (two, one, one other pair and all but one exogenous variable
# fixed; no mean structure; a linear equality constraint) and four estimators (MLR also with the expected
# information): the estimates and standard errors of the parameters that mean the same thing in both models, the
# scaling factor, the scaled statistic, and for MLMV the shift, for MLMVS the scaled df. Measured maximum gaps at the
# time of writing: coefficients 1.2e-6, SEs 3.6e-7, factor 1.5e-6, scaled statistic 1.5e-6 (lavaan stops its optimizer
# about 1e-6 from the optimum, the same band as the 1e-5 tolerance of the other lavaan comparisons of this family). The
# metamorphic, planted-defect, frozen-reference and zero-covariance tests below the matrix moved here from the hosted
# guard test-sem-mlfamily-partial-fixed-x.R, which is kept to about 3 s.
skip_unless_local()
skip_if_not_installed("lavaan")

test_that("partial fixed_x scaled statistic equals the lavaan recast on 20 seeds x 6 configurations x 4 estimators", {
  for (seed in 1:20) {
    d <- nz_data(seed)
    for (cn in names(nzm_configs)) {
      for (est in c("MLR", "MLM", "MLMV", "MLMVS")) {
        for (inf in if (est == "MLR" && cn == "two_fixed") c("observed", "expected") else "observed") {
          gp <- nzm_gaps(nzm_configs[[cn]], d, est, inf)
          info <- sprintf("seed %d, %s, %s, %s information", seed, cn, est, inf)
          expect_identical(unname(gp[["df"]]), 0, info = info)
          expect_lt(gp[["coef"]], 1e-5, label = paste("coef gap", info))
          expect_lt(gp[["se"]], 1e-5, label = paste("se gap", info))
          expect_lt(gp[["factor"]], 1e-5, label = paste("factor gap", info))
          expect_lt(gp[["scaled"]], 1e-5, label = paste("scaled gap", info))
          if (est == "MLMV") expect_lt(gp[["shift"]], 1e-5, label = paste("shift gap", info))
          if (est == "MLMVS") expect_lt(gp[["df_scaled"]], 1e-5, label = paste("df* gap", info))
        }
      }
    }
  }
})

test_that("the hand derivation agrees with the engine across seeds, subsets, a mean-free model and a tie", {
  eq <- list(m = c("x", "cv", "w"), y = c("m", "x", "c2"))
  for (seed in c(3, 7, 11)) {
    d <- nz_data(seed)
    for (cn in c("two_fixed", "one_fixed", "other_two", "no_mean")) {
      cfg <- nzm_configs[[cn]]
      md <- nz_model(eq, free = cfg$free, fixed = cfg$fixed, data = d, mean = cfg$mean)
      h <- nz_hand(md, nz_ols(md))
      f <- function(est) {
        generics::glance(fit_sem(cfg$syntax, d, estimator = est, fixed_x = cfg$fixed, meanstructure = cfg$mean))
      }
      info <- paste(seed, cn)
      expect_equal(f("MLR")$scaling_factor, h$mlr, tolerance = 1e-4, info = info)
      expect_equal(f("MLM")$scaling_factor, h$mlm, tolerance = 1e-6, info = info)
      expect_equal(f("MLMV")$scaling_factor, h$mlmv_scale, tolerance = 1e-6, info = info)
      expect_equal(f("MLMV")$shift_parameter, h$mlmv_shift, tolerance = 1e-6, info = info)
      expect_equal(f("MLMVS")$df_scaled, h$mlmvs_df, tolerance = 1e-6, info = info)
      expect_equal(f("MLMVS")$scaling_factor, h$mlmvs_factor, tolerance = 1e-6, info = info)
    }
  }
})

test_that("a product column left free by the subset equals the recast model with the product as a data column", {
  set.seed(3)
  n <- 250
  d <- data.frame(x = stats::rnorm(n), w = stats::rnorm(n))
  d$m <- 0.4 * d$x + 0.3 * d$w + stats::rexp(n) - 1
  d$y <- 0.4 * d$m + 0.2 * d$x * d$w + stats::rexp(n) - 1
  d$xw <- d$x * d$w
  for (est in c("MLR", "MLM", "MLMV", "MLMVS")) {
    g <- generics::glance(fit_sem("m ~ x + w\ny ~ m + x + w + x:w", d, estimator = est, fixed_x = c("x", "w")))
    lv <- suppressWarnings(lavaan::sem("m ~ x + w\ny ~ m + x + w + xw\nxw ~ x + w", d, estimator = est, fixed.x = TRUE,
                                       meanstructure = TRUE))
    fm <- lavaan::fitMeasures(lv, c("df", "chisq.scaled", "chisq.scaling.factor"))
    expect_equal(g$df, fm[["df"]], info = est)
    expect_equal(g$scaling_factor, fm[["chisq.scaling.factor"]], tolerance = 1e-5, info = est)
    expect_equal(g$chisq_scaled, fm[["chisq.scaled"]], tolerance = 1e-5, info = est)
  }
})

# Finding, not a gate (unchanged by D1: the standard errors are bit-identical to origin/dev): the engine holds the
# covariances of the fixed and the free exogenous variables as known, so the standard error of a free exogenous
# variable's own mean is the one conditional on them. Stated precisely (C3, measured against lavaan on nz_data(1)):
# the engine's SE of the mean of cv equals the SE that the recast model (cv ~ x + w, fixed.x = TRUE) gives for the
# fitted mean of cv AT THE SAMPLE MEANS of the fixed variables, which is the intercept of the recast fit with the fixed
# predictors centered (0.06074009 both, to 1e-6, and sqrt(residual variance of the recast fit / n)). It is NOT the SE
# of the recast model's
# intercept with the raw predictors (0.06093985: the intercept at x = 0 carries the extra variance of the slopes times
# the squared sample means), and it is below the marginal sd / sqrt(n) (0.06399) for a free variable correlated with the
# fixed ones. The paths, intercepts and residual variances of the endogenous variables, which the acceptance matrix
# compares with the recast, are not affected. Variances and means of the free exogenous variables are not comparable
# one to one with the recast's (there they are conditional on the fixed variables).
test_that("the SE of a free exogenous mean equals lavaan's SE of the fitted mean at the fixed sample means (C3)", {
  d <- nz_data(1)
  fit <- fit_sem(nzm_syntax, d, estimator = "ML", fixed_x = c("x", "w"))
  se_engine <- fit@table$se[fit@table$lhs == "cv" & fit@table$op == "~1"]
  centered <- d
  centered$x <- d$x - mean(d$x)
  centered$w <- d$w - mean(d$w)
  syn <- nz_recast_syntax(nzm_syntax, c("x", "w"), c("cv", "c2"))
  fit_c <- lavaan::sem(syn, centered, fixed.x = TRUE, meanstructure = TRUE)
  fit_raw <- lavaan::sem(syn, d, fixed.x = TRUE, meanstructure = TRUE)
  se_of <- function(f) {
    pe <- lavaan::parameterEstimates(f)
    pe$se[pe$lhs == "cv" & pe$op == "~1"]
  }
  expect_equal(se_engine, se_of(fit_c), tolerance = 1e-6)
  pe_c <- lavaan::parameterEstimates(fit_c)
  expect_equal(se_engine, sqrt(pe_c$est[pe_c$lhs == "cv" & pe_c$op == "~~" & pe_c$rhs == "cv"] / nrow(d)),
               tolerance = 1e-6)
  # the raw-predictor intercept differs (a planted control: the test above would pass for the wrong estimand if it did
  # not), and the marginal sd / sqrt(n) is larger
  expect_gt(abs(se_of(fit_raw) - se_engine) / se_engine, 1e-3)
  expect_lt(se_engine, 0.97 * stats::sd(d$cv) / sqrt(nrow(d)))
})

# ---- moved from the hosted file (2026-12-11, the hosted guard is test-sem-mlfamily-partial-fixed-x.R) ----

test_that("the scaled statistic with a partial fixed_x subset equals lavaan's recast model (four estimators)", {
  skip_if_not_installed("lavaan")
  for (seed in 1:2) {
    d <- nz_data(seed)
    for (est in nzp_estimators) {
      e <- nzp_engine(est, d, c("x", "w"))
      r <- nz_recast(nzp_syntax, d, c("x", "w"), c("cv", "c2"), est)
      info <- paste(est, "seed", seed)
      expect_equal(e$df, r$df, info = info)
      expect_equal(e$factor, r$factor, tolerance = 1e-5, info = info)
      expect_equal(e$scaled, r$scaled, tolerance = 1e-5, info = info)
      if (est == "MLMV") expect_equal(e$shift, r$shift, tolerance = 1e-5, info = info)
      if (est == "MLMVS") expect_equal(e$df_scaled, r$df_scaled, tolerance = 1e-5, info = info)
    }
  }
})

test_that("the scaled statistic with a partial fixed_x subset equals an independent hand derivation", {
  for (seed in 1:2) {
    d <- nz_data(seed)
    md <- nz_model(nzp_eq, free = c("cv", "c2"), fixed = c("x", "w"), data = d)
    h <- nz_hand(md, nz_ols(md))
    naive <- nz_hand(md, nz_ols(md), augment = FALSE)
    # MLR: tolerance 1e-4 because the hand derivation takes the information and scores by central differences
    expect_equal(nzp_engine("MLR", d, c("x", "w"))$factor, h$mlr, tolerance = 1e-4, info = as.character(seed))
    expect_equal(nzp_engine("MLM", d, c("x", "w"))$factor, h$mlm, tolerance = 1e-6, info = as.character(seed))
    mv <- nzp_engine("MLMV", d, c("x", "w"))
    expect_equal(mv$factor, h$mlmv_scale, tolerance = 1e-6, info = as.character(seed))
    expect_equal(mv$shift, h$mlmv_shift, tolerance = 1e-6, info = as.character(seed))
    mvs <- nzp_engine("MLMVS", d, c("x", "w"))
    expect_equal(mvs$factor, h$mlmvs_factor, tolerance = 1e-6, info = as.character(seed))
    expect_equal(mvs$df_scaled, h$mlmvs_df, tolerance = 1e-6, info = as.character(seed))
    # positive control: the hand trace without the nuisance columns is the defect, and it is far from the answer
    expect_gt(abs(naive$mlm - h$mlm), 0.5)
  }
})

test_that("the hand derivation covers a mean-free model and a linear equality constraint", {
  d <- nz_data(3)
  md <- nz_model(nzp_eq, free = c("cv", "c2"), fixed = c("x", "w"), data = d, mean = FALSE)
  h <- nz_hand(md, nz_ols(md))
  for (est in c("MLM", "MLMV")) {
    e <- nzp_engine(est, d, c("x", "w"), meanstructure = FALSE)
    expect_equal(e$factor, if (est == "MLM") h$mlm else h$mlmv_scale, tolerance = 1e-6, info = est)
  }
  expect_equal(nzp_engine("MLR", d, c("x", "w"), meanstructure = FALSE)$factor, h$mlr, tolerance = 1e-4)
  # `a*x` in both equations: the same slope of x on m and on y
  syn <- "m ~ a*x + cv + w\ny ~ m + a*x + c2"
  fit <- fit_sem(syn, d, estimator = "MLM", fixed_x = c("x", "w"))
  md1 <- nz_model(nzp_eq, free = c("cv", "c2"), fixed = c("x", "w"), data = d)
  th <- nz_ols(md1)
  common <- setdiff(names(th), c("m~x", "y~x"))
  th[common] <- fit@theta[common]
  th[c("m~x", "y~x")] <- fit@theta[["a"]]
  hc <- nz_hand(md1, th, ties = list(c("m~x", "y~x")))
  expect_equal(generics::glance(fit)$scaling_factor, hc$mlm, tolerance = 1e-5)
})

# a covariance fixed at 0 is a restriction, not a nuisance quantity: a variable of E that carries a statement is left
# out of the engine's pairing, so its covariance with F is omitted (0). lavaan's plain model (fixed.x = TRUE, the same
# syntax) is the oracle there, and the unset default (the lenient subset) produces these partial subsets.
test_that("a partial subset whose covariances are fixed at 0 equals lavaan's own model, for all four estimators", {
  skip_if_not_installed("lavaan")
  set.seed(1)
  n <- 200
  d <- data.frame(x = stats::rexp(n) - 1, w = stats::rnorm(n), z = stats::rnorm(n))
  d$m <- 0.5 * d$x + 0.3 * d$w + stats::rexp(n) - 1
  d$y <- 0.4 * d$m + stats::rexp(n) - 1
  models <- c("m ~ x + w + z\ny ~ m\nx ~~ z", "m ~ x + w\ny ~ m\nx ~~ 1*x")
  for (m in models) {
    for (est in nzp_estimators) {
      fit <- suppressMessages(fit_sem(m, d, estimator = est))
      expect_null(medfit:::.sem_nuisance_pairs(fit@internals$partable, fit@internals$fixed_x))
      lv <- suppressWarnings(lavaan::sem(m, d, estimator = est, fixed.x = TRUE, meanstructure = TRUE))
      fm <- lavaan::fitMeasures(lv, c("df", "chisq.scaled", "chisq.scaling.factor"))
      g <- generics::glance(fit)
      info <- paste(gsub("\n", ";", m), est)
      expect_equal(g$df, fm[["df"]], info = info)
      expect_equal(g$scaling_factor, fm[["chisq.scaling.factor"]], tolerance = 1e-5, info = info)
      expect_equal(g$chisq_scaled, fm[["chisq.scaled"]], tolerance = 1e-5, info = info)
    }
  }
  # a `~1` statement leaves the variable paired, so its covariance with the fixed one IS a nuisance quantity, and the
  # recast model (x regressed on w) is the oracle
  m <- "m ~ x + w\ny ~ m\nx ~ 1"
  for (est in nzp_estimators) {
    fit <- suppressMessages(fit_sem(m, d, estimator = est))
    expect_false(is.null(medfit:::.sem_nuisance_pairs(fit@internals$partable, fit@internals$fixed_x)))
    r <- nz_recast("m ~ x + w\ny ~ m", d, "w", "x", est)
    expect_equal(generics::glance(fit)$scaling_factor, r$factor, tolerance = 1e-5, info = est)
  }
})

# Numeric neutrality: a fit with no nuisance covariance (fixed_x TRUE, FALSE, or a vector naming every exogenous
# variable) takes the code path it always took. The reference values were recorded at origin/dev c6215370 (the fit of
# nz_data(1), nzp_syntax, meanstructure = TRUE); a bit-for-bit comparison of 360 fits (four estimators and ML, three
# fixed_x shapes, mean structure TRUE and FALSE, three seeds, four models) against that tree was identical.
test_that("fixed_x TRUE, FALSE and a full vector reproduce the values of the tree before the fix", {
  ref <- list(
    MLR = list(`TRUE` = c(0.894700508215, 0.135032101140), `FALSE` = c(0.894700508855, 0.135032101042)),
    MLM = list(`TRUE` = c(0.892744879669, 0.135327899679), `FALSE` = c(0.893888712884, 0.135154732097)),
    MLMV = list(`TRUE` = c(0.908245793123, 0.184218887820), `FALSE` = c(0.908632153420, 0.181639633267)),
    MLMVS = list(`TRUE` = c(0.924015852134, 0.130748070215), `FALSE` = c(0.923618766328, 0.130804281938))
  )
  d <- nz_data(1)
  for (est in names(ref)) {
    for (fx in c("TRUE", "FALSE", "full")) {
      f <- fit_sem(nzp_syntax, d, estimator = est, fixed_x = switch(fx, `TRUE` = TRUE, `FALSE` = FALSE,
                                                                    full = c("x", "w", "cv", "c2")))
      expect_null(medfit:::.sem_nuisance_setup(f, medfit:::.sem_sample(f@data[, f@internals$ram$obs], f@internals$ram)))
      g <- generics::glance(f)
      want <- ref[[est]][[if (fx == "full") "TRUE" else fx]]
      expect_equal(c(g$scaling_factor, g$chisq_scaled), want, tolerance = 1e-6, info = paste(est, fx))
    }
  }
})

test_that("planted defects in the nuisance augmentation fail the oracle", {
  skip_if_not_installed("lavaan")
  d <- nz_data(1)
  r <- nz_recast(nzp_syntax, d, c("x", "w"), c("cv", "c2"), "MLM")
  baseline <- generics::glance(fit_sem(nzp_syntax, d, estimator = "MLM", fixed_x = c("x", "w")))$scaling_factor
  expect_equal(baseline, r$factor, tolerance = 1e-5)
  gap_with <- function(name, pattern, replacement) {
    fn <- sem_mutate(get(name, envir = asNamespace("medfit")), pattern, replacement)
    testthat::local_mocked_bindings(.package = "medfit", .env = environment(), !!name := fn)
    got <- tryCatch(generics::glance(fit_sem(nzp_syntax, d, estimator = "MLM", fixed_x = c("x", "w")))$scaling_factor,
                    error = function(e) NA_real_)
    if (is.na(got)) Inf else abs(got - r$factor)
  }
  # (1) no nuisance pair is found: the engine's earlier trace (the defect itself)
  expect_gt(gap_with(".sem_nuisance_pairs", "if (!any(hit)) {", "if (TRUE) {"), 0.1)
  # (2) the symmetric position of the nuisance entry is not set (an asymmetric implied covariance)
  expect_gt(gap_with(".sem_nuisance_ram", "out$pos_s2 <- c(ram$pos_s2, (row - 1L) * nv + col)",
                     "out$pos_s2 <- c(ram$pos_s2, (col - 1L) * nv + row)"), 1e-3)
  # (3) the nuisance parameters sit at 0 instead of the sample covariance (the stationarity certificate refuses)
  expect_gt(gap_with(".sem_nuisance_setup", "pairs$value, ", "0 * pairs$value, "), 1e-3)
  # (4) the model-based covariance of the non-augmented model (the dimensions then disagree: the fit errors)
  expect_gt(gap_with(".sem_mlfamily_parts", "v = .sem_nuisance_vcov(aug, smp, \"expected\")", "v = model_fit@vcov"),
            1e-3)
})

# Metamorphic invariance, independent of any oracle: the Yuan-Bentler factor of MLR does not depend on which saturated
# exogenous moments are fixed (every nuisance and exogenous parameter adds the same amount to both traces), so a partial
# subset must give the factor of fixed_x = TRUE and of fixed_x = FALSE (they agree to 2e-8, the solver's tolerance, over
# 5 seeds, both mean structures, five subsets). The defective trace gave 2.3 where this gives 0.89. MLM, MLMV and MLMVS
# have no such invariance (their Gamma changes with the fixed set), which is why they need the lavaan recast.
test_that("the MLR factor is the same for every fixed_x subset of a saturated exogenous block", {
  for (seed in 1:2) {
    d <- nz_data(seed)
    for (ms in c(TRUE, FALSE)) {
      f <- function(fx) {
        generics::glance(fit_sem(nzp_syntax, d, estimator = "MLR", fixed_x = fx, meanstructure = ms))$scaling_factor
      }
      base <- f(TRUE)
      for (fx in list(FALSE, c("x", "w"), "x", c("w", "cv"))) {
        expect_equal(f(fx), base, tolerance = 1e-6, info = paste(seed, ms, paste(fx, collapse = ",")))
      }
    }
  }
})

# A real `==` row (the tied configuration) is the only cell where the constraint projection of the augmented covariance
# matters: a shared label gives no constraint row (QA of D1: the projection omitted survived the earlier files).
test_that("the tied configuration has a real constraint row, and omitting its projection fails the oracle", {
  cfg <- nzm_configs$tied
  d <- nz_data(1)
  fit <- fit_sem(cfg$syntax, d, estimator = "MLM", fixed_x = cfg$fixed)
  expect_identical(nrow(fit@internals$constraints[fit@internals$constraints$op == "==", ]), 1L)
  expect_lt(nzm_gaps(cfg, d, "MLM")[["factor"]], 1e-5)
  fn <- sem_mutate(medfit:::.sem_nuisance_vcov, "aug$cons, ", "NULL, ")
  testthat::local_mocked_bindings(.sem_nuisance_vcov = fn)
  expect_gt(nzm_gaps(cfg, d, "MLM")[["factor"]], 1e-2)
})

# ---- loop 2 of the review (C2, R2, R3) ----

test_that("a latent model with no nuisance pair runs the plain MLR trace and equals lavaan's own model (C2)", {
  # A statement on the free exogenous variable (`w ~~ 1*w`, `w ~~ w`, `z ~~ z`) leaves it unpaired, so a partial subset
  # has no nuisance covariance and the latent check never runs; the plain trace is then the whole of lavaan's model
  # (the omitted covariances with the fixed variable are a restriction counted in df, in both). Positive df, so the
  # factor is not NA: engine and lavaan agree to 1e-5 and no warning is raised. With a nuisance pair (pfx_latent) the
  # same latent shape is reported as NA with a warning (the hosted guard).
  d <- pfx_data(400, 41)
  cases <- list("f =~ y1 + y2 + y3\nf ~ x + w\nw ~~ 1*w", "f =~ y1 + y2 + y3\nf ~ x + w + z\nw ~~ w\nz ~~ z")
  for (m in cases) {
    fit <- fit_sem(m, d, estimator = "MLR", fixed_x = "x")
    expect_null(medfit:::.sem_nuisance_pairs(fit@internals$partable, fit@internals$fixed_x), info = m)
    expect_no_warning(g <- generics::glance(fit))
    expect_null(fit@diagnostics$mlr$unsupported)
    expect_gt(g$df, 0)
    l <- suppressWarnings(lavaan::sem(m, d, estimator = "MLR", fixed.x = TRUE, meanstructure = TRUE))
    fm <- lavaan::fitMeasures(l, c("df", "chisq.scaled", "chisq.scaling.factor"))
    expect_equal(g$df, fm[["df"]], info = m)
    expect_equal(g$scaling_factor, fm[["chisq.scaling.factor"]], tolerance = 1e-5, info = m)
    expect_equal(g$chisq_scaled, fm[["chisq.scaled"]], tolerance = 1e-5, info = m)
  }
})

test_that("a path fixed at 0 in a partial-subset model equals lavaan's recast model, four estimators (R2)", {
  d <- nz_data(1)
  syn <- "m ~ x + cv + w + 0*y\ny ~ m + x + c2"
  for (est in nzp_estimators) {
    e <- nzp_engine(est, d, c("x", "w"), syntax = syn)
    r <- nz_recast(syn, d, c("x", "w"), c("cv", "c2"), est)
    expect_equal(e$df, r$df, info = est)
    expect_equal(e$factor, r$factor, tolerance = 1e-5, info = est)
    expect_equal(e$scaled, r$scaled, tolerance = 1e-5, info = est)
  }
})

test_that("the stationarity certificate stays at rounding on real shapes; tied and fixed paths do not trip it (R3)", {
  # No syntactic shape of the recursive observed-variable class moves it (largest 2.5e-9 over the 7 shapes here and the
  # 12 of the first loop; the mean restrictions of C1 do not move it either: they are refused by their own check), so
  # the certificate is a safety net that only a mock can trip (the hosted guard). This pins that real shapes keep the
  # fit inside the case instead of refusing it spuriously.
  d <- nz_data(1)
  d$u <- 0.5 * d$cv + 0.2 * d$x + sin(seq_len(nrow(d)))
  shapes <- c("m ~ b*x + b*cv + w\ny ~ m + c2", "m ~ x + cv + w\ny ~ 0*m + x + c2", "m ~ x + cv + w\ny ~ 2*m + x + c2",
              "m ~ a*x + cv + w\ny ~ m + b*x + c2\na == b", "m ~ x + cv + w\ny ~ m + x + c2\nm ~~ 0*y",
              "m ~ x + cv + w + u\ny ~ m + x + c2", "m ~ x + cv + w\ny ~ m + x + c2\nm ~ 0*1")
  for (syn in shapes) {
    fit <- fit_sem(syn, d, estimator = "ML", fixed_x = c("x", "w"))
    smp <- medfit:::.sem_sample(fit@data[, fit@internals$ram$obs], fit@internals$ram)
    aug <- medfit:::.sem_nuisance_setup(fit, smp)
    expect_lt(aug$grad_nu, medfit:::.sem_nuisance_grad_tol, label = gsub("\n", "; ", syn))
    expect_null(medfit:::.sem_nuisance_refusal(fit, aug), label = gsub("\n", "; ", syn))
  }
})
