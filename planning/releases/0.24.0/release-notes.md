# medfit 0.24.0

A GitHub release (tag `v0.24.0` at `c4bb3654`, 2026-12-18); CRAN stays on hold at 0.21.3 and PR #635 stays shelved.

## What changes for users

- **Bootstrap.** A `statistic_fn` that draws random numbers now gives the same replicates for any `ncores` and for a
  sequential run (#686). Behavior change: a seeded run of a drawing statistic differs from 0.23.x, and the session's
  random number state after a bootstrap differs for every statistic. `bootstrap_mediation()` warns when the valid
  replicates cannot support the interval (a 95% interval needs 40) and reports the share of failed replicates (#688).
  A cluster bootstrap refuses a missing cluster id (#687) and keeps a cluster whose id is the empty string (#680).
- **Two-level (experimental).** `anova()`, `AIC()` and `BIC()` of several fits refuse a native two-level fit (#670);
  `logLik()` of a `SEMFit` carries an advisory basis attribute that medfit's own `AIC()`/`BIC()` read. Fixes: a nonlinear
  equality now counts in the degrees of freedom, `npar`, `AIC` and `BIC` (#671); `glance()` counts observed clusters
  (#673); a mediator named `total` is refused (#674); an all-failed equal-indirect bootstrap reports `NA`, not 1 (#672);
  an explicit-`NA` or `NaN` cluster id is refused (#679, #684).
- **Native SEM warnings.** A variance at a user bound is named as the user's bound, not the solver floor (#685).
- **Documentation.** The install, start-here, getting-started and upgrade pages state what CRAN and GitHub carry; the
  bootstrap article explains the new diagnostics; the sem guide lists the ML-family estimators; new reference pages and
  troubleshooting rows (each with a test that triggers it); `citation("medfit")` reads the package metadata.

## Release record

Gap-analysis work packages WP1 (#709) and WP2 (#710) and the #670 follow-ups (#704, #705, #707) are merged into `dev`.
Run `python3.12 scripts/check-dev.py --site`, the tier-2 suite and the local full-run receipt
(`scripts/check-local-full.sh`) on the release commit; review the diff from `v0.23.1`; run hosted checks on the
dev-to-main PR. Then publish the tag and release and verify the site with
[the publication check](../../../scripts/README.md#publish-and-verify-the-website).

Not in this release: Stage 2 of #670 (valid comparisons of two-level fits to the same data, #708).

Open follow-ups from the release review (none blocks it): [#711](https://github.com/Data-Wise/medfit/issues/711).
