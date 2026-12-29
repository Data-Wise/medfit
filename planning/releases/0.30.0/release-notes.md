# medfit 0.30.0

A GitHub release (2026-12-29) that corrects standard errors and parametric bootstrap intervals that rounding had made
wrong, often without a message. CRAN stays on hold at 0.21.3. The two-level API stays experimental.

## Check your results if you used

| Result | What was wrong | Since 0.30.0 |
|---|---|---|
| `se_type = "sandwich"` (glm engine) with a covariate far from 0 compared with its spread, together with its square, such as a raw year or a raw day number | any standard error could be wrong or `NaN`; with a treatment-by-mediator product and a raw year those of the direct and total effects were hit first | right: refit. With a treatment-by-mediator product and a day number, INTref, the direct and the total effect are `NA` with a warning: center the covariate, and refit |
| several mediators with a treatment-by-mediator product and such a covariate | the standard errors of the direct and total effects | right with a raw year: refit. With a day number `NA` with a warning: center the covariate, and refit |
| one mediator with a treatment-by-mediator product and a raw day number, with any `se_type` | the standard errors of INTref, the direct and the total effect | `NA` with a warning: center the covariate, and refit |
| `bootstrap_mediation(method = "parametric")` or `med(boot = TRUE)`, when one standard error in the fit is about 10 million times another or more, or the statistic uses the intercept and nearly dependent covariates such as a predicted mean (#846, #848) | the interval | right, or a warning or an error says that the covariance matrix cannot be used: rerun |
| `se_type = "sandwich"` (glm engine) with some weights of exactly 0 | the standard errors | right: refit |
| `extract_mediation()` on a two-level lavaan fit with an algebraic equality across levels, such as `a^2 - a2^2 == 0`, under lavaan 0.7.4 (#635) | the equality could be missed, and the result was then for the within level only | the equality is found: extract again |

The estimates of the effects do not change. Other standard errors are the same as in 0.29.0, apart from rounding. Every
parametric bootstrap interval moves within simulation error for a fixed `seed`.

## New messages

- A warning of class `medfit_warning_vcov_inaccurate` names the standard errors that rounding has destroyed (`NA`) or that
  are doubtful. The parametric bootstrap gives the same class when it finds that the covariance matrix is inaccurate, and
  stops when the matrix cannot be used.

## Other changes

- `se_type = "sandwich"` with the glm engine no longer needs the sandwich package.
- With a treatment-by-mediator product, a term that the mediator model cannot estimate, or the product itself, stops with a
  message that names it. It stopped with `missing value where TRUE/FALSE needed`.
- `@vcov` is read by its names, also when one side has none or the columns are in another order.
- The standard error of the total effect is `NA`, not 0 or a wrong number, when the mediator is nearly equal to the
  treatment.
- An effect that a constraint fixes has the standard error 0. It could be `NaN`.
- `plot()` and `autoplot()` of a `SensitivityPlotData` keep the value of a guide clear of the markers, and `autoplot()`
  breaks a long title or subtitle into lines (#840).
- medfit reads lavaan fits through lavaan's exported functions only, for lavaan 2.0. Thanks to Yves Rosseel for the patch
  (#845).

## Known limitations

- With a treatment-by-mediator product and a raw day number, the standard errors of INTref, the direct effect and the total
  effect are not computed: center the covariate. A plan to compute them is being written.
- The estimates themselves can be wrong, without a message, when a raw covariate far from 0 predicts the mediator or the
  outcome almost perfectly. In one constructed example (a coefficient of 100,000 on the square) the direct effect was off by
  1.2 standard errors. Center such a covariate. A warning is planned.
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
