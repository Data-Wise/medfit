# Grill: covariance between parallel mediator models

Date: 2026-12-29. Basis: research on identification with parallel mediators (not in this repository).
Status 2027-01-01: decided and built (#862, #868, #869). Later decisions: [ADR](ADR-residual-covariance-2026-12-31.md).

| # | Question | Answer | Consequence |
|---|---|---|---|
| 1 | How should medfit correct the standard error of the total indirect effect? | Correct by default (maintainer) | Reported results change; release notes say so |
| 2 | Is it only precision? Correlated and uncorrelated mediators make different identification assumptions (maintainer's objection) | Investigated and reviewed. Answer 1 stands. Added: the documentation must state what the total and the single products need | No causal advice based on the residual correlation |
| 3 | What to do where the ordinary formula does not hold (a user's covariance function, weights, logistic mediators, different rows, a mediator covariate missing from the Y model)? | Warn there (maintainer) | Those cases stay uncorrected in the first version; never a silent 0. Stacked scores are deferred. Changed by the maintainer on 2027-01-01: no warning for a mediator covariate missing from the Y model (ADR RC-28) |
| 4 | How should the two syntaxes relate? | Compatible, and a warning or note when the covariance is not stated (maintainer) | `SPEC-parallel-residual-covariance-2026-12-30.md` |

## Open

None. Formula interface: RC-1, RC-2, RC-8. Fitted SEMs: RC-12 to RC-21. Evidence: [coverage](../EVIDENCE-parallel-covariance-coverage-2027-01-01.md).
