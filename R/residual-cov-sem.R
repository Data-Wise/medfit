# What a fitted SEM (lavaan or the sem engine) says about the residual covariances of parallel mediators: read from the
# model, never changed or refitted.
#
# Spec: planning/specs/SPEC-parallel-residual-covariance-2026-12-30.md, rules R2 and R11. Both programs give the same
# input: `table` (lhs, op, rhs, est, free = index of the free parameter or 0, user, lower, upper, level; one row per
# parameter, unstandardized) and `jacobian` (one row per equality constraint at the solution, one column per free
# parameter). No standard error is used: constraints, bounds and inequalities make it 0, or not 0, for unrelated
# reasons.


# The equation residual of a mediator is its own disturbance plus what unmeasured latent causes add to it. So a pair
# has one of these statuses: "zero" or "fixed" (the model holds the covariance at 0 or at a number) or "estimated".
#' @return One row per pair of `mediators`, in `combn()` order: `m1`, `m2`, `stated` (a written row), `status`,
#'   `covariance` and `correlation` of the equation residuals at the estimates, `reason`, and `row_status` and
#'   `row_value`, what a written row says by itself (what `residual_cov` is compared with).
#' @noRd
.sem_residual_pairs <- function(x, mediators, treatment, outcome, level = 1L) {
  all_rows <- x$table
  free <- all_rows$free
  q <- max(0L, free)
  theta <- all_rows$est[match(seq_len(q), free)]
  bounded <- free > 0L & !is.na(all_rows$lower) & !is.na(all_rows$upper) & all_rows$lower == all_rows$upper
  directions <- .sem_free_directions(x$jacobian, unique(free[bounded]), q)
  pinned <- rep(FALSE, length(free))
  pinned[free > 0L] <- diag(directions)[free[free > 0L]] < 1e-8

  here <- all_rows$level == level & all_rows$op %in% c("~", "=~", "~~") & nzchar(all_rows$rhs)
  tab <- all_rows[here, ]
  pinned <- pinned[here]
  # the test values move only along the constraints, so that a pinned parameter keeps its value
  sets <- lapply(.sem_test_values(q), function(k) {
    moved <- theta + drop(directions %*% (k - theta))
    value <- tab$est
    value[tab$free > 0L] <- moved[tab$free]
    value
  })
  causes <- .sem_latent_causes(tab, mediators, treatment, outcome)
  solution <- .sem_equation_cov(tab, tab$est, mediators, causes)

  at <- utils::combn(length(mediators), 2L, simplify = FALSE)
  do.call(rbind, lapply(at, function(k) {
    a <- mediators[k[1L]]
    b <- mediators[k[2L]]
    rows <- which(tab$op == "~~" & ((tab$lhs == a & tab$rhs == b) | (tab$lhs == b & tab$rhs == a)))
    written <- rows[tab$user[rows] != 0L]
    variance <- diag(solution$cov)[k]
    sds <- sqrt(abs(prod(variance)))

    # what a row says by itself
    i <- c(written, rows)[1L]
    of_row <- if (is.na(i)) {
      "zero"
    } else if (tab$free[i] == 0L) {
      if (tab$est[i] == 0) "zero" else "fixed"
    } else if (pinned[i]) {
      # a solver stops short of a constraint it solves for, so a pinned 0 is not exactly 0
      if (abs(tab$est[i]) <= 1e-5 * sds) "zero" else "fixed"
    } else {
      "estimated"
    }

    # the covariance at two sets of test values, without the rows in `without`; NULL when I - A is singular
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
    # exactly 0 up to rounding of the summed terms, or the dust that a solver leaves in a parameter pinned at 0
    zero <- function(v) {
      all(abs(v[, 1L]) <= 1e-8 * v[, 2L]) || (constant(v) && all(abs(v[, 1L]) <= 1e-5 * sds))
    }
    # what latent causes give, with every row of the pair taken out
    latent <- evaluate(rows)
    caused <- !is.null(latent) && !zero(latent)
    status <- if (is.null(latent)) {
      "estimated"
    } else if (!caused) {
      of_row
    } else if (length(written)) {
      "estimated"
    } else {
      total <- evaluate(integer(0))
      if (!is.null(total) && constant(total)) {
        if (zero(total)) "zero" else "fixed"
      } else {
        "estimated"
      }
    }

    covariance <- if (status == "zero") 0 else solution$cov[k[1L], k[2L]]
    positive <- all(variance > 1e-12 * diag(solution$size)[k])
    data.frame(
      m1 = a, m2 = b, stated = length(written) > 0L, status = status, covariance = covariance,
      correlation = if (positive) covariance / sds else NA_real_,
      reason = if (caused) "latent variables add to this covariance" else NA_character_,
      row_status = if (length(written)) of_row else status,
      row_value = if (length(written)) tab$est[written[1L]] else covariance
    )
  }))
}


# Test values of the free parameters, without random numbers: all above 1, so none is 1 or -1 and no two have the
# product 1 or -1, and different for every parameter, so that nothing cancels by equal values. Three sets, for a draw
# at which I - A is singular.
.sem_test_values <- function(q) {
  lapply(sqrt(c(2, 3, 5)), function(r) 1.1 + 0.8 * ((seq_len(q) * r) %% 1))
}


# H = N N', N the null space of the equality constraints: the directions in which the free parameters can move. A
# parameter with H[k, k] = 0 is pinned. Inequalities and active bounds are not constraints here.
.sem_free_directions <- function(jacobian, bounded, q) {
  rows <- rbind(jacobian, diag(q)[bounded, , drop = FALSE])
  # any nonzero gradient is a direction, however small: that of r^2 == 0 at a solution near 0 is one
  len <- sqrt(rowSums(rows^2))
  rows <- rows[len > 0, , drop = FALSE] / len[len > 0]
  if (!nrow(rows)) return(diag(q))
  s <- svd(rows, nu = 0L, nv = q)
  rank <- sum(s$d > 1e-7 * max(s$d))
  tcrossprod(s$v[, seq_len(q) > rank, drop = FALSE])
}


# The paths (A) and the disturbance covariances (S) of one level, over all variables of its rows
.sem_ram_of <- function(tab, value) {
  vars <- unique(c(tab$lhs, tab$rhs))
  a <- s <- matrix(0, length(vars), length(vars), dimnames = list(vars, vars))
  for (i in seq_len(nrow(tab))) {
    l <- tab$lhs[i]
    r <- tab$rhs[i]
    switch(tab$op[i],
      "~" = a[l, r] <- a[l, r] + value[i],
      "=~" = a[r, l] <- a[r, l] + value[i],
      "~~" = s[l, r] <- s[r, l] <- value[i]
    )
  }
  list(a = a, s = s)
}


# The latent variables that are not covariates. A latent variable is measured elsewhere, and then a covariate like an
# observed one, when it has real indicators other than itself, the mediators and the outcome (loading free or not fixed
# at 0; a latent indicator counts when it is measured): one when it reaches the mediators by `~`, two when by `=~`. The
# treatment and latent mediators are never causes.
.sem_latent_causes <- function(tab, mediators, treatment, outcome) {
  latents <- unique(tab$lhs[tab$op == "=~"])
  load <- tab[tab$op == "=~" & !(tab$free == 0L & tab$est == 0), ]
  measured <- function(u, seen = character()) {
    own <- load$rhs[load$lhs == u]
    outside <- setdiff(own, c(mediators, outcome, u, seen))
    counts <- vapply(outside, function(y) !y %in% latents || measured(y, c(seen, u)), logical(1))
    sum(counts) >= if (any(own %in% mediators)) 2L else 1L
  }
  setdiff(latents[!vapply(latents, measured, logical(1))], c(mediators, treatment))
}


# The covariance of the equation residuals of the mediators at `value`: G S G', with G the rows of I for the mediators
# plus their paths from the causes times (I - A)^-1. Covariates never enter, so one in large units cannot hide a 0.
# `size` is |G| |S| |G|', the scale of its rounding. NULL when I - A is singular.
.sem_equation_cov <- function(tab, value, mediators, causes) {
  ram <- .sem_ram_of(tab, value)
  g <- diag(nrow(ram$a))
  dimnames(g) <- dimnames(ram$a)
  g <- g[mediators, , drop = FALSE]
  direct <- (tab$op == "~" & tab$lhs %in% mediators & tab$rhs %in% causes) |
    (tab$op == "=~" & tab$lhs %in% causes & tab$rhs %in% mediators)
  if (any(direct)) {
    total <- tryCatch(solve(diag(nrow(ram$a)) - ram$a), error = function(e) NULL)
    if (is.null(total)) return(NULL)
    dimnames(total) <- dimnames(ram$a)
    g <- g + ram$a[mediators, causes, drop = FALSE] %*% total[causes, , drop = FALSE]
  }
  list(cov = g %*% ram$s %*% t(g), size = abs(g) %*% abs(ram$s) %*% t(abs(g)))
}


# The predictors of each mediator: its `~` predictors and the latent variables that load it, without the causes
.sem_mediator_predictors <- function(tab, mediators, causes) {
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
# `statement` is from `.parse_residual_cov()`. Stops when a stated pair disagrees with the model. The covariance of a
# standardized extract is a correlation.
.sem_residual_record <- function(acc, mediators, treatment, outcome, statement, standardized = FALSE,
                                 fiml = FALSE) {
  x <- acc$pair_table()
  tab <- x$table
  pairs <- .sem_residual_pairs(x, mediators, treatment, outcome)
  engine <- acc$engine()
  .sem_check_statement(statement, pairs, engine, standardized, fiml)

  causes <- .sem_latent_causes(tab, mediators, treatment, outcome)
  predictors <- .sem_mediator_predictors(tab, mediators, causes)
  covariance <- if (standardized) pairs$correlation else pairs$covariance
  list(
    fitted = "joint", engine = engine, se_label = acc$se_label(),
    same_design = length(unique(lapply(predictors, sort))) == 1L,
    pairs = data.frame(
      m1 = pairs$m1, m2 = pairs$m2, stated = pairs$stated | statement$stated, status = pairs$status,
      covariance = covariance, correlation = pairs$correlation,
      sample_correlation = .sem_sample_correlation(acc$moments(), tab, mediators), reason = pairs$reason
    )
  )
}


# `residual_cov` on a fitted SEM checks the pairs it names against the model (spec R11): estimated, zero or a number in
# model units (also for standardized estimates). A written row is compared by what it says itself. Every disagreement
# is reported, and a model line is offered only where writing it would make the statement hold: not where latent
# variables add to the covariance, and not for a number in a FIML fit, which can only estimate the pair or fix it at 0.
.sem_check_statement <- function(statement, pairs, engine, standardized = FALSE, fiml = FALSE) {
  same <- function(x, y) abs(x - y) <= 1e-6 * max(abs(x), abs(y))
  stated <- which(statement$stated)
  bad <- stated[vapply(stated, function(i) {
    want <- statement$status[i]
    want != pairs$row_status[i] || (want == "fixed" && !same(statement$value[i], pairs$row_value[i]))
  }, logical(1))]
  if (!length(bad)) return(invisible(NULL))

  model <- data.frame(m1 = pairs$m1, m2 = pairs$m2, status = pairs$row_status, value = pairs$row_value)[stated, ]
  said <- vapply(bad, function(i) {
    latent <- !is.na(pairs$reason[i])
    paste0(
      "states ", .format_residual_cov(statement[i, ]), ", but in the ", .sem_model_name(engine), " model ",
      if (latent && pairs$stated[i]) {
        paste("the line", pairs$m1[i], "~~", pairs$m2[i])
      } else {
        paste("the covariance of", pairs$m1[i], "and", pairs$m2[i])
      },
      " is ", switch(pairs$row_status[i], estimated = "estimated", zero = "fixed at 0",
                     fixed = paste("fixed at", .format_number(pairs$row_value[i]))),
      if (latent) paste0(" (", pairs$reason[i], ")")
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
      sprintf("; the residuals correlate %.2f", pairs$sample_correlation)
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
