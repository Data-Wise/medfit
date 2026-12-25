# medfit 0.26.0

A GitHub release (2026-12-24). CRAN stays on hold at 0.21.3 and PR #635 stays shelved. The two-level API stays experimental.
Numbers change in two special cases only: the p-value of one two-level `anova()` test, and the df and standard error of a fit with
a constraint such as `a^2 == 0`. Some calls that ran before can now stop, and some that stopped now return; both are listed below.

## What changes for users

- **Testing a zero level-2 variance** (#774, experimental). `anova()` of a two-level fit with `Y ~~ lower(0)*Y` at level 2 against one
  with `Y ~~ 0*Y` gives a valid p-value from the 50:50 mixture of chi-square(0) and chi-square(1). For a positive statistic it is half the
  0.25.0 value, `p_valid` is `TRUE` and no boundary warning is raised. Every other test of a zero variance keeps the ordinary
  p-value and the warning. The conditions are in `?"SEMFit-methods"`.
- **A zero level-2 variance no longer stops on rounding** (#774). In 0.25.0 about half of the fits with `Y ~~ 0*Y` at level 2 stopped with
  `medfit_error_twolevel_inadmissible`. A model that fixes a level-2 residual correlation at exactly 1 or -1 can now stop.
- **`mbco_sem()` warns** (#748, behavior change) when a bound or an inequality on an untested parameter is active at a refit but not at the
  fit, as `anova()` does. The statistic and the p-value are unchanged.
- **Constraints with a zero gradient** (#777, #752). `a^2 == 0` with an estimate already at 0 is counted: the df and the standard
  error match `a == 0`, or the fit stops with `medfit_error_no_convergence` and suggests the linear form. A flat branch of `min()` or
  `max()` no longer stops with an internal error; a row violated by more than the constraint tolerance stops with
  `medfit_error_no_convergence`, which names the constraint. #752 finishes the contributed PR #763 (thanks to @M-Colley).
- **The "optimization incomplete" error has a class** (#780), `medfit_error_no_convergence`. A refit of `mbco_sem()` that ends there
  now gives an unresolved result (statistic `NA`, with a warning) instead of stopping.
- **`anova()` matches a covariance in either order** (#783). A nested pair is no longer refused because one model writes `X ~~ C` and the
  other `C ~~ X`, or lists the predictors in another order. `p_valid` is now `FALSE` for an active bound on parameters tied by a
  repeated label, as for `a == s`, and is no longer `FALSE` only because a label of a dropped parameter is reused.
- **Documentation.** The probmed comparison is updated for probmed 0.7.3 (#754, #782).

## Known limitations

- The zero-variance test is conservative with few clusters. It covers one outcome variance, for an outcome that predicts nothing and
  has no free residual covariance at level 2.
- `compare_lr()` still refuses two-level fits, and `anova()` of two-level fits refuses a nonlinear constraint.

## Maintainer-side changes (no user effect)

The verification policy no longer repeats a test or check on an unchanged revision, and a release receipt is GREEN only when the ordinary suite passed on the same commit (#778).
The report checker applies the tier rule to docs-only runs (#779). The site-flavor test reads the version from `DESCRIPTION` (#773).

## Evidence

- Zero-variance test: Hopper size study of 80,000 data sets (`planning/studies/zero-variance-size/README.md`, #775).
- Full suite on the last code PR (#783): 32,864 passed, 1 failed (the limit on the number of hosted test files, fixed by renaming the new file;
  the affected files then passed). `check-dev.py --site` passed.

## Release record

Tag `v0.26.0` at `0e7c400c` (release PR #785, merge commit). Local receipt GREEN at `12d71e36`
(`planning/local-full-runs/RECEIPT-2026-12-24-12d71e36af.md`: suite 16,247 passed, 0 failed; local-only files; all 12 simulation gates; 2,261 s).
The release commit `b63b2dc2` (#786, squash) has the same tree. The first run, at `bf43b886`, was red: `run-gates.R` had no script, column list or
verdict rule for `twolevel-zero-variance-size`; #786 adds them and a test for every gate. Hosted: every PR check green except the optional
`codecov/patch` (66% of changed lines in the smoke subset; the other tests are local-only); the four main workflows green. Tests with
Suggests hidden, before the PR: 4,240 passed, 0 failed.

After the tag: the tagged source installs as 0.26.0 (nie 0.333, nde 0.206; a zero-variance pair gives half the chi-square(1) tail with `p_valid`
`TRUE`; `a^2 == 0` gives the df of `a == 0`). #787 (`72531339`) corrected the two-level article on `main`: it again names a covariance matrix of the
estimates that is not positive definite as a reason for an unresolved `twolevel_equal_indirect()` result. The website has the correction; the tag does not.
