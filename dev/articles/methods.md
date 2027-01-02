# Methods and Formulas

This article collects, in one place, the estimands medfit computes, the
formulas behind every effect, and how each standard error and interval
is obtained. It describes what the code does; the other articles show
how to call it.

medfit computes effects from fitted models. Whether an effect has a
causal interpretation depends on identification assumptions (no
unmeasured confounding of the relevant relations), which medfit does not
check. Each section says which assumptions the estimand needs.

> **At a glance**
>
> **Use this when:** you need the formula, the assumption or the
> standard-error derivation behind an estimate.  
> **You get:** the notation, the estimand and the formula for every
> effect and interval, with references.  
> **Reading time:** 25 min

> **On this page**
>
> 1.  [Which object you get](#which-object-you-get)
> 2.  [Simple mediation](#simple-mediation)
> 3.  [Serial mediation](#serial-mediation-chain)
> 4.  [Two-level mediation](#two-level-mediation-1-1-1)
> 5.  [Delta-method standard errors](#delta-method-standard-errors)
> 6.  [Bootstrap](#bootstrap)
> 7.  [The sem engine](#native-sem-engine)

## Notation and conventions

| Symbol | Meaning |
|----|----|
| \\X\\ | treatment |
| \\M\\, \\M_1, \dots, M_K\\ | mediator(s) |
| \\Y\\ | outcome |
| \\C\\ | covariates (the same set in every model unless stated) |
| \\\bar c\\ | sample means of the covariate design columns |
| \\\hat\theta\\, \\\hat\Sigma\\ | stacked estimates and their covariance (`@estimates`, `@vcov`) |

Mediator models are \\M = \beta_0 + \beta_1 X + \gamma^\top C + e_M\\
and the outcome model is \\Y = \theta_0 + \theta_1 X + \theta_2 M +
\theta_4^\top C + e_Y\\, with a product term \\\theta_3 X M\\ where
noted. In the path notation medfit prints, \\a = \beta_1\\, \\b =
\theta_2\\, and \\c' = \theta_1\\.

Effects are for a **unit contrast** of the treatment (from \\x\\ to
\\x + 1\\; from 0 to 1 when the treatment is binary). The four-way and
joint decompositions use the contrast from 0 to 1 and linear (Gaussian
identity-link) models. The simple, serial and parallel products apply to
any continuous or binary treatment with linear models. A non-identity
link (for example a logistic outcome) puts `b` and `c'` on the link
scale, where the product \\a b\\ is no longer a natural indirect effect
on the outcome scale.

## Which object you get

| Fit | Class | Indirect effect |
|----|----|----|
| one mediator, no product | `MediationData` | \\a b\\ |
| one mediator, \\X \times M\\ in the outcome | `InteractionMediationData` | \\\text{INTmed} + \text{PIE}\\ |
| several mediators in a chain, no product | `SerialMediationData` | \\a \\ d_1 \cdots d\_{K-1} \\ b\\ (chain; `type = "total"` for all paths) |
| several mediators, not chained, no product | `ParallelMediationData` | \\\sum_j a_j b_j\\ |
| several mediators, \\X \times M_i\\ in the outcome | `JointMediationData` | joint NIE through all mediators |
| treatment assigned to whole clusters, `lmer` fits | `ClusterMediationData` | \\a \\ b_B\\, split into own \\a \\ b_W\\ and spillover \\a (b_B - b_W)\\ |
| \\X\\, \\M\\, \\Y\\ on level-1 units, two-level `lavaan` or sem engine fit | `TwoLevelMediationData` | \\a_w b_w\\ within and \\a_b b_b\\ between; the contrast is descriptive |
| the same with several parallel mediators (experimental) | `TwoLevelParallelMediationData` | \\\sum_j a\_{jw} b\_{jw}\\ within and \\\sum_j a\_{jb} b\_{jb}\\ between |

[`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
chooses the class from the models;
[`fit_mediation()`](https://data-wise.github.io/medfit/dev/reference/fit_mediation.md)
fits single-mediator models and returns the first two, or, with a
`cluster`, the cluster class (`engine = "lmer"`) or the two-level class
(`engine = "sem"`).

## Simple mediation

With one mediator and no product term,

\\ \text{NIE} = a b, \qquad \text{NDE} = c', \qquad \text{TE} = a b +
c', \qquad \text{PM} = \frac{\text{NIE}}{\text{TE}} . \\

[`pm()`](https://data-wise.github.io/medfit/dev/reference/pm.md) returns
`NA` with a warning when \\\|\text{TE}\|\\ is numerically zero, because
the ratio is undefined; it has no standard error for the same reason
(bootstrap it instead).

Read causally, NIE and NDE are the natural indirect and direct effects
under no unmeasured treatment–outcome, mediator–outcome and
treatment–mediator confounding given \\C\\, and no mediator–outcome
confounder affected by the treatment.

## Serial mediation (chain)

For a chain \\X \to M_1 \to \cdots \to M_K \to Y\\ fit as separate
regressions (each \\M_j\\ on \\X\\, the earlier mediators and \\C\\; the
outcome on \\X\\, all mediators and \\C\\),
[`nie()`](https://data-wise.github.io/medfit/dev/reference/nie.md)
reports by default the effect through the **full chain only**:

\\ \text{NIE}\_{\text{chain}} = a \\ d_1 \cdots d\_{K-1} \\ b , \\

where \\a\\ is the \\X\\ coefficient of \\M_1\\, \\d_j\\ the coefficient
of \\M_j\\ in the model for \\M\_{j+1}\\, and \\b\\ the coefficient of
\\M_K\\ in the outcome model. Paths that skip a mediator (for example
\\X \to M_2 \to Y\\, or \\M_1 \to Y\\ directly) are not part of it.
`nie(x, type = "total")` returns the total indirect effect, the sum over
every path from \\X\\ to \\Y\\ through at least one mediator; with two
mediators it is \\a_1 b_1 + a_2 b_2 + a_1 d \\ b_2\\, the same as the
joint NIE below when there is no product term.

[`te()`](https://data-wise.github.io/medfit/dev/reference/te.md) is the
full total effect, the sum over every directed path from \\X\\ to \\Y\\,
including \\c'\\:

\\ \text{TE} = \big\[(I - B)^{-1}\big\]\_{Y,X}, \qquad \text{TE} = c' +
a_1 b_1 + a_2 b_2 + a_1 d \\ b_2 \quad (K = 2), \\

where \\B\\ holds the path coefficients among \\(X, M_1, \dots, M_K,
Y)\\. With linear models and the same covariates in every equation it
equals the treatment coefficient of the outcome regressed on the
treatment and covariates alone.
[`pm()`](https://data-wise.github.io/medfit/dev/reference/pm.md) is the
total indirect effect divided by
[`te()`](https://data-wise.github.io/medfit/dev/reference/te.md). The
skip-path coefficients are stored as `a2`, …, `b1`, …, and `d1_3`-style
aliases in `@estimates`, and the delta-method standard error of
[`te()`](https://data-wise.github.io/medfit/dev/reference/te.md)
differentiates the whole sum. A path that is not in its model counts as
zero; a hand-built object that lists a path without its coefficient gets
`NA` and a warning.

A causal reading of the chain effect needs the simple-mediation
assumptions for every mediator, plus no unmeasured confounding of each
mediator–mediator relation.

## Parallel mediation

With mediators that do not affect each other, each \\M_j\\ regressed on
\\X\\ and \\C\\ and all of them in one outcome model,

\\ \text{NIE} = \sum\_{j=1}^{K} a_j b_j , \qquad \text{NDE} = c' . \\

The sum is the effect through the mediators together. Reading each \\a_j
b_j\\ as the effect through \\M_j\\ alone additionally requires that the
mediators do not affect one another.

## Treatment–mediator interaction: the four-way decomposition

When the outcome model carries \\\theta_3 X M\\,
`InteractionMediationData` splits the total effect of a 0/1 treatment
into four components (VanderWeele 2014), with reference mediator level
\\m^\*\\ (`m_star`, default 0):

\\ \begin{aligned} \text{CDE} &= \theta_1 + \theta_3 m^\* \\
\text{INT}\_{\text{ref}} &= \theta_3 \left( E\[M \mid X = 0, \bar c\] -
m^\* \right) \\ \text{INT}\_{\text{med}} &= \theta_3 \beta_1 \\
\text{PIE} &= \theta_2 \beta_1 \end{aligned} \\

with \\E\[M \mid X = 0, \bar c\] = \beta_0 + \gamma^\top \bar c\\ (plus
the mean of an offset in the mediator model; a treatment-by-covariate
product enters at its value without treatment, and the paths are then
those where that covariate is 0), \\\text{NDE} = \text{CDE} +
\text{INT}\_{\text{ref}}\\, \\\text{NIE} = \text{INT}\_{\text{med}} +
\text{PIE}\\, and \\\text{TE} = \text{NDE} + \text{NIE}\\. NDE, NIE and
TE do not depend on \\m^\*\\; only the split of the NDE between CDE and
INT_(ref) does. The assumptions are those of simple mediation; the CDE
alone needs only no unmeasured treatment–outcome and mediator–outcome
confounding. With \\\theta_3 = 0\\ the decomposition reduces to simple
mediation. The `InteractionMediationData` validator checks each identity
when the object is built. A native
[`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
fit with the product `x:m` in the outcome equation gives the same object
([the sem engine product
term](https://data-wise.github.io/medfit/dev/articles/methods-sem.html#products-and-observed-information)).

## Several mediators with products: joint natural effects

When a serial or parallel fit has treatment-by-mediator products in the
outcome model,

\\ Y = \theta_0 + \theta_1 X + \sum_i \theta\_{2i} M_i + \sum\_{i \in I}
\theta\_{3i} X M_i + \theta_4^\top C + e_Y , \\

`JointMediationData` reports the **joint** natural effects of the
mediators as a block (VanderWeele and Vansteelandt 2014), where \\I\\ is
the set of mediators with a product (\\\theta\_{3i} = 0\\ otherwise).
The formulas need each mediator’s mean given the treatment and
covariates only. For a serial chain, whose models condition on earlier
mediators, medfit obtains these by substitution down the chain:

\\ \beta^\*\_{1i} = \beta\_{1i} + \sum\_{j\<i} d\_{ij}\\ \beta^\*\_{1j},
\qquad \mu^\*\_{0i} = \beta\_{0i} + \gamma_i^\top \bar c + \sum\_{j\<i}
d\_{ij}\\ \mu^\*\_{0j}, \\

where \\d\_{ij}\\ is the coefficient of \\M_j\\ in the model for \\M_i\\
(\\d\_{ij} = 0\\ for parallel mediators, so the raw and propagated
coefficients coincide). \\\beta^\*\_{1i}\\ is the total effect of the
treatment on \\M_i\\, printed as `a*`, and \\\mu^\*\_{0i}\\ is \\E\[M_i
\mid X = 0, \bar c\]\\. The mean of an offset in the model for \\M_i\\
is added to \\\beta\_{0i}\\. Then

\\ \begin{aligned} \text{NIE} &= \sum_i (\theta\_{2i} + \theta\_{3i})\\
\beta^\*\_{1i} \\ \text{NDE} &= \theta_1 + \sum\_{i \in I}
\theta\_{3i}\\ \mu^\*\_{0i} \\ \text{CDE} &= \theta_1 + \sum\_{i \in I}
\theta\_{3i}\\ m^\*\_i \\ \text{TE} &= \text{NDE} + \text{NIE}
\end{aligned} \\

`m_star` is a scalar or a vector named by the interacting mediators.
With one mediator these are the four-way NDE, NIE and CDE above.

The NIE is the effect through the mediators together; there is no
per-mediator split, and no part of it is “the effect through \\M_1\\”.
The identifying assumptions are stated for the whole mediator vector: no
unmeasured treatment–outcome, mediators–outcome or treatment–mediators
confounding, and no mediator–outcome confounder affected by the
treatment **outside the mediator vector**. Earlier mediators in a chain
are affected by the treatment and confound later ones; that is allowed
because they belong to the vector.

medfit requires every model to carry the same covariates, Gaussian
identity-link unweighted fits with intercepts on the same rows, every
mediator in the outcome model, and mediators listed in causal order;
each violation errors. A product written in the formula (`X * M1`,
`X:M1`) is recognized; a product precomputed as a data column is not,
and would be ignored silently.

## Cluster-level treatment: the 2-1-1 design

### Model and effects

When the treatment \\X_j\\ is assigned to whole clusters \\j = 1, \dots,
J\\ (for example schools) and the mediator \\M\_{ij}\\ and outcome
\\Y\_{ij}\\ are measured on the \\n_j\\ individuals in each, medfit uses
the observed cluster mean \\\bar M_j\\ of the mediator over the analysis
rows. With cluster-level covariates \\W_j\\ and level-1 covariates
\\C\_{ij}\\ (entered centered, with their cluster means),

\\ \begin{aligned} M\_{ij} &= \beta_0 + a X_j + \beta_2^\top C\_{ij} +
\beta_3^\top W_j + v_j + r\_{ij}, \\ Y\_{ij} &= \theta_0 + c' X_j + b_W
(M\_{ij} - \bar M_j) + b_B \bar M_j + \theta_4^\top (C\_{ij} - \bar
C_j) + \theta_5^\top \bar C_j + \theta_6^\top W_j + u_j + e\_{ij},
\end{aligned} \\

with random cluster intercepts \\v_j\\ and \\u_j\\. The raw
parameterization writes \\b_W M\_{ij} + \kappa \bar M_j\\ instead, so
\\b_B = b_W + \kappa\\ (identity R1, a medfit-side derivation); medfit
finds these terms **by value** (constant within clusters and an exact
affine function of \\\bar M_j\\, and so on), so grand-mean centering and
[`scale()`](https://rdrr.io/r/base/scale.html) work, and maps the raw
form to the within form with \\\hat\Sigma\\ transformed as \\J
\hat\Sigma J^\top\\.

| Effect | Formula | Accessor |
|----|----|----|
| NIE | \\a \\ b_B\\ | [`nie()`](https://data-wise.github.io/medfit/dev/reference/nie.md) |
| NDE | \\c'\\ | [`nde()`](https://data-wise.github.io/medfit/dev/reference/nde.md) |
| TE | \\a \\ b_B + c'\\ | [`te()`](https://data-wise.github.io/medfit/dev/reference/te.md) |
| Own-mediator (within) indirect | \\a \\ b_W\\ | [`decompose()`](https://data-wise.github.io/medfit/dev/reference/decompose.md) |
| Spillover (contextual) indirect | \\a (b_B - b_W)\\ | [`decompose()`](https://data-wise.github.io/medfit/dev/reference/decompose.md) |

### Indirect effect and the own/spillover split

**The NIE needs no weighting.** Changing \\X_j\\ shifts every member’s
mediator by \\a\\. The deviations \\M\_{ij} - \bar M_j\\ do not change
and \\\bar M_j\\ moves by \\a\\, so \\Y\\ moves by \\a \\ b_B\\ in every
cluster. This holds with a random slope on the within term, because
\\X\\ is constant within a cluster and \\\bar M_j\\ carries no slope
(medfit’s argument).

**The own/spillover split is an approximation.** Shifting only
individual \\i\\’s mediator by \\a\\ moves \\\bar M_j\\ by \\a / n_j\\,
so with the observed cluster mean the exact effects in a cluster of
\\n_j\\ members are

\\ \text{own} = a \Big\[ b_W + \frac{b_B - b_W}{n_j} \Big\], \qquad
\text{spillover} = a (b_B - b_W) \frac{n_j - 1}{n_j}, \\

which add to \\a \\ b_B\\ at every cluster size. Expanding the outcome
model in the members’ mediators gives the derivation: member \\i\\’s own
mediator enters once in the deviation and once in the mean, with
coefficient \\b_W + (b_B - b_W) / n_j\\, and each of the \\n_j - 1\\
peers’ enters only through the mean, with coefficient \\(b_B - b_W) /
n_j\\; every mediator moves by \\a\\.

medfit’s tests check the formulas against exact counterfactuals.
[`decompose()`](https://data-wise.github.io/medfit/dev/reference/decompose.md)
reports the large-cluster limits \\a \\ b_W\\ and \\a (b_B - b_W)\\,
labeled the cluster-average, large-cluster approximation. The own
estimate is off by \\a (b_B - b_W) / H\\ with equal cluster weights,
\\H\\ the harmonic mean cluster size, and
[`decompose()`](https://data-wise.github.io/medfit/dev/reference/decompose.md)
warns when that gap exceeds half the own effect’s standard error;
[`summary()`](https://rdrr.io/r/base/summary.html) always prints it.

Under the peer-mean model of Talloen et al. (2016, p. 364), whose
outcome equation has a coefficient \\b_p\\ on the member’s own mediator
and \\g\\ on the mean of the other members, a fixed cluster size \\N\\
gives \\b_W = b_p - g / (N - 1)\\ and \\b_B = b_p + g\\. The exact own
effect is then \\a \\ b_p\\, Talloen et al.’s own-mediator effect, while
the reported \\a \\ b_W\\ differs from it by \\a g / N\\ (not zero).

### Covariance and assumptions

**Covariance.** Given \\(X, M, C, W)\\ the outcome errors have mean zero
under the model and \\\hat a\\ depends only on \\(X, M, C, W)\\, so
\\\text{Cov}(\hat a, \hat b_B)\\ and \\\text{Cov}(\hat a, \hat c')\\ are
zero to first order, and `@vcov` is block-diagonal between the mediator
model and the outcome model (a simulation gate checks the
cross-replication correlation of \\\hat a\\ and \\\hat b_B\\). The
argument fails under upper-level mediator–outcome confounding, the same
condition that biases the NIE.

**What the estimands need.** In every row the models are linear with no
mediator-by-treatment or mediator-by-covariate products, \\X\\ is
randomized, and clusters are intact.

| Quantity | Also needs |
|----|----|
| Own \\a \\ b_W\\ | no unmeasured lower-level mediator–outcome confounding; unmeasured upper-level confounders are allowed if additive, **provided level-1 covariates are cluster-mean centered** |
| Spillover, NIE, NDE | also no unmeasured upper-level mediator–outcome confounding; under it the direct and contextual estimators are biased while their sum \\c' + a \kappa\\ is not |
| TE | nothing beyond randomization |
| The own/spillover split | a cross-world assumption across individuals in a cluster; no treatment-induced mediator–outcome confounding |
| All | interference only through the observed cluster mean, none between clusters; members missing from the analysis rows do not drive their peers’ outcomes (the observed cluster mean stands for the realized mean of every member; with a sample of each cluster it is a noisy stand-in and the contextual effect \\b_B - b_W\\ is biased toward zero, Lüdtke et al. 2008) |

[`print()`](https://rdrr.io/r/base/print.html) and
[`summary()`](https://rdrr.io/r/base/summary.html) print this table,
with the upper-level claim dropped when a level-1 covariate has no
cluster-mean companion.

### Estimation

**Estimation.** Pass the mediator model and the outcome model, both
fitted by [`lme4::lmer()`](https://rdrr.io/pkg/lme4/man/lmer.html) on
the same rows, to
[`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md),
or let `fit_mediation(engine = "lmer", cluster = )` build them: it drops
incomplete rows once, forms `<M>_cm` and `<M>_cwc` (and the same for
each level-1 covariate) on the remaining rows, and fits both models by
REML with a random cluster intercept. Standard errors are the
delta-method standard errors of the section below, from lme4’s
model-based covariance.

``` r
library(medfit)
```


    Attaching package: 'medfit'

    The following object is masked from 'package:stats':

        decompose

``` r
library(generics)
```


    Attaching package: 'generics'

    The following objects are masked from 'package:base':

        as.difftime, as.factor, as.ordered, intersect, is.element, setdiff,
        setequal, union

``` r
set.seed(2026)
J <- 40
n <- 10
cl <- rep(seq_len(J), each = n)
x_j <- sample(rep(0:1, length.out = J))
v <- rnorm(J, sd = 0.5)
u <- rnorm(J, sd = 0.5)
cdat <- data.frame(school = factor(cl), X = x_j[cl])
cdat$M <- 0.5 * cdat$X + v[cl] + rnorm(J * n)
mbar <- ave(cdat$M, cdat$school)
cdat$Y <- 0.2 * cdat$X + 0.3 * (cdat$M - mbar) + 0.6 * mbar + u[cl] + rnorm(J * n)

fit <- fit_mediation(
  Y ~ X + M, M ~ X, data = cdat, treatment = "X", mediator = "M",
  engine = "lmer", cluster = "school"
)
tidy(fit, type = "effects", conf_int = TRUE)
```

    # A tibble: 5 × 5
      term      estimate std_error conf_low conf_high
      <chr>        <dbl>     <dbl>    <dbl>     <dbl>
    1 nie         0.209     0.127  -0.0397      0.458
    2 nde         0.0772    0.227  -0.368       0.522
    3 te          0.287     0.241  -0.186       0.760
    4 own         0.103     0.0543 -0.00323     0.210
    5 spillover   0.106     0.0886 -0.0675      0.280

``` r
decompose(fit)
```

          own spillover       nie
    0.1032345 0.1061099 0.2093444
    attr(,"label")
    [1] "cluster-average, large-cluster approximation"

### Few clusters and Kenward–Roger

With few clusters the model-based standard errors can be too small.
[`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
warns when \\J \< 25\\ with model-based standard errors, and whatever
the standard error type when \\J \< 10\\.

`se_type = "kr"` replaces each model’s covariance by the Kenward–Roger
adjusted one
([`pbkrtest::vcovAdj()`](https://rdrr.io/pkg/pbkrtest/man/kr-vcovAdj.html),
REML fits only) and stores a Kenward–Roger denominator degrees of
freedom for each path; `confint(parm = "paths")` and
`tidy(conf_int = TRUE)` then give \\t\\ intervals for the paths, while
the intervals for the products (NIE, own, spillover, TE) stay normal.
The Kenward–Roger adjustment changes the standard errors very little
(ratios of 1.000 to 1.002 at \\J = 15\\); its value is the degrees of
freedom. The product intervals are the weak point at small \\J\\.

`bootstrap_mediation(cluster = )` needs no normal approximation for
them; no few-cluster threshold is established, and the published
evidence for resampling whole clusters is for treatment varying within
clusters with 30 or more clusters (Falk et al. 2024), not for this
design. The treatment’s effect on the mediator rests on \\J\\
cluster-level contrasts however many members each cluster has, so the
number of clusters, not of members, is the sample size for it.

``` r
fit_kr <- fit_mediation(
  Y ~ X + M, M ~ X, data = cdat, treatment = "X", mediator = "M",
  engine = "lmer", cluster = "school", se_type = "kr"
)
fit_kr@kr_df
```

            a   c_prime  b_within b_between
           38        37       359        37 

``` r
confint(fit_kr)
```

                     2.5 %    97.5 %
    a         -0.008940371 0.5529108
    b_within   0.283502528 0.4756161
    b_between  0.257098644 1.2822819
    c_prime   -0.382891954 0.5373482

### What is not supported

medfit does not support, in this design: treatment varying within
clusters (1-1-1), non-Gaussian outcomes or mediators,
treatment-by-mediator or covariate-by-mediator products, random slopes
on anything but the within-cluster mediator term, or individual-average
effects.

## Two-level mediation (1-1-1)

The effects and the delta method below are those of the extracted
object, whichever fit it came from. A fit from the sem engine
(`fit_sem(cluster = )`, `@source` `"native"`) has its own likelihood,
level-2 variance handling, unrestricted ICC, cluster-robust covariance
and tests, which are in [Methods and Formulas: the sem
engine](https://data-wise.github.io/medfit/dev/articles/methods-sem.html#twolevel-sem).

### Model and effects

Treatment, mediator and outcome are measured on level-1 units \\i\\ in
clusters \\j\\. In lavaan’s two-level parameterization each variable is
a within part (a unit’s deviation from its cluster) plus a between part
(a *latent* cluster mean), and the same three regressions hold at each
level \\\ell \in \\w, b\\\\:

\\ M = a\_\ell X + e_M, \qquad Y = b\_\ell M + c'\_\ell X + e_Y . \\

Slopes are fixed: they do not vary over clusters. Per level, with
\\\ell\\ the level,

\\ \text{NIE}\_\ell = a\_\ell b\_\ell, \qquad \text{NDE}\_\ell =
c'\_\ell, \qquad \text{TE}\_\ell = a\_\ell b\_\ell + c'\_\ell, \qquad
\text{PM}\_\ell = \text{NIE}\_\ell / \text{TE}\_\ell , \\

and the contrast is \\\text{NIE}\_w - \text{NIE}\_b\\. No cross-level
total effect or proportion mediated is defined. \\\text{PM}\_\ell\\ is
`NA`, with a warning, when \\\text{TE}\_\ell\\ is zero or
\\\|\text{TE}\_\ell\| \< \sqrt{\epsilon}\\\max(\|\text{NIE}\_\ell\|,
\|\text{NDE}\_\ell\|)\\ (\\\epsilon\\ machine precision): a total effect
that is only the rounding residue of two opposite-signed effects is not
a denominator.

### Delta method with the cross-level covariance

Let \\\hat\theta = (a_w, b_w, c'\_w, a_b, b_b, c'\_b)\\ and \\\hat V\\
the corresponding \\6 \times 6\\ sub-block of lavaan’s joint covariance
of the free parameters, read by free-parameter index (never by label).
The cross-level entries such as \\\text{Cov}(\hat a_w, \hat a_b)\\ are
carried, not set to zero. Each effect \\g(\theta)\\ has standard error
\\\sqrt{\nabla g^\top \hat V \nabla g}\\ with

| Term | Gradient over \\(a_w, b_w, c'\_w, a_b, b_b, c'\_b)\\ |
|----|----|
| \\\text{NIE}\_w\\ | \\(b_w, a_w, 0, 0, 0, 0)\\ |
| \\\text{NIE}\_b\\ | \\(0, 0, 0, b_b, a_b, 0)\\ |
| contrast | \\(b_w, a_w, 0, -b_b, -a_b, 0)\\ |
| \\\text{NDE}\_\ell\\ | a unit vector on \\c'\_\ell\\ |
| \\\text{TE}\_\ell\\ | the \\\text{NIE}\_\ell\\ gradient plus that unit vector |
| \\\text{PM}\_\ell\\ | \\(\text{TE}\_\ell \nabla \text{NIE}\_\ell - \text{NIE}\_\ell \nabla \text{TE}\_\ell) / \text{TE}\_\ell^2\\ (quotient rule) |

Intervals are Wald (normal); there is no small-sample correction. A path
pair equated across levels (a shared label, an `==` constraint, or an
algebraic equality found numerically) repeats a row and column of \\\hat
V\\ (correlation 1). With only \\a\\ or only \\b\\ equated the contrast
gradient above still applies, with the repeated rows carrying the
cross-level covariance, and the contrast and its SE are reported. When
both \\a\\ and \\b\\ are equated the contrast is zero by constraint and
is reported `NA`. The numeric detector flags a pair when
\\\|\hat\theta_w - \hat\theta_b\| \le 10^{-5}\max(1, \|\hat\theta_w\|,
\|\hat\theta_b\|)\\ and \\\operatorname{Var}(\hat\theta_w -
\hat\theta_b) \le 10^{-6}(V\_{ww} + V\_{bb})\\, never from the
correlation alone.

### Bootstrap

[`twolevel_statistic()`](https://data-wise.github.io/medfit/dev/reference/twolevel_statistic.md)
gives
[`bootstrap_mediation()`](https://data-wise.github.io/medfit/dev/reference/bootstrap_mediation.md)
the scalar \\g(\theta)\\ of the effect above. The parametric route draws
\\\theta^{\*} \sim N(\hat\theta, \hat V)\\, so the cross-level
covariance is part of every draw. The cluster route resamples whole
clusters with replacement and refits the fit’s own model on each
resample, a cluster drawn twice counting as two clusters. Refits that
are inadmissible are kept, as the point estimate keeps its own; a refit
that fails or leaves the between level unidentified is excluded and
counted. Because boundary refits give the between effects and the
contrast heavy tails, report the percentile interval; the plain standard
deviation of the draws is not a standard error for them.

### Several parallel mediators (experimental)

With mediators \\M_1, \dots, M_k\\ (\\k \ge 2\\), none regressed on
another, each level \\\ell\\ has

\\ M_j = a\_{j\ell} X + e\_{M_j}, \qquad Y = \sum_j b\_{j\ell} M_j +
c'\_\ell X + e_Y , \\

and `TwoLevelParallelMediationData` reports, per level, the specific
indirect effects \\\text{NIE}\_{j\ell} = a\_{j\ell} b\_{j\ell}\\, the
total \\\text{NIE}\_\ell = \sum_j a\_{j\ell} b\_{j\ell}\\, and
\\\text{NDE}\_\ell\\, \\\text{TE}\_\ell = \text{NIE}\_\ell + c'\_\ell\\
and \\\text{PM}\_\ell = \text{NIE}\_\ell / \text{TE}\_\ell\\ as above,
with the total NIE in place of \\a\_\ell b\_\ell\\. The contrasts are
within minus between: \\\text{NIE}\_{jw} - \text{NIE}\_{jb}\\ for each
mediator and \\\text{NIE}\_w - \text{NIE}\_b\\ for the total. They are
descriptive, as for one mediator. Residual covariances among the
mediators enter no effect.

\\\hat V\\ is the \\2(2k + 1)\\-square sub-block of lavaan’s joint
covariance over the within then the between \\(a_1, \dots, a_k, b_1,
\dots, b_k, c')\\, so the covariances across mediators and across levels
are both carried. The gradient of \\\text{NIE}\_{j\ell}\\ is
\\b\_{j\ell}\\ on \\a\_{j\ell}\\, \\a\_{j\ell}\\ on \\b\_{j\ell}\\ and
zero elsewhere; the total’s is the sum of the specific gradients at that
level; a contrast’s is the within gradient minus the between gradient;
\\\text{TE}\_\ell\\ and \\\text{PM}\_\ell\\ follow from the total as in
the table above. A mediator’s contrast is `NA` when both its \\a_j\\ and
its \\b_j\\ are equated across levels (found as for one mediator); the
total contrast is `NA` only when every mediator’s contrast is, because
otherwise it is an estimate.

### Caveats

- **Fixed versus random slopes.** With random slopes the average
  indirect effect is \\ab + \sigma\_{ab}\\, where \\\sigma\_{ab}\\ is
  the covariance of the cluster-specific \\a_j\\ and \\b_j\\ (Kenny et
  al., 2003; Bauer et al., 2006). The fixed-slope \\ab\\ equals it only
  when \\\sigma\_{ab} = 0\\.
- **Latent versus manifest cluster means.** The between effects use
  latent cluster means (Lüdtke et al., 2008). Observed cluster means are
  a different model with a different causal story (Preacher et al.,
  2010); medfit does not offer it.
- **The contrast is descriptive.** No source supports \\\text{NIE}\_w -
  \text{NIE}\_b\\ as a named test; its standard error is a delta-method
  standard error, not a test of equal indirect effects. That test is
  [`twolevel_equal_indirect()`](https://data-wise.github.io/medfit/dev/reference/twolevel_equal_indirect.md),
  a likelihood-ratio test of \\a_w b_w = a_b b_b\\.
- **Few clusters.** No source gives a cluster count below which the
  estimates or the between standard errors can be trusted. The warning
  below 50 clusters is a judgment, and the threshold is an option.
- **`fixed.x = TRUE`.** The between standard errors are conditional on
  the sample between-level moments of the treatment.
- **Identification.** The between slopes need between variance in the
  treatment and the mediator. The adapter treats an ICC below 0.01 as
  unidentified (a within-only result) and warns between 0.01 and 0.05;
  both cutoffs are judgments. The ICC is the unrestricted (h1) one, the
  between variance over the total in the saturated two-level model, not
  the ratio the fitted model implies.

### What is not supported

Random slopes, latent or non-Gaussian variables, serial mediators,
product terms, standardized effects, three-level and multigroup fits,
and manifest cluster means.

## Covariance of the estimates

Every effect’s standard error comes from \\\hat\Sigma\\ (`@vcov`), whose
rows are named by the model coefficients and by path aliases (`a`, `b`,
`c_prime`, `d1`, `a1`, `b2`, `theta3`, …).

**lm/glm engines.** Each equation’s block is its model’s
[`vcov()`](https://rdrr.io/r/stats/vcov.html) (or, with
`fit_mediation(se_type = "sandwich")`, the HC3 sandwich estimator of
`sandwich::vcovHC(type = "HC3")`, recommended with inverse-probability
`weights`; medfit computes it from the QR decomposition of the fit,
which keeps more digits when covariates are nearly dependent). For
ordinary least squares fits of several equations to the same rows, the
covariance between two equations’ coefficients is

\\ \operatorname{Cov}(\hat\beta_e, \hat\beta_f) = \hat\sigma\_{ef}\\
(X_e^\top X_e)^{-1} X_e^\top X_f\\ (X_f^\top X_f)^{-1}, \\

where \\\hat\sigma\_{ef}\\ is the residual cross-product over a divisor.
The block is exactly zero when one equation’s residual lies in the
other’s column space, which holds when the later equation contains every
regressor of the earlier one. So for simple mediation, serial chains and
the four-way model with shared covariates, the cross-equation blocks are
zero and a block-diagonal \\\hat\Sigma\\ is exact.

- `SerialMediationData`, `MediationData` and `InteractionMediationData`
  from lm/glm store a block-diagonal \\\hat\Sigma\\.
- `ParallelMediationData` from lm/glm also has the blocks between the
  mediator equations, so \\\operatorname{Cov}(a_j, a_l)\\ is not zero
  when the mediators’ errors are correlated; see below. The blocks
  between a mediator equation and the outcome equation are zero.
- `JointMediationData` stores the full stacked covariance above, with
  \\\hat\sigma\_{ef}\\ divided by \\\sqrt{(n - p_e)(n - p_f)}\\ so each
  diagonal block equals its model’s
  [`vcov()`](https://rdrr.io/r/stats/vcov.html). Only parallel mediator
  pairs have non-zero cross-blocks. It refuses a non-default `vcov_fun`,
  because the formula assumes OLS. It records the pairs as estimated; a
  stated zero or number stops.

### Parallel mediators: residual covariance

Mediator equation \\j\\ has design matrix \\D_j\\, residuals \\e_j\\,
\\p_j\\ estimated coefficients and residual projection \\P_j = I - D_j
(D_j^\top D_j)^{-1} D_j^\top\\. For each pair of mediators,

\\ S\_{j l} = \frac{e_j^\top e_l}{\operatorname{tr}(P_j P_l)}, \qquad
\operatorname{Cov}(\hat\beta_j, \hat\beta_l) = S\_{j l}\\ (D_j^\top
D_j)^{-1} D_j^\top D_l\\ (D_l^\top D_l)^{-1} . \\

When the two designs span the same space, \\\operatorname{tr}(P_j P_l) =
n - p\\, and the block equals the one between the two mediators in
`vcov(lm(cbind(M1, M2) ~ X + C))`. When they differ, \\\sqrt{(n -
p_j)(n - p_l)}\\ is too large a divisor when cases are few, so the
covariance would come out too small. medfit does not use it here.

The record holds two correlations. The one that `@vcov` uses divides the
estimated covariance by the two residual standard deviations:

\\ r\_{\text{used}} = \frac{S\_{j l}}{s_j s_l}, \qquad
r\_{\text{sample}} = \frac{e_j^\top e_l}{\sqrt{e_j^\top e_j \\ e_l^\top
e_l}} . \\

With few cases and different designs, the pairwise correlations need not
form a correlation matrix; then medfit sets the negative eigenvalues to
0 and the diagonal to 1.

With `residual_cov = "auto"` (the default) a pair is not stated and is
estimated; `M1 ~~ 0*M2` states that it is zero. Model syntax of lavaan
and
[`fit_sem()`](https://data-wise.github.io/medfit/dev/articles/model-sem-multi.md)
reads a pair differently, see
[below](#residual-covariances-in-fitted-sems). medfit 0.31.0 and earlier
used 0 for separately fitted equations.

The covariance is not computed, and a pair that is not stated is set to
0 with a warning, when

- a mediator model is not an ordinary linear regression
  ([`lm()`](https://rdrr.io/r/stats/lm.html), or
  [`glm()`](https://rdrr.io/r/stats/glm.html) with the Gaussian family
  and the identity link), has weights that differ or a fixed dispersion,
  has no residual degrees of freedom, or was stored without its data or
  QR decomposition;
- the standard errors come from `se_type = "sandwich"` or your own
  `vcov_fun`;
- the models cannot be shown to have the same rows in the same order
  (the outcome model must have more than half of the mediator rows);
- the two models have less than one residual degree of freedom in
  common.

Limits:

- The formula takes the residual covariance to be the same at every
  value of the treatment. If it differs between groups of unequal size,
  above all with a change of sign, the estimate can be worse than 0.
- The row check compares the values the models share. A different order
  among rows that the outcome model lacks, or in an outcome model fitted
  to the same reordered rows, cannot be seen.
- A standard error that is right does not by itself support a causal
  reading of the effects.

**lavaan engine.** A single
[`sem()`](https://rdrr.io/pkg/lavaan/man/sem.html) fit estimates all
equations jointly, so \\\hat\Sigma\\ carries every covariance of the
model as written. A mediator residual covariance that the model leaves
out is fixed at 0. For the same data its intervals can differ from the
lm/glm ones.

### Residual covariances in fitted SEMs

For a lavaan or sem engine fit medfit computes no covariance of its own:
\\\hat\Sigma\\ is that of the fit. It reads from the model what each
pair of mediators has, records it in `residual_cov`, and warns about a 0
that the text does not state.

The residual of mediator \\j\\ is its own disturbance plus the
disturbances of the unmeasured latent variables that act on it. Let
\\A\\ hold the paths and loadings from these latent variables to each
other and to the mediators, and \\S\\ the variances and covariances of
all these disturbances. The covariance of a pair is its entry of

\\ G S G^\top, \qquad G = (I - A)^{-1} . \\

Without such latent variables this is the value of the line `M1 ~~ M2`.
Predictors of a mediator do not enter, and neither do predictors of a
latent cause. A latent variable counts as a predictor, not as a cause,
when it is measured elsewhere: by two indicators other than the
mediators and the outcome, or by one whose own residual variance is not
free. A loading that is held at 0, or by a nonlinear constraint, does
not count.

The entry is a sum of products of parameters. The status of a pair
follows from the parameters that are in it, never from the size of an
estimate or a standard error, so the units of the variables do not
matter:

| Status | When |
|----|----|
| `estimated` | the model does not hold at least one of these parameters |
| `zero` | the model holds all of them, or there are none, and the covariance is 0 |
| `fixed` | the model holds all of them, and the covariance is another number |

The model holds a parameter at a number that is written in it, by two
equal bounds, by linear equality constraints that leave it one value, or
by a nonlinear equality constraint in which it is the only free
parameter. An inequality or a bound on one side holds nothing, also when
it is active. The number is the written one or, for linear constraints
and equal bounds, the one that they state. Only for a nonlinear
constraint is it the solver’s; a covariance below \\10^{-5}\\ times the
product of the two residual standard deviations then counts as 0.

Limits:

- A covariance that is constant only because free parameters cancel or
  are tied reads `estimated`, without a warning: `v + r == 0.5`,
  `r/sqrt(v1*v2) == 0` or `a*r == 0` for a line `M1 ~~ r*M2`. The
  statement `M1 ~~ 0*M2` is then refused; write that line in the model
  instead.
- A nonlinear constraint on one free parameter counts as holding it even
  if the constraint is always true (`r^2 == r*r`) or has several
  solutions.
- medfit does not read a constraint with a parameter inside
  [`abs()`](https://rdrr.io/r/base/MathFun.html),
  [`min()`](https://rdrr.io/r/base/Extremes.html) or
  [`max()`](https://rdrr.io/r/base/Extremes.html), such as
  `abs(b) == 0.25`. Its parameters count as not held, so the pair can
  read `estimated`; on a loading, `abs(b) == 0` can give a false `zero`
  with the warning. Write the number instead. With only numbers inside,
  as in `b == abs(-0.25)`, the constraint is read.
- Coefficients of linear constraints that agree to about 12 digits count
  as equal, and terms below \\10^{-12}\\ of the others as 0. Products of
  small coefficients in a chain of constraints count too: with
  `c == 0.000001*b` and `a == b + 0.000001*c`, the difference of `a` and
  `b` counts as 0.
- lavaan can leave a linear constraint or equal bounds unmet when the
  variables have very large or very small units. The status is then
  still that of the model as written, and the covariance uses the stated
  number, while the estimates and \\\hat\Sigma\\ belong to the fit. If
  the covariance of the pair in the fit differs by more than \\10^{-3}\\
  times the product of its two residual standard deviations, or a
  residual variance by more than \\10^{-3}\\ of itself, the record has
  no correlation, and its `reason` says that the fit does not meet a
  constraint. Write the number in the model instead.
- For ordered mediators in lavaan, `sample_correlation` is that of the
  residuals of the underlying responses. It is `NA` in every fit with an
  ordered variable and `parameterization = "theta"`, where the paths of
  ordered variables are in other units than lavaan’s sample moments.
- Two-level fits give the warning for each level but have no record.

### Residual variances in fitted SEMs

The residual variances and covariances of a single-level lavaan or sem
engine fit are parameters of the model. Those that the model estimates
have an entry in \\\hat\theta\\ and a row in \\\hat\Sigma\\, with a few
exceptions. The property `residual_params` gives the position of each,
so that paths and variances can be drawn together,

\\ \theta_k^{\*} \sim N(\hat\theta_k, \hat\Sigma\_{kk}), \\

with \\k\\ the positions of the parameters that are needed.
\\\hat\Sigma\_{kk}\\ can be singular: two variances can share a
position, and a parameter that the model holds usually has variance 0.
The meaning of each column, the rules for reading it and the exceptions
are in
[`?extract_mediation`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md),
section “Where the residual variances are”.

Let \\\psi\_{j l}\\ be the residual covariance of variables \\j\\ and
\\l\\ in the fit, and \\v_j\\ the variance of variable \\j\\.

- **On a bound.** The status is `bound` when an estimate is at a
  one-sided bound \\c\\ up to the precision of the solvers,
  \\\|\hat\psi\_{j l} - c\| \le 10^{-5} \max(\|\hat\psi\_{j l}\|,
  \sqrt{v_j v_l})\\. For this test \\v_j\\ is 1 in a lavaan fit with
  `correlation = TRUE`.
- **Standardized extracts.** The value of a variance is \\\psi\_{j j} /
  v_j\\, but that of a pair is the residual correlation \\\psi\_{j l} /
  \sqrt{\psi\_{j j} \psi\_{l l}}\\, as in lavaan. Multiply it by the
  square root of the product of the two standardized variances,
  \\\sqrt{(\psi\_{j j} / v_j)(\psi\_{l l} / v_l)}\\, to get the
  covariance in standardized units, \\\psi\_{j l} / \sqrt{v_j v_l}\\.
- **The number of the fit.** `value` is always that of the fit. For a
  pair that the model holds at a number, `residual_cov` has the number
  that the model states. The two differ where the fit does not meet a
  constraint (see the limits above).
- **Own part only.** With unmeasured latent causes, `value` is the
  variable’s own part, the entry of \\S\\ above, and not the whole
  covariance \\G S G^\top\\.

## Delta-method standard errors

For an effect \\g(\theta)\\, the delta-method variance is \\\nabla
g^\top \hat\Sigma \\ \nabla g\\, evaluated at \\\hat\theta\\. medfit
uses one gradient builder per class, shared by
`confint(parm = "effects")`,
[`tidy()`](https://generics.r-lib.org/reference/tidy.html) and
[`summary()`](https://rdrr.io/r/base/summary.html), so they agree
exactly. The gradients are analytic:

| Class | Effect | Non-zero partial derivatives |
|----|----|----|
| Simple | NIE \\= ab\\ | \\\partial/\partial a = b\\, \\\partial/\partial b = a\\ |
| Serial | NIE \\= a \prod d_j \\ b\\ | each factor: the product of the others |
| Serial | TE \\= \[(I - B)^{-1}\]\_{Y,X}\\ | on each path \\f \to t\\: \\\[(I - B)^{-1}\]\_{Y,t} \\ \[(I - B)^{-1}\]\_{f,X}\\, the sum of the path products through it with it removed; the total NIE drops \\c'\\ |
| Parallel | NIE \\= \sum a_j b_j\\ | \\\partial/\partial a_j = b_j\\, \\\partial/\partial b_j = a_j\\ |
| all three | NDE \\= c'\\ | \\1\\ on \\c'\\ |
| Simple, parallel | TE | the sum of the NIE and NDE gradients |
| Four-way | CDE, INT_(ref), INT_(med), PIE | in \\\theta_1, \theta_2, \theta_3, \beta_0, \beta_1\\ and the covariate coefficients (weighted by \\\bar c\\) |
| Joint | NIE | \\\lambda_j\\ on \\\beta\_{1j}\\, \\\lambda_i \beta^\*\_{1j}\\ on \\d\_{ij}\\, \\\beta^\*\_{1i}\\ on \\\theta\_{2i}\\ and \\\theta\_{3i}\\ |
| Joint | NDE | \\1\\ on \\\theta_1\\, \\\mu^\*\_{0i}\\ on \\\theta\_{3i}\\, \\\kappa_j\\ on \\\beta\_{0j}\\, \\\kappa_j \bar c\\ on \\\gamma_j\\, \\\kappa_i \mu^\*\_{0j}\\ on \\d\_{ij}\\ |
| Cluster | NIE \\= a b_B\\ | \\\partial/\partial a = b_B\\, \\\partial/\partial b_B = a\\ |
| Cluster | own \\= a b_W\\ | \\\partial/\partial a = b_W\\, \\\partial/\partial b_W = a\\ |
| Cluster | spillover \\= a (b_B - b_W)\\ | \\b_B - b_W\\ on \\a\\, \\a\\ on \\b_B\\, \\-a\\ on \\b_W\\ |
| Cluster | NDE, TE | \\1\\ on \\c'\\; TE adds the NIE gradient |

For the joint effects the chain rule through the propagated terms is
carried by backward recursions, \\\lambda_j = (\theta\_{2j} +
\theta\_{3j}) + \sum\_{i\>j} d\_{ij} \lambda_i\\ and \\\kappa_j =
\theta\_{3j} + \sum\_{i\>j} d\_{ij} \kappa_i\\.

The covariate means \\\bar c\\ are treated as fixed, so standard errors
that involve them (the four-way INT_(ref) and the joint NDE) are
conditional on the observed covariates; they omit the sampling variance
of the estimated mean (the derivative of INT_(ref) with respect to
\\\bar c\\ is \\\theta_3\gamma\\), so they can understate the
uncertainty of a population-average effect.
`options(medfit.covariate_mean_variance = TRUE)` adds the omitted
variance, \\(\theta_3\gamma)^2 \operatorname{Var}(c)/n\\, to INT_(ref),
the NDE and the TE. With an offset \\o\\ in the mediator model, the
variance is that of \\\theta_3(\gamma c + o)\\. The option covers the
four-way effects of one mediator, not the joint effects. It does not
change the draws of the parametric bootstrap, which hold the covariate
means fixed.

**Intervals.** [`confint()`](https://rdrr.io/r/stats/confint.html) and
`tidy(conf_int = TRUE)` report normal intervals, \\\hat g \pm
z\_{1-\alpha/2}\\ \widehat{\text{SE}}\\. The sampling distribution of a
product of coefficients is skewed, so these can be inaccurate for
indirect effects; [`confint()`](https://rdrr.io/r/stats/confint.html)
warns about this for effects,
[`tidy()`](https://generics.r-lib.org/reference/tidy.html) stays silent.
Prefer a bootstrap for inference on an indirect effect.

## Bootstrap

[`bootstrap_mediation()`](https://data-wise.github.io/medfit/dev/reference/bootstrap_mediation.md)
has three methods, each returning a `BootstrapResult` with the point
estimate and a **percentile** interval (the \\\alpha/2\\ and \\1 -
\alpha/2\\ quantiles of the bootstrap distribution).

- **Parametric**: draws \\\theta^{\*(r)} \sim N(\hat\theta,
  \hat\Sigma)\\, \\r = 1, \dots, R\\ (`n_boot`), and applies
  `statistic_fn` to each named draw. Fast; it assumes the estimates are
  approximately normal and inherits \\\hat\Sigma\\ (including its block
  structure).
- **Nonparametric**: resamples rows with replacement, refits the models,
  and recomputes the statistic. Slower; it needs no normality assumption
  and captures every covariance, including the covariate means.
- **Plugin**: evaluates the statistic at \\\hat\theta\\ only, with no
  interval.
- **Cluster** (`method = "nonparametric"` with `cluster =`): resamples
  whole clusters with replacement and gives each draw a fresh cluster id
  before the refit, so a cluster drawn twice is refit as two clusters,
  not one larger one. A refit that is singular or warns about
  convergence counts as a failure, is excluded, and is counted in the
  warning.

`statistic_fn` receives the named `@estimates` vector. For the simple,
serial and parallel classes the aliases suffice (for example
`function(theta) theta[["a"]] * theta[["b"]]`). The joint NDE also needs
the intercept and covariate rows and \\\bar c\\; use
[`joint_effects()`](https://data-wise.github.io/medfit/dev/reference/joint_effects.md)
as the statistic:

``` r
bootstrap_mediation(
  function(theta) joint_effects(fit, theta)[["nie"]],
  method = "parametric", mediation_data = fit, n_boot = 2000
)
```

## Fitting engines

`fit_mediation(engine = "glm")` fits the mediator and outcome models
with [`glm()`](https://rdrr.io/r/stats/glm.html) and passes them to
[`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md),
so every formula above applies. `engine = "regmedint"` delegates to
[`regmedint::regmedint()`](https://rdrr.io/pkg/regmedint/man/regmedint.html),
a closed-form regression-based implementation, and maps its point
estimates and its own delta-method covariance of the effects onto
`MediationData` or `InteractionMediationData`. The adapter requires a
linear mediator model and a unit treatment contrast; see
[`?fit_mediation`](https://data-wise.github.io/medfit/dev/reference/fit_mediation.md).
For a non-Gaussian outcome model the components are on that model’s link
scale, as regmedint reports them.

`engine = "lmer"` fits the two linear mixed models of the cluster design
above (REML, random cluster intercepts, the mediator and level-1
covariates split into within-cluster deviation and cluster mean) and
passes them to
[`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md);
it returns a `ClusterMediationData`. `engine = "sem"` fits model syntax
with the engine described in the next section and on its own page, then
extracts the mediation structure through the same workers as the lavaan
route.

## The sem engine

The formulas of the sem engine
([`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md),
`fit_mediation(engine = "sem")`): the likelihood, bounded FIML, the mean
structure, products, standard errors, the ML-family scaled tests,
constraints, starts, MBCO,
[`anova()`](https://rdrr.io/r/stats/anova.html) and the two-level model,
are in [Methods and Formulas: the sem
engine](https://data-wise.github.io/medfit/dev/articles/methods-sem.md).

**Next:** See the formulas of the sem engine: [Methods and Formulas: the
sem
engine](https://data-wise.github.io/medfit/dev/articles/methods-sem.md)

## References

Bauer, D. J., Preacher, K. J., & Gil, K. M. (2006). Conceptualizing and
testing random indirect effects and moderated mediation in multilevel
models. *Psychological Methods*, 11(2), 142–163.
<https://doi.org/10.1037/1082-989X.11.2.142>

Falk, C. F., Vogel, T. A., Hammami, S., & Miočević, M. (2024).
Multilevel mediation analysis in R: A comparison of bootstrap and
Bayesian approaches. *Behavior Research Methods*, 56(2), 750–764.
<https://doi.org/10.3758/s13428-023-02079-4>

Kenny, D. A., Korchmaros, J. D., & Bolger, N. (2003). Lower level
mediation in multilevel models. *Psychological Methods*, 8(2), 115–128.
<https://doi.org/10.1037/1082-989X.8.2.115>

Lüdtke, O., Marsh, H. W., Robitzsch, A., Trautwein, U., Asparouhov, T.,
& Muthén, B. (2008). The multilevel latent covariate model: A new, more
reliable approach to group-level effects in contextual studies.
*Psychological Methods*, 13(3), 203–229.
<https://doi.org/10.1037/a0012869>

Preacher, K. J., Zyphur, M. J., & Zhang, Z. (2010). A general multilevel
SEM framework for assessing multilevel mediation. *Psychological
Methods*, 15(3), 209–233. <https://doi.org/10.1037/a0020141>

Talloen, W., Moerkerke, B., Loeys, T., De Naeghel, J., Van Keer, H., &
Vansteelandt, S. (2016). Estimation of indirect effects in the presence
of unmeasured confounding for the mediator–outcome relationship in a
multilevel 2-1-1 mediation model. *Journal of Educational and Behavioral
Statistics*, 41(4), 359–391. <https://doi.org/10.3102/1076998616636855>

VanderWeele, T. J. (2010). Direct and indirect effects for
neighborhood-based clustered and longitudinal data. *Sociological
Methods & Research*, 38(4), 515–544.
<https://doi.org/10.1177/0049124110366236>

VanderWeele, T. J. (2014). A unification of mediation and interaction: A
4-way decomposition. *Epidemiology*, 25(5), 749–761.

VanderWeele, T. J., & Vansteelandt, S. (2014). Mediation analysis with
multiple mediators. *Epidemiologic Methods*, 2(1), 95–115.
<https://doi.org/10.1515/em-2012-0010>
