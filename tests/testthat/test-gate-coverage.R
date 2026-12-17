# QC plan (planning/specs/BRAINSTORM-optimizer-quality-control-2026-10-23.md, Q-1 and review R-2): a gate row must be
# real, and a native structure must name the gates that cover it. gates.csv carries an `oracle` (what the numbers are
# checked against) and a `mutants` list (the planted defects the gate must reject); a token is a `MUTANT=` name found in
# the gate's script (or a script it names), `driver` for the defects run-gates.R plants in every gate's results, or
# `driver:<kind>` for an extra kind that run-gates.R plants for this gate. structures.csv is the registry of native
# structures: every one lists its gates and its model page, and every `sem_models()` entry and every
# `model-sem*.qmd` page must appear in it, so a new structure cannot merge without a gate.

sim <- test_path("..", "sim")
skip_if_not(file.exists(file.path(sim, "gates.csv")), "tests/sim is not shipped with the installed tests")
root <- normalizePath(test_path("..", ".."))
gc_gates <- utils::read.csv(file.path(sim, "gates.csv"), stringsAsFactors = FALSE, na.strings = c("NA", ""))
gc_struct <- utils::read.csv(file.path(sim, "structures.csv"), stringsAsFactors = FALSE)
gc_driver <- paste(readLines(file.path(sim, "run-gates.R"), warn = FALSE), collapse = "\n")
gc_tokens <- function(x) strsplit(x, "|", fixed = TRUE)[[1L]]

# the text a gate's mutant names are looked up in: its script, and each other tests/sim script the first names
gc_script_text <- function(prefix) {
  main <- file.path(sim, paste0(prefix, ".R"))
  if (!file.exists(main)) return(NULL)
  txt <- paste(readLines(main, warn = FALSE), collapse = "\n")
  others <- list.files(sim, pattern = "\\.R$", full.names = FALSE)
  named <- others[vapply(others, function(f) grepl(f, txt, fixed = TRUE), TRUE)]
  paste(c(txt, vapply(named, function(f) paste(readLines(file.path(sim, f), warn = FALSE), collapse = "\n"), "")),
        collapse = "\n")
}
# a mutant token the text must contain as a whole word
gc_has_word <- function(txt, tok) grepl(paste0("(^|[^A-Za-z0-9_])", tok, "([^A-Za-z0-9_]|$)"), txt)
gc_check_row <- function(row, driver_text = gc_driver) {
  bad <- character()
  if (is.na(row$oracle) || !nzchar(trimws(row$oracle))) bad <- c(bad, "oracle is empty")
  if (is.na(row$mutants) || !nzchar(trimws(row$mutants))) return(c(bad, "mutants is empty"))
  toks <- gc_tokens(row$mutants)
  prefix <- if (identical(row$gate, "stationarity")) "sem-constrained-gate" else row$results_prefix
  txt <- gc_script_text(prefix)
  for (t in toks) {
    if (identical(t, "driver")) next
    if (startsWith(t, "driver:")) {
      if (!gc_has_word(driver_text, sub("^driver:", "", t))) bad <- c(bad, paste0(t, " is not planted by run-gates.R"))
    } else if (is.null(txt) || !gc_has_word(txt, t)) {
      bad <- c(bad, paste0(t, " is not a MUTANT of the gate's script"))
    }
  }
  bad
}

test_that("every gates.csv row names its oracle and real planted defects", {
  expect_true(all(c("oracle", "mutants") %in% names(gc_gates)))
  for (i in seq_len(nrow(gc_gates))) {
    bad <- gc_check_row(gc_gates[i, ])
    expect_length(bad, 0L)
    if (length(bad)) message(gc_gates$gate[i], ": ", paste(bad, collapse = "; "))
  }
})

test_that("planted defect: an empty oracle, an empty mutants list and a stale mutant name are each rejected", {
  row <- gc_gates[gc_gates$gate == "restoration", ]
  expect_length(gc_check_row(row), 0L)
  expect_match(gc_check_row(transform(row, oracle = ""))[1L], "oracle is empty")
  expect_match(gc_check_row(transform(row, mutants = ""))[1L], "mutants is empty")
  expect_match(gc_check_row(transform(row, mutants = "nocurv|renamed_away"))[1L], "renamed_away is not a MUTANT")
  expect_match(gc_check_row(transform(row, mutants = "driver:never_planted"))[1L], "not planted by run-gates.R")
})

# ADR N-7 (planning/specs/ADR-numerical-conventions-2026-12.md): a tolerance is the midpoint of a clean-side measurement
# and a defect-side measurement, so a gate row with a `tol_est` or `tol_se` must say what it was measured against.
#   R1  `source` names at least one real (non-driver) token of the row's own `mutants`, as a whole word: the planted
#       defect that brackets the tolerance. `driver` and `driver:<kind>` plant fixed values in the results, so they
#       prove the comparator rejects, not that a model defect lands above the tolerance.
#   R2  `source` states the clean-side measurement: `baseline` or `measured` followed, within 150 characters, by a
#       decimal or e-notation number (0.8, 5.2e-7). A date, an issue reference (`#213`) and a bare integer such as a
#       row count are not measurements.
#   R3  `source` states the margin as a literal `margin <number>` token (for example `margin 10x`).
# The allowlists below are the known gaps (ADR checks plan C4). A core entry names the one rule it excuses (R1 or R2),
# so a row that also fails the other rule is still reported. A row on a list that now passes that rule, or that no
# longer exists, fails the test, so an entry is removed as soon as its row is fixed; a new tolerance row has no entry
# and must pass.
gc_gap <- function(gate, rule, reason) data.frame(gate = gate, rule = rule, reason = reason)
gc_tol_gap_core <- rbind(
  gc_gap("parity", "R1", "only the driver defects; the driver plants fixed values, no model defect brackets 1e-6"),
  gc_gap("constrained", "R1", "only the driver defects; no model defect brackets 1e-6"),
  gc_gap("se", "R1", "only the driver defects; no model defect brackets the 1e-3 relative SE rule"),
  gc_gap("stationarity", "R1",
         "driver and driver:scale_* defects only; the margin is stated as 10x in prose, no model defect"),
  gc_gap("restoration", "R1",
         "names no MUTANT; the six defects are in the gate script, the source gives measurements in prose"),
  gc_gap("nonlinear-profile", "R2", "states no clean-side baseline number"),
  gc_gap("nonlinear-parity", "R2",
         "states no clean-side error; the only numbers are a date, an issue reference and a row count")
)
gc_tol_gap_margin <- c(
  parity = "no `margin <number>` token yet",
  constrained = "no `margin <number>` token yet",
  se = "no `margin <number>` token yet",
  stationarity = "states `10x` in prose, not the `margin <number>` token",
  `product-null` = "no `margin <number>` token yet",
  `product-null-colon` = "no `margin <number>` token yet",
  `product-fixed-var` = "no `margin <number>` token yet",
  `product-fixed-var-colon` = "no `margin <number>` token yet",
  `product-corr` = "states `tenfold` in prose, not the `margin <number>` token",
  `product-corr-colon` = "no `margin <number>` token yet",
  `four-way-kat` = "gives the defect effects, not the `margin <number>` token",
  `nonlinear-profile` = "no `margin <number>` token yet",
  `nonlinear-parity` = "no `margin <number>` token yet",
  `bootstrap-coverage` = "gives the defect effects, not the `margin <number>` token",
  restoration = "states `4x` and `4.2x` in prose, not the `margin <number>` token",
  semopy = "states `1.35x` in prose, not the `margin <number>` token"
)
gc_is_tol_row <- function(gates) !is.na(gates$tol_est) | !is.na(gates$tol_se)
# the reasons a tolerance row breaks R1, R2 and R3, each prefixed with its rule
gc_check_tol <- function(row) {
  src <- if (is.na(row$source)) "" else row$source
  bad <- character()
  toks <- if (is.na(row$mutants)) character() else gc_tokens(row$mutants)
  toks <- toks[toks != "driver" & !startsWith(toks, "driver:")]
  if (!any(vapply(toks, function(t) gc_has_word(src, t), TRUE))) {
    bad <- c(bad, "R1: source names no non-driver mutant of this row")
  }
  # a date such as 2026-12-15 and an issue reference such as #213 are not measurements, and neither is an integer
  # count such as `240 rows`: the number must be a decimal or in e-notation
  stripped <- gsub("#[0-9]+", "", gsub("[0-9]{4}-[0-9]{2}-[0-9]{2}", "", src))
  measure <- "[0-9]+\\.[0-9]+|[0-9]+(\\.[0-9]+)?e[-+]?[0-9]+"
  if (!grepl(paste0("(baseline|measured).{0,150}(", measure, ")"), stripped, ignore.case = TRUE)) {
    bad <- c(bad, "R2: source states no baseline or measured number")
  }
  if (!grepl("(^|[^A-Za-z])margin [0-9]", src)) bad <- c(bad, "R3: source has no `margin <number>` token")
  bad
}
# every unexcused failure and every stale allowlist entry, as "gate: reason"
gc_tol_problems <- function(gates, core = gc_tol_gap_core, margin = gc_tol_gap_margin) {
  rows <- gates[gc_is_tol_row(gates), , drop = FALSE]
  say <- function(id, what) if (length(what)) paste0(id, ": ", what) else character()
  out <- character()
  for (i in seq_len(nrow(rows))) {
    id <- rows$gate[i]
    bad <- gc_check_tol(rows[i, ])
    failed <- substr(bad, 1L, 2L)
    excused <- core$rule[core$gate == id]
    out <- c(out, say(id, bad[failed != "R3" & !failed %in% excused]))
    if (!id %in% names(margin)) out <- c(out, say(id, bad[failed == "R3"]))
    for (r in setdiff(excused, failed)) {
      out <- c(out, say(id, paste0("stale core allowlist entry for ", r, ", the row passes ", r)))
    }
    if (id %in% names(margin) && !"R3" %in% failed) {
      out <- c(out, say(id, "stale margin allowlist entry, the row has a margin token"))
    }
  }
  gone <- setdiff(union(core$gate, names(margin)), rows$gate)
  c(out, if (length(gone)) say(gone, "allowlist entry is not a tolerance row of gates.csv"))
}

test_that("every tolerance row names a planted defect and a clean-side measurement (ADR N-7), outside known gaps", {
  expect_true(all(c("tol_est", "tol_se", "source") %in% names(gc_gates)))
  problems <- gc_tol_problems(gc_gates)
  expect_length(problems, 0L)
  if (length(problems)) message(paste(problems, collapse = "\n"))
})

test_that("planted defect: a tolerance source with no mutant, no baseline number or no margin, or a stale entry", {
  row <- gc_gates[gc_gates$gate == "product-corr", ]
  # the real row passes R1 and R2 (its margin is a known gap)
  expect_identical(gc_check_tol(row), "R3: source has no `margin <number>` token")
  # R1: the source names no mutant, or only a token absent from this row's `mutants`
  r1 <- function(src) gc_tol_problems(transform(gc_gates, source = ifelse(gate == "product-corr", src, source)))
  expect_match(r1("baseline 1e-7; no defect named margin 10x"), "product-corr: R1", all = FALSE)
  expect_match(r1("baseline 1e-7; MUTANT=wrongvar exits 1; margin 10x"), "product-corr: R1", all = FALSE)
  expect_false(any(grepl("R1", r1("baseline 1e-7; MUTANT=nocorr exits 1"))))
  # R1 reads only the row's own non-driver tokens, each as a whole word, and any one of them is enough
  # (the arguments are not named `mutants` and `source`: transform() would read the row's columns instead)
  r1_bad <- function(toks, src) any(startsWith(gc_check_tol(transform(row, mutants = toks, source = src)), "R1"))
  tail_ok <- "exits 1; baseline max gap 5.2e-7; margin 10x"
  expect_true(r1_bad("driver|nocorr", paste("driver", tail_ok))) # `driver` is not a model defect
  expect_true(r1_bad("driver:scale_x|nocorr", paste("driver:scale_x", tail_ok))) # nor is a `driver:<kind>` defect
  expect_true(r1_bad("nocorr|olsdrop", paste("MUTANT=nocorrx", tail_ok))) # a token inside a longer word is not named
  expect_false(r1_bad("nocorr|olsdrop", paste("MUTANT=olsdrop", tail_ok))) # naming only the second token is enough
  # R2: `baseline` with no number, with only a date, with only an issue reference or with only an integer count
  expect_match(r1("MUTANT=nocorr exits 1; baseline run only"), "product-corr: R2", all = FALSE)
  expect_match(r1("MUTANT=nocorr exits 1; baseline run 2026-12-15 only"), "product-corr: R2", all = FALSE)
  expect_match(r1("MUTANT=nocorr exits 1; baseline run after #213"), "product-corr: R2", all = FALSE)
  # an issue reference is stripped before the number is read: `#2.5` is not the measurement 2.5
  expect_match(r1("MUTANT=nocorr exits 1; baseline run after #2.5"), "product-corr: R2", all = FALSE)
  expect_match(r1("MUTANT=nocorr exits 1; baseline 240 rows"), "product-corr: R2", all = FALSE)
  expect_match(r1("MUTANT=nocorr exits 1; baseline run 2026-12-15 on dev after #213 (240 rows)"),
               "product-corr: R2", all = FALSE)
  expect_false(any(grepl("R2", r1("MUTANT=nocorr exits 1; baseline run 2026-12-15: max gap 5.2e-7"))))
  # a decimal or e-notation number is a measurement, with an issue reference and a count before it
  expect_false(any(grepl("R2", r1("MUTANT=nocorr exits 1; baseline 0.8"))))
  expect_false(any(grepl("R2", r1("MUTANT=nocorr exits 1; measured 1e-6"))))
  expect_false(any(grepl("R2", r1("MUTANT=nocorr exits 1; baseline run after #213: 240 rows, max gap 5.2e-7"))))
  # R3: a new row has no allowlist entry, so it needs the margin token
  fresh <- transform(row, gate = "new-gate", source = "MUTANT=nocorr exits 1; baseline max gap 5.2e-7")
  expect_match(gc_tol_problems(rbind(gc_gates, fresh)), "new-gate: R3", all = FALSE)
  fresh$source <- paste(fresh$source, "margin 10x")
  expect_false(any(grepl("new-gate", gc_tol_problems(rbind(gc_gates, fresh)))))
  # ratchet: an entry for a row that passes, for a row without the gap, and for a gate that is gone
  expect_match(gc_tol_problems(gc_gates, core = rbind(gc_tol_gap_core, gc_gap("product-corr", "R1", "x"))),
               "product-corr: stale core allowlist entry for R1", all = FALSE)
  with_margin <- transform(gc_gates, source = ifelse(gate == "product-corr", paste(source, "margin 10x"), source))
  expect_match(gc_tol_problems(with_margin), "product-corr: stale margin allowlist", all = FALSE)
  expect_match(gc_tol_problems(gc_gates, core = rbind(gc_tol_gap_core, gc_gap("renamed", "R1", "x"))),
               "renamed: allowlist entry is not a tolerance row", all = FALSE)
  expect_match(gc_tol_problems(gc_gates[gc_gates$gate != "parity", ]),
               "parity: allowlist entry is not a tolerance row", all = FALSE)
  # an entry excuses only the rule it names: a row listed for R2 that also fails R1 is reported for R1,
  # and a row listed for R2 whose R2 passes is stale
  both <- transform(gc_gates, source = ifelse(gate == "nonlinear-parity", "baseline run after #213", source))
  expect_identical(gc_check_tol(both[both$gate == "nonlinear-parity", ])[1:2],
                   c("R1: source names no non-driver mutant of this row",
                     "R2: source states no baseline or measured number"))
  both_problems <- gc_tol_problems(both)
  expect_match(both_problems, "nonlinear-parity: R1", all = FALSE)
  expect_false(any(grepl("nonlinear-parity: (R2|stale)", both_problems)))
  swapped <- gc_tol_gap_core
  swapped$rule[swapped$gate == "constrained"] <- "R2" # constrained really fails R1
  swapped_problems <- gc_tol_problems(gc_gates, core = swapped)
  expect_match(swapped_problems, "constrained: R1", all = FALSE)
  expect_match(swapped_problems, "constrained: stale core allowlist entry for R2", all = FALSE)
  # a row that fails two rules needs an entry for each
  expect_match(gc_tol_problems(both, core = gc_tol_gap_core[gc_tol_gap_core$gate != "nonlinear-parity", ]),
               "nonlinear-parity: R1", all = FALSE)
})

test_that("the registry names real gates and real model pages, and every gate is covered by a structure", {
  skip_if_not(dir.exists(file.path(root, "vignettes", "articles")), "vignettes are not shipped here")
  gates <- gc_gates$gate
  listed <- unlist(lapply(gc_struct$gates, gc_tokens))
  expect_setequal(setdiff(listed, gates), character())
  expect_setequal(setdiff(gates, listed), character())
  for (d in unique(gc_struct$doc)) {
    expect_true(file.exists(file.path(root, "vignettes", "articles", paste0(d, ".qmd"))), info = d)
  }
})

test_that("every sem_models() entry and every native model page is in the registry", {
  skip_if_not(dir.exists(file.path(root, "vignettes", "articles")), "vignettes are not shipped here")
  expect_setequal(setdiff(names(sem_models()), gc_struct$structure[gc_struct$kind == "sem_models"]), character())
  pages <- sub("\\.qmd$", "", list.files(file.path(root, "vignettes", "articles"), pattern = "^model-sem.*\\.qmd$"))
  expect_setequal(setdiff(pages, gc_struct$doc), character())
})

test_that("planted defect: a structure with no gate, and a gate with no structure, are each detected", {
  none <- rbind(gc_struct, data.frame(structure = "new syntax", kind = "syntax", gates = "", doc = "model-sem"))
  expect_true(any(!nzchar(none$gates)))
  without <- gc_struct[gc_struct$structure != "factor covariates", ]
  expect_true("factor" %in% setdiff(gc_gates$gate, unlist(lapply(without$gates, gc_tokens))))
})

test_that("gate-shards.R select works for every shard index, the last included, and the shards partition the rest", {
  skip_on_cran()
  script <- file.path(root, "scripts", "gate-shards.R")
  skip_if_not(file.exists(script), "scripts/ is not shipped here")
  rscript <- file.path(R.home("bin"), "Rscript")
  withr::local_dir(root) # the script sources tests/sim/... relative to the repo root
  k <- 3L
  picked <- lapply(seq_len(k), function(i) {
    out <- suppressWarnings(system2(rscript, c(script, "select", i, k), stdout = TRUE, stderr = FALSE))
    # the `select 3 3` repeat once lost its second 3 and errored
    expect_null(attr(out, "status"), info = paste("select", i, k))
    strsplit(trimws(out), ",", fixed = TRUE)[[1]]
  })
  ran <- unlist(picked)
  expect_false(anyDuplicated(ran) > 0L)
  local_only <- trimws(sub("#.*", "", readLines(file.path(root, "tests", "sim", "gates-local-only.txt"))))
  expect_setequal(ran, setdiff(gc_gates$gate, c("reliability", local_only[nzchar(local_only)])))
})
