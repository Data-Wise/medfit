# The settings registry behind the `Settings:` table of summary() and print(settings = "all") for SEMFit, the one-line
# `Differs from lavaan` note of print(settings = "auto"), and the `Largest difference from lavaan` note (D5, D6;
# planning/BRAINSTORM-print-summary-settings-2026-12-11.md). Everything here is a pure function of the fitted object:
# no lavaan call and no refit at print time. The lavaan column is static, tied to the lavaan versions it was probed
# against, and checked against `lavaan::lavInspect(fit, "options")` by tests/testthat/test-sem-settings-lavaan-probe.R.
#
# One row per setting. A difference from lavaan is only reported in the note when it can change a number this fit
# prints ("qualify", below), and the qualifying differences are ranked by tier (maintainer design, 2026-12-11):
#   tier 1, inference: estimator, std. errors, information, test statistic, missing data, mean structure;
#   tier 2, fit and likelihood: fixed_x, logLik basis.
# The note names the lowest tier that has a qualifying difference and lists every qualifying setting of that tier in
# the static `order` below. Differences that cannot change a reported number stay in the table, marked, but never in
# the note. One setting moves tier with the fit: fixed_x is tier 1 when FIML fits a model whose exogenous variable has
# missing values (lavaan's default drops those rows, so the estimation sample differs), tier 2 otherwise.

# Table row order, the static tier and the order inside a tier (std. errors before test statistic, fixed_x before
# logLik basis).
.sem_settings_ids <- c("estimator", "test statistic", "std. errors", "information", "fixed_x", "mean structure",
                       "missing data", "logLik basis")
.sem_settings_tier_static <- c(1L, 1L, 1L, 1L, 2L, 1L, 1L, 2L)
.sem_settings_order <- c(1L, 4L, 2L, 3L, 6L, 7L, 5L, 8L)

# The values of the `settings` argument. Documented once: "auto" is the note without the table for print() (one line,
# only when a qualifying setting differs) and the table plus the note for summary(); "all" is the table plus the note
# for both; "none" is the text from before the registry, byte for byte.
.sem_settings_choices <- c("auto", "all", "none")

# What an unset argument and an unset `options(medfit.show_settings)` resolve to. Decision B5 (2026-12-11, remeasured
# under qualification): of six typical default fits (simple, labeled, covariates, serial, parallel, parallel with a
# covariate on `mediation_demo`) all six differ from lavaan's defaults, but none differs in a setting that can change a
# number it prints, so print() carries no line for them and "auto" is the print default. To keep print() quiet by
# default set `.sem_settings_print_default` to "none"; nothing else depends on it.
.sem_settings_print_default <- "auto"
.sem_settings_summary_default <- "auto"

# Resolve the `settings` argument. An argument left at its default vector, or NULL, falls back to
# `options(medfit.show_settings)`, then to the per-method default above. A supplied value must be one of the choices.
# An invalid option value (a typo, NA) must not make every print() and summary() fail: it warns once per session and
# the per-method default applies.
.sem_settings_mode <- function(settings, kind = c("print", "summary")) {
  kind <- match.arg(kind)
  default <- if (kind == "print") .sem_settings_print_default else .sem_settings_summary_default
  if (is.null(settings) || identical(settings, .sem_settings_choices)) {
    opt <- getOption("medfit.show_settings")
    if (is.null(opt)) return(default)
    if (!(checkmate::test_string(opt) && opt %in% .sem_settings_choices)) {
      msg <- sprintf("`options(medfit.show_settings)` must be one of \"auto\", \"all\" and \"none\"; using \"%s\".",
                     default)
      rlang::warn(
        msg,
        class = "medfit_warning_show_settings", .frequency = "once", .frequency_id = "medfit_show_settings"
      )
      return(default)
    }
    return(opt)
  }
  checkmate::assert_choice(settings, .sem_settings_choices, .var.name = "settings")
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
  # A factor predictor or a factor product is expanded to dummy columns before the fit, and lavaan on those columns
  # fixes every dummy; the set is built on the expanded table, through the stored factor map, as the fit's own default
  # does. Without a map (a numeric model, a hand-built object) the expansion is the identity.
  expanded <- tryCatch(.sem_expand_factors(p, x@data, FALSE, x@internals$factors), error = function(e) NULL)
  pe <- if (is.null(expanded)) p else expanded$table
  ov_x <- tryCatch(.sem_roles(pe)$ov_x, error = function(e) character())
  named <- unique(c(pe$lhs[pe$op == "~~"], pe$rhs[pe$op == "~~"], pe$lhs[pe$op == "~1"]))
  named <- c(named, unlist(lapply(expanded$map[intersect(names(expanded$map), named)], function(m) m$dummies),
                           use.names = FALSE))
  ov_x <- setdiff(ov_x, named)
  ov_x_all <- tryCatch(.sem_roles(pe)$ov_x, error = function(e) character())
  endo_products <- .sem_settings_endo_products(pe)
  miss <- .sem_settings_missing(x, fiml, ov_x_all)
  list(
    twolevel = isTRUE(ram$twolevel), fiml = fiml, weighted = !is.null(x@internals$weights),
    incomplete = miss$incomplete, x_missing = miss$x_missing, df = x@df,
    fixed_x_known = !is.null(x@internals$fixed_x), endo_products = endo_products,
    means_unsaturated = .sem_settings_means_unsaturated(x),
    has_mean = fiml || isTRUE(ram$has_mean), intercept_stmt = written,
    fixed_x = as.character(x@internals$fixed_x %||% character()), ov_x = as.character(ov_x),
    estimator = x@diagnostics$estimator %||% "ML", se_type = x@diagnostics$se_type %||% "model",
    information = x@information, test_na = !is.null(.sem_modeltest_reason(x))
  )
}

# The product columns (`m:x`) that have an endogenous factor: a regression target, whatever else it is. (A product with
# a latent variable itself is refused by the fit, so none reaches here. An indicator of a latent variable is endogenous
# only if the model also regresses it on something, `i1 ~ x`; one that is only a measurement is not: lavaan keeps its
# product fixed, `exo` 1, and the log likelihoods agree, measured.)
# The engine holds such a column fixed with the exogenous variables, as a data column; lavaan does not: it models the
# column with a free variance (its parameter table has `m:x ~~ m:x` free and `exo` 0), so lavaan's log likelihood
# carries the marginal density of the product and ours is conditional on it. Measured on an endogenous product, an
# exogenous product and no product (test-sem-settings-lavaan-probe.R): the logLik agrees with lavaan's for the last
# two and not for the first; lavaan on the same product as a plain data column reproduces ours exactly.
.sem_settings_endo_products <- function(tab) {
  prods <- unique(tab$rhs[tab$op == "~" & grepl(":", tab$rhs, fixed = TRUE)])
  if (!length(prods)) return(character())
  endo <- unique(tab$lhs[tab$op == "~"])
  prods[vapply(strsplit(prods, ":", fixed = TRUE), function(v) any(v %in% endo), NA)]
}

# Whether FIML has rows with missing values, and whether an exogenous variable is among the missing ones. Read from the
# pattern record of the likelihood: a pattern that observes fewer than all model variables is an incomplete one.
# Listwise fits are complete by construction (the rows with a missing value were dropped), so both are FALSE there.
.sem_settings_missing <- function(x, fiml, ov_x) {
  none <- list(incomplete = FALSE, x_missing = FALSE)
  lik <- x@internals$likelihood
  pats <- lik$rows$patterns
  if (!fiml || is.null(pats)) return(none)
  vars <- as.character(lik$variables)
  short <- Filter(function(p) length(setdiff(vars, p$variables)) > 0L, pats)
  list(incomplete = length(short) > 0L,
       x_missing = any(vapply(short, function(p) length(intersect(setdiff(vars, p$variables), ov_x)) > 0L, NA)))
}

# Whether the observed and the expected information differ at the estimate, which decides if the `information` setting
# can move a standard error: "differs", "same", or "unknown" when it cannot be measured. In a recursive path model with
# free residual variances they coincide at the maximum (measured: standard errors equal to 1e-10 under either, with ML
# or MLR); with a latent variable or a product of exogenous variables they do not. Measured, with the engine's own
# matrices, for single-level fits (sampling weights included) whose expected information the engine allows; a model
# with a product of an endogenous variable refuses expected information, and FIML with complete rows or a fit without
# an engine record cannot be measured here, so those are "unknown" and never qualify. FIML with missing rows is
# "differs" (measured against lavaan: the standard errors move); a two-level fit is "same" (observed on both sides).
# The criterion is scale-free: each entry of the difference is divided by the geometric mean of the two observed
# diagonal entries, so the units of a parameter (an outcome variance of 1e-6) cannot mask a difference in another block.
# The result is memoized per fit content, because print() asks on every call.
.sem_settings_info_status <- function(x, f) {
  ram <- x@internals$ram
  if (isTRUE(f$twolevel)) return("same")
  if (isTRUE(f$fiml)) return(if (isTRUE(f$incomplete)) "differs" else "unknown")
  if (is.null(ram)) return("unknown")
  mt <- tryCatch(.sem_product_modeltest(x@table), error = function(e) NULL)
  if (length(mt$endogenous)) return("unknown")
  key <- rlang::hash(list(x@model, x@theta, x@information, x@data, x@internals$weights))
  hit <- .sem_settings_cache[[key]]
  if (!is.null(hit)) return(hit)
  out <- tryCatch({
    smp <- .sem_sample(x@data, ram, x@internals$weights)
    e <- .sem_info_expected(x@theta, ram, smp)
    o <- .sem_info_observed(x@theta, ram, smp)
    d <- sqrt(pmax(diag(o), .Machine$double.eps))
    if (max(abs(e - o) / outer(d, d)) > 1e-5) "differs" else "same"
  }, error = function(err) "unknown")
  if (length(ls(.sem_settings_cache)) > 32L) rm(list = ls(.sem_settings_cache), envir = .sem_settings_cache)
  assign(key, out, envir = .sem_settings_cache)
  out
}
.sem_settings_cache <- new.env(parent = emptyenv())

# Whether the intercepts are anything other than saturated (all free, unconstrained): an intercept of an observed,
# not fixed-x variable that is held at a value (`y ~ 0*1`), or whose label is named in a constraint (`a == b`, `a > 0`).
# Only then can the mean structure setting change a printed number; with saturated means it moves neither the paths,
# the standard errors, the model test nor the logLik (the engine counts the saturated means in logLik's df either way).
.sem_settings_means_unsaturated <- function(x) {
  tab <- x@table
  fixed_x <- as.character(x@internals$fixed_x %||% character())
  at <- tab$op == "~1" & !(tab$lhs %in% fixed_x) & !.sem_fixed_rows(tab)
  if (!any(at)) return(FALSE)
  if (any(!tab$free[at])) return(TRUE)
  cons <- x@internals$constraints
  text <- if (is.null(cons) || !nrow(cons)) character() else as.character(unlist(cons[c("lhs", "rhs")]))
  tokens <- unlist(strsplit(text, "[^A-Za-z0-9_.]+"))
  labels <- tab$label[at]
  any(nzchar(labels) & labels %in% tokens) || any(paste0(tab$lhs[at], "~1") %in% gsub("\\s", "", text))
}

# lavaan's defaults for the same model, as keys comparable with `lavInspect(fit, "options")`: `lavaan::sem(model,
# data)` with no option set. `missing` stays listwise (a missing-data method is a choice, not part of the model), a
# `level:` model has observed information and a mean structure, a model that writes an intercept (`~1`) has one too,
# and `fixed.x` is TRUE, which fixes the exogenous observed variables, but not a product column with an endogenous
# factor (lavaan models it), so a fit with one differs from lavaan in the fixed set and the logLik basis.
.sem_lavaan_defaults <- function(f) {
  base <- .sem_lavaan_estimator_options()$ML
  list(
    estimator = "ML", test = unname(base["test"]), se = unname(base["se"]),
    information = if (f$twolevel) "observed" else unname(base["information"]),
    fixed_x = setdiff(f$ov_x, f$endo_products), meanstructure = f$twolevel || f$intercept_stmt, missing = "listwise"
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

# Whether a difference in the setting can change a number this fit prints, whatever lavaan's value is. Each rule was
# measured (test-sem-settings-qualify.R refits with the setting flipped):
#   estimator, std. errors: a robust or first-order estimator moves the standard errors (and the scaled test);
#   test statistic: a scaled test moves chi-square, unless the fit reports none ("n/a" stays out) or has no degrees of
#     freedom (a saturated model has nothing to test: the scaled statistic equals the plain one, zero);
#   information: when the observed and the expected information differ at the estimate (`f$info_status`, see
#     `.sem_settings_info_status()`); the first-order information of MLF is a different matrix and always counts;
#   missing data: only when rows have missing values (FIML on complete data equals the listwise fit);
#   mean structure: only when the means are not saturated (restricted or constrained intercepts); saturated means only
#     add intercept parameters to the table;
#   fixed_x and logLik basis: always (they move logLik, df, AIC and BIC), unless the fit reports no likelihood or does
#     not record its fixed set.
.sem_settings_can_change <- function(f, u) {
  info <- identical(u$information, "first.order") || identical(f$info_status, "differs")
  stats::setNames(c(
    TRUE, !identical(u$test, "n/a") && isTRUE(f$df > 0), TRUE, info, !f$weighted && f$fixed_x_known,
    f$means_unsaturated, f$incomplete, !f$weighted && f$fixed_x_known
  ), .sem_settings_ids)
}

# Settings whose effect could not be measured for this fit (information on a model the engine cannot compare): never
# qualified, and never said to have no effect.
.sem_settings_unmeasured <- function(f, u) {
  info <- identical(f$info_status, "unknown") && !identical(u$information, "first.order")
  stats::setNames(c(FALSE, FALSE, FALSE, info, FALSE, FALSE, FALSE, FALSE), .sem_settings_ids)
}

# The tier of each row for this fit (see the header): fixed_x moves to tier 1 when FIML meets missing exogenous values,
# and for a two-level fit, where lavaan's fixed exogenous variables move a between-level standard error (a measured 2.5%
# on one dataset; the logLik does not depend on `fixed.x` there, see `.sem_settings_table()`).
.sem_settings_tiers <- function(f) {
  tier <- .sem_settings_tier_static
  if ((isTRUE(f$fiml) && isTRUE(f$x_missing)) || isTRUE(f$twolevel)) tier[.sem_settings_ids == "fixed_x"] <- 1L
  tier
}

# One sentence per tier on what a qualifying difference does to the numbers (no figures in it).
.sem_settings_tier_effect <- function(tier, endo_product = FALSE) {
  if (tier == 1L) {
    "Estimates, standard errors or test statistics can differ from a default lavaan fit."
  } else if (endo_product) {
    # with a product of an endogenous variable lavaan's default (expected) information gives other standard errors
    # depending on whether it models or fixes the product; with observed information they equal ours (measured)
    paste0("logLik, df, AIC and BIC are on a different basis from a default lavaan fit; the estimates are not ",
           "changed, and the standard errors are not changed under observed information (the only information the ",
           "engine allows for this model).")
  } else {
    paste0("logLik, df, AIC and BIC are on a different basis from a default lavaan fit; paths and standard errors ",
           "are not changed by these settings.")
  }
}

# The short note of the table. `same_est` is TRUE when the fit's value equals what lavaan gives for the same estimator
# (rows driven by the estimator only), so the note says where a difference from lavaan's default is lavaan's own
# estimator choice. A difference that cannot change a printed number is marked as such.
.sem_settings_note <- function(setting, differs, qualifies, used_key, used_label, est, same_est, measured = TRUE) {
  if (!differs) return("-")
  if (identical(used_label, "n/a")) return("not reported")
  if (!measured) return("not measured")
  if (!qualifies) {
    saturated_means <- setting == "mean structure" && identical(used_key, "yes")
    return(if (saturated_means) "adds intercepts only" else "no effect on reported numbers")
  }
  if (setting == "estimator") return(paste0("lavaan offers ", est))
  if (isTRUE(same_est)) return(paste0("= lavaan ", est))
  switch(setting, fixed_x = "fixed set differs", `mean structure` = if (identical(used_key, "yes")) {
    "intercepts estimated"
  } else {
    "no intercepts"
  }, `missing data` = "FIML vs listwise", `logLik basis` = "not comparable", "differs")
}

# The registry for one fit: a data frame with one row per setting in table order. `used` and `lavaan` are the
# displayed values, `used_key` and `lavaan_key` the comparable keys, `differs` whether they differ, `can_change`
# whether the setting could move a printed number for this fit, `qualifies` (differs and can change) whether it may
# appear in the note, `tier` and `order` where it ranks there.
.sem_settings_table <- function(x) {
  f <- .sem_settings_features(x)
  u <- .sem_settings_used(f)
  l <- .sem_lavaan_defaults(f)
  # the information matrices are only compared when the setting differs from lavaan's and is not first-order (print()
  # calls this on every call; the comparison is the one expensive step)
  f$info_status <- if (!identical(u$information, l$information) && !identical(u$information, "first.order")) {
    .sem_settings_info_status(x, f)
  } else {
    "same"
  }
  est_opts <- .sem_lavaan_estimator_options()[[f$estimator]]
  ul <- .sem_settings_loglik(f$fixed_x, f$fiml, f$weighted)
  # lavaan's two-level logl does not depend on `fixed.x` (measured on three datasets: equal under TRUE and FALSE, and
  # equal to ours), so the two-level logLik basis never differs
  ll <- if (f$twolevel) ul else .sem_settings_loglik(l$fixed_x)
  # With a product that has an endogenous factor the log likelihoods differ whatever the fixed sets are: lavaan
  # models the product column (a free variance) with no covariance to the fixed exogenous variables, and the
  # engine's likelihood carries one (held at its sample value when the product is fixed, estimated when it is
  # modeled). Measured against lavaan on the default four-way fit, a fixed_x subset that leaves the product modeled,
  # fixed_x = FALSE, and with a covariate: always unequal. So the basis of lavaan's logLik is never ours there.
  if (length(f$endo_products) && !f$weighted) {
    ll <- list(key = paste0(ll$key, "; ", paste(f$endo_products, collapse = ", "), " modeled"),
               label = paste0(ll$label, "; ", paste(f$endo_products, collapse = ", "), " modeled"))
  }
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
  out <- data.frame(setting = .sem_settings_ids, tier = .sem_settings_tiers(f), order = .sem_settings_order,
                    stringsAsFactors = FALSE)
  out$used <- vapply(labels, `[`, "", 1L, USE.NAMES = FALSE)
  out$lavaan <- vapply(labels, `[`, "", 2L, USE.NAMES = FALSE)
  out$used_key <- vapply(keys, `[`, "", 1L, USE.NAMES = FALSE)
  out$lavaan_key <- vapply(keys, `[`, "", 2L, USE.NAMES = FALSE)
  # a fit that does not record its fixed set (a hand-built object) has no known fixed_x or logLik basis: n/a
  if (!f$fixed_x_known) {
    unknown <- out$setting %in% c("fixed_x", "logLik basis")
    out$used[unknown] <- "n/a"
    out$used_key[unknown] <- "unknown"
  }
  out$differs <- out$used_key != out$lavaan_key
  # rows that do not apply ("n/a") are kept out of qualification
  out$measured <- !unname(.sem_settings_unmeasured(f, u))
  out$can_change <- unname(.sem_settings_can_change(f, u)) & out$used != "n/a" & out$measured
  out$qualifies <- out$differs & out$can_change
  same_est <- vapply(.sem_settings_ids, function(s) {
    !is.null(est_keys[[s]]) && !identical(f$estimator, "ML") && identical(keys[[s]][1L], est_keys[[s]])
  }, NA)
  out$note <- vapply(seq_len(nrow(out)), function(i) {
    .sem_settings_note(out$setting[i], out$differs[i], out$qualifies[i], out$used_key[i], out$used[i], f$estimator,
                       same_est[[i]], out$measured[i])
  }, "")
  # all product columns with an endogenous factor (they decide the tier-2 wording), and those our fit holds fixed
  # (lavaan does not, which is what makes the log likelihoods differ; a product our fit also models is not that
  # case)
  attr(out, "endo_products") <- f$endo_products
  attr(out, "endo_fixed") <- intersect(f$endo_products, f$fixed_x)
  attr(out, "endo_modeled") <- setdiff(f$endo_products, f$fixed_x)
  out
}

# The settings the note names: the qualifying rows of the lowest tier that has one, in static order; a zero-row data
# frame when nothing qualifies.
.sem_settings_flagged <- function(tab) {
  hit <- tab[tab$qualifies, , drop = FALSE]
  if (!nrow(hit)) return(hit)
  hit <- hit[hit$tier == min(hit$tier), , drop = FALSE]
  hit[order(hit$order), , drop = FALSE]
}

# --- text -------------------------------------------------------------------------------------------------------

# strwrap() cannot break a word, and a product token of two 40-character names is 81 columns. A word longer than 70
# characters is clipped in the middle ("...") so the wrapped text never exceeds the width; the table clips its values
# the same way.
.sem_settings_wrap <- function(text, width = 80L, indent = 0L, exdent = 0L) {
  words <- strsplit(text, " ", fixed = TRUE)[[1L]]
  long <- nchar(words) > 70L
  w <- words[long]
  words[long] <- paste0(substr(w, 1L, 33L), "...", substr(w, nchar(w) - 33L, nchar(w)))
  strwrap(paste(words, collapse = " "), width = width, indent = indent, exdent = exdent)
}

# Clip a displayed value to `width` columns with "..."; the notes below carry the full value.
.sem_settings_clip <- function(s, width) {
  ifelse(nchar(s) > width, paste0(substr(s, 1L, width - 3L), "..."), s)
}

# The table, one line per row (a long note wraps onto continuation lines), at most 79 columns: 2 + 14 + 19 + 19 + 22
# plus separators.
.sem_settings_table_lines <- function(tab) {
  fmt <- function(a, b, c, d) {
    sprintf("  %-14s %-19s %-19s %s", a, .sem_settings_clip(b, 19L), .sem_settings_clip(c, 19L), d)
  }
  rows <- lapply(seq_len(nrow(tab)), function(i) {
    note <- strwrap(tab$note[i], width = 22L)
    c(trimws(fmt(tab$setting[i], tab$used[i], tab$lavaan[i], note[1L]), which = "right"),
      if (length(note) > 1L) trimws(fmt("", "", "", note[-1L]), which = "right"))
  })
  c(trimws(fmt("setting", "used", "lavaan default", "note"), which = "right"), unlist(rows))
}

# "information (observed vs expected)": the setting and both values in full.
.sem_settings_label <- function(row) sprintf("%s (%s vs %s)", row$setting, row$used, row$lavaan)

# The summary block: the table, a blank line, then the one note, wrapped to 80 columns. No leading blank line. A row
# that is not reported ("n/a") is not counted as a difference; a setting whose effect could not be measured is named
# as such, never called harmless.
.sem_settings_block <- function(tab) {
  flagged <- .sem_settings_flagged(tab)
  shown <- tab$differs & tab$used != "n/a"
  unmeasured <- tab$setting[shown & !tab$measured]
  harmless <- shown & tab$measured & !tab$qualifies
  note <- if (nrow(flagged)) {
    paste0("Most likely to change results: ",
           paste(vapply(seq_len(nrow(flagged)), function(i) .sem_settings_label(flagged[i, , drop = FALSE]), ""),
                 collapse = "; "), ". ",
           .sem_settings_tier_effect(flagged$tier[1L], length(attr(tab, "endo_products")) > 0L),
           if (length(attr(tab, "endo_fixed")) && any(tab$qualifies[tab$setting == "logLik basis"])) {
             paste0(" lavaan models the product ", paste(attr(tab, "endo_fixed"), collapse = ", "),
                    " instead of holding it fixed, so logLik, AIC, BIC and likelihood-ratio tests cannot be compared ",
                    "with a lavaan fit of the same model.")
           },
           if (length(attr(tab, "endo_modeled")) && any(tab$qualifies[tab$setting == "logLik basis"])) {
             paste0(" lavaan models the product ", paste(attr(tab, "endo_modeled"), collapse = ", "),
                    " without a covariance to the fixed exogenous variables, which the engine's likelihood includes, ",
                    "so logLik, AIC, BIC and likelihood-ratio tests cannot be compared with a lavaan fit of the same ",
                    "model.")
           })
  } else if (any(harmless)) {
    "Differs from lavaan only in settings that do not change estimates, standard errors, tests or likelihood."
  } else if (!length(unmeasured)) {
    "Matches lavaan defaults for this model."
  } else {
    ""
  }
  if (length(unmeasured)) {
    note <- trimws(paste0(note, " The effect of ", paste(unmeasured, collapse = ", "),
                          " on reported numbers was not measured."))
  }
  c("Settings:", .sem_settings_table_lines(tab), "", .sem_settings_wrap(note, 80L))
}

# The print() lines (one sentence wrapped to 80 columns); character(0) when no qualifying setting differs.
.sem_settings_print_line <- function(tab) {
  flagged <- .sem_settings_flagged(tab)
  if (!nrow(flagged)) return(character())
  text <- sprintf("Differs from lavaan (most likely to change results): %s; see summary() for all settings.",
                  paste(vapply(seq_len(nrow(flagged)), function(i) .sem_settings_label(flagged[i, , drop = FALSE]), ""),
                        collapse = "; "))
  .sem_settings_wrap(text, 80L, indent = 2L, exdent = 4L)
}
