# Coverage simulation: limits fixed on 2026-12-31, before any run

Model: X ~ Bernoulli(.5); M1 = .4 X + e1; M2 = .3 X + e2; cor(e1, e2) = rho; Y = .2 X + .4 M1 + .3 M2 + ey; all error SDs 1.
Second design ("cov"): M1 also has C1 (.5) and M2 has C2 (.5), each only in its own model; Y has both; cor(C1, C2) = .5.
rho in {-.5, 0, .5, .8}, n in {50, 100, 400}, 10,000 data sets a cell (simulation error of a coverage: about .2 points).
Methods on the same data: default (`residual_cov` not stated), stated zero, `fit_sem()` with `M1 ~~ M2`, and `lm(Y ~ X)` for the total effect.

Pass, for the default, every cell:
1. Total effect ("base" design): coverage within 1.0 point of the normal interval of `lm(Y ~ X)` on the same data; 93.5 to 96.5% for n >= 100.
2. Total indirect effect: coverage within 1.0 point of `fit_sem()` for n >= 100, 2.0 points for n = 50 (the two divide by n - p and n).
3. Mean standard error over the SD of the estimates, total indirect effect: .95 to 1.05 for n >= 100, .90 to 1.10 for n = 50.
4. Failed or non-finite results: below .5% a cell; all reported.
Control: the stated zero must miss limit 2 or 3 at rho = .5 and .8 (n >= 100); if it does not, the simulation cannot find the fault and proves nothing.

A cell outside a limit is reported, not rerun with other seeds.
