# Articles

### Start here

- [Where to
  start](https://data-wise.github.io/medfit/dev/articles/start-here.md):

  Use this page when you have just arrived and do not know which page to
  open.

- [Getting Started with
  medfit](https://data-wise.github.io/medfit/dev/articles/getting-started.md):

  Use this page when you are new to medfit and want one model fitted end
  to end.

- [medfit Reference
  Card](https://data-wise.github.io/medfit/dev/articles/refcard.md):

  Use this page when you already know medfit and want the call, the
  class or the warning in one lookup.

- [medfit
  Cookbook](https://data-wise.github.io/medfit/dev/articles/cookbook.md):

  Use this page when you know the task and want a short recipe you can
  run.

### Models

Every model medfit can run, in one place

- [Models](https://data-wise.github.io/medfit/dev/articles/models.md):

  Every mediation model medfit can fit, in one table, with a link to
  each model’s page.

### Models: single mediator

One mediator: the basic model and its variations

- [Simple
  mediation](https://data-wise.github.io/medfit/dev/articles/model-simple.md):

  Simple mediation with one treatment, one mediator and one outcome: the
  paths a, b and c’, the indirect effect and its interval.

- [Binary and non-normal outcomes or
  mediators](https://data-wise.github.io/medfit/dev/articles/model-glm-families.md):

  Mediation with a binary, count or other non-normal outcome or
  mediator, using glm families in each model.

- [Treatment-by-mediator
  interaction](https://data-wise.github.io/medfit/dev/articles/model-interaction.md):

  Mediation when the mediator’s effect depends on the treatment: the
  treatment-by-mediator term and the four-way decomposition.

- [Weights and robust standard
  errors](https://data-wise.github.io/medfit/dev/articles/model-weights.md):

  Mediation with inverse-probability or case weights and robust
  (sandwich) standard errors.

- [The regmedint
  engine](https://data-wise.github.io/medfit/dev/articles/model-regmedint.md):

  The regmedint engine: VanderWeele’s closed-form mediation formulas
  with analytical standard errors.

### Models: several mediators

A chain, side by side, or with products

- [Serial mediation (a
  chain)](https://data-wise.github.io/medfit/dev/articles/model-serial.md):

  Serial mediation, a chain from the treatment through two or more
  mediators to the outcome, with every indirect path.

- [Parallel
  mediation](https://data-wise.github.io/medfit/dev/articles/model-parallel.md):

  Two or more mediators that the treatment drives independently: the
  specific and total indirect effects.

- [Joint mediation with
  products](https://data-wise.github.io/medfit/dev/articles/model-joint.md):

  Several mediators with treatment-by-mediator products: the joint
  natural direct and indirect effects through the whole mediator block.

### Models: clusters and structural equation models

Treatment assigned to clusters, lavaan fits, and the sem engine

- [Cluster-randomized trials
  (2-1-1)](https://data-wise.github.io/medfit/dev/articles/model-cluster.md):

  Mediation when the treatment is assigned to whole clusters (schools,
  clinics) and the mediator and outcome are measured on individuals: the
  2-1-1 model with lmer.

- [Two-level mediation
  (1-1-1)](https://data-wise.github.io/medfit/dev/articles/model-twolevel.md):

  Two-level (1-1-1) mediation: the indirect effect within and between
  clusters when every variable is measured on level-1 units.

- [lavaan
  fits](https://data-wise.github.io/medfit/dev/articles/model-lavaan.md):

  Get medfit’s mediation effects, intervals and tables from a model you
  already fitted with lavaan.

- [The sem engine: paths and defined
  parameters](https://data-wise.github.io/medfit/dev/articles/model-sem.md):

  Write a mediation model as syntax and fit it by maximum likelihood
  with medfit’s sem engine: paths and defined parameters.

- [The sem engine: a latent
  mediator](https://data-wise.github.io/medfit/dev/articles/model-sem-latent.md):

  A latent mediator measured by several indicators, fitted with the sem
  engine without averaging the indicators.

- [The sem engine: constraints and the MBCO
  test](https://data-wise.github.io/medfit/dev/articles/model-sem-constraints.md):

  Fix, bound or equate parameters with the sem engine, and test the
  indirect effect with the MBCO test.

- [The sem engine: several mediators and
  weights](https://data-wise.github.io/medfit/dev/articles/model-sem-multi.md):

  Serial and parallel mediators and sampling weights with the sem
  engine.

- [The sem engine: categorical
  covariates](https://data-wise.github.io/medfit/dev/articles/model-sem-factors.md):

  Use a factor, character or logical column as a covariate in sem engine
  model syntax.

- [Missing data: bounded
  FIML](https://data-wise.github.io/medfit/dev/articles/model-fiml.md):

  Keep partly observed rows in a mediation model with bounded
  full-information maximum likelihood (FIML) instead of deleting them.

### Guides

Upgrading, errors, engines, intervals and terms

- [What changed since CRAN 0.3.2 and
  0.21.3](https://data-wise.github.io/medfit/dev/articles/guide-changes.md):

  Use this page when you used CRAN’s 0.3.2 or 0.21.3 and want to know
  what changes before you upgrade.

- [Troubleshooting: errors and
  warnings](https://data-wise.github.io/medfit/dev/articles/guide-troubleshooting.md):

  Use this page when a call stopped with an error or printed a warning.

- [Which engine should I
  use?](https://data-wise.github.io/medfit/dev/articles/guide-engines.md):

  Use this page when you are choosing between the glm, regmedint, lmer
  and sem engines, or want to know what an estimator and an optimizer
  are.

- [Which interval should I
  use?](https://data-wise.github.io/medfit/dev/articles/guide-intervals.md):

  Use this page when you must decide which interval to report.

- [Glossary and
  symbols](https://data-wise.github.io/medfit/dev/articles/guide-glossary.md):

  Use this page when you meet a term, a symbol or an output name and
  want its meaning.

- [Two-level mediation: a step-by-step
  workflow](https://data-wise.github.io/medfit/dev/articles/guide-twolevel-tutorial.md):

  Use this page when you have a two-level lavaan fit and want one
  analysis walked through to a reported result.

- [How medfit is
  organized](https://data-wise.github.io/medfit/dev/articles/guide-architecture.md):

  Use this page when you want a map of how classes, engines and generics
  connect before you read or extend the source.

- [One model in medfit, lavaan, OpenMx and
  semopy](https://data-wise.github.io/medfit/dev/articles/syntax-crosswalk.md):

  Use this page when you know lavaan, OpenMx or semopy and want the same
  model in medfit, or want to rerun a comparison.

- [lavaan and the sem
  engine](https://data-wise.github.io/medfit/dev/articles/lavaan-comparison.md):

  Use this page when you are choosing between medfit’s sem engine and
  lavaan for a path model, or moving a lavaan model across.

- [probmed and
  medfit](https://data-wise.github.io/medfit/dev/articles/probmed-comparison.md):

  Use this page when you are deciding whether you need P_med from
  probmed on top of a medfit fit.

- [RMediation and
  medfit](https://data-wise.github.io/medfit/dev/articles/rmediation-comparison.md):

  Use this page when you are deciding whether you need RMediation’s
  exact-product intervals or its MBCO test for a medfit fit.

### The sem engine

Fit models from syntax: quickstart, tutorial, guide and a worked example

- [The sem engine in five
  minutes](https://data-wise.github.io/medfit/dev/articles/sem-quickstart.md):

  Use this page when you want a first look at the sem engine.

- [The sem engine, step by
  step](https://data-wise.github.io/medfit/dev/articles/sem-tutorial.md):

  Use this page when you have read the quickstart and want constraints,
  a test of the indirect effect and extraction in ten checked steps.

- [The sem engine
  guide](https://data-wise.github.io/medfit/dev/articles/sem-guide.md):

  Use this page when you want the whole sem engine workflow in one
  place: syntax, fitting, inference, constraints, comparison and
  diagnostics.

- [Worked example: study hours, engagement and
  GPA](https://data-wise.github.io/medfit/dev/articles/example-gpa.md):

  Use this page when you want one complete analysis, checked against the
  known truth, from data to interval.

### Detailed guides

- [Introduction to
  medfit](https://data-wise.github.io/medfit/dev/articles/introduction.md):

  Use this page when you want the package’s design in one read: the
  entry points and the S7 classes.

- [Model
  Extraction](https://data-wise.github.io/medfit/dev/articles/extraction.md):

  Use this page when you already have fitted lm, glm, lmer, lavaan or
  fit_sem() models and want the mediation object.

- [Bootstrap
  Inference](https://data-wise.github.io/medfit/dev/articles/bootstrap.md):

  Use this page when you need an interval for an indirect effect and
  must choose between the parametric, nonparametric and plugin methods.

- [Methods and
  Formulas](https://data-wise.github.io/medfit/dev/articles/methods.md):

  Use this page when you need the formula, the assumption or the
  standard-error derivation behind an estimate.

- [Methods and Formulas: the sem
  engine](https://data-wise.github.io/medfit/dev/articles/methods-sem.md):

  Use this page when you need the likelihood, the standard errors, the
  constraints or the tests behind a fit from the sem engine.

- [How medfit computes estimates and
  uncertainty](https://data-wise.github.io/medfit/dev/articles/computation-algorithms.md):

  Use this page when you want to know how medfit computes a standard
  error, a bootstrap draw or a sem engine fit, for example to check or
  reproduce a number.

- [Quality control of the
  optimizer](https://data-wise.github.io/medfit/dev/articles/quality-control.md):

  Use this page when you want to see how the sem engine’s optimizer is
  tested and where its decisions are recorded.

### Release history

What changed in a release, with the numbers

- [What changed in medfit 0.11.0 and
  0.11.1](https://data-wise.github.io/medfit/dev/articles/whats-new-0-11.md):

  Use this page when you are upgrading across 0.11.0 and 0.11.1 and want
  the practical consequences.

- [Native defaults in
  0.15.0](https://data-wise.github.io/medfit/dev/articles/sem-defaults-0-15.md):

  Use this page when a sem engine number moved after 0.15.0, or you
  compare a default medfit fit with a default lavaan fit.
