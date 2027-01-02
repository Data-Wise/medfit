# Where each residual variance and covariance of a fitted SEM is in its extract: the `residual_params` property. The
# meaning of the columns is in ?extract_mediation, "Where the residual variances are".


# The rows of the table, in order: each mediator, the outcome, each pair of mediators (the order of
# `residual_cov$pairs`), and each mediator with the outcome
.residual_param_rows <- function(mediators, outcome) {
  vars <- c(mediators, outcome)
  pairs <- if (length(mediators) > 1L) utils::combn(mediators, 2L)
  data.frame(lhs = c(vars, pairs[1L, ], mediators), rhs = c(vars, pairs[2L, ], rep(outcome, length(mediators))))
}


# The record. `acc` is the accessor list (R/extract-sem.R) and `param_table` the worker's own table, which `sigma_*`
# is read from too. `position` is an entry of acc$coef(), which every worker puts first in `@estimates`.
.sem_residual_params <- function(acc, param_table, mediators, treatment, outcome, standardized = FALSE) {
  rows <- .residual_param_rows(mediators, outcome)
  # a pair can be written in either order
  find <- function(x) {
    written <- paste(x$lhs, x$op, x$rhs)
    at <- match(paste(rows$lhs, "~~", rows$rhs), written)
    ifelse(is.na(at), match(paste(rows$rhs, "~~", rows$lhs), written), at)
  }
  tab <- acc$pair_table()
  # paths found by the labels a, b and cp: the names given for the variables need not be in the model
  if (!all(c(mediators, outcome) %in% c(tab$lhs, tab$rhs))) return(NULL)
  tab$position <- acc$position()
  tab <- tab[tab$level == 1L & tab$op %in% c("~", "=~", "~~") & nzchar(tab$rhs), ]
  row <- tab[find(tab), ]
  absent <- is.na(row$lhs)

  # a bound is active within 1e-5 of the spread of the variables, because a solver stops that close
  on_bound <- FALSE
  if (any(is.finite(c(row$lower, row$upper)))) {
    spread <- acc$spread()
    scale <- pmax(abs(row$fit), sqrt(abs(spread[rows$lhs] * spread[rows$rhs])), na.rm = TRUE)
    on_bound <- pmin(abs(row$fit - row$lower), abs(row$fit - row$upper), na.rm = TRUE) <= 1e-5 * scale
  }
  status <- rep("free", nrow(rows))
  status[which(on_bound)] <- "bound"
  status[which(row$held)] <- "constrained"
  status[which(absent | row$free == 0L | row$lower == row$upper)] <- "fixed"
  status[which(row$derived)] <- "derived"

  column <- if (standardized) "est.std" else "est"
  value <- param_table[[column]][find(param_table)]
  value[absent] <- 0
  vars <- c(mediators, outcome)
  causes <- .sem_latent_causes(tab, mediators, treatment, outcome)
  list(standardized = standardized, table = data.frame(
    rows, position = as.integer(row$position), status = status, tied = row$tied %in% TRUE,
    latent = .sem_latent_adds(tab, vars, causes)[cbind(rows$lhs, rows$rhs)], value = value
  ))
}


# For each pair of `vars` (and each with itself): can the latent variables `causes` add to the residual covariance?
# TRUE also where what they add cancels.
.sem_latent_adds <- function(tab, vars, causes) {
  if (!length(causes)) return(matrix(FALSE, length(vars), length(vars), dimnames = list(vars, vars)))
  inside <- c(vars, causes)
  loading <- tab$op == "=~"
  tab[loading, c("lhs", "rhs")] <- tab[loading, c("rhs", "lhs")]
  own <- tab$lhs %in% vars & tab$rhs %in% vars
  tab <- tab[tab$lhs %in% inside & tab$rhs %in% inside & !own & (tab$op == "~~" | tab$rhs %in% causes), ]
  # 1 for each row that is there: sums of positive terms do not cancel
  .sem_residual_sums(tab, as.numeric(!(tab$held & tab$est == 0)), inside)$cov > 0
}


# The record for an extract that builds `@estimates` itself: `source` is the entry of coef() that each estimate was
# read from, NA for a path that the model does not have
.residual_params_at <- function(record, source) {
  if (is.null(record)) return(NULL)
  record$table$position <- match(record$table$position, source, incomparables = NA)
  record
}


# The record on an object; NULL when there is none, also for an object saved without the property (medfit <= 0.31.0)
.residual_params_of <- function(x) if (S7::prop_exists(x, "residual_params")) x@residual_params


# NULL, or the message of the first problem of a record
.validate_residual_params <- function(record, mediators, outcome, estimates) {
  # an outcome that is not one name has its own message
  if (is.null(record) || length(outcome) != 1L) return(NULL)
  tab <- record$table
  types <- list(lhs = is.character, rhs = is.character, position = is.integer, status = is.character,
                tied = is.logical, latent = is.logical, value = is.numeric)
  typed <- function(name) types[[name]](tab[[name]]) && is.null(dim(tab[[name]]))
  if (!is.logical(record$standardized) || length(record$standardized) != 1L || is.na(record$standardized) ||
        !is.data.frame(tab) || !all(vapply(names(types), typed, logical(1)))) {
    return(paste0("residual_params must be NULL or a list of `standardized` (TRUE or FALSE) and `table`, a data frame ",
                  "of ", paste(names(types), collapse = ", "), "."))
  }
  if (!all(tab$status %in% c("free", "fixed", "constrained", "bound", "derived")) || anyNA(c(tab$tied, tab$latent))) {
    return("residual_params$table has a `status` that is not known, or NA in `tied` or `latent`.")
  }
  rows <- .residual_param_rows(mediators, outcome)
  if (!identical(tab$lhs, rows$lhs) || !identical(tab$rhs, rows$rhs)) {
    return(paste("residual_params$table must have one row for each mediator, the outcome, each pair of mediators and",
                 "each mediator with the outcome, in this order."))
  }
  if (!all(tab$position %in% c(NA, seq_along(estimates)))) {
    return("residual_params$table$position must be entries of `estimates`, or NA.")
  }
  NULL
}
