# Evidence: the theory of the parametric bootstrap (2026-12-29)

Part 2 of the examination of the fixes #846 and #848, on `dev` at `22ea6bcd`. R 4.6.2 on macOS arm64; exact values with `Rmpfr`, 400 bits, from the stored
design. "Wrong" is a standard deviation more than 10% off from the same fit with the covariate centered. Scripts: `evidence-bootstrap-theory/`
(run with `SRC` = a checkout of medfit and `P2` = that folder). Reviewed by Codex, Gemini and Fable; the first version was wrong in the places marked (r).

## Answers

| Question | Answer |
|---|---|
| Have the rounding limits a reason? | Yes, for medfit's own matrices; see the bound |
| Can a matrix be wrong and look valid? | Medfit's own: not found. A user's (`vcov_fun`): yes. Fixed by a warning |
| Can the user's statistic be checked instead of the matrix? | **No** (r). Withdrawn |
| Do negative eigenvalues set to 0 do harm? | At most their size for one coefficient |
| When is the interval valid? | Four conditions; two failures are easy to meet |

## The bound

`V` exact, `V^` computed and symmetric, `s = sqrt(diag V^) > 0`, `R^ = V^/(s s')`, `R* = V/(s s')` (the same `s`) (r), `E = R^ - R*`, `w = s * g` for a gradient `g`, `v = g'Vg > 0`. The draws use
`R+`, that is `R^` with negative eigenvalues set to 0. In the spectral norm

    |w'R+ w - v| <= 2 ||E|| ||w||^2,   relative error <= 2 ||E|| / lambda,   lambda = smallest eigenvalue of R*,

because `0 <= w'(R+ - R^)w <= max(0, -lambda_min(R^)) ||w||^2` and `lambda_min(R^) >= -||E||` (Weyl; `R*` has no negative eigenvalue). `||w||^2 <= (sum |w_i|)^2 <= p ||w||^2`
links this to `bound` in `.lost_in_rounding()`.

`E` has two sources. A QR error `D` in the design with `eta = ||D X^+|| < 1` changes every contrast by a factor between `(1 + eta)^-2` and `(1 - eta)^-2`, so no contrast is lost while `eta` is
small. Rounding in the product `R^-1 R^-T` is about `p eps s_i s_j` for each entry whatever the contrast, and is what destroys small contrasts. This explains the form `c eps / lambda`; `c` is
measured, not proved. 400 new designs (`a2.R`; degree 1 to 3, offsets to 2.5e5), all linear combinations of the coefficients:

| | largest | median |
|---|---|---|
| variance error times `lambda / eps`, matrix | 4.4 | 0.26 |
| the same, covariance of the actual draws | 14.4 | 0.95 |

| Rule | Designs or contrasts | Largest factor of the SD |
|---|---|---|
| not flagged by `25 * eps` | 296 designs, every combination | 1.002 |
| bound / variance below 1e14 (two contrasts per design, 800) | 592 | 1.0007 |
| 1e14 to 1e15 (kept, named) | 24 | 1.02 |
| above 1e15 (`NA`) | 114 | 1,036 |
| computed variance negative (`NA`) | 70 | - |

No design fell close to the limit of `25 * eps` (the smallest eigenvalue accepted was 8e-14), so its margin rests on the earlier 1,500 designs of #848 (8%).

Setting negative eigenvalues to 0 adds `sum |lambda_k| q_ik^2 <= |lambda_min|` to a standardized variance, and does not increase the Frobenius distance to the right matrix on that scale. A single
combination can get worse (Gemini's example: `R* = diag(1, 0)`).

## A user's matrix that looks valid

A product `Z Z'` is symmetric and positive semidefinite however wrong `Z` is, and its error fills the smallest eigenvalue. `tidy()` in 288 designs (`t.R`; offsets to 3e5, degree 1 and 2; three effects
each; `NA` standard errors and fits that dropped a term are not counted):

| `vcov_fun` | wrong and unnamed, before | now | right but named, before | now |
|---|---|---|---|---|
| own HC0 with the matrix of `vcov(model)` | 72 of 84 (up to 378,000 times) | 0 | 2 of 730 | 31 |
| `sandwich::vcovHC` | 0 of 53 | 0 | 25 of 630 | 25 |
| `sandwich::vcovCL`, 12 clusters | 1 of 56 | 1 | 29 of 635 | 29 |
| HC3 from the QR decomposition, `vcovBS`, `function(m) vcov(m)` | 0 of 0 | 0 | 9 of 2,198 | 101 |

The one left is a total effect 10 times off in a fit whose direct effect was named. The rule: the object keeps the model's own matrix when its smallest eigenvalue is below `25 * eps`, the limit medfit
applies to that matrix anyway; an effect is named when its bound / variance in that matrix is above 1e10; the parametric bootstrap warns for any statistic. Rejected on the way:

- a warning at extraction: the cluster bootstrap would drop every replicate that warns (Codex), and a saved result would be silent;
- naming the equation instead of keeping the matrix: it missed a mediator far from 0 with a product, where the outcome model alone loses the digits (Gemini; 713, not 0.17), and
  named effects that lose nothing;
- skipping matrices that `all.equal()` calls the same: a relative change of 1e-9 made the NDE standard error 1,703 times too large (Codex);
- the largest eigenvalue of the matrix in QR coordinates (Gemini): it is itself lost at such designs (median 14, not 1, for `vcov()`), and correct cluster-robust matrices exceed any fixed limit (Fable).

Not found by any rule here: noise of 1e-6 at a raw year (548 times off), a wrong formula, errors where a few rows dominate the residuals.

## Why the statistic cannot be checked instead (r)

The derivative along the axes of the scaled matrix found all 610 wrong *linearized* statistics of medfit's own matrices in `b.R` with 134 needless warnings
at a limit of 1e14, not 566. (It missed all 389 of `vcovCL`, whose error is not known.) Codex's counterexample: `f(t) = y_M + (m(t) - m)^2`, `m` a
predicted mean, raw day with square. All first differences cancel, the check is silent, and the draws had a standard deviation of 4,120, not 0.24. The present check of the coefficients warns.

## When the interval is valid

Joint normality at the rate `sqrt(n)`, `n V^` consistent including the blocks between equations, a differentiable effect with positive first-order variance, and the same quantities fixed in the draws and in the target.
95% intervals, 5,000 data sets (`d.R`), and 2,000 through `bootstrap_mediation()` itself (`api.R`):

| Case | `d.R` | medfit |
|---|---|---|
| paths 0.4 and 0.4, n = 50 / 200 / 1,000 | 94.7 / 94.8 / 95.0 | |
| both paths 0, n = 50 / 200 / 1,000 | 99.9 / 99.8 / 99.8 | |
| both paths 0.15, n = 50 / 200 | 99.3 / 96.1 | |
| exponential errors, n = 50 / 200 | 95.3 / 95.1 | |
| errors three times as spread in one group (treatment 0/1 at random, half each), product 0.3, model-based, n = 50 / 200; with HC3 | 92.9 / 94.2; 94.9 / 95.1 | |
| parallel, total indirect effect, n = 200, error correlation 0 / 0.5 / 0.8 / -0.5 | 94.9 / 90.4 / 88.1 / 98.0 | 94.2 / 89.3 / 87.5 / 98.0 |
| NDE in the population, `theta3` = 0.5, covariate effect 1 / 3, n = 200 | 94.2 / 89.4 | 94.0 / 89.2 |

Monte Carlo standard error 0.3 points at 95% (`d.R`), 0.5 to 0.7 (`api.R`).

## Open

- Parallel mediators: store the covariance between the mediator equations, as `JointMediationData` does. Coverage of 88 to 90% on ordinary data makes this the largest known error; it changes results and needs a decision.
- When the NDE is named as doubtful, name the total effect too.
- `.nearly_dependent()` on another platform; binary outcomes and weights in the comparison with exact arithmetic.
