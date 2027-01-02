# The residual_params record (R/residual-params.R): its form, the objects without one, and a few fits. The models are in
# test-residual-params-fits.R (local only).

rsp_toy <- function(...) {
  MediationData(
    a_path = 0.5, b_path = 0.3, c_prime = 0.2, estimates = c(0.5, 0.3, 0.2, 1), vcov = diag(4) * 0.01,
    sigma_m = 1, sigma_y = 1, treatment = "X", mediator = "M", outcome = "Y",
    mediator_predictors = "X", outcome_predictors = c("X", "M"), data = NULL, n_obs = 100L,
    converged = TRUE, source_package = "stats", ...
  )
}

rsp_toy_record <- function() {
  list(standardized = FALSE, table = data.frame(
    lhs = c("M", "Y", "M"), rhs = c("M", "Y", "Y"), position = c(4L, NA, NA), status = c("free", "fixed", "fixed"),
    tied = FALSE, latent = FALSE, value = c(1, 2, 0)
  ))
}

test_that("no record is NULL in every class, and NULL is the default", {
  for (class in list(MediationData, InteractionMediationData, SerialMediationData, ParallelMediationData)) {
    expect_null(formals(class)$residual_params)
    expect_identical(tail(names(class@properties), 1L), "residual_params")
  }
  expect_null(rsp_toy()@residual_params)
  fit <- extract_mediation(lm(mediator1 ~ treatment, mediation_demo),
                           model_y = lm(outcome ~ treatment + mediator1, mediation_demo),
                           treatment = "treatment", mediator = "mediator1")
  expect_null(fit@residual_params)
})

test_that("the validator takes a right record and names what is wrong with another", {
  good <- rsp_toy_record()
  expect_identical(rsp_toy(residual_params = good)@residual_params, good)
  wrong <- function(change) {
    record <- good
    eval(substitute(change))
    expect_error(rsp_toy(residual_params = record), "residual_params")
  }
  wrong(record$standardized <- NA)
  wrong(record$standardized <- NULL)
  wrong(record$table <- as.list(record$table))
  wrong(record$table$tied <- NULL)
  wrong(record$table$tied <- "no")
  wrong(record$table$latent[1L] <- NA)
  wrong(record$table$value <- "1")
  wrong(record$table$status[1L] <- "held")
  wrong(record$table$position[1L] <- 5L)
  wrong(record$table$position[1L] <- 0L)
  wrong(record$table$position <- "M~~M")
  wrong(record$table$position <- as.numeric(record$table$position))
  wrong(record$table$position <- matrix(NA_integer_, nrow(record$table), 2L))
  wrong(record$table <- record$table[1:2, ])
  wrong(record$table$lhs[1L] <- "Y")
})

test_that("an object saved by 0.30.0 has no such property: it prints, validates and reads as NULL", {
  old <- readRDS(test_path("fixtures", "parallel-0.30.0.rds"))$parallel
  expect_false(S7::prop_exists(old, "residual_params"))
  expect_null(medfit:::.residual_params_of(old))
  expect_null(medfit:::.residual_params_at(NULL, 1:3))
  expect_no_error(S7::validate(old))
  expect_output(print(old), "M1")
  expect_s3_class(tidy(old), "data.frame")
})

test_that("a fit_sem() extract says where its residual variances are", {
  set.seed(4)
  d <- data.frame(X = rnorm(120))
  d$M1 <- 0.5 * d$X + rnorm(120)
  d$M2 <- 0.4 * d$X + 0.3 * d$M1 + rnorm(120)
  d$Y <- 0.3 * d$M1 + 0.3 * d$M2 + rnorm(120)
  fit <- fit_sem("M1 ~ X\nM2 ~ X\nY ~ X + M1 + M2\nM1 ~~ r*M2\nY ~~ 1*Y\nM1 ~~ v*M1\nM2 ~~ v*M2", d)
  x <- extract_mediation(fit, treatment = "X", mediator = c("M1", "M2"), structure = "parallel")
  tab <- x@residual_params$table
  expect_false(x@residual_params$standardized)
  expect_identical(tab$lhs, c("M1", "M2", "Y", "M1", "M1", "M2"))
  expect_identical(tab$rhs, c("M1", "M2", "Y", "M2", "Y", "Y"))
  expect_identical(tab$status, c("free", "free", "fixed", "free", "fixed", "fixed"))
  expect_identical(tab$tied, c(TRUE, TRUE, FALSE, FALSE, FALSE, FALSE))
  expect_identical(names(x@estimates)[tab$position], c("v", "v", NA, "r", NA, NA))
  expect_identical(tab$value, unname(c(fit@theta[c("v", "v")], 1, fit@theta["r"], 0, 0)))
})

test_that(".sem_held() says which parameters an equality ties to another one that can move", {
  tied <- function(text, ...) {
    side <- strsplit(text, "==", fixed = TRUE)
    constraints <- data.frame(lhs = vapply(side, `[`, "", 1L), op = "==", rhs = vapply(side, `[`, "", 2L))
    which(medfit:::.sem_held(3L, constraints, c(r = 1L, a = 2L, c = 3L), ...)$tied)
  }
  expect_identical(tied("r == 0.3"), integer())
  expect_identical(tied("r == a"), 1:2)
  expect_identical(tied(c("r == a", "a == c")), 1:3)
  expect_identical(tied(c("r == a", "a == c", "c == 1")), integer())
  expect_identical(tied(c("r + a == c", "r == 1")), 2:3)
  expect_identical(tied("r == a", bounds = data.frame(free = 2L, value = 1)), integer())
  # a term that is 0 whatever the data ties nothing
  expect_identical(tied("r == 1 + 0*a"), integer())
  expect_identical(tied("r == 1 + abs(1 - 1)*a"), integer())
  # nonlinear, or without a derivative
  expect_identical(tied("r*a == 1"), 1:2)
  expect_identical(tied("max(a, c) == 1"), 2:3)
  expect_identical(tied("abs(r) == 1"), integer())
  expect_identical(nrow(medfit:::.sem_held(0L, data.frame(lhs = "1", op = "==", rhs = "1"), c(r = 1L)[0L])), 0L)
})

# probmed reads these words of `residual_cov`: change them only together with probmed
test_that("residual_cov keeps the words that probmed reads", {
  d <- mediation_demo
  d$high <- as.integer(d$mediator2 > mean(d$mediator2))
  first <- lm(mediator1 ~ treatment, d)
  separate <- function(m2, name, y) {
    x <- suppressWarnings(extract_mediation(first, model_y = y, treatment = "treatment",
                                            mediator = c("mediator1", name), mediator_models = list(m2),
                                            structure = "parallel"))
    x@residual_cov$se_label
  }
  expect_identical(suppressMessages(separate(lm(mediator2 ~ treatment, d), "mediator2",
                                             lm(outcome ~ treatment + mediator1 + mediator2, d))), "n - p")
  expect_identical(separate(glm(high ~ treatment, binomial, d), "high",
                            lm(outcome ~ treatment + mediator1 + high, d)), "model-based")
  model <- "mediator1 ~ treatment\nmediator2 ~ treatment\noutcome ~ treatment + mediator1 + mediator2
            mediator1 ~~ mediator2"
  label <- function(fit) {
    extract_mediation(fit, treatment = "treatment", mediator = c("mediator1", "mediator2"),
                      structure = "parallel")@residual_cov$se_label
  }
  expect_true(startsWith(label(fit_sem(model, d)), "se = \"model\""))
  skip_if_not_installed("lavaan")
  expect_true(startsWith(label(lavaan::sem(model, d)), "se = \"standard\""))
  # a latent cause of both mediators
  cause <- sub("mediator1 ~~ mediator2", "U =~ 1*mediator1 + 1*mediator2", model)
  x <- extract_mediation(lavaan::sem(cause, d), treatment = "treatment", mediator = c("mediator1", "mediator2"),
                         outcome = "outcome")
  expect_match(x@residual_cov$pairs$reason, "latent variables add", fixed = TRUE)
})
