# medfit 0.30.0

A GitHub release (2026-12-29) that corrects standard errors and parametric bootstrap intervals that rounding had made
wrong, often without a message. CRAN stays on hold at 0.21.3. The two-level API stays experimental.

## Check your results if you used

"Raw date" below means a covariate far from 0 compared with its spread, such as a year, a day number or a time in seconds,
above all together with its square or another product.

| Result | What was wrong | What to do |
|---|---|---|
| `se_type = "sandwich"` (glm engine) with a raw date | any standard error could be wrong or `NaN`; with a treatment-by-mediator product those of the direct and total effects were hit first | refit |
| several mediators with a treatment-by-mediator product, and a raw date | the standard errors of the indirect, direct and total effects | refit |
| one mediator with a treatment-by-mediator product, and a raw day number or a time in seconds, with any `se_type` | the standard errors of INTref (the reference interaction), the direct and the total effect | center the date, and refit |
| `extract_mediation(vcov_fun = sandwich::vcovHC)` with a raw date | any standard error. This is not corrected: medfit now warns when it finds it | center the date, or use `fit_mediation(se_type = "sandwich")` |
| `bootstrap_mediation(method = "parametric")` or `med(boot = TRUE)`, when one standard error in the fit is about 10 million times another or more, or when the statistic uses the intercept and a raw date, as the direct effect with a product and a predicted mean do (#846, #848) | the interval | rerun; if medfit warns or stops, center the date first or use `method = "nonparametric"` |
| `se_type = "sandwich"` (glm engine) with some weights of exactly 0 | the standard errors and the parametric bootstrap intervals | refit, and rerun the intervals |
| `extract_mediation()` on a two-level lavaan fit with an algebraic equality across levels, such as `a^2 - a2^2 == 0`, under lavaan 0.7.4 (#635) | the equality could be missed, and the result was then for the within level only | extract again |

Where rounding has destroyed the answer, the standard error is now `NA`, with a warning that names the effect. A doubtful one is
kept and named. In both cases center the date and refit: `NA` does not mean that the effect is absent.

The estimates of the effects do not change, apart from the two-level fits above. Standard errors of other fits are the same as
in 0.29.0, apart from rounding. With the same `seed`, parametric bootstrap intervals move within simulation error; intervals
that were wrong can change a lot.

## New messages

- A warning of class `medfit_warning_vcov_inaccurate` names the standard errors that rounding has destroyed (`NA`) or that
  are doubtful. The parametric bootstrap gives the same class when it finds that the covariance matrix is inaccurate, and
  stops when the matrix cannot be used.

## Other changes

- `se_type = "sandwich"` with the glm engine no longer needs the sandwich package. When the model fits an observation almost
  exactly (leverage within 1e-13 of 1), all standard errors of that model are `NaN` with a warning that names the
  observation; some were reported before.
- With a treatment-by-mediator product, a term that the mediator model cannot estimate, or the product itself, stops with a
  message that names it. It stopped with `missing value where TRUE/FALSE needed`.
- A covariance matrix that lost the names of its rows or columns is still matched to the estimates by name.
- The standard error of the total effect is `NA`, not 0 or a wrong number, when the mediator is nearly equal to the
  treatment.
- An effect that a constraint fixes has the standard error 0. It could be `NaN`.
- In sensitivity plots, the labels of the reference lines no longer cover the points, and `autoplot()`
  breaks a long title or subtitle into lines (#840).
- medfit reads lavaan fits through lavaan's exported functions only, for lavaan 2.0. Thanks to Yves Rosseel for the patch
  (#845).

## Known limitations

- With a treatment-by-mediator product and a raw day number, the standard errors of INTref, the direct effect and the total
  effect are `NA`, or reported as doubtful: center the covariate and refit.
- medfit checks for lost digits in extracts from `lm()` and `glm()` fits and the glm engine. For lavaan and sem engine fits it
  finds only a covariance matrix that is impossible: center dates there too.
- The estimates themselves can be wrong, without a message, when a raw covariate far from 0 predicts the mediator or the
  outcome almost perfectly. In one constructed example (a coefficient of 100,000 on the square) the direct effect was off by
  1.2 standard errors. Center such a covariate.
- `medfit_warning_vcov_inaccurate` can appear although the result is right: with a year that covers only three values and its
  square, or with a cluster-robust matrix from fewer clusters than coefficients. A sandwich variance that is truly 0 is
  reported as `NA`.
- `extract_mediation(vcov_fun = sandwich::vcovHC)` still stores what that function returns, with its rounding; `tidy()` and
  `confint()` warn when they find it.
- A two-level path very close to 0 that is equated across levels can still be missed under lavaan 0.7.4.
- The limitations of [0.29.0](../0.29.0/release-notes.md) still hold.

## Dependents

No property or class changed. probmed, RMediation and missingmed read `@estimates` and `@vcov`; some values of `@vcov` are
now more accurate, and a sandwich matrix can have `NA` rows for a term that cannot be estimated, as `stats::vcov()` has.

## Release record

Tag `v0.30.0` at `9afa56bc` (release PR #852, merge commit; same tree as `87be5b29`). **Reduced release check, as for 0.27.0 to 0.29.0; there is no
GREEN receipt for this release.**

- Full suite on `ed65d8d0`: 35,310 passed, 0 failed, 2 skipped. The package code of the release differs by one trailing space.
- `check-dev.py --site` on the candidate: passed.
- Simulation gates `bootstrap-coverage`, `compare-lr`, `four-way-kat`, `twolevel-parity` and `lavaan-drift`: PASS, 29 of 29 checks. The others did not run.
- Tests of the built package with Suggests hidden: 4,362 passed, 0 failed.
- Hosted: the PR checks failed twice on three new tests that depended on the rounding of the platform (#853, #854; tests only). The third run: 24 checks
  green, one skipped (the site deploy). The corrected tests also pass on 24 random orders of the rows of their data.

After the merge the four `main` workflows were green. The tagged source installs as 0.30.0: NIE and NDE of a one-mediator model equal the hand
calculation, the sandwich standard error of the direct effect with a raw year and its square equals the one with centered years (0.0875; `NaN` in
0.29.0), and with a raw day number it is `NA` with a warning. The website shows 0.30.0.
