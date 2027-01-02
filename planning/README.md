# medfit planning documents

Index of `planning/`. Current release and work state is in `../.STATUS` and the
current board of `medfit-roadmap.md`; ecosystem-wide planning is in the hub,
`~/projects/r-packages/mediation-planning/` (public: `Data-Wise/mediation-planning`).

## Start here

| File | Use it for |
|---|---|
| `../.STATUS` | Dated status log (newest first) and the structured status fields |
| `medfit-roadmap.md` | The [current board](medfit-roadmap.md#current-board): priorities and next steps; the phase checklists below it are history |
| `TODOS.md` | Task index: active tasks and the most recent completed work |
| `EXTENSIONS-PLAN-2026-06-03.md` | Extension design reference (A-E, D8); historical, the roadmap board owns priorities |
| `EVIDENCE-bootstrap-theory-2026-12-29.md` | Why the rounding limits hold, what a user's covariance function can hide, when the parametric interval is valid; scripts in `evidence-bootstrap-theory/` |
| `specs/SPEC-recover-lost-effect-variance-2026-12-29.md` | On hold: standard errors and bootstrap intervals where rounding now gives `NA`; its scripts are in `evidence-recover-lost-effect-variance/` |
| `PLAN-bootstrap-examination-2026-12-29.md` | Examination of the bootstrap fixes: parts 1 and 2 done, draws with the symmetric square root still open |
| `EVIDENCE-covariance-rounding-2026-12-29.md` | Simulations behind the limits for standard errors and bootstrap draws that rounding decides |
| `EVIDENCE-parallel-covariance-reviews-2026-12-31.md` | Faults found by the reviews and numbers checks of `residual_cov`, and why a value outside `data` now stops |
| `EVIDENCE-parallel-covariance-coverage-2027-01-01.md` | Coverage of the intervals with the estimated residual covariance: 24 settings, every limit met; scripts in `evidence-parallel-covariance-coverage/` |
| `specs/SPEC-parallel-residual-covariance-2026-12-30.md` | Specification of `residual_cov` and the checks around it (version 5, built); scripts in `evidence-parallel-covariance/` |
| `CRAN-FLAVOR-COVERAGE-2026-12-02.md` | CRAN's 13 check flavors and which of them we can test locally, on GitHub or through CRAN-side services |
| `PLAN-FIML-next-release-model-expansion-2026-11-01.md` | Covariate, parallel and serial FIML expansion; implemented on `dev` (#382 to #392) |
| `PLAN-FIML-stage0-release-guard-2026-11-01.md` | The release guard and study-source provenance; complete (#382) |
| `PLAN-FIML-statistical-admission-2026-11-01.md` | Statistical admission decisions, gates and study planning; deferred, not authorized |
| `IDEAS.md` | Idea backlog, with shipped ideas marked |
| `GAP-docs-vignettes-2026-09-24.md` | Documentation gap analysis (all items fixed) |
| `specs/` | Specs, plans and decision ledgers; the index in `specs/README.md` lists every file |
| `releases/` | Release notes per version (0.16.0, 0.22.1, 0.22.2 and 0.23.1 to 0.31.0) |

## Where status lives

One fact has one home; the others point to it. `../.STATUS` holds the dated log and the structured fields,
`medfit-roadmap.md#current-board` holds priorities, `TODOS.md` holds the task index, `../CLAUDE.md` holds one
**Current status** paragraph (a docs test keeps it on the DESCRIPTION version), and `../NEWS.md` holds what users see.
Older status text is in `archive/` (the original `.STATUS`, the roadmap's board snapshots and the `CLAUDE.md` release log).

## Release checklists

Release notes are in `releases/<version>/`. The per-release checklists written before that folder existed stay at the
`planning/` root, because other files link to them: `PLAN-0.17.0-release-checklist-2026-11-11.md`,
`PLAN-0.19.0-release-checklist-2026-11-16.md`, `PLAN-0.20.0-release-checklist-2026-11-21.md`,
`PLAN-0.21.0-release-checklist-2026-11-25.md`, `PLAN-0.21.1-release-checklist-2026-11-26.md`,
`PLAN-0.21.2-release-checklist-2026-11-26.md`, `PLAN-0.21.3-release-checklist-2026-11-27.md` and
`PLAN-0.22.2-cran-release-checklist-2026-11-30.md`. `PLAN-ci-test-speed-2026-11-25.md` also stays in place
(`tests/testthat/local-only-tests.txt` cites it).

## Pointers to the ecosystem hub

`ECOSYSTEM.md`, `API-DESIGN-DECISIONS.md`, `FUNCTION-NAMING-DEEP-DIVE.md`,
`GENERIC-FUNCTIONS-RESEARCH.md`, `GENERIC-NAMING-STRATEGY.md` and `MEDIATIONVERSE-PROPOSAL.md` are
stubs that name where the content moved in the hub.

## Historical records

`START-HERE.md` and `PROJECT-HUB.md` (frozen at 0.5.0, 2026-09-25), `ADHD-FRIENDLY-WORKFLOW.md`,
`COORDINATION-BRAINSTORM.md`, `ECOSYSTEM-COORDINATION.md`, `REVERSION-SUMMARY.md`, `RHUB-BADGE-RESEARCH.md` and
`hex-logo-prompt.md` are dated snapshots,
each marked with a banner. Superseded documents are in `archive/` (see `archive/README.md`).

## Conventions

- `planning/` is excluded from the package tarball (`.Rbuildignore`: `^planning$`).
- Specs are `SPEC-<topic>-<date>.md`; decision ledgers from a grill are `GRILL-<topic>-<date>.md`.
