# Contributing to medfit

medfit is the foundation package of the mediationverse: it provides S7
classes, extraction, fitting and bootstrap infrastructure, and leaves
effect-size methods to the packages built on it. Read [the architecture
guide](https://data-wise.github.io/medfit/articles/guide-architecture.html)
for how the pieces fit together.

## Proposing a change

1.  Fork the repository, or work in a clone if you have write access.
2.  Create a feature branch from `dev`.
3.  Make your change with tests.
4.  Run the local checks below and open a pull request to `dev` with the
    results.

Report bugs and ask questions in [GitHub
Issues](https://github.com/Data-Wise/medfit/issues).

## Branches

| Branch      | Role                                               |
|-------------|----------------------------------------------------|
| `main`      | released code; changed by pull request only        |
| `dev`       | integration branch; start work from here           |
| `feature/*` | one change each, opened as a pull request to `dev` |

Use conventional commit messages (`feat:`, `fix:`, `docs:`, `test:`,
`chore:`). Squash-merge feature pull requests into `dev`; release pull
requests from `dev` to `main` use a merge commit.

## Check your change locally first

A pull request to `dev` has no hosted checks, so the checks run on your
machine. Pick the tier by what you changed ([local
verification](https://github.com/Data-Wise/medfit/blob/dev/scripts/README.md#local-verification)
has the details and the receipt rules). Regenerate changed roxygen
documentation with
[`devtools::document()`](https://devtools.r-lib.org/reference/document.html)
first.

- **Every pull request:** `python3.12 scripts/check-dev.py` (Rforge:
  lint, documentation, package check; add `--site` when the change can
  affect the website, including examples, NEWS and article code), then
  the hosted-mode suite
  `CI=true NOT_CRAN=true Rscript -e 'devtools::test()'`, then
  `git checkout -- tests/testthat/_snaps`, then the test files of the
  area you touched with `NOT_CRAN=true`. About 5 to 8 minutes.
- **Also the full source suite** (`scripts/check-local.sh --full-tests`,
  25 to 33 minutes) when you change a risk file
  (`tests/sim/risk-files.txt`) or `R/sem-*.R`; add or change a condition
  class, gate or registry; change `DESCRIPTION`, `NAMESPACE`, a class
  definition or a shared test helper; or bundle several changes.
- **Releases** are run by the maintainer with
  `scripts/check-release-local.sh` and need a green local full-run
  receipt.

Record the tier you ran and the test counts in the pull request. Verify
a numeric claim against an independent oracle (lavaan, a hand
calculation, a fit without the feature) and plant a defect the test must
catch. For a tolerance or a gate row, the review question is: which
planted defect (a `mutants` token) fails this tolerance, what is the
clean error, and by what margin? `tests/testthat/test-gate-coverage.R`
enforces the wording for `tests/sim/gates.csv` (ADR N-7).

## What the hosted checks do

| Check | Runs on | Notes |
|----|----|----|
| `lint` | pull requests and pushes to `main` or `master` | pinned to `ubuntu-24.04`; timeout 35 minutes (a cold package cache compiles OpenMx from source) |
| `pkgdown` | pull requests to `main` or `master`, pushes to `main`, manual dispatch | pinned to `ubuntu-24.04`; articles evaluate their code, so an article that breaks fails here; pull requests that change only `planning/`, `tests/` or `.claude/` do not run it. A push to `main` publishes the site to the root; a manual run on `dev` publishes the preview under `/dev/`. |
| `risk-tier` | pull requests to `main` (local guard for `dev`) | a change to the objective, parameters, constraints, bounds or solver path needs the admission checklist in the pull request body |
| `R-CMD-check`, `test-coverage` | pull requests to `main` and pushes to `main` | platform matrix and hosted coverage. The matrix also supports manual dispatch. |
| `gates` | pull requests to `main` and manual dispatch | two simulation shards, `gates (rest)` and `gates (reliability)` |
| `qc-monthly` | `dev` pull requests labeled `run-qc`, schedule and manual dispatch | runs the simulation gates on the selected ref. A gate that crashes before writing results keeps its FAIL verdict and leaves its metrics blank. |

Pinning to `ubuntu-24.04` fixed a stall where `setup-r` hung at
`apt-get update` on a newer image. If a hosted job stalls in its setup
step, rerun it once; a second failure is a real problem.

## Documentation

Articles in `vignettes/articles/` are Quarto files that evaluate their
code at site build; chunk options use the hash-pipe form
(`#| label: my-chunk`, lowercase `true`/`false`). Every `guide-*.qmd`
must be in the articles index and the Guides menu of `_pkgdown.yml`;
`tests/testthat/test-guide-pages.R` checks this. Every classed condition
the package signals (`medfit_error_*`, `medfit_warning_*`) must be named
in the docs; `tests/testthat/test-condition-docs.R` checks this, so add
a row to the [Troubleshooting
guide](https://data-wise.github.io/medfit/articles/guide-troubleshooting.html)
with a new condition.

Update `NEWS.md` under the development heading for any user-visible
change. Spelling is US English.

## Breaking changes

Open an issue with the `[BREAKING]` prefix, keep a deprecation period of
at least two months with
[`lifecycle::deprecate_warn()`](https://lifecycle.r-lib.org/reference/deprecate_soft.html),
and document the migration path. A correctness fix that replaces a wrong
result with the right one skips the deprecation period but needs a NEWS
behavior-change note.

## Code of Conduct

The medfit project is released with a [Contributor Code of
Conduct](https://contributor-covenant.org/version/2/1/CODE_OF_CONDUCT.html).
By contributing to this project, you agree to abide by its terms.
