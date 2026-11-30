# S4b evaluation of between-level variances

**Decision, 2026-11-29.** Keep the native two-level default. Evaluate a zero lower bound on free level-2 variances in the observed-variable mediation model. Use a positive lower bound only to measure sensitivity. The evaluation produces a recommendation for 0.22.0.

## Paired fits

Use the same complete clustered observations, model, means, and free parameters in each arm. Leave within-level parameters, covariances and user-fixed values alone.

| Arm | Free level-2 X variance and M and Y residual variances |
| --- | --- |
| Current | Run the existing unconstrained default and record its result or condition. |
| Zero | Impose a lower bound of zero on each variance during optimization. |
| Sensitivity | For variable j use 0.001 times its observed total variance, computed with divisor N. Report each realized floor in squared measurement units. |

The multiplier is a working choice. Multiplying Y by ten multiplies its floor by 100. A constant variable supplies no positive scale and should be flagged. The earlier [49-condition lavaan study](studies/few-clusters/T8-README.md) used a fixed floor and serves as historical context.

## First native probe

Reproduce with `pkgload::load_all()`, source `tests/sim/twolevel-few-clusters-lib.R`, and use `fc_planted_negative()` with `fit_sem(fc_model(), data, cluster = "id")`. For each bounded arm append one line per variable to the level-2 block, e.g., `Y ~~ lower(0)*Y`. Repeat after multiplying Y by ten.

| Arm | Original Y | 10 × Y |
| --- | --- | --- |
| Current | No convergence in five starts | No convergence in five starts |
| Zero | Inadmissible between covariance | Fit returned, log likelihood −1017.508773 |
| Sensitivity | Fit returned, log likelihood −672.195121 | Fit returned, log likelihood −1017.582885 |

Changing units changed whether the zero-bound fit returned. The current admissibility check requires a positive definite between covariance. An exactly zero residual variance can yield a singular between covariance even when the full marginal covariance for each cluster is positive definite. The cause of the different outcomes still needs verification.

## Evaluation sequence and decision criteria

1. **Explain the unit dependence first.** Inspect the fit retained in the inadmissibility condition and the returned rescaled fit. Transform both back to common units. Record the active variances, normalized eigenvalues of each level covariance, and positive definiteness of each marginal cluster covariance. Check whether numerical rounding, different optima, or identification explains the discrepancy. Compare likelihood differences within each scale or account for the change-of-units Jacobian.
2. **Verify boundary and interior solutions independently.** Add a well-identified interior fixture and a constructed zero-variance case with a known optimum or independently profiled likelihood. Include a zero between-mediator residual variance case and check identifiability of individual paths. Fit lavaan or OpenMx with identical effective bounds and verify that the requested constraints bind. Recompute the marginal log likelihood independently, compare with the [two-level oracle tolerances](specs/ADR-twolevel-oracle-tolerances-2026-11-18.md), and report disagreements. For comparable optima require maximized log likelihood in descending order from current to zero to sensitivity. An unavailable optimum leaves that comparison open.
3. **Check estimation and inference separately.** Compare paths, within- and between-level indirect effects, active-bound scores, complementarity, curvature in feasible directions, and agreement across starts. At an interior optimum all three arms should agree when the sensitivity bound is inactive. For a boundary fit, record what extraction, standard errors, intervals and likelihood-ratio comparisons return. Flag unsupported inference and unidentified effects explicitly. Simulation is optional for describing finite-sample behavior and supplies no proof of coverage.
4. **Record a release decision.** Produce a paired-results table with every failure, a diagnosis of rescaling behavior, and the consequences for callers handling current fit conditions. An unexplained scale-dependent status, oracle disagreement or unsupported public inference keeps a default change off the table. Compare retaining current behavior with offering an explicit constrained option. Any later change to the default requires a separate maintainer decision.
