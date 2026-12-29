# SPEC: right standard errors and bootstrap intervals where rounding destroyed `@vcov`

**Date:** 2026-12-29 | **Status:** draft for the maintainer's decision; nothing is implemented.
**Base:** branch `fix/bootstrap-covariance-checks` at `1538aa18` (not merged when this was written). **Release:** the one
after the next; the next release does not wait for this.
**Not authorized by this spec:** code, a release, a change in a dependent package, simulation gates.

## 1. Recommendation

Store one small matrix with each `lm()`/`glm()` extract: a **covariance factor** `F` with `F F' = @vcov`, computed from the QR
decomposition of the fit before any product is formed. Where medfit now returns `NA`, the standard error becomes the length of
`F'g` (`g` is the gradient), and the parametric bootstrap draws `estimate + F z`. In every test below that the fitters accept,
this gave the answer of the centered fit to within 0.02%, where today's matrix is wrong by a factor of up to several thousand.

It needs no data, no refit and no new method: model-based and HC3 standard errors, one or several mediators, weights, offsets
and factors all use the same matrix. `@estimates` and `@vcov` keep every bit, and a result that is not flagged today keeps its
number (standard errors) or its draws, except for the nearly singular fits of section 4.3.

The work also found a **gap in the pending fix**: a bootstrap statistic that is not one of the object's own effects can still
have a wrong interval without a warning (section 3.4). The factor closes it. Until then it should be a known issue.

## 2. Options

The effect's variance is a small difference of huge terms. With `kappa` the condition number of the design (columns scaled to
length 1), `g' V g` loses about `kappa^2` in relative accuracy and `|F'g|` only `kappa`. That is the whole idea: a wrong
answer at `kappa` = 1e8 becomes a right one up to about 1e13.

| | (a) Factor `F` on the object | (b) Recompute from `@data` and `equations` | (c) Store the reference mean's variance and covariances | (d) Fit on centered columns |
|---|---|---|---|---|
| Accuracy | right (section 3.1) | the same, 9e-7 at worst | the same for the effects | right, 8e-8 at worst |
| Any gradient, any statistic | yes | yes | no: only functions of `m_ref` and the paths | no: raw `@vcov` is still destroyed, so it needs (a) or (c) as well |
| HC3 | yes | only if the object also records that HC3 was used | yes | yes |
| Several mediators | yes | yes | one row per mediator, and the recursion | one map per equation |
| Size (one mediator, 7 coefficients) | about 3 KB | 0 | under 1 KB | 0 |
| Objects saved by older versions | no factor: `NA` as today | works from 0.27.0 on | no row: `NA` | `NA` |
| `@data` removed | works | fails | works | works |
| Pooled or edited `@vcov` | must be refused (section 4.2) | must be refused, and is harder to notice | must be refused | must be refused |
| probmed, RMediation, missingmed | see no change | see no change | a new row in `@estimates` and `@vcov`, or a hidden attribute | last digits of every fit change |

**(a) is recommended.** (b) needs the data and has to prove that the rebuilt design is the fitted one. (c) is the smallest,
and a row `m_ref` even repairs today's draws (SD ratio 0.97 to 1.04 in 60 fits), but only for a statistic written with that
row. (d) changes all results to repair a few.

The factor `R` alone, without the residual scale, is the same as (a) for model-based standard errors but cannot give HC3.

## 3. Evidence

R 4.6.2 on macOS arm64, OpenBLAS 0.3.34. The reference is the same fit with the covariate centered from its stored values, or exact
arithmetic (Rmpfr, 400 bits) where centering changes the model. Fits whose raw version drops a column are left out, because
they are another model. Scripts `proto.R`, `e1.R` to `e11.R`: notes folder of the session group, `recover-lost-variance-scripts/`;
task 1 turns them into tests.

### 3.1 Standard errors of INTref, NDE and TE (questions 1 and 2)

Offsets 0 to 3e5, spreads 4 and 30, squares and cubes, n 100 and 600, weights, model-based and HC3; 1,104 effects. Largest relative
error, by `bound / variance` (the ratio that `.lost_in_rounding()` uses):

| Ratio | Effects | `@vcov` (today) | Factor | NDE estimate, in standard errors |
|---|---|---|---|---|
| up to 1e12 | 488 | 6e-5 | 1e-9 | 7e-10 |
| 1e12 to 1e14 | 127 | 0.005 | 2e-8 | 2e-8 |
| 1e14 to 1e15 | 49 | 0.075 | 4e-8 | 9e-8 |
| above 1e15 | 440 | 3,900 | 1.7e-4 | 6e-4 |

- **Several mediators** (serial and parallel, two products, 96 fits): factor within 9e-8, `@vcov` off by up to 62 times.
- **Other designs**, 7 formulas x weights (none, continuous, with zeros) x HC3 or not x `lm()`/`glm()`: factor covariate, offset, no
  intercept with a factor: within 1e-7. No intercept without a factor, `X * C` and `X * (C + C^2)` in the mediator model, against
  exact arithmetic (model-based): within 2e-7.
- **The shortcut of question 2 is right but not needed.** `R^-T w` formed as `Q'1/n - xbar R^-T e_x` agrees with a plain
  triangular solve of the gradient to 5e-7 in every design, weights and `X:C` included (there, `e_x` becomes one term per
  treatment column). The plain solve takes any gradient: the recursion of `JointMediationData`, a `c_cond` value, the total
  effect. The identity gives an independent check for the tests: with an intercept, model-based standard errors and no
  `X:C` in the mediator model, `Var(m_ref) = sigma^2 / sum(w) + xbar^2 Var(a)`. It agreed with exact arithmetic to 1e-8 and
  reads only one, well-determined, entry of `@vcov`.

### 3.2 Which condition numbers occur, and where the coefficients fail (question 5)

189 designs, offsets 1e3 to 1e9, powers 1 to 3. **The fitters stop first.** `glm()` drops a column at its tolerance of 1e-11 and
`lm()` at 1e-7: with default settings 105 of the 189 lost a column, and no fit above `kappa` = 1e12 survived in any experiment.
With `glm.control(epsilon = 1e-14)`, which lowers the tolerance, 186 fits:

| `kappa` | Fits | Factor SE | NDE estimate (in SE) | `a` (in SE) | `theta3` (in SE) |
|---|---|---|---|---|---|
| up to 1e11 | 105 | 2e-6 | 2e-5 | 2e-6 | 1e-6 |
| 1e12 to 1e14 | 18 | 2e-4 | 0.002 | 2e-4 | 2e-4 |
| 1e14 to 1e15 | 9 | 0.006 | 0.07 | 0.02 | 0.005 |
| above 1e15 | 54 | 1.8 | 4.2 | 0.3 | 0.3 |

This confirms probmed's limit of about 1e14, for the paths and for the effects. The error follows the cancellation
`sqrt(bound / variance)` with the variance from the factor: at most 0.002 SE up to 1e13, 0.07 SE from 1e13 to 1e14, useless
beyond. (Only 18 fits lie between 1e11 and 1e13; the gate of task 1 fills that range.)

### 3.3 Draws (question 3)

120 fits, offsets 0 to 3e5, 4,000 draws each, the same `z` for the raw and the centered fit:

| Draws | SD of the NDE, relative to the centered fit |
|---|---|
| `@vcov`, today | up to 295 times too large |
| `F z`, statistic written with `mediator_reference_mean()` | equal; limits within 1e-6 of the interval's width |
| `F z`, statistic that predicts Y in every row and averages the difference | equal; limits within 1e-6 |

The statistic itself loses about `eps * max|theta| / SE`: 3e-5 in the worst fit, so it is no obstacle. Medfit can promise that
the **draws** have the fitted covariance to within the error of section 3.1. It cannot promise the user's arithmetic: a statistic that
adds terms `T` keeps about `eps * T / SE`. The help page should say so in one sentence.

### 3.4 A statistic that is not an effect of the object

`.effects_lost_in_rounding()` can only look at the object's own effects. Example: raw day and its square in the outcome model,
a centered day in the mediator model, and the statistic `E[Y | X = 1, M = 0, mean covariates]`. Today: SD 38 times too large
at offset 1e5, **no warning**. The same happens without a product, because the check then returns `FALSE`.

The smallest eigenvalue `lambda` of the correlation matrix of the source coefficients tells when, for every statistic at once. `F`
gives it accurately (smallest singular value of the scaled `F`, squared); `@vcov` cannot, below about 1e-15.

| `lambda` | Fits (with, without product) | Off by more than 5% | Worst of this statistic | Worst direction there is | Warned |
|---|---|---|---|---|---|
| above 1e-13 | 64, 64 | 0 | 9e-5 | 4e-4 | 0 |
| 1e-14 to 1e-13 | 16, 16 | 0 | 0.003 | 0.011 | 0 |
| 1e-15 to 1e-14 | 16, 16 | 0 | 0.02 | 0.11 | 0 |
| 1e-16 to 1e-15 | 32, 32 | 42 | 0.7 | 2 | 0 |
| below 1e-16 | 64, 64 | 121 | 210 | 450 | 0 |

For the object's own NDE the pending fix is sound: in 384 fits the largest error without a warning was 2.3%.

### 3.5 Other engines (question 4)

Raw day and its square, offsets 2,000, 20,000 and 1e5, against the centered fit:

| Source | Today | With this spec |
|---|---|---|
| glm engine, `lm()`/`glm()` extracts, model-based or `se_type = "sandwich"` | `NA` with a warning | right |
| Several mediators (`JointMediationData`) | `NA` with a warning | right |
| regmedint | right within 0.6% in 108 fits; it uses `lm()`, whose tolerance removes the hard cases | unchanged |
| `extract_mediation(vcov_fun = )` with a user's function | `NA` or named in the warning | the same: medfit has only the finished matrix |
| lavaan | right within 2% at 2,000, with warnings; does not converge at 20,000 | the same: no design matrix, no factor |
| sem engine | stops, with an error, in every one of these fits | the same |
| Objects from older versions, pooled or edited objects | `NA` | the same: extract again |

regmedint deserves one remark: its effects have their own rows in `@vcov`, so the rounding check never sees a cancellation there
and could not warn. No fit reached that point.

## 4. Design

### 4.1 The factor

`.vcov_factor(models, prefixes, se)` returns a matrix with one row per source coefficient (`m_...`, `y_...`), or `NULL`. For each
model, with `R`, `Q` and the pivot from the stored QR decomposition and `S` the root of a small, well-conditioned matrix,
`F = R^-1 S`, rows put back in the order of the coefficients:

- **model-based:** `S = sqrt(dispersion) * I`, the dispersion of `stats::vcov()`;
- **HC3:** `S S' = Q' D^2 Q` with `D = e / (1 - h)`, as in `.vcov_hc3()`; `S` is the triangular factor of `D Q`, so the product is never formed;
- **separate equations:** blocks on the diagonal;
- **several mediators:** `S S'` has the blocks `s_ef Q_e' Q_f`. Take a root `T` of the residual covariance matrix `(s_ef)` (it can be singular)
  and the triangular factor of the stacked `T_el Q_e`. `R_e^-1` is applied last, to each equation's rows.

It returns `NULL`, and everything stays as today, when: `vcov_fun` is neither `stats::vcov` nor `.vcov_hc3`; a model's class is not
exactly `"lm"` or `c("glm", "lm")`; the fit has no QR decomposition; a coefficient is `NA`; or a value of `F` is not finite (leverage 1,
no residual degrees of freedom).

### 4.2 Where it lives, and when it is trusted

A new property `vcov_factor`, last in the class, `NULL | S7::class_list` with `NULL` first: `list(factor = F, vcov = <copy of @vcov>)`.
Always read through `.vcov_factor_of(x)`, which returns `F` only if

1. `S7::prop_exists(x, "vcov_factor")` (objects of older versions have no such property), and
2. **`identical(x@vcov, x@vcov_factor$vcov)`**.

The copy is the point of the design. missingmed pools by changing a copy of the first imputation's object, so a stale factor
**will** travel into pooled objects. A comparison of `F F'` with `@vcov` within a tolerance is not enough: the information is no longer in
`@vcov`, so a change that doubles the variance of the NDE moved the matrix by 1e-16 of its scale. With identity the question
does not arise: the same bits are the same matrix, any other matrix is refused. A copy with renamed or reordered rows is
refused as well, which costs only today's `NA`.

Rejected places: an attribute on `@vcov` (arithmetic keeps it, subsetting drops it, and it prints); a field of `equations`
(one record per equation cannot hold the check, and other packages set `equations` to `NULL` for other reasons).

The validator checks shape only: `NULL`, or a finite numeric matrix whose row names are in `names(@estimates)`, plus a matrix. It
never compares with `@vcov`, so that pooling stays possible. `print()`, `tidy()` and `summary()` do not show the property.

### 4.3 When it is used

**Standard errors** (`.checked_variances()`). An effect that today becomes `NA` or is named as "can be wrong" gets `|F'g|^2`, without a
warning. All others keep today's number, bit for bit. The result is `NA` with today's warning when `bound > 1e26 * |F'g|^2` (section 3.2:
beyond that the estimate itself is wrong by up to 0.07 standard errors and more). Alias names in `g` are mapped to their source rows by the
extractor's own table, not by guessing.

**Draws** (`.draw_parameters()`). `estimate + F z` when `lambda < 1e-13`, or when today's code would warn or stop because of the matrix. No
warning then. Otherwise today's draws. Alias columns are copies of their source column. The same number of random numbers
is used as today (`n` times the length of `@estimates`), so the session's stream afterwards does not move. Fits between
`lambda` = 1e-13 and today's warning get other draws, within simulation error; NEWS says so.

**Without a factor**, nothing changes.

### 4.4 Scope in two steps

1. `InteractionMediationData` and `JointMediationData`: the standard errors and the draws.
2. The draws of `MediationData`, `SerialMediationData` and `ParallelMediationData`, binary models included. For a binary model the final
   weighted QR decomposition of `glm()` gives the factor (checked at three offsets: within 9e-9 where `vcov()` was off by up to 100 times). This closes the
   gap of section 3.4 for fits without a product.

### 4.5 A shared helper (question 6)

| | medfit exports the draws | Each package keeps its own |
|---|---|---|
| For | one method, one set of tests; RMediation's interaction intervals start from `@vcov` and lose the same digits; works without data | no dependency on a medfit version; probmed's code exists and is tested on 459 fits |
| Against | a public promise (names, order, seed behavior); probmed needs step 2 and a minimum medfit version | the same numerical fix three times; probmed's needs the data and a strict refit check |

**Recommendation:** build it internally, then export `parameter_draws(object, n)`, labeled experimental, once step 2 is in. RMediation
gains most and should be the first user. probmed 0.11.0 should keep its own code and not wait; it can switch later and
drop its refit check. Any change there needs its own permission.

## 5. Test plan

Written first; tolerances come from section 3 with a factor of at least 10 to spare. Tier 2, because class definitions change.

1. **Known answer.** Raw against centered: standard errors of INTref, NDE and TE within 1e-3, over the grid of 3.1 in small
   (offsets 0, 2,000, 20,000, 3e5), model-based and HC3. Each hard case is `NA` on the base commit.
2. **Independent oracle.** `Var(m_ref)` from the closed form of 3.1; the two `X:C` designs against stored exact values.
3. **Designs.** Weights, zero weights, offset, factor, no intercept, `na.exclude`, `lm()` and `glm()`, pivoted columns, `X:C`.
4. **Several mediators.** Serial and parallel, two products, mediators with differently coded covariates.
5. **Draws.** With `z` fixed: the covariance of the draws implied by `F` against the centered fit; the NDE, the row-average
   statistic and the statistic of 3.4; alias columns identical to their source; the random-number stream unchanged.
6. **Trust.** Pooled as missingmed does it, one entry changed in the last bit, a matrix whose NDE variance is doubled, HC3 swapped for
   model-based, rows reordered: all give today's result. `@data <- NULL` and `saveRDS()` keep the recovery. An object saved by 0.29.0 works.
7. **Nothing else moves.** `@estimates` and `@vcov` identical to the base commit; standard errors and draws of ordinary fits identical.
8. **Limits.** `glm.control(epsilon = 1e-14)` and a cancellation above 1e13 give `NA` and the warning; leverage 1 and no residual
   degrees of freedom give no factor.
9. A gate for `lambda` and the 1e13 limit, with 200 or more fits between `kappa` = 1e11 and 1e14. Ask before running it.

**Planted defects**, each caught by at least one test: pivot ignored; dispersion or weights left out; `1 - h` left out; `X:C` treated as an
ordinary covariate; cross blocks between mediators left out; alias columns drawn on their own; tolerance in place of `identical()`;
the 1e26 limit removed; `lambda` taken from `@vcov`.

## 6. Risks

- **A stale factor gives a wrong number where `NA` stood.** Main risk; section 4.2 and test 6. A package that writes both the
  property and `@vcov` can defeat the check; that is deliberate misuse.
- **Dependents still read a destroyed `@vcov`.** `vcov(x)` cannot carry the answer. RMediation and probmed stay exposed until they use the draws.
- **Users see `NA` become a number.** The help page and NEWS must say that centering remains the better habit.
- **Class change.** One more property on five classes; `test-dependents-contract.R` needs the row. Constructing by name keeps working.
- **Other platforms.** Only macOS arm64 was tested. The decomposition is LINPACK (part of R) and the triangular solve is standard, so the
  tolerances have room; the release checks on Linux and Windows will tell.
- **The base may move.** If the pending fix changes before it is merged, the names in section 4 have to be checked again.

## 7. Tasks

| | Task | Size |
|---|---|---|
| 1 | `.vcov_factor()` with tests 1 to 4 on the function alone, from the scripts | M (about 80 lines of code, 200 of tests) |
| 2 | Property, accessor, validator, contract test, tests 6 and 7 | S |
| 3 | Standard errors: `.checked_variances()`, tests 1, 2, 8 through `tidy()` and `confint()` | S |
| 4 | Draws: `.draw_parameters()`, test 5 | M |
| 5 | Step 2: the other three classes, binary models | S to M |
| 6 | Documentation: NEWS, `bootstrap_mediation()`, troubleshooting page, methods article | S |
| 7 | Optional: export `parameter_draws()` | S, plus work in RMediation |

1 to 4 and 6 are one pull request; 5 and 7 one each. Independent review before the full suite.

Separate from this spec, and found on the way:

- **A bad error message.** When the mediator model of a fit with a product has a dropped (`NA`) coefficient, for example an ordinary
  duplicate covariate, `extract_mediation()` stops with "missing value where TRUE/FALSE needed". `origin/dev` does the same.
  Many users with a raw date will meet this first, because `lm()` drops the square early. Small fix, own task.
- **The known issue** of section 3.4, for the documentation of the next release.

## 8. Decisions for the maintainer

| | Question | Recommended |
|---|---|---|
| D1 | Which quantity to keep? | (a), the covariance factor |
| D2 | Where? | a new property `vcov_factor` with an exact copy of `@vcov` as its check |
| D3 | Replace only what is flagged, or always use the factor? | only what is flagged (and draws below `lambda` = 1e-13); always would be simpler but moves every seeded interval |
| D4 | Above a cancellation of 1e13? | `NA` with today's warning; no new stop for the fit itself, because default settings cannot reach it |
| D5 | Include the classes without a product? | yes, as a second pull request |
| D6 | Export a helper? | later and experimental, RMediation first; probmed does not wait |
| D7 | Name the gap of section 3.4 in the next release? | yes, one known-issue line; no code |
