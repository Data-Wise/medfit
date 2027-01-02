# medfit specs, plans and decision ledgers

Updated 2026-12-18 (the second table lists every Markdown file that the first table does not; the folder also holds `CRITERIA-native-experimental-exit-2026-10-17.csv`, `REPORT-session-close-2026-10-11.html` and the `evidence/` and `workflow/` folders). Each file's own `Status:` line is authoritative; this index is a map.

| File | Kind | Status |
|---|---|---|
| `SPEC-lm-serial-extractor-2026-05-31.md` | spec | implemented (2026-05-31) |
| `SPEC-parallel-extractor-2026-06-03.md` | spec | implemented, #36/#37 (Ext A) |
| `SPEC-interaction-fourway-2026-06-03.md` | spec | implemented, #38/#39/#40 (Ext B) |
| `BRAINSTORM-ext-c-phase4-decisions-2026-08-22.md` | brainstorm | historical |
| `BRAINSTORM-medfit-mediationverse-next-features-2026-08-22.md` | brainstorm | source for Ext D (multilevel) and Ext E (longitudinal); not yet specced |
| `BRAINSTORM-version-and-mstar-2026-08-22.md` | brainstorm | historical |
| `GRILL-engine-adapter-architecture-2026-08-22.md` | decision ledger | decided (Ext C; C.1 CMAverse blocked) |
| `SPEC-engine-adapter-architecture-2026-08-22.md` | spec | implemented, #59 (Ext C, 0.4.0) |
| `SPEC-m-star-argument-2026-08-22.md` | spec | implemented (0.4.0) |
| `GRILL-bundled-example-data-2026-09-23.md` | decision ledger | decided (D1-D8) |
| `SPEC-bundled-example-data-2026-09-23.md` | spec | implemented, #62-#65, #67 (0.5.0) |
| `GRILL-tidy-effect-se-2026-09-23.md` | decision ledger | decided (D1-D7) |
| `SPEC-tidy-effect-se-2026-09-23.md` / `PLAN-tidy-effect-se-2026-09-23.md` | spec / plan | implemented, #70 (0.5.0) |
| `GRILL-joint-mediator-interactions-2026-09-23.md` | decision ledger | decided (G1-G9) |
| `SPEC-joint-mediator-interactions-2026-09-23.md` / `PLAN-joint-mediator-interactions-2026-09-23.md` | spec / plan | implemented, #76/#77 (D8(b), 0.5.0) |
| `SPEC-serial-total-effect-2026-09-24.md` | spec | implemented, #81 (0.5.0) |
| `GRILL-0.5.0-release-2026-09-24.md` | decision ledger | decided; 0.5.0 released GitHub-only 2026-09-25 |
| `REVIEW-multilevel-mediation-2026-09-25.md` | literature review | complete; feeds the Ext D spec (decisions in the GRILL below) |
| `GRILL-multilevel-mediation-ext-d-2026-09-25.md` | decision ledger | decided (D1-D16); module 1 = 2-1-1; D10-D14 triage the adverse reviews |
| `SPEC-multilevel-mediation-2-1-1-2026-09-25.md` | spec | approved 2026-09-25 (revision 2, after two adverse reviews) |
| `ADR-tidy-generics-2027-01-02.md` | decision record | decided (TG-1 to TG-5); medfit side built, RMediation side separate |
| `ADR-residual-covariance-2026-12-31.md` | decision record | decided (RC-1 to RC-28); formula, `lm()`/`glm()` and SEM side, the identification test and the record of SEM residual variances built |
| `GRILL-residual-cov-decisions-2026-12-31.md` | decision ledger | decided (7 questions) |
| `SPEC-parallel-residual-covariance-2026-12-30.md` | spec | version 5; built (#859, #860, #862, #864, #868, #869, #871, #872), except formulas under `engine = "sem"` (R5), smaller engine differences and defect 8 |
| `GRILL-parallel-mediator-covariance-2026-12-29.md` | decision ledger | decided (4 questions); later decisions in the ADR |
| `RESEARCH-formula-correlated-residuals-2026-12-29.md` | research | basis of the specification; superseded where the ADR differs |

(The 2-1-1 cluster mediation spec above shipped in 0.6.0; later work is in the second table.)

## Other files in this folder (generated 2026-12-18)

Title is the first heading; status is the first `Status` line within the first 80 lines, shortened at a word boundary. Read the file for the full text.

| File | Kind | Title | Status |
|---|---|---|---|
| `ADR-docs-release-pipeline-2026-11-12.md` | adr | ADR: how medfit documents are created and updated for every release | ACCEPTED, 2026-11-12 (stage 4 of the docs pipeline; accepted by the maintainer in chat on 2026-11-12, PR #439 merged as ... |
| `ADR-engine-vocabulary-and-controls-2026-11-12.md` | adr | ADR: engine vocabulary, tuning controls and provenance | (no Status line) |
| `ADR-native-defaults-2026-10-24.md` | adr | ADR: the native engine's defaults for fixed_x and meanstructure | (no Status line) |
| `ADR-native-solver-and-engines-2026-10-23.md` | adr | ADR: the solver behind the built-in SEM engine, and which engine to use when | (no Status line) |
| `ADR-numerical-conventions-2026-12.md` | adr | ADR: numerical conventions | PROPOSED, 2026-12-15 (draft for maintainer review; no R code, test or CI change; the one CLAUDE.md pointer line was |
| `ADR-twolevel-oracle-tolerances-2026-11-18.md` | adr | ADR: tolerances for the two-level oracles | DECIDED, 2026-11-18 (task U1 of planning/PLAN-multilevel-remainder-2026-11-18.md; unblock condition U1 of |
| `BRAINSTORM-cran-platform-guards-2026-11-30.md` | brainstorm | BRAINSTORM: catching platform-only CRAN test failures before submission (2026-11-30) | (no Status line) |
| `BRAINSTORM-fixed-x-default-2026-10-24.md` | brainstorm | BRAINSTORM: fixed_x = TRUE as the default of the native engine (2026-10-24) | (no Status line) |
| `BRAINSTORM-medfit-0-8-0-2026-10-11.md` | brainstorm | BRAINSTORM: medfit 0.8.0 (native SEM hardening, lavaan comparison, consistency, ecosystem ... | (no Status line) |
| `BRAINSTORM-native-mean-structure-2026-10-12.md` | brainstorm | BRAINSTORM: Mean structure for the native SEM engine | (no Status line) |
| `BRAINSTORM-optimizer-quality-control-2026-10-23.md` | brainstorm | Brainstorm: optimizer quality control as models are added, and where it is recorded | (no Status line) |
| `BRAINSTORM-release-0.19.0-2026-11-16.md` | brainstorm | Brainstorm: the medfit 0.19.0 release (2026-11-16) | brainstorm, decided scope. Nothing here authorizes a release, a tag, a main merge or a GitHub release; the |
| `BRAINSTORM-semopy-oracle-2026-10-24.md` | brainstorm | BRAINSTORM: semopy as a third independent oracle in medfit quality control (2026-10-24) | (no Status line) |
| `DRAFT-missingmed-D5-adapter-changes-2026-10-25.md` | draft | Draft: missingmed D5 adapter change list (2026-10-25) | (no Status line) |
| `EXPLAIN-native-optimizer-and-outer-check-2026-10-20.md` | explain | Native optimization and an outer check | (no Status line) |
| `FEASIBILITY-medfit-0-8-0-additions-2026-10-11.md` | feasibility | FEASIBILITY: three additions to the 0.8.0 plan | (no Status line) |
| `GAP-docs-model-pages-2026-10-10.md` | gap | Gap analysis: model pages and a cookbook menu for the medfit site | analysis only, nothing built. Date 2026-10-10. Requested as: gap analysis for the docs, an item menu on the website for the ... |
| `GRILL-0.11.0-release-2026-10-17.md` | grill | GRILL: medfit 0.11.0 release and S7 1.0 readiness (2026-10-17) | (no Status line) |
| `GRILL-0.8.0-release-2026-10-11.md` | grill | GRILL: medfit 0.8.0 release (T23) | (no Status line) |
| `GRILL-249-comparison-engines-2026-10-21.md` | grill | GRILL: #249 comparison engines for constrained LR fits (2026-10-21) | (no Status line) |
| `GRILL-276-solver-slice-2026-10-21.md` | grill | GRILL: #276 after slice 1 (2026-10-21) | (no Status line) |
| `GRILL-504-twin-certificate-2026-11-21.md` | grill | GRILL: the #504 twin certificate and the multilevel follow-ups (2026-11-21) | (no Status line) |
| `GRILL-constrained-lr-solver-2026-10-19.md` | grill | GRILL: medfit solver plan v2 (2026-10-19) | (no Status line) |
| `GRILL-cran-0222-release-2026-11-30.md` | grill | GRILL: 0.22.2 CRAN fix release (2026-11-30) | (no Status line) |
| `GRILL-medfit-0-7-0-release-2026-10-10.md` | grill | GRILL: medfit 0.7.0 release plan (S24) | (no Status line) |
| `GRILL-medfit-0-8-0-2026-10-11.md` | grill | GRILL: medfit 0.8.0 open questions | (no Status line) |
| `GRILL-native-experimental-exit-2026-10-17.md` | grill | GRILL: exit criteria for the native engine's "experimental" label (0.11.0 plan T5) | DECIDED 2026-10-17 by the author. Criteria file: CRITERIA-native-experimental-exit-2026-10-17.csv |
| `GRILL-native-fixed-x-2026-10-13.md` | grill | GRILL: native fixed_x (medfit) | (no Status line) |
| `GRILL-native-four-way-2026-10-12.md` | grill | GRILL: native four-way plan (medfit 0.10.0) | (no Status line) |
| `GRILL-native-mean-structure-2026-10-12.md` | grill | GRILL: native mean structure (medfit) | (no Status line) |
| `GRILL-native-sem-engine-medfit-2026-10-08.md` | grill | GRILL: native nloptr SEM engine, medfit-side open branches | (no Status line) |
| `GRILL-native-sem-implementation-2026-10-09.md` | grill | GRILL: native SEM implementation plan (medfit 0.7.0) | (no Status line) |
| `GRILL-open-items-after-623-2026-12-08.md` | grill | GRILL: open items after PR #623 (2026-12-08) | (no Status line) |
| `HANDOFF-rmediation-mbco-on-mbco_sem-2026-10-11.md` | handoff | HANDOFF: RMediation MBCO on medfit's mbco_sem() | (no Status line) |
| `IMPL-restoration-bound-2026-10-23.md` | impl | Implementation plan: bound the status -4 restoration (2026-10-23) | (no Status line) |
| `LIT-bootstrap-diagnostics-boot-2026-12-16.md` | lit | Bootstrap diagnostics: what boot and similar packages offer medfit | (no Status line) |
| `LIT-multilevel-mediation-2026-11-10.md` | lit | Literature review: multilevel mediation, two-level SEM and the #394 plan | (no Status line) |
| `LIT-multilevel-novelty-check-2026-11-21.md` | lit | Novelty check: which open multilevel questions could yield new results | (no Status line) |
| `LIT-multilevel-novelty-check-complete-2026-11-21.md` | lit | Novelty check, second pass: multilevel indirect-effect candidates | (no Status line) |
| `LIT-multilevel-sem-gaps-2026-11-11.md` | lit | Literature review: multilevel SEM, research gaps, medfit implementation gaps and new ideas | (no Status line) |
| `NOTE-D1-outcome-ledger-2026-10-22.md` | note | D1 outcome ledger: implementation and review scope | (no Status line) |
| `NOTE-D2-literal-certificates-2026-10-22.md` | note | D2 literal zero/nonzero certificates — 2026-10-22 | (no Status line) |
| `NOTE-D3-branch-map-2026-10-22.md` | note | D3 — duplicate maps and raw cap | (no Status line) |
| `NOTE-D4-post-fit-evidence-2026-10-22.md` | note | D4 local checkpoint | (no Status line) |
| `NOTE-compare-lr-fixed-set-2026-10-24.md` | note | NOTE: how compare_lr() represents a fixed exogenous set and a mean structure (T4a spike) | (no Status line) |
| `PLAN-checkpoint2-missingmed-consumer-rerun-2026-10-25.md` | plan | Plan: Checkpoint 2 for D1-D4 (missingmed consumer rerun and OpenBLAS gates) | draft, 2026-10-25. Part of planning/PLAN-missingmed-evidence-D1-D4-2026-10-24.md (Checkpoint 2). Starts when |
| `PLAN-compare-lr-249-2026-10-21.md` | plan | Plan: compare_lr(), comparison engines for constrained LR fits (#249), 2026-10-21 | (no Status line) |
| `PLAN-constrained-lr-solver-2026-10-19.md` | plan | Plan: constrained LR fits in medfit's native SEM engine (#213), v2 (2026-10-19) | approved 2026-10-19 (see §7); revised after the adversarial review (codex-review-solver-2026-10-19/review.md; Claude's |
| `PLAN-docs-audit-2026-10-14.md` | plan | PLAN: documentation and website audit (medfit 0.10.0) | (no Status line) |
| `PLAN-engine-adversarial-review-2026-10-20.md` | plan | Plan: Codex adversarial engine review, triage and implementation (2026-10-20) | (no Status line) |
| `PLAN-fit-lmer-formula-error-2026-10-08.md` | plan | PLAN: clear error for random-effect terms in fit_mediation(engine = "lmer") formulas | (no Status line) |
| `PLAN-fix-mixed-constraint-jacobian-2026-10-10.md` | plan | Plan: fix the mixed equality and inequality Jacobian in the native SEM engine | implemented 2026-10-10 (tests first, red on the old source, green after the fix; see the PR). One plan deviation: the ... |
| `PLAN-floor-comparator-276-2026-10-21.md` | plan | PLAN: independent floored-profile comparator for the floor fixture (#276, slice 1) | revised after Codex adverse review (4 findings accepted, see end), 2026-10-21. Branch docs/plan-floor-comparator-276 (plan only ... |
| `PLAN-medfit-0-7-0-release-2026-10-10.md` | plan | PLAN: medfit 0.7.0 release execution (S24) | (no Status line) |
| `PLAN-multilevel-mediation-2-1-1-2026-10-08.md` | plan | Plan: multilevel mediation, module 1, cluster-level treatment (2-1-1) | (no Status line) |
| `PLAN-multilevel-mediation-2026-11-10.md` | plan | Plan: joint two-level mediation for 1-1-1 designs (issue #394) | (no Status line) |
| `PLAN-native-factor-covariates-2026-10-14.md` | plan | PLAN: factor covariates in the native engine (0.11.0 headline) | (no Status line) |
| `PLAN-native-fixed-x-2026-10-13.md` | plan | PLAN: fixed_x for the native SEM engine (bundled into 0.9.0) | (no Status line) |
| `PLAN-native-four-way-2026-10-12.md` | plan | PLAN: Four-way decomposition via the native engine, 0.10.0 | U0 merged (#168 f4bc0e1, follow-up #169 bdeab4b). The 0.9.0 gates are met: observed mean structure merged as #174 (8681083) and ... |
| `PLAN-native-mean-structure-2026-10-12.md` | plan | PLAN: Native mean structure, 0.9.0 (observed intercepts) | (no Status line) |
| `PLAN-native-sem-implementation-2026-10-09.md` | plan | PLAN: native SEM engine implementation (medfit 0.7.0) | (no Status line) |
| `PLAN-native-sem-review-fixes-2026-10-08.md` | plan | PLAN: address the adversarial review of the native SEM engine docs | (no Status line) |
| `PLAN-optimizer-robustness-2026-10-20.md` | plan | Native SEM optimizer robustness plan (2026-10-20) | (no Status line) |
| `PLAN-sem-plan-fixes-2026-10-09.md` | plan | PLAN: apply the three reviews to the native SEM plan, and fix the lavaan-route names bug | (no Status line) |
| `PR-BODY-fiml-g0-g2-2026-11-08.md` | pr |  | (no Status line) |
| `PR-BODY-fiml-g3-parallel-covariates-2026-11-08.md` | pr |  | (no Status line) |
| `PR-BODY-fiml-serial-s1a-2026-11-09.md` | pr |  | (no Status line) |
| `PR-BODY-fiml-serial-s1b-2026-11-09.md` | pr |  | (no Status line) |
| `PR-BODY-fiml-serial-s2-2026-11-09.md` | pr |  | (no Status line) |
| `PR-BODY-fiml-serial-s3-2026-11-09.md` | pr |  | (no Status line) |
| `PR-BODY-fiml-serial-s4-2026-11-09.md` | pr |  | (no Status line) |
| `PROPOSAL-development-throughput-2026-11-23.md` | proposal | Speeding up medfit development | (no Status line) |
| `PROPOSAL-more-articles-2026-10-10.md` | proposal | PROPOSAL: more articles for the medfit site | decided 2026-10-10 (see Decision below); nothing built. |
| `REPORT-rmediation-mbco-x0-2026-10-10.md` | report | Report for RMediation's author: mbco() example labels and a nonlinear-constraint optimum | FILED 2026-10-10 as Data-Wise/rmediation#35 (title: "mbco() example: path labels shift when endVar includes x; nonlinear ind1 == ... |
| `RESEARCH-redundant-constraints-2026-10-11.md` | research | Research: redundant constraints in the native SEM engine (audit F1, plan T6) | (no Status line) |
| `RESULT-checkpoint2-missingmed-rerun-2026-10-25.md` | result | Result: Checkpoint 2, missingmed consumer rerun (2026-10-25) | (no Status line) |
| `RESULT-qc-0.14.1-d1-d4-2026-10-25.md` | result | Result: QC record of the 0.14.1 D1-D4 evidence contract (2026-10-25) | (no Status line) |
| `RESULT-qc-0.15.0-native-defaults-flip-2026-10-26.md` | result | RESULT: quality control of the 0.15.0 native defaults flip | (no Status line) |
| `SCOPE-IG2-cluster-robust-se-2026-11-19.md` | scope | Scope note: IG2, cluster-robust (sandwich) standard errors for the native two-level fit ... | (no Status line) |
| `SCOPE-IG3-twolevel-tests-2026-11-19.md` | scope | Scope note: IG3, optional tests for the native two-level fit | (no Status line) |
| `SPEC-0-15-release-2026-10-26.md` | spec | SPEC: medfit 0.15.0 (native defaults flip) | (no Status line) |
| `SPEC-0-18-release-2026-11-13.md` | spec | SPEC: medfit 0.18.0 (engine vocabulary, controls and provenance) | (no Status line) |
| `SPEC-0-25-release-2026-12-20.md` | spec | SPEC: medfit 0.25.0 (valid two-level comparisons and sem-engine correctness) | draft, for `/goal` |
| `SPEC-IG5-twolevel-parallel-2026-11-15.md` | spec | Spec: IG5, parallel mediators in the two-level (1-1-1) lavaan adapter | (no Status line) |
| `SPEC-equation-provenance-750-2026-12-25.md` | spec | SPEC: record how each regression was fitted (#750) | implemented 2026-12-25 (#790) |
| `SPEC-fiml-generic-kernel-2026-11-08.md` | spec | Scope | draft, specification and oracles only; no production change |
| `SPEC-gate-harness-hardening-2026-10-11.md` | spec | Spec: harden the gate driver (plan T3b; Codex review findings 1 and 4) | (no Status line) |
| `SPEC-glm-observation-level-args-2026-10-11.md` | spec | Spec: fit_mediation() must apply row-level arguments to the original rows (plan T5b ... | (no Status line) |
| `SPEC-native-defaults-2026-10-24.md` | spec | SPEC: fixed_x = TRUE and meanstructure = TRUE as the native engine's defaults | (no Status line) |
| `SPEC-native-factor-covariates-2026-10-14.md` | spec | SPEC: factor covariates in the native engine (fit_sem(), fit_mediation(engine = "native")) | (no Status line) |
| `SPEC-native-fixed-x-2026-10-13.md` | spec | SPEC: fixed_x for the native SEM engine | (no Status line) |
| `SPEC-native-mean-structure-2026-10-12.md` | spec | SPEC: Mean structure for the native SEM engine | merged (#174, 8681083, on dev, unreleased; the GRILL and plan amend it where they differ) / Date: 2026-10-12 / Target: 0.9.0 ... |
| `SPEC-refcard-cookbook-2026-10-08.md` | spec | SPEC: refcard and cookbook for medfit | (no Status line) |
| `SPEC-sem-grammar-2026-10-08.md` | spec | SPEC: frozen grammar and parameter table for the native SEM engine ("medfit model syntax") | (no Status line) |
| `SPEC-sem-grammar-amendment-intercept-term-2026-10-13.md` | spec | SPEC AMENDMENT (APPROVED): intercept as a term in a regression, y ~ 1 + x | (no Status line) |
| `SPEC-sem-grammar-amendment-product-2026-10-12.md` | spec | SPEC AMENDMENT (APPROVED): : product term in the native SEM grammar | (no Status line) |
| `SPEC-sem-plan-fixes-2026-10-09.md` | spec | SPEC: fixes to the native SEM implementation plan, from three reviews | (no Status line) |
