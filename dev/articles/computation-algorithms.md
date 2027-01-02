# How medfit computes estimates and uncertainty

This page follows the implementation in `R/effect-se.R`,
`R/bootstrap.R`, `R/sem-ml.R`, `R/sem-optim.R`, `R/sem-constraints.R`,
`R/sem-anova.R`, and `R/sem-mbco.R`. The [Methods and
Formulas](https://data-wise.github.io/medfit/dev/articles/methods.md)
article defines the mediation effects; here the focus is how the
computer obtains their estimates.

> **At a glance**
>
> **Use this when:** you want to know how medfit computes a standard
> error, a bootstrap draw or a sem engine fit, for example to check or
> reproduce a number.  
> **You get:** the algorithm behind each estimate, with the source file
> that implements it.  
> **Reading time:** 7 min

## Delta-method standard errors

Let \\\hat\theta\\ be a vector of fitted path parameters, \\V\\ its
estimated covariance matrix, and \\h(\theta)\\ an effect such as the
simple indirect effect \\h(a,b)=ab\\. The gradient \\g\\ lists how much
the effect changes for a small change in each parameter. For \\ab\\,
\\g=(b,a)^\mathsf{T}\\ in \\(a,b)\\ order. A first-order approximation
gives

\\ \operatorname{SE}\\h(\hat\theta)\\ \approx \sqrt{g^\mathsf{T} V g}.
\\

`R/effect-se.R` builds named gradients for each mediation data class and
matches them to named rows of `@vcov`;
[`tidy()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
and [`confint()`](https://rdrr.io/r/stats/confint.html) use the same
builder. This includes covariance between paths, not just their separate
variances. For four-way effects, an opt-in adds the sampling variance of
an estimated covariate mean to INTref, NDE, and TE. A missing covariance
alias is reported rather than guessed.

``` r

fit_m <- lm(mediator1 ~ treatment + covariate1, mediation_demo)
fit_y <- lm(outcome ~ treatment + mediator1 + covariate1, mediation_demo)
mediation <- extract_mediation(fit_m, model_y = fit_y,
                               treatment = "treatment", mediator = "mediator1")
generics::tidy(mediation)
```

## Three bootstrap algorithms

Let \\B\\ be the number of replicates, \\D\\ the observed data, \\T\\ a
statistic function, \\\hat\theta\\ the fitted parameter vector, and
\\V\\ its covariance. All three methods return an estimate; the first
two also return percentile intervals from the replicate statistics.
`plugin` computes only \\T(\hat\theta)\\.

``` text
parametric:    let s be the standard errors and R the correlation matrix of V
               draw B vectors z from Normal(0, R); set theta* = theta-hat + s * z
               evaluate T(theta*) for each vector
nonparametric: draw B row-index vectors, each of length n, with replacement
               for each vector, form D*, refit inside T(D*)
cluster:       draw B vectors of J cluster IDs, each of length J
               stack whole selected clusters, assigning a fresh ID per draw
               refit inside T(D*); discard failed or flagged refits
```

Here \\n\\ is the row count and \\J\\ is the number of distinct
clusters. The parametric method assumes an approximately normal
parameter distribution. Its draws have the distribution
Normal(theta-hat, V); drawing on the scale of the standard errors keeps
small variances from being lost in rounding next to very large ones. The
row method refits and therefore can capture features the
parameter-normal approximation misses. The cluster method preserves
within-cluster rows and keeps repeated draws separate. The resamples and
parametric vectors are drawn in the parent process before
[`parallel::mclapply()`](https://rdrr.io/r/parallel/mclapply.html) on
Unix; Windows uses a sequential fallback. A fixed `seed` gives the same
resamples for any `ncores` and sequential runs. Each task of the
parametric, nonparametric and cluster methods then runs under its own
seed, also drawn in the parent after the resamples or parametric
vectors, so a `statistic_fn` that draws random numbers gives the same
replicates for any `ncores` too; only last-digit differences from
threaded numerical libraries are outside that guarantee. Pre-drawn row
indices require roughly \\4nB\\ bytes. See `R/bootstrap.R`.

``` r

library(medfit)
```


    Attaching package: 'medfit'

    The following object is masked from 'package:stats':

        decompose

``` r

boot <- bootstrap_mediation(function(d) mean(d$mediator1),
                            method = "nonparametric", data = mediation_demo,
                            n_boot = 50, seed = 7)
c(estimate = boot@estimate, lower = boot@ci_lower, upper = boot@ci_upper)
```

     estimate     lower     upper
    0.3843265 0.2490474 0.4707103 

## The sem engine: from a model to a discrepancy

The sem engine translates syntax into RAM matrices. Let \\A\\ contain
directed paths, \\S_R\\ contain model variances and covariances, \\I\\
be the identity matrix, and \\F\\ select observed variables. The implied
covariance is

\\ \Sigma(\theta) = F(I-A)^{-1}S_R(I-A)^{-\mathsf T}F^\mathsf T, \\

where \\\theta\\ is the vector of free model parameters. Let \\S\\ be
the observed covariance computed with divisor \\n\\, and \\p\\ the
number of observed variables. The engine minimizes the ML discrepancy

\\ Q(\theta)=\log\|\Sigma(\theta)\|+
\operatorname{tr}\\S\Sigma(\theta)^{-1}\\-\log\|S\|-p. \\

With a mean structure, let \\\bar x\\ be the observed mean, \\m\\ the
RAM intercepts, and \\\mu(\theta)=F(I-A)^{-1}m\\. The engine adds
\\(\bar x-\mu)^\mathsf T\Sigma^{-1}(\bar x-\mu)\\ to \\Q\\. It evaluates
intercepts in mean-centered coordinates for numerical stability, mapping
the answer back to the model’s parameterization. An unusable implied
covariance gets a finite penalty, allowing the optimizer to step back.
For nested models on the same data,
[`anova()`](https://rdrr.io/r/stats/anova.html) uses \\n(Q\_{\rm
restricted}-Q\_{\rm full})\\ as its likelihood-ratio statistic; it
checks nesting and marks boundary p-values in `attr(result, "p_valid")`.

``` r

fit <- fit_sem(paste("mediator1 ~ a*treatment",
                     "outcome ~ b*mediator1 + cp*treatment", sep = "\n"),
               mediation_demo)
c(discrepancy = fit@f, n = fit@n_obs)
```

## Constraints, acceptance, and starts

For a linear constraint \\c(\theta)=a^\mathsf T\theta+b\\, the code
scales \\a\\ to unit length. If \\u\\ contains each parameter’s natural
unit, the solver works in \\x=\theta/u\\ coordinates. SLSQP receives
analytic objective gradients, constant Jacobians for linear rows, and
recomputed numerical Jacobians for nonlinear rows. Dependent equality
rows and inequalities implied by them can be removed from the solver
input, but the acceptance gate checks **all** original rows.

A solver success code is only the first check. The gate accepts statuses
1, 3, or 4, checks every constraint’s residual in natural units (at most
\\10^{-6}\\), and checks the objective on directions that preserve
active constraints and bounds. Call an orthonormal basis for those
directions \\Z\\, the gradient in solver units \\g_x\\, and the relevant
Hessian of the Lagrangian \\H_L\\. The reduced gradient is
\\g_r=Z^\mathsf T g_x\\ and reduced Hessian is \\H_r=Z^\mathsf T H_L
Z\\. The Newton decrement \\\sqrt{g_r^\mathsf T H_r^{-1}g_r}\\ must be
at most \\10^{-3}\\. After dividing each Hessian row and column by the
square root of its diagonal entry, the smallest eigenvalue must be at
least \\10^{-4}\\. This catches a stationary but nearly flat or
wrong-curvature point. The gate checks active-bound multiplier signs and
rejects a wrong-sign bound; the active-inequality multiplier-sign check
warns without rejecting. These thresholds and verdicts are in
`R/sem-optim.R` and `R/sem-constraints.R`.

An accepted nonlinear fit can receive a Newton polish: short steps solve
the active-set Karush–Kuhn–Tucker equations using \\H_L\\. A polished
point is kept only if the objective improves and it passes the gate
again; a restoration from a roundoff-limited stall is held to a cap on
the objective’s rise instead (the Methods and Formulas article derives
it). With nonlinear constraints, the engine tries all starts and keeps
the accepted point with the smallest discrepancy. The existing
`optimum$certified` flag records that a feasible reference solution was
retained; it is not a new proof that the reference is globally optimal.
Otherwise the `optimum` diagnostic reports whether starts agreed,
disagreed, or only one was accepted. A fit with only linear rows stops
after the first accepted start. More starts improve the search, but
agreement among starts alone is not a proof of a global optimum.

``` r

model <- paste("mediator1 ~ a*treatment",
               "outcome ~ b*mediator1 + cp*treatment", "cp == a*b", sep = "\n")
fit <- fit_sem(model, mediation_demo)
fit@diagnostics$optimum
fit@diagnostics$decrement
```

## A nonzero product has two sign branches

For one supported nonzero-product equality, `R/sem-nonzero.R` fits the
positive and negative sign domains independently using the same SLSQP,
KKT polishing and all-row acceptance checks. Each nonempty branch gets
`n_starts` starts. User bounds and effective variance floors remain in
force. A bounds contradiction can exclude a branch; a failed solve
leaves it unresolved. The fit is returned only when all required
branches are accepted or excluded and at least one is accepted, then the
lowest accepted discrepancy is kept.

This covers one constant-scaled product of two distinct free labels,
including definition aliases, with no additional constraint row
involving either factor. Repeated factors, multiple product equalities,
coupled constraints and other unsupported shapes retain the existing
local search. The supported row’s value, Jacobian and Hessian are
normalized together to remove the constant multiplier; the original
constraint text is retained. The algebra and residual diagnostic are in
[Methods and Formulas: the sem
engine](https://data-wise.github.io/medfit/dev/articles/methods-sem.html#nonzero-product-branches).

The optional internal `search_evidence` record is separate from the
version-1 outcome ledger. `charted` means both required sign domains
were searched or validly excluded, not that either was globally
optimized. `local` records an unsupported shape; `unresolved` means
coverage is incomplete. The record retains branch restrictions,
acceptance gates, candidates, objectives and actual attempt counts, and
validates them against the model, bounds and sample. Existing optimum
statuses keep their meanings; starts, accepted starts and synthetic
reference attempts are counted separately. Old objects without the
record remain usable.

Residual standardization uses only an already available matching
reference covariance. The ordinary optimizer reference has none, so the
stored SE and standardized residual are unavailable with reason
`reference_covariance_unavailable`. Printing does not trigger a
reference refit or covariance calculation. These diagnostics do not
change selection or inference.

## A zero product is a union of simpler models

For \\k\\ labeled paths, \\\prod\_{j=1}^k a_j=0\\ means at least one
path is zero. `R/sem-fit.R` splits explicit zero-product equalities into
linear branches, fits each from a clean default start, and keeps the
accepted branch with the lowest discrepancy. It supports at most 64 raw
combinations of parser-produced factors, duplicates included; the limit
is checked with overflow-safe arithmetic before the grid is allocated,
and an over-limit model is refused on that count alone, with nothing
fitted. A node that holds zero-product rows records `branch_map` in the
ledger: structural restriction-set IDs for the raw rows (duplicate or
permuted products collapse), not an affine-equivalence certificate;
every raw row still runs in its original order. A branch whose
equalities contradict by literal syntax (`a == 0` with `a == 1`) is
certified empty, kept in the ledger with its proof and an unavailable
likelihood, and not fitted; a numerical failure is never such a proof,
and an all-empty union stops with `medfit_sem_empty_union`. If a branch
cannot be fitted,
[`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
stops with an error rather than returning the best of the others, which
need not be the constrained optimum; the error carries the outcome
ledger of every required branch as `$ledger`, and a fit’s ledger is
`fit@diagnostics$ledger`. If the optimizer accepts a fit and covariance
explicitly diagnoses non-positive-definite information or a negative
variance,
[`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
stops with `medfit_sem_covariance_error`, which carries the accepted
likelihood in its ledger and is never a fit; inside
[`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
such a null keeps its likelihood and a warning. Other covariance errors
propagate unchanged, while singular information retains its warning and
`NA` covariance. Constrained standard errors use the local tangent
covariance described in [Methods and Formulas: the sem
engine](https://data-wise.github.io/medfit/dev/articles/methods-sem.html#constraints).
A complete enumeration is not a certificate of a global optimum. This
avoids a zero Jacobian where several factors vanish.
[`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
uses the same logic for an indirect-effect test: fit each single-path
null, use the smallest likelihood-ratio statistic, and refer it to a
one-degree-of-freedom chi-square distribution when its regularity
conditions hold. A null on a boundary can invalidate that reference, so
inspect its warning.

``` r

base <- paste("mediator1 ~ a*treatment",
              "outcome ~ b*mediator1 + cp*treatment", sep = "\n")
full <- fit_sem(base, mediation_demo)
mbco_sem(full, paths = c("a", "b"))
null <- fit_sem(paste(base, "a*b == 0", sep = "\n"), mediation_demo)
null@internals$branch
```

**Next:** See how the algorithms are tested: [Quality control of the
optimizer](https://data-wise.github.io/medfit/dev/articles/quality-control.md)
