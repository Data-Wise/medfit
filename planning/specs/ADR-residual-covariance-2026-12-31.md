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
  - {id: RC-12, title: "SEM text that leaves a pair out gives one warning in every case; no milder message where the zero does not matter", status: decided, date: 2027-01-01}
  - {id: RC-13, title: "The status of a pair follows from the structure of the model: estimated when a parameter that the model does not hold enters the covariance", status: decided, date: 2027-01-01}
  - {id: RC-14, title: "The model holds a parameter by a written number, equal bounds, linear equality constraints, or a nonlinear one in which it is the only free parameter", status: decided, date: 2027-01-01}
  - {id: RC-15, title: "A held parameter has the number that the model states, not the solver's; a solver allowance only for nonlinear constraints", status: decided, date: 2027-01-01}
  - {id: RC-16, title: "The residual of a mediator is its disturbance plus those of the latent variables that act on it and are not measured elsewhere", status: decided, date: 2027-01-01}
  - {id: RC-17, title: "On a fitted SEM residual_cov is a check against the record, in model units; it never changes or refits the model", status: decided, date: 2027-01-01}
  - {id: RC-18, title: "A false zero, fixed or warning from written numbers, bounds or linear constraints is a defect; a missed constant total is a listed limit", status: decided, date: 2027-01-01}
  - {id: RC-19, title: "Signals come from the finished object; two-level fits get the warning per level and no record; a bootstrap passes a residual_cov error on", status: decided, date: 2027-01-01}
  - {id: RC-20, title: "Where the fit does not meet a linear constraint or equal bounds, status and covariance stay those of the model as written, the correlation is NA, and reason says so", status: decided, date: 2027-01-01}
  - {id: RC-21, title: "No sample correlation for ordered variables with parameterization = theta; otherwise it is that of the underlying responses", status: decided, date: 2027-01-01}
---

# ADR: residual covariance of parallel mediators

**Date:** 2026-12-31. **Status:** decided by the maintainer: RC-1 and RC-2 first, the others in the grill of 2026-12-31
([grill](GRILL-residual-cov-decisions-2026-12-31.md)). RC-12 to RC-21 (2027-01-01) were made while the lavaan and `fit_sem()`
side was planned and reviewed, under the maintainer's standing go-ahead for this work (take the recommended option and record it
here); the maintainer has not ruled on them one by one. What exists: "What is built". Specification: branch
`plan/parallel-covariance` (version 4). Faults found on the way and in the code reviews: [evidence](../EVIDENCE-parallel-covariance-reviews-2026-12-31.md).

## Context

Mediators with correlated residuals have correlated `a` paths, also when each regression is fitted alone. Through 0.31.0 `@vcov` had 0 there, so standard errors of the
total indirect effect, the total effect and contrasts were wrong: 95% intervals of the total indirect effect covered 88 to 90%. The calculation was merged
switched off (#862). This record covers what users see and why.

## Decisions

**RC-1. One argument for how the model is fitted.** `engine = "glm"` fits each equation separately, `engine = "sem"` all together. Rejected: a second
argument. It would allow four combinations, of which two exist.

**RC-2. Defaults.** In formulas nobody has said that the covariance is 0, so medfit estimates it and says so. In lavaan or `fit_sem()` text a missing
`M1 ~~ M2` means 0 in both programs, so medfit does not change the model and warns. Rejected: a silent 0 for formulas (the fault itself); adding the line to the user's text.
The warning for SEM text: RC-12.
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

**RC-10. Release order.** The two defaults of RC-2 are explained together, so both PRs ship in one release. probmed ignored a stated zero on 2026-12-31 and would have estimated the correlation without a message; probmed 0.13.0 (2027-01-01) respects it.

**RC-11. Source of SEM variances.** The extract keeps the value of a residual variance but not whether it was free, fixed or tied. probmed asked for it. Not in `equations`, which means one record per `lm()`/`glm()` fit.
probmed's reviews ended on 2026-12-31: probmed does not need the record for 0.13.0. Position and free, fixed or tied are too little; the content it proposes, per residual variance: position in
`@estimates`; free, fixed or on a bound; shared with another equation or tied by a constraint; and per extract, whether it is standardized. Decided 2026-12-31: same release, own PR. Not built.

**RC-12. One warning.** The specification had a second form: a message instead of the warning where neither estimates nor standard errors depend on the zero. Dropped. It holds only when many
conditions are met together: ordinary maximum likelihood, standard errors from a bootstrap or a sandwich with observed information, unstandardized estimates, observed variables, the same predictors,
complete data, no constraint or fixed path, and no third mediator with other predictors. The reviews ran models that break each one: with `estimator = "MLR"` and one label on both `a` paths, for
example, estimates and standard errors move. A wrong "nothing depends on it" is worse than a warning too many, RC-2 and RC-7 ask for one warning, and one line in the model ends it. So the text says what
*can* depend on the zero. Cost: a few fits are warned although nothing changes. The sentence of the specification is corrected with its other corrections.

**RC-13. Structure, not values.** The covariance of a pair is a sum of products of parameters. If a parameter that the model does not hold is in it, the status is `estimated`; if not, the value says `zero` or
`fixed`. Rejected, each after a reviewer found a model that it read wrongly:
- the standard error: an active bound or any inequality in the model makes it 0, or not 0, for other reasons;
- the size of the estimate: it depends on the units;
- the covariance at two sets of trial values, projected on the constraints (up to version 5 of the plan): thresholds again, and wrong with variables in very different units.

**RC-14. What the model holds.** Equality constraints are read from their text: linear ones together, by elimination; a nonlinear one only when one free parameter occurs in it. Inequalities, and bounds on one side, hold
nothing, also when they are active. With `a*r == 0` the data choose the factor that is 0, so neither is held, also in `fit_sem()`, which solves one branch per factor.
`abs()`, `min()` and `max()` of numbers are replaced by their value first, because `stats::D()` has no derivative for them: without that, `b == abs(0)` on a loading gave a false `zero` with the warning. With a parameter inside, the constraint holds
nothing. Rejected: counting that factor as held
(version 6), which gave `zero` in 76 of 150 fits; the gradient of nonlinear constraints, whose size depends on units and on where the solver stopped.

**RC-15. Which number.** A solver leaves a held parameter near its number, not at it: `r == 0` can end at 2e-7. So the record takes the number from the constraints or bounds. `b == 0.8` then reads like a written `0.8`. Rejected:
the solver's number with an allowance of 1e-5 residual standard deviations for every constraint (up to version 7): a covariance of 5 held by a constraint read as 0 when the mediators had large units. The allowance stays where only a solver knows the
number, in nonlinear constraints. Elimination replaced the pseudo-inverse of the plan: on 19,541 random systems the first had no error, the second read 1,291 zeros as not zero. Constraints that contradict each other give no number, and
the solver's stays. `@estimates` and `@vcov` never change.

**RC-16. Equation residual.** What is left of a mediator after everything that predicts it: its own disturbance plus those of unmeasured latent causes, `G S G'` ([Methods](../../vignettes/articles/methods.qmd)). Without a latent cause that is the value of the `~~` line.
A latent variable measured elsewhere is a covariate: two indicators other than the mediators and the outcome, or one whose own residual variance is not free. The rule is the same for `~` and `=~`, because `M1 ~ L` and `L =~ M1` are the same path.
A loading held at 0, or by a nonlinear constraint, does not measure. Rejected: subtracting the predictors from the full implied covariance, which loses all digits with a covariate in large units; reading only the `~~` line, which misses
`U =~ M1 + M2`.

**RC-17. A check.** `residual_cov` on a fitted SEM is compared with the status and covariance of the record, for the pairs it names. So with a line and a latent cause it is about the sum. Numbers are in model units, also with
`standardized = TRUE`; `correlation` is the standardized value. Rejected: comparing with the written line only; standardized numbers in `covariance`, which would make one statement true for one call and false for the other.

**RC-18. Which side may be wrong.** A false `zero` or `fixed` misinforms or stops a right statement, so it is a defect. A constant total that reads `estimated` gives no warning and is a limit:
1. free parameters that cancel or are tied (`v + r == 0.5`), and nonlinear constraints on several of them (`r/sqrt(v1*v2) == 0`, `a*r == 0`). `residual_cov = M1 ~~ 0*M2` is then refused, and the line that the error offers works;
2. nonlinear constraints on one parameter that are always true (`r^2 == r*r`) or have several roots read as held;
3. nonlinear constraints that hold the loadings of all outside indicators but one in a form with several free parameters;
4. coefficients of linear constraints that agree to about 1e-12 count as equal, also through products of small coefficients in a chain (`c == 0.000001*b; a == b + 0.000001*c` makes `a` and `b` equal);
5. a constraint that the program leaves unmet. lavaan does so with variables in very large or small units, for equal bounds and for `==` beside an inequality. For linear constraints and bounds see RC-20; for a nonlinear one the
   record has the solver's number. Remedy: write the number in the model;
6. a parameter inside `abs()`, `min()` or `max()`. On a loading, `abs(b) == 0` can give a false `zero`.

**RC-19. Where the signals are raised.** In the two methods, when the object is complete, so a call that fails gives no warning first. Two-level parallel fits get the warning from the place where both programs meet, with the lines under their level; a
between level that medfit calls unidentified is skipped. They get no record: the two-level classes have no such property. A `fit_sem()` FIML fit cannot leave the pair out, because the model is refused. `residual_cov` stops for one mediator, chains and
two-level fits, as before. When too few draws of a bootstrap succeed and the statistic stops with a `residual_cov` error, that error is raised and not "too many samples failed".

**RC-20. Where the fit does not meet the model.** With mediators in very large or small units, lavaan drops equal bounds, and `==` beside an inequality: the log-likelihood is then that of the model without them. `status` and `covariance` stay those of the model
as written. If the covariance of the pair at the fit's own numbers differs by more than 1e-3 residual standard deviations (of the fit), `correlation` is `NA` and `reason` adds "the fit does not meet the constraint on this covariance". Reason: bounds of 0.2 gave
a recorded correlation of 1e5, the model's number over the fit's variances, and a silent difference hides that `@estimates` and `@vcov` belong to a model with a free covariance. Alternatives rejected: following the fit, because the status would depend on the
units again (RC-13); a warning of its own, because it is a rare fault of lavaan and the record is the place for it.

**RC-21. Ordered mediators.** lavaan's sample moments are those of the underlying responses, so that is what `sample_correlation` describes. With `parameterization = "theta"` the paths are in other units, and the number was wrong (.18 for .35 in one
example): it is now `NA` in every such fit, also when only the outcome is ordered, and the warning gives none. lavaan's defaults (`conditional.x = TRUE`) give `NA` already. Alternative rejected: dividing the moments by lavaan's `~*~` scales. It gave the right numbers in the models tried, but for a rare
pair of options it adds a rule on lavaan's parameter table to keep up with.

The error for a pair with a latent cause (RC-17) says that a line on the pair sets only the rest of the covariance, beside what latent variables add. Before, it said that a line does not set such a covariance, which is not so: 0.25 from a latent cause and a written
0.25 make 0.5.

## What is built

| Decision | State |
|---|---|
| RC-1 | yes for `glm`: a list of mediator formulas fits each equation separately; `engine = "sem"` does not take formula lists |
| RC-2 | yes: formulas and `lm()`/`glm()` fits in #868, SEM text in the SEM PR |
| RC-3 to RC-9 | yes (#868) |
| RC-10 | a release rule; nothing to build |
| RC-11 | not built |
| RC-12 to RC-21 | yes, in the SEM PR: `R/residual-cov-sem.R` (pairs, record, check, warning) and `R/extract-sem.R` (parameter table, held parameters) |

After the code reviews, `fit_mediation()` also stops where a formula value outside `data` cannot follow the rows. An earlier
version selected such values with the rows; see the evidence file for why it was dropped and what the stop costs.

## Also decided on 2026-12-31

The faults of released versions got their own PR and shipped in 0.31.0. The coverage simulation runs on Hopper after the formula PR is merged and gates the release; it ran on 2027-01-01 and met every limit
([evidence](../EVIDENCE-parallel-covariance-coverage-2027-01-01.md)). Robust standard errors give one warning per call
when nothing is stated.

## Open after the last review

- An unmet constraint on a residual variance is not seen by RC-20, whose test is about the covariance. With equal bounds of 1 on the variance of `M1`, a free `M1 ~~ M2` and mediators in units of 1000, lavaan ignores the bounds and the record shows a
  correlation of 463. Not decided: withhold the correlation there too, with its own words in `reason`.
