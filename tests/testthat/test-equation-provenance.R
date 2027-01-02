# How each regression was fitted: the `equations` property (#750).
# Spec: planning/specs/SPEC-equation-provenance-750-2026-12-25.md

eq_fields <- c("model_class", "family", "weighted", "weights", "has_offset", "offset", "row_names", "data_rows",
               "terms", "xlevels", "contrasts")

eq_data <- function(n = 60L) {
  withr::with_seed(750, {
    d <- data.frame(X = rnorm(n), C = rexp(n) + 0.1, G = factor(sample(c("a", "b", "c"), n, TRUE)))
    d$M <- 0.5 * d$X + 0.3 * log(d$C) + rnorm(n)
    d$M2 <- 0.4 * d$X + 0.2 * d$M + rnorm(n)
    d$Y <- 0.2 * d$X + 0.4 * d$M + 0.3 * d$M2 + 0.2 * (d$G == "b") + rnorm(n)
    d$B <- rbinom(n, 1, plogis(0.3 * d$M))
    d$w <- runif(n, 0.5, 2)
    d$o <- rnorm(n)
    d
  })
}

eq_extract <- function(fit_m, fit_y, ...) {
  extract_mediation(fit_m, model_y = fit_y, treatment = "X", mediator = "M", ...)
}

known_plain <- function(eq) isFALSE(eq$weighted) && isFALSE(eq$has_offset)

# The design of one record, rebuilt from the record and `@data`
eq_frame <- function(eq, data) {
  # model.frame() warns that it drops a factor's own contrasts; the record supplies them to model.matrix()
  suppressWarnings(stats::model.frame(eq$terms, data[eq$data_rows, , drop = FALSE], xlev = eq$xlevels))
}
eq_design <- function(eq, data) stats::model.matrix(eq$terms, eq_frame(eq, data), contrasts.arg = eq$contrasts)

expect_design <- function(eq, data, fit) {
  testthat::expect_equal(eq_design(eq, data), stats::model.matrix(fit), ignore_attr = TRUE, tolerance = 1e-10)
}

test_that("every class records one entry per regression, named by its coefficient prefix", {
  d <- eq_data()
  d$X <- as.numeric(d$X > 0) # the joint class needs a 0/1 treatment
  m <- lm(M ~ X + C, d)
  objs <- list(
    simple = eq_extract(m, lm(Y ~ X + M + C, d), data = d),
    simple_glm = eq_extract(glm(M ~ X, data = d), glm(B ~ X + M, binomial, d), data = d),
    interaction = eq_extract(m, lm(Y ~ X * M + C, d), data = d),
    serial = extract_mediation(m, model_y = lm(Y ~ X + M + M2, d), mediator_models = list(lm(M2 ~ X + M, d)),
                               treatment = "X", mediator = c("M", "M2"), data = d),
    parallel = extract_mediation(m, model_y = lm(Y ~ X + M + M2, d), mediator_models = list(M2 = lm(M2 ~ X, d)),
                                 treatment = "X", mediator = c("M", "M2"), structure = "parallel", data = d),
    joint = extract_mediation(lm(M ~ X, d), model_y = lm(Y ~ X * M + M2, d), mediator_models = list(lm(M2 ~ X, d)),
                              treatment = "X", mediator = c("M", "M2"), data = d)
  )
  for (nm in names(objs)) {
    eqs <- objs[[nm]]@equations
    multi <- nm %in% c("serial", "parallel", "joint")
    expect_named(eqs, if (multi) c("m1", "m2", "y") else c("m", "y"), info = nm)
    for (key in names(eqs)) {
      e <- eqs[[key]]
      expect_named(e, c(eq_fields, if (nm == "joint" && key != "y") "covariate_means"), info = nm)
      expect_true(known_plain(e), info = nm)
      expect_null(e$weights, info = nm)
      expect_null(e$offset, info = nm)
      expect_identical(e$data_rows, seq_len(nrow(d)), info = nm)
      expect_identical(e$row_names, rownames(d), info = nm)
    }
  }
  expect_true(S7::S7_inherits(objs$interaction, InteractionMediationData))
  expect_true(S7::S7_inherits(objs$serial, SerialMediationData))
  expect_true(S7::S7_inherits(objs$parallel, ParallelMediationData))
  expect_true(S7::S7_inherits(objs$joint, JointMediationData))
  expect_identical(objs$simple_glm@equations$y$model_class, c("glm", "lm"))
})

test_that("the family and link are recorded for a multi-mediator outcome", {
  d <- eq_data()
  link_of <- function(link) {
    x <- extract_mediation(lm(M ~ X, d), model_y = glm(B ~ X + M + M2, binomial(link), d),
                           mediator_models = list(lm(M2 ~ X, d)), treatment = "X", mediator = c("M", "M2"),
                           structure = "parallel", data = d)
    x@equations$y$family$link
  }
  expect_identical(link_of("probit"), "probit")
  expect_identical(link_of("logit"), "logit")
})

test_that("weights are recorded per equation", {
  d <- eq_data()
  x <- eq_extract(lm(M ~ X, d), lm(Y ~ X + M, d, weights = w), data = d)
  expect_true(known_plain(x@equations$m))
  expect_true(x@equations$y$weighted)
  expect_identical(x@equations$y$weights, d$w)

  # Constant weights leave the coefficients unchanged, so a refit cannot see them
  two <- eq_extract(lm(M ~ X, d), lm(Y ~ X + M, d, weights = rep(2, nrow(d))), data = d)
  expect_true(two@equations$y$weighted)
  expect_equal(two@b_path, eq_extract(lm(M ~ X, d), lm(Y ~ X + M, d), data = d)@b_path)

  # A glm keeps its working weights in `weights`; the record holds the prior ones
  b2 <- eq_extract(glm(M ~ X, data = d), glm(B ~ X + M, binomial, d, weights = rep(2, nrow(d))), data = d)
  expect_identical(b2@equations$y$weights, rep(2, nrow(d)))
  b1 <- eq_extract(glm(M ~ X, data = d), glm(B ~ X + M, binomial, d), data = d)
  expect_true(known_plain(b1@equations$y))

  # A zero-weight row is still a fitted row
  d$w0 <- replace(d$w, 7L, 0)
  z <- eq_extract(lm(M ~ X, d), lm(Y ~ X + M, d, weights = w0), data = d)
  expect_identical(z@equations$y$weights, d$w0)
  expect_identical(z@equations$y$data_rows, seq_len(nrow(d)))

  # Different weights per equation, with the mediator's model frame as @data
  dw <- eq_extract(lm(M ~ X, d, weights = w), lm(M2 ~ X + M, d, weights = w0))
  expect_identical(dw@equations$m$weights, d$w)
  expect_identical(dw@equations$y$weights, d$w0)
  expect_identical(dw@equations$m$data_rows, seq_len(nrow(d)))
})

test_that("a two-column binomial response is weighted unless every row has one trial", {
  d <- eq_data()
  d$N <- 3 - d$B
  d$one <- 1 - d$B
  m <- lm(M ~ X, d)
  expect_true(eq_extract(m, glm(cbind(B, N) ~ X + M, binomial, d), data = d)@equations$y$weighted)
  expect_false(eq_extract(m, glm(cbind(B, one) ~ X + M, binomial, d), data = d)@equations$y$weighted)
})

test_that("fit_mediation() records its weights and offset", {
  d <- eq_data()
  d$C[4L] <- NA
  x <- fit_mediation(Y ~ X + M + C, M ~ X, data = d, treatment = "X", mediator = "M", weights = d$w,
                     se_type = "sandwich", offset = d$o)
  for (e in x@equations) {
    expect_equal(e$weights, d$w[-4L])
    expect_equal(e$offset, d$o[-4L])
    expect_identical(e$data_rows, seq_len(nrow(d) - 1L))
    expect_identical(e$row_names, rownames(d)[-4L])
  }
})

test_that("the total offset is recorded, and a zero offset is none", {
  d <- eq_data()
  m <- lm(M ~ X, d)
  off <- function(fit) eq_extract(m, fit, data = d)@equations$y
  expect_equal(off(lm(Y ~ X + M + offset(0.5 * C), d))$offset, 0.5 * d$C)
  expect_equal(off(lm(Y ~ X + M, d, offset = o))$offset, d$o)
  expect_equal(off(glm(Y ~ X + M + offset(0.5 * C), data = d, offset = o))$offset, 0.5 * d$C + d$o)
  zero <- off(lm(Y ~ X + M, d, offset = rep(0, nrow(d))))
  expect_false(zero$has_offset)
  expect_null(zero$offset)
  expect_true(known_plain(eq_extract(m, lm(Y ~ X + M + offset(C), d), data = d)@equations$m))
})

test_that("data_rows follows subset, missing values and row order", {
  d <- eq_data()
  n <- nrow(d)
  s <- eq_extract(lm(M ~ X, d, subset = 11:40), lm(Y ~ X + M, d, subset = 11:40), data = d)
  expect_identical(s@data, d[11:40, ])
  expect_identical(s@equations$y$data_rows, 1:30)
  expect_identical(s@equations$y$row_names, as.character(11:40))

  r <- eq_extract(lm(M ~ X, d, subset = c(1, 1, 2:20)), lm(Y ~ X + M, d, subset = c(1, 1, 2:20)), data = d)
  expect_identical(r@data, d[c(1, 1, 2:20), ])
  expect_identical(r@equations$y$data_rows, c(1L, NA, 3:21))

  # The equations lose different rows: @data keeps the rows both used
  dm <- d
  dm$X2 <- replace(dm$C, 5L, NA)
  dm$G[9L] <- NA
  for (action in list(na.omit, na.exclude)) {
    x <- suppressWarnings(eq_extract(lm(M ~ X + X2, dm, na.action = action), lm(Y ~ X + M + G, dm, na.action = action),
                                     data = dm))
    expect_equal(nrow(x@data), n - 2L)
    for (key in c("m", "y")) {
      e <- x@equations[[key]]
      expect_length(e$row_names, n - 1L)
      hit <- !is.na(e$data_rows)
      expect_equal(sum(!hit), 1L)
      expect_identical(rownames(x@data)[e$data_rows[hit]], e$row_names[hit])
    }
    expect_identical(x@equations$m$row_names[is.na(x@equations$m$data_rows)], "9")
    expect_identical(x@equations$y$row_names[is.na(x@equations$y$data_rows)], "5")
  }

  # The fitted subset supplied with its row names reset: the names would point to other rows
  part <- d[11:40, ]
  rownames(part) <- NULL
  p <- eq_extract(lm(M ~ X, d, subset = 11:40), lm(Y ~ X + M, d, subset = 11:40), data = part)
  expect_identical(p@equations$y$data_rows, 1:30)
  expect_identical(p@equations$y$row_names, as.character(11:40))

  # The same rows in another order are found by name
  back <- d[n:1, ]
  o <- eq_extract(lm(M ~ X, d), lm(Y ~ X + M, d), data = back)
  expect_identical(o@equations$y$data_rows, n:1)
})

test_that("a tibble with missing rows keeps its data_rows", {
  skip_if_not_installed("tibble")
  d <- eq_data()
  d$X <- as.numeric(d$X > 0)
  d$M[3L] <- NA
  tb <- tibble::as_tibble(d)
  x <- eq_extract(lm(M ~ X, tb), lm(Y ~ X + M, tb), data = tb)
  for (e in x@equations) expect_identical(e$data_rows, seq_len(nrow(d) - 1L))
  j <- extract_mediation(lm(M2 ~ X, tb[-3L, ]), model_y = lm(Y ~ X * M2 + M, tb[-3L, ]),
                         mediator_models = list(lm(M ~ X, tb[-3L, ])), treatment = "X", mediator = c("M2", "M"),
                         data = tb[-3L, ])
  for (e in j@equations) expect_identical(e$data_rows, seq_len(nrow(d) - 1L))
})

test_that("data_rows is NULL when @data is not the fitted data", {
  d <- eq_data()
  n <- nrow(d)
  m <- lm(M ~ X + log(C), d)
  y <- lm(Y ~ X + M + log(C), d)
  expect_identical(eq_extract(m, y, data = d)@equations$y$data_rows, seq_len(n))

  changed <- function(...) eq_extract(m, y, data = transform(d, ...))@equations
  # An altered covariate enters only through log(): every same-named column still agrees
  expect_null(changed(C = rev(C))$y$data_rows)
  expect_null(changed(X = X * 2)$m$data_rows)
  # An altered response touches its own equation only
  expect_null(changed(Y = Y + 1)$y$data_rows)
  expect_identical(changed(Y = Y + 1)$m$data_rows, seq_len(n))
  d$Z <- exp(d$Y)
  bad <- transform(d, Z = rev(Z))
  expect_null(eq_extract(m, lm(log(Z) ~ X + M, d), data = bad)@equations$y$data_rows)
  # One changed value is enough
  expect_null(changed(C = replace(C, 8L, C[8L] * 1.001))$y$data_rows)
  # Rounding of a computed variable is allowed, a change of 1e-6 is not; a plain column must be equal
  expect_null(changed(C = C * (1 + 1e-6))$y$data_rows)
  expect_null(changed(X = X * (1 + 1e-12))$y$data_rows)
  # The rest of the record is unaffected
  expect_true(known_plain(changed(C = rev(C))$y))
})

test_that("data_rows is NULL when a column of @data has another type", {
  d <- eq_data()
  d$g <- rep(1:3, length.out = nrow(d))
  d$l <- d$C > 1
  m <- lm(M ~ X, d)
  rows <- function(fit, ...) eq_extract(m, fit, data = transform(d, ...))@equations$y$data_rows
  all_rows <- seq_len(nrow(d))
  y <- lm(Y ~ X + M + g, d)
  expect_null(rows(y, g = factor(g)))
  expect_identical(rows(y, g = as.numeric(g)), all_rows)
  d$g <- factor(d$g)
  y <- lm(Y ~ X + M + g, d)
  expect_null(rows(y, g = as.numeric(g)))
  expect_identical(rows(y, g = as.character(g)), all_rows)
  expect_null(rows(lm(Y ~ X + M + l, d), l = as.numeric(l)))
  # The level order of a factor response decides which outcome is modeled
  d$B <- factor(d$B)
  y <- glm(B ~ X + M, binomial, d)
  expect_identical(rows(y), all_rows)
  expect_null(rows(y, B = factor(B, levels = c("1", "0"))))
})

test_that("the check leaves the caller's random numbers and output alone", {
  d <- eq_data()
  noisy <- function(x) {
    message("called")
    x
  }
  withr::with_seed(9, {
    fit <- suppressMessages(lm(M ~ X + jitter(C) + noisy(C), d))
    before <- .Random.seed
    expect_silent(x <- eq_extract(fit, lm(Y ~ X + M, d), data = d))
    expect_identical(.Random.seed, before)
  })
  # A random term cannot be reproduced
  expect_null(x@equations$m$data_rows)
})

test_that("without `data`, only an equation whose variables are in the model frame has data_rows", {
  d <- eq_data()
  x <- eq_extract(lm(M ~ X, d), lm(Y ~ X + M, d))
  expect_identical(x@equations$m$data_rows, seq_len(nrow(d)))
  expect_null(x@equations$y$data_rows)
  # A variable of that name outside the data does not count
  local({
    Y <- d$Y
    C <- d$C
    z <- eq_extract(lm(M ~ X + log(C), d), lm(Y ~ X + M, d))
    expect_null(z@equations$m$data_rows)
    expect_null(z@equations$y$data_rows)
  })
})

test_that("a fit without a stored model frame is never matched to changed data", {
  d <- eq_data()
  m <- lm(M ~ X, d, model = FALSE, weights = w)
  y <- lm(Y ~ X + M, d, model = FALSE)
  d$X <- rev(d$X)
  x <- eq_extract(m, y, data = d)
  expect_null(x@equations$m$data_rows)
  expect_identical(x@equations$m$weights, d$w)
  expect_identical(x@equations$y$row_names, rownames(d))
})

test_that("the design is rebuilt from the record and @data", {
  d <- eq_data()
  d$C[12L] <- NA
  d$X[20L] <- NA
  contrasts(d$G) <- stats::contr.sum(3)
  d$S <- as.character(d$G)
  y_forms <- list(Y ~ X + M + G, Y ~ X + M + S, Y ~ X + M + poly(C, 2), Y ~ X + M + log(C), Y ~ X + M + scale(C),
                  Y ~ X + M + factor(S) + I(C^2), Y ~ X + M + stats::poly(C, 3), Y ~ X + M + offset(log(C)))
  for (f in y_forms) {
    dat <- d[stats::complete.cases(d), ]
    m <- lm(M ~ X, dat)
    y <- eval(bquote(lm(.(f), dat)))
    x <- eq_extract(m, y, data = dat)
    expect_identical(x@equations$y$data_rows, seq_len(nrow(dat)), info = deparse(f))
    expect_design(x@equations$y, x@data, y)
  }
  # Contrasts set by the call, and rows dropped by both fits
  y <- lm(Y ~ X + M + G + C, d, contrasts = list(G = "contr.helmert"))
  x <- eq_extract(lm(M ~ X + C, d), y, data = d)
  expect_equal(nrow(x@data), nrow(d) - 2L)
  expect_design(x@equations$y, x@data, y)
})

test_that("weights and offset from the record reproduce the stored coefficients", {
  d <- eq_data()
  y <- lm(Y ~ X + M + G + offset(0.3 * C), d, weights = w, offset = o)
  x <- eq_extract(lm(M ~ X, d), y, data = d)
  refit <- function(eq, prefix) {
    mf <- eq_frame(eq, x@data)
    n <- nrow(mf)
    w <- if (is.null(eq$weights)) rep(1, n) else eq$weights
    cf <- stats::lm.wfit(eq_design(eq, x@data), stats::model.response(mf), w, offset = eq$offset)$coefficients
    expect_equal(unname(cf), unname(x@estimates[paste0(prefix, names(cf))]), tolerance = 1e-10)
  }
  refit(x@equations$m, "m_")
  refit(x@equations$y, "y_")
})

test_that("the formula environment is dropped only when it cannot matter", {
  d <- eq_data()
  is_global <- function(e) identical(environment(e$terms), globalenv())
  plain <- function(d) {
    big <- rnorm(2e5) # nolint: object_usage_linter. (held by the formula environment on purpose)
    eq_extract(lm(M ~ X, d), lm(Y ~ X + M + log(C), d), data = d)
  }
  x <- plain(d)
  expect_true(is_global(x@equations$m))
  expect_true(is_global(x@equations$y))
  size <- function(v) length(serialize(v, NULL))
  expect_lt(size(x@equations), 5e4)

  own_log <- function(d) {
    log <- function(x) x^2
    eq_extract(lm(M ~ X, d), lm(Y ~ X + M + log(C), d), data = d)
  }
  x <- own_log(d)
  expect_true(is_global(x@equations$m))
  expect_false(is_global(x@equations$y))
  expect_equal(eq_design(x@equations$y, x@data)[, "log(C)"], d$C^2, ignore_attr = TRUE)
  # A data column of that name does not hide the function
  d$log <- d$C
  expect_false(is_global(own_log(d)@equations$y))

  # Equal global copies do not count, because they can change later; a name in a string is not trusted
  withr::defer(rm(list = intersect(c("eq_k", "sqrt"), ls(globalenv())), envir = globalenv()))
  assign("eq_k", 2, envir = globalenv())
  const <- function(d, eq_k) eq_extract(lm(M ~ X, d), lm(Y ~ X + M + I(C^eq_k), d), data = d)
  expect_false(is_global(const(d, 2)@equations$y))
  by_string <- function(d, eq_k) eq_extract(lm(M ~ X, d), lm(Y ~ X + M + I(C^get("eq_k")), d), data = d)
  expect_false(is_global(by_string(d, 2)@equations$y))
  # A local copy of the attached function, while the workspace has another one of that name
  assign("sqrt", function(x) x^2, envir = globalenv())
  masked <- function(d) {
    sqrt <- base::sqrt
    eq_extract(lm(M ~ X, d), lm(Y ~ X + M + sqrt(C), d), data = d)
  }
  expect_false(is_global(masked(d)@equations$y))
  # A function of the workspace
  from_workspace <- function(d) eq_extract(lm(M ~ X, d), lm(Y ~ X + M + sqrt(C), d), data = d)
  expect_false(is_global(from_workspace(d)@equations$y))
})

test_that("terms are dropped when they would rebuild another model", {
  # As for a gam() smooth: terms say `C`, the coefficients say otherwise. (mgcv is not a declared dependency.)
  d <- eq_data()
  m <- lm(M ~ X, d)
  y <- glm(Y ~ X + M + C, data = d)
  class(y) <- c("other", class(y))
  expect_s3_class(eq_extract(m, y, data = d)@equations$y$terms, "terms")
  names(y$coefficients)[4L] <- "s(C).1"
  g <- eq_extract(m, y, data = d)@equations$y
  expect_null(g$terms)
  expect_null(g$xlevels)
  expect_true(known_plain(g))
  expect_identical(g$model_class[1L], "other")
  expect_length(g$row_names, nrow(d))
})

test_that("an unreadable weight or offset is NA, not FALSE", {
  d <- eq_data()
  y <- glm(B ~ X + M, binomial, d)
  y$prior.weights <- NULL
  y$offset <- 1:3
  e <- .equation_record(y, d, d, seq_len(nrow(d)))
  expect_identical(e$weighted, NA)
  expect_identical(e$has_offset, NA)
  expect_null(e$weights)
  expect_null(e$offset)
  expect_false(known_plain(e))
  expect_false(known_plain(NULL))
})

test_that("the regmedint engine records its two regressions", {
  skip_if_not_installed("regmedint")
  d <- eq_data()
  d$X <- as.numeric(d$X > 0)
  x <- suppressMessages(fit_mediation(Y ~ X * M, M ~ X, data = d, treatment = "X", mediator = "M",
                                      engine = "regmedint"))
  expect_identical(x@source_package, "regmedint")
  expect_named(x@equations, c("m", "y"))
  for (e in x@equations) {
    expect_true(known_plain(e))
    expect_identical(e$data_rows, seq_len(nrow(d)))
  }
})

test_that("engines without separate regressions record nothing", {
  d <- eq_data()
  model <- "M ~ X\nY ~ X + M"
  expect_null(extract_mediation(fit_sem(model, d, weights = d$w), treatment = "X", mediator = "M")@equations)
  skip_if_not_installed("lavaan")
  expect_null(extract_mediation(lavaan::sem(model, d), treatment = "X", mediator = "M")@equations)
})

test_that("the joint class without `data` stores the outcome frame, so every equation has data_rows", {
  d <- transform(eq_data(), X = as.numeric(X > 0))
  j <- extract_mediation(lm(M ~ X, d), model_y = lm(Y ~ X * M + M2, d), mediator_models = list(lm(M2 ~ X, d)),
                         treatment = "X", mediator = c("M", "M2"))
  for (e in j@equations) expect_identical(e$data_rows, seq_len(nrow(d)))
})

test_that("an object saved before the property existed still works", {
  old_names <- setdiff(names(MediationData@properties), "equations")
  old_class <- S7::new_class("MediationData", package = "medfit", properties = MediationData@properties[old_names])
  d <- eq_data()
  props <- S7::props(eq_extract(lm(M ~ X, d), lm(Y ~ X + M, d), data = d))
  old <- do.call(old_class, props[old_names])
  expect_false(S7::prop_exists(old, "equations"))
  expect_equal(as.numeric(nie(old)), props$a_path * props$b_path)
  expect_output(print(old), "MediationData")
})

test_that("the property defaults to NULL and its validator refuses a broken record", {
  for (cls in list(MediationData, InteractionMediationData, SerialMediationData, ParallelMediationData,
                   JointMediationData)) {
    # the two newer properties come after it
    newer <- c("residual_cov", "residual_params")
    expect_identical(utils::tail(setdiff(names(cls@properties), newer), 1L), "equations")
    expect_null(formals(cls)$equations)
  }
  d <- eq_data()
  x <- eq_extract(lm(M ~ X, d), lm(Y ~ X + M, d, weights = w), data = d)
  with_eq <- function(change) {
    eqs <- x@equations
    eqs <- change(eqs)
    S7::set_props(x, equations = eqs)
  }
  bad <- function(change, msg) expect_error(with_eq(change), msg)
  bad(function(e) list(), "equations must be NULL or a non-empty list")
  bad(function(e) unname(e), "unique, non-empty names")
  bad(function(e) stats::setNames(e, c("m", "m")), "unique, non-empty names")
  bad(function(e) {
    e$y$has_offset <- NULL
    e
  }, "lacks the field")
  bad(function(e) {
    e$y$weights <- e$y$weights[-1L]
    e
  }, "one value per fitted row")
  bad(function(e) {
    e$y$data_rows <- 1:3
    e
  }, "data_rows must have one value per fitted row")
  bad(function(e) {
    e$y$has_offset <- TRUE
    e$y$offset <- 1:3
    e
  }, "offset must have one value per fitted row")
  bad(function(e) {
    e$y$weighted <- FALSE
    e
  }, "weighted")
  bad(function(e) {
    e$y$has_offset <- "no"
    e
  }, "has_offset")

  # Every class runs the validator
  dx <- transform(d, X = as.numeric(X > 0))
  m <- lm(M ~ X, dx)
  m2 <- list(lm(M2 ~ X, dx))
  two <- function(y, ...) {
    extract_mediation(m, model_y = y, mediator_models = m2, treatment = "X", mediator = c("M", "M2"), data = dx, ...)
  }
  others <- list(eq_extract(m, lm(Y ~ X * M, dx), data = dx),
                 extract_mediation(m, model_y = lm(Y ~ X + M + M2, dx), mediator_models = list(lm(M2 ~ X + M, dx)),
                                   treatment = "X", mediator = c("M", "M2"), data = dx),
                 two(lm(Y ~ X + M + M2, dx), structure = "parallel"),
                 two(lm(Y ~ X * M + M2, dx)))
  classes <- list(InteractionMediationData, SerialMediationData, ParallelMediationData, JointMediationData)
  for (i in seq_along(others)) {
    expect_true(S7::S7_inherits(others[[i]], classes[[i]]))
    expect_error(S7::set_props(others[[i]], equations = list()), "equations must be NULL or a non-empty list")
  }

  # Copies that drop the data or the record stay valid
  expect_no_error(S7::set_props(x, data = NULL))
  expect_null(S7::set_props(x, equations = NULL)@equations)
})
