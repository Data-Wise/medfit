# The covariance between separately fitted equations of parallel mediators.
#
# Spec: planning/specs/SPEC-parallel-residual-covariance-2026-12-30.md, rules R8 and R9. Mediators with correlated
# residuals have correlated `a` paths, also when each equation is fitted alone. extract_mediation() does not use this
# yet (`mediator_cov = FALSE` in .extract_parallel_mediation_lm()).


#' Residual covariance of each pair of mediator models, and the covariance of their coefficients
#'
#' For the design matrices \eqn{D_j}{Dj}, the residuals \eqn{e_j}{ej} and the numbers of coefficients
#' \eqn{p_j}{pj}, the residual covariance is \eqn{S_{jl} = e_j'e_l / \sqrt{(n - p_j)(n - p_l)}}{S = ej'el /
#' sqrt((n - pj)(n - pl))}, and the block of the coefficients is \eqn{S_{jl} (D_j'D_j)^{-1} D_j'D_l
#' (D_l'D_l)^{-1}}{S (Dj'Dj)^-1 Dj'Dl (Dl'Dl)^-1}. With j = l this is `vcov()` of the model. Weights that vary,
#' robust or other covariance functions, models that are not linear regressions, and models of different rows have no
#' such block: `reason` says why.
#'
#' @param med_models List of mediator models.
#' @param model_y Outcome model. It has every mediator, so it shows when two mediator models have their rows in
#'   different orders.
#' @param vcov_fun Covariance function of the single models.
#' @return Named list with one element per pair (`"1,2"`, `"1,3"`, ...): `reason` (`NULL` when computed), `covariance`
#'   and `correlation` of the residuals, and `block`, coefficients of the first model by those of the second; `NA` for
#'   a coefficient that `lm()` dropped.
#' @noRd
.mediator_residual_cov <- function(med_models, model_y, vcov_fun = stats::vcov) {
  pairs <- utils::combn(length(med_models), 2L, simplify = FALSE)
  names(pairs) <- vapply(pairs, paste, "", collapse = ",")
  own <- lapply(med_models, .no_cross_term)
  parts <- lapply(seq_along(med_models), function(j) if (is.null(own[[j]])) .ols_parts(med_models[[j]]))
  lapply(pairs, function(p) {
    reason <- if (!identical(vcov_fun, stats::vcov)) {
      "the standard errors come from a covariance function other than vcov(), which gives each model alone"
    } else {
      c(own[[p[1L]]], own[[p[2L]]])[1L]
    }
    if (is.null(reason) && !.same_rows(med_models[[p[1L]]], med_models[[p[2L]]], model_y)) {
      reason <- "the mediator models were fitted to different rows, or to rows in a different order"
    }
    if (!is.null(reason)) {
      return(list(reason = reason, covariance = NA_real_, correlation = NA_real_, block = NULL))
    }
    one <- parts[[p[1L]]]
    two <- parts[[p[2L]]]
    cross <- sum(one$r * two$r)
    covariance <- cross / sqrt(one$df * two$df)
    list(reason = NULL, covariance = covariance, correlation = cross / sqrt(sum(one$r^2) * sum(two$r^2)),
         block = covariance * tcrossprod(one$h, two$h))
  })
}


# Why one mediator model alone rules out the covariance with others, or NULL
.no_cross_term <- function(model) {
  plain <- class(model)[1L] %in% c("lm", "aov") || identical(class(model), c("glm", "lm"))
  fam <- if (plain) stats::family(model)
  if (!plain || fam$family != "gaussian" || fam$link != "identity") {
    return(sprintf("the model for '%s' is not a linear regression", .get_response_var(model)))
  }
  w <- .prior_weights(model)
  if (!is.null(w) && any(w != w[1L])) return(sprintf("the model for '%s' has weights", .get_response_var(model)))
  if (model$df.residual < 1L) {
    return(sprintf("the model for '%s' has no residual degrees of freedom", .get_response_var(model)))
  }
  NULL
}


# A glm's `weights` are its working weights. NULL: not weighted.
.prior_weights <- function(model) if (inherits(model, "glm")) model[["prior.weights"]] else model[["weights"]]


# Residuals `r` on the scale of the response, their degrees of freedom, and h = (D'D)^-1 D' from the QR decomposition
# of the fit: a product with the inverse loses too many digits for nearly dependent covariates, such as a raw year and
# its square. The stored residuals cover the fitted rows only; residuals() pads them under na.exclude.
.ols_parts <- function(model) {
  kept <- seq_len(model$rank)
  names <- names(stats::coef(model))
  h <- matrix(NA_real_, length(names), length(model$residuals), dimnames = list(names, NULL))
  h[model$qr$pivot[kept], ] <- backsolve(qr.R(model$qr)[kept, kept, drop = FALSE],
                                         t(qr.Q(model$qr)[, kept, drop = FALSE]))
  # The decomposition is that of sqrt(w) D, with one weight for all rows
  w <- .prior_weights(model)
  if (!is.null(w)) h <- h * sqrt(w[1L])
  list(h = h, r = unname(model$residuals), df = model$df.residual)
}


#' Do two mediator models have the same rows, in the same order?
#'
#' Read from the values, because row names are lost when a table is reordered or filtered. A variable that the models
#' share must agree. The outcome model has both mediators, so it can show a different order that the mediator models do
#' not: each must agree with it, by position or by row name. Rows that only the outcome model lacks do not matter.
#'
#' @param one,two Mediator models.
#' @param model_y Outcome model.
#' @return `TRUE` or `FALSE`.
#' @noRd
.same_rows <- function(one, two, model_y) {
  frames <- lapply(list(one, two), stats::model.frame)
  y <- stats::model.frame(model_y)
  agree <- function(a, b) is.null(.joint_shared_value_clash(list(a, b), c("a", "b")))
  if (nrow(frames[[1L]]) != nrow(frames[[2L]]) || !agree(frames[[1L]], frames[[2L]])) return(FALSE)
  # A computed term, such as poly(C, 2), depends on the other rows of its model, which need not be those of `model_y`
  frames <- lapply(frames, function(f) {
    f[unique(c(1L, which(names(f) %in% all.vars(attr(stats::terms(f), "variables")))))]
  })
  by_position <- vapply(frames, function(f) nrow(f) == nrow(y) && names(f)[1L] %in% names(y) && agree(f, y), NA)
  by_name <- vapply(frames, function(f) {
    at <- match(rownames(y), rownames(f))
    hit <- !is.na(at)
    any(hit) && agree(f[at[hit], , drop = FALSE], y[hit, , drop = FALSE])
  }, NA)
  all(by_position) || (identical(rownames(frames[[1L]]), rownames(frames[[2L]])) && all(by_position | by_name))
}


# Write the blocks into the covariance matrix of all coefficients, whose rows are named prefix + coefficient
.add_mediator_blocks <- function(v, pairs, prefixes) {
  for (key in names(pairs)) {
    block <- pairs[[key]]$block
    if (is.null(block)) next
    p <- as.integer(strsplit(key, ",", fixed = TRUE)[[1L]])
    rows <- match(paste0(prefixes[p[1L]], rownames(block)), rownames(v))
    cols <- match(paste0(prefixes[p[2L]], colnames(block)), rownames(v))
    v[rows, cols] <- block
    v[cols, rows] <- t(block)
  }
  v
}
