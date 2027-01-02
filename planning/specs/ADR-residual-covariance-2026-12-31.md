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
  - {id: RC-22, title: "Identification of a fitted SEM is decided by exact arithmetic modulo primes, with three answers: identified, stop, cannot tell (silent)", status: decided, date: 2027-01-01}
  - {id: RC-23, title: "Stop only for the paths that the effects read, never because of a limit or bound; the advice names parameters, not values", status: decided, date: 2027-01-01}
  - {id: RC-24, title: "The first version tests lavaan fits only: one level, and the within level of two; about 290 lines of code accepted", status: decided, date: 2027-01-01}
  - {id: RC-25, title: "The record of SEM residual variances is one property, residual_params, with one position per entry that is never found by name", status: decided, date: 2027-01-01}
  - {id: RC-26, title: "status says what the model does, value is the number of the fit in the units of the extract", status: decided, date: 2027-01-01}
  - {id: RC-27, title: "The record covers single-level lavaan and fit_sem() extracts; two-level extracts have none, FIML serial extracts no positions", status: decided, date: 2027-01-01}
  - {id: RC-28, title: "No warning when a covariate of a mediator model is missing from the outcome model; one help sentence instead", status: decided, date: 2027-01-01}
---

# ADR: residual covariance of parallel mediators

**Date:** 2026-12-31. **Status:** decided by the maintainer: RC-1 and RC-2 first, the others in the grill of 2026-12-31
([grill](GRILL-residual-cov-decisions-2026-12-31.md)). RC-12 to RC-21 (2027-01-01) were made while the lavaan and `fit_sem()`
side was planned and reviewed, RC-22 to RC-24 with the identification test and RC-25 to RC-27 with the record of RC-11, under the maintainer's standing go-ahead for this work (take the recommended option and record it
here); the maintainer has not ruled on them one by one. RC-28 is the maintainer's. What exists: "What is built". Specification:
[version 5](SPEC-parallel-residual-covariance-2026-12-30.md). Faults found on the way and in the code reviews: [evidence](../EVIDENCE-parallel-covariance-reviews-2026-12-31.md).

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
more than half of the rows. Version 4 of the specification said that rows dropped only by the outcome model never prevent the covariance; corrected in version 5. Rejected: accepting any
overlap. Cost: with half or more of the outcomes missing, separately fitted models get 0 and a warning. `fit_mediation()` fits all models to the same rows and is not affected.

**RC-5. Accuracy check.** For a user's covariance function medfit compares its matrix with medfit's own, to find digits lost in rounding. The user's matrix has 0 between the mediator models. If
medfit's own had the new covariance, the two would differ in an assumption and not in accuracy: Codex reproduced a false warning. So the comparison leaves the covariance out. This holds only
while no code writes that covariance beside a user's function.

**RC-6. Record.** `residual_cov` is `NULL` (not recorded, also for objects saved by 0.30.0, which lack the property) or a list with `pairs`: `m1`, `m2`, `stated`, `status` (`estimated`, `zero`,
`fixed`, `not_computed`), `covariance`, `correlation`, `sample_correlation`, `reason`. The correlation used and the sample correlation differ with different covariates, so both are kept.
`covariance` is the value in `@vcov`: 0 and not `NA` when not computed. Read it through a guarded accessor.

**RC-7. Signals.** The extraction can run twice in one call, so a note raised inside it would appear twice. Notes come after it. A bootstrap signals at the point estimate only; a muffled draw is not a failed draw.

**RC-8. What separate fits can state.** A fixed number needs a joint fit, and most mixtures of zeros and estimates give an impossible covariance matrix. Known gap: with one binomial mediator of
three, medfit estimates one pair and leaves two at 0, and no statement can express that; the warning says so. A statement that cannot be computed has its own error class, which version 4 of the specification did not name.

**RC-9. Product models.** They must have the same covariates, so both divisors give the same number. Exception: a mediator model without the treatment is accepted, and the covariance is then up to about 4%
too small (ratio .957 at n = 14). Left as it is; a change needs its own check against an independent calculation.

**RC-10. Release order.** The two defaults of RC-2 are explained together, so both PRs ship in one release. probmed ignored a stated zero on 2026-12-31 and would have estimated the correlation without a message; probmed 0.13.0 (2027-01-01) respects it.

**RC-11. Source of SEM variances.** The extract keeps the value of a residual variance but not whether it was free, fixed or tied. probmed asked for it. Not in `equations`, which means one record per `lm()`/`glm()` fit.
probmed's reviews ended on 2026-12-31: probmed does not need the record for 0.13.0. Position and free, fixed or tied are too little; the content it proposes, per residual variance: position in
`@estimates`; free, fixed or on a bound; shared with another equation or tied by a constraint; and per extract, whether it is standardized. Decided 2026-12-31: same release, own PR. Built as the property `residual_params`, with this content: RC-25 to RC-27.

**RC-12. One warning.** Version 4 of the specification had a second form: a message instead of the warning where neither estimates nor standard errors depend on the zero. Dropped. It holds only when many
conditions are met together: ordinary maximum likelihood, standard errors from a bootstrap or a sandwich with observed information, unstandardized estimates, observed variables, the same predictors,
complete data, no constraint or fixed path, and no third mediator with other predictors. The reviews ran models that break each one: with `estimator = "MLR"` and one label on both `a` paths, for
example, estimates and standard errors move. A wrong "nothing depends on it" is worse than a warning too many, RC-2 and RC-7 ask for one warning, and one line in the model ends it. So the text says what
*can* depend on the zero. Cost: a few fits are warned although nothing changes. Corrected in version 5.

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
number, in nonlinear constraints. Elimination replaced the pseudo-inverse of the plan: it had no error in 34,000 random systems with coefficients from 1 to 1e-5, and keeps equations apart that have nothing to do with each other. Constraints that contradict each other give no number, and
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
6. a parameter inside `abs()`, `min()` or `max()`. On a loading, `abs(b) == 0` can give a false `zero`; `r == abs(k); k == 0.3` reads `estimated`.

**RC-19. Where the signals are raised.** In the two methods, when the object is complete, so a call that fails gives no warning first. Two-level parallel fits get the warning from the place where both programs meet, with the lines under their level; a
between level that medfit calls unidentified is skipped. They get no record: the two-level classes have no such property. A `fit_sem()` FIML fit cannot leave the pair out, because the model is refused. `residual_cov` stops for one mediator, chains and
two-level fits, as before. When too few draws of a bootstrap succeed and the statistic stops with a `residual_cov` error, that error is raised and not "too many samples failed".

**RC-20. Where the fit does not meet the model.** With mediators in very large or small units, lavaan drops equal bounds, and `==` beside an inequality: the log-likelihood is then that of the model without them. `status` and `covariance` stay those of the model
as written. If the covariance of the pair at the fit's own numbers differs by more than 1e-3 residual standard deviations (of the fit), or a residual variance of the pair by more than 1e-3 of itself, `correlation` is `NA` and `reason` adds "the fit does not meet a constraint on this covariance or its variances". Reason: bounds of 0.2 gave
a recorded correlation of 1e5, the model's number over the fit's variances, and a silent difference hides that `@estimates` and `@vcov` belong to a model with a free covariance. Alternatives rejected: following the fit, because the status would depend on the
units again (RC-13); a warning of its own, because it is a rare fault of lavaan and the record is the place for it.

**RC-21. Ordered mediators.** lavaan's sample moments are those of the underlying responses, so that is what `sample_correlation` describes. With `parameterization = "theta"` the paths are in other units, and the number was wrong (.18 for .35 in one
example): it is now `NA` in every such fit, also when only the outcome is ordered, and the warning gives none. lavaan's defaults (`conditional.x = TRUE`) give `NA` already. Alternative rejected: dividing the moments by lavaan's `~*~` scales. It gave the right numbers in the models tried, but for a rare
pair of options it adds a rule on lavaan's parameter table to keep up with.

The error for a pair with a latent cause (RC-17) says that a line on the pair sets only the rest of the covariance, beside what latent variables add. Before, it said that a line does not set such a covariance, which is not so: 0.25 from a latent cause and a written
0.25 make 0.5.

**RC-22. How identification is decided.** Rule R6 of the specification: `extract_mediation()` must not return effects of a path that the model leaves open, such as `M ~~ Y` beside `Y ~ M` without an instrument. A parameter is
identified when its unit vector is in the row space of the derivatives of the implied moments and of the equality constraints, at a point where the constraints hold ([Methods](../../vignettes/articles/methods-sem.qmd)). The calculation is in whole
numbers modulo a prime near 2^20, at drawn values of the free parameters, from a fixed formula: the user's random numbers do not move, and the answer is the same at every call. There are three answers, because a wrong stop is worse than silence:
*identified* (the first prime is enough), *stop* (all three primes agree), *cannot tell* (nothing is said, and the effects are returned as before). Rejected:
- the rank in doubles: it needs a tolerance, and the right one depends on the units of the variables;
- lavaan's own derivatives at the estimates: an estimate such as a covariance near 0 is a special point, and the answer there differs from that for the model;
- the covariance matrix or lavaan's warnings: an equality constraint or bootstrap standard errors give a matrix although a path is open;
- a stop by one prime, or by the prime with the largest rank: reviewers built models with a wrong answer, from numbers made of the primes;
- "identified without the constraint, so identified with it": false, `w*w == 0` removes the only instrument;
- nonlinear constraints at points where they do not hold: `exp(b)*(b*v + r) == 0` then looks as if it identified `b`.

"Exact" is about the rank, not about reading numbers. A number in a constraint is computed as the fitter does, then read as a fraction with a small denominator if it agrees with one up to rounding, also in units of 1000 (`1/3`, `1/3000`), or else to
15 digits. Rejected: exact arithmetic for all constants. It made a wrong stop, because a number with 16 digits became 0 where the fitter has a difference.

**RC-23. What stops, and what the message offers.** The call stops when a path that the object holds is open: a, b, c', d, the skip paths, the product, and for the four-way decomposition the whole mediator equation. Only c' open stops too, because `te()` and `pm()` use
it. Another open parameter is silent when the fit has a covariance matrix; without one, the error `medfit_error_no_covariance` names it. An inequality or an unequal bound that touches an open parameter means *cannot tell*, never a stop: two lower
bounds on a latent variable without a scale left one solution in the corner, the same from four starts, and the first version stopped it. Equal bounds are an equality constraint. Also *cannot tell*: constraints that cannot be solved for single
parameters (`a*b == 0`), a function of a parameter, ordered variables, composites, `efa()` blocks, and `standardized = TRUE` with a latent treatment, mediator or outcome, where the standardized path can be identified although the raw one is not.
The advice names single covariances, arrows outside the effects, loadings and error variances of indicators that identify the paths when they are held. Each is tested, at two values; at most 12 are tried, and the text says so when the list was cut. A line that sets a path of
the effects by itself is not offered. medfit recommends no value: the line in the message (`M ~~ 0*Y`) is an example of how to write it, and the text asks for a value that the user can justify. Rejected: a number as advice (`M ~~ 0.2*Y`), which reads like a recommendation; a fixed list
of advice, which names lines that do not help; no advice, because a stop without a way out is hard to use. An instrument is only in the help page, because medfit cannot name one.

**RC-24. The first version.** lavaan fits only: the four one-level structures and the within level of two-level fits. `fit_sem()` refuses these models itself, by the count of parameters or `no start converged`. What is left, and why:
- **`fit_sem()` with an active inequality** (`w == 0; b < 0.2`): returns b at its limit with a standard error of 0. This test would answer *cannot tell* there, so it needs another check;
- **the between level of two-level fits:** it has its own rules and a within-only result. With `M ~~ Y` at level 2, no instrument and a `==` row, one starting value gave a within-only result and another a between `b` of .72 without a message;
- **repeated elimination:** constraints that can be solved one after the other (`v == 1/3; r == -b*v`) are *cannot tell*;
- **ordered variables:** a version for `parameterization = "delta"` was right on 9 models, one for `"theta"` was wrong on one.

Size: `R/identification.R` has 289 lines of code, against about 200 in the plan. Accepted: the corrections from the reviews need them (labels that are function names, fractions, slopes under `conditional.x`, the check of the advice, and leaving out the moments of exogenous
variables, without which a model with 35 covariates took 14 seconds). Rejected: leaving out the advice (RC-23).

*Limits.* The test is about the model at a typical point. It does not see a weak instrument, a path estimated near 0, a second separate solution, constants that are 0 only by rounding (`w == 0.1 + 0.2 - 0.3`), or, with missing values, variables that are never
observed together. It is silent in the cases above, and the effects are then returned although they can be arbitrary.

*Evidence,* at `3ddbb601`, the commit before three small corrections (fractions in other units, the note about a cut list of advice, internal names): 1232 random lavaan models decided, no disagreement with the numerical derivatives of lavaan's moments; for each of 289 stops, other values with equal moments
were built; 2,474 extracts of fits that do not stop are identical to those before.

**RC-25. One property, one position.** `residual_params` is the last property of `MediationData`, `InteractionMediationData`, `SerialMediationData` and `ParallelMediationData` (so `residual_cov` is no longer the last one of the parallel class; positional calls do not
change). It is `list(standardized, table)`. The table has one row for each mediator, the outcome, each pair of mediators in the order of `residual_cov$pairs`, and each mediator with the outcome, also for a pair that the model leaves out. `position` is the entry in `@estimates` and the
row in `@vcov`. It comes from the worker that wrote the estimate, never from a name, because a label can be any name: with names, 53 of 146 extracts of the prototype were wrong. Rejected:
- more columns in `residual_cov`: three of the four classes do not have it, and probmed reads its `pairs`;
- `equations`: one record per `lm()`/`glm()` fit (RC-11);
- the names `variance_source` (covariances are in it too) and `residual_var` (reads like a number);
- two positions, one per property: `@estimates` and `@vcov` had the same order in every extract;
- pairs of mediators only, as first planned: a free or fixed `M1 ~~ Y` would not appear, and a reader would not know of it;
- the flag `standardized` as a property of its own: only SEM extracts can be standardized;
- an exported function that reads the record: the rules in the help are enough for now.

The check of second names belongs to this: a label such as `m_X` on a covariate stopped raw extracts but not standardized ones, where the entry `m_X` was the covariate's coefficient. Both stop now. With a latent or ordered treatment, mediator or outcome neither
stops, as before: those extracts do not get second names, and a stop would end calls that run today.

**RC-26. `status` is about the model, `value` about the fit.** `"free"`, `"fixed"` (a written number, equal bounds, or left out), `"constrained"` (equality constraints hold it), `"bound"` (on a one-sided bound), `"derived"` (lavaan computes it). `tied` is a column of its own, because a
shared variance can also be on a bound. In a standardized extract the same words hold, and whether a number varies follows from `standardized` and `position`; the reading rules in `?extract_mediation` say how. `value` is what the fit has and not what a constraint states, unlike RC-15: it must
equal `@estimates[position]`. The value of a standardized pair is a residual correlation, as in lavaan. `latent` says that unmeasured latent causes can add to it. Rejected:
- a column `constant`: it repeats the others;
- one column with combined words, or a list of partners for `tied`: the covariance matrix already has that;
- `"bound"` read from a standard error of 0, which has other causes, and lavaan can give a positive one on a bound;
- one word for `"fixed"` and `"bound"`: a dependent can need separate intervals for them;
- `"fixed"` for a fit with `correlation = TRUE`: the variance there is 1 minus the explained part and changes with the data, also when the model writes a number (lavaan 0.7.4 ignored `M1 ~~ .7*M1`);
- a bound judged by the size of the estimate alone, or from the raw data. The spread comes from the program's covariance matrix, because a fit from `sample.cov` has no data. It is 1 with `correlation = TRUE`.

**RC-27. Which extracts.** lavaan (raw and standardized) and `fit_sem()`, one level: one mediator, four-way, serial, parallel, and FIML fits by `fit_sem()`. `NULL` for `lm()` and `glm()` fits. No property on two-level, cluster and joint objects. Rejected: positions for two-level extracts in this
version, because their `@estimates` has the paths only; variances there would change an existing object.

*Limits.* A serial FIML extract has every row but no position, because its `@estimates` takes path names only; with one or more parallel mediators, a FIML variance or covariance labeled with a name that the extract gives to a path has no position either. No record when the names given for the mediator and the outcome are not in the model (paths found by the labels `a`, `b` and `cp`). `status` is `"free"` where an active inequality that is not a bound stops a parameter (`v > 1.5*w`), for one
tied to another on a bound (`v == w; w > 3`), and where several nonlinear constraints hold it together (`v == 2; v*w == 2`); their variance in `@vcov` is the one that the program reports, which can be positive in lavaan. A `"derived"` value can be constant (an ordered variable with exogenous predictors only, under `conditional.x = TRUE`, in an extract that is not standardized). The validator checks that each position is an entry
of `@estimates`, not that `value` still agrees: code that copies an object and gives it other estimates should set `residual_params` to `NULL`.

*Evidence,* at `3e388622` and the commit before it: 63 models, 159 extracts, against hand answers, the programs' tables and matrices, refits on other data, `lm()` residuals and other units; 19 planted defects, each caught. In 2,969 calls from the existing tests, old and new code gave the same `@estimates`, `@vcov`, `sigma_*` and
`residual_cov`, except one test with a hand-built input that lacked two new fields. A bootstrap with refits takes about 1 ms more per draw (12 to 27 ms before).

**RC-28. A mediator covariate that is not in the outcome model** (maintainer, 2027-01-01). In the grill of 2026-12-29 (row 3) the answer was to warn, because the covariance between `a` and `b` need
not be 0 when the outcome model is wrong without the covariate. Now: no warning, and a sentence in `?extract_mediation` that a covariate that also affects the outcome belongs in the outcome model. Evidence
(`missing-covariate.R` in `planning/evidence-parallel-covariance/`; 3,000 data sets of n = 200 per row; C is in the model of M1 only; true indirect effect .4, true total effect .6):

| Correlation of X and C | C on M1 | C on Y | Mean indirect effect | SE ratio | Mean total effect | SE ratio |
|---|---|---|---|---|---|---|
| 0 | .7 | 0 | .401 | .995 | .602 | .987 |
| .5 | .7 | 0 | .400 | 1.018 | .600 | 1.007 |
| 0 | .7 | .7 | .517 | .989 | .600 | 1.122 |
| .5 | 0 | .7 | .398 | 1.092 | .948 | 1.001 |
| .5 | .7 | .7 | .495 | 1.034 | .869 | 1.076 |
| -.5 | .3 | .7 | .454 | .929 | .272 | 1.003 |
| .5 | .7 | .7, C in the Y model | .399 | .993 | .603 | 1.000 |

SE ratio: mean standard error over the standard deviation of the estimates. When C does not affect Y everything is right. When it does, the indirect effect is off when C acts on M1 and the total effect when C is related to X, and standard errors are off too, here from 7% too small
to 12% too large. With C in the outcome model both are right. So the remedy is the covariate, not a covariance. Rejected: the warning. medfit cannot tell the first two rows from the others, so it would also fire for correct
models. An earlier simulation, on which the decision was first taken, had C unrelated to X and looked at the indirect effect only; a reviewer pointed that out. The maintainer kept the decision with the numbers above.

## What is built

| Decision | State |
|---|---|
| RC-1 | yes for `glm` (#868): a list of mediator formulas fits each equation separately; `engine = "sem"` does not take formula lists |
| RC-2 | yes: formulas and `lm()`/`glm()` fits in #868, SEM text in #869 |
| RC-3 to RC-9 | yes (#868) |
| RC-10 | a release rule; nothing to build |
| RC-11, RC-25 to RC-27 | yes (#872): `R/residual-params.R`, called from `R/extract-lavaan.R` and `R/sem-fiml-interface.R` |
| RC-12 to RC-21 | yes (#869): `R/residual-cov-sem.R` (pairs, record, check, warning) and `R/extract-sem.R` (parameter table, held parameters) |
| RC-28 | yes: help of `extract_mediation()`, `R/aab-generics.R` |
| RC-22 to RC-24 | yes (#871): `R/identification.R`, called from `R/extract-lavaan.R` and `R/extract-lavaan-twolevel.R` |

After the code reviews, `fit_mediation()` also stops where a formula value outside `data` cannot follow the rows. An earlier
version selected such values with the rows; see the evidence file for why it was dropped and what the stop costs.

## Also decided on 2026-12-31

The faults of released versions got their own PR and shipped in 0.31.0. The coverage simulation runs on Hopper after the formula PR is merged and gates the release; it ran on 2027-01-01 and met every limit
([evidence](../EVIDENCE-parallel-covariance-coverage-2027-01-01.md)). Robust standard errors give one warning per call
when nothing is stated.
