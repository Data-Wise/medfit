# The monthly QC pieces (tests/sim/qc-lib.R, qc-metrics.R, qc-collect.R; plan Q-5): the alert rules and the history
# merge, each with a planted case that must fire and a control that must not.

lib <- test_path("..", "sim", "qc-lib.R")
skip_if_not(file.exists(lib), "tests/sim is not shipped with the installed tests")
root <- normalizePath(test_path("..", ".."))
env <- new.env(parent = globalenv())
sys.source(lib, envir = env)

qc_fixture <- function(...) {
  base <- list(date = "2026-10-23", sha = "abc", ref = "dev", r_version = "4.6.1", blas = "openblas-0.3.26",
               nloptr = "2.2.1", lavaan = "0.7.3", openmx = "2.22.11", image = "ubuntu24/20261020.1",
               gate_parity = "PASS", gate_restoration = "PASS", restoration_max_rho = 0.9998)
  as.data.frame(utils::modifyList(base, list(...)), stringsAsFactors = FALSE, check.names = FALSE)
}

test_that("a clean run against an identical previous run raises no alert", {
  al <- env$qc_alerts(qc_fixture(), qc_fixture())
  expect_length(al$gate_failures, 0L)
  expect_length(al$env_changes, 0L)
})

test_that("a failing gate is an alert, and the first run (no history) can only alert on gates", {
  al <- env$qc_alerts(qc_fixture(gate_restoration = "FAIL"), qc_fixture())
  expect_identical(al$gate_failures, "restoration")
  al0 <- env$qc_alerts(qc_fixture(gate_parity = "FAIL"), NULL)
  expect_identical(al0$gate_failures, "parity")
  expect_length(al0$env_changes, 0L)
})

test_that("a changed R, BLAS, nloptr, lavaan or OpenMx is an alert; the runner image alone is not", {
  prev <- qc_fixture()
  for (k in c("r_version", "blas", "nloptr", "lavaan", "openmx")) {
    new <- qc_fixture()
    new[[k]] <- "changed"
    al <- env$qc_alerts(new, prev)
    expect_length(al$env_changes, 1L)
    expect_match(al$env_changes, paste0("^", k, ": "))
  }
  expect_length(env$qc_alerts(qc_fixture(image = "ubuntu24/20261101.1"), prev)$env_changes, 0L)
})

test_that("the planted-test flag adds a gate alert, so the issue path can be exercised on purpose", {
  expect_identical(env$qc_alerts(qc_fixture(), qc_fixture(), planted = TRUE)$gate_failures, "planted-test")
})

test_that("gate status lines are parsed from a run-gates summary and nothing else", {
  lines <- c("", "parity        PASS  [tests/sim/results/x.csv]", "  ok   results file   ok",
             "restoration   FAIL  [y.csv]", "  FAIL some check   detail", "fast          PASS  [NA]")
  expect_identical(env$qc_gate_status(lines), c(parity = "PASS", restoration = "FAIL", fast = "PASS"))
})

test_that("shard rows merge into one row and append to a history with aligned columns", {
  a <- qc_fixture(gate_restoration = NULL, restoration_max_rho = NULL)
  b <- qc_fixture(gate_parity = NULL)
  m <- env$qc_merge(list(a, b))
  expect_identical(nrow(m), 1L)
  expect_identical(m$gate_parity, "PASS")
  expect_identical(m$gate_restoration, "PASS")
  expect_equal(m$restoration_max_rho, 0.9998)
  h <- env$qc_append(qc_fixture(gate_restoration = NULL), qc_fixture(gate_new = "PASS"))
  expect_identical(nrow(h), 2L)
  expect_true(is.na(h$gate_new[1L]) && identical(h$gate_new[2L], "PASS"))
})

test_that("the collect script merges shard files, appends to a history and writes the alerts", {
  skip_if_not(nzchar(Sys.which("Rscript")))
  d <- withr::local_tempdir()
  for (sh in c("rest", "reliability")) dir.create(file.path(d, sh))
  utils::write.csv(qc_fixture(gate_restoration = NULL, restoration_max_rho = NULL),
                   file.path(d, "rest", "qc-metrics-rest.csv"), row.names = FALSE)
  utils::write.csv(qc_fixture(gate_parity = "FAIL", gate_restoration = NULL),
                   file.path(d, "reliability", "qc-metrics-reliability.csv"), row.names = FALSE)
  prev <- file.path(d, "history.csv")
  utils::write.csv(qc_fixture(blas = "older-blas"), prev, row.names = FALSE)
  out <- file.path(d, "out.csv")
  al <- file.path(d, "alerts.txt")
  res <- system2(file.path(R.home("bin"), "Rscript"),
                 c(file.path(root, "tests", "sim", "qc-collect.R"), file.path(d, "rest"), file.path(d, "reliability"),
                   "--history", prev, "--out", out, "--alerts", al), stdout = TRUE, stderr = TRUE)
  expect_null(attr(res, "status"))
  lines <- readLines(al)
  expect_true("gate: parity" %in% lines)
  expect_true(any(grepl("^env: blas: older-blas -> ", lines)))
  expect_identical(nrow(utils::read.csv(out)), 2L)
})

test_that("a clean collect run writes no alert lines, so the workflow's final grep does not fail the run", {
  skip_if_not(nzchar(Sys.which("Rscript")))
  # Regression (W1, review 2026-11-26): paste0("gate: ", character(0)) is "gate: ", so a clean run wrote a bare
  # `gate: ` line and the last step of qc-monthly exited 1 (run 41312785545, both shards green).
  expect_identical(length(paste0("gate: ", character(0))), 1L)
  d <- withr::local_tempdir()
  dir.create(file.path(d, "rest"))
  utils::write.csv(qc_fixture(), file.path(d, "rest", "qc-metrics-rest.csv"), row.names = FALSE)
  al <- file.path(d, "alerts.txt")
  script <- file.path(root, "tests", "sim", "qc-collect.R")
  res <- system2(file.path(R.home("bin"), "Rscript"),
                 c(script, file.path(d, "rest"), "--out", file.path(d, "out.csv"), "--alerts", al),
                 stdout = TRUE, stderr = TRUE)
  expect_null(attr(res, "status"))
  expect_identical(readLines(al), character(0))
  expect_false(any(grepl("^gate: ", readLines(al))))
  # planted defect: a failing gate still writes a `gate:` line, which the workflow's grep must catch
  utils::write.csv(qc_fixture(gate_parity = "FAIL"), file.path(d, "rest", "qc-metrics-rest.csv"), row.names = FALSE)
  system2(file.path(R.home("bin"), "Rscript"),
          c(script, file.path(d, "rest"), "--out", file.path(d, "out2.csv"), "--alerts", al),
          stdout = TRUE, stderr = TRUE)
  expect_identical(readLines(al), "gate: parity")
})

test_that("the gate catalog has one row per gate and names the structures that cover each", {
  g <- utils::read.csv(file.path(root, "tests", "sim", "gates.csv"), stringsAsFactors = FALSE)
  s <- utils::read.csv(file.path(root, "tests", "sim", "structures.csv"), stringsAsFactors = FALSE)
  tab <- env$qc_gate_table(g, s)
  expect_identical(tab$Gate, g$gate)
  expect_true(all(nzchar(tab$Structures)))
  expect_false(any(grepl("|", tab$`Planted defects`, fixed = TRUE)))
  # planted: a gate no structure names has an empty Structures cell
  expect_identical(env$qc_gate_table(transform(g[1, ], gate = "orphan"), s)$Structures, "")
})

test_that("the decision table has one row per ADR decision and reads nothing that is not front matter", {
  skip_if_not_installed("yaml")
  adrs <- list.files(file.path(root, "planning", "specs"), pattern = "^ADR-.*[.]md$", full.names = TRUE)
  skip_if(length(adrs) == 0L, "no ADR in this tree")
  tab <- env$qc_decision_table(adrs)
  n <- sum(vapply(adrs, function(f) {
    sum(grepl("^  - \\{id: ", readLines(f, n = 40L, warn = FALSE)))
  }, 0L))
  expect_identical(nrow(tab), n)
  expect_false(anyDuplicated(tab$Id) > 0L)
  noyaml <- withr::local_tempfile(fileext = ".md")
  writeLines(c("# not an ADR", "no front matter"), noyaml)
  expect_null(env$qc_decision_table(noyaml))
})

test_that("the quality-control article is in the articles index and menu and sources the generators", {
  art <- file.path(root, "vignettes", "articles", "quality-control.qmd")
  skip_if_not(file.exists(art), "vignettes are not shipped with the installed tests")
  txt <- paste(readLines(art, warn = FALSE), collapse = "\n")
  pk <- paste(readLines(file.path(root, "_pkgdown.yml"), warn = FALSE), collapse = "\n")
  expect_true(grepl("articles/quality-control`", pk, fixed = TRUE))
  expect_true(grepl("articles/quality-control.html", pk, fixed = TRUE))
  # one item of the Project menu (the navbar folds qc, the release history and the project links into it)
  expect_true(grepl("left: +\\[[^]]*\\bproject\\b", pk))
  learn <- yaml::yaml.load(pk)$navbar$components$project
  expect_identical(learn$text, "Project")
  hrefs <- vapply(learn$menu, function(i) if (is.null(i$href)) NA_character_ else i$href, character(1))
  expect_identical(sum(hrefs == "articles/quality-control.html", na.rm = TRUE), 1L)
  expect_true(grepl("qc_gate_table", txt, fixed = TRUE))
  expect_true(grepl("qc_decision_table", txt, fixed = TRUE))
  # the admission table in the article lists the same seven checks as the risk-tier rule
  risk <- new.env(parent = globalenv())
  sys.source(file.path(root, "tests", "sim", "risk-lib.R"), envir = risk)
  for (item in risk$risk_items) expect_true(grepl(item, txt, ignore.case = TRUE, fixed = FALSE), info = item)
})

# ---- the lavaan-drift gate's path into the history row and the alerts (tests/sim/lavaan-drift-gate.R) ----

drift_lines <- c("lavaan_version: recorded 0.7.4 -> now 0.7.5", "num:MLR:chisq.scaled: recorded 3.2165 -> now 3.2301")
drift_fixture <- function(...) {
  qc_fixture(`gate_lavaan-drift` = "FAIL", lavaan_drift = paste(drift_lines, collapse = " ; "),
             lavaan_drift_checks = 95L, ...)
}
# a lavaan-drift results file as the gate writes it: one row per item; `moved` rows get value 1 and pass FALSE
drift_results <- function(dir, moved = character(), date = "2026-12-12") {
  items <- c("lavaan_version", "estimators_status", "num:MLR:chisq.scaled", "se:MLR")
  d <- data.frame(cell = sub(":.*", "", items), check = items, value = as.numeric(items %in% moved),
                  limit = c(0, 0, 1e-4, 5e-5), pass = !items %in% moved,
                  expected = c("0.7.4", "Supported", "3.2165", "a=1|b=2"),
                  observed = ifelse(items %in% moved, c("0.7.5", "Unsupported", "3.2301", "a=1|b=3"),
                                    c("0.7.4", "Supported", "3.2165", "a=1|b=2")), stringsAsFactors = FALSE)
  utils::write.csv(d, file.path(dir, sprintf("lavaan-drift-gate-%s.csv", date)), row.names = FALSE)
}

test_that("drift items are parsed from the row, and the gate is then not also a generic gate failure", {
  al <- env$qc_alerts(drift_fixture(), qc_fixture())
  expect_identical(al$drift, drift_lines)
  expect_identical(al$gate_failures, character())
  # another failing gate in the same run stays a gate failure
  al2 <- env$qc_alerts(drift_fixture(gate_restoration = "FAIL"), qc_fixture())
  expect_identical(al2$gate_failures, "restoration")
  expect_identical(al2$drift, drift_lines)
})

test_that("a lavaan-drift failure with no drift items (a crash, a stale or malformed file) is still a gate failure", {
  for (d in list("", NA_character_)) {
    al <- env$qc_alerts(qc_fixture(`gate_lavaan-drift` = "FAIL", lavaan_drift = d), qc_fixture())
    expect_identical(al$gate_failures, "lavaan-drift")
    expect_identical(al$drift, character())
  }
  # a row from before the column existed
  expect_identical(env$qc_alerts(qc_fixture(`gate_lavaan-drift` = "FAIL"), qc_fixture())$gate_failures, "lavaan-drift")
})

test_that("control: a clean lavaan-drift run raises no gate, environment or drift alert", {
  clean <- qc_fixture(`gate_lavaan-drift` = "PASS", lavaan_drift = "", lavaan_drift_checks = 95L)
  al <- env$qc_alerts(clean, qc_fixture())
  expect_length(al$gate_failures, 0L)
  expect_length(al$env_changes, 0L)
  expect_length(al$drift, 0L)
})

test_that("a lavaan version change and a drift are independent alerts", {
  prev <- qc_fixture()
  bumped <- qc_fixture(lavaan = "0.7.5", `gate_lavaan-drift` = "PASS", lavaan_drift = "")
  al <- env$qc_alerts(bumped, prev)
  expect_match(al$env_changes, "^lavaan: 0.7.3 -> 0.7.5$")
  expect_length(al$drift, 0L)
  moved <- env$qc_alerts(drift_fixture(), prev)
  expect_length(moved$env_changes, 0L)
  expect_length(moved$drift, 2L)
  both <- env$qc_alerts(drift_fixture(lavaan = "0.7.5"), prev)
  expect_length(both$env_changes, 1L)
  expect_length(both$drift, 2L)
})

test_that("qc_metrics reads the drift items from the newest lavaan-drift results file, NA when there is none", {
  d <- withr::local_tempdir()
  expect_true(is.na(env$qc_metrics(d)$lavaan_drift))
  expect_true(is.na(env$qc_metrics(d)$lavaan_drift_checks))
  drift_results(d)
  m <- env$qc_metrics(d)
  expect_identical(m$lavaan_drift, "")
  expect_identical(m$lavaan_drift_checks, 4L)
  # a newer file wins over an older clean one; every item above its limit, and only those, is a line
  drift_results(d, moved = c("lavaan_version", "se:MLR"), date = "2026-12-13")
  m2 <- env$qc_metrics(d)
  expect_identical(m2$lavaan_drift,
                   "lavaan_version: recorded 0.7.4 -> now 0.7.5 ; se:MLR: recorded b=2 -> now b=3")
  # an edited pass column or a limit-widened row is judged by value and limit as well as by pass
  x <- utils::read.csv(file.path(d, "lavaan-drift-gate-2026-12-13.csv"), colClasses = "character")
  x$pass <- "TRUE"
  utils::write.csv(x, file.path(d, "lavaan-drift-gate-2026-12-14.csv"), row.names = FALSE)
  expect_match(env$qc_metrics(d)$lavaan_drift, "^lavaan_version: recorded")
  # a row with a non-numeric value counts as moved
  x$value[2L] <- "NA"
  utils::write.csv(x, file.path(d, "lavaan-drift-gate-2026-12-15.csv"), row.names = FALSE)
  expect_match(env$qc_metrics(d)$lavaan_drift, "estimators_status: recorded Supported -> now Supported", fixed = TRUE)
})

test_that("a drift line keeps the item name whole and names the coefficient that moved, however long the vector", {
  d <- withr::local_tempdir()
  item <- "se:MLMVS-with-a-very-long-estimator-and-fixture-label-that-exceeds-the-old-cut"
  coefs <- sprintf("outcome_%02d~predictor_%02d", 1:8, 1:8)
  rec <- paste(sprintf("%s=%.6f", coefs, seq(0.05, 0.12, length.out = 8)), collapse = "|")
  obs <- sub("outcome_08~predictor_08=0.120000", "outcome_08~predictor_08=0.130000", rec, fixed = TRUE)
  x <- data.frame(cell = "se", check = c("lavaan_version", item), value = c(0, 0.0833), limit = c(0, 5e-5),
                  pass = c(TRUE, FALSE), expected = c("0.7.4", rec), observed = c("0.7.4", obs))
  utils::write.csv(x, file.path(d, "lavaan-drift-gate-2026-12-12.csv"), row.names = FALSE)
  line <- env$qc_metrics(d)$lavaan_drift
  expect_true(startsWith(line, paste0(item, ": recorded ")))
  expect_match(line, "outcome_08~predictor_08=0.120000", fixed = TRUE) # recorded
  expect_match(line, "outcome_08~predictor_08=0.130000", fixed = TRUE) # now
  expect_false(grepl("outcome_01~predictor_01", line, fixed = TRUE)) # the unmoved coefficients are not listed
  # a coefficient missing from the new vector is named too
  x$observed[2L] <- sub("|outcome_08~predictor_08=0.130000", "", obs, fixed = TRUE)
  utils::write.csv(x, file.path(d, "lavaan-drift-gate-2026-12-13.csv"), row.names = FALSE)
  expect_match(env$qc_metrics(d)$lavaan_drift, "outcome_08~predictor_08", fixed = TRUE)
})

test_that("a drift line's coefficient choice, caps and separator follow the gate's rules (QA re-pass)", {
  vals <- env$qc_drift_values
  # relative to the recorded value, as the gate: b moved 1.5e-4 relative (7.5e-6 absolute), c only 3e-5 relative
  both <- vals("a=0.05|b=0.05|c=0.05", "a=0.05|b=0.0500075|c=0.050001500", 5e-5)
  expect_identical(both, c("b=0.05", "b=0.0500075"))
  # a vector longer than the cap: every coefficient moved, each side cut at 200 characters plus "..."
  n <- 25L
  rec <- paste(sprintf("coefficient_%02d~predictor=%.4f", seq_len(n), 0.05 + seq_len(n) / 1000), collapse = "|")
  obs <- paste(sprintf("coefficient_%02d~predictor=%.4f", seq_len(n), 0.06 + seq_len(n) / 1000), collapse = "|")
  long <- vals(rec, obs, 5e-5)
  expect_identical(nchar(long), c(203L, 203L))
  expect_true(all(endsWith(long, "...")))
  # any other text is cut at 120 characters
  txt <- vals(strrep("x", 300L), strrep("y", 300L), 0)
  expect_identical(nchar(txt), c(123L, 123L))
  # the item separator never survives inside a value, or one drift would read as two items
  sep <- vals("est=ML ; se=standard", "est=MLR ; se=robust", 0)
  expect_false(any(grepl(" ; ", sep, fixed = TRUE)))
})

test_that("a drift string survives the shard merge when another shard has no lavaan-drift results", {
  rest <- qc_fixture(lavaan_drift = paste(drift_lines, collapse = " ; "), lavaan_drift_checks = 95L)
  rel <- qc_fixture(lavaan_drift = NA_character_, lavaan_drift_checks = NA_integer_)
  expect_identical(env$qc_merge(list(rel, rest))$lavaan_drift, paste(drift_lines, collapse = " ; "))
  expect_identical(env$qc_merge(list(rest, rel))$lavaan_drift, paste(drift_lines, collapse = " ; "))
  blank <- qc_fixture(lavaan_drift = "", lavaan_drift_checks = 95L)
  expect_identical(env$qc_merge(list(blank, rest))$lavaan_drift, paste(drift_lines, collapse = " ; "))
  expect_identical(env$qc_merge(list(blank, rel))$lavaan_drift, "")
})

test_that("qc-metrics.R and qc-collect.R end to end: a drifted shard writes drift lines, not a gate line", {
  skip_if_not(nzchar(Sys.which("Rscript")))
  rscript <- file.path(R.home("bin"), "Rscript")
  run_shard <- function(moved) {
    d <- withr::local_tempdir(.local_envir = parent.frame())
    res <- file.path(d, "rest", "results")
    dir.create(res, recursive = TRUE)
    drift_results(res, moved = moved)
    writeLines(c("", sprintf("lavaan-drift  %s  [x.csv]", if (length(moved)) "FAIL" else "PASS"),
                 "parity        PASS  [y.csv]"), file.path(res, "gates-summary-2026-12-12.txt"))
    metrics <- file.path(root, "tests", "sim", "qc-metrics.R")
    out <- system2(rscript, c(metrics, "rest", res), stdout = TRUE, stderr = TRUE)
    expect_null(attr(out, "status"))
    shard <- file.path(d, "rest", "metrics")
    dir.create(shard)
    file.copy(file.path(res, "qc-metrics-rest.csv"), shard)
    al <- file.path(d, "alerts.txt")
    out2 <- system2(rscript, c(file.path(root, "tests", "sim", "qc-collect.R"), shard, "--out", file.path(d, "out.csv"),
                               "--alerts", al), stdout = TRUE, stderr = TRUE)
    expect_null(attr(out2, "status"))
    hist <- utils::read.csv(file.path(d, "out.csv"), colClasses = "character", check.names = FALSE)
    list(lines = readLines(al), out = out2, history = hist)
  }
  drifted <- run_shard(c("lavaan_version", "num:MLR:chisq.scaled"))
  expect_identical(drifted$lines[startsWith(drifted$lines, "drift: ")],
                   c("drift: lavaan_version: recorded 0.7.4 -> now 0.7.5",
                     "drift: num:MLR:chisq.scaled: recorded 3.2165 -> now 3.2301"))
  expect_false(any(grepl("^gate: ", drifted$lines))) # the workflow's `grep '^gate: '` stays quiet
  expect_match(drifted$out, "2 lavaan drift item", all = FALSE)
  expect_identical(drifted$history$`gate_lavaan-drift`, "FAIL")
  expect_identical(drifted$history$lavaan_drift_checks, "4")
  clean <- run_shard(character())
  expect_false(any(grepl("^(drift|gate): ", clean$lines)))
  expect_identical(clean$history$`gate_lavaan-drift`, "PASS")
})

# the publish job's drift step, run against a stub `gh`: one issue per drift, deduplicated by a key of the drift lines
drift_step <- function() {
  wf <- file.path(root, ".github", "workflows", "qc-monthly.yaml")
  testthat::skip_if_not(file.exists(wf), "workflows are not shipped with the installed tests")
  testthat::skip_if_not_installed("yaml")
  steps <- yaml::read_yaml(wf)$jobs$publish$steps
  names <- vapply(steps, function(s) if (is.null(s$name)) NA_character_ else s$name, "")
  list(names = names, steps = steps)
}

test_that("the qc-monthly publish job has one drift issue step and its final step still reads only `gate:` lines", {
  w <- drift_step()
  expect_identical(sum(w$names %in% "Open one issue per drift (deduplicated)", na.rm = TRUE), 1L)
  run <- w$steps[[which(w$names == "Open one issue per drift (deduplicated)")]]$run
  expect_match(run, "lavaan drift (lavaan $ver): $k item(s) changed", fixed = TRUE)
  expect_match(run, "gh issue list --state all --search", fixed = TRUE)
  expect_match(run, "tests/sim/lavaan-drift-expected.csv", fixed = TRUE)
  expect_match(run, "Rscript tests/sim/lavaan-drift-gate.R --record", fixed = TRUE)
  final <- w$steps[[which(w$names == "Fail the run when a gate failed")]]$run
  expect_match(final, "grep -q '^gate: ' alerts.txt", fixed = TRUE)
  expect_false(grepl("drift", final, fixed = TRUE)) # a drift never turns the whole run red
})

test_that("the drift step opens one issue for a drift, none for the same drift twice, none without drift lines", {
  skip_on_os("windows")
  skip_if_not(nzchar(Sys.which("bash")))
  w <- drift_step()
  run <- w$steps[[which(w$names == "Open one issue per drift (deduplicated)")]]$run
  d <- withr::local_tempdir()
  dir.create(file.path(d, "bin"))
  stub <- c("#!/bin/bash",
            "if [ \"$2\" = list ]; then printf '%s\\n' \"$STUB_BODIES\"; else echo \"GH-CREATE: $*\"; fi")
  writeLines(stub, file.path(d, "bin", "gh"))
  Sys.chmod(file.path(d, "bin", "gh"), "755")
  writeLines(run, file.path(d, "step.sh"))
  writeLines(c("lavaan", "\"0.7.5\""), file.path(d, "qc-history.csv"))
  drift <- c("drift: lavaan_version: recorded 0.7.4 -> now 0.7.5",
             "drift: num:MLR:chisq.scaled: recorded 3.2 -> now 3.3")
  go <- function(lines, bodies = "") {
    writeLines(lines, file.path(d, "alerts.txt"))
    withr::with_envvar(
      c(PATH = paste(file.path(d, "bin"), Sys.getenv("PATH"), sep = ":"), STUB_BODIES = bodies,
        GITHUB_SERVER_URL = "https://github.com", GITHUB_REPOSITORY = "Data-Wise/medfit", GITHUB_RUN_ID = "7"),
      withr::with_dir(d, suppressWarnings(system2("bash", c("-e", "step.sh"), stdout = TRUE, stderr = TRUE)))
    )
  }
  out <- go(c("gate: parity", drift, "env: lavaan: 0.7.4 -> 0.7.5")) # other alert lines are not drift items
  expect_null(attr(out, "status"))
  expect_match(out[1L], "GH-CREATE: issue create --title lavaan drift (lavaan 0.7.5): 2 item(s) changed --body",
               fixed = TRUE)
  body <- paste(out, collapse = "\n")
  expect_match(body, "- lavaan_version: recorded 0.7.4 -> now 0.7.5", fixed = TRUE)
  expect_match(body, "- num:MLR:chisq.scaled: recorded 3.2 -> now 3.3", fixed = TRUE)
  expect_false(grepl("gate: parity", body, fixed = TRUE))
  key <- sub(".*Drift key: ([0-9]+)\\..*", "\\1", paste(out, collapse = " "))
  expect_match(key, "^[0-9]+$")
  again <- go(drift, bodies = paste("an earlier body. Drift key:", key, "Opened"))
  expect_false(any(grepl("GH-CREATE", again, fixed = TRUE)))
  other <- go(drift, bodies = "an issue with another key. Drift key: 1. Opened") # a different drift is a new issue
  expect_true(any(grepl("GH-CREATE", other, fixed = TRUE)))
  none <- go(c("gate: parity", "env: lavaan: 0.7.4 -> 0.7.5"))
  expect_null(attr(none, "status"))
  expect_false(any(grepl("GH-CREATE", none, fixed = TRUE)))
})
