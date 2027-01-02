# Grill: open decisions of `residual_cov`, 2026-12-31

Status on 2027-01-01: all decided. 1 is done (0.31.0). 3, 5 and 6 are built (#868). 4 is done: every limit met ([evidence](../EVIDENCE-parallel-covariance-coverage-2027-01-01.md)).
7: probmed 0.13.0 respects a stated zero. 2 is built (RC-25 to RC-27). The specification is corrected (version 5).
The [ADR](ADR-residual-covariance-2026-12-31.md) has the reasons.

| # | Question | Decision of the maintainer |
|---|---|---|
| 1 | How do the four fixes of faults in 0.30.0 reach users? | Own PR to dev, then release 0.31.0 before the covariance feature; ask before the release itself |
| 2 | Record of where each SEM residual variance comes from | Same release as the covariance feature, own PR after the lavaan and `fit_sem()` PR. probmed does not wait for it |
| 3 | Row check for separately fitted models (RC-4) | Keep: the outcome model has more than half of the mediator rows. Correct the specification |
| 4 | Coverage simulation | After the formula PR is merged; it gates the release. Show the size and ask before submitting |
| 5 | Robust standard errors, `residual_cov` not stated | One warning per call |
| 6 | RC-3, RC-5 to RC-9 as a group | Accepted |
| 7 | probmed 0.13.0 and a stated zero (RC-10) | probmed 0.13.0 respects it and waits for the reviewed formula PR on medfit's dev. No medfit release between the formula PR and the SEM PR |
