# medfit 0.32.0

A GitHub release (2027-01-01) about parallel mediators whose residuals are correlated: standard errors that ignored the
correlation are corrected, models that assume it away now say so, and models that do not identify a path now stop.
Extracting the same fit again does not change its estimates. CRAN stays on hold at 0.21.3. The two-level API stays experimental.

## Check your results if you used

| Result | What was wrong | What to do |
|---|---|---|
| standard errors and intervals of the total indirect effect, the total effect or a contrast, for parallel mediators from linear `lm()` or `glm()` fits without a treatment-by-mediator product (#868) | the covariance between the mediator equations was 0. When the mediators' residuals are correlated, intervals were too narrow or too wide: nominal 95% intervals of the total indirect effect covered 87.5% at a residual correlation of .8 and 97.8% at -.5 (n = 400, no covariates, normal intervals with delta-method standard errors). Now 94.8% and 94.6% | extract again, and rerun parametric bootstrap intervals. With sandwich standard errors, varying weights or a logistic mediator the covariance stays 0, with a warning: use `bootstrap_mediation(method = "nonparametric")` with a statistic that refits all models |
| the same effects from a lavaan or `fit_sem()` model without the line `M1 ~~ M2` (#869) | nothing in medfit: the model keeps the residual covariance at 0 (unless a latent variable in the model acts on both mediators), and the standard errors can depend on that | medfit now warns. Add `M1 ~~ M2` to the model and fit again, or write `M1 ~~ 0*M2` if you mean the zero. **The new fit is another model: its estimates can change too,** for example when the mediators have different predictors. In a two-level model the line goes under the `level:` that the warning names |
| a lavaan model with a residual covariance beside an arrow between the same two variables, such as `M ~~ Y` beside `Y ~ M`, and no instrument (#871) | the path is not identified. An equality constraint or `se = "bootstrap"` could hide that, and the estimate depended on the starting values | medfit now stops and says which path. The test is silent where it cannot tell, so a fit that runs is no proof |
| `@estimates` or `@vcov` read by the names `m_X`, `y_X` or `y_M`, from a `standardized = TRUE` lavaan extract whose model uses such a name as a label for another parameter (#872) | the entry was the labeled parameter, not the path. The effects were right | medfit now stops. Rename the label, and read the paths from `@a_path`, `@b_path` and `@c_prime`: a standardized extract has no entries with the second names |
| `fit_mediation()` (`glm` engine) with a formula value outside `data`, such as a vector in your workspace, together with `subset` or missing values; or with the outcome in `offset =` (#868) | the value could be paired with the wrong rows: an `a` path of .456 for .562 in one example. With the outcome as offset, paths could be 0 | medfit now stops. Put the variable in `data`, and remove the offset. A value that is read inside a function of your own is not checked |

Standard errors of single paths, of each `a_j * b_j` and of the direct effect of `lm()` and `glm()` fits do not change. For the old numbers
of such fits, state every pair as zero: `residual_cov = M1 ~~ 0*M2`, or a `list()` with three or more mediators. Models with a
treatment-by-mediator product already estimated the covariance, and do not take a zero.

## New

- `residual_cov` in `extract_mediation()` and `fit_mediation()` states what you assume about the residuals of parallel
  mediators: `M1 ~~ M2` (estimated) or `M1 ~~ 0*M2` (zero). Without it medfit estimates the covariance where it can and says so. For a
  single-level lavaan or `fit_sem()` fit it checks the model and never changes it.
- `fit_mediation()` takes a list of mediator formulas, such as `list(M1 ~ X, M2 ~ X)` (`glm` engine).
- `print()` and `summary()` of parallel mediators show the residual correlation and how the equations were fitted.
- `@residual_cov$pairs` has one row per pair of mediators. `@residual_params` records where the residual variances and
  covariances of a single-level lavaan or `fit_sem()` fit are in `@estimates` and `@vcov`, for code that draws them together with the paths.

## Calls that now stop

- Lavaan models that do not identify a path, and labels that take a path's second name (table above).
- A single-level lavaan fit without a covariance matrix stopped before too; the message now says what to do (`medfit_error_no_covariance`).
- `fit_mediation()` with the `glm` engine: a formula value outside `data` with one entry per row when rows are dropped, reordered or
  repeated (put it in `data`); an abbreviated `glm()` argument that depends on rows, such as `off =`; and the outcome in `offset =`.
- Under `options(warn = 2)`, calls that get one of the new warnings.

## Known limitations

- The covariance is computed for ordinary linear regressions on the same rows, with the default covariance function. With
  sandwich standard errors, varying weights or a logistic mediator it stays 0, with a warning.
- A covariate of a mediator model that also affects the outcome belongs in the outcome model as well. Without it the paths, the
  effects and their standard errors can be wrong, and medfit does not warn.
- The identification test covers single-level lavaan models and the within level of two-level ones. `fit_sem()` has its own check.
- `fit_mediation(engine = "sem")` does not take formulas.
- `fit_sem()` can refuse a model as "nearly singular" when the mediators are very highly correlated, or a covariate is nearly equal to
  the treatment.
- The limitations of [0.31.0](../0.31.0/release-notes.md) still hold, except the one on parallel mediators.

## Dependents

`ParallelMediationData` and `JointMediationData` have the new property `residual_cov`; `MediationData`, `InteractionMediationData`, `SerialMediationData` and
`ParallelMediationData` have `residual_params`. Objects saved by 0.31.0 or earlier lack both: check with `S7::prop_exists()`.
Code that copies an object and gives it other estimates should set `residual_params` to `NULL`. RMediation 1.13.0
passes its medfit tests with this version. probmed 0.14.0 will require it.

## Release record

Tag `v0.32.0` at `fc1a3a78` (release PR #875, merge commit; same tree as `5b4060cd`). Full release check
[GREEN](../../local-full-runs/RECEIPT-2027-01-01-09f218519a.md) on that tree:

- Suite without the local-only files: 22,777 passed, 0 failed, 2 skipped. The 69 local-only files: 17,278 expectations, 0 failed.
- Simulation gates: the 12 local ones PASS; the others ran on GitHub for the release PR.
- `check-dev.py --site` on the candidate: passed. Package with Suggests hidden: 9,461 passed, 0 failed.
- Hosted: 27 checks green on the release PR, one skipped (the site deploy). After the merge the four `main` workflows were green; lint needed a
  rerun, because its first run could not reach a package server.
- RMediation 1.13.0: its tests that use medfit pass (1,281 passed, 0 failed).

The tagged source installs as 0.32.0: the covariance of `a1` and `a2` equals that of `vcov(lm(cbind(M1, M2) ~ X))`, the total effect equals the
coefficient of `lm(Y ~ X)`, a stated zero gives 0, and the new warning and the identification stop appear. The website shows 0.32.0.
