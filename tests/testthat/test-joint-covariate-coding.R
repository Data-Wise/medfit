# Joint effects when the mediator models code the same covariate differently (#833), column names that collide, and fits
# made with na.exclude (#834).

jc_data <- function(n = 240, seed = 833) {
  withr::with_seed(seed, {
    d <- data.frame(X = rep(0:1, length.out = n), G = factor(sample(letters[1:3], n, TRUE)), B = rbinom(n, 1, 0.4),
                    K = sample(1:3, n, TRUE), C = rnorm(n, 3), o = rnorm(n, 2))
    u <- rnorm(n)
    d$M1 <- 0.5 * d$X + 0.4 * (d$G == "b") + 0.5 * d$B + 0.3 * d$K + u + rnorm(n)
    d$M2 <- 0.3 * d$X + 0.9 * (d$G == "c") + 0.7 * d$B + 0.2 * d$M1 + u + rnorm(n)
    d$Y <- 0.3 * d$X + 0.4 * d$M1 + 0.3 * d$M2 + 0.3 * d$X * d$M1 + 0.4 * d$X * d$M2 + rnorm(n)
    d
  })
}

jc_extract <- function(mediators, outcome, ...) {
  extract_mediation(mediators[[1L]], model_y = outcome, treatment = "X", mediator = paste0("M", seq_along(mediators)),
                    mediator_models = mediators[-1L], ...)
}

# The NDE as the average over the fitted rows, from predict() only. `frames[[i]]` is the data of mediator model i.
jc_nde <- function(mediators, outcome, frames, d) {
  at0 <- d
  at0$X <- 0
  for (i in seq_along(mediators)) {
    f <- frames[[i]]
    f$X <- 0
    for (j in seq_len(i - 1L)) f[[paste0("M", j)]] <- at0[[paste0("M", j)]]
    at0[[paste0("M", i)]] <- unname(stats::predict(mediators[[i]], f))
  }
  at1 <- at0
  at1$X <- 1
  mean(stats::predict(outcome, at1) - stats::predict(outcome, at0))
}

jc_se <- function(x) tidy(x, type = "effects")$std_error

jc_warnings <- function(expr) {
  n <- 0L
  withCallingHandlers(expr, warning = function(w) {
    n <<- n + inherits(w, "medfit_warning_reference_mean_missing")
    invokeRestart("muffleWarning")
  })
  n
}

test_that("another coding of a factor changes neither the effects nor their standard errors", {
  d <- jc_data()
  coded <- function(contrast) list(G = contrast)
  second <- list(
    helmert = list(d, coded("contr.helmert")), sum = list(d, coded("contr.sum")),
    reference = list(transform(d, G = relevel(G, "c")), NULL),
    order = list(transform(d, G = factor(G, levels = c("b", "c", "a"))), NULL),
    ordered = list(transform(d, G = ordered(G)), NULL), character = list(transform(d, G = as.character(G)), NULL)
  )
  fy <- lm(Y ~ X * M1 + X * M2 + G, d)
  for (form in list(M2 ~ X + G, M2 ~ X + M1 + G)) {
    for (first in list(NULL, coded("contr.sum"))) {
      m1 <- lm(M1 ~ X + G, d, contrasts = first)
      m2 <- lm(form, d, contrasts = first)
      same <- jc_extract(list(m1, m2), fy)
      expect_equal(same@nde, jc_nde(list(m1, m2), fy, list(d, d), d), tolerance = 1e-10)
      for (nm in names(second)) {
        data2 <- second[[nm]][[1L]]
        m2 <- lm(form, data2, contrasts = second[[nm]][[2L]])
        x <- jc_extract(list(m1, m2), fy)
        info <- paste(nm, x@structure)
        expect_equal(decompose(x), decompose(same), tolerance = 1e-10, info = info)
        expect_equal(jc_se(x), jc_se(same), tolerance = 1e-10, info = info)
        expect_equal(unname(joint_effects(x)), unname(decompose(same)), tolerance = 1e-10, info = info)
        bare <- x
        bare@data <- NULL
        expect_identical(jc_se(bare), jc_se(x), info = info)
      }
    }
  }
})

test_that("a covariate of another type in the second model: predict() and a numerical derivative agree", {
  d <- jc_data()
  as_factor <- transform(d, K = factor(K))
  fy <- lm(Y ~ X * M1 + X * M2 + K + offset(0.1 * o), d)
  m <- list(lm(M1 ~ X + K + offset(0.3 * o), d), lm(M2 ~ X + M1 + K, as_factor))
  x <- jc_extract(m, fy)
  expect_equal(x@nde, jc_nde(m, fy, list(d, as_factor), d), tolerance = 1e-10)
  nde_at <- function(e) {
    m1 <- e[["m1_(Intercept)"]] + e[["m1_K"]] * mean(d$K) + 0.3 * mean(d$o)
    m2 <- e[["m2_(Intercept)"]] + e[["m2_M1"]] * m1 + e[["m2_K2"]] * mean(d$K == 2) + e[["m2_K3"]] * mean(d$K == 3)
    e[["y_X"]] + e[["y_X:M1"]] * m1 + e[["y_X:M2"]] * m2
  }
  est <- x@estimates
  g <- vapply(names(est), function(nm) {
    h <- replace(numeric(length(est)), match(nm, names(est)), 1e-5)
    (nde_at(est + h) - nde_at(est - h)) / 2e-5
  }, numeric(1))
  expect_equal(jc_se(x)[2L], sqrt(drop(g %*% x@vcov %*% g)), tolerance = 1e-7)

  as_logical <- transform(d, B = B == 1)
  fy <- lm(Y ~ X * M1 + X * M2 + B, d)
  m1 <- lm(M1 ~ X + B, d)
  x <- jc_extract(list(m1, lm(M2 ~ X + B, as_logical)), fy)
  same <- jc_extract(list(m1, lm(M2 ~ X + B, d)), fy)
  expect_equal(decompose(x), decompose(same), tolerance = 1e-10)
  expect_equal(jc_se(x), jc_se(same), tolerance = 1e-10)
})

test_that("the covariance between two mediator models with different codings is right", {
  d <- jc_data()
  m1 <- lm(M1 ~ X + G, d)
  m2 <- lm(M2 ~ X + G, transform(d, G = relevel(G, "c")))
  x <- jc_extract(list(m1, m2), lm(Y ~ X * M1 + X * M2 + G, d))
  a <- model.matrix(m1)
  b <- model.matrix(m2)
  s12 <- sum(resid(m1) * resid(m2)) / sqrt(df.residual(m1) * df.residual(m2))
  hand <- s12 * solve(crossprod(a)) %*% crossprod(a, b) %*% solve(crossprod(b))
  expect_equal(unname(x@vcov[paste0("m1_", colnames(a)), paste0("m2_", colnames(b))]), unname(hand), tolerance = 1e-10)
  expect_gt(max(abs(hand)), 1e-3)
})

test_that("three mediators with three codings", {
  d <- jc_data()
  d$M3 <- withr::with_seed(3, 0.2 * d$X + 0.5 * (d$G == "b") + 0.3 * d$M2 + rnorm(nrow(d)))
  frames <- list(d, transform(d, G = relevel(G, "b")), transform(d, G = relevel(G, "c")))
  m <- list(lm(M1 ~ X + G, frames[[1L]]), lm(M2 ~ X + M1 + G, frames[[2L]]), lm(M3 ~ X + M1 + M2 + G, frames[[3L]]))
  fy <- lm(Y ~ X * M1 + M2 + X * M3 + G, d)
  x <- jc_extract(m, fy)
  expect_equal(x@nde, jc_nde(m, fy, frames, d), tolerance = 1e-10)
  expect_equal(joint_effects(x)[["nde"]], x@nde, tolerance = 1e-12)
  expect_identical(lapply(x@equations[c("m1", "m2", "m3")], function(eq) names(eq$covariate_means)),
                   list(m1 = c("Gb", "Gc"), m2 = c("Ga", "Gc"), m3 = c("Ga", "Gb")))
  expect_null(x@equations$y$covariate_means)
})

test_that("an object without the recorded means: NA only where the coding matters", {
  d <- jc_data()
  other <- transform(d, G = relevel(G, "c"))
  old <- function(x) {
    x@equations <- NULL
    x
  }
  # The mediator without a product does not enter the NDE
  fits <- list(
    first = jc_extract(list(lm(M1 ~ X + G, d), lm(M2 ~ X + G, other)), lm(Y ~ X * M1 + M2 + G, d)),
    second = jc_extract(list(lm(M1 ~ X + G, other), lm(M2 ~ X + G, other)), lm(Y ~ X * M1 + M2 + G, d)),
    serial = jc_extract(list(lm(M1 ~ X + G, d), lm(M2 ~ X + M1 + G, other)), lm(Y ~ X * M1 + M2 + G, d))
  )
  for (nm in names(fits)) {
    x <- fits[[nm]]
    expect_no_warning(se <- jc_se(old(x)))
    expect_equal(se, jc_se(x), tolerance = 1e-12, info = nm)
    expect_equal(joint_effects(old(x)), joint_effects(x), tolerance = 1e-12, info = nm)
  }
  # M1 has no product, but M2, which has one, depends on it
  x <- jc_extract(list(lm(M1 ~ X + G, d), lm(M2 ~ X + M1 + G, d)), lm(Y ~ M1 + X * M2 + G, d))
  expect_no_warning(se <- jc_se(old(x)))
  expect_equal(se, jc_se(x), tolerance = 1e-12)
  expect_equal(joint_effects(old(x)), joint_effects(x), tolerance = 1e-12)
  # Here it does: directly, or because the mediator with the product depends on it
  need <- list(
    direct = jc_extract(list(lm(M1 ~ X + G, d), lm(M2 ~ X + G, other)), lm(Y ~ X * M1 + X * M2 + G, d)),
    upstream = jc_extract(list(lm(M1 ~ X + G, d), lm(M2 ~ X + M1 + G, other)), lm(Y ~ M1 + X * M2 + G, d))
  )
  for (nm in names(need)) {
    expect_identical(jc_warnings(se <- jc_se(old(need[[nm]]))), 1L, info = nm)
    expect_identical(is.na(se), c(FALSE, TRUE, FALSE, TRUE), info = nm)
  }
  # What an older version stored: the first model's means for both mediators, hence a wrong NDE
  x <- need$direct
  wrong <- old(x)
  gap <- x@theta3[["M2"]] * x@estimates[["m2_Ga"]] * mean(d$G == "a")
  S7::props(wrong) <- list(nde = x@nde - gap, total_effect = x@total_effect - gap)
  expect_identical(jc_warnings(je <- joint_effects(wrong)), 1L)
  expect_true(all(is.na(je[c("nde", "te")])))
  expect_warning(joint_effects(wrong), "extract", ignore.case = TRUE)
})

test_that("covariate columns named like the treatment, a mediator or another column stop", {
  d <- jc_data()
  d$M <- factor(d$K)
  expect_error(
    jc_extract(list(lm(M1 ~ X + M, d), lm(M2 ~ X + M, d)), lm(Y ~ X * M1 + X * M2 + M, d)), "column.*`M2`"
  )
  # Only the second mediator model has the column
  e <- d
  names(e)[names(e) == "M1"] <- "Gb"
  sums <- list(G = "contr.sum")
  expect_error(extract_mediation(
    lm(Gb ~ X + G, e, contrasts = sums), model_y = lm(Y ~ X * Gb + X * M2 + G, e, contrasts = sums), treatment = "X",
    mediator = c("Gb", "M2"), mediator_models = list(lm(M2 ~ X + G, e))
  ), "column.*`Gb`")
  d$Kf <- factor(d$K)
  d$Kf2 <- d$C
  expect_error(
    jc_extract(list(lm(M1 ~ X + Kf + Kf2, d), lm(M2 ~ X + Kf + Kf2, d)), lm(Y ~ X * M1 + X * M2 + Kf + Kf2, d)),
    "column.*`Kf2`"
  )
  # Names that only look alike are fine
  d <- jc_data()
  d$m1_z <- d$C
  d$y_z <- d$o
  d$M10 <- d$B
  m <- list(lm(M1 ~ X + m1_z + y_z + M10, d), lm(M2 ~ X + M1 + m1_z + y_z + M10, d))
  fy <- lm(Y ~ X * M1 + X * M2 + m1_z + y_z + M10, d)
  x <- jc_extract(m, fy)
  expect_equal(x@nde, jc_nde(m, fy, list(d, d), d), tolerance = 1e-10)
})

test_that("fits made with na.exclude and dropped rows work (#834)", {
  d <- jc_data()
  d$C[3L] <- NA
  d$one <- 1
  d$two <- 2
  fits <- list(
    glm = function(f, na) glm(f, data = d, na.action = na), lm = function(f, na) lm(f, d, na.action = na),
    weights = function(f, na) do.call(lm, list(f, quote(d), weights = quote(one), na.action = na))
  )
  joint <- function(fit, na) {
    jc_extract(list(fit(M1 ~ X + C, na), fit(M2 ~ X + C, na)), fit(Y ~ X * M1 + M2 + C, na))
  }
  want <- joint(fits$lm, na.omit)
  for (nm in names(fits)) {
    x <- joint(fits[[nm]], na.exclude)
    expect_equal(decompose(x), decompose(want), tolerance = 1e-12, info = nm)
    expect_equal(jc_se(x), jc_se(want), tolerance = 1e-10, info = nm)
    expect_identical(x@n_obs, 239L, info = nm)
  }
  weighted <- function(f, na) do.call(glm, list(f, data = quote(d), weights = quote(two), na.action = na))
  expect_error(joint(weighted, na.exclude), "weighted")
})
