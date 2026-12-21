# Native SEM engine: comparisons of native two-level fits (#708, Stage 2).
#
# `AIC()` and `BIC()` of several native two-level fits (and, in S2b, `anova()`) return a result only when the fits are
# of the same data: the same observed variables per level, the same rows and the same cluster assignment. A two-level
# likelihood counts a between-only variable once per cluster and depends on the assignment, so the checks below are
# the whole license for ranking two such likelihoods. Spec: planning/specs/SPEC-twolevel-comparisons-708-2026-12-18.md.

# The classed refusal of a comparison whose fits differ. A child of `medfit_error_twolevel_unsupported`, so a handler
# written for the Stage 1 refusal still catches it; `check` names the check that fired (spec D4).
.sem_twolevel_incomparable <- function(message, check) {
  rlang::abort(
    message,
    class = c("medfit_error_twolevel_incomparable", "medfit_error_twolevel_unsupported"),
    check = check, call = NULL
  )
}

# Is every argument a native two-level SEMFit? (Mixed calls keep the Stage 1 refusal, spec D1.)
.sem_twolevel_all <- function(models) {
  length(models) > 0L && all(vapply(models, function(m) {
    S7::S7_inherits(m, SEMFit) && isTRUE(m@internals$ram$twolevel)
  }, logical(1)))
}

# First-appearance codes of a cluster column under the grouping the likelihood uses: `.sem_sample_ml2()` splits the rows
# by `factor(g)`, so two raw ids that factor() merges (numeric ids that differ below as.character() precision) are one
# cluster here too. The one definition behind K4 and the `partition` of `.sem_loglik_basis()`.
.sem_cluster_codes <- function(ids) {
  f <- as.integer(factor(ids))
  match(f, unique(f))
}

# The checks that native two-level fits are of the same data (K1, K7, K2, K3, K4 of the spec; the first failure wins).
# `models` is a named list of two-level SEMFits (the names are the argument expressions) and `what` the operation's
# prefix. Returns `invisible(TRUE)`.
.sem_twolevel_same_data <- function(models, what) {
  nm <- paste0("'", names(models), "'")
  fail <- function(msg, check) .sem_twolevel_incomparable(paste0(what, ": ", msg), check)

  # K1: the ML likelihood, no weights (defensive: a real two-level fit cannot carry either)
  est <- lapply(models, function(m) m@diagnostics$estimator)
  bad_estimator <- which(!vapply(est, function(e) is.null(e) || identical(e, "ML"), logical(1)))
  if (length(bad_estimator)) {
    i <- bad_estimator[1L]
    fail(sprintf(paste0("%s was fitted with estimator = \"%s\"; two-level fits are compared only with the ML ",
                        "likelihood, so it cannot be compared."), nm[i], paste(est[[i]], collapse = ", ")), "estimator")
  }
  bad_weights <- which(!vapply(models, function(m) is.null(m@internals$weights), logical(1)))
  if (length(bad_weights)) {
    fail(sprintf("%s carries sampling weights; the weighted discrepancy is not a likelihood, so it cannot be compared.",
                 nm[bad_weights[1L]]), "weights")
  }

  # K7: both levels admissible on the ledger (defensive: an inadmissible solution aborts the fit)
  states <- lapply(models, function(m) {
    adm <- m@diagnostics$ledger$admissibility
    vapply(c("within", "between"), function(l) {
      s <- as.character(adm[[l]]$state)[1L]
      if (is.na(s)) "missing" else s
    }, "")
  })
  bad_level <- which(!vapply(states, function(s) all(s == "admissible"), logical(1)))
  if (length(bad_level)) {
    i <- bad_level[1L]
    s <- states[[i]]
    bad <- names(s)[s != "admissible"][1L]
    fail(sprintf("%s has no admissible two-level solution on record (%s: %s); refit it with this version of medfit.",
                 nm[i], bad, s[[bad]]), "admissibility")
  }

  # K2: the same observed variables at each level (radix order, ADR N-10)
  within <- lapply(models, function(m) sort(m@internals$ram$within, method = "radix"))
  between <- lapply(models, function(m) sort(m@internals$ram$between, method = "radix"))
  same_level <- function(sets) vapply(sets[-1L], identical, logical(1), sets[[1L]])
  same_obs <- all(same_level(within)) && all(same_level(between))
  if (!same_obs) {
    i <- which(!c(TRUE, same_level(within) & same_level(between)))[1L]
    list_of <- function(x) if (length(x)) paste(x, collapse = ", ") else "none"
    fail(sprintf(paste0("%s and %s use different observed variables (within: %s against %s; between: %s against %s): ",
                        "their likelihoods describe different data, so they cannot be compared."),
                 nm[1L], nm[i], list_of(within[[1L]]), list_of(within[[i]]),
                 list_of(between[[1L]]), list_of(between[[i]])), "observed")
  }

  # K3: the same rows. First the count, then the model variables themselves, indexed by the FIRST fit's sorted names
  # (a fit's own column order follows its model lines, which does not change the likelihood), compared as the
  # single-level anova() compares its data: all.equal at 1e-12
  n_obs <- vapply(models, function(m) as.integer(m@n_obs), integer(1))
  same_rows <- all(n_obs == n_obs[1L])
  if (!same_rows) {
    i <- which(n_obs != n_obs[1L])[1L]
    fail(sprintf("%s and %s were fitted to different numbers of rows (%d and %d), so they cannot be compared.",
                 nm[1L], nm[i], n_obs[[1L]], n_obs[[i]]), "rows")
  }
  v <- c(within[[1L]], between[[1L]])
  mats <- lapply(models, function(m) tryCatch(unname(as.matrix(m@data[, v, drop = FALSE])), error = function(e) NULL))
  same_data <- vapply(mats[-1L], function(x) !is.null(x) && isTRUE(all.equal(mats[[1L]], x, tolerance = 1e-12)),
                      logical(1))
  if (!all(same_data)) {
    i <- which(!same_data)[1L] + 1L
    fail(sprintf(paste0("%s and %s were fitted to different data (the model variables differ in at least one row), ",
                        "so they cannot be compared."), nm[1L], nm[i]), "data")
  }

  # K4: the same cluster assignment, by first-appearance codes of the likelihood's own grouping (the same codes as
  # `.sem_loglik_basis()`, `.sem_cluster_codes()`), never the ledger `sample_hash`, which does not separate two
  # assignments of the same rows
  ids <- lapply(models, function(m) m@internals$cluster_ids)
  no_ids <- which(!vapply(seq_along(models), function(i) !is.null(ids[[i]]) && length(ids[[i]]) == n_obs[[i]],
                          logical(1)))
  if (length(no_ids)) {
    fail(sprintf("%s has no cluster assignment on record; refit it with this version of medfit.", nm[no_ids[1L]]),
         "partition")
  }
  codes <- lapply(ids, function(i) .sem_cluster_codes(i))
  same_part <- all(vapply(codes[-1L], identical, logical(1), codes[[1L]]))
  if (!same_part) {
    i <- which(!vapply(codes, identical, logical(1), codes[[1L]]))[1L]
    fail(sprintf(paste0("%s and %s assign the rows to different clusters; a two-level likelihood depends on the ",
                        "cluster assignment, so the fits cannot be compared."), nm[1L], nm[i]), "partition")
  }
  invisible(TRUE)
}
