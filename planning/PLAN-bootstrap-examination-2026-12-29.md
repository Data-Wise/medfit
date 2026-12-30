# Plan: examine the theory and code of the bootstrap fixes

2026-12-29. Covers #846 (merged into `dev`) and [#848](https://github.com/Data-Wise/medfit/pull/848) (open, not merged).
**Status 2026-12-30:** part 1 is done (#848, #849), and part 2 is written up in
[EVIDENCE-bootstrap-theory-2026-12-29.md](EVIDENCE-bootstrap-theory-2026-12-29.md). D1 is done. D2 (task 3.1, symmetric square
root) is open. D3 (task 3.2) became the residual covariance feature in [TODOS.md](TODOS.md). The coverage simulation has not run.
The text below is the plan as written on 2026-12-29.

## Recommendation

Do part 1 before #848 is merged and before release 0.30.0. Parts 2 and 3 can follow the release, except what part 1 shows
to be wrong. Published 0.29.0 has worse faults than anything found here, so the release should not wait for all three.

## What the probes found

R on this Mac, commit `1538aa18` or the 0.30.0 candidate `f25a0c41`. Small runs; each needs a proper test.

| # | Finding | New in #846 or #848? | Size |
|---|---|---|---|
| P1 | A four-way result whose `@vcov` lost its column names: the parametric bootstrap stops (`subscript out of bounds`). It ran in 0.29.0 | yes, #848 | a wrong stop |
| P2 | `se_type = "sandwich"`, a treatment-by-mediator product and a covariate that cannot be estimated: still an error. The #848 text says that such a covariate no longer stops the fit | no, but the text is wrong | a wrong stop |
| P3 | The same seed gives other draws after a change of 1e-15 in the covariance matrix: single draws move by up to 4.3 standard errors, an interval end from 0.367 to 0.365 (1,000 draws). So a seed need not reproduce an interval on another computer | no, 0.29.0 has it too (5.8) | within simulation error |
| P4 | Parallel mediators with correlated errors: the standard error of the indirect effect was 0.052, the right value 0.062, and a 95% interval covered 90% (1,500 data sets, delta method). The parametric bootstrap reads the same matrix | no; the articles state it, without a number | intervals too narrow |
| P5 | A raw year, no product, a statistic that uses the intercept: draws right to 0.3% at offsets 100 to 2,016 | - | no fault |

Codex reported ten points by reading the code. Five were run: P1 and P2 are real, two are artificial or unchanged from
0.29.0, and one (columns of `@vcov` in another order) gives right values with a false warning. The other five have not been
run: a CDE with variance exactly 0, two on two-level equality, one new two-level stop, and one on a cutoff in the text.

## Part 1. Is the new code right? (before the merge)

| Task | Question | Method | Passes when |
|---|---|---|---|
| 1.1 | P1 and P2 | failing test first, then the fix | both run, and match the same fit with names, or without the covariate |
| 1.2 | The five Codex points not run | one R script each, 0.29.0 against the candidate | each is fixed with a test, or listed as no fault with its numbers |
| 1.3 | Does #848 stop or warn for any fit that 0.29.0 handled correctly? | every structure and engine; `@vcov` without names, reordered, with missing terms, from saved objects; two-level and FIML routes | no such case is left, or it is documented |
| 1.4 | Do the new checks catch planted faults? | change each limit and each branch of `.draw_parameters()` | every change fails a test |

## Part 2. Is the theory right?

| Task | Question | Method |
|---|---|---|
| 2.1 | How wrong can a draw be? The limits (1e15, 1e14, 1e10, -0.01, 1e-12, 0.03) came from simulation | derive a bound: for `w = g * se`, an error `E` in the scaled matrix changes the variance by at most `norm(E) * sum(w^2)`. Relate `E` to the condition number of the scaled design, and compare the limits with it |
| 2.2 | Can a matrix be wrong and still look valid (symmetric, positive semidefinite)? The present checks would miss it | compare with 200-digit arithmetic (`Rmpfr`), not only with a centered fit |
| 2.3 | The warning looks at the effects of the object, not at the user's statistic | test a check on the statistic itself: its numerical gradient at the estimates, then the bound of 2.1. This could replace several fixed limits |
| 2.4 | What does setting negative eigenvalues to 0 do to a variance? The comment claims at most their size | prove it, or find a counterexample |
| 2.5 | When is the percentile interval valid? | write down the conditions (normal estimates, smooth statistic, known covariate means) and the cases where it is not: both paths 0, small samples, P4 |

## Part 3. Improvements the examination may lead to

| Task | Change | Depends on |
|---|---|---|
| 3.1 | Draw with the symmetric square root of the matrix, which is continuous: in the probe the largest move was 4e-8 standard errors, not 4.3. Every seeded result changes once more | your decision D2 |
| 3.2 | Store the covariance between the mediator equations for parallel mediators, from the QR decomposition as `JointMediationData` does. Standard errors and intervals change | your decision D3 |
| 3.3 | Draw from the QR decomposition, so that a raw day number gives a value | the separate direct-effect plan |

## Simulation for part 2 (Hopper)

Coverage of the 95% parametric interval: 5 structures, 3 sample sizes (50, 200, 1,000), paths zero or not, model-based and
sandwich, raw and centered covariates: about 120 cells of 5,000 data sets with 1,000 draws. The cost is not measured: time
a pilot of 2 cells here first, then ask with cores and hours before any job is submitted. Pass: coverage within 0.94 to 0.96
where 2.5 says the interval is valid; elsewhere the number goes into the documentation.

## Review

One independent reviewer for the derivations of part 2, one for the code of part 1. Each must try to break it with examples
in R. Codex reads only: R does not run in its sandbox.

## Decisions for you

- **D1.** Merge #848 after part 1 (recommended), or now with P1 and P2 fixed later.
- **D2.** 3.1 in release 0.30.0 (recommended if part 1 is done first: seeded intervals change in this release anyway, so users
  see one change, not two), or later.
- **D3.** 3.2 in a later release (recommended: it changes results and needs its own tests), or in 0.30.0.
