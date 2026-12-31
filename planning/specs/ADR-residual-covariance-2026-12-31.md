---
decisions:
  - {id: RC-1, title: "The engine argument alone chooses separate (glm) or joint (sem) fitting; no second argument", status: decided, date: 2026-12-31}
  - {id: RC-2, title: "Formulas: a residual covariance that is not stated is estimated, with a note; SEM text is taken literally, with a warning when a pair is left out", status: decided, date: 2026-12-30}
  - {id: RC-3, title: "The divisor of the residual covariance is tr(P_j P_l), the same in medfit and probmed", status: decided, date: 2026-12-31}
  - {id: RC-4, title: "The outcome model must have more than half of the mediator rows; otherwise the covariance is not computed", status: decided, date: 2026-12-31}
  - {id: RC-5, title: "The accuracy check of a user's covariance function compares matrices without covariance between the mediator models", status: decided, date: 2026-12-31}
  - {id: RC-6, title: "The result records each pair in the property residual_cov, last in the class; field and status names are a contract with probmed", status: decided, date: 2026-12-31}
  - {id: RC-7, title: "At most one note and one warning per call, raised after the extraction; bootstrap draws are silent", status: decided, date: 2026-12-31}
  - {id: RC-8, title: "With separate fits, all pairs are estimated or all are zero; anything else stops and shows the line for fit_sem()", status: decided, date: 2026-12-31}
  - {id: RC-9, title: "Joint models with a treatment-by-mediator product keep their divisor", status: decided, date: 2026-12-31}
  - {id: RC-10, title: "No medfit release between the formula PR and the SEM PR; probmed 0.13.0 respects a stated zero and waits for the formula PR on dev", status: decided, date: 2026-12-31}
  - {id: RC-11, title: "The source of each SEM residual variance is recorded in the same release, in its own PR after the SEM PR", status: decided, date: 2026-12-31}
---

# ADR: residual covariance of parallel mediators

**Date:** 2026-12-31. **Status:** decided by the maintainer: RC-1 and RC-2 first, the others in the grill of 2026-12-31
([grill](GRILL-residual-cov-decisions-2026-12-31.md)). The formula and `lm()`/`glm()` side is built on
`feature/parallel-covariance-residual-cov`; see "What is built". Specification: branch `plan/parallel-covariance`
(version 4). Faults found on the way and in the code reviews: [evidence](../EVIDENCE-parallel-covariance-reviews-2026-12-31.md).

## Context

Mediators with correlated residuals have correlated `a` paths, also when each regression is fitted alone. Through 0.31.0 `@vcov` had 0 there, so standard errors of the
total indirect effect, the total effect and contrasts were wrong: 95% intervals of the total indirect effect covered 88 to 90%. The calculation was merged
switched off (#862). This record covers what users see and why.

## Decisions

**RC-1. One argument for how the model is fitted.** `engine = "glm"` fits each equation separately, `engine = "sem"` all together. Rejected: a second
argument. It would allow four combinations, of which two exist.

**RC-2. Defaults.** In formulas nobody has said that the covariance is 0, so medfit estimates it and says so. In lavaan or `fit_sem()` text a missing
`M1 ~~ M2` means 0 in both programs, so medfit does not change the model and warns. Rejected: a silent 0 for formulas (the fault itself); adding the line to the user's text.
The warning for SEM text is decided and not built yet (next PR).
Consequence: standard errors of `lm()` calls change; `residual_cov = M1 ~~ 0*M2` gives the old ones. Estimates do not change.

**RC-3. Divisor.** S_jl = e_j'e_l / tr(P_j P_l), with P_j the residual projection of model j. Rejected: sqrt((n - p_j)(n - p_l)), too small a covariance with
different covariates and few cases (.75 of the true value at n = 40 with 10 covariates each); one common regression, 1.7 times too large when a model leaves out a covariate that matters.
With equal covariates all three agree. Each package tells the other before changing it.

**RC-4. Rows.** Two mediator models can have the same variables in a different row order. The outcome model has both mediators and is the only evidence against that, so it must cover
more than half of the rows. The specification says that rows dropped only by the outcome model never prevent the covariance; that sentence is to be corrected. Rejected: accepting any
overlap. Cost: with half or more of the outcomes missing, separately fitted models get 0 and a warning. `fit_mediation()` fits all models to the same rows and is not affected.

**RC-5. Accuracy check.** For a user's covariance function medfit compares its matrix with medfit's own, to find digits lost in rounding. The user's matrix has 0 between the mediator models. If
medfit's own had the new covariance, the two would differ in an assumption and not in accuracy: Codex reproduced a false warning. So the comparison leaves the covariance out. This holds only
while no code writes that covariance beside a user's function.

**RC-6. Record.** `residual_cov` is `NULL` (not recorded, also for objects saved by 0.30.0, which lack the property) or a list with `pairs`: `m1`, `m2`, `stated`, `status` (`estimated`, `zero`,
`fixed`, `not_computed`), `covariance`, `correlation`, `sample_correlation`, `reason`. The correlation used and the sample correlation differ with different covariates, so both are kept.
`covariance` is the value in `@vcov`: 0 and not `NA` when not computed. Read it through a guarded accessor.

**RC-7. Signals.** The extraction can run twice in one call, so a note raised inside it would appear twice. Notes come after it. A bootstrap signals at the point estimate only; a muffled draw is not a failed draw.

**RC-8. What separate fits can state.** A fixed number needs a joint fit, and most mixtures of zeros and estimates give an impossible covariance matrix. Known gap: with one binomial mediator of
three, medfit estimates one pair and leaves two at 0, and no statement can express that; the warning says so. A statement that cannot be computed has its own error class, which the specification did not name.

**RC-9. Product models.** They must have the same covariates, so both divisors give the same number. Exception: a mediator model without the treatment is accepted, and the covariance is then up to about 4%
too small (ratio .957 at n = 14). Left as it is; a change needs its own check against an independent calculation.

**RC-10. Release order.** The two defaults of RC-2 are explained together, so both PRs ship in one release. probmed ignores a stated zero today and would estimate the correlation without a message.

**RC-11. Source of SEM variances.** The extract keeps the value of a residual variance but not whether it was free, fixed or tied. probmed asked for it. Not in `equations`, which means one record per `lm()`/`glm()` fit.
probmed's reviews ended on 2026-12-31: probmed does not need the record for 0.13.0. Position and free, fixed or tied are too little; the content it proposes, per residual variance: position in
`@estimates`; free, fixed or on a bound; shared with another equation or tied by a constraint; and per extract, whether it is standardized. Decided 2026-12-31: same release, own PR. Not built.

## What is built

| Decision | In the formula PR |
|---|---|
| RC-1 | yes for `glm`: a list of mediator formulas fits each equation separately; `engine = "sem"` does not take formulas lists |
| RC-2 | formulas and `lm()`/`glm()` fits: yes. SEM text: no warning yet |
| RC-3 to RC-9 | yes |
| RC-10 | a release rule; nothing to build |
| RC-11 | not built |

After the code reviews, `fit_mediation()` also stops where a formula value outside `data` cannot follow the rows. An earlier
version selected such values with the rows; see the evidence file for why it was dropped and what the stop costs.

## Also decided on 2026-12-31

The faults of released versions got their own PR and shipped in 0.31.0. The coverage simulation runs on Hopper after the formula PR is merged and gates the release. Robust standard errors give one warning per call
when nothing is stated.
