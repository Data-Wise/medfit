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

qc_latest <- function(dir, prefix) {
  f <- sort(list.files(dir, pattern = paste0("^", prefix, "-?[0-9-]*\\.csv(\\.gz)?$"), full.names = TRUE))
  if (length(f)) f[length(f)] else NA_character_
}
qc_safely <- function(expr) tryCatch(expr, error = function(e) NA)

qc_drift_gate <- "lavaan-drift"
qc_drift_sep <- " ; "
# The recorded and observed text of one drifted item. The item name is never cut. A coefficient vector ("a=1|b=2",
# the `se:` items) shows only the coefficients that moved beyond the limit or are missing on one side, so the line
# names which coefficient changed however long the vector; any other text is cut at 120 characters.
qc_drift_values <- function(expected, observed, limit) {
  cut <- function(x, n = 120L) {
    x <- gsub(qc_drift_sep, " ", as.character(x), fixed = TRUE)
    if (!is.na(x) && nchar(x) > n) paste0(substr(x, 1L, n), "...") else x
  }
  parse <- function(x) {
    if (is.na(x) || !grepl("|", x, fixed = TRUE)) return(NULL)
    p <- strsplit(x, "|", fixed = TRUE)[[1L]]
    at <- vapply(gregexpr("=[^=]*$", p), `[`, 1L, 1L)
    if (anyNA(at) || any(at < 2L)) return(NULL)
    stats::setNames(substring(p, at + 1L), substr(p, 1L, at - 1L))
  }
  e <- parse(expected)
  o <- parse(observed)
  if (is.null(e) || is.null(o)) return(c(cut(expected), cut(observed)))
  both <- intersect(names(e), names(o))
  gap <- abs(suppressWarnings(as.numeric(o[both])) - suppressWarnings(as.numeric(e[both]))) /
    pmax(abs(suppressWarnings(as.numeric(e[both]))), 1e-12)
  moved <- c(both[is.na(gap) | gap > limit], setdiff(names(e), names(o)), setdiff(names(o), names(e)))
  if (!length(moved)) moved <- names(e)
  show <- function(v) {
    txt <- ifelse(moved %in% names(v), paste0(moved, "=", v[moved]), paste0(moved, "=<absent>"))
    cut(paste(txt, collapse = "|"), 200L)
  }
  c(show(e), show(o))
}
# the results file of the gate (columns check, value, limit, pass, expected, observed): the items above their limit
qc_drift_read <- function(dir) {
  x <- utils::read.csv(qc_latest(dir, "lavaan-drift-gate"), stringsAsFactors = FALSE, colClasses = "character",
                       na.strings = character())
  value <- suppressWarnings(as.numeric(x$value))
  limit <- suppressWarnings(as.numeric(x$limit))
  moved <- !(is.finite(value) & is.finite(limit) & value >= 0 & value <= limit) | !(x$pass %in% c("TRUE", "true"))
  shown <- lapply(which(moved), function(i) qc_drift_values(x$expected[i], x$observed[i], limit[i]))
  list(n = nrow(x),
       lines = vapply(seq_along(shown), function(j) {
         sprintf("%s: recorded %s -> now %s", x$check[which(moved)[j]], shown[[j]][1L], shown[[j]][2L])
       }, ""))
}

# the metrics of one shard's results directory; a metric whose file is absent is NA, never an error
qc_metrics <- function(dir) {
  rho <- qc_safely({
    x <- utils::read.csv(qc_latest(dir, "sem-restoration-gate"), stringsAsFactors = FALSE)
    as.numeric(x$value[startsWith(x$check, "separation:") & x$kind == "observed"][1L])
  })
  rel <- qc_safely({
    x <- utils::read.csv(qc_latest(dir, "sem-reliability"), stringsAsFactors = FALSE)
    ship <- x$algo == "SLSQP" & x$precond %in% TRUE & x$mode == "retry"
    mean(as.logical(x$match[ship]))
  })
  sweep <- qc_safely({
    x <- utils::read.csv(qc_latest(dir, "sem-oracle-sweep"), stringsAsFactors = FALSE)
    paste(names(table(x$outcome)), as.integer(table(x$outcome)), sep = "=", collapse = ";")
  })
  drift <- qc_safely(qc_drift_read(dir))
  list(restoration_max_rho = rho, reliability_match = rel, oracle_sweep_outcomes = sweep,
       lavaan_drift = if (is.list(drift)) paste(drift$lines, collapse = qc_drift_sep) else NA_character_,
       lavaan_drift_checks = if (is.list(drift)) drift$n else NA_integer_)
}

# one shard's history row: identity, fingerprint, gate status columns (gate_<name>), metrics
qc_row <- function(summary_lines, dir, sha, ref, date = format(Sys.Date())) {
  st <- qc_gate_status(summary_lines)
  g <- as.list(stats::setNames(unname(st), paste0("gate_", names(st))))
  as.data.frame(c(list(date = date, sha = sha, ref = ref), qc_env_fingerprint(), g, qc_metrics(dir)),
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
      # a shard without the gate's results (or an empty cell read back from a CSV) must not hide the moved items
      v[!is.na(v) & nzchar(v)][1L]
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
  if (length(drift)) failing <- setdiff(failing, qc_drift_gate)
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
  list(gate_failures = failing, env_changes = changed, drift = drift)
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
