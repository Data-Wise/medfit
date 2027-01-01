# The residual covariance of parallel mediators in extract_mediation(): the record on the object, what each statement
# does to `@vcov`, and what stops.

# nolint start: infix_spaces_linter. The formulas under test are written with ~~, which lintr reads as two operators.

rcx_old <- function() readRDS(testthat::test_path("fixtures", "parallel-0.30.0.rds"))

test_that("only `residual_params` comes after `residual_cov`, which is NULL unless a record is given", {
  for (class in list(ParallelMediationData, JointMediationData)) {
    expect_identical(utils::tail(setdiff(names(class@properties), "residual_params"), 1L), "residual_cov")
  }
  x <- ParallelMediationData(a_paths = c(1, 1), b_paths = c(1, 1), c_prime = 0, estimates = c(a1 = 1),
                             vcov = matrix(1), treatment = "X", mediators = c("M1", "M2"), outcome = "Y",
                             mediator_predictors = list("X", "X"), outcome_predictors = "X", n_obs = 10L,
                             converged = TRUE, source_package = "medfit")
  expect_null(x@residual_cov)
  expect_null(.residual_cov_of(x))
  expect_error(x@residual_cov <- list(fitted = "separate"), "residual_cov")
  pairs <- data.frame(m1 = "M1", m2 = "M2", stated = FALSE, status = "maybe", covariance = 0, correlation = 0,
                      sample_correlation = 0, reason = NA_character_)
  record <- list(fitted = "separate", engine = "glm", se_label = "n - p", same_design = TRUE, pairs = pairs)
  expect_error(x@residual_cov <- record, "residual_cov")
  record$pairs$status <- "zero"
  expect_no_error(x@residual_cov <- record)
  record$fitted <- "other"
  expect_error(x@residual_cov <- record, "residual_cov")
})

test_that("objects saved by 0.30.0 have no record, and still print, tidy and bootstrap", {
  old <- rcx_old()
  for (x in old[c("parallel", "joint")]) {
    expect_false(S7::prop_exists(x, "residual_cov"))
    expect_null(.residual_cov_of(x))
    expect_no_error(utils::capture.output(print(x)))
    expect_false(anyNA(generics::tidy(x, type = "effects")$std_error))
    expect_no_error(bootstrap_mediation(function(theta) theta[["a1"]] * theta[["b1"]], method = "parametric",
                                        mediation_data = x, n_boot = 20, seed = 1))
    # a changed property is validated as before
    expect_no_error(x@vcov <- 2 * x@vcov)
  }
})

test_that("with equal covariates the total effect and its variance are those of the regression without mediators", {
  d <- rcx_data()
  x <- rcx(d)
  expect_identical(x@residual_cov$pairs$status, "estimated")
  total <- generics::tidy(x, type = "effects")
  total <- total[total$term == "te", ]
  reduced <- lm(Y ~ X + C, d)
  expect_equal(total$estimate, coef(reduced)[["X"]], tolerance = 1e-10)
  meds <- list(lm(M1 ~ X + C, d), lm(M2 ~ X + C, d))
  y <- lm(Y ~ X + M1 + M2 + C, d)
  e <- sapply(meds, residuals) %*% coef(y)[c("M1", "M2")]
  v_xx <- solve(crossprod(model.matrix(meds[[1L]])))["X", "X"]
  variance <- (sum(residuals(y)^2) / y$df.residual + sum(e^2) / meds[[1L]]$df.residual) * v_xx
  expect_equal(total$std_error^2, variance, tolerance = 1e-10)
  joint <- vcov(lm(cbind(M1, M2) ~ X + C, d))
  rows <- c(paste0("m1_", names(coef(meds[[1L]]))), paste0("m2_", names(coef(meds[[2L]]))))
  expect_equal(unname(x@vcov[rows, rows]), unname(joint), tolerance = 1e-10)
})

test_that("with different covariates the block follows the two designs, in the source rows and in the aliases", {
  d <- rcx_data(14, seed = 2)
  x <- rcx(d, list("A", "B"), outcome = character(0))
  meds <- list(lm(M1 ~ X + A, d), lm(M2 ~ X + B, d))
  design <- lapply(meds, model.matrix)
  projection <- lapply(design, function(m) diag(nrow(m)) - m %*% solve(crossprod(m), t(m)))
  s <- sum(residuals(meds[[1L]]) * residuals(meds[[2L]])) / sum(diag(projection[[1L]] %*% projection[[2L]]))
  block <- s * solve(crossprod(design[[1L]]), t(design[[1L]])) %*% design[[2L]] %*% solve(crossprod(design[[2L]]))
  rows <- paste0("m1_", colnames(design[[1L]]))
  cols <- paste0("m2_", colnames(design[[2L]]))
  expect_equal(unname(x@vcov[rows, cols]), unname(block), tolerance = 1e-10)
  expect_equal(unname(x@vcov[cols, rows]), unname(t(block)), tolerance = 1e-10)
  # the aliases are full copies of their source rows
  expect_equal(x@vcov["a1", "a2"], block["X", "X"], tolerance = 1e-10)
  expect_equal(unname(x@vcov["a1", cols]), unname(block["X", ]), tolerance = 1e-10)
  expect_equal(unname(x@vcov[rows, "a2"]), unname(block[, "X"]), tolerance = 1e-10)
  # the used correlation is not the sample one here
  pair <- x@residual_cov$pairs
  expect_equal(pair$covariance, s, tolerance = 1e-10)
  expect_equal(pair$correlation, s / sigma(meds[[1L]]) / sigma(meds[[2L]]), tolerance = 1e-10)
  expect_equal(pair$sample_correlation, sum(residuals(meds[[1L]]) * residuals(meds[[2L]])) /
                 sqrt(sum(residuals(meds[[1L]])^2) * sum(residuals(meds[[2L]])^2)), tolerance = 1e-10)
  expect_gt(abs(pair$correlation - pair$sample_correlation), 0.01)
  expect_false(x@residual_cov$same_design)
})

test_that("all estimated and all zero agree with fit_sem() after the change of divisor", {
  d <- rcx_data()
  text <- "M1 ~ X + C\nM2 ~ X + C\nY ~ X + M1 + M2 + C"
  rows <- c(a1 = "M1~X", a2 = "M2~X", b1 = "Y~M1", b2 = "Y~M2", c_prime = "Y~X")
  # sem divides by n, each regression by its own residual degrees of freedom
  scale <- c(a1 = 77, a2 = 77, b1 = 75, b2 = 75, c_prime = 75) / 80
  for (case in list(list("auto", "\nM1 ~~ M2"), list(M1 ~~ 0*M2, "\nM1 ~~ 0*M2"), list(M1 ~~ 0*M2, ""))) {
    x <- rcx(d, residual_cov = case[[1L]])
    sem <- fit_sem(paste0(text, case[[2L]]), d, information = "observed")
    want <- unname(vcov(sem)[rows, rows])
    expect_equal(unname(x@vcov[names(rows), names(rows)] * sqrt(tcrossprod(scale))), want, tolerance = 1e-5)
  }
})

test_that("a stated zero gives the matrix of the single models, with the same estimates", {
  d <- rcx_data()
  meds <- list(lm(M1 ~ X + A, d), lm(M2 ~ X + B, d))
  y <- lm(Y ~ X + M1 + M2, d)
  single <- list(vcov(meds[[1L]]), vcov(meds[[2L]]), vcov(y))
  names <- unlist(Map(function(v, pre) paste0(pre, rownames(v)), single, c("m1_", "m2_", "y_")))
  src <- matrix(0, length(names), length(names), dimnames = list(names, names))
  at <- 0L
  for (v in single) {
    src[at + seq_len(nrow(v)), at + seq_len(nrow(v))] <- v
    at <- at + nrow(v)
  }
  alias <- c(a1 = "m1_X", b1 = "y_M1", a2 = "m2_X", b2 = "y_M2", c_prime = "y_X")
  full <- src[c(names, alias), c(names, alias)]
  dimnames(full) <- list(c(names, names(alias)), c(names, names(alias)))

  x <- rcx(d, list("A", "B"), outcome = character(0), residual_cov = M1 ~~ 0*M2)
  expect_equal(x@vcov, full, tolerance = 1e-14)
  expect_identical(x@estimates, rcx(d, list("A", "B"), outcome = character(0))@estimates)
  expect_identical(x@residual_cov$pairs$status, "zero")
  expect_identical(c(x@residual_cov$pairs$covariance, x@residual_cov$pairs$correlation), c(0, 0))
  expect_gt(abs(x@residual_cov$pairs$sample_correlation), 0.2)
})

test_that("glm() and lm() give the same matrix, and it stays a covariance matrix with 2 to 5 mediators", {
  d <- rcx_data(20, seed = 5)
  sets <- list("A", "B", c("A", "B"), "C", character(0))
  for (k in 2:5) {
    x <- rcx(d, sets[seq_len(k)], outcome = character(0))
    g <- rcx(d, sets[seq_len(k)], fit = rcx_glm, outcome = character(0))
    expect_true(x@vcov["a1", "a2"] != 0)
    expect_equal(g@vcov, x@vcov, tolerance = 1e-10)
    expect_identical(x@residual_cov$se_label, "n - p")
    expect_identical(nrow(x@residual_cov$pairs), as.integer(choose(k, 2L)))
    src <- grep("^m[0-9]+_", rownames(x@vcov))
    expect_gt(min(eigen(cov2cor(x@vcov), symmetric = TRUE, only.values = TRUE)$values), -1e-12)
    expect_gt(min(eigen(cov2cor(x@vcov[src, src]), symmetric = TRUE, only.values = TRUE)$values), -1e-12)
  }
})

test_that("the second extraction of a user's covariance function has no blocks between equations", {
  set.seed(11)
  n <- 150
  X <- rep(0:1, n / 2)
  c0 <- sample(-2:2, n, TRUE)
  e <- rnorm(n)
  d <- data.frame(X, M1 = 0.4 * X + e, M2 = 0.4 * X + e + 1e-6 * rnorm(n), day = 1e5 + c0)
  d$day2 <- d$day^2
  d$Y <- 0.2 * X + d$M1 - d$M2 + 0.1 * c0 + rnorm(n)
  # glm(): lm() drops day2, and then there is no second extraction
  expect_warning(
    x <- extract_mediation(glm(M1 ~ X, data = d), model_y = glm(Y ~ X + M1 + M2 + day + day2, data = d),
                           treatment = "X", mediator = c("M1", "M2"), mediator_models = list(glm(M2 ~ X, data = d)),
                           vcov_fun = function(m) stats::vcov(m)),
    class = "medfit_warning_residual_cov_not_computed"
  )
  own <- attr(x@vcov, "medfit_own_vcov")
  expect_false(is.null(own))
  expect_identical(own["m1_X", "m2_X"], 0)
  expect_identical(own["a1", "a2"], 0)
  expect_identical(x@residual_cov$pairs$status, "not_computed")
  expect_no_warning(generics::tidy(x, type = "effects"), class = "medfit_warning_vcov_inaccurate")
  # a stated zero must not stop the second extraction either, which states nothing
  expect_no_error(extract_mediation(glm(M1 ~ X, data = d), model_y = glm(Y ~ X + M1 + M2 + day + day2, data = d),
                                    treatment = "X", mediator = c("M1", "M2"),
                                    mediator_models = list(glm(M2 ~ X, data = d)), residual_cov = M1 ~~ 0*M2,
                                    vcov_fun = function(m) stats::vcov(m)))
})

test_that("what cannot be computed is 0, or stops when it was stated as estimated", {
  d <- rcx_data()
  expect_warning(x <- rcx(d, vcov_fun = function(m) stats::vcov(m)),
                 class = "medfit_warning_residual_cov_not_computed")
  expect_identical(x@residual_cov$pairs$status, "not_computed")
  expect_identical(x@residual_cov$se_label, "custom vcov_fun")
  expect_identical(x@vcov["a1", "a2"], 0)
  expect_error(rcx(d, vcov_fun = function(m) stats::vcov(m), residual_cov = M1 ~~ M2), "covariance function",
               class = "medfit_error_residual_cov_not_computed")
  expect_no_error(rcx(d, vcov_fun = function(m) stats::vcov(m), residual_cov = M1 ~~ 0*M2))
  expect_error(rcx(d, residual_cov = M1 ~~ 0.3*M2), class = "medfit_error_residual_cov_needs_joint_fit")
  expect_error(rcx(d, list("C", "C", "C"), residual_cov = M1 ~~ 0*M2),
               class = "medfit_error_residual_cov_needs_joint_fit")
  expect_error(rcx(d, residual_cov = rho ~~ M2), class = "medfit_error_residual_cov_invalid")
})

test_that("a model with a product records its parallel mediators, and estimates every pair", {
  d <- rcx_data()
  fy <- Y ~ X * M1 + M2 + C
  meds <- list(lm(M1 ~ X + C, d), lm(M2 ~ X + C, d))
  run <- function(..., m2 = meds[[2L]]) {
    extract_mediation(meds[[1L]], model_y = lm(fy, d), treatment = "X", mediator = c("M1", "M2"),
                      mediator_models = list(m2), ...)
  }
  x <- run()
  record <- x@residual_cov
  expect_identical(record[1:4], list(fitted = "separate", engine = "glm", se_label = "n - p", same_design = TRUE))
  expect_equal(record$pairs$covariance, sum(residuals(meds[[1L]]) * residuals(meds[[2L]])) / 77, tolerance = 1e-10)
  expect_equal(x@vcov["m1_X", "m2_X"], vcov(lm(cbind(M1, M2) ~ X + C, d))["M1:X", "M2:X"], tolerance = 1e-10)
  expect_equal(record$pairs$correlation, cor(residuals(meds[[1L]]), residuals(meds[[2L]])), tolerance = 1e-10)
  expect_identical(record$pairs$sample_correlation, record$pairs$correlation)
  expect_identical(run(residual_cov = M1 ~~ M2)@residual_cov$pairs$stated, TRUE)
  joint <- "medfit_error_residual_cov_needs_joint_fit"
  expect_error(run(residual_cov = M1 ~~ 0*M2), "not supported there", class = joint)
  expect_error(run(residual_cov = M1 ~~ 0.2*M2), class = joint)
  # a chain has no record, and takes no statement
  chain <- lm(M2 ~ X + C + M1, d)
  expect_null(run(m2 = chain)@residual_cov)
  expect_error(run(m2 = chain, residual_cov = M1 ~~ M2), "reads the mediators as a chain",
               class = "medfit_error_residual_cov_invalid")
})

test_that("one mediator, a chain and the other methods take \"auto\" only, and no misspelling", {
  d <- rcx_data()
  invalid <- "medfit_error_residual_cov_invalid"
  one <- function(...) {
    extract_mediation(lm(M1 ~ X, d), model_y = lm(Y ~ X + M1, d), treatment = "X", mediator = "M1", ...)
  }
  expect_s7_class(one(residual_cov = "auto"), MediationData)
  expect_error(one(residual_cov = M1 ~~ M2), "`mediator` names one mediator (to state a pair, name all parallel ",
               fixed = TRUE, class = invalid)
  # also true where the outcome model has the other mediator, in both entry points
  expect_error(extract_mediation(lm(M1 ~ X, d), model_y = lm(Y ~ X + M1 + M2, d), treatment = "X", mediator = "M1",
                                 residual_cov = M1 ~~ M2), "`mediator` names one mediator", class = invalid)
  expect_error(fit_mediation(Y ~ X + M1 + M2, M1 ~ X, d, "X", "M1", residual_cov = M1 ~~ M2),
               paste("`mediator` names one mediator (to state a pair, name all parallel mediators and give",
                     "`formula_m` a list of their models)"),
               fixed = TRUE, class = invalid)
  chain <- function(...) {
    extract_mediation(lm(M1 ~ X, d), model_y = lm(Y ~ X + M1 + M2, d), treatment = "X", mediator = c("M1", "M2"),
                      mediator_models = list(lm(M2 ~ X + M1, d)), ...)
  }
  expect_s7_class(chain(residual_cov = "auto"), SerialMediationData)
  expect_error(chain(residual_cov = M1 ~~ 0*M2), "reads the mediators as a chain", class = invalid)
  expect_error(chain(residual_cov = M1 ~~ 0*M2, structure = "serial"), "reads the mediators as a chain",
               class = invalid)
  # models that form no chain, with structure = "serial"
  expect_error(extract_mediation(lm(M1 ~ X, d), model_y = lm(Y ~ X + M1 + M2, d), treatment = "X",
                                 mediator = c("M1", "M2"), mediator_models = list(lm(M2 ~ X, d)),
                                 structure = "serial", residual_cov = M1 ~~ M2),
               "structure = \"serial\", given or found", class = invalid)
  expect_error(rcx(d, residaul_cov = M1 ~~ M2), "Did you mean `residual_cov`")
  native <- fit_sem("M1 ~ X\nY ~ X + M1", d)
  expect_no_error(extract_mediation(native, "X", "M1", residual_cov = "auto"))
  expect_error(extract_mediation(native, "X", "M1", residual_cov = M1 ~~ M2), "model syntax", class = invalid)
})

test_that("sem engine fits by FIML and with two levels take \"auto\" only", {
  invalid <- "medfit_error_residual_cov_invalid"
  d <- rcx_data()
  d$M1[c(3, 9)] <- NA
  d$Y[c(5, 9)] <- NA
  two <- tl_sim(J = 60L, n = 5L, seed = 11L)
  fits <- list(
    fiml = list(fit_sem("M1 ~ X\nY ~ M1 + X", d, missing = "fiml", fixed_x = FALSE), "M1"),
    twolevel = list(fit_sem("level: 1\n  M ~ X\n  Y ~ M + X\nlevel: 2\n  M ~ X\n  Y ~ M + X\n", two,
                            cluster = "id"), "M")
  )
  for (case in fits) {
    plain <- extract_mediation(case[[1L]], "X", case[[2L]])
    expect_identical(extract_mediation(case[[1L]], "X", case[[2L]], residual_cov = "auto"), plain)
    expect_error(extract_mediation(case[[1L]], "X", case[[2L]], residual_cov = M1 ~~ M2), "model syntax",
                 class = invalid)
  }
})

test_that("a lavaan fit takes \"auto\" only", {
  skip_if_not_installed("lavaan")
  d <- rcx_data()
  fit <- lavaan::sem("M1 ~ X\nY ~ X + M1", d)
  expect_no_error(extract_mediation(fit, treatment = "X", mediator = "M1", residual_cov = "auto"))
  expect_error(extract_mediation(fit, treatment = "X", mediator = "M1", residual_cov = M1 ~~ M2), "model syntax",
               class = "medfit_error_residual_cov_invalid")
})

test_that("an lmer fit takes \"auto\" only", {
  skip_if_not_installed("lme4")
  d <- rcx_data()
  d$g <- rep(1:20, each = 4)
  d$X <- rep(rep(0:1, 10), each = 4)
  d$M_bar <- ave(d$M1, d$g)
  d$M_w <- d$M1 - d$M_bar
  mixed <- function(f) suppressMessages(lme4::lmer(f, d))
  run <- function(...) {
    suppressMessages(extract_mediation(mixed(M1 ~ X + (1 | g)), model_y = mixed(Y ~ X + M_w + M_bar + (1 | g)),
                                       treatment = "X", mediator = "M1", cluster = "g", ...))
  }
  expect_no_error(suppressWarnings(run(residual_cov = "auto")))
  expect_error(run(residual_cov = M1 ~~ M2), "lmer", class = "medfit_error_residual_cov_invalid")
})

test_that("a joint fit takes glm() fits without their response, and says when the decomposition is missing", {
  d <- rcx_data()
  joint <- function(m1 = glm(M1 ~ X + C, data = d), y = glm(Y ~ X * M1 + M2 + C, data = d)) {
    suppressMessages(extract_mediation(m1, model_y = y, treatment = "X", mediator = c("M1", "M2"),
                                       mediator_models = list(glm(M2 ~ X + C, data = d))))
  }
  bare <- joint(glm(M1 ~ X + C, data = d, y = FALSE), glm(Y ~ X * M1 + M2 + C, data = d, y = FALSE))
  expect_identical(bare@vcov, joint()@vcov)
  expect_identical(bare@estimates, joint()@estimates)
  expect_identical(bare@residual_cov, joint()@residual_cov)
  expect_error(joint(m1 = lm(M1 ~ X + C, d, qr = FALSE)), "without its QR decomposition")
  expect_error(joint(y = lm(Y ~ X * M1 + M2 + C, d, qr = FALSE)), "without its QR decomposition")
})

test_that("the record lists each pair of mediators once, in their order", {
  d <- rcx_data()
  three <- rcx(d, list("C", "C", "C"), residual_cov = list(M1 ~~ M2, M1 ~~ M3, M2 ~~ M3))
  joint <- suppressMessages(extract_mediation(
    lm(M1 ~ X + C, d), model_y = lm(Y ~ X * M1 + M2 + M3 + C, d), treatment = "X", mediator = c("M1", "M2", "M3"),
    mediator_models = list(lm(M2 ~ X + C, d), lm(M3 ~ X + C, d))
  ))
  for (x in list(three, joint)) {
    record <- x@residual_cov
    swapped <- record$pairs
    swapped[c("m1", "m2")] <- swapped[c("m2", "m1")]
    for (pairs in list(record$pairs[3:1, ], record$pairs[1:2, ], record$pairs[c(1, 1, 3), ], swapped)) {
      wrong <- record
      wrong$pairs <- pairs
      expect_error(x@residual_cov <- wrong, "one row for each pair")
    }
    expect_no_error(x@residual_cov <- record)
  }
})

test_that("a stated estimate that is 0 for want of residual variance says so, and an outcome model without data", {
  set.seed(4)
  d <- data.frame(X = rnorm(40))
  d$C <- rnorm(40)
  d$M1 <- 2 * d$X + d$C
  d$M2 <- d$X + rnorm(40)
  d$Y <- d$X + d$M2 + rnorm(40)
  m1 <- lm(M1 ~ X + C, d)
  m2 <- lm(M2 ~ X, d)
  extract <- function(m1, y, ...) {
    extract_mediation(m1, model_y = y, treatment = "X", mediator = c("M1", "M2"), mediator_models = list(m2), ...)
  }
  y <- lm(Y ~ X + M1 + M2, d)
  expect_message(suppressWarnings(x <- extract(m1, y, residual_cov = M1 ~~ M2)), "is stated as estimated and is 0",
                 class = "medfit_message_residual_cov_estimated")
  expect_identical(x@residual_cov$pairs$status, "estimated")
  expect_warning(extract(lm(M1 ~ X, d), lm(Y ~ X + M1 + M2, d, model = FALSE)), "stored without its data",
                 class = "medfit_warning_residual_cov_not_computed")
})

# nolint end
