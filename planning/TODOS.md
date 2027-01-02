# TODOS.md - medfit

Active tasks, implementation plan, and progress tracking.

---

## GitHub 0.32.0 · January 1, 2027

[Released](https://github.com/Data-Wise/medfit/releases/tag/v0.32.0) from main at `fc1a3a78` (#875). Notes: [planning/releases/0.32.0/release-notes.md](releases/0.32.0/release-notes.md).

- [x] **Release 0.32.0:** candidate (#874), full release check (GREEN), tests with Suggests hidden, PR to `main`, tag, GitHub release, back-merge.

---

## GitHub 0.31.0 · December 31, 2026

[Released](https://github.com/Data-Wise/medfit/releases/tag/v0.31.0) from main at `d188d6f4` (#866). Notes: [planning/releases/0.31.0/release-notes.md](releases/0.31.0/release-notes.md).

- [x] **Release 0.31.0:** candidate (#865), full release check (GREEN), PR to `main`, tag, GitHub release, back-merge. The covariance feature stays out: its calculation is switched off.

---

## GitHub 0.30.0 · December 29, 2026

[Released](https://github.com/Data-Wise/medfit/releases/tag/v0.30.0) from main at `9afa56bc` (#852). Notes: [planning/releases/0.30.0/release-notes.md](releases/0.30.0/release-notes.md).

- [x] **Release 0.30.0:** candidate (#850), full suite once, five simulation gates, tests with Suggests hidden, PR to `main`, tag, GitHub release, back-merge. Three
  new tests depended on the rounding of the platform (#853, #854).
- [x] **Standard errors lost in rounding** (#848, follow-up to the reviews of #846): HC3 and the several-mediator covariance from the QR decomposition, `NA` or a
  warning where the matrix has lost the answer, stricter checks in the parametric bootstrap ([evidence](EVIDENCE-covariance-rounding-2026-12-29.md)).
- [x] **Website audit** (#847): 31 findings fixed in the README, home page, articles, NEWS and help pages.
- [ ] Optional: check the links of the website to other sites, and the pages on a phone; #847 did neither.
- [x] Messages for a raw date and its square name `poly(day, 2)` (branch `feature/poly-advice-news`; decided 2026-12-29, after 0.30.0).
- [ ] On hold: compute the standard error of the natural direct effect from the decomposition of the fit, so that a raw day number gives a value and not
  `NA` (`specs/SPEC-recover-lost-effect-variance-2026-12-29.md`; the check it needs is on the branch `claude/spec-recover-nde-b40933`). A warning for unreliable estimates is dropped (decided 2026-12-29).
- [x] **A covariance function of the user can hide lost digits:** `tidy()`, `confint()` and the parametric bootstrap warn ([evidence](EVIDENCE-bootstrap-theory-2026-12-29.md)).
- [x] **Silent wrong results of `extract_mediation()`:** standardized lavaan errors, the wrong mediator model, arrows against the structure, rows of `subset` fits,
  lost arguments (found by the reviews of the residual covariance spec, 2026-12-30).
- [ ] **Parallel mediators with correlated errors.** Through 0.31.0 `@vcov` had no covariance between the mediator equations; 95% intervals of the total
  indirect effect covered 88 to 90% (same evidence). Started 2026-12-30. Decisions: [ADR](specs/ADR-residual-covariance-2026-12-31.md),
  [grill](specs/GRILL-residual-cov-decisions-2026-12-31.md); faults and checks: [evidence](EVIDENCE-parallel-covariance-reviews-2026-12-31.md);
  coverage: [evidence](EVIDENCE-parallel-covariance-coverage-2027-01-01.md).
  - [x] Faults found on the way: `extract_mediation()` (#859, #864) and `fit_sem()` (#860).
  - [x] Part 1, the calculation (#862).
  - [x] Part 2a (#868): `residual_cov` for formulas and `lm()`/`glm()` fits, lists of mediator formulas, notes
    and warnings, `print()` and `summary()`.
  - [x] Part 2b (#869): the lavaan and `fit_sem()` side (the warning for a pair that SEM text leaves out, the record, the check).
  - [x] Part 2b, findings of the last code review (ADR RC-20 and RC-21).
  - [x] Coverage simulation (2027-01-01, Hopper job 4394427): every limit met.
  - [x] Identification test of lavaan fits (#871), such as an arrow between mediators beside an estimated pair (rule R6 of the specification;
    ADR RC-22 to RC-24). Left for later, each a case where it is silent today:
    - [ ] the between level of two-level fits: with `M ~~ Y` at level 2, no instrument and a `==` row, the between effects can depend on the starting values;
    - [ ] repeated elimination, for constraints that can be solved one after the other (`v == 1/3; r == -b*v`);
    - [ ] `fit_sem()` with an active inequality (`w == 0; b < 0.2`): an open path is returned at its limit with a standard error of 0.
  - [x] Record of where the residual variances of SEM extracts are (`residual_params`, #872), same release (ADR RC-25 to RC-27).
    Left for later:
    - [ ] two-level extracts: their `@estimates` has the paths only, so variances must come first;
    - [ ] positions in serial FIML extracts, whose `@estimates` takes path names only;
    - [ ] a parameter stopped by an active inequality that is not a bound, or tied to one on a bound, reads `"free"`.
  - [x] probmed and missingmed were told (2027-01-01): the names, the reading rules, and to set `residual_params` to `NULL` in a copy with other estimates.
  - [x] probmed respects a stated zero (probmed 0.13.0). Tell that session about changes of the formula or names.
  - [ ] Disturbances written as latent variables (`e1 =~ 1*M1; e2 =~ 1*M2; M1 ~~ 0*M1; M2 ~~ 0*M2; e1 ~~ 0*e2`): the warning offers `M1 ~~ M2`. That line gives the right
    estimate, and both programs then warn that the residual covariance matrix is not positive definite; `e1 ~~ e2` is the better line. Rare.
  - [ ] Product models: the divisor differs slightly when a mediator model lacks the treatment (up to about 4% at n = 14).
  - [x] Specification corrected to what was built (version 5) and brought into dev, with its scripts: [specification](specs/SPEC-parallel-residual-covariance-2026-12-30.md).
  - [ ] Formulas under `engine = "sem"` (rule R5) and the smaller differences between the engines (table in the specification).
  - [ ] A value outside `data` read inside a user's function is not checked (as before).
  - [ ] The outcome as `offset` through `do.call()` or a copy is not seen: the check reads names, not values.
- [x] `fit_sem()` failed for valid models (same reviews): `NA` standard errors when a variable is very large or small, fixed covariances above the start
  variances, the help on lavaan's default for the parallel FIML model.
- [ ] `fit_sem()` refuses identified models whose mediators correlate about .99, or with a covariate nearly equal to the treatment ("nearly singular"): the
  acceptance limit `.sem_singular_tol`. Needs the reliability gates.
- [x] **`tidy()` part B** (built 2027-01-02, dev 0.32.0.9000): `tidy()` and `glance()` are exported, and `tidy()` uses
  its interval arguments, also for a `BootstrapResult` ([ADR](specs/ADR-tidy-generics-2027-01-02.md)).
- [ ] No medfit that exports `tidy()` goes to CRAN before RMediation 1.13.1 or later is there (ADR TG-3).
- [ ] Optional: the deprecation message of `conf.int` and `conf.level` says the feature "was likely used in the medfit
  package" also when the user's own script used it.
- [ ] Asked by probmed, not decided: SEM extracts record how the fit was made (estimator, standard errors, information, missing data, weights, clusters).
- [ ] `fit_mediation(engine = "regmedint")` fails with a raw day number and its square.
- [x] **Faults found by the reviews of the plan for `residual_cov`** (2026-12-31, all in 0.30.0): a chain accepted as parallel with a named list of models, the outcome or a copied
  mediator in an offset, named roles refused, integer overflow with many rows. Fixed before 0.31.0; reviewed by Codex, Gemini Neon and Fable.
- [ ] Known limits of the offset checks, all older than 0.31.0 (reviews by Codex and Fable, 2026-12-31; run in R). The checks read variable names, not values:
  - [ ] **A copy under another name is not seen, and the effects can be wrong without a message** (one indirect effect was -.08 instead of .74). Only one case is caught: `lm()`/`glm()` with
    the copy as the mediator's coefficient and the original in the offset. Open: the reverse, `Y ~ X + M1 + offset(Mc)`; a copy of another mediator or of the outcome in a mediator model; a copy of
    the treatment, `M1 ~ Xc + offset(X)`; the same in `lmer()` fits; `offset(get("Y"))` and `offset(d[, 4])`. Comparing values would find them, but would also refuse a valid offset
    that differs only between the arms, such as a log exposure time fixed by design. Decide between a warning and a stop first.
  - [ ] `offset(prior$Y)` or `offset(pre$M1)` stops as if it were the variable of the model, although `prior` is another data set. Renaming the column avoids it.
- [ ] A two-level lavaan fit with named blocks (`level: within`, `level: between` in place of `level: 1`, `level: 2`) stops in `extract_mediation()` with a false error, "The variable 'X' is
  not in the model at the within level". Older than the `residual_cov` work; number the levels until it is fixed.
- [ ] A lavaan fit whose labels `a`, `b`, `cp` are on other paths than `treatment` and `mediator` name is read by the labels, without a message.
- [ ] Optional: `.tle_bootstrap()` still draws data with `MASS::mvrnorm()` on the raw covariance matrices. The fault of #846 cannot be reached there today:
  `fit_sem(cluster = )` fails first at such scales.

---

## GitHub 0.29.0 · December 27, 2026

[Released](https://github.com/Data-Wise/medfit/releases/tag/v0.29.0) from main at `5102606f` (#838). Notes: [planning/releases/0.29.0/release-notes.md](releases/0.29.0/release-notes.md).

- [x] **Release 0.29.0:** candidate (#837), full suite once, `four-way-kat` only, tests with Suggests hidden, PR to `main`, tag, GitHub release, back-merge.
- [x] **probmed's example plots** are test cases for `SensitivityPlotData`, and two drawing flaws are fixed: `autoplot()` breaks a long title or subtitle
  into lines, and the value of a guide keeps clear of the markers.

- [x] **#821** (#823): the cluster bootstrap of a between-level effect works for a two-level lavaan fit made with `h1 = FALSE`.
- [x] **#822** (#825): `extract_mediation()` checks the convergence of each `lm`/`glm` model; mixed fits work, and `MASS::rlm()` is seen too.
- [x] **#819** (#826): the regmedint engine with `yreg = "loglinear"` has regmedint's robust standard errors.
- [x] **#820** (#829): `mediator_reference_mean()` gives the mediator's mean at treatment 0 as weights on the estimates, for RMediation.
- [x] **Standard errors without the covariate means:** `NA` with a warning for INTref, NDE and total effect of an `InteractionMediationData` object whose
  `@data` was removed or replaced; includes the stricter `NULL` check of `mediator_reference_mean()`.
- [ ] **Lost rows with `medfit.covariate_mean_variance`:** the added variance is dropped without a message (optional setting, small effect).
- [x] **missingmed 0.13.0** pools the reference mean, so pooled results have these standard errors.
- [x] **#828**: `JointMediationData` had the same problem, and `joint_effects()` a wrong NDE; the covariate means are now recorded in `equations`.
- [x] **#833**: mediator models that code the same covariate differently gave a wrong joint NDE; each now uses the means of its own columns. A covariate column named like a mediator stops.
- [x] **#834**: `glm()` fits with `na.action = na.exclude` and dropped rows stopped `extract_mediation()` with an unclear error.
- [x] A covariate column named like the treatment or a mediator stops for every `lm()`/`glm()` structure; with a product, two columns of one name in a mediator model stop too (found with #833).
- [ ] Optional: record the covariate means of `InteractionMediationData` in `equations` too; its `lm()` and `glm()` fits then need no `NA` without `@data`.

---

## GitHub 0.28.0 · December 26, 2026

[Released](https://github.com/Data-Wise/medfit/releases/tag/v0.28.0) from main at `697327ae` (#816). Notes: [planning/releases/0.28.0/release-notes.md](releases/0.28.0/release-notes.md). See the
[current board](medfit-roadmap.md#current-board).

- [x] **#798** (#804): an offset that contains the treatment or a mediator stops in every `lm`/`glm`/`lmer` model; the regmedint offset
  message recommends the `glm` engine only where its effects are right.
- [x] **probmed tests** (its own repository, `dev`): six offset tests no longer depend on medfit's stop ([probmed#254](https://github.com/Data-Wise/probmed/pull/254)), and the
  no-intercept test, which failed since medfit 0.24.2, checks the estimate instead ([probmed#255](https://github.com/Data-Wise/probmed/pull/255)).
- [x] **Released probmed:** [0.7.5](https://github.com/Data-Wise/probmed/releases/tag/v0.7.5) has both (checked 2026-12-25).
- [ ] **probmed** (its own repository; ask first): read `equations`, now released.
- [x] **#807** (#809): a transform of the treatment or a mediator, such as `I(M^2)`, warns; it stops where the NDE is wrong too.
- [x] **`SensitivityPlotData`** (#811): the data of a sensitivity plot, with `plot()` and `autoplot()`; experimental until a released probmed uses it
  ([spec](specs/SPEC-sensitivity-plot-class-2026-12-25.md)).
- [x] **`codecov/patch`:** report-only (`informational: true`); it was red on most release PRs because GitHub runs the smoke subset only (#814).
- [x] **Release 0.28.0:** candidate (#815), last fixes and website text (#817), full suite once, `four-way-kat` only, tests with Suggests hidden, notice to the probmed session, PR to `main`, tag, GitHub release, back-merge.

---

## GitHub 0.27.0 · December 25, 2026

[Released](https://github.com/Data-Wise/medfit/releases/tag/v0.27.0) from main at `527f73a6` (#801). Notes: [planning/releases/0.27.0/release-notes.md](releases/0.27.0/release-notes.md). See the
[current board](medfit-roadmap.md#current-board).

- [x] **#750** (#790): `equations` records how each `lm`/`glm` regression was fitted
  ([spec](specs/SPEC-equation-provenance-750-2026-12-25.md)).
- [x] **Joint class** (#791): names on `mediator_models` no longer change the result.
- [x] **Wrong estimates:** #793 (#795), #794 (#796) and #797 (#799).
- [x] **missingmed** (its own repository): pooled objects clear `equations`.
- [x] **Release 0.27.0:** candidate (#800), text corrections (#802), reduced check (`four-way-kat`, tests with Suggests hidden), PR to `main`, tag, GitHub release, back-merge.

---

## Development site follow-ups · December 23, 2026

T1 to T6 of the [dev-site plan](PLAN-dev-site-2026-12-21.md) are done; <https://data-wise.github.io/medfit/dev/> deploys on `dev` pushes.

- [ ] **T7 (optional, maintainer only):** create the `pages-deploy` environment, the deploy key and the `gh-pages` ruleset;
  then switch the workflow to `ssh-key`, with one green dev deploy before the ruleset locks the branch.
- [x] **Next release** (done with 0.25.0): confirm that the "Check that both sites are published" step passes on its first root deploy and that
  `/dev/` is still live (plan section 6, step 5).
- [x] **Main checkout (maintainer's machine)** (done 2026-12-23): fast-forward the local `dev`, behind `origin/dev` since #764
  (`git pull --ff-only` in the main `medfit` folder).

---

## GitHub 0.26.0 · December 24, 2026

[Released](https://github.com/Data-Wise/medfit/releases/tag/v0.26.0) from main at `0e7c400c` (#785), receipt green. Notes: [planning/releases/0.26.0/release-notes.md](releases/0.26.0/release-notes.md). See the
[current board](medfit-roadmap.md#current-board). CRAN remains on hold.

- [x] **Release 0.26.0:** candidate (#784), receipt with 12 gates, hosted tests with Suggests hidden, PR to `main`, tag, GitHub release, back-merge.
- [x] #748, #752, #754 and #777 closed.
- [x] **Gate runner** (#786): `run-gates.R` could not start `twolevel-zero-variance-size`; a test now checks every registered gate.

---

## GitHub 0.25.0 · December 24, 2026

[Released](https://github.com/Data-Wise/medfit/releases/tag/v0.25.0) from main at `ef934981` (#770), receipt green. Notes: [planning/releases/0.25.0/release-notes.md](releases/0.25.0/release-notes.md). See the
[current board](medfit-roadmap.md#current-board). CRAN remains on hold.

- [x] **#708 two-level comparisons merged** (#744 `AIC()`/`BIC()`, #745 `anova()`); **T3 merged** (#746, #753, `af20e11b`: single-level
  `anova()` flags a bound or inequality active only at the restricted fit); **#667 closed** (#741); T5, T7 and T9 merged.
- [x] **#747 before the tag** (spec section 11, T10): single-level `anova()` compares equalities by parameter, not by label.
- [x] **Release 0.25.0** (spec T12 to T14): review, tier 2, receipt with 11 gates, tag, GitHub release, both-sites check, back-merge.
- [x] **Level-2 variance fixed at 0** (#774, for 0.26.0): exact admissibility check and a 50:50 mixture p-value in `anova()`; the Hopper
  size study passed (`planning/studies/zero-variance-size/README.md`).
- [x] **0.26.0 fixes merged into dev:** #776 (#748), #780 (#777, `a^2 == 0`), #781 (#752, finishes #763), and the row order of
  covariances in `anova()` (from the 2026-12-23 pre-release review).
- [x] The hosted planted-defect step of `.github/workflows/gates.yaml` covers the local-only and monthly gates (`--local-only --monthly`, committed results, no
  simulation).
- [x] Help page `?twolevel_equal_indirect` and the two-level article: a negative level-2 variance is inadmissible, a variance fixed at 0 is
  allowed, and an information matrix that is not positive definite is a separate reason for an unresolved result.
- [ ] Deferred from 0.25.0: the `scripts/check_selection.py` `final` display line, the `abs()` tie label, the small-J size study of #708.

---

## GitHub 0.24.2 · December 18, 2026

[Released](https://github.com/Data-Wise/medfit/releases/tag/v0.24.2) from main at `ccc3e1f6` (#734); fixes only, after
[0.24.1](https://github.com/Data-Wise/medfit/releases/tag/v0.24.1) (the receipt and simulation gates were waived by the maintainer). Before that: [0.24.0](https://github.com/Data-Wise/medfit/releases/tag/v0.24.0). See the [current board](medfit-roadmap.md#current-board).
CRAN remains on hold. Order below is the recommended one; each line names its tier (CLAUDE.md verification tiers).

- [x] **#722 merged** (`8cc25dd9`): shorter local release run, `scripts/check-release-local.sh` (the suite without the
  local-only files at the same time as the local-only tier, then the gates alone, about 16 min instead of 41; partial
  runs never write a GREEN receipt; no policy change, the release still needs a receipt for the same tree). An opt-in
  receipt-reuse mode for docs-only releases was tried and dropped after reviews kept finding changes it would accept that
  a local-only test reads; it stays in the branch history (`3a47dcc3`). Use it for the next release candidate and record
  the measured time.
- [x] **Gap analysis WP4 and WP5 merged** (#727 and #728): `.STATUS` and roadmap history archived under `planning/archive/`,
  `CLAUDE.md` classes, file tree, counts and native two-level wording corrected and its release log archived,
  `planning/README.md` and the specs index refreshed, the ADR-checks plan and `tasks/PLAN-restoration-bound` status lines
  fixed. Not done: moving the eight release checklists into `planning/releases/` (a dozen files link to them; the README
  indexes them in place), and the stale `/dev/` preview (a maintainer action). The gap file itself stays on the local
  branch `docs/website-gap-analysis`; WP1 to WP3 are done.
- [x] **#711 review follow-ups merged** (#730, `4203d5aa`): the single numeric cluster id, the named scalar statistic on the
  cluster route, `use.names = FALSE` under `parallel`, the Box-Muller caller-state divergence (every task and the parent
  now discard the cached normal; the limit is stated in `?bootstrap_mediation`), the forged `medfit_basis`, the saved
  two-level `glance()` cluster size, the test nits, and the `confint()` decision (silent at the stored level). Full
  suite on the final tree: 31,063 assertions, 0 failures. Unreleased: a 0.24.2 candidate with #650. Not claimed: the
  FIML route under Box-Muller with perturbed starts (untested).
- [x] **#708, Stage 2 of #670: valid comparisons of two-level fits** (done in the 0.25.0 candidate above). Spec decided 2026-12-18:
  [SPEC-twolevel-comparisons-708-2026-12-18.md](specs/SPEC-twolevel-comparisons-708-2026-12-18.md). Next: S2a (`AIC()` and
  `BIC()`: same-data checks, new class `medfit_error_twolevel_incomparable`), then S2b (`anova()`: level-aware nesting).
  Tests first, tier 2; ask before any simulation (the small-J size study is deferred).
- [ ] **Mediationverse pkgdown standard** (kept in the maintainer's private notes): decide the architecture and DevOps
  page question and the rollout order. No repository change in medfit until you decide.
- [ ] Remaining wording and site items: the "native fit" to "sem engine" sweep (audit T-9), refresh or remove the stale
  `/dev/` preview (A6, maintainer action), the `.github` pkgdown PR build plus the main-push build compile the same tree
  (about 9 min each; reuse the PR artifact), split the eight test files over 60 s.
- [ ] Open from December 17 (#667, #622 closeout and ADR check C2 are done in the 0.25.0 candidate): ADR check C5, the `abs()` tie label, review nits, 15 local
  branches.
- [ ] CRAN stays on hold at 0.21.3; revisit only on your word (the releases since 0.22.0 are GitHub-only). lavaan's maintainer asked on
  2026-12-28 for a CRAN release with #845.
- [x] #635 (two-level equality under lavaan 0.7.4), #845 (no reads of lavaan slots, for lavaan 2.0) and #846 (parametric bootstrap draws),
  2026-12-28. Released in 0.30.0.
- [ ] Optional: replace the lavaan slot reads left in `test-twolevel-bootstrap.R`, `test-twolevel-extract.R` and
  `tests/sim/twolevel-few-clusters-lib.R`.

---

## GitHub 0.23.1 · December 15, 2026

[Released](https://github.com/Data-Wise/medfit/releases/tag/v0.23.1) from main at `32bdf15b` (#658). See the
[current board](medfit-roadmap.md#current-board). CRAN remains on hold.

- [x] #662 — [numerical conventions ADR](specs/ADR-numerical-conventions-2026-12.md) (N-1 to N-11, `proposed`)
  merged into `dev`.
- [x] Settle the ADR's unverified items (2026-12-15, R 4.6.2): N-6 `mc.set.seed = TRUE` with L'Ecuyer streams is not
  invariant to `ncores`; N-7 `testthat_tolerance()` is `1.49e-8`. The rules stand.
- [x] Decide which of the ADR's "to add" detection checks to schedule: C1 (the `ncores` equality assertion, #665), C3, C4,
  C6 (#666) and C7 are done; C2 (a plain-ML metamorphic shift test) and C5 (needs the ADR's gate-verification protocol)
  stay open and are listed above.
- [ ] Move the ADR decisions from `proposed` to `decided` after the maintainer's review.

## GitHub-first 0.23.0 · December 13, 2026 (released December 14, #643)

See the [release plan](PLAN-partial-rows-in-scope-parity-2026-12-07.md#release-plan-for-0230)
and [current board](medfit-roadmap.md#current-board). CRAN remains on hold.

- [x] #622 — [S7 1.0.1 suite and registry checks](PLAN-s7-1.0-readiness-2026-10-17.md)
  completed locally. The version marker is current. GitHub closeout remains.
- [x] Monthly QC — Exclude stale metrics after a gate crashes. Verify locally
  with a baseline present and a control that writes results before failing.
- [x] #640 merged into `dev` at `2014d8bf`. Verified all five hosted QC
  jobs and their artifacts on `6622b64e`.
- [x] #641 moved routine checks to local Rforge and verified the live PR body
  before merging. No routine hosted jobs ran.
- [x] Sync docs, site, DESCRIPTION and NEWS for 0.23.0.
- [x] Freeze the integrated candidate SHA on dev. Closed by the release.
- [x] Record independent review, full checks, the local full-run receipt
  and numerical results for RMediation, probmed and missingmed on that SHA. Closed by the release.
- [x] After release approval, verify release PR and main CI, candidate
  tree identity and tag target before GitHub publication. Closed by the release.

### Later work

- [ ] Scope robust scaled difference tests for 0.24.0 separately.
- Keep HC3 unchanged pending definition, independent checks, calibration
  and a maintainer decision. No release target is assigned.

## Harness follow-up · December 13, 2026

Development snapshot `53d699ac` (0.22.2.9000). See the [roadmap](medfit-roadmap.md) for package work and the [reconciled proposal](PROPOSAL-harness-evidence-2026-12-13.md) for acceptance criteria. PR #638 merged. The local pilot is parked at 7/10. Manual checks remain mandatory.

- [x] Compare the runtime contracts, reproduce the empty-commit and rename gaps and reconcile six Sonnet findings.
- [x] Record the maintainer’s model policy. Use Sonnet High for code and tests. Use Opus for math, statistical methods, architecture decisions and planning. Split mixed reviews by responsibility.
- [x] Reconcile seven Opus findings in the [verification proposal](PROPOSAL-harness-evidence-2026-12-13.md#h5-and-h6-eliminate-repeated-verification).
- [x] Interim fix and H1 — Guard both heads, read live state and verify parent and tree. Manual requires approval. User-selected auto skips only the eligible merge prompt.
- [ ] Decide strict dev protection and the disposable hosted guard trial separately.
- [x] H2 and H3 — Compare report structure, exact commits, mode, QA inputs, whole roxygen blocks and Rd changes locally.
- **Parked** — Three remaining [pilot tasks](PROPOSAL-harness-evidence-2026-12-13.md#advisory-pilot) across Codex and Claude Code. The sample includes two partial reruns. Obtain maintainer acceptance before enforcement.
- [x] H4a — Prefer host placement and typed roles. Compare shared policy and pinned runtime exceptions.
- [x] H4b — Add advisory routing receipts for code, decisions, mixed tasks, proofs and unavailable reviewers.
- [ ] Exercise both real launch paths and verify provider records during the pilot.
- [x] H5 baseline — Cover both rename sides, both manifests and the same-repository dev to main exemption.
- [ ] H5 rollout — Defer the shortcut until risk-tier is required. Compare body edits, moved bases and policy changes against corrected verdicts.
- [x] H6 preparation — Identify nested quick checks, preflight uv and distinguish release-only checks in the task inventory.
- [ ] H6 after H2 and H3 acceptance — Measure remaining duplicate runtime on ten consecutive tasks. Consider a shared ledger only for at least three remaining duplicates totaling 30 minutes or more. Verify concurrency, invalidation and complete release evidence.
- [ ] Compare execution counts and outcomes in advisory mode. Record separate maintainer decisions before enabling either shortcut.

## Historical focus · November 2026

### Previous focus — two-level mediation (#394) and docs completion

**Status:** 0.3.2 on CRAN (2026-07-23); **0.16.0 on main/GitHub** (tag `v0.16.0`, GitHub-only, CRAN held); `dev` carries bounded FIML for covariates, parallel and serial forms (not statistically admitted) and the two-level `lavaan` adapter (#396, #397)
**Next:** two-level effects and bootstrap (#394, other sessions); the docs-completion plan (draft, 2026-11-10). Live task lists are the `planning/PLAN-*.md` files named in `CLAUDE.md`; the sections below are 0.8.0-era history
**Updated:** 2026-11-10

> Decided 2026-09-24 (`specs/GRILL-0.5.0-release-2026-09-24.md`): 0.5.0 is **GitHub-only**;
> #81/#82 are correctness fixes, exempt from the deprecation period. CRAN 0.3.2 users are
> pointed to pinned issue #83 (README note). Next CRAN trigger is still open.

---

## Historical sprint tasks

### High Priority 🔴

- [x] **Ext D (multilevel) spec** — module 1 (2-1-1, `ClusterMediationData`) approved 2026-09-25: `specs/SPEC-multilevel-mediation-2-1-1-2026-09-25.md` (decisions D1-D16 in `specs/GRILL-multilevel-mediation-ext-d-2026-09-25.md`)
- [ ] **Ext D module-1 plan** — tasks T0…Tn for PRs A (extract), B (fit engine), C (cluster bootstrap); T0 measures CRAN runtime and simulates the block-diagonal vcov
- [ ] **Next CRAN trigger** — open in `specs/GRILL-0.5.0-release-2026-09-24.md`

- [ ] **probmed Stage 2** (lives in the probmed repo, not here)
  - Unblocked by 0.3.2 on CRAN. probmed's DESCRIPTION already has `Imports: medfit (>= 0.3.0)`
    and no `Remotes:` pin (checked 2026-09-24); its CRAN prep is tracked in probmed
  - medfit side: probmed imports `extract_mediation()` and defines `pmed` methods on medfit classes; it calls neither `te()`/`pm()` nor `confint()`, so #81/#82 do not affect it

### Medium Priority 🟡

- [x] **Delta Method SEs** — done in #70 (`.effect_se()` feeds `confint(parm = "effects")` and
      `tidy()` for all classes; documented in `?tidy.S7_object` and the Methods and Formulas article)

- [ ] **Additional Vignette Ideas**
  - [x] "Mediation Analysis Workflow" (end-to-end example) — covered by Getting Started on
        `mediation_demo` (#63, #67)
  - [x] "Comparing medfit with other packages" — `lavaan-comparison` article (the probmed and RMediation comparisons are D5 of the docs-completion plan)
  - [ ] "Extending medfit" (for developers)

### Low Priority / Future ⚪

- [ ] **BCa Confidence Intervals**
  - Bias-corrected and accelerated bootstrap
  - Better coverage than percentile method (bootstrap is percentile-only today)

- [ ] **Mixed Models Support (lme4)** — Ext D; module 1 (2-1-1) specced in
      `specs/SPEC-multilevel-mediation-2-1-1-2026-09-25.md`, module 2 (1-1-1) needs its own grill
  - `extract_mediation.lmerMod` method
  - Multilevel mediation analysis

- [ ] **Bayesian Support (brms)**
  - `extract_mediation.brmsfit` method
  - Posterior distributions for indirect effects

- [ ] **CMAverse adapter (Ext C.1)** — blocked: CMAverse is not on CRAN; simulation-based effects
      have no slot in the live-computed effect contract. See `EXTENSIONS-PLAN-2026-06-03.md`

---

## ✅ Recently Completed

### 2026-09-25 — 0.5.0 released (GitHub-only)

- [x] Pinned known-issues issue #83 for CRAN 0.3.2 + README pointer (2026-09-24)
- [x] **0.5.0 release — GitHub only** (released 2026-09-25, #84 → `4cb0550`, tag `v0.5.0`)
  - [x] Bump DESCRIPTION 0.4.0 → 0.5.0 (Date 2026-09-24); NEWS heading; README citation
  - [x] NEWS: both behavior changes marked, plus a 0.5.0 lead paragraph with the ecosystem
        note and #83 pointer
  - [x] `devtools::check()` clean + full test suite (cran-prep gate 2026-09-24: 0 errors, 0 warnings; 1546 tests pass; strict CRAN flavors not required for a
        GitHub-only release, but cheap; run them if time allows)
  - [x] Dependents vs dev 0.5.0 (scratch library, 2026-09-24): probmed `64f37cf` 465 passed /
        0 failed / 20 skipped (probmed's own incremental/rg-flow/Wasserstein skips); RMediation
        `7c588d4` 426 passed / 0 failed / 0 skipped
  - [x] dev → main PR #84 (merge commit, 17/17 checks), main CI green, tag `v0.5.0`, GitHub release
  - [x] Site serves 0.5.0; `articles/methods.html` returns 200
  - [x] r-universe `/api/packages` lists medfit 0.5.0
  - [x] #83 updated with the release link (stays open until a CRAN release)

### 2026-09-23 / 2026-09-24 (released in 0.5.0)

- [x] **Bundled `mediation_demo` dataset** (#62-#65, #67) — examples and articles moved to it;
      multi-mediator extraction errors on product terms (D8 guard, #62)
- [x] **Effect SEs** — `tidy()`/`confint()` delta-method effect SEs for all classes (#70); lavaan
      alias fixes (#69, #71, #73); wrapped-product detection (#74); `sandwich`/`vcov_fun` reach
      all workers, identity-link and unused `m_star` guards (#75); dead stubs removed (#72)
- [x] **D8(b) `JointMediationData`** (#76, #77) — joint natural effects for multi-mediator fits
      with X:M products (VanderWeele & Vansteelandt 2014), plus `joint_effects()`
- [x] **Methods and Formulas article** + documentation gap fixes (#79)
- [x] **Four-way E[M | X = 0]** uses design-column means (factor covariates, case-weighted) (#78)
- [x] **BEHAVIOR CHANGE:** serial `te()`/`pm()` sum every path; `nie(type = "total")` (#81)
- [x] **Joint SEs with caller-supplied `data =`** (#80)
- [x] **BEHAVIOR CHANGE:** `confint(parm = "paths")` finds rows by alias, errors instead of
      position-guessing; fixed wrong lavaan path SEs (#82)
- [x] Articles evaluate their code at site build (`b888ffe`); pkgdown CI runs on PRs to dev

### 2026-06 to 2026-08

- [x] Ext A: `ParallelMediationData` (#34, #36, #37)
- [x] Ext B: `InteractionMediationData`, VanderWeele four-way (#38, #39, #40)
- [x] Ext C: `fit_mediation(engine = "regmedint")` + `m_star` argument (#59) → 0.4.0
- [x] CRAN: 0.2.1 accepted (2026-06-18); 0.3.2 accepted + published (2026-07-23)
- [x] Phase 7: Polish & Release (R CMD check --as-cran, NOTEs, spelling, URLs, DESCRIPTION)

### 2025-12-17

#### Phase 6.5: ADHD-Friendly API ✅
- [x] **`med()` function** - One-function mediation analysis
  - Fits mediator and outcome models automatically
  - Optional bootstrap with `boot = TRUE`
  - Supports covariates
  - Returns MediationData object

- [x] **`quick()` function** - One-line summary
  - Works with MediationData, SerialMediationData
  - Shows NIE, NDE, PM in compact format
  - Includes bootstrap CI when available

#### Phase 6: Generic Functions ✅
- [x] **Effect Extractors**
  - `nie()` - Natural Indirect Effect
  - `nde()` - Natural Direct Effect
  - `te()` - Total Effect
  - `pm()` - Proportion Mediated
  - `paths()` - All path coefficients

- [x] **Tidyverse Integration**
  - `tidy()` - Convert to tibble
  - `glance()` - One-row model summary
  - Support for `type = "paths"` / `type = "effects"`
  - Support for `conf.int = TRUE`

- [x] **Base R Generics**
  - `coef()` - Extract coefficients
  - `vcov()` - Variance-covariance matrix
  - `confint()` - Confidence intervals
  - `nobs()` - Number of observations

#### Documentation Update ✅
- [x] README.md - Complete rewrite with new API
- [x] getting-started.qmd - Full vignette rewrite
- [x] introduction.qmd - Updated all sections
- [x] NEWS.md - Phase 6/6.5 documented
- [x] pkgdown reference - Reorganized by category

### 2025-12-16

- [x] Branch cleanup: Removed worktrees and merged branches
- [x] Merged dev → main: All Phase 4-5 work
- [x] Fixed pkgdown deployment with clean deploys
- [x] Comprehensive docs check passed

### Earlier (Phase 1-5)

- [x] Phase 1: Package setup (CI/CD, Dependabot)
- [x] Phase 2: S7 classes (MediationData, SerialMediationData, BootstrapResult)
- [x] Phase 2.5: Quarto vignettes (4 articles)
- [x] Phase 3: Model extraction (lm/glm, lavaan)
- [x] Phase 4: `fit_mediation()` with GLM engine
- [x] Phase 5: `bootstrap_mediation()` (parametric, nonparametric, plugin)

---

## 📊 Progress Metrics

### Implementation Progress
| Phase | Description | Status |
|-------|-------------|--------|
| 1 | Package setup | ✅ Complete |
| 2 | S7 classes | ✅ Complete |
| 2.5 | Documentation | ✅ Complete |
| 3 | Model extraction | ✅ Complete |
| 4 | Model fitting | ✅ Complete |
| 5 | Bootstrap | ✅ Complete |
| 6 | Generics | ✅ Complete |
| 6.5 | ADHD API | ✅ Complete |
| 7 | Polish & release | ✅ Complete (0.3.2 on CRAN) |
| Ext A/B/C | Parallel, four-way, regmedint | ✅ Complete (0.4.0) |
| D8(b) | Joint multi-mediator interactions | ✅ Complete (0.5.0) |
| 0.5.0 | Release | ✅ Released 2026-09-25 (GitHub + r-universe) |

### Code Quality
- **Tests:** 1546 expectations (recorded at the 0.5.0 release gate)
- **Coverage:** Tracked via Codecov
- **R CMD check:** strict 0/0/1 (Date NOTE only) at last recorded run
- **Linting:** GitHub Actions CI

### Documentation
- **README:** ✅ Updated (#79)
- **NEWS:** ✅ 0.5.0 section current through #82
- **Vignettes:** 5 articles (getting-started, introduction, extraction, bootstrap, methods),
  evaluated at site build
- **pkgdown:** ✅ Live at https://data-wise.github.io/medfit/ (deploys from main)

---

## 📋 Backlog (Future Releases)

### Core Functionality
- [x] Four-way decomposition (VanderWeele 2014) — Ext B
- [x] Parallel mediation support — Ext A
- [ ] Standardized coefficients option — lavaan extractor only (`standardized = TRUE`); none for lm/glm
- [x] Treatment-mediator interaction detection — Ext B (single mediator), D8(b) (multiple mediators)
- [ ] Multilevel mediation (Ext D; module-1 spec approved 2026-09-25) and longitudinal mediation (Ext E) — see the 2026-08-22 brainstorm

### Model Support
- [ ] lmer/lme4 extraction
- [ ] brms extraction
- [ ] OpenMx extraction (postponed)

### Inference
- [ ] BCa bootstrap confidence intervals
- [x] Delta method SEs for derived effects — #70
- [ ] Studentized bootstrap

### Ecosystem
- [ ] probmed integration testing — probmed Stage 2, in the probmed repo
- [ ] RMediation coordination
- [ ] medrobust sensitivity analysis workflow

---

## 💡 Notes & Reminders

### API Design (Finalized)
- **Entry points:** `med()` (simple) or `fit_mediation()` (advanced)
- **Extractors:** `nie()`, `nde()`, `te()`, `pm()`, `paths()`
- **Tidyverse:** `tidy()`, `glance()`
- **Base R:** `coef()`, `vcov()`, `confint()`, `nobs()`
- **Summary:** `quick()` for one-line output

### Code Style
- snake_case for functions/arguments
- CamelCase for S7 classes
- Prefix internal functions with `.`
- Always use checkmate for input validation

### Git Workflow
- Main branch for releases
- Dev branch for development
- Feature branches for major changes

---

**Last Updated:** 2026-09-25
**Next Review:** After the Ext D module-1 plan
