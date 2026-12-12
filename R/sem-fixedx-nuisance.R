# Native SEM engine: the scaled statistic with a partial `fixed_x` subset (nuisance covariances).
#
# Internal. `fixed_x` names a proper subset F of the exogenous observed variables; E are the other exogenous ones. The
# engine fixes the moments of F at their sample values: the means of F, the covariances among F (both left out of the
# moments the scaled statistics use, as lavaan's `fixed.x = TRUE` does) and the covariances between a free variable of
# E and a variable of F. Those last covariances are the "nuisance" quantities: the engine holds each at the sample value
# (their ML estimate), but they are estimated from the data, so the trace(s) that scale the statistic must account for
# that estimation. This is the exact oracle of the ledger (D1): lavaan with each variable z of E regressed on the
# variables of F (`z ~ x`, the E residual covariances free) and `fixed.x = TRUE`, a reparametrization of the same
# covariance model in which those covariances are free parameters. The traces tr(U Gamma), tr((U Gamma)^2) and
# tr(E^-1 B0) are invariant to a reparametrization (the columns of D span the same space; E^-1 B0 changes by a
# similarity), so the augmented model reproduces lavaan's numbers: one extra parameter per nuisance covariance, i.e. one
# extra Jacobian column (d Sigma / d sigma_ef carries the covariance through every descendant of e and f, not a unit
# vector), the weight W, Gamma and the kept moments unchanged.
# What is a nuisance covariance (derived from the completed table, never guessed): a row `e ~~ f`, added by the engine
# (`user == 0`), fixed (`free == 0`), with exactly one end in F. A covariance fixed at 0 is NOT one: a variable of E
# that carries a statement is left out of the engine's pairing, so its covariances with F are omitted, i.e. fixed at 0
# in the model: a genuine restriction that stays a restricted moment (counted in df and in the traces), as lavaan
# treats it. The covariances among F are not nuisance either: they are not moments of the scaled statistic.
# When is it valid (the "nuisance-saturated recursive case"): the observed variables only, a recursive model, and the
# augmented model's maximum likelihood estimate of every nuisance covariance equals its sample value, so the engine's
# solution is the augmented ML estimate and the traces are those of the recast model. The last condition is checked
# numerically at the solution (the gradient of the discrepancy in the nuisance directions is zero), because what breaks
# it (an equality constraint tying a parameter of E, a restriction on the covariances of E that couples them to the
# nuisance ones) has no short syntactic test. Anything else is refused with `medfit_error_<estimator>_fixed_x`.

# The nuisance covariances of a fit as a data frame (lhs, rhs, value), NULL when there are none (every exogenous
# variable fixed, none fixed, or no auto covariance between a fixed and a free one).
.sem_nuisance_pairs <- function(partable, fixed_set) {
  if (!length(fixed_set)) {
    return(NULL)
  }
  pt <- partable
  hit <- pt$op == "~~" & pt$user == 0L & pt$free == 0L & pt$lhs != pt$rhs &
    xor(pt$lhs %in% fixed_set, pt$rhs %in% fixed_set)
  if (!any(hit)) {
    return(NULL)
  }
  data.frame(lhs = pt$lhs[hit], rhs = pt$rhs[hit], value = pt$ustart[hit], stringsAsFactors = FALSE)
}

# The RAM with one extra free covariance per nuisance pair, appended after the existing parameters (so the first `q`
# coordinates and the constraint rows keep their meaning). The fixed value of the entry becomes 0 in `s0`; the
# gradient map gets a column for each new entry, before the intercept columns (its column order is a, s, m).
.sem_nuisance_ram <- function(ram, pairs) {
  r <- nrow(pairs)
  nv <- ram$nv
  row <- match(pairs$lhs, ram$vars)
  col <- match(pairs$rhs, ram$vars)
  q0 <- ram$q
  n_fa <- length(ram$pos_a)
  n_fs <- length(ram$pos_s)
  n_fm <- length(ram$pos_m)
  out <- ram
  out$s0[cbind(row, col)] <- 0
  out$s0[cbind(col, row)] <- 0
  out$pos_s <- c(ram$pos_s, (col - 1L) * nv + row)
  out$pos_s2 <- c(ram$pos_s2, (row - 1L) * nv + col)
  out$k_s <- c(ram$k_s, q0 + seq_len(r))
  out$s_weight <- c(ram$s_weight, rep(2, r))
  out$q <- q0 + r
  out$par_names <- c(ram$par_names, paste0(".nuisance_", pairs$lhs, "_", pairs$rhs))
  gmap <- matrix(0, q0 + r, n_fa + n_fs + r + n_fm)
  gmap[seq_len(q0), seq_len(n_fa + n_fs)] <- ram$gmap[, seq_len(n_fa + n_fs), drop = FALSE]
  gmap[cbind(q0 + seq_len(r), n_fa + n_fs + seq_len(r))] <- 1
  gmap[seq_len(q0), n_fa + n_fs + r + seq_len(n_fm)] <- ram$gmap[, n_fa + n_fs + seq_len(n_fm), drop = FALSE]
  out$gmap <- gmap
  out
}

# Is the directed graph with edges `from[i] -> to[i]` free of cycles? A topological peel: repeatedly drop the nodes with
# no incoming edge from a remaining node.
.sem_acyclic <- function(from, to) {
  nodes <- unique(c(from, to))
  repeat {
    if (!length(nodes)) {
      return(TRUE)
    }
    live <- from %in% nodes & to %in% nodes
    sources <- nodes[!nodes %in% to[live]]
    if (!length(sources)) {
      return(FALSE)
    }
    nodes <- setdiff(nodes, sources)
  }
}

# The model of a fit, recursive and in observed variables only? From the RAM: no latent variable (every RAM variable is
# observed) and no directed cycle among the free and fixed nonzero path entries.
.sem_ram_recursive_observed <- function(ram) {
  if (ram$nv != length(ram$obs_idx)) {
    return(FALSE)
  }
  nv <- ram$nv
  pos <- union(ram$pos_a, which(ram$a0 != 0))
  .sem_acyclic(ram$vars[(pos - 1L) %/% nv + 1L], ram$vars[(pos - 1L) %% nv + 1L])
}

# The augmented problem of a fit with a partial `fixed_x` subset: the augmented RAM, the parameter vector (the
# estimates, then the sample covariances), the constraint rows rebuilt for it, and the largest scaled gradient of the
# discrepancy in the nuisance directions. NULL when there is nothing to augment. The caller decides what a failed check
# means.
.sem_nuisance_setup <- function(fit, smp) {
  ram <- fit@internals$ram
  fixed_set <- fit@internals$fixed_x
  pairs <- .sem_nuisance_pairs(fit@internals$partable, fixed_set)
  if (is.null(pairs)) {
    return(NULL)
  }
  aug <- .sem_nuisance_ram(ram, pairs)
  theta <- c(fit@theta, stats::setNames(pairs$value, aug$par_names[ram$q + seq_len(nrow(pairs))]))
  cons <- .sem_constraint_rows(fit@internals$constraints, aug)
  # the gradient at the augmented point, the stationarity certificate of the nuisance directions
  g <- .sem_grad(theta, aug, smp)
  u <- .sem_step_floor(aug, smp)
  g_nu <- (g * u)[ram$q + seq_len(nrow(pairs))]
  list(ram = aug, theta = theta, pairs = pairs, cons = cons, q0 = ram$q, grad_nu = max(abs(g_nu)))
}

# The model-based covariance (n^-1 times the projected inverse information) of the augmented parameters, the V_model of
# the augmented model. `information` is "expected" for the Satorra-Bentler family and the fit's own for MLR.
.sem_nuisance_vcov <- function(aug, smp, information) {
  q <- aug$ram$q
  .sem_vcov(aug$theta, aug$ram, smp, information, aug$cons, rep(-Inf, q), rep(Inf, q), "model")
}

# The largest scaled gradient of the discrepancy in the nuisance directions that still counts as stationary. At the
# solution it is zero to rounding (1e-16 in the checks) because the nuisance covariances are saturated; a constraint
# that ties a parameter of E, or a restriction coupling E to them, moves it far above.
.sem_nuisance_grad_tol <- 1e-6

# The free exogenous variables paired with a fixed one (the E ends of the nuisance pairs) whose mean is fixed at a value
# or tied by a constraint: a `~1` row with `free == 0`, or a label that a constraint or another row uses. The recast
# model of the oracle regresses such a variable on the fixed ones, so its intercept restricts the conditional mean given
# the fixed variables, whereas the engine's `~1` restricts the marginal mean; the two models differ whenever a fixed
# variable has a nonzero mean (pfx_mean_data() in the tests: MLR 0.882 against lavaan's 0.808, MLM 0.714 against
# 0.793). The stationarity certificate does not see it (the means do not enter the nuisance directions), so this is a
# structural test. A free, unshared mean, written or not, is not a restriction and does not refuse.
.sem_nuisance_restricted_mean <- function(fit, pairs) {
  pt <- fit@internals$partable
  paired <- setdiff(unique(c(pairs$lhs, pairs$rhs)), fit@internals$fixed_x)
  rows <- pt[pt$op == "~1" & pt$lhs %in% paired, , drop = FALSE]
  cons <- fit@internals$constraints
  used <- if (!is.null(cons) && nrow(cons)) {
    unlist(lapply(c(cons$lhs, cons$rhs), function(e) tryCatch(all.vars(str2lang(e)), error = function(err) e)))
  }
  labels <- pt$label[nzchar(pt$label)]
  tied <- nzchar(rows$label) & (rows$label %in% used | vapply(rows$label, function(l) sum(labels == l) > 1L, NA))
  rows$lhs[rows$free == 0L | tied]
}

# Why a fit with nuisance covariances is outside the nuisance-saturated recursive case, or NULL when it is inside. A
# short phrase for a message: a latent variable or a directed cycle, a fixed or constrained mean of a free exogenous
# variable that is paired with a fixed one, or nuisance covariances whose sample values are not the maximum likelihood
# estimate of the augmented model (the gradient check).
.sem_nuisance_refusal <- function(fit, aug) {
  if (!.sem_ram_recursive_observed(fit@internals$ram)) {
    return(paste0("the model is not an observed-variable recursive model (a latent variable or a nonrecursive path ",
                  "is present), the only shape where the scaled statistic accounts for the estimated covariances of ",
                  "the fixed and the free variables"))
  }
  restricted <- .sem_nuisance_restricted_mean(fit, aug$pairs)
  if (length(restricted)) {
    return(paste0("the mean of ", paste(restricted, collapse = ", "), " (a free exogenous variable whose covariance ",
                  "with a fixed variable is estimated) is fixed or constrained, a restriction on its marginal mean ",
                  "that the conditional-mean model of the fixed and the free variables does not impose"))
  }
  if (!is.finite(aug$grad_nu) || aug$grad_nu > .sem_nuisance_grad_tol) {
    return(paste0("the covariances of the fixed and the free variables are not at their sample values at the ",
                  "maximum likelihood solution of the model that estimates them (a constraint or restriction ties a ",
                  "parameter of the free exogenous variables)"))
  }
  NULL
}

# The augmented problem for a record, NULL when the fit has no nuisance covariance (the record then runs as it always
# did), or, for "MLR" only, `list(unsupported = <reason>)` when the fit is outside the nuisance-saturated recursive
# case: MLR has returned a fit there since 0.21.0, so the record reports the scaled statistic as NA with one classed
# warning (`.sem_mlr_warn_fixed_x()`) instead of an error. "MLM", "MLMV" and "MLMVS" never accepted a partial subset
# and refuse with `medfit_error_<estimator>_fixed_x`.
.sem_nuisance_prepare <- function(fit, smp, estimator) {
  aug <- .sem_nuisance_setup(fit, smp)
  if (is.null(aug)) {
    return(NULL)
  }
  why <- .sem_nuisance_refusal(fit, aug)
  if (is.null(why)) {
    return(aug)
  }
  if (identical(estimator, "MLR")) {
    return(list(unsupported = why))
  }
  abort <- switch(estimator, MLM = .sem_mlm_abort, MLMV = .sem_mlmv_abort, MLMVS = .sem_mlmvs_abort)
  abort(paste0("estimator = \"", estimator, "\" is not defined when `fixed_x` fixes only some of the exogenous ",
               "observed variables (", paste(fit@internals$fixed_x, collapse = ", "), " fixed): ", why, ". Use ",
               "`fixed_x = TRUE`, `fixed_x = FALSE` or a vector naming every exogenous variable, or ",
               "`estimator = \"ML\"`"), "fixed_x")
}

# The classed warning of an MLR fit whose scaled statistic is reported as NA because `fixed_x` fixes a subset and the
# fit is outside the nuisance-saturated recursive case (`medfit_warning_mlr_fixed_x`, parent `medfit_warning_mlr`).
.sem_mlr_warn_fixed_x <- function(why) {
  rlang::warn(
    paste0("estimator = \"MLR\": the scaled statistic is not defined for this fit and is reported as NA ",
           "(chisq_scaled, scaling_factor, p_value_scaled): `fixed_x` fixes only some of the exogenous observed ",
           "variables and ", why, ". The plain chi-square, the estimates and the standard errors are unchanged."),
    class = c("medfit_warning_mlr_fixed_x", "medfit_warning_mlr")
  )
}
