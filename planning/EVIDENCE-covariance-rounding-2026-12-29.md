# Evidence: rounding limits for standard errors and parametric draws (2026-12-29)

Follow-up to the review of PR #846. Every fit has a covariate `v = offset + c0` with its powers; the reference is the same
fit with `c0` (centering is a change of parameters, so effects and paths must not change). R 4 on macOS arm64.

| Question | Design | Result | Used in |
|---|---|---|---|
| When is a delta-method SE lost, model-based matrix? | offsets 0 to 3e5, spreads 4 and 30, n 100 and 600, squares and cubes; 612 effects (INTref, NDE, TE) | 174 off by more than 5%, all with bound / variance above 1e15; 28 others above it | `.lost_in_rounding()` |
| Near that limit? | sandwich INTref, 363 fits | 13 off by 5 to 15%, all between 1e14.5 and 1e15 | "can be wrong" from 1e14 |
| `sandwich::vcovHC()` matrices | same grid | errors start at a ratio of 1e10; 1,115 of 3,936 effects flagged, none missed | 1e10 for a noisy matrix |
| Paths from `sandwich::vcovHC()` | 552 path SEs | row asymmetry below 0.01: 446 of 447 within 5%; above 0.03: 9 of 105 | `.row_asymmetry()` |
| Bootstrap draws from `sandwich::vcovHC()` | 743 fits, offsets 0 to 5,000 | wrong NDE draws: 322 from one triangle, 174 from the mean of both; the eigenvalue check caught all 174 | `.draw_parameters()` |
| False alarms on ordinary fits | about 2,250 lm, glm, lavaan and sem engine fits | none; no standard error changed | all limits |
| A user's own bootstrap statistic, such as a predicted mean | 24 designs, then 2,160 random fits and 60 fits per date range, against the centered fit | below an eigenvalue of 2.2e-15 up to 2,000 times too wide; above it within 8% for a year or day number with its square, and up to 1.6 times for a linear term with mean/sd above 1e7. False alarms: a year over 3 values with its square (47 of 60), a cluster-robust matrix with fewer clusters than coefficients | `.coefficients_nearly_dependent()` |
| Effects whose variance is really 0 | HC3 with an outcome that does not vary at one mediator value; lavaan constraints with a product; 960 effects of raw-date fits | 0 is kept; the 309 lost ones stay `NA` | `.least_part()`, `.can_cancel()` |
| INTref just above the limit | product, day number over 21 days, 60 fits | `NA` in 28 although the old value was within 5%; over 7 days 58 of 60 old values were wrong | limit kept |
| HC3 from the QR decomposition | 20 family and link pairs, weights, offsets, `na.exclude` | equal to a hand calculation within 4e-15; raw year: NDE SE right to 0.1% (before: up to 9 times off) | `.vcov_hc3()` |

The two counts of 174 come from different studies; that they agree is a coincidence. `bound` is `(sum |g_i| se_i)^2`, the
largest variance a valid covariance matrix allows for the gradient `g`.
