---
title: "Development website at /dev"
date: 2026-12-21
status: T1 to T6 done 2026-12-23; T7 (optional, maintainer) open
base: origin/dev af20e11b (Version 0.24.2.9000)
template: probmed (`probmed/.github/workflows/pkgdown.yaml`, `probmed/scripts/prepare-site-flavor.R`,
  `probmed/scripts/apply-dev-flavor.R`, `probmed/docs/decisions/ADR-004-release-scope-after-restore.md`)
---

# Development website at /dev

Goal: document the development version (`dev`, `Version: x.y.z.9000`) at
<https://data-wise.github.io/medfit/dev/>, kept current from `dev`, while the released site stays at
the root and is never overwritten by a development build.

## 1. Current state and gap

medfit already has most of the deploy plumbing; probmed adds automation, wording and a switch.

| Area | medfit today (origin/dev) | probmed | Gap |
|---|---|---|---|
| Trigger for dev/ | `workflow_dispatch` on `dev` only (`site-publication.py current`) | every push to `dev` | dev/ is stale: last written 2026-11-30 (0.22.1.9000, `gh-pages` 7899c909), no `site-build.json` |
| Dev build | inline `sed` sets `mode: devel` | `scripts/prepare-site-flavor.R dev` (mode, wording, breadcrumbs) | no flavor script; dev site shows release install text |
| Root deploy | `clean: true`, `clean-exclude: dev/`, root needs a 3-part version | `clean-exclude: /dev/` (anchored) | exclude not anchored to the root |
| dev/ survives a release | not checked after deploy | post-deploy checkout asserts `index.html` and `dev/index.html` | missing detective check |
| Stale-source / provenance | `current` (tip check), `stamp`/`verify` manifest, one queue `medfit-gh-pages-writes` | none (concurrency group only) | medfit is ahead: keep |
| Root completeness | `test -f docs/index.html` + manifest hashes 4 assets | `test -s index.html`, `reference/`, `articles/` | covered by the manifest |
| Write credential | `GITHUB_TOKEN` `contents: write` in the deploy job | `pages-deploy` environment + `DEPLOY_KEY`, gh-pages ruleset (ADR-003 R3 in probmed's notes) | user-side setup, optional (D3) |
| Version switch | none | `before_navbar` Release / Dev links | missing |
| noindex | pkgdown 2.2.1 adds `<meta name="robots" content="noindex">` in devel mode (`head.html`, `in_dev`; present on live `dev/index.html`) | same, nothing extra | none: no robots.txt needed |
| Link crawl | `site-links.yaml` crawls root (`--exclude dev/`) and `dev/` | `check-site-links.R` on both flavors | none |

## 2. Design

- **URL layout.** Release at `/medfit/`, development at `/medfit/dev/`, both on `gh-pages`. Root
  deploys only from `main` with a release version; dev/ deploys only from `dev` with a `.9000`
  version. Unchanged rule, newly automated.
- **pkgdown mode.** Tracked `_pkgdown.yml` keeps `development: mode: auto` (a release build on `main`
  lands at the root; a `.9000` version on any other build lands in `docs/dev`). The dev job switches
  to `mode: devel` in its disposable checkout through the flavor script, so a dev build always writes
  `docs/dev` even if `dev` briefly carries a release version during release prep.
- **Version label.** Keep `version_label: default` (pkgdown colors the dev label).
  pkgdown 2.2.1 ignores `version_tooltip`; devel mode shows its own 'In-development version' tooltip, so the flavor sets none.
- **Banner.** The flavor script adds a `template: includes: before_body` block (dev checkout only):
  one line, "You are reading the development documentation (x.y.z.9000). The released version is
  at <root link>." Styled in `pkgdown/extra.scss` (`.medfit-dev-banner`, contrast-checked).
- **Install wording.** Flavor rewrites `pak::pak("data-wise/medfit")` to
  `pak::pak("data-wise/medfit@dev")` in `pkgdown/index.md` (and the matching sentence), each rule
  matching an exact count or the build stops (probmed's fail-closed rule).
- **Links between flavors.** Tracked `_pkgdown.yml` gets a Release / Dev switch (`before_navbar`,
  absolute URLs) on both flavors. Absolute root links in articles
  (`data-wise.github.io/medfit/#install`, 2 in `vignettes/articles/guide-changes.qmd`) are rewritten
  to relative `../` links in the dev flavor so a dev reader stays in the dev site.
- **noindex.** Rely on pkgdown's `in_dev` meta; add a guard (section 5) that every built dev page
  carries it and no root page does.

## 3. Files to add or change

| File | Change | Why |
|---|---|---|
| `scripts/site-flavor.py` (new) | `release` = no-op; `dev` = set `mode: devel`, banner include, install and link rewrites; exact-count rules; write only after all match | one script shared by the workflow and the local check (probmed G9 lesson: the gate cannot drift from the deploy) |
| `scripts/test-site-flavor.py` (new) | unit tests incl. planted drift | fail-closed rules need a failing case |
| `scripts/site-publication.py` | `current`: admit `("push", "refs/heads/dev") -> "dev"`; on a dev push whose source moved, print `superseded` and exit 0 (main stays an error) | automate dev/ without red runs on quick merges |
| `scripts/test-site-publication.py` | cases for dev push, superseded dev push, main push still strict | guard the new admission |
| `.github/workflows/pkgdown.yaml` | `push: branches: [main, dev]` with `paths-ignore` (planning, tests, .claude, tasks); replace the inline `sed` with `python3 scripts/site-flavor.py dev .`; skip build and deploy when `superseded`; anchor `clean-exclude: /dev/`; add post-root-deploy checkout of `gh-pages` asserting `index.html` and `dev/index.html` | automation and the two probmed safety fixes |
| `_pkgdown.yml` | Release / Dev switch in `template: includes: before_navbar`; sidebar link "Development docs" | cross-flavor navigation |
| `pkgdown/extra.scss` | `.medfit-switch`, `.medfit-dev-banner` styles | contrast gate covers new colors |
| `tests/testthat/test-ci-workflows.R` | update "one publishing queue" test: push branches `main`,`dev`; `clean-exclude` `/dev/`; post-deploy assertion present | structural guard |
| `scripts/README.md` | "Publish and verify the website": dev auto-deploy, flavor, local two-flavor build | maintainer docs |
| `CLAUDE.md` | one line under pkgdown configuration: dev site at `/dev/`, deployed on `dev` pushes | conventions |

Not touched: `DESCRIPTION`, `NAMESPACE`, `R/`, `tests/sim/`.

## 4. Deploy-safety rules

| Rule | Enforcement |
|---|---|
| A release deploy never deletes dev/ | `clean-exclude: /dev/` (anchored); stamp step moves any `docs/dev` out of the root upload; post-deploy `gh-pages` check fails the job if `dev/index.html` is gone (detective: the next dev push restores it); `test-ci-workflows.R` pins all three |
| A dev build never writes the root | `target-folder: dev` on the dev deploy; stamp asserts `test ! -f docs/index.html` for dev; `verify` binds destination in the manifest |
| Only a release version at the root | `evidence()` refuses a 4-part version for `root` (existing) |
| Only branch tips publish | `current` tip check (existing); dev pushes skip quietly when superseded |
| One writer at a time | deploy job `concurrency: medfit-gh-pages-writes`, `queue: max` (existing) |
| Write credential scope | today `GITHUB_TOKEN contents: write` in the deploy job only. Optional hardening (D3): `pages-deploy` environment limited to `main` and `dev`, `DEPLOY_KEY` secret, gh-pages ruleset. **The user creates the environment, key and ruleset; no session changes repository settings.** |

## 5. Guards and tests

- `scripts/test-site-flavor.py`: each rule applied once; planted defects: a drifted install line, a
  duplicated match, a missing `mode: auto` line each stop the script with no file written.
- `scripts/test-site-publication.py`: dev push admitted; superseded dev push returns `superseded`;
  planted defect: a superseded **main** push must still error; a `.9000` version to `root` errors.
- `test-ci-workflows.R`: triggers, anchored exclude, post-deploy assertion, flavor step before build;
  planted defects drop each (same `*_problems()` pattern as the site-links test).
- `test-docs-release.R`: new contrast entries for the banner and switch; a test that tracked
  `_pkgdown.yml` keeps `mode: auto` (flavor needs exactly one) and the switch links both flavors.
- `check-site-links.py`: no code change; add a fixture page with a `/dev/` cross link to
  `test-check-site-links.sh` to prove `--exclude dev/` does not hide a broken root link.
- Built-site check (local, `scripts/check-dev.py --site` or a small `scripts/check-built-site.py`):
  dev build has the banner, `@dev` install line, noindex on every page; release build has none of these.

## 6. Verification

1. Local release flavor: `pkgdown::build_site()` in a disposable copy, then `fix-pkgdown-404.R`,
   `add-article-meta.R`, `check-site-links.py docs --exclude dev/`.
2. Local dev flavor: copy, `python3 scripts/site-flavor.py dev <copy>`, build, crawl
   `docs/dev`; grep banner, install line, `noindex` count equals the page count.
3. Dry run of deploy logic: `rsync -n --delete --exclude /dev/` of a fresh root build against a
   fetched `gh-pages` tree; expect no `dev/` deletions; repeat without the exclude to see the
   deletions (positive control, as probmed did on 2026-12-15).
4. First live deploy: merge to `dev`, watch the run, then `curl` `/medfit/dev/index.html` (version
   label 0.24.2.9000, banner, noindex), `site-publication.py verify https://data-wise.github.io/medfit/dev <sha> <version> dev`,
   and confirm the root `site-build.json` still reads 0.24.2. Wait for the Pages build; do not trust
   run status alone.
5. First root deploy after the change (next release): post-deploy step green; `dev/index.html` live.

## 7. Rollout tasks

All tasks are tier 1 (`python3.12 scripts/check-dev.py`, hosted-mode suite, touched-area tests): no
`DESCRIPTION`, `NAMESPACE`, `R/`, class, gate or `tests/sim` change. Add `--site` from T3 on.

| Task | Scope | Acceptance |
|---|---|---|
| T1 | `site-flavor.py` + tests | unit tests and 3 planted defects pass; script idempotence documented. Done: #758, `e55c7797` |
| T2 | `site-publication.py` dev push + superseded + tests | new cases and the main-stays-strict control pass. Done: #759, `8917e6a9` |
| T3 | `_pkgdown.yml` switch, banner and switch styles, docs-release tests | local two-flavor build (section 6 steps 1-2) clean; contrast test passes. Done 2026-12-23; the build also showed that the T1 `/medfit/dev/` links break after rendering, now `../` |
| T4 | `pkgdown.yaml`: dev trigger with paths filter, flavor step, anchored exclude, post-deploy check; `test-ci-workflows.R` | workflow tests and planted defects pass; rsync dry run (step 3) recorded in PR. Also from T1/T2: both `site-publication.py` call sites treat `superseded` as skip build and deploy; run `python3 -B scripts/test-site-flavor.py` in the workflow; the inline sed becomes `python3 scripts/site-flavor.py dev .`; check the scripts list in `test-ci-workflows.R`. Done 2026-12-23: also ignores `.STATUS`, and ignored-only newer dev commits no longer supersede a run (they start none, so dev/ would have stayed stale) |
| T5 | `scripts/README.md`, `CLAUDE.md` line, memory note `medfit-site-deploy` refreshed | docs say dev auto-deploys to `/dev/` and how to verify. Done 2026-12-23 |
| T6 | first live dev deploy (after T4 merges) | section 6 step 4 evidence in `.STATUS`. Done 2026-12-23: run 51503965704 |
| T7 (optional, user) | `pages-deploy` environment, deploy key, gh-pages ruleset; then workflow switch to `ssh-key` | user confirms settings; one dev deploy green before the ruleset lock (probmed #123 order) |

T1 to T3 are independent; T4 needs T1 and T2; T6 needs T4.

## 8. Decisions

Decided 2026-12-21 by the maintainer: D1 (a), D2 Python, D3 deferred to T7, D4 both flavors,
all as recommended below. Implementation starts after the 0.25.0 release candidate (T8) merges.

- **D1 Trigger.** (a) push to `dev` with `paths-ignore` (Recommended: dev docs stay current at about
  6 min of hosted time per qualifying merge); (b) keep manual dispatch only, add the flavor (no
  hosted cost, dev/ goes stale as it did since 2026-11-30); (c) nightly dispatch from a scheduled
  job on `main` (runs only after the next release, since schedules run from the default branch).
- **D2 Flavor script language.** Python stdlib (Recommended: matches `site-publication.py`, runs
  before R is set up, tests run in the workflow) vs R as in probmed.
- **D3 Deploy key and ruleset.** Defer to T7 (Recommended: the current token is scoped to the deploy
  job and the queue; the key needs user-side settings) vs adopt now with T4.
- **D4 Switch on the release site.** Show Release / Dev on both flavors (Recommended: the dev site
  is noindexed, so the root link is the only way readers find it) vs dev-only switch.

## 9. Risks

- A wrong exclude deletes dev/ on a release: anchored exclude, pinned test, post-deploy check,
  rsync dry run before T4 merges; recovery is the next dev push.
- Flavor rules drift from `pkgdown/index.md` wording: exact-count rules stop the dev build (red run,
  no wrong publish); `test-site-flavor.py` runs in `check-dev.py`.
- Hosted cost rises with dev merges: `paths-ignore`, queue collapses superseded runs.
- A heavy article fails to render on `dev` code: the dev deploy fails, the root is unaffected.
- The current dev path has never run with the manifest (dev/ predates `site-build.json`): T6 is the
  first real exercise; verify, do not assume.
- The dev build of a release-prep `dev` with a 3-part version: `mode: devel` from the flavor still
  writes `docs/dev`; `evidence()` allows any version for `dev`.

## Do not copy from probmed

- `scripts/add-cran-badge.R`: reads the CRAN index over the network at build time.
- The plain `concurrency: pkgdown-deploy` without tip and manifest checks: medfit's `current`,
  `stamp` and `verify` are stronger.
- Running the whole job (build included) in the `pages-deploy` environment: in medfit only the
  deploy job needs the credential.
- Building on every `dev` push without a paths filter.
