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
  skip_if_not_installed("yaml")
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
             lavaan_drift_checks = 95L, lavaan_drift_complete = TRUE, ...)
}
# the items the fixture results files are expected to hold (the real list is tests/sim/lavaan-drift-expected.csv)
drift_expected <- c("lavaan_version", "estimators_status", "num:MLR:chisq.scaled", "se:MLR")
drift_metrics <- function(d, gates = "lavaan-drift") env$qc_metrics(d, gates = gates, expected_items = drift_expected)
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
  expect_true(is.na(drift_metrics(d)$lavaan_drift))
  expect_true(is.na(drift_metrics(d)$lavaan_drift_checks))
  drift_results(d)
  # a shard whose gates summary does not list lavaan-drift never reads the file (it could be the committed baseline)
  expect_true(is.na(drift_metrics(d, gates = c("parity", "restoration"))$lavaan_drift))
  expect_true(is.na(drift_metrics(d, gates = character())$lavaan_drift_complete))
  m <- drift_metrics(d)
  expect_identical(m$lavaan_drift, "")
  expect_identical(m$lavaan_drift_checks, 4L)
  # a newer file wins over an older clean one; every item above its limit, and only those, is a line
  drift_results(d, moved = c("lavaan_version", "se:MLR"), date = "2026-12-13")
  m2 <- drift_metrics(d)
  expect_identical(m2$lavaan_drift,
                   "lavaan_version: recorded 0.7.4 -> now 0.7.5 ; se:MLR: recorded b=2 -> now b=3")
  # an edited pass column or a limit-widened row is judged by value and limit as well as by pass
  x <- utils::read.csv(file.path(d, "lavaan-drift-gate-2026-12-13.csv"), colClasses = "character")
  x$pass <- "TRUE"
  utils::write.csv(x, file.path(d, "lavaan-drift-gate-2026-12-14.csv"), row.names = FALSE)
  expect_match(drift_metrics(d)$lavaan_drift, "^lavaan_version: recorded")
  # a row with a non-numeric value counts as moved
  x$value[2L] <- "NA"
  utils::write.csv(x, file.path(d, "lavaan-drift-gate-2026-12-15.csv"), row.names = FALSE)
  expect_match(drift_metrics(d)$lavaan_drift, "estimators_status: recorded Supported -> now Supported", fixed = TRUE)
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
  line <- drift_metrics(d)$lavaan_drift
  expect_true(startsWith(line, paste0(item, ": recorded ")))
  expect_match(line, "outcome_08~predictor_08=0.120000", fixed = TRUE) # recorded
  expect_match(line, "outcome_08~predictor_08=0.130000", fixed = TRUE) # now
  expect_false(grepl("outcome_01~predictor_01", line, fixed = TRUE)) # the unmoved coefficients are not listed
  # a coefficient missing from the new vector is named too
  x$observed[2L] <- sub("|outcome_08~predictor_08=0.130000", "", obs, fixed = TRUE)
  utils::write.csv(x, file.path(d, "lavaan-drift-gate-2026-12-13.csv"), row.names = FALSE)
  expect_match(drift_metrics(d)$lavaan_drift, "outcome_08~predictor_08", fixed = TRUE)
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

test_that("QC-B: the row reads the drift results only when the shard's summary lists lavaan-drift", {
  d <- withr::local_tempdir()
  drift_results(d, moved = "lavaan_version")
  # a shard that did not run the gate: the summary has no lavaan-drift line, the committed baseline is not read
  row <- env$qc_row(c("parity        PASS  [y.csv]"), d, "abc", "dev")
  expect_true(is.na(row$lavaan_drift) && is.na(row$lavaan_drift_checks) && is.na(row$lavaan_drift_complete))
  row2 <- withr::with_envvar(c(QC_DRIFT_EXPECTED = withr::local_tempfile(fileext = ".csv")), {
    utils::write.csv(data.frame(item = drift_expected), Sys.getenv("QC_DRIFT_EXPECTED"), row.names = FALSE)
    env$qc_row(c("lavaan-drift  FAIL  [x.csv]", "QC-RESULTS lavaan-drift lavaan-drift-gate-2026-12-12.csv"), d,
               "abc", "dev")
  })
  expect_match(row2$lavaan_drift, "^lavaan_version: recorded")
  expect_true(row2$lavaan_drift_complete)
})

test_that("QC-B: the gate leaves gate_failures only for a complete results file with drift items", {
  d <- withr::local_tempdir()
  drift_results(d, moved = "lavaan_version")
  m <- drift_metrics(d)
  expect_true(m$lavaan_drift_complete)
  # 94 rows (one recorded item missing) with a real version drift: complete is FALSE ...
  x <- utils::read.csv(file.path(d, "lavaan-drift-gate-2026-12-12.csv"), colClasses = "character")
  utils::write.csv(x[-4L, ], file.path(d, "lavaan-drift-gate-2026-12-13.csv"), row.names = FALSE)
  short <- drift_metrics(d)
  expect_false(short$lavaan_drift_complete)
  expect_match(short$lavaan_drift, "^lavaan_version")
  # ... so the row still raises `gate: lavaan-drift` next to the drift line
  al <- env$qc_alerts(qc_fixture(`gate_lavaan-drift` = "FAIL", lavaan_drift = short$lavaan_drift,
                                 lavaan_drift_checks = 3L, lavaan_drift_complete = FALSE), qc_fixture())
  expect_identical(al$gate_failures, "lavaan-drift")
  expect_length(al$drift, 1L)
  # an extra row and a duplicated row are incomplete too
  padded <- rbind(x, transform(x[1L, ], check = "default_keys:extra"))
  utils::write.csv(padded, file.path(d, "lavaan-drift-gate-2026-12-14.csv"), row.names = FALSE)
  expect_false(drift_metrics(d)$lavaan_drift_complete)
  utils::write.csv(rbind(x[-4L, ], x[1L, ]), file.path(d, "lavaan-drift-gate-2026-12-15.csv"), row.names = FALSE)
  expect_false(drift_metrics(d)$lavaan_drift_complete)
  # complete TRUE (and a missing column is read as not complete)
  al2 <- env$qc_alerts(drift_fixture(), qc_fixture())
  expect_identical(al2$gate_failures, character())
  nocol <- drift_fixture()
  nocol$lavaan_drift_complete <- NULL
  expect_identical(env$qc_alerts(nocol, qc_fixture())$gate_failures, "lavaan-drift")
  # a results file without the columns the reader needs is not complete and not drift (NA from qc_safely)
  utils::write.csv(x[, c("check", "value")], file.path(d, "lavaan-drift-gate-2026-12-16.csv"), row.names = FALSE)
  expect_true(is.na(drift_metrics(d)$lavaan_drift_complete))
})

test_that("QC-B: a results file of the right size whose item set differs from the recorded one is not complete", {
  d <- withr::local_tempdir()
  drift_results(d, moved = "lavaan_version")
  x <- utils::read.csv(file.path(d, "lavaan-drift-gate-2026-12-12.csv"), colClasses = "character")
  # same row count, no duplicate, but one recorded item replaced by an unrecorded name: only the set comparison sees it
  x$check[x$check == "estimators_status"] <- "estimators_status_renamed"
  utils::write.csv(x, file.path(d, "lavaan-drift-gate-2026-12-13.csv"), row.names = FALSE)
  m <- drift_metrics(d)
  expect_identical(nrow(x), length(drift_expected))
  expect_false(anyDuplicated(x$check) > 0L)
  expect_false(m$lavaan_drift_complete)
  expect_match(m$lavaan_drift, "^lavaan_version")
})

test_that("QC-B: two shards with different drift strings keep both; any incomplete shard makes the row incomplete", {
  a <- qc_fixture(lavaan_drift = "item_a: recorded 1 -> now 2", lavaan_drift_complete = TRUE)
  b <- qc_fixture(lavaan_drift = "item_b: recorded x -> now y", lavaan_drift_complete = FALSE)
  m <- env$qc_merge(list(a, b))
  expect_identical(m$lavaan_drift, "item_a: recorded 1 -> now 2 ; item_b: recorded x -> now y")
  expect_false(as.logical(m$lavaan_drift_complete))
  same <- env$qc_merge(list(a, a))
  expect_identical(same$lavaan_drift, "item_a: recorded 1 -> now 2")
  expect_true(as.logical(same$lavaan_drift_complete))
})

test_that("QC-F: a structured string lists only the changed fields, so the line names what changed", {
  rec <- "estimator=ML,test=standard,se=standard,information=expected,fixed_x=C+X,meanstructure=FALSE,missing=listwise"
  obs <- sub("information=expected", "information=observed", rec, fixed = TRUE)
  obs <- sub("fixed_x=C+X", "fixed_x=X", obs, fixed = TRUE)
  expect_identical(env$qc_drift_values(rec, obs, 0),
                   c("information=expected,fixed_x=C+X", "information=observed,fixed_x=X"))
  # a field added or dropped is named
  expect_identical(env$qc_drift_values("a=1,b=2", "a=1", 0), c("b=2", "b=<absent>"))
  # text that is not a key=value list keeps the 120-character cut
  expect_identical(nchar(env$qc_drift_values(strrep("x", 300L), "y", 0)), c(123L, 1L))
})

test_that("QC-G: control characters in an alert component cannot start a new alert line", {
  d <- withr::local_tempdir()
  x <- data.frame(cell = "default_keys", check = c("lavaan_version", "default_keys:evil\ngate: parity"),
                  value = c(0, 1), limit = c(0, 0), pass = c(TRUE, FALSE),
                  expected = c("0.7.4", "a=1"), observed = c("0.7.4", "a=2\r\ngate: parity\n"))
  utils::write.csv(x, file.path(d, "lavaan-drift-gate-2026-12-12.csv"), row.names = FALSE)
  m <- env$qc_metrics(d, gates = "lavaan-drift", expected_items = x$check)
  expect_false(grepl("[[:cntrl:]]", m$lavaan_drift))
  al <- env$qc_alerts(qc_fixture(`gate_lavaan-drift` = "FAIL", lavaan_drift = m$lavaan_drift,
                                 lavaan_drift_complete = TRUE, blas = "x\ngate: parity"), qc_fixture())
  expect_false(any(grepl("[[:cntrl:]]", c(al$drift, al$env_changes, al$gate_failures))))
  expect_identical(al$gate_failures, character())
  # through qc-collect.R: no `gate: parity` line is created
  skip_if_not(nzchar(Sys.which("Rscript")))
  dd <- withr::local_tempdir()
  dir.create(file.path(dd, "rest"))
  utils::write.csv(qc_fixture(`gate_lavaan-drift` = "FAIL", lavaan_drift = "item: recorded 1 -> now 2\ngate: parity",
                              lavaan_drift_complete = TRUE, blas = "b\ngate: parity"),
                   file.path(dd, "rest", "qc-metrics-rest.csv"), row.names = FALSE)
  al_file <- file.path(dd, "alerts.txt")
  prev <- file.path(dd, "prev.csv")
  utils::write.csv(qc_fixture(), prev, row.names = FALSE)
  collect <- file.path(root, "tests", "sim", "qc-collect.R")
  system2(file.path(R.home("bin"), "Rscript"), c(collect, file.path(dd, "rest"), "--history", prev,
                                                 "--out", file.path(dd, "o.csv"), "--alerts", al_file),
          stdout = TRUE, stderr = TRUE)
  lines <- readLines(al_file)
  expect_false(any(grepl("^gate: ", lines)))
  expect_true(any(grepl("^drift: item: recorded", lines)))
})

test_that("QC-C: qc-collect.R stops when a shard directory contributes no metrics row", {
  skip_if_not(nzchar(Sys.which("Rscript")))
  d <- withr::local_tempdir()
  dir.create(file.path(d, "rest"))
  dir.create(file.path(d, "reliability")) # the shard's artifact is missing
  utils::write.csv(qc_fixture(), file.path(d, "rest", "qc-metrics-rest.csv"), row.names = FALSE)
  out <- suppressWarnings(system2(file.path(R.home("bin"), "Rscript"),
                                  c(file.path(root, "tests", "sim", "qc-collect.R"), file.path(d, "rest"),
                                    file.path(d, "reliability"), "--out", file.path(d, "o.csv"),
                                    "--alerts", file.path(d, "a.txt")), stdout = TRUE, stderr = TRUE))
  expect_gt(attr(out, "status"), 0L)
  expect_match(paste(out, collapse = " "), "no qc-metrics-*.csv", fixed = TRUE)
  expect_match(paste(out, collapse = " "), "reliability", fixed = TRUE)
  # a directory that does not exist is the same failure
  out2 <- suppressWarnings(system2(file.path(R.home("bin"), "Rscript"),
                                   c(file.path(root, "tests", "sim", "qc-collect.R"), file.path(d, "rest"),
                                     file.path(d, "nowhere"), "--out", file.path(d, "o.csv"),
                                     "--alerts", file.path(d, "a.txt")), stdout = TRUE, stderr = TRUE))
  expect_gt(attr(out2, "status"), 0L)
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
  run_shard <- function(moved, evidence = TRUE) {
    d <- withr::local_tempdir(.local_envir = parent.frame())
    res <- file.path(d, "rest", "results")
    dir.create(res, recursive = TRUE)
    drift_results(res, moved = moved)
    writeLines(c("", sprintf("lavaan-drift  %s  [x.csv]", if (length(moved)) "FAIL" else "PASS"),
                 if (evidence) "QC-RESULTS lavaan-drift lavaan-drift-gate-2026-12-12.csv",
                 "parity        PASS  [y.csv]"), file.path(res, "gates-summary-2026-12-12.txt"))
    metrics <- file.path(root, "tests", "sim", "qc-metrics.R")
    exp_file <- file.path(d, "expected.csv")
    utils::write.csv(data.frame(item = drift_expected), exp_file, row.names = FALSE)
    out <- system2(rscript, c(metrics, "rest", res), stdout = TRUE, stderr = TRUE,
                   env = paste0("QC_DRIFT_EXPECTED=", exp_file))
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
  # crash regression: the same baseline on disk, but the summary names no accepted results file for the gate, so the
  # drift items are not read and the failure stays a generic gate alert
  crashed <- run_shard(c("lavaan_version", "num:MLR:chisq.scaled"), evidence = FALSE)
  expect_true("gate: lavaan-drift" %in% crashed$lines)
  expect_false(any(grepl("^drift: ", crashed$lines)))
  expect_identical(crashed$history$`gate_lavaan-drift`, "FAIL")
})

test_that("qc-metrics.R with no gates summary: the drift shard writes a row without gate columns, other shards fail", {
  skip_if_not(nzchar(Sys.which("Rscript")))
  rscript <- file.path(R.home("bin"), "Rscript")
  metrics <- file.path(root, "tests", "sim", "qc-metrics.R")
  run <- function(shard) {
    d <- withr::local_tempdir(.local_envir = parent.frame())
    out <- suppressWarnings(system2(rscript, c(metrics, shard, d), stdout = TRUE, stderr = TRUE))
    list(status = if (is.null(attr(out, "status"))) 0L else attr(out, "status"),
         file = file.path(d, sprintf("qc-metrics-%s.csv", shard)))
  }
  drift <- run("drift")
  expect_identical(drift$status, 0L)
  expect_true(file.exists(drift$file))
  expect_false(any(grepl("^gate_", names(utils::read.csv(drift$file, check.names = FALSE)))))
  rest <- run("rest-1")
  expect_gt(rest$status, 0L)
  expect_false(file.exists(rest$file))
})

# the steps of one job of the qc-monthly workflow; the drift issue steps live in the `drift-issue` job and are run
# against a stub `gh`: one issue per drift, deduplicated by a key of the item names
drift_step <- function(job = "drift-issue") {
  wf <- file.path(root, ".github", "workflows", "qc-monthly.yaml")
  testthat::skip_if_not(file.exists(wf), "workflows are not shipped with the installed tests")
  testthat::skip_if_not_installed("yaml")
  jobs <- yaml::read_yaml(wf)$jobs
  # the workflow exists here (a source checkout): a renamed or removed job is a failure, never a skip
  testthat::expect_true(job %in% names(jobs), info = paste("job", job))
  steps <- jobs[[job]]$steps
  names <- vapply(steps, function(s) if (is.null(s$name)) NA_character_ else s$name, "")
  list(names = names, steps = steps, job = jobs[[job]], jobs = jobs)
}
step_run <- function(w, name) w$steps[[which(w$names == name)]]$run

test_that("QC-J: lavaan-drift has its own job; the rest shard does not run it, so a rest timeout cannot hide it", {
  w <- drift_step("gates")
  rest <- step_run(w, "Run the gates of this shard (--sim)")
  expect_match(rest, paste("gate-shards.R select \"${shard_name#rest-}\" \"$REST_SHARDS\"",
                           "--local-only --without=lavaan-drift"), fixed = TRUE)
  expect_match(rest, "--only \"$only\" --monthly --local-only", fixed = TRUE)
  expect_true(w$jobs$drift$`if` == w$jobs$gates$`if`) # runs on schedule, dispatch and a run-qc PR, like gates
  # the semopy oracle gate stays in the rest shard, with uv and the fail-instead-of-skip switch
  uv <- Filter(function(x) !is.null(x$uses) && grepl("setup-uv", x$uses), w$steps)
  expect_length(uv, 1L)
  expect_identical(uv[[1L]][["if"]], "startsWith(matrix.shard, 'rest-')")
  expect_identical(w$job$env$MEDFIT_SEMOPY_REQUIRED, "true")
  d <- drift_step("drift")
  runs <- unlist(lapply(d$steps, function(x) x$run))
  expect_identical(grep("run-gates.R", runs, value = TRUE),
                   "Rscript tests/sim/run-gates.R --sim --only lavaan-drift --monthly --local-only")
  expect_true(any(grepl("Rscript tests/sim/qc-metrics.R drift", runs, fixed = TRUE)))
  expect_false(any(grepl("setup-uv", vapply(d$steps, function(x) if (is.null(x$uses)) "" else x$uses, ""))))
  expect_identical(d$job[["runs-on"]], "ubuntu-24.04")
  expect_lte(d$job[["timeout-minutes"]], 30)
  expect_identical(d$job$env$NOT_CRAN, "true")
  up <- Filter(function(x) !is.null(x$uses) && startsWith(x$uses, "actions/upload-artifact@"), d$steps)
  expect_length(up, 1L)
  expect_identical(up[[1L]]$with$name, "qc-drift")
  expect_identical(up[[1L]][["if"]], "always()")
  expect_true(isTRUE(d$steps[[which(d$names == "Run the lavaan-drift gate (--sim)")]][["continue-on-error"]]))
  expect_match(step_run(d, "Fail PR run when the drift gate failed"), "steps.gate.outcome", fixed = TRUE)
})

test_that("QC-J: drift-issue reads the drift artifact, never pushes history, and fails closed", {
  w <- drift_step("drift-issue")
  expect_identical(w$job$needs, "drift")
  expect_identical(w$job$permissions$issues, "write")
  all_runs <- paste(unlist(lapply(w$steps, function(x) x$run)), collapse = "\n")
  expect_false(grepl("qc-results", all_runs, fixed = TRUE))
  expect_false(grepl("git push|git checkout|git commit", all_runs))
  dl <- Filter(function(x) !is.null(x$uses) && startsWith(x$uses, "actions/download-artifact@"), w$steps)
  expect_identical(dl[[1L]]$with$name, "qc-drift") # a missing artifact fails the download, and so the job
  collect <- step_run(w, "Compute the drift alerts")
  expect_match(collect, "qc-collect.R shards/qc-drift --history none", fixed = TRUE)
  expect_match(w$job[["if"]], "needs.drift.result != 'skipped'", fixed = TRUE)
  expect_match(w$job[["if"]], "github.event_name != 'pull_request'", fixed = TRUE)
})

test_that("QC-J: job conditions per trigger: always() downstream, no issue or history on a pull request, same ref", {
  jobs <- drift_step()$jobs
  # drift-issue and publish run after a failed or cancelled upstream job (always()), never on a pull_request run
  for (j in c("drift-issue", "publish")) {
    expect_match(jobs[[j]][["if"]], "^always\\(\\) && github\\.event_name != 'pull_request' && ")
  }
  expect_match(jobs[["drift-issue"]][["if"]], "needs.drift.result != 'skipped'", fixed = TRUE)
  expect_match(jobs$publish[["if"]], "needs.gates.result != 'skipped'", fixed = TRUE)
  # the gates and the drift job run on the label that pulls a run forward; no other job may
  expect_match(jobs$gates[["if"]], "github.event.label.name == 'run-qc'", fixed = TRUE)
  expect_false(grepl("run-qc", jobs[["drift-issue"]][["if"]], fixed = TRUE))
  expect_false(grepl("run-qc", jobs$publish[["if"]], fixed = TRUE))
  # the jobs that read the repository's scripts check out the ref the run is about, not a fixed branch
  for (j in c("drift-issue", "publish")) {
    co <- Filter(function(x) !is.null(x$uses) && startsWith(x$uses, "actions/checkout@"), jobs[[j]]$steps)
    expect_identical(co[[1L]]$with$ref, "${{ inputs.ref || 'dev' }}")
  }
  # the compute step writes the two files the issue steps read; a rename would make them exit quietly (no alerts.txt)
  w <- drift_step("drift-issue")
  collect <- step_run(w, "Compute the drift alerts")
  expect_match(collect, "--out drift-row.csv --alerts alerts.txt", fixed = TRUE)
  for (nm in c("Open one issue per drift (deduplicated)",
               "Open a gate issue when the drift gate itself failed (deduplicated)")) {
    expect_match(step_run(w, nm), "[ ! -f alerts.txt ]", fixed = TRUE)
  }
  expect_match(step_run(w, "Open one issue per drift (deduplicated)"), "drift-row.csv", fixed = TRUE)
})

test_that("QC-J: publish needs gates and drift, collects all three shards, and opens no drift issue", {
  w <- drift_step("publish")
  expect_setequal(unlist(w$job$needs), c("gates", "drift"))
  expect_false("Open one issue per drift (deduplicated)" %in% w$names)
  all_runs <- paste(unlist(lapply(w$steps, function(x) x$run)), collapse = "\n")
  expect_false(grepl("lavaan drift (lavaan", all_runs, fixed = TRUE))
  expect_match(step_run(w, "Merge the shards, append, and compute alerts"),
               paste("qc-collect.R shards/qc-rest-1 shards/qc-rest-2 shards/qc-rest-3",
                     "shards/qc-reliability shards/qc-drift"), fixed = TRUE)
  # the drift gate's own failure is the drift-issue job's: publish's generic gate issue leaves it out
  issues <- step_run(w, "Open issues for alerts (one per cause, deduplicated)")
  expect_match(issues, "grep -vxF 'lavaan-drift'", fixed = TRUE)
})

test_that("the qc-monthly drift-issue job has one drift issue step and publish's final step reads only `gate:` lines", {
  w <- drift_step()
  expect_identical(sum(w$names %in% "Open one issue per drift (deduplicated)", na.rm = TRUE), 1L)
  st <- w$steps[[which(w$names == "Open one issue per drift (deduplicated)")]]
  run <- st$run
  expect_identical(st[["if"]], "${{ !cancelled() }}") # QC-D: also runs after an earlier step failed
  expect_match(run, "lavaan drift (lavaan $ver): $k item(s) changed", fixed = TRUE)
  expect_match(run, "gh issue list --limit 1000 --state all --search", fixed = TRUE)
  lookup <- grep("gh issue list", strsplit(run, "\n", fixed = TRUE)[[1L]], value = TRUE)
  expect_length(lookup, 1L)
  expect_false(grepl("|| true", lookup, fixed = TRUE)) # a failed lookup fails the step
  expect_match(run, "tests/sim/lavaan-drift-expected.csv", fixed = TRUE)
  expect_match(run, "Rscript tests/sim/lavaan-drift-gate.R --record", fixed = TRUE)
  final <- step_run(drift_step("publish"), "Fail the run when a gate failed")
  expect_match(final, "grep -q '^gate: ' alerts.txt", fixed = TRUE)
  expect_false(grepl("drift", final, fixed = TRUE)) # a drift never turns the whole run red
})

test_that("QC-D: the history step removes the workspace copy before checking out qc-results", {
  w <- drift_step("publish")
  run <- w$steps[[which(w$names == "Publish the history to qc-results")]]$run
  expect_true(regexpr("cp qc-history.csv \"$RUNNER_TEMP/qc/\"", run, fixed = TRUE) <
                regexpr("rm -f qc-history.csv", run, fixed = TRUE))
  rm_at <- regexpr("rm -f qc-history.csv", run, fixed = TRUE)
  expect_true(rm_at < regexpr("git checkout -B qc-results", run, fixed = TRUE))
  expect_true(rm_at < regexpr("git checkout --orphan", run, fixed = TRUE))
})

test_that("QC-D: the workflow header says what a labeled pull-request run does", {
  wf <- file.path(root, ".github", "workflows", "qc-monthly.yaml")
  testthat::skip_if_not(file.exists(wf), "workflows are not shipped with the installed tests")
  txt <- gsub("\n# ", " ", paste(readLines(wf), collapse = "\n"), fixed = TRUE)
  expect_false(grepl("publishes nothing", txt, fixed = TRUE))
  expect_match(txt, "uploads artifacts but opens no issue and pushes no history", fixed = TRUE)
})

test_that("the drift step: one issue per drift, exact-key dedupe, a failed lookup fails, a missing file is quiet", {
  skip_on_os("windows")
  skip_if_not(nzchar(Sys.which("bash")))
  w <- drift_step()
  run <- w$steps[[which(w$names == "Open one issue per drift (deduplicated)")]]$run
  d <- withr::local_tempdir()
  dir.create(file.path(d, "bin"))
  stub <- c("#!/bin/bash", "echo \"$*\" >> \"$STUB_LOG\"",
            "if [ \"$2\" = list ]; then",
            "  if [ -n \"$STUB_FAIL\" ]; then echo 'gh: lookup failed' >&2; exit 1; fi",
            "  printf '%s\\n' \"$STUB_BODIES\"",
            "else echo \"GH-CREATE: $*\"; fi")
  writeLines(stub, file.path(d, "bin", "gh"))
  Sys.chmod(file.path(d, "bin", "gh"), "755")
  writeLines(run, file.path(d, "step.sh"))
  writeLines(c("lavaan", "\"0.7.5\""), file.path(d, "drift-row.csv"))
  drift <- c("drift: lavaan_version: recorded 0.7.4 -> now 0.7.5",
             "drift: num:MLR:chisq.scaled: recorded 3.2 -> now 3.3")
  go <- function(lines, bodies = "", fail = "", alerts = TRUE) {
    unlink(file.path(d, c("alerts.txt", "gh.log")))
    if (alerts) writeLines(lines, file.path(d, "alerts.txt"))
    out <- withr::with_envvar(
      c(PATH = paste(file.path(d, "bin"), Sys.getenv("PATH"), sep = ":"), STUB_BODIES = bodies, STUB_FAIL = fail,
        STUB_LOG = file.path(d, "gh.log"), GITHUB_SERVER_URL = "https://github.com",
        GITHUB_REPOSITORY = "Data-Wise/medfit", GITHUB_RUN_ID = "7"),
      withr::with_dir(d, suppressWarnings(system2("bash", c("-e", "step.sh"), stdout = TRUE, stderr = TRUE)))
    )
    list(out = out, status = if (is.null(attr(out, "status"))) 0L else attr(out, "status"),
         created = any(grepl("GH-CREATE", out, fixed = TRUE)),
         log = if (file.exists(file.path(d, "gh.log"))) readLines(file.path(d, "gh.log")) else character())
  }
  first <- go(c("gate: parity", drift, "env: lavaan: 0.7.4 -> 0.7.5")) # other alert lines are not drift items
  expect_identical(first$status, 0L)
  expect_true(first$created)
  expect_match(first$out[1L], "GH-CREATE: issue create --title lavaan drift (lavaan 0.7.5): 2 item(s) changed --body",
               fixed = TRUE)
  # the exact lookup: limit, state, search text, JSON field and jq filter
  expect_identical(first$log[1L], paste("issue list --limit 1000 --state all --search",
                                        "lavaan drift (lavaan 0.7.5) in:title --json body -q .[].body"))
  body <- paste(first$out, collapse = "\n")
  expect_match(body, "- lavaan_version: recorded 0.7.4 -> now 0.7.5", fixed = TRUE)
  expect_match(body, "- num:MLR:chisq.scaled: recorded 3.2 -> now 3.3", fixed = TRUE)
  expect_false(grepl("gate: parity", body, fixed = TRUE))
  expect_match(body, "\nDrift key: [0-9]+\n", perl = TRUE) # the marker is a line of its own
  key <- sub(".*\nDrift key: ([0-9]+)\n.*", "\\1", body)
  # the same drift again: no issue
  again <- go(drift, bodies = paste0("an earlier body.\nDrift key: ", key, "\nOpened by the workflow."))
  expect_identical(again$status, 0L)
  expect_false(again$created)
  # the value digits do not change the key: the same items with other numbers are the same drift
  digits <- go(c("drift: lavaan_version: recorded 0.7.4 -> now 0.7.5",
                 "drift: num:MLR:chisq.scaled: recorded 9.9 -> now 8.8"),
               bodies = paste0("Drift key: ", key, "\n"))
  expect_false(digits$created)
  # a key that only shares a prefix (or extends it) is a different drift
  for (other in c(paste0(key, "9"), substr(key, 1L, nchar(key) - 1L), paste0("9", key))) {
    r <- go(drift, bodies = paste0("Drift key: ", other, "\nmore"))
    expect_true(r$created, info = other)
  }
  # another item moving is a new drift
  more <- go(c(drift, "drift: se:MLR: recorded b=2 -> now b=3"), bodies = paste0("Drift key: ", key, "\n"))
  expect_true(more$created)
  # a failed lookup fails the step and opens nothing
  fail <- go(drift, fail = "1")
  expect_gt(fail$status, 0L)
  expect_false(fail$created)
  # no alerts.txt, or no drift lines: quiet success
  expect_identical(go(character(), alerts = FALSE)$status, 0L)
  none <- go(c("gate: parity", "env: lavaan: 0.7.4 -> 0.7.5"))
  expect_identical(none$status, 0L)
  expect_false(none$created)
  expect_length(none$log, 0L) # without drift lines gh is never called
})

test_that("QC-J: the drift gate's own failure opens one generic issue, deduplicated on its exact title", {
  skip_on_os("windows")
  skip_if_not(nzchar(Sys.which("bash")))
  w <- drift_step("drift-issue")
  run <- step_run(w, "Open a gate issue when the drift gate itself failed (deduplicated)")
  step_name <- "Open a gate issue when the drift gate itself failed (deduplicated)"
  expect_identical(w$steps[[which(w$names == step_name)]][["if"]], "${{ !cancelled() }}")
  d <- withr::local_tempdir()
  dir.create(file.path(d, "bin"))
  stub <- c("#!/bin/bash", "echo \"$*\" >> \"$STUB_LOG\"",
            "if [ \"$2\" = list ]; then",
            "  if [ -n \"$STUB_FAIL\" ]; then echo 'gh: lookup failed' >&2; exit 1; fi",
            "  printf '%s\\n' \"$STUB_TITLES\"",
            "else echo \"GH-CREATE: $*\"; fi")
  writeLines(stub, file.path(d, "bin", "gh"))
  Sys.chmod(file.path(d, "bin", "gh"), "755")
  writeLines(run, file.path(d, "step.sh"))
  go <- function(lines, titles = "", fail = "", alerts = TRUE) {
    unlink(file.path(d, c("alerts.txt", "gh.log")))
    if (alerts) writeLines(lines, file.path(d, "alerts.txt"))
    out <- withr::with_envvar(
      c(PATH = paste(file.path(d, "bin"), Sys.getenv("PATH"), sep = ":"), STUB_TITLES = titles, STUB_FAIL = fail,
        STUB_LOG = file.path(d, "gh.log"), GITHUB_SERVER_URL = "https://github.com",
        GITHUB_REPOSITORY = "Data-Wise/medfit", GITHUB_RUN_ID = "7"),
      withr::with_dir(d, suppressWarnings(system2("bash", c("-e", "step.sh"), stdout = TRUE, stderr = TRUE)))
    )
    list(status = if (is.null(attr(out, "status"))) 0L else attr(out, "status"),
         created = any(grepl("GH-CREATE", out, fixed = TRUE)), out = out,
         log = if (file.exists(file.path(d, "gh.log"))) readLines(file.path(d, "gh.log")) else character())
  }
  title <- "QC gate failing on dev: lavaan-drift"
  first <- go(c("drift: lavaan_version: recorded 0.7.4 -> now 0.7.5", "gate: lavaan-drift"))
  expect_identical(first$status, 0L)
  expect_true(first$created)
  expect_match(first$out[1L], paste0("GH-CREATE: issue create --title ", title, " --body"), fixed = TRUE)
  expect_identical(first$log[1L], paste("issue list --limit 1000 --state open --search",
                                        "QC gate failing on dev: lavaan-drift in:title --json title -q .[].title"))
  # an open issue with exactly this title: nothing new; one that only contains it is a different issue
  expect_false(go("gate: lavaan-drift", titles = title)$created)
  expect_true(go("gate: lavaan-drift", titles = paste0(title, ",restoration"))$created)
  # a failed lookup fails the step and opens nothing
  fail <- go("gate: lavaan-drift", fail = "1")
  expect_gt(fail$status, 0L)
  expect_false(fail$created)
  # other gates' lines are not this job's business; no alerts file is a quiet exit
  other <- go(c("gate: parity", "env: lavaan: 0.7.4 -> 0.7.5"))
  expect_false(other$created)
  expect_length(other$log, 0L)
  expect_identical(go(character(), alerts = FALSE)$status, 0L)
})

test_that("QC-L: the generic drift issue matches the gate lavaan-drift only, not one whose id starts with it", {
  skip_on_os("windows")
  skip_if_not(nzchar(Sys.which("bash")))
  w <- drift_step("drift-issue")
  run <- step_run(w, "Open a gate issue when the drift gate itself failed (deduplicated)")
  d <- withr::local_tempdir()
  dir.create(file.path(d, "bin"))
  writeLines(c("#!/bin/bash", "echo \"$*\" >> \"$STUB_LOG\"",
               "if [ \"$2\" = list ]; then exit 0; else echo \"GH-CREATE: $*\"; fi"), file.path(d, "bin", "gh"))
  Sys.chmod(file.path(d, "bin", "gh"), "755")
  writeLines(run, file.path(d, "step.sh"))
  go <- function(lines) {
    unlink(file.path(d, "gh.log"))
    writeLines(lines, file.path(d, "alerts.txt"))
    out <- withr::with_envvar(
      c(PATH = paste(file.path(d, "bin"), Sys.getenv("PATH"), sep = ":"), STUB_LOG = file.path(d, "gh.log"),
        GITHUB_SERVER_URL = "https://github.com", GITHUB_REPOSITORY = "Data-Wise/medfit", GITHUB_RUN_ID = "7"),
      withr::with_dir(d, suppressWarnings(system2("bash", c("-e", "step.sh"), stdout = TRUE, stderr = TRUE)))
    )
    any(grepl("GH-CREATE", out, fixed = TRUE))
  }
  # both spellings of the gate's own failure open the issue
  expect_true(go("gate: lavaan-drift"))
  expect_true(go("gate: lavaan-drift (did not run)"))
  # another gate whose id merely starts with `lavaan-drift` is publish's business (its filter is an exact match)
  expect_false(go("gate: lavaan-drift-x"))
  expect_false(go("gate: lavaan-driftx (did not run)"))
  expect_false(go("gate: parity"))
})

# ---- review round on the workflow split (QC-K): stub `gh`, permissions, concurrency, exact graph ----

# a stub `gh` in `d/bin`: logs argv; `issue list` prints STUB_TITLES (or fails when STUB_FAIL is set); `create` echoes
stub_gh <- function(d) {
  dir.create(file.path(d, "bin"), showWarnings = FALSE)
  writeLines(c("#!/bin/bash", "echo \"$*\" >> \"$STUB_LOG\"",
               "if [ \"$2\" = list ]; then",
               "  if [ -n \"$STUB_FAIL\" ]; then echo 'gh: lookup failed' >&2; exit 1; fi",
               "  printf '%s\\n' \"$STUB_TITLES\"",
               "else echo \"GH-CREATE: $*\"; fi"), file.path(d, "bin", "gh"))
  Sys.chmod(file.path(d, "bin", "gh"), "755")
}
# run a step's script with `bash -e` in `d` (alerts.txt from `lines` unless NULL); returns status, create flag, log
run_stub_step <- function(d, run, lines, titles = "", fail = "") {
  writeLines(run, file.path(d, "step.sh"))
  unlink(file.path(d, c("alerts.txt", "gh.log")))
  if (!is.null(lines)) writeLines(lines, file.path(d, "alerts.txt"))
  out <- withr::with_envvar(
    c(PATH = paste(file.path(d, "bin"), Sys.getenv("PATH"), sep = ":"), STUB_TITLES = titles, STUB_FAIL = fail,
      STUB_LOG = file.path(d, "gh.log"), GITHUB_SERVER_URL = "https://github.com",
      GITHUB_REPOSITORY = "Data-Wise/medfit", GITHUB_RUN_ID = "7"),
    withr::with_dir(d, suppressWarnings(system2("bash", c("-e", "step.sh"), stdout = TRUE, stderr = TRUE)))
  )
  list(status = if (is.null(attr(out, "status"))) 0L else attr(out, "status"),
       created = any(grepl("GH-CREATE", out, fixed = TRUE)), out = out,
       log = if (file.exists(file.path(d, "gh.log"))) readLines(file.path(d, "gh.log")) else character())
}

test_that("QC-K: publish's gate issue is not suppressed by the drift job's issue, and a failed lookup fails the step", {
  skip_on_os("windows")
  skip_if_not(nzchar(Sys.which("bash")))
  run <- step_run(drift_step("publish"), "Open issues for alerts (one per cause, deduplicated)")
  d <- withr::local_tempdir()
  stub_gh(d)
  drift_title <- "QC gate failing on dev: lavaan-drift"
  parity <- "QC gate failing on dev: parity"
  # an open drift-generic issue does NOT suppress a parity issue; an open parity issue still does
  expect_true(run_stub_step(d, run, "gate: parity", titles = drift_title)$created)
  expect_false(run_stub_step(d, run, "gate: parity", titles = parity)$created)
  expect_false(run_stub_step(d, run, "gate: parity", titles = paste(drift_title, parity, sep = "\n"))$created)
  first <- run_stub_step(d, run, "gate: parity")
  expect_true(first$created)
  expect_match(first$out[1L], "GH-CREATE: issue create --title QC gate failing on dev: parity --body", fixed = TRUE)
  expect_identical(first$log[1L], paste("issue list --limit 1000 --state open --search",
                                        "QC gate failing on dev in:title --json title -q .[].title"))
  # the drift gate's own failure is the drift-issue job's: no issue from publish
  only <- run_stub_step(d, run, "gate: lavaan-drift")
  expect_false(only$created)
  expect_identical(only$status, 0L)
  # a failed lookup fails the step and opens nothing (it must not read as "no issue yet")
  bad <- run_stub_step(d, run, "gate: parity", fail = "1")
  expect_gt(bad$status, 0L)
  expect_false(bad$created)
})

test_that("QC-K: publish's environment issue: exact-title dedupe, and a failed lookup fails the step", {
  skip_on_os("windows")
  skip_if_not(nzchar(Sys.which("bash")))
  run <- step_run(drift_step("publish"), "Open issues for alerts (one per cause, deduplicated)")
  d <- withr::local_tempdir()
  stub_gh(d)
  env_line <- "env: lavaan: 0.7.4 -> 0.7.5"
  first <- run_stub_step(d, run, env_line)
  expect_true(first$created)
  title <- sub("^GH-CREATE: issue create --title (.*) --body .*$", "\\1", first$out[1L])
  expect_match(title, "^QC environment changed \\([0-9]+\\): lavaan: 0.7.4 -> 0.7.5$")
  expect_match(first$log[1L], paste0("^issue list --limit 1000 --state all --search QC environment changed ",
                                     "\\([0-9]+\\) in:title --json title -q \\.\\[\\]\\.title$"))
  expect_false(run_stub_step(d, run, env_line, titles = title)$created)
  expect_true(run_stub_step(d, run, env_line, titles = paste0(title, "9"))$created) # only the exact title dedupes
  bad <- run_stub_step(d, run, env_line, fail = "1")
  expect_gt(bad$status, 0L)
  expect_false(bad$created)
})

test_that("QC-K: a drift job that never ran the gate, or failed, still produces the drift gate issue", {
  skip_on_os("windows")
  skip_if_not(nzchar(Sys.which("Rscript")))
  w <- drift_step("drift-issue")
  compute <- step_run(w, "Compute the drift alerts")
  issue <- step_run(w, "Open a gate issue when the drift gate itself failed (deduplicated)")
  go <- function(row, drift_result = "success") {
    d <- withr::local_tempdir(.local_envir = parent.frame())
    dir.create(file.path(d, "shards", "qc-drift"), recursive = TRUE)
    file.symlink(file.path(root, "tests"), file.path(d, "tests"))
    utils::write.csv(row, file.path(d, "shards", "qc-drift", "qc-metrics-drift.csv"), row.names = FALSE)
    script <- gsub("${{ needs.drift.result }}", drift_result, compute, fixed = TRUE)
    writeLines(script, file.path(d, "compute.sh"))
    out <- withr::with_dir(d, suppressWarnings(system2("bash", c("-e", "compute.sh"), stdout = TRUE, stderr = TRUE)))
    list(status = if (is.null(attr(out, "status"))) 0L else attr(out, "status"), d = d,
         lines = readLines(file.path(d, "alerts.txt")))
  }
  ran <- qc_fixture(`gate_lavaan-drift` = "PASS", lavaan_drift = "", lavaan_drift_checks = 95L,
                    lavaan_drift_complete = TRUE)
  ok <- go(ran)
  expect_identical(ok$status, 0L)
  expect_false(any(grepl("^gate: ", ok$lines))) # a clean drift run: no alert
  # no gate_lavaan-drift column: the metrics row was written without a summary line for the gate
  none <- go(qc_fixture())
  expect_identical(none$status, 0L)
  expect_true("gate: lavaan-drift (did not run)" %in% none$lines)
  # the drift job failed (for example after the gate step) although the row looks clean
  failed <- go(ran, drift_result = "failure")
  expect_true("gate: lavaan-drift (did not run)" %in% failed$lines)
  # the gate itself failed: qc-collect already writes the plain line, the compute step adds nothing
  fail_row <- qc_fixture(`gate_lavaan-drift` = "FAIL", lavaan_drift = "", lavaan_drift_checks = 95L,
                         lavaan_drift_complete = TRUE)
  expect_identical(go(fail_row)$lines, "gate: lavaan-drift")
  # and the generic step opens the issue for either line, deduplicated on the exact title
  skip_if_not(nzchar(Sys.which("bash")))
  d <- withr::local_tempdir()
  stub_gh(d)
  title <- "QC gate failing on dev: lavaan-drift"
  for (line in c("gate: lavaan-drift", "gate: lavaan-drift (did not run)")) {
    r <- run_stub_step(d, issue, line)
    expect_true(r$created, info = line)
    expect_match(r$out[1L], paste0("GH-CREATE: issue create --title ", title, " --body"), fixed = TRUE, info = line)
    expect_false(run_stub_step(d, issue, line, titles = title)$created, info = line)
    expect_true(run_stub_step(d, issue, line, fail = "1")$status > 0L, info = line)
  }
  expect_identical(run_stub_step(d, issue, "gate: lavaan-drift", titles = title)$log[1L],
                   paste("issue list --limit 1000 --state open --search",
                         "QC gate failing on dev: lavaan-drift in:title --json title -q .[].title"))
})

test_that("QC-K: permissions are least-privilege per job: producers read, drift-issue writes issues, publish pushes", {
  wf <- drift_step()
  top <- yaml::read_yaml(file.path(root, ".github", "workflows", "qc-monthly.yaml"))
  expect_identical(top$permissions, list(contents = "read"))
  jobs <- wf$jobs
  expect_identical(jobs$gates$permissions, list(contents = "read"))
  expect_identical(jobs$drift$permissions, list(contents = "read"))
  expect_identical(jobs[["drift-issue"]]$permissions, list(contents = "read", issues = "write"))
  expect_identical(jobs$publish$permissions, list(contents = "write", issues = "write"))
  # the pull-request path runs gates and drift only: neither can write
  for (j in c("gates", "drift")) expect_false(any(unlist(jobs[[j]]$permissions) == "write"), info = j)
})

test_that("QC-K: runs do not overlap except a pull-request run, which has its own group", {
  skip_if_not_installed("yaml")
  top <- yaml::read_yaml(file.path(root, ".github", "workflows", "qc-monthly.yaml"))
  expect_identical(top$concurrency$group,
                   "qc-monthly-${{ github.event_name == 'pull_request' && github.run_id || 'publish' }}")
  expect_false(isTRUE(top$concurrency[["cancel-in-progress"]]))
  expect_true("cancel-in-progress" %in% names(top$concurrency)) # stated, not left to a default
})

test_that("QC-K: the header documents the cancelled drift job, the artifact dependency and the rest timeout", {
  wf <- file.path(root, ".github", "workflows", "qc-monthly.yaml")
  testthat::skip_if_not(file.exists(wf), "workflows are not shipped with the installed tests")
  txt <- gsub("\n# ", " ", paste(readLines(wf), collapse = "\n"), fixed = TRUE)
  expect_match(txt, "cancelled drift job fails drift-issue loudly through the missing qc-drift artifact", fixed = TRUE)
  expect_match(txt, "missing qc-drift artifact blocks the history row of publish", fixed = TRUE)
  expect_match(txt, "49018848051", fixed = TRUE)
})

test_that("QC-K: the job graph is pinned exactly: conditions, artifact names and paths, the PR failure step", {
  jobs <- drift_step()$jobs
  expect_identical(jobs$gates[["if"]], "github.event_name != 'pull_request' || github.event.label.name == 'run-qc'")
  expect_identical(jobs$drift[["if"]], jobs$gates[["if"]])
  expect_identical(jobs[["drift-issue"]][["if"]],
                   "always() && github.event_name != 'pull_request' && needs.drift.result != 'skipped'")
  expect_identical(jobs$publish[["if"]],
                   "always() && github.event_name != 'pull_request' && needs.gates.result != 'skipped'")
  expect_identical(jobs[["drift-issue"]]$needs, "drift")
  uses <- function(job, prefix) Filter(function(x) !is.null(x$uses) && startsWith(x$uses, prefix), jobs[[job]]$steps)
  up <- uses("drift", "actions/upload-artifact@")[[1L]]
  expect_identical(up$with$name, "qc-drift")
  expect_match(up$with$path, "tests/sim/results/qc-metrics-*.csv", fixed = TRUE)
  expect_match(up$with$path, "tests/sim/results/lavaan-drift-gate-*.csv", fixed = TRUE)
  dl <- uses("drift-issue", "actions/download-artifact@")[[1L]]
  expect_identical(dl$with$name, "qc-drift")
  expect_identical(dl$with$path, "shards/qc-drift")
  pub <- uses("publish", "actions/download-artifact@")[[1L]]
  expect_identical(pub$with$pattern, "qc-*")
  expect_identical(pub$with$path, "shards")
  # the pull-request failure step of the drift job
  names <- vapply(jobs$drift$steps, function(s) if (is.null(s$name)) "" else s$name, "")
  st <- jobs$drift$steps[[which(names == "Fail PR run when the drift gate failed")]]
  expect_identical(st[["if"]], "always() && github.event_name == 'pull_request'")
  expect_match(st$run, "[ \"${{ steps.gate.outcome }}\" = failure ]", fixed = TRUE)
  expect_match(st$run, "exit 1", fixed = TRUE)
  # a missing job is a failure here, never a skip (a source checkout has the workflow)
  expect_setequal(names(jobs), c("gates", "drift", "drift-issue", "publish"))
})

# ---- the rest gates run in time-balanced shards (rest-1 .. rest-k); every gate runs in exactly one job ----

# the gates that reliability, the rest shards (as select <i> <k> picks them) and the drift job run together, and the
# problems with that union against `expected` (a gate no job runs, a gate two jobs run, an unknown gate)
qc_shard_union <- function(k, expected, picked = NULL) {
  gs <- new.env()
  withr::with_dir(root, sys.source(file.path(root, "scripts", "gate-shards.R"), envir = gs))
  if (is.null(picked)) {
    picked <- withr::with_dir(root, lapply(seq_len(k), function(i) {
      gs$plan_shards(k, include_local = TRUE, without = "lavaan-drift")$gates[[i]]
    }))
  }
  ran <- c("reliability", unlist(picked), "lavaan-drift")
  as.character(gs$union_problems(ran, expected))
}

test_that("QC-S: reliability, the rest shards and drift run every gate of gates.csv exactly once", {
  wf <- file.path(root, ".github", "workflows", "qc-monthly.yaml")
  skip_if_not(file.exists(wf) && file.exists(file.path(root, "scripts", "gate-shards.R")),
              "workflow or scripts not shipped here")
  skip_if_not_installed("yaml")
  gates <- yaml::read_yaml(wf)$jobs$gates
  shards <- unlist(gates$strategy$matrix$shard)
  rest <- grep("^rest-[0-9]+$", shards, value = TRUE)
  k <- length(rest)
  expect_identical(shards, c("reliability", paste0("rest-", seq_len(k))))   # numbered 1..k, no gap, nothing else
  expect_gte(k, 2L)
  expect_identical(gates$env$REST_SHARDS, as.character(k))                  # the select count equals the matrix size
  # sem-reliability.R reads SHARD and SHARDS as its own partition count: the job env must not set either
  expect_false(any(c("SHARD", "SHARDS") %in% names(gates$env)))
  expect_identical(gates$`timeout-minutes`, 90L)                            # twolevel-equal-size alone is 28 to 53 min
  ids <- utils::read.csv(file.path(root, "tests", "sim", "gates.csv"), stringsAsFactors = FALSE)$gate
  expect_identical(qc_shard_union(k, ids), character())
  # the workflow's own command line: what each shard runs is what `select` returns, never the whole set
  rscript <- file.path(R.home("bin"), "Rscript")
  skip_on_cran()
  picked <- lapply(seq_len(k), function(i) {
    args <- c("scripts/gate-shards.R", "select", i, k, "--local-only", "--without=lavaan-drift")
    out <- withr::with_dir(root, suppressWarnings(system2(rscript, args, stdout = TRUE, stderr = FALSE)))
    expect_null(attr(out, "status"), info = paste("select", i, k))
    strsplit(trimws(out), ",", fixed = TRUE)[[1L]]
  })
  expect_identical(qc_shard_union(k, ids, picked), character())
  expect_false("lavaan-drift" %in% unlist(picked))
  expect_true(all(c("twolevel-equal-size", "semopy") %in% unlist(picked)))  # the local-only and monthly gates are in
})

test_that("QC-S planted defects: a dropped, a duplicated and an unknown gate and a wrong SHARDS count are caught", {
  skip_if_not(file.exists(file.path(root, "scripts", "gate-shards.R")), "scripts not shipped here")
  ids <- utils::read.csv(file.path(root, "tests", "sim", "gates.csv"), stringsAsFactors = FALSE)$gate
  good <- withr::with_dir(root, {
    gs <- new.env()
    sys.source("scripts/gate-shards.R", envir = gs)
    gs$plan_shards(3L, include_local = TRUE, without = "lavaan-drift")$gates
  })
  expect_identical(qc_shard_union(3L, ids, good), character())
  victim <- good[[2L]][1L]
  dropped <- good
  dropped[[2L]] <- setdiff(dropped[[2L]], victim)
  expect_match(qc_shard_union(3L, ids, dropped), paste("run by no shard:", victim), fixed = TRUE)
  dup <- good
  dup[[3L]] <- c(dup[[3L]], "parity")
  expect_match(qc_shard_union(3L, ids, dup), "more than one shard: parity", fixed = TRUE)
  expect_match(qc_shard_union(3L, ids, c(good, list("not-a-gate"))), "unexpected gate(s): not-a-gate", fixed = TRUE)
  # SHARDS = 2 against a matrix of three (or the reverse) leaves a partition that is not the matrix's
  two <- withr::with_dir(root, {
    gs <- new.env()
    sys.source("scripts/gate-shards.R", envir = gs)
    gs$plan_shards(2L, include_local = TRUE, without = "lavaan-drift")$gates
  })
  expect_false(identical(two[[1L]], good[[1L]]))
  expect_match(qc_shard_union(3L, ids, two[1L]), "run by no shard", fixed = TRUE)
})

test_that("QC-S: publish names every shard artifact, and the drift artifact, so a missing one fails closed", {
  wf <- file.path(root, ".github", "workflows", "qc-monthly.yaml")
  skip_if_not(file.exists(wf), "workflow not shipped here")
  skip_if_not_installed("yaml")
  jobs <- yaml::read_yaml(wf)$jobs
  shards <- unlist(jobs$gates$strategy$matrix$shard)
  steps <- jobs$publish$steps
  is_merge <- vapply(steps, function(x) identical(x$name, "Merge the shards, append, and compute alerts"), TRUE)
  run <- steps[[which(is_merge)]]$run
  dirs <- regmatches(run, gregexpr("shards/qc-[A-Za-z0-9-]+", run))[[1L]]
  expect_setequal(dirs, paste0("shards/qc-", c(shards, "drift")))
  expect_false(anyDuplicated(dirs) > 0L)
  # the artifact each shard uploads is the name publish reads
  up <- Filter(function(x) !is.null(x$uses) && startsWith(x$uses, "actions/upload-artifact@"), jobs$gates$steps)[[1L]]
  expect_identical(up$with$name, "qc-${{ matrix.shard }}")
  # a collect call given a shard directory with no metrics row stops (fail closed), here a missing shard-3
  d <- withr::local_tempdir()
  for (s in c("qc-rest-1", "qc-rest-2")) {
    dir.create(file.path(d, s))
    writeLines(c("a", "1"), file.path(d, s, paste0("qc-metrics-", sub("^qc-", "", s), ".csv")))
  }
  dir.create(file.path(d, "qc-rest-3"))
  args <- c(file.path(root, "tests", "sim", "qc-collect.R"), file.path(d, c("qc-rest-1", "qc-rest-2", "qc-rest-3")),
            "--history", "none", "--out", file.path(d, "o.csv"), "--alerts", file.path(d, "a.txt"))
  out <- suppressWarnings(system2(file.path(R.home("bin"), "Rscript"), args, stdout = TRUE, stderr = TRUE))
  expect_true(!is.null(attr(out, "status")) && attr(out, "status") > 0L)
  expect_match(paste(out, collapse = "\n"), "no qc-metrics-*.csv in the shard directory", fixed = TRUE)
})

test_that("QC-S: the gate step's shell, run with a stub Rscript, selects per shard and never sets SHARDS", {
  skip_on_os("windows")
  skip_if_not(nzchar(Sys.which("bash")))
  wf <- file.path(root, ".github", "workflows", "qc-monthly.yaml")
  skip_if_not(file.exists(wf), "workflow not shipped here")
  skip_if_not_installed("yaml")
  gates <- yaml::read_yaml(wf)$jobs$gates
  step <- Filter(function(x) identical(x$name, "Run the gates of this shard (--sim)"), gates$steps)[[1L]]
  d <- withr::local_tempdir()
  dir.create(file.path(d, "bin"))
  writeLines(c("#!/bin/bash",
               "echo \"ARGS: $* | SHARDS=${SHARDS-unset} SHARD=${SHARD-unset}\" >> \"$STUB_LOG\"",
               "if [[ \"$*\" == *gate-shards.R* ]]; then printf '%s\\n' \"$STUB_SELECT\"; fi"),
             file.path(d, "bin", "Rscript"))
  Sys.chmod(file.path(d, "bin", "Rscript"), "755")
  go <- function(shard, select = "a,b") {
    writeLines(gsub("${{ matrix.shard }}", shard, step$run, fixed = TRUE), file.path(d, "step.sh"))
    unlink(file.path(d, "log"))
    vars <- c(PATH = paste(file.path(d, "bin"), Sys.getenv("PATH"), sep = ":"), STUB_LOG = file.path(d, "log"),
              STUB_SELECT = select, REST_SHARDS = gates$env$REST_SHARDS)
    run <- function() suppressWarnings(system2("bash", c("-e", "step.sh"), stdout = TRUE, stderr = TRUE))
    out <- withr::with_envvar(vars, withr::with_dir(d, run()))
    list(status = if (is.null(attr(out, "status"))) 0L else attr(out, "status"),
         log = if (file.exists(file.path(d, "log"))) readLines(file.path(d, "log")) else character())
  }
  rel <- go("reliability")
  expect_identical(rel$status, 0L)
  expect_match(rel$log, "--only reliability --monthly --local-only | SHARDS=unset SHARD=unset", fixed = TRUE)
  r2 <- go("rest-2")
  expect_identical(r2$status, 0L)
  expect_match(r2$log[1L], "gate-shards.R select 2 3 --local-only --without=lavaan-drift", fixed = TRUE)
  expect_match(r2$log[2L], "--only a,b --monthly --local-only", fixed = TRUE)
  expect_true(all(grepl("SHARDS=unset SHARD=unset", r2$log, fixed = TRUE)))
  empty <- go("rest-1", select = "")
  expect_true(empty$status > 0L)
  expect_length(empty$log, 1L) # the guard stopped the step before run-gates.R
})

test_that("QC-S: a metric is read only from the shard that ran its gate, never from a committed baseline file", {
  d <- withr::local_tempdir()
  utils::write.csv(data.frame(check = "separation:x", kind = "observed", value = 0.5),
                   file.path(d, "sem-restoration-gate-2026-10-23.csv"), row.names = FALSE)
  utils::write.csv(data.frame(outcome = c("A", "A", "B")), file.path(d, "sem-oracle-sweep.csv"), row.names = FALSE)
  utils::write.csv(data.frame(algo = "SLSQP", precond = TRUE, mode = "retry", match = TRUE),
                   file.path(d, "sem-reliability-2026-10-17.csv"), row.names = FALSE)
  other <- env$qc_metrics(d, gates = "twolevel-equal-size", expected_items = NULL)
  expect_true(is.na(other$restoration_max_rho))
  expect_true(is.na(other$oracle_sweep_outcomes))
  expect_true(is.na(other$reliability_match))
  owner <- env$qc_metrics(d, gates = c("restoration", "oracle-sweep", "reliability"), expected_items = NULL)
  expect_identical(owner$restoration_max_rho, 0.5)
  expect_identical(owner$oracle_sweep_outcomes, "A=2;B=1")
  expect_identical(owner$reliability_match, 1)
  # each guard on its own: a shard that ran only one of the three gates reads only that metric
  for (g in c("restoration", "oracle-sweep", "reliability")) {
    one <- env$qc_metrics(d, gates = g, expected_items = NULL)
    got <- c(restoration = "restoration_max_rho", `oracle-sweep` = "oracle_sweep_outcomes",
             reliability = "reliability_match")
    expect_identical(names(Filter(Negate(is.na), one[unname(got)])), unname(got[g]), info = g)
  }
  # the real path: qc_row() reads the shard's summary lines, so a shard listing only another gate has no metric
  row <- env$qc_row("twolevel-equal-size PASS  [x.csv]", d, "sha", "dev")
  expect_true(is.na(row$restoration_max_rho) && is.na(row$reliability_match) && is.na(row$oracle_sweep_outcomes))
  # five shard rows with a stale baseline in rest-1 and fresh values elsewhere: the merge keeps the fresh values
  rows <- list(data.frame(date = "d", restoration_max_rho = NA_real_, oracle_sweep_outcomes = NA_character_),
               data.frame(date = "d", restoration_max_rho = 0.2, oracle_sweep_outcomes = "A=9"))
  m <- env$qc_merge(rows)
  expect_identical(m$restoration_max_rho, 0.2)
  expect_identical(m$oracle_sweep_outcomes, "A=9")
})

# ---- QC-R: a metric is read only from the results file the run-gates summary names as accepted for this run ----

qc_ev <- function(gate, file) sprintf("QC-RESULTS %s %s", gate, file)
qc_gates4 <- c("restoration", "reliability", "oracle-sweep", "lavaan-drift")
qc_file4 <- c(restoration = "sem-restoration-gate-2026-10-23.csv", reliability = "sem-reliability-2026-10-17.csv",
              `oracle-sweep` = "sem-oracle-sweep.csv", `lavaan-drift` = "lavaan-drift-gate-2026-12-12.csv")
# committed-baseline-style files for the four metric families (the drift one holds a moved item)
qc_baselines <- function(d, rho = 0.5) {
  utils::write.csv(data.frame(check = "separation:x", kind = "observed", value = rho),
                   file.path(d, qc_file4[["restoration"]]), row.names = FALSE)
  utils::write.csv(data.frame(algo = "SLSQP", precond = TRUE, mode = "retry", match = TRUE),
                   file.path(d, qc_file4[["reliability"]]), row.names = FALSE)
  utils::write.csv(data.frame(outcome = c("A", "A", "B")), file.path(d, qc_file4[["oracle-sweep"]]), row.names = FALSE)
  drift_results(d, moved = "lavaan_version")
}
qc_row_in <- function(lines, d) {
  exp_file <- withr::local_tempfile(fileext = ".csv")
  utils::write.csv(data.frame(item = drift_expected), exp_file, row.names = FALSE)
  withr::with_envvar(c(QC_DRIFT_EXPECTED = exp_file), env$qc_row(lines, d, "abc", "dev"))
}
qc_status4 <- function(status) sprintf("%-13s %s  [x.csv]", qc_gates4, status)
qc_metric_cols <- c("restoration_max_rho", "reliability_match", "oracle_sweep_outcomes", "lavaan_drift",
                    "lavaan_drift_checks", "lavaan_drift_complete")

test_that("QC-R: evidence lines are parsed from the summary; a repeated or indented line is not trusted", {
  lines <- c("", "restoration   PASS  [x.csv]", "QC-RESULTS restoration sem-restoration-gate-2026-10-23.csv",
             "  ok   results file   ok", "QC-RESULTS parity parity-2026-12-12.csv",
             "QC-RESULTS parity parity-2026-12-13.csv", "  QC-RESULTS indented a.csv", "reliability   FAIL  [y.csv]")
  expect_identical(env$qc_gate_results(lines), c(restoration = "sem-restoration-gate-2026-10-23.csv"))
  expect_length(env$qc_gate_results(character()), 0L)
  # the evidence line never reads as a gate status line
  expect_identical(env$qc_gate_status(lines), c(restoration = "PASS", reliability = "FAIL"))
})

test_that("QC-R: a gate that crashed before writing reads no committed baseline, in all four families", {
  d <- withr::local_tempdir()
  qc_baselines(d)
  row <- qc_row_in(qc_status4("FAIL"), d) # run-gates rejected every file (stale), so no evidence line
  expect_true(all(unlist(row[paste0("gate_", qc_gates4)]) == "FAIL"))
  for (cn in qc_metric_cols) expect_true(is.na(row[[cn]]), info = cn)
  # the moved item in the stale drift baseline must not turn the gate failure into a drift alert
  al <- env$qc_alerts(row, NULL)
  expect_setequal(al$gate_failures, qc_gates4)
  expect_length(al$drift, 0L)
  # control: the same directory with evidence for every gate is read in full
  ok <- qc_row_in(c(qc_status4("PASS"), qc_ev(qc_gates4, unname(qc_file4))), d)
  expect_identical(ok$restoration_max_rho, 0.5)
  expect_identical(ok$reliability_match, 1)
  expect_identical(ok$oracle_sweep_outcomes, "A=2;B=1")
  expect_match(ok$lavaan_drift, "^lavaan_version: recorded")
  expect_identical(ok$lavaan_drift_checks, 4L)
  expect_true(ok$lavaan_drift_complete)
})

test_that("QC-R: a genuine FAIL with a fresh accepted results file keeps its metrics and its gate failure", {
  d <- withr::local_tempdir()
  qc_baselines(d)
  row <- qc_row_in(c(qc_status4("FAIL"), qc_ev(qc_gates4, unname(qc_file4))), d)
  expect_true(all(unlist(row[paste0("gate_", qc_gates4)]) == "FAIL"))
  expect_identical(row$restoration_max_rho, 0.5)
  expect_identical(row$oracle_sweep_outcomes, "A=2;B=1")
  expect_match(row$lavaan_drift, "^lavaan_version: recorded")
  al <- env$qc_alerts(row, NULL)
  expect_setequal(al$gate_failures, c("restoration", "reliability", "oracle-sweep")) # drift is the drift alert
  expect_length(al$drift, 1L)
})

test_that("QC-R: the exact accepted file is read, not the latest one; direct callers still read the latest", {
  d <- withr::local_tempdir()
  qc_baselines(d, rho = 0.5)
  utils::write.csv(data.frame(check = "separation:x", kind = "observed", value = 0.9),
                   file.path(d, "sem-restoration-gate-2026-10-24.csv"), row.names = FALSE)
  rel <- file.path(d, "sem-reliability-2026-10-18.csv.gz")
  utils::write.csv(data.frame(algo = "SLSQP", precond = TRUE, mode = "retry", match = c(TRUE, FALSE)), gzfile(rel),
                   row.names = FALSE)
  drift_results(d, moved = character(), date = "2026-12-13") # newer and clean
  older <- qc_row_in(c(qc_status4("PASS"), qc_ev(qc_gates4, unname(qc_file4))), d)
  expect_identical(older$restoration_max_rho, 0.5)
  expect_identical(older$reliability_match, 1)
  expect_match(older$lavaan_drift, "^lavaan_version") # the 12-12 file, not the clean 12-13 one
  newer <- qc_row_in(c(qc_status4("PASS"), qc_ev("restoration", "sem-restoration-gate-2026-10-24.csv"),
                       qc_ev("reliability", "sem-reliability-2026-10-18.csv.gz"),
                       qc_ev("lavaan-drift", "lavaan-drift-gate-2026-12-13.csv")), d)
  expect_identical(newer$restoration_max_rho, 0.9)
  expect_identical(newer$reliability_match, 0.5)
  expect_identical(newer$lavaan_drift, "")
  # a standalone helper caller (no evidence argument) keeps the latest-file behavior
  expect_identical(env$qc_metrics(d, gates = "restoration", expected_items = NULL)$restoration_max_rho, 0.9)
  expect_identical(env$qc_metrics(d, expected_items = NULL)$reliability_match, 0.5)
})

test_that("QC-R: evidence naming a wrong prefix, a path, a traversal or a missing file reads nothing", {
  top <- withr::local_tempdir()
  d <- file.path(top, "results")
  dir.create(d)
  qc_baselines(d)
  qc_baselines(top) # a decoy outside the results directory, one level up
  utils::write.csv(data.frame(outcome = "A"), file.path(d, "sem-oracle-sweep-2026-10-23.csv"), row.names = FALSE)
  dir.create(file.path(d, "sub"))
  file.copy(file.path(d, qc_file4[["restoration"]]), file.path(d, "sub"))
  read_rho <- function(f) qc_row_in(c(qc_status4("PASS"), qc_ev("restoration", f)), d)$restoration_max_rho
  expect_identical(read_rho(qc_file4[["restoration"]]), 0.5) # control
  for (bad in c(paste0("../", qc_file4[["restoration"]]), file.path(top, qc_file4[["restoration"]]),
                file.path(d, qc_file4[["restoration"]]), paste0("sub/", qc_file4[["restoration"]]),
                paste0("..\\", qc_file4[["restoration"]]), qc_file4[["reliability"]], # another family's file
                "sem-restoration-gate-2026-10-24.csv", "sem-restoration-gate.csv", "sem-restoration-gate-2026-1-1.csv",
                paste0(qc_file4[["restoration"]], ".bak"), paste0("x", qc_file4[["restoration"]]), "")) {
    expect_true(is.na(read_rho(bad)), info = bad)
  }
  # the undated oracle sweep accepts only its undated name
  sweep <- function(f) qc_row_in(c(qc_status4("PASS"), qc_ev("oracle-sweep", f)), d)$oracle_sweep_outcomes
  expect_identical(sweep("sem-oracle-sweep.csv"), "A=2;B=1")
  expect_true(is.na(sweep("sem-oracle-sweep-2026-10-23.csv")))
  expect_true(is.na(sweep("../sem-oracle-sweep.csv")))
  # the dated drift file does not accept the undated form or a traversal
  drift <- function(f) qc_row_in(c(qc_status4("PASS"), qc_ev("lavaan-drift", f)), d)$lavaan_drift
  expect_match(drift(qc_file4[["lavaan-drift"]]), "^lavaan_version")
  expect_true(is.na(drift("lavaan-drift-gate.csv")))
  expect_true(is.na(drift(paste0("../", qc_file4[["lavaan-drift"]]))))
})

test_that("QC-R: in a mixed shard each family follows its own gate's evidence", {
  d <- withr::local_tempdir()
  qc_baselines(d)
  lines <- c("restoration   PASS  [x.csv]", qc_ev("restoration", qc_file4[["restoration"]]),
             "reliability   FAIL  [x.csv]", # crashed: stale baseline on disk, no evidence
             "oracle-sweep  PASS  [x.csv]", qc_ev("oracle-sweep", qc_file4[["oracle-sweep"]]),
             qc_ev("lavaan-drift", qc_file4[["lavaan-drift"]])) # no status for this gate
  row <- qc_row_in(lines, d)
  expect_identical(row$restoration_max_rho, 0.5)
  expect_true(is.na(row$reliability_match))
  expect_identical(row$oracle_sweep_outcomes, "A=2;B=1")
  expect_true(is.na(row$lavaan_drift) && is.na(row$lavaan_drift_checks) && is.na(row$lavaan_drift_complete))
  expect_identical(row$gate_reliability, "FAIL")
  # merged with a shard that read the reliability file fresh, the fresh value is kept, not the stale one
  other <- qc_row_in(c("reliability   PASS  [x.csv]", qc_ev("reliability", qc_file4[["reliability"]])), d)
  expect_identical(env$qc_merge(list(row, other))$reliability_match, 1)
})

test_that("QC-R: a summary with no gate lines gives a row with no gate columns and every metric NA", {
  # Regression: qc_row(character(), ...) failed in setNames() (paste0("gate_", character()) is one name for no values)
  d <- withr::local_tempdir()
  qc_baselines(d) # files on disk that a shard which ran no gate must not read
  row <- qc_row_in(character(), d)
  expect_identical(nrow(row), 1L)
  expect_false(any(startsWith(names(row), "gate_")))
  for (cn in qc_metric_cols) expect_true(is.na(row[[cn]]), info = cn)
})

# run-gates.R runs its main at source time, so the functions that carry the evidence are evaluated on their own
# (eval of this repository's own parsed source, selected top-level definitions only; nothing external is run)
rg_env <- function(real = FALSE) {
  src <- file.path(root, "tests", "sim", "run-gates.R")
  testthat::skip_if_not(file.exists(src), "run-gates.R is not shipped with the installed tests")
  e <- new.env(parent = globalenv())
  defs <- c("chk", "load_results", "run_verdicts", "print_verdicts", if (real) "verdict_gate")
  for (x in parse(src, keep.source = FALSE)) {
    if (is.call(x) && identical(x[[1L]], quote(`<-`)) && is.name(x[[2L]]) &&
          as.character(x[[2L]]) %in% defs) {
      eval(x, e)
    }
  }
  if (!real) e$verdict_gate <- function(gate, d, s) e$chk("stub", TRUE, "")
  e
}

test_that("QC-R: the --sim summary names the accepted results file of a gate only when this run's file loaded", {
  e <- rg_env()
  d <- withr::local_tempdir()
  today <- format(Sys.Date())
  fresh <- sprintf("sem-restoration-gate-%s.csv", today)
  stale <- sprintf("sem-reliability-%s.csv", today)
  utils::write.csv(data.frame(a = 1), file.path(d, fresh), row.names = FALSE)
  utils::write.csv(data.frame(a = 1), file.path(d, stale), row.names = FALSE)
  Sys.setFileTime(file.path(d, stale), Sys.time() - 3600) # older than the child's start: not written by this run
  # the oracle sweep writes an undated file; load_results(undated = TRUE) dates it by mtime
  undated <- "sem-oracle-sweep.csv"
  utils::write.csv(data.frame(a = 1), file.path(d, undated), row.names = FALSE)
  spec <- data.frame(gate = c("restoration", "reliability", "lavaan-drift", "oracle-sweep"),
                     results_prefix = c("sem-restoration-gate", "sem-reliability", "lavaan-drift-gate",
                                        "sem-oracle-sweep"),
                     stringsAsFactors = FALSE)
  script_of <- c(restoration = "a.R", reliability = "b.R", `lavaan-drift` = "c.R", `oracle-sweep` = "d.R")
  run <- function(s, status = 0L) list(script = s, status = status, start = Sys.time() - 600, log = "log")
  runs <- list(a.R = run("a.R"), b.R = run("b.R", 1L), c.R = run("c.R", 1L), d.R = run("d.R"))
  v <- e$run_verdicts(spec, d, 14, runs, script_of)
  acc <- v[!duplicated(v$gate), c("gate", "accepted")]
  expect_identical(stats::setNames(acc$accepted, acc$gate),
                   c(restoration = fresh, reliability = NA_character_, `lavaan-drift` = NA_character_,
                     `oracle-sweep` = undated))
  out <- utils::capture.output(e$print_verdicts(v))
  expect_identical(env$qc_gate_results(out), c(restoration = fresh, `oracle-sweep` = undated))
  expect_identical(env$qc_gate_status(out),
                   c(restoration = "PASS", reliability = "FAIL", `lavaan-drift` = "FAIL", `oracle-sweep` = "PASS"))
  # a genuine FAIL: the child exited 1 after writing a fresh file, which is accepted, so its metrics are kept
  failed <- e$run_verdicts(spec[1L, ], d, 14, list(a.R = run("a.R", 1L)), script_of)
  expect_false(all(failed$pass))
  expect_identical(failed$accepted[1L], fresh)
  # without a child run (the default mode reads committed files) nothing is accepted for this run
  none <- e$run_verdicts(spec[1L, ], d, 14, NULL, script_of)
  expect_true(all(is.na(none$accepted)))
  expect_length(env$qc_gate_results(utils::capture.output(e$print_verdicts(none))), 0L)
})

test_that("QC-R: invalid structure withholds metrics but threshold and exit failures retain them", {
  e <- rg_env()
  d <- withr::local_tempdir()
  today <- format(Sys.Date())
  fr <- sprintf("sem-restoration-gate-%s.csv", today)
  fl <- sprintf("sem-reliability-%s.csv", today)
  for (f in c(fr, fl)) utils::write.csv(data.frame(a = 1), file.path(d, f), row.names = FALSE)
  spec <- data.frame(gate = c("restoration", "reliability"),
                     results_prefix = c("sem-restoration-gate", "sem-reliability"), stringsAsFactors = FALSE)
  script_of <- c(restoration = "a.R", reliability = "b.R")
  run <- function(s, status = 0L) list(script = s, status = status, start = Sys.time() - 600, log = "log")
  acc_of <- function(v) stats::setNames(v$accepted[!duplicated(v$gate)], unique(v$gate))
  go <- function(verdict, status = 0L) {
    e$verdict_gate <- verdict
    e$run_verdicts(spec, d, 14, list(a.R = run("a.R", status), b.R = run("b.R", status)), script_of)
  }
  # structural failures: withheld, and the verdict is still FAIL
  v <- go(function(gate, d, s) e$chk(if (gate == "restoration") "rows" else "columns", FALSE, "bad shape"))
  expect_true(all(is.na(acc_of(v))))
  expect_false(all(v$pass))
  expect_length(env$qc_gate_results(utils::capture.output(e$print_verdicts(v))), 0L)
  # a threshold failure keeps the file
  v <- go(function(gate, d, s) e$chk("checks pass", FALSE, "1 of 2 fail"))
  expect_identical(acc_of(v), c(restoration = fr, reliability = fl))
  # a child exit failure with a clean verdict keeps the file
  v <- go(function(gate, d, s) e$chk("rows", TRUE, "ok"), status = 1L)
  expect_identical(acc_of(v), c(restoration = fr, reliability = fl))
})

test_that("QC-C: multi-shard qc-collect.R rejects a drift row with no, blank or unknown gate_lavaan-drift", {
  skip_if_not(nzchar(Sys.which("Rscript")))
  collect <- file.path(root, "tests", "sim", "qc-collect.R")
  run <- function(drift_row, multi = TRUE) {
    d <- withr::local_tempdir()
    dir.create(file.path(d, "rest"))
    dir.create(file.path(d, "drift"))
    utils::write.csv(qc_fixture(), file.path(d, "rest", "qc-metrics-rest.csv"), row.names = FALSE)
    utils::write.csv(drift_row, file.path(d, "drift", "qc-metrics-drift.csv"), row.names = FALSE)
    dirs <- if (multi) c(file.path(d, "rest"), file.path(d, "drift")) else file.path(d, "drift")
    out <- suppressWarnings(system2(file.path(R.home("bin"), "Rscript"),
                                    c(collect, dirs, "--out", file.path(d, "o.csv"),
                                      "--alerts", file.path(d, "a.txt")), stdout = TRUE, stderr = TRUE))
    list(status = if (is.null(attr(out, "status"))) 0L else attr(out, "status"), out = paste(out, collapse = " "),
         alerts = if (file.exists(file.path(d, "a.txt"))) readLines(file.path(d, "a.txt")) else NULL)
  }
  for (bad in list(c("missing", NA), c("blank", ""), c("unknown", "UNKNOWN"))) {
    row <- qc_fixture()
    if (bad[1L] != "missing") row[["gate_lavaan-drift"]] <- bad[2L]
    r <- run(row)
    expect_gt(r$status, 0L)
    expect_match(r$out, "missing or invalid gate_lavaan-drift", info = bad[1L])
  }
  # a legitimate FAIL is still published as an alert; PASS is clean
  r <- run(qc_fixture(`gate_lavaan-drift` = "FAIL"))
  expect_identical(r$status, 0L)
  expect_true("gate: lavaan-drift" %in% r$alerts)
  r <- run(qc_fixture(`gate_lavaan-drift` = "PASS"))
  expect_identical(r$status, 0L)
  expect_false(any(grepl("^gate: lavaan-drift", r$alerts)))
  # the single-shard drift-issue path tolerates an absent verdict
  expect_identical(run(qc_fixture(), multi = FALSE)$status, 0L)
})

test_that("QC-R: the real verdict_gate fails missing columns and run_verdicts withholds the metrics", {
  e <- rg_env(real = TRUE)
  d <- withr::local_tempdir()
  today <- format(Sys.Date())
  files <- c(restoration = sprintf("sem-restoration-gate-%s.csv", today),
             reliability = sprintf("sem-reliability-%s.csv", today), `oracle-sweep` = "sem-oracle-sweep.csv")
  for (f in files) utils::write.csv(data.frame(a = 1), file.path(d, f), row.names = FALSE) # none of the needed columns
  spec <- data.frame(gate = names(files),
                     results_prefix = c("sem-restoration-gate", "sem-reliability", "sem-oracle-sweep"),
                     expected_rows = 1L, stringsAsFactors = FALSE)
  script_of <- stats::setNames(paste0(names(files), ".R"), names(files))
  runs <- stats::setNames(lapply(script_of, function(s) {
    list(script = s, status = 0L, start = Sys.time() - 600, log = "log")
  }), script_of)
  v <- e$run_verdicts(spec, d, 14, runs, script_of)
  for (g in names(files)) {
    x <- v[v$gate == g, ]
    expect_true("columns" %in% x$check[!x$pass], info = g)
    expect_match(x$detail[x$check == "columns"], "missing columns:", info = g)
    expect_true(is.na(x$accepted[1L]), info = g)
  }
  expect_length(env$qc_gate_results(utils::capture.output(e$print_verdicts(v))), 0L)
})
