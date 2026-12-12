# The lavaan-drift gate's logic (tests/sim/lavaan-drift-gate.R; monthly-only, tests/sim/gates-monthly.txt): what the
# CURRENT CRAN lavaan does, set against what was recorded in tests/sim/lavaan-drift-expected.csv. Sourced by the gate,
# by run-gates.R (the verdict) and by tests/testthat/test-lavaan-drift.R.
#
# An item is one thing compared with its recorded value: item (the id), kind (string, bool, status, number, numvec),
# expected (the recorded text), tol, note. The comparison (`ld_compare()`), the frozen limits (`ld_limit()`) and the
# driver's verdict (`ld_gate_checks()`) are pure functions of two tables, so every planted defect is a unit case.
# `ld_observe()` is the only function that fits anything; it needs tests/testthat/helper-sem-settings.R and
# helper-lavaan-drift.R sourced first (the gate script does that).
#
# Item families (the id prefix gives the cell and the frozen limit):
#   lavaan_version                    the installed lavaan, exact (a version change is itself a drift item)
#   estimators_status                 the Estimators row of the parity table, live (lc_estimator_status), "Supported"
#   estimator_family:<E>              medfit against lavaan for ML, MLR, MLF, MLM, MLMV, MLMVS: "agrees"
#   oos_refused                       GLS, ULS, WLS and DWLS are refused: TRUE
#   default_keys:<case>               what lavaan resolves with no option set, per settings-probe case (the keys of
#                                     lp_keys(): estimator, test, se, information, fixed_x, meanstructure, missing)
#   estimator_keys:<E>                what lavaan resolves for each estimator (estimator, test, se, information)
#   registry_mismatches:<table>       registry rows that differ from lavaan: 0 (the live registry-vs-lavaan comparison)
#   info_moved:<model>:<E>            whether lavaan's SEs move from observed to expected information, recorded
#   info_registry_agrees:<model>:<E>  the registry's verdict equals that flip, live: TRUE
#   num:<E>:<quantity>                lavaan's own statistics on the fixed-seed estimator fixture, 1e-4
#   se:<E>                            lavaan's SE vector on that fixture, 5e-5
# Frozen limits (they cannot be widened in the results or in the expectations file): exact items 0, num: 1e-4 of
# max(1, |recorded|), se: 5e-5 of |recorded| (per coefficient, the worst one counts). The recorded numbers come from
# macOS and are compared on the ubuntu-24.04
# runner; lavaan stops about 1e-6 short of the optimum, which moves a statistic near 24 by about 2e-5, so 1e-6 would
# alert on the first run. The "claim" items (status, family, oos, mismatches, registry agreement) are fixed
# contract values: `--record` refuses to write them when the live probe does not already meet them.

ld_limits <- c(exact = 0, stat = 1e-4, se = 5e-5)
ld_item_kind <- function(item) {
  ifelse(startsWith(item, "num:"), "stat", ifelse(startsWith(item, "se:"), "se", "exact"))
}
ld_limit <- function(item) unname(ld_limits[ld_item_kind(item)])
ld_cell <- function(item) sub(":.*$", "", item)
ld_expected_path <- file.path("tests", "sim", "lavaan-drift-expected.csv")
ld_missing <- "<missing>"
ld_not_recorded <- "<not recorded>"
ld_duplicate <- "<duplicate>"

# the claim items and their fixed values: medfit against lavaan, not lavaan alone
ld_claim_value <- function(item) {
  if (item == "estimators_status") return("Supported")
  if (startsWith(item, "estimator_family:")) return("agrees")
  if (item == "oos_refused") return("TRUE")
  if (startsWith(item, "registry_mismatches:")) return("0")
  if (startsWith(item, "info_registry_agrees:")) return("TRUE")
  NA_character_
}

ld_num <- function(x) if (length(x) == 1L && is.numeric(x) && is.finite(x)) sprintf("%.12g", x) else "NA"
ld_vec <- function(x) {
  if (!length(x) || is.null(names(x)) || anyNA(x) || any(!is.finite(x))) return("NA")
  paste(sprintf("%s=%.12g", names(x), x), collapse = "|")
}
ld_parse_vec <- function(x) {
  if (is.na(x) || !nzchar(x) || identical(x, "NA")) return(NULL)
  parts <- strsplit(x, "|", fixed = TRUE)[[1L]]
  at <- vapply(gregexpr("=[^=]*$", parts), `[`, 1L, 1L)
  if (anyNA(at) || any(at < 2L)) return(NULL)
  v <- suppressWarnings(as.numeric(substring(parts, at + 1L)))
  if (anyNA(v)) return(NULL)
  stats::setNames(v, substr(parts, 1L, at - 1L))
}
# the keys of lp_keys() as one string without " ; " (the drift lines split on it)
ld_keys <- function(k) {
  k$fixed_x <- paste(k$fixed_x, collapse = "+")
  paste(names(k), vapply(k, function(v) paste(as.character(v), collapse = "+"), ""), sep = "=", collapse = ",")
}

# text that can never be a recorded fact or a pass: missing, empty, "NA", or the ERROR text of a failed probe
ld_bad_text <- function(x) is.na(x) || x %in% c("", "NA") || startsWith(x, "ERROR:")
# the observed text of a probe that threw: one line, cut, so it can sit in a CSV cell and a drift line
ld_error_text <- function(e) {
  paste0("ERROR: ", substr(gsub("[[:cntrl:]]+", " ", conditionMessage(e)), 1L, 200L))
}
ld_try <- function(expr) tryCatch(expr, error = ld_error_text)

# relative gap; 1 when not comparable. Statistics: against max(1, |recorded|), as the mlfamily gate does. SE vectors:
# against |recorded| itself (a standard error of 0.05 compared with max(1, .) would be 20 times too lenient).
ld_gap <- function(kind, expected, observed) {
  rel <- function(e, o) abs(o - e) / max(1, abs(e))
  if (ld_bad_text(observed) || ld_bad_text(expected)) return(1)
  if (kind == "number") {
    e <- suppressWarnings(as.numeric(expected))
    o <- suppressWarnings(as.numeric(observed))
    return(if (is.na(e) || is.na(o)) 1 else rel(e, o))
  }
  if (kind == "numvec") {
    e <- ld_parse_vec(expected)
    o <- ld_parse_vec(observed)
    if (is.null(e) || is.null(o) || anyDuplicated(names(e)) || anyDuplicated(names(o)) ||
          length(e) != length(o) || !setequal(names(e), names(o))) {
      return(1)
    }
    return(max(abs(o[names(e)] - e) / pmax(abs(e), 1e-12))) # SEs are small: relative to |recorded|, not max(1, .)
  }
  if (identical(as.character(expected), as.character(observed))) 0 else 1
}

# One row per item of `expected` (item, kind, expected, tol, note) and per extra item of `observed` (item, kind,
# observed). value is the discrepancy (0 or 1 for text and boolean items, the relative gap for numbers), limit the
# frozen limit of the item (never the file's tol), pass is value <= limit. A recorded item with no observation and an
# observed item with no record are both failures.
ld_compare <- function(expected, observed) {
  obs <- stats::setNames(as.character(observed$observed), observed$item)
  dups <- unique(observed$item[duplicated(observed$item)])
  rows <- lapply(seq_len(nrow(expected)), function(i) {
    it <- expected$item[i]
    o <- if (it %in% dups) ld_duplicate else if (it %in% names(obs)) obs[[it]] else ld_missing
    v <- if (o %in% c(ld_missing, ld_duplicate)) 1 else ld_gap(expected$kind[i], expected$expected[i], o)
    data.frame(cell = ld_cell(it), check = it, value = v, limit = ld_limit(it), pass = v <= ld_limit(it),
               expected = as.character(expected$expected[i]), observed = o, stringsAsFactors = FALSE)
  })
  extra <- unique(setdiff(observed$item, expected$item))
  rows <- c(rows, lapply(extra, function(it) {
    data.frame(cell = ld_cell(it), check = it, value = 1, limit = ld_limit(it), pass = FALSE,
               expected = ld_not_recorded, observed = if (it %in% dups) ld_duplicate else obs[[it]],
               stringsAsFactors = FALSE)
  }))
  do.call(rbind, rows)
}

# The driver's verdict (run-gates.R) from a results table `d` (cell, check, value, limit, pass, expected, observed) and
# the gates.csv row `s`. Each pass is re-derived from value and limit, so a hand-edited pass column is caught; the
# limits are the frozen ones; the checks must be exactly the recorded items.
ld_gate_checks <- function(d, s, expected = utils::read.csv(ld_expected_path, stringsAsFactors = FALSE)) {
  ck <- function(check, ok, detail) data.frame(check = check, pass = isTRUE(ok), detail = detail)
  fmt <- function(x) format(x, digits = 3, scientific = TRUE)
  within <- is.finite(d$value) & d$value >= 0 & d$value <= d$limit
  bad <- d$check[!within | !(d$pass %in% TRUE)]
  rbind(
    ck("rows", nrow(d) == s$expected_rows, sprintf("%d rows, expected %d", nrow(d), s$expected_rows)),
    ck("complete cells", !anyDuplicated(d$check) && setequal(d$check, expected$item),
       sprintf("%d recorded items; %d missing, %d extra", nrow(expected), length(setdiff(expected$item, d$check)),
               length(setdiff(d$check, expected$item)))),
    ck("numerical checks", all(is.finite(d$value) & d$value >= 0 & d$value <= d$limit),
       sprintf("%d checks above their limit; max value %s", sum(!within),
               fmt(max(c(0, d$value[is.finite(d$value)]))))),
    ck("frozen limits", isTRUE(all(d$limit == ld_limit(d$check))), "limits cannot be widened in results"),
    ck("successful checks", all(d$pass %in% TRUE),
       if (length(bad)) {
         paste("drifted:", paste(utils::head(bad, 5L), collapse = ", "))
       } else {
         "no failed or missing checks"
       })
  )
}

# ---- the live observation: the only part that fits anything ----

# medfit's side is always pinned (tests/testthat/test-sim-pinned.R): the 0.15.0 defaults, stated
ld_fitter <- function(model, data, ...) fit_sem(model, data, fixed_x = TRUE, meanstructure = TRUE, ...)

# a fitter whose MLR scaling factor is 1% off (planted defect `wrong_fitter`)
ld_wrong_fitter <- function(model, data, ...) {
  f <- ld_fitter(model, data, ...)
  if (identical(list(...)$estimator, "MLR")) {
    d <- f@diagnostics
    d$mlr$scaling_factor <- d$mlr$scaling_factor * 1.01
    f@diagnostics <- d
  }
  f
}

# the lavaan call every probe of this lib makes (the planted defect `lavaan_error` replaces it)
ld_sem <- function(...) lavaan::sem(...)

# lavaan's own numbers on the fixed-seed estimator fixture (lc_estimator_data(), lc_estimator_model, fixed.x = TRUE,
# meanstructure = TRUE): chi-square, df and p per estimator, the scaled quantities where the estimator has them, and
# the SE vector (ML against observed information, as the Estimators probe does). A probe that throws gives the ERROR
# text for every item of its estimator.
ld_number_names <- function(e) {
  q <- c("chisq", "df", "pvalue")
  if (e %in% c("MLR", "MLM", "MLMV", "MLMVS")) q <- c(q, "chisq.scaled", "scaling.factor", "pvalue.scaled")
  if (e == "MLMV") q <- c(q, "shift")
  if (e == "MLMVS") q <- c(q, "df.scaled")
  c(sprintf("num:%s:%s", e, q), sprintf("se:%s", e))
}
ld_lavaan_numbers <- function() {
  out <- list()
  d <- tryCatch(lc_estimator_data(), error = ld_error_text)
  for (e in lc_ml_family) {
    one <- if (is.character(d)) d else tryCatch(ld_one_estimator(e, d), error = ld_error_text)
    if (is.character(one)) {
      for (nm in ld_number_names(e)) out[[nm]] <- one
    } else {
      out[names(one)] <- one
    }
  }
  out
}
ld_one_estimator <- function(e, d) {
  lv <- function(est, ...) {
    suppressWarnings(ld_sem(lc_estimator_model, d, fixed.x = TRUE, meanstructure = TRUE, estimator = est, ...))
  }
  safe <- function(expr) tryCatch(expr, error = function(err) NA_real_)
  ref <- lv(e)
  fm <- function(m) safe(unname(lavaan::fitMeasures(ref, m)[[1L]]))
  q <- c(chisq = fm("chisq"), df = fm("df"), pvalue = fm("pvalue"))
  if (e %in% c("MLR", "MLM", "MLMV", "MLMVS")) {
    q <- c(q, chisq.scaled = fm("chisq.scaled"), scaling.factor = fm("chisq.scaling.factor"),
           pvalue.scaled = fm("pvalue.scaled"))
  }
  if (e == "MLMV") q <- c(q, shift = safe(lavaan::lavInspect(ref, "test")$scaled.shifted$shift.parameter))
  if (e == "MLMVS") q <- c(q, df.scaled = fm("df.scaled"))
  out <- stats::setNames(lapply(names(q), function(k) ld_num(q[[k]])), sprintf("num:%s:%s", e, names(q)))
  out[[sprintf("se:%s", e)]] <- ld_vec(safe(lc_se(if (e == "ML") lv("ML", information = "observed") else ref)))
  out
}

# The observed table (item, kind, observed). `fitter` is what lc_estimator_evidence() fits medfit with. A probe that
# throws never aborts the table: its items read "ERROR: <message>", which is a drift item (and never a recorded fact).
ld_observe <- function(fitter = ld_fitter) {
  acc <- new.env(parent = emptyenv())
  acc$items <- list()
  add <- function(item, kind, value) {
    acc$items[[length(acc$items) + 1L]] <- list(item = item, kind = kind, observed = value)
  }
  add("lavaan_version", "string", as.character(utils::packageVersion("lavaan")))
  ev <- tryCatch(lc_estimator_evidence(fitter = fitter), error = ld_error_text)
  pick <- function(f) if (is.character(ev)) ev else f(ev)
  add("estimators_status", "status", pick(lc_estimator_status))
  for (e in lc_ml_family) add(paste0("estimator_family:", e), "string", pick(function(x) x$family[[e]]))
  add("oos_refused", "bool", pick(function(x) as.character(x$oos_refused)))
  # lavaan's resolved defaults per probe case, and the registry against lavaan on the same cases
  cases <- tryCatch(c(lp_cases(), lp_default_cases()), error = ld_error_text)
  if (is.character(cases)) stop("the probe cases could not be built: ", cases, call. = FALSE)
  for (cs in cases) {
    def_args <- if (!is.null(cs$medfit$cluster)) list(cluster = cs$medfit$cluster) else list()
    lav_model <- if (is.null(cs$lav_model)) cs$model else cs$lav_model
    lav_data <- if (is.null(cs$lav_data)) cs$data else cs$lav_data
    add(paste0("default_keys:", cs$name), "string",
        ld_try(ld_keys(lp_keys(lp_lavaan(lav_model, lav_data, def_args)))))
  }
  for (e in lc_ml_family) {
    add(paste0("estimator_keys:", e), "string",
        ld_try(ld_keys(lp_keys(lp_lavaan(lp_m, lp_data(), list(estimator = e))))))
  }
  tab <- tryCatch(lp_estimator_table(), error = ld_error_text)
  add("registry_mismatches:cases", "number", ld_try(as.character(sum(!lp_all()$ok))))
  add("registry_mismatches:estimator_table", "number",
      if (is.character(tab)) tab else as.character(sum(tab$registry != tab$lavaan)))
  flip <- tryCatch(lp_information_flip(), error = ld_error_text)
  if (is.character(flip)) {
    for (key in c("exo:ML", "exo:MLR", "latent:ML", "latent:MLR")) {
      add(paste0("info_moved:", key), "bool", flip)
      add(paste0("info_registry_agrees:", key), "bool", flip)
    }
  } else {
    for (i in seq_len(nrow(flip))) {
      key <- paste(flip$model[i], flip$estimator[i], sep = ":")
      add(paste0("info_moved:", key), "bool", as.character(flip$lavaan_moved[i]))
      agrees <- isTRUE(flip$registry_measured[i]) && identical(flip$registry_can_change[i], flip$lavaan_moved[i])
      add(paste0("info_registry_agrees:", key), "bool", as.character(agrees))
    }
  }
  nums <- ld_lavaan_numbers()
  for (nm in names(nums)) add(nm, if (startsWith(nm, "se:")) "numvec" else "number", nums[[nm]])
  items <- acc$items
  data.frame(item = vapply(items, `[[`, "", "item"), kind = vapply(items, `[[`, "", "kind"),
             observed = vapply(items, `[[`, "", "observed"), stringsAsFactors = FALSE)
}

# The recorded table: lavaan's facts as observed now, the claim items at their fixed values. Returns the table and the
# claim items the live probe does not meet (`unmet`), so that `--record` can refuse to record a broken claim.
ld_record <- function(observed) {
  claim <- vapply(observed$item, ld_claim_value, "")
  is_claim <- !is.na(claim)
  bad <- vapply(observed$observed, ld_bad_text, TRUE)
  # a broken claim, or any fact that is NA, empty or an ERROR text, is never recorded
  unmet <- observed$item[bad | (is_claim & observed$observed != claim)]
  exp <- data.frame(item = observed$item, kind = observed$kind,
                    expected = ifelse(is_claim, claim, observed$observed), tol = ld_limit(observed$item),
                    note = ifelse(is_claim, "claim: medfit against lavaan, fixed", "lavaan fact: recorded"),
                    stringsAsFactors = FALSE)
  list(expected = exp, unmet = unmet)
}

# planted defects (MUTANT=): applied to the observed table, except wrong_fitter (a fitter) and lavaan_error (the gate
# script makes every lavaan call throw: lp_lavaan() and ld_sem())
ld_mutants <- c("perturb_number", "flip_default", "bump_version", "wrong_fitter", "lavaan_error")
ld_mutate <- function(observed, mutant) {
  at <- function(it) match(it, observed$item)
  if (mutant == "perturb_number") {
    i <- at("num:MLR:chisq.scaled")
    x <- as.numeric(observed$observed[i])
    observed$observed[i] <- ld_num(x + 2 * ld_limit("num:MLR:chisq.scaled") * max(1, abs(x)))
  }
  if (mutant == "flip_default") {
    i <- at("default_keys:default ML")
    s <- observed$observed[i]
    observed$observed[i] <- if (grepl("information=expected", s, fixed = TRUE)) {
      sub("information=expected", "information=observed", s, fixed = TRUE)
    } else {
      sub("information=observed", "information=expected", s, fixed = TRUE)
    }
  }
  if (mutant == "bump_version") {
    i <- at("lavaan_version")
    observed$observed[i] <- paste0(observed$observed[i], "-bumped")
  }
  observed
}
