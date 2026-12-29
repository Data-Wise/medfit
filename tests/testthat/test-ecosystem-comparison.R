# Consistency guard for the probmed and RMediation comparison articles (D5): every row of each feature table has a
# probe that calls the dependent live, the status in the article equals the probe's, a planted edit is caught, and
# the numbers the prose quotes match a live computation. Skips when the vignettes or the dependent (at the
# version the article was checked against) are absent.

skip_on_cran() # Windows check time (0.21.3): runs in CI and the local full run

ec_text <- function(name) {
  p <- testthat::test_path("..", "..", "vignettes", "articles", name)
  testthat::skip_if(!file.exists(p), "vignettes are not available (installed or built package)")
  paste(readLines(p, warn = FALSE), collapse = "\n")
}

ec_rows <- function(txt) {
  lines <- strsplit(sub("(?s)^.*## Feature table", "", txt, perl = TRUE), "\n", fixed = TRUE)[[1]]
  lines <- lines[startsWith(lines, "|") & !grepl("^\\|[- |]+\\|$", lines)]
  cells <- lapply(strsplit(lines, "|", fixed = TRUE), function(x) trimws(x[-1]))
  cells <- cells[vapply(cells, length, 1L) == 4L]
  tab <- as.data.frame(do.call(rbind, cells), stringsAsFactors = FALSE)
  names(tab) <- c("feature", "medfit", "dependent", "status")
  tab[tab$feature != "Feature", ]
}

ec_works <- function(expr) {
  if (inherits(try(expr, silent = TRUE), "try-error")) "Unsupported" else "Supported"
}

ec_mismatch <- function(rows, probes) {
  out <- vapply(rows$feature, function(f) probes[[f]](), character(1))
  bad <- rows$status != out
  stats::setNames(out[bad], rows$feature[bad])
}

ec_none <- stats::setNames(character(), character())
ec_md <- function() medfit::mediation_demo

ec_objects <- function() {
  md <- ec_md()
  m1 <- stats::lm(mediator1 ~ treatment, md)
  list(
    simple = medfit::fit_mediation(outcome ~ treatment + mediator1, mediator1 ~ treatment, data = md,
                                   treatment = "treatment", mediator = "mediator1"),
    serial = medfit::extract_mediation(
      m1, model_y = stats::lm(outcome ~ mediator1 + mediator2 + treatment, md),
      mediator_models = list(stats::lm(mediator2 ~ treatment + mediator1, md)),
      treatment = "treatment", mediator = c("mediator1", "mediator2")
    ),
    parallel = medfit::extract_mediation(
      m1, model_y = stats::lm(outcome ~ mediator1 + mediator2 + treatment, md),
      mediator_models = list(stats::lm(mediator2 ~ treatment, md)),
      treatment = "treatment", mediator = c("mediator1", "mediator2"), structure = "parallel", data = md
    ),
    interaction = medfit::extract_mediation(
      m1, model_y = stats::lm(outcome ~ mediator1 * treatment, md),
      treatment = "treatment", mediator = "mediator1", data = md
    ),
    weighted = medfit::fit_mediation(outcome ~ treatment + mediator1, mediator1 ~ treatment, data = md,
                                     treatment = "treatment", mediator = "mediator1",
                                     weights = rep_len(c(1, 3), nrow(md)), se_type = "sandwich"),
    sem = medfit::fit_sem("mediator1 ~ a*treatment\noutcome ~ b*mediator1 + cp*treatment", md)
  )
}

# A later probmed runs too: a row or number it changes fails here and says the article needs an update.
skip_unless_probmed <- function() testthat::skip_if_not_installed("probmed", "0.7.3")

pm_probes <- function() {
  o <- ec_objects()
  ex <- function(f) medfit::extract_mediation(f, treatment = "treatment", mediator = "mediator1")
  pm <- function(x) suppressWarnings(probmed::pmed(x, n_boot = 50, seed = 1))
  list(
    "P_med from `MediationData`" = function() ec_works(pm(o$simple)),
    "P_med from a weighted Gaussian `MediationData`" = function() ec_works(pm(o$weighted)),
    "P_med from `ParallelMediationData`" = function() ec_works(pm(o$parallel)),
    "P_med from `SerialMediationData`" = function() ec_works(pm(o$serial)),
    "P_med from `InteractionMediationData`" = function() ec_works(pm(o$interaction)),
    "P_med from a `SEMFit` directly" = function() ec_works(pm(o$sem)),
    "P_med from a `SEMFit` after `extract_mediation()`" = function() ec_works(pm(ex(o$sem)))
  )
}

# The article describes this version. An older one, such as CRAN's 1.11.3, has no method for an interaction fit.
rm_article_version <- "1.13.0"

rm_rows <- function() {
  rows <- ec_rows(ec_text("rmediation-comparison.qmd"))
  if (utils::packageVersion("RMediation") < rm_article_version) {
    rows$status[rows$feature == "Interval from an `InteractionMediationData`"] <- "Unsupported"
  }
  rows
}

rm_probes <- function() {
  o <- ec_objects()
  ex <- function(f) medfit::extract_mediation(f, treatment = "treatment", mediator = "mediator1")
  md <- ec_md()
  list(
    "Interval for the NIE of a `MediationData`" = function() ec_works(RMediation::ci(o$simple)),
    "Interval for the NIE of a `SerialMediationData`" = function() ec_works(RMediation::ci(o$serial)),
    "Interval from a `ParallelMediationData`" = function() ec_works(RMediation::ci(o$parallel)),
    "Interval from an `InteractionMediationData`" = function() ec_works(RMediation::ci(o$interaction)),
    "Interval from a `SEMFit` directly" = function() ec_works(RMediation::ci(o$sem)),
    "Interval from a `SEMFit` after `extract_mediation()`" = function() ec_works(RMediation::ci(ex(o$sem))),
    "MBCO for a restricted and a full `SEMFit`" = function() {
      m <- "mediator1 ~ a*treatment\noutcome ~ b*mediator1 + cp*treatment"
      ec_works(RMediation::mbco(medfit::fit_sem(paste0(m, "\na == 0"), md), o$sem))
    },
    "Quantile of a product of two normals" = function() {
      ec_works(RMediation::qprodnormal(0.5, mu.x = 0.5, mu.y = 0.6, se.x = 0.1, se.y = 0.1))
    }
  )
}

test_that("probmed table: rows are exactly the probed features and statuses equal live calls", {
  skip_unless_probmed()
  rows <- ec_rows(ec_text("probmed-comparison.qmd"))
  expect_setequal(rows$feature, names(pm_probes()))
  expect_true(all(rows$status %in% c("Supported", "Partial", "Unsupported")))
  expect_identical(ec_mismatch(rows, pm_probes()), ec_none)
})

test_that("RMediation table: rows are exactly the probed features and statuses equal live calls", {
  skip_if_not_installed("RMediation", "1.11.1")
  rows <- rm_rows()
  expect_setequal(rows$feature, names(rm_probes()))
  expect_true(all(rows$status %in% c("Supported", "Partial", "Unsupported")))
  expect_identical(ec_mismatch(rows, rm_probes()), ec_none)
})

test_that("planted defect: flipping a status in either table is caught", {
  skip_unless_probmed()
  skip_if_not_installed("RMediation", "1.11.1")
  pr <- ec_rows(ec_text("probmed-comparison.qmd"))
  pr$status[pr$feature == "P_med from `SerialMediationData`"] <- "Supported"
  expect_named(ec_mismatch(pr, pm_probes()), "P_med from `SerialMediationData`")
  rr <- rm_rows()
  rr$status[rr$feature == "Interval from a `ParallelMediationData`"] <- "Supported"
  expect_named(ec_mismatch(rr, rm_probes()), "Interval from a `ParallelMediationData`")
})

test_that("the probmed article's numbers match a live fit", {
  skip_unless_probmed()
  txt <- ec_text("probmed-comparison.qmd")
  o <- ec_objects()
  expect_equal(round(as.numeric(medfit::nie(o$simple)), 3), 0.325)
  expect_equal(round(as.numeric(medfit::nde(o$simple)), 3), 0.041)
  p <- probmed::pmed(o$simple, n_boot = 500, seed = 1)
  expect_equal(round(p@estimate, 3), 0.569)
  expect_lt(max(abs(c(p@ci_lower, p@ci_upper) - c(0.536, 0.607))), 0.001)
  expect_equal(round(p@ie_estimate, 3), 0.329)
  for (frag in c("0.325", "0.041", "0.569", "0.536 to 0.607", "0.329")) {
    expect_true(grepl(frag, txt, fixed = TRUE), info = frag)
  }
})

test_that("the RMediation article's intervals and MBCO agreement match live calls", {
  skip_if_not_installed("RMediation", "1.11.1")
  txt <- ec_text("rmediation-comparison.qmd")
  o <- ec_objects()
  dop <- RMediation::ci(o$simple, type = "dop")
  expect_equal(round(dop$CI, 3), c(0.172, 0.488))
  delta <- suppressWarnings(stats::confint(o$simple, parm = "effects"))["nie", ]
  expect_equal(round(unname(delta), 3), c(0.168, 0.483))
  mc <- withr::with_seed(1L, RMediation::ci(o$simple, type = "MC", n.mc = 1e5))
  expect_lt(max(abs(mc$CI - dop$CI)), 0.003)
  m <- "mediator1 ~ a*treatment\noutcome ~ b*mediator1 + cp*treatment"
  md <- ec_md()
  pa <- RMediation::mbco(medfit::fit_sem(paste0(m, "\na == 0"), md), o$sem)$p_value
  pb <- RMediation::mbco(medfit::fit_sem(paste0(m, "\nb == 0"), md), o$sem)$p_value
  ps <- medfit::mbco_sem(o$sem, "a", "b")$p.value
  expect_equal(max(pa, pb), ps, tolerance = 1e-6)
  expect_equal(signif(ps, 3), 2.79e-05)
  for (frag in c("0.172 to 0.488", "0.168 to 0.483", "2.79e-05")) {
    expect_true(grepl(frag, txt, fixed = TRUE), info = frag)
  }
})

test_that("RMediation's effects of an interaction fit are medfit's", {
  skip_if_not_installed("RMediation", rm_article_version)
  txt <- ec_text("rmediation-comparison.qmd")
  expect_true(grepl(paste("RMediation", rm_article_version), txt, fixed = TRUE))
  x <- ec_objects()$interaction
  want <- list(nie = medfit::nie(x), pie = x@pie, nde = medfit::nde(x), total = medfit::te(x))
  for (effect in names(want)) {
    expect_true(grepl(paste0("`\"", effect, "\"`"), txt, fixed = TRUE), info = effect)
    r <- withr::with_seed(1L, RMediation::ci(x, effect = effect))
    expect_equal(r$Estimate, as.numeric(want[[effect]]), tolerance = 1e-8, info = effect)
    expect_true(r$CI[[1L]] < r$Estimate && r$Estimate < r$CI[[2L]], info = effect)
    expect_identical(r$type == "MC", effect %in% c("nde", "total"), info = effect)
  }
})

test_that("the probmed article's input rules match live calls", {
  skip_unless_probmed()
  md <- ec_md()
  m1 <- stats::lm(mediator1 ~ treatment, md)
  pm <- function(x) probmed::pmed(x, method = "plugin")
  # without `data =`: an interaction stops, parallel mediators warn
  int <- medfit::extract_mediation(m1, model_y = stats::lm(outcome ~ mediator1 * treatment, md),
                                   treatment = "treatment", mediator = "mediator1")
  expect_error(pm(int), "stored data lack the outcome")
  par <- medfit::extract_mediation(
    m1, model_y = stats::lm(outcome ~ mediator1 + mediator2 + treatment, md),
    mediator_models = list(stats::lm(mediator2 ~ treatment, md)),
    treatment = "treatment", mediator = c("mediator1", "mediator2"), structure = "parallel"
  )
  expect_warning(pm(par), "stored data lack the outcome")
  # a `fit_sem()` extract warns; one with a treatment-by-mediator product stops
  o <- ec_objects()
  expect_warning(pm(medfit::extract_mediation(o$sem, treatment = "treatment", mediator = "mediator1")), "not checked")
  model <- "mediator1 ~ treatment\noutcome ~ mediator1 + treatment + treatment:mediator1"
  prod <- suppressWarnings(medfit::fit_sem(model, md))
  prod <- medfit::extract_mediation(prod, treatment = "treatment", mediator = "mediator1")
  expect_error(pm(prod), "could not read the model coefficients of the interaction extract")
  # weights stop (from probmed 0.7.6 by medfit's record, before that at the unweighted refit), and an interaction with
  # sandwich standard errors stops
  expect_error(pm(o$weighted), "as medfit recorded|unweighted refit of the stored data does not reproduce it")
  robust <- medfit::fit_mediation(outcome ~ treatment * mediator1, mediator1 ~ treatment, data = md,
                                  treatment = "treatment", mediator = "mediator1", se_type = "sandwich")
  expect_error(pm(robust), "covariance")
})
