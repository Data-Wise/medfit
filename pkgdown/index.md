# medfit

<div class="home-hero">

**Does your treatment work through a mediator?**

Estimate direct and indirect effects with `med()`. Use `quick()` to see how much of the total effect passes through the mediator.

<div class="hero-links">

- [Where to start](articles/start-here.html)
- [All functions](reference/index.html)
- [Install](#install)

</div>

</div>

<div class="maturity-pills">

- [Two-level · experimental](articles/model-twolevel.html)
- [Bounded FIML · limitations](articles/model-fiml.html)

</div>

## Start here in 60 seconds

Try the built-in `mediation_demo` data.

```r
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

<div class="result-panel" role="group" aria-label="Result from quick(result)">

- Indirect effect **0.333**
- Direct effect **0.206**
- Mediated **61.8%**

</div>

In this example, 61.8% of the total effect passes through the mediator. [Troubleshooting](#when-something-fails)

## Install

```r
install.packages("medfit",
  repos = c(
    "https://data-wise.r-universe.dev",
    "https://cloud.r-project.org"
  )
)
```

You can also install from GitHub with `pak::pak("data-wise/medfit")`. If you use version 0.3.2 or earlier, [upgrade before running these examples](articles/guide-changes.html). CRAN published 0.21.3 on 2026-11-28; the `"MLF"`, `"MLM"`, `"MLMV"` and `"MLMVS"` estimators need 0.23.0 or later, which comes from GitHub or r-universe unless the [CRAN page](https://cran.r-project.org/package=medfit) shows a newer release.

## Pick your model

<div class="model-grid">

- [**Fit a single mediator model**](articles/model-simple.html) continuous outcome
- [**Model a binary or count outcome**](articles/model-glm-families.html) logistic, Poisson
- [**Model several mediators**](articles/model-parallel.html) parallel, [serial](articles/model-serial.html), [joint](articles/model-joint.html)
- [**Account for clusters**](articles/model-cluster.html) schools, clinics; [two-level](articles/model-twolevel.html) (experimental)
- [**Use a lavaan fit or model syntax**](articles/model-lavaan.html) [latent mediator](articles/model-sem-latent.html), [the sem engine](articles/model-sem.html)
- [**Handle missing data**](articles/model-fiml.html) bounded FIML, not statistically admitted

</div>

More cases: the [Models table](articles/models.html). Which engine? [The engine guide](articles/guide-engines.html).

## When something fails

- [Troubleshooting](articles/guide-troubleshooting.html): each error and warning, with the fix.
- [Glossary and symbols](articles/guide-glossary.html): what a term or symbol means.

## Go further

[Get Started](articles/getting-started.html) | [Cookbook](articles/cookbook.html) | [Reference Card](articles/refcard.html) | [Methods and Formulas](articles/methods.html) | [Which interval should I use?](articles/guide-intervals.html)

## More, when you need it

- [Extract paths from fitted models](articles/extraction.html)
- [Bootstrap confidence intervals](articles/bootstrap.html)
- [Explore the mediation classes](articles/introduction.html)
- [Check the limits of bounded FIML](articles/sem-guide.html#bounded-fiml). Coverage has not been calibrated.
- [Read the release notes](news/index.html)
- [See worked examples and related packages](https://github.com/Data-Wise/medfit#more-when-you-need-it)
