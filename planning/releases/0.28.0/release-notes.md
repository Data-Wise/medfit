# medfit 0.28.0

A GitHub release (2026-12-26) that stops or warns where effects were wrong without a message. CRAN stays on hold at 0.21.3 and PR #635 stays
shelved. The two-level API stays experimental.

## Refit if you used

These apply to `extract_mediation()` on `lm()`, `glm()` and `lmer()` fits and to `fit_mediation(engine = "glm")`. The `lmer` engine already
refused offsets and transforms of a mediator; it now also warns for a transform of the treatment. The `regmedint` engine already refused all of
these.

| Model | What was wrong | Since 0.28.0 |
|---|---|---|
| an offset that contains the treatment or a mediator, such as `offset(0.5 * X)` or `offset(rates[X + 1, "rate"])` in the mediator model or `offset(0.3 * M)` in the outcome model (#798) | that part of the path has no coefficient, so the NIE or NDE left it out | stops: put the term in the formula as a predictor |
| a transform of the treatment or a mediator next to the variable itself, such as `Y ~ X + M + I(M^2)`, `M:I(M - 1)`, `log(M)` or a spline (#807) | the effects read the main coefficient only and can be far from the average effect | warns, with the same numbers as before: use a model without the term for the effects |
| a product of the treatment and a transformed mediator, or the reverse, such as `X:I(M^2)`; or a treatment-by-mediator product with a transform of the treatment or another mediator in a mediator model (#807) | the NDE was wrong too | stops: leave the term out or, for `lm()` and `glm()` fits, write the product as `X:M` (`lmer()` fits support no such product). With `decomposition = "two_way"` the second case only warns |

A model that still runs gives the same estimates, standard errors and intervals as in 0.27.0.

## Other changes

- **`SensitivityPlotData`** (#811, experimental): the data of one panel of a sensitivity plot, drawn with `plot()` or, with ggplot2, `autoplot()`.
  It computes no result; it is for packages that do the analysis.
- The covariate warning of 0.27.0 (`medfit_moderated_path`) no longer appears for a mediator that is itself a transform with a covariate, such as
  `log(P / pop)`.
- The `regmedint` errors for an offset or a removed intercept recommend the `glm` engine only where its effects are right.

## Known limitations

- An offset or a transform computed beforehand as a new column, such as `d$z <- 0.5 * d$X`, is not detected.
- `engine = "glm"` with a binary mediator gives an NIE that is not the average effect: it multiplies a log-odds coefficient by `b`.
- With `X:C` in the mediator model and `M:C` in the outcome model, the indirect effect at the covariate's mean differs from the average one.

## Dependents

probmed 0.7.5 has the test changes for #798. probmed plans to draw its sensitivity plots from `SensitivityPlotData` in a later release.

## Maintainer-side changes (no user effect)

`codecov/patch` is report-only (#814). The missing-data page points to missingmed (#813), and stale
statements across the website and the help pages are corrected (#817).

## Release record

Tag `v0.28.0` at `697327ae` (release PR #816, merge commit; same tree as `285d44b7`). **Reduced release check, decided by the maintainer; there is no
GREEN receipt for this release.**

- Full suite on `8d9bb6e6`, the branch of #817: 33,739 passed, 0 failed, 8 skipped. `check-dev.py --site` passed on the final tree.
- Of the local-only simulation gates only `four-way-kat` ran: PASS, 6 of 6 checks. The others test the sem engine, whose code did not change.
- Tests with Suggests hidden: 4,269 passed, 0 failed, 142 skipped.
- 27 ordinary models give the same NIE, NDE and covariance matrix as 0.27.0.
- Two Codex reviews; the findings were reproduced, fixed and tested in #817.
- Hosted: every PR check green.

After the merge the four `main` workflows were green. The tagged source installs as 0.28.0: NIE and NDE of a one-mediator model equal the hand
calculation, `offset(0.5 * X)` and `X:I(M^2)` stop, and `I(M^2)` warns. The website shows 0.28.0.
