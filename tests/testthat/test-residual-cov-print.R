# print() and summary() of parallel mediators: what was assumed about the residual covariances, and how the equations
# were fitted.

# nolint start: infix_spaces_linter. The formulas under test are written with ~~, which lintr reads as two operators.

rcxp <- function(...) suppressMessages(suppressWarnings(rcx(...)))

rcxp_print <- function(x) utils::capture.output(print(x))

rcxp_line <- function(x, start = "  Residual covariance") {
  grep(paste0("^", start), rcxp_print(x), value = TRUE)
}

rcxp_joint <- function(d, k = 2, ...) {
  mediators <- paste0("M", seq_len(k))
  meds <- lapply(mediators, function(m) lm(reformulate(c("X", "C"), m), data = d))
  y <- lm(reformulate(c("X * M1", mediators[-1L], "C"), "Y"), data = d)
  suppressMessages(extract_mediation(meds[[1L]], model_y = y, treatment = "X", mediator = mediators,
                                     mediator_models = meds[-1L], ...))
}

test_that("print() has one line for the residual covariance and one for the fit", {
  d <- rcx_data()
  x <- rcxp(d)
  r <- sprintf("%.2f", x@residual_cov$pairs$correlation)
  expect_identical(rcxp_line(x), sprintf("  Residual covariance: estimated (r = %s), not stated", r))
  expect_identical(rcxp_line(x, "  Fitted"), "  Fitted: each equation separately; n - p")
  expect_identical(rcxp_line(rcxp(d, residual_cov = M1 ~~ M2)),
                   sprintf("  Residual covariance: estimated (r = %s), stated", r))
  expect_identical(rcxp_line(rcxp(d, residual_cov = M1 ~~ 0*M2)), "  Residual covariance: zero, stated")
  user <- rcxp(d, vcov_fun = function(m) stats::vcov(m))
  expect_identical(rcxp_line(user), "  Residual covariance: not computed (set to 0), not stated")
  expect_identical(rcxp_line(user, "  Fitted"),
                   "  Fitted: each equation separately; custom vcov_fun")
  exact <- d
  exact$M1 <- 2 * d$X + d$C
  expect_identical(rcxp_line(rcxp(exact)), "  Residual covariance: estimated (r not defined), not stated")
  # the value used, not the sample correlation
  different <- rcxp(rcx_data(30, seed = 2), list(c("C", "A"), "B"), outcome = c("C", "A", "B"))
  pairs <- different@residual_cov$pairs
  expect_match(rcxp_line(different), sprintf("(r = %.2f)", pairs$correlation), fixed = TRUE)
})

test_that("print() counts the pairs of three or more mediators", {
  d <- rcx_data()
  d$M3 <- d$M3 - 2.5 * (d$M1 - 0.2 * d$X - 0.3 * d$C)
  three <- list("C", "C", "C")
  x <- rcxp(d, three)
  pairs <- x@residual_cov$pairs
  top <- pairs$correlation[which.max(abs(pairs$correlation))]
  expect_lt(top, 0)
  expect_identical(rcxp_line(x), sprintf(
    "  Residual covariance: 3 pairs: estimated (largest r in absolute value = %.2f), not stated", top
  ))
  expect_match(rcxp_line(rcxp(d, three, residual_cov = M1 ~~ M2)), "), 1 of 3 stated$")
  expect_identical(rcxp_line(rcxp(d, three, residual_cov = list(M1 ~~ 0*M2 + 0*M3, M2 ~~ 0*M3))),
                   "  Residual covariance: 3 pairs: zero, stated")
  d$M3 <- as.integer(d$M3 > median(d$M3))
  mixed <- suppressMessages(suppressWarnings(extract_mediation(
    lm(M1 ~ X + C, d), model_y = lm(Y ~ X + M1 + M2 + M3 + C, d), treatment = "X", mediator = c("M1", "M2", "M3"),
    mediator_models = list(lm(M2 ~ X + C, d), glm(M3 ~ X + C, binomial(), d))
  )))
  expect_identical(rcxp_line(mixed), sprintf(paste(
    "  Residual covariance: 3 pairs: 1 estimated (r = %.2f), 2 not computed (set to 0), not stated"
  ), mixed@residual_cov$pairs$correlation[1L]))
  expect_identical(rcxp_line(mixed, "  Fitted"),
                   "  Fitted: each equation separately; model-based")
})

test_that("standard errors that are robust or of another model are never called n - p", {
  d <- rcx_data()
  robust <- suppressWarnings(fit_mediation(Y ~ X + M1 + M2, list(M1 ~ X, M2 ~ X), data = d, treatment = "X",
                                           mediator = c("M1", "M2"), se_type = "sandwich"))
  expect_identical(rcxp_line(robust, "  Fitted"), "  Fitted: each equation separately; HC3")
  d$Yb <- as.integer(d$Y > median(d$Y))
  binary <- suppressMessages(fit_mediation(Yb ~ X + M1 + M2, list(M1 ~ X, M2 ~ X), data = d, treatment = "X",
                                           mediator = c("M1", "M2"), family_y = binomial()))
  expect_identical(rcxp_line(binary, "  Fitted"),
                   "  Fitted: each equation separately; model-based")
})

test_that("objects without a record say so: saved by 0.30.0, lavaan", {
  old <- readRDS(testthat::test_path("fixtures", "parallel-0.30.0.rds"))
  expect_identical(rcxp_line(old$parallel), "  Residual covariance: not recorded")
  expect_identical(rcxp_line(old$joint), "  Residual covariance: not recorded")
  expect_length(rcxp_line(old$parallel, "  Fitted"), 0L)
  shown <- utils::capture.output(print(summary(old$parallel)))
  expect_true("Residual covariance: not recorded" %in% shown)
})

test_that("a lavaan extract says that all equations were fitted together", {
  testthat::skip_if_not_installed("lavaan")
  d <- rcx_data()
  model <- "M1 ~ a1*X\nM2 ~ a2*X\nY ~ b1*M1 + b2*M2 + X\nM1 ~~ M2"
  fit <- lavaan::sem(model, data = d, fixed.x = TRUE)
  x <- extract_mediation(fit, treatment = "X", mediator = c("M1", "M2"), structure = "parallel")
  r <- x@residual_cov$pairs$correlation
  expect_identical(rcxp_line(x), sprintf("  Residual covariance: estimated (r = %.2f), stated", r))
  expect_identical(rcxp_line(x, "  Fitted"), paste0(
    "  Fitted: all equations together (engine \"lavaan\"); se = \"standard\", expected information"
  ))
  expect_length(rcxp_line(x, "  Reason"), 0L)
  shown <- utils::capture.output(print(summary(x)))
  expect_true(any(grepl("are those of the equation residuals in the fitted model", shown, fixed = TRUE)))
  expect_false(any(grepl("used in @vcov", shown, fixed = TRUE)))
  expect_false(any(grepl("reason", shown, fixed = TRUE)))

  set.seed(5)
  u <- rnorm(nrow(d))
  d$M1 <- d$M1 + u
  d$M2 <- d$M2 + u
  fit <- lavaan::sem(paste0("U =~ 1*M1 + 1*M2\n", sub("\nM1 ~~ M2", "", model)), data = d)
  x <- extract_mediation(fit, treatment = "X", mediator = c("M1", "M2"), structure = "parallel")
  expect_identical(rcxp_line(x, "  Reason"), "  Reason: latent variables add to this covariance")
  shown <- utils::capture.output(print(summary(x)))
  expect_true(any(grepl("`sample_correlation` is that of the residuals in the data.", shown, fixed = TRUE)))
  # with several pairs the reason names those it applies to
  d$M3 <- 0.4 * d$X + rnorm(nrow(d))
  three <- lavaan::sem(paste0("U =~ 1*M1 + 1*M2\nM1 ~ X\nM2 ~ X\nM3 ~ X\nY ~ X + M1 + M2 + M3\n"), data = d)
  three <- suppressWarnings(extract_mediation(three, treatment = "X", mediator = c("M1", "M2", "M3"),
                                              structure = "parallel"))
  expect_identical(rcxp_line(three, "  Reason"),
                   "  Reason (M1 and M2): latent variables add to this covariance")
  expect_true("Reason: latent variables add to this covariance" %in% shown)
  expect_true(any(grepl("reason", shown, fixed = TRUE)))
})

test_that("\"fixed at\" is followed by the number that the model fixes", {
  testthat::skip_if_not_installed("lavaan")
  d <- rcx_data()
  line <- function(rows, ...) {
    fit <- lavaan::sem(paste0("M1 ~ X\nM2 ~ X\nM3 ~ X\nY ~ X + M1 + M2 + M3\n", rows), data = d)
    rcxp_line(suppressWarnings(extract_mediation(fit, treatment = "X", mediator = c("M1", "M2"), outcome = "Y", ...)))
  }
  # in model units, also for a standardized extract
  for (standardized in c(FALSE, TRUE)) {
    expect_identical(line("M1 ~~ 0.3*M2", standardized = standardized),
                     "  Residual covariance: fixed at 0.3, stated")
  }
  # without the rounding of a solver
  expect_identical(line("M1 ~~ r*M2\nM1 ~~ s*M3\nr == s\ns == 0.2"), "  Residual covariance: fixed at 0.2, stated")
  expect_identical(line("M1 ~~ r*M2\nr*r == 0.09\nr > 0"), "  Residual covariance: fixed at 0.3, stated")
  # with at most 5 digits, as in the error of `residual_cov`
  expect_identical(line("M1 ~~ r*M2\nr == 0.123456789"), "  Residual covariance: fixed at 0.12346, stated")
})

test_that("summary() of a FIML fit says that rows were retained, and withholds the NIE where every path is 0", {
  set.seed(3)
  n <- 200
  d <- data.frame(X = rnorm(n))
  d$M1 <- 0.5 * d$X + rnorm(n)
  d$M2 <- 0.4 * d$X + rnorm(n)
  d$Y <- 0.3 * d$M1 + 0.2 * d$M2 + 0.1 * d$X + rnorm(n)
  d$M1[1:20] <- NA
  d$Y[30:40] <- NA
  fit <- fit_sem("M1 ~ X\nM2 ~ X\nY ~ X + M1 + M2\nM1 ~~ M2", d, missing = "fiml", fixed_x = FALSE)
  x <- extract_mediation(fit, treatment = "X", mediator = c("M1", "M2"))
  shown <- utils::capture.output(print(summary(x)))
  expect_true("FIML, random X; retained partial rows" %in% shown)
  expect_false(anyNA(summary(x)$effects$std_error))
  # no fit gives paths of exactly 0, so the test of them is replaced
  testthat::local_mocked_bindings(.sem_fiml_origin = function(x) TRUE)
  expect_identical(is.na(summary(x)$effects$std_error), c(TRUE, TRUE, TRUE, FALSE, FALSE))
})

test_that("a joint fit of parallel mediators has the same lines, one of a chain has none", {
  d <- rcx_data()
  x <- rcxp_joint(d)
  r <- x@residual_cov$pairs$correlation
  expect_identical(rcxp_line(x), sprintf("  Residual covariance: estimated (r = %.2f), not stated", r))
  expect_identical(rcxp_line(x, "  Fitted"), "  Fitted: each equation separately; n - p")
  chain <- extract_mediation(lm(M1 ~ X, d), model_y = lm(Y ~ X * M1 + M2, d), treatment = "X",
                             mediator = c("M1", "M2"), mediator_models = list(lm(M2 ~ X + M1, d)))
  expect_identical(chain@structure, "serial")
  expect_length(rcxp_line(chain), 0L)
})

test_that("summary() gives the paths, each effect with its delta-method interval, and one row per pair", {
  d <- rcx_data(30, seed = 2)
  x <- rcxp(d, list(c("C", "A"), "B"), outcome = c("C", "A", "B"))
  s <- summary(x, level = 0.9)
  expect_s3_class(s, "summary_ParallelMediationData")
  expect_identical(rownames(s$effects), c("NIE", "NIE via M1", "NIE via M2", "NDE", "Total"))
  a <- x@a_paths
  b <- x@b_paths
  expect_equal(s$effects$estimate, c(sum(a * b), a * b, x@c_prime, sum(a * b) + x@c_prime))
  # the delta method by hand, over the alias rows of @vcov
  rows <- c("a1", "a2", "b1", "b2", "c_prime")
  gradients <- rbind(c(b, a, 0), c(b[1], 0, a[1], 0, 0), c(0, b[2], 0, a[2], 0), c(0, 0, 0, 0, 1), c(b, a, 1))
  se <- sqrt(diag(gradients %*% x@vcov[rows, rows] %*% t(gradients)))
  expect_equal(s$effects$std_error, se, tolerance = 1e-10)
  z <- stats::qnorm(0.95)
  expect_equal(s$effects$conf_low, s$effects$estimate - z * se, tolerance = 1e-10)
  expect_equal(s$effects$conf_high, s$effects$estimate + z * se, tolerance = 1e-10)
  tidied <- generics::tidy(x, type = "effects")
  expect_equal(s$effects$std_error[c(1L, 4L, 5L)], tidied$std_error[match(c("nie", "nde", "te"), tidied$term)])

  pairs <- x@residual_cov$pairs
  expect_identical(s$pairs$covariance, pairs$covariance)
  expect_identical(s$pairs$correlation, pairs$correlation)
  expect_identical(s$pairs$sample_correlation, pairs$sample_correlation)
  shown <- utils::capture.output(returned <- print(s))
  expect_identical(returned, s)
  expect_identical(shown[1L], "Summary of ParallelMediationData")
  expect_true(any(grepl("90% normal-approximation intervals", shown, fixed = TRUE)))
  expect_true(any(grepl("Fitted: each equation separately; n - p", shown, fixed = TRUE)))
  expect_error(summary(x, level = 2), "level")
})

test_that("summary() warns once for all its effects, and gives NA for a missing row", {
  x <- rcxp(rcx_data())
  # an asymmetric matrix makes several effects doubtful
  skewed <- x
  skewed@vcov["a1", "b1"] <- x@vcov["b1", "a1"] + 0.5 * sqrt(x@vcov["a1", "a1"] * x@vcov["b1", "b1"])
  seen <- testthat::capture_warnings(summary(skewed))
  expect_length(seen, 1L)
  expect_warning(summary(skewed), "NIE|nie", class = "medfit_warning_vcov_inaccurate")
  bare <- x
  rows <- c("a1", "a2", "c_prime")
  S7::props(bare) <- list(estimates = x@estimates[rows], vcov = x@vcov[rows, rows])
  got <- summary(bare)$effects
  expect_identical(is.na(got$std_error), c(TRUE, TRUE, TRUE, FALSE, TRUE))
})

test_that("summary() of a joint fit of parallel mediators has the residual covariance lines of print()", {
  d <- rcx_data()
  x <- rcxp_joint(d)
  shown <- utils::capture.output(print(summary(x)))
  for (line in c(rcxp_line(x), rcxp_line(x, "  Fitted"))) {
    expect_true(trimws(line) %in% shown, info = line)
  }
  chain <- suppressMessages(extract_mediation(
    lm(M1 ~ X + C, d), model_y = lm(Y ~ X * M1 + M2 + C, d), treatment = "X", mediator = c("M1", "M2"),
    mediator_models = list(lm(M2 ~ X + M1 + C, d))
  ))
  expect_false(any(grepl("Residual covariance", utils::capture.output(print(summary(chain))))))
})

test_that("summary() names the treatment and the outcome when the roles have names", {
  d <- rcx_data()
  for (x in list(rcxp(d), rcxp_joint(d))) {
    x@treatment <- c(t = "X")
    x@outcome <- c(y = "Y")
    shown <- utils::capture.output(print(summary(x)))
    expect_true("Parallel mediators: X -> {M1, M2} -> Y" %in% shown)
  }
})

test_that("the table of summary() shows a small covariance with its digits, and not as 0", {
  testthat::skip_if_not_installed("lavaan")
  fit <- lavaan::sem("M1 ~ X\nM2 ~ X\nY ~ X + M1 + M2\nM1 ~~ 0.000001*M2", data = rcx_data())
  x <- extract_mediation(fit, treatment = "X", mediator = c("M1", "M2"), outcome = "Y")
  shown <- utils::capture.output(print(summary(x)))
  row <- strsplit(trimws(shown[grep("^ *m1 +m2 ", shown) + 1L]), " +")[[1L]]
  expect_identical(row[1:4], c("M1", "M2", "fixed", "TRUE"))
  pairs <- x@residual_cov$pairs
  expect_equal(as.numeric(row[5:6]), signif(c(pairs$covariance, pairs$correlation), 4))
})

# nolint end
