# The settings registry behind the `Settings:` table of summary() and print(settings = "all") for SEMFit, the one-line
# `Differs from lavaan` note of print(settings = "auto"), and the `Largest difference from lavaan` note (D5, D6;
# planning/BRAINSTORM-print-summary-settings-2026-12-11.md). Everything here is a pure function of the fitted object:
# no lavaan call and no refit at print time. The lavaan column is static, tied to the lavaan versions it was probed
# against, and checked against `lavaan::lavInspect(fit, "options")` by tests/testthat/test-sem-settings-lavaan-probe.R.
#
# One row per setting, in severity order. The "largest difference" is the first differing row by rank, the lowest rank
# number; the two rows of rank 3 (std. errors and information) tie, and the first row wins a tie. The order is a design
# choice, not a measurement: what changes reported inference comes first (estimator, test statistic, standard errors),
# then what changes likelihood-based quantities or the sample.

# Row order and severity rank.
.sem_settings_ids <- c("estimator", "test statistic", "std. errors", "information", "fixed_x", "mean structure",
                       "missing data", "logLik basis")
.sem_settings_rank <- c(1L, 2L, 3L, 3L, 4L, 5L, 6L, 7L)

# The values of the `settings` argument. Documented once: "auto" is the note without the table for print() (one line,
# only when a setting differs) and the table plus the note for summary(); "all" is the table plus the note for both;
# "none" is the text from before the registry, byte for byte.
.sem_settings_choices <- c("auto", "all", "none")

# What an unset argument and an unset `options(medfit.show_settings)` resolve to. Decision B5 (2026-12-11): a default
# medfit fit differs from lavaan's defaults in every measured case (information, mean structure; see the PR), so
# print() stays quiet by default and "auto" for print() is opt-in; summary() keeps the table and the note. To switch
# print() to the note by default change `.sem_settings_print_default` to "auto"; nothing else depends on it.
.sem_settings_print_default <- "none"
.sem_settings_summary_default <- "auto"

# Resolve the `settings` argument. An argument left at its default vector, or one equal to nothing, falls back to
# `options(medfit.show_settings)`, then to the per-method default above. A supplied value must be one of the choices.
.sem_settings_mode <- function(settings, kind = c("print", "summary")) {
  kind <- match.arg(kind)
  from_option <- identical(settings, .sem_settings_choices)
  if (from_option) {
    settings <- getOption("medfit.show_settings")
    if (is.null(settings)) {
      return(if (kind == "print") .sem_settings_print_default else .sem_settings_summary_default)
    }
  }
  checkmate::assert_choice(settings, .sem_settings_choices,
                           .var.name = if (from_option) "options(medfit.show_settings)" else "settings")
  settings
}

# What lavaan resolves to for each estimator argument on complete data (lavaan 0.6-x and 0.7: `test` is the scaled
# test, `se` the standard-error method, `information` the one the standard errors use). The probe test reads these
# from lavaan itself.
.sem_lavaan_estimator_options <- function() {
  list(
    ML = c(test = "standard", se = "standard", information = "expected"),
    MLR = c(test = "yuan.bentler.mplus", se = "robust.huber.white", information = "observed"),
    MLM = c(test = "satorra.bentler", se = "robust.sem", information = "expected"),
    MLMV = c(test = "scaled.shifted", se = "robust.sem", information = "expected"),
    MLMVS = c(test = "mean.var.adjusted", se = "robust.sem", information = "expected"),
    MLF = c(test = "standard", se = "standard", information = "first.order")
  )
}

# Features of the fit that decide lavaan's defaults for the same model. Read from the object only; a hand-built
# object without engine records resolves as a plain single-level listwise fit.
.sem_settings_features <- function(x) {
  ram <- x@internals$ram
  fiml <- .sem_fiml_is(x)
  # The model as written, not the completed table (which also holds the intercepts and variances the engine adds).
  # lavaan fixes the exogenous observed variables (`fixed.x = TRUE`) except those the syntax names in a `~~` statement
  # or on the left of `~1`, which it frees (the same rule as the 0.15.0 `fixed_x` default). A hand-built object whose
  # syntax does not parse falls back to its table.
  p <- tryCatch(.sem_parse(paste(x@model, collapse = "\n"))$parameters, error = function(e) NULL)
  written <- !is.null(p) && any(p$op == "~1")
  if (is.null(p)) p <- x@table
  ov_x <- tryCatch(.sem_roles(p)$ov_x, error = function(e) character())
  named <- unique(c(p$lhs[p$op == "~~"], p$rhs[p$op == "~~"], p$lhs[p$op == "~1"]))
  ov_x <- setdiff(ov_x, named)
  list(
    twolevel = isTRUE(ram$twolevel), fiml = fiml, weighted = !is.null(x@internals$weights),
    has_mean = fiml || isTRUE(ram$has_mean), intercept_stmt = written,
    fixed_x = as.character(x@internals$fixed_x %||% character()), ov_x = as.character(ov_x),
    estimator = x@diagnostics$estimator %||% "ML", se_type = x@diagnostics$se_type %||% "model",
    information = x@information, test_na = !is.null(.sem_modeltest_reason(x))
  )
}

# lavaan's defaults for the same model, as keys comparable with `lavInspect(fit, "options")`: `lavaan::sem(model,
# data)` with no option set. `missing` stays listwise (a missing-data method is a choice, not part of the model), a
# `level:` model has observed information and a mean structure, a model that writes an intercept (`~1`) has one too,
# and `fixed.x` is TRUE, which fixes the exogenous observed variables.
.sem_lavaan_defaults <- function(f) {
  base <- .sem_lavaan_estimator_options()$ML
  list(
    estimator = "ML", test = unname(base["test"]), se = unname(base["se"]),
    information = if (f$twolevel) "observed" else unname(base["information"]),
    fixed_x = f$ov_x, meanstructure = f$twolevel || f$intercept_stmt, missing = "listwise"
  )
}

# What the fit used, in the same keys. A test statistic that is not reported (weights, FIML, two-level, an invalid
# global test) is "n/a".
.sem_settings_used <- function(f) {
  est_opts <- .sem_lavaan_estimator_options()[[f$estimator]]
  se <- switch(f$se_type, sandwich = "robust.huber.white", mlm = , mlmv = , mlmvs = "robust.sem", "standard")
  list(
    estimator = f$estimator,
    test = if (f$weighted || f$fiml || f$twolevel || f$test_na) "n/a" else unname(est_opts["test"]),
    se = se, information = if (identical(f$se_type, "firstorder")) "first.order" else f$information,
    fixed_x = f$fixed_x, meanstructure = f$has_mean, missing = if (f$fiml) "ml" else "listwise"
  )
}

.sem_settings_set_key <- function(v) paste(sort(unique(v), method = "radix"), collapse = ", ")
.sem_settings_set_label <- function(v) if (length(v)) paste(v, collapse = ", ") else "none"

.sem_settings_test_label <- function(key) {
  switch(key, standard = "standard", yuan.bentler.mplus = "Yuan-Bentler", satorra.bentler = "Satorra-Bentler",
         scaled.shifted = "scaled-shifted", mean.var.adjusted = "mean-var adjusted", key)
}

.sem_settings_se_label <- function(key, twolevel = FALSE) {
  switch(key, standard = "model-based",
         robust.huber.white = if (twolevel) "CR0 cluster-robust" else "sandwich (robust)",
         robust.sem = "robust (SB-type)", key)
}

.sem_settings_info_label <- function(key) if (identical(key, "first.order")) "first-order" else key

# The logLik basis: what the reported log likelihood is conditional on. `fixed` is the set held at its sample moments.
.sem_settings_loglik <- function(fixed, fiml = FALSE, weighted = FALSE) {
  if (weighted) return(list(key = "n/a", label = "n/a"))
  if (length(fixed)) {
    return(list(key = paste0("conditional on ", .sem_settings_set_key(fixed)),
                label = paste0("conditional on ", paste(fixed, collapse = ", "))))
  }
  list(key = "all variables", label = if (fiml) "all variables (FIML)" else "all variables")
}

# One sentence per setting on what the difference does to the numbers (no figures in it).
.sem_settings_effect <- function(setting, used_key, lavaan_key, est) {
  switch(
    setting,
    estimator = paste0("The point estimates are the maximum-likelihood estimates, but the standard errors and any ",
                       "scaled test follow estimator = \"", est, "\", as in lavaan with that estimator, not lavaan's ",
                       "default."),
    `test statistic` = if (identical(used_key, "n/a")) {
      "The model chi-square is not reported for this fit, so no p value or fit index from it is available."
    } else {
      "The model test statistic differs from lavaan's default, so the chi-square and its p value differ."
    },
    `std. errors` = paste0("The standard errors are computed differently from lavaan's default, so z values, p ",
                           "values and intervals differ; the estimates do not."),
    information = paste0("The information matrix behind the standard errors differs from lavaan's default, so ",
                         "standard errors differ slightly; the estimates do not."),
    fixed_x = paste0("The variables held at their sample moments differ from lavaan's default, so logLik, df and ",
                     "the model chi-square are not those of a default lavaan fit; the structural estimates are the ",
                     "same."),
    `mean structure` = if (identical(used_key, "yes")) {
      paste0("Intercepts are estimated here but not in lavaan's default, so logLik and df differ from a default ",
             "lavaan fit; the slopes are unchanged.")
    } else {
      paste0("Intercepts are not estimated here but are in lavaan's default, so logLik and df differ from a ",
             "default lavaan fit.")
    },
    `missing data` = paste0("Missing values are handled differently from lavaan's default (listwise deletion), so ",
                            "the estimation sample and the likelihood differ."),
    `logLik basis` = paste0("The log likelihood is computed on a different basis from lavaan's default, so logLik, ",
                            "AIC and BIC are not comparable with a default lavaan fit."),
    ""
  )
}

# The short note of the table. `same_est` is TRUE when the fit's value equals what lavaan gives for the same estimator
# (rows driven by the estimator only), so the note says where a difference from lavaan's default is lavaan's own
# estimator choice.
.sem_settings_note <- function(setting, differs, used_key, used_label, est, same_est) {
  if (!differs) return("-")
  if (identical(used_label, "n/a")) return("not reported")
  if (setting == "estimator") return(paste0("lavaan offers ", est))
  if (isTRUE(same_est)) return(paste0("= lavaan ", est))
  switch(setting, fixed_x = "fixed set differs", `mean structure` = if (identical(used_key, "yes")) {
    "intercepts estimated"
  } else {
    "no intercepts"
  }, `missing data` = "FIML vs listwise", `logLik basis` = "not comparable", "differs")
}

# The registry for one fit: a data frame with one row per setting in severity order. `used` and `lavaan` are the
# displayed values, `used_key` and `lavaan_key` the comparable keys, `differs` whether they differ.
.sem_settings_table <- function(x) {
  f <- .sem_settings_features(x)
  u <- .sem_settings_used(f)
  l <- .sem_lavaan_defaults(f)
  est_opts <- .sem_lavaan_estimator_options()[[f$estimator]]
  ul <- .sem_settings_loglik(f$fixed_x, f$fiml, f$weighted)
  ll <- .sem_settings_loglik(l$fixed_x)
  keys <- list(
    estimator = c(u$estimator, l$estimator),
    `test statistic` = c(u$test, l$test),
    `std. errors` = c(u$se, l$se),
    information = c(u$information, l$information),
    fixed_x = c(.sem_settings_set_key(u$fixed_x), .sem_settings_set_key(l$fixed_x)),
    `mean structure` = c(if (u$meanstructure) "yes" else "no", if (l$meanstructure) "yes" else "no"),
    `missing data` = c(u$missing, l$missing),
    `logLik basis` = c(ul$key, ll$key)
  )
  labels <- list(
    estimator = c(u$estimator, l$estimator),
    `test statistic` = c(.sem_settings_test_label(u$test), .sem_settings_test_label(l$test)),
    `std. errors` = c(.sem_settings_se_label(u$se, f$twolevel), .sem_settings_se_label(l$se)),
    information = c(.sem_settings_info_label(u$information), .sem_settings_info_label(l$information)),
    fixed_x = c(.sem_settings_set_label(u$fixed_x), .sem_settings_set_label(l$fixed_x)),
    `mean structure` = keys$`mean structure`,
    `missing data` = c(if (f$fiml) "FIML" else "listwise", "listwise"),
    `logLik basis` = c(ul$label, ll$label)
  )
  # what lavaan gives for the same estimator, for the three estimator-driven rows
  est_keys <- list(`test statistic` = unname(est_opts["test"]), `std. errors` = unname(est_opts["se"]),
                   information = unname(est_opts["information"]))
  out <- data.frame(setting = .sem_settings_ids, rank = .sem_settings_rank, stringsAsFactors = FALSE)
  out$used <- vapply(labels, `[`, "", 1L, USE.NAMES = FALSE)
  out$lavaan <- vapply(labels, `[`, "", 2L, USE.NAMES = FALSE)
  out$used_key <- vapply(keys, `[`, "", 1L, USE.NAMES = FALSE)
  out$lavaan_key <- vapply(keys, `[`, "", 2L, USE.NAMES = FALSE)
  out$differs <- out$used_key != out$lavaan_key
  same_est <- vapply(.sem_settings_ids, function(s) {
    !is.null(est_keys[[s]]) && !identical(f$estimator, "ML") && identical(keys[[s]][1L], est_keys[[s]])
  }, NA)
  out$note <- vapply(seq_len(nrow(out)), function(i) {
    .sem_settings_note(out$setting[i], out$differs[i], out$used_key[i], out$used[i], f$estimator, same_est[[i]])
  }, "")
  out$effect <- vapply(seq_len(nrow(out)), function(i) {
    if (out$differs[i]) .sem_settings_effect(out$setting[i], out$used_key[i], out$lavaan_key[i], f$estimator) else ""
  }, "")
  out
}

# The largest difference: the differing row of lowest rank, the first one in table order on a tie; NULL when none.
.sem_settings_top <- function(tab) {
  hit <- which(tab$differs)
  if (!length(hit)) return(NULL)
  tab[hit[which.min(tab$rank[hit])], , drop = FALSE]
}

# --- text -------------------------------------------------------------------------------------------------------

# Clip a displayed value to `width` columns with "..."; the notes below carry the full value.
.sem_settings_clip <- function(s, width) {
  ifelse(nchar(s) > width, paste0(substr(s, 1L, width - 3L), "..."), s)
}

# The table, one line per row, 2 + 14 + 19 + 19 + 22 columns plus separators = 79.
.sem_settings_table_lines <- function(tab) {
  fmt <- function(a, b, c, d) {
    sprintf("  %-14s %-19s %-19s %s", a, .sem_settings_clip(b, 19L), .sem_settings_clip(c, 19L), d)
  }
  c(fmt("setting", "used", "lavaan default", "note"), fmt(tab$setting, tab$used, tab$lavaan, tab$note))
}

# "information (observed vs expected)": the setting and both values in full.
.sem_settings_top_label <- function(top) sprintf("%s (%s vs %s)", top$setting, top$used, top$lavaan)

# The summary block: the table, a blank line, then the one note, wrapped to 80 columns. No leading blank line.
.sem_settings_block <- function(tab) {
  top <- .sem_settings_top(tab)
  note <- if (is.null(top)) {
    "Matches lavaan defaults for this model."
  } else {
    paste0("Largest difference from lavaan: ", .sem_settings_top_label(top), ". ", top$effect)
  }
  c("Settings:", .sem_settings_table_lines(tab), "", strwrap(note, width = 80L))
}

# The print() line; character(0) when nothing differs.
.sem_settings_print_line <- function(tab) {
  top <- .sem_settings_top(tab)
  if (is.null(top)) return(character())
  sprintf("  Differs from lavaan: %s; see summary() for all settings.", .sem_settings_top_label(top))
}
