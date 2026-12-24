# medfit

**Does your treatment work through a mediator?**

Estimate direct and indirect effects with
[`med()`](https://data-wise.github.io/medfit/dev/reference/med.md). Use
[`quick()`](https://data-wise.github.io/medfit/dev/reference/quick.md)
to see how much of the total effect passes through the mediator.

- [Where to
  start](https://data-wise.github.io/medfit/dev/articles/start-here.md)
- [All
  functions](https://data-wise.github.io/medfit/dev/reference/index.md)
- [Install](#install)

- [Two-level ·
  experimental](https://data-wise.github.io/medfit/dev/articles/model-twolevel.md)
- [Bounded FIML ·
  limitations](https://data-wise.github.io/medfit/dev/articles/model-fiml.md)

## Start here in 60 seconds

Try the built-in `mediation_demo` data.

``` r

library(medfit)

result <- med(
  data = mediation_demo,
  treatment = "treatment",
  mediator = "mediator1",
  outcome = "outcome",
  covariates = c("covariate1",
                 "covariate2")
)
quick(result)
```

- Indirect effect **0.333**
- Direct effect **0.206**
- Mediated **61.8%**

In this example, 61.8% of the total effect passes through the mediator.
[Troubleshooting](#when-something-fails)

## Install

``` r

install.packages("medfit",
  repos = c(
    "https://data-wise.r-universe.dev",
    "https://cloud.r-project.org"
  )
)
```

You can also install from GitHub with
`pak::pak("data-wise/medfit@dev")`. If you use version 0.3.2 or earlier,
[upgrade before running these
examples](https://data-wise.github.io/medfit/dev/articles/guide-changes.md).
CRAN published 0.21.3 on 2026-11-28; the `"MLF"`, `"MLM"`, `"MLMV"` and
`"MLMVS"` estimators need 0.23.0 or later, which is a GitHub release
unless the [CRAN page](https://cran.r-project.org/package=medfit) shows
a newer release.

## Pick your model

- [**Fit a single mediator
  model**](https://data-wise.github.io/medfit/dev/articles/model-simple.md)
  continuous outcome
- [**Model a binary or count
  outcome**](https://data-wise.github.io/medfit/dev/articles/model-glm-families.md)
  logistic, Poisson
- [**Model several
  mediators**](https://data-wise.github.io/medfit/dev/articles/model-parallel.md)
  parallel,
  [serial](https://data-wise.github.io/medfit/dev/articles/model-serial.md),
  [joint](https://data-wise.github.io/medfit/dev/articles/model-joint.md)
- [**Account for
  clusters**](https://data-wise.github.io/medfit/dev/articles/model-cluster.md)
  schools, clinics;
  [two-level](https://data-wise.github.io/medfit/dev/articles/model-twolevel.md)
  (experimental)
- [**Use a lavaan fit or model
  syntax**](https://data-wise.github.io/medfit/dev/articles/model-lavaan.md)
  [latent
  mediator](https://data-wise.github.io/medfit/dev/articles/model-sem-latent.md),
  [the sem
  engine](https://data-wise.github.io/medfit/dev/articles/model-sem.md)
- [**Handle missing
  data**](https://data-wise.github.io/medfit/dev/articles/model-fiml.md)
  bounded FIML, not statistically admitted

More cases: the [Models
table](https://data-wise.github.io/medfit/dev/articles/models.md). Which
engine? [The engine
guide](https://data-wise.github.io/medfit/dev/articles/guide-engines.md).

## When something fails

- [Troubleshooting](https://data-wise.github.io/medfit/dev/articles/guide-troubleshooting.md):
  each error and warning, with the fix.
- [Glossary and
  symbols](https://data-wise.github.io/medfit/dev/articles/guide-glossary.md):
  what a term or symbol means.

## Go further

[Get
Started](https://data-wise.github.io/medfit/dev/articles/getting-started.md)
\|
[Cookbook](https://data-wise.github.io/medfit/dev/articles/cookbook.md)
\| [Reference
Card](https://data-wise.github.io/medfit/dev/articles/refcard.md) \|
[Methods and
Formulas](https://data-wise.github.io/medfit/dev/articles/methods.md) \|
[Which interval should I
use?](https://data-wise.github.io/medfit/dev/articles/guide-intervals.md)

## More, when you need it

- [Extract paths from fitted
  models](https://data-wise.github.io/medfit/dev/articles/extraction.md)
- [Bootstrap confidence
  intervals](https://data-wise.github.io/medfit/dev/articles/bootstrap.md)
- [Explore the mediation
  classes](https://data-wise.github.io/medfit/dev/articles/introduction.md)
- [Check the limits of bounded
  FIML](https://data-wise.github.io/medfit/dev/articles/sem-guide.html#bounded-fiml).
  Coverage has not been calibrated.
- [Read the release
  notes](https://data-wise.github.io/medfit/dev/news/index.md)
- [See worked examples and related
  packages](https://github.com/Data-Wise/medfit#more-when-you-need-it)
