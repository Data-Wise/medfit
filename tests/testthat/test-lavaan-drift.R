skip_unless_local() # local tier: reads the repository's tests/sim files; tests/testthat/local-only-tests.txt
# The monthly lavaan-drift gate (tests/sim/lavaan-drift-lib.R, lavaan-drift-gate.R): the comparison, the frozen limits,
# the driver's verdict and the recorded expectations, on tables, without fitting anything. Every planted defect of the
# gate is a case here that must fail and name its item; the live paths are in test-lavaan-drift-live.R and in the gate's
# own MUTANT= runs.
ld_lib <- test_path("..", "sim", "lavaan-drift-lib.R")
skip_if_not(file.exists(ld_lib), "tests/sim is not shipped with the installed tests")
ld_root <- normalizePath(test_path("..", ".."))
ld_env <- new.env(parent = globalenv())
sys.source(ld_lib, envir = ld_env)
ld_exp_path <- file.path(ld_root, "tests", "sim", "lavaan-drift-expected.csv")
ld_read_expected <- function() utils::read.csv(ld_exp_path, stringsAsFactors = FALSE, na.strings = character())
# the observed table of a run in which lavaan did exactly what was recorded
ld_same <- function(exp = ld_read_expected()) data.frame(item = exp$item, kind = exp$kind, observed = exp$expected)
ld_spec <- function(exp = ld_read_expected()) data.frame(gate = "lavaan-drift", expected_rows = nrow(exp))
ld_failed <- function(res) res$check[!res$pass]

test_that("the recorded expectations are well formed: unique items, a version, frozen tolerances, fixed claims", {
  exp <- ld_read_expected()
  expect_identical(names(exp), c("item", "kind", "expected", "tol", "note"))
  expect_false(anyDuplicated(exp$item) > 0L)
  expect_true(all(nzchar(exp$item)) && !anyNA(exp$expected) && all(nzchar(exp$expected)))
  expect_true(nzchar(exp$expected[exp$item == "lavaan_version"]))
  expect_true(all(exp$kind %in% c("string", "bool", "status", "number", "numvec")))
  # the tolerance column cannot widen what the driver freezes: it equals the frozen limit of the item's kind
  expect_identical(exp$tol, ld_env$ld_limit(exp$item))
  expect_setequal(unique(ld_env$ld_item_kind(exp$item)), c("exact", "stat", "se"))
  claims <- vapply(exp$item, ld_env$ld_claim_value, "")
  expect_identical(exp$expected[!is.na(claims)], unname(claims[!is.na(claims)]))
  # the families the gate promises are all there
  fam <- c("ML", "MLR", "MLF", "MLM", "MLMV", "MLMVS")
  expect_true(all(paste0("estimator_family:", fam) %in% exp$item))
  expect_true(all(paste0("se:", fam) %in% exp$item))
  expect_true(all(c("estimators_status", "oos_refused", "registry_mismatches:cases", "lavaan_version") %in% exp$item))
  expect_true(any(startsWith(exp$item, "default_keys:")) && any(startsWith(exp$item, "info_moved:")))
  # numbers and vectors parse, and a vector's names are unique
  for (i in which(exp$kind == "number")) {
    expect_false(is.na(suppressWarnings(as.numeric(exp$expected[i]))), info = exp$item[i])
  }
  for (i in which(exp$kind == "numvec")) {
    v <- ld_env$ld_parse_vec(exp$expected[i])
    expect_false(is.null(v), info = exp$item[i])
    expect_false(anyDuplicated(names(v)) > 0L, info = exp$item[i])
  }
})

test_that("gates.csv expects one result row per recorded item", {
  g <- utils::read.csv(file.path(ld_root, "tests", "sim", "gates.csv"), stringsAsFactors = FALSE)
  row <- g[g$gate == "lavaan-drift", ]
  expect_identical(nrow(row), 1L)
  expect_identical(row$expected_rows, nrow(ld_read_expected()))
  expect_identical(row$results_prefix, "lavaan-drift-gate")
  expect_setequal(strsplit(row$mutants, "|", fixed = TRUE)[[1L]], c(ld_env$ld_mutants, "driver"))
})

test_that("control: lavaan doing what was recorded passes every item and the verdict", {
  exp <- ld_read_expected()
  res <- ld_env$ld_compare(exp, ld_same(exp))
  expect_identical(nrow(res), nrow(exp))
  expect_true(all(res$pass) && all(res$value == 0))
  expect_identical(names(res), c("cell", "check", "value", "limit", "pass", "expected", "observed"))
  expect_true(all(ld_env$ld_gate_checks(res, ld_spec(exp), exp)$pass))
})

test_that("planted defect perturb_number: one lavaan number moved by twice its tolerance fails that item only", {
  exp <- ld_read_expected()
  res <- ld_env$ld_compare(exp, ld_env$ld_mutate(ld_same(exp), "perturb_number"))
  expect_identical(ld_failed(res), "num:MLR:chisq.scaled")
  expect_equal(res$value[res$check == "num:MLR:chisq.scaled"], 2e-4, tolerance = 1e-6)
  expect_false(all(ld_env$ld_gate_checks(res, ld_spec(exp), exp)$pass))
})

test_that("planted defect flip_default: a flipped lavaan default key fails that item only", {
  exp <- ld_read_expected()
  same <- ld_same(exp)
  res <- ld_env$ld_compare(exp, ld_env$ld_mutate(same, "flip_default"))
  expect_identical(ld_failed(res), "default_keys:default ML")
  expect_false(identical(res$expected[res$check == "default_keys:default ML"],
                         res$observed[res$check == "default_keys:default ML"]))
})

test_that("planted defect bump_version: a changed lavaan version fails the version item only", {
  exp <- ld_read_expected()
  res <- ld_env$ld_compare(exp, ld_env$ld_mutate(ld_same(exp), "bump_version"))
  expect_identical(ld_failed(res), "lavaan_version")
})

test_that("planted defect wrong_fitter: a wrong MLR family and an Unsupported status are each named", {
  exp <- ld_read_expected()
  obs <- ld_same(exp)
  obs$observed[obs$item == "estimator_family:MLR"] <- "wrong"
  obs$observed[obs$item == "estimators_status"] <- "Unsupported"
  expect_setequal(ld_failed(ld_env$ld_compare(exp, obs)), c("estimator_family:MLR", "estimators_status"))
})

test_that("a recorded item with no observation fails, and so does an observed item that was never recorded", {
  exp <- ld_read_expected()
  obs <- ld_same(exp)
  gone <- ld_env$ld_compare(exp, obs[obs$item != "lavaan_version", ])
  expect_identical(ld_failed(gone), "lavaan_version")
  expect_identical(gone$observed[gone$check == "lavaan_version"], ld_env$ld_missing)
  new_item <- data.frame(item = "default_keys:new case", kind = "string", observed = "x")
  extra <- ld_env$ld_compare(exp, rbind(obs, new_item))
  expect_identical(ld_failed(extra), "default_keys:new case")
  expect_identical(extra$expected[extra$check == "default_keys:new case"], ld_env$ld_not_recorded)
  # the driver sees both: the missing item through the failed check, the extra one through the cells and the row count
  v <- ld_env$ld_gate_checks(extra, ld_spec(exp), exp)
  expect_false(v$pass[v$check == "complete cells"])
  expect_false(v$pass[v$check == "rows"])
  vg <- ld_env$ld_gate_checks(gone, ld_spec(exp), exp)
  expect_false(vg$pass[vg$check == "numerical checks"])
})

test_that("numbers: the tolerance edge, a vector's worst element, mismatched names and a missing value", {
  gap <- ld_env$ld_gap
  expect_equal(gap("number", "24.5", "24.5"), 0)
  expect_lt(gap("number", "24.5", as.character(24.5 + 0.9e-4 * 24.5)), 1e-4)
  expect_gt(gap("number", "24.5", as.character(24.5 + 2e-4 * 24.5)), 1e-4)
  # a statistic below 1 is compared against max(1, |recorded|): a tiny p-value cannot amplify noise
  expect_equal(gap("number", "0.001", "0.00105"), 5e-5)
  v <- "a=1|b=2|c=0.5"
  expect_equal(gap("numvec", v, "a=1|b=2|c=0.5"), 0)
  expect_equal(gap("numvec", v, "c=0.50001|b=2|a=1"), 2e-5) # matched by name, not position; relative to |recorded|
  expect_gt(gap("numvec", v, "a=1|b=2.0003|c=0.5"), 5e-5)
  expect_equal(gap("numvec", v, "a=1|b=2"), 1)
  expect_equal(gap("numvec", v, "a=1|b=2|d=0.5"), 1)
  expect_equal(gap("numvec", v, "NA"), 1)
  expect_equal(gap("number", "24.5", "NA"), 1)
  expect_equal(gap("string", "a", NA_character_), 1)
  expect_equal(gap("bool", "TRUE", "FALSE"), 1)
})

test_that("SE vectors are compared relative to |recorded|: a 1e-3 relative change is caught, 1e-6 is not", {
  # SEs are small (about 0.05), so a gap relative to max(1, |recorded|) would be 20 times too lenient
  se <- "a=0.05|b=0.08|c=0.12"
  moved <- function(rel) sprintf("a=%.12g|b=0.08|c=0.12", 0.05 * (1 + rel))
  expect_equal(ld_env$ld_gap("numvec", se, moved(1e-3)), 1e-3, tolerance = 1e-6)
  expect_gt(ld_env$ld_gap("numvec", se, moved(1e-3)), ld_env$ld_limit("se:MLR"))
  expect_lt(ld_env$ld_gap("numvec", se, moved(1e-6)), ld_env$ld_limit("se:MLR"))
  exp <- data.frame(item = "se:MLR", kind = "numvec", expected = se, tol = 5e-5)
  res <- function(rel) ld_env$ld_compare(exp, data.frame(item = "se:MLR", kind = "numvec", observed = moved(rel)))
  expect_false(res(1e-3)$pass)
  expect_true(res(1e-6)$pass)
  # statistics keep max(1, |recorded|): a p-value of 0.04 moving by 5e-5 absolute is within 1e-4
  expect_equal(ld_env$ld_gap("number", "0.04", "0.04005"), 5e-5)
})

test_that("E: an ERROR, NA, empty or missing text value never passes, on any kind", {
  gap <- ld_env$ld_gap
  for (kind in c("string", "bool", "status")) {
    expect_equal(gap(kind, "agrees", "ERROR: boom"), 1, info = kind)
    expect_equal(gap(kind, "agrees", "NA"), 1, info = kind)
    expect_equal(gap(kind, "agrees", ""), 1, info = kind)
    expect_equal(gap(kind, "agrees", NA_character_), 1, info = kind)
    expect_equal(gap(kind, "agrees", "agrees"), 0, info = kind)
  }
  # even a recorded "NA" observed as "NA" is not a pass (a fact that was NA when recorded is not a baseline)
  expect_equal(gap("string", "NA", "NA"), 1)
  expect_equal(gap("number", "6.2", "ERROR: boom"), 1)
  expect_equal(gap("numvec", "a=1|b=2", "ERROR: boom"), 1)
  exp <- data.frame(item = c("lavaan_version", "default_keys:x"), kind = "string", expected = c("0.7.4", "a=1"),
                    tol = 0)
  res <- ld_env$ld_compare(exp, data.frame(item = exp$item, kind = "string",
                                           observed = c("ERROR: lavaan::sem failed", "NA")))
  expect_identical(res$check[!res$pass], exp$item)
})

test_that("E: duplicate names and unequal lengths are rejected on both sides of a vector comparison", {
  gap <- ld_env$ld_gap
  expect_equal(gap("numvec", "a=1|b=2", "a=1|b=2|b=2"), 1) # duplicated observed name, unequal length
  expect_equal(gap("numvec", "a=1|b=2", "a=1|a=1"), 1) # duplicated observed name, same length, a set mismatch
  expect_equal(gap("numvec", "a=1|a=1|b=2", "a=1|a=1|b=2"), 1) # duplicated recorded name
  expect_equal(gap("numvec", "a=1|b=2", "a=1|b=2|c=3"), 1) # extra observed coefficient
  expect_equal(gap("numvec", "a=1|b=2|c=3", "a=1|b=2"), 1) # missing observed coefficient
  expect_equal(gap("numvec", "a=1|b=2", "b=2|a=1"), 0) # order does not matter
})

test_that("E: a duplicated observed item id is a failing item", {
  exp <- ld_read_expected()
  obs <- ld_same(exp)
  dup <- rbind(obs, obs[obs$item == "estimators_status", ])
  res <- ld_env$ld_compare(exp, dup)
  expect_identical(ld_failed(res), "estimators_status")
  expect_identical(res$observed[res$check == "estimators_status"], "<duplicate>")
  # a duplicated item that was never recorded fails once
  extra <- data.frame(item = rep("default_keys:new", 2L), kind = "string", observed = "x")
  res2 <- ld_env$ld_compare(exp, rbind(obs, extra))
  expect_identical(sum(res2$check == "default_keys:new"), 1L)
  expect_false(all(ld_env$ld_gate_checks(res, ld_spec(exp), exp)$pass))
})

test_that("E and A: --record refuses NA, empty and ERROR facts, not only broken claims", {
  obs <- data.frame(item = c("lavaan_version", "default_keys:a", "default_keys:b", "num:ML:chisq", "se:ML",
                             "info_moved:x"),
                    kind = c("string", "string", "string", "number", "numvec", "bool"),
                    observed = c("0.7.4", "ERROR: sem failed", "", "NA", "NA", NA_character_), stringsAsFactors = FALSE)
  rec <- ld_env$ld_record(obs)
  expect_setequal(rec$unmet, c("default_keys:a", "default_keys:b", "num:ML:chisq", "se:ML", "info_moved:x"))
  ok <- obs[1L, ]
  expect_length(ld_env$ld_record(ok)$unmet, 0L)
})

test_that("A: a probe error becomes an ERROR text (message cleaned and cut), never an exception", {
  v <- ld_env$ld_try(stop("lavaan broke\nbadly\r\n", strrep("x", 400L)))
  expect_match(v, "^ERROR: lavaan broke badly")
  expect_false(grepl("[[:cntrl:]]", v))
  expect_lte(nchar(v), 210L)
  expect_identical(ld_env$ld_try("fine"), "fine")
  expect_true("lavaan_error" %in% ld_env$ld_mutants)
})

test_that("H: the key string carries the effective estimator and the full test and information vectors", {
  k <- ld_env$ld_keys(list(estimator = "ML", test = "standard", se = "standard", information = "expected",
                           fixed_x = "X", meanstructure = TRUE, missing = "listwise", estimator_effective = "ML",
                           test_all = "standard", information_all = "expected+expected"))
  expect_match(k, "estimator_effective=ML", fixed = TRUE)
  expect_match(k, "information_all=expected+expected", fixed = TRUE)
  exp <- ld_read_expected()
  keyed <- exp$expected[startsWith(exp$item, "default_keys:") | startsWith(exp$item, "estimator_keys:")]
  expect_true(all(grepl("estimator_effective=", keyed, fixed = TRUE)))
  expect_true(all(grepl("test_all=", keyed, fixed = TRUE)) && all(grepl("information_all=", keyed, fixed = TRUE)))
})

test_that("limits cannot be widened: an inflated limit, an edited pass column or a dropped row is rejected", {
  exp <- ld_read_expected()
  spec <- ld_spec(exp)
  res <- ld_env$ld_compare(exp, ld_env$ld_mutate(ld_same(exp), "perturb_number"))
  expect_false(all(ld_env$ld_gate_checks(res, spec, exp)$pass))
  wide <- res
  wide$limit <- 1 # the drifted row now sits under its limit, and its pass column says TRUE
  wide$pass <- TRUE
  v <- ld_env$ld_gate_checks(wide, spec, exp)
  expect_false(v$pass[v$check == "frozen limits"])
  # the recorded pass column alone cannot rescue a value above its limit
  edited <- res
  edited$pass <- TRUE
  v2 <- ld_env$ld_gate_checks(edited, spec, exp)
  expect_false(v2$pass[v2$check == "numerical checks"])
  # a missing row, a duplicated row, a non-finite value
  vm <- ld_env$ld_gate_checks(res[-1L, ], spec, exp)
  expect_false(vm$pass[vm$check == "rows"])
  expect_false(vm$pass[vm$check == "complete cells"])
  clean <- ld_env$ld_compare(exp, ld_same(exp))
  dup <- rbind(clean[-nrow(clean), ], clean[1L, ])
  vd <- ld_env$ld_gate_checks(dup, spec, exp)
  expect_false(vd$pass[vd$check == "complete cells"])
  nan <- clean
  nan$value[3L] <- NA_real_
  expect_false(all(ld_env$ld_gate_checks(nan, spec, exp)$pass))
})

test_that("ld_record keeps lavaan's facts as observed and the claims at their fixed values, and names an unmet claim", {
  obs <- data.frame(item = c("lavaan_version", "estimators_status", "estimator_family:MLR", "num:MLR:chisq",
                             "oos_refused"),
                    kind = c("string", "status", "string", "number", "bool"),
                    observed = c("9.9.9", "Supported", "agrees", "12.3", "TRUE"), stringsAsFactors = FALSE)
  rec <- ld_env$ld_record(obs)
  expect_length(rec$unmet, 0L)
  expect_identical(rec$expected$expected, obs$observed)
  expect_identical(rec$expected$tol, c(0, 0, 0, 1e-4, 0))
  broken <- obs
  broken$observed[broken$item == "estimator_family:MLR"] <- "wrong"
  broken$observed[broken$item == "estimators_status"] <- "Unsupported"
  rec2 <- ld_env$ld_record(broken)
  expect_setequal(rec2$unmet, c("estimator_family:MLR", "estimators_status"))
  # the claim is written at its fixed value, not the broken observation, so a refused record can never be a baseline
  expect_identical(rec2$expected$expected[rec2$expected$item == "estimators_status"], "Supported")
})

test_that("the key strings carry no ' ; ' (the drift lines split on it) and the fixed_x set is one token", {
  k <- ld_env$ld_keys(list(estimator = "ML", test = "standard", se = "standard", information = "expected",
                           fixed_x = c("C", "X"), meanstructure = FALSE, missing = "listwise"))
  expect_identical(k, paste0("estimator=ML,test=standard,se=standard,information=expected,fixed_x=C+X,",
                             "meanstructure=FALSE,missing=listwise"))
  expect_false(grepl(" ; ", k, fixed = TRUE))
  expect_match(ld_env$ld_keys(list(estimator = "ML", fixed_x = character())), "fixed_x=$")
})

test_that("the gate is monthly-only and registered: gates-monthly.txt, gate-seconds.csv, structures.csv", {
  read_ids <- function(f) {
    x <- trimws(sub("#.*$", "", readLines(file.path(ld_root, "tests", "sim", f), warn = FALSE)))
    x[nzchar(x)]
  }
  expect_true("lavaan-drift" %in% read_ids("gates-monthly.txt"))
  secs <- utils::read.csv(file.path(ld_root, "tests", "sim", "gate-seconds.csv"), stringsAsFactors = FALSE)
  expect_true("lavaan-drift" %in% secs$gate)
  st <- utils::read.csv(file.path(ld_root, "tests", "sim", "structures.csv"), stringsAsFactors = FALSE)
  expect_true(any(vapply(strsplit(st$gates, "|", fixed = TRUE), function(g) "lavaan-drift" %in% g, TRUE)))
  # the PR gates shards never run it
  gates_yaml <- readLines(file.path(ld_root, ".github", "workflows", "gates.yaml"))
  expect_false(any(grepl("--monthly", grep("--mutants", gates_yaml, invert = TRUE, value = TRUE), fixed = TRUE)))
})
