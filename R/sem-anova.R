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

# Parameter-table inclusion. `restricted` must free no parameter that `full` leaves out; returns the tested
# parameters: those `full` frees and `restricted` does not, and those in the equality constraints `restricted`
# adds, named as in the parameter vectors.
.sem_anova_nested <- function(full, restricted, label) {
  full_tab <- .sem_anova_table(full)
  restricted_tab <- .sem_anova_table(restricted)
  row_key <- function(tab) paste(tab$lhs, tab$op, tab$rhs)
  key <- function(tab) row_key(tab)[tab$free]
  extra <- setdiff(key(restricted_tab), key(full_tab))
  if (length(extra)) {
    stop(sprintf(paste0("'%s' is not nested in '%s': it frees parameters the other model does not (%s). ",
                        "Fit the restricted model by constraining or fixing parameters of the larger one."),
                 label[2L], label[1L], paste(extra, collapse = ", ")), call. = FALSE)
  }
  # A missing RAM row is fixed at zero. An explicit nonzero fixed row on only one side changes the model.
  missing_fixed <- function(a, b) row_key(a)[which(!a$free & a$est != 0 & !row_key(a) %in% row_key(b))]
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
    paste(tab$lhs, tab$op, tab$rhs) %in% dropped & tab$free
  ]
  tested <- unique(c(dropped_labels, .sem_anova_added(full, restricted), .sem_anova_restricted_only(full, restricted)))
  structure(tested, at_bound = .sem_anova_fixed_at_bound(full, restricted))
}

# What `full` enforces that `restricted` does not keep: fixed values that differ, and constraints the restricted
# model does not imply. A linear equality `a'theta + b = 0` of `full` is implied when it is a combination of the
# restricted model's equalities and of its fixed values (restricted parameters pinned to a value, written in the
# parameter space of `full`); a nonlinear equality or an inequality must appear verbatim. Anything that cannot
# be established is reported, so no p-value rests on an unchecked nesting. Returns the texts not kept.
.sem_anova_kept <- function(full, restricted) {
  ptab <- function(m) {
    tab <- m@table
    name <- ifelse(nzchar(tab$label) & !is.na(tab$label), tab$label, paste0(tab$lhs, tab$op, tab$rhs))
    data.frame(key = paste(tab$lhs, tab$op, tab$rhs), name = name, free = tab$free, est = tab$est,
               stringsAsFactors = FALSE)
  }
  pf <- ptab(full)
  pr <- ptab(restricted)
  both <- merge(pf[!pf$free, c("key", "est")], pr[!pr$free, c("key", "est")], by = "key")
  moved <- both$key[abs(both$est.x - both$est.y) > 1e-8]
  out <- if (length(moved)) paste0("the fixed value of ", moved) else character()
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
  miss <- c(miss, .sem_anova_ineq_moved(full, restricted))
  out <- c(out, if (length(miss)) paste0("the constraint '", miss, "'"))
  if (!length(rows_f$eq$A)) {
    return(out)
  }
  pnames <- full@internals$ram$par_names
  # restricted knowledge in the parameter space of `full`: its linear equalities, and its fixed parameters
  know_a <- list()
  know_b <- numeric()
  rows_r <- if (is.null(cr)) NULL else .sem_constraint_rows(cr, restricted@internals$ram)
  unknown <- character()
  if (length(rows_r$eq$A)) {
    rn <- restricted@internals$ram$par_names
    for (i in seq_len(nrow(rows_r$eq$A))) {
      nz <- which(abs(rows_r$eq$A[i, ]) > 0)
      if (!all(rn[nz] %in% pnames)) {
        unknown <- c(unknown, rows_r$eq$text[i])
        next
      }
      v <- numeric(length(pnames))
      v[match(rn[nz], pnames)] <- rows_r$eq$A[i, nz]
      know_a[[length(know_a) + 1L]] <- v
      know_b <- c(know_b, rows_r$eq$b[i])
    }
  }
  rfree <- restricted@internals$ram$par_names
  for (p in setdiff(pnames, rfree)) {
    hit <- pr[pr$name == p & !pr$free, , drop = FALSE]
    if (nrow(hit)) {
      v <- numeric(length(pnames))
      v[match(p, pnames)] <- 1
      know_a[[length(know_a) + 1L]] <- v
      know_b <- c(know_b, -hit$est[1L])
    }
  }
  K <- if (length(know_a)) do.call(rbind, know_a) else matrix(0, 0L, length(pnames))
  for (i in seq_len(nrow(rows_f$eq$A))) {
    a <- rows_f$eq$A[i, ]
    ok <- FALSE
    if (nrow(K)) {
      lambda <- tryCatch(qr.solve(t(K), a), error = function(e) NULL)
      ok <- !is.null(lambda) && sqrt(sum((drop(t(K) %*% lambda) - a)^2)) < 1e-6 &&
        abs(sum(lambda * know_b) - rows_f$eq$b[i]) < 1e-6
    }
    if (!ok) {
      out <- c(out, paste0("the constraint '", rows_f$eq$text[i], "'"))
    }
  }
  out
}

# Equalities that repeated labels impose in `full` (`M ~ a*X`, `Y ~ a*M`: one parameter on two rows, which the
# parameter table collapses). The restricted model keeps a tie when its two rows are the same parameter, are
# fixed at equal values, or are equal by its own equality constraints (the row-space test used for constraints,
# in the restricted parameter space). A tied row the restricted model lacks cannot be established and is reported.
.sem_anova_ties_kept <- function(full, restricted) {
  describe <- function(m) {
    tab <- m@table
    name <- ifelse(nzchar(tab$label) & !is.na(tab$label), tab$label, paste0(tab$lhs, tab$op, tab$rhs))
    data.frame(key = paste(tab$lhs, tab$op, tab$rhs), name = name, label = ifelse(is.na(tab$label), "", tab$label),
               free = tab$free, est = tab$est, stringsAsFactors = FALSE)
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

# Is `value` inside `[lower, upper]`? A fixed value (or the 0 of an omitted path) is exact: it is inside to 1e-12 of the
# bound's size, so a bound of 5e-9 excludes 0. A free estimate may sit on its bound to the optimizer's 1e-8.
.sem_anova_inside <- function(value, lower, upper, fixed) {
  slack <- function(bound) if (fixed) 1e-12 * max(1, abs(bound)) else 1e-8
  (!is.finite(lower) || value >= lower - slack(lower)) && (!is.finite(upper) || value <= upper + slack(upper))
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
      # a path the restricted model omits is fixed at 0 (#746): the bound must hold there
      if (pf$free[i] && !.sem_anova_inside(0, lo(pf$lower[i]), up(pf$upper[i]), TRUE)) {
        out <- c(out, paste0("the bound on ", pf$key[i]))
      }
      next
    }
    inside <- .sem_anova_inside(pr$est[j], lo(pf$lower[i]), up(pf$upper[i]), !pr$free[j])
    tight <- !pr$free[j] || (lo(pr$lower[j]) >= lo(pf$lower[i]) && up(pr$upper[j]) <= up(pf$upper[i]))
    if (!inside || !tight) {
      out <- c(out, paste0("the bound on ", pf$key[i]))
    }
  }
  out
}

# Parameters in the equality constraints that `restricted` has and `full` does not.
.sem_anova_added <- function(full, restricted) {
  text <- function(m) {
    cons <- m@internals$constraints
    if (is.null(cons)) {
      return(character())
    }
    paste(cons$lhs, cons$op, cons$rhs)[cons$op == "=="]
  }
  added <- setdiff(text(restricted), text(full))
  if (!length(added)) {
    return(character())
  }
  cons <- restricted@internals$constraints
  # the `:=` rows stay: an added equality may be written on a defined parameter (`s := a + b` with `s == 0.5`)
  keep <- cons[cons$op == ":=" | (cons$op == "==" & paste(cons$lhs, cons$op, cons$rhs) %in% added), , drop = FALSE]
  rows <- .sem_constraint_rows(keep, restricted@internals$ram)
  idx <- which(colSums(abs(rows$eq$A)) > 0)
  restricted@internals$ram$par_names[idx]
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
    key = paste(tab$lhs, tab$op, tab$rhs), free = tab$free,
    index = if (aligned) ifelse(tab$free, m@internals$par_map, NA_integer_) else rep(NA_integer_, nrow(tab)),
    est = tab$est, lower = if (aligned) pt$lower else rep(NA_real_, nrow(tab)),
    upper = if (aligned) pt$upper else rep(NA_real_, nrow(tab)), aligned = aligned, stringsAsFactors = FALSE
  )
}

# The inequality rows of a fit as parsed trees: `text` (as the constraint rows write it), `tree` (`lhs - rhs` with the
# `:=` definitions substituted) and whether the tree is provably linear (the rule of `.sem_constraint_rows()`).
.sem_anova_ineq_trees <- function(m) {
  cons <- m@internals$constraints
  none <- list(text = character(), tree = list(), linear = logical())
  if (is.null(cons)) {
    return(none)
  }
  def <- cons[cons$op == ":=", , drop = FALSE]
  defs <- .sem_defs(stats::setNames(def$rhs, def$lhs))
  ineq <- cons[cons$op %in% c("<", ">"), , drop = FALSE]
  if (!nrow(ineq)) {
    return(none)
  }
  tree <- lapply(seq_len(nrow(ineq)), function(i) {
    .sem_expr_subst(.sem_expr_parse(paste0("(", ineq$lhs[i], ") - (", ineq$rhs[i], ")")), defs)
  })
  list(text = paste(ineq$lhs, ineq$op, ineq$rhs), tree = tree, linear = vapply(tree, .sem_tree_linear, TRUE))
}

# A linear inequality row `a'theta + b` of the full fit written in the restricted fit's parameter space: each full
# parameter becomes the restricted parameter of its first row (a tie there sums), or the fixed value of that row, or 0
# when the restricted fit omits it. Returns the row scaled to unit length with that length, `len` (0 when every
# coefficient vanished, `a` then 0 and `b` the constant as it is), or NULL when the row cannot be read. No coefficient
# is zeroed for being small: a tiny coefficient is a coefficient, on both sides (Codex, round 2). Rows are compared in
# the restricted space because a label tie in the restricted fit adds keys to a parameter that the full fit does not
# have (`cp` tied to `a`), which changes no meaning (#746).
.sem_anova_ineq_in_r <- function(fr, rr, a, b, p_r) {
  a_r <- numeric(p_r)
  b_r <- b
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
      a_r[rr$index[i]] <- a_r[rr$index[i]] + a[j]
    } else {
      b_r <- b_r + a[j] * rr$est[i]
    }
  }
  len <- sqrt(sum(a_r^2))
  if (len == 0) {
    return(list(a = a_r, b = b_r, len = 0))
  }
  list(a = a_r / len, b = b_r / len, len = len)
}

# Does the linear row `(a_f, b_f)` of the full fit mean the row `(a_r, b_r)` of the restricted fit? The full row is
# written on the restricted fit's rows, and both rows must then have the same support (which parameters, which signs,
# compared by `.sem_anova_ineq_signature()`) and every entry equal to 1e-12 of its own size, so `+ 10` and
# `+ 10.000000001` are two constraints and a coefficient of 5e-13 is a coefficient. Rows that are constant after the
# mapping are the same when both constants have one sign.
.sem_anova_ineq_row_same <- function(fr, rr, a_f, b_f, a_r, b_r) {
  mapped <- .sem_anova_ineq_in_r(fr, rr, a_f, b_f, length(a_r))
  if (is.null(mapped)) {
    return(FALSE)
  }
  if (mapped$len == 0) {
    return(all(a_r == 0) && (mapped$b * b_r > 0 || (mapped$b == 0 && b_r == 0)))
  }
  want <- c(a_r, b_r)
  have <- c(mapped$a, mapped$b)
  identical(.sem_anova_ineq_signature(rr, mapped$a, mapped$b), .sem_anova_ineq_signature(rr, a_r, b_r)) &&
    identical(have == 0, want == 0) && all(abs(have - want) <= 1e-12 * abs(want))
}

# Do two constraint functions `lhs - rhs` say the same inequality? `tree_f` is the full fit's (its labels are the full
# fit's parameters, `:=` definitions substituted), `tree_r` the restricted fit's. The full fit's labels are mapped to
# what the restricted fit makes of that parameter (the restricted parameter of its first row, the fixed value of that
# row, or 0 when the row is omitted); the restricted tree already speaks in its own parameters. Equivalence is proved
# or refused, never probed (two functions can agree at every point tried and differ elsewhere: `min(1, 10 - a)` and
# `min(1, 11 - a)`, or `log(a*a)` and `2*log(a)` on another domain):
#   a. both are polynomials (`+`, `-`, `*`, `^` with a nonnegative integer power, `/` by a constant, constants,
#      parameters): each is expanded to its monomials and they are the same inequality when the monomials match and
#      one constant `k > 0` takes every coefficient of the restricted function to the full one, to 1e-12 of that
#      coefficient (two functions that are identically zero are the same);
#   b. otherwise their canonical forms, operands of `+`, `*`, `min` and `max` sorted and constant subtrees folded, are
#      identical.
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
  poly_f <- .sem_poly(mapped)
  poly_r <- .sem_poly(tree_r)
  if (!is.null(poly_f) && !is.null(poly_r)) {
    return(.sem_poly_same(poly_f, poly_r))
  }
  identical(.sem_canon(mapped), .sem_canon(tree_r))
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

# A polynomial as a list by monomial key: `coef` and the exponents `ex` (a named integer vector). The constant has the
# key "1". NULL stands for "not a polynomial within the size limit".
.sem_poly_term <- function(coef, ex = integer()) {
  ex <- ex[ex != 0L]
  if (length(ex)) ex <- ex[order(names(ex), method = "radix")]
  key <- if (length(ex)) paste0(names(ex), "^", ex, collapse = "*") else "1"
  stats::setNames(list(list(coef = coef, ex = ex)), key)
}

.sem_poly_add <- function(p, q, sign = 1) {
  for (k in names(q)) {
    p[[k]] <- if (is.null(p[[k]])) {
      list(coef = sign * q[[k]]$coef, ex = q[[k]]$ex)
    } else {
      list(coef = p[[k]]$coef + sign * q[[k]]$coef, ex = p[[k]]$ex)
    }
  }
  p[vapply(p, function(t) t$coef != 0, TRUE)]
}

.sem_poly_mul <- function(p, q) {
  if (length(p) * length(q) > 2000L) {
    return(NULL)
  }
  out <- list()
  for (a in p) {
    for (b in q) {
      ex <- c(a$ex, b$ex)
      nm <- unique(names(ex))
      ex <- if (length(nm)) vapply(nm, function(n) sum(ex[names(ex) == n]), 0L) else integer()
      out <- .sem_poly_add(out, .sem_poly_term(a$coef * b$coef, ex))
    }
  }
  out
}

.sem_poly <- function(e) {
  if (is.numeric(e) && length(e) == 1L) {
    return(if (is.finite(e) && e != 0) .sem_poly_term(e) else if (is.finite(e)) list() else NULL)
  }
  if (is.symbol(e)) {
    return(.sem_poly_term(1, stats::setNames(1L, as.character(e))))
  }
  if (!is.call(e) || !is.symbol(e[[1L]])) {
    return(NULL)
  }
  head <- as.character(e[[1L]])
  args <- lapply(as.list(e)[-1L], .sem_poly)
  if (!head %in% c("(", "+", "-", "*", "/", "^") || any(vapply(args, is.null, TRUE))) {
    return(NULL)
  }
  const <- function(p) all(names(p) == "1")
  switch(head,
    `(` = args[[1L]],
    `+` = if (length(args) == 2L) .sem_poly_add(args[[1L]], args[[2L]]) else args[[1L]],
    `-` = if (length(args) == 2L) .sem_poly_add(args[[1L]], args[[2L]], -1) else .sem_poly_add(list(), args[[1L]], -1),
    `*` = .sem_poly_mul(args[[1L]], args[[2L]]),
    `/` = if (const(args[[2L]]) && length(args[[2L]])) {
      .sem_poly_mul(args[[1L]], .sem_poly_term(1 / args[[2L]][[1L]]$coef))
    },
    `^` = {
      power <- if (const(args[[2L]])) if (length(args[[2L]])) args[[2L]][[1L]]$coef else 0
      if (!is.null(power) && power == round(power) && power >= 0 && power <= 8) {
        out <- .sem_poly_term(1)
        for (k in seq_len(power)) {
          out <- .sem_poly_mul(out, args[[1L]])
          if (is.null(out)) break
        }
        out
      }
    }
  )
}

# Same inequality: one `k > 0` takes every coefficient of `q` to `p`, to 1e-12 of that coefficient, on the same
# monomials. Two zero polynomials are the same.
.sem_poly_same <- function(p, q) {
  if (!length(p) || !length(q)) {
    return(!length(p) && !length(q))
  }
  if (!setequal(names(p), names(q))) {
    return(FALSE)
  }
  cf <- vapply(p, function(t) t$coef, 0)
  cr <- vapply(q, function(t) t$coef, 0)[names(cf)]
  ref <- which.max(abs(cr))
  k <- cf[[ref]] / cr[[ref]]
  is.finite(k) && k > 0 && all(abs(cf - k * cr) <= 1e-12 * abs(cf))
}

# The canonical form of a tree, as text, for the expressions that are not polynomials: parentheses dropped, nested
# `+` and `*` flattened with their operands (and those of `min` and `max`) sorted, numeric operands of `+` and `*`
# combined, and constant subtrees evaluated. Two trees with the same text are the same function on the same domain.
.sem_canon <- function(e) {
  num <- function(x) sprintf("%.17g", x)
  if (is.numeric(e)) {
    return(num(e))
  }
  if (is.symbol(e)) {
    return(as.character(e))
  }
  head <- as.character(e[[1L]])
  args <- as.list(e)[-1L]
  if (head == "(") {
    return(.sem_canon(args[[1L]]))
  }
  if (!length(all.vars(e))) {
    value <- tryCatch(.sem_expr_value(e, numeric()), error = function(err) NULL)
    if (!is.null(value)) {
      return(num(value))
    }
  }
  flat <- function(x) {
    while (is.call(x) && identical(x[[1L]], quote(`(`))) x <- x[[2L]]
    if (is.call(x) && identical(as.character(x[[1L]]), head) && length(x) == 3L) {
      return(c(flat(x[[2L]]), flat(x[[3L]])))
    }
    list(x)
  }
  if (head %in% c("+", "*") && length(args) == 2L) {
    operands <- c(flat(args[[1L]]), flat(args[[2L]]))
    is_num <- vapply(operands, function(x) is.numeric(x) || !length(all.vars(x)), TRUE)
    texts <- vapply(operands[!is_num], .sem_canon, "")
    consts <- suppressWarnings(as.numeric(vapply(operands[is_num], .sem_canon, "")))
    if (length(consts) && !anyNA(consts)) {
      folded <- if (head == "+") sum(consts) else prod(consts)
      if (!identical(folded, if (head == "+") 0 else 1) || !length(texts)) texts <- c(texts, num(folded))
    } else {
      texts <- c(texts, vapply(operands[is_num], .sem_canon, ""))
    }
    texts <- sort(texts, method = "radix")
    return(if (length(texts) == 1L) texts else paste0(head, "(", paste(texts, collapse = ","), ")"))
  }
  texts <- vapply(args, .sem_canon, "")
  if (head %in% c("min", "max")) {
    texts <- sort(texts, method = "radix")
  }
  paste0(head, "(", paste(texts, collapse = ","), ")")
}

# Does each inequality of `full` that `restricted` also writes (same text) mean the same in the restricted fit's
# parameter space? A named logical by text. A linear pair is compared as rows (`.sem_anova_ineq_row_same()`); any
# other pair (a nonlinear one, or one that is linear in one fit only, as when a fixed factor turns a product linear) as
# constraint functions proved the same or refused (`.sem_anova_tree_same()`). Misaligned partable and table: nothing
# is the same (#746).
.sem_anova_ineq_meaning <- function(full, restricted) {
  out <- logical()
  tf <- .sem_anova_ineq_trees(full)
  tr <- .sem_anova_ineq_trees(restricted)
  if (!length(tf$text) || !length(tr$text)) {
    return(out)
  }
  fr <- .sem_anova_rows(full)
  rr <- .sem_anova_rows(restricted)
  rows_of <- function(m) .sem_constraint_rows(m@internals$constraints, m@internals$ram)
  rows_f <- rows_of(full)
  rows_r <- rows_of(restricted)
  par_f <- full@internals$ram$par_names
  par_r <- restricted@internals$ram$par_names
  for (i in seq_along(tf$text)) {
    k <- match(tf$text[i], tr$text)
    if (is.na(k)) {
      next
    }
    same <- fr$aligned[1L] && rr$aligned[1L]
    a <- match(tf$text[i], rows_f$ineq$text)
    b <- match(tr$text[k], rows_r$ineq$text)
    if (same && tf$linear[i] && tr$linear[k] && !is.na(a) && !is.na(b)) {
      # two linear rows: the rows themselves, with their coefficients compared to 1e-12
      same <- .sem_anova_ineq_row_same(fr, rr, rows_f$ineq$A[a, ], rows_f$ineq$b[a], rows_r$ineq$A[b, ],
                                       rows_r$ineq$b[b])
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
      if (.sem_twolevel_zero_implied(a, b - bound, know, tol = 1e-12 * max(1, abs(bound)))) {
        # one entry per row and bound, never indexed by label: a label can tie several rows
        value <- c(value, bound)
        name <- c(name, full@internals$ram$par_names[fr$index[i]])
        keys <- c(keys, fr$key[i])
      }
    }
  }
  structure(stats::setNames(value, name), key = keys)
}

# Restricted parameters a boundary can bind at the restricted fit although the null does not name them (#746): a
# bound or an inequality that only the restricted fit has, or that the full fit does not hold active. Level-free form
# of the two-level rule D-A (`.sem_anova_twolevel_nested()`), by key (`lhs op rhs`) and, for an inequality, by text
# and meaning (`.sem_anova_ineq_meaning()`).
#   - a bound on a free parameter counts unless the full fit frees the same row with the same bounds and the bound is
#     active at the full fit;
#   - an inequality (linear or not) counts unless the full fit has the same text with the same meaning and holds it
#     active.
# The caller passes the result to `.sem_boundary_active()` at the restricted fit, which decides; a rewrite of the same
# constraint in other words is flagged when active (the safe side). Misaligned partable and table: every bound counts.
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
        identical(unname(up(fr$upper[j])), unname(up(rr$upper[i]))) && par_f[fr$index[j]] %in% active_f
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
    for (k in seq_along(nli_r$text)) {
      i <- if (is.null(nli_f)) NA_integer_ else match(nli_r$text[k], nli_f$text)
      kept_active <- !is.na(i) && same_text(nli_r$text[k]) && nli_f$value(full@theta)[i] > -1e-6
      if (!kept_active) {
        nm <- c(nm, par_r[abs(jac[k, ]) > 1e-10])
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
      any(abs(c(rr$lower[j], rr$upper[j]) - at_bound[[i]]) <= 1e-12 * max(1, abs(at_bound[[i]])), na.rm = TRUE)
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
  active <- .sem_boundary_active(state, tested)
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
