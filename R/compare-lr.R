# Comparison engines for constrained LR fits (#249). T1: the detection rules, pure functions on injected results.
#
# medfit's own product-null test (`mbco_sem()`) is the reference. An external engine (lavaan, OpenMx) is run on the same
# model; `.lr_assess()` judges each run. Evidence rules (grill 2026-10-21, decision 2): a warning needs observed
# evidence, never an LR value alone (a valid fit has LR = 0 when the unrestricted optimum already satisfies the
# null), and an unresolved reference or a model mismatch assigns no fault to either side.

# Tolerance scale shared with the nonlinear profile gate: |dLR| <= tol * max(1, LR_medfit).
.lr_tol <- 1e-4
# A product constraint is violated when |a*b| of the returned fit, in the natural units of the product, exceeds this.
.lr_constraint_tol <- 1e-4
# The unrestricted fits agree when the largest scaled estimate difference is below this.
.lr_precheck_tol <- 1e-4

# `reference`: list(lr, accepted, est, fit) from medfit (accepted = every branch fit accepted with a comparable
# likelihood; `fit` the unrestricted discrepancy on the LR scale).
# `engines`: list of list(engine, version, est, fit, runs = list(list(start, lr, converged, residual, residual_scale,
# jac_zero_at_start))); `residual` is |a*b| of the returned fit and `residual_scale` the natural unit of that
# product, so feasibility does not depend on the units of the variables.
# Returns list(verdict = agree | disagree | unresolved, reason, runs = data.frame, conditions = list of warnings).
.lr_assess <- function(reference, engines, tolerance = .lr_tol, constraint_tol = .lr_constraint_tol,
                       precheck_tol = .lr_precheck_tol) {
  scale <- tolerance * max(1, reference$lr)
  rows <- list()
  conditions <- list()
  reasons <- character()
  for (eng in engines) {
    mismatch <- .lr_precheck(reference, eng, precheck_tol)
    if (length(mismatch)) {
      reasons <- c(reasons, sprintf("the unrestricted %s fit differs from medfit's: %s", eng$engine, mismatch))
    }
    for (run in eng$runs) {
      resid <- run$residual / (if (is.null(run$residual_scale)) 1 else run$residual_scale)
      status <- if (!isTRUE(reference$accepted) || length(mismatch)) {
        "unresolved"
      } else if (!isTRUE(run$converged) || !is.finite(run$lr)) {
        "failed"
      } else if (!is.finite(resid)) {
        "unchecked"
      } else if (resid > constraint_tol) {
        "constraint_violated"
      } else if (run$lr > reference$lr + scale) {
        "above_reference"
      } else if (run$lr < reference$lr - scale) {
        "below_reference"
      } else {
        "agree"
      }
      cnd <- .lr_condition(status, eng, run, reference)
      if (!is.null(cnd)) {
        conditions[[length(conditions) + 1L]] <- cnd
      }
      rows[[length(rows) + 1L]] <- data.frame(
        engine = eng$engine, version = eng$version, start = run$start, lr = run$lr,
        converged = isTRUE(run$converged), residual = resid, status = status, stringsAsFactors = FALSE
      )
    }
  }
  runs <- do.call(rbind, rows)
  if (!isTRUE(reference$accepted)) {
    reasons <- c("medfit has no accepted comparable result for the null (a refit was not accepted)", reasons)
  }
  open <- runs$status %in% c("unresolved", "failed", "unchecked")
  verdict <- if (any(runs$status %in% c("constraint_violated", "above_reference", "below_reference"))) {
    "disagree"
  } else if (any(open)) {
    "unresolved"
  } else {
    "agree"
  }
  if (identical(verdict, "unresolved") && any(runs$status[open] %in% c("failed", "unchecked"))) {
    o <- runs[open & runs$status %in% c("failed", "unchecked"), ]
    reasons <- c(reasons, sprintf("%s %s start %s", o$engine, o$start, o$status))
  }
  list(verdict = verdict, reason = paste(reasons, collapse = "; "), runs = runs, conditions = conditions)
}

# Why the engine's unrestricted fit cannot be compared with medfit's, or character(0) when it can: the parameter sets
# must match exactly, the estimates agree (scaled by max(1, |medfit|)) and the unrestricted discrepancy agrees on the
# same LR scale. Anything unavailable counts as a failure, never as agreement.
.lr_precheck <- function(reference, eng, tol) {
  ref_est <- reference$est
  eng_est <- eng$est
  missing_in_eng <- setdiff(names(ref_est), names(eng_est))
  extra_in_eng <- setdiff(names(eng_est), names(ref_est))
  if (!length(ref_est) || length(missing_in_eng) || length(extra_in_eng)) {
    return(sprintf("parameter sets differ (missing: %s; extra: %s)",
                   if (length(missing_in_eng)) paste(missing_in_eng, collapse = ", ") else "none",
                   if (length(extra_in_eng)) paste(extra_in_eng, collapse = ", ") else "none"))
  }
  gap <- abs(eng_est[names(ref_est)] - ref_est) / pmax(1, abs(ref_est))
  off <- names(ref_est)[!is.finite(gap) | gap > tol]
  if (length(off)) {
    return(sprintf("estimates differ on %s", paste(off, collapse = ", ")))
  }
  if (!is.finite(reference$fit) || !is.finite(eng$fit %||% NA_real_)) {
    return("unrestricted discrepancy unavailable")
  }
  if (abs(eng$fit - reference$fit) / max(1, abs(reference$fit)) > tol) {
    return("unrestricted discrepancy differs")
  }
  character()
}

.lr_condition <- function(status, eng, run, reference) {
  who <- sprintf("%s %s", eng$engine, eng$version)
  start <- sprintf("%s start", run$start)
  if (identical(status, "constraint_violated")) {
    jac <- if (isTRUE(run$jac_zero_at_start)) " The constraint's Jacobian is zero at the start." else ""
    rlang::warning_cnd(
      class = c("medfit_warning_engine_constraint_dropped", "medfit_warning_engine_comparison"),
      message = sprintf(paste0("%s returned a fit that violates the product constraint (|a*b| = %s in natural units) ",
                               "from the %s; the constraint may have been dropped.%s Compare with medfit's result ",
                               "before using its statistic."), who,
                        format(run$residual / (if (is.null(run$residual_scale)) 1 else run$residual_scale),
                               digits = 3), start, jac)
    )
  } else if (identical(status, "above_reference")) {
    rlang::warning_cnd(
      class = c("medfit_warning_engine_statistic_above_max", "medfit_warning_engine_comparison"),
      message = sprintf(paste0("%s returned a statistic (%s) above the restricted maximum found by medfit (%s) from ",
                               "the %s; the constrained fit may have stopped at a worse point."), who,
                        format(run$lr, digits = 6), format(reference$lr, digits = 6), start)
    )
  }
}

# Raise each condition of an assessment as a classed warning.
.lr_signal <- function(assessment) {
  for (cnd in assessment$conditions) {
    rlang::cnd_signal(cnd)
  }
  invisible(assessment)
}

# ---- reference and the lavaan adapter (#249 T2) --------------------------------------------------------------------

# Why compare_lr() cannot run this fit, or NULL when it can. Only observed-variable covariance models are supported
# (grill P3): every other construct is refused with its name, never translated silently.
# Both adapters pose a saturated mean structure and the `fixed_x` set (lavaan T4b, OpenMx T4c).
.lr_unsupported <- function(object) {
  tab <- object@table
  model <- object@model
  internals <- object@internals
  if (any(tab$op == "=~")) {
    return("latent variables")
  }
  if (any(grepl(":", c(tab$lhs, tab$rhs), fixed = TRUE))) {
    return("product terms")
  }
  if (!is.null(internals$weights)) {
    return("case weights")
  }
  if (length(internals$factors)) {
    return("factor covariates")
  }
  if (grepl("\\b(start|lower|upper)\\s*\\(", model)) {
    return("start, lower or upper modifiers")
  }
  if (grepl("==|<|>", model)) {
    return("constraints in the model (give the unrestricted fit)")
  }
  # A non-free row is posed only when medfit fixed it through `fixed_x` (an exogenous moment at its sample value,
  # written to the engine as a fixed row); any other fixed row is the user's and is refused.
  fixed_set <- if (is.null(tab$fixed_x)) rep(FALSE, nrow(tab)) else tab$fixed_x %in% TRUE
  user_fixed <- !tab$free & !fixed_set
  # A mean structure is supported only when saturated: every intercept outside the fixed set is free.
  if (any(user_fixed & tab$op == "~1")) {
    return("fixed or constrained intercepts (only a saturated mean structure is compared)")
  }
  lab <- tab$label[tab$free]
  if (any(user_fixed) || anyDuplicated(lab[nzchar(lab)]) > 0L) {
    return("fixed or shared parameters (the engines would pose a different model)")
  }
  NULL
}

# Free parameters of a fit table keyed by "lhs op rhs", so medfit's and an engine's parameter sets can be compared.
.lr_key_est <- function(lhs, op, rhs, est) {
  stats::setNames(est, paste(lhs, op, rhs))
}

# medfit's side of the comparison: the product-null LR from `mbco_sem()` (the minimum over the zero-product branches),
# whether every branch fit was accepted, the unrestricted estimates and discrepancy.
.lr_reference <- function(object, paths) {
  # compare_lr() compares plain likelihood ratios in both engines, so the robust-difference caveat does not apply
  mbco <- withCallingHandlers(
    mbco_sem(object, paths = paths),
    medfit_warning_robust_difference = function(w) invokeRestart("muffleWarning")
  )
  tests <- mbco$tests
  free <- object@table[object@table$free, ]
  list(
    lr = if (all(is.finite(tests$diff_ll))) min(tests$diff_ll) else NA_real_,
    accepted = all(tests$converged) && all(is.finite(tests$diff_ll)),
    est = .lr_key_est(free$lhs, free$op, free$rhs, free$est),
    fit = object@n_obs * object@f,
    ledger = mbco$ledger
  )
}

# The natural unit of the product of the named regression paths: the product of sd(response) / sd(predictor), so a
# residual |a*b| is judged against how large those paths can plausibly be in the data's units.
.lr_residual_scale <- function(object, paths) {
  tab <- object@table
  unit <- vapply(paths, function(p) {
    row <- tab[tab$op == "~" & tab$label == p, ][1L, ]
    stats::sd(object@data[[row$lhs]]) / stats::sd(object@data[[row$rhs]])
  }, numeric(1))
  prod(unit)
}

# The lavaan model for a fit: its syntax plus its `fixed_x` set written as fixed rows at the values medfit fixed (the
# N-denominator sample moments of the rows the fit used), `x ~~ <s_xy>*y` and, with a mean structure, `x ~ <mean>*1`.
# lavaan's own fixed.x is all-or-nothing and would also fix a variable the model frees (a lenient subset), so it stays
# off and the rows carry the set (T4a note, planning/specs/NOTE-compare-lr-fixed-set-2026-10-24.md).
.lr_lavaan_model <- function(object) {
  fixed.x <- FALSE
  tab <- object@table
  rows <- character()
  if (!fixed.x && !is.null(tab$fixed_x)) {
    fx <- tab[tab$fixed_x %in% TRUE, ]
    fmt <- function(x) formatC(x, digits = 17, format = "g")
    rows <- ifelse(fx$op == "~1", sprintf("%s ~ %s*1", fx$lhs, fmt(fx$est)),
                   sprintf("%s ~~ %s*%s", fx$lhs, fmt(fx$est), fx$rhs))
  }
  list(model = paste(c(object@model, rows), collapse = "\n"), fixed.x = fixed.x,
       meanstructure = isTRUE(object@internals$ram$has_mean))
}

.lr_lavaan_fit <- function(spec, model, data, start) {
  fit <- tryCatch(
    suppressWarnings(lavaan::lavaan(model, data = data, fixed.x = spec$fixed.x, meanstructure = spec$meanstructure,
                                    int.ov.free = spec$meanstructure, auto.var = TRUE, auto.cov.y = TRUE,
                                    start = start)),
    error = function(e) NULL
  )
  if (is.null(fit) || !isTRUE(lavaan::lavInspect(fit, "converged"))) {
    return(NULL)
  }
  fit
}

# lavaan run on the same model and data, from lavaan's default start and from its "simple" start (the paths at 0, the
# start at which OpenMx drops a product constraint, grill P4). Returns the engine record `.lr_assess()` takes.
.lr_engine_lavaan <- function(object, paths) {
  if (!requireNamespace("lavaan", quietly = TRUE)) {
    stop("the lavaan package is needed for engine = \"lavaan\"; install it first.", call. = FALSE)
  }
  why <- .lr_unsupported(object)
  if (!is.null(why)) {
    stop(sprintf("compare_lr() does not support %s; it compares observed-variable models only.", why),
         call. = FALSE)
  }
  spec <- .lr_lavaan_model(object)
  model <- spec$model
  data <- object@data
  null_model <- paste0(model, "\n", paste(paths, collapse = "*"), " == 0")
  full <- .lr_lavaan_fit(spec, model, data, "default")
  scale <- .lr_residual_scale(object, paths)
  chisq <- function(f) if (is.null(f)) NA_real_ else unname(lavaan::fitMeasures(f, "chisq"))
  run <- function(start) {
    f <- .lr_lavaan_fit(spec, null_model, data, start)
    resid <- NA_real_
    if (!is.null(f)) {
      pt <- lavaan::parTable(f)
      resid <- abs(prod(vapply(paths, function(p) pt$est[pt$label == p][1L], numeric(1))))
    }
    list(start = if (identical(start, "default")) "default" else "zero", lr = chisq(f) - chisq(full),
         converged = !is.null(f), residual = resid, residual_scale = scale, jac_zero_at_start = NA)
  }
  est <- NULL
  if (!is.null(full)) {
    pt <- lavaan::parTable(full)
    pt <- pt[pt$free > 0L, ]
    est <- .lr_key_est(pt$lhs, pt$op, pt$rhs, pt$est)
  }
  list(engine = "lavaan", version = as.character(utils::packageVersion("lavaan")), est = est, fit = chisq(full),
       runs = list(run("default"), run("simple")))
}

# ---- the public function (#249 T4) ---------------------------------------------------------------------------------

#' Compare medfit's Product-Null LR with OpenMx or lavaan
#'
#' @description
#' Bounded FIML fits are refused before an external-engine comparison or refit;
#' this function does not extend their supported inference. See [fit_sem()].
#'
#' Runs the likelihood-ratio test of a product null (\eqn{a b = 0}{a*b = 0}) in
#' an external SEM engine and compares it with medfit's own [mbco_sem()]
#' statistic. A general-purpose optimizer handed the nonlinear constraint
#' \eqn{a b = 0}{a*b = 0} can drop it (OpenMx at a zero start) or stop at the
#' wrong branch (lavaan from its default start, and in version 0.7.3 also from
#' the zero start; OpenMx from its default start),
#' which reports a statistic above the true minimum.
#' `compare_lr()` flags exactly those cases and nothing else.
#'
#' A warning is raised only on observed evidence, never because an LR is zero:
#' `medfit_warning_engine_constraint_dropped` when the engine's returned fit
#' violates the product constraint, and `medfit_warning_engine_statistic_above_max`
#' when the engine's statistic exceeds medfit's. Both inherit from
#' `medfit_warning_engine_comparison`. If medfit has no accepted reference, the
#' engines' unrestricted fits differ from medfit's, or a run fails or cannot be
#' checked, the verdict is `"unresolved"` and neither side is blamed. medfit has
#' no accepted reference when one of its own refits cannot be fitted (see
#' [mbco_sem()]): the reference
#' LR is then `NA` and the result is a comparison with that verdict, not an
#' error.
#'
#' Only observed-variable models are compared. With either engine, a
#' saturated mean structure (every intercept free) and `fixed_x` (all, a named
#' subset or a lenient subset) are supported: the fixed exogenous moments are
#' written to the engine as fixed parameters at their sample values (in OpenMx,
#' a fit with a mean structure is run on the raw data the fit used). Latent variables,
#' product terms, fixed or constrained intercepts, weights, factors, other fixed
#' or shared parameters, start/bound modifiers and constraints in the model are
#' refused by name.
#'
#' Known limit (#320): an engine's statistic can land above medfit's reference
#' because the null \eqn{a b = 0}{a*b = 0} is two lines, \eqn{a = 0}{a = 0} and
#' \eqn{b = 0}{b = 0}, each with its own minimum. A general-purpose optimizer
#' settles on one line; when it settles on the line with the larger minimum,
#' the engine's statistic is that line's LR, not the product-null LR. medfit
#' fits each line as a linear model and keeps the smaller (see [mbco_sem()]).
#' `medfit_warning_engine_statistic_above_max` says only that a feasible,
#' converged engine statistic exceeds the reference; it does not say which line
#' the engine reached or whether it reached that line's minimum. A run that
#' stopped short of the minimum on either line raises the same warning. Treat
#' the warning as undiagnosed until both line minima are computed: if the
#' engine's statistic equals the other line's minimum, the engine chose the
#' wrong line and medfit's reference stands; otherwise it may be an optimizer
#' failure in the engine. On the pinned design (15 seeds by 4 cells, 60 runs
#' per engine; lavaan 0.7.3 and OpenMx 2.22.11) the warning fired in 18 of 60
#' lavaan runs (either start) and 13 of 60 OpenMx default-start runs; in that design each of those runs was
#' checked and equals the other line's minimum, and the smaller of lavaan's two
#' runs equals medfit's reference in all 60. The counts are unchanged by the
#' 0.15.0 flip of the `fit_sem()` defaults, and no run is mislabeled.
#' The counts depend on the engine version: lavaan 0.7.4 reaches the smaller
#' minimum in some of these runs, but not in all.
#'
#' @param object A [SEMFit] from [fit_sem()].
#' @param paths Character vector: the labels of the regression paths whose
#'   product is the indirect effect, as in [mbco_sem()].
#' @param engine `"lavaan"` or `"openmx"`: the external comparison program
#'   that runs the product-null LR for comparison, not a fitter of the
#'   mediation model. The mediation model is always medfit's native fit
#'   `object`, and the result's `reference` is medfit's LR. The package must be
#'   installed.
#' @param tolerance Relative tolerance on the LR difference, scaled by
#'   `max(1, LR)`. Default `1e-4`; values above `1e-2` are refused, because a
#'   loose tolerance would call different statistics equal.
#'
#' @return An object of class `medfit_lr_comparison`: a list with `verdict`
#'   (`"agree"`, `"disagree"` or `"unresolved"`), `reason`, `reference` (medfit's
#'   LR, `NA` when it has none, and whether it was accepted), `runs` (one row per engine start with the
#'   LR, convergence, constraint residual and status) and `engine`.
#'
#' @examples
#' \donttest{
#' if (requireNamespace("lavaan", quietly = TRUE)) {
#'   fit <- fit_sem(
#'     "mediator1 ~ a*treatment\noutcome ~ b*mediator1 + cp*treatment",
#'     data = mediation_demo, fixed_x = FALSE, meanstructure = NULL
#'   )
#'   compare_lr(fit, paths = c("a", "b"), engine = "lavaan")
#' }
#' }
#' @seealso [mbco_sem()], [fit_sem()]
#' @export
compare_lr <- function(object, paths, engine = c("lavaan", "openmx"), tolerance = 1e-4) {
  .sem_fiml_refuse(object, "compare_lr()")
  .sem_twolevel_refuse(object, "compare_lr()")
  engine <- match.arg(engine)
  if (!S7::S7_inherits(object, SEMFit)) {
    stop("`object` must be a SEMFit from fit_sem().", call. = FALSE)
  }
  checkmate::assert_character(paths, min.len = 2L, any.missing = FALSE, unique = TRUE, .var.name = "paths")
  checkmate::assert_number(tolerance, lower = 0, upper = 1e-2, .var.name = "tolerance")
  tab <- object@table
  known <- unique(tab$label[tab$free & tab$op == "~" & !is.na(tab$label) & nzchar(tab$label)])
  if (!all(paths %in% known)) {
    stop(sprintf("'%s' is not a labeled free regression path of the fit (labeled regression paths: %s)",
                 paths[!(paths %in% known)][1L], if (length(known)) paste(known, collapse = ", ") else "none"),
         call. = FALSE)
  }
  rec <- if (engine == "lavaan") .lr_engine_lavaan(object, paths) else .lr_engine_openmx(object, paths)
  reference <- .lr_reference(object, paths)
  assessment <- .lr_assess(reference, list(rec), tolerance = tolerance)
  .lr_signal(assessment)
  structure(
    list(verdict = assessment$verdict, reason = assessment$reason,
         reference = list(lr = reference$lr, accepted = reference$accepted),
         runs = assessment$runs, engine = engine, paths = paths),
    class = "medfit_lr_comparison"
  )
}

print_lr_comparison <- function(x, ...) {
  cat(sprintf("medfit LR comparison (%s, %s = 0): %s\n", x$engine, paste(x$paths, collapse = "*"), x$verdict))
  cat(sprintf("  medfit reference LR %.6g (%s)\n", x$reference$lr,
              if (x$reference$accepted) "accepted" else "not accepted"))
  print(x$runs, row.names = FALSE)
  if (nzchar(x$reason)) {
    cat("  ", x$reason, "\n", sep = "")
  }
  invisible(x)
}
