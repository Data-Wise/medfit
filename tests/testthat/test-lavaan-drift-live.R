skip_unless_local() # local tier: one live pass of the gate's probes (about 5 s) plus two child R processes
skip_if_not_installed("lavaan")
# The live half of the monthly lavaan-drift gate: ld_observe() against the installed lavaan covers exactly the
# recorded items and meets the claims, the injected wrong fitter flips the Estimators status, and the gate script
# refuses to record under a planted defect. The recorded lavaan facts are NOT compared here: they were recorded with
# one lavaan version and the local library may hold another; comparing them is the gate's job
# (tests/sim/lavaan-drift-gate.R, the monthly run).
ld_lib <- test_path("..", "sim", "lavaan-drift-lib.R")
skip_if_not(file.exists(ld_lib), "tests/sim is not shipped with the installed tests")
ld_root <- normalizePath(test_path("..", ".."))
ld_env <- new.env(parent = environment()) # sees the helper functions (lc_*, lp_*) of the test environment
sys.source(ld_lib, envir = ld_env)
ld_expected_path <- file.path(ld_root, "tests", "sim", "lavaan-drift-expected.csv")
ld_expected <- utils::read.csv(ld_expected_path, stringsAsFactors = FALSE, na.strings = character())

test_that("the live observation has exactly the recorded items and kinds, and no recorded claim is broken", {
  obs <- ld_env$ld_observe()
  expect_false(anyDuplicated(obs$item) > 0L)
  expect_setequal(obs$item, ld_expected$item)
  expect_identical(obs$kind[match(ld_expected$item, obs$item)], ld_expected$kind)
  expect_identical(obs$observed[obs$item == "lavaan_version"], as.character(utils::packageVersion("lavaan")))
  expect_length(ld_env$ld_record(obs)$unmet, 0L)
  # a table of the same items compared with itself passes: the live strings are in the formats the parser reads
  rec <- ld_env$ld_record(obs)$expected
  expect_true(all(ld_env$ld_compare(rec, obs)$pass))
})

test_that("A: a lavaan error in every probe is observed as ERROR items; the table stays complete", {
  testthat::local_mocked_bindings(sem = function(...) stop("planted lavaan error\n(sem unavailable)"),
                                  .package = "lavaan")
  obs <- ld_env$ld_observe()
  expect_setequal(obs$item, ld_expected$item) # nothing aborted, no item lost
  err <- startsWith(obs$observed, "ERROR: ")
  probes <- startsWith(obs$item, "default_keys:") | startsWith(obs$item, "estimator_keys:") |
    startsWith(obs$item, "num:") | startsWith(obs$item, "se:") | startsWith(obs$item, "info_")
  expect_true(all(err[probes]))
  expect_true(all(err[startsWith(obs$item, "registry_mismatches:")]))
  expect_false(any(grepl("[[:cntrl:]]", obs$observed)))
  res <- ld_env$ld_compare(ld_expected, obs)
  expect_true(all(res$check[err] %in% res$check[!res$pass]))
  expect_false(all(ld_env$ld_gate_checks(res, data.frame(expected_rows = nrow(ld_expected)), ld_expected)$pass))
  expect_true(all(obs$item[err] %in% ld_env$ld_record(obs)$unmet)) # --record would refuse every one of them
})

test_that("planted defect wrong_fitter: a wrong MLR scaling factor makes MLR wrong and the status Unsupported", {
  good <- lc_estimator_evidence(fitter = ld_env$ld_fitter)
  expect_identical(lc_estimator_status(good), "Supported")
  expect_identical(unname(good$family), rep("agrees", 6L))
  bad <- lc_estimator_evidence(fitter = ld_env$ld_wrong_fitter)
  expect_identical(bad$family[["MLR"]], "wrong")
  expect_identical(lc_estimator_failing(bad), "MLR")
  expect_identical(lc_estimator_status(bad), "Unsupported")
})

test_that("the pinned fitter is the 0.15.0 default fit: the Estimators evidence is the same with the unpinned fitter", {
  expect_identical(lc_estimator_evidence(fitter = ld_env$ld_fitter), lc_estimator_evidence())
})

test_that("the gate script refuses --record and an unknown mutant under MUTANT, before it fits anything", {
  skip_if_not(nzchar(Sys.which("Rscript")))
  run <- function(args, mutant) {
    rscript <- file.path(R.home("bin"), "Rscript")
    withr::with_dir(ld_root, withr::with_envvar(c(MUTANT = mutant, CI = "true"), suppressWarnings(
      system2(rscript, c("tests/sim/lavaan-drift-gate.R", args), stdout = TRUE, stderr = TRUE)
    )))
  }
  before <- unname(tools::md5sum(ld_expected_path))
  out <- run("--record", "bump_version")
  expect_identical(attr(out, "status"), 1L)
  expect_match(paste(out, collapse = "\n"), "refuses to run with MUTANT set")
  out2 <- run(character(), "nonesuch")
  expect_identical(attr(out2, "status"), 1L)
  expect_match(paste(out2, collapse = "\n"), "unknown mutant")
  expect_identical(unname(tools::md5sum(ld_expected_path)), before)
})
