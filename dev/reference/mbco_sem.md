# Minimum-of-k Likelihood-Ratio Test for an Indirect Effect (MBCO)

Tests the null hypothesis that an indirect effect, the product of two or
more labeled paths (\\a b\\, or a serial \\a d b\\), is zero in a model
fitted by
[`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md).
The product is zero exactly when one factor is, so the model is refitted
once per path with that path set to zero; each is a linear equality
constraint, so each refit is a single solve. The statistic is the
smallest of the likelihood-ratio statistics, referred to a chi-square
distribution with one degree of freedom (the minimum-of-k LRTs; see the
Methods and Formulas article). The nonlinear constraint \\a b = 0\\ is
never solved, because a nonlinear solver can stop at the branch with the
larger statistic.

## Usage

``` r
mbco_sem(
  object,
  a,
  b,
  n_starts = NULL,
  control = NULL,
  fit = lifecycle::deprecated(),
  paths = NULL
)
```

## Arguments

- object:

  A [SEMFit](https://data-wise.github.io/medfit/dev/reference/SEMFit.md)
  from
  [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md),
  fitted without `weights`.

- a, b:

  Character strings: the labels of the two free regression paths whose
  product is the indirect effect (for example `"a"` and `"b"` in
  `"M ~ a*X"` and `"Y ~ b*M"`). They must be different, and each must be
  a labeled `~` row of the fit; a variance, a loading, an unlabeled path
  and a defined parameter are refused. For a product of more than two
  paths pass them all as `paths`, or as a character vector in `a` with
  `b` missing.

- n_starts, control:

  Passed to the optimizer for the two refits, as in
  [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md):
  `control` is a
  [`sem_control()`](https://data-wise.github.io/medfit/dev/reference/sem_control.md)
  object or a plain `nloptr` list. `NULL`, the default, uses the
  settings `object` was made with, so a better optimum in the full fit
  than in a refit cannot inflate the statistic; an explicit value
  overrides them (an explicit
  [`sem_control()`](https://data-wise.github.io/medfit/dev/reference/sem_control.md)
  replaces the stored `nloptr` options, as an explicit list does).

- fit:

  **\[deprecated\]** Renamed `object`; the old name still works with a
  warning.

- paths:

  Character vector of two or more labels: the paths whose product is the
  indirect effect (`c("a", "d", "b")`). `NULL`, the default, uses `a`
  and `b`.

## Value

An object of class `c("mbco_sem", "htest")`: `statistic` (the smallest
diffLL), `parameter` (`df = 1`), `p.value`, `method`, `data.name`,
`n_obs`, `unresolved` (`TRUE` when any refit failed, see Details), and
`tests`, a data frame with one row per refit (`constraint`, the
minimized discrepancy `f`, `diff_ll` equal to `n_obs * (f - fit@f)`,
`converged`, and `note`, the failure text of a refit that could not be
fitted, otherwise empty). It prints with the standard `htest` layout.
`ledger` is the version-1 outcome ledger documented in
[`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md),
with children `mbco/full` and `mbco/null:1`, `mbco/null:2`, ..., in the
requested path order. A null refit that is itself a zero-product union
keeps its branch children and notices. A null node's notices also record
those raised at the MBCO boundary, including the union winner's replay,
so they can repeat a child's. Every null is attempted even if another
fails, and an unresolved null leaves the root `unresolved`. A nested
union branch that is certified empty by a literal zero/nonzero
contradiction (see the outcome ledger in
[`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md))
is retained as `excluded`; a null that is itself infeasible or an
all-empty union stays an unresolved row, never a finite LR or a
survivor-only p-value. A null whose optimizer accepted but whose
covariance stage explicitly diagnosed non-positive-definite information
or a negative variance (`medfit_sem_covariance_error` in
[`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md))
keeps its likelihood after a check that it is the null asked for (same
rows, domain and one more restriction): the row stays resolved, the
statistic and p-value are unchanged, a warning names the failure, and
the node has `covariance = "failed"` with `post_fit` and the notices. No
covariance is invented; a fit that carries `post_fit` is refused as
`object`. Other covariance errors propagate unchanged; singular
information keeps its warning and NA covariance. For a native two-level
fit (`fit_sem(cluster = )`) the result adds `level` (`"within"` or
`"between"`) and `n_clusters`; a single-level result does not have them.

## Details

Bounded FIML fits are refused before any constrained refit; their model
tests and MBCO inference are not supported. See
[`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
for the bounded limits.

A fit made with `estimator = "MLR"`, `"MLM"`, `"MLMV"` or `"MLMVS"` is
tested with the plain ML likelihood ratios; no scaled difference test is
computed (see
[`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)),
although lavaan's `lavTestLRT()` scales the difference for these
estimators. The call then raises the classed warning
`medfit_warning_robust_difference`, once per call, after the result is
resolved; the statistic and p-value are the ones returned without it. A
fit made with `"ML"` or `"MLF"` does not raise it. Suppress it with
`suppressWarnings(expr, classes = "medfit_warning_robust_difference")`.

A fit made with `weights` is refused: the weighted discrepancy is not a
likelihood, so its difference is not chi-square. So is a fit that did
not converge, since its discrepancy is the reference both refits are
measured against.

A fit whose ledger is missing, malformed or does not describe the fit,
and a refit that is not the null asked for, are refused with a
`medfit_error_ledger` error: the evidence is never inferred from
`converged`.

A refit that fails the acceptance gate of the optimizer does not stop
the function: its row has `converged = FALSE`, `f` and `diff_ll` `NA`
and the failure text in `note`, a warning repeats the text, and
`statistic` and `p.value` are `NA` (never the minimum over the refits
that worked, which would hide the failure). A zero-product branch that
cannot be fitted stops
[`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
itself (there is no partial fit to test against).

Inequality constraints in the model matter only when they put the null
on the boundary of the parameter space. If a bound or an inequality that
involves the tested parameter is active at its refit (`a > 0` with the
null `a = 0`), the function warns that the statistic is a mixture of
chi-squares, not chi-square(1), and that the p-value is not valid. It
warns in the same way about a bound or an inequality on another
parameter that is active at a refit but not at the fit itself
(`cp < 0.1` that binds only once `b = 0`), as
[`anova()`](https://rdrr.io/r/stats/anova.html) does. A bound the null
sits inside (`a < 0.2`), an inactive inequality and one on another
parameter that is active in both are not mentioned. A null the
constraints rule out (`a > 0.3` with the null `a = 0`) is an unresolved
row whose note says so.

Only a product of labeled paths is tested; a sum of products (several
parallel indirect effects together) is not. If two of the paths are tied
by an equality (`a == b`), their refits impose the same restriction and
their `diff_ll` values coincide. The test is conservative: under a null
where only one factor is zero its size is at most the nominal level, and
with more than one zero factor it is smaller still.

A native two-level fit (experimental) is tested at one level:
`mbco_sem(fit, "a_w", "b_w")` for the within indirect effect and
`mbco_sem(fit, "a_b", "b_b")` for the between one, with each null refit
on both levels and the same clusters. The statistic is the minimum
likelihood ratio over the refits with one path set to 0, referred to
chi-square(1); it is conservative at the origin (both paths zero) and is
not a test of the between-minus-within contrast. Paths from different
levels, or a label shared by both levels, are refused with class
`medfit_error_twolevel_unsupported`. A null refit whose solution is
inadmissible (a negative level-2 variance) gives the unresolved result
above (statistic `NA`) with a warning of class
`medfit_warning_twolevel_inadmissible` that names the refit and the
reason; one that does not converge gives the same result with a warning.
The statistic is never the other null's likelihood ratio alone. A
warning says when a level-2 variance at a refit is below 1% of that
variable's implied between plus within variance, because the null then
lies near the boundary and chi-square(1) may not hold.

## See also

[`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md),
[SEMFit](https://data-wise.github.io/medfit/dev/reference/SEMFit.md)

## Examples

``` r
# \donttest{
fit <- fit_sem(
  "mediator1 ~ a*treatment\noutcome ~ b*mediator1 + treatment",
  data = mediation_demo, fixed_x = FALSE, meanstructure = NULL
)
mbco_sem(fit, "a", "b")
#> 
#>  Minimum-of-two likelihood-ratio tests (MBCO) for an indirect effect
#> 
#> data:  a * b = 0
#> MBCO = 17.557, df = 1, p-value = 2.788e-05
#> 

# a serial indirect effect, the product of three paths
serial <- fit_sem(
  paste0("mediator1 ~ a*treatment\nmediator2 ~ d*mediator1 + treatment\n",
         "outcome ~ b*mediator2 + treatment"),
  data = mediation_demo
)
mbco_sem(serial, paths = c("a", "d", "b"))
#> 
#>  Minimum-of-3 likelihood-ratio tests (MBCO) for an indirect effect
#> 
#> data:  a * d * b = 0
#> MBCO = 17.557, df = 1, p-value = 2.788e-05
#> 
# }
```
