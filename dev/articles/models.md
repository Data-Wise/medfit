# Models

Every model medfit can run, in one place. Find yours in the first table,
then open its page. For a one-page lookup of every function see the
[Reference
Card](https://data-wise.github.io/medfit/dev/articles/refcard.md); for
short task recipes see the
[Cookbook](https://data-wise.github.io/medfit/dev/articles/cookbook.md).

## Find your model

| I have | Page |
|----|----|
| One mediator, a continuous outcome | [Simple mediation](https://data-wise.github.io/medfit/dev/articles/model-simple.md) |
| A binary or count outcome, or a binary mediator | [Binary and non-normal variables](https://data-wise.github.io/medfit/dev/articles/model-glm-families.md) |
| An effect of the mediator that depends on the treatment | [Treatment-by-mediator interaction](https://data-wise.github.io/medfit/dev/articles/model-interaction.md) |
| Inverse-probability weights or case weights | [Weights and robust SEs](https://data-wise.github.io/medfit/dev/articles/model-weights.md) |
| The closed-form regression engine | [The regmedint engine](https://data-wise.github.io/medfit/dev/articles/model-regmedint.md) |
| Mediators in a chain (M1 drives M2) | [Serial mediation](https://data-wise.github.io/medfit/dev/articles/model-serial.md) |
| Mediators side by side | [Parallel mediation](https://data-wise.github.io/medfit/dev/articles/model-parallel.md) |
| Several mediators and treatment-by-mediator products | [Joint mediation](https://data-wise.github.io/medfit/dev/articles/model-joint.md) |
| Treatment assigned to whole clusters | [Cluster-randomized trials](https://data-wise.github.io/medfit/dev/articles/model-cluster.md) |
| Treatment, mediator and outcome on units nested in clusters, within and between effects | [Two-level mediation (1-1-1)](https://data-wise.github.io/medfit/dev/articles/model-twolevel.md) |
| A lavaan fit | [lavaan fits](https://data-wise.github.io/medfit/dev/articles/model-lavaan.md) |
| A model written as syntax, with defined parameters | [The sem engine: paths and defined parameters](https://data-wise.github.io/medfit/dev/articles/model-sem.md) |
| A latent mediator | [The sem engine: a latent mediator](https://data-wise.github.io/medfit/dev/articles/model-sem-latent.md) |
| Constraints, or a test of the indirect effect | [The sem engine: constraints and MBCO](https://data-wise.github.io/medfit/dev/articles/model-sem-constraints.md) |
| Serial or parallel mediators, or weights, in syntax | [The sem engine: several mediators and weights](https://data-wise.github.io/medfit/dev/articles/model-sem-multi.md) |
| A factor, character or logical covariate in syntax | [The sem engine: categorical covariates](https://data-wise.github.io/medfit/dev/articles/model-sem-factors.md) |
| Rows with missing values you want to keep (FIML) | [Missing data: bounded FIML](https://data-wise.github.io/medfit/dev/articles/model-fiml.md) |

## Capabilities at a glance

| Model | Class | Engines and routes | Standard errors | Page |
|----|----|----|----|----|
| Simple | `MediationData` | `glm`, `regmedint`, [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md) (`lm`/`glm`, lavaan), the sem engine | model, sandwich | [simple](https://data-wise.github.io/medfit/dev/articles/model-simple.md) |
| Binary or count variables | `MediationData` | `glm` families | model, sandwich | [glm families](https://data-wise.github.io/medfit/dev/articles/model-glm-families.md) |
| Treatment-by-mediator | `InteractionMediationData` | `glm`, `regmedint`, lavaan, the sem engine ([`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md) with `x:m`) | model, sandwich; closed form (`regmedint`) | [interaction](https://data-wise.github.io/medfit/dev/articles/model-interaction.md) |
| Weighted | `MediationData` | `glm`; native `weights` | sandwich (HC3; native HC0-type) | [weights](https://data-wise.github.io/medfit/dev/articles/model-weights.md) |
| Serial | `SerialMediationData` | `lm`/`glm` with `mediator_models`, lavaan, the sem engine via [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md) | model | [serial](https://data-wise.github.io/medfit/dev/articles/model-serial.md) |
| Parallel | `ParallelMediationData` | `lm`/`glm`, lavaan, the sem engine via [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md) | model | [parallel](https://data-wise.github.io/medfit/dev/articles/model-parallel.md) |
| Joint, with products | `JointMediationData` | `lm` fits | delta method, bootstrap | [joint](https://data-wise.github.io/medfit/dev/articles/model-joint.md) |
| Cluster-level treatment (2-1-1) | `ClusterMediationData` | `lmer` fits or `engine = "lmer"` | model, Kenward-Roger (`"kr"`) | [cluster](https://data-wise.github.io/medfit/dev/articles/model-cluster.md) |
| Two-level, within and between (1-1-1, experimental) | `TwoLevelMediationData` | [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md) on a two-level `lavaan` fit, or on a `fit_sem(cluster = )` fit (the sem engine, 0.20.0) | delta method over the joint covariance (Wald); `se_type = "sandwich"` for cluster-robust SEs on the sem engine route | [two-level](https://data-wise.github.io/medfit/dev/articles/model-twolevel.md), [sem engine route](https://data-wise.github.io/medfit/dev/articles/model-twolevel.html#the-sem-engine-route) |
| Two-level, parallel mediators (experimental) | `TwoLevelParallelMediationData` | [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md) on a two-level `lavaan` fit or a `fit_sem(cluster = )` fit (the sem engine, 0.20.0) with two or more mediators | delta method over the joint covariance (Wald) | [two-level](https://data-wise.github.io/medfit/dev/articles/model-twolevel.html#several-parallel-mediators) |
| Latent mediator, constraints | `SEMFit`, then extracted | [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md), `engine = "sem"` | model, sandwich | [sem](https://data-wise.github.io/medfit/dev/articles/model-sem.md), [latent](https://data-wise.github.io/medfit/dev/articles/model-sem-latent.md) |
| Categorical covariates (0.11.0) | `SEMFit`, then extracted | [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md) with a factor, character or logical column | model, sandwich | [categorical covariates](https://data-wise.github.io/medfit/dev/articles/model-sem-factors.md) |

Inference works on every row: delta-method intervals from
[`tidy()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
and [`confint()`](https://rdrr.io/r/stats/confint.html), and the
parametric, nonparametric and plugin bootstrap (see [Bootstrap
Inference](https://data-wise.github.io/medfit/dev/articles/bootstrap.md)).

> **The sem engine takes one mediator in
> [`fit_mediation()`](https://data-wise.github.io/medfit/dev/reference/fit_mediation.md)**
>
> `fit_mediation(engine = "sem", model = )` accepts a single mediator.
> For several mediators, fit the syntax with
> [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
> (see [The sem engine: several mediators and
> weights](https://data-wise.github.io/medfit/dev/articles/model-sem-multi.md))
> and then call `extract_mediation(fit, mediator = c(...), outcome = )`,
> with `structure = "parallel"` for side-by-side mediators. With the
> `glm` engine,
> [`fit_mediation()`](https://data-wise.github.io/medfit/dev/reference/fit_mediation.md)
> takes [parallel
> mediators](https://data-wise.github.io/medfit/dev/articles/model-parallel.md)
> as a list of formulas in `formula_m`.

## The `fit_mediation()` engines compared

The four engines answer different questions and do not return
interchangeable numbers. Read the row for your engine before you swap
one for another. [Which engine should I
use?](https://data-wise.github.io/medfit/dev/articles/guide-engines.md)
explains engines, estimators and optimizers.

|  | `glm` (default) | `regmedint` | `lmer` | `sem` |
|----|----|----|----|----|
| Estimation | [`stats::glm()`](https://rdrr.io/r/stats/glm.html) for the mediator and outcome models | closed-form natural effects from the regmedint package | REML mixed models, a random cluster intercept in both | maximum-likelihood SEM from syntax (`model =`) |
| Outcome and mediator families | any `glm` family | a linear mediator model; the outcome may be logistic | Gaussian only | Gaussian only |
| Indirect effect | product of path coefficients, on the link scale when the link is not the identity | regmedint’s natural indirect effect; equals the path product only for a linear mediator model and a unit treatment contrast (the adapter errors otherwise) | `a * b_between` (own and spillover parts in [`decompose()`](https://data-wise.github.io/medfit/dev/reference/decompose.md)) | the path product from the fitted syntax |
| Case `weights` | yes | no | no | yes (weighted maximum likelihood) |
| `se_type = "sandwich"` | yes, HC3 | no (`"model"` only) | no (`"model"` or `"kr"`) | yes, HC0-type, a little smaller than HC3 in finite samples |
| Rows with missing values | dropped once, both models share the sample | dropped by the engine | dropped once | listwise by default; the separate bounded FIML opt-in drops only all-empty model rows |
| Returns | `MediationData` or `InteractionMediationData` | the same two classes | `ClusterMediationData` | `fit_mediation(engine = "sem")`: the extracted mediation object; [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md): a `SEMFit`, which [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md) turns into one |

The `sem` column describes the default listwise path. The separate
[bounded FIML
workflow](https://data-wise.github.io/medfit/dev/articles/sem-guide.html#bounded-fiml)
is limited to X, M and Y with at most two covariates, or two parallel
mediators with up to two covariates, or the saturated or pure-chain
two-mediator serial graph with up to two covariates (numeric,
continuous), explicit random X and observed/model SEs; weights and fit
tests remain unavailable. Source-fit retained-row and Gaussian
parameter-draw intervals are implemented but withheld until statistical
admission (the call raises `medfit_error_fiml_inference_unavailable`).
Bounded FIML is available from 0.16.0 and is unavailable in released
0.15.0.

A weight or an SE type that an engine does not take is an error, not an
ignored argument, so a silent change of estimand is not possible through
[`fit_mediation()`](https://data-wise.github.io/medfit/dev/reference/fit_mediation.md).
The estimand still differs where the table says so: a logistic outcome
through `glm` gives a path product on the log-odds scale, while
`regmedint` gives a natural effect.

## What medfit does not run

- Treatment varying within clusters (1-1-1) in the `lmer` cluster design
  (use a two-level `lavaan` fit or `fit_sem(cluster = )`; see [Two-level
  mediation](https://data-wise.github.io/medfit/dev/articles/model-twolevel.md)),
  and non-Gaussian outcomes or mediators in either cluster design.
  Random slopes in a two-level (1-1-1) fit, three-level and multigroup
  fits are not run; the `lmer` engine takes random slopes on level-1
  terms (the within-cluster mediator term, a level-1 covariate), not on
  the treatment.
- Joint decompositions with non-Gaussian models, and four-way
  decompositions with a non-Gaussian mediator. For a non-Gaussian
  outcome the four-way parts come from the `regmedint` engine only: on
  the log odds scale for a binary outcome, and for other outcome types
  through `engine_args`, such as `yreg = "poisson"`.
- Latent means (a free latent mean or intercept) on the sem engine, and
  products with a latent variable. Observed intercepts and means
  (`y ~ 1`, `meanstructure =`) and the observed product `x:m` with its
  four-way decomposition are supported.
- Bayesian fits through `brms` (planned).

See [Methods and
Formulas](https://data-wise.github.io/medfit/dev/articles/methods.md)
for the assumptions behind each model.

**Next:** Open the page for your model. If none fits, start with [Simple
mediation](https://data-wise.github.io/medfit/dev/articles/model-simple.md)
