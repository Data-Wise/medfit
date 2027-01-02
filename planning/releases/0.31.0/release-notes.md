# medfit 0.31.0

A GitHub release (2026-12-31) that corrects results that were wrong without a message, above all from `extract_mediation()`, and
standard errors that `fit_sem()` could not give. Some calls that ran before now stop. CRAN stays on hold at 0.21.3. The
two-level API stays experimental.

## Check your results if you used

| Result | What was wrong | What to do |
|---|---|---|
| `extract_mediation(<lavaan fit>, standardized = TRUE)` (#859) | the estimates were standardized and the standard errors were not: .294 for .042 in one example. Parametric bootstrap intervals used the same wrong covariance matrix | extract again, and rerun the intervals |
| a mediator model for another variable, for a transform such as `log(M) ~ X` with `M` in the outcome model, or with the two categories of the mediator the other way round (#859) | the indirect and the total effect; with a treatment-by-mediator product the direct effect too | medfit now stops: use the same variable and coding in both models |
| parallel mediators of which one predicts another, also through a transform such as `I(M1^2)` (#859, #864) | the path between the mediators was left out | medfit now stops: for a chain use `structure = "serial"`, with the mediators in causal order. Mediators that predict each other are not supported |
| a mediator model with the outcome as a predictor, or in an `offset()` (#859, #864) | all effects | medfit now stops: remove the outcome |
| an `offset()` with a copy of the treatment, a mediator or the outcome under another name, such as a centered one (#864) | the effects: -.08 for .74 in one example | medfit now stops in one case, `Y ~ X + Mc + offset(M1)` with `Mc` a centered `M1`. **It finds no other copy, so check yours.** Remove the offset, and keep one version of the variable as a predictor |
| `lm()` or `glm()` fits made with `subset =`, given with `data` (#859) | `@n_obs` counted all rows of `data`, and `@data` had them | extract again, with `data`. If the models used different rows, medfit warns when it can match them: refit them on the same rows |
| your own covariance function (`vcov_fun =`) with a covariate far from 0 and its square, such as a raw day number, or with a raw time in seconds as the mediator of a product (#858) | the standard errors, up to 378,000 times too large in one example. Not corrected | center the variable, and fit again. `tidy()`, `confint()` and the parametric bootstrap now warn when they find it, but they do not find every case |
| `fit_sem(se_type = "sandwich")` with a predictor extremely far from 0 compared with its spread, such as a mean 10 million times the standard deviation (#860) | the standard errors, by a few percent | fit again; with constraints, center the predictor first |

Other estimates do not change, nor do other standard errors, except those that were `NA` (below).

## Calls that now stop

- The mediator models, structures and offsets named in the table above.
- An argument that `extract_mediation()` does not use for the kind of model, such as a misspelled one, or `interaction` for
  `lm()` fits.
- `standardized = TRUE` with the four-way decomposition of a treatment-by-mediator product: the standardized coefficients
  have different scales. Use the unstandardized paths, or standardize the variables before you form the product.
- `treatment` and `mediator` that name the same variable.

## Standardized lavaan extracts

- A path fixed at a number other than 0 can have no standardized standard error. It is then `NA`, and so are those of the
  effects that depend on it. If lavaan gives no standardized covariance matrix, as with `ceq.simple = TRUE`, all are `NA`:
  refit without that option.
- The parametric bootstrap stops when the covariance matrix has missing values.
- Parameters that share a label are named by their path, such as `Y~X`: they are equal only before they are standardized.

## `fit_sem()` (#860)

- Models with variables of very different size now have standard errors. They were `NA`, with the warning "the model may not
  be identified", for example when the outcome was multiplied by 10,000. The estimates were right. With `estimator = "MLR"`
  such models stopped with an error about a singular matrix, and now have their scaled test. Extreme sizes, such as a factor
  of 10 billion, can still prevent a solution.
- A covariance fixed at a large value, as in `M1 ~~ 2*M2`, fits. It stopped with "no start converged".
- A model with latent variables whose residual covariances are impossible gives a warning.

## Other changes

- Names on `treatment`, `mediator` or `outcome`, as in `mediator = c(a = "M1", b = "M2")`, are ignored. They stopped valid
  calls (#864).
- Models with several mediators and a treatment-by-mediator product keep their covariance matrix with more than about 46,000
  rows. It had `NA` (#864).
- Messages about lost digits also name `poly(day, 2)` (#856).

## Known limitations

- For parallel mediators from separate `lm()` or `glm()` fits, the covariance matrix has 0 between the mediator models. When
  the mediators' residuals are correlated, intervals of the total indirect effect are too narrow or too wide: in one
  simulation nominal 95% intervals covered 89.3%, 87.5% and 98.0% at residual correlations of .5, .8 and -.5. Use
  `bootstrap_mediation(method = "nonparametric")` with a statistic that refits all models, or fit the model with `fit_sem()`
  and state `M1 ~~ M2`.
- An `offset()` with a copy of a variable under another name is found in one case only (the table above).
- `fit_sem()` can refuse a model as "nearly singular" when the mediators are very highly correlated, or a covariate is nearly
  equal to the treatment.
- The limitations of [0.30.0](../0.30.0/release-notes.md) still hold.

## Dependents

No property or class changed. `@estimates` and `@vcov` of `standardized = TRUE` extracts now hold standardized values only, and
`@vcov` can have `NA`. `extract_mediation()` stops on arguments it does not use, so do not pass `data` with a lavaan fit. probmed 0.12.0 gives no wrong result with this version in our tests; 17 of its own tests expect the
old behavior.

## Release record

Tag `v0.31.0` at `d188d6f4` (release PR #866, merge commit; same tree as `ae66690e`). Full release check
[GREEN](../../local-full-runs/RECEIPT-2026-12-31-ceafbd8fc5.md) on that tree:

- Suite without the local-only files: 19,357 passed, 0 failed, 2 skipped. The 67 local-only files: 16,656 expectations, 0 failed.
- Simulation gates: the 12 local ones PASS; the others ran on GitHub for the release PR.
- `check-dev.py --site` on the candidate: passed.
- Tests of the built package with Suggests hidden: 14,161 passed. One test file used `yaml` without checking for it; it now skips.
- Hosted: 27 checks green on the release PR, one skipped (the site deploy). After the merge the four `main` workflows were green.
- probmed 0.12.0 and its dev: 8 failures and 9 errors, all in tests that expect the old behavior; no wrong result.

The tagged source installs as 0.31.0: the NIE of a one-mediator model equals the hand calculation, a chain in a named list of models
stops, standardized standard errors equal lavaan's, and `fit_sem()` has standard errors with the outcome multiplied by 10,000. The
website shows 0.31.0.
