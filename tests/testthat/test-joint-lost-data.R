# Joint effects when `@data` was removed or replaced (#828): the covariate means and mean offsets come from
# `@equations`, and without them the NDE and the total effect are NA with a warning, never at other means.

jl_missing <- "medfit_warning_reference_mean_missing"

jl_data <- function(n = 200, seed = 828) {
  withr::with_seed(seed, {
    d <- data.frame(X = rep(0:1, length.out = n), C = rnorm(n, 3), o = rnorm(n, 2),
                    G = factor(sample(letters[1:3], n, TRUE)))
    d$M1 <- 0.5 * d$X + 0.4 * d$C + rnorm(n)
    d$M2 <- 0.3 * d$X + 0.3 * d$C + 0.2 * d$M1 + rnorm(n)
    d$Y <- 0.3 * d$X + 0.4 * d$M1 + 0.3 * d$M2 + 0.3 * d$X * d$M1 + 0.2 * d$C + rnorm(n)
    d
  })
}

jl_fit <- function(d, serial = FALSE, both = FALSE, covs = "+ C", offset = FALSE, m_star = 0) {
  off <- if (offset) "+ offset(o)" else ""
  fit <- function(...) stats::lm(stats::as.formula(paste(...)), d)
  extract_mediation(
    fit("M1 ~ X", covs, off), model_y = fit("Y ~ X * M1 +", if (both) "X * M2" else "M2", covs),
    treatment = "X", mediator = c("M1", "M2"),
    mediator_models = list(fit("M2 ~ X", if (serial) "+ M1", covs)), m_star = m_star
  )
}

jl_with <- function(x, data) {
  x@data <- data
  x
}

# An object made by medfit 0.28.0 or earlier: the records lack the covariate means
jl_old <- function(x) {
  eqs <- x@equations
  for (key in names(eqs)) eqs[[key]]$covariate_means <- NULL
  x@equations <- eqs
  x
}

# An object saved by medfit 0.26.0 or earlier: its class has no `equations` property
jl_no_property <- function(x) {
  key <- intersect(c("_S7_class", "S7_class"), names(attributes(x)))[1L]  # S7 1.0.0 renamed the attribute, and
  class <- S7::S7_class(x)                                                # 1.0.1 keeps a reference to the class in it
  attr(class, "properties") <- attr(class, "properties")[names(attr(class, "properties")) != "equations"]
  attr(x, "equations") <- NULL
  attr(x, key) <- class
  x
}

# Every number that needs the means, by each route
jl_numbers <- function(x) {
  list(se = tidy(x, type = "effects")$std_error, ci = suppressWarnings(confint(x, parm = "effects")),
       summary = summary(x)$effects, effects = joint_effects(x))
}

# The warnings of class `jl_missing` that `expr` gives; other warnings are ignored
jl_count <- function(expr) {
  n <- 0L
  withCallingHandlers(expr, warning = function(w) {
    n <<- n + inherits(w, jl_missing)
    invokeRestart("muffleWarning")
  })
  n
}

expect_jl_lost <- function(y, x) {
  need <- c("nde", "te")
  testthat::expect_identical(jl_count(td <- tidy(y, type = "effects")), 1L)
  testthat::expect_identical(jl_count(ci <- confint(y, parm = "effects")), 1L)
  testthat::expect_identical(jl_count(sm <- summary(y)), 1L)
  testthat::expect_identical(jl_count(je <- joint_effects(y)), 1L)
  full <- jl_numbers(x)
  testthat::expect_identical(is.na(td$std_error), td$term %in% need)
  testthat::expect_identical(td$std_error[!td$term %in% need], full$se[!td$term %in% need])
  testthat::expect_true(all(is.na(ci[need, ])))
  testthat::expect_identical(ci[c("cde", "nie"), ], full$ci[c("cde", "nie"), ])
  testthat::expect_true(all(is.na(sm$effects[c("NDE", "Total"), "std_error"])))
  testthat::expect_true(all(is.na(je[need])))
  testthat::expect_identical(je[c("cde", "nie")], full$effects[c("cde", "nie")])
}

test_that("removed or replaced data change no number", {
  d <- jl_data()
  fits <- list(
    parallel = jl_fit(d), serial = jl_fit(d, serial = TRUE), both = jl_fit(d, serial = TRUE, both = TRUE),
    offset = jl_fit(d, serial = TRUE, both = TRUE, offset = TRUE), offset_only = jl_fit(d, covs = "", offset = TRUE),
    factor = jl_fit(d, covs = "+ C + G"), poly = jl_fit(d, covs = "+ poly(C, 2)"), plain = jl_fit(d, covs = "")
  )
  for (nm in names(fits)) {
    x <- fits[[nm]]
    expect_no_warning(full <- jl_numbers(x))
    expect_true(all(is.finite(full$se)), info = nm)
    # The NDE and its standard error are right to begin with
    expect_equal(full$effects[["nde"]], x@nde, tolerance = 1e-12, info = nm)
    others <- list(removed = NULL, shifted = transform(d, C = C + 5), subset = d[1:50, ], raw = d, lacking = d["X"],
                   other_fit = fits$offset@data)
    for (o in names(others)) {
      expect_no_warning(got <- jl_numbers(jl_with(x, others[[o]])))
      expect_identical(got, full, info = paste(nm, o))
    }
  }
})

test_that("the standard error of the NDE agrees with a numerical derivative at the fitted design's means", {
  d <- jl_data()
  x <- jl_with(jl_fit(d, serial = TRUE, both = TRUE, covs = "+ C + G", offset = TRUE), NULL)
  est <- x@estimates
  z <- colMeans(cbind(1, d$C, d$G == "b", d$G == "c"))
  nde_at <- function(e) {
    at <- function(m) sum(e[paste0(m, c("(Intercept)", "C", "Gb", "Gc"))] * z)
    m1 <- at("m1_") + mean(d$o)
    m2 <- at("m2_") + e[["m2_M1"]] * m1
    e[["y_X"]] + e[["y_X:M1"]] * m1 + e[["y_X:M2"]] * m2
  }
  g <- vapply(names(est), function(nm) {
    h <- replace(numeric(length(est)), match(nm, names(est)), 1e-5)
    (nde_at(est + h) - nde_at(est - h)) / 2e-5
  }, numeric(1))
  expect_equal(nde_at(est), x@nde, tolerance = 1e-12)
  expect_equal(tidy(x, type = "effects")$std_error[2], sqrt(drop(g %*% x@vcov %*% g)), tolerance = 1e-7)
})

test_that("three mediators and mediators residualized on a covariate", {
  d <- jl_data()
  d$M3 <- withr::with_seed(3, 0.2 * d$X + 0.5 * d$C + rnorm(nrow(d)))
  x <- extract_mediation(
    lm(M1 ~ X + C, d), model_y = lm(Y ~ X * M1 + M2 + X * M3 + C, d), treatment = "X", mediator = c("M1", "M2", "M3"),
    mediator_models = list(lm(M2 ~ X + M1 + C, d), lm(M3 ~ X + M2 + C, d))
  )
  expect_identical(jl_numbers(jl_with(x, transform(d, C = C + 5))), jl_numbers(x))

  # Other means give the same NDE here but not the same standard error, so comparing the NDE is not enough
  d$C <- rep(c(2, 2, 4, 4), length.out = nrow(d))
  d$M1 <- unname(resid(lm(M1 ~ C, d)))
  d$M2 <- unname(resid(lm(M2 ~ C, d)))
  x <- jl_fit(d)
  y <- jl_with(x, transform(d, C = C + 5))
  expect_identical(jl_numbers(y), jl_numbers(x))
})

test_that("edited estimates and a bootstrap keep working", {
  d <- jl_data()
  x <- jl_fit(d, serial = TRUE)
  t <- x@estimates * 1.01
  edited <- function(object) {
    object@estimates <- t
    joint_effects(object)
  }
  expect_no_warning(got <- edited(x))
  expect_identical(got, joint_effects(x, t))
  expect_identical(edited(jl_with(x, NULL)), got)
  boot <- function(object) {
    b <- bootstrap_mediation(function(t) joint_effects(object, t)[["nde"]], method = "parametric",
                             mediation_data = object, n_boot = 200, seed = 1)
    c(b@estimate, b@ci_lower, b@ci_upper)
  }
  expect_identical(suppressWarnings(boot(jl_with(x, transform(d, C = C + 5)))), suppressWarnings(boot(x)))
})

test_that("without the recorded means, the data must give the object's own NDE", {
  d <- jl_data()
  for (serial in c(FALSE, TRUE)) {
    x <- jl_fit(d, serial = serial, both = TRUE, offset = serial)
    full <- jl_numbers(x)
    for (clear in c(FALSE, TRUE)) {
      old <- jl_old(x)
      if (clear) old@equations <- NULL
      expect_no_warning(got <- jl_numbers(old))
      expect_identical(got, full)
      expect_jl_lost(jl_with(old, NULL), x)
      expect_jl_lost(jl_with(old, transform(d, C = C + 0.1)), x)
      expect_jl_lost(jl_with(old, d["X"]), x)
    }
  }
  # Raw data with the fitted rows give the means of a numeric covariate
  x <- jl_fit(d)
  expect_no_warning(got <- jl_numbers(jl_with(jl_old(x), d)))
  expect_equal(got, jl_numbers(x), tolerance = 1e-12)
  # A lost offset, without covariates
  x <- jl_fit(d, covs = "", offset = TRUE)
  expect_jl_lost(jl_with(jl_old(x), d), x)
  expect_no_warning(got <- jl_numbers(jl_with(jl_old(x), NULL)))
  expect_equal(got, jl_numbers(x), tolerance = 1e-12)
})

test_that("objects saved before `equations` existed still work", {
  d <- jl_data()
  for (x in list(jl_fit(d, serial = TRUE), jl_fit(d, covs = "", offset = TRUE), jl_fit(d, covs = ""))) {
    old <- jl_no_property(x)
    expect_error(old@equations, "[Pp]roperty")
    expect_no_warning(got <- jl_numbers(old))
    expect_identical(got, jl_numbers(x))
  }
  expect_jl_lost(jl_no_property(jl_with(jl_fit(d), NULL)), jl_fit(d))

  # One mediator with a product, with and without covariates
  for (covs in c("+ C", "")) {
    fit <- function(lhs) lm(as.formula(paste(lhs, covs)), d)
    x <- extract_mediation(fit("M1 ~ X"), model_y = fit("Y ~ X * M1"), treatment = "X", mediator = "M1")
    old <- jl_no_property(x)
    expect_error(old@equations, "[Pp]roperty")
    expect_no_warning(got <- tidy(old))
    expect_identical(got, tidy(x))
  }
})

test_that("the comparison follows the scale of the terms", {
  d <- jl_data()
  for (k in c(1e-9, 1, 1e9)) {
    e <- transform(d, M1 = k * M1, Y = Y / k, C = C + 1e5)
    # One m_star for two mediators of very different scale: the CDE is huge, the NDE is not
    x <- jl_old(jl_fit(e, both = TRUE, m_star = 1e3 * k))
    expect_no_warning(se <- tidy(x, type = "effects")$std_error)
    expect_true(all(is.finite(se)), info = as.character(k))
    expect_identical(jl_count(joint_effects(jl_with(x, transform(e, C = C + 0.5)))), 1L, info = as.character(k))
  }
  # A tiny product next to a large direct effect
  d$Y <- 1e3 * d$X + d$M1 + 1e-6 * d$X * d$M1 + 1e-7 * d$o
  x <- jl_old(jl_fit(d))
  expect_no_warning(joint_effects(x))
  expect_identical(jl_count(joint_effects(jl_with(x, transform(d, C = C + 5)))), 1L)
})

test_that("nothing is needed without covariates and offsets, or without a product", {
  d <- jl_data()
  x <- jl_fit(d, covs = "")
  bare <- jl_with(x, NULL)
  bare@equations <- NULL
  expect_no_warning(got <- jl_numbers(bare))
  expect_identical(got, jl_numbers(x))
  # An edited NDE is no sign of lost means here
  S7::props(bare) <- list(nde = x@nde + 1, total_effect = x@total_effect + 1)
  expect_no_warning(se <- tidy(bare, type = "effects")$std_error)
  expect_identical(se, tidy(x, type = "effects")$std_error)

  x <- jl_with(jl_old(jl_fit(d)), NULL)
  est <- x@estimates[!grepl("theta3_M1|y_X:M1", names(x@estimates))]
  nie <- sum(x@b_paths * x@a_total)
  S7::props(x) <- list(interactions = character(0), theta3 = stats::setNames(numeric(0), character(0)),
                       m_star = stats::setNames(numeric(0), character(0)), estimates = est,
                       vcov = x@vcov[names(est), names(est)], nde = x@c_prime, cde = x@c_prime,
                       nie = nie, total_effect = x@c_prime + nie)
  expect_no_warning(je <- joint_effects(x))
  expect_identical(je[["nde"]], x@c_prime)
  expect_no_warning(se <- tidy(x, type = "effects")$std_error)
  expect_true(all(is.finite(se)))
})

test_that("an unknown offset counts as lost", {
  x <- jl_fit(jl_data())
  y <- x
  eqs <- y@equations
  eqs$m2$has_offset <- NA
  y@equations <- eqs
  expect_jl_lost(y, x)
})

test_that("pooled-like effects give NA, and a bootstrap says why", {
  d <- jl_data()
  x <- jl_fit(d)
  y <- x
  S7::props(y) <- list(nde = x@nde + 0.01, total_effect = x@total_effect + 0.01, equations = NULL)
  expect_jl_lost(y, x)
  y@data <- NULL
  expect_jl_lost(y, x)
  boot <- function(what) {
    bootstrap_mediation(function(t) joint_effects(y, t)[[what]], method = "parametric", mediation_data = y,
                        n_boot = 50, seed = 1)
  }
  expect_gt(jl_count(nie <- boot("nie")), 0L)
  expect_identical(nie@estimate, joint_effects(x)[["nie"]])
  expect_gt(jl_count(expect_error(boot("nde"))), 0L)
})

test_that("the warning says what is NA", {
  y <- jl_with(jl_old(jl_fit(jl_data())), NULL)
  message_of <- function(expr) conditionMessage(expect_warning(expr, class = jl_missing))
  start <- "^The mean of the mediator without treatment cannot be rebuilt"
  se <- message_of(tidy(y, type = "effects"))
  expect_match(se, start)
  expect_match(se, "so the standard errors of the NDE and the total effect are NA", fixed = TRUE)
  effects <- message_of(joint_effects(y))
  expect_match(effects, start)
  expect_match(effects, "so the NDE and the total effect are NA", fixed = TRUE)
})

test_that("the record holds the means of the fit, and the validator checks them", {
  d <- jl_data()
  x <- jl_fit(d, covs = "+ C + G")
  expect_identical(x@equations$m1$covariate_means, colMeans(model.matrix(~ X + C + G, d))[c("C", "Gb", "Gc")])
  expect_identical(x@equations$m2$covariate_means, x@equations$m1$covariate_means)
  expect_null(x@equations$y$covariate_means)
  plain <- jl_fit(d, covs = "")
  expect_length(plain@equations$m1$covariate_means, 0L)
  set <- function(value) {
    eqs <- x@equations
    eqs$m1$covariate_means <- value
    x@equations <- eqs
  }
  for (bad in list("a", c(1, 2, 3), c(C = NA_real_), c(C = Inf))) expect_error(set(bad), "covariate_means")
})
