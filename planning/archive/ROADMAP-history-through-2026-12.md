# Roadmap history and earlier board snapshots (through 2026-12-18)

Moved out of `planning/medfit-roadmap.md` on 2026-12-18 (docs gap analysis, WP4). These sections are history: none is the
current queue. The live priorities are in the roadmap's [current board](../medfit-roadmap.md#current-board). Relative links were rebased for this folder.

### Earlier board snapshots

**Reconciliation 2026-12-11 (supersedes the 2026-12-08 entry on the Estimators row, MLMVS, the MLR partial-`fixed_x` defect and the "Open" list).** Evidence: `git log origin/dev`, PRs #624 to #630.
- **Merged to `dev`, unreleased:** #624 (robust-difference warning, grill D9), #625 and #626 (`estimator = "MLMVS"` and its degenerate-scaling guard), #627 (ledger: the HC3-type native SE default is back to gated, D3), #628 (`settings =` argument and the lavaan-difference note in `print()` and `summary()` of `SEMFit`, D5/D6), #629 (the lavaan-comparison Estimators row is scope-aware and reads Supported, D8), #630 (D1: MLR scaled statistic with a partial `fixed_x` subset now equals lavaan's recast; MLM, MLMV and MLMVS run recursive partial subsets; latent, nonrecursive and fixed-or-tied-mean cases stay refused as a scope limit).
- **Known issue (2026-12-12), lavaan 0.7.4:** merged since this entry: #631 (this entry), #632 (the `logLik` note), #633 (the monthly lavaan-drift gate, own `drift` and `drift-issue` jobs) and #634 (the latent constrained mean-parity cell: lavaan 0.7.4 leaves `cp = a*b` violated by 4.35e-7 and reports the lower chi-square 45.620240, medfit's feasible optimum is 45.620254761, medfit is correct; the test bound is relaxed and the feasible optimum pinned). The full suite under lavaan 0.7.4 still showed 38 failures and 3 errors in 8 other files, all passing under 0.7.3 (`compare_lr` fixed-set and retained-null, the LR moves about 1e-5; the `test-twolevel-*` files, where an algebraic equality across levels is no longer detected). They are open in PR #635 and are a **known issue, not a release blocker**: the maintainer's rule is that lavaan is the comparison, not the target, so lavaan-agreement checks become classed warnings, medfit-against-independent-oracle checks stay hard failures, and the two-level adapter keeps only the smallest change that keeps its result correct. The affected tests are local-only, so hosted CI and CRAN checks are not affected; the local full-run receipt records them as a known item. The release is 0.23.0.
- **Lavaan parity table, now 11 Supported, 4 Partial, 5 Unsupported, 1 Different by design:** the Estimators row is Supported with the in-family scope stated (ML, MLR, MLF, MLM, MLMV, MLMVS; least-squares and categorical estimators are out of scope).
- **Open:** (1) DONE, #632 merged: `print()` and `summary()` of `SEMFit` flag a `logLik` not comparable with lavaan for endogenous-product fits; (2) DONE: the monthly lavaan-drift watch. The monthly-only gate `lavaan-drift` (`tests/sim/lavaan-drift-gate.R`) compares the current CRAN lavaan with the expectations in `tests/sim/lavaan-drift-expected.csv` (95 items, recorded with lavaan 0.7.4: version, resolved defaults per probe case and estimator, information flips, the ML-family statistics and SEs on a fixed-seed fixture) and re-runs the live medfit-against-lavaan probes; in `qc-monthly` the gate runs in its own `drift` job and a `drift-issue` job opens one deduplicated issue per drift (a timed-out `rest` shard cannot stop either; the `rest` gates themselves now run in three time-balanced shards, `rest-1` to `rest-3`, so the monthly record is complete: a single `rest` shard had reached 74 of 75 min on 2026-12-02 and timed out with the two newest gates; known limit, not fixed: a gate that crashes before writing its result file is still listed FAIL (and alerts), but `qc_metrics()` then reads the committed baseline file for its metric, so that row's metric is stale; a fix needs a run-stamped result check and a hosted run), and a lavaan version bump also fires the existing environment issue. Re-record with `Rscript tests/sim/lavaan-drift-gate.R --record`; (3) the scaled difference test for `anova()` and `mbco_sem()` under MLR, MLM, MLMV and MLMVS (not implemented); (4) D3/D4: the HC3-type default stays gated until the definition for recursive observed models is derived and checked against `sandwich::vcovHC(type = "HC3")`, then a calibration study; (5) the QA observation that MLR sandwich SEs ran too small under heavy tails is unverified, no task; (6) MLM, MLMV and MLMVS with an intercept equality differ from lavaan by 1e-3 to 4e-3 (pre-existing, no task); (7) the release grouping (the 0.22.2 CRAN upload stays held for CRAN's email; D1 to D9 bundle as 0.23.0, the maintainer's call).

**Reconciliation 2026-12-08 (supersedes the 2026-12-07 entry on lavaan parity and open work).** Evidence: `git log origin/dev`, PR #623, the plan `PLAN-partial-rows-in-scope-parity-2026-12-07.md`.
- **Merged to `dev`, unreleased:** PR #623 (`9a729eaa`, squash, 2026-12-08): `estimator = "MLF"`, `"MLM"` (Satorra-Bentler) and `"MLMV"` (scaled-and-shifted) in the native sem engine, new `glance()` column `shift_parameter` (MLMV only), the `mlfamily` gate (148 rows, 13 mutants) and the lavaan oracle probe `planning/studies/ml-family-probe/`. Full suite on the PR head: FAIL 0, PASS 24417. Two independent adversarial reviews found no blocker; their findings were fixed before the merge. The OpenBLAS platform run waits for the release PR to `main`.
- **Lavaan parity table, now 10 Supported, 5 Partial, 5 Unsupported, 1 Different by design:** the Estimators row stays Partial (MLMVS, least-squares and categorical estimators are not offered); the "Nested model comparison" row moved to Partial because `anova()` and `mbco_sem()` on MLR, MLM and MLMV fits are the plain ML difference while lavaan's `lavTestLRT` scales it (not implemented).
- **Decisions (maintainer, 2026-12-07):** "full support" means everything lavaan offers for continuous path models inside medfit's mediation scope (categorical outcomes, multiple groups, three-level and random-slope two-level, latent means out of scope); a row whose remaining gaps are out of scope may read Supported with the scope stated; the product-term global test stays `NA` (lavaan reports the restricted statistic, which tests one omitted path).
- **Reviews (2026-12-08, later):** two independent adversarial reviews (Opus, Codex) of the plans and derivations found blockers in the partial-`fixed_x` and HC3 decisions. The partial-`fixed_x` fix now has an exact oracle (lavaan recast model) for the nuisance-saturated recursive case; the HC3-type sandwich default is gated on an unresolved definition (research, kept private) and a calibration study and needs a maintainer re-decision; the QA SE/SD ratios and lavaan difference-test figures are unreplicated. See `planning/specs/GRILL-open-items-after-623-2026-12-08.md` (rows marked [revised]).
- **Open:** (1) MLMVS, the last in-family estimator (PR in flight on `feature/mlmvs`, not merged; the Estimators row stays Partial under its live probe, so the flip to Supported with a stated scope is a separate decision); (2) the scaled difference test for `anova()` and `mbco_sem()` under MLR, MLM and MLMV; (3) MLR returns a wrong scaled statistic for a partial `fixed_x` subset (factor 1.599 against lavaan's 0.655 on one model, found by QA; MLM and MLMV refuse that case): a released-estimator defect with no task yet; (4) a QA observation that medfit's MLR sandwich SEs ran too small under heavy tails in a 600-replication check: not verified, no task; (5) next rows of the plan: product-term class widening, the cheap two-level lifts (`fixed_x`, `meanstructure`, expected information), then FIML (unauthorized). CRAN, K2 reader sessions and the other items of the 2026-12-07 entry are unchanged.

**Reconciliation 2026-12-07 (supersedes the board entries of 2026-11-21 to 2026-11-27 on open work, the lavaan-parity "next" line and every "CRAN hold (#83)" statement).** Evidence: `git log origin/dev`, `.STATUS`, the CRAN check page read 2026-12-08 04:50 CET, Gmail read 2026-12-07.
- **Released, GitHub-only:** 0.22.0 (tag `v0.22.0` at `e419c1f7`, release PR #587, 2026-11-29): the native between-level variance default is retained after the S4b evaluation, and P2(b) is closed by keeping the `NA` global test for product models with an endogenous factor (population argument in `PLAN-lavaan-parity-0.21.0-2026-11-24.md`; a replacement test is optional future research). 0.22.1 (tag `v0.22.1` at `0eb6f0e7`, #592, 2026-11-29): mobile homepage and upgrade documentation. 0.22.2 (tag `v0.22.2` at `8473a63f`, #597, 2026-12-01): a test-only fix, with `R/`, `man/` and `NAMESPACE` identical to 0.21.3 (#594, #595). `dev` is 0.22.2.9000.
- **CRAN:** accepted 0.21.3 (published 2026-11-28), so the #83 hold is superseded. Later releases stay GitHub-only until a submission. The five 0.3.2 rows (the S7 issue, deadline 2026-12-11) read 0.21.3 OK on 2026-12-06. Three macOS rows (`r-release-macos-x86_64`, `r-oldrel-macos-arm64`, `r-oldrel-macos-x86_64`) still ERROR on 0.21.3 at `test-sem-product-token.R:162:3`, the locale-sort test that 0.22.2 skips through `collation_is_c()`; the fix is unproven until CRAN rechecks. The upload from the detached tag `v0.22.2` is the maintainer's and waits for CRAN's email (decided 2026-12-06); no reply to the 2026-12-02 email as of 2026-12-07.
- **Lavaan parity** (the feature table in `vignettes/articles/lavaan-comparison.qmd`, 21 rows; a test checks each status against a live probe): 11 Supported, 4 Partial (estimators, missing data, product terms, two-level), 5 Unsupported (several modifiers on one term, multiple groups, categorical outcomes, fit indices, standardized estimates and the rest), 1 Different by design (information matrix). The parity plan holds no open implementation task. Postponed and unscheduled: fit indices (T2) and their scaled forms, modification indices (T5), T1, T3, T4, the P3 two-level refusal lifts; not planned: multiple groups and categorical outcomes (backlog B3); latent means wait for 1.0. A later plan must pick up fit indices first and re-triage; it is unwritten.
- **Open:** the CRAN upload and the macOS recheck above; K2 reader sessions for the website; unchanged: FIML statistical admission unresolved, S4 and S5 NO-GO (issue #394), IG4 and IG6 NO-GO. The branch audit rows 7 and 9 of `PLAN-followups-0.22.2-2026-12-01.md` wait on the maintainer.

**Reconciliation 2026-11-21 (supersedes the 2026-11-17 line on open work).** Merged to `dev` since 0.19.0, all
experimental and unreleased: the multilevel remainder's sim-independent tasks
([plan](../PLAN-multilevel-remainder-2026-11-18.md)): U1 tolerances (#482), U3 three-way oracle (#483), the U2 and S4-dec
decisions, S4a native two-level fit (`fit_sem(cluster = )`; #486, #489, #491 to #493, refusals #495), IG2 cluster-robust
SEs (#499), IG3 T-A `mbco_sem()` on two-level fits (#501) and T-B `twolevel_equal_indirect()` (#502, #505, #507);
sem-engine wording (#496, #497); ADR 4b boundary evidence (#509). The few-clusters study ran T5 (#480, #490) and T6
(#484, #485; 169,000 datasets on Hopper). **Next release gate:** M2 decided 2026-11-21, T7 dropped -> T8 (U4
package) -> release checklist; S4b is out of the next release (decided 2026-11-21). Deferred: two-level `compare_lr()` (IG3 D6), serial two-level
mediators (IG5s, decision only). Unchanged: IG4 and IG6 NO-GO, FIML admission unresolved, CRAN on hold (#83). Open PR:
#470 (rforge non-publishing branch).

**Reconciliation 2026-11-23 (supersedes the 2026-11-21 line on open work and the release gate).** Merged to `dev` since
2026-11-21: T8, the few-clusters decision table and U4 package (#520; U4 marked met, with limits: no cluster-bootstrap
arm beyond six pilot cells, the lavaan P1 arm a proxy); the 0.20.0 release grill (#521,
[decisions](../DECISIONS-0.20.0-release-grill-2026-11-23.md), R20-1 to R20-5); the few-clusters note and the Known limits
draft (#522); the local verification runner (#519) and the rforge non-publishing branch declaration (#470). Listed as
merged-dev on 2026-11-23, released in 0.20.0 on 2026-11-24: S4a (#486, #489, #491 to #493, #495), IG2 (#499), IG3 (#501, #502, #505, #507) and T8 (#520). **0.20.0 is
released** (2026-11-24, tag `v0.20.0` at `4739e8e7`, release PR #526; authorized by the maintainer in words on 2026-11-23, "Release"): checklist
[PLAN-0.20.0-release-checklist-2026-11-21.md](../PLAN-0.20.0-release-checklist-2026-11-21.md). Still out of it: S4b
(next cycle), T7 (dropped), two-level `compare_lr()`, serial two-level mediators (IG5s); IG4 and IG6 NO-GO, FIML
admission unresolved, CRAN on hold (#83).

**Board 2026-11-26 (0.21.1 released).** Released in 0.21.1 (tag `v0.21.1` at `0bca3ee5`, release PR #556, GitHub-only; 14 hosted checks green, `main` CI green, tagged-install smoke passed): no R changes since 0.21.0; the 17 longest test files skip on CRAN, test warnings removed (#553), cookbook recipe 25 (#552). `dev` is 0.21.1.9000 (back-merge). CRAN: 0.21.1 is not yet submitted (a 0.21.1.9000 upload from `dev` was confirmed by mistake and a withdrawal email was sent 2026-11-26; resubmit from the tag, record in `PLAN-0.21.1-release-checklist-2026-11-26.md` R10); #557 and #558 (stray `testthat-problems.rds` removed from `dev`). CI speed in flight: parallel test workers (T3), `gates (rest)` sharding (the release-PR critical path, 58 to 97 min), research note on a branch. Next: parallel test workers (T3 of `PLAN-ci-test-speed-2026-11-25.md`), 0.22.0 per `PLAN-lavaan-parity-0.21.0-2026-11-24.md`.

**Board 2026-11-26 (0.21.0 released).** Released in 0.21.0 (tag `v0.21.0` at `cc84770c`, release PR #545, GitHub-only; all 14 hosted
checks green on the release PR head, `main` CI green, tagged-install smoke passed, CRAN on hold #83): P1a `estimator = "MLR"` with the
Yuan-Bentler scaled chi-square (#542), P2(c) classed product refusals (#540), and tooling and CI (#536, #538, #539, #541, #544, #547).
`dev` is 0.21.0.9000 (back-merge). Next per `PLAN-lavaan-parity-0.21.0-2026-11-24.md`: 0.22.0 (P2(b), P3 lifts) [superseded 2026-12-07: 0.22.0 closed P2(b) and deferred the P3 lifts; see the 2026-12-07 reconciliation]; CI and test speed:
`PLAN-ci-test-speed-2026-11-25.md` (T0 done).

**Board 2026-11-24 (0.20.0 released).** Released in 0.20.0 (tag `v0.20.0` at `4739e8e7`, GitHub-only; hosted checks green on the
release PR head, tagged-install smoke passed): S4a native two-level fit (experimental), IG2 cluster-robust SEs, IG3
`mbco_sem()` and `twolevel_equal_indirect()`, and T8 (the few-clusters records, not shipped code). `dev` is 0.20.0.9000 (back-merge #531).
Not released: S4b (next cycle), T7 (dropped), two-level `compare_lr()`, serial two-level mediators (IG5s); IG4 and IG6
NO-GO, FIML admission unresolved, CRAN on hold (#83). The release-ordering policy is in
[PLAN-development-throughput-2026-11-23.md](../PLAN-development-throughput-2026-11-23.md) (#529).

**Reconciliation 2026-11-17 (supersedes the 2026-11-15 line that IG1 to IG7 and any 0.19.0 scope are
unauthorized).** IG5, parallel mediators in the lavaan two-level adapter (`TwoLevelParallelMediationData`,
experimental), is **merged-dev** (#458 to #465). The few-clusters design-study plan (#464) and harness (#467 to
#469) are merged-dev, internal and not shipped; the study has no results. **0.19.0 is released** (tag `v0.19.0` at `2c334734`,
release PR #472, GitHub-only; IG5 is released),
authorized 2026-11-17 ([checklist](../PLAN-0.19.0-release-checklist-2026-11-16.md), decisions
[R19-1 to R19-5](../DECISIONS-0.19.0-release-grill-2026-11-16.md)). Not in 0.19.0: IG6 and IG7, solver work D-14 and
D-6, serial two-level mediators, FIML statistical admission, CRAN. Open: issue #394 (S4 and S5, NO-GO as written).

**Reconciliation 2026-11-15 (supersedes the release rows below).** 0.17.0 (tag `v0.17.0` at `6b9a943c`,
2026-11-12) and 0.18.0 (tag `v0.18.0` at `6d226fb1`, 2026-11-14) are released, GitHub-only; CRAN stays on hold
(#83). Every row of the 2026-11-11 table marked merged-dev is now **released** in 0.17.0, still numerically verified,
not statistically admitted where it says so; the two-level API is experimental. The 0.17.0 checklist is complete except R6:
its book render passed 2026-11-15 against v0.18.0 only, number checks not run, so R6 is not met for 0.17.0 (no waiver recorded). Closed since: Dependabot #381, #320 (docs only: #453, #454; a
known external-engine limit) and #369. Open: issue #394 (S4 and S5, NO-GO as written). Not authorized and
unscheduled: FIML statistical admission, the multilevel gaps IG1 to IG7, the FIML efficiency baseline, CRAN, and
any 0.19.0 scope.

The 0.16 release/test/docs milestones are complete. Do not reopen them from
historical checklists. Current dispositions:

**Reconciliation 2026-11-11 (delivery states, from `git log origin/dev`).** The statements below that FIML expansion
(FI-G0 onward) is planned or unauthorized are history: the stages are merged to `dev`. `origin/main..origin/dev` is 234 files
(+26,472 / -6,695 lines) with the version still 0.16.0. Nothing below is released or statistically admitted.

| Work | Delivery state | Merged as |
|---|---|---|
| Release guard: every non-`NULL` FIML `source_fit` refused with `medfit_error_fiml_inference_unavailable` | merged-dev | #382 |
| FI-G0 kernel, FI-G1 one or two covariates, FI-G2 parallel mediators | merged-dev, numerically verified, not admitted | #383, #384 |
| FI-G3 serial mediators, saturated and chain, 0 to 2 covariates; serial print and summary | merged-dev, numerically verified, not admitted | #385 to #390, #392 |
| Two-level mediation, lavaan adapter (#394 S0 to S2): class, extraction, effects, `twolevel_statistic()`, O8 oracle, lavaan floor 0.7-3 | merged-dev | #395, #396, #397, #400, #402 to #405 |
| Two-level hardening and the contrast rule (unless both `a` and `b` are equated) with numeric equality detection | merged-dev | #412, #415 |
| Docs: site audit, workflow and architecture guides, `CONTRIBUTING.md`, condition-docs guard; the book moved to a private repository | merged-dev | #393, #403, #410, #416, #417 |
| CI: lint, pkgdown and risk-tier pinned to `ubuntu-24.04`; lint timeout 35 minutes | merged-dev | #411, #414 |
| Native two-level fitter (S4) and latent mediators (S5) | NO-GO as written; not started | issue #394 |
| Multilevel implementation gaps IG1 to IG7 (register, unblock conditions U1 to U5) | planned, nothing authorized | `PLAN-multilevel-implementation-gaps-2026-11-11.md` |
| FIML statistical admission (stage 0 and the 11 variants) | unresolved; nothing submitted | `PLAN-FIML-statistical-admission-2026-11-01.md` |
| 0.17.0 release | **released 2026-11-12** (tag `v0.17.0` at `6b9a943c`); 0.18.0 released 2026-11-14 | `PLAN-0.17.0-release-checklist-2026-11-11.md` (complete) |

Open on 2026-11-11: Dependabot #381; issues #320 and #394. On 2026-11-15 only #394 (retitled to S4 and S5) is open.

1. **Roadmap reconciliation merged via PR #377 (2026-10-31):** one current board and
   [clause-level issue dispositions](../ISSUE-369-reconciliation-2026-10-31.md).
   Issue #369's follow-through is recorded in its 2026-11-15 closure section: #249
   closed 2026-11-11, its solver and standardization clauses are decided (ADR D-14,
   D-6) but not implemented, and #320 remains a known external-engine limitation. FI-B1/FI-B2 are merged to dev; model-expansion implementation is not authorized.
2. **Next-release FIML expansion, planning only:**
   **FIML inference and observed-model expansion**
   ([paired plan](../PLAN-FIML-inference-and-observed-models-2026-10-31.md)):
   FI-B0 contract -> FI-B1 incomplete-row bootstrap -> FI-B2 joint Gaussian
   parameter draws -> FI-G0 generic kernel -> FI-G1 covariates -> FI-G2 parallel
   -> FI-G3 serial. The 11-variant registry includes correlated parallel residuals
   and covariate combinations; every variant needs separate admission evidence.
   **Q12 recorded:** target >=90% per-cell and >=80% complete-stage admission
   power at true coverage .95 / interval availability .98, with lower-performance
   sensitivity reporting; rejection floors are unchanged. **Q13 recorded:**
   first admit inference for the existing simple FIML model, then admit each of
   the 11 approved variants through its own complete, preregistered stage. No
   pooling away failed cells or treating unadmitted variants as supported.
   The [expansion plan](../PLAN-FIML-next-release-model-expansion-2026-11-01.md)
   breaks FI-G0 into bounded steps before covariates, parallel and serial models.
   **FI-G0 to FI-G3 status (2026-11-11):** bounded FIML fitting and extraction for
   one or two covariates, two parallel mediators and two-mediator serial models are
   merged into dev (PRs #383, #384, #385 to #392; `git log` has the commits);
   statistical admission is still pending (the models are verified against lavaan,
   not calibrated for coverage) and source-fit intervals stay withheld.
   The [stage-0 guard design](../PLAN-FIML-stage0-release-guard-2026-11-01.md)
   addresses a candidate if simple-model inference remains unadmitted; the
   [admission plan](../PLAN-FIML-statistical-admission-2026-11-01.md) retains the
   separate statistical decisions and deferred studies.
   The [FI-B0 checklist](../DECISION-FI-B0-existing-model-inference-2026-10-31.md)
   now fixes the API/failure/test contract and three bounded numerical/resource
   defaults. Local read-only review found no blocking design findings; no runtime
   checks were run. The maintainer authorized bounded implementation on 2026-11-01 MST:
   `medfit-implementer` owns code/tests and `medfit-oracle-qa` owns independent QA. The large simulation grid, timing pilot and statistical
   resource agreement are deferred. Q12 and Q13 are recorded (above); the stage-0
   admission study itself is unauthorized, unscheduled and unbudgeted, so
   admission for release stays unresolved.
   PR #377 merged the prior planning packet as `da0d9edc`; `ff200ee9` reconciled
   its status. PR #378 merged the reviewed FI-B0 follow-up into dev as
   `5e845007`; bounded FI-B1/FI-B2 implementation then merged as #379
   (`0bd99134`). Expansion (FI-G0 onward) remains unauthorized, and FI-G0 must
   not merge to dev before the stage-0 decision (plan finding R2).
   The [evidence index](../studies/fiml-inference-gates/README.md) distinguishes
   the preserved historical packet hashes from current reconciliation hashes.
   The [bounded execution plan](../PLAN-FIML-bounded-inference-implementation-2026-11-01.md)
   preserves the implementation and verification history; statistical studies and release remain unauthorized.
   The separate eight-cell
   [FIML efficiency baseline](../PLAN-FIML-release-and-missing-data-followups-2026-10-30.md#d-computational-efficiency-baseline-measurement-before-optimization)
   retains 32 fits per implementation, 64 total with lavaan. No meaningful
   repeated-workflow bottleneck means stop optimization and reassess; no release
   just for a benchmark. It is not a prerequisite for inference design and does
   not cover inference validation. An unaffordable inference pilot requires an
   explicit rebudget/defer decision or a separately authorized measured
   optimization task; it does not silently reopen performance work.

2b. **Multilevel mediation (2026-11-11):** the lavaan two-level (1-1-1) adapter
   (`TwoLevelMediationData`, `twolevel_statistic()`; PRs #396, #397, #400, #403 to
   #405), its hardening (#412) and the contrast rule (#415: the contrast is `NA` only
   when both a and b are equated across levels) are on dev, unreleased. Next steps:
   the contrast rule is done; **S4** (native two-level fitter) and **S5** (latent
   mediators in a two-level model) stay NO-GO as written, per the literature review
   (`specs/LIT-multilevel-sem-gaps-2026-11-11.md`); planning release 0.17.0 is
   not authorized. Implementation gaps (S4, S6, two-level tests, random slopes, more than one mediator) and the conditions
   that unblock S4 are registered in `PLAN-multilevel-implementation-gaps-2026-11-11.md`. The ten-chapter book is a separate private repository, not linked
   from this tree or the website.

3. **Separate ownership:** missingmed reconciles its existing consumer checkpoint
   against the released tag before a thin FIML adapter is considered. Raw-data
   diagnostics are an independent additive scope; MI/IPW/sensitivity views follow
   separately. medfit success does not close missingmed acceptance gates.
4. **Deferred, unassigned:** fixed-X/weighted FIML, robust/expected SEs,
   profile/MBCO, latent/categorical/multilevel/interaction FIML, correlated serial
   disturbances, unbounded graphs, caching/parallel optimization and CRAN each
   require their own scope and authorization. Row bootstrap, parameter draws
   and the 11 observed-Gaussian variants are now planned design above, not
   deferred and not shipped. Existing complete-data support implies no FIML support.
5. **Progress contract (FI-TRACK, planned only):** use namespaced task IDs,
   per-model/method evidence and separate check outcomes from delivery states.
   Distinguish locally verified, merged-dev, merged-main, released and
   reverted/withdrawn; each completion state requires its named gate/review and
   source/merge/release receipt. Reconcile this board, the active plan, `.STATUS`
   and support claims at checkpoints. No percentage or optimizer success proves
   admission; no new hosted job or automatic issue/publication action is implied.


### Historical release sequence and backlog

The original week-by-week plan is complete. Entries below preserve release/design
history; old dates or incomplete task references are not the current queue:


1. ~~Release 0.6.0 (Ext D module 1)~~ — done 2026-10-09; see `planning/specs/PLAN-multilevel-mediation-2-1-1-2026-10-08.md` and `.STATUS`. Module 2 (1-1-1, random slopes) follows
   Literature review, gaps and ideas for multilevel SEM (2026-11-11): `planning/specs/LIT-multilevel-sem-gaps-2026-11-11.md`.
2. ~~Release 0.7.0 (native SEM engine)~~ — done 2026-10-10; see `planning/specs/PLAN-medfit-0-7-0-release-2026-10-10.md` and `.STATUS`.
3. ~~0.8.0 to 0.10.0 (native SEM hardening, nonlinear constraints, mean structure and `fixed_x`, the `:` product term and four-way)~~ — done 2026-10-11 to 2026-10-14; see `.STATUS`.
3b. ~~**0.11.0 to 0.13.0**~~: released 2026-10-17 to 2026-10-24 (GitHub-only; see `.STATUS`). 0.11.0: factor covariates, S7 compatibility, the #213 fix, the native gates in `tests/sim/run-gates.R`, and dropping the "experimental" label; see `planning/PLAN-0.11.0-scope-2026-10-16.md`. The old note that release/T5e/T6 were open is historical; consult the completed release plan for their final dispositions.
3c. ~~**0.14.0 (released 2026-10-24; 0.14.1 on 2026-10-26): native defaults, warn half.**~~ `fit_sem()` warns once per session when
    `fixed_x` or `meanstructure` is unset; `options(medfit.native_defaults = "0.15")` opts in to the new defaults
    (lenient `fixed_x` subset); pinned-SE fix (R-1); `compare_lr()` accepts `fixed_x` and saturated means in lavaan
    and OpenMx; the native-defaults oracle matrix gate (557 rows, 0 block). T1 to T9 merged (#315-#328), Checkpoints
    A and B approved; T10 and Checkpoint C done (release). Plan:
    `planning/PLAN-0.14.0-native-defaults-2026-10-24.md`.
3d. **0.15.0 released (2026-10-26):** native fixed-X/meanstructure defaults
    flipped; see `PLAN-0.15.0-native-defaults-flip-2026-10-26.md` and NEWS.
3e. **0.16.0 released (2026-10-31 UTC):** bounded FIML, covariance/sign-branch
    corrections and public docs/Chapter 8 shipped. The obsolete defaults option
    was removed. See `PLAN-0.16.0-GitHub-release-2026-10-30.md` for final evidence;
    `SCOPE-0.16-FIML-2026-10-30.md` retains its bounded inclusion contract.
3f. **0.17.0 released (2026-11-12):** the lavaan two-level (1-1-1) adapter, the contrast rule, FIML for covariates,
    parallel and serial mediators (not admitted); see `PLAN-0.17.0-release-checklist-2026-11-11.md`.
3g. **0.18.0 released (2026-11-14):** the sem engine name (`"native"` kept as an alias), `sem_control()`,
    two-level `source_version`, renamed sem engine pages with redirects; see NEWS.
4. **Historical CRAN trigger** — the old 0.5.0 trigger is superseded by the current explicit CRAN hold; no submission is authorized.
5. **Ext C.1 (CMAverse)** — blocked; see `planning/EXTENSIONS-PLAN-2026-06-03.md`
6. **Categorical variables (backlog, added 2026-10-17, none scheduled; each needs a named consumer and an independent oracle before it starts):**

| Item | Today | Why it is its own piece of work | Size |
|---|---|---|---|
| B1 Treatment with k > 2 levels | refused with a numeric error (D9 in `planning/specs/SPEC-native-factor-covariates-2026-10-14.md`); two levels at a time as a 0/1 column | k − 1 `a` paths, so NIE, NDE and PM are defined per contrast against the reference level (relative indirect effects); new classes or a contrast argument on the effect generics; gates against hand-coded dummies and the glm route. The most requested of the three; start with a GRILL on the contrast definition | M-L |
| B2 Categorical mediator | refused, same D9 | the same, on the `b` side, and the interaction and four-way decompositions need a definition for a dummy mediator block | M-L |
| B3 Binary or ordinal endogenous variables in the native engine | the native engine is Gaussian ML; binary and count variables go through `fit_mediation(engine = "glm")`; ordinal is supported by no engine | a different estimator (thresholds, probit or polychoric likelihood, WLSMV-style standard errors): a new likelihood, information and gate layer, with lavaan `ordered =` and OpenMx as oracles | L, weeks |

   Adding B1 to B3 later is additive: each turns a refusal into a feature, so none breaks the API frozen when the label dropped. Documented workarounds: `vignettes/articles/model-native-factors.qmd` (Limits).


---

## Historical status snapshot (2026-10-10; superseded)

This retained snapshot is not the current queue or a live deployment receipt.
Use the [Current board](../medfit-roadmap.md#current-board) for priorities and release dispositions.

**Historical status**: ✅ ALL MVP PHASES COMPLETE + Extensions A, B, C COMPLETE (v0.4.0) + D8(b) (v0.5.0, GitHub + r-universe) → v0.3.2 on CRAN

**Completed**:
- ✅ Phase 1: Package Setup (CI/CD, documentation, Dependabot)
- ✅ Phase 2: S7 Class Architecture (MediationData, SerialMediationData, BootstrapResult)
- ✅ Phase 2.5: Comprehensive Quarto Documentation (4 vignettes, pkgdown website)
- ✅ Phase 3: Model Extraction (lm/glm and lavaan methods)
- ✅ Phase 4: Model Fitting (GLM engine, formula interface)
- ✅ Phase 5: Bootstrap Infrastructure (parametric, nonparametric, plugin, parallel)
- ✅ Phase 6: Generic Functions (coef, vcov, confint, nobs, nie, nde, te, pm, paths, tidy, glance)
- ✅ Phase 6.5: ADHD-Friendly API (med, quick functions)
- ✅ Phase 7 (Ext B): VanderWeele four-way interaction — `InteractionMediationData`, lm/glm + lavaan extraction, delta-method CIs. PRs #38/#39/#40 merged to dev.
- ✅ Phase 7's structural sibling, Ext A (parallel mediation) — `ParallelMediationData`, lm/glm + lavaan extraction, vignette. PRs #34/#36/#37 merged to dev.
- ✅ Phase 8: Polish & Release — v0.3.2 accepted + published on CRAN (2026-07-23)
- ✅ Phase 7c (Ext C): regmedint engine adapter + `m_star` argument (PR #59) → v0.4.0, tagged and released on GitHub 2026-08-23
- ✅ D8(b): `JointMediationData` + `joint_effects()` (#76/#77, 0.5.0)
- ✅ Post-0.4.0 (0.5.0, released 2026-09-25): `mediation_demo` (#62-#67), effect SEs for all classes (#69-#75), Methods and Formulas article (#79), four-way factor covariates (#78), joint SEs with `data =` (#80), serial total effect (#81, behavior change), `confint()` path alias lookup (#82, behavior change); articles evaluate at site build

**Historical availability (2026-10-10)**:
- 🚀 v0.3.2 live on CRAN (known bugs in pinned #83); v0.5.0 on `main`/GitHub/r-universe
- 🎨 pkgdown site deployed at https://data-wise.github.io/medfit/ (0.5.0, including the Methods and Formulas article)

**Historical future-development notes**:
- Next CRAN release (carries 0.5.0's fixes) — trigger open
- Ext C.1: CMAverse adapter — blocked (not on CRAN; simulation-based effects have no slot)
- Ext D module 2 (1-1-1, random slopes, sigma_ab) / Ext E (longitudinal) — brainstormed, not spec'd; Ext D module 1 is built (see Next Actions)
- Phase 7b design (estimation-engine UI) has no standalone increment; `decompose()` shipped, no `Decomposition` class

**Historical review trigger**: after 0.8.0 (obsolete)
**Snapshot date**: 2026-10-10
**Current-board reconciliation**: 2026-10-31 MDT; inference design remains blocked before implementation.

**Board 2026-11-27 (0.21.3 released).** Released in 0.21.3 (tag `v0.21.3` at `1570f220`, release PR #571, GitHub-only; 17 hosted checks green, `main` CI green, tagged-install smoke passed): no change to what any function returns; 33 more test files skip on CRAN (105 s to 53 s locally) after CRAN's pretest measured the Windows check of 0.21.2 at 11 min. Next: the maintainer's win-builder run and CRAN upload.

**Board 2026-11-27 (0.21.3 prep).** CRAN's pretest of 0.21.2 (tag `v0.21.2`, uploaded 2026-11-27) failed on the Windows check time: 11 min against 10 min, tests 452 s. 0.21.3 skips 33 more test files on CRAN (105 s to 53 s locally); checklist `planning/PLAN-0.21.3-release-checklist-2026-11-27.md`.

**Board 2026-11-26 (0.21.2 released).** Released in 0.21.2 (tag `v0.21.2` at `28e809c6`, release PR #566, GitHub-only; 17 hosted checks green, `main` CI green, tagged-install smoke passed, CRAN-mode check of the tag tarball: 1 NOTE, tests 87 s): no change to what any function returns; the CRAN pretest notes and the S7 issue on 0.3.2 are addressed. Next: the maintainer's win-builder run and CRAN upload.

**Board 2026-11-26 (0.21.2 prep).** CRAN pretest of the withdrawn 0.21.1.9000 upload found the Windows check time and an Rd note, and CRAN has an open S7 issue on 0.3.2 (deadline 2026-12-11), so 0.21.2 is prepared on `feature/release-0.21.2` (checklist `planning/PLAN-0.21.2-release-checklist-2026-11-26.md`); it lands after the CRAN-fix PR. Tag, release and upload wait for the maintainer.
