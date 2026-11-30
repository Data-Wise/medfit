# Proposal: site gap analysis and an ADHD-friendly redesign (2026-11-29)

Status: **stages 0 to 4, the local stage 5 checks, batches A to C and the `methods` split are on `dev`** (#582, #583, #584; the
`dev/` site was redeployed from `adf3818d` at the end of the session). Section 5d records the local K1 implementation and outstanding release checks. Builds on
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

The stage table records the original sequence. The results below supersede its estimates.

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

**Status when #584 was prepared.** Stages 0 to 4, the local stage 5 checks and batches A to C were complete. Two items wait for the release: the 5-reader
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

## 5d. Remaining website work

### K1. Shorten the route from a fitted model to its extracted effects

Keep `extraction.html` as the entry point for readers who already have a fit. Use the existing
`model-interaction.html` for the four-way decomposition walkthrough. This gives readers one place
to learn what the components mean while keeping the extraction calls easy to find.

1. Compare the two articles example by example. Keep the fitted lm/glm and lavaan extraction calls
   easy to reach from the extraction page. Preserve the lavaan product-column and mean-structure
   requirements, the reference mediator level, engine-specific limits, and the distinction between
   fitting with regmedint and extracting from an existing fit. Keep the native SEM syntax example
   reachable. Transfer unique material before removing duplicate prose or examples.
2. Keep a short four-way section at its existing fragment and link directly to the corresponding
   worked examples. Inventory the old rendered subsection IDs before editing. For each moved
   subsection, retain a meaningful landing point and onward link on the original page. Keep the
   map and “Which section do I need?” table usable on both desktop and phone. The existing article
   index and seven-link “How medfit works” menu already expose the entry points.
3. Build both articles in fresh R sessions. The extraction examples load medfit, generics and
   lavaan in different chunks. Use explicit namespaces or local setup for code moved across pages.
   Exercise suggested-package examples with the package available and check the existing optional
   path. Inspect rendered results for unexpected errors, distinguishing the intentional error example.
4. Build the local pkgdown site, run the article metadata postprocessor, then run the
   `test-docs-release.R` checks and `python3 scripts/check-site-links.py docs/dev`. Require zero
   broken internal targets. In a disposable copy, break an actual rendered onward link and confirm
   the crawler identifies the missing fragment. Directly open the inventoried old URLs and follow
   their onward links. Record the build revision, source lengths, checks, and observed destinations.
   The source-length goal is under 1,000 lines for extraction. Reader access and example coverage
   determine which material can move.

### Checks at the next authorized release

| Order | Check | Evidence to record |
|---|---|---|
| K4 first | Before deployment, record the dev homepage and a dev article's identifying content and revision. After the authorized release deploy, open the root and dev homepages and representative articles. Crawl the root with `--exclude dev/` and crawl `dev/` separately. | Release workflow run and revision, correct release version at root, pre-deploy dev content still served at its original URLs, both crawl results. A successful HTTP response alone can also be a redirect or the wrong version. |
| K3 | Once K4 confirms the released pages, run mobile Lighthouse on root home and `model-simple` with the earlier settings. Inspect robots directives and rendered descriptions. | Final URLs, tool version, SEO, accessibility, and CLS across repeated cold runs. Compare with the dated local measurements above and investigate regressions, including CLS above 0.1. |
| K2 | Give five readers the same tasks on the verified release, starting from the home page without coaching. For example, ask where to start with fitted lm models and where to find the lavaan interaction example. Define acceptable destinations before the sessions. | Record first choice, destination reached, help needed, and recurring wrong turns per task. Report the five observations and any follow-up edit. Keep this item pending until people have participated. |

### Adversarial review of the original closeout

| Finding at `34d634c2` | Why the original gate could pass | Revision |
|---|---|---|
| The stage 5 summary claimed completion while its results deferred reader testing and release SEO. | Local measurements cannot establish either result. | The headline now identifies the completed local checks. K2 and K3 have separate release evidence. |
| Copying the methods split literally would add another article to a seven-link group. The existing interaction article already covers several of the same routes. | Shorter source files alone could increase the number of places a reader must search. | Consolidate shared explanation into the existing article and retain extraction-specific examples and entry points. |
| The four-way section contains both same-page navigation targets and calls such as unqualified `sem()` that rely on earlier chunks. | A crawl follows discoverable links. It cannot verify an old bookmark omitted from the new navigation or the correctness of a rendered example. | Inventory old fragments, follow them directly, and execute each article independently. |
| The release workflow uses `clean-exclude: dev/`. Root and dev can both return HTML even if they serve the same version. | Green crawls establish reachability without identifying which build survived. | Compare version and content before accepting K4, then measure the verified release. |

Review basis: `vignettes/articles/extraction.qmd`, `vignettes/articles/model-interaction.qmd`,
`_pkgdown.yml`, `tests/testthat/test-docs-release.R`, and the pkgdown and site-links workflows.
K1 was implemented locally on `codex/finish-website`, based on plan commit `19c15d0f`.
The extraction source went from 1,018 to 910 lines. The interaction guide is 262 lines.
The local pkgdown build completed, and the crawl reached 85 pages with zero broken links.
A disposable copy with a broken onward link failed on its missing fragment.
Chrome at 375 and 1,280 px found all 36 prior extraction headings and followed the four links
to the interaction guide. Neither page overflowed horizontally. The installed regmedint example
returned agreement with the glm example. A separate render with the availability check forced
to false skipped the optional examples.

### K4 release verification, 2026-11-29

The release workflow published medfit 0.22.0 from `e419c1f7`. The root homepage and
`articles/model-simple.html` both served version 0.22.0 and matched the corresponding
files at Pages revision `490c51a8` byte for byte. [Release workflow run](https://github.com/Data-Wise/medfit/actions/runs/46342347310)

The entire `dev/` tree had the same Git tree ID (`215be25f481a6920d0bee7426f4d0dc615e5b36c`)
at the pre-release Pages revision `3573cf81` and after both release deployments.
The live dev homepage and model-simple article matched those files and displayed
0.21.3.9000. Separate crawls of the root (excluding `dev/`) and `dev/` each checked
85 pages and found zero broken links. K4 is complete. K3 (mobile Lighthouse)
and K2 (five-reader navigation check) remain open.

### K3 release measurements, 2026-11-29

Three cold Lighthouse navigations per page alternated between the homepage and article.
Each used a fresh headless Chrome 159 session with storage reset enabled. Lighthouse
13.4.1 used its default mobile emulation (412 × 823 CSS pixels, device scale factor
1.75) and simulated throttling. All six runs finished at the requested release URL
with no Lighthouse run warnings. The earlier local mobile measurements are in section 5.
That record does not identify the earlier Lighthouse version.

| Release page (final URL) | Accessibility, local → release | SEO, local → release | CLS, local after font fixes | Release CLS, runs 1 / 2 / 3 |
|---|---|---|---:|---|
| [Homepage](https://data-wise.github.io/medfit/) | 100 → 96 in all three | 63 → 100 in all three | 0.013 | 0.021196 / 0.002725 / 0.002725 |
| [Simple mediation](https://data-wise.github.io/medfit/articles/model-simple.html) | 100 → 100 in all three | 54 initially, 63 after fixes → 100 in all three | 0 in both runs | 0.000007 / 0.000007 / 0 |

**Accessibility.** The only failed accessibility audit was the homepage touch-target
size check. In all three runs the “latent mediator” link in the model grid measured
99 × 17 CSS pixels with 21.8 pixels of safe clickable space. Lighthouse expects at
least 24 pixels. Increase the link’s height or its separation from neighboring links,
then repeat the mobile audit.

**SEO.** Both release pages passed Lighthouse’s crawlability and meta-description
checks on every run. The homepage description covers fitting models and extracting
effects. The article description names the paths, indirect effect and interval.
Neither response had an X-Robots-Tag header or a robots meta directive. The host’s
robots.txt lists a sitemap and has no disallow rule. The earlier dev build used noindex.

**Layout shift.** Every release run was below the plan’s 0.1 threshold. The largest
homepage shift exceeded the post-fix local value by about 0.008. Lighthouse attributed
that shift to the pkgdown workflow badge loading above the Install section. The other
two homepage runs were below the local value. The article stayed within 0.000007
of its local zero. K3 measurement is complete. The homepage touch target remains
open for repair, and K2 still requires five readers.

### K3 homepage repair, verified locally

The mobile model-grid links now have a minimum height of 24 CSS pixels. In the
first three cold runs, accessibility reached 100 each time, but one CLS result
was 0.104. Lighthouse attributed the movement to workflow badges loading above
Install. The mobile stylesheet now reserves badge widths before the images load.
Three fresh Lighthouse 13.4.1 runs against the rebuilt release-mode homepage
then scored 100 for accessibility, passed the target-size audit and measured
CLS 0 in every run. These measurements are from the worktree preview.

### Live development deployment, 2026-11-29

The pkgdown workflow deployed `dev` commit `bcd5b006` to `/dev/` at Pages revision
`64223018`. The live homepage reports version 0.22.0.9000, and its stylesheet
matched the published file containing the touch-target repair. [Deployment run](https://github.com/Data-Wise/medfit/actions/runs/46348959201)

Three cold mobile Lighthouse 13.4.1 runs on the live development homepage each
scored 100 for accessibility, passed the touch-target audit, and measured cumulative
layout shift of 0 (threshold 0.1). Best practices scored 100 in all three runs.
Performance scored 72, 71, and 72 in run order. SEO scored 66 in each run.
The development homepage carries a `noindex` directive. [Development homepage](https://data-wise.github.io/medfit/dev/)

The deployment changed only the `dev/` subtree between Pages revisions `490c51a8`
and `64223018`. The live release homepage and simple-mediation article still served
0.22.0 and matched their pre-deployment files byte for byte. A separate crawl of
the release site, excluding `dev/`, checked 85 pages and found zero broken links.
[Release homepage](https://data-wise.github.io/medfit/) · [Simple mediation](https://data-wise.github.io/medfit/articles/model-simple.html)

### K4 development deployment after 0.22.1, 2026-11-29

The pkgdown workflow published `dev` commit `427c5e77` to `/dev/` at Pages revision
`7899c909`. The live development homepage showed 0.22.1.9000. Its link crawl checked
85 pages and found zero broken links. [Deployment run](https://github.com/Data-Wise/medfit/actions/runs/46360322553)

The live release homepage still showed 0.22.1. The separate root crawl excluded
`dev/`, checked 85 pages, and found zero broken links.

### K2 five-reader navigation check — moderator guide

**Prepared for the 0.22.0 release.** Run individual sessions with five readers who
know basic R model fitting. Use reader IDs R1–R5 and a working copy of the
[recording sheet](K2-reader-sessions.xlsx). All ten task observations are pending.

**Start each task at the [release homepage](https://data-wise.github.io/medfit/).**
Show only the homepage and read one prompt aloud. Keep the destination key and
sheet with the moderator. Say, “We’re testing whether the site helps you find an
example. Browse as you normally would, including site search. Show me the example
you would use, or tell me when you would stop looking.” Use the order on the sheet.
R1, R3 and R5 start with A. R2 and R4 start with B. Reset to the homepage between
tasks because the examples can be found in the same article.

#### Reader prompts

**A · Two fitted models.** “You have already fitted two models with R’s
`lm()`, one for a mediator and one for an outcome. Where on this site would you
find an example that uses those two fitted objects to get an indirect effect?”

**B · A lavaan interaction.** “Your outcome model in lavaan includes a
treatment-by-mediator interaction. Where on this site would you find a worked
example showing how to use that fit to get the four parts of the effect?”

#### Destination key for the moderator

| Task | Accept when the reader points to this evidence | Verified release destinations |
|---|---|---|
| A | Code passes both fitted linear models to medfit and obtains the indirect effect. In the simple-mediation article, the effect call follows the fitting example under “Reading the result.” | [Simple mediation, Route 3](https://data-wise.github.io/medfit/articles/model-simple.html#route-3-models-you-already-fitted) or [Model Extraction, Simple Mediation](https://data-wise.github.io/medfit/articles/extraction.html#simple-mediation) |
| B | The worked lavaan example fits the product predictor, passes the fit and product name to `extract_mediation()`, and calls `decompose()`. | [Model Extraction, Interaction with lavaan](https://data-wise.github.io/medfit/articles/extraction.html#interaction-with-lavaan) |

Accept any route to the evidence, including scrolling, an in-page link or search.
An article title, search result or page of formulas alone is an intermediate stop.
If a reader finds an unlisted release example meeting the same criterion, record
its URL and section so the same rule can be applied to all five readers.

#### Recording and scoring

1. Capture the first deliberate navigation action verbatim, including the menu
   label or search query. If the reader scrolls before clicking, note both. At the
   stopping point, record the final URL and section even if it was a wrong turn.
2. Let the reader work unaided. If they ask for a hint, record the request and
   their location first. If they want to continue with help, offer the same cue
   for either task: “Try the site search using words from the task.” Record any
   assistance given. End when they identify an example or say they would stop.
3. Choose **Unaided** for a qualifying example reached without a navigation cue,
   **With help** for one reached after a cue, **Not found** for an attempted task
   ending elsewhere, or **Not attempted** for a task that did not start. For a
   completed observation without help, enter “None” in the help column. Leave
   future sessions blank.
4. After all sessions, report each outcome count by task, group recurring first
   clicks and wrong turns by label, and cite reader IDs for each pattern. Record
   any proposed navigation edit and the observation that prompted it. Keep K2
   pending until actual reader observations are available.

## 6. Out of scope

Theme changes beyond contrast, new content, and the private book. CRAN-facing text is unchanged.
