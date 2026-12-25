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

# ---- anova() of native two-level fits (#708, stage S2b) -------------------------------------------------------------
#
# The likelihood-ratio test of two fits already made; nothing is refitted. The statistic is the same `n_obs * f`
# difference as the single-level test, that is -2 times the log-likelihood difference. Nesting is checked level by level
# on the parameter table (`.sem_anova_twolevel_nested()`), because the single-level keys (`lhs op rhs`) carry no level
# and accepted four pairs that are not nested (#670). The boundary rule is `.sem_anova_twolevel_boundary()`.

# The comparison of several native two-level fits (spec D2, D6): the same-data checks, convergence, K9, K6 and K5, in
# that order. `models` is a named list of two-level SEMFits.
.sem_anova_twolevel <- function(models) {
  if (length(models) < 2L) {
    # D10: the single-level message, so a lone fit is told what the call needs
    return(.sem_anova(models))
  }
  .sem_twolevel_same_data(models, "anova()")
  for (i in seq_along(models)) {
    if (!isTRUE(models[[i]]@converged)) {
      stop(sprintf("'%s' did not converge, so its discrepancy cannot be compared.", names(models)[i]), call. = FALSE)
    }
  }
  # K9: a nonlinear row has no level-by-level nesting check; the equal-indirect test is the route for that null
  for (i in seq_along(models)) {
    cons <- models[[i]]@internals$constraints
    if (!is.null(cons) && nrow(cons) && .sem_has_nonlinear_constraint(cons)) {
      .twolevel_abort(
        sprintf(paste0("anova(): '%s' has a nonlinear constraint, and a two-level fit with one is not tested for ",
                       "nesting; for the equality of the within and between indirect effects use ",
                       "twolevel_equal_indirect()"), names(models)[i]),
        "medfit_error_twolevel_unsupported"
      )
    }
  }
  # least restricted first (smallest df), the order lavTestLRT() uses; each row is tested against the previous
  df <- vapply(models, function(m) m@df, numeric(1))
  models <- models[order(df, seq_along(df))]
  df <- sort(df)
  for (i in seq_along(models)[-1L]) {
    if (!(df[[i]] > df[[i - 1L]])) {
      .sem_twolevel_incomparable(
        sprintf(paste0("anova(): '%s' and '%s' have the same degrees of freedom (%g): neither restricts the other, ",
                       "so there is no likelihood-ratio test."), names(models)[i - 1L], names(models)[i], df[[i]]),
        "df"
      )
    }
  }
  n <- models[[1L]]@n_obs
  reference <- NULL
  rows <- vector("list", length(models))
  rows[[1L]] <- list(df = df[[1L]], chisq_diff = NA_real_, df_diff = NA_real_, p = NA_real_, p_valid = NA)
  for (i in seq_along(models)[-1L]) {
    full <- models[[i - 1L]]
    restricted <- models[[i]]
    label <- c(names(models)[i - 1L], names(models)[i])
    tested <- .sem_anova_twolevel_nested(full, restricted, label)
    diff <- n * (restricted@f - full@f)
    if (diff < -1e-6) {
      stop(sprintf(paste0("'%s' has a smaller discrepancy than '%s', which it restricts (difference %.3g): one of ",
                          "the two fits is not at its global optimum, so the statistic is not available."),
                   label[2L], label[1L], diff), call. = FALSE)
    }
    diff <- max(diff, 0)
    ddf <- df[[i]] - df[[i - 1L]]
    # one level-2 variance tested against a declared bound of 0: the 50:50 mixture (C6: a table of two models only)
    mixture <- if (length(models) == 2L) .sem_anova_zero_variance(full, restricted)
    if (!is.null(mixture) && mixture$at_bound && diff > .sem_anova_zero_tol) {
      rlang::warn(
        sprintf(paste0("anova(): the level-2 variance of %s sits at its bound of 0 in '%s', the model '%s' fits, yet ",
                       "the statistic is %.3g: one of the two fits is not at its optimum, so the p-value is not ",
                       "valid."),
                mixture$variable, label[1L], label[2L], diff),
        class = "medfit_warning_twolevel_boundary"
      )
      mixture <- NULL
      p_valid <- FALSE
    } else if (is.null(mixture)) {
      p_valid <- .sem_anova_twolevel_boundary(restricted, tested, label)
    } else {
      p_valid <- TRUE
      if (mixture$at_bound) diff <- 0
    }
    row <- list(df = df[[i]], chisq_diff = diff, df_diff = ddf,
                p = stats::pchisq(diff, df = ddf, lower.tail = FALSE), p_valid = p_valid)
    if (!is.null(mixture)) {
      # P(T >= diff) under the mixture: 1 at 0, else half the chi-square(1) tail
      if (diff > 0) row$p <- 0.5 * row$p
      reference <- sprintf(paste0("Reference for the level-2 variance of %s: 50:50 mixture of chi-square(0) and ",
                                  "chi-square(1); large-sample, conservative with few clusters\n"), mixture$variable)
    }
    rows[[i]] <- row
  }
  tab <- data.frame(
    Df = vapply(rows, `[[`, numeric(1), "df"), Chisq = rep(NA_real_, length(rows)),
    `Chisq diff` = vapply(rows, `[[`, numeric(1), "chisq_diff"), `Df diff` = vapply(rows, `[[`, numeric(1), "df_diff"),
    `Pr(>Chisq)` = vapply(rows, `[[`, numeric(1), "p"), row.names = names(models), check.names = FALSE
  )
  n_clusters <- length(unique(.sem_cluster_codes(models[[1L]]@internals$cluster_ids)))
  structure(tab, heading = c("Likelihood-ratio (chi-square difference) test for SEMFit models\n",
                             sprintf(paste0("n = %d rows in %d clusters; Chisq diff is -2 times the log-likelihood ",
                                            "difference (Chisq is NA: no saturated two-level model is fitted)\n"),
                                     n, n_clusters), reference),
            p_valid = stats::setNames(vapply(rows, `[[`, logical(1), "p_valid"), names(models)),
            class = c("anova", "data.frame"))
}

# One fit's parameter rows as level-aware keys: the level comes from `@table`, never from `@internals$partable`, whose
# `level` column is `NA` (F3). `index` is the theta index of a free row (a shared label gives two rows one index) and
# `est` the fixed value of a fixed row. A row absent from the table is fixed at 0.
.sem_twolevel_rows <- function(m) {
  tab <- m@table
  pt <- m@internals$partable
  lab <- as.character(tab$label)
  lab[is.na(lab)] <- ""
  data.frame(
    key = paste0(tab$level, "|", .sem_row_key(tab$lhs, tab$op, tab$rhs)), level = tab$level, lhs = tab$lhs, op = tab$op,
    rhs = tab$rhs, free = tab$free, index = ifelse(tab$free, m@internals$par_map, NA_integer_), est = tab$est,
    label = lab, lower = pt$lower, upper = pt$upper,
    aligned = identical(paste(pt$lhs, pt$op, pt$rhs), paste(tab$lhs, tab$op, tab$rhs)),
    stringsAsFactors = FALSE
  )
}

# A key as the nesting messages write it: `level 2: M ~ X`.
.sem_twolevel_key_text <- function(rows) {
  trimws(paste0("level ", rows$level, ": ", rows$lhs, " ", rows$op, " ", rows$rhs))
}

# Does the affine value `a'theta + b` of a restricted fit vanish on everything its equalities allow? `know` holds the
# fit's linear equality rows (`A theta + b = 0`). True when `a` is zero and `b` is, or when `a` is a combination
# `lambda' A` with `lambda' b_know = b` (the row-space test of `.sem_anova_kept()`; a rank-deficient `A` keeps the
# coefficients of its independent rows, the others are set to 0).
.sem_twolevel_zero_implied <- function(a, b, know, tol = 1e-8) {
  if (all(abs(a) < 1e-12)) {
    return(abs(b) <= tol)
  }
  if (is.null(know) || !length(know$A)) {
    return(FALSE)
  }
  lambda <- tryCatch(qr.coef(qr(t(know$A)), a), error = function(e) NULL)
  if (is.null(lambda)) {
    return(FALSE)
  }
  lambda[is.na(lambda)] <- 0
  sqrt(sum((drop(t(know$A) %*% lambda) - a)^2)) < 1e-6 && abs(sum(lambda * know$b) - b) < 1e-6
}

# The linear equality rows of a fit in its own parameter space (NULL when it has none).
.sem_twolevel_eq_rows <- function(m) {
  cons <- m@internals$constraints
  rows <- if (is.null(cons)) NULL else .sem_constraint_rows(cons, m@internals$ram)
  if (is.null(rows) || !length(rows$eq$A)) NULL else rows$eq
}

# Level-by-level nesting of `restricted` in `full` (K5, spec section 6) and the tested set. A row's value under the
# restricted fit is an affine function `a'theta_R + b`: a free row is its parameter, a fixed row its value, an absent
# row 0. A condition is implied when it follows from the restricted fit's linear equalities. `restricted` is nested
# when every one of these holds, level by level:
#   1 and 2. a row the full fit fixes (an absent one at 0 included) keeps that value;
#   3. rows that share a parameter in `full` (a label tie, within or across levels) are equal;
#   4. every linear equality of `full`, written in the rows' values, holds;
#   5. every bound of `full` is kept: the value is inside it and fixed, or the restricted bound is at least as tight;
#   6. every inequality of `full` appears verbatim in `restricted`, with the same meaning in its parameter space.
# Returns the tested set: `zero`, the rows the restricted fit forces to 0 and the full fit leaves free (K8a), and
# `names`, the restricted parameters a boundary can bind (`.sem_anova_warn_boundary()`): the ties it adds, the
# equalities it adds, and the bounds and inequalities that only it has or that are not already active at the full fit
# (D-A).
.sem_anova_twolevel_nested <- function(full, restricted, label) {
  fr <- .sem_twolevel_rows(full)
  rr <- .sem_twolevel_rows(restricted)
  p_f <- length(full@internals$ram$par_names)
  p_r <- length(restricted@internals$ram$par_names)
  know <- .sem_twolevel_eq_rows(restricted)
  know_f <- .sem_twolevel_eq_rows(full)
  # a row's value under a fit: list(a, b) over that fit's parameters
  value <- function(rows, key, p) {
    a <- numeric(p)
    i <- match(key, rows$key)
    if (is.na(i)) {
      return(list(a = a, b = 0))
    }
    if (rows$free[i]) {
      a[rows$index[i]] <- 1
      return(list(a = a, b = 0))
    }
    list(a = a, b = rows$est[i])
  }
  implied_r <- function(v, shift = 0) .sem_twolevel_zero_implied(v$a, v$b - shift, know)
  unmet <- character()

  # rules 1 and 2: the rows the full fit fixes (absent rows are fixed at 0), and the rows only the restricted fit has
  fixed_keys <- unique(c(fr$key[!fr$free], setdiff(rr$key, fr$key)))
  for (k in fixed_keys) {
    fi <- match(k, fr$key)
    target <- if (is.na(fi)) 0 else fr$est[fi]
    if (!implied_r(value(rr, k, p_r), target)) {
      unmet <- c(unmet, sprintf("%s fixed at %s", .sem_twolevel_key_text(rr[match(k, rr$key), ]), format(target)))
    }
  }

  # rule 3: rows that share a parameter in the full fit are equal in the restricted fit
  for (j in unique(fr$index[!is.na(fr$index)])) {
    ks <- fr$key[which(fr$index == j)]
    if (length(ks) < 2L) next
    first <- value(rr, ks[1L], p_r)
    for (k in ks[-1L]) {
      v <- value(rr, k, p_r)
      if (!.sem_twolevel_zero_implied(first$a - v$a, first$b - v$b, know)) {
        unmet <- c(unmet, sprintf("the tie of %s with %s", .sem_twolevel_key_text(fr[match(ks[1L], fr$key), ]),
                                  .sem_twolevel_key_text(fr[match(k, fr$key), ])))
      }
    }
  }

  # rule 4: the linear equalities of the full fit, each parameter replaced by a row's value under the restricted fit
  if (!is.null(know_f)) {
    rep_key <- fr$key[match(seq_len(p_f), fr$index)]
    for (i in seq_len(nrow(know_f$A))) {
      a <- numeric(p_r)
      b <- know_f$b[i]
      known <- TRUE
      for (j in which(abs(know_f$A[i, ]) > 0)) {
        if (is.na(rep_key[j])) {
          known <- FALSE
          break
        }
        v <- value(rr, rep_key[j], p_r)
        a <- a + know_f$A[i, j] * v$a
        b <- b + know_f$A[i, j] * v$b
      }
      if (!known || !.sem_twolevel_zero_implied(a, b, know)) {
        unmet <- c(unmet, sprintf("the constraint '%s'", know_f$text[i]))
      }
    }
  }

  # rule 5: the bounds of the full fit (the level of a bound is the `@table` row's, F3)
  lo <- function(x) ifelse(is.finite(x), x, -Inf)
  up <- function(x) ifelse(is.finite(x), x, Inf)
  for (i in which(is.finite(fr$lower) | is.finite(fr$upper))) {
    j <- match(fr$key[i], rr$key)
    value_r <- if (is.na(j)) 0 else rr$est[j]
    fixed_r <- is.na(j) || !rr$free[j]
    inside <- .sem_anova_inside(value_r, lo(fr$lower[i]), up(fr$upper[i]), fixed_r)
    tight <- fixed_r || (lo(rr$lower[j]) >= lo(fr$lower[i]) && up(rr$upper[j]) <= up(fr$upper[i]))
    if (!inside || !tight) {
      unmet <- c(unmet, paste0("the bound on ", .sem_twolevel_key_text(fr[i, ])))
    }
  }

  # rule 6: the inequalities of the full fit, verbatim and on the same rows
  ineq <- function(m) {
    cons <- m@internals$constraints
    rows <- if (is.null(cons)) NULL else .sem_constraint_rows(cons, m@internals$ram)
    if (is.null(rows) || !length(rows$ineq$A)) NULL else rows$ineq
  }
  ineq_f <- ineq(full)
  ineq_r <- ineq(restricted)
  # the full fit's row written in the restricted fit's parameter space, so a label tie there changes nothing
  same_rows <- function(i, k) {
    raw_f <- .sem_anova_ineq_raw(full, ineq_f$text[i])
    raw_r <- .sem_anova_ineq_raw(restricted, ineq_r$text[k])
    !is.null(raw_f) && !is.null(raw_r) && .sem_anova_ineq_row_same(fr, rr, raw_f$a, raw_f$b, raw_r$a, raw_r$b)
  }
  if (!is.null(ineq_f)) {
    for (i in seq_along(ineq_f$text)) {
      k <- match(ineq_f$text[i], ineq_r$text)
      if (is.na(k) || !same_rows(i, k)) {
        unmet <- c(unmet, sprintf("the constraint '%s'", ineq_f$text[i]))
      }
    }
  }
  if (!rr$aligned[1L] || !fr$aligned[1L]) {
    unmet <- c(unmet, "the bounds of the parameter table, which do not line up with its rows")
  }
  if (length(unmet)) {
    .sem_twolevel_incomparable(
      sprintf("anova(): '%s' is not nested in '%s' level by level: it does not keep %s.", label[2L], label[1L],
              paste(unique(unmet), collapse = "; ")),
      "nesting"
    )
  }

  # the tested set. `zero`: free in the full fit, forced to 0 by the restricted fit and not by the full fit (K8a)
  zero <- character()
  for (k in fr$key[fr$free]) {
    if (implied_r(value(rr, k, p_r))) {
      v <- value(fr, k, p_f)
      if (!.sem_twolevel_zero_implied(v$a, v$b, know_f)) zero <- c(zero, k)
    }
  }
  # names: the restricted parameters a boundary can bind
  par_names <- restricted@internals$ram$par_names
  nm <- character()
  # (1) ties the restricted fit adds: two full-fit parameters merged into one
  for (j in unique(rr$index[!is.na(rr$index)])) {
    ks <- rr$key[which(rr$index == j)]
    fi <- fr$index[match(ks, fr$key)]
    fi <- fi[!is.na(fi)]
    if (length(unique(fi)) > 1L) nm <- c(nm, par_names[j])
  }
  # (2) the equalities it adds
  nm <- c(nm, .sem_anova_added(full, restricted))
  # (3) D-A: bounds and inequalities that only the restricted fit has, or that the full fit does not hold active
  active_f <- full@diagnostics$active_bounds
  for (i in which(rr$free & (is.finite(rr$lower) | is.finite(rr$upper)))) {
    j <- match(rr$key[i], fr$key)
    same <- !is.na(j) && fr$free[j] && identical(unname(lo(fr$lower[j])), unname(lo(rr$lower[i]))) &&
      identical(unname(up(fr$upper[j])), unname(up(rr$upper[i]))) &&
      full@internals$ram$par_names[fr$index[j]] %in% active_f &&
      identical(.sem_anova_bound_side(full@theta[fr$index[j]], fr$lower[j], fr$upper[j]),
                .sem_anova_bound_side(restricted@theta[rr$index[i]], rr$lower[i], rr$upper[i]))
    if (!same) nm <- c(nm, par_names[rr$index[i]])
  }
  if (!is.null(ineq_r)) {
    for (k in seq_along(ineq_r$text)) {
      i <- match(ineq_r$text[k], ineq_f$text)
      kept_active <- !is.na(i) && same_rows(i, k) &&
        sum(ineq_f$A[i, ] * full@theta) + ineq_f$b[i] > -1e-6
      if (!kept_active) nm <- c(nm, par_names[abs(ineq_r$A[k, ]) > 0])
    }
  }
  zero_rows <- fr[match(zero, fr$key), c("level", "lhs", "op", "rhs")]
  # a level-2 variance forced to 0 is already reported by K8a: not again as a value fixed at a bound of the full fit.
  # Only those rows: a slope or another row at a bound of 0 is a cause of its own
  at_bound <- .sem_anova_fixed_at_bound(full, restricted)
  k8a <- zero_rows$level == 2L & zero_rows$op == "~~" & zero_rows$lhs == zero_rows$rhs
  keys <- attr(at_bound, "key")
  if (length(keys) == length(at_bound)) {
    keep <- !(keys %in% zero[k8a])
    at_bound <- structure(at_bound[keep], key = keys[keep])
  }
  list(zero = zero_rows, names = unique(nm), at_bound = at_bound)
}

# What an inequality row says in level-aware terms: the sorted (coefficient, level-aware key) pairs of the parameters
# it touches, and its constant. A parameter shared by several rows (a label tie) contributes each of its keys. Two rows
# with the same text but the labels on swapped rows differ here (`a_b > a_w` reads level 1 above level 2 in one fit and
# level 2 above level 1 in the other), which the set of keys alone cannot tell (rule 6).
.sem_anova_ineq_signature <- function(rows, a, b) {
  parts <- character()
  for (j in which(abs(a) > 0)) {
    parts <- c(parts, paste(format(round(a[j], 8L), nsmall = 8L), rows$key[which(rows$index == j)], sep = " * "))
  }
  c(sort(parts, method = "radix"), paste("constant", format(round(b, 8L), nsmall = 8L)))
}

# A statistic this small at a variance on its bound is rounding between two fits of the same model.
.sem_anova_zero_tol <- 1e-6

# Is the pair a test of one level-2 variance against a declared bound of 0, for which the 50:50 mixture of chi-square(0)
# and chi-square(1) is the large-sample reference (Self and Liang, 1987; Stram and Lee, 1994)? NULL when it is not,
# else `variable` and `at_bound` (the full fit holds the variance at its bound). The conditions C1 to C5 are those of
# SPEC-level2-zero-variance-2026-12-24, stricter than nesting with one df:
#   C1. the full fit frees the variance with a coefficient of its own, a lower bound of exactly 0 and no upper bound;
#   C2. the restricted fit fixes it at a literal 0, and every other row of the two tables is the same, bounds included;
#       neither fit has an equality or inequality constraint;
#   C3. no residual covariance of the variable is free or nonzero: a zero variance would force it to 0 as well, and the
#       reference would be a mixture of chi-square(1) and chi-square(2);
#   C4. the variable has a level-2 regression and predicts nothing at level 2 (a zero variance of a predictor can leave
#       slopes undefined);
#   C5. nothing else is on or near a boundary: no other level-2 variance is 0 or below 1% of its implied total, the
#       other residuals are not nearly collinear, and no other bound is active, in either fit.
.sem_anova_zero_variance <- function(full, restricted) {
  fr <- .sem_twolevel_rows(full)
  rr <- .sem_twolevel_rows(restricted)
  # a defined effect (`ind := a*b`) is stored beside the constraints and restricts nothing
  has_cons <- function(m) any(m@internals$constraints$op != ":=")
  if (!fr$aligned[1L] || !rr$aligned[1L] || has_cons(full) || has_cons(restricted) || anyDuplicated(fr$key) ||
        !setequal(fr$key, rr$key) || nrow(fr) != nrow(rr)) {
    return(NULL)
  }
  rr <- rr[match(fr$key, rr$key), ]
  k <- which(fr$free & !rr$free)
  if (length(k) != 1L || fr$level[k] != 2L || fr$op[k] != "~~" || fr$lhs[k] != fr$rhs[k]) {
    return(NULL)
  }
  v <- fr$lhs[k]
  # C1 and C2, the tested row
  if (!identical(unname(fr$lower[k]), 0) || is.finite(fr$upper[k]) || rr$est[k] != 0 ||
        sum(fr$index == fr$index[k], na.rm = TRUE) != 1L) {
    return(NULL)
  }
  # C2, every other row; free rows are matched by the pattern of shared parameters, fixed rows by value
  f0 <- fr[-k, ]
  r0 <- rr[-k, ]
  pattern <- function(x) match(x$index, unique(x$index[x$free]))
  bound <- function(x) ifelse(is.finite(x), x, NA_real_)
  if (!identical(f0$free, r0$free) || !identical(pattern(f0), pattern(r0)) ||
        !identical(f0$est[!f0$free], r0$est[!r0$free]) || !identical(bound(f0$lower), bound(r0$lower)) ||
        !identical(bound(f0$upper), bound(r0$upper))) {
    return(NULL)
  }
  # C3 and C4
  b <- f0$level == 2L
  touches <- b & f0$op == "~~" & (f0$lhs == v | f0$rhs == v)
  if (any(touches & (f0$free | f0$est != 0)) || !any(b & f0$op == "~" & f0$lhs == v) ||
        any(b & f0$op == "~" & f0$rhs == v & (f0$free | f0$est != 0))) {
    return(NULL)
  }
  # C5
  own <- full@internals$ram$par_names[fr$index[k]]
  clear <- function(m) {
    ram <- m@internals$ram
    other <- setdiff(ram$ram2$vars, v)
    s <- .sem_level2_residual(ram, unname(m@theta))
    s <- s[match(other, ram$ram2$vars), match(other, ram$ram2$vars), drop = FALSE]
    # every variance, estimated or fixed (`.mbco_level2_near_zero()` reads the estimated ones only)
    mom <- .sem_twolevel_implied(ram, unname(m@theta))
    total <- diag(mom$sigma_b)[match(other, rownames(mom$sigma_b))]
    w <- match(other, rownames(mom$sigma_w))
    total <- total + ifelse(is.na(w), 0, diag(mom$sigma_w)[w])
    if (any(diag(s) < 0.01 * total) || length(setdiff(m@diagnostics$active_bounds, own))) {
      return(FALSE)
    }
    min(eigen(stats::cov2cor(s), symmetric = TRUE, only.values = TRUE)$values) >= 0.01
  }
  if (!clear(full) || !clear(restricted)) {
    return(NULL)
  }
  list(variable = v, at_bound = own %in% full@diagnostics$active_bounds)
}

# The null on the boundary of the parameter space for a two-level `anova()` (D7). K8a, exact: the restricted fit
# forces a level-2 variance to 0 that the full fit leaves free, so the statistic is a mixture of chi-squares: the
# classed warning and `p_valid = FALSE` (one variance tested against a declared bound of 0 is handled before this, by
# `.sem_anova_zero_variance()`). The active bounds and inequalities go through the same
# `.sem_anova_warn_boundary()` call, so a pair with several causes raises one warning that names them all. K8b: a
# free level-2 variance below 1% of its implied between + within variance at the restricted fit (the IG3 D4 rule of
# `mbco_sem()`) warns and leaves `p_valid` alone. Returns whether the chi-square p-value is valid.
.sem_anova_twolevel_boundary <- function(restricted, tested, label) {
  zero <- tested$zero
  at_zero <- zero$lhs[zero$level == 2L & zero$op == "~~" & zero$lhs == zero$rhs]
  # one warning for the pair, K8a and the active bounds together (`.sem_anova_warn_boundary()`)
  valid <- .sem_anova_warn_boundary(restricted, tested$names, label, class = "medfit_warning_twolevel_boundary",
                                    at_bound = tested$at_bound, zero = at_zero)
  near <- .mbco_level2_near_zero(list(table = restricted@table, ram = restricted@internals$ram,
                                      theta = restricted@theta, par_map = restricted@internals$par_map))
  if (length(near)) {
    rlang::warn(
      sprintf(paste0("anova(): a level-2 variance is near zero at '%s' (%s: below 1%% of its implied between + ",
                     "within variance): the chi-square reference may not hold there; this cut is borrowed from ",
                     "mbco_sem() and is not calibrated for anova(), so p_valid is not changed."),
              label[2L], paste(near, collapse = ", ")),
      class = "medfit_warning_twolevel_near_boundary"
    )
  }
  valid
}
