# Scripts behind the recovery spec (2026-12-29)

Experiments for [SPEC-recover-lost-effect-variance-2026-12-29.md](../specs/SPEC-recover-lost-effect-variance-2026-12-29.md). Prototype code, simulated
data only, not part of the package and not run by any check. Task 1 of the spec turns the ones that matter into tests.

The files `R/fit-accuracy.R` and `tests/testthat/test-fit-accuracy*.R` are not on `dev` but on the branch `claude/spec-recover-nde-b40933`;
`e31.R` to `e35.R` need that branch.

Run them from this folder with `Rscript e1.R`. `proto.R` loads the package from `../..`, or from the folder in the environment variable `MEDFIT_SRC`. The numbers
in the spec were measured at commit `1538aa18` of the branch `fix/bootstrap-covariance-checks`; a branch without that fix gives other values for "today".

| File | What it is |
|---|---|
| `proto.R` | the factor: `fac1()` one model, `facS()` separate equations, `facJ()` several mediators |
| `gate.R` | the acceptance rule before task 0a; `R/fit-accuracy.R` is the current one (`gate1()`, `gateJ()`, `wchk()` for the working weights) |
| `e1.R`, `e2.R`, `e2b.R`, `e3.R`, `e10.R`, `e27.R` | standard errors: main grid, other designs, exact arithmetic, several mediators, the options (b) and (d), `poly()` and splines |
| `e4.R`, `e8.R`, `e11.R`, `e18.R`, `e22.R` | bootstrap draws, the limit on `lambda`, the fixed form of the factor |
| `e13b.R` to `e17.R`, `e23.R` to `e26.R`, `e28.R`, `e29.R`, `e30.R` (step 2) | the acceptance rule: the 776-fit table, counterexamples, cost, binary models, n up to 1e6, speed |
| `e5.R`, `e7.R`, `e9.R` | other engines, edited and pooled matrices, the message for a dropped term (`e9.R` needs a checkout of `dev` in `../dev`) |
| `e31.R` to `e35.R` | the package version in `R/fit-accuracy.R`: HC3 with unequal spread against exact arithmetic (90 s), working weights, cost, the cutoff of the warning, how strong a relation has to be |
| `bound.R`, `gate-rev4.R`, `gate2.R`, `e6.R`, `e12.R`, `e13.R`, `e19.R`, `e20.R`, `e21.R` | **outdated or intermediate** versions of the rule and their tests, kept for the record |
| `own-reviewer/`, `codex/`, `astra/`, `fable/` | the reviewers' counterexamples as they wrote them; most need their paths adjusted and an older version of `proto.R` |

`e18.R` reads `e1.rds`, which `e1.R` writes. Longest run: `e31.R`, 90 seconds. `.rds` files are not kept.
