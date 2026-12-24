# Native SEM engine: MBCO.
#
# `mbco_sem()` tests the indirect effect a*b = 0 as the minimum of two likelihood-ratio tests: refit with
# `a == 0` and with `b == 0` (each linear, one solve), take the smaller diffLL, refer it to chi-square with
# one degree of freedom. The nonlinear solve of `a*b == 0` is not used: it can land at the wrong branch
# (plan S0(c): OpenMx's lands at a1 = 0 with diffLL 221.05, the true constrained optimum is b1 = 0 at 0.083).
# A product of k labeled paths (a serial indirect effect a*d*b) is the same test with k refits, one per path;
# the statistic stays the smallest diffLL and the reference stays chi-square(1).

# A native two-level fit (fit_sem(cluster = )) is refused up front with a classed error by the
# functions that do not support it yet (`compare_lr()`, IG3 D6); `mbco_sem()` routes the cluster
# into its refits instead (IG3 T-A).
.sem_twolevel_effects_hint <- "use extract_mediation() for the per-level effects and their delta-method intervals"
.sem_twolevel_refuse <- function(x, operation, hint = .sem_twolevel_effects_hint, yet = TRUE) {
  if (S7::S7_inherits(x, SEMFit) && isTRUE(x@internals$ram$twolevel)) {
    .twolevel_abort(
      paste0(operation, " is not available for a native two-level fit", if (yet) " yet", "; ", hint),
      "medfit_error_twolevel_unsupported"
    )
  }
  invisible(NULL)
}

# anova(), AIC() and BIC() of several fits (#670, #708): native two-level fits compared with each other are checked
# for the same rows, observed variables and cluster assignment (`.sem_twolevel_same_data()`) and, for anova(), for
# nesting level by level. A mixed call, with a single-level fit, another class or a logLik(), cannot be checked and
# stays refused (no "yet": nothing is planned). A refit on the fit's own data and clusters is the way to test one fit.
.sem_twolevel_compare_hint <- paste0(
  "a native two-level fit is compared only with other native two-level fits of the same rows and clusters: a ",
  "single-level fit, another model class or a logLik() cannot be checked for the same rows, observed variables and ",
  "cluster assignment (a two-level likelihood counts a between-only variable once per cluster); for a test on one ",
  "fit use mbco_sem() or twolevel_equal_indirect(), which refit on the fit's own data and clusters"
)

#' Minimum-of-k Likelihood-Ratio Test for an Indirect Effect (MBCO)
#'
#' @description
#' Tests the null hypothesis that an indirect effect, the product of two or more
#' labeled paths (\eqn{a b}{a*b}, or a serial \eqn{a d b}{a*d*b}), is zero in a
#' model fitted by [fit_sem()]. The product is zero exactly when one factor is,
#' so the model is refitted once per path with that path set to zero; each is a
#' linear equality constraint, so each refit is a single solve. The statistic is
#' the smallest of the likelihood-ratio statistics, referred to a chi-square
#' distribution with one degree of freedom (the minimum-of-k LRTs; see the
#' Methods and Formulas article). The nonlinear constraint \eqn{a b = 0}{a*b = 0}
#' is never solved, because a nonlinear solver can stop at the branch with the
#' larger statistic.
#'
#' @param object A [SEMFit] from [fit_sem()], fitted without `weights`.
#' @param a,b Character strings: the labels of the two free regression paths
#'   whose product is the indirect effect (for example `"a"` and `"b"` in
#'   `"M ~ a*X"` and `"Y ~ b*M"`). They must be different, and each must be a
#'   labeled `~` row of the fit; a variance, a loading, an unlabeled path and a
#'   defined parameter are refused. For a product of more than two paths pass
#'   them all as `paths`, or as a character vector in `a` with `b` missing.
#' @param paths Character vector of two or more labels: the paths whose product
#'   is the indirect effect (`c("a", "d", "b")`). `NULL`, the default, uses `a`
#'   and `b`.
#' @param n_starts,control Passed to the optimizer for the two refits, as in
#'   [fit_sem()]: `control` is a [sem_control()] object or a plain `nloptr`
#'   list. `NULL`, the default, uses the settings `object` was made with,
#'   so a better optimum in the full fit than in a refit cannot inflate the
#'   statistic; an explicit value overrides them (an explicit `sem_control()`
#'   replaces the stored `nloptr` options, as an explicit list does).
#' @param fit `r lifecycle::badge("deprecated")` Renamed `object`; the old name
#'   still works with a warning.
#'
#' @return An object of class `c("mbco_sem", "htest")`: `statistic` (the
#'   smallest diffLL), `parameter` (`df = 1`), `p.value`, `method`,
#'   `data.name`, `n_obs`, `unresolved` (`TRUE` when any refit failed, see
#'   Details), and `tests`, a data frame with one row per refit (`constraint`,
#'   the minimized discrepancy `f`, `diff_ll` equal to `n_obs * (f - fit@f)`,
#'   `converged`, and `note`, the failure text of a refit that could not be
#'   fitted, otherwise empty). It prints with the standard `htest` layout.
#'   `ledger` is the version-1 outcome ledger documented in [fit_sem()], with children `mbco/full` and
#'   `mbco/null:1`, `mbco/null:2`, ..., in the requested path order. A null refit that is itself a zero-product
#'   union keeps its branch children and notices. A null node's notices also record those raised at the MBCO
#'   boundary, including the union winner's replay, so they can repeat a child's. Every null is attempted even if
#'   another fails, and an unresolved null leaves the root `unresolved`. A nested union branch that is certified empty
#'   by a literal zero/nonzero contradiction (see the outcome ledger in [fit_sem()]) is retained as `excluded`; a null
#'   that is itself infeasible or an all-empty union stays an unresolved row, never a finite LR or a survivor-only
#'   p-value. A null whose optimizer accepted but whose covariance stage explicitly diagnosed non-positive-definite
#'   information or a negative variance (`medfit_sem_covariance_error` in
#'   [fit_sem()]) keeps its likelihood after a check that it is the null asked for (same rows, domain and one more
#'   restriction): the row stays resolved, the statistic and p-value are unchanged, a warning names the failure, and the
#'   node has `covariance = "failed"` with `post_fit` and the notices. No covariance is invented; a fit that carries
#'   `post_fit` is refused as `object`. Other covariance errors propagate unchanged; singular information keeps its
#'   warning and NA covariance. For a native two-level fit (`fit_sem(cluster = )`) the result adds `level`
#'   (`"within"` or `"between"`) and `n_clusters`; a single-level result does not have them.
#'
#' @details
#' Bounded FIML fits are refused before any constrained refit; their model tests
#' and MBCO inference are not supported. See [fit_sem()] for the bounded limits.
#'
#' A fit made with `estimator = "MLR"`, `"MLM"`, `"MLMV"` or `"MLMVS"` is tested with the plain ML likelihood ratios;
#' no scaled difference test is computed (see [fit_sem()]), although lavaan's `lavTestLRT()` scales the difference for
#' these estimators. The call then raises the classed warning `medfit_warning_robust_difference`, once per call,
#' after the result is resolved; the statistic and p-value are the ones returned without it. A fit made with `"ML"`
#' or `"MLF"` does not raise it. Suppress it with
#' `suppressWarnings(expr, classes = "medfit_warning_robust_difference")`.
#'
#' A fit made with `weights` is refused: the weighted discrepancy is
#' not a likelihood, so its difference is not chi-square. So is a fit that did
#' not converge, since its discrepancy is the reference both refits are
#' measured against.
#'
#' A fit whose ledger is missing, malformed or does not describe the fit, and a refit that is not the null asked
#' for, are refused with a `medfit_error_ledger` error: the evidence is never inferred from `converged`.
#'
#' A refit that fails the acceptance gate of the optimizer does not stop the
#' function: its row has `converged = FALSE`, `f` and `diff_ll` `NA` and the
#' failure text in `note`, a warning repeats the text, and `statistic` and
#' `p.value` are `NA` (never the minimum over the refits that worked, which
#' would hide the failure). A zero-product branch that cannot be fitted
#' stops [fit_sem()] itself (there is no partial fit to test against).
#'
#' Inequality constraints in the model matter only when they put the null on
#' the boundary of the parameter space. If a bound or an inequality that
#' involves the tested parameter is active at its refit (`a > 0` with the null
#' `a = 0`), the function warns that the statistic is a mixture of chi-squares,
#' not chi-square(1), and that the p-value is not valid. It warns in the same
#' way about a bound or an inequality on another parameter that is active at a
#' refit but not at the fit itself (`cp < 0.1` that binds only once `b = 0`), as
#' `anova()` does. A bound the null sits inside (`a < 0.2`), an inactive
#' inequality and one on another parameter that is active in both are not
#' mentioned. A null the constraints rule out (`a > 0.3` with the null
#' `a = 0`) is an unresolved row whose note says so.
#'
#' Only a product of labeled paths is tested; a sum of products (several
#' parallel indirect effects together) is not. If two of the paths are tied by
#' an equality (`a == b`), their refits impose the same restriction and their
#' `diff_ll` values coincide. The test is conservative: under a null where only
#' one factor is zero its size is at most the nominal level, and with more than
#' one zero factor it is smaller still.
#'
#' A native two-level fit (experimental) is tested at one level: `mbco_sem(fit, "a_w", "b_w")` for the within
#' indirect effect and `mbco_sem(fit, "a_b", "b_b")` for the between one, with each null refit on both levels and the
#' same clusters. The statistic is the minimum likelihood ratio over the refits with one path set to 0, referred to
#' chi-square(1); it is conservative at the origin (both paths zero) and is not a test of the between-minus-within
#' contrast. Paths from different levels, or a label shared by both levels, are refused with class
#' `medfit_error_twolevel_unsupported`. A null refit whose solution is inadmissible (a negative level-2 variance)
#' gives the unresolved result above (statistic `NA`) with a warning of class `medfit_warning_twolevel_inadmissible`
#' that names the refit and the reason; one that does not converge gives the same result with a warning. The
#' statistic is never the other null's likelihood ratio alone. A warning says when a level-2 variance at a refit is
#' below 1% of that variable's implied between plus within variance, because the null then lies near the boundary
#' and chi-square(1) may not hold.
#'
#' @examples
#' \donttest{
#' fit <- fit_sem(
#'   "mediator1 ~ a*treatment\noutcome ~ b*mediator1 + treatment",
#'   data = mediation_demo, fixed_x = FALSE, meanstructure = NULL
#' )
#' mbco_sem(fit, "a", "b")
#'
#' # a serial indirect effect, the product of three paths
#' serial <- fit_sem(
#'   paste0("mediator1 ~ a*treatment\nmediator2 ~ d*mediator1 + treatment\n",
#'          "outcome ~ b*mediator2 + treatment"),
#'   data = mediation_demo
#' )
#' mbco_sem(serial, paths = c("a", "d", "b"))
#' }
#'
#' @seealso [fit_sem()], [SEMFit]
#' @export
mbco_sem <- function(object, a, b, n_starts = NULL, control = NULL, fit = lifecycle::deprecated(),
                     paths = NULL) {
  if (lifecycle::is_present(fit)) {
    lifecycle::deprecate_warn("0.8.0", "mbco_sem(fit)", "mbco_sem(object)")
    # `mbco_sem(fit = f, "a", "b")` leaves the two names in the first slots: shift them back.
    if (!missing(object) && missing(b)) {
      b <- a
      a <- object
    }
    object <- fit
  }
  if (!S7::S7_inherits(object, SEMFit)) {
    stop("`object` must be a SEMFit from fit_sem().", call. = FALSE)
  }
  .sem_fiml_refuse(object, "mbco_sem()")
  fit <- object
  twolevel <- isTRUE(fit@internals$ram$twolevel)
  .sem_check_modeltest(list(fit), "mbco_sem()")
  two_form <- is.null(paths) && !missing(b)
  if (is.null(paths)) {
    if (missing(a)) {
      stop("give the paths of the indirect effect: `a` and `b`, or `paths`.", call. = FALSE)
    }
    # `mbco_sem(fit, c("a", "d", "b"))`: a vector in `a` with `b` missing is the list of paths
    paths <- if (missing(b)) a else c(a, b)
  } else if (!missing(a) || !missing(b)) {
    stop("give either `paths` or `a` and `b`, not both.", call. = FALSE)
  }
  if (two_form) {
    checkmate::assert_string(a, min.chars = 1L, .var.name = "a")
    checkmate::assert_string(b, min.chars = 1L, .var.name = "b")
  } else {
    checkmate::assert_character(paths, min.chars = 1L, min.len = 2L, any.missing = FALSE, .var.name = "paths")
  }
  checkmate::assert_count(n_starts, positive = TRUE, null.ok = TRUE, .var.name = "n_starts")
  # a plain list or a sem_control() object (S2); NULL keeps the fit's own settings below
  resolved_control <- .sem_resolve_control(control, n_starts, !missing(n_starts) && !is.null(n_starts),
                                           "listwise", null_ok = TRUE)
  tab <- fit@table
  known <- unique(tab$label[tab$free & tab$op == "~" & !is.na(tab$label) & nzchar(tab$label)])
  for (nm in paths) {
    if (!(nm %in% known)) {
      stop(sprintf("'%s' is not a labeled regression path of the fit (labeled regression paths: %s)", nm,
                   if (length(known)) paste(known, collapse = ", ") else "none"), call. = FALSE)
    }
  }
  if (anyDuplicated(paths)) {
    stop(if (two_form) "`a` and `b` must be different parameters." else "`paths` must be different parameters.",
         call. = FALSE)
  }
  # a two-level fit tests the product at one level; its refits carry the cluster column (IG3 T-A)
  level <- if (twolevel) .mbco_twolevel_level(fit@table, paths)
  cluster <- if (twolevel) fit@internals$cluster
  refit_data <- fit@data
  if (twolevel) {
    refit_data[[cluster]] <- fit@internals$cluster_ids
  }
  if (!is.null(fit@internals$weights)) {
    stop("MBCO is not available for a fit with sampling weights: the weighted discrepancy is not a ",
         "likelihood, so its difference is not chi-square.", call. = FALSE)
  }
  if (!isTRUE(fit@converged)) {
    stop("the fit did not converge, so the MBCO statistic is not available: its discrepancy is the ",
         "reference both refits are measured against.", call. = FALSE)
  }
  .sem_require_outcome(list(ledger = fit@diagnostics$ledger, f = fit@f, converged = fit@converged,
                            data = fit@data, n_obs = fit@n_obs, constraints = fit@internals$constraints,
                            status = fit@diagnostics$status, information = fit@information,
                            weights = fit@internals$weights, fixed_x = fit@internals$fixed_x,
                            factors = fit@internals$factors, ram = fit@internals$ram,
                            n_starts = fit@internals$n_starts, control = fit@internals$control,
                            se_type = fit@diagnostics$se_type), fit@model)
  # The refits use the optimizer settings of the fit, so a better optimum in the full fit than in a refit
  # cannot inflate the statistic; an explicit argument overrides them.
  n_starts <- resolved_control$n_starts %||% fit@internals$n_starts %||% 5L
  control <- resolved_control$control %||% fit@internals$control %||% list()
  constraints <- paste(paths, "== 0")
  # a fit with `fixed_x` is refit with the same fixed set, so the refits keep the fit's likelihood
  fixed_x <- if (length(fit@internals$fixed_x)) fit@internals$fixed_x else FALSE
  # and with its mean setting stated, never left to the syntax or to `.sem_fit_syntax()`'s default (R-6): FALSE for a
  # fit without a mean structure, so a later change of the default cannot give the refit a different likelihood
  # A refit that cannot be fitted is an unresolved row, not an error: its failure text goes in `note`, and the
  # statistic is NA (never the minimum over the refits that worked, which would hide the failure).
  # the refits are model-based whatever the fit's own `se_type` (only the likelihood is used); the ledger check below
  # holds each null to these settings
  refit_se_type <- "model"
  outcomes <- list(.sem_rebase_outcome(fit@diagnostics$ledger, "mbco/full", "mbco"))
  refit <- lapply(seq_along(paths), function(i) {
    tested <- paths[i]
    con <- paste(tested, "== 0")
    syntax <- paste0(fit@model, "\n", con)
    # `fit@data` holds the rows the fit used, already free of missing values: no second deletion.
    # Only here may a null keep the likelihood of a covariance-stage failure (D4), and only when it is the null that was
    # asked for: same rows, domain and one more restriction. The covariance and the standard errors are never
    # fabricated, and the retention is a warning, not an unresolved row: the statistic needs the likelihood only.
    captured <- .sem_capture_outcome({
      # a two-level null is parsed with its levels resolved, as fit_sem() parses the fit; the guard cannot refuse a
      # model the fit passed with one more linear row
      parsed <- if (twolevel) {
        .sem_twolevel_guard(syntax, refit_data, cluster, information = fit@information, weights = NULL,
                            se_type = refit_se_type, missing = "listwise", fixed_x = FALSE, fx_unset = TRUE,
                            meanstructure = TRUE, ms_unset = TRUE)
      }
      r <- tryCatch(
        .sem_fit_syntax(syntax, refit_data, fit@information, n_starts = n_starts,
                        control = control, se_type = refit_se_type, parsed = parsed,
                        meanstructure = isTRUE(fit@internals$ram$has_mean),
                        covariance_transport = TRUE, fixed_x = fixed_x, factors = fit@internals$factors,
                        cluster = cluster),
        medfit_sem_covariance_error = .sem_retain_covariance
      )
      if (!is.null(r$ledger$post_fit) &&
            (!identical(r$data, fit@data) || !identical(r$n_obs, fit@n_obs) ||
               !identical(r$ram$q, fit@internals$ram$q) || !isTRUE(r$df - fit@df == 1) ||
               !identical(r$constraints, .sem_parse(syntax)$constraints) ||
               !identical(isTRUE(r$ram$has_mean), isTRUE(fit@internals$ram$has_mean)) ||
               !identical(r$fixed_x, fit@internals$fixed_x) || !identical(r$information, fit@information) ||
               !is.null(r$weights) || !identical(r$factors, fit@internals$factors))) {
        .sem_abort_ledger("retained covariance-stage null has incompatible sample, domain or dimension", r$ledger)
      }
      r
    })
    r <- captured$value
    err <- captured$error
    failure <- NULL
    if (inherits(err, "medfit_covariance_untyped")) stop(err$original)
    if (!is.null(err)) {
      msg <- sprintf(paste0("the refit with `%s` failed (%s). If the model has an inequality constraint ",
                            "on that parameter, the null `%s` may lie outside the parameter space."),
                     con, conditionMessage(err), con)
      # only an optimizer failure is an unresolved row; a model or data error (a rule-9 refusal, a missing column)
      # still stops, as it always did, and so does a refused ledger, with its class
      if (inherits(err, "medfit_error_ledger")) {
        stop(err)
      }
      # a two-level null whose solution is inadmissible (a negative level-2 variance) has no admissible likelihood:
      # an unresolved row, as a null that did not converge, never an LR (and never the other null's LR alone)
      inadmissible <- inherits(err, "medfit_error_twolevel_inadmissible")
      if (inadmissible) {
        reason <- paste(err$improper %||% conditionMessage(err), collapse = "; ")
        msg <- sprintf("the refit with `%s` converged to an inadmissible solution (%s).", con, reason)
      }
      if (!inadmissible && !inherits(err, "medfit_error_no_convergence")) {
        stop(.product_reraise(err, msg) %||% simpleError(msg))
      }
      failure <- msg
    } else {
      # a refit that is not the null that was asked for is refused, never inferred from `converged`
      .sem_require_outcome(r, syntax, partial = !is.null(r$ledger$post_fit))
    }
    node <- if (is.null(failure)) r$ledger else err$ledger
    if (is.null(node)) {
      parsed <- .sem_parse(syntax)
      context <- .sem_outcome_context(syntax, parsed, fit@data, fit@information, NULL,
                                      isTRUE(fit@internals$ram$has_mean), fixed_x,
                                      n_starts, control, refit_se_type, fit@internals$factors)
      # marked two-level as `.sem_fit_syntax()` marks a two-level call, so the validator holds it to its siblings
      if (twolevel) context$twolevel <- TRUE
      node <- .sem_outcome(context, parsed$constraints, error = err, notices = captured$notices)
    } else if (is.null(failure)) {
      # the null's own notices include the ones its fit replayed; a retained null's fit replayed none, so its own
      # (held in its node) come first and the retention notice after them
      retained <- if (!is.null(node$post_fit)) node$notices else list()
      node$notices <- list(warnings = c(retained$warnings, lapply(captured$notices$warnings, .sem_condition_record)),
                           messages = c(retained$messages, lapply(captured$notices$messages, .sem_condition_record)))
    } else {
      node$notices$warnings <- c(node$notices$warnings, lapply(captured$notices$warnings, .sem_condition_record))
      node$notices$messages <- c(node$notices$messages, lapply(captured$notices$messages, .sem_condition_record))
    }
    rebased <- .sem_rebase_outcome(node, paste0("mbco/null:", i), "mbco")
    if (!is.null(failure)) {
      return(list(failure = failure, inadmissible = inadmissible, mbco_node = rebased))
    }
    # the boundary warning is part of the null's evidence: raised here, after the fit's own notices are replayed
    boundary <- .sem_capture_outcome({
      .mbco_warn_boundary(r, con, tested, also = .mbco_refit_only(fit, r))
      if (twolevel) .mbco_warn_level2_boundary(r, con)
    })
    rebased$notices$warnings <- c(rebased$notices$warnings, lapply(boundary$notices$warnings, .sem_condition_record))
    .sem_replay_notices(captured$notices)
    .sem_replay_notices(boundary$notices)
    r$mbco_node <- rebased
    r
  })
  outcomes <- c(outcomes, lapply(refit, function(r) r$mbco_node))
  failed <- vapply(refit, function(r) !is.null(r$failure), TRUE)
  f <- vapply(refit, function(r) if (is.null(r$failure)) r$f else NA_real_, numeric(1))
  note <- vapply(refit, function(r) if (is.null(r$failure)) "" else r$failure, "")
  unresolved <- any(failed)
  full <- list(converged = fit@converged, f = fit@f, status = fit@diagnostics$status, vcov = fit@vcov,
               improper = fit@diagnostics$improper, optimum = fit@diagnostics$optimum)
  ledger <- .sem_outcome(fit@diagnostics$ledger$context, fit@internals$constraints, result = full, children = outcomes)
  ledger$id <- "mbco"
  ledger <- .sem_compact_outcome(ledger)
  if (!.sem_valid_mbco_outcome(ledger, paths,
                               settings = list(n_starts = n_starts, control = control, se_type = refit_se_type),
                               tests = list(f = f, converged = !failed))) {
    .sem_abort_ledger("malformed MBCO outcome ledger", ledger)
  }
  if (unresolved) {
    text <- paste0(paste(unique(note[nzchar(note)]), collapse = "\n"),
                   "\nThe MBCO statistic is not available (NA); `$tests` lists each refit.")
    if (any(vapply(refit, function(r) isTRUE(r$inadmissible), TRUE))) {
      rlang::warn(text, class = "medfit_warning_twolevel_inadmissible")
    } else {
      warning(text, call. = FALSE)
    }
  }
  n <- fit@n_obs
  diff_ll <- n * (f - fit@f)
  stat <- if (unresolved) NA_real_ else min(diff_ll)
  out <- structure(
    list(
      statistic = c(MBCO = stat),
      parameter = c(df = 1),
      p.value = if (unresolved) NA_real_ else stats::pchisq(stat, df = 1, lower.tail = FALSE),
      method = sprintf("Minimum-of-%s likelihood-ratio tests (MBCO) for an indirect effect",
                       if (length(paths) == 2L) "two" else length(paths)),
      data.name = sprintf("%s = 0", paste(paths, collapse = " * ")),
      n_obs = n,
      tests = data.frame(constraint = constraints, f = f, diff_ll = diff_ll, converged = !failed, note = note,
                         stringsAsFactors = FALSE),
      unresolved = unresolved,
      ledger = ledger
    ),
    class = c("mbco_sem", "htest")
  )
  if (twolevel) {
    out$level <- level
    out$n_clusters <- length(unique(fit@internals$cluster_ids))
  }
  # a resolved result only: an unresolved one has no statistic to caveat
  if (!unresolved) {
    .sem_warn_robust_difference(list(fit), "mbco_sem()")
  }
  out
}

# The level of a two-level product: every path a level-1 (within) or every path a level-2 (between) regression. A
# product of a within and a between path is not a level-specific indirect effect, and a label shared by both levels has
# no single level; both are refused.
.mbco_twolevel_level <- function(tab, paths) {
  at <- lapply(paths, function(p) unique(tab$level[tab$op == "~" & !is.na(tab$label) & tab$label == p]))
  if (any(lengths(at) != 1L) || length(unique(unlist(at))) != 1L) {
    where <- vapply(seq_along(paths), function(i) {
      sprintf("'%s' at level %s", paths[i], paste(at[[i]], collapse = " and "))
    }, "")
    .twolevel_abort(
      paste0("mbco_sem() tests a product of paths at one level of a two-level fit (all level 1, within, or all ",
             "level 2, between); got ", paste(where, collapse = ", ")),
      "medfit_error_twolevel_unsupported"
    )
  }
  c("within", "between")[at[[1L]]]
}

# Level-2 variances have no floor in the two-level fit, so no bound is ever active there; the boundary that matters is
# a level-2 (residual or exogenous) variance near zero. Rule (IG3 D4): an estimate below `threshold` (1%) of that
# variable's implied between + within variance at the refit (between over between + within, the scale of the
# adapter's 0.01 ICC floor). The adapter's ICC itself is now the h1 (unrestricted) ratio; this cut stays on the
# refit's own implied variances, since it asks about the fitted parameter, not the saturated moments.
.mbco_level2_near_zero <- function(refit, threshold = 0.01) {
  tab <- refit$table
  mom <- .sem_twolevel_implied(refit$ram, unname(refit$theta))
  rows <- which(tab$level == 2L & tab$op == "~~" & tab$lhs == tab$rhs & !is.na(refit$par_map) &
                  tab$lhs %in% rownames(mom$sigma_b))
  est <- refit$theta[refit$par_map[rows]]
  base <- vapply(tab$lhs[rows], function(v) {
    w <- if (v %in% rownames(mom$sigma_w)) mom$sigma_w[v, v] else 0
    mom$sigma_b[v, v] + w
  }, numeric(1))
  unique(tab$lhs[rows][est < threshold * base])
}

.mbco_warn_level2_boundary <- function(refit, con) {
  near <- .mbco_level2_near_zero(refit)
  if (length(near)) {
    warning(sprintf(paste0("a level-2 variance is near zero at the refit with `%s` (%s: below 1%% of its implied ",
                           "between + within variance): the null lies near the boundary of the parameter space, so ",
                           "the statistic may be a mixture of chi-squares, not chi-square(1), and its p-value may ",
                           "not be valid."),
                    con, paste(near, collapse = ", ")), call. = FALSE)
  }
  invisible(NULL)
}

# The boundary conditions at a fit, for the tested parameter labels: a bound on one of them that is active, or an
# inequality constraint that involves one of them and is active (the parser folds `a > 0` into a bound, so it is
# not an inequality row). When the null lies there, the likelihood-ratio statistic is a mixture of chi-squares
# rather than chi-square(df). An inequality that is inactive, one on none of `labels`, or one that leaves the
# null in the interior (`a < 0.2` with the null at 0) changes nothing here. `refit` is the engine's fit list
# (`active_bounds`, `constraints`, `ram`, `theta`); returns one phrase per active condition, or character(0). A
# nonlinear row is active by the absolute cutoffs above (`value > -1e-6`, a gradient above 1e-10), which depend on the
# scale of the row; `anova()` passes `scale_free = TRUE` for the distance to the boundary in parameter units
# (`.sem_nli_active()`), and flags an active row with no usable gradient. `mbco_sem()` keeps the absolute cutoffs: its
# results are unchanged (T3, rounds 4 and 5).
# `also` adds conditions already known to be active (`.mbco_refit_only()`), each named once.
.sem_boundary_active <- function(refit, labels, scale_free = FALSE, also = NULL) {
  active <- character()
  bounds <- union(intersect(refit$active_bounds, labels), also$bounds)
  if (length(bounds)) {
    active <- c(active, sprintf("a bound on %s", paste(bounds, collapse = ", ")))
  }
  rows <- .sem_constraint_rows(refit$constraints, refit$ram)
  ineq <- if (is.null(rows)) NULL else rows$ineq
  if (!is.null(ineq) && nrow(ineq$A)) {
    idx <- match(labels, refit$ram$par_names)
    idx <- idx[!is.na(idx)]
    value <- as.vector(ineq$A %*% refit$theta) + ineq$b
    hit <- which(value > -1e-6 & rowSums(abs(ineq$A[, idx, drop = FALSE]) > 0) > 0)
    hit <- sort(union(hit, also$ineq))
    if (length(hit)) {
      active <- c(active, sprintf("the constraint '%s'", paste(ineq$text[hit], collapse = "', '")))
    }
  }
  # nonlinear inequalities (`a*b > 0`): active when the row is at 0 and a tested parameter moves it
  nli <- rows$nli
  if (!is.null(nli)) {
    idx <- match(labels, refit$ram$par_names)
    idx <- idx[!is.na(idx)]
    value <- nli$value(refit$theta)
    jac <- nli$jac(refit$theta, rep(1, length(refit$theta)))
    hit <- if (scale_free) {
      # a row with no usable gradient (zero, non-finite or overflowing) cannot say which parameter moves it: active
      # means flagged, whatever is tested (`.sem_nli_flat()`)
      which(.sem_nli_active(value, jac) & (.sem_nli_flat(jac) | rowSums(abs(jac[, idx, drop = FALSE])) > 0))
    } else {
      which(value > -1e-6 & rowSums(abs(jac[, idx, drop = FALSE])) > 1e-10)
    }
    hit <- sort(union(hit, also$nli))
    if (length(hit)) {
      active <- c(active, sprintf("the constraint '%s'", paste(nli$text[hit], collapse = "', '")))
    }
  }
  active
}

# The conditions that are active at a refit and not at the fit, whatever the null names (#748, the rule of `anova()`,
# `.sem_anova_restricted_only()`): `bounds` (parameter names) and the indices of the linear (`ineq`) and nonlinear
# (`nli`) inequality rows. A refit is the fit's own model plus one null row, so the two share their parameters, bounds
# and inequality rows, and only the activity differs. A bound counts as kept when the fit holds it at the same end.
.mbco_refit_only <- function(fit, refit) {
  pt <- fit@internals$partable
  # the interval the fitter used for a parameter: the first bound its rows give (level 1 before level 2)
  limit <- function(x) c(x[is.finite(x)], NA_real_)[1L]
  side <- function(theta, j) {
    i <- which(fit@internals$par_map == j)
    .sem_anova_bound_side(theta[j], limit(pt$lower[i]), limit(pt$upper[i]))
  }
  kept <- vapply(refit$active_bounds, function(nm) {
    j <- match(nm, refit$ram$par_names)
    nm %in% fit@diagnostics$active_bounds && identical(side(fit@theta, j), side(refit$theta, j))
  }, TRUE)
  rows <- .sem_constraint_rows(refit$constraints, refit$ram)
  ineq <- nli <- integer()
  if (length(rows$ineq$A)) {
    active <- function(theta) as.vector(rows$ineq$A %*% theta) + rows$ineq$b > -1e-6
    ineq <- which(active(refit$theta) & !active(fit@theta))
  }
  if (!is.null(rows$nli)) {
    active <- function(theta) .sem_nli_active(rows$nli$value(theta), rows$nli$jac(theta, rep(1, length(theta))))
    nli <- which(active(refit$theta) & !active(fit@theta))
  }
  list(bounds = refit$active_bounds[!kept], ineq = ineq, nli = nli)
}

# Warn when the null lies on the boundary of the parameter space at a refit.
.mbco_warn_boundary <- function(refit, con, labels, also = NULL) {
  active <- .sem_boundary_active(refit, labels, also = also)
  if (length(active)) {
    warning(sprintf(paste0("%s is active at the refit with `%s`: the null lies on the boundary of the parameter ",
                           "space, so the statistic is a mixture of chi-squares, not chi-square(1), and its ",
                           "p-value is not valid."),
                    paste(active, collapse = " and "), con), call. = FALSE)
  }
  invisible(NULL)
}
