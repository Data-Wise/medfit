# Bootstrap Inference for Mediation Statistics
#
# This file implements bootstrap_mediation() and related helper functions
# for computing confidence intervals using parametric, nonparametric,
# and plugin methods.

#' Perform Bootstrap Inference for Mediation Statistics
#'
#' @description
#' Conduct bootstrap inference to compute confidence intervals for
#' mediation statistics. Supports parametric, nonparametric, and
#' plugin methods.
#'
#' @param statistic_fn Function that computes the statistic of interest.
#'   - For parametric bootstrap: receives named parameter vector, returns scalar
#'   - For nonparametric bootstrap: receives data frame, returns scalar
#'   - For plugin: receives named parameter vector, returns scalar
#'   Omit this argument when supplying `source_fit`.
#' @param method Character string: bootstrap method. Options:
#'   - `"parametric"`: Sample from multivariate normal (fast, assumes normality)
#'   - `"nonparametric"`: Resample data and refit (robust, slower)
#'   - `"plugin"`: Point estimate only, no CI (fastest)
#' @param mediation_data A mediation data object (required for parametric/plugin):
#'   [MediationData], [SerialMediationData], [ParallelMediationData],
#'   [InteractionMediationData], [JointMediationData], [ClusterMediationData], [TwoLevelMediationData]
#'   or [TwoLevelParallelMediationData] (for the last two see [twolevel_statistic()]). `statistic_fn`
#'   receives its named `@estimates` vector, which includes path aliases (e.g.
#'   `a`, `d1`, `b`, `c_prime` for a serial chain; `a1`, `b1`, `a2`, `b2` for
#'   parallel mediators). For a [JointMediationData] the aliases alone cannot
#'   reproduce the NDE, which also needs the prefixed intercept and covariate
#'   rows (`m1_`, ..., `y_`) and the sample covariate means.
#' @param data Data frame (required for nonparametric bootstrap)
#' @param cluster Character string: name of a cluster variable in `data`, for
#'   `method = "nonparametric"` only (an error with the other methods). The
#'   resampling then draws whole clusters with replacement and gives each draw
#'   a fresh cluster id before `statistic_fn` sees the data, so a cluster drawn
#'   twice is refit as two clusters, not one bigger one. Singular fits and
#'   convergence warnings from a refit count as failures: they are excluded,
#'   their messages are suppressed, and their number is added to the warning.
#'   A missing cluster id (`NA`, `NaN`, or an explicit `NA` factor level) is an error of class
#'   `medfit_error_bootstrap_cluster`: drop those rows first. `NULL` (default) resamples rows as before.
#' @param n_boot Integer: number of bootstrap samples (default: 1000)
#' @param ci_level Numeric: confidence level between 0 and 1 (default: 0.95)
#' @param parallel Logical: use parallel processing? (default: FALSE)
#' @param ncores Integer: number of cores for parallel processing.
#'   If NULL, uses `parallel::detectCores() - 1`
#' @param seed Integer: random seed for reproducibility (optional but recommended)
#' @param ... Additional arguments (reserved for future use); must be empty with `source_fit`.
#' @param source_fit Optional accepted bounded FIML [SEMFit], supplied by name.
#'   Its original incomplete retained records, model and settings are authoritative.
#'   Omit `statistic_fn`, `mediation_data`, `data` and `cluster` with this route.
#' @param effect Scalar unstandardized effect, exactly `"nie"`, `"nde"` or `"te"`,
#'   required with `source_fit` and unavailable without it. Supplied by name.
#'
#' @return A [BootstrapResult] object containing:
#'   - Point estimate
#'   - Percentile confidence interval bounds (the \eqn{\alpha/2}{alpha/2} and
#'     \eqn{1 - \alpha/2}{1 - alpha/2} quantiles of the bootstrap distribution)
#'   - Bootstrap distribution (for parametric and nonparametric)
#'   - Method used
#'
#' @details
#' **Replicate diagnostics.** A warning of class `medfit_warning_bootstrap_failed` reports the replicates that failed
#' and their share of `n_boot`. A warning of class `medfit_warning_bootstrap_extreme_endpoints` means the valid
#' replicates are too few for `ci_level`: with `R` non-missing replicates an interval probability `alpha` needs
#' `1 < (R + 1) * alpha < R` (the rule of `boot::norm.inter()`), so a 95% interval needs 40 valid replicates and a 99%
#' interval 200. The interval is computed either way; the warning says its endpoints rest on the most extreme
#' replicates.
#'
#' ## Bounded FIML source intervals (unavailable pending admission)
#'
#' **Unavailable.** While statistical admission is undecided, every non-`NULL`
#' `source_fit` is refused before any other check, random draw, refit or worker,
#' with a classed error (`medfit_error_fiml_inference_unavailable`). No option or
#' environment variable enables it. The text below records the implemented design
#' and is not a statement that the intervals are supported.
#'
#' Supply `source_fit` and `effect` by name and choose `method` explicitly. Only
#' accepted three-variable Gaussian random-X simple mediation fits from [fit_sem()]
#' are supported, with the direct path free or fixed exactly at zero. This route
#' does not support callbacks, plugin estimates, clusters or additional arguments.
#' Fits with one or two covariates (including two parallel mediators with
#' covariates) are refused with `medfit_error_fiml_covariate_source_fit`, and fits
#' with two parallel mediators and no covariates with `medfit_error_fiml_parallel_source_fit`; serial fits, with or
#' without covariates, are refused with `medfit_error_fiml_serial_source_fit` (these checks follow the
#' withheld-inference guard above).
#' Bounded FIML objects supplied as `mediation_data` or `data` remain refused.
#' Object-aware guards run before package-controlled RNG, workers or refits; opaque
#' user callbacks and external-first dispatch are outside that guarantee.
#'
#' `method = "nonparametric"` gives a retained-row FIML percentile interval:
#' resample entire nonempty records at fixed retained N, preserving missingness and
#' duplicate rows, and refit the identical model with the accepted source protocol.
#' `method = "parametric"` gives a Gaussian parameter-draw percentile interval,
#' not a synthetic-data bootstrap: jointly draw the canonical free parameters using
#' the full observed/model covariance in original coordinates, without refitting.
#' The symmetric correlation-root factor permits only roundoff repairs; materially
#' asymmetric or indefinite covariance is refused. Fixed zeros stay exact. Negative
#' nuisance-variance draws are not filtered or truncated before evaluating the effect.
#'
#' Both routes retain the original fitted effect as the point estimate and use
#' type-7 empirical quantiles. Every requested replicate is recorded in `@inference`
#' (schema `fiml-bootstrap-1`), including indices or draw IDs, reasons, source/RNG
#' provenance and retained/collected counts. Any failed, invalid or nonfinite required
#' replicate withholds the entire interval. Interruption returns an incomplete
#' length-`n_boot` result with interrupted/unattempted IDs and `NA` unresolved values.
#' Print, summary, tidy and changed-level `confint()` cannot report a survivor interval;
#' tidy distribution SD is also unavailable for withheld results. An all-success SD
#' is descriptive, not a robust standard error.
#'
#' The target is conditional on retained nonempty records. Assumptions include IID
#' jointly Gaussian data, ignorable MAR with distinct missingness/model parameters,
#' positivity and identified information. Retention normalization must be independent
#' of model parameters; independently empty MCAR records suffice. Arbitrary
#' value-dependent empty-row deletion and MNAR are not covered. Numerical verification
#' does not establish interval coverage; statistical admission remains deferred.
#' See the Methods and Formulas article, Bounded FIML, for the mathematical definition.
#' These source intervals were added in 0.17.0 and are withheld.
#'
#' ## Bootstrap Methods
#'
#' **Parametric Bootstrap** (`method = "parametric"`):
#' - Samples parameter vectors from \eqn{N(\hat{\theta}, \hat{\Sigma})}{N(theta-hat, Sigma-hat)}, drawn on the scale
#'   of the standard errors, so the scale of a variable does not matter (its distance from 0 can, see below)
#' - Needs an accurate covariance matrix: center a variable whose values are far from 0 compared with their spread
#'   (a year, a date) before you square it or multiply it. An inaccurate matrix gives a warning of class
#'   `medfit_warning_vcov_inaccurate`, or an error when it is unusable, where
#'   this can be detected
#' - Fast and efficient
#' - Assumes asymptotic normality of parameters, and takes `@vcov` as it is. For parallel mediators from `lm()`/`glm()`
#'   fits, `@vcov` holds the covariance between the mediator equations where it is estimated (see
#'   [extract_mediation()]). Where it is 0 (stated as zero, or not computed, as with sandwich standard errors or weights
#'   that differ) and the mediators' errors are correlated, the interval of the total indirect effect can be too narrow
#'   or too wide
#' - Holds the covariate means fixed; `options(medfit.covariate_mean_variance = TRUE)` changes standard errors, not the
#'   draws. For a population effect, use `method = "nonparametric"` with a statistic that computes the means again
#' - Recommended for most applications with n > 50
#' - Requires `mediation_data` argument
#'
#' **Nonparametric Bootstrap** (`method = "nonparametric"`):
#' - Resamples observations with replacement
#' - Refits models for each bootstrap sample
#' - More robust, no normality assumption
#' - Computationally intensive
#' - Use when normality is questionable or n is small
#' - Requires `data` argument
#'
#' **Plugin Estimator** (`method = "plugin"`):
#' - Computes point estimate only
#' - No confidence interval
#' - Fastest method
#' - Use for quick checks or when CI not needed
#' - Requires `mediation_data` argument
#'
#' ## Statistic Function
#'
#' The `statistic_fn` should be a function that:
#' - For parametric/plugin: Takes a named numeric vector of parameters
#' - For nonparametric: Takes a data frame
#' - Returns a single numeric value
#'
#' Common statistic functions for indirect effect:
#' ```r
#' # Using parameter names from MediationData
#' indirect_fn <- function(theta) {
#'   theta["m_X"] * theta["y_M"]
#' }
#' ```
#'
#' ## Parallel Processing
#'
#' Set `parallel = TRUE` to use multiple cores:
#' - Uses `parallel::mclapply()` on Unix systems; each task runs under its own seed drawn in the parent, so a
#'   `statistic_fn` that draws random numbers gives the same replicates for any `ncores`
#' - Falls back to sequential on Windows
#' - Automatically detects available cores
#'
#' ## Residual covariances of parallel mediators
#'
#' A `statistic_fn` that extracts or fits parallel mediators can raise the note or
#' warning about residual covariances that were not stated (classes
#' `medfit_message_residual_cov_estimated` and
#' `medfit_warning_residual_cov_not_computed`). The point estimate raises them
#' once, and every draw silences them, also under `options(warn = 2)`. The same
#' holds for `medfit_warning_residual_cov_fixed_unstated`, which a lavaan or sem
#' engine fit that leaves a pair out raises.
#'
#' ## Reproducibility
#'
#' Always set a seed for reproducible results:
#' ```r
#' bootstrap_mediation(..., seed = 12345)
#' ```
#'
#' Without `seed`, a bootstrap advances your session's random-number stream (the resamples and the task seeds are
#' drawn in it). Under `RNGkind(normal.kind = "Box-Muller")` R also keeps a cached normal draw outside
#' `.Random.seed`; the parametric, nonparametric and cluster routes discard it, so your next normal draws are the same
#' for every `parallel` and `ncores` but differ from a session that never ran the bootstrap.
#'
#' A fixed seed gives the same resamples for any `ncores`, and for sequential runs, because every
#' resample is drawn before the work is split across cores. This holds for the nonparametric and
#' cluster methods (earlier versions drew inside each worker). The statistic is still computed in the
#' workers, but each task runs under its own seed drawn in the parent after the resamples, so a
#' `statistic_fn` that uses random numbers gives the same replicates for any `ncores` and for a
#' sequential run (its stream differs from earlier versions). The caller's random number state after a
#' bootstrap also differs from earlier versions for every statistic: it advances by the task-seed
#' draws and by the point-estimate call, no longer by the replicates, so a second call without `seed`
#' gives different results. Floating-point results can differ in the last digits
#' when BLAS threads differ. The resamples are held in memory before the refits start: `n_boot` integer
#' vectors of length `n` (about `4 * n * n_boot` bytes; 800 MB for `n = 100000` and `n_boot = 2000`).
#'
#' @examples
#' # Fit mediation model
#' med_data <- fit_mediation(
#'   formula_y = outcome ~ treatment + mediator1 + covariate1 + covariate2,
#'   formula_m = mediator1 ~ treatment + covariate1 + covariate2,
#'   data = mediation_demo,
#'   treatment = "treatment",
#'   mediator = "mediator1"
#' )
#'
#' # Define indirect effect function
#' indirect_fn <- function(theta) theta["m_treatment"] * theta["y_mediator1"]
#'
#' # Plugin estimator (point estimate only, fastest)
#' result_plugin <- bootstrap_mediation(
#'   statistic_fn = indirect_fn,
#'   method = "plugin",
#'   mediation_data = med_data
#' )
#' print(result_plugin)
#'
#' \donttest{
#' # Parametric bootstrap (recommended for most applications)
#' result <- bootstrap_mediation(
#'   statistic_fn = indirect_fn,
#'   method = "parametric",
#'   mediation_data = med_data,
#'   n_boot = 1000,
#'   ci_level = 0.95,
#'   seed = 12345
#' )
#' print(result)
#'
#' # Nonparametric bootstrap (slower but more robust)
#' refit_fn <- function(boot_data) {
#'   fit_m <- lm(mediator1 ~ treatment + covariate1 + covariate2,
#'               data = boot_data)
#'   fit_y <- lm(outcome ~ treatment + mediator1 + covariate1 + covariate2,
#'               data = boot_data)
#'   unname(coef(fit_m)["treatment"] * coef(fit_y)["mediator1"])
#' }
#'
#' result_np <- bootstrap_mediation(
#'   statistic_fn = refit_fn,
#'   method = "nonparametric",
#'   data = mediation_demo,
#'   n_boot = 500,
#'   seed = 12345
#' )
#' print(result_np)
#' }
#'
#' \donttest{
#' if (requireNamespace("lme4", quietly = TRUE)) {
#' # Treatment assigned to whole clusters (needs lme4); formulas hold fixed
#' # effects only, the engine adds the random cluster intercept
#' set.seed(1)
#' J <- 30
#' id <- rep(seq_len(J), each = 6)
#' cdat <- data.frame(school = factor(id), X = sample(rep(0:1, J / 2))[id])
#' cdat$M <- 0.5 * cdat$X + rnorm(J, sd = 0.5)[id] + rnorm(J * 6)
#' cdat$Y <- 0.2 * cdat$X + 0.4 * cdat$M + rnorm(J, sd = 0.5)[id] + rnorm(J * 6)
#' # Resample whole clusters. A refit that is singular or does not converge is
#' # dropped, and the warning counts how many were
#' nie_of <- function(d) {
#'   unname(nie(fit_mediation(Y ~ X + M, M ~ X, data = d, treatment = "X",
#'                            mediator = "M", engine = "lmer",
#'                            cluster = "school")))
#' }
#' result_cluster <- bootstrap_mediation(
#'   nie_of, method = "nonparametric", data = cdat, cluster = "school",
#'   n_boot = 50, seed = 1
#' )
#' print(result_cluster)
#' }
#' }
#'
#' @seealso [BootstrapResult], [MediationData], [fit_mediation()]
#' @export
bootstrap_mediation <- function(statistic_fn,
                                method = c("parametric", "nonparametric", "plugin"),
                                mediation_data = NULL,
                                data = NULL,
                                n_boot = 1000L,
                                ci_level = 0.95,
                                parallel = FALSE,
                                ncores = NULL,
                                seed = NULL,
                                cluster = NULL,
                                ...,
                                source_fit = NULL,
                                effect = NULL) {
  if (!is.null(source_fit)) {
    .fiml_source_inference_guard()
    if (!missing(statistic_fn)) stop("statistic_fn must be omitted with source_fit", call. = FALSE)
    return(.bootstrap_fiml(source_fit, effect, method, missing(method), mediation_data, data,
                           n_boot, ci_level, parallel, ncores, seed, cluster,
                           length(substitute(list(...))) - 1L, match.call()))
  }
  if (!is.null(effect)) stop("effect requires source_fit", call. = FALSE)
  .sem_fiml_refuse(mediation_data, "bootstrap_mediation()")
  .sem_fiml_refuse(data, "bootstrap_mediation()")
  # --- Input Validation (using checkmate for fail-fast defensive programming) ---
  checkmate::assert_function(statistic_fn, .var.name = "statistic_fn")
  method <- match.arg(method)
  checkmate::assert_count(n_boot, positive = TRUE, .var.name = "n_boot")
  checkmate::assert_number(ci_level, lower = 0, upper = 1,
                           .var.name = "ci_level")
  checkmate::assert_flag(parallel, .var.name = "parallel")
  checkmate::assert_count(
    ncores, positive = TRUE, null.ok = TRUE,
    .var.name = "ncores"
  )
  checkmate::assert_int(seed, null.ok = TRUE, .var.name = "seed")
  checkmate::assert_string(cluster, null.ok = TRUE, .var.name = "cluster")
  if (!is.null(cluster) && method != "nonparametric") {
    stop("`cluster` resamples whole clusters and needs method = \"nonparametric\"; ",
         "the \"", method, "\" method does not resample data.", call. = FALSE)
  }

  # Set seed if provided
  if (!is.null(seed)) {
    set.seed(seed)
  }

  # Dispatch to appropriate method
  result <- switch(method,
    parametric = .bootstrap_parametric(
      mediation_data = mediation_data,
      statistic_fn = statistic_fn,
      n_boot = n_boot,
      ci_level = ci_level,
      parallel = parallel,
      ncores = ncores
    ),
    nonparametric = .bootstrap_nonparametric(
      data = data,
      statistic_fn = statistic_fn,
      n_boot = n_boot,
      ci_level = ci_level,
      parallel = parallel,
      ncores = ncores,
      cluster = cluster
    ),
    plugin = .bootstrap_plugin(
      mediation_data = mediation_data,
      statistic_fn = statistic_fn
    )
  )

  result
}


#' Draw parameter vectors from N(mu, Sigma)
#'
#' @description
#' `MASS::mvrnorm()` takes an eigen decomposition, whose rounding error is
#' relative to the largest variance: on `Sigma` itself, small variances are lost
#' next to a huge one (a covariate with tiny values), without a message. The
#' draws are therefore made from the correlation matrix and scaled back by the
#' standard errors. They use `n * length(mu)` normal numbers, as before.
#'
#' @param n Number of draws
#' @param mu Named numeric vector of estimates
#' @param Sigma Covariance matrix of the estimates
#' @param rounding `TRUE` when the caller found that rounding has destroyed
#'   information in `Sigma`, although it is positive semidefinite
#' @param hidden `TRUE` when `Sigma` comes from a function of the user and the
#'   design can have destroyed information that `Sigma` does not show, see
#'   `.mark_vcov_fun()`
#'
#' @return An `n` by `length(mu)` matrix with the names of `mu` as column names
#' @keywords internal
#' @noRd
.draw_parameters <- function(n, mu, Sigma, rounding = FALSE, hidden = FALSE) {
  Sigma <- .match_vcov_rows(Sigma, names(mu))
  if (!all(is.finite(mu)) || !all(is.finite(Sigma))) {
    stop("The estimates or their covariance matrix have missing or infinite values, so they cannot be used for the ",
         "parametric bootstrap. A term that the model could not estimate, or a fit without standard errors, can cause ",
         "this. method = \"nonparametric\" does not use this matrix.", call. = FALSE)
  }
  v <- diag(Sigma)
  if (any(v < 0)) {
    stop("The covariance matrix of the estimates has a negative variance (",
         paste((names(mu) %||% seq_along(mu))[v < 0], collapse = ", "),
         "), so it cannot be used for the parametric bootstrap. ", .draw_advice, call. = FALSE)
  }
  # A fixed parameter (variance 0) stays at its estimate
  s <- sqrt(v)
  fixed <- s == 0
  R <- .standardize_vcov(Sigma)
  if (any(abs(R[fixed, ]) > 1e-8, abs(R[, fixed]) > 1e-8)) {
    stop("The covariance matrix of the estimates cannot be used for the parametric bootstrap: a parameter with ",
         "variance 0 has a covariance with another one (",
         paste((names(mu) %||% seq_along(mu))[fixed], collapse = ", "), ").", call. = FALSE)
  }
  # The two triangles of a matrix from sandwich::vcovHC() differ by its rounding error. Their mean is far closer to the
  # right matrix than either one: in 743 simulated fits with raw covariates it left 174 wrong draws of the direct
  # effect, not 322.
  asymmetry <- max(abs(R - t(R)))
  R <- (R + t(R)) / 2
  # A robust covariance of nearly dependent covariates can have clearly negative eigenvalues from rounding. mvrnorm()
  # sets them to 0, which adds at most their size to a standardized variance, whatever the number of parameters (and
  # does not increase the Frobenius distance of R from the right one): up to 0.01 is little for one coefficient. (Its
  # own `tol` is relative to the largest eigenvalue, which grows with the number of correlated parameters.) A sum that
  # cancels (the intercept and those covariates) can be far off well before that, so the warning starts just above the
  # rounding of ordinary fits (about 1e-15). It caught all 174.
  lowest <- min(eigen(R, symmetric = TRUE, only.values = TRUE)$values)
  if (lowest < -0.01) {
    stop("The covariance matrix of the estimates cannot be used for the parametric bootstrap: it is far from positive ",
         "semidefinite (its correlation matrix has the eigenvalue ", signif(lowest, 2), "). ", .draw_advice,
         call. = FALSE)
  }
  if (rounding || hidden || lowest < -1e-12 || asymmetry > 0.01) {
    rlang::warn(
      paste0("The covariance matrix of the estimates is inaccurate (",
             if (lowest < -1e-12) {
               "not positive semidefinite"
             } else if (rounding) {
               "nearly singular"
             } else if (asymmetry > 0.01) {
               "not symmetric"
             } else {
               "or can be: it comes from `vcov_fun`, and terms of a model are nearly dependent"
             },
             "), so the parametric bootstrap interval can be wrong, above all for an effect that uses the intercept ",
             "or the covariates, such as the natural direct effect with a treatment-by-mediator product. ",
             .draw_advice),
      class = "medfit_warning_vcov_inaccurate"
    )
  }
  # mvrnorm() returns a vector for a single draw
  z <- matrix(MASS::mvrnorm(n = n, mu = rep(0, length(mu)), Sigma = R, tol = 0.01), nrow = n)
  z[, fixed] <- 0 # exact: eigen() need not return a zero row as exactly zero
  draws <- sweep(sweep(z, 2L, s, `*`), 2L, mu, `+`)
  colnames(draws) <- names(mu)
  draws
}


# Rows and columns in the order of the estimates, by name when both sides have the names of the estimates. Otherwise the
# order of the rows is taken as the order of the estimates, and only the columns are put in the order of the rows.
.match_vcov_rows <- function(Sigma, nm) {
  rows <- rownames(Sigma) %||% colnames(Sigma)
  cols <- colnames(Sigma) %||% rows
  if (is.null(rows) || anyDuplicated(rows) || !setequal(rows, cols)) return(Sigma)
  if (!setequal(rows, nm)) nm <- rows
  Sigma[match(nm, rows), match(nm, cols), drop = FALSE]
}


# Also used by .warn_vcov_inaccurate()
.center_advice <- paste(
  "The usual cause is a variable whose values are far from 0 compared with their spread, such as a year or a date,",
  "with its square or a product: center it before you square or multiply it, or remove a term, and fit again.",
  "For a covariate used only as day + I(day^2), poly(day, 2) in an lm() or glm() formula with an intercept",
  "also works."
)


.draw_advice <- paste(.center_advice, "method = \"nonparametric\" does not use this matrix.")

#' Parametric Bootstrap
#'
#' @description
#' Performs parametric bootstrap by sampling from the multivariate normal
#' distribution of parameter estimates.
#'
#' @param mediation_data MediationData object
#' @param statistic_fn Function to compute statistic
#' @param n_boot Number of bootstrap samples
#' @param ci_level Confidence level
#' @param parallel Use parallel processing?
#' @param ncores Number of cores
#'
#' @return BootstrapResult object
#' @keywords internal
#' @noRd
.bootstrap_parametric <- function(
  mediation_data,
  statistic_fn,
  n_boot,
  ci_level,
  parallel,
  ncores
) {
  # Validate mediation_data
  if (is.null(mediation_data)) {
    stop("mediation_data is required for parametric bootstrap", call. = FALSE)
  }
  .assert_param_mediation_data(mediation_data)

  # Check for MASS package
  if (!requireNamespace("MASS", quietly = TRUE)) {
    stop("MASS package is required for parametric bootstrap. ",
         "Install with: install.packages('MASS')", call. = FALSE)
  }

  # Extract parameters and vcov
  mu <- mediation_data@estimates
  Sigma <- mediation_data@vcov

  # Generate bootstrap parameter samples
  boot_params <- .draw_parameters(n_boot, mu, Sigma,
                                  rounding = .effects_lost_in_rounding(mediation_data) ||
                                    .coefficients_nearly_dependent(mediation_data),
                                  hidden = !is.null(attr(Sigma, "medfit_own_vcov")))

  # One seed per task, drawn in the parent after the parameter draws (a statistic that draws cannot depend on ncores)
  task_seeds <- .task_seeds(n_boot)

  # Compute statistic for each bootstrap sample
  if (parallel && .Platform$OS.type != "windows") {
    # Parallel processing (Unix only)
    n_cores <- ncores %||% max(1, parallel::detectCores() - 1)

    boot_estimates <- unlist(parallel::mclapply(
      seq_len(n_boot),
      function(i) .with_task_seed(task_seeds[i], .muffle_residual_cov(statistic_fn(boot_params[i, ]))),
      mc.cores = n_cores,
      mc.set.seed = FALSE
    ), use.names = FALSE)
    .discard_normal_cache()
  } else {
    # Sequential processing
    boot_estimates <- vapply(
      seq_len(n_boot),
      function(i) .with_task_seed(task_seeds[i], .muffle_residual_cov(statistic_fn(boot_params[i, ]))),
      numeric(1)
    )
  }

  # Compute point estimate and CI
  estimate <- statistic_fn(mu)
  .bootstrap_warn_extreme(boot_estimates, ci_level)
  alpha <- 1 - ci_level
  ci <- stats::quantile(boot_estimates, probs = c(alpha / 2, 1 - alpha / 2),
                        names = FALSE)

  # Create BootstrapResult
  BootstrapResult(
    estimate = estimate,
    ci_lower = ci[1],
    ci_upper = ci[2],
    ci_level = ci_level,
    boot_estimates = boot_estimates,
    n_boot = as.integer(n_boot),
    method = "parametric",
    call = NULL
  )
}


#' Nonparametric Bootstrap
#'
#' @description
#' Performs nonparametric bootstrap by resampling data with replacement.
#'
#' @param data Data frame
#' @param statistic_fn Function to compute statistic (receives data frame)
#' @param n_boot Number of bootstrap samples
#' @param ci_level Confidence level
#' @param parallel Use parallel processing?
#' @param ncores Number of cores
#' @param cluster Name of a cluster variable in `data`, or `NULL` for the row
#'   bootstrap.
#'
#' @return BootstrapResult object
#' @keywords internal
#' @noRd
.bootstrap_nonparametric <- function(
  data,
  statistic_fn,
  n_boot,
  ci_level,
  parallel,
  ncores,
  cluster = NULL
) {
  # Validate data
  checkmate::assert_data_frame(data, min.rows = 1, .var.name = "data")
  if (!is.null(cluster)) {
    checkmate::assert_choice(cluster, choices = names(data),
                             .var.name = "cluster (must be in data)")
    # Missing ids: split() leaves them out, so a drawn `NA` cluster would contribute no rows (#687). The raw test
    # also catches NaN; the string test catches a factor with an explicit NA level.
    if (anyNA(data[[cluster]]) || anyNA(as.character(data[[cluster]]))) {
      rlang::abort(
        sprintf("the cluster variable '%s' has missing values; drop those rows first", cluster),
        class = "medfit_error_bootstrap_cluster"
      )
    }
    return(.bootstrap_nonparametric_cluster(
      data, statistic_fn, n_boot, ci_level, parallel, ncores, cluster
    ))
  }

  n <- nrow(data)

  # Draw every resample in the parent, in order, before dispatch: a fixed seed then gives the same
  # resamples for any `ncores` and for sequential runs (workers would each draw from their own stream).
  draws <- lapply(seq_len(n_boot), function(i) sample.int(n, size = n, replace = TRUE))
  task_seeds <- .task_seeds(n_boot)

  # Bootstrap function
  boot_fn <- function(i) {
    boot_data <- data[draws[[i]], , drop = FALSE]

    # Compute statistic
    # The point estimate below repeats the covariate advisory (`.warn_moderated_paths()`) once.
    withCallingHandlers(
      tryCatch(
        .with_task_seed(task_seeds[i], .muffle_residual_cov(statistic_fn(boot_data))),
        error = function(e) NA_real_
      ),
      medfit_moderated_path = function(w) invokeRestart("muffleWarning"),
      medfit_nonlinear_path = function(w) invokeRestart("muffleWarning")
    )
  }

  # Generate bootstrap samples
  if (parallel && .Platform$OS.type != "windows") {
    # Parallel processing (Unix only)
    n_cores <- ncores %||% max(1, parallel::detectCores() - 1)

    boot_estimates <- unlist(parallel::mclapply(
      seq_len(n_boot),
      boot_fn,
      mc.cores = n_cores,
      mc.set.seed = FALSE
    ), use.names = FALSE)
    .discard_normal_cache()
  } else {
    # Sequential processing
    boot_estimates <- vapply(seq_len(n_boot), boot_fn, numeric(1))
  }

  # Remove NA values (failed bootstrap samples)
  n_failed <- sum(is.na(boot_estimates))
  # before the warning, which `options(warn = 2)` turns into the error the user sees
  if (n_boot - n_failed < 10) .bootstrap_stop_failed(statistic_fn, data)
  if (n_failed > 0) {
    .bootstrap_warn_failed(n_failed, n_boot)
    boot_estimates <- boot_estimates[!is.na(boot_estimates)]
  }

  # Compute point estimate (from original data)
  estimate <- statistic_fn(data)

  # Compute CI
  .bootstrap_warn_extreme(boot_estimates, ci_level)
  alpha <- 1 - ci_level
  ci <- stats::quantile(boot_estimates, probs = c(alpha / 2, 1 - alpha / 2),
                        names = FALSE)

  # Create BootstrapResult
  BootstrapResult(
    estimate = estimate,
    ci_lower = ci[1],
    ci_upper = ci[2],
    ci_level = ci_level,
    boot_estimates = boot_estimates,
    n_boot = as.integer(length(boot_estimates)),
    method = "nonparametric",
    call = NULL
  )
}


# Too few draws succeeded. A `residual_cov` that the models cannot take fails in every draw, and the draws drop the
# error: run the statistic once on the data, so that this error reaches the user.
.bootstrap_stop_failed <- function(statistic_fn, data) {
  refused <- c("medfit_error_residual_cov_invalid", "medfit_error_residual_cov_needs_joint_fit",
               "medfit_error_residual_cov_not_computed")
  tryCatch(suppressWarnings(suppressMessages(statistic_fn(data))),
           error = function(e) if (inherits(e, refused)) stop(e))
  stop("Too many bootstrap samples failed. Check your statistic_fn.", call. = FALSE)
}


#' Warn When the Replicates Cannot Support the Interval
#'
#' @description
#' The `boot` package's rule (`boot:::norm.inter()`): with `R` replicates, the interval probabilities `alpha` need
#' `1 < (R + 1) * alpha < R`. Below that an endpoint rests on the one or two most extreme replicates (medfit's type-7
#' quantile interpolates between them). `R` counts the non-missing replicates, the ones `quantile()` uses, so `Inf`
#' counts (unlike in `boot`, which drops it).
#'
#' @param boot_estimates Numeric vector of replicates.
#' @param ci_level Confidence level in (0, 1).
#' @return `TRUE` invisibly when the warning was signaled, else `FALSE`.
#' @keywords internal
#' @noRd
.bootstrap_warn_extreme <- function(boot_estimates, ci_level) {
  R <- sum(!is.na(boot_estimates))
  rk <- (R + 1) * c((1 - ci_level) / 2, (1 + ci_level) / 2)
  if (all(rk > 1 & rk < R)) {
    return(invisible(FALSE))
  }
  rlang::warn(
    sprintf(paste0("A %s%% interval from %d valid bootstrap replicates has endpoints that rest on the most extreme ",
                   "replicates; use a larger n_boot or a lower ci_level"),
            format(100 * ci_level, digits = 3), R),
    class = "medfit_warning_bootstrap_extreme_endpoints"
  )
  invisible(TRUE)
}


#' Warn About Failed Bootstrap Replicates
#'
#' @param n_failed Number of failed replicates.
#' @param n_boot Number requested.
#' @param n_flagged Number of those that were singular or non-convergent refits (cluster bootstrap), or `NULL`.
#' @return `NULL` invisibly.
#' @keywords internal
#' @noRd
.bootstrap_warn_failed <- function(n_failed, n_boot, n_flagged = NULL) {
  pct <- 100 * n_failed / n_boot
  share <- sprintf("%d of %d replicates, %s%%", n_failed, n_boot, if (pct < 1) "<1" else format(round(pct)))
  detail <- if (is.null(n_flagged)) {
    sprintf("(%s)", share)
  } else {
    sprintf("(%d of them singular or non-convergent refits; %s)", n_flagged, share)
  }
  rlang::warn(sprintf("%d bootstrap samples failed and were excluded %s", n_failed, detail),
              class = "medfit_warning_bootstrap_failed")
  invisible(NULL)
}


#' Seeds for the Bootstrap Tasks
#'
#' @description
#' ADR N-6: a task that draws random numbers must see a stream that does not depend on which worker ran it. The seeds
#' are drawn in the parent, after the resamples, and each task runs under its own (`.with_task_seed()`), in the
#' sequential path too, so a fixed `seed` gives the same replicates for any `ncores`. Drawing them after the resamples
#' leaves the resamples, and so the results of a statistic that does not draw, unchanged.
#'
#' @param n Number of tasks.
#' @return Integer vector of `n` seeds.
#' @keywords internal
#' @noRd
.task_seeds <- function(n) {
  sample.int(.Machine$integer.max, n)
}


#' Run an Expression Under a Task Seed
#'
#' @param seed Integer seed of the task.
#' @param expr Expression to evaluate.
#' @return The value of `expr`; the caller's RNG state is restored afterwards.
#' @keywords internal
#' @noRd
.with_task_seed <- function(seed, expr) {
  envir <- globalenv()
  had_seed <- exists(".Random.seed", envir = envir, inherits = FALSE)
  old <- if (had_seed) get(".Random.seed", envir = envir, inherits = FALSE)
  on.exit(
    if (had_seed) {
      assign(".Random.seed", old, envir = envir) # nolint: object_name_linter.
    } else if (exists(".Random.seed", envir = envir, inherits = FALSE)) {
      rm(".Random.seed", envir = envir)
    },
    add = TRUE
  )
  # after the restore above: a statistic that drew an odd number of normals leaves a cached one under Box-Muller
  on.exit(.discard_normal_cache(), add = TRUE)
  set.seed(seed)
  expr
}


#' Discard the Cached Normal Draw of Box-Muller
#'
#' @description
#' Under `RNGkind(normal.kind = "Box-Muller")` R keeps the second normal of a pair outside `.Random.seed`, and
#' `set.seed()` (so every task run under `.with_task_seed()`) discards it, while a forked worker never touches the
#' parent's copy. Calling this in the parent after a parallel run discards the cache there too, so the caller's later
#' normal draws are the same for any `parallel` and `ncores` (#711). Nothing changes for other normal generators or
#' when no random seed exists. The caller's cached normal is lost in every path; it cannot be restored from R.
#'
#' @return `NULL`, invisibly.
#' @keywords internal
#' @noRd
.discard_normal_cache <- function() {
  envir <- globalenv()
  if (identical(RNGkind()[2L], "Box-Muller") && exists(".Random.seed", envir = envir, inherits = FALSE)) {
    old <- get(".Random.seed", envir = envir, inherits = FALSE)
    set.seed(1L)
    assign(".Random.seed", old, envir = envir) # nolint: object_name_linter.
  }
  invisible(NULL)
}


#' Silence the Residual Covariance Signals of a Draw
#'
#' The point estimate, computed outside, tells the user once what was assumed about the residual covariances of
#' parallel mediators; the draws repeat nothing, and none counts as failed for it, also under `options(warn = 2)`.
#'
#' @param expr Expression to evaluate.
#' @return The value of `expr`.
#' @keywords internal
#' @noRd
.muffle_residual_cov <- function(expr) {
  withCallingHandlers(
    expr,
    medfit_message_residual_cov_estimated = function(m) invokeRestart("muffleMessage"),
    medfit_warning_residual_cov_not_computed = function(w) invokeRestart("muffleWarning"),
    medfit_warning_residual_cov_fixed_unstated = function(w) invokeRestart("muffleWarning")
  )
}


#' Give Each Drawn Cluster a Fresh Id
#'
#' @description
#' Stacks the rows of the drawn clusters, in draw order, and replaces the
#' cluster variable by one new id per *draw*, so a cluster drawn twice becomes
#' two clusters. Without this, a refit would see the repeated cluster as one
#' bigger cluster. A separately named function so a test can plant the
#' no-relabeling defect.
#'
#' @param data Data frame.
#' @param cluster Name of the cluster variable.
#' @param ids The drawn cluster values (length J, with repeats).
#' @return `data` restricted to the drawn rows, with a new `cluster` column of
#'   the original type holding the draw number.
#' @keywords internal
#' @noRd
.relabel_clusters <- function(data, cluster, ids) {
  rows <- split(seq_len(nrow(data)), as.character(data[[cluster]]))
  # By position: indexing a list by the name "" returns NULL, which would drop that cluster's rows.
  picked <- rows[match(as.character(ids), names(rows))]
  out <- data[unlist(picked, use.names = FALSE), , drop = FALSE]
  draw <- rep(seq_along(picked), lengths(picked))
  out[[cluster]] <- if (is.factor(data[[cluster]])) {
    factor(draw, levels = seq_along(picked))
  } else if (is.numeric(data[[cluster]])) {
    draw
  } else {
    as.character(draw)
  }
  rownames(out) <- NULL
  out
}


#' Cluster Bootstrap
#'
#' @description
#' Resamples whole clusters with replacement (Field and Welsh 2007 is cited
#' only for resampling whole clusters), relabels them, and refits. A refit
#' that is singular or warns about convergence counts as a failure (D14): it is
#' excluded, its messages are suppressed, and the count goes into the warning.
#' The few-cluster advisory (class `medfit_few_clusters`) is muffled without
#' counting, since resampling a handful of clusters is what it recommends.
#'
#' @inheritParams .bootstrap_nonparametric
#' @return BootstrapResult object
#' @keywords internal
#' @noRd
.bootstrap_nonparametric_cluster <- function(data, statistic_fn, n_boot, ci_level,
                                             parallel, ncores, cluster) {
  values <- unique(data[[cluster]])
  J <- length(values)

  # Pre-drawn in the parent so a fixed seed does not depend on `ncores` (see .bootstrap_nonparametric()).
  draws <- lapply(seq_len(n_boot), function(i) values[sample.int(J, J, replace = TRUE)])
  task_seeds <- .task_seeds(n_boot)

  boot_fn <- function(i) {
    ids <- draws[[i]]
    boot_data <- .relabel_clusters(data, cluster, ids)
    flagged <- FALSE
    # muffled inside these handlers, which would count a note that names a mediator "singular" as a singular fit
    est <- withCallingHandlers(
      tryCatch(.with_task_seed(task_seeds[i], .muffle_residual_cov(statistic_fn(boot_data))),
               error = function(e) NA_real_),
      warning = function(w) {
        # The few-cluster advisory (extract-lmer.R) is not a failed refit: a cluster bootstrap exists
        # because of it, and counting it would discard every replicate below 25 clusters. Nor is the
        # covariate advisory of `.warn_moderated_paths()`.
        if (!inherits(w, c("medfit_few_clusters", "medfit_moderated_path", "medfit_nonlinear_path"))) flagged <<- TRUE
        invokeRestart("muffleWarning")
      },
      message = function(m) {
        if (grepl("singular", conditionMessage(m), fixed = TRUE)) flagged <<- TRUE
        invokeRestart("muffleMessage")
      }
    )
    c(estimate = if (flagged) NA_real_ else unname(est), flagged = flagged)
  }

  if (parallel && .Platform$OS.type != "windows") {
    n_cores <- ncores %||% max(1, parallel::detectCores() - 1)
    res <- do.call(rbind, parallel::mclapply(seq_len(n_boot), boot_fn,
                                             mc.cores = n_cores, mc.set.seed = FALSE))
    .discard_normal_cache()
  } else {
    res <- t(vapply(seq_len(n_boot), boot_fn, numeric(2)))
  }
  boot_estimates <- res[, "estimate"]
  n_flagged <- sum(res[, "flagged"] == 1)
  n_failed <- sum(is.na(boot_estimates))
  if (n_boot - n_failed < 10) .bootstrap_stop_failed(statistic_fn, data)
  if (n_failed > 0) {
    .bootstrap_warn_failed(n_failed, n_boot, n_flagged)
    boot_estimates <- boot_estimates[!is.na(boot_estimates)]
  }

  estimate <- statistic_fn(data)
  .bootstrap_warn_extreme(boot_estimates, ci_level)
  alpha <- 1 - ci_level
  ci <- stats::quantile(boot_estimates, probs = c(alpha / 2, 1 - alpha / 2),
                        names = FALSE)
  BootstrapResult(
    estimate = estimate,
    ci_lower = ci[1],
    ci_upper = ci[2],
    ci_level = ci_level,
    boot_estimates = boot_estimates,
    n_boot = as.integer(length(boot_estimates)),
    method = "nonparametric",
    call = NULL
  )
}


#' Plugin Estimator
#'
#' @description
#' Computes point estimate only (no confidence interval).
#'
#' @param mediation_data MediationData object
#' @param statistic_fn Function to compute statistic
#'
#' @return BootstrapResult object
#' @keywords internal
#' @noRd
.bootstrap_plugin <- function(mediation_data, statistic_fn) {
  # Validate mediation_data
  if (is.null(mediation_data)) {
    stop("mediation_data is required for plugin method", call. = FALSE)
  }
  .assert_param_mediation_data(mediation_data)

  # Compute point estimate
  estimate <- statistic_fn(mediation_data@estimates)

  # Create BootstrapResult with NA for CI values
  BootstrapResult(
    estimate = estimate,
    ci_lower = NA_real_,
    ci_upper = NA_real_,
    ci_level = NA_real_,
    boot_estimates = numeric(0),
    n_boot = 0L,
    method = "plugin",
    call = NULL
  )
}


#' Validate a Mediation Data Object for Parameter-Based Bootstrap
#'
#' @description
#' The parametric and plugin methods only read `@estimates` and `@vcov`, which
#' every mediation data class carries with matching names (including the path
#' aliases such as `a`, `d1`, `b1`, `c_prime`). Accept any of them rather than
#' only `MediationData`, which the other classes do not inherit from.
#'
#' @param x Object to check
#'
#' @return `x`, invisibly; errors if `x` is not a supported class
#' @keywords internal
#' @noRd
.assert_param_mediation_data <- function(x) {
  supported <- list(
    MediationData, SerialMediationData,
    ParallelMediationData, InteractionMediationData, JointMediationData,
    ClusterMediationData, TwoLevelMediationData, TwoLevelParallelMediationData
  )
  ok <- any(vapply(supported, function(cls) S7::S7_inherits(x, cls), logical(1)))
  if (!ok) {
    stop("mediation_data must be a MediationData, SerialMediationData, ",
         "ParallelMediationData, InteractionMediationData, ",
         "JointMediationData, ClusterMediationData, TwoLevelMediationData, or ",
         "TwoLevelParallelMediationData object",
         call. = FALSE)
  }
  invisible(x)
}


#' Null Coalescing Operator
#'
#' @description
#' Returns the left-hand side if not NULL, otherwise the right-hand side.
#'
#' @param x Left-hand side value
#' @param y Right-hand side value (default)
#'
#' @return x if not NULL, otherwise y
#' @keywords internal
#' @noRd
`%||%` <- function(x, y) {  # nolint: object_name_linter.
  if (is.null(x)) y else x
}
