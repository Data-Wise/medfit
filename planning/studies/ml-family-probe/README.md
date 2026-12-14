# ML-family estimator probe (M0, 2026-12-07)

Task M0 of `planning/PLAN-partial-rows-in-scope-parity-2026-12-07.md`. Oracle: lavaan 0.7-3, estimators MLM, MLMV, MLF,
with ML as the reference and MLR as the control, on the five cells of `tests/sim/sem-mlr-gate.R` (same seed 20261125 and
generator), `fixed.x` TRUE and FALSE, `meanstructure = TRUE`.

Run from the package root: `Rscript planning/studies/ml-family-probe/probe-lavaan-mlfamily.R` (about 5 s, deterministic;
`MUTANT=gamma_nofx|sb_df1|w_nodrop` damages the hand computation and the script must fail).

| File | Content |
|---|---|
| `oracle-mlfamily-2026-12-07.csv` | lavaan values: `est`, `se`, `chisq`, `df`, `chisq_scaled`, `df_scaled`, `scaling_factor`, `shift`, `trace_ug`, `pvalue_scaled` |
| `options-mlfamily-2026-12-07.csv` | the options each estimator implies, from `lavInspect(fit, "options")` |
| `checks-mlfamily-2026-12-07.csv` | gaps: lavaan against its own ML, medfit ML and the MLR control against lavaan, the hand computations against lavaan |
| `sessionInfo-mlfamily-2026-12-07.txt` | R, lavaan and platform |

## Options each estimator implies (measured, confirmed by `?lavOptions`)

| Estimator | `se` | `test` | `information` | Estimates |
|---|---|---|---|---|
| `MLM` | `robust.sem` | `satorra.bentler` | expected | identical to ML (gap 0) |
| `MLMV` | `robust.sem` | `scaled.shifted` | expected | identical to ML |
| `MLF` | `standard` | `standard` | `first.order` | identical to ML |
| `MLR` | `robust.huber.white` | `yuan.bentler.mplus` | observed | identical to ML |

lavaan 0.7-3 also has `MLMVS` (`test = "mean.var.adjusted"`, Satterthwaite style), not in the plan.

## What the hand computation fixed (all gaps at most 5e-14, limit 1e-8)

- The Satorra-Bentler factor is `tr(U Gamma) / df` with the normal-theory weight `W`, the model Jacobian `D`,
  `U = W - W D (D' W D)^-1 D' W`, and `Gamma` the **sample** fourth-moment matrix (divisor n). A normal-theory `Gamma`
  (the inverse of `W`) gives a factor of exactly 1, so the wording "normal-theory fourth moments" in the header of
  `R/sem-mlr.R` and in the plan's M2 row is wrong for the factor and for the MLM standard errors.
- `MLM` standard errors: `(D' W D)^-1 D' W Gamma W D (D' W D)^-1 / n` (expected-information bread, sample `Gamma`).
- `fixed.x = TRUE` changes `Gamma`, not only the dropped rows: lavaan uses the fixed-regressor moment matrix (casewise
  `g(y_i) - g(yhat_i)`, `yhat_i` the OLS fit of the other variables on `(1, x)`), then keeps the moments that are not
  both fixed-x. Dropping rows of the plain `Gamma` is off by 0.08 to 0.36 in the trace.
- `MLMV`: `a = sqrt(df / tr((U Gamma)^2))`, `b = df - a tr(U Gamma)`, statistic `a T + b`; lavaan's `scaling.factor` is
  `1 / a`, `shift.parameter` is `b`, and `df.scaled` equals `df`. Only the eigenvalues of `U Gamma` are needed.
- `MLF` standard errors: the inverse of the cross product of the casewise model scores.
