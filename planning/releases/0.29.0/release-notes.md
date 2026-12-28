# medfit 0.29.0

A GitHub release (2026-12-27) that corrects wrong natural direct effects (NDE), total effects and standard errors, and adds
`mediator_reference_mean()`. CRAN stays on hold at 0.21.3 and PR #635 stays shelved. The two-level API stays experimental.

## Check your results if you used

| Result | What was wrong | Since 0.29.0 |
|---|---|---|
| several mediators with a treatment-by-mediator product (`JointMediationData`), when the mediator models code the same covariate differently: another contrast, reference level, order of the levels or type (#833) | the NDE, the total effect, `pm()` and the standard errors could be wrong; the paths, the CDE and the NIE were right | right. Extract again: a saved object keeps the wrong NDE |
| any `lm()` or `glm()` fits with a covariate column named like the treatment or a mediator, such as the column `M1` of a factor `M` with level `1` next to the mediator `M1` | any effect, the NIE included, depending on the order of the terms | stops: rename a variable or the levels, and refit |
| a treatment-by-mediator product and two columns of one name in a mediator model, such as `K2` next to a factor `K` with level `2` | the NDE and the total effect could be wrong | stops: rename and refit |
| a result with a treatment-by-mediator product and covariates whose `@data` you removed or replaced (#820, #828); results pooled by missingmed are an example | the standard errors of the NDE and the total effect; with several mediators also the NDE from `joint_effects()` | right for several mediators extracted with 0.29.0; `NA` with a warning for other results. `engine = "regmedint"` was not affected |
| `engine = "regmedint"` with `engine_args = list(yreg = "loglinear")` (#819) | the standard errors, which were too large for a binary outcome | the robust ones of regmedint: refit |
| one mediator without a product, with an `lm()` mediator model and a `glm()` outcome model that did not converge, or a `MASS::rlm()` fit that did not (#822) | recorded as converged | `@converged` is `FALSE`; the estimates are the same |

Every other effect and standard error is the same as in 0.28.0, apart from rounding.

## New

- **`mediator_reference_mean()`** (#820): the mean of the mediator at treatment 0 of a linear one-mediator fit with a
  treatment-by-mediator product, as weights on the estimates. A package that draws the coefficients can then compute the NDE
  and the total effect from each draw.

## Other fixes

- The cluster bootstrap of a between-level effect works for a two-level lavaan fit made with `h1 = FALSE` (#821).
- One mediator with an `lm()` and a `glm()` model no longer stops with an unclear error (#822).
- Several mediators with a product work for `glm()` fits with `na.action = na.exclude` and dropped rows (#834).

## Known limitations

- An affected object of #833 saved by an older version keeps its wrong NDE. `joint_effects()` often gives `NA` for it, but not
  when the columns have the same names under another contrast (`contr.sum` and `contr.helmert`).
- With `options(medfit.covariate_mean_variance = TRUE)`, lost covariate rows drop the added variance without a message.
- The limitations of [0.28.0](../0.28.0/release-notes.md) still hold.

## Dependents

RMediation needs 0.29.0 for `mediator_reference_mean()`. missingmed removes `@data` when it pools, so the standard errors of
the pooled NDE and total effect are `NA`.

## Release record

Tag `v0.29.0` at `5102606f` (release PR #838, merge commit; same tree as `47691d6e`). **Reduced release check, as for 0.27.0 and 0.28.0; there is no
GREEN receipt for this release.**

- Full suite on `47691d6e`: 34,804 passed, 0 failed, 8 skipped. `check-dev.py --site` passed.
- Of the simulation gates only `four-way-kat` ran: PASS, 6 of 6 checks. The others test the sem engine, whose code did not change.
- Tests with Suggests hidden: no failure.
- 72 ordinary models over all structures and engines compared with an installed 0.28.0, and 6,800 extractions compared with `dev`: the only differences
  are those named above.
- Hosted: 27 PR checks green, one skipped (the site deploy).

After the merge the four `main` workflows were green. The tagged source installs as 0.29.0: NIE and NDE of a one-mediator model equal the hand
calculation, the joint NDE with two codings of a factor equals the one from `predict()` and does not change without `@data`, a column `M1` of a factor
`M` stops, and the weights of `mediator_reference_mean()` give the NDE. The website shows 0.29.0.
