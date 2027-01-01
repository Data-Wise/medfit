# Faults found while planning and building `residual_cov`, 2026-12-31

Three reviews of the implementation plan before any code: Codex (NO-GO, ran R), Gemini Neon xhigh (go after fixes, read only), Fable on the plan and both reviews (go after
fixes, ran R). "Run" means reproduced in R on dev `787173a3`. Decisions: [ADR](specs/ADR-residual-covariance-2026-12-31.md).
The first five sections come from planning; the last three from the code reviews and checks.

## Faults in the released package

| | Input | What happens | Message | Versions checked | Fix |
|---|---|---|---|---|---|
| 1 | `mediator_models = list(second = lm(M2 ~ X + M1))` with `structure = "parallel"` | A chain is accepted as parallel; the path M1 to M2 is left out of the effects. Cause: `identical()` compares a named with an unnamed vector, so the check returns early | none | dev (run); 0.29.0 (run by the probmed session, which also found the unnamed form accepted there) | compare unnamed |
| 2 | `M2 ~ X + offset(Y)` with `Y ~ X * M1 + M2`, X coded 0/1 | The outcome predicts a mediator. The product branch returns before the check of the arrows, and its own check does not read offsets | none | dev (run) | run the check there too |
| 3 | A product model with 50,000 rows | Integer overflow in `df * df`: 126 `NA` in `@vcov` | "NAs produced by integer overflow" | dev (run) | `sqrt(df) * sqrt(df)` |
| 4 | `mediator = c(a = "M1", b = "M2")` | A valid model stops: "must be the model for mediator 1 ('M1'), but its response is 'M1'" | wrong error | dev (run by Fable) | drop the names |
| 5 | An exact fit of a mediator model | The residual spread is about 1e-16 and not 0; the "correlation" is noise (.11 in one run). Not reachable by users before `residual_cov` | none | dev (run) | relative limit, 100 machine epsilons of the length of y |

State: faults 1 to 4 are fixed in 0.31.0 (#864). Fault 5 is fixed on the branch of the formula PR.

## Faults in the plan, corrected before coding

- A list of formulas has no `all.vars()`: covariates of the mediator models would have been left out of the common rows.
- The accuracy check would have given false warnings (ADR RC-5).
- A mediator called "singular" would have made every cluster bootstrap draw fail, because the note contains its name.
- The row check would have added .92 s per extraction with 50,000 rows and three mediators, about 30 minutes for 2,000 draws (measured time per extraction, computed total).
- Advice that names calls which stop: for chains, for product models, for mixed families.

## Tests that could not have failed

- The two divisors, and the used against the sample correlation, tested with equal covariates.
- "The same as 0.30.0", compared with the package's own path instead of a matrix built in the test.
- One note per call with ordinary data: the second extraction runs only for nearly dependent covariates, and with `glm()`, because `lm()` drops the column.
- One signal in a parallel bootstrap: conditions of forked processes never reach the caller.

## Claims of the reviews that were wrong

- Neon: a raw year and its square make the second extraction run. They do not. `Inf` is a symbol in R code. It is a number.
- Mine: equal covariates are enforced in product models. The treatment may be missing from one mediator model (ADR RC-9).

## Found with the probmed session

- `length(row_names)` of an equation record counts rows of weight 0, which `lm()` leaves out of the degrees of freedom: 200 rows, 66 of weight 0, `df.residual` 131.
- lavaan repeats a shared label in the coefficients (two entries `v`), `fit_sem()` has one. No decision was found; dependents match by position.
- `n_obs` can be the mediator model's rows when no `data` is given (195, with 195 and 197 fitted).
- An active bound gives a variance with standard error 0 (reported by probmed), so "fixed" and "on a bound" can need separate records (ADR RC-11).

## Code reviews of the formula PR

Reviews by Codex and Gemini, then Fable (three rounds in all). Findings that change what a user sees:

| Finding | Input | What happened | Fixed by |
|---|---|---|---|
| A value outside `data` (released) | a vector `z` in the workspace with `subset` | paired with the wrong rows without a message: `a` path .1203 for .1252 in one case | the call stops (below) |
| The outcome in `offset =` (released) | `offset = d$Y` | the outcome model's paths were 0, no message | stop, `medfit_error_path_offset` |
| Abbreviated `glm()` argument (released) | `off = x` | passed the checks and the row step, which read full names | stop, names the full argument |
| Product model stored without its response (released) | `glm(y = FALSE)` | stopped with an error about row numbers | uses the stored residuals |
| Another row order hidden by repeated values (new code) | discrete data, mediator models in different orders | a covariance of the wrong pairing | row names that disagree now refuse the pairing |
| Joint record against its matrix (new code) | exact fit of a mediator | record 0, `@vcov` .0575 | both use one calculation |
| Stated estimate that is 0 (new code) | a mediator without residual variance | 0 with no word | a message; the status stays `estimated` |

Third review (Fable, go after fixes, at `11ffd956`): a lookup into a table with one entry per row was re-paired by the first
fix (already fixed at that head); a value read inside a user's function (left, open); the message above; the outcome passed as
`offset` through `do.call()` or a copy (left: the check reads names, not values); a wrong reason for an outcome model without
data (fixed); `print()` named `glm` for `lm()` fits (now names the engine for joint fits only).

## Numbers checks (independent calculations)

- First pass: coefficient, `@vcov`, effect standard errors and `lavaan`/`fit_sem()` cells agreed with explicit matrices;
  stated zeros were identical to 0.30.0.
- Second pass, at `11ffd956`: **FAIL**. `scale(center = FALSE, z)`, `poly(degree = 2, z)`, `splines::bs(df = 3, z)` and
  `poly(C, z, degree = 2)` with a value `z` outside `data` kept the old row order, without a message (`a` = .896 for .526
  in one cell). Only the argument named `x`, else the first, was looked at.
- Pass at `e03f7da7`: PASS. 372 of 372 cells with a value that cannot follow the rows are refused. One test gap (the outcome
  formula) was closed in `ad8ccb7a`.

## Why medfit stops instead of selecting a value outside `data`

The first fix selected such values with the rows. That needs medfit to know which part of a formula holds one entry per row.
It was wrong twice without a message: for lookup tables with as many entries as rows, and for a data argument that is not
the first one of `scale()`, `poly()` or a spline. A stop cannot give a wrong number. The rule now: a term that uses a value
outside `data` must give, on the rows used, what it gives on all rows at those rows; otherwise the call stops.

**Cost.** A few calls that gave right numbers before also stop when rows change: those that combine a value looked up
outside `data` with something computed from the rows, such as `I(s - mean(s))`, `scale(s)` or `rank(s)` with
`s = score[match(id, key)]`. The remedy is a column of `data`.

**Limit, as before.** A function called in a formula is not looked into: with `g <- function(u) u + z`, `M1 ~ X + g(C)` and
reordered rows give `a` = .615 for .936 without a message, on 0.31.0 too.

