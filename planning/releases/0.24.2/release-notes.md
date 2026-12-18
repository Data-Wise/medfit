# medfit 0.24.2

A fixes-only GitHub release (2026-12-18); CRAN stays on hold at 0.21.3 and PR #635 stays shelved. No estimate, standard error or
interval of a fit or a bootstrap that ran correctly before changes.

## What changes for users

- **Extraction.** `extract_mediation()` of a single-mediator lm/glm fit without an intercept (`M ~ 0 + X + C`) no longer drops the
  first real predictor from `@mediator_predictors` and `@outcome_predictors` (#650). Paths and `@vcov` were not affected; code that
  read the predictor lists, such as probmed's `pmed()`, now gets the full set.
- **Bootstrap** (#711). A cluster bootstrap with one numeric cluster id resamples that cluster; a named scalar statistic works on the
  cluster route; `boot_estimates` is identical for `parallel = TRUE` and `FALSE`; under `RNGkind(normal.kind = "Box-Muller")` the
  parametric, nonparametric and cluster routes discard the caller's cached normal draw in every path, so the caller's later normal
  draws no longer depend on `parallel` (the limit is stated in `?bootstrap_mediation`).
- **Other.** `AIC()`/`BIC()` ignore a forged `medfit_basis` with a non-atomic `fixed_x`; `glance()` of a two-level fit saved by 0.23.x
  counts observed clusters only. The website's menus are no longer cut off at 280px (#724).

## Maintainer-side changes (no user effect)

A shorter local release run (`scripts/check-release-local.sh`, #722), one `CONTRIBUTING.md` under `.github/` (#725), and maintainer
docs and archives (#727, #728).

## Release record

To be completed after the tag: tag, release PR, local full-run receipt, hosted checks and the site verifier.
