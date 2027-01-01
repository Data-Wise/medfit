# What a fitted SEM (lavaan or the sem engine) says about the residual covariances of parallel mediators: read from the
# model, never changed or refitted.
#
# Spec: planning/specs/SPEC-parallel-residual-covariance-2026-12-30.md, rules R2 and R11. Both programs give the same
# input: `table` (lhs, op, rhs, est, free = index of the free parameter or 0, user, lower, upper, level; one row per
# parameter, unstandardized), `jacobian` (one row per equality constraint at the solution, one column per free
# parameter) and `linear` (one value per constraint). No standard error is used: constraints, bounds and inequalities
# make it 0, or not 0, for unrelated reasons.


# The equation residual of a mediator is its own disturbance plus those of its latent causes: what is left of it after
# every predictor that is observed or measured, whether the path is direct or goes through a latent cause. So a pair has
# one of these statuses: "zero" or "fixed" (the model holds the covariance at 0 or at a number) or "estimated".
#' @return One row per pair of `mediators`, in `combn()` order: `m1`, `m2`, `stated` (a written row), `status`,
#'   `covariance` and `correlation` of the equation residuals at the estimates, `reason`, and `slack`, how far a
#'   solver may have stopped from a `fixed` number (0 for a number written in the model).
#' @noRd
.sem_residual_pairs <- function(x, mediators, treatment, outcome, level = 1L) {
  free <- x$table$free
  q <- max(0L, free)
  move <- .sem_movement(x, q)
  here <- x$table$level == level & x$table$op %in% c("~", "=~", "~~") & nzchar(x$table$rhs)
  causes <- .sem_latent_causes(x$table[here, ], mediators, treatment, outcome)
  # only the rows among the mediators and their causes: disturbances, and paths and loadings from a cause
  inside <- c(mediators, causes)
  lhs <- x$table$lhs
  rhs <- x$table$rhs
  op <- x$table$op
  here <- here & ((op == "~~" & lhs %in% inside & rhs %in% inside) | (op == "~" & lhs %in% inside & rhs %in% causes) |
                    (op == "=~" & lhs %in% causes & rhs %in% inside))
  tab <- x$table[here, ]
  pinned <- (free > 0L & c(FALSE, move$pinned)[free + 1L])[here]
  solution <- .sem_equation_cov(tab, tab$est, mediators, causes)
  moved <- tab$est
  moved[tab$free > 0L] <- moved[tab$free > 0L] + .sem_test_values(q)[[1L]][tab$free]
  # the test values move only along the linear constraints, and a pinned parameter keeps its value. A nonlinear
  # constraint that pins nothing is left out: its parameters move freely, which can only make a pair "estimated"
  theta <- x$table$est[match(seq_len(q), free)]
  sets <- if (length(causes)) {
    lapply(.sem_test_values(q), function(k) {
      value <- tab$est
      value[tab$free > 0L] <- (theta + drop(move$directions %*% (k - theta)))[tab$free]
      value
    })
  }

  at <- utils::combn(length(mediators), 2L, simplify = FALSE)
  do.call(rbind, lapply(at, function(k) {
    a <- mediators[k[1L]]
    b <- mediators[k[2L]]
    rows <- which(tab$op == "~~" & ((tab$lhs == a & tab$rhs == b) | (tab$lhs == b & tab$rhs == a)))
    written <- rows[tab$user[rows] != 0L]
    variance <- diag(solution$cov)[k]
    sds <- sqrt(abs(prod(variance)))
    # how far a solver may have stopped from the covariance that the constraints give, without the rows in `without`: 0
    # when no free parameter moves it, because it then holds only numbers written in the model, which are exact
    allowance <- function(without) {
      at <- lapply(list(tab$est, moved), function(value) {
        value[without] <- 0
        .sem_equation_cov(tab, value, mediators, causes)$cov[k[1L], k[2L]]
      })
      if (identical(at[[1L]], at[[2L]])) 0 else 1e-5 * sds
    }
    slack <- allowance(integer(0))

    # without a latent cause the covariance is the row
    i <- c(written, rows)[1L]
    status <- if (is.na(i) || (tab$free[i] == 0L && tab$est[i] == 0)) {
      "zero"
    } else if (tab$free[i] == 0L) {
      "fixed"
    } else if (pinned[i]) {
      if (abs(tab$est[i]) <= slack) "zero" else "fixed"
    } else {
      "estimated"
    }

    # the covariance at two sets of test values, without the rows in `without`; NULL when no two can be computed
    evaluate <- function(without) {
      found <- NULL
      for (value in sets) {
        value[without] <- 0
        one <- .sem_equation_cov(tab, value, mediators, causes)
        if (!is.null(one)) found <- rbind(found, c(one$cov[k[1L], k[2L]], one$size[k[1L], k[2L]]))
        if (NROW(found) == 2L) return(found)
      }
      NULL
    }
    constant <- function(v) abs(v[1L, 1L] - v[2L, 1L]) <= 1e-8 * max(v[, 2L])
    # exactly 0 up to rounding of the summed terms, or within what a solver may have left
    zero <- function(v, slack) all(abs(v[, 1L]) <= 1e-8 * v[, 2L]) || (constant(v) && all(abs(v[, 1L]) <= slack))
    caused <- FALSE
    if (length(causes)) {
      # what the causes give, with every row of the pair taken out; then the total, whether a row is written or not
      latent <- evaluate(rows)
      caused <- !is.null(latent) && !zero(latent, allowance(rows))
      total <- if (caused) evaluate(integer(0))
      if (is.null(latent) || (caused && (is.null(total) || !constant(total)))) {
        status <- "estimated"
      } else if (caused) {
        status <- if (zero(total, slack)) "zero" else "fixed"
      }
    }

    covariance <- if (status == "zero") 0 else solution$cov[k[1L], k[2L]]
    positive <- all(variance > 1e-12 * diag(solution$size)[k])
    data.frame(
      m1 = a, m2 = b, stated = length(written) > 0L, status = status, covariance = covariance,
      correlation = if (positive) covariance / sds else NA_real_,
      reason = if (caused) "latent variables add to this covariance" else NA_character_, slack = slack
    )
  }))
}


# Test values of the free parameters, without random numbers: all above 1, so none is 1 or -1 and no two have the
# product 1 or -1, and different for every parameter, so that nothing cancels by equal values. Three sets, for a draw
# at which the causes cannot be solved for.
.sem_test_values <- function(q) {
  lapply(sqrt(c(2, 3, 5)), function(r) 1.1 + 0.8 * ((seq_len(q) * r) %% 1))
}


# `pinned`: the free parameters that the equality constraints at the solution, or equal bounds, hold at one value.
# `directions`: H with theta + H (k - theta) on every linear constraint and every pinned value, for any k.
# Inequalities and active bounds are not constraints here.
.sem_movement <- function(x, q) {
  free <- x$table$free
  bounded <- free > 0L & !is.na(x$table$lower) & !is.na(x$table$upper) & x$table$lower == x$table$upper
  unit <- diag(q)
  # the coefficients of a linear constraint are exact. The gradient of a nonlinear one is not where a solver stops
  # short: that of r*s == 0 near r = 0 is (s, r), and its small part is not a direction
  jacobian <- x$jacobian
  dust <- abs(jacobian) < 1e-4 * sqrt(rowSums(jacobian^2)) & !x$linear
  jacobian[dust] <- 0
  pinned <- diag(.sem_null_projector(rbind(jacobian, unit[unique(free[bounded]), , drop = FALSE]), q)) < 1e-16
  list(pinned = pinned,
       directions = .sem_null_projector(rbind(jacobian[x$linear, , drop = FALSE], unit[pinned, , drop = FALSE]), q))
}


# A projector on the null space of `rows`. A parameter whose diagonal entry is 0 cannot move. Columns are scaled
# first, so that the units of a parameter (100000*r == a) do not make it look pinned; the result is in the units given.
.sem_null_projector <- function(rows, q) {
  # any nonzero gradient is a direction, however small: that of r^2 == 0 at a solution near 0 is one
  rows <- rows[rowSums(rows != 0) > 0, , drop = FALSE]
  if (!nrow(rows)) return(diag(q))
  unit <- apply(abs(rows), 2L, max)
  unit[unit == 0] <- 1
  rows <- t(t(rows) / unit)
  rows <- rows / sqrt(rowSums(rows^2))
  s <- svd(rows, nu = 0L, nv = q)
  h <- tcrossprod(s$v[, seq_len(q) > sum(s$d > 1e-7 * max(s$d)), drop = FALSE])
  t(t(h / unit) * unit)
}


# The latent variables that are not covariates. A latent variable is measured elsewhere, and then a covariate like an
# observed one, when it has two real indicators other than itself, the mediators and the outcome (loading free or not
# fixed at 0; a latent indicator counts when it is measured), or one whose own variance is not free (lavaan fixes it
# at 0 for a single indicator). With one indicator of free variance the covariance of the mediators is what measures
# it. The treatment and latent mediators are never causes.
.sem_latent_causes <- function(tab, mediators, treatment, outcome) {
  latents <- unique(tab$lhs[tab$op == "=~"])
  load <- tab[tab$op == "=~" & !(tab$free == 0L & tab$est == 0), ]
  known <- tab$lhs[tab$op == "~~" & tab$lhs == tab$rhs & tab$free == 0L]
  measured <- function(u, seen = character()) {
    outside <- setdiff(load$rhs[load$lhs == u], c(mediators, outcome, u, seen))
    real <- outside[vapply(outside, function(y) !y %in% latents || measured(y, c(seen, u)), logical(1))]
    length(real) >= 2L || (length(real) == 1L && real %in% known)
  }
  setdiff(latents[!vapply(latents, measured, logical(1))], c(mediators, treatment))
}


# The covariance of the equation residuals of the mediators at `value`: G S G' over the mediators and the causes, with
# G = [I, A (I - C)^-1], A the paths from the causes to the mediators and C those among the causes. `tab` holds only
# these rows, so a covariate or the treatment never enters. `size` is |G| |S| |G|', the scale of its rounding. NULL
# when I - C is singular.
.sem_equation_cov <- function(tab, value, mediators, causes) {
  inside <- c(mediators, causes)
  a <- s <- matrix(0, length(inside), length(inside), dimnames = list(inside, inside))
  for (i in seq_len(nrow(tab))) {
    l <- tab$lhs[i]
    r <- tab$rhs[i]
    switch(tab$op[i],
      "~" = a[l, r] <- a[l, r] + value[i],
      "=~" = a[r, l] <- a[r, l] + value[i],
      "~~" = s[l, r] <- s[r, l] <- value[i]
    )
  }
  g <- diag(length(inside))[seq_along(mediators), , drop = FALSE]
  if (length(causes)) {
    among <- tryCatch(solve(diag(length(causes)) - a[causes, causes, drop = FALSE]), error = function(e) NULL)
    if (is.null(among)) return(NULL)
    g[, -seq_along(mediators)] <- a[mediators, causes, drop = FALSE] %*% among
  }
  list(cov = g %*% s %*% t(g), size = abs(g) %*% abs(s) %*% t(abs(g)))
}


# The predictors of each mediator: its `~` predictors and the latent variables that load it, without the causes and
# without a path or loading fixed at 0
.sem_mediator_predictors <- function(tab, mediators, causes) {
  tab <- tab[!(tab$free == 0L & tab$est == 0), ]
  lapply(stats::setNames(nm = mediators), function(m) {
    setdiff(c(tab$rhs[tab$op == "~" & tab$lhs == m], tab$lhs[tab$op == "=~" & tab$rhs == m]), causes)
  })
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
  x <- acc$pair_table()
  tab <- x$table
  pairs <- .sem_residual_pairs(x, mediators, treatment, outcome)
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
# does not hold when latent variables add to it. A number that a solver found is compared and shown within its slack.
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

  latent <- !is.na(pairs$reason[bad])
  number <- fiml & statement$status[bad] == "fixed"
  lines <- .format_residual_cov(statement[bad[!latent & !number], ], "sem")
  value <- .format_residual_cov(model)
  if (length(value) > 1L) value <- paste0("list(", paste(value, collapse = ", "), ")")
  way <- c(
    if (length(lines)) {
      paste0("write ", paste(lines, collapse = " and "), " in the model, in place of any line or constraint on ",
             if (length(lines) == 1L) "this covariance" else "these covariances")
    },
    if (any(latent)) {
      "a line on a pair does not set a covariance that latent variables add to (change them in the model for that)"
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
.sem_twolevel_unstated <- function(x, mediators, treatment, outcome) {
  if (length(mediators) < 2L) return(NULL)
  do.call(rbind, lapply(1:2, function(level) {
    pairs <- .sem_residual_pairs(x, mediators, treatment, outcome, level)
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
    " too when the mediators have different predictors, values are missing or paths are constrained. ", advice
  ), class = "medfit_warning_residual_cov_fixed_unstated")
}


# The pairs of a single-level record that the model text leaves at 0
.signal_unstated_record <- function(record) {
  if (is.null(record)) return(invisible(NULL))
  pairs <- record$pairs
  .signal_unstated_zero(pairs[!pairs$stated & pairs$status == "zero", c("m1", "m2", "sample_correlation")],
                        record$engine)
}
