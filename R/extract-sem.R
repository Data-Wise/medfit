# The accessor seam between a fitted SEM and the mediation extractors.
#
# Internal. The workers in extract-lavaan.R (simple, serial, parallel and
# four-way extraction) read a fitted model only through an accessor list, never
# by calling lavaan directly. `.sem_accessors_lavaan()` fills the list from a
# lavaan fit; a native fit supplies its own list with the same fields, so the
# workers are shared instead of copied (plan section 2.4, Q6).
#
# Fields (all functions of no arguments unless noted):
#   param_table(standardized)  parameter table: lhs, op, rhs, label, est, se
#                              (est.std when standardized = TRUE)
#   coef(), vcov()             free-parameter estimates and their covariance
#   standardized(from)         the standardized solution: coef, vcov (one row per free parameter, with those of the
#                              fixed paths from the variables `from`) and partable, named as in coef(), and position
#   partable()                 parameter table with the label column
#   data()                     the model's data (matrix or data.frame)
#   weights()                  case weights over the rows of data(), or NULL
#   converged()                logical convergence flag
#   nobs()                     sample size (per group)
#   names(type)                variable names of a type ("ov", "ov.ord")
# and, for the residual_cov record of parallel mediators (R/residual-cov-sem.R):
#   engine()                   "lavaan" or "sem"
#   pair_table()               the parameters, which of them the model holds at one value (`held`), with that value
#                              as `est`, or the solver's where a nonlinear constraint holds them (`solved`)
#                              (`lower`, `upper`, `tied` and `derived` are for the residual_params record)
#   moments()                  covariance matrix of the complete data, or NULL
#   se_label()                 the program's type of standard errors and information. probmed reads the words
#                              `se = "standard"` and `se = "model"`: change them only together with probmed
# and for the residual_params record (R/residual-params.R):
#   position()                 for each row of pair_table(), its entry in coef(), or NA
#   spread()                   the variance of each variable in the fitted model, by name, in the parameters' units
# and, for lavaan only (R/identification.R):
#   ident_model()              what the identification test reads, always unstandardized

# lavaan 2.0 changes the slots of a fitted object, so medfit reads a lavaan fit through lavaan's exported functions only
# (`test-extract-lavaan-weights.R` fails on a direct read).

# The case weights of a lavaan fit, one vector per group, or NULL. lavaan raises an error for a fit without weights; an
# error from a fit whose options say that it has weights is real and is raised again, never read as "no weights".
.lavaan_weights <- function(fit) {
  tryCatch(lavaan::lavTech(fit, "sampling.weights"), error = function(e) {
    if (isTRUE(lavaan::lavInspect(fit, "options")$.sampling.weights)) stop(e)
    NULL
  })
}

# The call that made a lavaan fit, or NULL. lavInspect() returns it as a list.
.lavaan_call <- function(fit) {
  call <- lavaan::lavInspect(fit, "call")
  if (length(call) == 0L) NULL else as.call(call)
}

.sem_accessors_lavaan <- function(object) {
  if (!requireNamespace("lavaan", quietly = TRUE)) {
    stop("Package 'lavaan' is required for this method but is not installed.",
         call. = FALSE)
  }
  force(object)
  # read once, when they are needed
  delayedAssign("ident", .id_read_lavaan(object))
  delayedAssign("pairs", .sem_pair_table_lavaan(object))
  structure(
    list(
      param_table = function(standardized = FALSE) {
        if (standardized) lavaan::standardizedSolution(object) else lavaan::parameterEstimates(object)
      },
      coef = function() lavaan::coef(object),
      vcov = function() .lavaan_vcov(object, ident),
      standardized = function(from) .lavaan_standardized(object, from),
      partable = function() lavaan::parTable(object),
      data = function() lavaan::lavInspect(object, "data"),
      weights = function() {
        w <- .lavaan_weights(object)
        if (length(w) > 1L && !all(vapply(w, is.null, logical(1)))) {
          stop("sampling weights in a multi-group lavaan fit are not supported ",
               "by the four-way decomposition", call. = FALSE)
        }
        if (length(w) == 1L) w[[1L]] else NULL
      },
      converged = function() lavaan::lavInspect(object, "converged"),
      nobs = function() lavaan::lavInspect(object, "nobs"),
      names = function(type) lavaan::lavNames(object, type),
      engine = function() "lavaan",
      pair_table = function() pairs,
      # coef() has one entry for each free row, in the order of the table
      position = function() {
        free <- pairs$free > 0L
        ifelse(free, cumsum(free), NA_integer_)
      },
      spread = function() {
        v <- diag(lavaan::lavInspect(object, "cov.all"))
        # the parameters of a correlation structure are in units of 1, and this matrix in those of the data
        if (isTRUE(lavaan::lavInspect(object, "options")$correlation)) v[] <- 1
        v
      },
      moments = function() .sem_moments_lavaan(object),
      ident_model = function() ident,
      se_label = function() {
        options <- lavaan::lavInspect(object, "options")
        # bootstrap standard errors use no information matrix
        paste0("se = \"", options$se[1L], "\"",
               if (options$se[1L] != "bootstrap") paste0(", ", options$information[1L], " information"))
      }
    ),
    class = "sem_accessors"
  )
}

# The parameter table of a lavaan fit, with every column that medfit reads
.lavaan_table <- function(object) {
  pt <- lavaan::parTable(object)
  absent <- list(level = 1L, label = "", plabel = "", lower = NA_real_, upper = NA_real_, exo = 0L, efa = "")
  for (name in setdiff(names(absent), names(pt))) pt[[name]] <- rep(absent[[name]], nrow(pt))
  pt
}

# What the names in its constraints stand for. A constraint names a parameter by its label or plabel: `index` has the
# free parameters, and `given` the numbers of those that the model fixes.
.lavaan_labels <- function(pt) {
  names <- c(pt$label, pt$plabel)
  fixed <- rep(pt$free == 0L & !pt$op %in% c(":=", "==", "<", ">"), 2L) & nzchar(names)
  free <- rep(pt$free > 0L, 2L) & nzchar(names)
  list(index = stats::setNames(rep(pt$free, 2L), names)[free],
       given = as.list(stats::setNames(rep(pt$est, 2L), names)[fixed]))
}

# The parameters of a lavaan fit, for the residual_cov and residual_params records
.sem_pair_table_lavaan <- function(object) {
  pt <- .lavaan_table(object)
  labels <- .lavaan_labels(pt)
  equal <- pt$free > 0L & !is.na(pt$lower) & !is.na(pt$upper) & pt$lower == pt$upper
  held <- .sem_held(max(0L, pt$free), pt, labels$index, given = labels$given,
                    bounds = data.frame(free = pt$free, value = pt$lower)[equal, ])
  .sem_hold(data.frame(
    lhs = pt$lhs, op = pt$op, rhs = pt$rhs, est = pt$est, free = as.integer(pt$free), user = pt$user,
    level = pt$level, lower = pt$lower, upper = pt$upper, derived = .lavaan_derived(object, pt)
  ), held)
}

# The residual variances that lavaan computes from the other parameters: of an ordered variable (parameterization
# "delta"), and in a correlation structure (`correlation = TRUE`) of every other predicted variable. lavaan then ignores
# a number that the model writes for it.
.lavaan_derived <- function(object, pt) {
  options <- lavaan::lavInspect(object, "options")
  ordered <- lavaan::lavNames(object, "ov.ord")
  computed <- c(
    if (!identical(options$parameterization, "theta")) ordered,
    if (isTRUE(options$correlation)) setdiff(lavaan::lavNames(object, "ov.nox"), ordered)
  )
  pt$op == "~~" & pt$lhs == pt$rhs & pt$free == 0L & pt$lhs %in% computed
}

# Which of the `q` free parameters the model holds at one value, whatever the data (`held`), and that value: those of
# `bounds` (equal bounds: `free`, the index of the parameter, and `value`) and those that the equality constraints hold.
# Read from the text of the constraints, not from a gradient or an estimate, whose size depends on the units and on
# where a solver stopped. `constraints` has lhs, op and rhs; `index` gives the free parameter of each label, `given` the
# value of a label that is no free one.
# `value` is NA where a nonlinear constraint holds the parameter, and when the constraints contradict each other.
# A nonlinear constraint counts only when it has one free parameter, and then always: that it has one root is not
# checked, so r^2 == r*r, true for every r, counts too. In a*r == 0 the data choose the factor that is 0, so neither is
# held. A constraint that cannot be read, or that stats::D() has no derivative for (abs, min or max of a parameter),
# holds nothing.
# `tied`: an equality that it is in has another parameter too, and it is not held. A term that is 0 whatever the data
# does not count; a nonlinear constraint counts for every parameter in it.
.sem_held <- function(q, constraints, index, given = list(), bounds = data.frame(free = integer(), value = numeric())) {
  # several labels of one free parameter become one symbol
  index <- index[!duplicated(names(index))]
  first <- names(index)[match(index, index)]
  same <- names(index) != first
  aliases <- lapply(stats::setNames(first, names(index))[same], as.name)
  defined <- constraints$op == ":="
  # a row is an equation, coefficients and then the constant; that of a nonlinear constraint is not known
  equations <- lapply(which(constraints$op == "=="), function(i) {
    at <- integer()
    row <- tryCatch({
      known <- c(given, aliases, .sem_defs(stats::setNames(constraints$rhs, constraints$lhs)[defined]))
      e <- .sem_expr_subst(str2lang(sprintf("(%s) - (%s)", constraints$lhs[i], constraints$rhs[i])), known)
      e <- .sem_expr_fold(e)
      labels <- all.vars(e)
      at <- index[match(labels, names(index))]
      slopes <- lapply(labels, function(label) stats::D(e, label))
      if (anyNA(at)) {
        NULL
      } else if (!length(all.vars(as.call(c(quote(c), slopes))))) {
        constant <- .sem_expr_subst(e, stats::setNames(rep(list(0), length(labels)), labels))
        c(replace(numeric(q), at, vapply(slopes, .sem_expr_number, 0)), .sem_expr_number(constant))
      } else if (length(at) == 1L) {
        c(replace(numeric(q), at, 1), NA)
      }
    }, error = function(e) NULL)
    list(row = row, unsolved = if (is.null(row) && sum(!is.na(at)) > 1L) at)
  })
  rows <- rbind(do.call(rbind, lapply(equations, `[[`, "row")),
                cbind(diag(q)[bounds$free, , drop = FALSE], -bounds$value))
  rows <- rows[rowSums(rows[, seq_len(q), drop = FALSE] != 0) > 0, , drop = FALSE]
  linear <- !is.na(rows[, q + 1L])
  exact <- .sem_solve_rows(rows[linear, , drop = FALSE])
  rows[!linear, q + 1L] <- 0
  solved <- .sem_solve_rows(rows)
  tied <- solved$tied | seq_len(q) %in% unlist(lapply(equations, `[[`, "unsolved"))
  data.frame(held = solved$held, value = exact$value, tied = tied & !solved$held)
}

# The expression with each call of abs(), min() or max() that has no label in it replaced by its value
.sem_expr_fold <- function(e) {
  if (!is.call(e)) return(e)
  e[-1L] <- lapply(as.list(e)[-1L], .sem_expr_fold)
  if (!as.character(e[[1L]]) %in% c("abs", "min", "max") || length(all.vars(e))) return(e)
  e[-1L] <- lapply(as.list(e)[-1L], .sem_expr_number)
  .sem_expr_value(e, list())
}

# The value of an expression without labels: 0 where its terms cancel, which 0.3 - 0.1 - 0.2 does not in a computer
.sem_expr_number <- function(e) {
  value <- function(e) .sem_expr_value(e, list())
  # the same with terms that cannot cancel
  size <- function(e) {
    a <- if (is.call(e)) as.list(e)[-1L]
    switch(if (is.call(e)) as.character(e[[1L]]) else "",
      `(` = , `+` = , `-` = sum(vapply(a, size, 0)),
      `*` = prod(vapply(a, size, 0)),
      `/` = size(a[[1L]]) / abs(value(a[[2L]])),
      abs(value(e))
    )
  }
  if (abs(value(e)) <= 1e-12 * size(e)) 0 else value(e)
}

# The unknowns that linear equations hold, and at what value (NA for the others, and for all when the equations
# contradict each other), and those that are left `tied` to others. Each row is an equation: the coefficients and the
# constant, whose sum is 0.
# By elimination, and not from a pseudo-inverse: equations that have nothing to do with each other then never mix, so
# a 0 stays 0 beside an unknown of 1e6. A difference below 1e-12 of its terms is 0, a test without units.
.sem_solve_rows <- function(rows) {
  q <- ncol(rows) - 1L
  x <- seq_len(q)
  value <- rep(NA_real_, q)
  if (!nrow(rows)) return(list(held = logical(q), value = value, tied = logical(q)))
  # Units multiply the rows and columns. For the choice of the next unknown they are taken out, as row and column
  # effects of the logarithms
  at <- which(rows[, x, drop = FALSE] != 0, arr.ind = TRUE)
  units <- cbind(diag(nrow(rows))[at[, 1L], , drop = FALSE], diag(q)[at[, 2L], , drop = FALSE])
  effects <- qr.coef(qr(units), log(abs(rows[at])))
  effects[is.na(effects)] <- 0
  scale <- exp(-outer(effects[seq_len(nrow(rows))], effects[-seq_len(nrow(rows))], `+`))

  # `size`: the terms that an entry came from, which its rounding is judged against
  size <- abs(rows)
  unknown <- integer(nrow(rows))
  repeat {
    rounding <- abs(rows) <= 1e-12 * size
    rows[rounding] <- size[rounding] <- 0
    open <- abs(rows[, x, drop = FALSE]) * scale * (unknown == 0L)
    if (!any(open > 0)) break
    at <- arrayInd(which.max(open), dim(open))
    i <- at[1L]
    j <- at[2L]
    unknown[i] <- j
    pivot <- rows[i, j]
    rows[i, ] <- rows[i, ] / pivot
    size[i, ] <- (size[i, ] + size[i, j] * abs(rows[i, ])) / abs(pivot)
    size[-i, ] <- size[-i, ] + abs(rows[-i, j]) %o% size[i, ] + size[-i, j] %o% abs(rows[i, ])
    rows[-i, ] <- rows[-i, ] - rows[-i, j] %o% rows[i, ]
  }
  used <- rows[, x, drop = FALSE] != 0
  alone <- unknown > 0L & rowSums(used) == 1L
  if (!any(unknown == 0L & rows[, q + 1L] != 0)) value[unknown[alone]] <- 0 - rows[alone, q + 1L]
  list(held = x %in% unknown[alone], value = value, tied = colSums(used[rowSums(used) > 1L, , drop = FALSE]) > 0)
}

# The parameter table with what `.sem_held()` found. A held parameter has the number that the constraints or bounds
# state, exact like one written in the model, and not the one a solver left; without such a number it is `solved`.
# `fit` keeps the number of the fit, because lavaan can leave such a constraint unmet. `tied`: the parameter can move,
# but shares its label or an equality with another one.
.sem_hold <- function(table, held) {
  value <- c(NA, held$value)[table$free + 1L]
  table$held <- c(TRUE, held$held)[table$free + 1L]
  table$solved <- table$free > 0L & table$held & is.na(value)
  table$fit <- table$est
  table$est <- ifelse(is.na(value), table$est, value)
  shared <- table$free[duplicated(table$free) & table$free > 0L]
  table$tied <- !table$held & (c(FALSE, held$tied)[table$free + 1L] | table$free %in% shared)
  table
}

# The sample covariances of the data of a lavaan fit, or NULL: not for FIML (or pairwise) moments, nor when they are
# conditional on the covariates, nor for ordered variables with parameterization = "theta", whose paths are in other
# units than the moments of the underlying responses
.sem_moments_lavaan <- function(object) {
  options <- lavaan::lavInspect(object, "options")
  if (isTRUE(options$conditional.x) || !identical(options$missing, "listwise")) return(NULL)
  if (identical(options$parameterization, "theta") && length(lavaan::lavNames(object, "ov.ord"))) return(NULL)
  lavaan::lavInspect(object, "sampstat")$cov
}

# The same for a native fit. The free-parameter index is `par_map`; `user` and the bounds are in the parser's table,
# whose rows are those of `object@table`.
.sem_pair_table_native <- function(object) {
  tab <- object@table
  parsed <- object@internals$partable
  free <- ifelse(is.na(object@internals$par_map), 0L, as.integer(object@internals$par_map))
  q <- length(object@theta)
  index <- stats::setNames(seq_len(q), object@internals$ram$par_names)
  bounded <- free > 0L & !is.na(parsed$lower) & !is.na(parsed$upper) & parsed$lower == parsed$upper
  held <- .sem_held(q, object@internals$constraints, index,
                    bounds = data.frame(free = free, value = parsed$lower)[bounded, ])
  .sem_hold(data.frame(
    lhs = tab$lhs, op = tab$op, rhs = tab$rhs, est = tab$est, free = free, user = parsed$user,
    # only a two-level fit has levels, and only the object's table holds them
    level = if (is.null(tab$level)) 1L else as.integer(tab$level),
    lower = parsed$lower, upper = parsed$upper, derived = FALSE
  ), held)
}

# The (weighted) sample covariances of the numeric columns of a native fit's data, or NULL: a FIML fit has no
# complete-data moments
.sem_moments_native <- function(object) {
  if (.sem_fiml_is(object)) return(NULL)
  data <- as.data.frame(object@data)
  x <- as.matrix(data[vapply(data, is.numeric, logical(1))])
  if (anyNA(x)) return(NULL)
  weight <- object@internals$weights %||% rep(1, nrow(x))
  stats::cov.wt(x, wt = weight / sum(weight), method = "ML")$cov
}

# TRUE when a lavaan fit has more than one level. `lavInspect(, "nlevels")` is the public API; the parameter
# table's `level` column is the fallback. When neither can be read the fit is treated as single-level, so the
# guard can never block an ordinary fit on its own failure.
.lavaan_is_multilevel <- function(object) {
  nl <- tryCatch(as.integer(lavaan::lavInspect(object, "nlevels")), error = function(e) NA_integer_)
  if (length(nl) == 1L && !is.na(nl)) return(nl > 1L)
  lev <- tryCatch(lavaan::parTable(object)$level, error = function(e) NULL)
  !is.null(lev) && length(unique(lev[!is.na(lev)])) > 1L
}

.assert_lavaan_single_level <- function(object) {
  if (!.lavaan_is_multilevel(object)) return(invisible(object))
  stop(structure(
    class = c("medfit_error_lavaan_multilevel", "error", "condition"),
    list(
      message = paste0(
        "The lavaan fit has more than two levels (or a level count that could not be read). ",
        "extract_mediation() reads exactly one or two levels; with more it would silently use the ",
        "within level only, with N equal to the total number of rows, so it refuses. Fit a single-level ",
        "or a two-level model instead (issue #394)."
      ),
      call = NULL
    )
  ))
}

# TRUE when a lavaan fit has more than one group; an unreadable fit counts as single-group (fail safe).
.lavaan_is_multigroup <- function(object) {
  ng <- tryCatch(as.integer(lavaan::lavInspect(object, "ngroups")), error = function(e) NA_integer_)
  length(ng) == 1L && !is.na(ng) && ng > 1L
}

.assert_lavaan_single_group <- function(object) {
  if (!.lavaan_is_multigroup(object)) return(invisible(object))
  stop(structure(
    class = c("medfit_error_lavaan_multigroup", "error", "condition"),
    list(
      message = paste0(
        "The lavaan fit has more than one group (a multi-group fit is not supported): extract_mediation() would ",
        "silently return the first group's paths with the total number of rows. Fit each group as its own ",
        "single-group model."
      ),
      call = NULL
    )
  ))
}

# The standardized estimates of a lavaan fit with their own covariance: lavaan's delta method, from the covariance the
# fit has. Robust standard errors carry over; with bootstrap ones lavaan's own table differs a little, because it uses
# the draws. A label of several paths is dropped: they are equal unstandardized, not standardized. A path fixed at a
# number other than 0 has a standardized estimate that varies, but lavaan gives no covariance for it: NA. So are all of
# them without standard errors, or when lavaan holds paths with one label as one parameter (`ceq.simple = TRUE`), with a
# warning.
.lavaan_standardized <- function(object, from) {
  pt <- lavaan::parTable(object)
  std <- lavaan::standardizedSolution(object, se = FALSE)
  key <- function(x) paste0(x$lhs, x$op, x$rhs)
  free <- pt[pt$free > 0L, ]
  free <- free[order(free$free), ]
  fixed <- pt[pt$free == 0L & pt$op == "~" & pt$rhs %in% from, ]
  fixed <- fixed[std$est.std[match(key(fixed), key(std))] != 0, ]
  v_free <- tryCatch(unclass(lavaan::lavInspect(object, "vcov.std.all")), error = function(e) NULL)
  shared <- pt$label %in% pt$label[duplicated(pt$label) & pt$op != ":="]
  pt$label[shared] <- ""
  rows <- match(c(free$id, fixed$id), pt$id)
  names <- ifelse(nzchar(pt$label[rows]), pt$label[rows], key(pt)[rows])
  v <- matrix(NA_real_, length(names), length(names), dimnames = list(names, names))
  at <- seq_len(nrow(free))
  if (identical(dim(v_free), rep(nrow(free), 2L)) && !anyDuplicated(free$free)) {
    v[at, at] <- v_free
  } else {
    warning("lavaan gives no covariance of the standardized estimates for this fit, so their standard errors are NA. ",
            "Refit with standard errors", if (anyDuplicated(free$free)) " and without `ceq.simple = TRUE`", ".",
            call. = FALSE)
  }
  list(coef = stats::setNames(std$est.std[match(key(pt)[rows], key(std))], names), vcov = v, partable = pt,
       position = match(seq_len(nrow(pt)), rows))
}

# Accessors whose coefficients and covariance are the standardized ones
.sem_standardized_accessors <- function(acc, from) {
  # A native fit has none and says so when its table is asked for
  if (is.null(acc$standardized)) acc$param_table(standardized = TRUE)
  std <- acc$standardized(from)
  acc$coef <- function() std$coef
  acc$vcov <- function() std$vcov
  acc$partable <- function() std$partable
  acc$position <- function() std$position
  acc
}

# An accessor list passes through; anything else is taken to be a lavaan fit.
.sem_as_accessors <- function(object) {
  if (inherits(object, "sem_accessors")) object else .sem_accessors_lavaan(object)
}

# Accessor list for a native fit (`SEMFit`), with the same fields as the lavaan
# one so the extraction workers are shared. Names are those of `coef()`, lavaan's
# coefficient convention (the label when a row has one, else `lhs op rhs` without
# spaces), because the workers locate a path's covariance row by that name.
.sem_accessors_native <- function(object) {
  checkmate::assert_class(object, "medfit::SEMFit", .var.name = "object")
  tab <- object@table
  nm <- names(object@theta)
  coefs <- object@theta
  vc <- unname(object@vcov)
  dimnames(vc) <- list(nm, nm)
  ptab <- data.frame(
    lhs = tab$lhs, op = tab$op, rhs = tab$rhs, label = ifelse(is.na(tab$label), "", tab$label),
    est = tab$est, se = tab$se, stringsAsFactors = FALSE
  )
  obs <- object@internals$ram$obs
  delayedAssign("pairs", .sem_pair_table_native(object))
  structure(
    list(
      param_table = function(standardized = FALSE) {
        if (standardized) {
          stop("standardized estimates are not supported by the sem engine in this version", call. = FALSE)
        }
        ptab
      },
      coef = function() coefs,
      vcov = function() vc,
      partable = function() ptab,
      data = function() object@data,
      weights = function() object@internals$weights,
      converged = function() object@converged,
      nobs = function() object@n_obs,
      names = function(type) if (identical(type, "ov")) obs else character(),
      engine = function() "sem",
      pair_table = function() pairs,
      position = function() ifelse(pairs$free > 0L, pairs$free, NA_integer_),
      spread = function() {
        ram <- object@internals$ram
        m <- .sem_ram_mats(ram, object@theta)
        g <- solve(ram$eye - m$a)
        stats::setNames(diag(g %*% m$s %*% t(g)), ram$vars)
      },
      moments = function() .sem_moments_native(object),
      se_label = function() {
        sprintf("se = \"%s\", %s information", object@diagnostics$se_type %||% "model", object@information)
      }
    ),
    class = "sem_accessors"
  )
}

# Canonical name of the treatment-by-mediator product in a native fit's regressions, or NA when the model has none.
# `interaction` (optional) must be a product written with `:`; either order resolves to the stored `m:x` name.
.sem_native_interaction <- function(object, treatment, mediator, interaction = NULL) {
  checkmate::assert_string(interaction, null.ok = TRUE, .var.name = "interaction")
  tab <- object@table
  stored <- tab$rhs[tab$op == "~" & grepl(":", tab$rhs, fixed = TRUE)]
  canon <- .sem_product_name(treatment, mediator)
  if (!is.null(interaction)) {
    parts <- strsplit(interaction, ":", fixed = TRUE)[[1L]]
    if (length(parts) != 2L || !all(nzchar(parts))) {
      stop(.product_condition(paste0(
        "`interaction` for a native fit must be the product written with `:`, as in '", treatment, ":", mediator,
        "'; a precomputed data column is fitted as an ordinary variable."
      ), "medfit_error_product_extract"))
    }
    if (!identical(.sem_product_name(parts[1L], parts[2L]), canon)) {
      stop(.product_condition(paste0(
        "`interaction` ('", interaction, "') is not the product of the treatment '", treatment,
        "' and the mediator '", mediator, "'."
      ), "medfit_error_product_extract"))
    }
  }
  if (canon %in% stored) canon else NA_character_
}

# A product other than treatment:mediator that involves the treatment or the mediator changes the effects without
# changing a coefficient the a, b, c' and four-way formulas read, so it is refused on every single-mediator route.
.sem_stop_other_products <- function(object, treatment, mediator) {
  tab <- object@table
  prod <- unique(tab$rhs[tab$op == "~" & grepl(":", tab$rhs, fixed = TRUE)])
  prod <- setdiff(prod, .sem_product_name(treatment, mediator))
  hit <- prod[vapply(strsplit(prod, ":", fixed = TRUE), function(f) any(f %in% c(treatment, mediator)), logical(1))]
  if (length(hit)) {
    fac <- .sem_factor_of_product(object@internals$factors, hit[1L])
    if (!is.null(fac)) {
      stop(.product_condition(paste0(
        "the native extraction does not support the product '", hit[1L], "': it comes from the factor `", fac,
        "`, so the effects differ by `", fac, "` and averaging over `", fac, "` is not supported. Fit the model ",
        "without the product, or compute the effects within each level of `", fac, "`."
      ), "medfit_error_product_extract"))
    }
    stop(.product_condition(paste0(
      "the native extraction does not support the product '", hit[1L], "': a product involving the treatment ",
      "or the mediator other than '", .sem_product_name(treatment, mediator), "' changes the effects without ",
      "changing a coefficient the extraction reads. Remove it, or fit the model with lm/glm."
    ), "medfit_error_product_extract"))
  }
  invisible(NULL)
}

# The factor a product term was expanded from (one of its sides is a generated dummy), or NULL.
.sem_factor_of_product <- function(factors, product) {
  sides <- strsplit(product, ":", fixed = TRUE)[[1L]]
  for (v in names(factors)) {
    if (any(sides %in% factors[[v]]$dummies)) {
      return(v)
    }
  }
  NULL
}

# Names for the unnamed arguments in `args`: those of `known` not given by name, in order; `""` for one too many
.name_args <- function(args, known) {
  given <- names(args) %||% rep("", length(args))
  open <- which(!nzchar(given))
  given[open] <- c(setdiff(known, c("object", "treatment", "mediator", given)), rep("", length(open)))[seq_along(open)]
  stats::setNames(args, given)
}

# The arguments of a route without a residual_cov check, which takes "auto" only. The name is tested, not the value:
# a NULL stops too.
.sem_no_statement <- function(args, what) {
  if ("residual_cov" %in% names(args)) {
    .stop_on_residual_cov(args$residual_cov, what)
    args$residual_cov <- NULL
  }
  args
}

# `extract_mediation()` for a native fit: the shared lavaan-route workers read the
# fit through the native accessor list, so the structures, aliases and name
# conventions cannot drift from the lavaan route. Registered at source time (the
# class lives in this package).
S7::method(extract_mediation, SEMFit) <- function(object, treatment, mediator, ...) {
  known <- setdiff(names(formals(extract_mediation_lavaan)), "...")
  args <- .name_args(list(...), known)
  treatment <- .plain_role(treatment)
  mediator <- .plain_role(mediator)
  if (!is.null(args$outcome)) args$outcome <- .plain_role(args$outcome)
  if (.sem_fiml_is(object)) return(.sem_fiml_extract(object, treatment, mediator, args))
  unknown <- setdiff(names(args), known)
  if (length(unknown)) .abort_unused_args(unknown, known)
  if (isTRUE(object@internals$ram$twolevel)) {
    return(.sem_extract_twolevel(object, treatment, mediator, .sem_no_statement(args, .no_statement_twolevel)))
  }
  # a factor was expanded to dummies, so the effects have no single column to read (D9)
  as_factor <- intersect(c(treatment, mediator), names(object@internals$factors))
  if (length(as_factor)) {
    f <- as_factor[1L]
    dummies <- paste(object@internals$factors[[f]]$dummies, collapse = ", ")
    stop("`", f, "` is a factor in the model (expanded to ", dummies, "): the effects need a single numeric ",
         "column. For a two-level factor, recode it as a 0/1 numeric variable and name that column in the model and ",
         "here.", call. = FALSE)
  }
  # Four-way route: a treatment-by-mediator product in the outcome equation, written `x:m` and stored under its
  # canonical name (`x:m` and `m:x` are one term), is read through the accessor seam by the shared worker. Estimate
  # names, `outcome_predictors` and `source_package` therefore carry the canonical `m:x` where the lavaan route
  # keeps the spelling the user wrote.
  if (length(mediator) == 1L) {
    checkmate::assert_string(treatment, .var.name = "treatment")
    checkmate::assert_string(mediator, .var.name = "mediator")
    asked <- args$interaction
    decomposition <- match.arg(args$decomposition, c("auto", "four_way", "two_way"))
    int <- .sem_native_interaction(object, treatment, mediator, asked)
    .sem_stop_other_products(object, treatment, mediator)
    args$interaction <- if (is.null(asked)) NULL else int
    if (is.na(int) && (identical(decomposition, "four_way") || !is.null(asked))) {
      stop(.product_condition(paste0(
        "the four-way decomposition of a native fit needs the treatment-by-mediator product in the outcome ",
        "equation: add `", treatment, ":", mediator, "` to it, for example `y ~ ", treatment, " + ", mediator,
        " + ", treatment, ":", mediator, "`. Native products are written in the model syntax, not as a ",
        "precomputed data column."
      ), "medfit_error_product_extract"))
    }
  } else if (!is.null(args$interaction)) {
    stop("`interaction` applies to a single mediator.", call. = FALSE)
  }
  # quote = TRUE: a language object in `...` is not evaluated again
  out <- do.call(extract_mediation_lavaan,
                 c(list(.sem_accessors_native(object), treatment = treatment, mediator = mediator), args),
                 quote = TRUE)
  out@source_package <- "medfit"
  .signal_unstated_record(.residual_cov_of(out))
  out
}

# `extract_mediation()` on a native two-level fit (S4a.5, experimental): the lavaan adapter's object from the sem
# engine's fit. The ledger is read first: an inadmissible level refuses the fit whatever `@converged` says, and a
# ledger that does not describe this fit is `medfit_error_ledger`. The parameter table takes the adapter's shape, each
# row keyed by its free-parameter index (`par_map`; a label shared across levels is one index), so the 6x6 block of
# `@vcov` is read by position, never by name; the ICCs are the h1 (unrestricted) ones.
.sem_extract_twolevel <- function(object, treatment, mediator, args) {
  ledger <- object@diagnostics$ledger
  states <- vapply(ledger$admissibility, function(l) as.character(l$state)[1L], "")
  if (any(states != "admissible")) {
    bad <- names(states)[states != "admissible"]
    reasons <- unlist(lapply(ledger$admissibility[bad], `[[`, "reasons"), use.names = FALSE)
    .twolevel_abort(
      paste0("The two-level fit is inadmissible at the ", paste(bad, collapse = " and "), " level: ",
             paste(reasons, collapse = "; "), ". Its effects are not extracted."),
      "medfit_error_twolevel_inadmissible"
    )
  }
  .sem_require_outcome(list(
    ledger = ledger, f = object@f, converged = object@converged, data = object@data, n_obs = object@n_obs,
    constraints = object@internals$constraints, status = object@diagnostics$status,
    information = object@information, weights = object@internals$weights, fixed_x = object@internals$fixed_x,
    factors = object@internals$factors, ram = object@internals$ram, n_starts = object@internals$n_starts,
    control = object@internals$control, se_type = object@diagnostics$se_type
  ), object@model)
  tab <- object@table
  pm <- object@internals$par_map
  pt <- data.frame(
    lhs = tab$lhs, op = tab$op, rhs = tab$rhs, level = as.integer(tab$level),
    label = ifelse(is.na(tab$label), "", tab$label), plabel = "",
    free = ifelse(tab$free & !is.na(pm), as.integer(pm), 0L), est = tab$est, stringsAsFactors = FALSE
  )
  cons <- object@internals$constraints
  if (NROW(cons)) {
    pt <- rbind(pt, data.frame(lhs = cons$lhs, op = cons$op, rhs = cons$rhs, level = 0L, label = "", plabel = "",
                               free = 0L, est = NA_real_, stringsAsFactors = FALSE))
  }
  outcome <- args$outcome
  .twolevel_check_args(pt, treatment, mediator, outcome, isTRUE(args$standardized), args$interaction,
                       args$structure %||% "auto", args$decomposition %||% "auto", args$m_star,
                       args$a_label, args$b_label, args$cp_label)
  if (is.null(outcome)) outcome <- .twolevel_find_outcome(pt, treatment, mediator)
  .twolevel_check_levels(pt, c(treatment, mediator))
  key <- .twolevel_key_rows(pt, treatment, mediator, outcome)
  V6 <- .twolevel_subvcov(object@vcov, key)
  converged <- isTRUE(object@converged)
  .twolevel_check_within(key, V6, converged)
  ident <- .twolevel_identification(NULL, treatment, mediator, outcome, converged, V6,
                                    icc = .sem_twolevel_h1_icc(object), key = key)
  ids <- object@internals$cluster_ids
  sizes <- as.integer(table(factor(ids, levels = unique(ids))))
  version <- as.character(utils::packageVersion("medfit"))
  .twolevel_assemble(
    pt, key, V6, ident, converged = converged, admissible = TRUE, n_obs = as.integer(object@n_obs),
    n_clusters = length(sizes), cluster_sizes = sizes, treatment = treatment, mediator = mediator,
    outcome = outcome,
    unstated = .sem_twolevel_unstated(.sem_pair_table_native(object), mediator, treatment, outcome),
    provenance = list(
      cluster = object@internals$cluster, source = "native",
      fixed_x = length(object@internals$fixed_x) > 0L, information = object@information,
      h1_information = "structured", se_type = object@diagnostics$se_type %||% "model", estimator = "ML",
      missing = "listwise", lavaan_version = character(0), call = paste(deparse(object@call), collapse = " "),
      between_parameterization = "latent", data = NULL, source_package = "medfit", source_version = version
    )
  )
}

# ICC per variable from a within and a between covariance (the unrestricted h1 pair, `.sem_twolevel_h1_icc()`; the
# model-implied pair only as the fallback): a variable absent at a level has variance 0 there, and a non-finite ratio
# is 0 (clamped to [0, 1]).
.sem_twolevel_icc <- function(w, b) {
  vars <- union(rownames(w), rownames(b))
  icc <- vapply(vars, function(v) {
    sw <- if (v %in% rownames(w)) w[v, v] else 0
    sb <- if (v %in% rownames(b)) b[v, v] else 0
    value <- sb / (sb + sw)
    if (is.finite(value)) min(max(value, 0), 1) else 0
  }, numeric(1))
  stats::setNames(icc, vars)
}
