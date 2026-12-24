---
decisions:
  - {id: N-1, title: "Products, ratios and determinants of quantities that can over- or underflow are computed and compared on the log scale", status: proposed, date: 2026-12-15}
  - {id: N-2, title: "Variance and boundary parameters get a floor in the variable's natural unit, never in absolute units, and an active floor is reported", status: proposed, date: 2026-12-15}
  - {id: N-3, title: "A threshold on a scale-dependent quantity is relative to that quantity's own scale; a solver status code is not a certificate", status: proposed, date: 2026-12-15}
  - {id: N-4, title: "No result may depend on extended-precision accumulation; location-invariant quantities are formed in centered coordinates", status: proposed, date: 2026-12-15}
  - {id: N-5, title: "Counts are checked for overflow before each multiply, typed by size, and labeled approximate above 2^53", status: proposed, date: 2026-12-15}
  - {id: N-6, title: "A seed gives the same result for any ncores: random indices are drawn in the parent process, or each task is seeded from its own id, never per worker", status: proposed, date: 2026-12-15}
  - {id: N-7, title: "Every tolerance is derived from the measured error of the reference, fixed before the comparison, and bracketed by a planted defect", status: proposed, date: 2026-12-15}
  - {id: N-8, title: "A numerical gate is valid for the BLAS it ran on, which a name does not identify: unknown or mismatched backends fail the gate; the release protocol is an open decision; noLD and MKL are named gaps", status: proposed, date: 2026-12-15}
  - {id: N-9, title: "Frozen optimizer fixtures are pinned at 1e-6 and record their platform; bit identity is checked locally only", status: proposed, date: 2026-12-15}
  - {id: N-10, title: "No result depends on locale collation; a test that changes the locale must prove the change took effect", status: proposed, date: 2026-12-15}
  - {id: N-11, title: "A statistic computed through cancellation is refused or returned as NA below a documented cutoff, never returned as roundoff", status: proposed, date: 2026-12-15}
---

# ADR: numerical conventions

Status: PROPOSED, 2026-12-15 (draft for maintainer review; no R code, test or CI change; the one `CLAUDE.md` pointer line was
added after approval). Revised 2026-12-15 after a Codex review whose findings were each re-run (see "Review record"). Requested by the rforge session after a read-only review of medfit's numerics practice.

## Context

medfit already has strong numerical machinery at the CI stage: independent oracles, planted defects, the OpenBLAS runner,
the seven-item risk-tier checklist (`CLAUDE.md`, "Optimizer quality control") and the two-level tolerance rules TL-1 to TL-7
(`ADR-twolevel-oracle-tolerances-2026-11-18.md`). What it lacks is one cross-cutting rulebook at the method and spec stage.
The numerical findings below were each a design-time choice that surfaced late, in a gate, on a particular runner, or on CRAN:

| Finding | Where it surfaced | Decision |
|---|---|---|
| #213: constrained fits stepped to a negative variance | simulation gate | N-2 |
| #238, #276: floor fixture (R-squared of 1 - 1e-6) rejected its correct optimum on the reference BLAS (#238; macOS and Linux with OpenBLAS passed), then kept a wrong-branch optimum on the CI runner (#276; consistent with OpenBLAS) | `gates` workflow | N-3, N-8 |
| 64-branch cap: product counts above 2^53 are approximate, `Inf` on overflow | review | N-5 |
| #247, #251: bootstrap resamples depended on `ncores` | review | N-6 |
| #594, #595: locale-collation test failed on three CRAN macOS flavors | CRAN | N-10 |
| Scaled statistics lose accuracy at mean/SD above about 1e5; MLMV and MLMVS return `NA` from a trace ratio near 1e-8 | measured, documented in NEWS | N-4, N-11 |

This ADR does not restate TL-1 to TL-7. N-7 and N-9 generalize them to every oracle and fixture in medfit, and TL-1 to TL-7
stay in force for the two-level oracles. A change to a rule here is a new decision in this file with `supersedes:`, not an
edit to a test.

## How to read each decision

Each decision gives: the **rule**; the **evidence** (a medfit finding id, or "none: convention" where no incident backs it);
a **detection recipe**; the **planted defect** that must fail it; the **owner** (the first stage that must apply it: method,
spec, implementation, review or CI); and the **scope**: *MediationVerse* (probmed, RMediation, medsim also adopt it) or
*medfit only*. "Exists" names a check already in the tree; "to add" names one this ADR calls for but does not write.

## Decisions

**N-1. Log scale.** Scope: MediationVerse. Owner: method.

- Rule: a product, ratio or likelihood factor over many terms, or over terms that span many orders of magnitude, is formed as
  a sum of logs, and a comparison between two such quantities is made on the log scale with a margin that scales with
  `max(1, |log value|)`. A log determinant comes from a Cholesky factor (`2 * sum(log(diag(ch)))`), never from `det()`.
  Write `log1p` and `expm1` where an argument is near zero.
- Evidence: the rule rests on the standard numerics literature (for example the `log1mexp` note in Rmpfr and SciPy's
  `logsumexp`); the medfit finding behind the margin is Data-Wise/medfit#667 (below). Code already follows it:
  `.sem_logdet()` in `R/sem-ml.R`, the log-scale feasibility test with margin
  `16 * .Machine$double.eps * max(1, abs(log_ratio), lg)` in `R/sem-nonzero.R` (`lg`: the finite `abs()` of the bound
  logs, since #667), `log1p` in `R/sem-fiml.R`.
- Detection: review checklist line: in a diff that touches `R/`, grep for `det(` and for `prod(`, and read every hit over
  probabilities, counts or likelihood terms. Exists: the extreme-scale fixture `tests/testthat/test-sem-ml-log-scale.R`
  (it guards the #667 fix and the rule; a raw product or a margin that ignores `lg` fails it).
- Planted defect: replace the log-sum in the branch feasibility test with the raw product, or `.sem_logdet()` with
  `log(det(m))`; the extreme-scale fixture must fail (verified 2026-12-15 on three variants, see the PR). A two-factor
  product that underflows to 0 or overflows to `Inf` does not by itself change a decision, because rounding to nearest is
  monotone, so "factors near 1e-200" alone cannot fail a raw product. The cases found so far that do: a product that
  rounds onto the subnormal ratio `2^-1074`, a product that rounds up to `Inf` within roundoff of `.Machine$double.xmax`,
  and boxes within a few `eps` of the ratio (the margin tests). This is a list of cases found, not a complete one.
- Verified 2026-12-15: the fixture also fails under nine changes to the margin in `.sem_sign_bounds()` (0, x100, x0.01,
  x0.5, x2, a fixed 1e-3, no `|log_ratio|` scaling, no `max(1, .)`, `max(10, .)`), under hardcoded indices, no sign
  clipping, swapped returned bounds, corrupted returned signs, `lb >= ub`, and a pivoted `chol()` in `.sem_logdet()`; the
  version before this revision passed under hardcoded indices, no sign clipping, swapped returned bounds and corrupted
  returned signs. The margin is pinned to within
  a factor of about 1.5 to 2 on each side, not exactly. Not killed: `<=` for `<` in the two margin comparisons and `<`
  for `<=` in the zero-bound tests (an exact tie on a continuum, or the same answer through `log(0)`), which are
  equivalent in practice. Each decision was also checked against a one-ulp change of any single log.
- Fixed in Data-Wise/medfit#667 (development version after 0.24.2): the former margin `16 * eps * max(1, |log_ratio|)` did not scale with the size of
  the individual logs. For the point box `c(2^k, r * 2^-k)`, whose product is exactly the ratio `r`,
  `.sem_sign_bounds()` proved the feasible branch empty at some `k`: ratio 7 from `k = 95` (and at every `k` from 184 to
  300), ratio 1.5 from `k = 48` (factors about 5.3e28 apart), ratio 3 from `k = 51`, ratio 1 never up to 300, because
  `sum(log(lo))` cancels two logs of size `0.69 * k`. The onset was not monotone in `k`. The margin is now
  `16 * eps * max(1, |log_ratio|, lg)`, `lg` the `abs()` of `log(lo)` and `log(hi)` taken over the finite logs only; the
  same formula without the finite filter is infinite whenever a bound is 0 or `Inf` and fails 7 expectations of the
  fixture. The fixture asserts every scale unconditionally. With `S = max(1, |log_ratio|, lg)` the screen error is at
  most `E = 7 * eps * S` (three log errors, the endpoint sum, the shifted threshold) and the margin `M = 16 * eps * S`: a
  feasible box is never pruned (`M >= E`), a box infeasible by more than `M + E` (`23 * eps * S`, about 3.5e-12 in log
  scale at `k = 1000`) is always pruned, and between the two either may happen; a kept box goes to the solver. A fixture
  case pins `lg` from both sides (gaps of `0.5 M` kept, `1.5 M` pruned, `|log(bound)|` up to 693).

**N-2. Variance and boundary floors.** Scope: the principle is MediationVerse; the numbers are medfit only. Owner: method,
then spec.

- Rule: a parameter that must stay positive gets a lower bound expressed in the variable's natural unit (its variance), so
  the bound does not move with the data scale. The current value is `1e-4` times the natural unit for variances in a
  nonlinear row. An active floor is reported by a warning and pinned in the covariance, never left as a free direction. A
  solution that is inadmissible without a floor (a negative level-2 variance) is an error, not a clamped value.
- Evidence: #213 (stepped to a negative variance, or a wrong sign branch with a likelihood-ratio statistic of 1459 where 0 is
  right); NEWS 0.11.0, and the active-floor covariance note under the nonlinear constraints entry.
- Detection: exists: `tests/sim/oracle213.R` and `oracle213-floor-check.R` with variances from 1e-3 to 1e3 and the profile
  likelihood oracle `tests/sim/sem-nonlinear-profile-gate.R`. The pinned covariance of an active floor is exercised by
  `tests/testthat/test-sem-d4-covariance.R` ("an active solver variance floor is pinned in the covariance at extreme
  scales"), not by the profile gate; the gate checks the floor contract (warning, active bound, floor value).
- Planted defect: a floor in absolute units (fixed `1e-4`); the extreme-scale floor fixture must fail it (the profile gate
  has the `absfloor`, `nofloor` and `halffloor` switches). The `mutants` column of `tests/sim/gates.csv` is where the
  switch lives.
- Gap (verified 2026-12-15), fixed by PR #695 (issue #685): the "at the solver floor" warning fired for any active bound on
  a variable that has a floor, not for the floor alone (`.sem_optimize()` intersected the floored ids with
  `fit$active`, which is `at_lb | at_ub`, `R/sem-constraints.R:378-380, 421`). A user upper bound (`Vm < 0.5 * vm`) and a
  user lower bound above the floor (`Vm > 1.5 * vm`) each produced "variance Vm is at the solver floor (1e-04 x its
  natural unit)" on a nonlinear-constraint fit. Since #695 the message says "solver floor" only for a variance active
  at a lower bound that is the floor; a user upper bound, or a user lower bound at least as strict as the floor, gets
  its own "is at the user's upper bound" or "lower bound" warning (a fit with both kinds warns once for each; a user
  upper bound inside the window just above the floor names both, so the floor is never dropped; a variance within the
  window of both user bounds is reported once, at the nearer one, the upper one on a tie). Estimates, SEs,
  log-likelihood and status are unchanged. Scope, unchanged from before: both warnings cover only the free variances
  in a nonlinear row that the solver floors (`.sem_floor_ids()`: the floor, 1e-4 x the natural unit, is below the
  variance's upper bound); a variance whose upper bound is at or below the floor is not floored and gives no warning
  even when active at that bound. An active user bound elsewhere, or on a path, is likewise silent and is reported
  only in `diagnostics$active_bounds` (printed as "Active bounds" by the SEMFit summary method). Widening the warning
  is a separate decision.

**N-3. Relative thresholds; status is not a certificate.** Scope: medfit only (the acceptance gate), principle
MediationVerse. Owner: implementation, checked in review.

- Rule: a threshold on a scale-dependent quantity (a gradient, a multiplier slope, a residual) is a fraction of that
  quantity's own scale, with an absolute floor only to stop it reaching zero. A solver's status code never accepts a solution
  on its own: -4 (the roundoff-limited stop) is on the allowlist `{1, 3, 4, -4}` (`.sem_ok_status`), and a start with one of
  those codes is accepted only when feasibility, stationarity and curvature pass. A status off the allowlist is still
  rejected on its own, before those checks run (`R/sem-optim.R:207-210`, `R/sem-constraints.R:408-411`; verified
  2026-12-15: a converged optimum with its status forced to 5 is refused with "no start converged"). That is a
  conservative choice, not a defect; whether to relax it is the maintainer's call.
- Evidence: #238, NEWS 0.12.0 (fixed `1e-12` slope floor rejected a correct fit: slope 2e-12 against a gradient of norm 1e4; now `1e-10`
  of the natural-unit gradient norm, never below `1e-12`); #276, NEWS 0.13.0 (on the CI runner every correct-basin start ended with status -4, leaving a
  wrong-branch optimum with a likelihood ratio about 2700 too high).
- Detection: partial. Direct: `tests/testthat/test-sem-constraints.R:796-812` checks that a slope of 1.8e-12 at gradient norm
  1e4 is roundoff (#238), and the restoration gate (`tests/sim/sem-restoration-gate.R:125-129, 215-218`) requires a legitimate
  status -4 restoration to be accepted (both read, not mutated). The #213 floor fixture (`sem-nonlinear-profile-gate.R`)
  reproduces the historical failures only when the fit lands on the wrong start: a refused row is an allowed outcome of that
  fixture (lines 135-142), so the historical failure is not guaranteed to be reproduced by it.
- Planted defect: restore the fixed `1e-12` slope floor (the direct test above should fail; not run); remove `-4` from
  `.sem_ok_status` (the restoration gate should fail; not run).

**N-4. Accumulators and centering.** Scope: MediationVerse. Owner: method, then implementation.

- Rule: no reported number may depend on extended-precision accumulation. R's `sum()` and `mean()` accumulate in
  `long double` on platforms that have it and in `double` on a `noLD` build, so the last bits of any sum-like quantity may differ
  by platform. No universal bound is claimed: a tolerance on a sum-like quantity is derived from the problem's conditioning and
  a measured cross-platform error, as N-7 requires. A quantity that is invariant to location is formed in centered
  coordinates from end to end: moments from centered data, and information, Jacobians and the products and traces built
  from them in centered parameter coordinates (`.sem_center_map()`). A piece that is accurate in centered coordinates
  loses about `eps * k^2` (k = mean/SD) when it is mapped back to raw parameter units and combined there with another
  raw-unit piece (see the stage table below).
- Evidence: NEWS 0.23.0 documents the loss (scaled statistics of `"MLM"` change by a relative `1e-6` at a mean of `1e5`
  times the SD, `6e-5` at `1e6` and `2e-3` at `1e7`; `"MLMV"` and `"MLMVS"` return `NA` from about `1e4`) but gives the wrong
  mechanism, "fourth moments from raw data": `.sem_mlm_gamma()` centers before its products. The stage-by-stage
  localization is the table below. The robust SEs of `"MLM"` drift as well, which NEWS does not say: 1e-5
  (`fixed_x = TRUE`) and 2e-4 (`FALSE`) at 1e6, 0.18 and 2e-2 at 1e7 (the slopes' SEs). Plain ML does not (slopes 5e-12, the
  slopes' SEs 4e-11, chi-square 1e-10 at 1e6). Centered coordinates for intercepts: GRILL G9 (`R/sem-ml.R`). **Not grounded:** the `noLD`
  platform dependence itself: no medfit finding, and CRAN's `noLD` flavor has not been run against medfit.
- Stage by stage (R 4.6.2, 2026-12-15; an over-identified chain model, n = 300, skewed errors, `"MLM"`, `fixed_x = FALSE`,
  every variable shifted by k SD). Each entry is the relative deviation from the same quantity on the unshifted data, taken
  after mapping to the centered coordinates phi (`theta = T phi + c0`) where the quantity is not invariant in raw units. The
  pieces are those `.sem_mlm_record()` uses: Gamma, W, the raw Jacobian D, the model covariance V (the stored
  `model_fit@vcov`, formed from the information built and inverted in phi by `R/sem-se.R:36-69` and mapped back as
  `T V_phi T'`), and the meat `n D'W Gamma W D` in raw units.

| Stage | k = 1e3 | 1e5 | 1e6 | 1e7 |
|---|---|---|---|---|
| Gamma (`.sem_mlm_gamma()`) | 5e-13 | 8e-12 | 2e-10 | 5e-9 |
| W | 9e-15 | 3e-13 | 2e-11 | 5e-11 |
| D, raw, mapped to phi | 5e-13 | 3e-11 | 2e-10 | 2e-9 |
| **V, as stored (mapped back from phi), mapped to phi again** | 2e-11 | 5e-7 | 1e-5 | 4e-3 |
| **meat, raw, mapped to phi** | 2e-10 | 3e-6 | 3e-4 | 2e-2 |
| `tr(V meat)`, as shipped | 2e-11 | 9e-8 | 2e-5 | 9e-4 |
| the same with the stored entries summed in 200-bit arithmetic (Rmpfr) | 1e-11 | 1e-7 | 3e-5 | 1e-3 |
| `tr(V meat)` entirely in phi, D built directly with `.sem_dmu(ctr =)` (a diagnostic, not shipped) | 3e-13 | 6e-12 | 4e-11 | 2e-9 |
| `tr(U Gamma) = tr(W Gamma) - tr(V meat)`, as shipped | 2e-10 | 8e-7 | 2e-4 | 8e-3 |
| largest absolute term of the sum, `V_ij * meat_ij`, in raw units (`tr(V meat)` is 11) | 1e6 | 1e10 | 1e12 | 1e14 |

Reading: Gamma, W and D are accurate (at most 5e-9 at k = 1e7). The first stage that deviates is the pair V and meat in raw
parameter units, with a loss that scales as `eps * k^2` (about 1e-10 at 1e3, 1e-6 at 1e5, 1e-4 at 1e6, 1e-2 at 1e7). Their
entries are about `k^2` times the result, so the trace cancels from terms near 1e12 at k = 1e6 to a value near 10. Summing
the stored entries in 200-bit arithmetic does not recover accuracy (3e-5 against 2e-5 at k = 1e6), so higher-precision
summation is not a remedy. That does not rule out a material contribution from the summation itself: for `"MLMV"` (below),
exact arithmetic on the same stored inputs moves the result as far as the double arithmetic does, in the other direction. The
same `tr(V meat)` built in phi from the start is accurate to 4e-11 at k = 1e6 (the table row; it is not `tr(U Gamma)`). The
shipped information is built and inverted in phi, so the raw `rcond(D'WD)` (7e-13 at k = 1e3, 7e-25 at 1e6, 6e-29 at 1e7) is a
diagnostic only: that matrix is not inverted in raw units. I cannot separate, from this experiment, how much of the error in
V comes from the map back (`T V_phi T'`) and how much from the information itself; the evidence supports "raw-unit V and
meat", not either alone.

`"MLMV"` and `"MLMVS"` form `U Gamma` directly (`R/sem-mlr.R:624-628`, `732-736`) and do not use the explicit meat, so the
table does not describe them. Tested for the `"MLMV"` expression only, on the same model (the MLMVS lines are identical; not
run separately): the effective-df excess `t1^2 / (t2 * df) - 1` is 3e-8 at k = 1e4 (the `df_excess` cutoff is 1e-8), 2e-6 at
1e5 and 4e-4 at 1e6 as shipped; -3e-8, 2e-6 and -1e-4 with the same stored inputs in 256-bit arithmetic; and 4e-15, -2e-15 and
1e-15 when `U Gamma` is built in phi from the start (`t1` then equals the unshifted value to nine digits). So for `"MLMV"` the
`NA` from about k = 1e4 is the `df_excess` guard firing, the error is removed by building in centered coordinates, and the
double arithmetic and the stored inputs each contribute errors of the same size (`t1` at k = 1e4: 1.246918463 as shipped,
1.246918425 with the stored inputs in 256-bit arithmetic, 1.246918444 unshifted). The table is for the explicit-meat `"MLM"`
expression and the MLMV paragraph for its own expression, both on this one chain model; neither is shown to be the same error
as the other, and nothing is claimed for other models. The guard's reason for
`"MLMVS"` was not checked. One model, one seed, a few shifts: the `k^2` scaling is read from these points, not proved.

- Detection: exists in part: `test-sem-mean-scale.R` fits at mean/SD from 0 to 1e5 against an OLS oracle; the MLM and MLMV QA
  files shift every variable by an additive 1000 (`test-sem-mlm-qa.R:206`, `test-sem-mlmv-qa.R:247`; mean/SD about 1e3 for
  SD-1 data) at `1e-6` for the statistic and `1e-7` for the SEs. No test pins the documented loss at mean/SD 1e5 to 1e7,
  so a worsening would go unseen. To add (plan C2): a metamorphic test on plain ML fits that shifts every variable by k SD
  up to `1e6` and requires the same slopes, the SEs of the non-intercept parameters and the chi-square (intercepts and their
  SEs move with the shift; `test-sem-mlm-qa.R:208` already drops the `~1` rows). It must not ask for the same scaled
  statistics or robust SEs of the MLM family, which drift. A run on a `noLD` flavor through `rhub` (see N-8).
- Planted defect, plain ML (does not depend on the MLM mechanism): disable the centered coordinates (`.sem_shift_ok()`
  returning `FALSE` and `.sem_center_map()` returning `NULL`); plain ML fits at k = 1e5, 1e6 and 1e7 then stop with "no
  start converged ... Hessian is nearly singular" (verified 2026-12-15), so the shifted-mean test fails. No planted defect is
  available for the MLM family, so any bound on its drift is provisional and does not meet N-7's bracket (a clean error below
  it, a defect above it): for example `tr(U Gamma)` within 1e-5 at k = 1e5 (the clean error is 8e-7, a margin of 12; a bound of
  1e-6 would leave 1.2). It would catch a worse path and pass a better one; it becomes a tolerance only when a defect that
  moves `tr(U Gamma)` by more than the bound at k = 1e5 is found. Forming the fourth moments from raw data is not a
  usable defect: by argument (not run) it changes the unshifted result too.
- Gap (candidate, not filed), on the one chain model tested: the `"MLM"` statistic loses accuracy where V and meat are formed
  and combined in raw units, the `"MLMV"` expression's error disappears when it is built in centered coordinates, and the
  robust SEs of `"MLM"` drift. Whether other models behave the same, and where to repair it (the map back, the raw meat, or the
  trace), is not settled. NEWS 0.23.0's mechanism sentence ("fourth moments from raw data") is wrong for `.sem_mlm_gamma()`
  (docs fix, NEWS not edited here).

**N-5. Counts and overflow.** Scope: medfit only. Owner: implementation.

- Rule: a count formed as a product is checked against `.Machine$double.xmax` before each multiply, returned as an integer up
  to `.Machine$integer.max`, as a double above it and as `Inf` on overflow; a double count above 2^53 is labeled
  approximate where it is printed in a refusal message; the decision to refuse is taken from the raw count before anything is
  allocated. The stored count is a plain number with no label (`R/sem-outcomes.R:35-39, 55-60`); labeling stored values is
  not provided by the code and `test-sem-branch-map.R:87-105` accepts that, so a stored label is not part of this rule.
- Evidence: NEWS 0.14.1, the 64-branch cap (`.sem_raw_count()` and `.sem_raw_count_text()` in `R/sem-outcomes.R`).
- Detection: partial: `test-sem-branch-map.R` covers counts of 65 to 2^31, `2^40`, `2^60`, the 2^53 text boundary and an overflow
  to `Inf` (2,000 factors).
- Planted defect: replacing the checked loop with `prod()` survives `test-sem-branch-map.R` (9 tests, 211 passes, 0 failures;
  observed 2026-12-15 on arm64 macOS with `NOT_CRAN=true`). That is not an equivalence in general: `prod()` accumulates in
  long double on platforms that have one and the loop accumulates in double, so above 2^53 the stored double can differ. For
  3^36 = 150094635296999121 the loop gives 150094635296999104 and a single correctly rounded power gives
  150094635296999136; `prod(rep(3, 36))` equals the loop on this machine, where long double is double, and would be expected to
  equal the single rounding where it is 80-bit (inferred, not run). The refuse decision agrees either way, so no
  decision-level test separates them. Defects that change the output and fail that file: dropping the "approximately" label
  above 2^53 (4 failures); returning `as.integer()` of the count above `.Machine$integer.max` (9 failures, 1 error).
  Allocating the grid before the cap check was not run.

**N-6. RNG streams and `ncores`.** Scope: the invariance (a seed gives the same result for any `ncores`) is MediationVerse; the
mechanism and the restore rule are medfit's. Owner: spec, then implementation.

- Rule: a fixed `seed` gives the same result for any `ncores` and for a sequential run. Either every random index or draw
  is generated in the calling process, in a fixed order, before work is spread over cores, and workers run deterministic
  code (medfit's bootstrap routes); or each task's seed is derived from its own id, so no stream depends on the worker
  (medsim's `medsim_run()` per its own comment in `R/parallel.R`: `.medsim_det_seed(scenario, rep_id)`; `runner.R` was not read). A per-worker stream is not acceptable (see the
  verification below). `mc.set.seed = FALSE` belongs on every `mclapply()` over a user function: `R/bootstrap-fiml.R`
  and, since #686, the three calls in `R/bootstrap.R` (parametric, nonparametric, cluster) pass it. Deterministic workers
  were unaffected (every route passed at `ncores` 1, 2 and 4: 27 expectations, 0 failures, run 2026-12-15). For a user
  `statistic_fn` that draws random numbers, #686 takes the second route above: each task runs under a seed drawn in the
  parent after the resamples (`.task_seeds()`, `.with_task_seed()` in `R/bootstrap.R`), so the guarantee covers it too. BLAS thread effects in
  the last digits are also outside it.
- RNG restoration: an internal use of the RNG that the caller did not ask for saves and restores `.Random.seed` and the
  RNG kind (the optimizer's start generation, `R/sem-optim.R`). An explicit `seed` is another case: medfit's bootstrap
  routes (`R/bootstrap.R`, `R/bootstrap-fiml.R`) and probmed (`.pmed_plugin()`: "explicit seeds reset and then advance
  caller RNG") seed the caller's stream on purpose. That is a documentation question for the maintainer, not a violation;
  the first draft required restoration of every route, which probmed does not do either.
- Evidence: #247, NEWS 0.11.1 (each worker drew from its own stream, so `ncores` changed the result; #251 is cited by the
  rforge memo and is not named in NEWS); `R/bootstrap.R`, `R/bootstrap-fiml.R` (the `rng_kind` and `.Random.seed`
  handling), `R/sem-optim.R`.
- Detection: exists: `tests/testthat/test-bootstrap-ncores-invariance.R` (PR #665, local-only tier): parametric,
  nonparametric, cluster, and FIML parametric and nonparametric, each at sequential and `ncores` 1, 2 and 4, with the
  names stripped before comparison (the parallel parametric route returns a named vector and the sequential one an
  unnamed vector), plus a planted draw-in-worker defect. `test-bootstrap-reproducibility.R`, `test-bootstrap.R` and
  `test-bootstrap-fiml.R` keep `ncores <= 2` because `R CMD check --as-cran` refuses more cores.
- Planted defect: draw the indices inside the worker; the `ncores` equality test must fail.
- Verified 2026-12-15 (R 4.6.2, one machine): `mc.set.seed = TRUE` with the `"L'Ecuyer-CMRG"` kind is **not** invariant to
  `ncores`. Eight seeded tasks gave different results for `ncores` 1, 2 and 4 with `mc.preschedule = TRUE`. With
  `mc.preschedule = FALSE`, 2 and 4 agreed but 1 differed, because `mc.cores = 1` runs sequentially without per-task streams.
  Each setting is reproducible on a repeat run. Indices drawn in the parent and passed to deterministic workers were
  identical for `ncores` 1 and 4. The rule above therefore stands, and a per-worker stream is not an acceptable substitute.

**N-7. Tolerance derivation.** Scope: medfit; the rule is offered to the MediationVerse (no sibling adoption was found,
2026-12-15). Owner: spec.

- Rule: follow TL-1 to TL-7 everywhere. A tolerance is derived from the measured error of the reference (a lavaan
  optimizer, a closed form, a hand calculation), written with its reason, set before the comparison is run, and never
  widened to absorb a disagreement; a disagreement beyond it is a finding that goes to the maintainer. It is valid only if
  the planted defect that moves the quantity it checks fails it, so the tolerance sits in a bracket: the clean error below
  it, the defect's effect above it, each margin recorded. This bracket is a proposed check, not a TL requirement: TL-7 reports
  a margin of about 50 on its fixture as an observation. A relative tolerance is not used where the quantity can be near zero
  (a difference between nested log-likelihoods): use an absolute one. Tests state their tolerance explicitly where it matters.
- Evidence: TL-1 to TL-7; the `tol_est` and `tol_se` columns of `tests/sim/gates.csv`.
- Detection: exists for the two-level oracles, and for the gate table through plan C4. Review-checklist line: "Which planted
  defect (a `mutants` token) fails this tolerance, what is the clean error, and by what margin?" C4 is enforced by
  `tests/testthat/test-gate-coverage.R` on the `source` column of `tests/sim/gates.csv` (no new column, so no risk-tier
  change), for each of the 16 rows with a `tol_est` or `tol_se`: R1, `source` names a non-driver token of the row's own
  `mutants` (`driver` and `driver:*` do not count; an empty token never matches, and a token is matched literally, so a
  regex metacharacter in it is not special); R2, it states the word `baseline` or `measured` (word boundaries, so
  `unmeasured` does not count) followed, within 150 characters, by a decimal or e-notation number (a date, an issue
  reference such as `#213`, a version such as `0.7.3`, a hex git SHA and a bare integer such as a row count are not
  measurements; R2 is deliberately loose, and a defect effect after a `;` is accepted); R3, it carries a literal `margin`
  that starts a word, followed by a plain number (optionally with `x`, `-fold` or `%`) that is not followed by a letter,
  digit, `_` or `-`. Known gaps sit in allowlists in that test: seven
  rows fail R1 or R2 today (R1: `parity`, `constrained`, `se`, `stationarity`, `restoration`; R2: `nonlinear-profile`,
  `nonlinear-parity`) and all 16 fail R3, which is deferred for the existing rows. Each core entry names the one rule it
  excuses, so a row that also fails the other rule is still reported. Each entry carries its reason, and a ratchet fails the
  test when a listed row now passes that rule or no longer exists, so the entry must then be removed; it also fails on an
  invalid core rule, a duplicate core (gate, rule) entry and a duplicate margin entry. A row whose `mutants` are driver-only is a true N-7 gap, not a wording
  gap: the defects that bracket its tolerance are not in the table, and only a tier-2 PR that edits `gates.csv` (a risk file)
  with real defects can fix it. The test checks that the text names a defect and states numbers, not that the numbers are
  right; the review-checklist line stays the human check.
- Planted defect: the one that moves the quantity the tolerance checks, with the bracket recorded. The first draft asked
  for a tenfold-widened tolerance that the defect then passes; that would reject TL-7's own validated bound. Verified
  2026-12-15 on the `unb40` fixture: the zeroed cross-level block moves the contrast SE from 0.1641 to 0.1567; the
  relative error against lavaan is 7.6e-7 clean and 4.5e-2 zeroed, so the defect fails 1e-3 (45 times over) and 1e-2 as
  well, and passes only 1e-1. The `stationarity` row of `tests/sim/gates.csv` is not this bracket: its rule asks for 10x on
  the side of the far truncated runs (smallest 0.014), but its near runs (0.00196 to 0.0181) sit about 2 times above the 1e-3
  threshold (`run-gates.R:201-235`, read). TL-7's quoted figures
  (0.1898 against 0.1792, 5.6%, `Cov(a_w, a_b)` -0.00195) do not match `unb40` in the current tree (-0.00117); the fixture
  behind them was not identified (candidate docs fix; TL-7 is not edited here).
- Verified 2026-12-15 (testthat 3.3.2, waldo 0.6.2): `testthat_tolerance()` is `sqrt(.Machine$double.eps)`, `1.49e-8`. That is looser
  than medfit's `1e-10` and `1e-12` pins, so those pins pass `tolerance =` or an absolute bound explicitly. Some tests do use
  the default (`test-sem-branch-map.R:12`).

**N-8. Platform and BLAS flavors.** Scope: medfit only (the gates, `qc-monthly` and the Docker image exist only here; no
sibling workflow or test mentions BLAS, checked 2026-12-15); the principle is offered to the MediationVerse. Owner: CI, with a
release checklist line.

- Rule: a numerical gate passing on one BLAS says nothing about another. A gate's BLAS is not identified by a name: an
  unrecognized or unverifiable backend (a macOS Accelerate build included) is `unknown`, and `unknown`, or a mismatch between
  the declared and the loaded backend, is a FAILURE of the gate, never defaulted to reference. Installing a backend does not
  show it was loaded, so the active library is verified in the same R session that runs the gate. `noLD`, and MKL beyond the
  smoke subset, are named gaps: the rule prescribes no run for them, and the release checklist says so rather than implying
  coverage.
- What the tree records today (read 2026-12-15; none of it is edited here): `tests/sim/linux/run.sh:11-24` selects an image
  by name and prints `sessionInfo()` but asserts nothing about the loaded library; `.github/workflows/gates.yaml` (steps at
  lines 136-156) has no backend step, so a gate run there records no BLAS; `rst_blas()`
  (`tests/sim/restoration-common.R:119-120`) labels every backend that is not OpenBLAS "ref", MKL and ATLAS included;
  `qc_env_fingerprint()` (`tests/sim/qc-lib.R:16-20`) records only `extSoftVersion()["BLAS"]`; `qc_merge()`
  (`tests/sim/qc-lib.R:178-196`) keeps the first non-missing value across shards, so a second shard on another backend
  disappears from the record. The Dockerfile selects the backend with `update-alternatives --set` (lines 10-11, 23-27) and
  nothing verifies the result. Candidate follow-ups, not filed.
- The runner's BLAS is consistent with OpenBLAS, not verified as such: the `qc-results` row of 2026-11-01 records the path
  `/usr/lib/x86_64-linux-gnu/openblas-pthread/libblas.so.3`, and the `gates` run 49645683259 log selects that alternative "in
  auto mode". Neither shows the mapped library. Places that still say the runner is reference BLAS: `.github/workflows/gates.yaml`
  line 5, the `NEWS.md` entries at lines 1285 and 1374, the first lines of `tests/sim/linux/Dockerfile` (its lines 20-21 say
  OpenBLAS), `tests/sim/linux/README.md`, and issue #238's text (candidate docs fixes).
- Evidence: #238 as filed: the floor fixture passed on macOS and on Linux with OpenBLAS and failed on Linux with the
  reference BLAS (142 of 144 runs on CI; the issue took the runner to be the reference BLAS); fixed in #273 and verified in the
  reference-BLAS container and on macOS, not on an OpenBLAS Linux runner. #276: after that fix the runner returned a
  wrong-branch fit on the same fixture (5 of 5 dispatches failed; fixed in #292, 144 of 144 on the runner). The fixture failed
  in both directions, and each fix was first verified on one BLAS. **Not grounded:** `noLD`: no medfit finding and no run. MKL:
  no medfit finding, and one spot check (2026-12-03, run 47012223991, CRAN-mode smoke subset only: Status OK, 1813 passes, no
  failures).
- Detection: partial. The `gates` workflow and the monthly record exist, with no verified backend (above). The deterministic
  tests of N-3 are backend independent.
- Open decision for the maintainer, not decided here: the gate-verification protocol, that is, which gates must run on both
  OpenBLAS and reference BLAS before a release, on which candidate revision, with what receipt. Facts that bear on it (read):
  the default Docker run executes only `sem-nonlinear-profile-gate.R`; `nonlinear-profile` and `restoration`, the two gates
  tied to #238 and #276, are listed in `tests/sim/gates-local-only.txt` and `run-gates.R` drops them from every mode, ordinary
  PRs into `main` included, unless `--local-only` is passed; `qc-monthly` passes `--local-only` and `--monthly` but checks out
  `dev` unless a run names a ref (`qc-monthly.yaml:33-34, 93`); a release already needs a green local full-run receipt
  (`gates-local-only.txt`, header). So green PR gates, a default Docker run and a monthly record can concern different gates and
  revisions.
- Candidate controls for whatever implements the rule (candidates, not requirements): (1) OpenBLAS installed but reference
  selected passes, with reference verified as the loaded backend; (2) a declared backend that differs from the loaded one
  fails; (3) unrecognized provenance fails; (4) one shard on a different backend fails and the disagreeing record is kept.
- Planted defect: the historical shapes, not guaranteed to be reproduced by the profile fixture (see N-3): a threshold that
  passes only on OpenBLAS (the #238 shape) should fail a reference-BLAS run; one that passes only on the reference BLAS (the
  #276 shape) should fail the OpenBLAS runner.

**N-9. Frozen-fixture pins.** Scope: medfit only (the pin follows TL-6; other packages choose their own). Owner: CI.

- Rule: optimizer outputs frozen as fixtures are pinned at `1e-6`. CI Linux and macOS differ at about `1e-9`, so a tighter
  pin fails across platforms for no statistical reason. A fixture records the platform and BLAS it was generated on and the
  seed. Bit identity is checked locally only, never in CI.
- Evidence: TL-6.
- Detection: exists for marked fixtures (`tests/testthat/test-fixture-tolerances.R`, plan C3): a block that compares a frozen
  optimizer output carries the comment `# frozen-fixture: platform=...; blas=...; seed=...` directly above it, and the scan refuses a
  tolerance below `1e-6` in it. An unmarked fixture is not seen. A test that reads the tolerance of every frozen optimizer-output fixture and refuses one below `1e-6`.
  The scan must read two forms: `tolerance =` arguments, and absolute bounds such as `expect_lt(max(abs(x - frozen)), 1e-6)`.
  The TL-6 frozen two-level test itself is of the second form (`test-twolevel-native-fit.R:275-277`; the file has no
  `tolerance =` and 11 `expect_lt()` calls), so a `tolerance =` scanner would miss it. Deterministic arithmetic pins
  (`test-sem-frozen-v080.R`: objective and gradient at `1e-12`) are not optimizer outputs and are excluded.
- Planted defect: pin a fixture at `1e-10`; the pin check must fail it. Shift a frozen value by `2e-6`; the fixture test must
  fail.

**N-10. Locale and collation.** Scope: MediationVerse. Owner: implementation, enforced in CI.

- Rule: library code does not depend on locale collation: where a sort order reaches a result it uses
  `sort(method = "radix")`; a sort used only to compare two sorted sets in one session, or to order message text, is
  exempt. A test that changes the
  locale proves the change took effect (`collation_is_c()`) and skips otherwise. testthat pins collation to C inside tests,
  so rerunning the suite under other locales finds nothing.
- Evidence: #594, #595 (`Sys.setlocale("LC_COLLATE", "en_US.UTF-8")` succeeded, `sort()` still returned C order, on three CRAN
  macOS flavors).
- Detection: partial, for tests only: `tests/testthat/test-locale-guard.R` and `helper-locale.R`. The guard proves the textual
  presence of `collation_is_c(` in a file that changes the locale, not that the check runs after the change; no check scans `R/`. Plain
  `sort()` calls remain in `R/extract-joint.R:109`, `R/sem-anova.R:135`, `R/methods-aic.R:11, 66` and
  `R/classes.R:2399-2401` (there are four `method = "radix"` uses). Each feeds an `identical()` between two sets sorted in
  one session, or the order of an error message, so no numeric result depends on collation (read 2026-12-15; not run
  under another locale).
- Planted defect: exists in that file: a test source that changes the locale without referencing `collation_is_c()` must be
  reported.

**N-11. Cancellation.** Scope: medfit only (the cutoffs); the rule is MediationVerse. Owner: method.

- Rule: when a statistic is formed through cancellation (a ratio of traces), the
  expected relative error is derived (`eps` divided by the ratio) and written in the docs. Below a documented cutoff the
  function returns `NA` with a classed warning that names the check, never a number made of roundoff. The cutoff is tested
  at, above and below its value (the suite tests above and below only). A difference of nested log-likelihoods is another
  case with its own rule: `anova()` clamps a difference in [-1e-6, 0) to 0 and errors below -1e-6 (`R/sem-anova.R:111-116`);
  it does not return `NA`.
- Evidence: NEWS 0.23.0 (`medfit_warning_mlfamily_degenerate`: the cutoff is `tr(U Gamma)` at most `1e-10` of `tr(W Gamma)`;
  above it the relative error is about `1e-16` divided by the ratio; `"MLMV"` and `"MLMVS"` return `NA` up to about `1e-8`);
  `tests/testthat/test-sem-mlfamily-guards.R`.
- Detection: exists: the five degenerate-scaling checks, about 50 small fits, in the smoke subset. They do not pin the
  comparison at the cutoff: changing `<=` to `<` at `R/sem-mlr.R:450` leaves `test-sem-mlfamily-guards.R` at 22 tests, 504
  passes, 0 failures, the same as the unmutated control (verified 2026-12-15, `NOT_CRAN=true`; `dg(1e-9, NULL, 10, 1)`
  changes from `"trace_ratio"` to `NULL`). To add: one expectation exactly at the cutoff.
- Planted defect: move the cutoff constant `.sem_mlfamily_zero_tol` from `1e-10` to `1e-14`; the classification test that
  expects `"trace_ratio"` at `0.5e-9` must fail. (That test checks the classification, not the size of the error a lower
  cutoff would let through.)

## Summary

| Id | Scope | Owner | Backed by a medfit finding | Detection |
|---|---|---|---|---|
| N-1 | MediationVerse | method | no: convention | exists |
| N-2 | principle MediationVerse, numbers medfit | method, spec | #213 | exists |
| N-3 | principle MediationVerse, gate medfit | implementation | #238, #276 | partial |
| N-4 | MediationVerse | method, implementation | partly: centering yes (mechanism corrected), `noLD` no | exists in part |
| N-5 | medfit | implementation | NEWS 64-branch cap | partial |
| N-6 | invariance MediationVerse, mechanism medfit | spec, implementation | #247, #251 | exists (#665) |
| N-7 | medfit, offered to the MediationVerse | spec | TL-1 to TL-7 | exists for two-level; gate table checked by C4 with known gaps |
| N-8 | medfit | CI | partly: reference BLAS and OpenBLAS yes, MKL smoke subset only, `noLD` no | partial, protocol open |
| N-9 | medfit | CI | TL-6 | exists for marked fixtures (C3), unmarked fixtures are not seen |
| N-10 | MediationVerse | implementation, CI | #594, #595 | partial (textual presence, tests only) |
| N-11 | rule MediationVerse, cutoffs medfit | method | NEWS 0.23.0 | exists, the cutoff itself unpinned |

## Not grounded in an existing medfit finding

- **N-1** has no incident behind it. It records a practice the code already follows.
- **N-4**, the `noLD` platform dependence: no finding, and no `noLD` run.
- **N-8**, `noLD`: no finding, no run. MKL: no finding; only the smoke subset has run. The reference BLAS has no CI run.
- **N-6** (L'Ecuyer streams) and **N-7** (the `testthat_tolerance()` default) were unverified in the first draft. Both were
  checked on 2026-12-15 (see their decisions). Neither rests on a medfit finding: they rest on that experiment, run on one
  machine.

## Review record

A Codex adversarial review (read-only and static; no R run) returned BLOCK on the first draft. Each finding was re-run on
2026-12-15 (R 4.6.2, testthat 3.3.2, `NOT_CRAN=true`, tree at `2935e777`). Verdicts, with the decisive evidence:

| Finding | Verdict | Evidence |
|---|---|---|
| B1 N-7 contradicts TL-7 | Partly: the contradiction holds, the arithmetic as stated does not | The zeroed block changes the contrast SE by 4.5% (`unb40`), so it fails 1e-3 and 1e-2 and passes only 1e-1; Codex said it passes 1e-2. N-7 required the defect to pass a tenfold-widened tolerance, which rejects TL-7 anyway. A bracket is kept only as a proposed check. |
| B2 N-4 vs plan C2, and the mechanism | Confirmed, mechanism re-derived after PR review, claims narrowed to one model | Scaled statistics drift or become `NA` at k = 1e4 to 1e7; `.sem_mlm_gamma()` centers (Gamma moves 5e-9 at 1e7). My first mechanism, "`D'WD` inverted at raw intercepts", was wrong: the shipped information is inverted in centered coordinates. The stage table in N-4 shows the loss first appears in the raw-unit V and meat (`eps * k^2`); exact summation does not recover it, but a material summation contribution is not ruled out. For the MLMV expression, building `U Gamma` in centered coordinates removes the `df_excess` error (4e-15 at 1e4); nothing is claimed beyond the one chain model, and no equivalence between the two expressions' errors. Robust SEs drift too (0.18 at 1e7). |
| B3 N-8 reverses the BLAS history | Partly: the Evidence sentence was true for the fix and false for the Context row; the runner is consistent with OpenBLAS, not verified as such | #238 as filed: OpenBLAS passed, reference failed. #276: the CI runner failed. `qc-history.csv` and run 49645683259 are consistent with OpenBLAS; `rst_blas()` labels MKL "ref". The second review added that the rule needs positive identification; confirmed by reading. Later rounds: a name is not provenance and installing is not loading. N-8 was then narrowed to the verified facts, one rule (unknown or mismatch fails; verify the active library) and one open decision (the gate-verification protocol). The six-clause protocol and the mapped-filename claim were removed. |
| N-2 floor warning on either bound | Confirmed (R behavior), fixed by PR #695 (issue #685) | A user upper bound and a stricter user lower bound each gave "variance Vm is at the solver floor"; since #695 each gets its own user-bound warning and the floor message is kept for the real floor. The D4 covariance test, not the profile gate, pins the covariance. |
| N-3 status rejected before stationarity | Confirmed, the rule overclaimed | A converged fit with status forced to 5 is refused. Allowlist `{1, 3, 4, -4}` is a conservative choice, not a bug. |
| N-5 `prod()` mutant survives | Confirmed; not an equivalence in general (long double against double above 2^53) | `test-sem-branch-map.R` with `prod()`: 9 tests, 211 passes, 0 failures. Dropping "approximately": 4 failures; `as.integer()` above the cap: 9 failures, 1 error. |
| N-6 `mc.set.seed = FALSE` omitted | Partly | 3 of 4 `mclapply()` calls lack it; no invariance failure (27 expectations pass); matters only for a user `statistic_fn` that draws. |
| N-6/N-7/N-8 scope tags | Confirmed | probmed `.pmed_plugin()` advances the caller's RNG on purpose; medsim seeds per replication or per worker stream; no sibling workflow or test mentions BLAS. |
| N-9 and C3 scanner misses absolute bounds | Confirmed | `test-twolevel-native-fit.R:275-277` uses `expect_lt(max(abs(...)), 1e-6)`; the file has 0 `tolerance =` and 11 `expect_lt()`. |
| N-10 plain sorts and guard scope | Partly | Plain `sort()` remains in 4 files; each feeds a same-session set comparison or message text. The guard checks tests only. |
| N-11 `<=` to `<` survives | Confirmed | 22 tests, 504 passes, 0 failures, identical to the unmutated control. The anova clamp (`R/sem-anova.R:111-116`) is not an `NA` rule. |
| C4 checks only a non-empty `source` | Confirmed | `source` is non-empty on 34 of 34 rows today. |
| Nit: plan C1 stale | Confirmed | #665 covers all five routes, names stripped. |
| Nit: N-4 shift sizes additive 1000 | Confirmed | `test-sem-mlm-qa.R:206`, `test-sem-mlmv-qa.R:247`. |

### Later review rounds (PR #668)

Round 2 blocked on N-4's mechanism and N-8's identification. Round 3 (`a28f8554`) approved N-4's actions and blocked on N-8
again, so the maintainer chose to narrow N-8 and stop reviewing; this revision does that. Codex could not run R in rounds 2
and 3, so the R results above are unverified by it, not refuted.

Corrected or removed in this revision: N-8 (cut to verified facts, one rule and one open decision); N-7 (TL-7's margin stated as
an observation, the bracket a proposed check, the stationarity-row claim removed, the "never rely on the default" claim
corrected); N-5 (the equivalence claim and the stored-label requirement); N-4 (generalization beyond one chain model, signed
`t1` values added); N-3, N-5, N-10 (detection marked partial where the named test survives the stated mutation); the C1
count (27, not 22); the runner described as consistent with OpenBLAS, not settled or measured; plan C6 (done in #666).

Still open and not fixed here, from the third review: C2 has no fixture specification (model, seed, bounds) and can be vacuous on
a saturated or intercept-restricted model; C3 enforces only one direction of tolerance drift and has no comparison metric or
provenance enforcement; the profile gate's historical reproductions are not guaranteed (N-3, N-8); the locale guard is heuristic
(N-10); N-1's one-machine fixture against N-4's cross-platform requirement (#666); and the nits (`1e3` and `1e-3` in the extreme
fixture are residual SDs, the variances being `1e6` and `1e-6`; `halffloor` is absent from `gates.csv`; the `R/sem-constraints.R`
status check follows the active-set computation; the cited MLMV assertion checks the statistic only; universal
`mc.set.seed = FALSE` is a preference; editing `source` in `gates.csv` still touches a risk-listed file; C5's size and file list).

No finding was refuted outright. Codex's confirmed items (the historical incidents, the relative-slope calculation, optimizer
RNG restoration, overflow refusal and the trace-ratio guard) were not re-run. Candidate R and docs defects found are listed
in `planning/PLAN-numerical-conventions-checks-2026-12-15.md`; none is fixed or filed here.

## Consequences

- A method or spec that sets a threshold, a floor, a count, a seed policy or a fixture cites the N- id in a comment or in the
  spec where it decides, the way S4 and U3 tests cite TL ids.
- "To add" items are not done by this ADR. Each is a separate task under `planning/`, and the ones that change the objective,
  the solver path or a gate go through the risk-tier checklist.
- Nothing here changes R code, tests or CI. The `CLAUDE.md` pointer line is in place, and a thin review skill that cites
  these ids is a follow-up for the rforge side.
