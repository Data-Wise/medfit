# medfit planning documents

Index of `planning/`. Current release and work state is in `../.STATUS` and the
current board of `medfit-roadmap.md`; ecosystem-wide planning is in the hub,
`~/projects/r-packages/mediation-planning/` (public: `Data-Wise/mediation-planning`).

## Start here

| File | Use it for |
|---|---|
| `START-HERE.md` | Orientation for a new session |
| `TODOS.md` | Active tasks and the most recent completed work |
| `PROJECT-HUB.md` | One-page status, phases and the current decision point |
| `EXTENSIONS-PLAN-2026-06-03.md` | Extension board (A-E, D8) and what is next |
| `medfit-roadmap.md` | Current board and historical phase checklists |
| `CRAN-FLAVOR-COVERAGE-2026-12-02.md` | CRAN's 13 check flavors and which of them we can test locally, on GitHub or through CRAN-side services |
| `PLAN-FIML-next-release-model-expansion-2026-11-01.md` | Planned covariate, parallel and serial expansion and ordered implementation |
| `PLAN-FIML-stage0-release-guard-2026-11-01.md` | Proposed release guard and study-source provenance |
| `PLAN-FIML-statistical-admission-2026-11-01.md` | Deferred admission decisions, gates and study planning |
| `IDEAS.md` | Idea backlog, with shipped ideas marked |
| `GAP-docs-vignettes-2026-09-24.md` | Documentation gap analysis (all items fixed) |
| `specs/` | Specs, plans and decision ledgers; index in `specs/README.md` |

## Pointers to the ecosystem hub

`ECOSYSTEM.md`, `API-DESIGN-DECISIONS.md`, `FUNCTION-NAMING-DEEP-DIVE.md`,
`GENERIC-FUNCTIONS-RESEARCH.md`, `GENERIC-NAMING-STRATEGY.md` and `MEDIATIONVERSE-PROPOSAL.md` are
stubs that name where the content moved in the hub.

## Historical records

`ADHD-FRIENDLY-WORKFLOW.md`, `COORDINATION-BRAINSTORM.md`, `ECOSYSTEM-COORDINATION.md`,
`REVERSION-SUMMARY.md`, `RHUB-BADGE-RESEARCH.md` and `hex-logo-prompt.md` are dated snapshots,
each marked with a banner. Superseded documents are in `archive/` (see `archive/README.md`).

## Conventions

- `planning/` is excluded from the package tarball (`.Rbuildignore`: `^planning$`).
- Specs are `SPEC-<topic>-<date>.md`; decision ledgers from a grill are `GRILL-<topic>-<date>.md`.
