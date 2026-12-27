# Spec: joint effects when the mediator models code a covariate differently (#833, #834)

Status: approved 2026-12-27, corrected after two reviews. Only `JointMediationData`, extracted from `lm()` and `glm()` fits, changes.

## Objective

1. **#833, wrong numbers.** The NDE and total effect of several mediators with a treatment-by-mediator product must be
   right when the mediator models code the same covariate differently.
2. **#834, unclear stop.** Fits made with `na.action = na.exclude` and dropped rows must work.

## Cause

**#833.** The NDE needs each mediator's mean without treatment, at the covariate means. `extract_mediation()` takes the columns
and means of the *first* mediator model and looks up the same names in the other models:

- another name (`Gb` against `Ga`, `K` against `K2`): the coefficient counts as 0;
- the same name with another meaning (`G1` under `contr.sum` and `contr.helmert`): the wrong mean is used.

The guard compares the terms (`G`), not the columns. #828 records the means the same way, so its results agree with the wrong
NDE. The paths, the CDE and the NIE do not use the means and are right.

**Name collisions**, found in the review. Factor `M` with level `1` gives a column `M1`, which is read as the mediator `M1`: a
path, the NIE and the NDE are wrong. A column `K2` beside a factor `K` with level `2` gives two coefficients of one name.

**#834.** `stats::weights()` pads dropped rows with `NA` under `na.exclude`, and the check `!all(w == 1)` then stops with
`missing value where TRUE/FALSE needed`.

## Current behavior (dev `e2bb0915`)

One simulated data set, two parallel mediators, both with a product. "Right" is computed with `predict()`.

| Mediator model 1 / 2 | NDE on dev | Right |
|---|---|---|
| same coding | 1.1181 | 1.1181 |
| `contr.sum` / `contr.helmert` | 1.1289 | 1.1181 |
| `contr.treatment` / `contr.sum` | 1.1244 | 1.1181 |
| another reference level | 1.2065 | 1.1181 |
| levels in another order | 1.1536 | 1.1181 |
| factor / ordered factor | 1.1244 | 1.1181 |
| numeric / factor | 1.1215 | 1.1199 |
| 0/1 number / logical | 0.9583 | 1.1428 |

The standard errors of the NDE and the total effect are wrong too: 0.1477 instead of 0.1454 for another reference level.
A different coding in the outcome model alone does no harm.

## New behavior

1. **Each mediator model uses the means of its own covariate columns**, in the NDE, the total effect, their standard errors
   and `joint_effects()`. Nothing is refused: every model in the table is valid.
2. Each mediator's record in `@equations` holds its own `covariate_means`. On `dev` only the first record has it; no release
   has the field yet.
3. An object without the field reads the means from `@data` as today, and they must give the object's own NDE. They are needed
   only for a mediator with a product, or one that such a mediator depends on; an older object in which only another mediator
   is coded differently is right, and stays so. An affected object often fails: its NDE and total effect from
   `joint_effects()`, and their standard errors, become `NA` with the existing warning, which now adds: extract the effects
   from the models again.
4. **Name collisions stop** (since 0.29.0 in every `lm()`/`glm()` structure, `.stop_on_column_clash()`) with a message that names
   the column: a covariate column with the name of the treatment, a mediator
   or their product, or two columns of one name.
5. **#834:** the check reads the weights stored in the fit, which have no padding. Weights other than 1 are still refused.

## Evidence

A throwaway copy with the change; the branch has no code yet.

- Every row of the table, for parallel and serial mediators, gives the right NDE to six digits. Recoding a factor does not
  change the model, and the standard errors of the NDE and the total effect then equal those of the same coding.
- Numeric / factor, serial: NDE and standard error equal a hand calculation with a numerical derivative (0.14611381).
- 40 fits with the same coding, factor, numeric covariate and offset: largest relative difference from `dev` 3.4e-16. It is
  rounding, because the sums are taken in another order.
- `glm()` with `na.exclude`, and `lm()` with `na.exclude` and weights all 1, stopped before; they now give the numbers of
  `na.omit`. Weights of 2 are still refused with the clear message.
- An object saved by `dev` with another reference level (stored NDE 1.2065) gives `NA` and one warning.

## Design

- `R/extract-joint.R`: `.joint_cov_names()` returns one set of names per mediator; `c_bar` becomes a list with one vector per
  mediator. The extractor adds each model's covariate part at its own means to the intercept, so `.propagate_mediator_means()`
  no longer needs the covariate matrix `gamma`. `.check_joint_fit()` compares the column names of
  each model matrix with its term labels.
- `R/effect-se.R`: `.joint_parts()` and the NDE gradient use each mediator's own names and means.
- `@data` keeps its attribute with the means of the first model, for the fallback in 3.
- No new export, class, property or condition class.

## Tests

- New file `test-joint-covariate-coding.R`, outside the hosted subset: the table for parallel and serial mediators, against
  `predict()`; equal standard errors after recoding; a numerical derivative for numeric / factor; three mediators with three
  codings; an offset; the same numbers without `@data`; an older affected object.
- An older object with only a mediator without a product coded differently: numbers as before.
- Collisions: factor `M` with mediator `M1`, factor `G` with a mediator `Gb`, `K2` beside factor `K`; no stop for lookalike names
  (`m1_z`, `y_z`, `M10`).
- The cross-equation covariance with different codings, against a calculation by hand.
- `na.exclude` for `glm()` and `lm()`, with weights absent, 1 and 2.
- `test-extract-joint.R`: the direct test of `.propagate_mediator_means()` loses its `gamma` part. The identity it checks, the
  reduced form of serial mediators, stays tested. `test-joint-lost-data.R` and `test-equation-provenance.R` expect the field in
  every mediator record.
- Planted defects the tests must catch: the first model's means for every mediator, in the estimate and in the gradient; no
  collision check.

## Success criteria

- The examples of #833 and #834 give the right numbers. Same-coding results change by rounding only.
- NEWS tells users which results to check and to extract again. The help page, `.STATUS` and `planning/TODOS.md` are
  updated in the same PR; the troubleshooting row already says to extract again.
- One code review, then the full tier once (`check-dev.py --site` and the full suite). No simulation gates.

## Limits

- An affected object from an older version keeps its wrong stored `@nde` and `@total_effect`. With the same column names
  under another contrast (`contr.sum` and `contr.helmert`, or `contr.sum` with another level order) there is no warning either.
  Extract it again.

## Out of scope

- Models with different covariate *terms* stay refused.
- `InteractionMediationData` has one mediator model, so the coding cannot differ. It has the collision of `K2` with factor `K`
  (0.6611 instead of 0.7100 in one example): a separate issue.
