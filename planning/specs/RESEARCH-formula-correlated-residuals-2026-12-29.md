# Correlated mediator residuals in the formula interface

2026-12-29. Research only. Survey of other packages, 11 designs prototyped and tested, two judges (statistics; user and maintainer). Script: `planning/evidence-parallel-covariance/formula/check.R`.

Written on medfit 0.30.0.9000. Decided since: a list of formulas, and the separate argument `residual_cov` for what is assumed ([specification](SPEC-parallel-residual-covariance-2026-12-30.md), [ADR](ADR-residual-covariance-2026-12-31.md)). Where this file differs, those hold.

## Recommendation

Both judges put the same design first (9 of 10): a plain list of formulas, with the residual covariance always estimated and printed. The user states nothing.

```r
fit_mediation(Y ~ X + M1 + M2 + C, list(M1 ~ X, M2 ~ X + C),
              data = d, treatment = "X", mediator = c("M1", "M2"))
```

Printed: "Mediator equations fitted separately. Residual correlation of M1 and M2: 0.72 (estimated, used in the standard errors). It does not show why the mediators covary."

- **No syntax improves separate fits.** `cbind(M1, M2) ~ X`, `M1 ~~ M2`, `%~~%` and the list gave the same numbers. The gain is the filled-in covariance. Base R already has it: `vcov(lm(cbind(M1, M2) ~ X))` holds the same term (oracle for the fix).
- Coverage, n = 200, residual correlation .7, 0 stored / estimated: .905 / .943; different covariates .916 / .944.
- **A joint fit is a different choice** (`engine = "sem"`): with different covariates or missing data it changes the estimates. Gain with different covariates small (SD .0534 against .0549), and a covariate wrongly left out of one equation spread its error to the other mediator. Never the default.

## Later, optional

- `cbind(M1, M2) ~ X + C` as shorthand, only when `mediator` has two or more names (`cbind(s, f)` with a binomial family means successes and failures today).
- `M1 ~~ M2` in the list. The judges disagree: leave it out, because leaving it out means the opposite of what it means in lavaan; or accept it only when it is true and changes nothing (same covariates, linear mediators). Leave it out of the first version.
- Formulas for `engine = "sem"`.

## Refuse

A left side that is not the mediator, a mediator or the outcome on the right of a mediator equation, two equations for one mediator, a missing equation, names found neither in `data` nor as a constant. Robust errors and weights, until the cross term matches them.

## Rejected

`M1 | M2 ~ X | X + C` (a swapped order runs silently; `|` is logical OR), a "zero" setting (offers a wrong standard error), operators that name the reason (four causal stories fit equally well), fixed correlations, `m1 + m2 + y`, stacked data.

## Defects found in medfit 0.30.0 (reproduced), fixed in #859

1. `fit_mediation()` does not compare the left side of `formula_m` with `mediator`. `M2 ~ X + C` with `mediator = "M1"` returns M2's slope (.198) as M1's path (.576), no warning. `log(M1 + 20)` and `M1 | M2` also run.
2. `extract_mediation(structure = "parallel")` accepts `M2 ~ X + M1` without a message; a_2 is then not the total effect on M2.

## For lavaan and fit_sem() without `M1 ~~ M2`

Both judges: print the state for every fit; one suggests warning only when the user did not write the zero (`M1 ~~ 0*M2`).
