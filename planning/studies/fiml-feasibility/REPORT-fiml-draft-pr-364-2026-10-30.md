# Draft PR #364: bounded FIML

> **Superseded (recorded 2026-11-30):** this is a historical snapshot taken while #364 was a draft. #364 later merged into `dev` as `a894e45e` ("feat: add bounded opt-in FIML (#364)"). Read "Draft open", "Unmerged" and the head hash below as true on 2026-10-30 only.

> medfit · Review snapshot · 2026-10-30 · Head `7cd8c07e`
>
> Sources: [integration plan](../../PLAN-FIML-bounded-integration-2026-10-29.md), [integration design](integration-design.md), [design review](integration-design-review.md), [argument analysis](argument-design-analysis.md), and [draft PR #364](https://github.com/Data-Wise/medfit/pull/364). Historical authorization statements in the planning documents describe their earlier stages; the draft PR records the later push/PR authorization.

**Status:** Draft open against dev; local verification complete; all five fast checks green. Unmerged, unreleased, and explicitly separate from 0.16.

## tl;dr

| Metric | Value |
| --- | --- |
| Observed variables in scope | 3: X, M, Y |
| Local full-suite tests | 1,765; zero failures/errors |
| Local overall coverage | 96.20767% |
| Hosted patch coverage | 98.48%; target 80% |
| Fast PR checks passing | 5 / 5 |

Coverage percentages describe different measurements. Local overall coverage is package-wide; hosted patch coverage measures changed lines. Neither establishes statistical coverage or general-model validity. Sources: [local completion](../../PLAN-FIML-bounded-integration-2026-10-29.md#final-local-completion--2026-10-30), [Codecov check](https://app.codecov.io/gh/Data-Wise/medfit/pull/364).

## 1. What problem this solves

- **Retain useful incomplete observations.** The native simple-mediation workflow can use rows with any observed model variable, including missing X and fixtures with no complete rows; only all-empty model rows are dropped.
- **Keep the choice explicit.** Existing calls retain listwise behavior; FIML is selected with `missing = "fiml"` and explicit `fixed_x = FALSE`.
- **Carry uncertainty through extraction.** Supported indirect, direct and total effects use the full covariance, including cross terms, with method and row provenance retained.
- **Avoid unsupported inference.** Deferred operations refuse FIML objects instead of silently reusing complete-data assumptions.

This is a joint Gaussian random-X likelihood under ignorable missingness, such as MAR with the usual ignorability conditions. It does not impute values, establish those assumptions, or repair nonignorable missingness. Sources: [first adopter and boundary](integration-design.md), [argument analysis](argument-design-analysis.md).

### The supported entry point

```r
fit <- fit_sem(
  "M ~ a*X\nY ~ b*M + cp*X",
  data = dat,
  missing = "fiml", fixed_x = FALSE,
  meanstructure = TRUE,
  information = "observed", se_type = "model"
)
mediation <- extract_mediation(fit, treatment = "X", mediator = "M")
```

The second supported route is `fit_mediation(engine = "native")`, forwarding the FIML settings through `engine_args`. This is unreleased branch behavior, not released 0.15 support or a 0.16 commitment. Source: [API and acceptance](../../PLAN-FIML-bounded-integration-2026-10-29.md#acceptance).

### Exact boundaries

| Setting | Bounded contract |
| --- | --- |
| Model | One group; three continuous numeric observed variables; X -> M -> Y; direct X -> Y free or fixed exactly zero |
| Distribution | Joint Gaussian random X; independent disturbances, positive residual variances and free intercepts |
| Missing rows | Retain any-observed model rows; ignore extra data columns for row selection; preserve positional row IDs and patterns |
| Sample count | `nobs()` counts retained rows, not observed cells or complete cases |
| Information and SEs | Observed information and model SEs only; full affine covariance transport |
| Numerical settings | No weights; empty `control`; `n_starts = NULL` or `3`; three starts per solver |
| Preserved behavior | Existing defaults, positional calls, listwise results, status meanings and historical objects |

Source: [acceptance contract](../../PLAN-FIML-bounded-integration-2026-10-29.md#acceptance), [argument choices](argument-design-analysis.md#new-and-existing-arguments).

## 2. Design — Decisions

### One explicit missing-data selector

- **Concept:** Add `missing` at the end of the existing `fit_sem()` signature.
- **Issue:** Automatic NA detection, global switches or duplicate FIML flags could change old calls or create contradictory settings.
- **Solution:** Exact `listwise` / `fiml` selection; default listwise; native `engine_args` forwarding; no silent fallback.
- **Impact:** Existing positional `fit_sem()` calls remain bound to the same arguments; native `fit_mediation()` gains opt-in without a separate fitter.

### Explicit random X

- **Concept:** Missing-row handling and the statistical treatment of X are separate choices.
- **Issue:** Silently overriding the existing `fixed_x = TRUE` default would change the statistical model.
- **Solution:** Require the caller to supply `fixed_x = FALSE`; reject fixed-X FIML in this milestone.
- **Impact:** Both supported fitting routes require an explicit joint random-X choice; conditional/fixed-X FIML remains a separate design.

### Observed information and full covariance

- **Concept:** Likelihood agreement alone does not validate standard errors.
- **Issue:** Expected information, robust SEs and weighted objectives need their own derivations and independent checks.
- **Solution:** Use the validated observed likelihood Hessian, full covariance transport and central effect gradients; reject unvalidated alternatives.
- **Impact:** `vcov()`, extracted effect tidy output and normal intervals preserve cross-covariances; additional SE types and weights remain deferred.

### Durable provenance and capability guards

- **Concept:** A supported fit must remain distinguishable after mediation extraction.
- **Issue:** Reusing complete-data discrepancy fields or returning an untagged base object could enable inappropriate model tests and resampling.
- **Solution:** Bind the raw likelihood, settings, rows and selected attempt to a FIML ledger; retain validated extracted context; refuse unsupported operations.
- **Impact:** `logLik()` and compatible AIC/BIC comparisons use the correct likelihood; supported effect getters retain context while bootstrap and constrained refits remain unavailable.

Sources for these decisions: [decisions and alternatives](integration-design.md), [argument analysis](argument-design-analysis.md).

## 3. Evidence and repaired findings

### Numerical acceptance

- Evaluate pattern-wise observed-variable Gaussian likelihoods, including means and normalizing constants; no complete-case initialization is required.
- Retain three starts for each of SLSQP and nlminb, plus nlminb refinement: six attempt groups, normally nine actual calls.
- Require accepted candidates from both solvers, scaled stationarity, accepted-likelihood agreement, local rank and valid observed information.
- Independently compare likelihood, coefficients, full covariance and effect gradients against separately parameterized checks and lavaan, including affine, missing-X, no-complete-row and free/zero-direct-path cases.
- Preserve failed attempts, actual raw statuses and original parent conditions. Test planted defects in row retention, covariance scaling/cross terms, provenance and guards.

These are local numerical checks, not global-optimum, global-identification or repeated-sampling coverage certificates. Sources: [acceptance](../../PLAN-FIML-bounded-integration-2026-10-29.md#acceptance), [critical rejection checks](../../PLAN-FIML-bounded-integration-2026-10-29.md#critical-rejection-coverage-correction).

### Production QA findings resolved

| Finding | Problem | Fix |
| --- | --- | --- |
| Mixed-class information criteria | Filtering comparison objects could miss an incompatible external likelihood context. | Check the whole comparison list before external likelihood calls; preserve valid listwise controls. |
| Post-return failure evidence | An evaluation error after a solver returned could lose completed calls, attempts and original error context. | Preserve actual call/status records and the original parent through the solver-loop error handler. |

Both production P2s were corrected in `625e7280` and independently rechecked. Separate earlier prototype and accessor-design findings are historical stages, not additional open production findings. Source: [implementation evidence and interpretations](../../PLAN-FIML-bounded-integration-2026-10-29.md#evidence-and-decisions), [accessor review](integration-design-review.md#p2-resolution).

### Keep the evidence layers separate

| Evidence layer | Result | Meaning and limits |
| --- | --- | --- |
| Numerical runtime source | `625e7280` | Corrected production numerical implementation; later verified maintenance changes did not alter its numerical behavior. |
| Completed local gates | Tested tree `32a7b98` | 171 files, 1,765 tests, 9,604 expectations; 9,600 passed, zero failures/errors, two skips and two documented warnings. |
| Local built package | Status OK | Zero errors, warnings or notes; the runner skips duplicate check tests and vignette compilation, with separate suite/render evidence. |
| Local coverage | 96.20767% overall | All identified critical contract groups execute; disclosed defensive, legacy and display gaps remain. No blanket 100% branch/file claim. |
| Published draft head | `7cd8c07e` | Final closing edits after the tested tree reconcile documentation/status/manifest; draft targets dev and is not merged. |
| Hosted Ubuntu tests | 8,626 passes; zero failures | Three warnings and 138 skips; warning sources are the planted cluster nonconvergence, existing sign-branch disagreement and unavailable Swedish locale. |
| Hosted patch check | 98.48%, target 80% | Codecov processing complete; changed-line coverage check passed. |

Sources: [final local completion](../../PLAN-FIML-bounded-integration-2026-10-29.md#final-local-completion--2026-10-30), [draft evidence](https://github.com/Data-Wise/medfit/pull/364), [hosted coverage run](https://github.com/Data-Wise/medfit/actions/runs/41083167086), [Codecov](https://app.codecov.io/gh/Data-Wise/medfit/pull/364).

### Final fast CI

| Check | Result |
| --- | --- |
| [Lint](https://github.com/Data-Wise/medfit/actions/runs/41083167506) | PASS |
| [Risk-tier](https://github.com/Data-Wise/medfit/actions/runs/41083167115) | PASS |
| [Pkgdown](https://github.com/Data-Wise/medfit/actions/runs/41083167183) | PASS |
| [Ubuntu coverage](https://github.com/Data-Wise/medfit/actions/runs/41083167086) | PASS |
| [Codecov patch](https://app.codecov.io/gh/Data-Wise/medfit/pull/364) | PASS |

This is the observed status of head `7cd8c07e` on 2026-10-30. No expensive OpenBLAS or full platform workflow was run for this draft.

## 4. What remains unavailable

| Supported now in this branch | Deferred or unavailable |
| --- | --- |
| `coef()`, full `vcov()`, retained-row `nobs()` | Additional predictors/topologies, latent variables, factors, products, correlated disturbances and general constraints |
| Raw `logLik()`, compatible AIC/BIC, SEMFit summaries/tidy/normal intervals and bounded glance | Saturated missing-data reference, chi-square/global fit tests, model-test df, profiles, MBCO and constrained comparisons |
| Extracted `paths()`, `nie()`, `nde()`, `te()`, coefficient/covariance access, tidy and normal intervals | Bootstrap, standardized effects, ratios/`pm()`, `quick()` and extracted-object glance |
| Fixed direct-path zero with zero direct-path covariance | NIE inference at a = b = 0: inferential fields unavailable, not artificially precise |

Object-aware package guards precede package-controlled RNG, refits and workers. Opaque user callbacks, arbitrary coercions and calls first dispatched through external model classes are outside that guarantee. Numeric convergence does not establish the missingness assumptions or broad inferential validity. Source: [downstream contract and limits](integration-design.md).

## Next steps

1. Review [draft PR #364](https://github.com/Data-Wise/medfit/pull/364) against this bounded contract and evidence.
2. Retain the explicit 0.16 exclusion and merge/release hold; subsequent integration or broader FIML support requires separate authorization.

No production change, merge, release or expensive CI is part of generating this report. Sources: [draft scope and holds](https://github.com/Data-Wise/medfit/pull/364), [argument analysis: next decision](argument-design-analysis.md#owning-sources-and-next-decision).
