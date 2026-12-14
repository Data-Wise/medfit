# Monthly QC run (planning/specs/BRAINSTORM-optimizer-quality-control-2026-10-23.md, Q-5 and Q-6): the pieces the
# scheduled workflow (.github/workflows/qc-monthly.yaml) calls, kept in R so they can be tested
# (tests/testthat/test-qc-lib.R).
# One history row per run: the run's identity, the environment fingerprint, one PASS/FAIL column per gate, and the
# tracked metrics. Alerts fire on a failing gate and on a changed fingerprint (R, BLAS, nloptr, lavaan, OpenMx); the
# runner image is recorded and never alerts. Drift bands are not set: they need about 8 rows (Q-5; eight months at
# the monthly cadence).
# The `lavaan-drift` gate (tests/sim/lavaan-drift-gate.R) is the exception to "a failing gate is an alert": when it
# fails because lavaan moved, the row carries the moved items (`lavaan_drift`, one string of "<item>: recorded <x> ->
# now <y>" entries joined by " ; ") and qc_alerts() reports them as `drift`, one lavaan issue naming each item, not
# the generic gate issue. A failure with no drift items (a crash, a stale or malformed results file) is still a
# gate failure.

qc_alert_keys <- c("r_version", "blas", "nloptr", "lavaan", "openmx")

qc_env_fingerprint <- function() {
  ver <- function(p) if (requireNamespace(p, quietly = TRUE)) as.character(utils::packageVersion(p)) else NA_character_
  list(r_version = paste(R.version$major, R.version$minor, sep = "."),
       blas = unname(extSoftVersion()["BLAS"]), nloptr = ver("nloptr"), lavaan = ver("lavaan"), openmx = ver("OpenMx"),
       image = Sys.getenv("ImageVersion", NA_character_))
}

# "gate  PASS|FAIL  [file]" lines of a run-gates.R summary -> named character vector
qc_gate_status <- function(lines) {
  m <- regmatches(lines, regexec("^([A-Za-z0-9-]+)\\s+(PASS|FAIL)\\s", lines))
  m <- m[lengths(m) == 3L]
  stats::setNames(vapply(m, `[`, "", 3L), vapply(m, `[`, "", 2L))
}

# "QC-RESULTS <gate> <basename>" lines of a --sim summary (run-gates.R prints one per gate whose results file loaded and
# was written by this run) -> named character vector, gate -> basename. A gate named twice is dropped (fail closed).
qc_gate_results <- function(lines) {
  m <- regmatches(lines, regexec("^QC-RESULTS ([A-Za-z0-9-]+) (.+)$", lines))
  m <- m[lengths(m) == 3L]
  gate <- vapply(m, `[`, "", 2L)
  keep <- !(gate %in% gate[duplicated(gate)])
  stats::setNames(vapply(m, `[`, "", 3L)[keep], gate[keep])
}

# the path of the results file `results` names for `gate`, or NA: only a bare basename of the expected form for the
# prefix (dated, or the undated name of the oracle sweep) that exists in `dir`; a path, a traversal or another family's
# file is NA, never a fallback to the latest file
qc_exact <- function(dir, results, gate, prefix, undated = FALSE) {
  f <- unname(results[gate])
  pat <- if (undated) sprintf("^%s\\.csv$", prefix) else
    sprintf("^%s-[0-9]{4}-[0-9]{2}-[0-9]{2}\\.csv(\\.gz)?$", prefix)
  if (length(f) != 1L || is.na(f) || !grepl(pat, f)) return(NA_character_)
  p <- file.path(dir, f)
  if (file.exists(p)) p else NA_character_
}

qc_latest <- function(dir, prefix) {
  f <- sort(list.files(dir, pattern = paste0("^", prefix, "-?[0-9-]*\\.csv(\\.gz)?$"), full.names = TRUE))
  if (length(f)) f[length(f)] else NA_character_
}
qc_safely <- function(expr) tryCatch(expr, error = function(e) NA)

qc_drift_gate <- "lavaan-drift"
qc_drift_sep <- " ; "
# control characters (CR, LF, tab, ...) become a space in every alert component and metric string, so a value read
# from a results file or the environment can never start a new alert line (`gate: ...`) in alerts.txt
qc_clean <- function(x) gsub("[[:cntrl:]]", " ", as.character(x))
# the item ids the lavaan-drift results must hold exactly (QC_DRIFT_EXPECTED overrides the path, for the tests)
qc_drift_expected_items <- function(path = Sys.getenv("QC_DRIFT_EXPECTED", file.path("tests", "sim",
                                                                                     "lavaan-drift-expected.csv"))) {
  utils::read.csv(path, stringsAsFactors = FALSE, na.strings = character())$item
}
# The recorded and observed text of one drifted item. The item name is never cut. A coefficient vector ("a=1|b=2", the
# `se:` items) shows only the coefficients that moved beyond the limit or are missing on one side, and a key=value
# list ("a=1,b=2", the `default_keys:` and `estimator_keys:` items) only the fields that changed, so the line names
# what changed however long the string; any other text is cut at 120 characters.
qc_drift_values <- function(expected, observed, limit) {
  cut <- function(x, n = 120L) {
    x <- qc_clean(gsub(qc_drift_sep, " ", as.character(x), fixed = TRUE))
    if (!is.na(x) && nchar(x) > n) paste0(substr(x, 1L, n), "...") else x
  }
  parse <- function(x, sep, single = FALSE) {
    if (is.na(x) || !(single || grepl(sep, x, fixed = TRUE))) return(NULL)
    p <- strsplit(x, sep, fixed = TRUE)[[1L]]
    at <- vapply(gregexpr("=[^=]*$", p), `[`, 1L, 1L)
    if (anyNA(at) || any(at < 2L)) return(NULL)
    stats::setNames(substring(p, at + 1L), substr(p, 1L, at - 1L))
  }
  # a "|" vector is numeric (relative gap against the limit); a "," list is text (any difference)
  e <- parse(expected, "|")
  o <- parse(observed, "|")
  numeric_vec <- !is.null(e) && !is.null(o)
  sep <- "|"
  if (!numeric_vec) {
    sep <- ","
    e <- parse(expected, ",", single = TRUE)
    o <- parse(observed, ",", single = TRUE)
  }
  if (is.null(e) || is.null(o) || anyDuplicated(names(e)) || anyDuplicated(names(o))) {
    return(c(cut(expected), cut(observed)))
  }
  both <- intersect(names(e), names(o))
  if (numeric_vec) {
    ev <- suppressWarnings(as.numeric(e[both]))
    gap <- abs(suppressWarnings(as.numeric(o[both])) - ev) / pmax(abs(ev), 1e-12)
    changed <- is.na(gap) | gap > limit
  } else {
    changed <- e[both] != o[both]
  }
  moved <- c(both[changed], setdiff(names(e), names(o)), setdiff(names(o), names(e)))
  if (!length(moved)) moved <- names(e)
  show <- function(v) {
    txt <- ifelse(moved %in% names(v), paste0(moved, "=", v[moved]), paste0(moved, "=<absent>"))
    cut(paste(txt, collapse = sep), 200L)
  }
  c(show(e), show(o))
}
# the results file of the gate (columns check, value, limit, pass, expected, observed): the items above their limit,
# and whether the file is complete: exactly the recorded items, each once, so a short, padded or duplicated file is
# never trusted as the whole story
qc_drift_read <- function(dir, expected_items = NULL, file = qc_latest(dir, "lavaan-drift-gate")) {
  x <- utils::read.csv(file, stringsAsFactors = FALSE, colClasses = "character", na.strings = character())
  stopifnot(all(c("check", "value", "limit", "pass", "expected", "observed") %in% names(x)))
  value <- suppressWarnings(as.numeric(x$value))
  limit <- suppressWarnings(as.numeric(x$limit))
  moved <- !(is.finite(value) & is.finite(limit) & value >= 0 & value <= limit) | !(x$pass %in% c("TRUE", "true"))
  shown <- lapply(which(moved), function(i) qc_drift_values(x$expected[i], x$observed[i], limit[i]))
  complete <- is.character(expected_items) && length(expected_items) > 0L && !anyDuplicated(x$check) &&
    nrow(x) == length(expected_items) && setequal(x$check, expected_items) && all(nzchar(x$check[moved]))
  list(n = nrow(x), complete = isTRUE(complete),
       lines = vapply(seq_along(shown), function(j) {
         sprintf("%s: recorded %s -> now %s", qc_clean(gsub(qc_drift_sep, " ", x$check[which(moved)[j]], fixed = TRUE)),
                 shown[[j]][1L], shown[[j]][2L])
       }, ""))
}

# Each shard reports only its own gates. For history rows, read the exact file accepted by the driver.
# Missing or invalid evidence gives NA even if a committed baseline exists. Standalone callers can omit
# results to inspect the latest files. Drift always requires an explicit gate selection.
qc_metrics <- function(dir, gates = NULL,
                       expected_items = qc_safely(suppressWarnings(qc_drift_expected_items())), results = NULL) {
  owns <- function(g) is.null(gates) || g %in% gates
  src <- function(gate, prefix, undated = FALSE) {
    if (is.null(results)) qc_latest(dir, prefix) else qc_exact(dir, results, gate, prefix, undated)
  }
  rho <- if (!owns("restoration")) NA else qc_safely({
    x <- utils::read.csv(src("restoration", "sem-restoration-gate"), stringsAsFactors = FALSE)
    as.numeric(x$value[startsWith(x$check, "separation:") & x$kind == "observed"][1L])
  })
  rel <- if (!owns("reliability")) NA else qc_safely({
    x <- utils::read.csv(src("reliability", "sem-reliability"), stringsAsFactors = FALSE)
    ship <- x$algo == "SLSQP" & x$precond %in% TRUE & x$mode == "retry"
    mean(as.logical(x$match[ship]))
  })
  sweep <- if (!owns("oracle-sweep")) NA else qc_safely({
    x <- utils::read.csv(src("oracle-sweep", "sem-oracle-sweep", undated = TRUE), stringsAsFactors = FALSE)
    paste(names(table(x$outcome)), as.integer(table(x$outcome)), sep = "=", collapse = ";")
  })
  if (!is.character(expected_items)) expected_items <- NULL
  drift <- if (qc_drift_gate %in% gates) {
    qc_safely(qc_drift_read(dir, expected_items, file = src(qc_drift_gate, "lavaan-drift-gate")))
  } else {
    NA
  }
  list(restoration_max_rho = rho, reliability_match = rel, oracle_sweep_outcomes = sweep,
       lavaan_drift = if (is.list(drift)) paste(drift$lines, collapse = qc_drift_sep) else NA_character_,
       lavaan_drift_checks = if (is.list(drift)) drift$n else NA_integer_,
       lavaan_drift_complete = if (is.list(drift)) drift$complete else NA)
}

# one shard's history row: identity, fingerprint, gate status columns (gate_<name>), metrics
qc_row <- function(summary_lines, dir, sha, ref, date = format(Sys.Date())) {
  st <- qc_gate_status(summary_lines)
  # The drift workflow detects a missing verdict by the absence of its gate column.
  g <- as.list(stats::setNames(unname(st), paste0("gate_", names(st), recycle0 = TRUE)))
  as.data.frame(c(list(date = date, sha = sha, ref = ref), qc_env_fingerprint(), g,
                  qc_metrics(dir, gates = as.character(names(st)), results = qc_gate_results(summary_lines))),
                stringsAsFactors = FALSE, check.names = FALSE)
}

# shard rows of one run -> one row: the first non-NA value wins, except that a gate column is FAIL when any shard
# failed it
qc_merge <- function(rows) {
  cols <- unique(unlist(lapply(rows, names)))
  out <- stats::setNames(vector("list", length(cols)), cols)
  for (cn in cols) {
    v <- unlist(lapply(rows, function(r) if (cn %in% names(r)) r[[cn]] else NA))
    out[[cn]] <- if (all(is.na(v))) {
      NA
    } else if (startsWith(cn, "gate_") && any(v %in% "FAIL")) {
      "FAIL"
    } else if (cn == "lavaan_drift" && any(!is.na(v) & nzchar(v))) {
      # a shard without the gate's results (or an empty cell read back from a CSV) must not hide the moved items, and
      # two shards that disagree keep both
      paste(unique(v[!is.na(v) & nzchar(v)]), collapse = qc_drift_sep)
    } else if (cn == "lavaan_drift_complete" && any(as.character(v) %in% c("FALSE", "false"))) {
      FALSE
    } else {
      v[!is.na(v)][1L]
    }
  }
  as.data.frame(out, stringsAsFactors = FALSE, check.names = FALSE)
}

# append to a history, aligning columns (a gate added later gets NA in the older rows)
qc_append <- function(history, row) {
  if (is.null(history) || !nrow(history)) return(row)
  cols <- union(names(history), names(row))
  fill <- function(d) {
    for (cn in setdiff(cols, names(d))) d[[cn]] <- NA
    d[cols]
  }
  rbind(fill(history), fill(row))
}

# alerts for a new row against the previous one: failing gates, fingerprint keys whose value changed, and the items
# the lavaan-drift gate found moved (`drift`; the gate is then not also a generic gate failure)
qc_alerts <- function(new, prev = NULL, planted = FALSE) {
  st <- unlist(new[grep("^gate_", names(new))])
  failing <- sub("^gate_", "", names(st)[st %in% "FAIL"])
  drift <- character()
  if ("lavaan_drift" %in% names(new)) {
    d <- as.character(new$lavaan_drift)[1L]
    if (!is.na(d) && nzchar(d)) drift <- strsplit(d, qc_drift_sep, fixed = TRUE)[[1L]]
  }
  # the gate is not also a generic failure only when drift items exist AND its results file was complete; a short,
  # padded or duplicated file (or a row without the flag) keeps `gate: lavaan-drift` next to the drift lines
  complete <- "lavaan_drift_complete" %in% names(new) && isTRUE(as.logical(as.character(new$lavaan_drift_complete)[1L]))
  if (length(drift) && complete) failing <- setdiff(failing, qc_drift_gate)
  if (planted) failing <- c(failing, "planted-test")
  changed <- character()
  if (!is.null(prev) && nrow(prev)) {
    p <- prev[nrow(prev), , drop = FALSE]
    for (k in qc_alert_keys) {
      a <- as.character(new[[k]])
      b <- as.character(p[[k]])
      if (!identical(a, b) && !(is.na(a) && is.na(b))) changed <- c(changed, sprintf("%s: %s -> %s", k, b, a))
    }
  }
  list(gate_failures = qc_clean(failing), env_changes = qc_clean(changed), drift = qc_clean(drift))
}

# ---- the QC article (vignettes/articles/quality-control.qmd) renders these at site build, so it cannot drift ----

# gate catalog: one row per gates.csv row, with the structures (structures.csv) that name the gate
qc_gate_table <- function(gates, structures) {
  covers <- vapply(gates$gate, function(g) {
    has <- vapply(structures$gates, function(x) g %in% strsplit(x, "|", fixed = TRUE)[[1L]], TRUE)
    paste(structures$structure[has], collapse = "; ")
  }, "")
  data.frame(Gate = gates$gate, `Checked against` = gates$oracle,
             `Planted defects` = gsub("|", ", ", gates$mutants, fixed = TRUE), Structures = covers,
             check.names = FALSE, stringsAsFactors = FALSE, row.names = NULL)
}

# the decisions of the YAML front matter of each ADR file, one row per decision
qc_decision_table <- function(adr_files) {
  rows <- lapply(adr_files, function(f) {
    lines <- readLines(f, warn = FALSE)
    end <- which(lines[-1L] == "---")[1L] + 1L
    if (!identical(lines[1L], "---") || is.na(end)) return(NULL)
    dec <- yaml::yaml.load(paste(lines[2:(end - 1L)], collapse = "\n"))$decisions
    do.call(rbind, lapply(dec, function(d) {
      data.frame(Id = as.character(d$id), Decision = d$title, Status = d$status, Date = as.character(d$date),
                 ADR = sub("\\.md$", "", basename(f)), stringsAsFactors = FALSE)
    }))
  })
  do.call(rbind, rows)
}
