# Reference text for the `settings` argument of print() and summary() of SEMFit (D5/D6).
#
# legacy_print_semfit() and legacy_print_summary_semfit() are verbatim copies of the print code on origin/dev
# (c6215370), before the settings registry: `settings = "none"` must reproduce them byte for byte. They call the
# package's own unchanged helpers (.sem_se_label() and friends) through the package namespace.
#
# ss_cases() builds the fits the byte-for-byte checks and the frozen baseline use; its seeds are fixed.

legacy_print_semfit <- function(x, ...) {
  .sem_validate_fit_search(x)
  cat("SEMFit (native maximum likelihood)\n")
  if (.sem_fiml_is(x)) {
    .sem_fiml_require(x)
    cat("  FIML, random X; retained partial rows (only all-empty rows dropped)\n")
  }
  cat("==================================\n\n")
  cat(sprintf("  Observations:  %d", x@n_obs))
  if (x@n_dropped > 0L) cat(sprintf(" (%d dropped for missing values)", x@n_dropped))
  cat("\n")
  cat(sprintf("  Parameters:    %d free, %s df\n", .sem_n_free(x), format(x@df)))
  cat(sprintf("  Information:   %s\n", .sem_information_label(x@information, x@diagnostics$se_type)))
  if (!is.null(x@diagnostics$se_type)) {
    se_label <- .sem_se_label(x@diagnostics$se_type, .sem_n_clusters(x))
    cat(sprintf("  Std. errors:   %s%s\n", se_label, if (!is.null(x@internals$weights)) ", sampling weights" else ""))
  }
  cat(sprintf("  Converged:     %s\n", ifelse(x@converged, "Yes", "No")))
  evidence <- x@internals$search_evidence
  if (!is.null(evidence)) {
    cat(sprintf("  Search:        %s (branch coverage, not global optimality)\n", evidence$coverage))
  }
  reason <- .sem_modeltest_reason(x)
  if (!is.null(reason)) cat(sprintf("  Note:          %s\n", .sem_modeltest_note(reason)))
  note <- .sem_fixed_x_note(x@internals$fixed_x)
  if (!is.null(note)) cat(sprintf("  %s\n", note))
  act <- c(x@diagnostics$active_bounds, x@diagnostics$active_constraints)
  if (length(act)) cat(sprintf("  Active:        %s\n", paste(act, collapse = ", ")))
  if (length(x@diagnostics$improper)) {
    cat(sprintf("  Improper:      %s\n", paste(x@diagnostics$improper, collapse = "; ")))
  }
  if (nrow(x@defined)) {
    cat("\nDefined parameters:\n")
    for (i in seq_len(nrow(x@defined))) {
      cat(sprintf("  %-12s %9.4f  (SE %.4f)\n", x@defined$name[i], x@defined$est[i], x@defined$se[i]))
    }
  }
  cat("\nUse summary() for the parameter table and diagnostics.\n")
  invisible(x)
}

legacy_print_summary_semfit <- function(x, ...) {
  cat("Summary of SEMFit\n")
  fiml <- identical(x$likelihood$method, "fiml")
  if (fiml) cat("FIML, random X; retained partial rows\n")
  cat("=================\n\n")
  cat(sprintf("Observations: %d", x$n_obs))
  if (x$n_dropped > 0L) {
    cat(sprintf(if (fiml) " (%d all-empty rows dropped)" else
                  " (%d dropped for missing values, listwise deletion)", x$n_dropped))
  }
  cat("\n")
  cat(sprintf("Degrees of freedom: %s\n", format(x$df)))
  if (!is.null(x$model_test_note)) cat("Note: ", x$model_test_note, "\n", sep = "")
  cat(sprintf("Information: %s\n", .sem_information_label(x$information, x$diagnostics$se_type)))
  if (!is.null(x$diagnostics$se_type)) {
    cat(sprintf("Standard errors: %s\n", .sem_se_label(x$diagnostics$se_type, x$n_clusters)))
  }
  cat(sprintf("Converged: %s\n", ifelse(x$converged, "Yes", "No")))
  optimum <- x$diagnostics$optimum
  if (!is.null(optimum) && optimum$status %in% c("disagreed", "single")) {
    cat(sprintf("Optimum: %s (%d of %d starts accepted)\n", optimum$status,
                optimum$n_accepted, optimum$n_starts))
  }
  note <- .sem_fixed_x_note(x$fixed_x)
  if (!is.null(note)) cat(note, "\n", sep = "")
  cat("\nParameters:\n")
  out <- x$coefficients
  out[c("est", "se", "z")] <- lapply(out[c("est", "se", "z")], function(v) round(v, 4))
  out$p <- format.pval(x$coefficients$p, digits = 3, eps = 1e-4)
  out$p[is.na(x$coefficients$p)] <- ""
  print(out, row.names = FALSE, na.print = "")
  if (nrow(x$defined)) {
    cat("\nDefined parameters:\n")
    d <- x$defined[c("name", "expr", "est", "se")]
    d[c("est", "se")] <- lapply(d[c("est", "se")], function(v) round(v, 4))
    print(d, row.names = FALSE)
  }
  dg <- x$diagnostics
  none <- function(v, empty) if (length(v)) paste(v, collapse = ", ") else empty
  cat("\nDiagnostics:\n")
  cat(sprintf("  Optimizer status: %s; stationarity %.2e; retries %d\n", format(dg$status), dg$decrement,
              dg$retries))
  cat(sprintf("  Active bounds: %s\n", none(dg$active_bounds, "none")))
  cat(sprintf("  Active constraints: %s\n", none(dg$active_constraints, "none")))
  cat(sprintf("  Improper solution: %s\n", none(dg$improper, "no")))
  cat(sprintf("  Multiplier sign check: %s\n", dg$sign_check))
  invisible(x)
}

ss_data <- function(n = 200L, seed = 7L) {
  withr::local_seed(seed)
  x <- stats::rnorm(n)
  c1 <- stats::rnorm(n)
  m <- 0.5 * x + 0.3 * c1 + stats::rnorm(n)
  y <- 0.4 * m + 0.2 * x + 0.2 * c1 + stats::rnorm(n)
  data.frame(X = x, M = m, Y = y, C = c1)
}

ss_model <- "M ~ a*X + C\nY ~ b*M + X + C\nab := a*b"

ss_data_twolevel <- function(seed = 11L) {
  withr::local_seed(seed)
  g <- 40L
  size <- 6L
  cl <- rep(seq_len(g), each = size)
  ux <- stats::rnorm(g)[cl]
  x <- ux * 0.7 + stats::rnorm(g * size)
  um <- stats::rnorm(g)[cl]
  m <- 0.5 * x + 0.4 * um + stats::rnorm(g * size)
  uy <- stats::rnorm(g)[cl]
  y <- 0.4 * m + 0.2 * x + 0.4 * uy + stats::rnorm(g * size)
  data.frame(cluster = cl, X = x, M = m, Y = y)
}

ss_model_twolevel <- "level: 1\n  M ~ X\n  Y ~ M + X\nlevel: 2\n  M ~ X\n  Y ~ M + X\n"

# Fits used by the byte checks: ML, MLR, MLF, MLM, a two-level fit, a FIML fit and a weighted (sandwich) fit. Built
# once per test run: every test of the settings files reads them, and fitting them dominates the cost.
ss_cache <- new.env(parent = emptyenv())
ss_cases <- function() {
  if (is.null(ss_cache$cases)) ss_cache$cases <- ss_build_cases()
  ss_cache$cases
}

ss_build_cases <- function() {
  d <- ss_data()
  dm <- d
  dm$M[c(5, 40, 90)] <- NA
  dm$Y[c(12, 60)] <- NA
  list(
    ml = fit_sem(ss_model, d),
    mlr = fit_sem(ss_model, d, estimator = "MLR"),
    mlf = fit_sem(ss_model, d, estimator = "MLF"),
    mlm = fit_sem(ss_model, d, estimator = "MLM"),
    twolevel = suppressWarnings(fit_sem(ss_model_twolevel, ss_data_twolevel(), cluster = "cluster")),
    fiml = fit_sem("M ~ X\nY ~ M + X", dm, missing = "fiml", fixed_x = FALSE),
    weighted = suppressMessages(fit_sem(ss_model, d, weights = rep(c(1, 2), length.out = nrow(d)),
                                        se_type = "sandwich"))
  )
}

ss_capture <- function(fit) {
  list(print = utils::capture.output(legacy_print_semfit(fit)),
       summary = utils::capture.output(legacy_print_summary_semfit(summary(fit))))
}

# A hand-built SEMFit (no optimizer, no platform dependence); the snapshots and the registry tests use it.
hand_semfit <- function(internals = list()) {
  theta <- c(a = 0.5, b = 0.4, `Y~X` = 0.2, `M~~M` = 0.8, `Y~~Y` = 0.7, `X~~X` = 1)
  vc <- diag(c(0.0025, 0.0016, 0.0009, 0.01, 0.008, 0.012))
  dimnames(vc) <- list(names(theta), names(theta))
  tab <- data.frame(
    lhs = c("M", "Y", "Y", "M", "Y", "X"), op = c("~", "~", "~", "~~", "~~", "~~"),
    rhs = c("X", "M", "X", "M", "Y", "X"), label = c("a", "b", "", "", "", ""),
    free = TRUE, est = unname(theta), se = sqrt(diag(vc)), stringsAsFactors = FALSE
  )
  dat <- data.frame(X = seq(-1, 1, length.out = 20), M = 0, Y = 0)
  SEMFit(
    theta = theta, vcov = vc, table = tab,
    defined = data.frame(name = "ab", expr = "a*b", est = 0.2, se = 0.0316, stringsAsFactors = FALSE),
    f = 0.0123, n_obs = 20L, n_dropped = 2L, df = 1, information = "observed", converged = TRUE,
    data = dat, model = "M ~ a*X\nY ~ b*M + X\nab := a*b",
    diagnostics = list(status = 4L, decrement = 2.5e-8, retries = 0L, active_bounds = "M~~M",
                       active_constraints = character(), improper = character(), sign_check = "ok"),
    internals = internals, call = NULL
  )
}
