# PLAN: close the sem engine's gaps with lavaan, refreshed for 0.21.0 (2026-11-24)

Status (2026-11-29): **P1a and P2(c) shipped in 0.21.0. P2(b) is closed for 0.22.0. The global test stays unavailable when a product has an endogenous factor.** Supersedes the release grouping of
`planning/PLAN-lavaan-parity-2026-11-17.md`: its T0 to T6 were meant for 0.20.0, but 0.20.0 shipped without them and none
was started. Their content (oracles, planted defects, probes) stays valid and is cited, not repeated.
Maintainer priority (2026-11-24): the four **Partial** rows of the lavaan comparison table come first.
Decisions below were taken in an adversarial review and grill on 2026-11-24 (section 7).

## 1. What changed since 2026-11-17

- 0.20.0 released (2026-11-24): S4a native two-level fit (experimental), IG2 cluster-robust SEs, IG3 equal-indirect LR, T8.
- The 2026-11-17 triage put three of the four Partial rows out of scope (missing data deferred to the FIML admission
  plan; product terms won't-do; two-level not a row of that plan). The 2026-11-24 priority reverses that for all four.

## 2. The four Partial rows

| Row | What exists | Gap to close | Task | Release |
|---|---|---|---|---|
| Estimators | ML plus the HC0 sandwich | MLR: Yuan-Bentler scaled chi-square (scaled fit indices are postponed, section 3) | P1a | 0.21.0 |
| Product terms (`x:m`, four-way) | coefficients and SEs equal lavaan's | chi-square `NA`; `anova()` and `mbco_sem()` refuse when a product factor is a regression target; supported class only | P2(c), P2(b) | 0.21.0 / 0.22.0 |
| Two-level models | observed 1-1-1 and parallel, experimental | the route refuses latent variables, product terms, `weights`, `missing = "fiml"`, nonlinear constraints other than equality of within- and between-level indirect effects, `fixed_x = TRUE`, `meanstructure = FALSE`, `information = "expected"` | P3 | deferred |
| Missing data | listwise default; separate bounded random-X FIML opt-in | broader FIML models | P4 | placeholder, 0.22.0 |

### P1a. MLR point estimates and scaled chi-square (0.21.0)
- Trailing `estimator = c("ML", "MLR")` after `sampling_weights` (appended to the `test-api-freeze.R` pin). MLR = ML
  estimates, the existing sandwich SEs, and the Yuan-Bentler scaled chi-square with `chisq_scaled` and `scaling_factor`
  in `glance()`, matching lavaan `estimator = "MLR"`.
- **Precondition (checked first, recorded in the task report):** the scaling factor needs the same scores and
  second-order machinery as the sandwich. If it cannot be built in a new file without editing a risk file other than
  `R/fit-sem.R`, stop and record the finding (section 5); do not widen the task.
- Oracle: lavaan `estimator = "MLR"`, complete data, 1e-5. Planted defect: the Satorra-Bentler (MLM) factor must fail.
- Acceptance: `estimator = "ML"` bit-identical to `origin/dev`. Risk: high (`R/fit-sem.R`), seven-item checklist.
- The "Estimators other than ML" probe is rewritten to compare behavior with lavaan (numbers, not `formals()`), with a
  planted defect, before the argument lands (rule 1 of the 2026-11-17 plan). Row stays **Partial** (ML and MLR).

### P2(c). Product refusals become classed errors (0.21.0)
- No number changes. Every refusal in the supported-class check (`.sem_check_product_parsed()`,
  `.sem_check_product_completed()`) and every `NA`/refusal path (`.sem_product_modeltest()`, `anova()`, `mbco_sem()`)
  carries a `medfit_*` class, its reason in the message, and a row in the article and `?"medfit-syntax"`.
- Oracle: the existing four-way and colon-path gates must stay bit-identical; planted defect: an unclassed refusal fails
  a test that lists every refusal.

### P2(b). Retain the global-test limitation (0.22.0 decision)

When the outcome includes the observed product of treatment and a modeled mediator,
the augmented SEM treats that product as an exogenous predictor. Its global model
therefore imposes zero covariance between the product and the mediator disturbance.
A correctly specified pair of mediation regressions can violate this restriction.

For example, let $X$ be Bernoulli with $0<p<1$, and let $M=α+aX+ε$, where
$ε$ is independent of $X$, has mean zero, and has variance $σ²>0$.
Then $E[ε]=0$ gives $\operatorname{Cov}(ε,XM)=E[X(α+aX)ε]+E[Xε²]=pσ²>0$.
This identity holds for either value of the outcome interaction coefficient.
Scaling the test statistic leaves the false population restriction in place.
Thus a rejection under these mediation regressions need not be a Type I error
for the augmented SEM. This example establishes the limitation for the proposed
broad class and leaves open the possibility of a test with a different null.

**Release decision.** Retain the existing `NA` and explanatory note.
The product-model regression check in [test-sem-mlr.R](../tests/testthat/test-sem-mlr.R)
verifies that `glance()` returns `NA` for the ordinary and scaled chi-square,
scaling factor and scaled p-value, and supplies the note. This check verifies
the reporting behavior. The population calculation supplies its rationale.

#### Optional future research on a replacement test

First specify the candidate statistic, its full null, reference model and degrees
of freedom. Verify the population restrictions for each generating model before
interpreting a rejection rate as empirical size. Compare numerical values with
lavaan only where both methods target the same quantity. If separately authorized,
the following design can describe finite-sample behavior for a specified candidate.

| Design factor | Primary conditions |
|---|---|
| Treatment | Randomized binary (0/1), continuous |
| Interaction coefficient | Zero, nonzero |
| Sample size | 50, 100, 300 |

Cross all three factors and report each of the 12 conditions separately. Fit the medfit candidate
and lavaan MLR on each identical dataset with the same product values and model restrictions.
Report paired numerical differences where both tests return results and count pairs where only
one method returns a valid p-value.

For each method and condition report the number simulated, the number of valid p-values, and the
number of rejections at nominal 5%. Report availability as valid/simulated and the rejection rate
as rejections/valid, with Monte Carlo uncertainty. If no test is valid, the rejection rate is undefined.
For conditions satisfying the full null, use 4%–6% as a descriptive benchmark
for empirical size. For other conditions report the rejection rate under the
specified misspecification. Report Monte Carlo uncertainty without an
interval-containment rule. These summaries describe the simulated settings.
Before any study, specify the restriction, distributions, coefficients,
valid-test criteria and replication count. Simulation is optional for future
research and has no role in the 0.22.0 release decision.

### P3. Two-level extensions

- Sampling weights stay outside the release commitment until their meaning is specified and an
  independent check for estimates and standard errors is identified. In a paired feasibility
  probe, lavaan 0.7-3 fit the unweighted two-level model and refused sampling weights.
- The native route accepts linear constraints and the equality of the within- and between-level
  indirect effects. Defer additional nonlinear constraints until a concrete analysis needs one.
- Two-level products, latent variables and FIML remain future candidates. Each proposed extension
  needs its own verification and a test of the existing refusal.

- Still out: serial two-level mediators (IG5s, decision only), two-level `compare_lr()` (IG3 D6), IG4 and IG6 NO-GO.
  The relation to the roadmap's S4b (out of 0.20.0, next cycle) is **not established here**; the first P3 task reads the
  roadmap and records which refusals S4b already owns before starting.
- The route stays labeled experimental until the maintainer changes it.

### S4b. Between-level variance handling in native two-level fits (0.22.0 scope)

**Release question.** Should native two-level fitting continue to estimate between-level
variances without a lower bound and signal inadmissibility, or should a constrained
fit become the default? The maintainer requested evaluation of a default change on
2026-11-29. The present default remains in force pending that decision.

1. Use zero as the lower bound for each free level-2 variance. Use a positive
   floor only for sensitivity. Follow the [S4b evaluation plan](PLAN-S4b-between-variance-2026-11-29.md)
   for scale handling, fixtures, numerical checks and reporting.
2. Compare the current and proposed native fits on the same inputs. Include an
   interior solution, a solution at the proposed bound, the documented negative
   variance example, and a rescaled copy. Check the objective, variance estimates,
   active bounds, convergence and admissibility against independently constrained
   fits using the same bounds. Check within- and between-level indirect effects
   separately.
3. Specify the user-visible result for an interior fit, an admissible boundary fit
   and an inadmissible fit. Identify which variance reached the bound and distinguish
   a usable point estimate from support for its standard error, interval or likelihood
   ratio test. Review extraction, diagnostics and constrained refits before proposing
   a default. Record the compatibility effect on callers that handle the present
   inadmissibility condition.
4. Present the maintainer with the evidence and consequences of retaining the current
   default, offering a constrained fit as an option, or making it the default. A default
   change would need an explicit decision and documented migration.

The [T8 report](studies/few-clusters/T8-README.md) summarizes the existing
lavaan floor experiment in 49 selected conditions. It describes finite-sample
behavior for that proxy. The [floor mechanics](studies/few-clusters/T2-floor-mechanics.md)
show why an oracle must verify that its requested bound actually binds.
**0.22.0 disposition.** Retain the current default and defer a public constrained option.
On the interior fixture, all native fits matched the analytic optimum. At the outcome boundary,
changing measurement units changed whether the native fitter returned a result. At the
mediator boundary, two distinct direct and indirect decompositions gave identical fitted
moments and likelihood. The total slope remained identified. The [evaluation results](PLAN-S4b-between-variance-2026-11-29.md)
record the native refusals, the lavaan moment discrepancies and the unsupported intervals.
Reopening the option requires scale-invariant admissibility decisions and diagnostics for
which effects and uncertainty estimates a boundary fit can support.

### P4. Missing data (placeholder, 0.22.0, not authorized)
- Owned by `PLAN-FIML-statistical-admission-2026-11-01.md`. This plan **schedules a placeholder** that depends on that
  plan; it does **not** authorize FIML admission, which stays unauthorized (CLAUDE.md). 0.21.0 ships no FIML code.
- The comparison test treats a broadened FIML scope as a defect (`test-lavaan-comparison.R`, missing-data tests); if the
  placeholder is ever started, its first commit edits those tests with their planted defects.

## 3. Postponed (maintainer, 2026-11-24)

Fit indices (T2 and the scaled CFI/TLI/RMSEA of the old P1b), modification indices (T5) and the non-mediation SEM tasks
T1 (several modifiers on one term), T3 (fitted values, residuals) and T4 (standardized solution) are postponed, with
T0 (probes, row split), which only matters once one of them lands. They keep their content, oracles and planted defects
from `PLAN-lavaan-parity-2026-11-17.md` and are not scheduled in any release here. P1b is removed from the active plan
because it needs T2; MLR ships without scaled fit indices. A later plan picks them up and re-triages.

## 4. Release grouping

- **0.21.0:** P1a, P2(c). Flips: none to Supported; "Estimators other than ML" stays Partial (ML, MLR); the product row
  stays Partial with every refusal classed.
- **0.22.0:** Retain the native between-level variance default after the S4b evaluation. P2(b) closed with the existing global-test limitation. P3 weights and additional constraints are deferred. P4 remains an unauthorized placeholder.
- **Later (postponed, section 3):** T0 to T5 and scaled fit indices, the remaining P3 lifts.
- **Not planned here:** multiple groups, categorical outcomes (backlog B3), latent means (1.0).
- Each release follows `ADR-docs-release-pipeline` and the release-ordering policy (GitHub-only; CRAN hold #83).

## 5. Rules and stop rules

Rules from the 2026-11-17 plan stand: probe changes first; one commit edits the article row, its probe and the
exact-rows test; the seven-item admission checklist for any file in `tests/sim/risk-files.txt`; `test-api-freeze.R` and the
dependents contract; default rule (match lavaan, else classed refusal, keep results bit-identical).
Added stop rules for the priority group:
- P1a: the scaling factor needs an unplanned risk-file edit (see its precondition).
- P1a: the lavaan MLR oracle disagrees beyond 1e-5 after two implementer-QA loops.
- Any task: the full suite differs from `origin/dev` for a reason outside the task.

## 6. Order

0.21.0: P1a, then P2(c) (independent; either may go first). P2(b) is closed for 0.22.0. Section 2 records the P3 deferrals and P4 hold.

## 7. Decisions (grill 2026-11-24)

| # | Decision | Alternatives rejected |
|---|---|---|
| 1 | 0.21.0 is P1a plus P2(c) only | adding fit indices; two P3 lifts (each is another high-risk OpenBLAS-gated task) |
| 2 | P4 is a scheduled placeholder for 0.22.0, not authorized | keep Partial with no placeholder; start admission now |
| 3 | Fit indices, modification indices, T1, T3, T4 (and T0) postponed to a later plan; 0.22.0 is P2(b), then P3 | fit indices first (the earlier recommendation, overridden by the maintainer); P3 first |

The November 29 decisions in section 2 supersede the original P3 ordering. The two-level route remains experimental.

## 8. Ledger

| Date | Event |
|---|---|
| 2026-11-24 | refreshed for 0.21.0 after an adversarial review; four Partial rows prioritized; corrected a wrong claim that two-level constraints were refused (only nonlinear ones are) |
| 2026-11-25 | P2(c) done on feature/product-refusals-p2c (PR: not yet opened); product refusals and the model-test warning are classed, no number changes |
| 2026-11-25 | P1a done on feature/mlr-p1a (PR: not yet opened); `estimator = "MLR"` with the Yuan-Bentler scaled chi-square (`test = "yuan.bentler.mplus"`), ML bit-identical, `mlr` gate registered; docs, NEWS, model-sem MLR section |
| 2026-11-29 | Maintainer approved the 12-condition paired calibration design and reporting benchmark, deferred two-level weights and additional nonlinear constraints, and reserved study execution for a separate decision. |
| 2026-11-29 | Follow-up decision supersedes the study milestone: retain the product-model global-test limitation on analytic grounds, keep the reporting regression check, and reserve the 12-condition design for optional future research. |
| 2026-11-29 | Added S4b to 0.22.0 scope to evaluate changing the native between-level variance default, with a separate maintainer decision on adoption. |
