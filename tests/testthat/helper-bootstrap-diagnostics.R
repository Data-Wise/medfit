# Runs `expr` with the extreme-endpoint warning muffled, for tests that use few replicates on purpose and check
# something else (the warning itself is tested in test-bootstrap-diagnostics.R).
muffle_extreme_endpoints <- function(expr) {
  withCallingHandlers(
    expr,
    medfit_warning_bootstrap_extreme_endpoints = function(w) invokeRestart("muffleWarning")
  )
}
