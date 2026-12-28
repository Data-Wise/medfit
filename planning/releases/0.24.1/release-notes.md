# medfit 0.24.1

A documentation-only GitHub release (2026-12-18); CRAN stays on hold at 0.21.3 and PR #635 stays shelved. No function
returns a different result from 0.24.0.

## What changes for users

- **Cookbook.** Recipe 26 fits a two-level model with the sem engine, tests the indirect effect at one level, tests that the
  within and between indirect effects are equal, and bootstraps by cluster with a hand-written `statistic_fn`.
- **Two-level pages.** A `fit_sem(cluster = )` fit with two or more mediators extracts to `TwoLevelParallelMediationData`
  (experimental); the pages, README and Rd now say so. The page lists the one nonlinear row the native route admits and the
  classes of its other refusals.
- **Methods.** `methods-sem.qmd` has a section on the two-level model in the sem engine.
- **Reference.** Glossary entries, Reference Card rows, a README function table and corrected version labels.

## Release record

Tag `v0.24.1` at `d65ce03d` (release PR #719, merge commit; main back-merged into dev as #720). Local full suite PASS, local
full-run receipt GREEN at `a349a780` (`planning/local-full-runs/RECEIPT-2026-12-18-a349a780be.md`), 23 hosted PR checks passing,
all four main workflows green, tagged-install smoke and the root-site verifier passed. The root site needs a release version, so
this release is what published the update.
