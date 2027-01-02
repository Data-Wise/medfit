# Troubleshooting: errors and warnings

Find your message in the tables below (use your browser’s search), read
the cause, and apply the fix. Every message here is quoted from the
package and checked by a test, so the wording matches what you see.

> **At a glance**
>
> **Use this when:** a call stopped with an error or printed a
> warning.  
> **You get:** the message, its likely cause and the fix, with the most
> common errors first.  
> **Reading time:** 25 min

> **First, check your version**
>
> Examples on this site need medfit 0.23.0 or later for the estimator
> examples (the `"MLF"`, `"MLM"`, `"MLMV"` and `"MLMVS"` estimators and
> the corrected `"MLR"` statistic) and 0.24.0 for the bootstrap
> diagnostics; each page names the version a feature needs. The old
> 0.3.2 lacks both. If `mediation_demo` or
> [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
> is “not found”, run `packageVersion("medfit")`: you may have 0.3.2.
> See [What changed since CRAN 0.3.2 and
> 0.21.3](https://data-wise.github.io/medfit/dev/articles/guide-changes.md).

## Most common errors

| You see | Likely cause | Go to |
|----|----|----|
| `object 'mediation_demo' not found` or `could not find function "fit_sem"` (R’s own messages) | you have an old release such as 0.3.2, which lacks them | [First, check your version](#first-check-your-version) |
| `Treatment variable 'treatment' must be in formula_m` | the treatment (or the mediator, in `formula_y`) is missing from a formula | [Fitting with `fit_mediation()` and `med()`](#fitting-with-fit_mediation-and-med) |
| `no start converged` | the sem engine’s solver found no solution that passes its checks; the tail of the message says why | [The sem engine](#native-engine) |
| `The between level is not identified, so only the within-level paths are returned` (a warning) | the ICC of the treatment or of a mediator is below 0.01, so the between effects are `NA` | [Two-level mediation](#two-level-mediation) |
| `clusters: inference on the cluster-level paths is unreliable` (a warning) | fewer than 10 clusters, too few for a model-based interval | [Cluster engine](#cluster-engine) |
| `A product (interaction) term is not supported for a two-level fit` | a `:` term or `interaction =` on a two-level fit, which refuses it | [Two-level mediation](#two-level-mediation) |

**Jump to:** [Fitting](#fitting-with-fit_mediation-and-med) \|
[regmedint](#the-regmedint-engine) \|
[Extracting](#extracting-from-fitted-models) \|
[Bootstrap](#bootstrap-and-intervals) \| [Cluster](#cluster-engine) \|
[Two-level](#two-level-mediation) \| [sem engine](#native-engine) \|
[FIML](#bounded-fiml-refusals) \| [Not
errors](#messages-that-are-not-errors) \| [Still stuck?](#still-stuck)

## Fitting with `fit_mediation()` and `med()`

| You see | Cause | Fix |
|----|----|----|
| `Treatment variable 'treatment' must be in formula_m` | the treatment is missing from the mediator formula | add it: `mediator1 ~ treatment + ...` |
| `Mediator variable 'mediator1' must be in formula_y` | the mediator is missing from the outcome formula | add it: `outcome ~ treatment + mediator1 + ...` |
| `must be in data` | [`med()`](https://data-wise.github.io/medfit/dev/reference/med.md) was given a variable name that is not a column | check the spelling; the message lists the valid names |
| `Must be element of set {'glm','regmedint','lmer','sem','native'}` | `engine` is misspelled | use one of the four engines: `"glm"`, `"regmedint"`, `"lmer"` or `"sem"` (the sem engine; `"native"` is its legacy spelling) |
| `is only used with engine = "sem"` | `model =` was given to another engine | use `engine = "sem"`, or pass formulas instead of `model` |
| `engine = "lmer" needs` | the `lmer` engine has no `cluster` | add `cluster = "school"` (the cluster variable’s name) |
| `` `cluster` is only used with engine = "lmer" or engine = "sem" `` | `cluster =` was given to another engine | add `engine = "lmer"` (treatment assigned to whole clusters) or `engine = "sem"` with a two-level model (see [Two-level mediation](#two-level-mediation)), or drop `cluster` |
| `contains the random-effect term` | a random-effect term (written with a vertical bar) is in a formula for the `lmer` engine | write fixed effects only; the engine adds the random intercept. For a slope use `engine_args = list(random_y = ~ M)` |

## The `regmedint` engine

| You see | Cause | Fix |
|----|----|----|
| `engine = "regmedint" does not support` | `weights` was given | use the `glm` engine for weights |
| `supports se_type = "model" only` | `se_type = "sandwich"` was given | use the `glm` engine for sandwich standard errors |
| `must be a numeric 0/1 variable for engine = "regmedint"` | the treatment is not coded 0/1 | recode it as 0/1, or pass `engine_args = list(a0 = , a1 = )` |
| `regmedint fits the mediator model with the same covariates as the outcome model` | the two formulas have different covariates | give both formulas the same covariates |
| `needs a data column as the response of` | a response is transformed, such as `log(Y)` | compute the column first; use a transformed mediator in both formulas |
| `cannot fit the offset in` | a formula has an [`offset()`](https://rdrr.io/r/stats/offset.html) | use the `glm` engine when the mediator model is linear and the offset does not contain the treatment or the mediator; with a treatment-by-mediator product, the outcome model must be linear too |
| `always fits an intercept` | a formula removes the intercept | use the `glm` engine |
| `always fits the main effects of the treatment and the mediator` | `formula_y` has `X:M` without `X` or `M` | write `X * M` |
| `it fits this family with the` | the family has another link, such as probit | for `family_y` without `X:M`, use the `glm` engine; for `family_m`, use the identity link |

## Extracting from fitted models

| You see | Cause | Fix |
|----|----|----|
| `Can't find method for` | a raw `lm` or `glm` was passed to [`nie()`](https://data-wise.github.io/medfit/dev/reference/nie.md), [`pm()`](https://data-wise.github.io/medfit/dev/reference/pm.md) and so on ([`tidy()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md) says `no applicable method` instead) | call [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md) first and use its result |
| `requires 'mediator_models'` | two or more mediators and no `mediator_models` | pass a list of the models for mediators 2 to k, in order |
| `must be the model for mediator 2` | `mediator_models` is in the wrong order | put each model in the order of the `mediator` vector |
| `The mediator model has the response` | the left side of the mediator model is another variable, a transform of the mediator, or a category coded in another way than in the outcome model; `a * b` would not be the indirect effect | put the same variable on the left side as in the outcome model, for example `log(M)` in both |
| `The mediators are not parallel` | `structure = "parallel"`, but a mediator model uses another mediator, also as `log(M1)` | use `structure = "serial"` with the mediators in causal order, or remove the term |
| `The mediators do not form a chain` | a mediator model uses a later mediator, or two mediators predict each other | list the mediators in causal order; two that predict each other are not supported |
| `as a predictor. The effects would be wrong: a mediator comes before the outcome` | a mediator model has the outcome on its right side, often through `M ~ .` | remove the outcome from that model |
| `extract_mediation() does not use` | an argument is misspelled or belongs to another kind of model | use the suggested name, or remove the argument |
| `standardized = TRUE is not supported with a treatment-by-mediator product` | standardized coefficients of a product have different scales and do not combine | standardize the variables before you form the product, or use the unstandardized paths |
| `applies only when the outcome model has a treatment-by-mediator` | `m_star` was given but the outcome model has no `treatment * mediator` term | drop `m_star`, or add the product term |
| `requires an interaction term` | `decomposition = "four_way"` without a `treatment:mediator` term | add the product term, or use `decomposition = "two_way"` |
| `Four-way decomposition currently supports continuous (Gaussian)` | the four-way decomposition with a binary or count variable | fit the interaction on continuous variables; see [Treatment-by-mediator interaction](https://data-wise.github.io/medfit/dev/articles/model-interaction.md) |
| `The paths are those where the covariate is 0` (a warning, class `medfit_moderated_path`) | a model has a product of the treatment or the mediator with a covariate, such as `X * C` | center the covariate to get the paths at its mean, and write `I(X * C)` as `X * C`; or drop the product |
| `has an offset that depends on` (class `medfit_error_path_offset`) | the offset of an [`lm()`](https://rdrr.io/r/stats/lm.html), [`glm()`](https://rdrr.io/r/stats/glm.html) or `lmer()` fit, or the `offset` argument of [`fit_mediation()`](https://data-wise.github.io/medfit/dev/reference/fit_mediation.md), contains the treatment or a mediator, such as `offset(0.5 * X)` | put the term in the formula as a predictor |
| `The effects use only the main coefficient` (a warning, class `medfit_nonlinear_path`) | a model also has a transform of the treatment or a mediator, such as `I(M^2)` next to `M` | use a model without the term for the effects; the path coefficients are unchanged |
| `medfit cannot use` (class `medfit_error_nonlinear_path`) | a product with a transform, such as `X:I(M^2)`, or a transform of the treatment or another mediator in the mediator model together with an `X:M` product | use a model without the transform or, for [`lm()`](https://rdrr.io/r/stats/lm.html) and [`glm()`](https://rdrr.io/r/stats/glm.html) fits, write the product as `X:M` |
| `cannot tell the value at no treatment of the function-wrapped term(s)` | the mediator model has a term such as `I(X * C)` and the outcome model has `X:M` | write the product as `X:C` |
| `has a covariate column named` | a column of a model has the name of the treatment, a mediator, their product or another column, such as the column `M1` of a factor `M` next to a mediator `M1`; coefficients are read by name, so the effects could be wrong | rename the variable or the levels of the factor, and refit |
| `The mean of the mediator without treatment cannot be rebuilt` (a warning, class `medfit_warning_reference_mean_missing`) | [`tidy()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md) or [`confint()`](https://rdrr.io/r/stats/confint.html) of a result with a treatment-by-mediator product whose `@data`, which holds the covariate means, was removed or replaced; results pooled over imputed data sets are an example | the standard errors of INTref, the NDE and the total effect are `NA`, the other effects are right; use the result as [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md) or [`fit_mediation()`](https://data-wise.github.io/medfit/dev/reference/fit_mediation.md) returned it, or bootstrap. With several mediators only results made by medfit 0.28.0 or earlier, or without their `equations`, are affected, and [`joint_effects()`](https://data-wise.github.io/medfit/dev/reference/joint_effects.md) gives `NA` too: extract again |
| `so their residual covariance is fixed at 0` (a warning, class `medfit_warning_residual_cov_fixed_unstated`; with three or more mediators `so they are fixed at 0`) | the lavaan or [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md) model of parallel mediators has no line `M1 ~~ M2`; standard errors, above all of the total indirect effect, can depend on that 0 | add `M1 ~~ M2` to the model to estimate it, or `M1 ~~ 0*M2` to state the zero; see [Parallel mediation](https://data-wise.github.io/medfit/dev/articles/model-parallel.html#in-lavaan-and-fit_sem-models) |
| `medfit does not change or refit a model` (class `medfit_error_residual_cov_invalid`) | `residual_cov` states something that the fitted lavaan or [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md) model does not have, for example `M1 ~~ M2` for a covariance that the model fixes at 0 | write the line in the model and fit again, or state what the model has; the message gives both |
| `other values fit the data equally well` (class `medfit_error_not_identified`) | the lavaan model does not identify a path that the effects use, so its estimate depends on the starting values; most often `M ~~ Y` beside `Y ~ M`, or `M1 ~~ M2` beside `M2 ~ M1`, without an instrument | leave the covariance out, or hold a parameter that the message names at a value that you can justify; see [When the model does not identify a path](https://data-wise.github.io/medfit/dev/articles/extraction.html#when-the-model-does-not-identify-a-path) |
| `has no covariance matrix of the estimates` (class `medfit_error_no_covariance`) | the single-level lavaan fit was made with `se = "none"`, or lavaan could not compute the matrix: a parameter that is not identified, a parameter at a bound, or a variance near 0 | fit the model again with standard errors, or change what the message names; the warnings of the lavaan fit can say more |
| `quick() requires a MediationData` | [`quick()`](https://data-wise.github.io/medfit/dev/reference/quick.md) got something other than a simple, serial or cluster result: a raw model, or a parallel, interaction, joint or two-level object | for a raw model use [`med()`](https://data-wise.github.io/medfit/dev/reference/med.md), [`fit_mediation()`](https://data-wise.github.io/medfit/dev/reference/fit_mediation.md) or [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md) first; for the other objects use [`nie()`](https://data-wise.github.io/medfit/dev/reference/nie.md) and [`tidy()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md) |
| `parm must be 'paths' or 'effects'` | [`confint()`](https://rdrr.io/r/stats/confint.html) got another `parm` | use `"paths"` or `"effects"` |

## Bootstrap and intervals

| You see | Cause | Fix |
|----|----|----|
| `mediation_data is required for parametric bootstrap` | the parametric and plugin methods need a fitted result | pass `mediation_data = fit`, or use `method = "nonparametric"` with `data` |
| `resamples whole clusters and needs method = "nonparametric"` | `cluster =` was combined with another method | set `method = "nonparametric"` |
| `the cluster variable ... has missing values` (an error, class `medfit_error_bootstrap_cluster`) | `cluster =` names a column with a missing id; a resample that drew it would have no rows | drop the rows with a missing cluster id before bootstrapping |
| `Too many bootstrap samples failed` | your statistic function errors on most resamples | run `statistic_fn` once on your data and fix the error it raises |
| `bootstrap samples failed and were excluded` (a warning, class `medfit_warning_bootstrap_failed`) | a few refits failed; the message gives their share of the requested replicates; the interval uses the rest | no action if it is a small share; otherwise check the statistic and the model |
| `has endpoints that rest on the most extreme replicates` (a warning, class `medfit_warning_bootstrap_extreme_endpoints`) | the valid replicates are too few for the requested `ci_level` (the rule of `boot`) | raise `n_boot` or lower `ci_level` |
| `The covariance matrix of the estimates is inaccurate` (a warning, class `medfit_warning_vcov_inaccurate`) | `method = "parametric"` with a covariate far from 0 and its square, such as a raw day number, or a raw year with `vcov_fun = sandwich::vcovHC`; a `vcov_fun` of your own gives it whenever such a covariate is in a model, even when the function is right; the interval can be wrong, above all for an effect that uses the intercept or the covariates, such as the NDE with a treatment-by-mediator product | center the variable before you square or multiply it, or [use `poly()`](#poly-for-a-date-and-its-square), or remove a term, and refit; or use `method = "nonparametric"`, which does not use this matrix |
| `The covariance matrix of the estimates cannot be used for the parametric bootstrap` | the same cause, but the matrix is much worse; or a parameter with variance 0 that has a covariance with another one | the same fix; for a matrix you built yourself, correct it |
| `The covariance matrix of the estimates has a negative variance` | a variance in `@vcov` is negative; the message names the estimate | the same fix |
| `The estimates or their covariance matrix have missing or infinite values` | a term the model could not estimate, or a fit without standard errors | remove the term, or use `method = "nonparametric"` |
| `The covariance matrix of the estimates is too inaccurate for some standard errors` (a warning, class `medfit_warning_vcov_inaccurate`) | [`tidy()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md) or [`confint()`](https://rdrr.io/r/stats/confint.html) of a fit with such a covariate; most often the NDE and the total effect with a treatment-by-mediator product. With a `vcov_fun` of your own they can be right and still be named, because medfit cannot check your function | the message names the standard errors that are `NA` and those that can be wrong; the estimates are not affected. Center the covariate before you square or multiply it, or [use `poly()`](#poly-for-a-date-and-its-square), and refit. For robust standard errors use `fit_mediation(se_type = "sandwich")`, which is more accurate than `vcov_fun = sandwich::vcovHC` |

### `poly()` for a date and its square

For a covariate that enters a model only as `day + I(day^2)`, you can
write `poly(day, 2)` in the formula of
[`lm()`](https://rdrr.io/r/stats/lm.html),
[`glm()`](https://rdrr.io/r/stats/glm.html) or
[`fit_mediation()`](https://data-wise.github.io/medfit/dev/reference/fit_mediation.md)
with the default engine. The model is the same one, so the effects are
too, and their standard errors do not lose accuracy to rounding. The
coefficients of the date itself change their meaning.

Center the variable instead when:

- it is multiplied by another variable, such as the treatment: the paths
  then refer to another value of the date, and the effects change;
- the model has no intercept: `poly(day, 2)` is then a different model;
- it is the treatment or the mediator, which medfit finds by its name;
- it has missing values and you call
  [`lm()`](https://rdrr.io/r/stats/lm.html) or
  [`glm()`](https://rdrr.io/r/stats/glm.html) yourself:
  [`poly()`](https://rdrr.io/r/stats/poly.html) stops.
  [`fit_mediation()`](https://data-wise.github.io/medfit/dev/reference/fit_mediation.md)
  drops these rows first.

With only two different values, a square cannot be estimated at all:
remove it.

## Cluster engine

| You see | Cause | Fix |
|----|----|----|
| `varies within clusters; 1-1-1 designs are not supported yet` | the treatment differs among members of a cluster | the `lmer` engine needs the treatment assigned to whole clusters; when the treatment varies within clusters (1-1-1), use [Two-level mediation](#two-level-mediation) |
| `has no cluster-mean term for` | an `lmer` pair was passed without the mediator’s cluster mean | add the cluster mean and the within-cluster term to the outcome model; see [Cluster-randomized trials](https://data-wise.github.io/medfit/dev/articles/model-cluster.md) |
| `clusters: inference on the cluster-level paths is unreliable` (a warning, fewer than 10 clusters) | too few clusters for any model-based interval | use `bootstrap_mediation(cluster = )` for the products |
| `fewer than 25` (a warning) | 10 to 24 clusters with model-based standard errors | add `se_type = "kr"`, and bootstrap clusters for the products |

## Two-level mediation

The two-level route is
[`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
on a `lavaan` fit with `level:` blocks (see [Two-level
mediation](https://data-wise.github.io/medfit/dev/articles/model-twolevel.md));
with several mediators, `mediator = c("M1", "M2")`. The sem engine fits
the same model from `fit_sem(model, data, cluster = )`; the rows from
`medfit_error_twolevel_cluster` on (after the multigroup row) are what
it,
[`twolevel_equal_indirect()`](https://data-wise.github.io/medfit/dev/reference/twolevel_equal_indirect.md)
and the comparison functions refuse or warn about. Each condition
carries a class, so you can handle or silence one kind.

| You see | Class | Cause | Fix |
|----|----|----|----|
| `The between level is not identified, so only the within-level paths are returned` (a warning) | `medfit_between_unidentified` | the ICC of the treatment or of any mediator is below 0.01, a between covariance is not finite or not positive definite, or the fit did not converge | read the within results, or fix the design; the between effects and the contrast are `NA` |
| `The between-level variance of the treatment or the mediator is small` (a warning) | `medfit_warning_between_weak` | an ICC between 0.01 and 0.05 | the between results are kept but may be imprecise |
| `The unrestricted (h1) ICC is not available from this fit` (a warning, lavaan route) | `medfit_warning_twolevel_icc_h1_unavailable` | the lavaan fit has no h1 estimate (`h1 = FALSE`) | the within-only rule used the model-implied ICC; refit without `h1 = FALSE` |
| `The unrestricted (h1) ICC could not be estimated from these data` (a warning, native route) | `medfit_warning_twolevel_icc_h1_unavailable` | too few clusters for the between-level variables, or collinear variables | the within-only rule used the model-implied ICC; check the data |
| `The unrestricted (h1) EM did not converge` (a warning, native route) | `medfit_warning_twolevel_icc_h1_unconverged` | the EM for the h1 ICC hit its iteration limit | an ICC near 0.01 or 0.05 may be on the wrong side of the cut; treat the within-only or weak call as provisional |
| `The contrast NIE_within - NIE_between is NA` (a warning) | `medfit_warning_twolevel_constrained` | both a and b are equated across levels (a shared label, an `==` row or an algebraic equality), so the contrast is zero by constraint; with only one of them equated the contrast is returned. With several mediators the rule is per mediator: a specific contrast is `NA` when both a and b of that mediator are equated, the total contrast only when that holds for every mediator | free `a` or `b` across levels to compare the levels |
| `The lavaan fit is not admissible` (a warning) | `medfit_warning_twolevel_inadmissible` | lavaan’s `post.check` is `FALSE`, for example a negative variance | inspect the fit before using the numbers |
| `is negative or missing; its standard error is NA` (a warning) | `medfit_warning_vcov_diagonal` | a variance on the diagonal of the two-level covariance matrix is negative, missing or not finite; one warning covers the whole vector | the affected standard errors are `NA`, not guessed; inspect the lavaan fit (often an inadmissible fit, see the row above) before using them |
| `Two-level estimates and between-level standard errors are unreliable with few clusters` (a warning) | `medfit_warning_twolevel_few_clusters` | fewer than 50 clusters (a judgment, not a published cutoff) | treat the between results as rough; `options(medfit.twolevel_min_clusters = )` changes the threshold |
| `is ignored for a two-level fit` (a warning, once per session) | `medfit_warning_twolevel_labels_ignored` | `a_label`, `b_label` or `cp_label` was set | none needed: the paths are read by variable names and level |
| `standardized = TRUE is not supported for a two-level fit` | `medfit_error_twolevel_standardized` | a standardized path mixes the within and the between variances | use the unstandardized paths |
| `A product (interaction) term is not supported for a two-level fit` | `medfit_error_twolevel_product` | a `:` term in a regression, or `interaction =` | remove the product |
| `serial mediation is not supported for a two-level fit` | `medfit_error_twolevel_unsupported` | a mediator is regressed on another mediator at either level | keep the mediators parallel (each regressed on the treatment only) |
| `is not in the model at the` | `medfit_error_twolevel_unsupported` | the treatment or mediator is missing at one level (a cluster-level treatment, 2-1-1) | use `fit_mediation(engine = "lmer", cluster = )`; see [Cluster-randomized trials](https://data-wise.github.io/medfit/dev/articles/model-cluster.md) |
| `is not assumed to be 0` | `medfit_error_twolevel_path_missing` | a path (`M ~ X`, `Y ~ M` or `Y ~ X`) is absent at a level | add it to the model, or fix it with `0*` |
| `The two-level fit is not usable` | `medfit_error_twolevel_unusable` | the fit did not converge, or the within covariance is missing or not positive definite | fix the fit |
| `is defined only for nie()` | `medfit_error_twolevel_level` | `level = "contrast"` for [`nde()`](https://data-wise.github.io/medfit/dev/reference/nde.md), [`te()`](https://data-wise.github.io/medfit/dev/reference/te.md) or [`pm()`](https://data-wise.github.io/medfit/dev/reference/pm.md), or for [`twolevel_statistic()`](https://data-wise.github.io/medfit/dev/reference/twolevel_statistic.md) with `effect = "nde"` or `"te"` | use [`tidy()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md) for those contrasts |
| `needs the between level, which is not identified` | `medfit_between_unidentified` (an error here) | [`twolevel_statistic()`](https://data-wise.github.io/medfit/dev/reference/twolevel_statistic.md) was asked for a between effect or the contrast of a within-only fit (with several mediators, a `level` other than `"within"`) | fix the between level (see the first row of this section), or bootstrap a within effect |
| `is NA: both a and b` | `medfit_error_twolevel_constrained` | `twolevel_statistic(effect = "nie_contrast")` on a fit that equates both a and b across levels; with several mediators, `level = "contrast"` for `effect = "nie_j"` when both a and b of that mediator are equated, or for `effect = "nie"` when that holds for every mediator | bootstrap the within and the between effect separately |
| `are required for a lavaan fit` | `medfit_error_twolevel_unsupported` | [`twolevel_statistic()`](https://data-wise.github.io/medfit/dev/reference/twolevel_statistic.md) got a `lavaan` fit without `treatment`, `mediator` and `outcome` | name the three variables (`mediator` as a vector for several mediators) |
| `is listed more than once` | `medfit_error_twolevel_unsupported` | a name appears twice in `mediator` | pass each mediator once |
| `is listed both as a mediator and as the` | `medfit_error_twolevel_unsupported` | the treatment or the outcome is also in `mediator` | give each variable one role |
| `is listed as a mediator but is not regressed on the treatment` | `medfit_error_twolevel_unsupported` | a variable in `mediator` predicts another mediator but has no row on the treatment at that level: it is a covariate | leave it in the model and drop it from `mediator` |
| `is not defined for several mediators` | `medfit_error_twolevel_unsupported` | [`twolevel_statistic()`](https://data-wise.github.io/medfit/dev/reference/twolevel_statistic.md) with several mediators got a one-mediator effect such as `"nie_between"` | use `effect = "nie"`, `"nie_j"`, `"nde"` or `"te"` with the level in `level` |
| `` needs `specific`, one of the mediators `` | `medfit_error_twolevel_unsupported` | `effect = "nie_j"` without `specific`, or with a name that is not a mediator | name the mediator, `specific = "M1"` |
| `` `specific` applies to `effect = "nie_j"` only `` | `medfit_error_twolevel_unsupported` | `specific` was set for another effect | drop `specific`, or use `effect = "nie_j"` |
| `apply to a model with several mediators` | `medfit_error_twolevel_unsupported` | `level` or `specific` was set for a one-mediator model | put the level in `effect`, for example `"nie_between"` |
| `must be one of "within", "between" or "contrast"` | `medfit_error_twolevel_level` | [`twolevel_statistic()`](https://data-wise.github.io/medfit/dev/reference/twolevel_statistic.md) with several mediators got another `level` | use one of the three levels |
| `The lavaan fit has more than two levels` | `medfit_error_lavaan_multilevel` | a three-level fit | fit a one- or two-level model |
| `The lavaan fit has more than one group` | `medfit_error_lavaan_multigroup` | a multigroup fit | fit each group as its own model |
| `` the model uses `level:` blocks but `cluster` is not given `` | `medfit_error_twolevel_cluster` | [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md) got a model with `level:` blocks and no `cluster =` | name the cluster column: `fit_sem(model, data, cluster = "school")` |
| `` `cluster` is given but the model has no `level:` blocks `` | `medfit_error_twolevel_cluster` | `cluster =` was given with a one-level model | write `level: 1` and `level: 2` blocks, or drop `cluster` |
| `` is not a column of `data` ``, `has missing values; drop those rows first` or `has fewer than 2 clusters` | `medfit_error_twolevel_cluster` | the cluster column is not in `data`, holds a missing id (`NA`, `NaN` or an explicit `NA` factor level), or holds a single cluster | fix the name, drop the rows with a missing cluster id, or use data with at least two clusters (many more, in practice) |
| `the model has more than two levels` | `medfit_error_twolevel_cluster` | a `level: 3` block: the sem engine fits two levels | fit a one- or two-level model |
| `` has statements before the first `level:` line ``, `appears more than once` or `` rows but no `level: 1` block `` | `medfit_error_twolevel_syntax` | a row sits before the first `level:` line, a level is written twice (`level: 2` and `level: between`), or there are level-2 rows and no level-1 block | put every row in a block, one block per level, and add the `level: 1` block |
| `` every level-1 variable also needs a `level: 2` row ``, `` a cluster-level variable belongs only in `level: 2` rows `` or `must be constant within each cluster` | `medfit_error_twolevel_varset` | a variable is named only in `level: 1` rows; a variable that is constant in every cluster is in a `level: 1` row; or a variable named only in `level: 2` rows varies within a cluster | write every level-1 variable in a `level: 2` row too, keep a cluster attribute in `level: 2` rows only, and make a between-only variable one value per cluster |
| `needs a two-level fit` | `medfit_error_twolevel_required` | [`twolevel_equal_indirect()`](https://data-wise.github.io/medfit/dev/reference/twolevel_equal_indirect.md) was given a single-level fit | fit the model with `level:` blocks and `cluster =` |
| `is not available for a native two-level fit yet` | `medfit_error_twolevel_unsupported` | [`compare_lr()`](https://data-wise.github.io/medfit/dev/reference/compare_lr.md) was given a native two-level fit (`fit_sem(cluster = )`, experimental) | for a test on one fit use [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md) or [`twolevel_equal_indirect()`](https://data-wise.github.io/medfit/dev/reference/twolevel_equal_indirect.md), which refit on the fit’s own data and clusters |
| `is compared only with other native two-level fits` | `medfit_error_twolevel_unsupported` | [`anova()`](https://rdrr.io/r/stats/anova.html), [`AIC()`](https://rdrr.io/r/stats/AIC.html) or [`BIC()`](https://rdrr.io/r/stats/AIC.html) was given a native two-level fit mixed with a single-level fit or another model class, or [`AIC()`](https://rdrr.io/r/stats/AIC.html)/[`BIC()`](https://rdrr.io/r/stats/AIC.html) got the [`logLik()`](https://rdrr.io/r/stats/logLik.html) of one beside a fit (`AIC(fit, logLik(other_fit))`): the rows, observed variables and cluster assignment of the other fit cannot be checked | compare two-level fits with each other; [`AIC()`](https://rdrr.io/r/stats/AIC.html), [`BIC()`](https://rdrr.io/r/stats/AIC.html) and [`logLik()`](https://rdrr.io/r/stats/logLik.html) of a single fit are available |
| [`twolevel_equal_indirect()`](https://data-wise.github.io/medfit/dev/reference/twolevel_equal_indirect.md) | `medfit_error_twolevel_unsupported` | [`anova()`](https://rdrr.io/r/stats/anova.html) of two-level fits where a fit has a nonlinear constraint (the equality of the within and between indirect effects, `a_w*b_w == a_b*b_b`): the likelihood-ratio test of that null is not chi-square(1) near its singular point | test it with [`twolevel_equal_indirect()`](https://data-wise.github.io/medfit/dev/reference/twolevel_equal_indirect.md), which can bootstrap the p-value |
| `assign the rows to different clusters` | `medfit_error_twolevel_incomparable` | [`AIC()`](https://rdrr.io/r/stats/AIC.html), [`BIC()`](https://rdrr.io/r/stats/AIC.html) or [`anova()`](https://rdrr.io/r/stats/anova.html) of several sem engine two-level fits whose rows are assigned to different clusters. The same class, with another message, stops fits that use different observed variables per level (`use different observed variables`), different numbers of rows (`different numbers of rows`) or different data (`were fitted to different data`); the condition’s `check` field names the check (`observed`, `rows`, `data`, `partition`, and the defensive `estimator`, `weights` and `admissibility`) | refit every model on the same data and the same `cluster` column; a two-level likelihood depends on the cluster assignment, so such fits cannot be ranked |
| `is not nested in` | `medfit_error_twolevel_incomparable` | [`anova()`](https://rdrr.io/r/stats/anova.html) of two-level fits where the restricted fit does not keep every constraint of the full one, level by level (`check = "nesting"`): a restriction at one level does not stand for the other, so a model that frees a path at one level and fixes it at the other is not nested in one that does the reverse | write the restricted model as the full model plus constraints, level by level; a shared label counts across levels |
| `have the same degrees of freedom` | `medfit_error_twolevel_incomparable` | [`anova()`](https://rdrr.io/r/stats/anova.html) of two-level fits with the same degrees of freedom (`check = "df"`): there is nothing to test | compare fits that differ by at least one restriction |
| `fixes the level-2 variance of` (a warning) | `medfit_warning_twolevel_boundary` | [`anova()`](https://rdrr.io/r/stats/anova.html): the restricted fit forces a level-2 variance to 0, so the null lies on the boundary of the parameter space, the statistic is a mixture of chi-squares and the p-value is not valid (`p_valid` is `FALSE`) | to test one outcome’s level-2 variance, declare `Y ~~ lower(0)*Y` in the full fit, which gives a valid p-value (`?SEMFit-methods`); otherwise read the p-value as invalid; a bounded or inequality-constrained restricted fit that is active at the bound gives the same flag |
| `a level-2 variance is near zero at` (a warning) | `medfit_warning_twolevel_near_boundary` | [`anova()`](https://rdrr.io/r/stats/anova.html): a level-2 variance of the restricted fit is below 1% of its implied between plus within variance; `p_valid` is not changed | treat the p-value with care; the 1% cut is borrowed from [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md) and is not calibrated for [`anova()`](https://rdrr.io/r/stats/anova.html) |
| `all four paths are within two standard errors of 0` (a warning) | `medfit_warning_twolevel_equal_singular` | [`twolevel_equal_indirect()`](https://data-wise.github.io/medfit/dev/reference/twolevel_equal_indirect.md) on a fit with no clear effect at either level: the null `a_w*b_w == a_b*b_b` is near its singular point, where the statistic is not chi-square(1) | do not read the p-value as chi-square(1); use `n_boot` for a bootstrap p-value |
| `so the bootstrap p-value is NA` (a warning) | `medfit_warning_twolevel_equal_bootstrap_failed` | `twolevel_equal_indirect(n_boot = )`: no bootstrap replication resolved (each refit was inadmissible, did not converge or failed) | the asymptotic result is unchanged; check the fit, or raise the number of clusters |

## The sem engine

| You see | Cause | Fix |
|----|----|----|
| `unknown parameter label` | a label in `:=` or a constraint is not defined in the model | label the path first: `y ~ b * m` |
| `meanstructure = FALSE, but the model writes an intercept` | `meanstructure = FALSE` was given with an intercept statement (`y ~ 1`) | drop the statement, or leave `meanstructure` unset |
| `` `fixed_x` names variables that are not exogenous observed variables `` | `fixed_x` named a variable that is an outcome, a mediator or a latent variable | name only variables that appear as predictors and are never outcomes |
| `` `fixed_x` fixes the moments of the selected variables, but the model has a statement on them `` | the model writes `x ~~ x` or `x ~ 1` for a selected variable (lavaan would keep it free) | remove the statement, or leave that variable out of `fixed_x`. An unset `fixed_x` does this for you and sends a message instead of an error |
| `` have different `fixed_x` sets `` | [`AIC()`](https://rdrr.io/r/stats/AIC.html), [`BIC()`](https://rdrr.io/r/stats/AIC.html), [`anova()`](https://rdrr.io/r/stats/anova.html) or [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md) got fits whose fixed sets differ, or [`AIC()`](https://rdrr.io/r/stats/AIC.html)/[`BIC()`](https://rdrr.io/r/stats/AIC.html) got fits without a `fixed_x` set beside the [`logLik()`](https://rdrr.io/r/stats/logLik.html) of a fit that had one (`AIC(free_fit, logLik(fixed_fit))`), so their likelihoods condition on different variables | refit with the same `fixed_x` and pass the fits themselves (`AIC(fit_a, fit_b)`), not a [`logLik()`](https://rdrr.io/r/stats/logLik.html) taken from another fit |
| `` a SEMFit with `fixed_x` has a conditional likelihood and cannot be compared with a model of another class `` | [`AIC()`](https://rdrr.io/r/stats/AIC.html) or [`BIC()`](https://rdrr.io/r/stats/AIC.html) was given a fit with a `fixed_x` set and, beside it, anything that is not a `SEMFit`: a model of another class or a [`logLik()`](https://rdrr.io/r/stats/logLik.html), even the [`logLik()`](https://rdrr.io/r/stats/logLik.html) of that same fit (`AIC(fixed_fit, logLik(fixed_fit))`). Any object that is not a `SEMFit` is refused beside a fit with a `fixed_x` set, a [`logLik()`](https://rdrr.io/r/stats/logLik.html) included: this check comes before the one that reads the fixed set a [`logLik()`](https://rdrr.io/r/stats/logLik.html) carries | pass `SEMFit` objects directly, with the same `fixed_x` (`AIC(fixed_fit, other_fixed_fit)`); to compare with a model of another class, refit without `fixed_x` (`fixed_x = FALSE`) |
| `variables in the model are not columns of` | the syntax names a variable that is not in `data` | check the names against `names(data)` |
| `Must have length 1` | `fit_mediation(engine = "sem")` was given several mediators | fit with [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md) and call [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md); see [several mediators](https://data-wise.github.io/medfit/dev/articles/model-sem-multi.md) |
| `latent means are planned for a later release` | a latent variable has a free or nonzero mean (`eta ~ 1`, `eta ~ 2*1`) | leave the latent mean at its default of 0 (`eta ~ 0*1` is accepted) |
| `no start converged` | no start satisfied the gates; the tail of the message says why, such as `is violated by` when two constraints contradict each other | read the tail; remove or correct the contradicting constraint, or check the scale of the data |
| `literal zero/nonzero contradiction` | the model holds an explicit `a == 0` and an explicit nonzero literal equality on the same label (`a == 1`, even `a == 1e-9`); the check is exact, with no tolerance, and the error also carries `$ledger` | remove or correct one of the two equalities |
| `disagree; give n_starts in one place` | class `medfit_error_sem_control_conflict`: `n_starts` was given at the top level and in `sem_control(n_starts = )` with different values | give it in one place, or the same value in both |
| `conflicts with nloptr algorithm` | class `medfit_error_sem_control_conflict`: `sem_control(optimizer = "slsqp")` was given an `nloptr` list naming another `algorithm` | drop one of the two |
| `the starts disagree` (a warning) | a model with a nonlinear inequality such as `a*b > 0.4` has more than one local optimum, and the starts reached different ones | the lowest discrepancy is kept; raise `n_starts` to search further |
| `at the solver floor (1e-04 x its natural unit)` (a warning; “variance Vy is” for one variance, “variances Vm, Vy are” for several) | a variance that appears in a nonlinear constraint (`a*b/sqrt(2*(b^2*Vm+Vy)) == q`, a standardized effect written with its variances) ended on the floor the solver puts under it, 1e-4 times its natural unit (the variable’s own variance), so the constrained optimum may be improper or on the boundary; the likelihood-ratio statistic and the standard errors treat it as a bound | check that the constraint value is attainable, and read the statistic and standard errors as conditional on the bound; [`summary()`](https://rdrr.io/r/base/summary.html) lists it under “Active bounds” |
| `at the user's upper bound` or `at the user's lower bound` (a warning; “variance Vm is” for one variance, “variances Vm, Vy are” for several) | a variance in a nonlinear constraint ended on a bound you wrote (`Vm < 0.5`), or on a lower bound at least as strict as the solver floor, so the constrained optimum is on the boundary; the statistic and the standard errors treat it as a bound. The warning is not the solver floor: a fit can give both, one for each kind. A bound on a variance that is not in a nonlinear constraint gives no warning, and a constraint on paths alone (`a*b == k`) floors nothing | relax the bound or the constraint if the boundary is not intended; [`summary()`](https://rdrr.io/r/base/summary.html) lists the active bound under “Active bounds” |
| `the scaled statistic is not defined for this fit and is reported as NA` (a warning, class `medfit_warning_mlfamily_degenerate`, parent `medfit_warning_mlfamily`) | `estimator = "MLM"`, `"MLMV"`, `"MLMVS"` or `"MLR"`: the scaling of the statistic is numerically degenerate (for example a restriction on the variance of a balanced binary predictor), and the message names the check that fired after “Check that fired:” | the plain chi-square, the estimates and the standard errors are unchanged; use them, and leave the scaled fields (`chisq_scaled`, `scaling_factor`, `p_value_scaled`, and `shift_parameter` for `"MLMV"` or `df_scaled` for `"MLMVS"`) as `NA` |
| `the scaled statistic is not defined for this fit and is reported as NA` followed by `` `fixed_x` fixes only some of the exogenous observed variables and `` (a warning, class `medfit_warning_mlr_fixed_x`, parent `medfit_warning_mlr`) | `estimator = "MLR"` with `fixed_x` fixing only some of the exogenous observed variables, in a model outside the validated case: a latent-variable or nonrecursive model; a fixed or tied mean (`z ~ 0*1`) of a free exogenous variable beside a fixed one; or a constraint or restriction that ties a parameter of the free exogenous variables. The message ends with the reason. The same words as the row above, but a different cause and class | the plain chi-square, the estimates and the standard errors are unchanged. To keep the scaled statistic use `fixed_x = TRUE` or `FALSE`, or name every exogenous variable; if the model writes a statement on an exogenous variable (`z ~ 0*1`, `x ~~ z`), `fixed_x = TRUE` and a full vector are refused too (“the model has a statement on them”), so use `fixed_x = FALSE`. `"MLM"`, `"MLMV"` and `"MLMVS"` refuse a latent or nonrecursive model before the fit, and the mean and tied-parameter cases after it (an error, not a warning) |
| `is not nested in` | [`anova()`](https://rdrr.io/r/stats/anova.html) got a restricted model that frees a parameter the larger model leaves out, or does not keep one of its constraints (an inequality written the same on other labels, such as `b > a` with `a` and `b` exchanged, or on a changed `:=` definition, is not kept; a path the restricted model omits is fixed at 0, so a bound of the larger model that excludes 0 is not kept) | fit the restricted model by constraining or fixing parameters of the larger one |
| `the null lies on the boundary of the parameter space` (a warning) | [`anova()`](https://rdrr.io/r/stats/anova.html) or [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md) tested a null that sits on an active bound or inequality (for [`anova()`](https://rdrr.io/r/stats/anova.html) of single-level fits also one that only the restricted fit has, or that the larger fit does not hold active, or that fixes a parameter at a bound of the larger fit; for [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md) also one on an untested parameter that is active at a refit but not at the fit), so the statistic is a mixture of chi-squares; [`anova()`](https://rdrr.io/r/stats/anova.html) records `p_valid = FALSE` ([`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md) returns an `htest` with no `p_valid`). One warning names every cause. A bound or inequality active at both fits is not flagged, an approximation that is not exact even for a Gaussian model: the exact reference then depends on the correlation with the tested direction, and a half-plane bound of the larger fit with a ray of the restricted fit can bind together (the simulated test sizes of 0.050 to 0.054 hold for the settings checked only) | do not read the p-value as chi-square(df); bootstrap, or compare on a model without the bound |
| `The MBCO statistic is not available (NA)` (a warning) | a refit inside [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md) could not be fitted, usually because the null (`a == 0`) lies outside the constraints (`a > 0.3`) | read `$tests`: the failing row has `converged = FALSE` and the reason in `note`; the statistic and p-value are `NA`, never the minimum of the refits that worked; see [an unresolved result](#an-unresolved-mbco-result) |
| `zero-product branches did not converge` (an error) | a model with `a*b == 0` is fitted as one linear fit per factor, and at least one fit failed, so the best of the others need not be the constrained optimum and no fit is returned; the message lists each failed branch and the best survivor’s discrepancy; the error carries `$ledger` and `$best_survivor` (see [errors that carry evidence](#errors-that-carry-evidence)) | fit the model without the product constraint, or raise `n_starts`; [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md) reports the same situation in a refit as an unresolved row |
| `a product ':' needs a variable name on each side` | a space around the colon in a product (`x :m`) | write the product without spaces: `x:m` |
| `(rule 8: no outcome-derived regressors)` | a product has a factor that is its own outcome or downstream of it (`y ~ x + x:y`) | build the product from variables that are not outcomes of that equation |
| `cannot have a residual covariance (rule 9)` | a model with a product has `m1 ~~ m2` between outcomes | drop the residual covariance, or fit without the product |
| `has a fixed coefficient (rule 9)` | a regression in a model with a product has a fixed value (`0.3*x`, `0*x`); the same rule covers bounds, shared labels and loops | free the coefficient; the full list is in the table in [the sem engine model page](https://data-wise.github.io/medfit/dev/articles/model-sem.html#product-terms) |
| `names the coefficient label` | `==`, `<` or `>` in a model with a product names a coefficient label (`a == b`) | constrain a defined parameter (`:=`) instead, or fit without the product |
| `the model test is not valid for this model` (a warning) | a product has a factor that is itself an outcome, so the chi-square is not valid | the test is reported as NA and [`anova()`](https://rdrr.io/r/stats/anova.html) and [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md) refuse; the coefficients and the sandwich standard errors are unaffected |
| `model-based standard errors assume normality, which a product violates` (a warning) | a model with a product was fitted without `se_type = "sandwich"` | add `se_type = "sandwich"` |
| `is an ordered factor` | a categorical covariate is an ordered factor; polynomial contrasts are not dummies | recode it with `factor(x, ordered = FALSE)` |
| `has only one level` | a categorical covariate has a single level, so it carries no information | drop it from the model |
| `makes the invalid name` | a level gives a dummy name that is not valid (a space, a leading digit) | rename the level; the message shows the dummy name |
| `is already a column of` | `data` already has a column named like a dummy (`group_mid`) | rename that column or the level |
| `expands to 2 terms` | a label, fixed value, start or bound sits on a categorical covariate (`b*group`) | put it on one dummy: `b*group_mid` |
| `is a categorical column, which a regression expands to dummies` | a constraint names the categorical covariate (`group == 0`) | label one dummy (`z*group_mid`) and constrain the label (`z == 0`) |
| `both sides are categorical columns` | a product of two categorical columns (`group:site`) | write the dummy products you need, such as `group_mid:site_s` |
| `is constant in the rows the fit uses` | a dummy has no variation: an unused factor level, or a level only in rows dropped for missing values | [`droplevels()`](https://rdrr.io/r/base/droplevels.html) the column, or check the missing values |
| `must be numeric: group` | a categorical column is an outcome or a mediator (only a covariate on a right side is expanded), or a column is a date or another type | recode it as a numeric column |

Every product refusal in this table has the class `medfit_error_product`
(a specific `medfit_error_product_*` too, and
`medfit_warning_product_modeltest` for the model-test warning), so catch
it by class rather than by message:
`tryCatch(fit_sem(model, data), medfit_error_product = function(e) conditionMessage(e))`.
The classes are listed in [the sem engine model
page](https://data-wise.github.io/medfit/dev/articles/model-sem.html#product-terms).

### An unresolved MBCO result

[`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
does not stop when a refit fails. It returns the result with the failure
recorded, so a table of several tests is not lost to one bad refit:

``` r
res <- mbco_sem(fit, "a", "b")   # a warning explains the failure
res$unresolved                   # TRUE
res$tests                        # converged = FALSE for the failed refit, reason in `note`
res$statistic                    # NA: the MBCO test was not carried out
```

Check `res$unresolved` (or `all(res$tests$converged)`) before reading
`p.value`. A model or data error, such as a missing column or a label
constraint in a model with a product, still stops with its own message.
[`compare_lr()`](https://data-wise.github.io/medfit/dev/reference/compare_lr.md)
follows the same rule: when medfit has no accepted reference, its
verdict is `"unresolved"` and `reference$lr` is `NA`.

### Errors that carry evidence

A sem engine fit that cannot be trusted stops with a classed error,
never with a fit. Several of these errors carry the outcome ledger as
`$ledger` (what a ledger is: [the sem engine
guide](https://data-wise.github.io/medfit/dev/articles/sem-guide.html#the-outcome-ledger));
read it before you rerun anything. An unresolved branch means unknown,
not infeasible: only a literal contradiction is a proof of emptiness.

| You see | Cause | What to do and where to look |
|----|----|----|
| `zero-product branches did not converge` (class `medfit_error_no_convergence`) | a branch of an `a*b == 0` model failed while another succeeded, so the best survivor need not be the constrained optimum | fit without the product constraint, or raise `n_starts`; look at `err$ledger` (one node per branch), `err$best_survivor` (`id` and `f`, for diagnosis only, never a p-value) |
| `no branch of the zero-product constraints converged` (class `medfit_error_no_convergence`; also `medfit_sem_empty_union` when every branch is certified empty) | no branch converged, or every branch holds a literal contradiction such as `a == 0` with `a == 1` | remove or correct the contradicting equalities; if no branch is certified empty, check the data scale; look at `err$ledger$children`: each child has `feasibility` (`certified_empty` is a proof) and `outcome` |
| `literal zero/nonzero contradiction` (class `medfit_sem_infeasible`) | the model’s own equalities contradict exactly (`a == 0` with `a == 1e-9` too); no tolerance | remove or correct one equality; look at `err$ledger$feasibility` |
| `branches to fit; at most 64 are supported` (a plain error) | the zero-product equalities give more than 64 raw branches, duplicates included, counted before anything is fitted; a count above 2^53 prints as `approximately` and an overflow as `overflow (Inf)` | state fewer zero-product equalities, or fit the branches you need one at a time; look at `err$ledger$enumeration`: `state` is `not_enumerated` and `required` is the raw count; `err$ledger$branch_map` has `raw_count` and an unknown unique count |
| the error message of the failing stage, with class `medfit_sem_covariance_error` | the optimizer accepted the fit, then covariance explicitly diagnosed non-positive-definite information or a negative variance; the likelihood is evidence, but the result is not a fit | inspect the model and data scale; look at `err$ledger` (`covariance` is `"failed"`, `post_fit$condition$kind` is `information_not_pd` or `negative_variance`), `err$partial` (the accepted fit without `vcov`) |
| `likelihood retained, covariance unavailable` (a warning from [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)) | a refit null passed the optimizer, then covariance raised one of those explicit diagnostics; the MBCO statistic and p-value use its likelihood and are unchanged | read the warning for the diagnostic; no standard error was invented; look at `res$ledger$children`: the node of that null has `covariance = "failed"` |
| `missing, malformed or unresolved SEM outcome ledger` (class `medfit_error_ledger`) | [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md) was given a fit whose ledger is absent, altered, forged or from an earlier release, so its evidence cannot be trusted | refit with the current medfit and call [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md) on the new fit; look at `err$ledger$rejected_evidence` holds the refused ledger, when the fit had one |
| `invalid nonzero-product search evidence` (class `medfit_error_search_evidence`) | the internal consistency check of a nonzero-product search failed: the stored start counts, the selected branch or the optimum summary disagree with the branches that were fitted, so the result is not returned | not a model problem: refit with the current medfit, and report it with the model and data if it repeats |

`medfit_error_ledger` is a class of its own:
[`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
and
[`compare_lr()`](https://data-wise.github.io/medfit/dev/reference/compare_lr.md)
report an optimizer failure as an unresolved result, but they refuse bad
evidence outright. The covariance error is a sibling of
`medfit_error_no_convergence`, so handlers written for an unresolved
refit do not catch it. How the ledger is built is in [Computation and
algorithms](https://data-wise.github.io/medfit/dev/articles/computation-algorithms.html#a-zero-product-is-a-union-of-simpler-models).
Other covariance errors propagate unchanged and do not retain likelihood
evidence. Singular information still warns and returns an `NA`
covariance. For active inequalities and bounds, available standard
errors describe a local tangent approximation, not the full boundary
sampling distribution; see [Methods and Formulas: the sem
engine](https://data-wise.github.io/medfit/dev/articles/methods-sem.html#constraints).

``` r
err <- tryCatch(fit_sem(model, data), error = identity)
class(err)                       # the typed class says which case
err$ledger$children              # per-branch outcome and feasibility
err$best_survivor                # only for `medfit_error_no_convergence` with a survivor
```

## Bounded FIML refusals

The bounded FIML opt-in ([Missing data: bounded
FIML](https://data-wise.github.io/medfit/dev/articles/model-fiml.md))
refuses anything outside its validated scope rather than fitting
something close. It never falls back to listwise deletion or another
engine. The condition class says which case you hit:

| Class | Meaning | What to do |
|----|----|----|
| `medfit_sem_fiml_error` | the model, data or settings are outside the validated scope: a required disturbance covariance (`M1 ~~ 0*M2`, `M1 ~~ 0*Y`, `M2 ~~ 0*Y` in a serial model) not written, a covariate missing from some equations, an incomplete set of exogenous covariances, three or more covariates, a fixed or labeled shortcut path, or a pair of variables never observed together in the saturated serial graph. The message names the reason | write the missing statements, fit the nearest supported model, or use the default listwise path |
| `medfit_error_fiml_extract_unsupported` | [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md) was given names the fit cannot use: the mediators in the reverse of the fitted order, or, in the pure serial chain, a covariate named as the treatment | name the mediators in the fitted order; in the pure chain use the variable with no path to the second mediator |
| `medfit_error_fiml_inference_unavailable` | `bootstrap_mediation(source_fit = ...)` was called; source-fit intervals are withheld until statistical admission | use the delta-method intervals from [`tidy()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md) and [`confint()`](https://rdrr.io/r/stats/confint.html) |
| `medfit_error_fiml_serial_source_fit` | a serial FIML fit was passed as the source of a bootstrap (reached only if the guard above is lifted) | not available for serial fits |

An extracted FIML object also refuses
[`quick()`](https://data-wise.github.io/medfit/dev/reference/quick.md),
[`pm()`](https://data-wise.github.io/medfit/dev/reference/pm.md) and
[`glance()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md);
see the [sem engine
guide](https://data-wise.github.io/medfit/dev/articles/sem-guide.html#bounded-fiml)
for the full list.

## Messages that are not errors

| You see | Meaning |
|----|----|
| `Model-based standard errors are not valid under inverse-probability weighting` | you gave `weights` with `se_type = "model"`. Shown once per session. Add `se_type = "sandwich"` |
| `` fit_sem(): the `fixed_x` default leaves `` | with `fixed_x` unset, the named variables carry a `~~` or `~1` statement, so they stay free and the other exogenous variables are fixed. Shown on each fit. Pass `fixed_x` explicitly to choose |
| the estimates use fewer rows than your data has | the model fits drop rows with missing values on their variables. Since 0.8.0 [`nobs()`](https://rdrr.io/r/stats/nobs.html) and `n_obs` report the rows used; 0.7.0 and earlier reported every row of `data`, so there, count them with [`complete.cases()`](https://rdrr.io/r/stats/complete.cases.html) |

### Silence one message or warning

medfit’s notes and warnings carry a class, so you can silence one kind
without hiding the rest. Muffle by class with
[`withCallingHandlers()`](https://rdrr.io/r/base/conditions.html), never
with [`suppressMessages()`](https://rdrr.io/r/base/message.html) or
[`suppressWarnings()`](https://rdrr.io/r/base/warning.html), which hide
every condition in the call. The lenient `fixed_x` note has the class
`medfit_message_fixed_x_lenient`:

``` r
fit <- withCallingHandlers(
  fit_sem(model, data),
  medfit_message_fixed_x_lenient = function(m) invokeRestart("muffleMessage")
)
```

A warning is muffled the same way with `invokeRestart("muffleWarning")`
and the warning’s own class. Name the class from the message’s own
`class(cnd)`: a handler for a class the condition does not carry does
nothing, and the note still prints. Prefer passing `fixed_x` explicitly,
which removes the cause instead of the message.

## Still stuck?

Run the failing call on `mediation_demo` with the same arguments. If
that works, the difference is in your data. If it fails the same way,
open an [issue](https://github.com/Data-Wise/medfit/issues) with the
call and the full message.

**Next:** Back to your model:
[Models](https://data-wise.github.io/medfit/dev/articles/models.md). Or
try a recipe:
[Cookbook](https://data-wise.github.io/medfit/dev/articles/cookbook.md)
