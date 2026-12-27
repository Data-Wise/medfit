# Spec: joint effects when the covariate means are lost (#828)

Status: approved 2026-12-27 and implemented; third draft, corrected after three reviews. Only `JointMediationData` changes.

## Objective

The NDE and the total effect of a `JointMediationData` object need the covariate means, and the mean offsets, of the
mediator models. medfit reads them from `@data`. When `@data` was removed or replaced, medfit must still give the right
numbers, and where it cannot, `NA` with a warning. It must never compute at other means.

## Current behavior (dev `fdcd76df`)

| `@data` is | `tidy()`, `summary()` | `confint(parm = "effects")` | `joint_effects()` |
|---|---|---|---|
| replaced by data with other means | wrong SE of NDE and TE, no message | wrong intervals | wrong NDE and TE, no message |
| replaced, and the model has an offset | same, also without covariates | same | NDE -0.380 instead of 0.415 in one example |
| removed, or without the covariates | `NA` for all four effects, no message | stops | stops, also for the CDE and the NIE |

A parametric bootstrap of `joint_effects()` on replaced data is wrong too: 95% interval of the NDE [0.59, 1.91] instead of
[0.20, 0.72].

## New behavior

1. **Store.** `extract_mediation()` also writes the covariate means into the first record of `@equations` (`m1`; `m` in the
   internal one-mediator case) as `covariate_means`, a numeric vector named by covariate (length 0, unnamed, without
   covariates). It is the vector the point estimate used. The records already hold the offsets.
2. **Read.** With that field, the covariate means come from it, and the mean offsets from the records as `mean(offset)`, the
   formula of the point estimate. `@data` is not read. `has_offset = NA` means unknown, so the means count as lost.
3. **No such field** (made by medfit 0.28.0 or earlier, made by hand, or `equations = NULL`): the means come from `@data` as
   today, and must give the object's own NDE; otherwise they are lost.
4. **Lost means:** `tidy()`, `summary()` and `confint()` give `NA` for the NDE and TE, with one warning of the existing class
   `medfit_warning_reference_mean_missing`; `joint_effects()` gives `NA` for `nde` and `te` with the same warning. The CDE and
   the NIE keep their numbers.
5. **Not needed:** without a treatment-by-mediator product, or without covariates and any trace of an offset (in the records or
   on `@data`), nothing is read or compared.
6. The stored effects, and `nde()`, `te()`, `pm()` and `decompose()`, do not change.

The comparison in 3 is `nde - c_prime` with `sum(theta3_i * E[M_i | X = 0])`, at `object@estimates`, with tolerance
`1e-8 * sum(|theta3_i| * size_i) + 64 * eps * (|nde| + |c_prime|)`. `size_i` is the mediator mean computed with absolute
values, carried down the chain for serial mediators. It does not use the CDE, so a very large `m_star` cannot hide a
difference.

## Evidence

Prototype on simulated fits; no package code changed. Fits: serial and parallel, one and two products, offsets, scales 1e-9
to 1e9, covariate means up to 9e5 standard deviations from 0.

- **With the field:** 900 comparisons (300 fits with `@data` intact, removed, and replaced by a shifted covariate) gave all
  standard errors and all of `joint_effects()` bit-identical to today's result on the intact object.
- Bit-identical too: a factor covariate, `poly()`, a lost offset, the `@data` of another fit, mediators residualized on a
  covariate, and edited estimates without `@data`.
- Bit-identical without `@data` for `lm`, `glm`, `aov`, `rlm` and `gam` fits, `model = FALSE`, `subset` and `na.exclude`.
- **Without the field:** 300 of 300 intact objects accepted, 300 of 300 removed and 300 of 300 shifted by 0.8 SD refused.
- The validator accepts the extra field. Of the sibling packages only RMediation reads `equations`, and only `family`.

## Design

- `R/extract-joint.R`: add the field after `.equation_records()`. `@data` keeps its attribute: missingmed reads it.
- `R/effect-se.R`: one helper returns the covariate means and mean offsets, or `NULL` when lost; `.joint_parts()` takes its
  result as an argument.
- `.warn_reference_mean_missing()` says what is `NA`: standard errors, or the effects themselves in `joint_effects()`; no
  INTref for this class. The opening words `The mean of the mediator without treatment cannot be rebuilt` stay, because the
  troubleshooting page quotes them.
- `joint_effects()` and its help page. The section "How each equation was fitted" lists the field as optional. Its advice to
  set `equations` to `NULL` after replacing "estimates or data" becomes: after replacing the estimates. For data alone, it
  says that `data_rows` no longer applies, and that this class still needs the record.
- The validator checks the field only when present: numeric, finite, and named when its length is not 0.
- No new export, class, property or condition class. No change in `R/bootstrap.R`.

## Tests (new file `test-joint-lost-data.R`, outside the hosted subset)

- Every row of the table gives the numbers of the untouched object, for serial and parallel mediators.
- Factor and `poly()` covariates, offsets, three mediators, mediators residualized on a covariate.
- Without the field: intact data right; removed or shifted data `NA` with one warning; CDE and NIE unchanged; two mediators
  of very different scales with a large `m_star`.
- The statistic `{y <- x; y@estimates <- t; joint_effects(y)[["nde"]]}`, right today, stays right with the field.
- No covariates and no offset, `equations = NULL`: standard errors as today, also when the stored NDE was edited.
- One mediator (internal), and `has_offset = NA`.
- A bootstrap of the NIE runs with lost means and repeats the warning; one of the NDE stops, after the warning that names the
  cause.
- Existing tests to update: the exact field names in `test-equation-provenance.R`; the all-`NA` standard errors and the
  `confint()` error in `test-extract-joint.R`.
- Planted defects the tests must catch: the field ignored; the comparison left out; the offsets left out of it.

## Success criteria

- The example of the issue gives the right numbers. No result of an untouched object changes in any digit.
- NEWS, the troubleshooting row, the help pages, `.STATUS` and `planning/TODOS.md` are updated in the same PR.
- One code review, then the full tier once (`check-dev.py --site` and the full suite). No simulation gates.

## Limits

- Someone who copies an object and gives it the estimates of another fit must set `equations` to `NULL`, as the help page
  already says. Otherwise the means of the first fit are used.
- **Older objects:** an object without the field whose estimates were edited gives `NA` even with `@data` intact, because its
  NDE no longer matches. Today it gives a number. `joint_effects(x, t)`, the documented form, still works.
- Effects pooled over imputed data sets, with `equations = NULL`, normally give `NA`: they are not the effects at the pooled
  coefficients.
- Without the field, a standard error can still be wrong when other means happen to give the same NDE, for example when the
  covariate has no effect on the mediators.

## Out of scope

- `InteractionMediationData`: the same field would give right numbers instead of the `NA` of #832 for `lm()` and `glm()`
  fits. A possible follow-up.
- Two bugs found in this review, for their own issues:
  - Mediator models whose covariate columns differ under the same covariate terms, such as another contrast, reference level
    or type of the same variable, are accepted. The means of the first model are used for all, so the NDE is wrong: 0.3847
    instead of 0.3832 in one example.
  - `glm()` fits with `na.action = na.exclude` and dropped rows stop with `missing value where TRUE/FALSE needed`.

## What the reviews changed

- Draft 1 compared `@data` with the NDE and gave `NA` otherwise. It would have broken the edited-estimates statistic and missed
  a wrong standard error for residualized mediators.
- Draft 2 recovered the means from `@vcov`. That needs matrix inversion, tolerances and three ordered rules, and its tolerance
  was too loose for a covariate whose mean is very large next to its spread.
- Draft 3 stores the means once. It is shorter, and exact.
