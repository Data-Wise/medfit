# Where to start

This site has more than forty pages. You need three of them to begin.
Find the row that describes you, read its first page, and stop there
until it works.

> **At a glance**
>
> **Use this when:** you have just arrived and do not know which page to
> open.  
> **You get:** one first page and one next page for your situation.  
> **Reading time:** 2 min

## Before anything else: install the GitHub version

CRAN has medfit 0.3.2. It does not run the examples on this site: it
lacks `mediation_demo`,
[`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
and most model classes. Install the current version from r-universe or
GitHub (see
[Install](https://data-wise.github.io/medfit/dev/index.html#install)),
then check it:

``` r
packageVersion("medfit")  # should be 0.21 or later
```

If you must stay on 0.3.2, read [Upgrading: what changed since CRAN
0.3.2](https://data-wise.github.io/medfit/dev/articles/guide-changes.md)
first.

## Pick your row

| You are | Read first | Then |
|----|----|----|
| **New to medfit** (any mediation background) | [Getting Started](https://data-wise.github.io/medfit/dev/articles/getting-started.md): one model, end to end, 3 min | [Which model?](https://data-wise.github.io/medfit/dev/articles/models.md) |
| **Already have [`lm()`](https://rdrr.io/r/stats/lm.html) or [`glm()`](https://rdrr.io/r/stats/glm.html) fits** | [Simple mediation](https://data-wise.github.io/medfit/dev/articles/model-simple.md) | [Binary and non-normal variables](https://data-wise.github.io/medfit/dev/articles/model-glm-families.md) |
| **A lavaan user** | [lavaan fits](https://data-wise.github.io/medfit/dev/articles/model-lavaan.md): pass your fit to [`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md) | [lavaan and the sem engine](https://data-wise.github.io/medfit/dev/articles/lavaan-comparison.md) |
| **Working with several mediators** | [Which model?](https://data-wise.github.io/medfit/dev/articles/models.md): the several-mediator rows | [Serial](https://data-wise.github.io/medfit/dev/articles/model-serial.md) or [parallel](https://data-wise.github.io/medfit/dev/articles/model-parallel.md) |
| **Working with clusters** (schools, clinics) | [Cluster-randomized trial](https://data-wise.github.io/medfit/dev/articles/model-cluster.md) | [Two-level mediation](https://data-wise.github.io/medfit/dev/articles/model-twolevel.md) (experimental) |
| **Writing model syntax** (latent mediators, constraints) | [The sem engine in five minutes](https://data-wise.github.io/medfit/dev/articles/sem-quickstart.md) | [The sem engine, step by step](https://data-wise.github.io/medfit/dev/articles/sem-tutorial.md) |
| **Facing missing data** | [Missing data: bounded FIML](https://data-wise.github.io/medfit/dev/articles/model-fiml.md) | [Which interval should I use?](https://data-wise.github.io/medfit/dev/articles/guide-intervals.md) |
| **Looking for a code snippet** | [Cookbook](https://data-wise.github.io/medfit/dev/articles/cookbook.md): 25 recipes, find yours in its table | [Reference Card](https://data-wise.github.io/medfit/dev/articles/refcard.md) |
| **Stuck on an error** | [When something fails](https://data-wise.github.io/medfit/dev/articles/guide-troubleshooting.md) | [Glossary and symbols](https://data-wise.github.io/medfit/dev/articles/guide-glossary.md) |
| **Building a package on medfit** | [How medfit is organized](https://data-wise.github.io/medfit/dev/articles/guide-architecture.md) | [Reference](https://data-wise.github.io/medfit/dev/reference/index.md) |
| **Checking the math** | [Methods and formulas](https://data-wise.github.io/medfit/dev/articles/methods.md) | [Computation algorithms](https://data-wise.github.io/medfit/dev/articles/computation-algorithms.md) |

Not sure between two rows? Take the first one that fits. Every page ends
with a **Next** link, so you can follow the chain from there.

## Three rules that save time

1.  **Run the example as written first.** Each page’s example runs
    without changes, on the bundled `mediation_demo` data or on data the
    page simulates itself. Swap in your own data only after the example
    works.
2.  **Read one page at a time.** The menus list everything; you do not
    need everything. Ignore the How it works and Project menus until a
    page sends you there.
3.  **Use the tables.** [Which
    model?](https://data-wise.github.io/medfit/dev/articles/models.md),
    [Which
    engine?](https://data-wise.github.io/medfit/dev/articles/guide-engines.md)
    and the Cookbook’s recipe table answer most “which one do I use”
    questions in one row.

**Next:** Fit your first model: [Getting
Started](https://data-wise.github.io/medfit/dev/articles/getting-started.md)

## Related

[Getting
Started](https://data-wise.github.io/medfit/dev/articles/getting-started.md)
\| [Which
model?](https://data-wise.github.io/medfit/dev/articles/models.md) \|
[Cookbook](https://data-wise.github.io/medfit/dev/articles/cookbook.md)
\| [When something
fails](https://data-wise.github.io/medfit/dev/articles/guide-troubleshooting.md)
