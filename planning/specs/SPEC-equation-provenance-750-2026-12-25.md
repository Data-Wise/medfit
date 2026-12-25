# SPEC: record how each regression was fitted (#750)

**Date:** 2026-12-25 | **Status:** draft, under adversarial review.
**Base:** `origin/dev` at `69ac67db` (0.26.0.9000). **Issue:** [#750](https://github.com/Data-Wise/medfit/issues/750).
**Not authorized by this spec:** a release, a change in a dependent package, simulation gates.

## 1. Objective

A package that reads a medfit object can tell, for each regression equation, whether the fit had prior weights or an
offset, which rows it used, and how to rebuild its design. Today none of this is recorded, so a downstream estimand can
be computed for a different model (probmed issue 209).

Success: for an `lm()` or `glm()` extract, the answer is read from the object, without a refit and without guessing from
coefficient names. No estimate, standard error, `@data` or printed output changes.

## 2. Design

### D1. One new property, `equations`

`MediationData`, `InteractionMediationData`, `SerialMediationData`, `ParallelMediationData` and `JointMediationData` get
one property, last in the property list: `equations`, a named list or `NULL` (the default).

`NULL` means **not recorded**. It never means "unweighted".

### D2. Names are the coefficient prefixes

One element per fitted regression, in the order fitted, named by the prefix that `@estimates` already uses, without the
underscore: `m` and `y` (one mediator); `m1`, ..., `mk` and `y` (several). A variable name would break when the user
passes `outcome =` or renames a variable; the prefix ties each record to its coefficients.

### D3. Fields of one record

| Field | Type | Meaning |
|---|---|---|
| `model_class` | character | `class(model)`. An `rlm` or `gam` fit has unit weights but is not least squares |
| `weighted` | `TRUE`, `FALSE`, `NA` | is any prior weight different from 1; `NA` if it cannot be read |
| `weights` | numeric or `NULL` | the prior weights, one per fitted row, when `weighted` is `TRUE` |
| `has_offset` | `TRUE`, `FALSE`, `NA` | is any offset value different from 0; `NA` if it cannot be read |
| `offset` | numeric or `NULL` | the total offset (formula plus argument), when `has_offset` is `TRUE` |
| `row_names` | character | row names of the fitted rows, after `subset` and missing-value handling |
| `data_rows` | integer or `NULL` | position of each fitted row in `@data` (D5); `NA` for a fitted row that is not in `@data` |
| `terms` | `terms` | the model's terms, with `predvars` for `poly()` and similar (D6) |
| `xlevels`, `contrasts` | list or `NULL` | factor levels and contrasts, needed to rebuild dummies |

### D4. Read the fit's own slots

- Weights: `prior.weights` for a glm (`weights` there is the working weights), `weights` for an lm, where `NULL` means
  none. A binomial fit with a two-column response has its trial counts as prior weights, so `weighted` is `TRUE`.
- Offset: the `offset` slot, which already sums `offset()` terms and the `offset =` argument.
- Row names: `rownames(model$model)`, else the names of the residuals slot. Slots are not padded under `na.exclude`.
- Nothing is re-evaluated, so a changed or deleted data set cannot alter the record.

Constant weights of 2 give `weighted = TRUE`: they leave the coefficients unchanged, so a refit cannot find them.

### D5. `data_rows` is checked, not assumed

Match `row_names` to `rownames(@data)`; if no name matches and the row counts are equal, use the position. Then compare
every column that the model frame and `@data` share by name. Any difference, or no shared column, gives `NULL`.

`identical(data_rows, seq_len(nrow(@data)))` therefore means that the equation was fitted to the stored rows, in order,
as far as the shared columns show.

### D6. The formula environment is kept only when needed

A `terms` object carries the environment of its formula. Keeping a function's environment would save everything in it with
every extract. The environment is replaced by the global one when every function and variable that the terms use, other
than columns of `@data`, resolves to the same object from there. Otherwise it is kept, so a locally redefined `log()`
still means what it meant in the fit.

### D7. Which routes record

| Route | `equations` |
|---|---|
| `lm()`, `glm()` and classes built on them; `fit_mediation(engine = "glm")` | recorded |
| `engine = "regmedint"` (its fits are `lm`/`glm`) | recorded |
| lavaan, sem engine, FIML | `NULL`: one joint fit, no per-equation regression or terms |
| `ClusterMediationData`, two-level classes, `SEMFit` | no property |

### D8. Validation

`equations` is `NULL` or a list with unique, non-empty names; each record has all the fields, and `weights`, `offset`
and `data_rows`, when present, have the length of `row_names`. The record describes the fit at extraction time; editing
`@data` or a path afterward does not update it (documented).

### D9. Unchanged

The internal attribute `medfit_weights` on `@data` (four-way objects, mediator weights only) stays. It serves the
covariate-mean variance and is not a public record.

## 3. Out of scope

- Recording the covariance type (model or sandwich).
- A verdict function such as `is_unweighted()`. Consumers read the fields.
- Weighted lavaan and sem engine fits.
- Changes in probmed.

## 4. Tests

Written first, in `tests/testthat/test-equation-provenance.R`:

1. Every class and both `lm` and `glm`: names, fields and lengths.
2. Weights in one equation only; constant weights; zero weights; binomial fit with constant weights.
3. Offset in the formula, as the argument, and both; compared with a hand sum.
4. Rows: `subset`, missing values that differ by equation, `na.exclude`, `data = NULL`, unrelated `data`, reordered data.
5. Rebuild: `model.matrix()` from the record and `@data` equals the fit's design with factors, set contrasts, `poly()`
   and `log()`; a weighted least-squares refit from the record alone reproduces `@estimates`.
6. The environment: dropped for a plain formula in a function, kept for a local `log()`.
7. Lavaan and sem engine objects have `NULL`.
8. Planted defects: working weights read in place of prior weights; `data_rows` taken by position without the check.
9. All existing tests pass without edits to expected numbers.

Dependents: the property pins in `test-dependents-contract.R` gain `equations`.

## 5. Verification

Tier 2 once, on the final revision (class definitions change). No simulation gate: no estimator, optimizer or gate file
changes. Extraction time is compared before and after, because the bootstrap extracts in every replicate.

## 6. Documentation

`@param equations` on five classes, a "How each equation was fitted" section in `?extract_mediation`, NEWS under
0.26.0.9000, and the property in the `CLAUDE.md` class notes.
