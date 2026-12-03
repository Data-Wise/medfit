# BRAINSTORM: catching platform-only CRAN test failures before submission (2026-11-30)

Depth: default. Focus: ops. Topic: medfit 0.21.3 passed every local and hosted check, then failed `tests` on three CRAN
macOS flavors (`test-sem-product-token.R:162`; `sort()` ignored the locale there). Fixed by #595, issue #594 closed.
Related: `GRILL-cran-0222-release-2026-11-30.md`, `PLAN-0.22.2-cran-release-checklist-2026-11-30.md`.

## Why the current checks missed it

- Local CRAN-mode runs on the maintainer's macOS, where `en_US` collates properly; R CMD check and testthat 3e force
  `LC_COLLATE=C` anyway, so only a test that sets its own locale can hit the quirk.
- Hosted CI runs a smoke subset on Linux, macOS arm64 and Windows release, not CRAN's macOS x86_64 or oldrel builds.
- The Windows and Debian pretests passed, and the pretest does not cover those macOS flavors.

## Stated worry (maintainer, 2026-11-30)

Platform-dependent numerics and locale together. Numerics already have defenses (frozen fixtures pinned at 1e-6, the
OpenBLAS runner gates). Locale had none until #595.

## Ideas, all four chosen for development

| # | Idea | What it catches | Cost | Limit |
|---|---|---|---|---|
| 1 | **Platform-assumption scan test.** A structural test in the smoke subset that finds tests calling `Sys.setlocale`, `local_collate` or `LC_COLLATE` and requires a marker comment (`# platform-guard: <how the effect is proven>`) in the same test; planted defect: a test without the marker turns it red | The next test that trusts a locale call | Small R test, runs in seconds | Only finds known patterns (locale); not BLAS or time zones |
| 2 | **Pretest services as a fixed release step.** win-builder, mac-builder and any other CRAN-run service recorded in the release receipt with log links | Platform surprises on builders CRAN itself uses | Minutes of waiting, no CI budget | mac-builder may not offer the failing x86_64 flavors (confirm); a pass is not proof, 0.21.3 passed the pretest |
| 3 | **Release-only hosted macOS job** on release PRs to `main` (macOS Intel or oldrel), like the gates | Real macOS behavior before the tag | Extra CI minutes on release PRs only | An Intel runner may no longer exist; hosted runners may not match CRAN's builders; treat as a signal, not proof |
| 4 | **Env-scrubbed local run plus a quirk-mode helper.** `scripts/check-local-full.sh` runs once more under varied `LC_ALL`, and the collation probe lives in a small helper (`.collation_is_c()`) that tests can mock to report C order (mocking base `sort` directly may not be allowed by `local_mocked_bindings`; untested), so locale-dependent tests run in "CRAN macOS mode" on any machine | The exact failure shape, reproducibly, on the maintainer's machine | One helper plus one extra run | The mock reproduces the symptom, not the platform |

## Suggested order

1. **Idea 4's mock helper first.** It turns the 0.22.2 plan's step R3 (mocked C-order test with a planted defect) into reusable
   code, and proves the #595 skip on any machine.
2. **Idea 2 into the 0.22.2 checklist now.** It is process only (no R code), so it fits the fix-only release: record the
   win-builder log and, if offered, the mac-builder log in the receipt.
3. **Idea 1 after 0.22.2.** It adds a test file; put it in the `smoke` regex in `tests/testthat.R` so hosted runs execute it.
4. **Idea 3 last and only if still wanted.** Decide after confirming a macOS Intel runner exists and what it costs; it is the
   only option that adds recurring CI time.

## Numerics side (not new work)

The OpenBLAS gates and the 1e-6 frozen-fixture rule stay as they are. Ideas 2 and 3 are the only ones that would show a
numeric difference on a CRAN builder before submission.

## Open questions

- Which macOS flavors does mac-builder offer? (decides how much idea 2 can cover)
- Does a hosted macOS Intel runner still exist, and what is its cost? (decides idea 3)
- Should the scan test also cover other platform-sensitive calls (`Sys.setenv(TZ=)`, `RNGkind`, `options(digits)`)?

## Test plan (red-first stubs; delete a stub if it carries no contract)

- unit: scan test finds a planted unmarked `Sys.setlocale` test and passes the current two (`test-sem-product-token.R`,
  `test-sem-factor-expand.R`) once marked. TODO(author): delete if not contract-bearing.
- unit: mocking `.collation_is_c()` to TRUE makes the guarded test skip; restoring it makes the test run.
- e2e/dogfood: run the full test directory in quirk mode and confirm `test-sem-product-token.R` skips, not fails.
- N/A: integration, dependency (no cross-command data flow, no dependency change).

## Documentation

- `CLAUDE.md` CRAN check practice already carries the rule (committed `58dcb964`); add the scan test and the mock helper when built.
- Release checklist template: add the pretest-services step (idea 2).
- N/A: guide, refcard, demo, mermaid (internal process change).

## Update 2026-12-02

State of the four ideas, from what merged since (`git log origin/dev`):

| # | Idea | State |
|---|---|---|
| 4 | Quirk-mode helper and emulation | Built: the `collation_is_c()` helper (#596) and the `locale-emul` phase of `scripts/assess.sh` (#602), which fails the `v0.21.3` tree and passes the current one. A locale matrix over the suite was measured useless because testthat pins C collation. |
| 1 | Platform-assumption scan test | Built in a different form: `tests/testthat/test-locale-guard.R` fails a test file that changes the locale without `collation_is_c()` or a listed exemption (#601), runs in hosted and CRAN runs (#605), ignores comment lines (#611), and `assess.sh` labels each file guarded or exempt (#609). Other platform-sensitive calls (`Sys.setenv(TZ=)`, `RNGkind`, `options(digits)`) are not scanned. |
| 2 | Pretest services as a fixed release step | In step R8 of `PLAN-0.22.2-cran-release-checklist-2026-11-30.md`. |
| 3 | Release-only hosted macOS job | Open. Whether GitHub still offers an Intel macOS runner was not checked. |

Answers to the open questions: mac-builder offers macOS arm64 on a newer OS only (Tahoe 26.6, read from its log), so it cannot
test the three failing flavors, which run Ventura 13.x (read from the CRAN flavor page, 2026-12-03). Which flavors each tool
covers is mapped in `planning/CRAN-FLAVOR-COVERAGE-2026-12-02.md`.
