# medfit 0.32.0

A GitHub release (2027-01-01) about parallel mediators whose residuals are correlated: standard errors that ignored the
correlation are corrected, models that assume it away now say so, and models that do not identify a path now stop. Estimates do
not change. CRAN stays on hold at 0.21.3. The two-level API stays experimental.

## Check your results if you used

| Result | What was wrong | What to do |
|---|---|---|
| standard errors and intervals of the total indirect effect, the total effect or a contrast, for parallel mediators from `lm()` or `glm()` fits (#868) | the covariance between the mediator equations was 0. When the mediators' residuals are correlated, intervals were too narrow or too wide: nominal 95% intervals of the total indirect effect covered 87.5% at a residual correlation of .8 and 97.8% at -.5 (n = 400). Now 94.8% and 94.6% | extract again. Parametric bootstrap intervals change too |
| the same effects from a lavaan or `fit_sem()` model without the line `M1 ~~ M2` (#869) | nothing in medfit: the model fixes the residual covariance at 0, and the standard errors can depend on that | medfit now warns. Add `M1 ~~ M2` to the model and fit again, or write `M1 ~~ 0*M2` if you mean the zero |
| a lavaan model with a residual covariance beside an arrow between the same two variables, such as `M ~~ Y` beside `Y ~ M`, and no instrument (#871) | the path is not identified. An equality constraint or `se = "bootstrap"` could hide that, and the estimate depended on the starting values | medfit now stops and says which path. The test is silent where it cannot tell, so a fit that runs is no proof |
| `@estimates` or `@vcov` read by the names `m_X`, `y_X` or `y_M`, from a `standardized = TRUE` lavaan extract whose model uses such a name as a label for another parameter (#872) | the entry was the labeled parameter, not the path. The effects were right | medfit now stops. Rename the label |

Standard errors of single paths, of each `a_j * b_j` and of the direct effect do not change. For the old numbers, state every pair
as zero: `residual_cov = M1 ~~ 0*M2`.

## New

- `residual_cov` in `extract_mediation()` and `fit_mediation()` states what you assume about the residuals of parallel
  mediators: `M1 ~~ M2` (estimated) or `M1 ~~ 0*M2` (zero). Without it medfit estimates the covariance and says so. For a
  lavaan or `fit_sem()` fit it checks the model and never changes it.
- `fit_mediation()` takes a list of mediator formulas, such as `list(M1 ~ X, M2 ~ X)` (`glm` engine).
- `print()` and `summary()` of parallel mediators show the residual correlation and how the equations were fitted.
- `@residual_cov` records each pair of mediators. `@residual_params` records where the residual variances of a lavaan or
  `fit_sem()` fit are in `@estimates` and `@vcov`, for code that draws them together with the paths.

## Calls that now stop

- Lavaan models that do not identify a path, and labels that take a path's second name (table above).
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
- The limitations of [0.30.0](../0.30.0/release-notes.md) still hold.

## Dependents

`ParallelMediationData` and `JointMediationData` have the new property `residual_cov`; `MediationData`, `InteractionMediationData`, `SerialMediationData` and
`ParallelMediationData` have `residual_params`. Saved objects lack both: check with `S7::prop_exists()`. RMediation 1.13.0
passes its medfit tests with this version. probmed 0.14.0 will require it.
