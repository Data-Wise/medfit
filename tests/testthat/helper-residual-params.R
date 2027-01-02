# Data, models and oracles of the residual_params record (R/residual-params.R)

rsp_data <- function(seed = 11, n = 300) {
  set.seed(seed)
  rn <- function(sd = 1) stats::rnorm(n, 0, sd)
  X <- rn()
  C <- rn()
  U <- rn()
  d <- data.frame(X, C, M1 = 0.5 * X + 0.3 * C + 0.6 * U + rn(), M2 = 0.4 * X + 0.6 * U + rn(),
                  M3 = 0.3 * X + 0.5 * U + rn(1.2))
  d$S2 <- 0.5 * d$M1 + 0.2 * X + rn()
  d$Y <- with(d, 0.4 * M1 + 0.3 * M2 + 0.2 * X + 0.2 * M3) + rn(1.1)
  d$YS <- with(d, 0.4 * M1 + 0.3 * S2 + 0.2 * X) + rn()
  d$YI <- with(d, 0.4 * M1 + 0.2 * X + 0.3 * X * M1) + rn()
  d$XM <- X * d$M1
  latent <- 0.5 * X + rn()
  d$YF <- 0.5 * latent + 0.2 * X + rn()
  # the residuals of h1 to h3 correlate negatively, so a common latent variance ends at its bound 0
  e <- matrix(stats::rnorm(3 * n), n)
  e <- e - 0.6 * rowMeans(e)
  for (i in 1:3) {
    d[[paste0("f", i)]] <- latent + rn(0.6)
    d[[paste0("g", i)]] <- d$Y + rn(0.6)
    d[[paste0("h", i)]] <- 0.5 * X + c(0.3, -0.3, 0)[i] * C + e[, i]
  }
  d$Yo <- ordered(cut(d$Y, 3, labels = FALSE))
  d$M1o <- ordered(cut(d$M1, 3, labels = FALSE))
  d$w <- stats::runif(n, 0.5, 1.5)
  d
}

rsp_one <- "M1 ~ X + C\nY ~ M1 + X\n"
rsp_par <- "M1 ~ X\nM2 ~ X\nY ~ M1 + M2 + X\n"
rsp_par3 <- "M1 ~ X\nM2 ~ X\nM3 ~ X\nY ~ M1 + M2 + M3 + X\n"
rsp_ser <- "M1 ~ X\nS2 ~ M1 + X\nYS ~ S2 + M1 + X\n"

# One model with the answer written by hand. `status` is that of the mediators, the outcome and the written pairs, in
# the order of the record; the pairs that the model leaves out follow as "fixed" and are not listed. `tied` and
# `latent` are row numbers.
rsp_case <- function(model, mediators, status, tied = integer(), latent = integer(), engine = c("lavaan", "sem"),
                     std = TRUE, fit = list(), extract = list(), missing = NULL, moves = TRUE, sample_cov = FALSE,
                     units = 1) {
  if (length(mediators) > 1L && !"S2" %in% mediators) extract$structure <- "parallel"
  rows <- length(mediators) * 2L + 1L + choose(length(mediators), 2L)
  status <- c(status, rep("fixed", rows - length(status)))
  as.list(environment())[names(formals(sys.function()))]
}

rsp_cases <- function() {
  f <- "free"
  x <- "fixed"
  k <- "constrained"
  b <- "bound"
  one <- function(rows, ...) rsp_case(paste0(rsp_one, rows), "M1", ...)
  par <- function(rows, ...) rsp_case(paste0(rsp_par, rows), c("M1", "M2"), ...)
  par3 <- function(rows, ...) rsp_case(paste0(rsp_par3, rows), c("M1", "M2", "M3"), ...)
  vw <- "M1 ~~ v*M1\nY ~~ w*Y\n"
  four <- "M1 ~ X + C\nYI ~ M1 + X + XM\n"
  factor3 <- function(f, x) sprintf("%s =~ %s1 + %s2 + %s3\n", f, x, x, x)
  at_zero <- "H =~ 1*h1 + 1*h2 + 1*h3\nH ~ X\nYF ~ H\n"
  fiml <- list(missing = "fiml", fixed_x = FALSE)
  holes <- c("M1", "Y")
  lav <- "lavaan"
  list(
    plain = one("", c(f, f)),
    label = one(vw, c(f, f)),
    shared = one("M1 ~~ v*M1\nY ~~ v*Y", c(f, f), 1:2),
    shared_simple = rsp_case("Y ~~ v*Y\nM1 ~ k*X + C\nY ~ M1 + k*X\nM1 ~~ v*M1", "M1", c(f, f), 1:2, engine = lav,
                             fit = list(ceq.simple = TRUE)),
    path_simple = rsp_case("M1 ~ k*X + C\nY ~ M1 + k*X", "M1", c(f, f), engine = lav, fit = list(ceq.simple = TRUE)),
    multiple = one(paste0(vw, "v == 2*w"), c(f, f), 1:2),
    held = one("M1 ~~ v*M1\nv == 1", c(k, f)),
    held_shared = one("M1 ~~ v*M1\nY ~~ v*Y\nv == 1", c(k, k)),
    held_both = one(paste0(vw, "v == 2*w\nw == 0.7"), c(k, k)),
    defined = one(paste0(vw, "q := v - w\nq == 0"), c(f, f), 1:2, engine = lav),
    product = one(paste0(vw, "v*w == 1"), c(f, f), 1:2, engine = lav),
    folded = one(paste0(vw, "v == 1 + abs(1 - 1)*w"), c(k, f)),
    square = one("M1 ~~ v*M1\nv^2 == 1", c(k, f)),
    with_path = rsp_case("M1 ~ a1*X + C\nY ~ M1 + X\nM1 ~~ v*M1\nv == 2*a1", "M1", c(f, f), 1),
    path_label = rsp_case("M1 ~ v*X + C\nY ~ M1 + X\nM1 ~~ v*M1", "M1", c(f, f), 1),
    fixed = one("M1 ~~ 1*M1", c(x, f)),
    fixed_both = one("M1 ~~ 0.5*M1\nY ~~ 0.9*Y", c(x, x)),
    lower = one("M1 ~~ lower(2)*M1", c(b, f)),
    upper = one("Y ~~ upper(0.5)*Y", c(f, b)),
    idle_bound = one("M1 ~~ lower(0.01)*M1", c(f, f)),
    inequality = one("M1 ~~ v*M1\nv > 2", c(b, f)),
    equal_bounds = one("M1 ~~ lower(1)*upper(1)*M1", c(x, f), engine = lav),
    shared_bound = one("M1 ~~ v*M1\nY ~~ v*Y\nv > 3", c(b, b), 1:2),
    with_outcome = one("M1 ~~ Y", c(f, f, f)),
    with_outcome_fixed = one("Y ~~ 0.3*M1", c(f, f, x)),
    correlation = one("", c("derived", "derived"), engine = lav, fit = list(correlation = TRUE)),
    # lavaan ignores the number
    correlation_written = one("M1 ~~ 0.7*M1", c("derived", "derived"), engine = lav, fit = list(correlation = TRUE)),
    # the parameters are in units of 1, the data are not
    correlation_bound = par("M1 ~~ lower(-0.9)*M2", c("derived", "derived", "derived", f), engine = lav,
                            fit = list(correlation = TRUE), units = 1e3),
    sample_cov = one("M1 ~~ lower(2)*M1", c(b, f), engine = lav, sample_cov = TRUE),
    par = par("", c(f, f, f)),
    par_cov = par("M1 ~~ M2", c(f, f, f, f)),
    par_cov_reversed = par("M2 ~~ q*M1", c(f, f, f, f)),
    par_cov_fixed = par("M1 ~~ 0.3*M2", c(f, f, f, x)),
    par_cov_held = par("M1 ~~ q*M2\nq == 0.3", c(f, f, f, k)),
    par_cov_bound = par("M1 ~~ upper(0.05)*M2", c(f, f, f, b)),
    par_cov_bound_0 = par("M1 ~~ upper(0)*M2", c(f, f, f, b)),
    par_shared = par("M1 ~~ v*M1\nM2 ~~ v*M2\nM1 ~~ M2", c(f, f, f, f), 1:2),
    par_outcome = par("M1 ~~ M2\nY ~~ 0.1*M2", c(f, f, f, f, x, x)),
    par3 = par3("M1 ~~ M2\nM3 ~~ q*M1\nM2 ~~ q*M3", rep(f, 7), 6:7),
    par3_mixed = par3("M1 ~~ M2\nM2 ~~ 1*M2\nM2 ~~ 0.1*M3", c(f, x, f, f, f, x, x)),
    serial = rsp_case(rsp_ser, c("M1", "S2"), c(f, f, f)),
    serial_shared = rsp_case(paste0(rsp_ser, "M1 ~~ v*M1\nS2 ~~ v*S2\nYS ~~ 1*YS"), c("M1", "S2"), c(f, f, x), 1:2),
    four_way = rsp_case(paste0(four, "M1 ~~ v*M1\nYI ~~ v*YI"), "M1", c(f, f), 1:2, engine = lav, std = FALSE,
                        fit = list(meanstructure = TRUE), extract = list(interaction = "XM")),
    four_way_sem = rsp_case("M1 ~ X + C\nYI ~ M1 + X + X:M1\nYI ~~ 1*YI", "M1", c(f, x), engine = "sem"),
    latent_m = rsp_case(paste0(factor3("F", "f"), "F ~ X\nYF ~ F + X\nF ~~ v*F"), "F", c(f, f)),
    latent_m_fixed = rsp_case(paste0(factor3("F", "f"), "F ~ X\nYF ~ F + X\nF ~~ 1*F"), "F", c(x, f)),
    latent_y = rsp_case(paste0(factor3("G", "g"), "M1 ~ X\nG ~ M1 + X\nG ~~ v*G\nM1 ~~ v*M1"), "M1", c(f, f), 1:2),
    latent_at_0 = rsp_case(paste0(at_zero, "H ~~ lower(0)*H"), "H", c(b, f)),
    cause = par3("U =~ 1*M1 + 1*M2 + 1*M3", c(f, f, f, f), latent = c(1:3, 5:7)),
    cause_and_row = par3("U =~ 1*M1 + 1*M2\nU ~~ 0.2*U\nM1 ~~ M2", c(f, f, f, f, f), latent = c(1, 2, 5)),
    cause_outcome = one("U =~ 1*M1 + 1*Y\nU ~~ 0.2*U", c(f, f), latent = 1:3),
    fiml_lavaan = par("M1 ~~ M2\nM1 ~~ v*M1\nY ~~ v*Y", c(f, f, f, f), c(1, 3), engine = lav,
                      fit = list(missing = "ml"), missing = holes),
    mlr = par("M1 ~~ M2\nM2 ~~ 0.9*M2", c(f, x, f, f), engine = lav, fit = list(estimator = "MLR")),
    weights = par("M1 ~~ v*M1\nM2 ~~ v*M2", c(f, f, f), 1:2, engine = lav, fit = list(sampling.weights = "w")),
    ordered_y = rsp_case("M1 ~ X + C\nYo ~ M1 + X", "M1", c(f, "derived"), engine = lav, fit = list(ordered = "Yo")),
    ordered_y_theta = rsp_case("M1 ~ X + C\nYo ~ M1 + X", "M1", c(f, x), engine = lav,
                               fit = list(ordered = "Yo", parameterization = "theta")),
    ordered_m = rsp_case("M1o ~ X\nM2 ~ X\nY ~ M1o + M2 + X\nM1o ~~ M2", c("M1o", "M2"), c("derived", f, f, f),
                         engine = lav, fit = list(ordered = "M1o")),
    # lavaan misses equal bounds in these units: the value is that of the fit
    missed_bounds = par("M1 ~~ lower(0.2)*M2 + upper(0.2)*M2", c(f, f, f, x), engine = lav, units = 1e-3,
                        moves = FALSE),
    fiml_one = rsp_case("M1 ~ X\nY ~ M1 + X", "M1", c(f, f), engine = "sem", fit = fiml, missing = holes),
    fiml_one_label = rsp_case("M1 ~ X\nY ~ M1 + X\nM1 ~~ a*M1\nY ~~ y_M1*Y", "M1", c(f, f), engine = "sem",
                              fit = fiml, missing = holes),
    fiml_par = par("M1 ~~ M2\nM1 ~~ m_X*M1\nM2 ~~ y_M1*M2\nY ~~ y_X*Y", c(f, f, f, f), engine = "sem", fit = fiml,
                   missing = holes),
    fiml_par_no_direct = rsp_case("M1 ~ X\nM2 ~ X\nY ~ M1 + M2 + 0*X\nM1 ~~ 0*M2", c("M1", "M2"), c(f, f, f),
                                  engine = "sem", fit = fiml, missing = holes),
    fiml_serial = rsp_case(paste0(rsp_ser, "M1 ~~ 0*S2\nM1 ~~ 0*YS\nS2 ~~ 0*YS"), c("M1", "S2"), c(f, f, f),
                           engine = "sem", fit = fiml, missing = c("M1", "YS"))
  )
}

rsp_quiet <- function(expr) suppressWarnings(suppressMessages(expr))

# The fits do not depend on the code under test, so a planted defect reuses them
rsp_fits <- new.env()
rsp_fit <- function(name, case, engine, seed = 11) {
  key <- paste(name, engine, seed)
  if (is.null(rsp_fits[[key]])) {
    d <- rsp_data(seed)
    d[c("M1", "M2")] <- d[c("M1", "M2")] * case$units
    for (i in seq_along(case$missing)) d[[case$missing[i]]][1:25 + 30 * i] <- NA
    data <- if (case$sample_cov) {
      list(sample.cov = stats::cov(d[c("X", "C", "M1", "Y")]), sample.nobs = nrow(d))
    } else {
      list(data = d)
    }
    fitter <- if (engine == "lavaan") lavaan::sem else fit_sem
    rsp_fits[[key]] <- rsp_quiet(do.call(fitter, c(list(case$model), data, case$fit)))
  }
  rsp_fits[[key]]
}

rsp_extract <- function(case, fit, ...) {
  rsp_quiet(do.call(extract_mediation, c(list(fit, treatment = "X", mediator = case$mediators), case$extract, ...)))
}

rsp_near <- function(a, b, tol = 1e-8) {
  length(a) == length(b) && !anyNA(a) && !anyNA(b) && all(abs(a - b) <= tol * pmax(1, abs(b)))
}

# The tables of the program itself: lhs, rhs, est, se and `index`, the free parameter or 0
rsp_program <- function(fit, standardized) {
  key <- function(x) paste(x$lhs, x$op, x$rhs)
  if (inherits(fit, "lavaan")) {
    pt <- lavaan::parTable(fit)
    out <- if (standardized) lavaan::standardizedSolution(fit) else lavaan::parameterEstimates(fit)
    if (standardized) out$est <- out$est.std
    out$index <- pt$free[match(key(out), key(pt))]
  } else {
    out <- fit@table
    out$index <- ifelse(is.na(fit@internals$par_map), 0L, fit@internals$par_map)
  }
  out[c("lhs", "op", "rhs", "est", "se", "index")]
}

# What is wrong with the record of an extract, as short names; none when all is right
rsp_problems <- function(name, case, engine, standardized = FALSE) {
  fit <- rsp_fit(name, case, engine)
  x <- rsp_extract(case, fit, if (standardized) list(standardized = TRUE))
  record <- x@residual_params
  tab <- record$table
  problems <- character()
  check <- function(what, ok) if (!isTRUE(ok)) problems <<- c(problems, what)

  # the rows, by hand
  m <- case$mediators
  own <- c(m, x@outcome)
  pairs <- if (length(m) > 1L) utils::combn(m, 2L)
  lhs <- c(own, pairs[1L, ], m)
  rhs <- c(own, pairs[2L, ], rep(x@outcome, length(m)))
  check("flag", identical(record$standardized, standardized))
  check("rows", identical(tab$lhs, lhs) && identical(tab$rhs, rhs))
  if (length(problems)) return(problems)
  check("status", identical(tab$status, case$status))
  check("tied", setequal(which(tab$tied), case$tied))
  check("latent", setequal(which(tab$latent), case$latent))

  # value, position and standard error against the program's own tables
  all_rows <- rsp_program(fit, standardized)
  program <- all_rows[all_rows$op == "~~", ]
  at <- vapply(seq_along(lhs), function(j) {
    which((program$lhs == lhs[j] & program$rhs == rhs[j]) | (program$lhs == rhs[j] & program$rhs == lhs[j]))[1L]
  }, integer(1))
  check("value", rsp_near(tab$value, ifelse(is.na(at), 0, program$est[at])))
  free <- program$index[at] %in% setdiff(program$index, 0L)
  if (name %in% c("fiml_one_label", "fiml_serial")) free[] <- FALSE # these entries are not in @estimates
  check("position NA", identical(!is.na(tab$position), free))
  here <- which(!is.na(tab$position))
  position <- tab$position[here]
  check("names", identical(names(x@estimates), rownames(x@vcov)))
  check("estimate", rsp_near(unname(x@estimates[position]), tab$value[here]))
  se <- sqrt(pmax(0, diag(x@vcov)[position]))
  # lavaan gives no standardized covariance with `ceq.simple = TRUE`
  if (!anyNA(se)) check("se", rsp_near(unname(se), ifelse(is.na(program$se[at[here]]), 0, program$se[at[here]]), 1e-6))

  # raw: the covariance of each position with the first a path, from the program's matrix by parameter number
  a <- all_rows$index[all_rows$op == "~" & all_rows$lhs == m[1L] & all_rows$rhs == "X"]
  if (!standardized && length(here)) {
    v <- if (engine == "lavaan") unclass(lavaan::vcov(fit)) else fit@vcov
    if (engine == "lavaan") {
      pt <- lavaan::parTable(fit)
      number <- pt$free[pt$free > 0L]
    } else {
      number <- seq_along(fit@theta)
    }
    alias <- if (length(m) > 1L && !is.null(case$extract$structure)) "a1" else "a"
    for (j in here) {
      want <- v[match(a, number), match(program$index[at[j]], number)]
      check("covariance", abs(x@vcov[alias, tab$position[j]] - want) < 1e-9)
    }
  }

  # the residual standard deviations of the extract
  sigma <- if (S7::prop_exists(x, "mediators")) c(x@sigma_mediators, x@sigma_y) else c(x@sigma_m, x@sigma_y)
  if (length(sigma) == length(own)) check("sigma", rsp_near(sigma^2, tab$value[seq_along(own)]))

  # other data: what the model holds stays, what is free or derived moves
  if (!standardized && case$moves) {
    other <- rsp_extract(case, rsp_fit(name, case, engine, 12))@residual_params$table$value
    hold <- tab$status %in% c("fixed", "constrained", "bound")
    # an ordered mediator with exogenous predictors only has the residual variance 1
    change <- abs(other - tab$value)
    check("holds", all(change[hold] < 1e-4))
    check("moves", all(change[!hold & !(tab$status == "derived" & tab$lhs == "M1o")] > 1e-6))
  }
  problems
}

# A package function with one piece of its code replaced. The piece must be there exactly once.
rsp_mutant <- function(name, from, to) {
  f <- get(name, asNamespace("medfit"))
  code <- paste(deparse(body(f), width.cutoff = 500L), collapse = "\n")
  hits <- gregexpr(from, code, fixed = TRUE)[[1L]]
  if (length(hits) != 1L || hits[1L] < 0L) stop("`", from, "` is not once in ", name)
  body(f) <- str2lang(sub(from, to, code, fixed = TRUE))
  f
}
