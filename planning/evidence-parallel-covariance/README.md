# Scripts behind the specification of `residual_cov` (2026-12-29 and 2026-12-30)

Experiments for [SPEC-parallel-residual-covariance-2026-12-30.md](../specs/SPEC-parallel-residual-covariance-2026-12-30.md). Simulated data only, not part of the package and not run by any check.
Except `missing-covariate.R`, they are kept as they were written, on medfit 0.30.0.9000, before the changes that they led to. With a later version many give other results:

| Script | With medfit after #871 |
|---|---|
| `formula/check.R` | stops at its last line: the wrong models it shows are refused since #859 |
| `facts.R` | `@vcov` has the covariance since #868, so "now" and "with term" are equal |
| `structure.R`, `check3.R` | some calls stop, give a message or warn (#859, #868, #869) |
| `final/defects.R`, `final/defects2.R` | show faults fixed by #859 and #868, except residual correlations near .99 |
| `syntax/e1.R`, `e4.R`, `e6.R`, `e7.R`, `ident3.R`, `t1.R`, `final/identification.R` | some calls stop, give a message or warn (#859, #868, #869, #871) |
| `syntax/t2.R` | the standard errors are no longer `NA` (#860) |
| `missing-covariate.R` | written on 2027-01-01 for ADR RC-28; current |

- Without medfit (pure simulations): `check1.R`, `check2.R`, `chk.R`, `common.R`, `common2.R`, `leak.R`, `par.R`, `small.R`, `truth.R`, `verify.R`.
- `syntax/compat.R`, `e5.R`, `e6.R` and `fixed.R` need `library(generics)`; `e3.R` and `e4.R` use internal functions and need `devtools::load_all()`. `compat.R` ends with lavaan's error for `M1 ~ ~M2`, on purpose.
- Start `final/i.R` and `final/identification.R` in `final/` (they read `final/common.R`), and `final/defects.R` and `final/defects2.R` at the repository root.
- `final/i.R`, `final/identification.R` and `final/rank.R` test a method for identification that was not used (ADR RC-22). `final/i.R` replaces an internal function of medfit and `final/rank.R` uses internal functions of lavaan; a new version can break them.
- `final/reader.R` is the prototype of `R/residual-cov-syntax.R`.
