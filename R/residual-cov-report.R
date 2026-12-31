# What users are told about the residual covariances of parallel mediators, read from the `residual_cov` record.
#
# Spec: planning/specs/SPEC-parallel-residual-covariance-2026-12-30.md, rules R1, R9, R10 and R14. A message never
# offers a value of `residual_cov` that would stop.


# After an extraction: at most one message about the pairs estimated without being stated, and at most one warning
# about those set to 0 because they cannot be computed. A fully stated fit says nothing.
.signal_residual_cov <- function(x) {
  record <- .residual_cov_of(x)
  if (is.null(record)) return(invisible(NULL))
  pairs <- record$pairs
  estimated <- !pairs$stated & pairs$status == "estimated"
  refused <- !pairs$stated & pairs$status == "not_computed"
  if (any(estimated)) {
    rlang::inform(.residual_cov_note(record, estimated, S7::S7_inherits(x, JointMediationData)),
                  class = "medfit_message_residual_cov_estimated")
  }
  if (any(refused)) {
    rlang::warn(.residual_cov_warning(record, refused), class = "medfit_warning_residual_cov_not_computed")
  }
  invisible(NULL)
}


# The note for the pairs in `open`: estimated, not stated. A product model (`joint`) takes no zero yet.
.residual_cov_note <- function(record, open, joint) {
  pairs <- record$pairs
  one <- sum(open) == 1L
  what <- if (one) {
    paste("Residual covariance of", .pair_names(pairs[open, ]))
  } else if (all(open)) {
    sprintf("Residual covariances of %d pairs of mediators", sum(open))
  } else {
    sprintf("Residual covariances of %d pairs of mediators (%s)", sum(open), .pair_names(pairs[open, ]))
  }
  text <- sprintf(
    "%s not stated: estimated (%s). SEM text (lavaan, fit_sem()) that omits %s assumes 0.",
    what, .note_correlation(pairs[open, ]), if (one) "it" else "them"
  )
  # With a pair that cannot be computed, no list of estimates runs: the warning says what can be stated
  if (!any(pairs$status == "not_computed")) {
    lead <- if (one) " To state it: residual_cov = " else " To state them: residual_cov = "
    estimate <- .residual_cov_value(pairs, "estimated")
    # zeros for some pairs beside stated estimates stop, so zero is offered only when nothing is stated
    text <- paste0(text, lead, if (joint || any(pairs$stated)) {
      paste0(estimate, ".")
    } else {
      paste0(estimate, " (estimate) or ", .residual_cov_value(pairs, "zero"), " (zero).")
    })
  }
  # fit_sem() is named only where it can fit the models: linear regressions and names that SEM text holds
  if (!joint && isFALSE(record$same_design) && record$se_label == "n - p" &&
        all(grepl(.sem_name_re, c(pairs$m1, pairs$m2)))) {
    text <- paste0(text, "\nEach equation was fitted separately; fit_sem() fits them together and can give other ",
                   "estimates.")
  }
  text
}


# The warning for the pairs in `open`: not stated and not computed, so 0
.residual_cov_warning <- function(record, open) {
  pairs <- record$pairs
  one <- sum(open) == 1L
  what <- if (one) {
    paste("Residual covariance of", .pair_names(pairs[open, ]))
  } else {
    sprintf("Residual covariances of %d pairs of mediators (%s)", sum(open), .pair_names(pairs[open, ]))
  }
  text <- sprintf(
    paste0("%s not stated and not computed: set to 0, because %s. Standard errors of the total indirect effect, the ",
           "total effect and contrasts depend on %s."),
    what, paste(unique(pairs$reason[open]), collapse = "; "), if (one) "this zero" else "these zeros"
  )
  zero <- .residual_cov_value(pairs, "zero")
  if (any(pairs$status == "estimated")) {
    paste0(text, " Only all covariances set to 0 can be stated for these fits: residual_cov = ", zero,
           ". That changes the result, because the covariances estimated here are then 0 too.")
  } else {
    paste0(text, if (nrow(pairs) == 1L) " To state it: residual_cov = " else " To state them: residual_cov = ", zero,
           ".")
  }
}


# `residual_cov` giving every pair the status: one formula, or a list() of them
.residual_cov_value <- function(pairs, status) {
  lines <- .format_residual_cov(data.frame(m1 = pairs$m1, m2 = pairs$m2, status = status, value = NA_real_))
  if (length(lines) == 1L) lines else paste0("list(", paste(lines, collapse = ", "), ")")
}


# "M1 and M2", or "M1 and M3, M2 and M3"
.pair_names <- function(pairs) paste(pairs$m1, "and", pairs$m2, collapse = ", ")


# The largest correlation used, by absolute value; no row when every pair has a mediator without residual variance
.largest_correlation <- function(pairs) pairs[which.max(abs(pairs$correlation)), ]


.note_correlation <- function(pairs) {
  top <- .largest_correlation(pairs)
  if (nrow(top) == 0L) return("no correlation: a residual variance is 0")
  if (nrow(pairs) == 1L) return(sprintf("residual correlation %.2f", top$correlation))
  sprintf("largest residual correlation in absolute value %.2f, %s", top$correlation, .pair_names(top))
}
