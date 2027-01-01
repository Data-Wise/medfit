# Evidence: coverage of intervals with the estimated residual covariance, 2027-01-01

The simulation that gates the release of `residual_cov` ([ADR](specs/ADR-residual-covariance-2026-12-31.md), [grill](specs/GRILL-residual-cov-decisions-2026-12-31.md) 4).
It tests the default for formulas and `lm()`/`glm()` fits, built in #868: a pair that is not stated is estimated.

**Result.** All four limits, fixed before the first run, are met in all 24 settings. The control shows the fault of medfit 0.31.0 and earlier, so the simulation can find it. No result failed.

| Run | |
|---|---|
| Job | 4394427 on Hopper, 2027-01-01 |
| medfit | commit `27452cfd` (#868), `0.31.0.9000` |
| Settings | 24: correlation of the mediator errors -.5, 0, .5, .8; n = 50, 100, 400; equal covariates (none), or one covariate in each mediator model (different, correlated .5) |
| Data sets | 10,000 per setting; simulation error of a coverage about .2 points |
| Failed or not finite | 0 of 240,000 |

## Coverage of 95% intervals

In percent: design without covariates / with different covariates. The true indirect effect is .25, the true total effect .45.

| Errors correlate | n | Total indirect effect: default | `fit_sem()` with `M1 ~~ M2` | stated zero (0.31.0) | Total effect: default | stated zero |
|---|---|---|---|---|---|---|
| -.5 | 50 | 93.8 / 93.7 | 93.2 / 92.6 | 95.8 / 95.4 | 94.9 / 95.5 | 95.9 / 96.2 |
| -.5 | 100 | 94.0 / 94.1 | 93.6 / 93.7 | 96.6 / 96.6 | 94.9 / 95.4 | 95.9 / 96.3 |
| -.5 | 400 | 94.6 / 94.7 | 94.6 / 94.6 | 97.8 / 97.7 | 94.9 / 94.9 | 96.1 / 95.8 |
| 0 | 50 | 94.5 / 94.6 | 94.0 / 93.7 | 94.5 / 94.6 | 95.0 / 94.8 | 95.0 / 94.8 |
| 0 | 100 | 94.4 / 94.2 | 94.1 / 93.7 | 94.5 / 94.3 | 94.6 / 95.1 | 94.6 / 95.1 |
| 0 | 400 | 94.4 / 94.7 | 94.4 / 94.5 | 94.5 / 94.7 | 95.1 / 95.3 | 95.2 / 95.3 |
| .5 | 50 | 95.3 / 95.5 | 94.8 / 94.8 | 92.7 / 92.9 | 94.7 / 95.0 | 93.8 / 94.3 |
| .5 | 100 | 95.0 / 94.8 | 94.8 / 94.6 | **91.7 / 91.1** | 94.8 / 95.2 | 93.9 / 94.1 |
| .5 | 400 | 94.9 / 95.3 | 94.8 / 95.2 | **90.4 / 90.8** | 95.3 / 95.2 | 94.2 / 94.1 |
| .8 | 50 | 95.6 / 95.3 | 95.1 / 94.7 | 92.4 / 92.2 | 94.7 / 94.9 | 93.9 / 93.8 |
| .8 | 100 | 95.5 / 95.3 | 95.3 / 95.0 | **90.6 / 90.2** | 95.1 / 95.1 | 93.7 / 93.8 |
| .8 | 400 | 94.8 / 95.0 | 94.8 / 95.1 | **87.5 / 88.5** | 94.7 / 94.8 | 92.8 / 93.1 |

Bold: the settings in which the control had to miss a limit.

## Limits

| Limit | Result |
|---|---|
| 1. Total effect, design without covariates: within 1.0 point of `lm(Y ~ X)`; 93.5 to 96.5% for n of 100 or more | largest difference .41 points; 94.6 to 95.3% |
| 2. Total indirect effect: within 1.0 point of `fit_sem()` for n of 100 or more, 2.0 points for n = 50 | largest difference .49 and 1.14 points |
| 3. Mean standard error over the spread of the estimates: .95 to 1.05 for n of 100 or more, .90 to 1.10 for n = 50 | .990 to 1.030, and 1.012 to 1.038 |
| 4. Failed results below .5% | none |
| Control: the stated zero misses limit 2 or 3 for correlations of .5 and .8 with n of 100 or more | in all 8 settings; its standard errors are .78 to .88 of the spread |

With a correlation of -.5 the stated zero errs in the other direction: standard errors about 1.21 to 1.22 times too large.

## What it does not show

- Nothing about the SEM side: `fit_sem()` is only a comparison here, and the warning and the record of fitted SEMs were built after this run.
- Normal errors with one covariance for both treatment groups, linear models, complete data, a 0/1 treatment, two mediators. Intervals are normal intervals with delta-method standard errors, not bootstrap intervals.
- Paths of .3 and .4. With paths near 0 a normal interval of a product is not good, with any covariance.

## Files

In [`evidence-parallel-covariance-coverage/`](evidence-parallel-covariance-coverage/): `LIMITS.md` (design and limits, as fixed on 2026-12-31), `sim.R` (one setting per call), `judge.R` (reads the 24 result files and checks the
limits) and `summary.csv` (its output, one row per setting). The 24 result files are not included; `sim.R` writes them again, with seeds fixed in the script.
