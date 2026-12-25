# Native SEM engine: the likelihood-ratio test for nested fits, `anova()` on `SEMFit`.
#
# `anova(fit_restricted, fit_full)` compares two fits that were already made; it never refits, so it cannot
# seed a refit from another fit's estimates (the refit trap: starting a restricted fit from the full fit's
# estimates can stop at an infeasible point with diffLL 0, where a clean start gives the true value). The
# fits are measured on the same discrepancy `n_obs * f`, the quantity `mbco_sem()` differences per refit.
#
# Nesting is checked by parameter-table inclusion, a necessary condition and not a proof: both fits must
# use the same observed variables and rows, the restricted fit may free no parameter the other leaves out,
# nonzero fixed RAM rows must agree, and its degrees of freedom must be larger. Models that pass but are not nested
# in substance (different latent structures with the same row labels) are the user's responsibility.

#' @noRd
S7::method(anova, SEMFit) <- function(object, ...) {
  dots <- list(...)
  exprs <- c(list(substitute(object)), as.list(substitute(list(...)))[-1L])
  models <- c(list(object), dots)
  nm <- names(models)
  if (is.null(nm)) {
    nm <- rep("", length(models))
  }
  unnamed <- is.na(nm) | !nzchar(nm)
  nm[unnamed] <- vapply(exprs[unnamed], function(e) paste(deparse(e), collapse = ""), character(1))
  names(models) <- nm
  # #708 S2b: native two-level fits compared with each other are tested level by level, in sem-twolevel-compare.R
  if (.sem_twolevel_all(models)) {
    out <- .sem_anova_twolevel(models)
    .sem_warn_robust_difference(models, "anova()")
    return(out)
  }
  # #670: the same-data and nesting checks read single-level fields (`ram$obs`, level-free keys), so a mixed call, a
  # native two-level fit beside a single-level fit or another class, is refused before any helper runs
  for (m in models) .sem_twolevel_refuse(m, "anova()", hint = .sem_twolevel_compare_hint, yet = FALSE)
  for (m in models) .sem_fiml_refuse(m, "anova()")
  out <- .sem_anova(models)
  # after every refusal, so a call that returns nothing raises no caveat; once per call, not once per refit
  .sem_warn_robust_difference(models, "anova()")
  out
}

# The estimators whose chi-square difference lavaan's `lavTestLRT()` scales and medfit does not: `anova()` and
# `mbco_sem()` return the plain ML likelihood-ratio difference for them. "ML" and "MLF" use the plain test by
# definition, so they are not listed. `models` is a list of SEMFit; an ML fit stores no `@diagnostics$estimator`.
.sem_robust_difference_estimators <- function(models) {
  est <- vapply(models, function(m) {
    e <- m@diagnostics$estimator
    if (is.null(e)) "ML" else e[[1L]]
  }, character(1))
  unique(est[est %in% c("MLR", "MLM", "MLMV", "MLMVS")])
}

# Signal `medfit_warning_robust_difference` when `anova()` or `mbco_sem()` (`what`, with parentheses) was called on a
# fit whose estimator is robust. The result is unchanged; only the caveat is added. Internal callers that want the plain
# difference (`compare_lr()`) muffle it by class.
.sem_warn_robust_difference <- function(models, what) {
  est <- .sem_robust_difference_estimators(models)
  if (!length(est)) {
    return(invisible(FALSE))
  }
  q <- paste0("\"", est, "\"")
  if (length(q) > 1L) {
    q <- paste(paste(q[-length(q)], collapse = ", "), "and", q[[length(q)]])
  }
  subject <- if (length(est) > 1L) {
    paste0("Fits made with estimators ", q, " are")
  } else {
    paste0("A fit made with estimator = ", q, " is")
  }
  these <- if (length(est) > 1L) "these estimators" else "this estimator"
  rlang::warn(
    paste0(subject, " tested by ", what, " with the unscaled maximum-likelihood likelihood-ratio difference. ",
           "lavaan's lavTestLRT() scales the difference for ", these, "; medfit reports the unscaled difference, ",
           "so the statistic and p-value here are not lavaan's scaled ones."),
    class = "medfit_warning_robust_difference"
  )
  invisible(TRUE)
}

.sem_anova <- function(models) {
  if (length(models) < 2L) {
    stop("anova() for a SEMFit needs at least two fits: the restricted model and the model it is nested in.",
         call. = FALSE)
  }
  ok <- vapply(models, function(m) S7::S7_inherits(m, SEMFit), logical(1))
  if (!all(ok)) {
    stop("every model passed to anova() must be a SEMFit from fit_sem(); not a SEMFit: ",
         paste(names(models)[!ok], collapse = ", "), call. = FALSE)
  }
  for (i in seq_along(models)) {
    m <- models[[i]]
    if (!is.null(m@internals$weights)) {
      stop(sprintf(paste0("'%s' was fitted with sampling weights: the weighted discrepancy is not a likelihood, ",
                          "so the difference of two of them is not chi-square."), names(models)[i]), call. = FALSE)
    }
    if (!isTRUE(m@converged)) {
      stop(sprintf("'%s' did not converge, so its discrepancy cannot be compared.", names(models)[i]), call. = FALSE)
    }
  }
  .sem_check_modeltest(models, "anova()")
  .sem_check_comparable(models)
  # Least restricted first (smallest df), the order lavaan's lavTestLRT() uses; each row is tested against the previous.
  df <- vapply(models, function(m) m@df, numeric(1))
  models <- models[order(df, seq_along(df))]
  df <- sort(df)
  .sem_anova_same_data(models)
  n <- models[[1L]]@n_obs
  rows <- vector("list", length(models))
  rows[[1L]] <- list(df = df[[1L]], chisq = n * models[[1L]]@f, chisq_diff = NA_real_, df_diff = NA_real_, p = NA_real_,
                     p_valid = NA)
  for (i in seq_along(models)[-1L]) {
    full <- models[[i - 1L]]
    restricted <- models[[i]]
    label <- c(names(models)[i - 1L], names(models)[i])
    if (!(df[[i]] > df[[i - 1L]])) {
      stop(sprintf(paste0("'%s' and '%s' have the same degrees of freedom (%g): neither restricts the other, so ",
                          "there is no likelihood-ratio test."), label[1L], label[2L], df[[i]]), call. = FALSE)
    }
    tested <- .sem_anova_nested(full, restricted, label)
    diff <- n * (restricted@f - full@f)
    if (diff < -1e-6) {
      stop(sprintf(paste0("'%s' has a smaller discrepancy than '%s', which it restricts (difference %.3g): one of ",
                          "the two fits is not at its global optimum, so the statistic is not available."),
                   label[2L], label[1L], diff), call. = FALSE)
    }
    diff <- max(diff, 0)
    p_valid <- .sem_anova_warn_boundary(restricted, tested, label)
    ddf <- df[[i]] - df[[i - 1L]]
    rows[[i]] <- list(df = df[[i]], chisq = n * restricted@f, chisq_diff = diff, df_diff = ddf,
                      p = stats::pchisq(diff, df = ddf, lower.tail = FALSE), p_valid = p_valid)
  }
  tab <- data.frame(
    Df = vapply(rows, `[[`, numeric(1), "df"), Chisq = vapply(rows, `[[`, numeric(1), "chisq"),
    `Chisq diff` = vapply(rows, `[[`, numeric(1), "chisq_diff"), `Df diff` = vapply(rows, `[[`, numeric(1), "df_diff"),
    `Pr(>Chisq)` = vapply(rows, `[[`, numeric(1), "p"), row.names = names(models), check.names = FALSE
  )
  structure(tab, heading = c("Likelihood-ratio (chi-square difference) test for SEMFit models\n",
                             sprintf("n = %d; Chisq is n times the minimized discrepancy\n", n)),
            p_valid = stats::setNames(vapply(rows, `[[`, logical(1), "p_valid"), names(models)),
            class = c("anova", "data.frame"))
}

# The same observed variables and the same rows, so the discrepancies are on one scale.
.sem_anova_same_data <- function(models) {
  obs <- lapply(models, function(m) sort(m@internals$ram$obs))
  if (!all(vapply(obs[-1L], identical, logical(1), obs[[1L]]))) {
    stop("the models must use the same observed variables: ",
         paste(sprintf("%s (%s)", names(models), vapply(obs, paste, character(1), collapse = ", ")), collapse = "; "),
         call. = FALSE)
  }
  n <- vapply(models, function(m) m@n_obs, integer(1))
  if (length(unique(n)) != 1L) {
    rows <- paste(sprintf("%s: %d", names(models), n), collapse = ", ")
    stop("the models were fitted to different numbers of rows (", rows, "), so their discrepancies are not comparable.",
         call. = FALSE)
  }
  first <- models[[1L]]@data[, obs[[1L]], drop = FALSE]
  for (i in seq_along(models)[-1L]) {
    other <- models[[i]]@data[, obs[[1L]], drop = FALSE]
    if (!isTRUE(all.equal(unname(as.matrix(first)), unname(as.matrix(other)), tolerance = 1e-12))) {
      stop(sprintf("'%s' and '%s' were fitted to different data.", names(models)[1L], names(models)[i]), call. = FALSE)
    }
  }
  invisible(TRUE)
}

# The parameter table, with the intercepts a covariance-only fit leaves implicit written out. A fit without a mean
# structure is the saturated-mean model: every observed variable has a free intercept, so a mean-structure fit that
# fixes or constrains one of them restricts it (`y ~ 0*1` is one degree of freedom), and a covariance-only fit
# never restricts a mean-structure fit that frees them all (equal degrees of freedom).
.sem_anova_table <- function(m) {
  tab <- m@table
  ram <- m@internals$ram
  if (isTRUE(ram$has_mean)) {
    return(tab)
  }
  extra <- tab[rep(1L, length(ram$obs)), , drop = FALSE]
  extra[] <- lapply(extra, function(col) if (is.character(col)) rep("", length(col)) else rep(NA, length(col)))
  extra$lhs <- ram$obs
  extra$op <- "~1"
  extra$free <- TRUE
  rbind(tab, extra)
}

# One key per parameter-table row, for matching the rows of two fits. A covariance is one parameter in either order
# (`X ~~ C`, `C ~~ X`), so its two names are sorted, by radix so that the key does not depend on the locale.
.sem_row_key <- function(lhs, op, rhs) {
  rank <- sort(unique(c(lhs, rhs)), method = "radix")
  swap <- op == "~~" & match(lhs, rank) > match(rhs, rank)
  paste(ifelse(swap, rhs, lhs), op, ifelse(swap, lhs, rhs))
}

# Parameter-table inclusion. `restricted` must free no parameter that `full` leaves out; returns the tested
# parameters: those `full` frees and `restricted` does not, and those in the equality constraints `restricted`
# adds, named as in the parameter vectors.
.sem_anova_nested <- function(full, restricted, label) {
  full_tab <- .sem_anova_table(full)
  restricted_tab <- .sem_anova_table(restricted)
  row_key <- function(tab) .sem_row_key(tab$lhs, tab$op, tab$rhs)
  key <- function(tab) row_key(tab)[tab$free]
  # the messages name a row as its model writes it
  text <- function(tab) paste(tab$lhs, tab$op, tab$rhs)
  extra <- text(restricted_tab)[restricted_tab$free & !row_key(restricted_tab) %in% key(full_tab)]
  if (length(extra)) {
    stop(sprintf(paste0("'%s' is not nested in '%s': it frees parameters the other model does not (%s). ",
                        "Fit the restricted model by constraining or fixing parameters of the larger one."),
                 label[2L], label[1L], paste(extra, collapse = ", ")), call. = FALSE)
  }
  # A missing RAM row is fixed at zero. An explicit nonzero fixed row on only one side changes the model.
  missing_fixed <- function(a, b) text(a)[which(!a$free & a$est != 0 & !row_key(a) %in% row_key(b))]
  changed <- c(missing_fixed(restricted_tab, full_tab), missing_fixed(full_tab, restricted_tab))
  if (length(changed)) {
    stop(sprintf("'%s' is not nested in '%s': nonzero fixed parameters differ (%s).",
                 label[2L], label[1L], paste(changed, collapse = ", ")), call. = FALSE)
  }
  kept <- .sem_anova_kept(full, restricted)
  if (length(kept)) {
    stop(sprintf(paste0("'%s' is not nested in '%s': it does not keep %s. A restricted model must satisfy every ",
                        "constraint and fixed value of the larger one."),
                 label[2L], label[1L], paste(kept, collapse = "; ")), call. = FALSE)
  }
  dropped <- setdiff(key(full_tab), key(restricted_tab))
  tab <- full_tab
  dropped_labels <- ifelse(nzchar(tab$label) & !is.na(tab$label), tab$label, paste(tab$lhs, tab$op, tab$rhs))[
    row_key(tab) %in% dropped & tab$free
  ]
  # a dropped parameter's label can name another row of the restricted fit, which is not tested by that
  dropped_labels <- setdiff(dropped_labels, restricted@internals$ram$par_names)
  tested <- unique(c(dropped_labels, .sem_anova_added(full, restricted), .sem_anova_merged(full, restricted),
                     .sem_anova_restricted_only(full, restricted)))
  structure(tested, at_bound = .sem_anova_fixed_at_bound(full, restricted))
}

# What `full` enforces that `restricted` does not keep: fixed values that differ, and constraints the restricted
# model does not imply. A linear equality `a'theta + b = 0` of `full`, written in the restricted parameters through the
# table rows (`.sem_anova_eq_in()`), is implied when it is a combination of the restricted model's equalities; a
# nonlinear equality or an inequality must appear verbatim and mean the same on the same rows. Anything that cannot
# be established is reported, so no p-value rests on an unchecked nesting. Returns the texts not kept.
.sem_anova_kept <- function(full, restricted) {
  ptab <- function(m) {
    tab <- m@table
    name <- ifelse(nzchar(tab$label) & !is.na(tab$label), tab$label, paste0(tab$lhs, tab$op, tab$rhs))
    data.frame(key = .sem_row_key(tab$lhs, tab$op, tab$rhs), text = paste(tab$lhs, tab$op, tab$rhs), name = name,
               free = tab$free, est = tab$est, stringsAsFactors = FALSE)
  }
  pf <- ptab(full)
  pr <- ptab(restricted)
  both <- merge(pf[!pf$free, c("key", "est")], pr[!pr$free, c("key", "est")], by = "key")
  moved <- both$key[abs(both$est.x - both$est.y) > 1e-8]
  out <- if (length(moved)) paste0("the fixed value of ", pf$text[match(moved, pf$key)]) else character()
  out <- c(out, .sem_anova_bounds_kept(full, restricted), .sem_anova_ties_kept(full, restricted))
  cf <- full@internals$constraints
  cf <- if (is.null(cf)) cf else cf[cf$op %in% c("==", "<", ">"), , drop = FALSE]
  if (is.null(cf) || !nrow(cf)) {
    return(out)
  }
  cr <- restricted@internals$constraints
  text <- function(cons) if (is.null(cons)) character() else paste(cons$lhs, cons$op, cons$rhs)
  rows_f <- .sem_constraint_rows(full@internals$constraints, full@internals$ram)
  verbatim <- c(rows_f$ineq$text, rows_f$nl$text, rows_f$nli$text)
  miss <- setdiff(verbatim, text(cr))
  # an inequality with the same text must also mean the same in the restricted fit's parameter space: `b > a` on swapped
  # labels is the reverse constraint, and a changed `:=` definition is another constraint (#746)
  miss <- c(miss, .sem_anova_ineq_moved(full, restricted), .sem_anova_eq_moved(full, restricted, rows_f$nl$text))
  out <- c(out, if (length(miss)) paste0("the constraint '", miss, "'"))
  if (!length(rows_f$eq$A)) {
    return(out)
  }
  # each linear equality of `full` in the restricted parameters, by the rows it constrains and never by label (#747)
  fr <- .sem_anova_rows(full)
  rr <- .sem_anova_rows(restricted)
  know <- .sem_twolevel_eq_rows(restricted)
  p_r <- length(restricted@internals$ram$par_names)
  implicit_means <- !isTRUE(restricted@internals$ram$has_mean)
  for (i in seq_len(nrow(rows_f$eq$A))) {
    row <- .sem_anova_eq_in(fr, rr, rows_f$eq$A[i, ], rows_f$eq$b[i], p_r, implicit_means)
    if (is.null(row) || !.sem_twolevel_zero_implied(row$a, row$b, know)) {
      out <- c(out, paste0("the constraint '", rows_f$eq$text[i], "'"))
    }
  }
  out
}

# The linear row `a'theta + b` of the fit with rows `from`, written in the `p_to` parameters of the fit with rows `to`:
# each parameter becomes the value of its first row there, a free row its parameter, a fixed row its value, an omitted
# row 0 (a label tie is checked on its own). NULL when a row cannot be read: a partable that does not line up, or an
# intercept that `to` leaves implicit (`implicit_means`), which is free and not 0.
.sem_anova_eq_in <- function(from, to, a, b, p_to, implicit_means) {
  out <- numeric(p_to)
  for (j in which(abs(a) > 0)) {
    i <- match(j, from$index)
    k <- if (is.na(i)) NA_integer_ else match(from$key[i], to$key)
    if (is.na(i) || (is.na(k) && implicit_means && grepl(" ~1 ", from$key[i], fixed = TRUE))) {
      return(NULL)
    }
    if (is.na(k)) {
      next
    }
    if (!to$free[k]) {
      b <- b + a[j] * to$est[k]
    } else if (is.na(to$index[k])) {
      return(NULL)
    } else {
      out[to$index[k]] <- out[to$index[k]] + a[j]
    }
  }
  list(a = out, b = b)
}

# The nonlinear equalities of `full` that `restricted` writes with the same text but another meaning (swapped labels, a
# changed `:=` definition). Returns their texts (#747; the inequality form is `.sem_anova_ineq_moved()`).
.sem_anova_eq_moved <- function(full, restricted, text) {
  tf <- .sem_anova_ineq_trees(full, "==")
  tr <- .sem_anova_ineq_trees(restricted, "==")
  fr <- .sem_anova_rows(full)
  rr <- .sem_anova_rows(restricted)
  par_f <- full@internals$ram$par_names
  par_r <- restricted@internals$ram$par_names
  same <- vapply(text, function(x) {
    k <- match(x, tr$text)
    is.na(k) || (fr$aligned[1L] && rr$aligned[1L] &&
                   .sem_anova_tree_same(tf$tree[[match(x, tf$text)]], tr$tree[[k]], par_f, fr, rr, par_r))
  }, TRUE)
  text[!same]
}

# Equalities that repeated labels impose in `full` (`M ~ a*X`, `Y ~ a*M`: one parameter on two rows, which the
# parameter table collapses). The restricted model keeps a tie when its two rows are the same parameter, are
# fixed at equal values, or are equal by its own equality constraints (the row-space test used for constraints,
# in the restricted parameter space). A tied row the restricted model lacks cannot be established and is reported.
.sem_anova_ties_kept <- function(full, restricted) {
  describe <- function(m) {
    tab <- m@table
    name <- ifelse(nzchar(tab$label) & !is.na(tab$label), tab$label, paste0(tab$lhs, tab$op, tab$rhs))
    data.frame(key = .sem_row_key(tab$lhs, tab$op, tab$rhs), name = name,
               label = ifelse(is.na(tab$label), "", tab$label), free = tab$free, est = tab$est,
               stringsAsFactors = FALSE)
  }
  pf <- describe(full)
  pr <- describe(restricted)
  groups <- split(pf$key[pf$free & nzchar(pf$label)], pf$label[pf$free & nzchar(pf$label)])
  groups <- groups[lengths(groups) > 1L]
  if (!length(groups)) {
    return(character())
  }
  cr <- restricted@internals$constraints
  rows_r <- if (is.null(cr)) NULL else .sem_constraint_rows(cr, restricted@internals$ram)
  rn <- restricted@internals$ram$par_names
  know <- if (length(rows_r$eq$A)) rows_r$eq$A else matrix(0, 0L, length(rn))
  know_b <- if (length(rows_r$eq$A)) rows_r$eq$b else numeric()
  vec <- function(j) {
    a <- numeric(length(rn))
    if (pr$free[j]) {
      a[match(pr$name[j], rn)] <- 1
      list(a = a, b = 0)
    } else {
      list(a = a, b = pr$est[j])
    }
  }
  out <- character()
  for (label in names(groups)) {
    keys <- groups[[label]]
    idx <- match(keys, pr$key)
    if (anyNA(idx)) {
      out <- c(out, paste0("the shared label '", label, "'"))
      next
    }
    for (k in idx[-1L]) {
      u <- vec(idx[1L])
      v <- vec(k)
      a <- u$a - v$a
      b <- u$b - v$b
      ok <- if (all(a == 0)) {
        abs(b) < 1e-8
      } else if (nrow(know)) {
        lambda <- tryCatch(qr.solve(t(know), a), error = function(e) NULL)
        !is.null(lambda) && sqrt(sum((drop(t(know) %*% lambda) - a)^2)) < 1e-6 && abs(sum(lambda * know_b) - b) < 1e-6
      } else {
        FALSE
      }
      if (!ok) {
        out <- c(out, paste0("the shared label '", label, "'"))
        break
      }
    }
  }
  unique(out)
}

# Is `value` inside `[lower, upper]`? A fixed value (or the 0 of an omitted path) is exact, with no slack: a bound of
# 5e-13 excludes 0. A free estimate may sit on its bound to the optimizer's 1e-8.
.sem_anova_inside <- function(value, lower, upper, fixed) {
  slack <- c(1e-8, 0)[fixed + 1L] # 1e-8 for a free estimate, none for a fixed value
  (!is.finite(lower) || value >= lower - slack) && (!is.finite(upper) || value <= upper + slack)
}

# Bounds of `full` (`lower(0)*x`, and single-label inequalities such as `a > 0.1`, which the parser stores as
# bounds in the parameter table, not as constraint rows). A restricted model keeps a bound when its estimate or
# fixed value lies inside it (a row it omits is fixed at 0) and, for a parameter it leaves free, its own bound is at
# least as tight.
.sem_anova_bounds_kept <- function(full, restricted) {
  pf <- .sem_anova_rows(full)
  pr <- .sem_anova_rows(restricted)
  # a partable that does not line up with the table has unreadable bounds: refuse, as the other helpers do
  if (!pf$aligned[1L] || !pr$aligned[1L]) {
    return("the bounds of the parameter table, which do not line up with its rows")
  }
  lo <- function(x) ifelse(is.na(x), -Inf, x)
  up <- function(x) ifelse(is.na(x), Inf, x)
  out <- character()
  for (i in which(!is.na(pf$lower) | !is.na(pf$upper))) {
    j <- match(pf$key[i], pr$key)
    if (is.na(j)) {
      # a path the restricted model omits is fixed at 0 (#746): the bound must hold there. An intercept that a
      # covariance-only fit leaves implicit is free, so no bound on it is kept.
      if (!isTRUE(restricted@internals$ram$has_mean) && grepl(" ~1 ", pf$key[i], fixed = TRUE)) {
        out <- c(out, paste0("the bound on ", pf$text[i]))
        next
      }
      if (pf$free[i] && !.sem_anova_inside(0, lo(pf$lower[i]), up(pf$upper[i]), TRUE)) {
        out <- c(out, paste0("the bound on ", pf$text[i]))
      }
      next
    }
    inside <- .sem_anova_inside(pr$est[j], lo(pf$lower[i]), up(pf$upper[i]), !pr$free[j])
    tight <- !pr$free[j] || (lo(pr$lower[j]) >= lo(pf$lower[i]) && up(pr$upper[j]) <= up(pf$upper[i]))
    if (!inside || !tight) {
      out <- c(out, paste0("the bound on ", pf$text[i]))
    }
  }
  out
}

# Parameters in the linear equality constraints that `restricted` has and `full` does not imply, compared by the rows
# they constrain, not by text (#747). Works on single-level and level-aware (two-level) fits.
.sem_anova_added <- function(full, restricted) {
  own <- .sem_twolevel_eq_rows(restricted)
  if (is.null(own)) {
    return(character())
  }
  rows <- if (is.null(full@table$level)) .sem_anova_rows else .sem_twolevel_rows
  fr <- rows(full)
  rr <- rows(restricted)
  know <- .sem_twolevel_eq_rows(full)
  p_f <- length(full@internals$ram$par_names)
  implicit_means <- !isTRUE(full@internals$ram$has_mean)
  added <- vapply(seq_len(nrow(own$A)), function(i) {
    row <- .sem_anova_eq_in(rr, fr, own$A[i, ], own$b[i], p_f, implicit_means)
    is.null(row) || !.sem_twolevel_zero_implied(row$a, row$b, know)
  }, TRUE)
  restricted@internals$ram$par_names[colSums(abs(own$A[added, , drop = FALSE])) > 0]
}

# The parameters of the restricted fit that a repeated label puts on rows the full fit estimates separately (`M ~ s*X`
# with `X ~~ s*C`): the same restriction as `a == s`, which `.sem_anova_added()` finds. A tie the full fit's equalities
# imply is not a new restriction. An intercept that a covariance-only full fit leaves implicit is free there, so a tie
# with it is always new. Single-level fits (the two-level comparison has its own rule).
.sem_anova_merged <- function(full, restricted) {
  fr <- .sem_anova_rows(full)
  rr <- .sem_anova_rows(restricted)
  know <- .sem_twolevel_eq_rows(full)
  p_f <- length(full@internals$ram$par_names)
  implicit_means <- !isTRUE(full@internals$ram$has_mean)
  added <- vapply(seq_along(restricted@internals$ram$par_names), function(j) {
    keys <- rr$key[which(rr$index == j)]
    i <- fr$index[match(keys, fr$key)]
    i <- unique(i[!is.na(i)])
    implicit <- implicit_means * sum(grepl(" ~1 ", keys, fixed = TRUE))
    (implicit > 0 && length(i) + implicit > 1) || any(vapply(i[-1L], function(k) {
      a <- numeric(p_f)
      a[c(i[1L], k)] <- c(1, -1)
      !.sem_twolevel_zero_implied(a, 0, know)
    }, TRUE))
  }, TRUE)
  restricted@internals$ram$par_names[added]
}

# The parameter rows of a single-level fit in the shape `.sem_anova_ineq_signature()` reads: a key per row, the free
# parameter index (`par_map`), the estimate and the partable bounds. `aligned` is FALSE when the partable does not line
# up with the table, and the bounds are then unreadable.
.sem_anova_rows <- function(m) {
  tab <- m@table
  pt <- m@internals$partable
  same_rows <- identical(paste(pt$lhs, pt$op, pt$rhs), paste(tab$lhs, tab$op, tab$rhs))
  aligned <- length(m@internals$par_map) == nrow(tab) && same_rows
  data.frame(
    key = .sem_row_key(tab$lhs, tab$op, tab$rhs), text = paste(tab$lhs, tab$op, tab$rhs), free = tab$free,
    index = if (aligned) ifelse(tab$free, m@internals$par_map, NA_integer_) else rep(NA_integer_, nrow(tab)),
    est = tab$est, lower = if (aligned) pt$lower else rep(NA_real_, nrow(tab)),
    upper = if (aligned) pt$upper else rep(NA_real_, nrow(tab)), aligned = aligned, stringsAsFactors = FALSE
  )
}

# The rows of a fit with an operator in `ops` (the inequalities by default) as parsed trees: `text` (as the constraint
# rows write it), `tree` (`lhs - rhs` with the
# `:=` definitions substituted) and whether the tree is provably linear (the rule of `.sem_constraint_rows()`).
.sem_anova_ineq_trees <- function(m, ops = c("<", ">")) {
  cons <- m@internals$constraints
  none <- list(text = character(), op = character(), tree = list(), linear = logical())
  if (is.null(cons)) {
    return(none)
  }
  def <- cons[cons$op == ":=", , drop = FALSE]
  defs <- .sem_defs(stats::setNames(def$rhs, def$lhs))
  ineq <- cons[cons$op %in% ops, , drop = FALSE]
  if (!nrow(ineq)) {
    return(none)
  }
  tree <- lapply(seq_len(nrow(ineq)), function(i) {
    .sem_expr_subst(.sem_expr_parse(paste0("(", ineq$lhs[i], ") - (", ineq$rhs[i], ")")), defs)
  })
  list(text = paste(ineq$lhs, ineq$op, ineq$rhs), op = ineq$op, tree = tree,
       linear = vapply(tree, .sem_tree_linear, TRUE))
}

# The literal terms of a linear tree, per label and for the constant: `terms` is a named list (label to the numbers
# whose sum is that label's coefficient) and `const` the numbers whose sum is the constant. Each term is one product of
# the literals on the path to it (`0.2 * b` gives `0.2`; `-(0.1 * a)` gives `-0.1`), so two writings that spell the same
# decimals give the same terms. NULL when the tree is not one of the forms `.sem_tree_linear()` proves.
.sem_anova_lin_terms <- function(e) {
  if (length(all.vars(e)) == 0L) {
    value <- tryCatch(.sem_expr_value(e, numeric()), error = function(err) NULL)
    return(if (is.null(value)) NULL else list(terms = list(), const = value))
  }
  if (is.symbol(e)) {
    return(list(terms = stats::setNames(list(1), as.character(e)), const = numeric()))
  }
  scale <- function(x, k) list(terms = lapply(x$terms, function(t) t * k), const = x$const * k)
  join <- function(x, y) {
    nm <- union(names(x$terms), names(y$terms))
    terms <- lapply(nm, function(n) c(x$terms[[n]], y$terms[[n]]))
    list(terms = stats::setNames(terms, nm), const = c(x$const, y$const))
  }
  args <- lapply(as.list(e)[-1L], .sem_anova_lin_terms)
  if (!length(args) || any(vapply(args, is.null, TRUE))) {
    return(NULL)
  }
  head <- as.character(e[[1L]])
  free <- function(i) length(all.vars(e[[i + 1L]])) == 0L
  if (head == "(" && length(args) == 1L) {
    return(args[[1L]])
  }
  if (head == "+" && length(args) == 2L) {
    return(join(args[[1L]], args[[2L]]))
  }
  if (head == "-" && length(args) == 1L) {
    return(scale(args[[1L]], -1))
  }
  if (head == "-" && length(args) == 2L) {
    return(join(args[[1L]], scale(args[[2L]], -1)))
  }
  if (head == "*" && length(args) == 2L && free(1L)) {
    return(scale(args[[2L]], args[[1L]]$const))
  }
  if (head == "*" && length(args) == 2L && free(2L)) {
    return(scale(args[[1L]], args[[2L]]$const))
  }
  if (head == "/" && length(args) == 2L && free(2L)) {
    return(scale(args[[1L]], 1 / args[[2L]]$const))
  }
  NULL
}

# The sum of literal terms in one canonical order (ascending), so that the same decimals added in another order, or
# collected under one label instead of two, give the same double.
.sem_anova_sum_terms <- function(x) if (length(x)) sum(sort(x)) else 0

# The coefficients of the linear inequality with this text, as `.sem_constraint_rows()` builds them before it divides
# by the row's length: `a` over the fit's parameters and the constant `b` (the row reads `a'theta + b` with the sign of
# `lhs - rhs`, negated for `>`). The unnormalized row is the one compared between two fits: the division by a length is
# not exact in floating point, a coefficient is. Each coefficient is the canonical sum (`.sem_anova_sum_terms()`) of the
# literal terms the tree spells for that parameter (kept as the attribute `terms` of `a` and `b` for the mapping into
# another fit's parameters, `.sem_anova_ineq_in_r()`): `0.1*a + 0.2*b` with `b` tied to `a` and `0.1*a + 0.2*a` give
# the same sum, not the roundings of two evaluation orders. NULL when the text is not a linear row of the fit.
.sem_anova_ineq_raw <- function(m, text) {
  tr <- .sem_anova_ineq_trees(m)
  i <- match(text, tr$text)
  if (is.na(i) || !tr$linear[i]) {
    return(NULL)
  }
  par <- m@internals$ram$par_names
  sign <- if (tr$op[i] == ">") -1 else 1
  lin <- .sem_anova_lin_terms(tr$tree[[i]])
  if (is.null(lin)) {
    # a linear tree the term reader does not know: the evaluated coefficients, one term each
    labels <- all.vars(tr$tree[[i]])
    zero <- stats::setNames(numeric(length(labels)), labels)
    b <- .sem_expr_value(tr$tree[[i]], zero, text)
    terms <- list()
    for (k in seq_along(labels)) {
      unit <- zero
      unit[[k]] <- 1
      terms[[labels[k]]] <- .sem_expr_value(tr$tree[[i]], unit, text) - b
    }
    lin <- list(terms = terms, const = b)
  }
  a_terms <- rep(list(numeric()), length(par))
  for (label in names(lin$terms)) {
    j <- match(label, par)
    if (!is.na(j)) {
      a_terms[[j]] <- c(a_terms[[j]], sign * lin$terms[[label]])
    }
  }
  b_terms <- sign * lin$const
  list(a = structure(vapply(a_terms, .sem_anova_sum_terms, 0), terms = a_terms),
       b = structure(.sem_anova_sum_terms(b_terms), terms = b_terms))
}

# A linear inequality row `a'theta + b` of the full fit (unnormalized, `.sem_anova_ineq_raw()`) written in the
# restricted fit's parameter space: each full parameter becomes the restricted parameter of its first row (a tie there
# collects the terms of both), or the fixed value of that row (each term times the value), or 0 when the restricted fit
# omits it. Returns `a` over the restricted parameters and the constant `b`, each the canonical sum of its terms
# (`.sem_anova_sum_terms()`; the `terms` attribute of `a` and `b`, or the one term `a[j]`, `b`), or NULL when the row
# cannot be read. No coefficient is zeroed for being small: a tiny coefficient is a coefficient, on both sides. Rows are
# compared in the restricted space because a label tie in the restricted fit adds keys to a parameter that the full fit
# does not have (`cp` tied to `a`), which changes no meaning (#746).
.sem_anova_ineq_in_r <- function(fr, rr, a, b, p_r) {
  a_terms <- attr(a, "terms")
  if (is.null(a_terms)) a_terms <- as.list(a)
  b_terms <- attr(b, "terms")
  if (is.null(b_terms)) b_terms <- b
  a_r <- rep(list(numeric()), p_r)
  b_r <- b_terms
  for (j in which(abs(a) > 0)) {
    key <- fr$key[match(j, fr$index)]
    if (is.na(key)) {
      return(NULL)
    }
    i <- match(key, rr$key)
    if (is.na(i)) {
      next
    }
    if (rr$free[i]) {
      if (is.na(rr$index[i])) {
        return(NULL)
      }
      a_r[[rr$index[i]]] <- c(a_r[[rr$index[i]]], a_terms[[j]])
    } else {
      b_r <- c(b_r, a_terms[[j]] * rr$est[i])
    }
  }
  list(a = vapply(a_r, .sem_anova_sum_terms, 0), b = .sem_anova_sum_terms(b_r))
}

# Does the linear row `(a_f, b_f)` of the full fit mean the row `(a_r, b_r)` of the restricted fit? Both are the
# unnormalized rows of `.sem_anova_ineq_raw()`. The full row is written on the restricted fit's rows, and the rows are
# the same inequality when every coefficient and the constant are equal, or equal after one exact positive power-of-two
# scale (halving or doubling a double changes no bit), and the same support is read by `.sem_anova_ineq_signature()`.
# No tolerance: the fitter evaluates `a'theta + b` in floating point, so `+ 1` and `+ 1.0000000000005` are two
# constraints, and so are `a + b + 1` and `3*a + 3*b + 3` (the products round). A row that is constant after the mapping
# is the same when both constants have one sign.
.sem_anova_ineq_row_same <- function(fr, rr, a_f, b_f, a_r, b_r) {
  mapped <- .sem_anova_ineq_in_r(fr, rr, a_f, b_f, length(a_r))
  if (is.null(mapped)) {
    return(FALSE)
  }
  if (all(mapped$a == 0)) {
    return(all(a_r == 0) && (mapped$b * b_r > 0 || (mapped$b == 0 && b_r == 0)))
  }
  if (all(a_r == 0)) {
    return(FALSE)
  }
  ref <- which.max(abs(a_r))
  k <- mapped$a[ref] / a_r[ref]
  if (!(is.finite(k) && k > 0 && abs(log2(k)) <= 50 && k == 2^round(log2(k)))) {
    return(FALSE)
  }
  identical(.sem_anova_ineq_signature(rr, mapped$a / k, mapped$b / k), .sem_anova_ineq_signature(rr, a_r, b_r)) &&
    all(mapped$a == k * a_r) && mapped$b == k * b_r
}

# Do two constraint functions `lhs - rhs` say the same inequality? `tree_f` is the full fit's (its labels are the full
# fit's parameters, `:=` definitions substituted), `tree_r` the restricted fit's. The full fit's labels are mapped to
# what the restricted fit makes of that parameter (the restricted parameter of its first row, the fixed value of that
# row, or 0 when the row is omitted); the restricted tree already speaks in its own parameters. The fitter evaluates a
# tree in floating point, so algebra is not the test: two trees are the same inequality only when they are the same
# tree after transformations that are exact in IEEE arithmetic (`.sem_anova_fold()`, `.sem_anova_strip_factor()`,
# `.sem_anova_exact_same()`):
#   a. constant subtrees are folded to the double the fitter computes (the same operations in the same order), after
#      the labels are mapped, so a label fixed at 4 turns `sqrt(a)` into 2; `x + 0`, `x - 0` and `x * 1` are `x`;
#   b. a positive constant factor of the whole function (`k * g`, `g * k`, `g / k`, `k` in [2^-50, 2^50]) is dropped on
#      both sides: the comparison is with 0 and the sign of `k * g` is the sign of `g` (a `k` outside the range could
#      underflow `k * g` to 0, the only edge, and is not dropped);
#   c. the two operands of one binary `+` or `*` may swap (a commutation is exact); nothing is flattened or
#      reassociated, because `(x * y) * z` and `x * (y * z)` round differently and can overflow differently.
# Anything else is not the same: a refusal, the safe side.
.sem_anova_tree_same <- function(tree_f, tree_r, par_f, fr, rr, par_r) {
  labels_f <- all.vars(tree_f)
  labels_r <- all.vars(tree_r)
  j <- match(labels_f, par_f)
  if (anyNA(match(labels_r, par_r)) || anyNA(j)) {
    return(FALSE)
  }
  key <- fr$key[match(j, fr$index)]
  if (anyNA(key)) {
    return(FALSE)
  }
  row <- match(key, rr$key)
  map <- list()
  for (m in seq_along(labels_f)) {
    r <- row[m]
    if (!is.na(r) && rr$free[r] && is.na(rr$index[r])) {
      return(FALSE)
    }
    map[[labels_f[m]]] <- if (is.na(r)) 0 else if (rr$free[r]) par_r[rr$index[r]] else rr$est[r]
  }
  mapped <- .sem_anova_map_tree(tree_f, map)
  .sem_anova_exact_same(.sem_anova_strip_factor(.sem_anova_fold(mapped)),
                        .sem_anova_strip_factor(.sem_anova_fold(tree_r)))
}

# `e` with each label replaced through `map` (a named list: a character is a parameter symbol, a number a constant),
# in one pass, so that two labels exchanging their names are exchanged once.
.sem_anova_map_tree <- function(e, map) {
  if (is.symbol(e)) {
    to <- map[[as.character(e)]]
    return(if (is.null(to)) e else if (is.character(to)) as.symbol(to) else to)
  }
  if (is.call(e)) {
    e[-1L] <- lapply(as.list(e)[-1L], .sem_anova_map_tree, map = map)
  }
  e
}

# Constant subtrees of `e` evaluated bottom-up by the fitter's own evaluator (so the same double), parentheses dropped,
# and the identities that are exact for a finite `x`: `x + 0`, `0 + x`, `x - 0` and `x * 1`, `1 * x` are `x`. A subtree
# that does not evaluate to one finite number stays as it is. `0 * x` is not folded: it is NaN where `x` is not finite.
.sem_anova_fold <- function(e) {
  if (!is.call(e)) {
    return(e)
  }
  args <- lapply(as.list(e)[-1L], .sem_anova_fold)
  if (identical(e[[1L]], quote(`(`))) {
    return(args[[1L]])
  }
  e <- as.call(c(e[[1L]], args))
  if (all(vapply(args, is.numeric, TRUE))) {
    value <- tryCatch(.sem_expr_value(e, numeric()), error = function(err) NULL)
    if (!is.null(value)) {
      return(value)
    }
  }
  is_value <- function(x, v) is.numeric(x) && length(x) == 1L && x == v
  head <- as.character(e[[1L]])
  if (length(args) == 2L) {
    if (head == "+" && is_value(args[[2L]], 0)) return(args[[1L]])
    if (head == "+" && is_value(args[[1L]], 0)) return(args[[2L]])
    if (head == "-" && is_value(args[[2L]], 0)) return(args[[1L]])
    if (head == "*" && is_value(args[[2L]], 1)) return(args[[1L]])
    if (head == "*" && is_value(args[[1L]], 1)) return(args[[2L]])
  }
  e
}

# The whole function with a positive constant factor dropped (`k * g`, `g * k`, `g / k`, repeatedly): the sign of
# `k * g` is the sign of `g` for `k > 0`, and the comparison is with 0. `k` is dropped only within [2^-50, 2^50], where
# `k * g` cannot underflow to 0 for an `g` of ordinary size. A zero on the left (`0 - k * g`) is looked through once.
.sem_anova_strip_factor <- function(e) {
  # `0 - g` (the row of `0 < g`, the constraint function with the zero on the left): the sign of `0 - k * g` is the sign
  # of `0 - g` for `k > 0`, so the factor goes from inside, as it goes from `g - 0`. Another constant does not.
  if (is.call(e) && length(e) == 3L && identical(e[[1L]], quote(`-`)) && is.numeric(e[[2L]]) && e[[2L]] == 0) {
    e[[3L]] <- .sem_anova_strip_factor(e[[3L]])
    return(e)
  }
  repeat {
    if (!(is.call(e) && length(e) == 3L && as.character(e[[1L]]) %in% c("*", "/"))) {
      return(e)
    }
    left_k <- is.numeric(e[[2L]]) && as.character(e[[1L]]) == "*"
    right_k <- is.numeric(e[[3L]])
    k <- if (right_k) e[[3L]] else if (left_k) e[[2L]] else return(e)
    if (!(k > 0 && k >= 2^-50 && k <= 2^50)) {
      return(e)
    }
    e <- if (right_k) e[[2L]] else e[[3L]]
  }
}

# Are two folded trees the same tree, allowing only the swap of the two operands of one binary `+` or `*` at any
# node? Constants are compared as doubles, bit for bit (`identical`), symbols by name.
.sem_anova_exact_same <- function(x, y) {
  if (is.numeric(x) || is.numeric(y)) {
    return(is.numeric(x) && is.numeric(y) && identical(as.numeric(x), as.numeric(y)))
  }
  if (is.symbol(x) || is.symbol(y)) {
    return(is.symbol(x) && is.symbol(y) && identical(x, y))
  }
  if (!is.call(x) || !is.call(y) || !identical(x[[1L]], y[[1L]]) || length(x) != length(y)) {
    return(FALSE)
  }
  ax <- as.list(x)[-1L]
  ay <- as.list(y)[-1L]
  head <- as.character(x[[1L]])
  straight <- all(vapply(seq_along(ax), function(i) .sem_anova_exact_same(ax[[i]], ay[[i]]), TRUE))
  straight || (head %in% c("+", "*") && length(ax) == 2L && .sem_anova_exact_same(ax[[1L]], ay[[2L]]) &&
                 .sem_anova_exact_same(ax[[2L]], ay[[1L]]))
}

# Does each inequality of `full` that `restricted` also writes (same text) mean the same in the restricted fit's
# parameter space? A named logical by text. A linear pair is compared as unnormalized rows
# (`.sem_anova_ineq_row_same()`); any other pair (a nonlinear one, or one that is linear in one fit only, as when a
# fixed factor turns a product linear) as constraint functions proved the same or refused (`.sem_anova_tree_same()`).
# Misaligned partable and table: nothing is the same (#746).
.sem_anova_ineq_meaning <- function(full, restricted) {
  out <- logical()
  tf <- .sem_anova_ineq_trees(full)
  tr <- .sem_anova_ineq_trees(restricted)
  if (!length(tf$text) || !length(tr$text)) {
    return(out)
  }
  fr <- .sem_anova_rows(full)
  rr <- .sem_anova_rows(restricted)
  par_f <- full@internals$ram$par_names
  par_r <- restricted@internals$ram$par_names
  for (i in seq_along(tf$text)) {
    k <- match(tf$text[i], tr$text)
    if (is.na(k)) {
      next
    }
    same <- fr$aligned[1L] && rr$aligned[1L]
    raw_f <- if (tf$linear[i]) .sem_anova_ineq_raw(full, tf$text[i])
    raw_r <- if (tr$linear[k]) .sem_anova_ineq_raw(restricted, tr$text[k])
    if (same && !is.null(raw_f) && !is.null(raw_r)) {
      # two linear rows: the unnormalized rows themselves, equal or one exact power-of-two scale apart
      same <- .sem_anova_ineq_row_same(fr, rr, raw_f$a, raw_f$b, raw_r$a, raw_r$b)
    } else if (same) {
      same <- .sem_anova_tree_same(tf$tree[[i]], tr$tree[[k]], par_f, fr, rr, par_r)
    }
    out[[tf$text[i]]] <- same
  }
  out
}

# The inequalities of `full` that `restricted` writes with the same text but another meaning (swapped labels, a
# changed definition, a linear row that became nonlinear). Returns their texts.
.sem_anova_ineq_moved <- function(full, restricted) {
  same <- .sem_anova_ineq_meaning(full, restricted)
  names(same)[!same]
}

# A parameter the restricted fit fixes (a fixed value, or an equality that pins it) at a value equal to a bound of the
# full fit, where the full fit frees it: the null lies on the boundary of the full fit's parameter space whether or
# not that bound is active there, so the statistic is a chi-bar-square mixture (Codex review of S2b). Returns the bound
# values, one entry per row and bound (named by the parameter, which a label may repeat), with the full fit's row key
# of each entry as attribute `key`. Works on single-level
# and level-aware (two-level) fits; a partable that does not line up with the table has unreadable bounds and gives
# none (`.sem_anova_bounds_kept()` and the two-level rows refuse such a pair first).
.sem_anova_fixed_at_bound <- function(full, restricted) {
  rows <- if (is.null(full@table$level)) .sem_anova_rows else .sem_twolevel_rows
  fr <- rows(full)
  rr <- rows(restricted)
  if (!fr$aligned[1L] || !rr$aligned[1L]) {
    return(numeric())
  }
  know <- .sem_twolevel_eq_rows(restricted)
  p_r <- length(restricted@internals$ram$par_names)
  value <- numeric()
  name <- character()
  keys <- character()
  for (i in which(fr$free)) {
    for (bound in unique(c(fr$lower[i], fr$upper[i]))) {
      if (!is.finite(bound)) next
      j <- match(fr$key[i], rr$key)
      a <- numeric(p_r)
      b <- 0
      if (!is.na(j)) {
        if (rr$free[j]) a[rr$index[j]] <- 1 else b <- rr$est[j]
      }
      if (.sem_twolevel_zero_implied(a, b - bound, know, tol = 0)) {
        # one entry per row and bound, never indexed by label: a label can tie several rows
        value <- c(value, bound)
        name <- c(name, full@internals$ram$par_names[fr$index[i]])
        keys <- c(keys, fr$key[i])
      }
    }
  }
  structure(stats::setNames(value, name), key = keys)
}

# The length of each row's gradient, computed without overflow (scaled by the largest absolute entry first, so a
# gradient of 1e200 has length 1e200, not Inf). A zero row has length 0; a row with a non-finite entry has `NaN`; a row
# whose length is beyond the double range has `Inf`. `jac` is a matrix of gradients, a row each.
.sem_nli_size <- function(jac) {
  top <- apply(abs(jac), 1L, max)
  scaled <- jac / top
  ifelse(top == 0, 0, top * sqrt(rowSums(scaled^2)))
}

# The rows with no usable gradient: a zero, non-finite or overflowing length (`.sem_nli_size()`). The distance to the
# boundary of such a row cannot be read, and no tested parameter can be shown to move it.
.sem_nli_flat <- function(jac) {
  size <- .sem_nli_size(jac)
  !is.finite(size) | size == 0
}

# Which nonlinear inequality rows (`c(theta) <= 0`) are active, by the distance to the boundary in parameter units, so
# that rescaling a constraint (`1e-11 * g` or `1e11 * g`) changes nothing: active when `-c <= tol * ||grad c||`, the
# first-order distance to `c = 0`. The linear rows are unit length and so already measure that distance; `tol = 1e-6`
# is their cutoff (`value > -1e-6`). A row with a zero or non-finite gradient is active when `c > -tol` (or `c` is not
# a number), the safe side; one whose length overflows the double range is active. `value` is the vector of row
# values, `jac` the matrix of their gradients, a row each.
.sem_nli_active <- function(value, jac, tol = 1e-6) {
  size <- .sem_nli_size(jac)
  flat <- is.na(size) | size == 0
  ifelse(flat, is.na(value) | value > -tol, -value <= tol * size)
}

# Restricted parameters a boundary can bind at the restricted fit although the null does not name them (#746): a
# bound or an inequality that only the restricted fit has, or that the full fit does not hold active. Level-free form
# of the two-level rule D-A (`.sem_anova_twolevel_nested()`), by key (`lhs op rhs`) and, for an inequality, by text
# and meaning (`.sem_anova_ineq_meaning()`).
#   - a bound on a free parameter counts unless the full fit frees the same row with the same bounds and the bound is
#     active at the full fit at the same end (lower or upper) as at the restricted fit;
#   - an inequality (linear or not) counts unless the full fit has the same text with the same meaning and holds it
#     active.
# The caller passes the result to `.sem_boundary_active()` at the restricted fit, which decides; a rewrite of the same
# constraint in other words is flagged when active (the safe side). Misaligned partable and table: every bound counts.
# The end of the interval a value sits at: "lower" or "upper", the nearer finite end (the only finite one when one end
# is open). The active-bound record holds either end under one name, so the comparison of two fits derives the end from
# theta and the bound values, and the record stays as `.sem_optim()` writes it.
.sem_anova_bound_side <- function(value, lower, upper) {
  lo <- if (is.finite(lower)) abs(value - lower) else Inf
  up <- if (is.finite(upper)) abs(upper - value) else Inf
  if (lo <= up) "lower" else "upper"
}

.sem_anova_restricted_only <- function(full, restricted) {
  fr <- .sem_anova_rows(full)
  rr <- .sem_anova_rows(restricted)
  par_r <- restricted@internals$ram$par_names
  par_f <- full@internals$ram$par_names
  active_f <- full@diagnostics$active_bounds
  nm <- character()
  lo <- function(x) ifelse(is.finite(x), x, -Inf)
  up <- function(x) ifelse(is.finite(x), x, Inf)
  if (!rr$aligned[1L] || !fr$aligned[1L]) {
    nm <- par_r
  } else {
    for (i in which(rr$free & (is.finite(rr$lower) | is.finite(rr$upper)))) {
      j <- match(rr$key[i], fr$key)
      same <- !is.na(j) && fr$free[j] && identical(unname(lo(fr$lower[j])), unname(lo(rr$lower[i]))) &&
        identical(unname(up(fr$upper[j])), unname(up(rr$upper[i]))) && par_f[fr$index[j]] %in% active_f &&
        identical(.sem_anova_bound_side(full@theta[fr$index[j]], fr$lower[j], fr$upper[j]),
                  .sem_anova_bound_side(restricted@theta[rr$index[i]], rr$lower[i], rr$upper[i]))
      if (!same) {
        nm <- c(nm, par_r[rr$index[i]])
      }
    }
  }
  rows_of <- function(m) {
    if (is.null(m@internals$constraints)) NULL else .sem_constraint_rows(m@internals$constraints, m@internals$ram)
  }
  rows_f <- rows_of(full)
  rows_r <- rows_of(restricted)
  ineq_f <- rows_f$ineq
  ineq_r <- rows_r$ineq
  meaning <- .sem_anova_ineq_meaning(full, restricted)
  same_text <- function(text) isTRUE(unname(meaning[text]))
  if (!is.null(ineq_r) && length(ineq_r$A)) {
    for (k in seq_along(ineq_r$text)) {
      i <- if (is.null(ineq_f) || !length(ineq_f$A)) NA_integer_ else match(ineq_r$text[k], ineq_f$text)
      kept_active <- !is.na(i) && same_text(ineq_r$text[k]) &&
        sum(ineq_f$A[i, ] * full@theta) + ineq_f$b[i] > -1e-6
      if (!kept_active) {
        nm <- c(nm, par_r[abs(ineq_r$A[k, ]) > 0])
      }
    }
  }
  nli_r <- rows_r$nli
  if (!is.null(nli_r)) {
    nli_f <- rows_f$nli
    jac <- nli_r$jac(restricted@theta, rep(1, length(restricted@theta)))
    active_full <- logical()
    if (!is.null(nli_f)) {
      active_full <- .sem_nli_active(nli_f$value(full@theta), nli_f$jac(full@theta, rep(1, length(full@theta))))
    }
    for (k in seq_along(nli_r$text)) {
      i <- if (is.null(nli_f)) NA_integer_ else match(nli_r$text[k], nli_f$text)
      kept_active <- !is.na(i) && same_text(nli_r$text[k]) && active_full[i]
      if (!kept_active) {
        nm <- c(nm, par_r[which(!is.finite(jac[k, ]) | abs(jac[k, ]) > 0)])
      }
    }
  }
  unique(nm)
}

# The fixed-at-bound entries that the active-bound report does not already cover. An entry is covered when the
# restricted fit holds the same row free, under a label in `reported` (an active bound that is tested), with a bound
# equal to the entry's value. Labels are not compared: a restricted fit may reuse a label on another row.
.sem_anova_drop_reported <- function(at_bound, restricted, reported) {
  if (!length(at_bound) || !length(reported)) {
    return(at_bound)
  }
  keys <- attr(at_bound, "key")
  rr <- if (is.null(restricted@table$level)) .sem_anova_rows(restricted) else .sem_twolevel_rows(restricted)
  par_r <- restricted@internals$ram$par_names
  covered <- vapply(seq_along(at_bound), function(i) {
    j <- if (is.null(keys)) NA_integer_ else match(keys[i], rr$key)
    !is.na(j) && isTRUE(rr$free[j]) && !is.na(rr$index[j]) && par_r[rr$index[j]] %in% reported &&
      any(c(rr$lower[j], rr$upper[j]) == at_bound[[i]], na.rm = TRUE)
  }, TRUE)
  structure(at_bound[!covered], key = keys[!covered])
}

# The null on the boundary of the parameter space: an active bound or inequality on a tested parameter at the
# restricted fit (where the null holds) makes the statistic a mixture of chi-squares. Warns as `mbco_sem()` does.
# Only the restricted fit matters: a bound that binds the less restricted fit leaves a null in the interior of
# the parameter space alone (`a < 0.2` with the null `a == 0`), and the statistic stays chi-square. The tested set
# also holds the bounds and inequalities that only the restricted fit has or that the full fit does not hold active
# (`.sem_anova_restricted_only()`, #746): the null then lies on a boundary the full fit does not share.
# Returns whether the chi-square p-value is valid (FALSE when the null is on the boundary), so `anova()` can record
# it in the `p_valid` attribute; the warning stays. The single-level path leaves the warning unclassed; the two-level
# path passes the class of its other boundary warning (`medfit_warning_twolevel_boundary`).
.sem_anova_warn_boundary <- function(restricted, tested, label, class = NULL, at_bound = attr(tested, "at_bound"),
                                     zero = character()) {
  state <- list(active_bounds = restricted@diagnostics$active_bounds, constraints = restricted@internals$constraints,
                ram = restricted@internals$ram, theta = restricted@theta)
  active <- .sem_boundary_active(state, tested, scale_free = TRUE)
  # a parameter the restricted fit fixes at a bound of the full fit puts the null on the boundary of the full fit's
  # parameter space whether or not the bound is active there (Codex T2 review); skip one whose row the restricted fit
  # already reports as an active bound at that value (by row and value, not by label, which a fit may reuse)
  at_bound <- .sem_anova_drop_reported(at_bound, restricted, intersect(restricted@diagnostics$active_bounds, tested))
  # one warning per pair that names every cause: a level-2 variance fixed at 0 (`zero`, two-level), the bounds and
  # inequalities active at the restricted fit, and the values fixed at a bound of the full fit
  clauses <- character()
  if (length(zero)) {
    clauses <- sprintf("'%s' fixes the level-2 variance of %s at 0", label[2L], paste(zero, collapse = ", "))
  }
  if (length(active)) {
    clauses <- c(clauses, sprintf("%s is active at '%s'", paste(active, collapse = " and "), label[2L]))
  }
  if (length(at_bound)) {
    clauses <- c(clauses, unique(sprintf("'%s' fixes %s at %s, a bound of '%s'", label[2L], names(at_bound),
                                         format(unname(at_bound)), label[1L])))
  }
  if (length(clauses)) {
    msg <- sprintf(paste0("%s%s: the null lies on the boundary of the parameter space, so the statistic is a mixture ",
                          "of chi-squares, not chi-square(df), and its p-value is not valid."),
                   if (length(zero)) "anova(): " else "", paste(clauses, collapse = " and "))
    if (is.null(class)) warning(msg, call. = FALSE) else rlang::warn(msg, class = class)
  }
  length(clauses) == 0L
}

# Model-test validity for a product term (0.10.0 plan U6, amendment section 2a). The global chi-square of a model
# with a product is invalid in two cases, both read off the completed parameter table:
#   (i)  a factor of a product is itself a regression target (`m` in `x:m`): the product is a function of `m`, but the
#        model treats it as exogenous and so implies Cov(e_m, x:m) = 0, which the data violate;
#   (ii) the variance/covariance block of the exogenous observed variables (every product column included) is
#        restricted: a variance or covariance is fixed, labeled, bounded, or missing (the pairing rule of
#        `.sem_complete()` leaves a covariance out when either variable has a `~~` statement). The normal-theory test
#        is then miscalibrated for the non-normal product. A row flagged `fixed_x` is not a restriction: it sits at
#        its sample moment, which is the unrestricted ML value.
# Returns NULL when the model has no product or neither case holds; otherwise a list with the product names and one
# phrase per case. The result is stored in `fit@internals$ram$modeltest`, so a later `anova()`, `mbco_sem()` or
# `glance()` reads the verdict made at fit time.
.sem_product_modeltest <- function(tab) {
  prods <- unique(tab$rhs[tab$op == "~" & grepl(":", tab$rhs, fixed = TRUE)])
  if (!length(prods)) {
    return(NULL)
  }
  r <- .sem_roles(tab)
  # an indicator of a latent variable is generated by it, so it is endogenous too
  endo <- c(r$ov_y, r$lv_y, r$ind)
  endogenous <- character()
  for (nm in prods) {
    hit <- intersect(strsplit(nm, ":", fixed = TRUE)[[1L]], endo)
    if (length(hit)) {
      endogenous <- c(endogenous, sprintf("the product '%s' has an endogenous factor ('%s')", nm, hit[1L]))
    }
  }
  restricted <- .sem_exo_block_restriction(tab, r$ov_x)
  if (!length(endogenous) && !length(restricted)) {
    return(NULL)
  }
  list(products = prods, endogenous = endogenous, restricted = restricted)
}

# The first restriction found in the (co)variance block of the exogenous observed variables, as a phrase, or
# character(0). Reads every unordered pair, the diagonal included.
.sem_exo_block_restriction <- function(tab, ov_x) {
  cov_rows <- tab[tab$op == "~~", , drop = FALSE]
  fx <- if ("fixed_x" %in% names(tab)) cov_rows$fixed_x %in% TRUE else rep(FALSE, nrow(cov_rows))
  for (i in seq_along(ov_x)) {
    for (j in i:length(ov_x)) {
      a <- ov_x[i]
      b <- ov_x[j]
      term <- sprintf("%s ~~ %s", a, b)
      k <- which((cov_rows$lhs == a & cov_rows$rhs == b) | (cov_rows$lhs == b & cov_rows$rhs == a))[1L]
      if (is.na(k)) {
        return(paste0("the exogenous (co)variance '", term, "' is missing (the pairing rule leaves a covariance out ",
                      "once either variable has a '~~' statement)"))
      }
      if (fx[k]) {
        next
      }
      why <- if (!is.na(cov_rows$fixed[k])) {
        "fixed"
      } else if (!is.na(cov_rows$label[k]) && nzchar(cov_rows$label[k])) {
        "labeled"
      } else if (is.finite(cov_rows$lower[k]) || is.finite(cov_rows$upper[k])) {
        "bounded"
      }
      if (!is.null(why)) {
        return(sprintf("the exogenous (co)variance '%s' is %s", term, why))
      }
    }
  }
  character()
}

# The reason a verdict of `.sem_product_modeltest()` makes the model test unavailable (one phrase per cause, joined),
# or NULL when it is available. The one place the string is built: the fit-time warning, `glance()`, `summary()` and
# the refusals all quote it.
.sem_modeltest_text <- function(mt) {
  if (is.null(mt) || !(length(mt$endogenous) || length(mt$restricted))) {
    return(NULL)
  }
  paste(c(mt$endogenous, mt$restricted), collapse = "; ")
}

.sem_modeltest_reason <- function(fit) {
  if (.sem_fiml_is(fit)) return(.sem_fiml_modeltest_note())
  .sem_modeltest_text(fit@internals$ram$modeltest)
}

# Chi-square (n times the minimized discrepancy) of a fit: the internal accessor that bypasses the model-test NA
# policy. `glance()` calls it once its own checks (sampling weights, invalid model test) have passed; the gates in
# tests/sim and the population tests call it directly to read the statistic that `glance()` reports as NA for a model
# with a product of an endogenous variable, to show that it is far from chi-square there. It is not exported and not
# for analysis: for such a fit the number is not a valid test statistic. NA for a fit with sampling weights.
.sem_chisq <- function(fit) {
  if (!is.null(fit@internals$weights)) {
    return(NA_real_)
  }
  chisq <- fit@n_obs * fit@f
  if (chisq < 0 && chisq > -1e-8) chisq <- 0 # a saturated fit's roundoff
  chisq
}
