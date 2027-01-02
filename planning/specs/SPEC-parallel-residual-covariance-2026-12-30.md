# Spec: residual covariance of parallel mediators

Status: built, except what is marked **not built**. Version 5, 2027-01-01: version 4 corrected to what was built. Reasons: [ADR](ADR-residual-covariance-2026-12-31.md) (RC numbers).
State: PR A #859 (named lists and offsets in R7: #864), PR B #860, the calculation (PR C1) #862, formulas and `lm()`/`glm()` fits (PR C2) #868, fitted SEMs (PR D) #869, the identification test #871, `residual_params` #NNN.
Basis: research on identification with parallel mediators (not in this repository), `RESEARCH-formula-correlated-residuals-2026-12-29.md`, `GRILL-parallel-mediator-covariance-2026-12-29.md`. Scripts: `planning/evidence-parallel-covariance/`.

## Three questions, three arguments

| Question | Argument | Values |
|---|---|---|
| Which paths? | the equations; `structure` checks them | `"auto"` (read them), `"parallel"`, `"serial"` |
| What is assumed about the mediators' residuals? | `residual_cov` | `"auto"` (not stated), `M1 ~~ M2` (estimated), `M1 ~~ 0*M2` (zero), `M1 ~~ 0.3*M2` (fixed; a covariance in the units of M1 and M2, not a correlation). On a fitted SEM it is a check (R11) |
| How is it fitted? | `engine` | `"glm"` each equation separately, `"sem"` all equations together |

No argument does the work of another (RC-1).

```r
fit_mediation(Y ~ X + M1 + M2, list(M1 ~ X, M2 ~ X), data = d, treatment = "X", mediator = c("M1", "M2"),
              residual_cov = M1 ~~ M2)   # engine = "glm"; not yet "sem" (R5)
```

## Rules

- **R1, default for formulas.** Not stated means estimated, with a note; also for `lm()` and Gaussian identity `glm()` fits given to `extract_mediation()`.
- **R2, SEM text is taken literally.** A pair left out of `fit_sem()` or lavaan text is 0; medfit never changes text, formulas or fits. `extract_mediation()` warns once when a pair has no line and the model holds the covariance of the equation residuals at 0. An unmeasured latent cause of both mediators gives the covariance without a line, so there is no warning then (RC-16). The status (estimated, zero, fixed) follows from the structure of the model, not from standard errors, the size of the estimate or the `free` column (RC-13 to RC-15): estimated when a parameter that the model does not hold enters the covariance. Written numbers, equal bounds, linear equality constraints (`r == 0` is a zero), and nonlinear ones with one free parameter hold a parameter; inequalities do not. `fit_sem(missing = "fiml")` still stops when the pair is left out or fixed at a number other than 0. Two-level fits: the warning names the levels; no record (RC-19).
- "Not stated" ends at 0 in two places only: SEM text (R2) and fits where the term cannot be computed (R9). Both warn.
- **R3, same statement, same model under both ways of fitting.** Estimates are equal with complete data when the mediators have the same column space (tested on the matrices, not the names). Otherwise the methods can differ in the numbers (.4555 and .4574 in one dataset) and the output names the method. Different covariates alone do not stop a stated line, unless too few cases are left for them (R9).
- **R4, what `"glm"` can do:** all pairs estimated or all zero. Anything else stops and, where `fit_sem()` can fit the models, gives the lines for it: a fixed number needs a joint fit, and most mixtures of zeros and estimates give an impossible matrix (RC-8).
- **R5 (PR E, not built), `engine = "sem"` takes the same formulas.** Today it stops. Plan: the text is built from `terms(formula, data = data)`. Accepted: numeric, factor, character and logical covariates as main effects (user contrasts become treatment dummies). Stops and names the term: products (`*` is a product in R and a label in SEM text), function calls, offsets, `- 1`, families, matrix columns, names that SEM text cannot hold, an ordered factor, an empty level, and a factor treatment or mediator.
- **R6, identification.** Parallel mediators are identified whether the pair is estimated, zero or fixed. In a fitted SEM an arrow M1 -> M2 beside an estimated pair, or a mediator-outcome covariance, needs an instrument or an identifying constraint. `extract_mediation()` tests this for lavaan fits, by exact arithmetic modulo primes on the derivatives of the implied moments and the equality constraints, at drawn values of the parameters and not at the estimates (RC-22). Three answers: identified; stop, when a path that the object holds is open (`medfit_error_not_identified`, with lines that identify it); cannot tell, which is silent (RC-23; cases in the help). One level, and the within level of two. `fit_sem()` keeps its own check (RC-24).
- **R7, structure.** Read from the expanded terms and offsets of each model, not from coefficient names. The left side of a mediator model must be what has the `b` coefficient: the same term (`log(M)` in both models), the mediator's variable coded the same way (`factor(Mb)`), or a response with the same values (`cbind(Mb, 1 - Mb)`, a centered mediator in a linear model). Models are matched by position. `treatment` and `mediator` must differ; a formula with no left side stops. Parallel: no mediator model uses another mediator or the outcome in any form, and all mediators are in the Y model. Serial: one chain. Anything else (a two-way arrow, the outcome as a predictor, `M1:M2` in Y) stops and says what was found, also when `structure` was written. `fit_mediation()` takes parallel lists only.
- **R8, the cross term:** S_jl (D_j'D_j)^-1 D_j'D_l (D_l'D_l)^-1, S_jl = e_j'e_l / tr(P_j P_l) (RC-3), P_j the residual projection of model j, over the whole block of two mediator models, written before the aliases `a1`, `a2` are expanded. Residuals are y - fitted. Aliased columns are dropped and their rows are `NA`. When the residual correlations make no correlation matrix, the negative eigenvalues are set to 0 and the matrix is rescaled to diagonal 1. The block between a mediator model and the Y model is left at 0. medfit leaves it there also when a mediator covariate is not in the Y model, where the true value can differ from 0: no message, the help says that a covariate that affects the outcome belongs there (RC-28).
- **R9, cannot be computed:** varying weights, `se_type = "sandwich"`, a user's covariance function, a mediator model that is not Gaussian identity, a fixed dispersion, a model stored without its data or QR decomposition, no residual degrees of freedom, less than one of them in common, different rows or row order. Rows are checked on shared variables with the Y model included, which must have **more than half** of the rows of the mediator models (RC-4). `fit_mediation()` fits all models to the same rows and needs no check. Mediators are computed in groups with the same rows, because one refused pair among three can give a contrast a negative variance. Stated as estimated: stop, class `medfit_error_residual_cov_not_computed`. Not stated: 0 with a warning that gives the reason. Stated zero: 0, silent.
- **R10, some pairs stated:** the others are not stated, so they are estimated, and the note names only them. With three or more mediators under `"glm"` one zero among them therefore stops (R4); the error names the pairs that would be estimated. A mixed default cannot be stated: with one binomial mediator of three, one pair is estimated and two stay at 0, and only "all zero" covers every pair. The warning says so (RC-8).
- **R11, fitted SEM:** `residual_cov` checks only the pairs written, against status and covariance of the record, in model units also with `standardized = TRUE` (RC-17). Agreement ends the warning for those pairs; disagreement stops (`medfit_error_residual_cov_invalid`) and says what to write. With a latent cause it is about the sum.
- **R12, `"auto"` states nothing** and the note stays.
- **R13, nothing is lost.** `extract_mediation()` stops on an argument it does not use, such as a misspelled `residaul_cov`. `engine` there says: it belongs to `fit_mediation()`.
- **R14, models with a treatment-by-mediator product** (`JointMediationData`) estimate every pair, as before, with their old divisor sqrt((n - p_j)(n - p_l)). That is the same number, except when a mediator model lacks the treatment (up to about 4% too small, RC-9). The note offers only `M1 ~~ M2`; a stated zero or number stops. Two-level fits: `residual_cov` stops.

## What `residual_cov` accepts

`"auto"`, one formula, or a `list()` of formulas. The right side may name several mediators: `list(M1 ~~ M2 + 0*M3, M2 ~~ 0*M3)`. Order in a pair does not matter. A number is written out, with an optional sign or parentheses (`0`, `0L`, `0.0`, `-0.3`).
Nothing is evaluated. These stop, each with its own message: `rho*M2` ("rho is a label in SEM text; write the number"), a quoted string ("remove the quotes"), `M1 ~ M2` ("that is a path (one ~); write ~~"), `start()`, `NA*`, chains, `M1 ~~ M1`, a variable that is not a mediator, a pair given twice, `NULL`, `0`, `"zero"`, an empty list, a `~~` line in `formula_m`, and any statement with one mediator, a serial model, an `lmer()` or a two-level fit.
R prints `M1 ~~ M2` as `M1 ~ ~M2`, so medfit prints pairs with its own function.

## What the result says

Note (one per call): "Residual covariance of M1 and M2 not stated: estimated (residual correlation 0.81). SEM text (lavaan, fit_sem()) that omits it assumes 0. To state it: residual_cov = M1 ~~ M2 (estimate) or M1 ~~ 0*M2 (zero)." Different covariates, when `fit_sem()` can fit the models: "Each equation was fitted separately; fit_sem() fits them together and can give other estimates."
Three or more mediators: the number of pairs, the largest correlation in absolute value with its sign and pair, and the complete list to paste, all estimated or all zero. With a pair that cannot be computed, the warning says what can be stated.

Warning (SEM text, one per call, one form: RC-12): "The lavaan [fit_sem()] model does not state M1 ~~ M2, so their residual covariance is fixed at 0; the residuals correlate 0.81. The model was not changed. Standard errors can depend on this zero, above all those of the total indirect effect, the total effect and contrasts; the estimates can depend on it too when the mediators are latent or have different predictors, values are missing or paths are constrained. Add M1 ~~ M2 to the model to estimate it, or M1 ~~ 0*M2 to state the zero." No correlation is given for latent mediators or predictors, FIML, two-level fits, or ordered variables with `parameterization = "theta"` (RC-21).

No message recommends a call that would stop; tests run the advice.

`print()`: "Residual covariance: estimated (r = 0.81), not stated" and "Fitted: each equation separately; n - p", or "Fitted: all equations together (engine "lavaan"); se = "standard", expected information". `summary()` of `ParallelMediationData`: paths, effects, one row per pair with status, stated, covariance, the correlation used and the sample correlation. Objects saved by 0.31.0 or earlier: "not recorded".

The property `residual_cov` records this, one row per pair (RC-6), for parallel lm/glm fits, one-level lavaan and `fit_sem()` fits, and parallel product models.

Classes: `medfit_message_residual_cov_estimated`, `medfit_warning_residual_cov_fixed_unstated`, `medfit_warning_residual_cov_not_computed`, `medfit_error_residual_cov_needs_joint_fit`, `medfit_error_residual_cov_not_computed`, `medfit_error_residual_cov_invalid`, `medfit_error_not_identified`, `medfit_error_no_covariance` (a lavaan fit without a covariance matrix). `bootstrap_mediation()` muffles the first three in every draw, also under `options(warn = 2)`; they are signaled at the point estimate.

## Differences between the engines (run: `engines.R`; one mediator)

**Not built:** the changes in the last column, except that `print()` of parallel mediators names the standard errors.

| | `"glm"` (formulas) | `"sem"` (text) | Proposal |
|---|---|---|---|
| Estimates, complete data | same | same | keep |
| Model standard errors | n - p (.17672) | n (.17539) | keep both, print which |
| `se_type = "sandwich"` | HC3 (.18221) | HC0 (.17919) | keep both, print which |
| Input | formulas only | text only; formulas stop | formulas in both (R5) |
| `engine_args` | ignored silently | unknown names stop | `"glm"` stops too |
| Rows dropped for missing values | silent | message | message in both |
| Weights with model standard errors | message | nothing | message in both |
| FIML | not available | `missing = "fiml"` and `fixed_x = FALSE` | keep |
| Factor treatment | unclear message | clear message | the clear message in both |
| `family_y`, `family_m` | used | stop | keep |

## Defects found on the way (in 0.30.0)

PR A (#859), wrong numbers without a message, fixed in 0.31.0:

1. Standardized lavaan extracts had unstandardized standard errors.
2. The left side of a mediator model was not compared with `mediator`; `treatment` equal to `mediator` ran.
3. `structure = "parallel"` accepted a chain; a two-way arrow was read as serial; the outcome in a mediator model was accepted.
4. `subset` fits had the `@n_obs` and `@data` of all rows. Mediator models on other rows: R9.
5. Unknown arguments of `extract_mediation()` were ignored.

PR B (#860), `fit_sem()` stopped or gave `NA` for valid models; fixed in 0.31.0 except 8:

6. `NA` standard errors when a variable is very large or small.
7. Fixed covariances above the start variances did not converge.
8. **Not built.** Identified models with residual correlation of about .99 or a nearly collinear covariate are refused as "nearly singular"; lavaan and `lm()` fit them. Needs its own PR and the reliability gates.
9. The help, the SEM guide and a comment said that lavaan frees the covariance in the parallel model; it does so only without a Y equation.

## Order

1. Done: PR A, B and C1 (in 0.31.0, C1 switched off); C2, D, the identification test and `residual_params` (on dev).
2. Next: one release with C2 and D (RC-10).
3. Later: PR E (R5), defect 8, and the smaller engine differences in the table, each its own PR.

## Success criteria

Met, except what needs PR E.

- Equal covariates, all pairs estimated: c' + sum a_j b_j equals the X coefficient of `lm(Y ~ X + C)` and its delta variance equals [RSS_y/(n - q) + b'E'E b/(n - p)] V; a planted 0 must fail. `vcov(lm(cbind(M1, M2) ~ X + C))` holds the same block.
- `glm()` and `lm()` mediators give the same `@vcov`; smallest eigenvalue of `cov2cor(@vcov)` at least -1e-12.
- `"glm"` and `fit_sem()` agree, all estimated and all zero, after rescaling by (n - p_j)/n, with observed information and equal covariates; after PR E `"sem"` from formulas equals `fit_sem()` on the printed text, factors included.
- Every printed R statement can be read back by `residual_cov`; the lines for SEM text, given for names that it can hold, by `fit_sem()` and lavaan. The shared-latent-cause model gives no warning.
- Identification: no wrong stop on models known to be identified; evidence in the ADR (RC-24).
- Coverage of the total and the total indirect effect: 24 settings of 10,000 data sets, every limit met ([evidence](../EVIDENCE-parallel-covariance-coverage-2027-01-01.md)).
- Point estimates of valid calls do not change. Standard errors of the total indirect effect, total effect and contrasts do change for `lm()` calls; NEWS says so and gives the old numbers' call, `residual_cov = M1 ~~ 0*M2`.
- RMediation's readers of `@vcov` still run: its tests that use medfit pass with the build of 2027-01-01 (version 1.13.0, 1,281 passed, 0 failed, 1 skipped).

## Out of scope (deferred)

Several mediators in `fit_mediation(model = )`, `cbind(M1, M2) ~ X`, robust, weighted and non-Gaussian cross terms, serial lists, blocks of pairs under `"glm"`, a stated zero in product models, `residual_cov` for two-level fits, products and functions in R5, and a sensitivity function for what the data cannot show.

## Limits to document

The classical term assumes that the covariance does not change with X; with unequal groups and a sign change it can do worse than 0. Some changes of the row order cannot be seen (`.same_rows()`, `R/residual-cov.R`), nor a copy of a variable under another name (R7). A covariance that is constant only because free parameters cancel reads "estimated" (RC-18). A right standard error is not evidence for a causal reading. With residual correlations above about .96 a fixed value can have two solutions (lavaan returned the worse one).

## Decided by the maintainer

Compatible syntax; a note or warning when nothing is stated; nothing written is changed; fixed values are fine where the model is identified; consistency and accuracy before convenience (2026-12-30). `engine` alone carries the choice between separate and joint fitting (RC-1, 2026-12-31).

## Why this divisor

Estimated over true covariance of a1 and a2 (3,000 data sets, residual correlation .8; two mediators with different covariates; "left out" is the effect of the other model's covariates on M2). Scripts: `common.R`, `common2.R` in the evidence folder.

| n, covariates per model, left out | sqrt((n - p_j)(n - p_l)) | tr(P_j P_l) | correlation from one common regression |
|---|---|---|---|
| 40, 10, 0 | .75 | 1.01 | 1.01 |
| 100, 10, 0 | .90 | 1.00 | 1.00 |
| 100, 2, 1 | .96 | .98 | 1.69 |
| 1000, 2, 1 | .98 | .98 | 1.71 |
| 20, 8, 0 | .55 | .99 | .88 |

With equal covariates all three are the same. Codex and the probmed session found the same.

## probmed

- **Shared.** probmed 0.13.0 uses the same divisor and projection and respects a zero stated for every pair; tell that session before changing these or the names in the two records. It reads the block, so `a1`/`a2` and `m1_X`/`m2_X` are filled alike. Its dev version follows every statement of a model (probmed #303).
- **Different on purpose.** For a lavaan model that leaves out `M1 ~~ M2`, medfit keeps the fitted 0 and warns; probmed takes the correlation from the data and says so (probmed's maintainer, 2027-01-01). With the line in the model both follow it.
- **Record of the SEM residual variances,** asked by probmed: `residual_params`, for one-level lavaan and `fit_sem()` extracts. Position in `@estimates` and `@vcov`, what the model does with it, its value, and whether the extract is standardized (RC-25 to RC-27).
- **Not built, not decided:** a record of how the fit was made (estimator, information, missing data, weights, clusters). `residual_cov$se_label` has the standard errors and the information, for parallel mediators only.
