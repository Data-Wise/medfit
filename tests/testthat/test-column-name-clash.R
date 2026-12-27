# Coefficients of lm() and glm() fits are read by name. A factor `P` with level "1" gives the column `P1`, which can
# also be the name of a mediator; with a numeric `K2` next to a factor `K` two coefficients share a name. Joint
# effects: test-joint-covariate-coding.R.

cn_data <- function(n = 200) {
  withr::with_seed(8, {
    d <- data.frame(X = rep(0:1, length.out = n), K = factor(sample(0:2, n, TRUE)))
    d$K2 <- rnorm(n) + 0.5 * (d$K == 2)
    d$P1 <- 0.5 * d$X + 0.8 * (d$K == 1) + 0.3 * d$K2 + rnorm(n)
    d$P2 <- 0.3 * d$X + 0.5 * d$P1 - 0.6 * (d$K == 1) + rnorm(n)
    d$Y <- 0.3 * d$X + 0.4 * d$P1 + 0.3 * d$P2 + 0.3 * d$X * d$P1 + 0.5 * (d$K == 1) + rnorm(n)
    d$P <- d$K
    d$Z <- d$K2
    d
  })
}

# Every structure, with the covariate terms `covs` before or after the treatment
cn_fits <- function(covs, d, first = TRUE, fit = stats::lm) {
  f <- function(lhs, rhs) {
    fit(stats::as.formula(paste(lhs, "~", if (first) paste(covs, "+", rhs) else paste(rhs, "+", covs))), data = d)
  }
  one <- function(outcome) {
    extract_mediation(f("P1", "X"), model_y = f("Y", outcome), treatment = "X", mediator = "P1")
  }
  two <- function(m2, structure) {
    extract_mediation(f("P1", "X"), model_y = f("Y", "X + P1 + P2"), treatment = "X", mediator = c("P1", "P2"),
                      mediator_models = list(f("P2", m2)), structure = structure)
  }
  list(
    simple = function() one("X + P1"), interaction = function() one("X * P1"),
    serial = function() two("X + P1", "serial"), parallel = function() two("X", "parallel")
  )
}

test_that("a covariate column named like a mediator stops in every structure", {
  d <- cn_data()
  for (fit in list(stats::lm, stats::glm)) {
    for (first in c(TRUE, FALSE)) {
      calls <- cn_fits("P", d, first, fit)
      for (nm in names(calls)) {
        expect_error(calls[[nm]](), "covariate column named `P1`", info = nm)
      }
    }
  }
  # The same factor under another name works
  for (call in cn_fits("K", d)) expect_no_error(call())
  # ... and the treatment's name counts too
  names(d)[names(d) == "X"] <- "P2t"
  d$P2 <- NULL
  d$t <- factor(d$K, labels = c("a", "b", "c"))
  names(d)[names(d) == "P2t"] <- "tb"
  expect_error(
    extract_mediation(lm(P1 ~ t + tb, d), model_y = lm(Y ~ t + tb + P1, d), treatment = "tb", mediator = "P1"),
    "covariate column named `tb`"
  )
})

test_that("the treatment or a mediator may be named by its column", {
  d <- cn_data()
  d$arm <- factor(d$X, labels = c("A", "B"))
  d$armB <- d$X
  by_column <- function(outcome) {
    extract_mediation(lm(P1 ~ arm + K, d), model_y = lm(outcome, d), treatment = "armB", mediator = "P1")
  }
  plain <- cn_fits("K", d)$simple()
  expect_equal(as.numeric(nie(by_column(Y ~ arm + P1 + K))), as.numeric(nie(plain)), tolerance = 1e-12)
  # `armB` is a variable in one model and a column of `arm` in the other
  expect_error(by_column(Y ~ armB + P1 + K), "P1 model has a covariate column named `armB`")
  # Only the second mediator model has the column `P1`
  d$Q <- as.numeric(d$P)
  e <- d
  d$P <- d$Q
  expect_error(
    extract_mediation(lm(P1 ~ X + P, d), model_y = lm(Y ~ X + P1 + P2 + P, d), treatment = "X",
                      mediator = c("P1", "P2"), mediator_models = list(lm(P2 ~ X + P, e)), structure = "parallel"),
    "P2 model has a covariate column named `P1`"
  )
})

test_that("two covariate columns of one name stop only where the covariate means are used", {
  d <- cn_data()
  clash <- cn_fits("K + K2", d)
  plain <- cn_fits("K + Z", d)
  expect_error(clash$interaction(), "covariate column named `K2`")
  for (nm in c("simple", "serial", "parallel")) {
    a <- clash[[nm]]()
    b <- plain[[nm]]()
    expect_identical(as.numeric(nie(a)), as.numeric(nie(b)), info = nm)
    expect_identical(tidy(a)$std_error, tidy(b)$std_error, info = nm)
  }
})

test_that("fit_mediation() stops too, and fits without a model frame still work", {
  d <- cn_data()
  expect_error(
    fit_mediation(Y ~ P + X + P1, P1 ~ P + X, data = d, treatment = "X", mediator = "P1"), "covariate column named `P1`"
  )
  bare <- function(...) lm(..., data = d, model = FALSE)
  x <- extract_mediation(bare(P1 ~ X + K), model_y = bare(Y ~ X + P1 + K), treatment = "X", mediator = "P1")
  full <- cn_fits("K", d, first = FALSE)$simple()
  expect_equal(as.numeric(nie(x)), as.numeric(nie(full)), tolerance = 1e-12)
})
