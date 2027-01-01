# Data and extraction shared by the residual_cov tests

rcx_data <- function(n = 80, seed = 41) {
  set.seed(seed)
  u <- rnorm(n)
  d <- data.frame(X = rep(0:1, length.out = n), C = rnorm(n, 3), A = rnorm(n), B = rnorm(n))
  for (j in 1:5) d[[paste0("M", j)]] <- 0.2 * j * d$X + 0.3 * d$C + u + rnorm(n, sd = 0.7)
  d$Y <- 0.2 * d$X + 0.6 * d$M1 + 0.5 * d$M2 + 0.1 * d$C + rnorm(n)
  d
}

# extract_mediation() on parallel fits; `covariates` holds one vector of covariates per mediator
rcx <- function(d, covariates = list("C", "C"), fit = lm, outcome = "C", ...) {
  mediators <- paste0("M", seq_along(covariates))
  meds <- Map(function(m, co) fit(reformulate(c("X", co), m), data = d), mediators, covariates)
  extract_mediation(meds[[1L]], model_y = fit(reformulate(c("X", mediators, outcome), "Y"), data = d),
                    treatment = "X", mediator = mediators, mediator_models = unname(meds[-1L]), ...)
}

rcx_glm <- function(formula, data) glm(formula, data = data)

# The value of a call with the residual covariance signals it raises
rcx_signals <- function(expr) {
  seen <- new.env()
  seen$all <- list()
  keep <- function(condition, restart) {
    seen$all <- c(seen$all, list(condition))
    invokeRestart(restart)
  }
  value <- withCallingHandlers(expr, message = function(m) keep(m, "muffleMessage"),
                               warning = function(w) keep(w, "muffleWarning"))
  of <- function(class) vapply(Filter(function(s) inherits(s, class), seen$all), conditionMessage, "")
  list(value = value, notes = of("medfit_message_residual_cov_estimated"),
       warnings = of("medfit_warning_residual_cov_not_computed"), count = length(seen$all))
}

# The `residual_cov` values that a message advises, evaluated, in the order they appear
rcx_advised <- function(text) {
  forms <- "list\\([^)]*\\)|[A-Za-z][A-Za-z0-9_.]* ~~ (0 ?[*] ?)?[A-Za-z][A-Za-z0-9_]*"
  lapply(regmatches(text, gregexpr(forms, text))[[1L]], function(form) eval(str2lang(form)))
}
