# Extract Mediation Structure from Fitted Models

Generic function to extract mediation structure (a, b, c' paths and
variance-covariance matrices) from fitted models. This function provides
a unified interface for extracting mediation information from various
model types (lm, glm, lavaan, lmer, and a
[SEMFit](https://data-wise.github.io/medfit/dev/reference/SEMFit.md)
from the sem engine).

## Usage

``` r
extract_mediation(object, ...)
```

## Arguments

- object:

  Fitted model object (lm, glm, lavaan, lmerMod, or a
  [SEMFit](https://data-wise.github.io/medfit/dev/reference/SEMFit.md))

- ...:

  Additional arguments passed to methods. Common arguments include:

  - `treatment`: Character string specifying treatment variable name

  - `mediator`: Character string specifying mediator variable name

  - Method-specific arguments (see individual method documentation)

## Value

An S7 object whose class depends on the mediation structure (see
Details):
[MediationData](https://data-wise.github.io/medfit/dev/reference/MediationData.md),
[InteractionMediationData](https://data-wise.github.io/medfit/dev/reference/InteractionMediationData.md),
[SerialMediationData](https://data-wise.github.io/medfit/dev/reference/SerialMediationData.md),
[ParallelMediationData](https://data-wise.github.io/medfit/dev/reference/ParallelMediationData.md),
[JointMediationData](https://data-wise.github.io/medfit/dev/reference/JointMediationData.md),
[ClusterMediationData](https://data-wise.github.io/medfit/dev/reference/ClusterMediationData.md),
or, for a two-level fit,
[TwoLevelMediationData](https://data-wise.github.io/medfit/dev/reference/TwoLevelMediationData.md)
or
[TwoLevelParallelMediationData](https://data-wise.github.io/medfit/dev/reference/TwoLevelParallelMediationData.md).
Each carries the path coefficients, the full parameter vector and its
variance-covariance matrix, residual standard deviations (for Gaussian
models), variable names, and the original data when available.

## Details

The `extract_mediation()` generic provides methods for different model
types:

- **lm/glm**: Extract from linear and generalized linear models

- **lavaan**: Extract from structural equation models

- **lmerMod**: Extract from two linear mixed models for a treatment
  assigned to whole clusters, as a
  [ClusterMediationData](https://data-wise.github.io/medfit/dev/reference/ClusterMediationData.md):
  the mediator model is `object`, the outcome model is `model_y`, and
  `cluster` names the cluster variable. Both models must be fitted to
  the same rows; the cluster means must be computed on those rows, and a
  pair of fits that kept different individuals is an error (best effort:
  it compares the data row names the fits kept, so it cannot see a
  mismatch between frames whose row names were both reset)

- **SEMFit**: Extract from a model fitted by
  [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
  (the sem engine, medfit's own maximum-likelihood SEM fitter), with the
  same arguments and structures as the lavaan method. A
  treatment-by-mediator product written `x:m` (or `m:x`) in the outcome
  equation gives the four-way decomposition, stored under the canonical
  name `m:x`; without it `decomposition = "four_way"` is refused by
  name. `interaction =` takes that product written with `:`. A fit from
  `fit_sem(missing = "fiml")` extracts to a `FIMLMediationData` object
  for the three-variable model and for the bounded one- and
  two-covariate models (see the Bounded FIML section of
  [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)).
  With covariates, `treatment` may name any exogenous variable when no
  outcome path is fixed at zero; with exactly one outcome path fixed at
  zero, that variable is the treatment. The other exogenous variables
  are the covariates; three or more covariates, a covariate on one
  equation only and every other structure are refused. A fit made with
  `cluster =` (the native two-level route, experimental) returns a
  [TwoLevelMediationData](https://data-wise.github.io/medfit/dev/reference/TwoLevelMediationData.md)
  object for one mediator and a
  [TwoLevelParallelMediationData](https://data-wise.github.io/medfit/dev/reference/TwoLevelParallelMediationData.md)
  object when `mediator` names two or more (see the two-level paragraph
  below). A FIML fit with two parallel mediators extracts to a
  `FIMLParallelMediationData` object when `mediator` names both
  mediators (`structure = "parallel"` or `"auto"`); it carries the full
  covariance of the paths, and a refusal has class
  `medfit_error_fiml_extract_unsupported`. With one or two covariates
  the same rules as for the one-mediator covariate fits choose the
  treatment. A two-mediator serial fit (the saturated graph or the pure
  chain, with no, one or two covariates) extracts to a
  `FIMLSerialMediationData` object when `mediator` names both mediators
  in the fitted order (a reversed order is refused with the same class);
  it carries the full covariance of `a`, `a2`, `d1`, `b1`, `b` and
  `c_prime` (saturated) or of `a`, `d1`, `b` and `c_prime` (chain).

- **brmsfit**: Extract from Bayesian models (future)

Note: OpenMx extraction is planned for a future release.

The returned objects share one interface
([`nie()`](https://data-wise.github.io/medfit/dev/reference/nie.md),
[`nde()`](https://data-wise.github.io/medfit/dev/reference/nde.md),
[`te()`](https://data-wise.github.io/medfit/dev/reference/te.md),
[`confint()`](https://rdrr.io/r/stats/confint.html),
[`bootstrap_mediation()`](https://data-wise.github.io/medfit/dev/reference/bootstrap_mediation.md),
...) for use by other medfit functions and dependent packages (probmed,
RMediation, missingmed).

The class returned depends on the structure. A single mediator gives a
[MediationData](https://data-wise.github.io/medfit/dev/reference/MediationData.md)
object, or an
[InteractionMediationData](https://data-wise.github.io/medfit/dev/reference/InteractionMediationData.md)
object when the outcome model has a treatment-by-mediator term. A
`mediator` vector of length two or more gives a
[SerialMediationData](https://data-wise.github.io/medfit/dev/reference/SerialMediationData.md)
or
[ParallelMediationData](https://data-wise.github.io/medfit/dev/reference/ParallelMediationData.md)
object; for lm/glm fits whose outcome model has a treatment-by-mediator
term written with `:` or `*`, it gives a
[JointMediationData](https://data-wise.github.io/medfit/dev/reference/JointMediationData.md)
object with the joint natural effects of the mediators. Any other
product term in a multi-mediator fit errors.

### Arguments for lm and glm models

With `object` the fitted mediator model (the first mediator's model for
several mediators), the lm/glm method takes:

- `model_y`: the fitted outcome model. With several mediators include
  every mediator, not only the last: omitting one that also affects the
  outcome biases the others' coefficients.

- `treatment`: name of the treatment variable.

- `mediator`: name of the mediator, or an ordered character vector of
  two or more mediator names. The mediator model must have the same
  variable on its left side as the outcome model has as a predictor,
  with categories coded the same way: `log(M) ~ X` needs `log(M)` in the
  outcome model.

- `mediator_models`: list of the fitted models for mediators 2 to k, in
  order; required whenever `mediator` has length two or more.

- `structure`: `"auto"` (default), `"serial"`, or `"parallel"`; `"auto"`
  classifies the mediators from the mediator models. In a parallel
  structure no mediator predicts another one, in a chain none predicts
  an earlier one, and the outcome predicts no mediator; other models
  stop.

- `decomposition`: `"auto"` (default) uses the four-way decomposition
  when a single mediator's outcome model has a treatment-by-mediator
  term; `"four_way"` requires that term; `"two_way"` ignores it and
  returns a
  [MediationData](https://data-wise.github.io/medfit/dev/reference/MediationData.md)
  object.

- `m_star`: the reference mediator level for the controlled direct
  effect (default 0; for
  [JointMediationData](https://data-wise.github.io/medfit/dev/reference/JointMediationData.md)
  a scalar or a vector named by the interacting mediators).

- `vcov_fun`: function returning each model's covariance matrix (default
  [`stats::vcov()`](https://rdrr.io/r/stats/vcov.html); for example
  [`sandwich::vcovHC`](https://zeileis.codeberg.page/sandwich/reference/vcovHC.html),
  which is less accurate than `fit_mediation(se_type = "sandwich")` when
  a covariate is far from 0 and enters with its square). medfit cannot
  tell whether your function is right. When terms of a model are nearly
  dependent, such as a raw day number and its square, the function may
  hide lost digits:
  [`tidy()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  and [`confint()`](https://rdrr.io/r/stats/confint.html) then name the
  effects that can be wrong, and the parametric bootstrap warns. Not
  supported for
  [JointMediationData](https://data-wise.github.io/medfit/dev/reference/JointMediationData.md).

- `outcome`, `data`: optional; detected from the models when omitted.
  `@data` keeps the rows of `data` that the models used.

- `residual_cov`: what is assumed about the residual covariances of
  parallel mediators (default `"auto"`: nothing is stated); see
  *Residual covariances of parallel mediators*. lavaan and sem engine
  fits take it too, to check what the model says.

Every method stops on an argument it does not use.

### Arguments for lavaan models

With `object` a fitted lavaan model, the lavaan method takes:

- `treatment`: name of the treatment variable.

- `mediator`: name of the mediator, or an ordered character vector of
  two or more mediator names (a serial chain or parallel mediators).

- `outcome`: name of the outcome variable (optional). When omitted it is
  the left side of the b path if the a, b and cp paths are all labeled,
  else the first variable regressed on the mediator (on the last
  mediator for a chain). Name it when several variables are regressed on
  the mediator.

- `a_label`, `b_label`, `cp_label`: the labels of the a, b and c' paths
  in the lavaan model (defaults `"a"`, `"b"` and `"cp"`). Paths without
  labels are located by variable name from `treatment` and `mediator`,
  with `outcome` detected as above.

- `standardized`: extract standardized coefficients, with the covariance
  of the standardized estimates? (default `FALSE`). Not available with a
  treatment-by-mediator product. A path fixed at a number other than 0
  has no standard error (`NA`).

- `structure`: `"auto"` (default), `"serial"` or `"parallel"`. It
  selects the multi-mediator structure when `mediator` has length two or
  more; `"auto"` reads it from the regression rows: a mediator regressed
  on another mediator implies `"serial"`, and `"parallel"` needs one
  outcome equation that holds every mediator as a predictor; any other
  pattern is read as `"serial"`. An explicit value skips detection and
  stops when the model has paths it leaves out.

- `decomposition`: `"auto"` (default) uses the four-way decomposition
  when a single mediator's outcome equation has a treatment-by-mediator
  product; `"four_way"` requires that product; `"two_way"` ignores it.

- `interaction`: name of the product column in the outcome equation
  (lavaan takes the product as a data column). When `NULL`,
  `treatment:mediator` and `mediator:treatment` are tried.

- `m_star`: the reference mediator level for the controlled direct
  effect in the four-way decomposition (default 0).

A two-level fit (`lavaan::sem(..., cluster = )` with `level:` blocks)
returns a
[TwoLevelMediationData](https://data-wise.github.io/medfit/dev/reference/TwoLevelMediationData.md)
object with the a, b and c' paths at the within and the between level
(linear paths, no products, `standardized = FALSE`); see that class for
the identification rules. Two or more mediators return a
[TwoLevelParallelMediationData](https://data-wise.github.io/medfit/dev/reference/TwoLevelParallelMediationData.md)
object (experimental). A native two-level fit
([`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
with `cluster =`) is extracted the same way: one mediator gives a
[TwoLevelMediationData](https://data-wise.github.io/medfit/dev/reference/TwoLevelMediationData.md)
and two or more give a
[TwoLevelParallelMediationData](https://data-wise.github.io/medfit/dev/reference/TwoLevelParallelMediationData.md),
with `@source` `"native"`. Serial mediators, a covariate passed as a
mediator, and duplicate or overlapping roles are refused with
`medfit_error_twolevel_unsupported`. Fits with more than two levels are
refused with the classed error `medfit_error_lavaan_multilevel`;
extraction would otherwise read the within level only. Multigroup fits
(`group =`) are refused with `medfit_error_lavaan_multigroup`;
extraction would otherwise return the first group's paths with the total
sample size.

### Identification of a lavaan model

A model that does not identify a path fits the data equally well with
other values of it, so the estimate depends on the starting values. An
equality constraint or bootstrap standard errors can hide that.
`extract_mediation()` therefore tests the paths it reads (in a two-level
fit those of the within level) and stops with class
`medfit_error_not_identified` when one of them is not identified, for
example with `M ~~ Y` beside `Y ~ M` and no instrument. The message
names the paths and single parameters that would identify them if you
hold them at a value. An instrument also identifies the paths of that
example: a cause of the mediator with no arrow and no covariance to the
outcome.

The test uses the model, the equality constraints and the numbers
written in them. It calculates with whole numbers, so no tolerance for
rounding decides the answer. It asks about the model, not the data: it
does not see a weak instrument, a path that is estimated near 0, or a
second separate solution. With missing values it is a test for complete
data, which can pass although the observed values do not identify a
path, for example when two variables are never observed together. A
constant in a constraint counts as computed: a number equal to a simple
fraction up to rounding, such as `1/3`, is read as that fraction, and
any other number to 15 digits. So `w == 0.1 + 0.2 - 0.3` holds `w` near
0, not at 0, and passes. The test is silent where it cannot tell: for an
inequality or a bound on a parameter that is not identified (two equal
bounds count as an equality constraint), constraints that cannot be
solved for single parameters (`a*b == 0`, or `k == -b*v` beside
`v == 1/3`), a function of a parameter in any constraint
(`k == 0.2*sqrt(v*u)`), ordered variables, composites, `efa()` blocks,
and `standardized = TRUE` with a latent treatment, mediator or outcome.
It does not test the between level of a two-level fit. The test is for
lavaan fits only:
[`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
itself refuses such a model, but an inequality constraint that holds as
an equality at the solution can hide one.

The unstandardized extraction of a one-level lavaan fit without a
covariance matrix of the estimates stops with class
`medfit_error_no_covariance`: fit the model with standard errors, or
change a model that is not identified. With `standardized = TRUE` and
`se = "none"` the covariance matrix of the result is `NA`, and a
two-level fit without a covariance matrix stops with class
`medfit_error_twolevel_unusable`.

### Covariance of the estimates

For lm/glm fits, each equation's block of `@vcov` is that model's own
covariance. The blocks for different equations are stored as zero. This
is exact for simple mediation, serial chains, and the four-way model,
whose later equations contain every regressor of the earlier ones. For
parallel mediators the blocks between the mediator equations are
estimated, see below.
[JointMediationData](https://data-wise.github.io/medfit/dev/reference/JointMediationData.md)
stores the full stacked least-squares covariance, and a lavaan fit
estimates all equations jointly, so for the same data the intervals can
differ between engines.

### Residual covariances of parallel mediators

Mediators with correlated residuals have correlated `a` paths, also when
each equation is fitted alone. For parallel mediators the lm/glm method
therefore estimates the covariance between the mediator equations and
writes it into `@vcov`; the blocks between a mediator equation and the
outcome equation are 0. The point estimates do not change; the standard
errors of the total indirect effect, the total effect and contrasts do.

A covariate of a mediator model that also affects the outcome belongs in
the outcome model as well. Without it the `b` and `c_prime` paths, the
effects and their standard errors can be wrong; medfit does not warn.

`residual_cov` states a pair of mediators as `M1 ~~ M2` (estimated),
`M1 ~~ 0*M2` (zero) or `M1 ~~ 0.3*M2` (fixed; a covariance, not a
correlation): one formula or a
[`list()`](https://rdrr.io/r/base/list.html) of formulas, where the
right side may name several mediators, as in `M1 ~~ M2 + 0*M3`. Nothing
is evaluated, so numbers are written out, and a pair that is not stated
is estimated. Fitting each equation separately can estimate every
covariance or set every one to 0; a fixed number or a mixture stops
(`medfit_error_residual_cov_needs_joint_fit`). Every pair stated as
zero, such as `M1 ~~ 0*M2` with two mediators, gives the standard errors
of medfit 0.31.0 and earlier.

The covariance is computed for ordinary linear regressions
([`stats::lm()`](https://rdrr.io/r/stats/lm.html), or
[`stats::glm()`](https://rdrr.io/r/stats/glm.html) with the Gaussian
family and the identity link) without varying weights, on the same rows
(the outcome model must have more than half of them), with the default
`vcov_fun`. Otherwise a pair that is not stated is set to 0, a pair
stated as estimated stops (`medfit_error_residual_cov_not_computed`),
and a stated zero is taken as it is. Any other value of `residual_cov`,
and any value but `"auto"` for one mediator, a chain, an lmer fit or a
two-level fit, stops with `medfit_error_residual_cov_invalid`.

A call says at most once which pairs were estimated without being stated
(a message, class `medfit_message_residual_cov_estimated`) and at most
once which were set to 0 because they cannot be computed (a warning,
class `medfit_warning_residual_cov_not_computed`). A value of
`residual_cov` that these offer is one that runs with the call. A fully
stated call says nothing, except that a pair stated as estimated gives a
message when it is 0 because a mediator model has no residual variance.

The `residual_cov` property of the result says what was used: `fitted`,
`engine`, `se_label`, `same_design` (have the mediator models the same
design space, or in a lavaan or sem engine fit the same predictors, also
those that act through an unmeasured latent variable?) and `pairs`, with
one row per pair: `m1`, `m2`, `stated`, `status` (`"estimated"`,
`"zero"`, `"fixed"` or `"not_computed"`), `covariance` and
`correlation`, `sample_correlation` and `reason`. For lm/glm fits
(`fitted = "separate"`) `covariance` and `correlation` are those used in
`@vcov`. With a treatment-by-mediator product
([JointMediationData](https://data-wise.github.io/medfit/dev/reference/JointMediationData.md))
every pair is estimated, and a stated zero or number stops.

#### Fitted lavaan and sem engine models

A model text is taken literally: a pair without a `~~` line has residual
covariance 0, unless unmeasured latent variables add to it. medfit does
not change or refit the model, and `@estimates` and `@vcov` are those of
the fit. Such an unstated zero raises one warning per call, class
`medfit_warning_residual_cov_fixed_unstated`, with the lines to add to
the model (for a two-level fit under their `level:`, for each level that
leaves the pair out). Standard errors, above all those of the total
indirect effect, the total effect and contrasts, can depend on that
zero.

`residual_cov` checks the pairs it names against the model and never
changes it: `M1 ~~ M2` needs an estimated covariance, `M1 ~~ 0*M2` one
that is 0, and `M1 ~~ 0.3*M2` one fixed at that number, in the units of
the mediators also with `standardized = TRUE`. The number may differ by
1e-6, relative, or, where a nonlinear constraint fixes the covariance,
by 1e-5 times the product of the residual standard deviations of the two
mediators, because a solver stops that close. A statement is compared
with the `status` and `covariance` of the record, so with a written `~~`
line and a latent cause it is about their sum. Agreement silences the
warning for the named pairs; other unstated zeros can still raise it.
Disagreement stops with `medfit_error_residual_cov_invalid`, which names
every pair that disagrees, what the model has and what to write.

The record of such a fit has `fitted = "joint"`, `engine` `"lavaan"` or
`"sem"`, and in `se_label` the program's type of standard errors and
information. `covariance` and `correlation` are those of the equation
residuals (each mediator's disturbance plus the disturbances of
unmeasured latent causes, without what predicts those causes) at the
estimates, where a parameter that linear constraints or equal bounds
hold has the number they state. lavaan can leave such a constraint unmet
when variables have very large or very small units. `status` is then
still that of the model as written, and `covariance` uses the stated
number. Where the covariance of the pair, or a residual variance, is
another one in the fit, `correlation` is `NA` and `reason` says "the fit
does not meet a constraint on this covariance or its variances";
`@estimates` and `@vcov` belong to that fit. Write the number itself in
the model, such as `M1 ~~ 0*M2`, and fit again. `covariance` is in the
units of the mediators, also with `standardized = TRUE`. `status` is
`"fixed"` when the model holds the covariance at a number other than 0.
A covariance that is constant only because free parameters cancel or are
tied to each other (`v + r == 0.5`) has the status `"estimated"`, and so
has one that a nonlinear constraint on several free parameters sets to 0
(`a*r == 0` or `r/sqrt(v1*v2) == 0`, for a line `M1 ~~ r*M2`).
`residual_cov = M1 ~~ 0*M2` then stops; to state that zero, write
`M1 ~~ 0*M2` in the model in place of `r` and its constraint. `stated`
is `TRUE` for a written line or a pair named in `residual_cov`. `reason`
says when latent variables add to the covariance, or when the fit does
not meet a constraint on it. A latent variable is a covariate, not such
a cause, when it is measured elsewhere: by two indicators other than the
mediators and the outcome, or by one whose own variance is not free,
whether it reaches the mediators by `~` or by `=~`. A loading that the
model holds at 0, or by a nonlinear constraint at any number, does not
measure it. `sample_correlation` is that of the residuals in the data,
and `NA` for latent mediators or predictors, FIML, `conditional.x` and
fits without sample moments. For ordered mediators in lavaan it is the
correlation of the residuals of the underlying responses. It is `NA` in
every fit with an ordered variable and `parameterization = "theta"`.
Two-level extracts have no record.

The four-way effects that contain a covariate mean (`int_ref`, the NDE
and the total effect) treat that mean as a fixed constant, so their
standard errors and intervals are conditional on the observed
covariates. They omit the sampling variance of the estimated mean,
`theta3 * gamma` times the variance of the covariate mean, so they can
understate the uncertainty of a population-average effect. An offset in
the mediator model enters at its mean; it must not depend on the
treatment or a mediator. CDE, `int_med`, PIE and the NIE do not depend
on the mean. For population-average standard errors set
`options(medfit.covariate_mean_variance = TRUE)`:
[`tidy()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
and [`confint()`](https://rdrr.io/r/stats/confint.html) then add the
variance of the estimated covariate mean, `(theta3 * gamma)^2` times the
variance of the covariate mean (case-weighted when the fit has weights),
to `int_ref`, the NDE and the total effect; the default stays
conditional, as lavaan's `:=` and the glm route are. Or resample rows
with
[`bootstrap_mediation()`](https://data-wise.github.io/medfit/dev/reference/bootstrap_mediation.md)
(`method = "nonparametric"`).

### Coefficient names

The simple single-mediator
[MediationData](https://data-wise.github.io/medfit/dev/reference/MediationData.md)
from lm/glm fits names three coefficients `m_<treatment>`,
`y_<mediator>` and `y_<treatment>` (`m_X`, `y_M` and `y_X` for variables
`X` and `M`), and code that looks coefficients up by name, such as the
parametric bootstrap in probmed, relies on them. The lavaan method adds
the same three names to `@estimates` and `@vcov` for an observed,
continuous treatment, mediator and outcome. Each is a second name for
the `a`, `b` or `c_prime` path, with the same estimate and covariances,
appended after the existing rows. A lavaan fit with a latent or ordered
treatment, mediator or outcome, and any extraction with
`standardized = TRUE`, gets none of the three and works with the plugin
estimators only. Serial, parallel and four-way objects are not affected.

A model in which another parameter has one of these names as its label,
such as `M ~ X + m_X*C`, stops, also with `standardized = TRUE`. With a
latent or ordered treatment, mediator or outcome it does not stop: the
entry is then the labeled parameter, not the path. Nor does a
standardized extract stop for such a label on two or more parameters: no
entry has that name then.

## Offsets

An offset of an [`lm()`](https://rdrr.io/r/stats/lm.html),
[`glm()`](https://rdrr.io/r/stats/glm.html) or `lmer()` fit must not
contain the treatment or a mediator, as `offset(0.5 * X)` does: no
coefficient holds that part of the path, so the effects would leave it
out. Such a fit stops with an error of class `medfit_error_path_offset`;
put the term in the formula as a predictor. The variables named in the
offset decide, so an offset computed beforehand from the treatment is
not detected. In a mediator such as `log(P / pop)` or `I(P - base)`, the
variable that divides or is subtracted counts as a covariate, so
`offset(log(pop))` is allowed and `offset(P)` is not. For other terms of
several variables, only an offset with all of them stops.

## Products with a covariate

For one mediator,
[`lm()`](https://rdrr.io/r/stats/lm.html)/[`glm()`](https://rdrr.io/r/stats/glm.html)
fits may have a product of the treatment or the mediator with a
covariate, such as `M ~ X * C`. The paths use the main coefficients, so
they are those where the covariate is 0 (a factor with the default
contrasts: at its reference level), not averages over the data. A
warning of class `medfit_moderated_path` says so. Center the covariate
to get the paths at its mean; `X * C` with a centered `C` gives no
warning. For a factor, choose the level with
[`stats::relevel()`](https://rdrr.io/r/stats/relevel.html), or use
centered 0/1 indicators. With products in both models, the indirect
effect at the mean still differs from the average one.

With a treatment-by-mediator product as well, the NDE uses the average
mediator value without treatment, so the NDE and the NIE refer to
different covariate values until the covariate is centered.

## Transforms of the treatment or a mediator

The effects read the main coefficient of the treatment and of each
mediator. When an [`lm()`](https://rdrr.io/r/stats/lm.html),
[`glm()`](https://rdrr.io/r/stats/glm.html) or `lmer()` fit also has a
transform of one of them, such as `I(M^2)` or a spline next to `M`, the
transform changes with it, and the effects along that path are not the
average effects and can be far from them, also after centering. A
warning of class `medfit_nonlinear_path` names the term. The path
coefficients are those of the fit. A term that is linear in the mediator
and multiplied by a covariate, such as `I(M * C)`, gives the covariate
warning above instead.

Two cases stop with class `medfit_error_nonlinear_path`, because the NDE
would be wrong as well: a product other than `X:M`, such as `X:I(M^2)`,
and, with a treatment-by-mediator product, a transform of the treatment
or a mediator in a mediator model. A transform computed beforehand as a
new column is not detected.

## Where the residual variances are

An object extracted from a single-level lavaan or sem engine fit says in
its `residual_params` property where the residual variances and
covariances of the mediators and the outcome are, and which of them the
model fixes. It is a list of `standardized` (`TRUE` for an extract with
`standardized = TRUE`) and `table`, a data frame with one row for each
mediator, then the outcome, each pair of mediators and each mediator
with the outcome. A pair that the model leaves out has a row too. The
columns are:

- `lhs` and `rhs`: the two variables, equal for a variance

- `position`: its entry in `@estimates` and its row in `@vcov`, or `NA`
  when it has none. Do not look it up by name: a label can be any name

- `status`: what the model says. `"free"`; `"fixed"`, at a number, by
  equal bounds, or at 0 because it is left out; `"constrained"`,
  equality constraints hold it at one value; `"bound"`, the estimate is
  on a one-sided bound; `"derived"`, lavaan computes it from the other
  parameters (an ordered variable with `parameterization = "delta"`, or
  a fit with `correlation = TRUE`)

- `tied`: it shares its label or an equality constraint with another
  parameter, and can still move

- `latent`: unmeasured latent causes can add to it, so that `value` is
  not the whole residual variance or covariance

- `value`: the number of the fit, in the units of the extract

To use the residual variances with their uncertainty, for example to
draw them together with the paths:

1.  With a `position`, take the value from `@estimates` and the
    covariance from `@vcov`, at the positions of the paths and of the
    variances. First check that this block has no `NA`: a standardized
    extract of a fit with `se = "none"` or `ceq.simple = TRUE` has no
    covariance. The block can be singular, because two rows can have one
    position (a shared label in
    [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md))
    and a parameter that is fixed, constrained, tied or on a bound adds
    no variance of its own: use a method that allows it, such as
    [`MASS::mvrnorm()`](https://rdrr.io/pkg/MASS/man/mvrnorm.html), and
    not [`chol()`](https://rdrr.io/r/base/chol.html). This holds for
    every `status`. The variance of a parameter with status `"bound"`,
    `"constrained"` or `"fixed"` is the one that the program reports:
    mostly 0, but lavaan can give a positive one.

2.  Without a `position`, a `"fixed"` row is a constant when the extract
    is not standardized, and also in a standardized one when `value` is
    0.

3.  Any other row without a `position` can vary, and the extract has no
    covariance for it: a `"derived"` one (although in an extract that is
    not standardized, that of an ordered variable with exogenous
    predictors only is 1 under lavaan's default `conditional.x = TRUE`),
    a fixed number other than 0 in a standardized extract, and a
    `"free"` one in some extracts of `missing = "fiml"` fits (serial
    mediation, and a variance or covariance that is labeled with a name
    that the extract gives to a path, such as `a`, `a1` or `c_prime`).

4.  Where `latent` is `TRUE`, `value` is only the variable's own part,
    and so is the residual standard deviation in `sigma_m`, `sigma_y` or
    `sigma_mediators`. The extract does not have the whole residual
    variance. For a pair of parallel mediators the whole covariance is
    in `residual_cov$pairs$covariance`, in the units of the mediators,
    also with `standardized = TRUE`; a serial extract has no
    `residual_cov`.

5.  In a standardized extract the `value` of a pair is a residual
    correlation. Its covariance in standardized units is that number
    times the square root of the product of the two residual variances.
    When you draw the three, do this in each draw.

`status` is about the model, not about the number: a variance that the
model fixes at 1 still changes with the data in a standardized extract.
lavaan can miss equal bounds or a constraint, mostly when variables have
very large or small units; `value` is then that of the fit. `status` is
`"free"` for a parameter that an active inequality stops which is not a
bound (`v > 1.5*w`), that is tied to one on a bound (`v == w; w > 3`),
or that several nonlinear constraints hold together
(`v == 2; v*w == 2`). Its variance in `@vcov` is the one that the
program reports. "On a bound" means within 1e-5 of the spread of the
variables. `latent` is `FALSE` for what a measured latent variable or a
latent covariate explains.

`residual_params` is `NULL` for extracts of
[`lm()`](https://rdrr.io/r/stats/lm.html) and
[`glm()`](https://rdrr.io/r/stats/glm.html) fits, for objects made by
hand, and for a lavaan or sem engine fit whose paths were found by the
labels `a`, `b` and `cp` when the names given for the mediator or the
outcome are not in the model: not recorded, never "not standardized".
Objects of the two-level, cluster and joint classes, and objects saved
by medfit 0.31.0 or earlier, have no such property: check with
`S7::prop_exists(x, "residual_params")`. If you copy an object and give
it the estimates of another fit, set `residual_params` to `NULL`.

## How each equation was fitted

An object extracted from [`lm()`](https://rdrr.io/r/stats/lm.html) or
[`glm()`](https://rdrr.io/r/stats/glm.html) fits, or built by
[`fit_mediation()`](https://data-wise.github.io/medfit/dev/reference/fit_mediation.md)
with `engine = "glm"` or a `"regmedint"` fit, records each regression in
its `equations` property. The names are the coefficient prefixes of
`@estimates`: `m` and `y`, or `m1`, ..., `mk` and `y` with several
mediators. Each record holds:

- `model_class` and `family`

- `weighted` and `weights`: is any prior weight different from 1, and
  the weights if so. Trial counts of a two-column binomial response are
  weights

- `has_offset` and `offset`: is any offset value different from 0, and
  the total offset if so

- `row_names`: the row names of the fitted rows

- `data_rows`: the position of each fitted row in `@data`, or `NULL`
  when `@data` does not reproduce the fit's model frame or lacks one of
  its variables (supply `data` to avoid this), or when the fit did not
  keep its model frame (`model = FALSE`). `NA` marks a fitted row
  without a match in `@data`

- `terms`, `xlevels` and `contrasts`, to rebuild the design from
  `@data`; `NULL` when they would give another design (a `gam` smooth)

- `covariate_means`, only in the mediator records of a
  [JointMediationData](https://data-wise.github.io/medfit/dev/reference/JointMediationData.md)
  object: the means of that model's covariate columns, at which the NDE
  is evaluated

`equations = NULL`, `weighted = NA` and `has_offset = NA` mean unknown,
never absent. `weights` and `offset` are `NULL` both when there are none
and when they could not be read, so read the flags: an equation is known
to have no weights and no offset only when
`isFALSE(eq$weighted) && isFALSE(eq$has_offset)`. `equations` is `NULL`
for lavaan and sem engine fits, which estimate all equations jointly. An
object saved by medfit 0.26.0 or earlier has no such property: check
with `S7::prop_exists(x, "equations")`.

The record describes the fit at extraction. If you copy an object and
give it the estimates of another fit, set `equations` to `NULL`. If you
replace only `@data`, `data_rows` no longer applies; keep the rest,
which a
[JointMediationData](https://data-wise.github.io/medfit/dev/reference/JointMediationData.md)
object needs for its NDE.

## See also

[MediationData](https://data-wise.github.io/medfit/dev/reference/MediationData.md),
[`fit_mediation()`](https://data-wise.github.io/medfit/dev/reference/fit_mediation.md),
[`bootstrap_mediation()`](https://data-wise.github.io/medfit/dev/reference/bootstrap_mediation.md)

## Examples

``` r
# \donttest{
# Extract the mediation structure from fitted lm models, using the
# simulated mediation_demo data bundled with medfit
fit_m <- lm(mediator1 ~ treatment + covariate1 + covariate2,
            data = mediation_demo)
fit_y <- lm(outcome ~ treatment + mediator1 + covariate1 + covariate2,
            data = mediation_demo)
med_data <- extract_mediation(fit_m, model_y = fit_y,
                              treatment = "treatment", mediator = "mediator1")
# }

# \donttest{
if (requireNamespace("lavaan", quietly = TRUE)) {
  # A labeled lavaan mediation model (X -> M -> Y)
  set.seed(123)
  n <- 200
  X <- rnorm(n)
  M <- 0.5 * X + rnorm(n)
  Y <- 0.3 * M + 0.2 * X + rnorm(n)
  dat <- data.frame(X = X, M = M, Y = Y)
  model <- "
    M ~ a*X
    Y ~ b*M + cp*X
  "
  fit <- lavaan::sem(model, data = dat)
  med_data <- extract_mediation(fit, treatment = "X", mediator = "M",
                                outcome = "Y")
}
# }

# \donttest{
if (requireNamespace("lme4", quietly = TRUE)) {
# Treatment assigned to whole clusters (needs lme4); formulas hold fixed
# effects only, the engine adds the random cluster intercept
set.seed(1)
J <- 30
id <- rep(seq_len(J), each = 6)
cdat <- data.frame(school = factor(id), X = sample(rep(0:1, J / 2))[id])
cdat$M <- 0.5 * cdat$X + rnorm(J, sd = 0.5)[id] + rnorm(J * 6)
cdat$Y <- 0.2 * cdat$X + 0.4 * cdat$M + rnorm(J, sd = 0.5)[id] + rnorm(J * 6)
# The outcome model carries the mediator as its within-cluster deviation
# plus the observed cluster mean
cdat$M_bar <- ave(cdat$M, cdat$school)
cdat$M_w <- cdat$M - cdat$M_bar
fit_m <- lme4::lmer(M ~ X + (1 | school), data = cdat)
fit_y <- lme4::lmer(Y ~ X + M_w + M_bar + (1 | school), data = cdat)
cluster_med <- extract_mediation(fit_m, model_y = fit_y, treatment = "X",
                                 mediator = "M", cluster = "school")
nie(cluster_med)
}
#> Natural Indirect Effect (NIE): 0.2927
# }
```
