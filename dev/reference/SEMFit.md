# SEMFit S7 Class

S7 class holding a structural equation model fitted by the sem engine,
medfit's own maximum-likelihood SEM fitter (see
[`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)):
estimates, their covariance, the parameter table, defined parameters
(`:=`) with delta-method standard errors, and the diagnostics of the
optimizer.

## Usage

``` r
SEMFit(theta, vcov, table, defined, f, n_obs, n_dropped, df, information,
  converged, data, model, diagnostics, internals, call)
```

## Arguments

- theta:

  Named numeric vector: free-parameter estimates

- vcov:

  Numeric matrix: covariance of `theta` (projected onto the active
  constraints and bounds; `NA` when the model is not identified)

- table:

  Data frame: one row per parameter-table row with `lhs`, `op`, `rhs`,
  `label`, `free`, `est`, `se` and `fixed_x` (whether the row is held at
  its sample value); a two-level fit also has `level`

- defined:

  Data frame of `:=` parameters: `name`, `expr`, `est`, `se`

- f:

  Numeric scalar: minimized maximum-likelihood discrepancy; `NA` for
  bounded FIML

- n_obs, n_dropped:

  Integer scalars: rows used and rows dropped for missing values
  (listwise deletion by default; only all-empty model rows for FIML)

- df:

  Numeric scalar: model-test degrees of freedom; `NA` for bounded FIML,
  which stores the free-parameter count separately in
  `internals$likelihood$k`

- information:

  Character scalar: `"observed"` or `"expected"`, the information the
  optimizer's acceptance gate and the refits of
  [`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
  and
  [`compare_lr()`](https://data-wise.github.io/medfit/dev/reference/compare_lr.md)
  use. It is not always the information of the standard errors: an
  `estimator = "MLF"` fit keeps `"observed"` here and takes its standard
  errors from the first-order information (`diagnostics$se_type` is
  `"firstorder"`; [`summary()`](https://rdrr.io/r/base/summary.html) and
  [`print()`](https://rdrr.io/r/base/print.html) report `first-order`).

- converged:

  Logical scalar: the acceptance gate passed.
  [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
  returns a fit only for an accepted solution (otherwise it errors), so
  this is `TRUE` for every fit it returns and
  [`glance()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
  does not report it

- data:

  Data frame: the rows used, on the model's observed variables

- model:

  Character scalar: the model syntax

- diagnostics:

  List: the versioned outcome `ledger` (see
  [`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md))
  and optimizer diagnostics (`status`, `decrement`, `retries`,
  `active_bounds`, `active_constraints`, `improper`, `sign_check`, and
  `optimum`: a list with `n_starts`, `n_accepted`, `best_of`,
  `certified`, `spread` (discrepancy range among accepted starts, `NA`
  when fewer than two or not best-of), and `status` (`unique`,
  `certified`, `agreed`, `disagreed`, or `single`))

- internals:

  List: the internal index objects the engine needs (`ram`, `par_map`,
  `constraints`); not part of the interface

- call:

  Call object or NULL: the call that produced the fit

## Value

A SEMFit S7 object

## See also

[`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)

## Examples

``` r
# \donttest{
fit <- fit_sem(
  "mediator1 ~ a*treatment\noutcome ~ b*mediator1 + treatment\nab := a*b",
  data = mediation_demo, fixed_x = FALSE, meanstructure = NULL
)
fit@table[fit@table$op == "~", c("lhs", "rhs", "est", "se")]
#>         lhs       rhs        est         se
#> 1 mediator1 treatment 0.45599612 0.10763360
#> 2   outcome mediator1 0.71342873 0.05047202
#> 3   outcome treatment 0.04057666 0.11106057
fit@defined
#>   name expr       est         se
#> 1   ab  a*b 0.3253207 0.08016376
fit@converged
#> [1] TRUE
# }
```
