# PLAN: in-scope parity for the four Partial rows, starting with the ML-family estimators (2026-12-07)

**December 13, 2026.** The [release plan for 0.23.0](#release-plan-for-0230)
governs the next GitHub release. Earlier work orders and dated next steps
below describe the state at the time. Slices 2–4 remain outside this release.

**December 7–8 status.** **Slice 1 (M0 to M5) merged as PR #623 (`9a729eaa`, 2026-12-08); slices 2 to 4 not started.** Nothing beyond slice 1 is authorized beyond what section 1 records. Evidence labels: **measured**
(ran it this session), **read** (read from a file or page), **inference** (my estimate, not run). Task state lives in this
file, per `CLAUDE.md` ("Agent Harness"). Source for the table: `vignettes/articles/lavaan-comparison.qmd`.
Predecessor: `PLAN-lavaan-parity-0.21.0-2026-11-24.md`, which holds no open implementation task and postponed fit indices.

## 1. Decision (maintainer, 2026-12-07)

"Full support" for a Partial row means: **everything lavaan offers for continuous-variable path models inside medfit's
mediation scope.** Out of scope, whatever the row says: categorical and ordinal outcomes (backlog B3, WLSMV), multiple
groups, three-level and random-slope two-level models, latent means (1.0). The first slice is the ML-family estimators
(MLM, MLF, and MLMV if it passes section 3's check).

Decisions (the maintainer's, 2026-12-07):
- **D1: yes.** A row whose remaining gaps are all out of scope may read "Supported" with its scope stated in the cell
  (for estimators: the ML family, with least-squares and categorical estimators out of scope).
- **D2: keep `NA`** (decided 2026-12-07 after the probe in section 7). The default global test for a product with an
  endogenous factor stays `NA`: lavaan's value tests one omitted path (M on XM), not the mediation model. The product row's
  remaining work is widening the supported class, one rule at a time; an opt-in flagged value is not planned.

## 2. The four rows

| Row | Gap to lavaan (read: `R/fit-sem.R:433`, the table, the parity plan) | In-scope work | Size (inference) | Order |
|---|---|---|---|---|
| Estimators | ML and MLR only; `MLM`, `MLMV`, `MLF` and the rest are refused with `medfit_error_estimator` | MLM, MLF, then MLMV | S to M each | 1 |
| Product terms | global chi-square, df, p are `NA` when a product factor is a regression target; supported class only | widen the supported class (D2: keep `NA`) | M | 2 |
| Two-level | refuses latent variables, products, `weights`, FIML, nonlinear constraints, `fixed_x = TRUE`, `meanstructure = FALSE`, `information = "expected"` | lift the cheap refusals first (`fixed_x`, `meanstructure`, expected information), then latent variables, then products; weights last | M each | 3 |
| Missing data | bounded random-X FIML only | broader FIML (latent, constraints, products, MLR with FIML, two-level) | L | 4, **unauthorized** |

Weights on the two-level route have no oracle: lavaan 0.7-3 refuses two-level sampling weights (read: the parity plan, P3).
FIML admission stays unauthorized (`CLAUDE.md`); this plan does not start it.

## 3. Slice 1: ML-family estimators

lavaan 0.7-3 settings (measured, `lavInspect(fit, "options")` on a small mediation model):

| Estimator | `se` | `test` | information |
|---|---|---|---|
| `MLM` | `robust.sem` | `standard`, `satorra.bentler` | expected |
| `MLMV` | `robust.sem` | `standard`, `scaled.shifted` | expected |
| `MLF` | `standard` | `standard` | first.order |
| `MLR` (shipped) | `robust.huber.white` | `standard`, `yuan.bentler.mplus` | observed |

The header of `R/sem-mlr.R` already records that the Satorra-Bentler factor "is a different number" from the Yuan-Bentler
one, so MLM is a new statistic, not a flag on MLR. **Correction from M0 (measured, hand computation, gaps at most 5e-14):**
the header's phrase "normal-theory fourth moments" is wrong. The factor is `tr(U Gamma) / df` with the normal-theory weight
`W` and the **sample** fourth-moment matrix `Gamma` (a normal-theory `Gamma` gives exactly 1); with `fixed.x = TRUE` lavaan
changes `Gamma` itself (fixed-regressor form), so dropping rows is not enough (off by 0.08 to 0.36 in the trace). The header
is fixed in M2 or M5.

| Task | Content | Verification |
|---|---|---|
| M0 | **Done 2026-12-07** (`24955107`, `planning/studies/ml-family-probe/`; 221 checks, 0 failed). Probe first: fit `MLM`, `MLMV`, `MLF` in lavaan on the five models of the `mlr` gate (over, chain, cov, equal, latent) with `fixed_x` TRUE and FALSE; record `est`, `se`, `chisq`, scaling factor (and shift for MLMV) | the probe is the oracle table; commit it before any R change |
| M1 | `estimator = "MLF"`: ML estimates, first-order (outer-product) information for the SEs, standard chi-square | lavaan `estimator = "MLF"`, tolerance 1e-5 |
| M2 | `estimator = "MLM"`: ML estimates, `robust.sem` SEs (expected-information bread, `D' W Gamma W D` meat with the sample `Gamma`), Satorra-Bentler scaled chi-square, `chisq_scaled` and `scaling_factor` in `glance()` | lavaan `estimator = "MLM"`, 1e-5 |
| M3 | `estimator = "MLMV"` (scaled-and-shifted), `a = sqrt(df / tr((U Gamma)^2))`, `b = df - a tr(U Gamma)`, statistic `a T + b`: **M0 verdict, no new solver**, only the eigenvalues of M2's `U Gamma`; proceed after M2 | lavaan `estimator = "MLMV"`, 1e-5 |
| M4 | Guards: each new estimator keeps the refusals MLR has where they apply (two-level, FIML, sampling weights, constraint shapes), as classed errors (`medfit_error_mlr_*` family or its successor), with a planted refusal test | planted defect: an unclassed refusal fails the listing test |
| M5 | Docs and registry: `estimator` argument docs, `?"medfit-syntax"`, the lavaan comparison row, `test-api-freeze.R` pin appended (never reordered), NEWS, a `gates.csv` row (oracle and mutants) and a `structures.csv` row | `test-gate-coverage.R`, the docs tests |

Normal data make MLM, MLR and ML scaled factors near 1, so the oracle data are skewed and heavy-tailed, as in the `mlr` gate.

**Risk tier.** `R/sem-mlr.R` is in `tests/sim/risk-files.txt`, so each PR carries the seven-item admission checklist
(oracle, reliability cell, planted defect, metamorphic invariance, fault injection, registration, OpenBLAS platform run).
Planted defects to cover: the MLM factor swapped for the MLR factor; observed instead of expected information under MLM;
the fixed-exogenous block not dropped from the saturated rows; MLF using the model information instead of the outer product.
Metamorphic checks: rescaling a variable leaves the scaled statistic unchanged; the ML estimates are bit-identical to
`estimator = "ML"` for all four estimators.

**Stop rules.** M0's lavaan probe disagrees with a hand computation beyond 1e-8 (the oracle itself is wrong); any new
estimator needs an unplanned risk-file edit outside `R/sem-mlr.R`, `R/fit-sem.R` and the SE paths; the oracle disagrees
beyond 1e-5 after two implementer-QA loops; the full suite differs from `origin/dev` for a reason outside the task.

## 4. Slice 2: the product-term row (D2 decided: keep `NA`)

Fact (read, the parity plan's P2(b)): the augmented model treats the product as exogenous, which imposes zero covariance
between the product and the mediator disturbance, and a correct mediation model can violate that. Scaling the statistic
does not remove the false restriction, so the shipped behavior is `NA` plus a note. lavaan, which treats `x:m` as an
observed exogenous column, reports that same restricted statistic (**measured 2026-12-07**, section 7). D2 keeps `NA` as the
default; no opt-in value is planned. The remaining work is widening the supported class (the rules in
`.sem_check_product_parsed()` and `.sem_check_product_completed()`), one rule per task, each with an oracle against lavaan and
a planted defect, each editing its refusal test in the first commit.

## 5. Slices 3 and 4

Two-level lifts: one task per refusal, in the order in section 2, each starting with a probe of the lavaan fit it matches
(the existing route matches lavaan with `fixed.x = FALSE`, `information = "observed"`, `h1.information = "structured"`),
and each editing the refusal test and its planted defect in the first commit. The route stays experimental until the
maintainer changes the label. Missing data: no task until FIML admission is authorized.

## 6. Order and first step

1. D1 answered (yes); D2 answered (keep `NA`, after the section 7 probe).
2. M0 (the lavaan probe), then M1, M2, M3 in that order, each a scoped commit; QA and gates between them as the
   orchestrator pipeline requires. Implementation needs a feature worktree, created only on the maintainer's explicit
   request (`no-unrequested-branch-switch`).
3. Release grouping is not decided here; a release follows `ADR-docs-release-pipeline` and is the maintainer's.

## 7. D2 probe (2026-12-07, measured)

**D2 probe.** One dataset, n = 20,000, X Bernoulli(.5), M = .5 X + e, Y = .4 M + .2 X + .3 XM + e (the fitted mediation
model is correctly specified), lavaan 0.7-3 and medfit on `dev` (`f954f0ec`), scratch scripts outside the repo:
- lavaan, `m ~ x`, `y ~ m + x + xm` with `xm` a data column (`fixed.x = TRUE`): `chisq` 13,793.38, `df` 1, `p` 0. The same
  number came back when Y was regenerated without the interaction, so the statistic is a function of M and X only: it tests
  the omitted M on XM path, which is the false restriction of section 4.
- medfit, `y ~ m + x + x:m`: `df`, `chisq` and `p_value` are `NA`, with the classed warning and the `glance()` note.
  A plain `xm` column (no `x:m` token) is not the product path: medfit then reports `chisq` 13,793.38, `df` 1, as lavaan does.
- Reading: lavaan reports the restricted statistic and medfit withholds it. D2 chose the validity argument (keep `NA`). One dataset shows the rejection, not a rate.

## 8. Slice 1 result (2026-12-08)

PR #623 merged: MLF, MLM and MLMV, the `mlfamily` gate and the probe. Tasks M0 to M3 (probe, MLF, MLM, MLMV) each passed independent oracle QA; M4 fixed two full-suite failures; M5a registered the gate; M5b wrote the docs; M6 to M8 fixed the findings of two adversarial reviews (hosted CI cost, wrong `fixed_x` advice, MLF information label, gate size cell, gate comment numbers, the nested-comparison row). Full suite on the PR head: `[ FAIL 0 | WARN 0 | SKIP 5 | PASS 24417 ]`.

Findings that shaped the result: the Satorra-Bentler factor uses the sample fourth-moment matrix (the `R/sem-mlr.R` header said normal-theory; corrected); `fixed_x = TRUE` changes Gamma itself; MLMV needed no new solver; MLM and MLMV refuse a partial `fixed_x` subset and an endogenous-factor product; `anova()` and `mbco_sem()` stay plain ML difference tests (lavaan scales them), so the Nested model comparison row is Partial.

Open after slice 1, in this order of value: MLMVS (then the Estimators row may read Supported with its scope stated, D1); the scaled difference test; the MLR partial-`fixed_x` defect at `origin/dev` (not fixed here); then slices 2 to 4 of section 2. The live probe in `tests/testthat/test-lavaan-comparison.R` uses MLMVS as the unoffered estimator and must move when MLMVS lands.

## Release plan for 0.23.0

**Target · GitHub first, December 13 planning decision.** The current
GitHub release is 0.22.2. Development stays at 0.22.2.9000 until release
preparation. The separate 0.22.2 CRAN upload remains on hold. This plan
does not authorize a push, merge, tag, publication or submission.

### Candidate scope

- **Estimator and reporting changes on dev.** Include MLF, MLM, MLMV
  and MLMVS, the D1 partial `fixed_x` correction, D5/D6 fit settings,
  comparison guidance and the `logLik` note. Keep the D9 warning for
  `anova()` and `mbco_sem()`. They still use the plain ML difference.
  Describe D1 as a single-model correction. Retain its calibration
  caveat in the D1 results below.
- **Website.** Include the Yazd branding and theme switch from #639.
  Check both themes and the icons after site publication.
- **Internal maintenance.** Include the monthly QC split and drift
  watch, the local fix for stale metrics after crashes, and the harness
  fixes for tracked snapshots and guide-only edits. Keep executable
  script checks and manual review. The advisory pilot stays parked
  at 7/10 with no enforcement or check reuse.
- **Compatibility evidence.** Carry forward the
  [S7 1.0.1 results](PLAN-s7-1.0-readiness-2026-10-17.md) without
  changing the dependency floor. These results predate the candidate.

### Release sequence

1. **Integrate maintenance.** Review the local changes against `dev`.
   Run the required pre-PR checks. On the maintenance PR, use `run-qc`
   on the reviewed head. Require green drift, reliability and three
   rest jobs. Compare each shard CSV with its summary and the accepted
   result files. PR trials skip publishing and issue creation. Keep the
   local crash regression as evidence for the failure path. Merge into
   `dev` after review, green checks and authorization.
2. **Freeze the candidate.** Sync documentation, website and version
   references. Set DESCRIPTION and the NEWS heading to 0.23.0 during
   preparation. Record the exact candidate SHA after these changes.
3. **Verify that SHA.** Require independent release review, the full
   test suite, lint, package checks, documentation and site checks,
   applicable numerical gates and a green `scripts/check-local-full.sh`
   receipt. Run the numerical suites of RMediation, probmed and
   missingmed against that candidate. The interface contract test alone
   cannot establish numerical compatibility. Revalidate any revised
   candidate before proceeding.
4. **Release with authorization.** Review the `dev` to `main` release PR
   and verify CI. After the authorized merge commit, confirm the tree
   matches the verified candidate and main CI passes. Verify the release
   tag points to that merge before publishing on GitHub.

### Separate follow-ups

- **0.24.0 design target.** Scope robust scaled difference tests for
  MLR, MLM, MLMV and MLMVS separately. Require independent mathematical
  review and numerical validation before adoption. This work does not
  block 0.23.0.
- **HC3 has no release target.** Keep the current default until D4
  defines the covariance for recursive observed models, independent
  checks and calibration are complete, and the maintainer revisits D3.

## 9. Historical work order for 0.23.0 (December 8)

Decisions and consequences: `planning/specs/GRILL-open-items-after-623-2026-12-08.md` (D1 to D11, nine open questions, engineering suggestions). The two independent reviews (Opus and Codex) found blockers in D1, D2 and D4 and a weak evidence base for D3; the corrected derivations and the open research are kept private (the private book repository, `research/medfit-estimators-inference/`).

**What is new, what is established, what is research** (the classification the reviews audited):
- *Established in the literature, not new:* the Satorra-Bentler, Yuan-Bentler and scaled-and-shifted statistics, robust.sem and first-order-information SEs, OLS HC3, generalized leverage, cluster bias-reduced linearization.
- *New in medfit, shipped in #623:* the native MLF, MLM and MLMV implementations and their refusals, the `mlfamily` gate. The engineering is new; the mathematics is not.
- *Decided, to implement:* D9 (a warning), MLMVS, D1 (the exact fix for the nuisance-saturated recursive case), D5/D6 (settings output).
- *Research, not a task:* the open inference and derivation questions (including the definition of an HC3-type covariance for SEM, which gates D3). They are kept private and are not plan tasks.

Order: (1) **done 2026-12-08, #624 (`1d327a5a`):** D9 a classed warning (`medfit_warning_robust_difference`) from `anova()` and `mbco_sem()` on MLR, MLM and MLMV fits; (2) MLMVS so the Estimators row can read Supported with the ML-family scope stated (D8); (3) D1 the scaled statistic for a partial `fixed_x` subset, by treating each covariance fixed at its sample value as an estimated nuisance (one Jacobian column per covariance), checked against lavaan's recast model (`z ~ x`, `fixed.x = TRUE`) on many seeds and with two-sided calibration; fall back to `NA` plus a warning after two implementer and QA loops (D2); (4) D5/D6 settings in `print()` and `summary()` with a "Differs from lavaan" line and a live-lavaan probe test; (5) before any change to the default sandwich: the D4 derivation, a calibration study, and a maintainer re-decision of D3. The proposed release was 0.23.0, GitHub-only first, with the dependents' numerical suites run against an immutable candidate commit before the tag; the 0.22.2 CRAN upload is unchanged (D10).

## 10. D9 result and the next step (2026-12-08)

PR #624 merged: `medfit_warning_robust_difference`, raised once per `anova()` or `mbco_sem()` call on an MLR, MLM or MLMV fit (after the refusals; none for ML or MLF; none for an unresolved `mbco_sem()` result; `compare_lr()` muffles only this class). No result changes. Evidence: independent oracle QA PASS (185 neutrality cells against `origin/dev`, a 94-row trigger matrix, 16 of 16 planted defects caught by the QA file); final gates on the tip before the review fixes `[ FAIL 0 | WARN 0 | SKIP 5 | PASS 24674 ]`, strict `R CMD check` one NOTE (the `.9000` version); adversarial review (Opus): no blocker, minor fixes applied (warning text no longer promises future work; the hosted guard header and this file's smoke-subset note corrected). The Nested model comparison row stays Partial until the scaled difference test exists.

Not re-run after the review fixes: the full suite (hosted CI on the PR head: lint, pkgdown, risk-tier passed; the three affected test files passed locally).

**Next: (2) MLMVS** (lavaan's mean-and-variance adjusted test with Satterthwaite degrees of freedom, `df* = t1^2/t2`; not yet implemented), then D1, D5/D6, in the order above. The live probe in `tests/testthat/test-lavaan-comparison.R` still names MLMVS as the unoffered estimator and moves with it.

A separate private literature review of estimators not yet studied for SEM and of multilevel-SEM shortcomings was filed 2026-12-08 in the private book repository (PR #7, held); it changes no decision here. Its corrections to earlier notes (bias-reduced SEM estimation exists; lavaan documents scoped HC2/HC3; two-level observed-data likelihood is established) are tracked privately.

## 11. MLMVS result (2026-12-09, PR #625 open, not merged)

Branch `feature/mlmvs` (from `origin/dev` `44b3f4f7`): `estimator = "MLMVS"` in the native sem engine, lavaan's mean-and-variance adjusted test with Satterthwaite degrees of freedom: ML estimates, the `robust.sem` standard errors of MLM, the scaled statistic `T / (t1 / df*)` with `df* = t1^2 / t2` (fractional) from the eigenvalues of `U Gamma`, and the p-value on `df*`. `glance()` gains `df_scaled` (MLMVS only; no `shift_parameter`); at `df = 0`, `df_scaled` is 0 and the factor and p-value are `NA`, as in lavaan, and `chisq_scaled` equals the plain chi-square (zero up to rounding, 1e-29 to 2.7e-13 in review runs, where lavaan reports exactly 0). Refusals are the classed `medfit_error_mlmvs_*` family. `anova()` and `mbco_sem()` raise `medfit_warning_robust_difference` on an MLMVS fit (D9). The live probe in `tests/testthat/test-lavaan-comparison.R` now uses GLS as the unoffered estimator. Evidence: lavaan 0.7-3 oracle gap at most 3.5e-7 in the implementer's gate cells; independent QA, new-model gaps within 1e-5; the `mlfamily` gate has 214 rows and six new mutants.

PR #625 is open (https://github.com/Data-Wise/medfit/pull/625), not merged. The adversarial review found no blocker or major issue; its five minor findings: a hosted MLMVS oracle test was added at df = 2 in `test-sem-mlfamily-guards.R`; the df = 0 wording was corrected (above); a theoretical t2 = 0 guard was not added because 200 degenerate datasets could not reproduce it; the two coexisting mlfamily result CSVs are harmless; the stale 'not pushed' text was fixed. Narrow QA rerun PASS at `e49a7103`.

A later Codex review of #625 found that the scaled statistic of MLM, MLMV and MLMVS is built from rounding error when the fourth-moment variance behind the restricted moments is numerically zero (a restriction only on the variance of a balanced binary predictor): values of about 1e15 of either sign, a p-value of 0 or 1. The guard `.sem_mlfamily_degenerate()` in `R/sem-mlr.R` has five checks (`nonfinite`, `trace_ratio` with `tr(U Gamma)` at most `1e-10` of `tr(W Gamma)`, `second_trace`, `df_excess`, `df_low`); a failed check gives `NA` scaled fields (`chisq_scaled`, `scaling_factor`, `p_value_scaled`, and `shift_parameter` or `df_scaled`) and one `medfit_warning_mlfamily_degenerate` (parent `medfit_warning_mlfamily`) that names the check. The plain chi-square, the estimates and the standard errors are unchanged, and `fit@diagnostics$<estimator>$degenerate` holds the reason (absent on ordinary fits). Documented limit: above the cutoff the relative error of the scaled statistic is about `1e-16` divided by the trace ratio, and MLMV and MLMVS are suppressed (the two df checks) from `1e-10` up to a ratio of about `1e-8`, as lavaan also fails there; mean offsets above about `1e5` times the standard deviation lose accuracy in all three (MLMV and MLMVS suppressed from about `1e4`). The partial-`fixed_x` refusal wording now reads "some but not all of the exogenous variables" (a statement on the only exogenous variable, or on every one, runs). QA reruns: the guard agrees with lavaan `ugamma` eigenvalues and hand oracles, 34 of 34 non-equivalent planted defects caught at `d391c785` (the one survivor, `<=` to `<`, is equivalent), results bit-identical to the pre-guard code on 288 comparisons; not checked: a non-OpenBLAS BLAS and x86.

Out-of-scope observation from that QA, not examined against lavaan: `estimator = "MLR"` on an exactly balanced binary fit (the same degenerate case) returns `chisq_scaled` 18.8 against `chisq` 3.13. It is the separate Yuan-Bentler path, which the new guard does not cover; whether lavaan agrees there is open.

Not yet done: the full suite (it reruns in the final gates) and the OpenBLAS platform run (the latter waits for the release PR to `main`).

The Estimators row of `vignettes/articles/lavaan-comparison.qmd` stayed Partial while PR #625 was open: its live probe reported Supported only when every lavaan estimator it tried agreed, and it still tried GLS, which is out of scope (D8) and refused. The cell states the ML-family scope (ML, MLR, MLF, MLM, MLMV, MLMVS). The row flipped to Supported once the probe became scope-aware (section 12).

**Next: D1** (the scaled statistic for a partial `fixed_x` subset), then D5/D6, in the order of section 9.

## 12. Estimators row flipped to Supported (2026-12-11)

PR #625 (MLMVS, `20e51e68`) and its follow-up #626 (`df_low`, `c6215370`) are merged into `dev`. Grill D8 left one step: a probe that knows the scope. Branch `feature/estimators-row-scope-aware` (test and docs only; no `R/` change) makes `lc_estimator_status(lc_estimator_evidence())` in `tests/testthat/test-lavaan-comparison.R` scope-aware: it fits each ML-family estimator (ML, MLR, MLF, MLM, MLMV, MLMVS) against the installed lavaan on a skewed seeded dataset and compares estimates, chi-square, df and p-value, standard errors (ML's against lavaan's observed information, medfit's default) and the scaled quantities (`shift_parameter` for MLMV, `df_scaled` for MLMVS) at 1e-5; GLS, ULS, WLS and DWLS are probed only as refused. Status rule (maintainer, 2026-12-11): all six agree, Supported; an in-scope estimator that returns a wrong number or crashes, ML failing, or an out-of-scope estimator that is accepted and wrong, Unsupported; a classed `medfit_error*` refusal of an in-scope estimator, Partial. `lc_estimator_failing()` names the failing estimators. Planted defects in the test cover each outcome. The row in the article now reads Supported with the scope and the refusal of GLS, ULS, WLS, DWLS and WLSMV in its cell. Parity table (counted with `lc_rows()` on the article): 11 Supported, 4 Partial, 5 Unsupported, 1 Different by design (was 10, 5, 5, 1).

**Next: D1** (the scaled statistic for a partial `fixed_x` subset), then D5/D6, in the order of section 9. D1 is done: see section 13; D5/D6 and the D8 probe are on dev (NEWS).

## 13. D1 result (December 11, subsequently merged in #630)

The scaled statistic with a partial `fixed_x` subset is fixed: each covariance between a fixed and a free exogenous variable is an estimated nuisance parameter, one extra Jacobian column (`R/sem-fixedx-nuisance.R`; formulas in `vignettes/articles/methods-sem.qmd#partial-fixed-scaled`). Criterion D2 (1) is met exactly, so the NA fallback is not used for the supported case.

- **Released `"MLR"` (0.21.0 to 0.22.2) was wrong there** (factor 2.3 where lavaan's recast model gives 0.8947 on the development dataset; 1.57 to 2.36 against 0.96 to 1.30 on 24 review datasets; 2x too large on the ledger repro; the ledger's 1.608 and 1.920 against 0.934 and 0.812 are not reproduced in the D1 evidence); now equal to the recast model and a hand derivation to about 1e-6. Estimates, SEs and the plain chi-square were right and are unchanged; `fixed_x = TRUE`, `FALSE` and a full vector are bit-identical (360 fits).
- **`"MLM"`, `"MLMV"`, `"MLMVS"`** accept a recursive observed-variable partial subset (refused before). Still refused, with the classes `medfit_error_mlm_fixed_x` and siblings: a latent or nonrecursive partial subset before any fit (a path fixed at 0 does not count; a fixed nonzero path does), and, after the fit, a fixed or tied mean of a free exogenous variable paired with a fixed one (loop 2, C1). The mean refusal is a scope limit, not a wrong number: the engine equals lavaan's recast written with the exact marginal-mean restriction (`i + g * xbar == c`) to 2e-7 on a few cases, while the naive conditional-intercept recast is a different model (MLR 0.882 against 0.808, MLM 0.714 against 0.793); not admitted, and lavaan is not shown to disagree. A third reason is the post-fit stationarity certificate (a safety net; no real model tripped it, at most 2.5e-9 over 19 shapes). `"MLR"` reports `NA` with `medfit_warning_mlr_fixed_x` (reason text in `diagnostics$mlr$unsupported`) in those shapes only when a fixed-free covariance exists; a latent model with a written `w ~~ 1*w` and no such covariance runs and equals lavaan (3.9e-7), and the MLM family still refuses it before the fit (conservative; bypassed it equals lavaan to 2.5e-6). `"MLR"` also has the degenerate-numerator guard (Open Question 8).
- **Evidence:** 1,344 QA cells against the recast model; QA's own hand derivation; planted defects M1 to M13 (the constraint-projection survivor M4 fixed in `2a479fe2`); gate `mlr-partial` (164 rows) and `sem-mlr-partial-calibration.R`; independent oracle QA PASS.
- **Calibration (criterion 3, accepted by the maintainer 2026-12-11 on the lavaan-equivalence evidence; `"MLR"`'s own interval excludes 0.05 in some cells, so the criterion as written is not met for MLR):** `"MLM"` and `"MLMV"` contain 0.05 in every QA cell; `"MLR"` rejects 0.054 to 0.077 (0.077, 0.060, 0.057 at n = 500, 2000, 10000), identical in decision to lavaan's `"MLR"` on the recast model in 8,000 of 8,000 paired datasets. Cite that equivalence, not the gate's MLR band (set after seeing 0.088).
- **Documented, not refused:** a free exogenous variable's own mean SE equals lavaan's SE of the fitted mean at the fixed sample means (0.988 to 1.013 of the raw-x intercept SE, 0.906 to 0.941 of the marginal SE), its variance SE is up to 16 percent below the marginal one (ML up to 17 percent, pre-existing).
- **Docs:** NEWS Behavior change (release 0.23.0, GitHub-only first; DESCRIPTION not bumped), `?fit_sem`, `?"medfit-syntax"`, `model-sem.qmd`, `methods-sem.qmd`, `guide-changes.qmd`, CLAUDE.md. D5/D6 merged in #628 and the D8 probe in #629.
