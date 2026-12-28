# medfit 0.25.0

A GitHub release (2026-12-24). CRAN stays on hold at 0.21.3 and PR #635 stays shelved. The two-level API stays experimental.
No estimate, standard error or interval of a fit that ran correctly before changes (#667 aside: see Bug fixes). `anova()` of single-level fits can now
report `p_valid = FALSE`, or stop as not nested, where 0.24.2 reported a valid test (see below).

## What changes for users

- **Comparing two-level fits** (#708, experimental). `AIC()`/`BIC()` of two or more `fit_sem(cluster = )` fits return a
  table when the fits have the same observed variables per level, the same rows in the same order and the same cluster
  assignment; otherwise they stop with `medfit_error_twolevel_incomparable` (a child of `medfit_error_twolevel_unsupported`,
  `check` names the failed check). `anova()` of such fits is the likelihood-ratio table with the same checks, nesting level by
  level (`check = "nesting"`) and a df check (`check = "df"`); `Chisq` is `NA`. A restricted fit that sets a level-2 variance
  to 0, or has a bound or inequality active only there, warns with `medfit_warning_twolevel_boundary` and sets `p_valid` to
  `FALSE`; a level-2 variance below 1% of its implied total warns with `medfit_warning_twolevel_near_boundary`. A two-level fit
  mixed with a single-level fit still stops.
- **Single-level `anova()`** (#746, behavior change). A restricted fit with a bound or inequality that the larger fit lacks
  or holds inactive, and that is active at the restricted solution, now warns (the existing unclassed boundary warning) and
  returns `p_valid = FALSE`. Before, it returned `TRUE` silently, although the null then lies on the boundary of the parameter
  space. The statistic and the p-value are unchanged. A restricted fit that fixes a parameter at a value equal to a bound of
  the larger fit, where the larger fit frees it, is flagged on both the single-level and the two-level path. Inequalities are
  compared on their meaning in the restricted fit's parameters: a label tie is accepted, swapped labels and a changed `:=`
  definition are refused as not nested (they were tested before), and a path the restricted fit omits counts as fixed at 0
  against a full-model bound. Constraints are compared with no tolerance: an algebraic rewrite of a constraint is refused
  as not nested, the safe side. Full list: the 0.25.0 entry of `NEWS.md`.
- **Single-level `anova()`, equality constraints** (#747, correctness). They are compared by the parameters they constrain,
  not by label name. A restricted fit that moves a label to another path stops as not nested (it got a p-value before); a
  renamed label or a path fixed at the constrained value is accepted (it was refused before).
- **Bug fixes.** The sign-feasibility test for a product of parameters (`a * b == 0.2`) no longer drops a feasible sign
  branch when one factor's bounds are huge and another's tiny (#667). A branch infeasible by less than the rounding margin
  is now sent to the solver, so it can move from `proved_empty` to a solver outcome. An infinite factor bound gives an empty
  sign branch instead of `NA` (#743; no caller in the package passed such bounds).

## Known limitations

- A two-level fit that fixes a level-2 variance at exactly 0 (`Y ~~ 0*Y` at level 2) can stop with
  `medfit_error_twolevel_inadmissible`, because the implied between covariance is then singular and rounding decides the
  check. In a review simulation 26 of 60 data sets stopped. The boundary test of that variance then has no result.
- `anova()` and `mbco_sem()` differ on purpose for now (#748): a bound or inequality on an untested parameter that is active only
  at the restricted fit makes `anova()` warn (`p_valid = FALSE`), and `mbco_sem()` says nothing.
- `anova()` refuses a nested pair when dropping a predictor reverses the order of an automatic covariance (`X ~~ C`
  against `C ~~ X`). Keep the predictor and fix its path at 0 (`0*X`).

## Maintainer-side changes (no user effect)

A plain-ML mean-shift metamorphic check (ADR numerical conventions C2, #739), a sem engine wording sweep and script nits
(#740), `scripts/test-check-dev.py` wired into `check-dev.py` and lint (#743), and the 0.25.0 and #708 specs (#737, #738).

## Release record

Tag `v0.25.0` at `ef934981` (release PR #770, merge commit). Local receipt GREEN at the release commit `1d83d4f4`
(`planning/local-full-runs/RECEIPT-2026-12-24-1d83d4f4b8.md`: suite, local-only files, all 11 simulation gates, 1,141 s). Hosted: 24 PR checks
passing (the first run failed `noSuggests` on five unguarded tests, fixed in #771), the four main workflows green. After the tag:
tagged install (version 0.25.0, nie 0.325, nde 0.041, the swapped-label pair of #747 refused), the site verifier on the root (0.25.0) and
`/dev/`, and the first run of the step that checks both sites after a root deploy. Decisions:
`planning/specs/GRILL-release-0-25-0-2026-12-24.md`.

Earlier evidence. Safety-net tier 2 on dev b60320ac: 31,752 passed, 3 failed (`test-semopy-oracle.R:231-234`, a semopy call through
uv that timed out on a loaded machine; the file passes alone in 4 s), 7 skipped. Post-T3 safety net: the tier 2 run of the T3 PR
(#753) at `a02e8b03`, not a separate run on dev: 32,501 passed, 1 failed, 7 skipped, 1,702 s; the one failure
(`test-sem-mean-fit.R:225`, which reads the new `at_bound` attribute) was fixed at the PR head `eed54d41` and narrow re-runs
passed. Dev `af20e11b` has the same tree (`602c5a97`) as `eed54d41`. Reviews: Opus and Codex for T3 and T4; the T2 Codex FIX
FIRST disposition is on PR #745.
