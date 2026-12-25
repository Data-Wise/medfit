# Spec: testing whether a level-2 variance is zero

**Date:** 2026-12-24 · **Status:** DECIDED 2026-12-24 ([grill ledger](GRILL-level2-zero-variance-2026-12-24.md)); revised the same day after a Codex adversarial review (section 8); merged in #774; Hopper study passed ([results](../studies/zero-variance-size/README.md)) · **Base:** `origin/dev` at `6acad365`
**Reopens:** the option S4b deferred ([plan](../PLAN-S4b-between-variance-2026-11-29.md); disposition in
[PLAN-lavaan-parity-0.21.0](../PLAN-lavaan-parity-0.21.0-2026-11-24.md)). **Related:** N-2 in
[ADR-numerical-conventions](ADR-numerical-conventions-2026-12.md), K7/K8/D7 in
[#708 spec](SPEC-twolevel-comparisons-708-2026-12-18.md).

## 1. Problem

The documentation offers `anova()` for "is this level-2 variance zero?", with a restricted fit that has `Y ~~ 0*Y` at
level 2. Usually one of the two fits stops with `medfit_error_twolevel_inadmissible`. There are two separate causes.

1. **Rounding.** With the variance fixed at 0, the between covariance has one eigenvalue that is exactly 0 in theory.
   `.sem_admissibility_ml2()` requires it to be above 0, so the sign of a rounding error near 1e-17 decides whether the
   user gets a fit. The failure does not depend on the truth, and rescaling Y changes which data sets fail.
2. **A negative estimate in the free fit.** When the true variance is 0 the unconstrained estimate is often negative,
   which is an error by decision (S4a Q8, D-11, N-2).

`Y ~~ lower(0)*Y` is public syntax and avoids cause 2, but its boundary solutions hit cause 1.

## 2. Evidence

240 simulated data sets, 10 rows per cluster, 60 per row; the scripts were exploratory and are not a gate. "Pair" means
both fits returned, so `anova()` had a statistic.

| True variance | Clusters | Free vs `0*Y`, today | `lower(0)*Y` vs `0*Y`, today | `lower(0)*Y` vs `0*Y`, new rule |
|---|---|---|---|---|
| 0 | 30 | 20% | 23/60 | 60/60 |
| 0 | 80 | 18% | 18/60 | 60/60 |
| .15 | 30 | 41% | 25/60 | 58/60 |
| .15 | 80 | 55% | 33/60 | 60/60 |

- The two missing pairs (30 clusters) are `Y ~~ 0*Y` fits that do not converge, before and after the change. Cause unknown.
- Multiplying Y by 10 changed which pairs were usable in 115 of 240 data sets today, and in none under the new rule. The
  statistic then moved by at most 1.2e-8. S4b set this unit invariance as a condition for reopening.
- Wherever today's code returns a fit, the rule returned an identical objective and statistic (bit for bit), and the
  free fits had the same outcome in all 480 runs.
- With `lower(0)`, the statistic was 0 (below 1e-6) in 63% (30 clusters) and 58% (80) of the data sets with true variance 0.

Edge cases, 12 data sets each:

| Level-2 model | Today | New rule |
|---|---|---|
| `M ~~ 0*M`, no between direct path | 5 fit | 12 fit |
| `M ~~ 0*M` with `Y ~ bb*M + cb*X` | no convergence, 12 | same |
| `X ~~ 0*X` | no convergence, 12 | same |
| between-only `Z ~~ 0*Z` | refused, 12 | refused, 12 |
| `Y ~~ -0.01*Y` (planted) | refused, 12 | refused, 12 |

The two "no convergence" rows are not a rounding problem. When M is an exact linear function of X between clusters, `bb`
and `cb` cannot be told apart; when X has no between variance, its between slopes are undefined. So the cause is the
model, not the variable's role.

**Size at the 5% level, true variance 0, 1,000 data sets per cell (exploratory):**

| Full fit and reference | 30 clusters | 80 clusters |
|---|---|---|
| Free variance, chi-square(1) | 9.9% | 7.1% |
| `lower(0)`, chi-square(1) | 0.8% | 1.1% |
| `lower(0)`, 50:50 mixture | 1.4% | 2.1% |

These statistics came from the raw likelihoods; the `lower(0)` rows truncate the free statistic at 0 rather than refit.
Every reference is off at these sizes. The mixture is conservative, not calibrated.

## 3. Literature and other software

- The two valid pairings are: variance free to go negative with chi-square(1), or variance held at 0 or above with the
  50:50 mixture of chi-square(0) and chi-square(1) (Self & Liang 1987; Stram & Lee 1994; Savalei & Kolenikov 2008).
  Halving the p-value of a free fit is wrong: size .108 in our check with 5,000 clusters.
- The mixture holds for one tested variance with no other parameter at or near its boundary (Self & Liang 1987; Wu & Neale 2013).
- A zero level-2 residual variance is an ordinary model, not an error (Jak, Jorgensen & Rosseel 2021).

| Software | Variance fixed at 0 | Negative estimate | Automatic mixture p-value |
|---|---|---|---|
| lavaan 0.7.3 | accepted silently | returned with a warning | no |
| OpenMx 2.22.11 | accepted silently | returned silently | no |
| lme4 2.1.0 | returned with a message | cannot occur | no |
| Mplus (manual) | held at a small positive floor | cannot occur (floor .0001) | no |
| Stata `mixed` (manual) | refit without the term | cannot occur | yes, one component |

## 4. The rule (assumed unless vetoed)

Between covariance = (I - A)^-1 S (I - A)^-T, so it is positive semidefinite exactly when the level-2 residual matrix S is.
S holds a variance fixed at 0 as an exact 0, so testing S removes the rounding problem without any tolerance.

- **R1.** Any negative diagonal of S is refused, free or fixed, however small. D1 stays exact.
- **R2.** A variable with a zero diagonal must have only zero covariances in S.
- **R3.** The rest of S, as a correlation matrix, has all eigenvalues above 0.
- **R4.** The within covariance and the marginal covariance (between + within / n) for every distinct cluster size stay
  strictly positive definite, as today.
- **R5.** `.sem_start_valid()` uses R1 to R4. Today it rejects every fallback and perturbed start of such a model; only the
  first start runs.
- **R6.** The ledger state stays `"admissible"`. That exposes these fits to extraction, `AIC()`, `BIC()`, `anova()`,
  `mbco_sem()` and `twolevel_equal_indirect()`, so each consumer needs a test (section 6, item 5).

An earlier draft put a 1e-8 tolerance on the between covariance. It accepts a variable with variance 0 and covariance 1e-5
with a unit-variance variable (smallest eigenvalue about -1e-10), which is impossible. R1 to R3 refuse it. Section 2's
"new rule" results were rerun with R1 to R3 and are the same: 476 of 480 pairs, and bit-identical fits where today's code
returns one. That prototype did not include the R4 check on starts.

## 5. Decisions

- **D1.** A negative estimate with no user bound stays an error. The message and the docs point to `Y ~~ lower(0)*Y`.
  A default floor at 0 was rejected: it contradicts N-2 and S4b, clamps silently, and turned a fixture with negative M
  and Y variances into "no start converged". Returning negatives with a warning contradicts Q8 and D-11.
- **D2.** The rule in section 4 and a 50:50 mixture p-value ship in one PR.
- **D3.** When the conditions below hold, the mixture p-value replaces the ordinary one in the p-value column,
  `p_valid = TRUE`, no boundary warning is raised, and the printed table names the reference. Otherwise nothing changes.
- **D4.** One simulation gate, run on Hopper (UNM CARC) at the maintainer's request (section 6, item 6). The maintainer
  approves the exact job files before submission.
- **D5.** Target 0.26.0, with other work. The release needs its own approval.

**Assumed, not asked:** the "no start converged" error names an undefined slope as a likely cause when a zero variance
makes the information singular; no new condition class.

### When the mixture applies

All of these, else today's ordinary p-value, `p_valid = FALSE` and warning:

- **C1.** The full fit declares a lower bound of exactly 0 and no upper bound on the tested level-2 variance, active or not.
  The variance is free there with its own coefficient (no shared label, constraint or product).
- **C2.** The restricted fit fixes it at a literal 0, and the two completed model tables are otherwise identical, row by
  row: rows, shared parameters, fixed values and bounds. Neither fit has a constraint row (a `:=` row is not one; a single-label bound such as
  `v > 0` is stored as a bound and is fine). This is a new check, stricter than nesting with 1 df.
- **C3.** The tested variance has no level-2 residual covariance in either completed model. With a free one, a zero
  variance also forces the covariance to 0, and the reference becomes a mixture of chi-square(1) and chi-square(2).
- **C4.** The tested variable is an observed level-2 outcome that predicts nothing at level 2, a path fixed at 0 aside (Y in the 1-1-1 model). A zero
  variance for X or M can leave slopes undefined; those tests keep today's p-value and warning.
- **C5.** No other level-2 variance, estimated or fixed, is below 1% of its implied total in either
  fit, the remaining residual correlation matrix has no eigenvalue below .01, and no other bound or inequality is active.
- **C6.** Both fits pass the usual convergence and Hessian checks in a table of exactly two models.

A free full fit never qualifies, even when its estimate is positive. Unequal cluster sizes do qualify.

**Value.** With statistic T, p = 0.5 x P(chi-square(1) > T), and p = 1 at T = 0. T counts as 0 only when the full fit is at
its bound **and** |T| is at most 1e-6 (section 2 gave -1.6e-8). At the bound with a larger |T|, the two fits disagree about
the same model: report `p_valid = FALSE` with a warning.

**Meaning of valid.** `p_valid = TRUE` means the reference distribution is the right large-sample one, not that the size is
exact with few clusters. The help page and the printed note say so.

## 6. Acceptance

1. Section 2 repeats on the finished code: same usable pairs at both scales, statistics within 1e-6.
2. Fits that succeed today are numerically identical.
3. **Oracle for the statistic at the boundary:** OpenMx with `lbound = 0`, absolute gap in the statistic below 1e-5. The O8 optimizer
   cannot be used at 0, because it works with log variances; the O8 likelihood can be evaluated there. Not lavaan, which
   stopped at a poorer optimum on seeds 3, 39 and 40.
4. **Must be refused:** variance -5e-9 (free and fixed); zero variance with a covariance of 1e-5; an indefinite S with
   positive diagonals; both variances 0 with a nonzero covariance. The old `<= 0` check is the planted defect for item 1.
5. **Consumers:** one test each for extraction, `AIC()`/`BIC()`, `mbco_sem()` and `twolevel_equal_indirect()` on a
   newly accepted fit, including the IG3 null with the spurious statistic. The `twolevel-mbco-size` and
   `twolevel-equal-size` gates are rerun, with the maintainer's approval.
6. **Mixture:** one test for each of C1 to C6 failing alone (shared label, literal 5e-9, changed inactive bound, free residual
   covariance, tested M, other near-zero variance, three-model table), one with an inactive bound, one with unequal
   clusters, p = 1 at the bound, and a deterministic refusal to halve the p-value of a free fit.
7. **Simulation** (section 6.1).
8. NEWS: for a positive statistic the p-value is half its former value; fits that used to stop now return. Help, syntax,
   comparison and two-level pages updated.
9. Tier 2, the admission checklist (`R/sem-optim.R`, `R/sem-fit.R` are risk files), one independent review.

### 6.1 Simulation on Hopper

- **Data:** the section 2 model (10 rows per cluster, true Y variance 0). Actual `lower(0)` and `0*` refits, not truncation.
- **Cells:** 30, 80, 500 and 2,000 clusters, 20,000 data sets each, seeds split by shard, package commit and versions pinned.
- **Denominator:** all data sets. A failed or ineligible pair counts as a failure, reported separately; more than 1% fails the cell.
- **Pass:** in every cell the rejection rate at 5% is at most 5.46% (5% plus three simulation standard errors); at 2,000
  clusters it is also at least 3.5%.
- **Why 2,000:** maximum likelihood underestimates the variance, and the bias fades only like 1 / sqrt(clusters).
  Extrapolating section 2 roughly predicts 1.1%, 2.1%, 3.6% and 4.3%. The earlier criterion, "approach 5% at 500", would have
  failed a correct implementation. Extending to 2,000 needs a runtime check first.
- **Planted defect:** the halved p-value of the raw free fit, negative estimates included, must exceed 5.5% at 80 clusters.
- **Local check:** the same driver with a small fixed-seed batch. It tests that the driver and the formula still agree; it
  makes no claim about size.
- **Approval:** the maintainer sees the exact job files before submission.

## 7. Out of scope

- The mediator indirect effect when the between split is undefined (S4b step 3).
- `inadmissible_null()` at `R/sem-outcomes.R:558` compares string records with `TRUE`, so its check is always true. Separate fix.
- Mixtures for two or more variances tested together.
- Few-cluster corrections and a parametric bootstrap for the variance test.

## 8. Codex review, 2026-12-24 (verdict FIX FIRST, 7 findings)

| # | Finding | Outcome |
|---|---|---|
| 1 | A free residual covariance breaks the 50:50 reference | Accepted: C3 |
| 2 | Undefined slopes and hidden boundaries | Accepted: C4, C5 |
| 3 | The tolerance admits impossible covariances and tiny negatives | Accepted: rule replaced (R1 to R3), checked by prototype |
| 4 | Nesting with 1 df is too loose | Accepted: C2 compares whole tables |
| 5 | A variance cutoff can give p = 1 to a positive statistic; "valid" needs defining | Accepted: value rule, meaning of valid |
| 6 | Start validity and downstream consumers | Accepted: R4 to R6, item 5. No scale has to be passed, because R1 to R3 have no units |
| 7 | Simulation has no pass rule; O8 cannot optimize at 0 | Accepted: section 6.1, item 3 |

No finding changes D1 to D5. C4 narrows which tests get the mixture.
