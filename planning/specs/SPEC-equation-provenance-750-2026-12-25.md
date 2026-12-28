# SPEC: record how each regression was fitted (#750)

**Date:** 2026-12-25 | **Status:** implemented 2026-12-25 (#790), after two adversarial reviews (section 7).
**Base:** `origin/dev` at `69ac67db` (0.26.0.9000). **Issue:** [#750](https://github.com/Data-Wise/medfit/issues/750).
**Not authorized by this spec:** a release, a change in a dependent package, simulation gates.

## 1. Objective

A package that reads a medfit object can tell, for each regression equation, whether the fit had prior weights or an
offset, which rows it used, and, when `@data` holds the raw variables, how to rebuild its design. Today no public field
records this, so a downstream estimand can be computed for a different model (probmed issue 209).

Success: for an `lm()` or `glm()` extract, the answer is read from the object, without a refit and without guessing from
coefficient names. A record never states something false; what cannot be established is `NULL` or `NA`. No estimate,
standard error, `@data` or printed output changes.

## 2. Design

### D1. One new property, `equations`

`MediationData`, `InteractionMediationData`, `SerialMediationData`, `ParallelMediationData` and `JointMediationData` get
one property, last in the property list: `equations`, a named list or `NULL` (the default). It is declared
`NULL | S7::class_list`, `NULL` first: `S7::class_list | NULL`, the pattern of `family_m`, defaults to `list()`, and
`default = NULL` does not change that.

`NULL` means **not recorded**. It never means "unweighted". An object saved by an earlier version has no such property,
so reading it errors; `S7::prop_exists(x, "equations")` is the guard, and absent means the same as `NULL`.

### D2. Names are the coefficient prefixes

One element per regression, named by the prefix that `@estimates` already uses, without the underscore: `m` and `y` (one
mediator); `m1`, ..., `mk` and `y` (several). The names come from the index, never from `names(mediator_models)`. A
variable name would break when the user passes `outcome =`; the prefix ties each record to its coefficients.

### D3. Fields of one record

| Field | Type | Meaning |
|---|---|---|
| `model_class` | character | `class(model)`. An `rlm` or `gam` fit has unit weights but is not least squares |
| `family` | `family` | `stats::family(model)`; the multi-mediator classes store it nowhere else |
| `weighted` | `TRUE`, `FALSE`, `NA` | is any prior weight different from 1; `NA` if it cannot be read |
| `weights` | numeric or `NULL` | the prior weights, one per fitted row; not `NULL` exactly when `weighted` is `TRUE` |
| `has_offset` | `TRUE`, `FALSE`, `NA` | is any offset value different from 0; `NA` if it cannot be read |
| `offset` | numeric or `NULL` | the total offset (formula plus argument); not `NULL` exactly when `has_offset` is `TRUE` |
| `row_names` | character | row names of the fitted rows, after `subset` and missing-value handling |
| `data_rows` | integer or `NULL` | position of each fitted row in `@data` (D5); `NA` for a row that could not be matched |
| `terms` | `terms` or `NULL` | the model's terms, with `predvars` for `poly()` and similar (D6) |
| `xlevels`, `contrasts` | list or `NULL` | factor levels and contrasts, needed to rebuild dummies |

`terms`, `xlevels` and `contrasts` are `NULL` when the design they give does not have the fit's coefficient names (a
`gam` smooth), because the rebuilt design would silently be another model.

An equation is known to be free of weights and offsets only when `isFALSE(eq$weighted) && isFALSE(eq$has_offset)`.
`weights = NULL` alone says nothing.

### D4. Read the fit's own slots

- Weights: for a fit that inherits `glm`, `prior.weights` (`weights` there is the working weights); if that is missing
  or not one number per row, `weighted` is `NA`. For any other fit, `weights`, where `NULL` means none.
- A two-column binomial response has its trial counts as prior weights, so `weighted` is `TRUE` unless every row has one
  trial.
- Offset: the `offset` slot, which already sums `offset()` terms and the `offset =` argument.
- Row names: `rownames(model$model)`, else the names of the residuals slot. Slots are not padded under `na.exclude`.
- The recorder reads `model$model` and never calls `stats::model.frame()` on the fit: with `model = FALSE` that would
  re-run the call on data that may have changed.

Constant weights of 2 give `weighted = TRUE`: they leave the coefficients unchanged, so a refit cannot find them.

### D5. `data_rows` is checked by a rebuild

Two candidates, in order:

1. Positions. When the fitted plus the omitted rows (`model$na.action`) add up to the supplied rows, the fitted rows are
   the ones not omitted, mapped to the rows that `.used_rows()` kept in `@data`. Row names cannot do this for a tibble,
   which renumbers its rows when some are dropped.
2. Row names, matched to those of the supplied data.

A candidate is accepted only if the model frame rebuilt from `terms` and those rows of `@data` equals `model$model` in
every variable: response, predictors and `offset()` terms. Plain columns must be equal; computed ones (`log(C)`,
`poly(C, 2)`) must agree to 1e-8 of their largest value. A factor in place of a number, a logical in place of 0/1, or a
factor response with its levels in another order is a mismatch. The check leaves the caller's random numbers alone. The `(weights)` and `(offset)` columns are skipped. Every
variable in the terms must be a column of `@data`; nothing is taken from the workspace.

`data_rows` is `NULL` when no candidate passes, when `model$model` is absent, or when a variable is not in `@data`. With
`data = NULL`, `@data` is the first mediator's model frame, so the outcome equation has no `data_rows`. The joint class stores the outcome model's frame instead, so its
equations have them.

`identical(data_rows, seq_len(nrow(@data)))` therefore means that the equation was fitted to the stored rows, in order.
`NA` marks a fitted row without a match: one dropped because another equation lacked it, or a repeat made by `subset`.
Read in the order `is.null()`, `anyNA()`, index.

### D6. The formula environment is dropped only when it cannot matter

A `terms` object carries the environment of its formula, and keeping a function's environment would save everything in
it with every extract. The environment is replaced by the global one when both hold:

- every variable in the terms is a column of `@data`;
- every function they call resolves, from the formula environment, to the same object as from the attached packages and
  from the workspace, and none looks a name up from a string (`get()`, `eval()`).

Otherwise it is kept: a local `log()`, a constant `k`, or a function from the workspace could change later. `pkg::f`
calls are not looked up. With `data = NULL`, `@data` already carries the environment, as today.

### D7. Which routes record

| Route | `equations` |
|---|---|
| `lm()`, `glm()` and classes built on them; `fit_mediation(engine = "glm")` | recorded |
| `engine = "regmedint"` (its fits are `lm`/`glm`; it has its own constructor call) | recorded |
| lavaan, sem engine, FIML | `NULL`: one joint fit, no per-equation regression or terms |
| `ClusterMediationData`, two-level classes, `SEMFit` | no property |

### D8. Validation

`equations` is `NULL` or a non-empty list with unique, non-empty names. Each record has all the fields; `weights`,
`offset` and `data_rows`, when present, have the length of `row_names`; `weighted` and `has_offset` are single logicals
that agree with `weights` and `offset`.

The validator never compares a record with `@data`, `@estimates` or `@n_obs`, so setting `@data` to `NULL` stays valid.
The record describes the fit at extraction. Code that copies an object and replaces its estimates or data should set
`equations` to `NULL` (documented).

### D9. Unchanged

The internal attribute `medfit_weights` on `@data` (four-way objects, mediator weights only) stays. It serves the
covariate-mean variance and is not a public record.

## 3. Out of scope

- Recording the covariance type (model or sandwich).
- A verdict function such as `is_unweighted()`. Consumers read the fields.
- Weighted lavaan and sem engine fits (`NULL`, so not recorded).
- Changes in dependents. missingmed's pooled object copies the first imputation, so it would keep that imputation's
  record; it should set `equations` to `NULL`. That is a follow-up in its repository and needs the maintainer's word.

## 4. Tests

Written first, in `tests/testthat/test-equation-provenance.R` (outside the hosted smoke set):

1. Every class, `lm` and `glm`, and regmedint: names, fields and lengths; probit and logit outcomes differ in `family`.
2. Weights in one equation only; different weights per equation; constant weights; zero weights; binomial fits.
3. Offset in the formula, as the argument, and both, against a hand sum; a zero offset is `FALSE`.
4. Rows: `subset`, repeated `subset` rows, missing values that differ by equation, `na.exclude`, `data = NULL`,
   reordered data, a tibble with missing rows, `model = FALSE` with data changed after the fit.
5. False alignment refused: a covariate altered under `log()`, a response altered under `log()`, a workspace variable of
   the same name.
6. Rebuild from the record and `@data`: the design equals the fit's for factors, set contrasts, `poly()` and `log()`;
   for a Gaussian identity fit, least squares with the recorded weights and offset gives the `m_` and `y_` estimates.
7. The environment: dropped for a plain formula in a function (bounded object size), kept for a local `log()`, for a
   column named `log`, and for a constant with an equal global copy.
8. `NULL` for lavaan, sem engine and hand-built objects; an object without the property still works; a `gam` smooth has
   no `terms`; the validator's refusals; `@data` set to `NULL` stays valid.
9. Planted defects: working weights in place of prior weights; `data_rows` accepted without the rebuild check.

One short check of weights, offset and rows goes into `test-extract-lm.R`, which hosted runs execute. The contract test
pins `equations` for all five classes (a new `JointMediationData` entry). No existing expected number changes.

## 5. Verification

Tier 2 once, on the final revision (class definitions change). No simulation gate: no estimator, optimizer or gate file
changes. A user's bootstrap callback may extract in every replicate, so the added time is measured once, at n = 200,
1e4 and 1e5; it must not exceed the time of the two model fits. Measured 2026-12-25: 0.2, 0.4 and 3 ms against fits of
0.5, 3.4 and 61 ms. Exception: rows found by name (`subset`, reordered data) cost about 25 ms more at n = 1e5.

## 6. Documentation

`equations` in the five hand-written `@usage` blocks and `@param` lists, a "How each equation was fitted" section in
`?extract_mediation` with the safe read, NEWS under 0.26.0.9000 with the ecosystem note, and the property in the
`CLAUDE.md` class notes.

## 7. What the review changed

Four independent reviewers and Codex attacked the draft; three more agents tried to refute the findings. Changes:

| Draft | Problem shown | Now |
|---|---|---|
| D5 compared same-named columns | A covariate altered under `log()` passed as the stored rows | Rebuild check of every variable |
| D5 matched row names first | A tibble with missing rows gave `NULL` or a wrong row | Positions first, then names |
| D5 compared `(weights)` | Different weights per equation lost the rows | Skipped |
| D6 accepted an equal global copy | A later change of the global changed the design | Variables must be columns; functions must come from packages |
| D3 always gave `terms` | A `gam` smooth rebuilt as a linear term | `NULL` when the names differ |
| D1 named only the default | The repository's own pattern defaults to `list()` | Declaration fixed |
| D4 on binomial counts | Wrong when every row has one trial | Corrected |
| Test 5 refit "from the record alone" | The record has no response | From the record and `@data`, Gaussian only |

A second review, of the code, added the type and level-order rules in D5, the untouched random-number state, and the
workspace and `get()` rules in D6.

Refuted and not adopted: a separate flag for an all-zero offset, a per-class weights table, class-specific validator
names, and a stored model frame.
