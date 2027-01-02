# Data, fits and expected statuses shared by the tests of the residual_cov record of SEM fits

rcs_data <- function(n = 600, seed = 7) {
  set.seed(seed)
  rn <- function() stats::rnorm(n)
  X <- rn()
  W <- rn()
  L <- rn()
  d <- data.frame(X, W, M1 = 0.5 * X + 0.4 * W + 0.7 * L + rn())
  d$Z <- 0.5 * d$M1 + W + rn()
  d$M2 <- 0.5 * X + 0.3 * W + 0.7 * L + rn()
  d$M3 <- 0.4 * X + 0.5 * L + rn()
  d$Y <- with(d, 0.3 * X + 0.4 * M1 + 0.4 * M2 + 0.2 * M3 + rn())
  d$Y2 <- with(d, 0.3 * X + 0.4 * M1 + rn())
  for (i in 1:3) {
    d[[paste0("l", i)]] <- L + rn() * 0.7
    d[[paste0("x", i)]] <- X + rn() * 0.5
    d[[paste0("a", i)]] <- d$M1 + rn() * 0.5
    d[[paste0("b", i)]] <- d$M2 + rn() * 0.5
  }
  d
}

rcs_p <- "M1 ~ X\nM2 ~ X\nY ~ X + M1 + M2\n"
rcs_lab <- "M1 ~ a*X\nM2 ~ X\nY ~ X + b*M1 + M2\n"

rcs_lavaan <- function(model, d, ...) suppressWarnings(lavaan::sem(model, data = d, ...))
rcs_native <- function(model, d, ...) suppressWarnings(suppressMessages(fit_sem(model, d, ...)))

rcs_extract <- function(fit, mediators = c("M1", "M2"), treatment = "X", outcome = "Y", ...) {
  suppressWarnings(suppressMessages(extract_mediation(fit, treatment = treatment, mediator = mediators,
                                                      outcome = outcome, ...)))
}

# The same without muffling, for rcs_signals()
rcs_extract_loud <- function(fit, mediators = c("M1", "M2"), treatment = "X", outcome = "Y", ...) {
  extract_mediation(fit, treatment = treatment, mediator = mediators, outcome = outcome, ...)
}

rcs_record <- function(fit, ...) rcs_extract(fit, ...)@residual_cov

rcs_pairs <- function(fit, ...) rcs_record(fit, ...)$pairs

# The value of a call with the warnings of an unstated zero it raises
rcs_signals <- function(expr) {
  seen <- new.env()
  seen$all <- list()
  keep <- function(condition, restart) {
    seen$all <- c(seen$all, list(condition))
    invokeRestart(restart)
  }
  value <- withCallingHandlers(expr, message = function(m) keep(m, "muffleMessage"),
                               warning = function(w) keep(w, "muffleWarning"))
  of <- function(class) vapply(Filter(function(s) inherits(s, class), seen$all), conditionMessage, "")
  list(value = value, warnings = of("medfit_warning_residual_cov_fixed_unstated"), count = length(seen$all))
}
