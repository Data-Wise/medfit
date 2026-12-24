# Spec: testing whether a level-2 variance is zero

**Date:** 2026-12-24 · **Status:** DECIDED 2026-12-24 ([grill ledger](GRILL-level2-zero-variance-2026-12-24.md)); code not started · **Base:** `origin/dev` at `6acad365`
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

| True variance | Clusters | Free vs `0*Y`, today | `lower(0)*Y` vs `0*Y`, today | `lower(0)*Y` vs `0*Y`, tolerance rule |
|---|---|---|---|---|
| 0 | 30 | 20% | 23/60 | 60/60 |
| 0 | 80 | 18% | 18/60 | 60/60 |
| .15 | 30 | 41% | 25/60 | 58/60 |
| .15 | 80 | 55% | 33/60 | 60/60 |

- The two missing pairs (30 clusters) are `Y ~~ 0*Y` fits that do not converge, before and after the change. Cause unknown.
- Multiplying Y by 10 changed which pairs were usable in 115 of 240 data sets today, and in none under the rule. The
  statistic then moved by at most 1.2e-8. S4b set this unit invariance as a condition for reopening.
- Wherever today's code returns a fit, the rule returned an identical objective and statistic (bit for bit), and the
  free fits had the same outcome in all 480 runs.
- With `lower(0)`, the statistic was 0 (below 1e-6) in 63% (30 clusters) and 58% (80) of the data sets with true variance 0.

Edge cases, 12 data sets each:

| Level-2 model | Today | Tolerance rule |
|---|---|---|
| `M ~~ 0*M`, no between direct path | 5 fit | 12 fit |
| `M ~~ 0*M` with `Y ~ bb*M + cb*X` | no convergence, 12 | same |
| `X ~~ 0*X` | no convergence, 12 | same |
| between-only `Z ~~ 0*Z` | refused, 12 | refused, 12 |
| `Y ~~ -0.01*Y` (planted) | refused, 12 | refused, 12 |

The two "no convergence" rows are not a tolerance problem. When M is an exact linear function of X between clusters, `bb`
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

Classify in units of each variable's observed total SD (divisor N), with the tolerances S4b proposed:

- **R1.** A level-2 variance is negative only when its standardized value is below -1e-8.
- **R2.** The between covariance is acceptable when its smallest standardized eigenvalue is at or above
  -1e-8 x max(1, largest absolute eigenvalue).
- **R3.** The within covariance and every cluster marginal covariance (between + within / n) stay strictly positive
  definite. This keeps the between-only `Z ~~ 0*Z` refusal without a special case.
- **R4.** `.sem_start_valid()` uses R2 for the between covariance. Today it rejects every start of such a model, so
  retries never run.
- **R5.** The ledger state stays `"admissible"`, so extraction, `AIC()`, `BIC()` and `anova()` need no change.

The prototype scaled by the implied total SD. The implementation uses the observed one and must repeat section 2.

## 5. Decisions

- **D1.** A negative estimate with no user bound stays an error. The message and the docs point to `Y ~~ lower(0)*Y`.
  A default floor at 0 was rejected: it contradicts N-2 and S4b, clamps silently, and turned a fixture with negative M
  and Y variances into "no start converged". Returning negatives with a warning contradicts Q8 and D-11.
- **D2.** The tolerance rule and a 50:50 mixture p-value ship in one PR.
- **D3.** When the conditions below hold, the mixture p-value replaces the ordinary one in the p-value column,
  `p_valid = TRUE`, no boundary warning is raised, and the printed table names the reference. Otherwise nothing changes.
- **D4.** One simulation gate, run on Hopper (UNM CARC) at the maintainer's request (section 6, item 6). The maintainer
  approves the exact job files before submission.
- **D5.** Target 0.26.0, with other work. The release needs its own approval.

**Assumed, not asked:** the "no start converged" error names an undefined slope as a likely cause when a zero variance
makes the information singular; no new condition class.

### When the mixture applies

All of these, else today's ordinary p-value, `p_valid = FALSE` and warning:

- **C1.** The full fit declared a lower bound of exactly 0 on the tested level-2 variance, whether or not it is active.
- **C2.** The restricted fit fixes that variance at 0, and this is the only difference (1 degree of freedom).
- **C3.** No other level-2 variance is below 1% of its implied total at the restricted fit (the existing near-zero rule),
  and no other bound or inequality is active in either fit.

A free full fit never qualifies, even when its estimate is positive.

**Value.** With statistic T, p = 0.5 x P(chi-square(1) > T) when the variance is above 0 in the full fit, and p = 1 when it
is at its bound (standardized value within 1e-8). The bound decides, not `T == 0`: T at the bound was as low as -1.6e-8
in section 2, and rounding just above 0 would otherwise give .5 instead of 1.

## 6. Acceptance

1. Section 2 repeats with the observed-SD scaling: same pairs usable at both scales, statistics within 1e-6.
2. Fits that succeed today are numerically identical.
3. **Oracle:** the O8 hand-built likelihood and OpenMx, not lavaan (lavaan stopped at a poorer optimum on seeds 3, 39, 40).
4. **Planted defects that must be caught:** the old `<= 0` check; an absolute instead of relative tolerance; a standardized
   variance of -1e-6; an indefinite between covariance with both variances at 0; the IG3 null with a spurious statistic.
5. `twolevel-mbco-size` and `twolevel-equal-size` baselines are expected not to move, because free negative variances still
   stop. This is a claim to verify, and those gates run only with the maintainer's go.
6. **Simulation gate** (full run on Hopper): true variance 0 at 30, 80 and 500 clusters, 20,000 data sets each (standard
   error about 0.15 points at 5%). Reuse the job pattern of the few-clusters study and commit the results with the package
   commit, R and BLAS versions. A small fixed-seed version stays as the local gate, so releases do not need Hopper. Rejection at the 5%
   level must not exceed 5% beyond simulation error, and must approach 5% at 500. It records failed fits. Planted defect:
   the halved p-value of a free fit, which the gate must reject.
7. Tests for each of C1 to C3 failing alone, for p = 1 at the bound, and for a full fit with an inactive bound.
8. NEWS states that this p-value is half its former value and that fits which used to stop now return.
9. Tier 2, the admission checklist (`R/sem-optim.R`, `R/sem-fit.R` are risk files), one independent review.

## 7. Out of scope

- The mediator indirect effect when the between split is undefined (S4b step 3).
- `inadmissible_null()` at `R/sem-outcomes.R:558` compares string records with `TRUE`, so its check is always true. Separate fix.
- Mixtures for two or more variances tested together.
- Few-cluster corrections and a parametric bootstrap for the variance test.
