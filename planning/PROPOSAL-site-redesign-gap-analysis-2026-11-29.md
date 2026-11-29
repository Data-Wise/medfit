# Proposal: site gap analysis and an ADHD-friendly redesign (2026-11-29)

Status: **stages 0 to 5, batches A to C and the `methods` split are done and on `dev`** (#582, #583, #584; the
`dev/` site was redeployed from `adf3818d` at the end of the session). What is left is parked in section 5d. Builds on
`planning/PROPOSAL-docs-adhd-design-2026-11-12.md` (principles P1 to P9, findings F1 to F16). That file stays the
source for the principles; this one records what is done, what is still open, and the new gaps found on
2026-11-29, then orders the work.

## 1. What happened on 2026-11-29

Every root link on the site returned 404. A pkgdown dispatch on `dev` (version `.9000`) builds into `docs/dev/`
only, and the deploy step pushed `docs/` with `clean: true`, which deleted the released site at the root. The
root was restored from the last good `gh-pages` commit (crawl: 289 URLs, 0 broken). PR #582 splits the deploy:
a dev build replaces `gh-pages/dev/` alone, a release build replaces the root and keeps `dev/`.

**Lesson for the redesign:** a link checker on the *deployed* site is missing. Stage 0 below adds one.

## 2. Scorecard against the 2026-11-12 proposal

| Item | Then | Now (measured 2026-11-29) | Left to do |
|---|---|---|---|
| P1 one Next per page | partial | **done**: every article has a `{.next-action}` block (guard in `test-docs-release.R`) | none |
| P2 "Use this when" lead | absent | **done**: `**Use this when:**` before the first section, guarded | none |
| P5 at most 7 links per group | no | navbar is 8 items (guarded); the **"Clusters and latent variables" group has 9 links** | split it (G3) |
| P7 breadcrumb | absent | on **10 of 17** model pages | the other 7 (G4) |
| P8 / F15 contrast | 4.25:1 | **done**: `pkgdown/extra.scss` darkens navbar text and the version label | re-run Lighthouse to confirm |
| P9 "On this page" on long pages | absent | none of `methods` (1,319 lines), `extraction` (1,008), `cookbook` (917), `model-twolevel` (804), `bootstrap` (640) has a short jump list | G5 |
| F14 setup noise on model pages | 15 pages | **done**: 17 of 17 model pages hide setup chunks | none |
| F16 meta description | 0 pages | still **0 of 45** articles have `description:` | G6 |
| README home page | 380 lines, "Pick your model" at line 154 | 371 lines, "Pick your model" at **line 96** | trim to the 2026-11-12 "After" layout (G7) |

## 3. New gaps (2026-11-29)

| ID | Gap | Evidence | Fix |
|---|---|---|---|
| G1 | **No check of the live site.** The 404 outage was found by a person, not a test. | 2026-11-29 incident | a scheduled link crawl of the published root and `dev/` (stage 0) |
| G2 | **No single "where do I start" page.** Readers chose among 45 articles from 8 menus. | navbar; user report | `start-here.qmd` (added in this branch, first item of the Start menu) |
| G3 | **A menu group over the 7-link cap.** "Clusters and latent variables" has 9. | `_pkgdown.yml` | split into "Clusters" (cluster, two-level) and "SEM and lavaan" (lavaan, five sem pages, FIML: still 7) |
| G4 | **Breadcrumb missing on 7 model pages.** | grep | add the line; extend the guard to all model pages |
| G5 | **Long pages with no map.** Five pages over 600 lines. | `wc -l` | a 5-to-7-link "On this page" callout at the top; split `methods` by model class if it stays over 1,000 lines |
| G6 | **No meta descriptions.** Search results show the first paragraph, often a callout title. | grep | `description:` = the "Use this when" sentence; guard it |
| G7 | **README still mixes home page and changelog.** Status, development notes and long tables below the fold. | 371 lines | the "After" layout from the 2026-11-12 proposal: install, 60-second example, pick your model, one "More" table |
| G8 | **Cookbook menu omits recipe 25 (MLR).** "Recipes by task" lists 1 to 24. | `_pkgdown.yml` | add 25 to "Inference and missing data"; guard: every recipe number appears in exactly one menu entry |
| G9 | **Duplicate entry points to the SEM engine.** Quickstart, tutorial, guide, five model pages and the lavaan comparison: nine pages, no order shown. | Guides and Models menus | one ordered path on `sem-quickstart` ("1 quickstart, 2 tutorial, 3 model pages; the guide is reference") |
| G10 | **"Learn more" holds internals next to tutorials.** Introduction, extraction, methods, algorithms, QC and release-specific pages share one menu. | navbar | split into "How it works" and "Project" (QC, status, what's new) |

## 4. ADHD design rules added to P1 to P9

* **R1 One door.** The Start menu opens with "Where to start"; the README links it in its first screen.
* **R2 Every page answers "am I in the right place?" in 5 seconds**: title, "Use this when", breadcrumb.
* **R3 Numbered paths, not piles.** Where pages form a sequence (SEM, two-level), the menu shows the numbers.
* **R4 Nothing stale on the first screen.** Version-specific notes live on `guide-changes` and NEWS, not on
  entry pages (the stale-wording gates already enforce part of this).

## 5. Plan, in stages (one PR each, docs-only tier)

| Stage | Content | Gate (planted defect) | Size |
|---|---|---|---|
| 0 | Live-site crawl: a weekly workflow that crawls the root and `dev/` and opens an issue on a broken link | a broken URL in a fixture page fails the crawler | S |
| 1 | G2 + G8 + G3: start page, recipe 25 in the menu, split the 9-link group | menu guard fails on a missing recipe and on a group over 7 | S |
| 2 | G4 + G6: breadcrumbs on all model pages, `description:` on all articles | guard fails on a model page without a breadcrumb or an article without a description | M |
| 3 | G5 + G9: "On this page" maps on the five long pages; the ordered SEM path | guard fails on a page over 600 lines without the map | M |
| 4 | G7 + G10: README trim; split "Learn more" | README guard: "Pick your model" within the first 60 lines; navbar stays at 8 items | M |
| 5 | Re-measure: Lighthouse (accessibility, SEO, CLS) on home and `model-simple`, crawl, a 5-reader "find the page for X" check | scores recorded here | S |

Stage 1 is mostly done in the `fix/pkgdown-dev-deploy` branch (the start page); G8 and G3 are small edits.

### Stage 5 results (2026-11-29, local build of `fix/pkgdown-dev-deploy` at 0.21.3.9000, so the site is under `docs/dev/`)

| Gap | Status |
|---|---|
| G1 | done: `site-links` workflow plus crawler fixture (8 cases, each planted defect fails); weekly runs start once the workflow reaches `main` |
| G2, G3, G8 | done (stage 1) |
| G4, G6 | done (stage 2); see the meta-tag follow-up below |
| G5, G9 | done (stage 3) |
| G7, G10 | done (stage 4) |

* **Crawl:** `python3 scripts/check-site-links.py docs/dev` checked 83 pages, 0 broken links. The 61 HTML files the crawl
  does not reach are pkgdown redirect stubs and the local-only `CLAUDE`/`AGENTS` renders (CI deletes those sources).
* **Lighthouse (mobile, local server):**

  | Page | Accessibility | Best practices | SEO | CLS |
  |---|---|---|---|---|
  | home | 100 | 100 | 63 | 0.236 (after the CSS fixes below: 0.065, 0.082; with font fallbacks 0.013) |
  | `model-simple` | 100 | 96 | 54 | 0.123 (after the CSS fixes below: 0.059, 0.060; with font fallbacks 0 and 0; best practices 100, SEO 63) |

  SEO is low because a dev build carries `noindex` (expected; re-measure on the release site) and article pages have
  no `<meta name="description">`.
* **Meta descriptions (fixed in this PR):** pkgdown 2.2.1's Quarto path (`data_quarto_article()`) passes no
  description to `head.html`, so a template change cannot help. `scripts/add-article-meta.R` runs after the build and
  copies each article's `description:` into the page as `<meta name="description">` and `og:description`; on the local
  build it added both tags to 45 articles (the 9 pages left without them are redirect stubs from the sem rename). Guards:
  the script's fixture test (escaping, idempotence, a page without `<title>` is an error) and a workflow check in
  `test-ci-workflows.R` that the step runs after the build and before any deploy (three planted mutations).
* **Home-page CLS (fixed in this PR):** 0.236 (0.241 on a re-run) came from three images with no reserved space. pkgdown
  gives `img.logo` a width but no height, so the square logo grew from 0 to full height; the badges had no size; and at
  phone width the badge row fits one line before the badges load and wraps to two after (580px of badges), pushing the
  text below it down 24px. `pkgdown/extra.scss` now sets `aspect-ratio: 1 / 1` on the logo, `height: 20px` on the
  badges and `min-height: 3.2rem` (two lines) on the badge paragraph. Lighthouse mobile, cold page, two runs: **0.065
  and 0.082** (target 0.1). The rest is probably the web-font swap (Inter, Montserrat use `font-display: swap`); the
  margin is thin, so re-measure on the release site. Guard: `cls_problems()` in `test-docs-release.R`, with a planted
  defect for each of the three rules.
* **Article-page CLS (fixed in this PR):** on `model-simple`, beside the floated logo, the "Source: <path>" line under
  the title fits one line in the fallback font and wraps to two once Fira Code loads (16px to 43px), pushing the
  breadcrumb and the page below it down 26px (0.123). `pkgdown/extra.scss` now gives `.page-header small.dont-index`
  `display: block; min-height: 2.8rem` (two lines) below 768px. Lighthouse mobile, cold page, two runs: **0.059 and
  0.060**. The remainder is a table rewrap from the Inter swap (about 0.04). A source path that wraps to three lines would
  still shift; the longest one today (`guide-twolevel-tutorial.qmd`, 46 characters) stays at two lines at 412px. Guard: a fourth key in `cls_problems()`, with two
  planted defects (rule missing, rule without `display: block`).
* **Web-font swap (fixed in this PR):** the last 0.059 on `model-simple` was one shift at the font load: bslib writes
  the font stacks with no fallback (`--bs-font-monospace: "Fira Code"`, `--bs-body-font-family: Inter`), so code and
  table text first render in Times, 30% narrower than Fira Code, and the "Use it when" table rows grew 22px on the
  swap. `pkgdown/extra.scss` adds metric-matched fallback faces (`size-adjust` and ascent/descent overrides measured in
  Chrome with canvas `measureText`: Inter/Arial 1.068, Montserrat/Arial 1.124, Fira Code/Menlo 0.997) and puts them in
  the body, heading and monospace stacks. Lighthouse mobile, cold page: **`model-simple` 0 and 0; home 0.013**. On a
  device without Arial or Menlo (some Android builds) the fallback is the generic sans-serif or monospace, still far
  closer than Times. Guard: two more keys in `cls_problems()` (`mono_face`, `mono_stack`), four planted defects.
* **Not done:** the 5-reader "find the page for X" check needs people; run it after the release.

## 5b. Home-page audit and template review (2026-11-29, plan only)

Measured in the app's built-in browser on the local build (`docs/dev/index.html`), phone width 375px unless noted.
CLS on the home page: 0.

| ID | Finding | Evidence |
|---|---|---|
| H1 | **Two body fonts.** litera's Sass sets `p` to Georgia, which beats the bslib `base_font` (Inter); paragraphs are serif, lists and tables Inter | computed `main p`: `Georgia, Cambria, ...`; `main li`, `main td`: `Inter, "Inter Fallback", ...` |
| H2 | **Long page.** 5,444px, about 6.7 phone screens, 650 words, 171 links (dplyr: 4,451px, 773 words) | `scrollHeight` |
| H3 | **"Pick your model" starts on the third screen.** The H1 wraps to 4 lines beside the logo and the badges to 2 | screenshot |
| H4 | **The lower page repeats the sidebar.** Contributing, Code of Conduct, License, Citation, Contact; Development status overlaps the sidebar's dev status | H2 list |
| H5 | **Install code scrolls sideways** on a phone | screenshot |
| H6 | **Meta description is generic** ("S7-based infrastructure ... Foundation package ...") and names no task | `_pkgdown.yml` `home: description` |
| H7 | **"In one line" callout is all italics** | screenshot |
| ok | Icon-only navbar links carry `aria-label` (Home, GitHub); logo `alt=""` is acceptable (decorative, the H1 names the package) | DOM check |

**Template review.** Keep pkgdown on Bootstrap 5: altdoc or a plain Quarto site would drop the reference index, the
pkgdown workflow and the docs guards in `test-docs-release.R`. Drop the litera Bootswatch theme and keep the bslib
variables (the tidyverse pattern: own fonts, no Bootswatch), which fixes H1 and removes one font download; `flatly` or
`cosmo` are the fallback if a Bootswatch theme is wanted. Exemplars: dplyr's home page has 7 H2s and a 3-item navbar;
marginaleffects has 4 H2s and sends readers to its book and docs. Both keep governance text off the home page.

**Suggested batches** (docs-only tier, one PR each):

| Batch | Content | Gate (planted defect) | Size |
|---|---|---|---|
| A | H1: drop `bootswatch: litera`, re-measure CLS (paragraphs then load in the Inter fallback); H4: move the five governance sections and Development status off the README (sidebar and Project menu cover them); H3: short H1 (`home: title`); H5: `white-space: pre-wrap` on `.template-home pre` below 768px; H6: a task-led description | README guard: none of the five governance H2s; page under 4 phone screens; computed check that `p` is not serif | S |
| B | "Pick your model" as a 4-to-6 card grid right after the 60-second example; H7: plain text in the callout | guard: the grid appears within the first 60 README lines | M |
| C | Optional hero band (tagline, install line, "Where to start" button) | guard: the band opens by line 20 and closes before Install, with the start-here button; hero colors reach 4.5:1 | M |

**Batch A result (2026-11-29, local build, built-in browser at 375 x 812).** `bootswatch: litera` removed; README H1 is
`# medfit` (the `<title>` keeps the long name); the six governance sections are gone from the README, with Contributing
and the Code of Conduct moved to `.github/CONTRIBUTING.md` and linked from the sidebar (`community`); home code wraps
(`pre-wrap`, `overflow-wrap: anywhere`, `hyphens: none`); task-led description in `<meta>` and `og:description`.
Measured: `main p` and `li` compute to Inter (Georgia gone), H2 to Montserrat; CLS 0; no horizontal scroll; the
install block no longer overflows. Height 5,444 to 4,354px, 6.7 to **5.36 phone screens: the under-4 gate is not met**.
What remains is content: "Pick your model" alone is 933px and starts at about 2.1 screens. That gate moves to batch B,
whose card grid replaces that section. Guards in `test-docs-release.R`: `governance_problems()` (no governance H2,
`community` in the sidebar, the CONTRIBUTING file exists) and `theme_problems()` (no Bootswatch theme), each with
planted defects.

**Batch B result (2026-11-29, local build, built-in browser at 375 x 812).** "Pick your model" is a six-card grid (one
mediator, binary or count, several mediators, clusters, lavaan or latent, missing data) at README line 50: a plain list
inside `<div class="model-grid">`, so GitHub shows a list and the site shows two columns on a phone and three from 768px
(`pkgdown/extra.scss`). H7: the "In one line" callout is a plain paragraph, with the Where to start link folded into it.
To clear the gate, the install text after the code block is now one line (the four-line CRAN blockquote is gone; its
"what changed" link stays), the "What changed since CRAN 0.3.2" bullet under When something fails is dropped (the same
link is in Install), five `<details>` summaries are short enough for one line, and collapsed rows are tighter on the
home page. Measured: height 4,354 to 3,224px, 5.36 to **3.97 phone screens: the under-4 gate is met** (limit 3,248px);
"Pick your model" starts at 1,347px (2.1 to 1.66 screens); CLS 0; no horizontal scroll; desktop grid three columns. Guard
in `test-docs-release.R`: `model_grid_problems()` (the grid opens by line 60, closes, and has at least four
`articles/model-*.html` cards), with planted defects for no grid, a late grid, three cards and an unclosed div.

**Batch C result (2026-11-29, local build, built-in browser at 375 x 812 and desktop).** The intro and "In one line"
paragraphs are merged into one tagline inside `<div class="home-hero">`, followed by the Where to start link on a line of
its own; on the site the band is tinted (`#f4f7fb`) and the link is a button (white on `#0054AD`), and on GitHub it is a
paragraph and a link. The install code stays under `## Install`, not in the band: five pages and the navbar link to
`#install`, and the guide-pages test requires that heading id. Measured: height 3,224 to **3,198px (3.94 phone
screens)**; CLS 0; no horizontal scroll; the band clears the floated logo (`display: flow-root`). Guards in
`test-docs-release.R`: `hero_problems()` (the band opens by line 20, closes before `## Install`, names `med()`, and
holds the start-here link alone on a line) and `hero_contrast_problems()` (button colors against white, band text and
links against the tint, at 4.5:1), with planted defects for each failure.

## 5c. Next gap: split `methods` (G5 follow-up, 2026-11-29, done)

**Done:** PR #584, squash-merged into `dev` as `adf3818d`. `methods` is 689 lines and `methods-sem` 690. The first
crawl found one same-page link whose target had moved (`#products-and-observed-information`); after the fix the
re-crawl showed 84 pages and 0 broken links, the planted `methods.html#constraints` link was reported, and
`test-docs-release.R` passed (134, 0 failed). The plan below is kept as written.

**Status of everything else.** Stages 0 to 5 and batches A to C are done. Two items wait for the release: the 5-reader
"find the page for X" check and a Lighthouse SEO re-measure on the indexed release site (dev builds carry `noindex`).
The one open item G5 names itself is the split: "split `methods` by model class if it stays over 1,000 lines". It is
1,330 lines today. `extraction` (1,018) is also over that limit but G5 does not name it, so it is a follow-up and not
part of this stage.

**Cut.** `## The sem engine {#native-sem-engine}` runs from line 641 to 1292 (652 lines, about half the page). It moves
to a new `methods-sem.qmd`, "Methods and formulas: the sem engine". `methods` keeps notation, the model classes, the
covariance, the delta method, the bootstrap, the engines table and the references (about 690 lines). The sem section
cites its references, so the new page gets its own `## References` with only the entries it uses.

**Inbound links.** 16 deep links in 10 articles point to `methods.html#...`, and 13 of them land in the sem section:
`#constraints` (3), `#fiml-source-intervals` (4), `#bounded-fiml`, `#mlr-scaled`, `#mean-structure`,
`#fixed-exogenous-moments`, `#products-and-observed-information` and `#nonzero-product-branches`. Three stay:
`#two-level-mediation-1-1-1` (2) and `#several-parallel-mediators-experimental`, both in the two-level section. The
sem section has 3 of the page's 6 code chunks. Each moved link is rewritten to
`methods-sem.html#<same id>`, and every heading id is kept as it is. `NEWS.md`, `man/` and `tests/` have no
`methods.html#` links. Links outside this repo can't be fixed: released Rd pages, the sibling packages' docs and the
book. pkgdown `redirects:` works per page, not per anchor. So `methods` keeps a three-line stub
`## The sem engine {#native-sem-engine}` that points to the new page, and the old anchors that matter most still land
on a heading.

**Steps (one PR, docs-only tier, a new `feature/` branch from `dev`):**

1. Create `methods-sem.qmd` with these parts:
   - front matter: `title`, `description:` and the setup chunk copied from `methods`;
   - a `**Use this when:**` lead;
   - an "On this page" `.page-map` with 5 to 7 links (the page is over 600 lines);
   - the moved section, with its headings raised one level;
   - its own References;
   - a `{.next-action}` block.
2. In `methods`, replace the section with the stub. If the map links to the moved section, repoint that entry. Check
   that the setup chunks still define everything the remaining chunks use.
3. Rewrite the 13 moved links in the 10 articles.
4. Add the page to `_pkgdown.yml`:
   - the "How medfit works" navbar group, after "Methods and formulas" (6 to 7 links, at the cap);
   - the `articles:` index next to `articles/methods`.
5. Point `test-restore-docs.R` at `methods-sem.qmd`. The `k =` and status `-4` text moves with the section. The
   cookbook and refcard tests read cluster text, which stays in `methods`.
6. In `CLAUDE.md`, change "every formula lives in `vignettes/articles/methods.qmd`" to name both pages.

**Gate (each can fail):**

- `python3 scripts/check-site-links.py docs/dev` with 0 broken links. It already checks each `#fragment` against the
  target page's ids. Planted defect: a link to `methods.html#constraints` left in one article must be reported as a
  missing anchor.
- `test-docs-release.R` must stay green on both pages. It checks:
  - the page map (`page_map_problems()`);
  - `description:`;
  - the "Use this when" lead;
  - the Next block;
  - navbar group size.

  Planted defects:
  - a map entry for a moved heading left in `methods` must fail as "no section";
  - `methods-sem` without a map must fail.
- `test-restore-docs.R` must pass against the new file and fail when it is pointed back at `methods.qmd`.
- `pkgdown::build_site()` must finish with no warning, and `methods` must be under 1,000 lines (`wc -l`).

**Size:** M. This is mostly moving text. The risk is chunk dependencies across the cut and the anchor rewrites, and the
crawl catches the anchors.

## 5d. Parked for the next session (2026-11-29)

| # | Item | Why it waits | Size |
|---|---|---|---|
| K1 | Split `extraction` (1,018 lines, over the G5 limit of 1,000) the way `methods` was split: same gate (`check-site-links.py` with 0 broken links plus a planted stale anchor, the page-map and Next guards) | G5 does not name it; one split per PR | M |
| K2 | The 5-reader "find the page for X" check | needs the released site and readers | S |
| K3 | Lighthouse SEO re-measure on the root site | `dev/` builds carry `noindex`; wait for the next release build | S |
| K4 | Check that the root site still serves after the next release deploy and `dev/` survives it (the #582 split, `clean-exclude: dev/`) | only a release build exercises that branch of the deploy step | S |

Start with K1. K2 to K4 belong to the next release checklist.

## 6. Out of scope

Theme changes beyond contrast, new content, and the private book. CRAN-facing text is unchanged.
