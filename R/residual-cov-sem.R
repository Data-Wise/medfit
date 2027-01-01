# What a fitted SEM (lavaan or the sem engine) says about the residual covariances of parallel mediators: read from the
# model, never changed or refitted.
#
# Spec: planning/specs/SPEC-parallel-residual-covariance-2026-12-30.md, rules R2 and R11. Both programs give the same
# table, one row per parameter, unstandardized: lhs, op, rhs, est, free (index of the free parameter or 0), user,
# level, `held`, TRUE where the model holds the parameter at one value, `solved`, TRUE where only a solver says at
# which (a nonlinear constraint); every other held `est` is exact (R/extract-sem.R), and `fit` is the number of the fit.
# No standard error is used: constraints, bounds and inequalities make it 0, or not 0, for unrelated reasons.


# The equation residual of a mediator is its own disturbance plus those of its latent causes: what is left of it after
# every predictor that is observed or measured, whether the path is direct or goes through a latent cause. So a pair has
# one of these statuses: "zero" or "fixed" (the model holds the covariance at 0 or at a number) or "estimated".
#
# The status follows from the rows that the covariance is a sum of products of. One of them not held: "estimated", also
# where free parameters cancel or are tied so that their sum is constant. All of them held: the value at the estimates
# says "zero" or "fixed". So the units of the data never decide.
#
# lavaan can leave a linear constraint or equal bounds unmet. Status and covariance are then still those of the model as
# written, but a correlation would mix its number with the variances of the fit: it is NA, and `reason` says why.
#' @return One row per pair of `mediators`, in `combn()` order: `m1`, `m2`, `stated` (a written row), `status`,
#'   `covariance` and `correlation` of the equation residuals at the estimates, `reason`, `latent` (do latent variables
#'   add to the covariance?) and `slack`, how far a solver may have stopped from a `fixed` number (0 unless a nonlinear
#'   constraint holds it).
#' @noRd
.sem_residual_pairs <- function(table, mediators, treatment, outcome, level = 1L) {
  tab <- table[table$level == level & table$op %in% c("~", "=~", "~~") & nzchar(table$rhs), ]
  causes <- .sem_latent_causes(tab, mediators, treatment, outcome)
  inside <- c(mediators, causes)
  # only the rows among the mediators and their causes: disturbances, and paths from a cause (a loading is one)
  loading <- tab$op == "=~"
  tab[loading, c("lhs", "rhs")] <- tab[loading, c("rhs", "lhs")]
  tab <- tab[tab$lhs %in% inside & tab$rhs %in% inside & (tab$op == "~~" | tab$rhs %in% causes), ]
  path <- tab$op != "~~"
  between <- !path & tab$lhs != tab$rhs & tab$lhs %in% mediators & tab$rhs %in% mediators
  present <- !(tab$held & tab$est == 0)

  # what the causes give: without the rows between mediators, which are added below. Sums of positive terms cannot
  # cancel: of 1 for each row that is there, they say which rows count; of absolute values, how large the rounding is
  value <- ifelse(between, 0, tab$est)
  cov <- .sem_residual_sums(tab, value, inside, solve = TRUE)$cov
  size <- .sem_residual_sums(tab, abs(value), inside)$cov
  fit <- .sem_residual_sums(tab, ifelse(between, 0, tab$fit), inside, solve = TRUE)$cov
  there <- .sem_residual_sums(tab, as.numeric(present & !between), inside)

  at <- utils::combn(mediators, 2L, simplify = FALSE)
  do.call(rbind, lapply(at, function(pair) {
    a <- pair[1L]
    b <- pair[2L]
    own <- between & tab$lhs %in% pair & tab$rhs %in% pair
    row <- sum(tab$est[own])
    variance <- diag(cov)[pair]
    sds <- sqrt(abs(prod(variance)))
    l <- tab$lhs
    r <- tab$rhs
    g <- there$paths
    latent <- present & !between &
      ifelse(path, g[a, l] * there$cov[r, b] + g[b, l] * there$cov[r, a], g[a, l] * g[b, r] + g[a, r] * g[b, l]) > 0

    # how far a solver may have stopped: 0 for numbers that the model states, which are exact
    allowance <- function(rows) if (any(rows & tab$solved)) 1e-5 * sds else 0
    read <- function(rows, value, size) {
      if (!any(rows)) return("zero")
      if (any(rows & !tab$held) || is.na(value)) return("estimated")
      if (abs(value) <= max(allowance(rows), 1e-12 * size)) "zero" else "fixed"
    }
    rows <- latent | (own & present)
    status <- read(rows, cov[a, b] + row, size[a, b] + abs(row))
    covariance <- if (status == "zero") 0 else cov[a, b] + row
    positive <- isTRUE(all(variance > 1e-12 * diag(size)[pair]))
    # does the fit have another covariance or variance than the model states, by more than a solver's distance? A
    # variance held at 0 ends at any small number, and then there is no correlation to withhold
    found <- diag(fit)[pair]
    gap <- abs(c(fit[a, b] + sum(tab$fit[own]) - (cov[a, b] + row), if (positive) found - variance else c(0, 0)))
    unmet <- any(gap > pmax(1e-3 * c(sqrt(abs(prod(found))), abs(found)),
                            1e-12 * c(size[a, b] + abs(row), diag(size)[pair])), na.rm = TRUE)
    adds <- read(latent, cov[a, b], size[a, b]) != "zero"
    reason <- c(if (adds) "latent variables add to this covariance",
                if (unmet) "the fit does not meet a constraint on this covariance or its variances")
    data.frame(
      m1 = a, m2 = b, stated = any(own & tab$user != 0L), status = status, covariance = covariance,
      correlation = if (positive && !unmet) covariance / sds else NA_real_,
      reason = if (length(reason)) paste(reason, collapse = "; ") else NA_character_,
      latent = adds,
      slack = allowance(rows)
    )
  }))
}


# G, the sums over the paths from each variable of `inside` to each other one, and the covariance G S G' at `value`.
# `tab` holds only rows among `inside`, so a covariate or the treatment never enters. `solve`: with loops to the end
# (NA when I - A cannot be inverted); otherwise over the paths up to the number of variables, which is enough for sums
# of positive terms.
.sem_residual_sums <- function(tab, value, inside, solve = FALSE) {
  unit <- diag(length(inside))
  a <- s <- matrix(0, length(inside), length(inside), dimnames = list(inside, inside))
  for (i in seq_len(nrow(tab))) {
    l <- tab$lhs[i]
    r <- tab$rhs[i]
    if (tab$op[i] == "~~") s[l, r] <- s[r, l] <- value[i] else a[l, r] <- a[l, r] + value[i]
  }
  g <- if (solve) {
    tryCatch(base::solve(unit - a, tol = 0), error = function(e) NA * unit)
  } else {
    Reduce(function(g, i) unit + g %*% a, inside, unit)
  }
  dimnames(g) <- dimnames(a)
  list(paths = g, cov = g %*% s %*% t(g))
}


# The latent variables that are not covariates. A latent variable is measured elsewhere, and then a covariate like an
# observed one, when it has two real indicators other than itself, the mediators and the outcome (loading not written
# as 0; a latent indicator counts when it is measured), or one whose own variance the model holds at a number (lavaan
# fixes it at 0 for a single indicator). With one indicator of free variance the covariance of the mediators is what
# measures it. A loading that a nonlinear constraint holds does not count, at any number: a solver leaves a 0 at
# rounding size, which cannot be told from a small number. The treatment and latent mediators are never causes.
.sem_latent_causes <- function(tab, mediators, treatment, outcome) {
  latents <- unique(tab$lhs[tab$op == "=~"])
  load <- tab[tab$op == "=~" & !(tab$solved | (tab$held & tab$est == 0)), ]
  known <- tab$lhs[tab$op == "~~" & tab$lhs == tab$rhs & tab$held]
  measured <- function(u, seen = character()) {
    outside <- setdiff(load$rhs[load$lhs == u], c(mediators, outcome, u, seen))
    real <- outside[vapply(outside, function(y) !y %in% latents || measured(y, c(seen, u)), logical(1))]
    length(real) >= 2L || (length(real) == 1L && real %in% known)
  }
  setdiff(latents[!vapply(latents, measured, logical(1))], c(mediators, treatment))
}


# The predictors of each mediator: its `~` predictors and the latent variables that load it, with the predictors of a
# cause in its place, and without a path or loading held at 0
.sem_mediator_predictors <- function(tab, mediators, causes) {
  tab <- tab[!(tab$held & tab$est == 0), ]
  of <- function(v, seen = character()) {
    x <- c(tab$rhs[tab$op == "~" & tab$lhs == v], tab$lhs[tab$op == "=~" & tab$rhs == v])
    through <- setdiff(intersect(x, causes), seen)
    unique(c(setdiff(x, causes), unlist(lapply(through, of, seen = c(seen, through)))))
  }
  lapply(stats::setNames(nm = mediators), of)
}


# The correlation of the residuals of the mediators in the data: complete-data sample moments with the fitted paths. NA
# for a latent predictor or mediator, without moments, or when a residual variance is only rounding.
.sem_sample_correlation <- function(moments, tab, mediators) {
  latents <- unique(tab$lhs[tab$op == "=~"])
  predictors <- .sem_mediator_predictors(tab, mediators, causes = character())
  paths <- tab[tab$op == "~", ]
  residual <- function(m) {
    x <- predictors[[m]]
    if (is.null(moments) || any(c(m, x) %in% latents) || !all(c(m, x) %in% rownames(moments))) return(NULL)
    weight <- stats::setNames(numeric(nrow(moments)), rownames(moments))
    weight[x] <- -paths$est[match(paste(m, x), paste(paths$lhs, paths$rhs))]
    weight[m] <- 1
    weight
  }
  vapply(utils::combn(length(mediators), 2L, simplify = FALSE), function(k) {
    one <- residual(mediators[k[1L]])
    two <- residual(mediators[k[2L]])
    if (is.null(one) || is.null(two)) return(NA_real_)
    v <- crossprod(cbind(one, two), unclass(moments) %*% cbind(one, two))
    if (any(diag(v) <= 1e-10 * diag(moments)[mediators[k]])) return(NA_real_)
    v[1L, 2L] / sqrt(v[1L, 1L] * v[2L, 2L])
  }, numeric(1))
}


# The `residual_cov` property of a parallel extract of a fitted SEM. `acc` is an accessor list (R/extract-sem.R);
# `statement` is from `.parse_residual_cov()`. Stops when a stated pair disagrees with the model. `standardized` only
# adds the sentence on units to that error: the covariance stays in model units.
.sem_residual_record <- function(acc, mediators, treatment, outcome, statement, standardized = FALSE,
                                 fiml = FALSE) {
  tab <- acc$pair_table()
  pairs <- .sem_residual_pairs(tab, mediators, treatment, outcome)
  engine <- acc$engine()
  .sem_check_statement(statement, pairs, engine, standardized, fiml)

  causes <- .sem_latent_causes(tab, mediators, treatment, outcome)
  predictors <- .sem_mediator_predictors(tab, mediators, causes)
  list(
    fitted = "joint", engine = engine, se_label = acc$se_label(),
    same_design = length(unique(lapply(predictors, sort))) == 1L,
    pairs = data.frame(
      m1 = pairs$m1, m2 = pairs$m2, stated = pairs$stated | statement$stated, status = pairs$status,
      covariance = pairs$covariance, correlation = pairs$correlation,
      sample_correlation = .sem_sample_correlation(acc$moments(), tab, mediators), reason = pairs$reason
    )
  )
}


# `residual_cov` on a fitted SEM checks the pairs it names against the model (spec R11): estimated, zero or a number in
# model units (also for standardized estimates). The statement is about the covariance of the record, so a written row
# does not hold when latent variables add to it. A number that only a solver found (a nonlinear constraint) is compared
# and shown within its slack.
# Every disagreement is reported, and a model line is offered only where writing it would make the statement hold: not
# where latent variables add to the covariance, and not for a number in a FIML fit, which can only estimate the pair or
# fix it at 0.
.sem_check_statement <- function(statement, pairs, engine, standardized = FALSE, fiml = FALSE) {
  same <- function(x, y, slack) abs(x - y) <= max(1e-6 * max(abs(x), abs(y)), slack)
  stated <- which(statement$stated)
  bad <- stated[vapply(stated, function(i) {
    want <- statement$status[i]
    want != pairs$status[i] || (want == "fixed" && !same(statement$value[i], pairs$covariance[i], pairs$slack[i]))
  }, logical(1))]
  if (!length(bad)) return(invisible(NULL))

  # the number shown is one that the check accepts: 5 digits within the slack, else 7
  short <- signif(pairs$covariance, 5L)
  shown <- ifelse(abs(short - pairs$covariance) <= pairs$slack, short, signif(pairs$covariance, 7L))
  model <- data.frame(m1 = pairs$m1, m2 = pairs$m2, status = pairs$status, value = shown)[stated, ]
  said <- vapply(bad, function(i) {
    paste0(
      "states ", .format_residual_cov(statement[i, ]), ", but in the ", .sem_model_name(engine),
      " model the covariance of ", pairs$m1[i], " and ", pairs$m2[i], " is ",
      switch(pairs$status[i], estimated = "estimated", zero = "fixed at 0",
             fixed = paste("fixed at", .format_number(shown[i]))),
      if (!is.na(pairs$reason[i])) paste0(" (", pairs$reason[i], ")")
    )
  }, "")

  latent <- pairs$latent[bad]
  number <- fiml & statement$status[bad] == "fixed"
  lines <- .format_residual_cov(statement[bad[!latent & !number], ], "sem")
  value <- .format_residual_cov(model)
  if (length(value) > 1L) value <- paste0("list(", paste(value, collapse = ", "), ")")
  way <- c(
    if (length(lines)) {
      paste0("write ", paste(lines, collapse = " and "), " in the model, in place of any line, constraint or `:=` ",
             "definition that uses ", if (length(lines) == 1L) "this covariance" else "these covariances")
    },
    if (any(latent)) {
      paste("a line on a pair sets only the rest of its covariance, beside what latent variables add (count that part",
            "when you write the line, or change them in the model)")
    },
    if (any(number)) {
      of <- pairs[bad[number], c("m1", "m2")]
      forms <- lapply(c("estimated", "zero"), function(status) {
        paste(.format_residual_cov(data.frame(of, status = status, value = NA_real_), "sem"), collapse = " and ")
      })
      paste("a FIML fit takes only", forms[[1L]], "or", forms[[2L]], "in the model")
    },
    paste0(if (length(lines) && !any(latent | number)) "or " else "you can ", "state what the model has: ",
           "residual_cov = ", value)
  )
  units <- standardized && any(c(statement$status[stated], model$status) == "fixed")
  .abort_residual_cov(
    "`residual_cov` ", paste(said, collapse = "; "), ". medfit does not change or refit a model: ",
    paste(way, collapse = if (any(latent | number)) "; " else ", "), ".",
    if (units) " Numbers are in model units, not standardized."
  )
}


.sem_model_name <- function(engine) if (engine == "lavaan") "lavaan" else "fit_sem()"


# The pairs of mediators whose residual covariance the model text of a two-level fit leaves at 0, level by level
.sem_twolevel_unstated <- function(table, mediators, treatment, outcome) {
  if (length(mediators) < 2L) return(NULL)
  do.call(rbind, lapply(1:2, function(level) {
    pairs <- .sem_residual_pairs(table, mediators, treatment, outcome, level)
    pairs <- pairs[!pairs$stated & pairs$status == "zero", c("m1", "m2")]
    if (nrow(pairs)) data.frame(pairs, level = level, sample_correlation = NA_real_)
  }))
}


# Once per extraction: the pairs that the model text leaves at 0 (spec R2). `pairs` holds m1, m2, sample_correlation
# and, for a two-level fit, level (1 within, 2 between).
.signal_unstated_zero <- function(pairs, engine) {
  if (!NROW(pairs)) return(invisible(NULL))
  one <- nrow(pairs) == 1L
  twolevel <- !is.null(pairs$level)
  levels <- if (twolevel) c("within", "between")[pairs$level]
  names <- paste(pairs$m1, "~~", pairs$m2)
  what <- if (twolevel) {
    paste(names, "at the", levels, "level", collapse = ", ")
  } else if (one) {
    names
  } else {
    sprintf("the residual covariances of %d pairs of mediators", nrow(pairs))
  }
  fixed <- if (one) "so their residual covariance is fixed at 0" else "so they are fixed at 0"
  top <- which.max(abs(pairs$sample_correlation))
  correlation <- if (length(top)) {
    if (one) {
      sprintf("; the residuals correlate %.2f", round(pairs$sample_correlation, 2) + 0)
    } else {
      sprintf("; the largest residual correlation in absolute value is %.2f (%s and %s)",
              pairs$sample_correlation[top], pairs$m1[top], pairs$m2[top])
    }
  }
  lines <- function(status) {
    text <- .format_residual_cov(data.frame(m1 = pairs$m1, m2 = pairs$m2, status = status), "sem")
    if (twolevel) {
      paste(vapply(sort(unique(pairs$level)), function(l) {
        # the sem engine refuses a second `level:` header for a level, so its blocks are named in words
        if (engine == "lavaan") {
          paste0("level: ", l, "\n", paste(text[pairs$level == l], collapse = "\n"))
        } else {
          paste0(c("within", "between")[l], " block:\n", paste(text[pairs$level == l], collapse = "\n"))
        }
      }, ""), collapse = "\n")
    } else {
      paste(text, collapse = "\n")
    }
  }
  advice <- if (one && !twolevel) {
    sprintf("Add %s to the model to estimate it, or %s to state the zero.", lines("estimated"), lines("zero"))
  } else {
    sprintf("To estimate, add to the model%s:\n%s\nTo state the zero%s, add:\n%s",
            if (!twolevel) {
              ""
            } else if (engine == "lavaan") {
              ", each line under its level"
            } else {
              ", inside its existing `level:` blocks"
            }, lines("estimated"), if (one) "" else "s",
            lines("zero"))
  }
  rlang::warn(paste0(
    "The ", .sem_model_name(engine), " model does not state ", what, ", ", fixed, correlation,
    ". The model was not changed. Standard errors can depend on ", if (one) "this zero" else "these zeros",
    ", above all those of the total indirect effect, the total effect and contrasts; the estimates can depend on ",
    if (one) "it" else "them",
    " too when the mediators are latent or have different predictors, values are missing or paths are constrained. ",
    advice
  ), class = "medfit_warning_residual_cov_fixed_unstated")
}


# The pairs of a single-level record that the model text leaves at 0
.signal_unstated_record <- function(record) {
  if (is.null(record)) return(invisible(NULL))
  pairs <- record$pairs
  .signal_unstated_zero(pairs[!pairs$stated & pairs$status == "zero", c("m1", "m2", "sample_correlation")],
                        record$engine)
}
