# Arguments of tidy(): when a level turns the limits on, what BootstrapResult does with `conf_int` and `conf_level`,
# the accepted values, unknown arguments and the old dotted names (SPEC-tidy-generics-2026-12-29, part B).

tidy_catch <- function(expr) {
  warnings <- list()
  value <- withCallingHandlers(expr, warning = function(w) {
    warnings[[length(warnings) + 1L]] <<- w
    invokeRestart("muffleWarning")
  })
  list(value = value, warnings = warnings)
}

tidy_boot <- function(...) {
  args <- list(estimate = 50, ci_lower = 2.5, ci_upper = 97.5, ci_level = 0.95,
               boot_estimates = as.numeric(0:100), n_boot = 101L, method = "parametric", call = NULL)
  over <- list(...)
  args[names(over)] <- over
  do.call(BootstrapResult, args)
}

tidy_boots <- function() {
  list(
    b = tidy_boot(),
    nonparametric = tidy_boot(method = "nonparametric"),
    level_90 = tidy_boot(ci_level = 0.9, ci_lower = 5, ci_upper = 95),
    no_level = tidy_boot(ci_level = NA_real_, ci_lower = 10, ci_upper = 90),
    plugin = tidy_boot(method = "plugin", boot_estimates = numeric(0), n_boot = 0L,
                       ci_lower = NA_real_, ci_upper = NA_real_),
    withheld = tidy_boot(inference = list(schema = "fiml-bootstrap-1", status = "withheld"))
  )
}

# One object of each of the nine other classes (the eight *MediationData classes and SEMFit)
tidy_fits <- local({
  cache <- NULL
  function() {
    if (!is.null(cache)) return(cache)
    d <- mediation_demo
    one <- function(formula_y) {
      fit_mediation(formula_y = formula_y, formula_m = mediator1 ~ treatment, data = d,
                    treatment = "treatment", mediator = "mediator1")
    }
    set.seed(1)
    s <- data.frame(X = stats::rbinom(200, 1, 0.5))
    s$M1 <- 0.5 * s$X + stats::rnorm(200)
    s$M2 <- 0.4 * s$M1 + stats::rnorm(200)
    s$Y <- 0.3 * s$M2 + 0.2 * s$X + stats::rnorm(200)
    several <- function(formula_y, formula_m2, structure) {
      # the message about the residual covariance of the mediators is not the subject here
      suppressMessages(extract_mediation(
        stats::lm(M1 ~ X, s), model_y = stats::lm(formula_y, s), treatment = "X", mediator = c("M1", "M2"),
        mediator_models = list(stats::lm(formula_m2, s)), structure = structure
      ))
    }
    out <- list(
      MediationData = one(outcome ~ treatment + mediator1),
      InteractionMediationData = one(outcome ~ treatment * mediator1),
      SerialMediationData = several(Y ~ X + M1 + M2, M2 ~ X + M1, "serial"),
      ParallelMediationData = several(Y ~ X + M1 + M2, M2 ~ X, "parallel"),
      JointMediationData = several(Y ~ X * M1 + M2, M2 ~ X, "parallel"),
      TwoLevelMediationData = tl_td(),
      TwoLevelParallelMediationData = tlp_td(),
      SEMFit = fit_sem("mediator1 ~ a*treatment\noutcome ~ b*mediator1 + treatment\nab := a*b", data = d)
    )
    if (requireNamespace("lme4", quietly = TRUE)) {
      out$ClusterMediationData <- fit_cluster211(sim_cluster211(J = 30, sizes = 8, seed = 7)$data)
    }
    cache <<- out
    out
  }
})

tidy_objects <- function() c(tidy_fits(), list(BootstrapResult = tidy_boot()))

test_that("the objects cover the ten classes", {
  skip_if_not_installed("lme4")
  objs <- tidy_objects()
  expect_length(objs, 10L)
  for (nm in names(objs)) expect_true(S7::S7_inherits(objs[[nm]], get(nm, asNamespace("medfit"))), info = nm)
})

# --- BootstrapResult ---------------------------------------------------------

limits_of <- function(tbl) c(tbl$conf_low, tbl$conf_high)

test_that("with nothing written, and with conf_int = TRUE alone, the limits are the stored ones, without a warning", {
  boots <- tidy_boots()
  for (nm in names(boots)) {
    x <- boots[[nm]]
    plain <- tidy_catch(generics::tidy(x))
    expect_identical(names(plain$value), c("term", "estimate", "std_error", "conf_low", "conf_high"), info = nm)
    expect_identical(limits_of(plain$value), .bootstrap_fiml_interval(x), info = nm)
    expect_length(plain$warnings, 0L)
    on <- tidy_catch(generics::tidy(x, conf_int = TRUE))
    expect_identical(on$value, plain$value, info = nm)
    expect_length(on$warnings, 0L)
  }
  expect_identical(limits_of(generics::tidy(boots$b)), c(2.5, 97.5))
  expect_identical(limits_of(generics::tidy(boots$no_level, conf_int = TRUE)), c(10, 90))
  expect_identical(limits_of(generics::tidy(boots$withheld)), c(NA_real_, NA_real_))
})

test_that("conf_int = FALSE leaves the limits out, with or without a level, and computes no interval", {
  boots <- tidy_boots()
  for (nm in names(boots)) {
    x <- boots[[nm]]
    plain <- generics::tidy(x)
    for (res in list(tidy_catch(generics::tidy(x, conf_int = FALSE)),
                     tidy_catch(generics::tidy(x, conf_int = FALSE, conf_level = 0.9)),
                     tidy_catch(generics::tidy(x, conf_int = FALSE, conf_level = NULL)))) {
      expect_identical(res$value, plain[c("term", "estimate", "std_error")], info = nm)
      expect_length(res$warnings, 0L)
    }
  }
})

test_that("a written level gives the limits and the warnings of confint(level = )", {
  boots <- tidy_boots()
  for (nm in names(boots)) {
    x <- boots[[nm]]
    plain <- generics::tidy(x)
    for (level in c(0.9, 0.95, 0.5)) {
      want <- tidy_catch(stats::confint(x, level = level))
      for (res in list(tidy_catch(generics::tidy(x, conf_level = level)),
                       tidy_catch(generics::tidy(x, conf_int = TRUE, conf_level = level)))) {
        expect_identical(limits_of(res$value), unname(want$value[1L, ]), info = paste(nm, level))
        expect_identical(lapply(res$warnings, conditionMessage), lapply(want$warnings, conditionMessage),
                         info = paste(nm, level))
        expect_identical(res$value[c("term", "estimate", "std_error")],
                         plain[c("term", "estimate", "std_error")], info = paste(nm, level))
      }
    }
  }
  expect_equal(limits_of(generics::tidy(boots$b, conf_int = TRUE, conf_level = 0.9)), c(5, 95))
  expect_equal(limits_of(generics::tidy(boots$no_level, conf_level = 0.9)), c(5, 95))
  expect_equal(limits_of(generics::tidy(boots$level_90, conf_level = 0.95)), c(2.5, 97.5))
  res <- tidy_catch(generics::tidy(boots$plugin, conf_level = 0.9))
  expect_identical(limits_of(res$value), c(NA_real_, NA_real_))
  expect_length(res$warnings, 1L)
  res <- tidy_catch(generics::tidy(boots$withheld, conf_level = 0.9))
  expect_identical(limits_of(res$value), c(NA_real_, NA_real_))
  expect_length(res$warnings, 0L)
})

test_that("BootstrapResult takes positions, shortened names, the old name and NULL, and ignores type", {
  x <- tidy_boots()$level_90
  at_95 <- generics::tidy(x, conf_level = 0.95)
  expect_identical(generics::tidy(x, "all", TRUE, 0.95), at_95)
  expect_identical(generics::tidy(x, "all", , 0.95), at_95)
  expect_identical(generics::tidy(x, conf_lev = 0.95), at_95)
  withr::with_options(list(lifecycle_verbosity = "quiet"), {
    expect_identical(generics::tidy(x, conf.level = 0.95), at_95)
    expect_identical(generics::tidy(x, conf.int = FALSE), generics::tidy(x, conf_int = FALSE))
  })
  expect_identical(names(generics::tidy(x, "all", FALSE)), c("term", "estimate", "std_error"))
  expect_identical(generics::tidy(x, conf_level = NULL), generics::tidy(x))
  expect_identical(generics::tidy(x, conf_int = TRUE, conf_level = NULL), generics::tidy(x))
  expect_silent(res <- generics::tidy(x, type = "all"))
  expect_identical(res, generics::tidy(x))
  expect_silent(generics::tidy(x, type = stop("type is ignored")))
})

# --- the nine other classes ---------------------------------------------------

test_that("a written level turns the limits on, unless conf_int = FALSE is written", {
  fits <- tidy_fits()
  for (nm in names(fits)) {
    o <- fits[[nm]]
    plain <- generics::tidy(o)
    expect_false(any(c("conf_low", "conf_high") %in% names(plain)), info = nm)
    at_90 <- generics::tidy(o, conf_int = TRUE, conf_level = 0.9)
    expect_true(all(c("conf_low", "conf_high") %in% names(at_90)), info = nm)
    # by hand, so that a wrong level in the shared code cannot agree with itself (Kenward-Roger rows: last test)
    half <- stats::qnorm(0.95) * at_90$std_error
    expect_equal(at_90$conf_low, at_90$estimate - half, tolerance = 1e-10, info = nm)
    expect_equal(at_90$conf_high, at_90$estimate + half, tolerance = 1e-10, info = nm)
    expect_identical(generics::tidy(o, conf_level = 0.9), at_90, info = nm)
    expect_identical(generics::tidy(o, conf_int = FALSE, conf_level = 0.9), plain, info = nm)
    expect_identical(generics::tidy(o, conf_level = NULL), plain, info = nm)
    expect_identical(generics::tidy(o, conf_int = FALSE, conf_level = NULL), plain, info = nm)
    # position (an empty conf_int included), shortened name and the old name
    expect_identical(generics::tidy(o, "all", TRUE, 0.9), at_90, info = nm)
    expect_identical(generics::tidy(o, "all", , 0.9), at_90, info = nm)
    expect_identical(generics::tidy(o, conf_lev = 0.9), at_90, info = nm)
    withr::with_options(list(lifecycle_verbosity = "quiet"), {
      expect_identical(generics::tidy(o, conf.level = 0.9), at_90, info = nm)
    })
    # a level equal to the default still counts as written
    at_95 <- generics::tidy(o, conf_int = TRUE)
    expect_identical(generics::tidy(o, conf_level = 0.95), at_95, info = nm)
    expect_identical(generics::tidy(o, conf_int = TRUE, conf_level = NULL), at_95, info = nm)
  }
})

test_that("a wrapper passes on 'no wish' with NULL or with an argument of its own that is missing", {
  by_null <- function(obj, conf_level = NULL) generics::tidy(obj, conf_level = conf_level)
  by_missing <- function(obj, conf_int, conf_level) generics::tidy(obj, conf_int = conf_int, conf_level = conf_level)
  objs <- tidy_objects()
  for (nm in names(objs)) {
    o <- objs[[nm]]
    expect_identical(by_null(o), generics::tidy(o), info = nm)
    expect_identical(by_missing(o), generics::tidy(o), info = nm)
    expect_identical(by_missing(o, conf_level = 0.9), generics::tidy(o, conf_level = 0.9), info = nm)
    expect_identical(by_missing(o, conf_int = FALSE), generics::tidy(o, conf_int = FALSE), info = nm)
  }
})

# --- values -------------------------------------------------------------------

test_that("conf_level must be one number from 0 to 1 and conf_int TRUE or FALSE, for all ten classes", {
  objs <- tidy_objects()
  for (nm in names(objs)) {
    o <- objs[[nm]]
    for (bad in list(-0.5, 95, NA, NA_real_, c(0.9, 0.95), "0.9", numeric(0))) {
      expect_error(generics::tidy(o, conf_level = bad), "conf_level", info = nm)
      expect_error(generics::tidy(o, conf_int = TRUE, conf_level = bad), "conf_level", info = nm)
      expect_error(generics::tidy(o, conf_int = FALSE, conf_level = bad), "conf_level", info = nm)
    }
    for (bad in list(NA, "yes", 1, NULL, c(TRUE, FALSE))) {
      expect_error(generics::tidy(o, conf_int = bad), "conf_int", info = nm)
    }
  }
})

test_that("a date or a factor is not a level, also with conf_int = FALSE", {
  objs <- tidy_objects()
  for (nm in names(objs)) {
    for (bad in list(as.Date("1970-01-01"), as.difftime(0.5, units = "days"), factor("0.9"))) {
      expect_error(generics::tidy(objs[[nm]], conf_level = bad), "conf_level", info = nm)
      expect_error(generics::tidy(objs[[nm]], conf_int = FALSE, conf_level = bad), "conf_level", info = nm)
    }
  }
})

test_that("an old name works beside an empty argument", {
  withr::local_options(lifecycle_verbosity = "quiet")
  objs <- tidy_objects()
  for (nm in names(objs)) {
    o <- objs[[nm]]
    expect_identical(generics::tidy(o, conf.level = 0.9, ), generics::tidy(o, conf_level = 0.9), info = nm)
    expect_identical(generics::tidy(o, , conf.int = TRUE), generics::tidy(o, conf_int = TRUE), info = nm)
  }
})

test_that("the ends 0 and 1 are accepted, as by confint() and the SEMFit tidier before", {
  o <- tidy_fits()$MediationData
  expect_identical(generics::tidy(o, conf_level = 0), generics::tidy(o, conf_int = TRUE, conf_level = 0))
  expect_true(all(is.infinite(generics::tidy(o, conf_level = 1)$conf_high)))
  expect_equal(limits_of(suppressWarnings(generics::tidy(tidy_boot(), conf_level = 1))), c(0, 100))
})

# --- unknown arguments --------------------------------------------------------

unknown_class <- "medfit_warning_tidy_unknown_argument"

test_that("an unknown argument, named or not, warns once by name and is not evaluated, for all ten classes", {
  objs <- tidy_objects()
  for (nm in names(objs)) {
    o <- objs[[nm]]
    res <- tidy_catch(generics::tidy(o, conf_levl = stop("evaluated")))
    expect_length(res$warnings, 1L)
    expect_s3_class(res$warnings[[1L]], unknown_class)
    expect_match(conditionMessage(res$warnings[[1L]]), "`conf_levl`", info = nm)
    expect_identical(res$value, generics::tidy(o), info = nm)

    res <- tidy_catch(generics::tidy(o, "all", FALSE, NULL, stop("evaluated")))
    expect_length(res$warnings, 1L)
    expect_s3_class(res$warnings[[1L]], unknown_class)
    expect_match(conditionMessage(res$warnings[[1L]]), "an unnamed argument", info = nm)
    expect_identical(res$value, generics::tidy(o, conf_int = FALSE), info = nm)

    res <- tidy_catch(generics::tidy(o, "all", FALSE, NULL, stop("evaluated"), vcov = stop("evaluated")))
    expect_length(res$warnings, 1L)
    expect_match(conditionMessage(res$warnings[[1L]]), "`vcov`", info = nm)
  }
})

test_that("unknown arguments stay unevaluated through a wrapper and beside an old name", {
  o <- tidy_fits()$MediationData
  wrap <- function(...) generics::tidy(...)
  res <- tidy_catch(wrap(o, coef_rename = stop("evaluated"), exponentiate = stop("evaluated")))
  expect_length(res$warnings, 1L)
  expect_match(conditionMessage(res$warnings[[1L]]), "`coef_rename`, `exponentiate`", fixed = TRUE)
  withr::with_options(list(lifecycle_verbosity = "quiet"), {
    res <- tidy_catch(wrap(o, conf.int = TRUE, zz = stop("evaluated"), conf.level = 0.9))
  })
  expect_length(res$warnings, 1L)
  expect_s3_class(res$warnings[[1L]], unknown_class)
  expect_identical(res$value, generics::tidy(o, conf_int = TRUE, conf_level = 0.9))
})

test_that("a trailing comma is not an unknown argument", {
  o <- tidy_fits()$MediationData
  expect_silent(res <- generics::tidy(o, "all", TRUE, 0.9, ))
  expect_identical(res, generics::tidy(o, conf_level = 0.9))
})

test_that("glance() does not change for an unknown argument", {
  o <- tidy_fits()$MediationData
  expect_silent(res <- generics::glance(o, conf_levl = 0.9))
  expect_identical(res, generics::glance(o))
})

# --- old and new names --------------------------------------------------------

test_that("an old and a new name of one argument stop with a classed error, before the deprecation warning", {
  objs <- tidy_objects()
  cls <- "medfit_error_tidy_argument_names"
  # "error" makes a deprecation warning that came first fail with its own class
  withr::local_options(list(lifecycle_verbosity = "error"))
  for (nm in names(objs)) {
    o <- objs[[nm]]
    expect_error(generics::tidy(o, conf.level = 0.9, conf_level = 0.9), "conf_level", class = cls, info = nm)
    expect_error(generics::tidy(o, conf.int = TRUE, conf_int = TRUE), "conf_int", class = cls, info = nm)
    expect_error(generics::tidy(o, conf.level = 0.9, conf_lev = 0.95), class = cls, info = nm)
    expect_error(generics::tidy(o, conf.int = TRUE, conf_i = TRUE), class = cls, info = nm)
    # the second pair is caught even when the first old name has no new partner
    expect_error(generics::tidy(o, conf.int = TRUE, conf.level = 0.9, conf_level = 0.9), class = cls, info = nm)
  }
})

test_that("the old names give only the deprecation warning and the new ones none, for all ten classes", {
  objs <- tidy_objects()
  withr::local_options(list(lifecycle_verbosity = "warning"))
  for (nm in names(objs)) {
    o <- objs[[nm]]
    res <- tidy_catch(generics::tidy(o, conf.int = TRUE, conf.level = 0.9))
    expect_length(res$warnings, 1L)
    expect_s3_class(res$warnings[[1L]], "lifecycle_warning_deprecated")
    new <- tidy_catch(generics::tidy(o, conf_int = TRUE, conf_level = 0.9))
    expect_length(new$warnings, 0L)
    expect_identical(res$value, new$value, info = nm)
    # old and new names of different arguments are fine
    mixed <- tidy_catch(generics::tidy(o, conf.int = TRUE, conf_level = 0.9))
    expect_identical(mixed$value, new$value, info = nm)
  }
})

# --- Kenward-Roger ------------------------------------------------------------

test_that("a written level alone reaches the Kenward-Roger t limits of the path rows", {
  skip_if_not_installed("lme4")
  skip_if_not_installed("pbkrtest")
  kr <- fit_cluster211(sim_cluster211(J = 14, sizes = 6, seed = 7)$data, se_type = "kr")
  res <- generics::tidy(kr, conf_level = 0.8)
  # t quantiles with the stored degrees of freedom for the paths, normal ones for the effects
  path <- res$term %in% names(kr@kr_df)
  expect_identical(res$term[path], c("a", "b_within", "b_between", "c_prime"))
  q <- rep(stats::qnorm(0.9), nrow(res))
  q[path] <- stats::qt(0.9, df = kr@kr_df[res$term[path]])
  expect_equal(res$conf_low, res$estimate - q * res$std_error)
  expect_equal(res$conf_high, res$estimate + q * res$std_error)
  ci <- stats::confint(kr, parm = "paths", level = 0.8)
  expect_equal(res$conf_low[path], unname(ci[, 1L]))
  expect_equal(res$conf_high[path], unname(ci[, 2L]))
})
