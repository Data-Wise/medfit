# SPEC: right standard errors and bootstrap intervals where rounding destroyed `@vcov`

**Date:** 2026-12-29 | **Status:** on hold until decision 2 (section 7). Release A, the `poly()` advice, is done (#856). The design choices are
settled (section 8, [GRILL record](GRILL-recover-lost-effect-variance-2026-12-29.md)) after five adversarial reviews and an audit of them (section 9).
**Code:** nothing of releases B and C is on `dev`. The acceptance check of task 0a (`R/fit-accuracy.R`, its two test files) is on the branch
`claude/spec-recover-nde-b40933`; keep that branch. Wherever this document names these files, it means that branch.
**Base:** `dev` at `35560a77`, which has the rounding fix (#848). The measurements used an earlier commit of that fix, `1538aa18`; the later ones do not change how
`@vcov` is computed. **Release:** two
releases after the next one (section 7); the next release does not wait for this.
**Not authorized by this spec:** code, a release, a change in a dependent package, simulation gates. The study of the cutoffs (section 5, item 9) needs its own yes.

## 1. Recommendation

Store one small matrix with each `lm()`/`glm()` extract: a **covariance factor** `F` with `F F' = @vcov`, computed from the QR
decomposition of the fit before any product is formed. Where medfit now returns `NA`, the standard error becomes the length of
`F'g` (`g` is the gradient), and the parametric bootstrap draws `estimate + F z`. The factor is stored only when the estimated
error of the fit itself is small (section 4.1). In the 1,104 effects of the main grid this gave the answer of the centered fit to within
0.02%, where today's matrix is wrong by a factor of up to several thousand.

It needs no refit and no new method: model-based and HC3 standard errors, one or several mediators, weights, offsets
and factors all use the same matrix. `@estimates` and `@vcov` keep every bit, and a result that is not flagged today keeps its
number (standard errors) or its draws, except for the nearly singular fits and the nonzero
`m_star` of section 4.3.

The work also found a gap at `1538aa18`: a bootstrap statistic that is not one of the object's own effects could have a wrong
interval without a warning (section 3.4). The merged fix (#848) warns there. The factor gives the right interval instead.

## 2. Options

The effect's variance is a small difference of huge terms. With `kappa` the condition number of the design (columns scaled to
length 1), `g' V g` loses about `kappa^2` in relative accuracy and `|F'g|` only `kappa`. That is the whole idea: a wrong
answer at `kappa` = 1e8 becomes a right one up to about 1e12. (Both rates are worst cases; the loss depends on `g`.)

| | (a) Factor `F` on the object | (b) Recompute from `@data` and `equations` | (c) Store the reference mean's variance and covariances | (d) Fit on centered columns |
|---|---|---|---|---|
| Accuracy | right (section 3.1) | the same, 9e-7 at worst | the same for the effects | right, 8e-8 at worst |
| Any gradient, any statistic | yes | yes | no: only functions of `m_ref` and the paths | no: raw `@vcov` is still destroyed, so it needs (a) or (c) as well |
| HC3 | yes | only if the object also records that HC3 was used | yes | yes |
| Several mediators | yes | yes | one row per mediator, and the recursion | one map per equation |
| Size (one mediator, 7 coefficients) | about 3 KB | 0 | under 1 KB | 0 |
| Objects saved by older versions | no factor: `NA` as today | works from 0.27.0 on | no row: `NA` | `NA` |
| `@data` removed | works, because the reference mean is stored with the factor | fails | works | works |
| Pooled or edited `@vcov` | must be refused (section 4.2) | must be refused, and is harder to notice | must be refused | must be refused |
| probmed, RMediation, missingmed | see no change (probmed confirmed it from its code) | see no change | a new row in `@estimates` and `@vcov`, or a hidden attribute | last digits of every fit change |

**(a) is recommended.** (b) needs the data and has to prove that the rebuilt design is the fitted one. The probmed session prefers
(b), because nothing stored can go out of date; its own gate therefore refuses extracts without data, with `poly()`, with
other contrasts or without an intercept. (a) does not depend on any of these (section 3.1). Section 4.2 answers the concern about age. (c) is the smallest,
and a row `m_ref` even repairs today's draws (SD ratio 0.97 to 1.04 in 60 fits), but only for a statistic written with that
row. (d) changes all results to repair a few.

The factor `R` alone, without the residual scale, is the same as (a) for model-based standard errors but cannot give HC3.

## 3. Evidence

R 4.6.2 on macOS arm64, OpenBLAS 0.3.34. The reference is the same fit with the covariate centered from its stored values, or exact
arithmetic (Rmpfr, 400 bits) where centering changes the model. Fits whose raw version drops a column are left out, because
they are another model. Scripts `proto.R`, `bound.R`, `gate.R`, `e1.R` to `e35.R`: [planning/evidence-recover-lost-effect-variance/](../evidence-recover-lost-effect-variance/README.md);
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
- **Other designs**, 7 formulas x weights (none, continuous, with zeros) x HC3 or not x `lm()`/`glm()` (medfit itself uses `.vcov_hc3()` on `glm()` fits only): factor covariate, offset, no
  intercept with a factor: within 1e-7. No intercept without a factor, `X * C` and `X * (C + C^2)` in the mediator model, against
  exact arithmetic (model-based): within 2e-7.
- **`poly()` and splines** of a raw day (`ns()`, `bs()`): today's standard errors are already right, because these bases center themselves; the factor agrees to 1e-15. Only
  `poly(raw = TRUE)` behaves like the plain square, and is repaired. `poly(day, 2)` is an easy way out only for a covariate
  used as `day + I(day^2)` and nothing else, in a model with an intercept; with a product, or without an intercept, it changes the effects (#856).
- **Nearly identical mediators**, `M2 = M1 + d Z`, full extract against the same model in `M1` and `Z`: the factor is right within 4e-8 down to `d` = 1e-9, where today is off by up to
  10 times. `delta` accepts them to about `d` = 1e-6 and refuses them beyond, although these effects are right: it protects every contrast, also those that are not.
- **The shortcut of question 2 is right but not needed.** `R^-T w` formed as `Q'1/n - xbar R^-T e_x` agrees with a plain
  triangular solve of the gradient to 5e-7 in every design. With case weights `Q'1/n` becomes `Q' sqrt(w) / sum(w)`; with `X:C` (there, `e_x` becomes one term per
  treatment column) it holds as well. The plain solve takes any gradient: the recursion of `JointMediationData`, a `c_cond` value, the total
  effect. The identity gives an independent check for the tests: with an intercept, model-based standard errors and no
  `X:C` in the mediator model, `Var(m_ref) = sigma^2 / sum(w) + xbar^2 Var(a)`, `xbar` the weighted mean. It agreed with exact arithmetic to 1e-8 and
  reads only one, well-determined, entry of `@vcov`.

### 3.2 When the fit itself is wrong (question 5)

The condition number does not settle it. Two counterexamples from the review, both with default `glm()` settings, both converged:
a quadratic coefficient of 1e5 at offset 1e5 gives an NDE that is off by 1.2 standard errors at an unremarkable cancellation;
and three chained predictors keep all columns at `kappa` = 8e15. In ordinary designs the fitters do stop first: `glm()` drops a
column at its tolerance of 1e-11 and `lm()` at 1e-7, and 84 of 189 designs with offsets 1e3 to 1e9 lost one.

What works is to **measure** the error of the stored fit, in units of the standard error of the worst linear contrast. With `Q1 = sqrt(w) X R^-1`, everything weighted,
`eps` the machine precision and `o` the offset, `delta` is the sum of these terms:

| Term | Formula | Says |
|---|---|---|
| design | `‖Q1'Q1 - I‖` | `R` is the root of the stored design: the standard errors are right |
| score | `‖Q1' (y - o - X b)‖ / sigma`, the residual computed again | `b` solves the least-squares problem: the estimates are right |
| signal | `eps (‖y‖ + ‖o‖ + sum_j abs(b_j) ‖x_j‖) / sigma` | strong effects and large offsets do not swamp the residuals and the sums of a contrast |
| weights | `‖Q1' diag(w_final / w - 1) Q1‖` for `glm()` | the covariance belongs to the final coefficients and not to an earlier step |
| HC3 only | `‖dD * sqrt(h)‖ / smin(S)`, `dD_i = [eps size_i + sqrt(h_i) sigma (signal + score)] / (1 - h_i) + eps abs(e_i) / (1 - h_i)^2`, `size_i` as in "signal", per row | the root `S` is right: a residual is off by its own rounding and by the error of the fitted value |

**Under HC3 the unit is the HC3 standard error**, which can be far below the model-based one, down to `smin(S)` against `sigma`: signal and score are multiplied by `sigma / smin(S)`, design and
weights by `smax(S) / smin(S)`. The first version of task 0a measured them against `sigma` and bounded each residual by its own row only; the independent check broke it (85 of 6,888 kept fits
with unequal spread, one with a standard error 175% off). With this rule 906 such fits against 200-bit arithmetic gave 844 kept, none wrong, and 20 refused without need (`e31.R`).

For several mediators the largest `delta` is divided by the smallest singular value of the scaled residual columns, because a contrast
between two nearly identical mediator regressions can be far better determined than either one. All equations enter, the outcome model included.

776 fits, n 80 to 300 (default and tightened tolerance, coefficients up to 1e7, chained predictors, model-based and HC3):

| `delta` | Fits | Largest SE error, factor | Largest estimate error, in SE |
|---|---|---|---|
| up to 1e-4 | 540 | 2e-6 | 2e-5 |
| 1e-4 to 0.001 | 51 | 1e-5 | 3e-4 |
| 0.001 to 0.01 | 39 | 1e-4 | 0.004 |
| 0.01 to 0.1 | 30 | 0.001 | 0.03 |
| 0.1 to 1 | 28 | 0.02 | 0.3 |
| above 1 | 88 | 1,900 | 29 |

The limit is **0.01**. In these fits the estimate error was at most 0.8 times `delta`. In 45 fits of chained predictors with `lm()` and `glm()` and n up to 1e6 it was at most
about as large as `delta` (`e25.R`). An earlier rule with `eps * kappa` in place of the design term kept `lm()` fits at n = 1e6 whose standard error was 16% off; with a factor
`sqrt(n)` it refused sound ones.

An independent attack on this rule (18,981 fits, 3 to 50 columns, chains, near copies, extreme scales, weights, HC3, n up to 1e6) found no failure: the worst standard error among
the 17,908 kept was 0.2% off and the worst estimate 0.01 standard errors. The design term cannot be small when `R` is wrong, because `X` is read independently: an error of 1% in a standard
error gives about 0.02, so the limit has a factor of 2 to spare, not more. Not attacked: several mediators, weights spread over more than 10^6, other families.

It costs nothing where recovery is wanted: in 600 ordinary raw-date fits the largest `delta` was 0.0005, also among the 168 that medfit flags today; in 160 fits with two
mediators it was 0.0001, 63 of them flagged; a raw day with its square at offset 3e5 and n = 1e6 has 0.0011. The counterexamples with a bad fit or bad residuals are above the
limit (0.04 to 40,000). One kind is not visible to `delta` and has its own check: `m_star` (section 4.3).

**Working weights.** The covariance of a binary fit can belong to an earlier step. With prior weights of 1e-12 `glm()` reports convergence after one step and the standard error is wrong by a
factor of 2. The first rule, the largest relative change of any row, refused an accurate fit because of one row with a leverage of 5e-11; the weights term counts a row by its leverage. In 4,604
converged fits with four links it refused 34: 30 with a useless standard error, 4 with none off by more than about 1e-4 but a score of 0.015 to 0.02. The worst kept one was off by 0.08%. Poisson and Gamma
with a log link: 600 fits, all kept, right within 2e-5 (`e32.R`).

The condition number up to which coefficients are right is thus about 1e12 to 1e13 for effects, and about 1e14 for a path in a model
with modest signal, which agrees with probmed. The rule uses `delta`, not `kappa`.

### 3.3 Draws (question 3)

60 fits, offsets 0 to 3e5, 4,000 draws each, the same `z` for the raw and the centered fit:

| Draws | SD of the NDE, relative to the centered fit |
|---|---|
| `@vcov`, today | up to 295 times too large |
| `F z`, statistic written with `mediator_reference_mean()` | equal; limits within 6e-6 of the interval's width |
| `F z`, statistic that predicts Y in every row and averages the difference | equal; limits within 8e-6 |

The statistic itself loses about `eps * max|theta| / SE`: 3e-5 in the worst fit, so it is no obstacle. With a coefficient of 1e5 on a squared day it is one, and
`delta` refuses that fit. Medfit can promise that
the **draws** have the fitted covariance to within the error of section 3.1. It cannot promise the user's arithmetic: a statistic that
adds terms `T` keeps about `eps * T / SE`. The help page should say so in one sentence.

### 3.4 A statistic that is not an effect of the object

At `1538aa18` the check looked at the object's own effects only. Example: raw day and its square in the outcome model,
a centered day in the mediator model, and the statistic `E[Y | X = 1, M = 0, mean covariates]`: SD 38 times too large
at offset 1e5, no warning, with or without a product. `.coefficients_nearly_dependent()` of the merged fix warns for it, when the smallest
eigenvalue below is under 5.6e-15 (`25 * .Machine$double.eps`). That limit agrees with this table, measured before it (column "Warned": `1538aa18`).

The smallest eigenvalue `lambda` of the correlation matrix of the source coefficients tells when the matrix has lost
the digits of some linear combination of them. (It says nothing about rounding in the estimates; `delta` does.) It is the squared
smallest singular value of the scaled `F`, without the rows of parameters whose variance is 0. The limit does not depend on the size of the model: with 42
coefficients the worst direction above 1e-13 was off by 0.2%.

| `lambda` | Fits (with, without product) | Off by more than 5% | Worst of this statistic | Worst direction there is | Warned |
|---|---|---|---|---|---|
| above 1e-13 | 64, 64 | 0 | 9e-5 | 4e-4 | 0 |
| 1e-14 to 1e-13 | 16, 16 | 0 | 0.003 | 0.011 | 0 |
| 1e-15 to 1e-14 | 16, 16 | 0 | 0.02 | 0.11 | 0 |
| 1e-16 to 1e-15 | 32, 32 | 42 | 0.7 | 2 | 0 |
| below 1e-16 | 64, 64 | 121 | 210 | 450 | 0 |

For the object's own NDE the merged fix is sound: in 384 fits the largest error without a warning was 2.3%.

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

`.vcov_factor(models, prefixes, se)` returns a matrix with one row per source coefficient (`m_...`, `y_...`; no
alias rows), with `F F'` equal to that block of `@vcov`, or `NULL`. For each
model, with `R`, `Q` and the pivot from the stored QR decomposition, `F = R^-1 S`, rows put back in the order of the coefficients:

- **model-based:** `S = sqrt(dispersion) * I`, the dispersion of `stats::vcov()`;
- **HC3:** with `D = e / (1 - h)`, matched by row as in `.vcov_hc3()`, `S = t(qr.R(qr(D Q)))`;
- **separate equations:** blocks on the diagonal;
- **several mediators:** take the QR decomposition of the matrix of residual columns `r_e / sqrt(df_e)`, never of its
  cross product: two mediators whose residuals nearly agree lose the digits of their contrast there (1.0e-7 instead of 9.9e-10).
  Its triangular factor `T` (`T T'` is the residual covariance matrix) gives the stacked blocks `T_el Q_e`, a second QR gives `S`,
  and `R_e^-1` is applied last. Checked on 48 fits, within 2e-7 (with pivoting, undone; the unpivoted form
  is the first check of task 1).

**One fixed form.** A factor can be multiplied by any rotation, so seeded draws would depend on the platform. `R` and `S` therefore get positive diagonals, and the
extra decompositions run without pivoting (`qr(tol = 0)`). In 260 fits this gave the same `F F'` to 4e-11, and linear predictors of the draws were within 0.02
standard errors at the limit of `delta`; multiplying by the stored `R^-1` was exactly as accurate as solving with `R` (`e22.R`). Two mediators whose residuals agree
exactly are refused by `delta`, so nothing needs a pivot there either.

It returns `NULL`, and everything stays as today, when:

- **`delta` is not at most 0.01** (section 3.2; a missing or `NaN` value refuses as well: a residual standard deviation of 0 gives `Inf + NaN`). One gate at extraction thus protects the standard errors and the draws alike;
- `@vcov` has a missing or infinite entry. This covers leverage 1 under HC3, where `1 - h` rounds to 1e-16 and `F` alone would look
  finite and wrong, and no residual degrees of freedom. It also covers a dropped (`NA`) term in the outcome model: such a fit is
  refused and keeps today's `NA`, although a factor over the estimated terms would be possible;
- a model that is not Gaussian with the identity link did not converge. (For that one the flag is ignored: it is one linear solve, and
  `glm()` reports false alarms for it with raw dates.)
- `vcov_fun` is neither `stats::vcov` nor `.vcov_hc3`; a model's class is not exactly `"lm"` or `c("glm", "lm")`; or the fit has no
  QR decomposition.

**Cost, and what must not be saved.** Now, at n = 2,000 with 10 covariates: 18% of fitting and extracting with `lm()`, 15% with `glm()` (`e33.R`). A model with a contrast
function written by the user is not checked, because the check would run it again. The first prototype alone took 0.1 ms at n = 100, 0.2 to 4 ms at n = 2,000 and 5 to 34 ms at n = 100,000 (3 and 30 columns), next to 0.4, 0.8 to 3 and 39 to
181 ms for the `glm()` fit itself (`e28.R`). The design has to come from the model frame (`model.matrix()`), never from `qr.X()`: that rebuilds it from the decomposition under test, and a
wrong `R` then goes unnoticed (design term 0.38 with and without a planted error of 5%, against 3e10 from the model frame). No shortcut by condition number either: it cannot see a strong signal or old
working weights. For several mediators, a QR of the bound `Q_e` first keeps the stacked matrix at `K p` rows instead of `K n`. The result of the check is computed once per
extraction and used by the warning and by the factor.

### 4.2 Where it lives, and when it is trusted

A new property `vcov_factor`, last in the class, `NULL | S7::class_list` with `NULL` first:
`list(factor = F, alias = <alias name to source name>, estimates = <copy>, vcov = <copy>,
reference = <weights and constant of the reference mean>)`. Always read through
`.vcov_factor_of(x)`, which returns the factor only if

1. `S7::prop_exists(x, "vcov_factor")` (objects of older versions have no such property), and
2. **`identical()` holds for `@vcov` and for `@estimates`** against the stored copies, names included.

The copies are the point of the design. missingmed pools by changing a copy of the first imputation's object, and users and
probmed's tests assign to `@vcov`, so a stale factor **will** travel. A comparison of `F F'` with `@vcov` within a tolerance is not
enough: the information is no longer in `@vcov`, so a change that doubles the variance of the NDE moved the matrix by 1e-16 of
its scale. With identity any edit is refused, and so are renamed or reordered rows; that costs only today's `NA`.

What identity cannot see: different fits can round to the same `@vcov`, so a pooling step could in principle write back the same
numbers. It would need the same estimates to the last bit as well. missingmed should still set the property to `NULL`, as it does for
`equations`; one line there, with its own permission. `@data` needs no check, because the covariance does not depend on it, and the
gradient of a recovered effect takes the reference mean from the property, not from `@data`: the tolerance of `.reference_mean_fits()` is relative to the terms, which are
huge in these fits. So the recovery also works after `@data` was removed.

Rejected places: an attribute on `@vcov` (arithmetic keeps it, subsetting drops it, and it prints); a field of `equations`
(one record per equation cannot hold the check, and other packages set `equations` to `NULL` for other reasons).

**The property is public and experimental** (decided by the maintainer). Its help page lists the fields, says that the layout may still change, and gives the check that
a direct reader must make, because reading the property skips it:

```r
S7::prop_exists(x, "vcov_factor") && !is.null(x@vcov_factor) &&
  identical(x@vcov, x@vcov_factor$vcov) && identical(x@estimates, x@vcov_factor$estimates)
```

It cannot see a change of the factor itself, so the page says that the property is written by medfit only, and that alias names need the `alias` table. missingmed copies the
property into pooled objects; the check refuses it there, but a direct reader who skips the check does not, so its one-line change (setting the property to `NULL`) is asked for
before release B. Until `covariance_factor()` is exported (task 7), this text is the only
protection for a direct reader; a test runs it as printed.

The validator checks the shape of the property only: `NULL`, or a list with these fields and a finite matrix. It must not compare
names or values with `@estimates` or `@vcov`: `unname(x@estimates)`, renaming and dropping rows work today and must go on working.
`print()`, `tidy()` and `summary()` do not show the property. The internal FIML subclasses inherit it as `NULL`.

### 4.3 When it is used

**Standard errors** (`.checked_variances()`). An effect that today becomes `NA` or is named as "can be wrong" gets `|F'g|^2`, without a
warning. With a valid factor the comparison with `bound` uses `|F'g|^2` in place of `g' V g`: rounding can also inflate the damaged value and hide
the loss. (In 615 unflagged effects this never happened; the check is free. Where it does happen, an unflagged number changes, because it was wrong.) An effect whose HC3 variance is
truly 0 has no factor (`smin(S)` is 0) and stays `NA`, as in #848. A rule that lets such zeros through was tried there and withdrawn: it also let INTref pass with
a standard error of 0 when `m_star` is the reference mean. The factor is right in that case (6 fits, model-based and HC3, `e24.R`), where today's value is up to 172 times
too large. All others keep today's number, bit for bit, apart from the two cases named here. Alias names in `g` are mapped with the stored
table. The gradients of the NDE and the total effect are built directly from the reference mean, for all fits. Today they are the sum of the CDE and INTref
parts, in which an extreme `m_star` destroys the reference mean: at `m_star = 1e18` the NDE's standard error is 0.49 instead of 0.16,
although `m_star` has no part in the NDE. With the default `m_star = 0` no number changes; otherwise the last digits can.

The direct gradient repairs the standard error only. The **estimate** is still computed as CDE + INTref, and `m_star = 1e18` turned an NDE of 3.18 into 0. So their
standard errors become `NA`, with the warning, when `eps * |theta3 * m_star|` is above 0.01 standard errors, and the warning of task 0b says that the estimate itself is unreliable. The estimates stay as
they are: the validator compares `nde` with `cde + int_ref`, and `NA` there would be an error; `nde()`, `te()`, `pm()` and `decompose()` compute them again from the parts.
`JointMediationData` computes its NDE without `m_star` and needs none of this.

**The record.** No message. `.checked_variances()` returns the names of the recovered effects in an attribute `recovered`; `.effect_se()` and
`.effect_se_or_na()` have to pass it on (the second assigns into a vector, which drops attributes). `tidy()` and `confint()` put it on their result as
the attribute `medfit_recovered`, and `summary()` of a `JointMediationData` stores it as an element (`InteractionMediationData` has no summary method). A bootstrap whose draws came from the factor says so in the existing
`inference` list of `BootstrapResult`, so that class does not change. `print()` and `summary()` now read any nonempty `inference` as a FIML result
(`method_label`, `status`), so they must first check its `schema`.

**Draws** (`.draw_parameters()`). `estimate + F z` when `lambda < 1e-13`, or when today's code would warn or stop because of the matrix. No
warning then. Otherwise today's draws. In the new draws an alias column is a copy of its source column
(today the two differ in the last digits). The same number of random numbers
is used as today: `n` times the length of `@estimates` are drawn and the first `ncol(F)` columns used, so the session's stream afterwards does not move. Fits between
`lambda` = 1e-13 and today's warning get other draws for the same seed, within
simulation error; NEWS says so.

**Without a factor**, nothing changes.

### 4.4 Scope in two steps

1. `InteractionMediationData` and `JointMediationData`: the standard errors and the draws.
2. The standard errors that #848 now makes `NA` in fits without a product (the total effect when the mediator nearly equals the treatment), and the draws, of `MediationData`, `SerialMediationData` and `ParallelMediationData`, binary models included. For a binary model the final
   weighted QR decomposition of `glm()` gives the factor (checked at three offsets: within 9e-9 where `vcov()` was off by up to 100 times). This closes the
   gap of section 3.4 for fits without a product. Not covered: the indirect effect of `ParallelMediationData` with two nearly equal mediators, whose `@vcov` leaves out
   Cov(a1, a2) by design.

### 4.5 A shared helper (question 6)

The probmed session read the proposal and answered on 2026-12-29 (its words are evidence, not a decision). The shape is what it needs: a matrix with the rows of
`@estimates`, aliases copied, and a classed stop when there is none. Its conditions, and how they are met:

- **`InteractionMediationData` too.** That is step 1. probmed converts such an object to a `MediationData` with fewer rows, which has no factor. It would read the
  factor before converting and keep the rows it needs: any subset of rows of a factor is a factor of that block, and the help page promises it.
- **Same draws on every platform:** the fixed form of section 4.1. Switching from its own draws changes its seeded results once.
- **Its range.** probmed computes up to `kappa` = 1e14. `delta` no longer has a limit on `kappa`, so most of that range is covered; what `delta` refuses stays with probmed's own draw or stop.
- Older objects have no factor; a stop is acceptable there.

It also confirmed the signal term on its own data: in 768 Gaussian fits with `kappa` at most 5e7, 148 paths were off by more than 0.1 standard errors, up to 15, and its
similar rule (largest term, limit 0.1) stops all of them.

| | medfit exports the factor | Each package keeps its own |
|---|---|---|
| For | one method, one set of tests; RMediation's interaction intervals start from `@vcov` and lose the same digits; works without data, with HC3 and weights | no dependency on a medfit version; probmed's rule is tested on 459 fits |
| Against | a public promise (names, order, conditions); probmed needs step 2 and a minimum medfit version | the same numerical fix three times; probmed's needs the data and a refit check |

**Recommendation:** medfit owns the method. Build it internally, then export one experimental function, `covariance_factor(object)`, once step 2
is in: a matrix with the rows of `@estimates`, or an error of class `medfit_error_no_covariance_factor`. Standard errors are
`sqrt(sum(crossprod(A, g)^2))` and draws are one line, so no second function is needed. RMediation gains most and should be the
first user. probmed 0.11.0 keeps its own code and does not wait; it can switch later. Any change there needs its own permission.

## 5. Test plan

Written first; tolerances come from section 3 with a factor of at least 10 to spare. Tier 2, because class definitions change. Expected
values are centered refits, the closed form or stored 400-bit results, never the factor itself.

0. **The counterexamples of the reviews** come first (`point.R`, `chain.R`, `roots.R`, `gap.R`, `limits.R`, and Astra's `switches.R`,
   `gates.R`, `contrasts.R`). Each test names the expected outcome, "recovered" or "refused"; "right or `NA`" would accept a build that
   always refuses.
1. **Known answer.** Raw against centered: standard errors of INTref, NDE and TE within 1e-3, over the grid of 3.1 in small
   (offsets 0, 2,000, 20,000, 3e5), model-based and HC3. Each hard case is `NA` on the base commit.
2. **Independent oracle.** `Var(m_ref)` from the closed form of 3.1; the two `X:C` designs against stored exact values.
3. **Designs.** Weights, zero weights, offset, factor, no intercept, `na.exclude`, `lm()` and `glm()`, `X:C`, `poly()`, a spline. A dropped term in the outcome
   model: refused.
4. **Several mediators.** Serial and parallel, two products, residuals that nearly agree (pivoting in both decompositions), mediators with differently coded covariates.
5. **Draws.** With `z` fixed: the covariance of the draws implied by `F` against the centered fit; the NDE, the row-average
   statistic and the statistic of 3.4; alias columns identical to their source; the random-number stream unchanged.
6. **Trust.** Pooled as missingmed does it, one entry of `@vcov` or `@estimates` changed in the last bit, names removed (must not stop), a matrix whose NDE variance is doubled, HC3 swapped for
   model-based, rows reordered: all give today's result. `saveRDS()` keeps the
   recovery; `@data <- NULL` keeps both the
   standard errors and the draws. An object saved by 0.29.0 works.
7. **Nothing else moves.** `@estimates` and `@vcov` identical to the base commit; standard errors and draws of ordinary fits identical with
   `m_star = 0`, and equal to 1e-12 with another `m_star` of ordinary size.
8. **Limits.** INTref with `m_star` equal to the reference mean (recovered). An effect with variance 0 (binary X and M, Y constant at M = 1, HC3, `m_star = 1`: the CDE is refused). One design on each side of `delta` = 0.01 and of `lambda` = 1e-13; HC3 with leverage exactly 1; a binary fit that did not
   converge; the raw day of 3.2 at n = 1e6 (recovered) and the chained `lm()` fit at n = 1e6 (refused), both local only; no residual degrees of freedom; `m_star = 1e18` with a clearly nonzero `theta3` (refused) and with `theta3` near 0 (the standard error of
   `m_star = 0`); two nearly identical mediators whose contrast is lost (refused) and the pair of `roots.R` (`delta` 1e-4, recovered); offset 2^52; one weight of 1e10 with HC3; binary with prior weights 1e-12.
   And 100 ordinary fits, flagged today, that must all be recovered. (In release A only the value of the check is tested; recovery and refusal come with tasks 1, 3 and 4.)
9. **Study of the two cutoffs**, not a unit test: 5,000 fits with `lm()` and `glm()`, n from 20 to 1e6, about ten minutes on the Mac.

**Hopper:** no study here is large enough. The largest above took seconds. A coverage study is not needed, because the reference is exact.
Useful there, if wanted: the script of item 9 once on Linux with another BLAS (5,000 fits, 1 core, under half an hour). Ask first.

**Planted defects**, each caught by at least one test: a pivot or a sign that is not brought to the fixed form (the pivot of a full-rank
`glm()` fit never moved in 1,879 pivoted fits, so that one cannot be tested); the residual cross product formed; dispersion or weights left out; `1 - h` left out; `X:C` treated as an
ordinary covariate; cross blocks between mediators left out; alias columns drawn on their own; tolerance in place of `identical()`;
the `delta` gate removed, or without each of its
terms in turn; the score taken from the stored residuals, which are orthogonal by construction in `lm()`; `lambda` taken from `@vcov` (offset 4528.95 tells them apart); the check of the working weights removed; the check of `@vcov` for finite values removed.

## 6. Risks

- **A stale factor gives a wrong number where `NA` stood.** Main risk; section 4.2 and test 6. A package that writes both the
  property and `@vcov` can defeat the check; that is deliberate misuse.
- **Dependents still read a destroyed `@vcov`.** `vcov(x)` cannot carry the answer. RMediation and probmed stay exposed until they use the draws.
- **Users see `NA` become a number.** The help page and NEWS must say that centering remains the better habit.
- **Class change.** One more property on five classes; `test-dependents-contract.R` needs the row. Constructing by name keeps working.
- **Not tested here:** the classes of step 2 through `bootstrap_mediation()`; families other than Gaussian and binomial.
- **Other platforms.** Only macOS arm64 was tested. The decomposition is LINPACK (part of R) and the triangular solve is standard, so the
  tolerances have room; the release checks on Linux and Windows will tell.

## 7. Tasks

Three releases. The first is useful alone. Sizes: S under half a day of review and build, M about one, L several.

| Release | | Task | Done when | Size |
|---|---|---|---|---|
| A: warning | 0a | `delta` as internal functions (`R/fit-accuracy.R`); the study of item 9 for both cutoffs; timing | the counterexamples give the listed value on the right side of the cutoff; no false alarm in the ordinary fits | L |
| | | **Decision 1** (below) | | |
| | 0b | The warning for unreliable **estimates**, class `medfit_warning_estimates_inaccurate`, policy below | tests of the policy, one per line | M to L |
| | 0c | Gradients of the NDE and the total effect without `m_star`; the `NA` rule for an extreme `m_star` | `m_star = 1e18` and an ordinary `m_star`, through `tidy()`, `confint()`, `nde()`, `te()` | S to M |
| | 0d | `poly(day, 2)` next to "center" in messages, `bootstrap.qmd`, the troubleshooting page (its "the estimates are not affected" is then wrong), `guide-changes.qmd`; NEWS | docs tests | S |
| | | **Decision 2** (below) | | |
| B: step 1 | 1 | `.vcov_factor()` alone | tests 1 to 4; a fixed `z` gives pinned draws (equal covariances cannot catch a wrong sign) | L |
| | 2 | Property, accessor, validator, help page. Also: `test-equation-provenance.R` pins `equations` as the last property; both tables of `test-dependents-contract.R`; an object saved by 0.29.0 | test 6 on the accessor; the printed check run on old, edited and pooled objects | M |
| | 3 | Standard errors and their record | tests 0, 1, 2, 6, 7, 8 through `tidy()`, `confint()`, joint `summary()` | L |
| | 4 | Draws and their record; both print methods of `BootstrapResult`. Existing fallback tests (`test-effect-se.R`, `test-bootstrap.R`) keep the old path by clearing the property | tests 5, 6, 7 through `bootstrap_mediation()` | L |
| | 6a | NEWS, methods article, refcard, `bootstrap_mediation()`, troubleshooting, `_pkgdown.yml` | docs tests | S |
| C: step 2 | 5 | The other three classes; each model family tested or left out | test 5 with the statistic of 3.4, without a product, and a binary model, through `bootstrap_mediation()` | L |
| | 7 | Export `covariance_factor()`, experimental (own pull request) | returns rows of `@estimates` with aliases; stops with its class when there is no valid factor; a subset of rows works | M, plus work in RMediation with its own permission |
| | 6b | Documentation of step 2, in the same pull request as 7 | docs tests | S |

**Policy of the warning (0b).** One check per extraction in the `lm()`/`glm()` extractor, on every structure and early return; `fit_mediation()` adds none. The two regmedint routes run it on
regmedint's own fitted models. lmer, lavaan and the sem engine do not run it. It uses the design, score, signal and weights terms, not the HC3 term, and says "can be
inaccurate", because the check protects the worst contrast and not a particular effect. A check that cannot run (no model frame, no QR) says nothing. **In refit loops:** the nonparametric bootstrap muffles only
two advisory classes today, so the new one would appear once per resample, and the cluster bootstrap counts every other warning as a failed refit. Both have to
collect it and report once how many resamples were affected, also with several cores and also when the original fit is clean.

**Two decision points.** *Decision 1, after 0a:* stop, or change the check, if it misses a known counterexample, warns in any ordinary fit of the study, or costs more than a quarter of
fitting and extracting at n = 2,000 with 10 covariates (measured now: 18% and 15%, `e33.R`). *Evidence for decision 1 (2026-12-29):* the final check
accepted no wrong fit (4,339 kept fits with unequal spread, about 16,000 others), refused none of 91,344 ordinary raw-date fits, and costs 15 to 18%. So the check passes. **The warning, however, would almost never
fire:** in 2,063 fits with effects of up to 1e7 residual standard deviations no estimate was off by more than 0.001 standard errors (`e34.R`), and with default settings a raw day and its square
need an R-squared above 0.9999 before `delta` passes 0.1 (`e35.R`; usually 1 - 1e-7 or closer). The known realistic trigger is a separated binary fit, which `glm()` already warns about.
**Decision 1, the maintainer, 2026-12-29: no warning.** Task 0b is dropped. The functions of task 0a stay on the branch `claude/spec-recover-nde-b40933`, out of `dev`, as the acceptance rule for release B. Release A is the `poly()`
advice alone (task 0d; merged as #856, with a narrower text than planned here). Task 0c moves to release B, for the same reason as the warning: only an `m_star` of about 1e13 times the usual size shows a difference.
*Decision 2, before release B:* go on only if release A brought no false alarm from real use, the check needed no further correction, and
RMediation or a user still wants the recovered values. Otherwise the plan ends with release A, which stands alone.

**Every pull request that touches classes or shared helpers runs tier 2.** New test files are named outside the hosted smoke subset except the structural ones; a file over about 3 s hosted, the
fits at n = 1e6 and the 100 flagged fits of item 8 are local-only. Independent review of the code before the full suite.

Two things found on the way are already in #848: the warning for the gap of section 3.4, and a clear message in place of "missing value
where TRUE/FALSE needed" when the mediator model of a fit with a product has a dropped coefficient.

## 8. Decisions (maintainer, 2026-12-29)

| | Question | Decision |
|---|---|---|
| D1 | Build it? | yes: the covariance factor, step 1 and step 2; first a release with the warning and the `poly()` advice |
| D2 | Where does it live? | a new **public, experimental** property `vcov_factor`, with exact copies of `@vcov` and `@estimates` as its check |
| D3 | When is it used? | flagged fits, and draws below `lambda` = 1e-13; every other seeded result stays |
| D4 | Fits whose estimates are unreliable? | first: a classed warning; **dropped at decision 1**, because it would almost never fire on real data. No recovery above `delta` = 0.01 |
| D5 | Classes without a product? | yes, step 2 |
| D6 | Who owns the method? | medfit; `covariance_factor()` exported as experimental after step 2, although the property is public from step 1; RMediation first; probmed 0.11.0 does not wait |
| D7 | The gap of section 3.4 in the next release? | settled by the warning in #848 |
| D8 | Tell the user that a value was recovered? | no message, but a record on the result (section 4.3) |
| D9 | Where can the plan end? | at both decision points of section 7: after task 0a, and before release B |

## 9. Review log

- **Rev 1, independent review (R counterexamples), 2026-12-29: FIX FIRST.** The factor held in about 8,400 more fits. Leverage 1 with HC3 gave a number;
  the validator broke edits that work today; the 1e26 limit was too loose; two planted defects could not fail; three numbers were wrong.
- **Rev 1, Codex review, run by the parent session, 2026-12-29: FIX FIRST, keep the factor.** Wrong estimates at high signal; a default fit at `kappa` = 8e15 that
  the draw rule accepted; `@estimates` not checked; the residual cross product; `@data` removed; the weighted shortcut.
- **Rev 2:** the bound `delta` replaces the cancellation limit and guards both routes; the residual columns are factored directly; the check covers
  `@estimates`; validator, numbers and tests corrected. The new rule and the new construction were run on the counterexamples (`e13.R`, `e14.R`).
- **Rev 2, Codex (gpt-6.3-astra, medium), 2026-12-29: FIX FIRST.** The construction held; the gate let four extreme fits through (HC3 at a weight of 1e10, extreme
  `m_star`, binary fits with tiny weights, an offset of 2^52), and nearly identical mediators.
- **Rev 3:** terms for the offset, the score, HC3 and several mediators; the check of the working weights; NDE gradients without `m_star`. Each case was rerun and is now
  refused or right (`e13b.R`, `e15.R` to `e17.R`).
- **Rev 1, Gemini Neon, read-only, run by the parent session: FIX FIRST, keep the factor.** Most points were already settled in rev 2 and 3. New here: the switch judged by the
  factor, zero rows, the weighted mean, the size of the model (`e18.R`). It also asked about the indirect effect of `ParallelMediationData` with two nearly equal mediators.
  The part that cancels is lost there from a difference of 1e-8 on, but `@vcov` of that class leaves out Cov(a1, a2) by design, and that error dominates such fits completely.
  This spec does not repair it; a nonparametric bootstrap avoids the matrix. (`JointMediationData` stores
  that covariance, but it needs a product.)
- Accepted as is: a package that overwrites the factor itself can defeat the check. It is trusted internal state, and its help says so.
- **Rev 3, Claude Fable, fresh copy without this log, 2026-12-29: FIX FIRST, no critical finding.** The factor held against every attack. Fixed: the condition term refused large
  sound fits; two scripts did not match the construction described (all were changed and rerun); the outcome of a dropped outcome term; the order of tasks and tests; the record for
  `confint()` and `summary()`; the reference mean is now stored. Kept on purpose, as the maintainer's decisions: the band of `lambda` and the record.
- **probmed session, answers on the interface, 2026-12-29:** worked in (sections 4.1 and 4.5). A strong signal in a binary outcome model was tested here afterwards: about 390 fits, estimates within
  2e-4 standard errors (`e23.R`).
- **Audit of the five reviews, second Claude Fable, 2026-12-29: CHANGES NEEDED.** Of 47 findings none that it ran was wrong and one was lost (now in section 4.1). It found that the
  correction made after the Fable review was itself wrong for `lm()` with n = 1e6, and that no reviewer had tried `lm()` with large n. The gate now measures the error instead of estimating it.
  The same auditor then attacked the new gate: **PASS**.
- **Build plan, Codex (gpt-6.3-astra, medium), 2026-12-29: FIX FIRST.** Fixed in sections 4 and 7: `qr.X()` would have blinded the check (mine, added after the Fable review; confirmed by a planted error);
  no policy for the warning in refit loops; the printed check stopped on older objects; two places that pin the class layout; sizes too small; no point where the plan can end. The speculative change to
  `colMeans()` is cut.
- **Task 0a, independent check and code review (Codex, gpt-6.3-astra), 2026-12-29:** the check for model-based standard errors passed about 16,000 fits. Changed after them: the HC3 unit and
  the error of the residuals, the working weights, the cost with `lm()`, contrast functions of the user, three tests that could not fail.
