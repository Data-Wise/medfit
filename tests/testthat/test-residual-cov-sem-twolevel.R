# Two-level fits with parallel mediators: a residual covariance left at 0 at one level or at both, named by level, with
# lines under their `level:`. No record.

skip_if_not_installed("lavaan")

rcs2_model <- function(within = "", between = "", mediators = c("M1", "M2")) {
  block <- paste0(
    paste0("  ", mediators, " ~ X\n", collapse = ""), "  Y ~ ", paste(mediators, collapse = " + "), " + X\n"
  )
  paste0("level: 1\n", block, within, "\nlevel: 2\n", block, between, "\n")
}

rcs2_data <- tlp_sim(J = 200L, n = 8L, seed = 3L)

rcs2_fit <- function(engine, model, data = rcs2_data) {
  suppressWarnings(suppressMessages(if (engine == "lavaan") {
    lavaan::sem(model, data = data, cluster = "id")
  } else {
    fit_sem(model, data, cluster = "id")
  }))
}

rcs2_ask <- function(fit, mediators = c("M1", "M2")) {
  rcs_signals(extract_mediation(fit, treatment = "X", mediator = mediators, outcome = "Y"))
}

# The lines of each block of the warning's advice, estimated first, under `level:` headers. lavaan's advice has them;
# the sem engine refuses a second header for a level, so its advice names the block in words.
rcs2_advised <- function(text) {
  parts <- strsplit(text, "\nTo state the zeros?, add:\n")[[1L]]
  blocks <- c(sub(".*(each line under its level|inside its existing `level:` blocks):\n", "", parts[1L]), parts[2L])
  vapply(blocks, function(block) {
    rows <- strsplit(block, "\n", fixed = TRUE)[[1L]]
    rows <- sub("^within block:$", "level: 1", sub("^between block:$", "level: 2", rows))
    paste(rows, collapse = "\n")
  }, "", USE.NAMES = FALSE)
}

# Paste the lines of one block under their levels
rcs2_add <- function(block, mediators = c("M1", "M2")) {
  rows <- strsplit(block, "\n", fixed = TRUE)[[1L]]
  level <- cumsum(grepl("^level: ", rows))
  at <- as.integer(sub("level: ", "", rows[grepl("^level: ", rows)]))
  of <- function(l) paste(rows[!grepl("^level: ", rows) & at[level] == l], collapse = "\n")
  rcs2_model(of(1L), of(2L), mediators)
}

test_that("a pair left out at one level or at both is named by level, and the lines fit and are silent", {
  row <- "  M1 ~~ M2"
  cases <- list(within = rcs2_model("", row), between = rcs2_model(row, ""), both = rcs2_model())
  said <- c(within = "M1 ~~ M2 at the within level, so their residual covariance is fixed at 0.",
            between = "M1 ~~ M2 at the between level, so their residual covariance is fixed at 0.",
            both = "M1 ~~ M2 at the within level, M1 ~~ M2 at the between level, so they are fixed at 0.")
  for (engine in c("lavaan", "sem")) {
    for (case in names(cases)) {
      info <- paste(engine, case)
      got <- rcs2_ask(rcs2_fit(engine, cases[[case]]))
      expect_length(got$warnings, 1L)
      expect_match(got$warnings, said[[case]], fixed = TRUE, info = info)
      expect_match(got$warnings, paste("The", if (engine == "lavaan") "lavaan" else "fit_sem()", "model"),
                   fixed = TRUE, info = info)
      expect_false(grepl("correlat", got$warnings), info = info)
      expect_null(if (S7::prop_exists(got$value, "residual_cov")) got$value@residual_cov)
      for (block in rcs2_advised(got$warnings)) {
        # the lines of the warning, with the row the case already had at the other level
        model <- rcs2_add(block)
        if (case == "within") model <- sub("\\nlevel: 2\\n(.*)\\n$", "\nlevel: 2\n\\1\nM1 ~~ M2\n", model)
        if (case == "between") model <- sub("\nlevel: 2\n", "\nM1 ~~ M2\nlevel: 2\n", model, fixed = TRUE)
        fixed <- rcs2_ask(rcs2_fit(engine, model))
        expect_length(fixed$warnings, 0L)
        expect_true(fixed$value@converged, info = paste(info, block))
      }
    }
    got <- rcs2_ask(rcs2_fit(engine, rcs2_model("  M1 ~~ M2", "  M1 ~~ 0*M2")))
    expect_length(got$warnings, 0L)
  }
})

test_that("the advice can be used as printed: lavaan takes the blocks, the sem engine offers no second header", {
  omitted <- rcs2_model()
  said <- rcs2_ask(rcs2_fit("lavaan", omitted))$warnings
  parts <- strsplit(said, "\nTo state the zeros?, add:\n")[[1L]]
  for (block in c(sub(".*each line under its level:\n", "", parts[1L]), parts[2L])) {
    got <- rcs2_ask(rcs2_fit("lavaan", paste0(omitted, block)))
    expect_length(got$warnings, 0L)
    expect_true(got$value@converged, info = block)
  }
  said <- rcs2_ask(rcs2_fit("sem", omitted))$warnings
  expect_false(any(grepl("^\\s*level:", strsplit(said, "\n", fixed = TRUE)[[1L]])))
  expect_match(said, "\nwithin block:\nM1 ~~ M2\nbetween block:\nM1 ~~ M2\n", fixed = TRUE)
})

test_that("with several pairs the sem engine's lines go into the blocks as printed", {
  three <- c("M1", "M2", "M3")
  data <- rcs2_data
  set.seed(11)
  data$M3 <- 0.4 * data$X + stats::rnorm(200)[match(data$id, unique(data$id))] + stats::rnorm(nrow(data))
  omitted <- rcs2_model(mediators = three)
  said <- rcs2_ask(rcs2_fit("sem", omitted, data), three)$warnings
  parts <- strsplit(said, "\nTo state the zeros, add:\n")[[1L]]
  for (advice in c(sub(".*`level:` blocks:\n", "", parts[1L]), parts[2L])) {
    rows <- strsplit(advice, "\n", fixed = TRUE)[[1L]]
    block <- cumsum(grepl(" block:$", rows))
    lines <- lapply(1:2, function(level) paste(rows[block == level & !grepl(" block:$", rows)], collapse = "\n"))
    expect_length(strsplit(lines[[1L]], "\n")[[1L]], 3L)
    got <- rcs2_ask(rcs2_fit("sem", rcs2_model(lines[[1L]], lines[[2L]], three), data), three)
    expect_length(got$warnings, 0L)
    expect_true(got$value@converged, info = advice)
  }
})

test_that("equality constraints of a two-level fit are read by level, and a factor covariate keeps its sample", {
  row <- "  M1 ~~ M2"
  free <- rcs2_model("  M1 ~~ r*M2\n  r == 0", row)
  tied <- sub("M1 ~ X", "M1 ~ a*X", rcs2_model("", row), fixed = TRUE)
  tied <- paste0(sub("(level: 2\n  M1 ~ )X", "\\1aB*X", tied), "  a == aB\n")
  for (engine in c("lavaan", "sem")) {
    expect_length(rcs2_ask(rcs2_fit(engine, free))$warnings, 0L)
    expect_match(rcs2_ask(rcs2_fit(engine, tied))$warnings, "M1 ~~ M2 at the within level, so", fixed = TRUE)
  }
  d <- rcs_data()
  set.seed(9)
  d$g <- factor(sample(c("a", "b", "c"), nrow(d), TRUE))
  fit <- suppressWarnings(fit_sem("M1 ~ X + g\nM2 ~ X + g\nY ~ X + g + M1 + M2\nM1 ~~ M2", d))
  plain <- stats::cor(stats::resid(stats::lm(M1 ~ X + g, d)), stats::resid(stats::lm(M2 ~ X + g, d)))
  expect_equal(rcs_extract(fit)@residual_cov$pairs$sample_correlation, plain, tolerance = 1e-10)
})

test_that("a between level that is not identified is not offered a line", {
  data <- tlp_sim(m2_between = FALSE, seed = 76L)
  fit <- rcs2_fit("lavaan", rcs2_model(), data)
  got <- rcs2_ask(fit)
  expect_length(got$warnings, 1L)
  expect_match(got$warnings, "at the within level", fixed = TRUE)
  expect_false(grepl("between level|level: 2", got$warnings))
})

test_that("bootstrap draws through twolevel_statistic() are silent", {
  fit <- rcs2_fit("lavaan", rcs2_model())
  statistic <- twolevel_statistic(fit, treatment = "X", mediator = c("M1", "M2"), outcome = "Y",
                                  level = "within")
  expect_length(rcs_signals(statistic(rcs2_data))$warnings, 0L)
})
