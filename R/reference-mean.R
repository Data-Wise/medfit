# The mediator's mean at no treatment, E[M | X = 0], for InteractionMediationData.
#
# The extractors, the delta-method gradients (R/effect-se.R) and mediator_reference_mean() all use the definition in
# `.reference_mean()`, so that the accessor cannot differ from medfit's own NDE.


#' Weights and constant of the mediator's mean at no treatment
#'
#' @param intercept Does the mediator model have an intercept (alias `b0`)?
#' @param means Covariate means, named by coefficient without the `m_` prefix.
#' @param offset Mean offset of the mediator model.
#' @return List with `weights`, named as in `@estimates`, and `constant`.
#' @keywords internal
#' @noRd
.reference_mean <- function(intercept, means = numeric(0), offset = 0) {
  weights <- c(if (intercept) 1, unname(means))
  names(weights) <- c(if (intercept) "b0", paste0("m_", names(means), recycle0 = TRUE))
  if (length(weights) == 0L) weights <- stats::setNames(numeric(0), character(0))
  list(weights = weights, constant = as.numeric(offset))
}


# E[M | X = 0] at the named coefficients `est`; a missing name is an error.
.reference_mean_value <- function(ref, est) {
  value <- ref$constant
  for (nm in names(ref$weights)) value <- value + ref$weights[[nm]] * est[[nm]]
  value
}


#' Does a reference mean give the object's own INTref?
#'
#' The tolerance is relative to `theta3` times the size of the terms, so that a large direct effect or an outcome in
#' tiny units does not hide a mismatch. The second part is the rounding of an INTref computed as NDE - CDE.
#'
#' @param ref Result of `.reference_mean()`.
#' @param x An InteractionMediationData object.
#' @return `TRUE`, `FALSE`, or `NA` when a number is missing.
#' @keywords internal
#' @noRd
.reference_mean_fits <- function(ref, x) {
  size <- sum(abs(c(ref$constant, ref$weights * x@estimates[names(ref$weights)], x@m_star)))
  tol <- 1e-8 * abs(x@interaction) * size + 64 * .Machine$double.eps * (abs(x@cde) + abs(x@nde))
  gap <- x@interaction * (.reference_mean_value(ref, x@estimates) - x@m_star) - x@int_ref
  abs(gap) <= tol
}


#' Record the reference mean of a fit on its data
#'
#' Always called, so that a record from an earlier extraction whose `@data` is reused is replaced or cleared.
#'
#' @param data Data frame that becomes `@data`, or `NULL`.
#' @param ref Result of `.reference_mean()`, or `NULL` where the NDE is not
#'   `c_prime + theta3 * E[M | X = 0]` or `@vcov` does not belong to `@estimates`.
#' @return `data`.
#' @keywords internal
#' @noRd
.store_reference_mean <- function(data, ref) {
  if (!is.null(data)) attr(data, "medfit_reference_mean") <- ref
  data
}


#' Mean of the Mediator at No Treatment, as Weights on the Estimates
#'
#' @description
#' For a linear [InteractionMediationData] fit, the natural direct effect and
#' the total effect need the mean of the mediator at treatment 0,
#' \eqn{m_{ref} = E[M \mid X = 0, \bar c]}{m_ref = E[M | X = 0, cbar]}. This
#' function returns it as weights on named elements of `@estimates` plus a
#' constant. With the weights, a package that draws the coefficients from
#' `@estimates` and `@vcov` can compute the effects from each draw, so that the
#' uncertainty of \eqn{m_{ref}}{m_ref} and its covariance with the other
#' coefficients are kept.
#'
#' @details
#' With `est` the vector `object@estimates` and `ref` the returned list:
#'
#' ```
#' m_ref <- sum(ref$weights * est[names(ref$weights)]) + ref$constant
#' nde   <- est[["c_prime"]] + est[["theta3"]] * m_ref
#' total <- nde + est[["a"]] * (est[["b"]] + est[["theta3"]])
#' ```
#'
#' The effects are for the treatment contrast 0 to 1, whatever the coding of
#' the treatment. The weight of the intercept (`b0`) is 1, and the weight of a
#' covariate coefficient (`m_<name>`) is the covariate value that the fit's
#' natural direct effect uses: its mean (case-weighted in a weighted fit), or
#' the `c_cond` value given to `engine = "regmedint"`. A treatment-by-covariate
#' term written in the formula of an `lm()` or `glm()` mediator model takes its
#' value at no treatment; a product computed as a data column is a covariate
#' like any other.
#'
#' The weights are fixed numbers: draws with them treat the covariate means and
#' the mean offset as known, as medfit's standard errors do by default. The
#' variance that `options(medfit.covariate_mean_variance = TRUE)` adds is not
#' included.
#'
#' `m_star` has no part in the result. It moves the controlled direct effect
#' (CDE) and the reference interaction (INTref) by opposite amounts, so their
#' sum, the natural direct effect, and the total effect do not depend on it.
#'
#' @param object An [InteractionMediationData] object.
#' @return A list with
#'   - `weights`: named numeric vector. Each name occurs exactly once in
#'     `names(object@estimates)` and in both dimnames of `object@vcov`. It is
#'     empty when the mediator model has no intercept and no covariates.
#'   - `constant`: one number, the mean offset of the mediator model (0 without
#'     an offset).
#'
#'   Or `NULL`, never a guess, when the formulas above do not hold or cannot be
#'   checked:
#'   - the mediator or outcome model is not linear, such as a logistic outcome
#'     with `engine = "regmedint"` or an ordered outcome in lavaan;
#'   - the object was extracted with `standardized = TRUE`, where `@vcov` is the
#'     covariance of the unstandardized estimates;
#'   - a name would occur twice, such as a lavaan label `b0` shared by the
#'     mediator intercept and another parameter;
#'   - the object does not hold the values: `@data` was removed or replaced,
#'     the lavaan model was fitted to summary statistics, the object was built
#'     by hand or by medfit 0.28.0 or earlier, or its estimates were changed so
#'     that they no longer give its `nde` and `total_effect`.
#' @seealso [nde()], [te()], [InteractionMediationData], and [joint_effects()]
#'   for several mediators.
#' @examples
#' fit <- fit_mediation(
#'   outcome_int ~ treatment * mediator1 + covariate1,
#'   mediator1 ~ treatment + covariate1,
#'   data = mediation_demo, treatment = "treatment", mediator = "mediator1"
#' )
#' ref <- mediator_reference_mean(fit)
#' ref
#'
#' # The natural direct effect from the coefficients
#' est <- fit@estimates
#' m_ref <- sum(ref$weights * est[names(ref$weights)]) + ref$constant
#' est[["c_prime"]] + est[["theta3"]] * m_ref
#' nde(fit)
#'
#' # An interval from draws of all coefficients together. bootstrap_mediation()
#' # draws on the scale of the standard errors, which MASS::mvrnorm() on
#' # `fit@vcov` itself does not: small variances can then be lost in rounding
#' nde_of <- function(theta) {
#'   m_ref <- sum(ref$weights * theta[names(ref$weights)]) + ref$constant
#'   theta[["c_prime"]] + theta[["theta3"]] * m_ref
#' }
#' bootstrap_mediation(nde_of, method = "parametric", mediation_data = fit,
#'                     n_boot = 2000, seed = 1)
#' @export
mediator_reference_mean <- function(object) {
  if (!S7::S7_inherits(object, InteractionMediationData)) {
    stop("`object` must be an InteractionMediationData object.", call. = FALSE)
  }
  ref <- attr(object@data, "medfit_reference_mean", exact = TRUE)
  if (is.null(ref)) return(NULL)

  est <- object@estimates
  used <- c("a", "b", "c_prime", "theta3", names(ref$weights))
  once <- function(nms) all(vapply(used, function(nm) sum(nms == nm, na.rm = TRUE) == 1L, logical(1)))
  if (!once(names(est)) || !once(rownames(object@vcov)) || !once(colnames(object@vcov))) return(NULL)

  # The record belongs to the fit; pooled or edited estimates have other effects. Rounding is relative to the largest
  # term of the sums, not to 1: the outcome can have any scale.
  t3 <- est[["theta3"]]
  same <- function(value, stored, terms) isTRUE(abs(value - stored) <= 1e-8 * max(abs(terms)))
  direct <- est[["c_prime"]] + t3 * .reference_mean_value(ref, est)
  indirect <- est[["a"]] * c(est[["b"]], t3)
  terms <- c(est[["c_prime"]], t3 * c(object@m_star, ref$constant, ref$weights * est[names(ref$weights)]))
  # INTref as well: next to a large c_prime, a small theta3 hides another mean in the NDE.
  if (!isTRUE(.reference_mean_fits(ref, object)) || !same(direct, object@nde, terms) ||
        !same(direct + sum(indirect), object@total_effect, c(terms, indirect))) {
    return(NULL)
  }
  ref
}
