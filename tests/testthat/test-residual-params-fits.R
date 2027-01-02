# The residual_params record (R/residual-params.R) of 159 extracts against answers written by hand, the programs'
# own tables and matrices, lm() residuals and refits on other data; and the planted defects that these must catch.
skip_unless_local()
skip_if_not_installed("lavaan")

test_that("the record is right for every model, program and scale", {
  cases <- rsp_cases()
  for (name in names(cases)) {
    case <- cases[[name]]
    for (engine in case$engine) {
      for (standardized in c(FALSE, if (case$std && engine == "lavaan") TRUE)) {
        expect_identical(rsp_problems(name, case, engine, standardized), character(),
                         info = paste(name, engine, standardized))
      }
    }
  }
})

test_that("every planted defect is caught in the model that shows it", {
  skip_on_covr()
  cases <- rsp_cases()
  record <- ".sem_residual_params"
  value <- "param_table[[column]][find(param_table)]"
  # function, code, wrong code, model, program, standardized, what is found wrong
  defects <- list(
    `position by name` = list(record, "acc$position()", "match(paste0(tab$lhs, tab$op, tab$rhs), names(acc$coef()))",
                              "label", "lavaan", FALSE, "position NA"),
    `position is the free index` = list(".sem_accessors_lavaan", "cumsum(free)", "pairs$free",
                                        "path_simple", "lavaan", FALSE, "estimate"),
    `standardized position in table order` = list(".lavaan_standardized", "match(seq_len(nrow(pt)), rows)",
                                                  "match(seq_len(nrow(pt)), sort(rows))",
                                                  "shared_simple", "lavaan", TRUE, "estimate"),
    `FIML positions not mapped` = list(".residual_params_at",
                                       "match(record$table$position, source, incomparables = NA)",
                                       "record$table$position", "fiml_one_label", "sem", FALSE, "position NA"),
    `no position, matched to an absent path` = list(".residual_params_at", ", incomparables = NA", "",
                                                    "fiml_par_no_direct", "sem", FALSE, "position NA"),
    `FIML labels taken for path names` = list(
      ".residual_params_at", "source, incomparables",
      "replace(source, names(source) %in% c(\"m_X\", \"y_M1\", \"y_X\"), NA), incomparables",
      "fiml_par", "sem", FALSE, "position NA"
    ),
    `pair looked up in one order` = list(record,
                                         "ifelse(is.na(at), match(paste(rows$rhs, \"~~\", rows$lhs), written), at)",
                                         "at", "par_cov_reversed", "sem", FALSE, "status"),
    `the number that a constraint states` = list(record, value, "row$est", "missed_bounds", "lavaan", FALSE, "value"),
    `raw value in a standardized extract` = list(record, value, "row$fit", "plain", "lavaan", TRUE, "value"),
    `ordered outcome called fixed` = list(record, "\"derived\"", "\"fixed\"", "ordered_y", "lavaan", FALSE, "status"),
    `correlation structure called fixed` = list(".lavaan_derived", "isTRUE(options$correlation)", "FALSE",
                                                "correlation", "lavaan", FALSE, "status"),
    `tied from labels only` = list(".sem_hold", "c(FALSE, held$tied)[table$free + 1L]", "FALSE",
                                   "multiple", "lavaan", FALSE, "tied"),
    `held shared variance called tied` = list(".sem_hold", "!table$held & ", "", "held_shared", "sem", FALSE, "tied"),
    `constraint not folded` = list(".sem_held", ".sem_expr_fold(e)", "e", "folded", "lavaan", FALSE, "tied"),
    `bound at 0 without the spread` = list(record, "acc$spread()", "numeric()",
                                           "par_cov_bound_0", "sem", FALSE, "status"),
    `correlation structure, spread in units of the data` = list(
      ".sem_accessors_lavaan", "v[] <- 1", "v", "correlation_bound", "lavaan", FALSE, "status"
    ),
    `no latent` = list(record, ".sem_latent_adds(tab, vars, causes)[cbind(rows$lhs, rows$rhs)]", "FALSE",
                       "cause", "lavaan", FALSE, "latent"),
    `no rows with the outcome` = list(".residual_param_rows",
                                      "rhs = c(vars, pairs[2L, ], rep(outcome, length(mediators)))",
                                      "rhs = c(vars, pairs[2L, ], mediators)", "with_outcome", "lavaan", FALSE, "rows"),
    `record needs the raw data` = list(".sem_accessors_lavaan", "diag(lavaan::lavInspect(object, \"cov.all\"))",
                                       "diag(stats::cov(lavaan::lavInspect(object, \"data\")))",
                                       "sample_cov", "lavaan", FALSE, "error")
  )
  for (what in names(defects)) {
    d <- defects[[what]]
    found <- with_mocked_bindings(
      tryCatch(rsp_problems(d[[4L]], cases[[d[[4L]]]], d[[5L]], d[[6L]]), error = function(e) "error"),
      !!d[[1L]] := rsp_mutant(d[[1L]], d[[2L]], d[[3L]])
    )
    expect_true(d[[7L]] %in% found, info = paste(what, "- found:", paste(found, collapse = ", ")))
  }
})

test_that("the values are those of the lm() residuals, raw and standardized", {
  d <- rsp_data(3)
  case <- rsp_cases()$par_cov
  residual <- function(formula) stats::residuals(stats::lm(formula, d))
  r <- cbind(residual(M1 ~ X), residual(M2 ~ X), residual(Y ~ M1 + M2 + X))
  v <- crossprod(r) / nrow(d)
  total <- apply(d[c("M1", "M2", "Y")], 2L, function(z) mean((z - mean(z))^2))
  raw <- rsp_extract(case, lavaan::sem(case$model, d))@residual_params$table
  expect_equal(raw$value[1:4], c(diag(v), v[1L, 2L]), tolerance = 1e-5)
  std <- rsp_extract(case, lavaan::sem(case$model, d), list(standardized = TRUE))@residual_params$table
  expect_equal(std$value[1:3], unname(diag(v) / total), tolerance = 1e-5)
  # rule 5: the standardized value of a pair is a correlation, and times both residual SDs the covariance
  expect_equal(std$value[4L], stats::cov2cor(v)[1L, 2L], tolerance = 1e-5)
  expect_equal(std$value[4L] * sqrt(std$value[1L] * std$value[2L]), v[1L, 2L] / sqrt(total[[1L]] * total[[2L]]),
               tolerance = 1e-5)
})

test_that("the record does not depend on the units, nor on the order of the mediators", {
  cases <- rsp_cases()
  columns <- c("lhs", "rhs", "position", "status", "tied", "latent")
  for (name in c("plain", "label", "par_cov", "par_cov_bound_0", "latent_at_0", "cause", "serial")) {
    for (engine in cases[[name]]$engine) {
      tables <- lapply(c(1, 0.01, 50), function(u) {
        d <- rsp_data()
        y <- grep("^[MSYfgh][1-3SF]?$", names(d), value = TRUE)
        d[y] <- d[y] * u
        fitter <- if (engine == "lavaan") lavaan::sem else fit_sem
        rsp_extract(cases[[name]], rsp_quiet(fitter(cases[[name]]$model, d)))@residual_params$table[columns]
      })
      expect_identical(tables[[2L]], tables[[1L]], info = paste(name, engine))
      expect_identical(tables[[3L]], tables[[1L]], info = paste(name, engine))
    }
  }
  case <- cases$par3_mixed
  fit <- rsp_fit("par3_mixed", case, "lavaan")
  case$mediators <- c("M3", "M1", "M2")
  x <- rsp_extract(case, fit)
  expect_identical(x@residual_params$table$lhs[5:7], x@residual_cov$pairs$m1)
  expect_identical(x@residual_params$table$rhs[5:7], x@residual_cov$pairs$m2)
  expect_identical(x@residual_params$table$status, c("free", "free", "fixed", "free", "fixed", "fixed", "free",
                                                     "fixed", "fixed", "fixed"))
})

test_that("a tied variance that an active bound or a nonlinear constraint stops reads \"free\" (stated limits)", {
  d <- rsp_data()
  status <- function(rows) {
    fit <- rsp_quiet(lavaan::sem(paste0(rsp_one, "M1 ~~ v*M1\nY ~~ w*Y\n", rows), d))
    rsp_quiet(extract_mediation(fit, treatment = "X", mediator = "M1"))@residual_params$table$status[1:2]
  }
  expect_identical(status("v == w\nw > 3"), c("free", "bound"))
  expect_identical(status("v == 2\nv*w == 2"), c("constrained", "free"))
  expect_identical(status("v > 1.5*w"), c("free", "free"))
})

test_that("a label on another parameter that takes a path's second name stops a standardized extract as a raw one", {
  d <- rsp_data()
  extract <- function(model, standardized, ...) {
    extract_mediation(rsp_quiet(lavaan::sem(model, d, ...)), treatment = "X", mediator = "M1",
                      standardized = standardized)
  }
  clashes <- c("M1 ~ X + m_X*C\nY ~ M1 + X", "M1 ~ X + y_X*C\nY ~ M1 + X", "M1 ~ X + C\nY ~ m_X*M1 + X",
               "M1 ~ X + C\nY ~ M1 + X\nY ~~ y_M1*Y")
  for (model in clashes) {
    for (standardized in c(FALSE, TRUE)) {
      expect_error(extract(model, standardized), "already has a parameter named", info = model)
    }
  }
  # on its own path the name is right, and the standardized extract gets no other second names
  own <- extract("M1 ~ m_X*X + C\nY ~ M1 + X", TRUE)
  expect_identical(own@estimates[["m_X"]], own@a_path)
  expect_false(any(c("y_M1", "y_X") %in% names(own@estimates)))
  # a raw extract of an ordered outcome has no second names and runs, so the standardized one runs too
  for (standardized in c(FALSE, TRUE)) {
    expect_no_error(extract("M1 ~ X + m_X*C\nYo ~ M1 + X", standardized, ordered = "Yo"))
  }
  # two variances with that label: the standardized extract has no entry of that name
  two <- "M1 ~ X + C\nY ~ M1 + X\nM1 ~~ m_X*M1\nY ~~ m_X*Y"
  expect_error(extract(two, FALSE), "already has a parameter named")
  expect_false("m_X" %in% names(extract(two, TRUE)@estimates))
  # planted defect: without the names the clash passes
  local_mocked_bindings(.lavaan_probmed_alias_names = function(...) character())
  expect_no_error(extract(clashes[1L], TRUE))
})

test_that("names that are not in the model give no record, and an outcome of two names keeps its message", {
  d <- rsp_data()
  fit <- rsp_quiet(lavaan::sem("M1 ~ a*X\nY ~ b*M1 + cp*X", d))
  for (standardized in c(FALSE, TRUE)) {
    x <- extract_mediation(fit, treatment = "x", mediator = "med", outcome = "out", standardized = standardized)
    expect_null(x@residual_params)
  }
  x <- extract_mediation(fit, treatment = "X", mediator = "M1")
  expect_error(x@outcome <- c("Y", "Z"), "outcome must be")
})

test_that("the variance of an ordered mediator with exogenous predictors is 1 only as the help says", {
  d <- rsp_data()
  model <- "M1o ~ X\nY ~ M1o + X"
  value <- function(conditional, standardized) {
    fit <- rsp_quiet(lavaan::sem(model, d, ordered = "M1o", conditional.x = conditional))
    extract_mediation(fit, treatment = "X", mediator = "M1o", outcome = "Y",
                      standardized = standardized)@residual_params$table[1L, c("status", "value")]
  }
  expect_identical(value(TRUE, FALSE), data.frame(status = "derived", value = 1))
  expect_lt(value(FALSE, FALSE)$value, 0.99)
  expect_lt(value(TRUE, TRUE)$value, 0.99)
})
