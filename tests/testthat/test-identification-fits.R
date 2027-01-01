skip_unless_local()

# The identification test on lavaan fits (R/identification.R): textbook models with the answer of theory, what
# extract_mediation() does with them, the offered lines refitted, and the models that must not stop.

id_data <- function(n = 600) {
  withr::local_seed(42)
  rn <- function(sd = 1) stats::rnorm(n, 0, sd)
  X <- rn() + 1
  W <- 0.4 * X + rn() + 0.5
  W2 <- rn()
  U <- rn()
  M <- 0.5 * X + 0.6 * W + 0.4 * W2 + 0.5 * U + rn() + 2
  M2 <- 0.3 * X + 0.5 * M + 0.3 * U + rn()
  Y <- 0.3 * X + 0.5 * M + 0.4 * M2 + 0.5 * U + rn() + 1
  d <- data.frame(X, W, W2, M, M2, Y, Z = 0.3 * Y + 0.2 * W + rn(), XM = X * M, x1 = X + rn(0.4), x2 = X + rn(0.4))
  for (i in 1:3) {
    d[[paste0("m", i)]] <- c(1, 0.8, 1.2)[i] * M + rn(0.5)
    d[[paste0("y", i)]] <- c(1, 0.8, 1.2)[i] * Y + rn(0.5)
  }
  d
}
id_d <- id_data()

id_sem <- function(model, data = id_d, ...) suppressWarnings(lavaan::sem(model, data, ...))
id_extract <- function(fit, ..., treatment = "X", mediator = "M", outcome = "Y") {
  suppressWarnings(suppressMessages(
    extract_mediation(fit, treatment = treatment, mediator = mediator, outcome = outcome, ...)
  ))
}
id_error <- function(fit, ...) testthat::expect_error(id_extract(fit, ...), class = "medfit_error_not_identified")

# One model with two starting values of Y ~ M: two effects that fit equally well, and both stop. Returns the errors.
id_two_starts <- function(model, ..., starts = c(-1, 1)) {
  fits <- lapply(starts, function(start) id_sem(sprintf(model, start), ...))
  b <- vapply(fits, function(f) with(lavaan::parTable(f), est[lhs == "Y" & op == "~" & rhs == "M"]), 0)
  testthat::expect_gt(abs(diff(b)), 0.1)
  like <- vapply(fits, function(f) as.numeric(lavaan::logLik(f)), 0)
  testthat::expect_equal(like[1L], like[2L], tolerance = 1e-6)
  lapply(fits, id_error)
}

id_path <- "M ~ a*X\nY ~ cp*X + b*M\n"
id_latent <- "F =~ m1 + m2 + m3\nF ~ a*X\nY ~ cp*X + b*F\n"

# model, the labels that theory says are not identified (the other labels are), arguments of sem()
id_models <- list(
  list(id_path, ""),
  list(paste0(id_path, "M ~~ Y"), "b cp"),
  list(paste0(id_path, "M ~~ Y"), "b cp", fixed.x = FALSE),
  list(paste0(id_path, "M ~~ Y"), "b cp", meanstructure = TRUE),
  list(paste0(id_path, "M ~~ Y"), "b cp", missing = "ml"),
  list(paste0(id_path, "M ~~ Y\nM ~ W"), ""),
  list(paste0(id_path, "M ~~ Y\nM ~ W"), "", fixed.x = FALSE),
  list(paste0(id_path, "M ~~ Y\nM ~ W"), "", estimator = "MLR"),
  list(paste0(id_path, "M ~~ Y\nM ~ 1e-10*W"), ""),
  list(paste0(id_path, "M ~~ Y\nM ~ 0*W"), "b cp"),
  list(paste0(id_path, "M ~~ Y\nM ~ w*W\nw == 0"), "b cp"),
  list(paste0(id_path, "M ~~ Y\nM ~ W\nY ~ W"), "b cp"),
  list(paste0(id_path, "M ~~ 0.2*Y"), ""),
  list(paste0(id_path, "M ~~ lower(0.1)*Y + upper(0.1)*Y"), ""),
  list(paste0(id_path, "X ~~ Y"), "cp"),
  list("M ~ a*X\nY ~ b*M\nX ~~ Y", ""),
  list("M ~ a*X\nY ~ b*M\nM ~~ Y", ""),
  # equality constraints
  list("M ~ a*X\nY ~ a*X + b*M\nM ~~ Y", ""),
  list("M ~ a*X\nY ~ a*X + b*M\nM ~~ Y", "", ceq.simple = TRUE),
  list(paste0(id_path, "M ~~ Y\nb == a"), ""),
  list(paste0(id_path, "M ~~ Y\nb == b"), "b cp"),
  list(paste0(id_path, "M ~~ r*Y\nr == 0.2*a"), ""),
  list(paste0(id_path, "M ~~ r*Y\n(r + b)/3 == (b + r)/3"), "b cp r"),
  list(paste0(id_path, "M ~~ r*Y\ncp == a*b"), ""),
  list(paste0(id_path, "M ~~ r*Y\nie := a*b\nr == 0.2*ie"), ""),
  list(paste0(id_path, "M ~~ v*M\nM ~~ r*Y\nr == 0.1 - b*v"), "b cp r"),
  # means
  list(paste0(id_path, "M ~~ Y\nM ~ 1\nY ~ 0*1"), ""),
  list(paste0(id_path, "M ~~ Y\nM ~ 0*1\nY ~ 0*1"), "b cp"),
  # several mediators
  list("M ~ a*X\nM2 ~ X + d*M\nY ~ cp*X + M + b*M2", ""),
  list("M ~ a*X\nM2 ~ X + d*M\nY ~ cp*X + M + b*M2\nM ~~ M2", "d"),
  list("M ~ a*X + W\nM2 ~ X + d*M\nY ~ cp*X + M + b*M2\nM ~~ M2", ""),
  list("M ~ a*X\nM2 ~ X + d*M\nY ~ cp*X + M + b*M2\nM2 ~~ Y", "b cp"),
  list("M ~ a*X\nM2 ~ X + d*M\nY ~ cp*X + b*M2\nM ~~ Y", ""),
  list("M ~ a*X\nM2 ~ d*X\nY ~ cp*X + b*M + M2\nM ~~ M2", ""),
  list("M ~ a*X\nM2 ~ d*X\nY ~ cp*X + b*M + M2\nM ~~ M2\nM ~~ Y", "b cp"),
  # latent variables
  list(id_latent, ""),
  list(id_latent, "", std.lv = TRUE),
  list(id_latent, "", effect.coding = TRUE),
  list(sub("=~ m1", "=~ NA*m1", id_latent), "a b"),
  list(paste0(id_latent, "F ~~ Y"), "b cp"),
  list(paste0(id_latent, "F ~~ Y"), "b cp", effect.coding = TRUE),
  list(paste0(id_latent, "F ~~ Y\nF ~ W"), ""),
  list(paste0(id_latent, "m1 ~~ m2"), ""),
  list(sub(" + m3", "", id_latent, fixed = TRUE), ""),
  list("F =~ m1\nF ~ a*X\nY ~ cp*X + b*F", ""),
  list("F =~ m1\nF ~ a*X\nY ~ cp*X + b*F\nm1 ~~ m1", "b cp"),
  list("F =~ m1\nF ~ a*X\nY ~ cp*X + b*F\nm1 ~~ 0.3*m1", ""),
  list("G =~ x1\nx1 ~~ x1\nM ~ a*G\nY ~ cp*G + b*M", "a b cp"),
  list("G =~ x1 + x2\nM ~ a*G\nY ~ cp*G + b*M", ""),
  list("U =~ M + Y\nM ~ a*X\nY ~ cp*X + b*M", "b cp"),
  list("U =~ 1*M + 1*Y\nU ~~ 1*U\nM ~ a*X\nY ~ cp*X + b*M", ""),
  # loops: order and rank
  list("M ~ a*X + g*Y\nY ~ cp*X + b*M", "a b cp g"),
  list("M ~ a*X + W + g*Y\nY ~ cp*X + b*M", ""),
  list("M ~ a*X + W + g*Y\nY ~ cp*X + b*M\nM ~~ Y", "a g"),
  list("M ~ a*X + W + g*Y\nY ~ cp*X + b*M + W2\nM ~~ Y", ""),
  # a part that the effects do not use
  list(paste0(id_path, "Z ~ X + z*W\nW ~ X\nZ ~~ W"), "z"),
  list("M ~ a*X\nY ~ cp*X + b*M + t*XM", ""),
  # M has no arrow from XM, so the regression of Y on X and XM gives t and cp + a*b
  list("M ~ a*X\nY ~ cp*X + b*M + t*XM\nM ~~ Y", "b cp")
)

test_that("textbook models have the answer of theory, label by label", {
  skip_if_not_installed("lavaan")
  for (m in id_models) {
    model <- .id_read_lavaan(do.call(id_sem, c(list(m[[1L]], do.fit = FALSE), m[-(1:2)])))
    test <- .id_test(model)
    expect_null(test$reason, info = m[[1L]])
    named <- nzchar(model$tab$label) & model$tab$free > 0L
    expect_setequal(unique(model$tab$label[named & !test$ok[pmax(model$tab$free, 1L)]]), strsplit(m[[2L]], " ")[[1L]])
  }
})

test_that("two starts of one model gave two effects; both stop now", {
  skip_if_not_installed("lavaan")
  for (se in c("standard", "bootstrap")) {
    fits <- lapply(c(-1, 1), function(start) {
      id_sem(sprintf("M ~ X + w*W\nY ~ X + start(%s)*M\nM ~~ Y\nw == 0", start), se = se, bootstrap = 20)
    })
    b <- vapply(fits, function(f) lavaan::coef(f)[["Y~M"]], 0)
    expect_gt(abs(diff(b)), 0.1)
    expect_equal(as.numeric(lavaan::logLik(fits[[1L]])), as.numeric(lavaan::logLik(fits[[2L]])), tolerance = 1e-6)
    for (fit in fits) {
      expect_true(is.matrix(lavaan::vcov(fit)))
      expect_true(all(is.finite(lavaan::vcov(fit)))) # nothing in the covariance matrix shows it
      e <- id_error(fit)
      expect_identical(e$paths, c("`Y ~ X`", "`Y ~ M`"))
      expect_identical(e$others, c("`M ~~ Y`", "`Y ~~ Y`"))
      expect_identical(e$advice$line, "M ~~ 0*Y")
      expect_match(conditionMessage(e), paste("does not identify `Y ~ X`, `Y ~ M`: other values fit the data equally",
                                              "well"), fixed = TRUE)
      expect_match(conditionMessage(e), "`M ~~ Y` (for example with `M ~~ 0*Y`)", fixed = TRUE)
    }
  }
  # the same model with the instrument does not stop
  expect_s3_class(id_extract(id_sem("M ~ X + W\nY ~ X + M\nM ~~ Y")), "medfit::MediationData")
})

test_that("a fixed slope of a conditional.x fit is a number of the model, not data", {
  skip_if_not_installed("lavaan")
  for (rows in c("", "\na == 1")) { # with the == row lavaan gives a covariance matrix
    for (e in id_two_starts(paste0("M ~ a*X + 0*W\nY ~ X + start(%s)*M\nM ~~ Y", rows), conditional.x = TRUE)) {
      expect_identical(e$paths, c("`Y ~ X`", "`Y ~ M`"))
      # the constraint that holds `a` does not take the advice away
      expect_identical(e$advice$line, "M ~~ 0*Y")
    }
  }
  for (model in c("M ~ X + 1*W\nY ~ X + M\nM ~~ Y", "M ~ X + W\nY ~ X + M\nM ~~ Y", "M ~ X\nY ~ X + M")) {
    expect_s3_class(id_extract(id_sem(model, conditional.x = TRUE)), "medfit::MediationData")
  }
})

test_that("a label that is the name of a function is a label", {
  skip_if_not_installed("lavaan")
  for (label in setdiff(.sem_fnames, "exp")) {
    fit <- id_sem(sprintf("M ~ X + %1$s*W\nY ~ X + M\nM ~~ Y\n%1$s == 0", label), do.fit = FALSE)
    expect_identical(.id_answer(.id_read_lavaan(fit), c("Y~X", "Y~M"))$answer, "stop", info = label)
  }
  instrument <- "M ~ X + exp*W\nY ~ X + start(%s)*M\nM ~~ Y\n"
  id_two_starts(paste0(instrument, "exp == 0"))
  id_two_starts(paste0(sub("exp", "w", instrument), "w == exp(0) - 1"))
  for (row in c("exp == 0.5", "exp == exp(0)")) {
    expect_s3_class(id_extract(id_sem(paste0(sprintf(instrument, 1), row))), "medfit::MediationData")
  }
})

test_that("a fraction and a division by its denominator agree", {
  skip_if_not_installed("lavaan")
  held <- "M ~ X\nY ~ X + start(%s)*b*M\nM ~~ v*M\nM ~~ r*Y\nv == 1/3\n"
  id_two_starts(paste0(held, "r == -b/3"))
  id_two_starts(paste0(held, "r == -2*b/6"))
  id_two_starts("Z ~ k*X\nM ~ X + w*W\nY ~ X + start(%s)*M\nM ~~ Y\nk == 1/3\nw == 1 - 3*k")
  expect_s3_class(id_extract(id_sem("M ~ X + w*W\nY ~ X + M\nM ~~ Y\nw == 1/3")), "medfit::MediationData")
  # the same with the third variance in units of 1000
  id_two_starts(sub("v == 1/3", "1000*v == 1/3\nq == 1/3000", paste0(held, "r == -b*(1/3000)\nZ ~ q*X"), fixed = TRUE))
})

test_that("a label that looks like an internal name is a label", {
  skip_if_not_installed("lavaan")
  id_two_starts("M ~ .free2*X + w*W\nY ~ X + start(%s)*M\nM ~~ Y\nw == 0")
  expect_s3_class(id_extract(id_sem("M ~ a*X + .free1*W\nY ~ X + M\nM ~~ Y\na == 0")), "medfit::MediationData")
})

test_that("each structure stops for its own paths", {
  skip_if_not_installed("lavaan")
  zero <- "\nW2 ~~ w*W\nw == 0" # an equality constraint: lavaan then gives a covariance matrix
  serial <- "M ~ X\nM2 ~ X + M\nY ~ X + M + M2\n"
  two <- c("M", "M2")
  expect_identical(id_error(id_sem(paste0(serial, "M ~~ M2", zero)), mediator = two)$paths,
                   c("`M2 ~ X`", "`M2 ~ M`"))
  expect_s3_class(id_extract(id_sem(paste0(serial, zero)), mediator = two), "medfit::SerialMediationData")
  parallel <- "M ~ X\nM2 ~ X\nY ~ X + M + M2\nM ~~ M2\n"
  expect_identical(id_error(id_sem(paste0(parallel, "M2 ~~ Y", zero)), mediator = two)$paths,
                   c("`Y ~ X`", "`Y ~ M`", "`Y ~ M2`"))
  expect_s3_class(id_extract(id_sem(paste0(parallel, zero)), mediator = two), "medfit::ParallelMediationData")
  # four-way: also the intercept of the mediator
  four <- "M ~ X\nY ~ X + M + XM\n"
  fit <- id_sem(paste0(four, "M ~~ Y", zero), meanstructure = TRUE)
  expect_identical(id_error(fit, interaction = "XM")$paths, c("`Y ~ X`", "`Y ~ M`"))
  fit <- id_sem(paste0("F =~ m1 + m2 + m3\nF ~ X + 1\nY ~ X + F + XM", zero), meanstructure = TRUE)
  e <- id_error(fit, mediator = "F", interaction = "XM")
  expect_identical(e$paths, "`F ~ 1`")
  expect_identical(nrow(e$advice), 0L)
  expect_match(conditionMessage(e), "found no single covariance, loading or arrow")
  fit <- id_sem(paste0(four, zero), meanstructure = TRUE)
  expect_s3_class(id_extract(fit, interaction = "XM"), "medfit::InteractionMediationData")
})

test_that("only c' and the total effect not identified stops too", {
  skip_if_not_installed("lavaan")
  expect_identical(id_error(id_sem("M ~ X\nY ~ X + M\nX ~~ Y"))$paths, "`Y ~ X`")
})

test_that("a parameter that the effects do not use is silent when there is a covariance matrix", {
  skip_if_not_installed("lavaan")
  nuisance <- "M ~ X\nY ~ X + M\nZ ~ X + W\nW ~ X\nZ ~~ W\n"
  fit <- id_sem(paste0(nuisance, "W2 ~~ k*W\nk == 0"))
  expect_silent(extract_mediation(fit, treatment = "X", mediator = "M", outcome = "Y"))
  # without one the error names it, and does not offer effects
  e <- expect_error(id_extract(id_sem(nuisance)), class = "medfit_error_no_covariance")
  expect_match(conditionMessage(e), "does not identify `Z ~ X`, `Z ~ W`, `Z ~~ W`, `Z ~~ Z`", fixed = TRUE)
  expect_identical(e$others, c("`Z ~ X`", "`Z ~ W`", "`Z ~~ W`", "`Z ~~ Z`"))
})

test_that("a fit without a covariance matrix is a classed error that claims no more than is known", {
  skip_if_not_installed("lavaan")
  e <- expect_error(id_extract(id_sem(id_path, se = "none")), class = "medfit_error_no_covariance")
  expect_match(conditionMessage(e), "se = \"none\"", fixed = TRUE)
  expect_false(grepl("identif", conditionMessage(e)))
  expect_length(e$others, 0L)
  expect_length(expect_error(id_extract(id_sem("M ~ X\nY ~ X + M\nZ ~ X + W\nW ~ X\nZ ~~ W", se = "none")))$others, 0L)
  # the test cannot tell
  e <- expect_error(id_extract(id_sem(paste0(id_path, "M ~~ Y"), bounds = "standard")),
                    class = "medfit_error_no_covariance")
  expect_false(grepl("does not identify", conditionMessage(e)))
  expect_length(e$others, 0L)
  # a path of the model is held by equal bounds
  e <- expect_error(id_extract(id_sem(paste0(id_path, "M ~~ lower(0.1)*Y + upper(0.1)*Y"))),
                    class = "medfit_error_no_covariance")
  expect_match(conditionMessage(e), "a parameter is at a bound", fixed = TRUE)
  for (m in c("M", "two")) { # the other workers
    fit <- id_sem(if (m == "M") "M ~ X\nY ~ X + M + XM" else "M ~ X\nM2 ~ X + M\nY ~ X + M + M2", se = "none",
                  meanstructure = TRUE)
    expect_error(id_extract(fit, mediator = if (m == "M") "M" else c("M", "M2"), interaction = if (m == "M") "XM"),
                 class = "medfit_error_no_covariance")
  }
  # standardized estimates without standard errors stay as they were: NA with a warning
  expect_true(anyNA(id_extract(id_sem(id_path, se = "none"), standardized = TRUE)@vcov))
})

# The model text with an offered line: a line on a label is added, any other takes the place of the parameter's line
id_apply <- function(model, advice) {
  if (grepl("==", advice$line, fixed = TRUE)) return(paste0(model, "\n", advice$line))
  rows <- strsplit(model, "\n", fixed = TRUE)[[1L]]
  at <- which(rows == paste(advice$lhs, advice$op, advice$rhs))
  if (length(at)) paste(replace(rows, at, advice$line), collapse = "\n") else paste0(model, "\n", advice$line)
}

test_that("every offered line identifies the paths, and the fit has standard errors", {
  skip_if_not_installed("lavaan")
  models <- c(
    bow = "M ~ X\nY ~ X + M\nM ~~ Y",
    covariate = "M ~ X\nY ~ X + M\nY ~ W\nM ~~ Y\nM ~ W",
    label = "M ~ X\nY ~ X + M\nM ~~ r*Y",
    defined = "M ~ X\nY ~ X + b*M\nM ~~ r*Y\nq := r*b",
    error = "F =~ m1\nF ~ X\nY ~ X + F\nm1 ~~ m1",
    latent = "F =~ m1 + m2 + m3\nF ~ X\nY ~ X + F\nF ~~ Y",
    cause = "U =~ Y\nU ~~ 1*U\nU =~ M\nM ~ X\nY ~ X + M",
    scale = "F =~ NA*m1\nF =~ m2\nF =~ m3\nF ~ X\nY ~ X + F"
  )
  tried <- 0L
  for (name in names(models)) {
    mediator <- if (grepl("F ~ X", models[[name]])) "F" else "M"
    e <- id_error(id_sem(models[[name]]), mediator = mediator)
    expect_gt(nrow(e$advice), 0L)
    for (i in seq_len(nrow(e$advice))) {
      text <- id_apply(models[[name]], e$advice[i, ])
      fit <- id_sem(text)
      need <- paste0(c(mediator, "Y", "Y"), "~", c("X", "X", mediator))
      expect_identical(.id_answer(.id_read_lavaan(fit), need)$answer, "identified", info = text)
      expect_true(is.matrix(lavaan::vcov(fit)), info = text)
      expect_true(all(is.finite(lavaan::vcov(fit))), info = text)
      tried <- tried + 1L
    }
  }
  expect_gt(tried, 10L)
})

test_that("a parameter that does not identify the paths is not offered", {
  skip_if_not_installed("lavaan")
  # a second part of the model that is not identified either
  e <- id_error(id_sem("M ~ X\nY ~ X + M\nM ~~ Y\nZ ~ X + W\nW ~ X\nZ ~~ W"))
  expect_true("`Z ~~ W`" %in% e$others)
  expect_identical(e$advice$line, "M ~~ 0*Y")
  # two restrictions are missing, so no single one is enough
  e <- id_error(id_sem("M ~ X\nY ~ X + M\nM ~~ Y\nX ~~ Y"))
  expect_identical(nrow(e$advice), 0L)
  expect_match(conditionMessage(e), "identifies them when it is held at a value.", fixed = TRUE)
  # more candidates than are tried, and the one that works is the last
  z <- paste0("Z", 1:6)
  model <- paste0(paste(z, "~ M + Y", collapse = "\n"), "\n", paste(z, "~~ M + Y", collapse = "\n"))
  model <- paste0("M ~ X\nY ~ X + M\n", model, "\nM ~~ Y")
  d <- id_data()
  d[z] <- matrix(stats::rnorm(6 * nrow(d)), nrow(d)) + d$M
  e <- id_error(suppressWarnings(lavaan::sem(model, data = d, do.fit = FALSE)))
  expect_identical(nrow(e$advice), 0L)
  expect_match(conditionMessage(e), "held at a value (it tried the first 12 only).", fixed = TRUE)
})

test_that("a line that sets a path of the effects itself is not offered", {
  skip_if_not_installed("lavaan")
  model <- "M ~ X\nW ~ X\nY ~ X + b*M + %s*W\nM ~~ Y\nW ~~ Y"
  other <- sprintf(model, "w")
  for (text in c(sprintf(model, "b"), paste0(other, "\nw == 2*b"), paste0(other, "\nb == w"))) {
    expect_identical(id_error(id_sem(text))$advice$line, c("M ~~ 0*Y", "W ~~ 0*Y"), info = text)
  }
})

test_that("a label of two covariances is held by a line on the label", {
  skip_if_not_installed("lavaan")
  model <- "M ~ X\nM2 ~ X\nY ~ X + M + M2\nM ~~ r*Y\nM2 ~~ r*Y"
  e <- id_error(id_sem(model), mediator = c("M", "M2"))
  expect_identical(e$advice$line, "r == 0") # once
  e <- id_error(id_sem("M ~ X\nZ ~ X\nY ~ X + M + Z\nM ~~ r*Y\nZ ~~ r*Y"))
  expect_identical(e$advice$line, c("r == 0", "Y ~ 0*Z"))
  # one line alone would not do
  answer <- function(text) {
    .id_answer(.id_read_lavaan(id_sem(text, do.fit = FALSE)), c("M~X", "M2~X", "Y~X", "Y~M", "Y~M2"))$answer
  }
  expect_identical(answer(sub("M ~~ r*Y", "M ~~ 0.2*Y", model, fixed = TRUE)), "stop")
  expect_identical(answer(paste0(model, "\nr == 0")), "identified")
})

test_that("labels a, b and cp on other variables: the labeled rows are the ones tested", {
  skip_if_not_installed("lavaan")
  # the labels belong to X -> M2 -> Z, which is identified; the variables named in the call are in a bow
  other <- "M ~ X\nY ~ X + M\nM ~~ Y\nM2 ~ a*X\nZ ~ cp*X + b*M2\nM2 ~~ 0*M\nW2 ~~ w*W\nw == 0"
  expect_s3_class(id_extract(id_sem(other)), "medfit::MediationData")
  # and the other way around
  other <- "M ~ X\nY ~ X + M\nM2 ~ a*X\nZ ~ cp*X + b*M2\nM2 ~~ Z\nW2 ~~ w*W\nw == 0"
  expect_identical(id_error(id_sem(other))$paths, c("`Z ~ X`", "`Z ~ M2`"))
})

test_that("limits that cut away the equal fits leave an identified path, which does not stop", {
  skip_if_not_installed("lavaan")
  bounded <- "F =~ NA*m1 + lower(3)*m2 + m3\nF ~~ lower(2)*F\nF ~ a*X\nY ~ cp*X + b*F"
  b <- vapply(c(-1, 1, 3), function(start) {
    fit <- id_sem(sub("b*F", sprintf("start(%s)*b*F", start), bounded, fixed = TRUE))
    unname(id_extract(fit, mediator = "F")@b_path)
  }, 0)
  expect_equal(b, rep(b[1L], 3), tolerance = 1e-3)
  bow <- paste0(id_path, "M ~~ r*Y\nM ~~ v*M\n")
  need <- c("M~X", "Y~X", "Y~M")
  for (limit in c("r*r < 0", "r > 0\nr < v - 1\nv == 1", "r == -b*v\nr > 0\nb > 0", "(r - 0.2)^2 < 0", "r > 0\nr^3 < 0",
                  "a == 0.5\nr > 0.2\nr + a < 0.7", "r > 1\nr^2 < 1", "2*r > 0.4\n2*r < 0.4", "b < 0.3")) {
    found <- .id_answer(.id_read_lavaan(id_sem(paste0(bow, limit), do.fit = FALSE)), need)
    expect_identical(found$answer, "cannot tell", info = limit)
    expect_identical(found$reason, "an inequality or a bound may identify a parameter", info = limit)
  }
  # a limit on a path that is identified does not silence the stop
  expect_identical(id_error(id_sem(paste0(bow, "a > 0\nv == v")))$paths, c("`Y ~ X`", "`Y ~ M`"))
})

test_that("the cases that the earlier reviews found", {
  skip_if_not_installed("lavaan")
  moments <- function(x) {
    dimnames(x) <- rep(list(c("X", if (ncol(x) == 4L) "W", "M", "Y")), 2L)
    x
  }
  need <- c("M~X", "Y~X", "Y~M")
  answer <- function(...) .id_answer(.id_read_lavaan(suppressWarnings(lavaan::sem(...))), need)
  # D02: an instrument with the path 1e-10 and the variance 1e20
  B <- solve(diag(4) - rbind(0, 0, c(0.5, 1e-10, 0, 0), c(0.3, 0, 0.7, 0)))
  S <- moments(B %*% diag(c(1, 1e20, 1, 1)) %*% t(B))
  found <- answer("M ~ start(.5)*X + 1e-10*W\nY ~ start(.3)*X + start(.7)*M\nM ~~ Y", sample.cov = S,
                  sample.nobs = 600, fixed.x = TRUE, do.fit = FALSE)
  expect_identical(found$answer, "identified")
  # D08: b*v + r == 0 restricts a moment of the data, with and without a factor that is never 0
  S <- moments(matrix(c(2, 1, 1, 1, 2, 0.5, 1, 0.5, 2), 3))
  text <- "M ~ X\nY ~ X + b*M\nM ~~ v*M\nM ~~ r*Y\n"
  expect_identical(answer(paste0(text, "b*v + r == 0"), sample.cov = S, sample.nobs = 500)$answer, "stop")
  found <- answer(paste0(text, "exp(b)*(b*v + r) == 0"), sample.cov = S, sample.nobs = 500)
  expect_identical(found[c("answer", "reason")], list(answer = "cannot tell", reason = "a function of a parameter"))
  # F6: a defined parameter in a constraint, an instrument that is removed by w*w == 0, redundant rows
  expect_s3_class(id_extract(id_sem(paste0(id_path, "M ~~ r*Y\nie := a*b\nr == 0.2*ie"))), "medfit::MediationData")
  expect_s3_class(id_extract(id_sem(paste0(id_path, "ab := a*b\nab == 0"))), "medfit::MediationData")
  found <- .id_answer(.id_read_lavaan(id_sem(paste0(id_path, "M ~~ Y\nM ~ w*W\nw*w == 0"), do.fit = FALSE)), need)
  expect_identical(found$answer, "cannot tell")
  # a variance that is 0 modulo a prime, in data of a fixed exogenous variable
  B <- solve(diag(4) - rbind(0, 0, c(0.5, 0.5, 0, 0), c(0.5, 0, 0.5, 0)))
  S <- moments(B %*% diag(c(1048573 * 1048571 / 1e12, 1048559 / 1e6, 1, 1)) %*% t(B))
  for (fixed in c(TRUE, FALSE)) {
    expect_identical(answer("M ~ X + W\nY ~ X + M\nM ~~ Y", sample.cov = S, sample.nobs = 500, fixed.x = fixed,
                            sample.cov.rescale = FALSE)$answer, "identified")
  }
})

test_that("what the table does not hold gives no answer, with the reason", {
  skip_if_not_installed("lavaan")
  bow <- "M ~ X\nY ~ X + M\nM ~~ Y"
  # a fixed correlation of two other variables, which needs a square root
  other <- "\nW ~~ v*W\nZ ~~ u*Z\nW ~~ r*Z\nr == 0.2*sqrt(v*u)"
  found <- .id_answer(.id_read_lavaan(id_sem(paste0(bow, other), do.fit = FALSE)), c("M~X", "Y~X", "Y~M"))
  expect_identical(found[c("answer", "reason")], list(answer = "cannot tell", reason = "a function of a parameter"))
  why <- function(...) {
    .id_answer(.id_read_lavaan(id_sem(..., do.fit = FALSE)), c("M~X", "Y~X", "Y~M"))[c("answer", "reason")]
  }
  silent <- function(reason) list(answer = "cannot tell", reason = reason)
  d <- id_d
  d$Y <- as.integer(d$Y > 2)
  expect_identical(why(bow, d, ordered = "Y"), silent("thresholds, composites or scaling factors"))
  expect_identical(why(bow, correlation = TRUE), silent("thresholds, composites or scaling factors"))
  d <- transform(id_d, g = rep(1:2, 300))
  expect_identical(why(bow, d, group = "g"), silent("several groups"))
  # an exploratory block, which the rotation identifies
  efa <- 'efa("e")*F1 + efa("e")*F2 =~ m1 + m2 + m3 + y1 + y2 + y3\nF1 ~ X\nF2 ~ X'
  found <- .id_answer(.id_read_lavaan(id_sem(efa, do.fit = FALSE)), c("F1~X", "F2~X"))
  expect_identical(found[c("answer", "reason")], silent("an efa() block"))
})

test_that("with missing values the answer is that of complete data", {
  skip_if_not_installed("lavaan")
  # M and Y are never seen together: fewer moments never identify more, so a stop is right and a pass can be wrong
  d <- id_d
  d$M[1:300] <- NA
  d$Y[301:600] <- NA
  answer <- function(model) {
    .id_answer(.id_read_lavaan(id_sem(model, d, missing = "ml", do.fit = FALSE)), c("M~X", "Y~X", "Y~M"))$answer
  }
  expect_identical(answer("M ~ X\nY ~ X + M\nM ~~ Y"), "stop")
  expect_identical(answer("M ~ X\nY ~ X + M"), "identified")
})

test_that("standardized paths of a latent variable without a scale are identified, and do not stop", {
  skip_if_not_installed("lavaan")
  free <- id_sem("F =~ NA*m1 + m2 + m3\nF ~ X\nY ~ X + F")
  scaled <- id_sem("F =~ m1 + m2 + m3\nF ~ X\nY ~ X + F")
  expect_equal(id_extract(free, mediator = "F", standardized = TRUE)@b_path,
               id_extract(scaled, mediator = "F", standardized = TRUE)@b_path, tolerance = 1e-4)
  id_error(free, mediator = "F")
  # for observed variables the raw and the standardized path are identified together
  id_error(id_sem("M ~ X + w*W\nY ~ X + M\nM ~~ Y\nw == 0"), standardized = TRUE)
})

test_that("refusals that came before the test keep their message", {
  skip_if_not_installed("lavaan")
  expect_error(id_extract(id_sem("M ~ X + W + Y\nY ~ X + M\nM ~~ Y")), "uses the outcome 'Y' as a predictor")
  fit <- id_sem("M ~ X\nM2 ~ X\nY ~ X + M2\nM2 ~~ Y")
  expect_error(id_extract(fit, mediator = c("M", "M2")), "Could not find d path")
})

test_that("the extraction does not move the random number stream", {
  skip_if_not_installed("lavaan")
  fit <- id_sem("M ~ X + W\nY ~ X + M\nM ~~ Y")
  withr::local_seed(3)
  seed <- get(".Random.seed", globalenv())
  first <- id_extract(fit)
  expect_identical(get(".Random.seed", globalenv()), seed)
  expect_identical(id_extract(fit)@estimates, first@estimates)
})

test_that("two levels: the within paths stop, the between paths keep their within-only rules", {
  skip_if_not_installed("lavaan")
  withr::local_seed(3)
  g <- rep(1:60, each = 15)
  both <- function() stats::rnorm(60)[g] + stats::rnorm(900)
  d <- data.frame(g, X = both(), Z = both())
  d$M <- 0.4 * d$X + 0.4 * d$Z + both()
  d$Y <- 0.3 * d$X + 0.4 * d$M + both()
  fit <- function(within, between, rows = "") {
    id_sem(paste0("level: 1\n", within, "\nlevel: 2\n", between, "\n", rows), d, cluster = "g")
  }
  paths <- "M ~ X\nY ~ X + M"
  bow <- "M ~ X + k*Z\nY ~ X + M\nM ~~ Y"
  e <- id_error(fit(bow, "M ~ X + Z\nY ~ X + M + Z", "k == 0"))
  expect_identical(e$paths, c("`Y ~ X` (within)", "`Y ~ M` (within)"))
  expect_match(conditionMessage(e), "`M ~~ Y` (within) (for example with `M ~~ 0*Y`)", fixed = TRUE)
  expect_s3_class(id_extract(fit(paths, paths)), "medfit::TwoLevelMediationData")
  # the between level is not identified: the within-level result is as before
  below <- id_extract(fit("M ~ X + Z\nY ~ X + M + Z", bow, "k == 0"))
  expect_s3_class(below, "medfit::TwoLevelMediationData")
  # a path that is equal at both levels is identified by the within level
  same <- fit("M ~ X\nY ~ X + b*M", "M ~ X\nY ~ X + b*M\nM ~~ Y")
  expect_identical(.id_answer(.id_read_lavaan(same), "Y~M")$answer, "identified")
  # means of the within level are 0 by definition
  expect_false(any(with(.id_read_lavaan(same)$tab, data & op == "~1" & level == 1L)))
})

test_that("a fit_sem() model has no such test: it refuses these models itself", {
  expect_null(.sem_accessors_native(suppressWarnings(fit_sem(id_path, id_d)))$ident_model)
  expect_error(suppressWarnings(fit_sem(paste0(id_path, "M ~~ Y"), id_d)))
})
