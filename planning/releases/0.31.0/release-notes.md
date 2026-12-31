# medfit 0.31.0

A GitHub release (2026-12-31) that corrects results that were wrong without a message, above all from `extract_mediation()`, and
standard errors that `fit_sem()` could not give. Some calls that ran before now stop. CRAN stays on hold at 0.21.3. The
two-level API stays experimental.

## Check your results if you used

| Result | What was wrong | What to do |
|---|---|---|
| `extract_mediation(<lavaan fit>, standardized = TRUE)` (#859) | the estimates were standardized and the standard errors were not: .294 for .042 in one example. Parametric bootstrap intervals too | extract again, and rerun the intervals |
| a mediator model for another variable, or for a transform such as `log(M) ~ X` with `M` in the outcome model (#859) | the indirect and the total effect | medfit now stops: fit the mediator itself |
| `structure = "parallel"` for mediators that predict each other, also with a named list of models (#859, #864) | the path between the mediators was left out | medfit now stops: use `structure = "serial"` for a chain |
| a mediator model with the outcome as a predictor, or in an `offset()` (#859, #864) | all effects | medfit now stops: remove the outcome |
| a copy of the mediator in the outcome model, such as a centered one, next to an `offset()` with the original (#864) | the indirect effect: -.08 for .74 in one example | medfit now stops: put the offset in the formula as a predictor |
| `lm()` or `glm()` fits made with `subset =`, given with `data` (#859) | `@n_obs` and `@data` had all rows. The effects and their standard errors were right | extract again if you use the sample size or the data |
| your own covariance function (`vcov_fun =`) with a raw day number and its square, or with a raw time in seconds as the mediator of a product (#858) | the standard errors, up to 378,000 times too large in one example. Not corrected: medfit now warns when it finds it | center the variable, and fit again |

Estimates and standard errors of other `lm()`, `glm()`, `lmer()` and lavaan extracts do not change.

## Calls that now stop

- The models in the table above.
- Arguments that `extract_mediation()` does not use for the kind of model, such as a misspelled one, or `interaction` for
  `lm()` fits.
- `standardized = TRUE` with a treatment-by-mediator product: the standardized coefficients have different scales.
- `treatment` and `mediator` that name the same variable.

## `fit_sem()` (#860)

- Standard errors no longer depend on the units. They were `NA` when a variable was very large or very small, such as an
  outcome multiplied by 10,000. The estimates were right. Sandwich standard errors with a predictor extremely far from 0
  compared with its spread (a mean 10 million times the standard deviation) were a few percent off, and are right now for
  models without constraints.
- A covariance fixed at a large value, as in `M1 ~~ 2*M2`, fits. It stopped with "no start converged".
- A model with latent variables whose residual covariances are impossible gives a warning.

## Other changes

- Names on `treatment`, `mediator` or `outcome`, as in `mediator = c(a = "M1", b = "M2")`, are ignored. They stopped valid
  calls (#864).
- Models with several mediators and a treatment-by-mediator product keep their covariance matrix with more than about 46,000
  rows. It had `NA` (#864).
- Messages about lost digits also name `poly(day, 2)` (#856).

## Known limitations

- Intervals of the total indirect effect are too narrow for parallel mediators whose errors are correlated, when each model is
  fitted alone (`lm()`, `glm()`, `fit_mediation()`): 95% intervals covered 88 to 90% in a simulation. The calculation that
  corrects this is in the package but not in use, so no result changes. Until then use `method = "nonparametric"`, or fit the
  model with `fit_sem()` and state `M1 ~~ M2`.
- An `offset()` with a copy of a variable under another name is found in one case only (the table above). Otherwise the effects
  can be wrong without a message.
- `fit_sem()` refuses models whose mediators correlate about .99 ("nearly singular").
- The limitations of [0.30.0](../0.30.0/release-notes.md) still hold.

## Dependents

No property or class changed. `@estimates` and `@vcov` of `standardized = TRUE` extracts now hold standardized values for all
parameters.

## Release record

Written after the release.
