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

The native admissibility check rejects a nonpositive smallest between-covariance eigenvalue. On the planted fixture, the two zero-bound fits gave outcome residual variances of 0 and 8.83e-19 in original units. After normalization by observed total standard deviations, the smallest between-covariance eigenvalues were −7.12e-21 and 7.57e-19. The largest absolute difference across standardized means, within and between covariance entries, and the independently recomputed log likelihood in original units was 2.28e-13 or less (base-R O8 helper, using the parameter vector retained in the original fit condition). These values support a numerical sign change at the same fitted boundary.

## Independent zero-bound optimum on the planted fixture

The 30 clusters each have five observations. In this balanced saturated model let W be the within covariance and V = W + 5B, where B is the between covariance. The constraint is V ≥ W in positive-semidefinite order. Whiten the sample within scatter (ML divisor 120) and diagonalize the transformed between scatter of the scaled cluster means (ML divisor 30). In this basis the two sample matrices are the identity and a diagonal matrix. The precision constraint is V⁻¹ ≤ W⁻¹. Taking the diagonals of both precision matrices preserves that order and the trace terms and can only increase their log determinants. Thus a diagonal optimum exists. For a between eigenvalue d ≥ 1 the fitted within and cluster-mean variances are 1 and d. For d < 1 they coincide at (4 + d)/5. Transforming back gives positive X and mediator variances and zero outcome residual variance, so this optimum is attainable in the fitted path model.

| Zero-bound candidate | Absolute log-likelihood gap, original Y / 10 × Y | Largest standardized moment gap, original Y / 10 × Y |
| --- | --- | --- |
| Native | 1.75e-11 / 1.76e-11 | 2.69e-7 / 2.69e-7 |
| lavaan, three explicit inequalities | 4.16e-9 / 4.50e-8 | 3.60e-6 / 1.36e-5 |

The reference log likelihood in original units is −672.121008849668. Only the between-outcome residual variance was active in both engines at both scales. Native meets both numerical tolerances, including the estimates recovered from its original-scale error condition. Both lavaan fits converged and met the likelihood tolerance. Their moment discrepancies exceed 1e-6. A follow-up lavaan fit fixing the outcome variance to zero with tighter optimizer tolerances failed to converge on the original scale. The between-engine moment comparison remains open. [Reproduce the primary comparison](studies/few-clusters/S4b-balanced-oracle.R).

### Which lavaan moments exceed tolerance?

For lavaan 0.7-3, the largest signed standardized discrepancy (lavaan minus the analytic optimum) was **+3.60e-6 for the within-level marginal variance of M** with original Y and **−1.36e-5 for the marginal mean of Y** after multiplying Y by ten. Both comparisons use original measurement units before standardization. Neither largest discrepancy was in the active between-level outcome residual variance.

With the same three inequality constraints, setting `rel.tol = 1e-10` reproduced both gaps. At `1e-12` and `1e-14`, lavaan reported nonconvergence at both scales. Expressing the three bounds as parameter-table lower bounds with `rel.tol = 1e-12` also failed to converge at both scales. These runs identify the affected moments, but do not establish a specific cause for the optimizer discrepancy. Keep the 1e-6 acceptance tolerance and record the lavaan moment check as failed on this fixture.

## Interior fixture with inactive bounds

The existing balanced fixture has 40 clusters of six observations (seed 11). At the closed-form optimum, the between X variance and the M and Y residual variances divided by their respective observed total variances are 0.281, 0.242 and 0.301. All exceed the sensitivity floor of 0.001. All twelve fits returned with the three variances in the interior.

| Arm | Native maximum standardized moment gap, original Y / 10 × Y | lavaan maximum standardized moment gap, original Y / 10 × Y |
| --- | --- | --- |
| Current | 6.66e-16 / 6.66e-16 | 1.29e-6 / 1.12e-5 |
| Zero | 4.44e-16 / 4.44e-16 | 2.27e-7 / 1.04e-5 |
| Sensitivity | 4.44e-16 / 4.44e-16 | 2.06e-7 / 2.40e-6 |

All twelve fits passed the absolute log-likelihood tolerance of 1e-6 (largest gap 2.34e-8). The largest standardized difference between any two native arms was 8.89e-16 or less. Four of six lavaan fits exceeded the moment tolerance. After rescaling, the largest lavaan discrepancies were in the within X variance (current), X mean (zero), and between Y–X covariance (sensitivity). Thus the lavaan moment discrepancies also occur on an interior solution. [Reproduce the interior comparison](studies/few-clusters/S4b-interior-oracle.R).

## Zero between-mediator residual variance

A deterministic fixture with 40 clusters of six observations reproduces the specified within and between covariances to 1e-12. Between clusters, M = 0.5X. The outcome regression therefore identifies the total slope cp + 0.5b = 0.4. The two decompositions in step 3 yield the same marginal covariance and log likelihood while assigning indirect effects of 0.2 and 0.4. The positive floor excludes this exact solution.

We compared the zero-bound model with a diagnostic refit fixing the between-mediator residual variance to zero, at both outcome scales. Native returned a Hessian-related convergence error after five starts in all four cases. No public native point estimate or SE was available for comparison. All four lavaan fits reported convergence and warned about the covariance or information matrix.

| lavaan fit | Standardized total slope error, original Y / 10 × Y | Largest standardized moment error, original Y / 10 × Y |
| --- | --- | --- |
| Zero lower bounds | −2.77e-6 / +4.71e-7 | 2.85e-6 / 3.78e-7 |
| Mediator residual variance fixed at zero | −3.75e-7 / +3.21e-6 | 4.91e-6 / 3.63e-6 |

Every lavaan fit passed the absolute likelihood check (largest gap 4.53e-9). Two passed the 1e-6 total-slope criterion. With the rescaled outcome and zero lower bounds, lavaan reported zero SEs and zero-width intervals for both the indirect effect and the total. The unidentified indirect effect has no unique estimate, and this output provides no basis for reporting a zero SE for the identified total. A public constrained option still requires an identification diagnostic and defensible handling of uncertainty. [Reproduce the fixture and inspect estimates, SEs and intervals](studies/few-clusters/S4b-zero-mediator.R).

## Evaluation sequence and decision criteria

1. **Classify the boundary in common units.** For each variable use its observed total SD with divisor N. Divide the variance slack (estimate minus bound) by its total variance and divide each covariance entry by the product of the corresponding SDs. As working evaluation tolerances, classify standardized slacks below −1e-8 as violations, within ±1e-8 as active and above 1e-8 as interior. For each standardized symmetric covariance use an eigenvalue tolerance of 1e-8 times the larger of one and its spectral norm. A minimum below minus that tolerance is indefinite, one within tolerance of zero is numerically singular, and one above tolerance is positive definite. Require positive definite within and cluster marginal covariances for these fixtures. Allow a positive semidefinite between covariance in the boundary evaluation. Require matching active sets and classifications after rescaling, and agreement of standardized means and covariance entries within 1e-6 absolute. Report borderline values. Challenge the rules with a deliberately negative standardized variance and an indefinite matrix with positive diagonal, each violating its threshold by at least tenfold.
2. **Verify the optimum independently.** Include a well-identified interior fixture, the planted outcome-boundary case and a case with a known or independently profiled boundary optimum. Compare native fits with lavaan or OpenMx under identical effective bounds and free exogenous moments. Check which bounds bind, feasible-direction scores, complementarity, curvature and stability across starts. Use the hand-built O8 cluster likelihood at each candidate in common units. For the same fixture require an absolute gap of at most 1e-6 between independently supported maxima for the same arm. Require current, zero and sensitivity maxima in descending order within tolerance wherever all are available. Interior solutions should agree across arms when all bounds are inactive. Apply the [oracle ADR](specs/ADR-twolevel-oracle-tolerances-2026-11-18.md) to its stated comparisons. When a reference SE is unavailable, judge the standardized identified moments and likelihood directly and record the SE-based path check as unavailable.
3. **Test the unidentified decomposition explicitly.** Set the between-mediator residual variance to zero, use centered variables and set the between X and outcome residual variances to one. With `a_B = 0.5`, the pairs `(b_B, cp_B) = (0.4, 0.2)` and `(0.8, 0)` give the same total slope of 0.4 and different indirect effects of 0.2 and 0.4. Hold within moments and marginal means fixed. Require identical implied between moments and equal marginal likelihood within the above tolerances. Compare the identified total slope across engines in common units (standardized difference at most 1e-6). Record the separate direct and indirect effects as unidentified. The positive floor excludes this exact fixture from its parameter space.
4. **Decide what can be exposed.** Report every fit or condition, active bound, identified effect and unavailable comparison. Inspect extraction, standard errors, intervals and likelihood-ratio comparisons for both levels. An explicit constrained option requires unit-invariant decisions, independent agreement for identified quantities, and diagnostics that withhold unsupported inference and identify affected effects. Record any gap as a reason to defer that option. Any future default change also needs a separate maintainer decision and a compatibility assessment for callers that handle the current error. Simulation is optional for describing finite-sample behavior. No calibration study is required for these checks.
