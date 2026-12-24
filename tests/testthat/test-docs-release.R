# Release-docs gates (ADR-docs-release-pipeline-2026-11-12, decisions RD-4 to RD-9).
# Each gate is a pure function over text, run on the real files and on a planted
# defect that must make it report a problem. Skips when the source tree is absent
# (installed or built package).

root_path <- function(...) testthat::test_path("..", "..", ...)
have_tree <- function() {
  file.exists(root_path("DESCRIPTION")) && dir.exists(root_path("vignettes", "articles")) &&
    file.exists(root_path("NEWS.md"))
}
read_lines <- function(...) readLines(root_path(...), warn = FALSE)

desc_version <- function() read.dcf(root_path("DESCRIPTION"), fields = "Version")[1L, 1L]
# a release version has three parts; a development version carries a fourth (0.17.0.9000)
is_release <- function(v) length(strsplit(v, "[.-]")[[1L]]) == 3L

# Whole words (`\\b`); the two words may be split by spaces, a hyphen or one hard wrap (LF or CRLF), with
# indentation and blockquote markers ("development\n> > version"), but not by a blank line. Compiled with
# perl = TRUE wherever it is used.
stale_words <- paste0(
  "\\bdevelopment(?:[ \\t]+|-|[ \\t]*\\r?\\n[ \\t]*(?:>[ \\t]*)*)version\\b|",
  "\\bunreleased\\b"
)

# RD-4: NEWS opens with a heading for the version, and that section no longer says
# "unreleased" or "development version" once the version is a release
news_problems <- function(lines, v) {
  heads <- grep("^# ", lines)
  if (!length(heads) || lines[heads[1L]] != paste0("# medfit ", v)) {
    return(sprintf("NEWS.md does not open with '# medfit %s'", v))
  }
  end <- if (length(heads) > 1L) heads[2L] - 1L else length(lines)
  # one string, so the pattern also sees a phrase split across a line break
  top <- paste(lines[heads[1L]:end], collapse = "\n")
  at <- regexpr(stale_words, top, ignore.case = TRUE, perl = TRUE)
  if (is_release(v) && at > 0L) {
    return(paste("NEWS top section has stale wording:", gsub("\\s+", " ", substr(top, at, at + 59L))))
  }
  character()
}

# RD-5: pages that name the version they document name the DESCRIPTION version, and a
# release leaves no "development version"/"unreleased" in README or articles
prose_problems <- function(texts, v) {
  bad <- character()
  for (n in names(texts)) {
    pat <- "\\b(documents|describes|uses?) medfit [0-9]+(\\.[0-9]+){2,3}"
    claims <- regmatches(texts[[n]], gregexpr(pat, texts[[n]]))[[1L]]
    wrong <- claims[!grepl(paste0(" ", v, "$"), claims)]
    if (length(wrong)) bad <- c(bad, sprintf("%s says '%s', DESCRIPTION is %s", n, wrong[1L], v))
    if (is_release(v) && grepl(stale_words, texts[[n]], ignore.case = TRUE, perl = TRUE)) {
      bad <- c(bad, sprintf("%s has 'development version' or 'unreleased' in a release", n))
    }
  }
  bad
}

# RD-6: README carries a "What's new in <version>" block, and CITATION takes the version from DESCRIPTION
home_problems <- function(readme, citation, v) {
  bad <- character()
  if (!any(grepl(paste0("What's new in ", v), readme, fixed = TRUE))) {
    bad <- c(bad, sprintf("README has no \"What's new in %s\"", v))
  }
  from_desc <- any(grepl("meta$Version", citation, fixed = TRUE)) ||
    any(grepl("medfit_field(\"Version\")", citation, fixed = TRUE))
  if (!from_desc || any(grepl("version [0-9]+\\.[0-9]+", citation))) {
    bad <- c(bad, "inst/CITATION does not take its version from DESCRIPTION")
  }
  bad
}

# RD-7: CLAUDE.md "Current status" names the version, and .STATUS' newest 40 lines mention it
status_problems <- function(claude, status, v) {
  bad <- character()
  line <- grep("^\\*\\*Current status:\\*\\*", claude, value = TRUE)
  if (length(line) != 1L || !grepl(v, substr(line, 1L, 160L), fixed = TRUE)) {
    bad <- c(bad, sprintf("CLAUDE.md 'Current status' does not name %s in its first 160 characters", v))
  }
  if (!any(grepl(v, utils::head(status, 40L), fixed = TRUE))) {
    bad <- c(bad, sprintf(".STATUS: none of the newest 40 lines mention %s", v))
  }
  bad
}

# RD-8: the FIML caveat is on the home page and on the FIML page, one sentence each (a marker, not a count of pages)
caveat <- "not statistically admitted"
# README layout (site redesign G7): the model picker sits near the top and a new reader is sent to Where to start
readme_layout_problems <- function(readme, pick_by = 60L, start_by = 25L) {
  bad <- character()
  pick <- grep("^## Pick your model", readme)
  if (!length(pick) || pick[1L] > pick_by) {
    bad <- c(bad, sprintf("README: '## Pick your model' is not in the first %d lines", pick_by))
  }
  if (!any(grepl("articles/start-here\\.html", utils::head(readme, start_by)))) {
    bad <- c(bad, sprintf("README: no link to start-here.html in the first %d lines", start_by))
  }
  bad
}
# Home-page audit batch B: the model picker is a card grid (a list inside <div class="model-grid">) that opens within
# the first `by` lines and carries at least `min_cards` model-page links
model_grid_problems <- function(readme, by = 60L, min_cards = 4L) {
  open <- grep('^<div class="model-grid">', readme)
  if (!length(open)) return("README: no <div class=\"model-grid\"> card grid")
  bad <- character()
  if (open[1L] > by) bad <- sprintf("README: the model card grid opens after line %d", by)
  close <- grep("^</div>", readme)
  close <- close[close > open[1L]]
  if (!length(close)) return(c(bad, "README: the model card grid is not closed"))
  body <- readme[open[1L]:close[1L]]
  cards <- sum(grepl("^- \\[.*articles/model-[a-z-]+\\.html", body))
  if (cards < min_cards) {
    bad <- c(bad, sprintf("README: the model card grid has %d cards, fewer than %d", cards, min_cards))
  }
  bad
}
# Home-page audit batch C: a hero band (<div class="home-hero">) opens within the first `by` lines, closes before
# "## Install", and holds the med() tagline and the start-here link alone on its last line (the button)
hero_problems <- function(readme, by = 20L) {
  open <- grep('^<div class="home-hero">', readme)
  if (!length(open)) return("README: no <div class=\"home-hero\"> band")
  bad <- character()
  if (open[1L] > by) bad <- sprintf("README: the hero band opens after line %d", by)
  close <- grep("^</div>", readme)
  close <- close[close > open[1L]]
  install <- grep("^## Install", readme)
  if (!length(close) || (length(install) && close[1L] > install[1L])) {
    return(c(bad, "README: the hero band is not closed before '## Install'"))
  }
  body <- readme[open[1L]:close[1L]]
  if (!any(grepl("`med()`", body, fixed = TRUE))) bad <- c(bad, "README: the hero band does not name med()")
  if (!any(grepl("^\\[[^]]+\\]\\([^)]*articles/start-here\\.html\\)$", body))) {
    bad <- c(bad, "README: the hero band has no start-here link on a line of its own")
  }
  bad
}
# The hero button is white on the band's button colors; the band text and links sit on its tint. 3-digit hex is not
# read by contrast_problems(), so these pairs are checked here.
hero_contrast_problems <- function(scss, text = c("#373b3e", "#0054AD")) {
  rules <- grep("home-hero", scss, value = TRUE)
  bgs <- unlist(regmatches(rules, gregexpr("(?<=background: )#[0-9a-fA-F]{6}", rules, perl = TRUE)))
  if (length(bgs) < 2L) return("extra.scss: no hero band and button backgrounds")
  tint <- bgs[1L]
  low <- c(bgs[-1L][vapply(bgs[-1L], contrast, numeric(1), b = "#ffffff") < 4.5],
           text[vapply(text, contrast, numeric(1), b = tint) < 4.5])
  if (length(low)) paste("hero colors below 4.5:1:", paste(low, collapse = " ")) else character()
}
# Home-page audit H4: governance sections live in the sidebar and .github/CONTRIBUTING.md, not as README H2s
governance_h2 <- c("Development status", "Contributing", "Code of Conduct", "License", "Citation", "Contact")
governance_problems <- function(readme, sidebar, contributing_exists) {
  h2 <- sub("^## +", "", grep("^## ", readme, value = TRUE))
  hit <- intersect(trimws(h2), governance_h2)
  as.character(c(
    if (length(hit)) sprintf("README repeats the sidebar: ## %s", hit),
    if (!"community" %in% sidebar) "home sidebar structure lacks 'community' (the CONTRIBUTING link)",
    if (!contributing_exists) ".github/CONTRIBUTING.md is missing"
  ))
}
# Home-page audit H1: a Bootswatch theme (litera) set paragraphs in Georgia over base_font, two body fonts
theme_problems <- function(template) {
  if (!is.null(template$bootswatch)) sprintf("template sets bootswatch: %s (overrides base_font)", template$bootswatch)
  else character()
}
caveat_problems <- function(readme, fiml) {
  as.character(c(
    if (!any(grepl(caveat, readme, fixed = TRUE))) "README lacks the FIML caveat",
    if (!any(grepl(caveat, fiml, fixed = TRUE))) "model-fiml.qmd lacks the FIML caveat"
  ))
}

# RD-9: layout rules. Next block and hidden setup on each model page (the five sem engine pages included since
# 0.18.0); navbar at most 8 items; contrast of the navbar CSS
page_problems <- function(pages) {
  bad <- character()
  for (n in names(pages)) {
    p <- pages[[n]]
    if (!any(grepl("{.next-action}", p, fixed = TRUE))) bad <- c(bad, paste(n, "has no Next block"))
    i <- grep("#| label: setup", p, fixed = TRUE)
    if (length(i) && !any(grepl("#| include: false", p[i[1L]:min(i[1L] + 2L, length(p))], fixed = TRUE))) {
      bad <- c(bad, paste(n, "shows its setup chunk output"))
    }
  }
  bad
}
navbar_problems <- function(yml, max_items = 8L) {
  m <- regmatches(yml, regexpr("left: +\\[[^]]*\\]", yml))
  n <- length(strsplit(sub("left: +\\[", "", sub("\\]$", "", m)), ",")[[1L]])
  if (n > max_items) sprintf("navbar has %d items, limit %d", n, max_items) else character()
}
# every article is in exactly one navbar menu and every menu link resolves; `shared` pages (the model picker is both
# the Start entry and the head of the Models menu) may appear twice
menu_problems <- function(components, left, articles, shared = "models") {
  bad <- character()
  seen <- list()
  for (m in left) {
    items <- components[[m]]$menu
    for (i in items) {
      h <- i$href
      if (is.null(h) || !grepl("^articles/[a-z0-9-]+\\.html", h)) next
      pg <- sub("\\.html.*$", "", sub("^articles/", "", h))
      if (!pg %in% articles && pg != "index") bad <- c(bad, paste(m, "links to a missing article:", pg))
      seen[[pg]] <- unique(c(seen[[pg]], m))
    }
  }
  for (pg in names(seen)) {
    if (length(seen[[pg]]) > 1L && !pg %in% shared) {
      bad <- c(bad, paste(pg, "is in menus", paste(seen[[pg]], collapse = " and ")))
    }
  }
  miss <- setdiff(articles, c(names(seen), "index"))
  if (length(miss)) bad <- c(bad, paste("in no menu:", paste(miss, collapse = ", ")))
  bad
}
# a menu group (the links between two divider rows) holds at most `max_links` links (ADHD proposal P5)
group_problems <- function(components, max_links = 7L) {
  bad <- character()
  for (m in names(components)) {
    items <- components[[m]]$menu
    if (is.null(items)) next
    grp <- cumsum(vapply(items, function(i) grepl("^─+$", i$text %||% ""), logical(1)))
    n <- tapply(vapply(items, function(i) !is.null(i$href), logical(1)), grp, sum)
    for (g in names(n)[n > max_links]) {
      bad <- c(bad, sprintf("menu %s group %s has %d links, limit %d", m, g, n[[g]], max_links))
    }
  }
  bad
}
# the Cookbook menu's "(1-4)", "(9, 10, 23, 24)" labels name every recipe 1..n exactly once
recipe_menu_problems <- function(texts, n) {
  lab <- regmatches(texts, regexpr("\\(([0-9, -]+)\\)$", texts))
  parts <- trimws(unlist(strsplit(gsub("[()]", "", lab), ",")))
  nums <- unlist(lapply(parts, function(p) {
    r <- as.integer(strsplit(p, "-")[[1L]])
    seq(r[1L], r[length(r)])
  }))
  bad <- character()
  miss <- setdiff(seq_len(n), nums)
  dup <- unique(nums[duplicated(nums)])
  if (length(miss)) bad <- c(bad, paste("recipes in no Cookbook menu entry:", paste(miss, collapse = ", ")))
  if (length(dup)) bad <- c(bad, paste("recipes in two Cookbook menu entries:", paste(dup, collapse = ", ")))
  extra <- setdiff(nums, seq_len(n))
  if (length(extra)) bad <- c(bad, paste("Cookbook menu names missing recipes:", paste(extra, collapse = ", ")))
  bad
}
# every model page opens with a breadcrumb whose group is the Models-menu group that links the page (G4)
breadcrumb_problems <- function(pages, models_menu) {
  grp <- ""
  where <- character()
  for (i in models_menu) {
    if (is.null(i$href)) {
      if (!grepl("^─+$", i$text %||% "")) grp <- i$text
    } else {
      where[sub("^articles/(.*)\\.html.*$", "\\1", i$href)] <- grp
    }
  }
  bad <- character()
  for (p in names(pages)) {
    bc <- grep('<p class="breadcrumb-line">', pages[[p]], value = TRUE, fixed = TRUE)
    if (!length(bc)) {
      bad <- c(bad, paste(p, "has no breadcrumb"))
      next
    }
    seg <- trimws(strsplit(sub("</p>.*$", "", sub("^.*</a>", "", bc[[1L]])), "&rsaquo;", fixed = TRUE)[[1L]])
    seg <- seg[nzchar(seg)]
    want <- unname(where[p])
    if (is.na(want)) bad <- c(bad, paste(p, "is not in the Models menu"))
    else if (length(seg) < 2L || seg[[1L]] != want) {
      bad <- c(bad, sprintf("%s breadcrumb group '%s', menu group '%s'", p, seg[1L], want))
    }
  }
  bad
}
# a page over `min_lines` opens with an "On this page" map (G5): a .page-map callout in its first 80 lines, 5 to 7
# links, each to a section heading of the page
map_exempt <- c(cookbook = "its 'Find your recipe' table, right after the At a glance callout, is the map")
page_map_problems <- function(pages, min_lines = 600L, exempt = names(map_exempt)) {
  bad <- character()
  for (p in setdiff(names(pages), exempt)) {
    x <- pages[[p]]
    if (length(x) <= min_lines) next
    s <- grep("^::: *\\{[^}]*\\.page-map", x)
    if (!length(s) || s[[1L]] > 80L) {
      bad <- c(bad, sprintf("%s has %d lines and no 'On this page' map in its first 80", p, length(x)))
      next
    }
    e <- s[[1L]] + which(x[-seq_len(s[[1L]])] == ":::")[1L]
    ids <- anchor_ids(x[s[[1L]]:e])
    if (length(ids) < 5L || length(ids) > 7L) bad <- c(bad, sprintf("%s map has %d links, want 5 to 7", p, length(ids)))
    heads <- x[outside_code(x) & grepl("^## +\\S", x)]
    anchors <- vapply(sub("^## +", "", heads), docs_heading_anchor, "") # nolint: object_usage_linter. (helper)
    dead <- setdiff(ids, anchors)
    if (length(dead)) bad <- c(bad, paste0(p, " map links to no section: ", paste(dead, collapse = ", ")))
  }
  bad
}
# the sem path on sem-quickstart lists the tutorial, then every model-sem page (G9)
sem_path_problems <- function(quick, sem_pages) {
  s <- grep("^::: *\\{[^}]*\\.sem-path", quick)
  if (!length(s)) return("sem-quickstart has no sem path callout")
  e <- s[[1L]] + which(quick[-seq_len(s[[1L]])] == ":::")[1L]
  hrefs <- sub("\\.html$", "", unlist(regmatches(quick[s:e], gregexpr("[a-z0-9-]+\\.html", quick[s:e]))))
  bad <- character()
  miss <- setdiff(sem_pages, hrefs)
  if (length(miss)) bad <- c(bad, paste("sem path omits", paste(miss, collapse = ", ")))
  tut <- match("sem-tutorial", hrefs)
  if (is.na(tut) || any(match(intersect(sem_pages, hrefs), hrefs) < tut)) {
    bad <- c(bad, "sem path lists a model page before the tutorial")
  }
  bad
}
# every article has a front-matter description (the search-result snippet, G6), 40 to 200 characters
description_problems <- function(pages) {
  bad <- character()
  for (p in names(pages)) {
    x <- pages[[p]]
    end <- which(x == "---")[2L]
    d <- if (is.na(end)) character() else grep("^description: ", x[seq_len(end)], value = TRUE)
    d <- gsub('^description: *"?|"? *$', "", d)
    if (!length(d) || !nzchar(d[[1L]])) bad <- c(bad, paste(p, "has no description"))
    else if (nchar(d[[1L]]) < 40L || nchar(d[[1L]]) > 200L) {
      bad <- c(bad, sprintf("%s description is %d characters, want 40 to 200", p, nchar(d[[1L]])))
    }
  }
  bad
}
lum <- function(hex) {
  rgb <- strtoi(substring(sub("#", "", hex), c(1, 3, 5), c(2, 4, 6)), 16L) / 255
  sum(c(0.2126, 0.7152, 0.0722) * ifelse(rgb <= 0.03928, rgb / 12.92, ((rgb + 0.055) / 1.055)^2.4))
}
contrast <- function(a, b) {
  x <- sort(c(lum(a), lum(b)), decreasing = TRUE)
  (x[1L] + 0.05) / (x[2L] + 0.05)
}
contrast_problems <- function(scss, bg = "#d9dadb", min = 4.5) {
  # Keep the original light-surface threshold for literal dark text colors.
  scss <- paste(scss, collapse = "\n")
  cols <- regmatches(scss, gregexpr("(?<=color: )#[0-9a-fA-F]{6}", scss, perl = TRUE))[[1L]]
  # The muted text previously had a literal color. Read its light-mode variable as well.
  light <- gsub("#[{][^}]*[}]", "", scss)  # omit SCSS interpolation inside the rule
  root <- regmatches(light, regexpr(":root *[{][^}]*[}]", light))
  muted <- regmatches(root, regexpr("(?<=--yz-muted: )#[0-9a-fA-F]{6}", root, perl = TRUE))
  cols <- c(cols, muted)
  if (!length(cols)) return("extra.scss sets no colors")
  low <- cols[vapply(cols, contrast, numeric(1), b = bg) < min]
  if (length(low)) paste("colors below 4.5:1 on", bg, ":", paste(low, collapse = " ")) else character()
}
# The Release / Dev switch (every page) and the development banner (dev flavor only) take their colors from $yz-*
# variables, which contrast_problems() does not read. Each rule must set both colors and reach 4.5:1.
flavor_contrast_problems <- function(scss, min = 4.5) {
  scss <- gsub("/\\*.*?\\*/", "", paste(scss, collapse = "\n"))
  hex <- function(value) {
    if (startsWith(value, "$")) {
      def <- regmatches(scss, regexec(paste0("\\", value, ": *(#[0-9a-fA-F]{6})"), scss))[[1L]]
      value <- if (length(def)) def[[2L]] else NA_character_
    }
    if (identical(value, "#fff")) "#ffffff" else value
  }
  bad <- character()
  for (sel in c(".medfit-switch a", ".medfit-switch a:hover", ".medfit-dev-banner", ".medfit-dev-banner a")) {
    rule <- regmatches(scss, regexec(paste0("(?:^|[\n,]) *", gsub(".", "\\.", sel, fixed = TRUE),
                                            " *(?:,[^{}]*)?\\{([^}]*)\\}"), scss, perl = TRUE))[[1L]]
    if (!length(rule)) {
      bad <- c(bad, paste(sel, "has no rule"))
      next
    }
    pick <- function(prop) {
      pattern <- paste0("(?:^|[;\\s])", prop, ": *([$#][A-Za-z0-9-]+)")
      m <- regmatches(rule[[2L]], regexec(pattern, rule[[2L]], perl = TRUE))
      if (length(m[[1L]])) hex(m[[1L]][[2L]]) else NA_character_
    }
    pair <- c(pick("color"), pick("background-color"))
    if (anyNA(pair)) bad <- c(bad, paste(sel, "does not set both colors"))
    else if (contrast(pair[[1L]], pair[[2L]]) < min) bad <- c(bad, paste(sel, "is below 4.5:1"))
  }
  # the fixed 56px navbar hid the banner until the banner took over the offset
  if (!grepl("\\.medfit-dev-banner \\{[^}]*margin-top: 56px", scss)) bad <- c(bad, "the navbar covers the banner")
  bad
}
# scripts/site-flavor.py needs exactly one "mode: auto" and adds the banner itself; the switch is on both flavors
switch_problems <- function(yml, root = "https://data-wise.github.io/medfit/") {
  cfg <- yaml::yaml.load(paste(yml, collapse = "\n"))
  inc <- cfg$template$includes
  nav <- if (is.null(inc$before_navbar)) "" else inc$before_navbar
  has <- function(url) grepl(sprintf('href="%s"', url), nav, fixed = TRUE)
  c(if (sum(yml == "  mode: auto") != 1L) "development mode is not auto exactly once",
    if (!grepl("medfit-switch", nav, fixed = TRUE)) "no Release / Dev switch",
    if (!has(root)) "the switch does not link the release site",
    if (!has(paste0(root, "dev/"))) "the switch does not link the development site",
    if (!is.null(inc$before_body)) "the tracked config carries a before_body include")
}
# Layout shift: pkgdown gives img.logo a width but no height, and badges carry no size, so the home page moved as they
# loaded (Lighthouse CLS 0.236, target 0.1); at phone width the badge row also wrapped from one line to two once the
# badges had widths. The rules that reserve their space must stay in extra.scss (with them: 0.065 and 0.082). On
# article pages the "Source:" line wrapped to two lines once Fira Code loaded (model-simple 0.123; with the rule 0.06).
# bslib's font stacks have no fallback, so code rendered in Times until Fira Code loaded and tables rewrapped; a
# metric-matched local fallback face removes the rest (model-simple 0.06 to 0).
cls_problems <- function(scss) {
  scss <- gsub("/\\*.*?\\*/", "", paste(scss, collapse = "\n"))
  need <- c(
    logo = "img\\.logo\\s*\\{[^}]*aspect-ratio:\\s*1\\s*/\\s*1",
    badges = "img\\[src\\*=\"badge\"\\]\\s*\\{[^}]*height:\\s*20px",
    badge_row = "p:has\\(\\s*>\\s*a\\s*>\\s*img\\[src\\*=\"badge\"\\]\\s*\\)\\s*\\{[^}]*min-height:\\s*3\\.2rem",
    source_line = "small\\.dont-index\\s*\\{[^}]*display:\\s*block[^}]*min-height:\\s*2\\.8rem",
    mono_face = "@font-face\\s*\\{[^}]*font-family:\\s*\"Fira Code Fallback\"[^}]*size-adjust:",
    mono_stack = "--bs-font-monospace:\\s*\"Fira Code\",\\s*\"Fira Code Fallback\""
  )
  miss <- names(need)[!vapply(need, grepl, logical(1), x = scss, perl = TRUE)]
  if (length(miss)) paste("extra.scss reserves no space for:", paste(miss, collapse = ", ")) else character()
}

# RD-10: every non-model article opens with a "Use this when" line before its first section and closes with a Next
# block (the model pages have their own gate above). The exemption list is explicit and small: a page named here skips
# the opener only, with the reason on the entry.
opener_exempt <- c(models = "the model picker is itself an index: its first table is the opener")

outside_code <- function(lines) {
  fence <- grepl("^\\s*(```|~~~)", lines)
  !(cumsum(fence) %% 2L == 1L | fence)
}
body_lines <- function(lines) {
  if (length(lines) && lines[1L] == "---") lines <- lines[-seq_len(which(lines[-1L] == "---")[1L] + 1L)]
  lines
}
article_problems <- function(pages, exempt = names(opener_exempt)) {
  bad <- character()
  for (n in names(pages)) {
    p <- pages[[n]]
    if (!any(grepl("{.next-action}", p, fixed = TRUE))) bad <- c(bad, paste(n, "has no Next block"))
    if (n %in% exempt) next
    b <- body_lines(p)
    live <- outside_code(b)
    open <- which(grepl("^\\*\\*Use this when:\\*\\*", b) & live)
    h2 <- which(grepl("^## ", b) & live & outside_div(b))
    if (!length(open)) {
      bad <- c(bad, paste(n, "has no 'Use this when' opener"))
    } else if (length(h2) && open[1L] > h2[1L]) {
      bad <- c(bad, paste(n, "has its 'Use this when' opener after the first section"))
    }
    rt <- grep("^\\*\\*Reading time:\\*\\*", b, value = TRUE)
    if (length(rt) && !all(grepl("^\\*\\*Reading time:\\*\\* [1-9][0-9]* min", rt))) {
      bad <- c(bad, paste(n, "has a malformed reading time"))
    }
  }
  bad
}

# pandoc ids of the headings at `level` ("##" for sections), outside code and outside a ::: div (a callout title is
# not a section and gets no id): an explicit {#id} wins, else lower case, punctuation dropped except _-., spaces to
# hyphens
outside_div <- function(lines) {
  depth <- cumsum(grepl("^:::+ *[{A-Za-z.]", lines)) - cumsum(grepl("^:::+ *$", lines))
  depth <= 0L
}
heading_ids_at <- function(lines, level = "##") {
  h <- lines[outside_code(lines) & outside_div(lines) & grepl(paste0("^", level, " +\\S"), lines)]
  h <- sub(paste0("^", level, " +"), "", h)
  explicit <- grepl("\\{[^}]*#[A-Za-z0-9_.:-]+[^}]*\\}\\s*$", h)
  txt <- gsub("[`*]", "", sub("\\s*\\{[^}]*\\}\\s*$", "", h))
  auto <- gsub("\\s+", "-", gsub("[^a-z0-9_ .-]", "", tolower(txt)))
  ifelse(explicit, sub("^.*\\{[^}]*#([A-Za-z0-9_.:-]+)[^}]*\\}\\s*$", "\\1", h), auto)
}
# explicit ids anywhere (a heading or a div attribute such as `::: {#first-check-your-version .callout-tip}`)
explicit_ids <- function(lines) {
  x <- lines[outside_code(lines)]
  m <- unlist(regmatches(x, gregexpr("\\{[^}]*#[A-Za-z0-9_.:-]+", x)))
  sub("^.*#", "", m)
}
anchor_ids <- function(x) gsub("^\\]\\(#|\\)$", "", unlist(regmatches(x, gregexpr("\\]\\(#[^)]+\\)", x))))

# the Troubleshooting page leads with a table of the most common errors, each row linking to its section, and a
# "Jump to" list that covers every section
trouble_problems <- function(lines) {
  start <- grep("^## Most common errors$", lines)
  if (!length(start)) return("guide-troubleshooting has no 'Most common errors' section")
  h2 <- grep("^## ", lines)
  sec <- lines[start:(c(h2[h2 > start], length(lines) + 1L)[1L] - 1L)]
  rows <- grep("^\\|", sec, value = TRUE)
  rows <- rows[-seq_len(min(2L, length(rows)))]
  bad <- character()
  if (length(rows) < 6L) bad <- c(bad, sprintf("'Most common errors' has %d rows, expected at least 6", length(rows)))
  one_link <- vapply(rows, function(r) length(anchor_ids(r)) == 1L, logical(1))
  if (!all(one_link)) bad <- c(bad, "a 'Most common errors' row lacks exactly one section link")
  ids <- unique(c(heading_ids_at(lines, "##"), heading_ids_at(lines, "###"), explicit_ids(lines)))
  dead <- setdiff(anchor_ids(sec), ids)
  if (length(dead)) bad <- c(bad, paste("dead link near the top:", paste(dead, collapse = ", ")))
  j <- grep("^\\*\\*Jump to:\\*\\*", sec)
  if (!length(j)) return(c(bad, "no 'Jump to' list"))
  k <- j[1L]
  while (k < length(sec) && nzchar(sec[k + 1L])) k <- k + 1L
  miss <- setdiff(setdiff(heading_ids_at(lines, "##"), "most-common-errors"), anchor_ids(sec[j[1L]:k]))
  if (length(miss)) bad <- c(bad, paste("'Jump to' lacks:", paste(miss, collapse = ", ")))
  bad
}

# documentation coverage: every export has an Rd alias
export_problems <- function(namespace, aliases) {
  ex <- sub("^export\\((.*)\\)$", "\\1", grep("^export\\(", namespace, value = TRUE))
  ex <- gsub("\"", "", ex)
  miss <- setdiff(ex, aliases)
  if (!length(miss)) return(character())
  paste("exports without an Rd alias:", paste(utils::head(miss, 5L), collapse = ", "))
}

test_that("NEWS has a heading for the DESCRIPTION version and no stale wording in a release", {
  skip_if_not(have_tree(), "source tree not available")
  expect_identical(news_problems(read_lines("NEWS.md"), desc_version()), character())
})

test_that("planted defects: the NEWS gate catches a missing heading and stale wording", {
  ok <- c("# medfit 1.2.0", "", "* a feature", "# medfit 1.1.0", "* old, unreleased")
  expect_identical(news_problems(ok, "1.2.0"), character())
  expect_match(news_problems(c("# medfit 1.1.0", "* x"), "1.2.0"), "does not open")
  expect_match(news_problems(c("# medfit 1.2.0", "* (the adapter is unreleased)"), "1.2.0"), "stale wording")
  # a hard wrap between the two words does not hide the phrase, nor does indentation on the next line
  wrapped <- c("# medfit 1.2.0", "* only in the development", "  version")
  expect_match(news_problems(wrapped, "1.2.0"), "development version")
  expect_match(news_problems(c("# medfit 1.2.0", "* only in the development", "version"), "1.2.0"), "stale wording")
  # a blockquote wrap is found; a blank line between the words, a partial word and "unreleased" inside a longer
  # word are not
  quoted <- c("# medfit 1.2.0", "> only in the development", "> version")
  expect_match(news_problems(quoted, "1.2.0"), "stale wording")
  expect_identical(news_problems(c("# medfit 1.2.0", "* the development", "", "version of x"), "1.2.0"), character())
  expect_identical(news_problems(c("# medfit 1.2.0", "* redevelopment version"), "1.2.0"), character())
  expect_identical(news_problems(c("# medfit 1.2.0", "* a preunreleased name"), "1.2.0"), character())
  # a development version may still say it
  expect_identical(news_problems(c("# medfit 1.2.0.9000", "* unreleased"), "1.2.0.9000"), character())
})

test_that("README and articles name the DESCRIPTION version and carry no stale wording", {
  skip_if_not(have_tree(), "source tree not available")
  files <- c(list.files(root_path("vignettes", "articles"), "\\.qmd$", full.names = TRUE), root_path("README.md"),
             root_path("pkgdown", "index.md"))
  one <- function(f) paste(readLines(f, warn = FALSE), collapse = "\n")
  texts <- stats::setNames(lapply(files, one), basename(files))
  expect_identical(prose_problems(texts, desc_version()), character())
})

test_that("planted defects: the prose gate catches a stale version claim and stale wording", {
  expect_identical(prose_problems(list(a = "This site documents medfit 1.2.0."), "1.2.0"), character())
  expect_match(prose_problems(list(a = "This card describes medfit 1.1.0"), "1.2.0"), "DESCRIPTION is 1.2.0")
  expect_match(prose_problems(list(a = "in the development version"), "1.2.0"), "development version")
  # the articles are collapsed with "\n", so a phrase split by the wrap must be found too (it passed before)
  expect_match(prose_problems(list(a = "in the development\nversion"), "1.2.0"), "development version")
  expect_match(prose_problems(list(a = "in the development\n  version"), "1.2.0"), "development version")
  expect_match(prose_problems(list(a = "in the development-version"), "1.2.0"), "development version")
  expect_match(prose_problems(list(a = "in the development\r\n> > version"), "1.2.0"), "development version")
  expect_identical(prose_problems(list(a = "in the development\r\n\r\nversion"), "1.2.0"), character())
  expect_identical(prose_problems(list(a = "in the development\nversion"), "1.2.0.9000"), character())
  expect_identical(prose_problems(list(a = "a development of the version"), "1.2.0"), character())
  expect_match(prose_problems(list(a = "in the development\n> version"), "1.2.0"), "development version")
  expect_identical(prose_problems(list(a = "in the development\n\nversion"), "1.2.0"), character())
  expect_identical(prose_problems(list(a = "a redevelopment version"), "1.2.0"), character())
  expect_identical(prose_problems(list(a = "in the development version"), "1.2.0.9000"), character())
  expect_identical(prose_problems(list(a = "This site documents medfit 1.2.0.9000."), "1.2.0.9000"), character())
  expect_match(prose_problems(list(a = "This site documents medfit 1.2.0."), "1.2.0.9000"), "DESCRIPTION is 1.2.0.9000")
  expect_match(prose_problems(list(a = "This site documents medfit 1.2.0.9000."), "1.2.0"), "DESCRIPTION is 1.2.0")
  # "use medfit X" is a version claim too (the troubleshooting callout once said "use medfit 0.13.0")
  expect_match(prose_problems(list(a = "Examples on this site use medfit 1.1.0."), "1.2.0"), "DESCRIPTION is 1.2.0")
  expect_identical(prose_problems(list(a = "Examples on this site use medfit 1.2.0."), "1.2.0"), character())
  expect_identical(prose_problems(list(a = "Examples need the GitHub build, not CRAN's 0.3.2."), "1.2.0"), character())
})

test_that("README has the What's new block and CITATION takes the DESCRIPTION version", {
  skip_if_not(have_tree(), "source tree not available")
  expect_identical(home_problems(read_lines("README.md"), read_lines("inst", "CITATION"), desc_version()), character())
})

test_that("README keeps the model picker near the top and links Where to start", {
  skip_if_not(have_tree(), "source tree not available")
  expect_identical(readme_layout_problems(read_lines("README.md")), character())
})

test_that("planted defects: the README layout gate catches a buried picker and a missing start link", {
  ok <- c("# medfit", "[Where to start](https://x/articles/start-here.html)", "## Pick your model")
  expect_identical(readme_layout_problems(ok), character())
  expect_match(readme_layout_problems(c(ok[1:2], rep("", 70), ok[3])), "Pick your model")
  expect_match(readme_layout_problems(ok[-2]), "start-here")
  expect_match(readme_layout_problems(c(ok[1], rep("", 30), ok[2:3])), "start-here")
})

test_that("README opens the model picker as a card grid in the first 60 lines", {
  skip_if_not(have_tree(), "source tree not available")
  expect_identical(model_grid_problems(read_lines("README.md")), character())
})

test_that("planted defects: the card-grid gate catches no grid, a late grid, too few cards and an open div", {
  card <- function(p) sprintf("- [**%s**](https://x/articles/model-%s.html) text", p, p)
  grid <- c('<div class="model-grid">', "", card(c("simple", "serial", "parallel", "cluster")), "", "</div>")
  expect_identical(model_grid_problems(c("# medfit", grid)), character())
  expect_match(model_grid_problems(c("# medfit", "## Pick your model")), "no <div")
  expect_match(model_grid_problems(c(rep("", 60), grid)), "after line 60")
  expect_match(model_grid_problems(grid[-6]), "3 cards")
  expect_match(model_grid_problems(grid[-length(grid)]), "not closed")
})

test_that("README opens with the hero band and its colors reach 4.5:1", {
  skip_if_not(have_tree(), "source tree not available")
  expect_identical(hero_problems(read_lines("README.md")), character())
  expect_identical(hero_contrast_problems(read_lines(file.path("pkgdown", "extra.scss"))), character())
})

test_that("planted defects: the hero gate catches no band, a late band, an open band, no med() and no button", {
  link <- "[Where to start](https://x/articles/start-here.html)"
  hero <- c('<div class="home-hero">', "", "**medfit** fits. `med()` runs it.", "", link, "", "</div>", "",
            "## Install")
  expect_identical(hero_problems(c("# medfit", hero)), character())
  expect_match(hero_problems(c("# medfit", "## Install")), "no <div")
  expect_match(hero_problems(c(rep("", 20), hero)), "after line 20")
  expect_match(hero_problems(hero[-7]), "not closed")
  expect_match(hero_problems(sub("`med()`", "it", hero, fixed = TRUE)), "med\\(\\)")
  expect_match(hero_problems(sub(link, paste("New here?", link), hero, fixed = TRUE)), "line of its own")
  scss <- c(".template-home .home-hero { background: #f4f7fb; }",
            ".template-home .home-hero a { background: #0054AD; color: #fff; }")
  expect_identical(hero_contrast_problems(scss), character())
  expect_match(hero_contrast_problems(sub("#0054AD", "#6ea8fe", scss)), "#6ea8fe")
  expect_match(hero_contrast_problems(sub("#f4f7fb", "#8899aa", scss)), "below 4.5")
  expect_match(hero_contrast_problems(scss[1L]), "no hero band")
})

test_that("README carries no governance sections and the site sets no Bootswatch theme", {
  skip_if_not(have_tree() && file.exists(root_path("_pkgdown.yml")), "source tree not available")
  skip_if_not_installed("yaml")
  yml <- yaml::read_yaml(root_path("_pkgdown.yml"))
  expect_identical(
    governance_problems(read_lines("README.md"), yml$home$sidebar$structure,
                        file.exists(root_path(".github", "CONTRIBUTING.md"))),
    character()
  )
  expect_identical(theme_problems(yml$template), character())
})

test_that("planted defects: the governance and theme gates catch each regression", {
  ok <- c("# medfit", "## Install", "## Pick your model")
  side <- c("links", "license", "community", "citation")
  expect_identical(governance_problems(ok, side, TRUE), character())
  for (h in governance_h2) expect_match(governance_problems(c(ok, paste("##", h)), side, TRUE), h, fixed = TRUE)
  expect_match(governance_problems(ok, setdiff(side, "community"), TRUE), "community")
  expect_match(governance_problems(ok, side, FALSE), "CONTRIBUTING")
  expect_identical(theme_problems(list(bootstrap = 5)), character())
  expect_match(theme_problems(list(bootstrap = 5, bootswatch = "litera")), "litera")
})

test_that("planted defects: the home gate catches a stale What's new and a hard-coded CITATION version", {
  cit <- "note = sprintf(\"R package version %s\", meta$Version)"
  expect_identical(home_problems("What's new in 1.2.0", cit, "1.2.0"), character())
  expect_match(home_problems("What's new in 1.1.0", cit, "1.2.0"), "What's new in 1.2.0")
  expect_identical(home_problems("What's new in 1.2.0", "note = sprintf(\"v %s\", medfit_field(\"Version\"))", "1.2.0"),
                   character())
  expect_match(home_problems("What's new in 1.2.0", "note = \"R package version 1.1.0\"", "1.2.0"), "CITATION")
})

test_that("CLAUDE.md and .STATUS status lines name the DESCRIPTION version", {
  skip_if_not(have_tree() && file.exists(root_path("CLAUDE.md")) && file.exists(root_path(".STATUS")),
              "CLAUDE.md or .STATUS not available")
  expect_identical(status_problems(read_lines("CLAUDE.md"), read_lines(".STATUS"), desc_version()), character())
})

test_that("planted defects: the status gate catches a stale CLAUDE.md line and a stale .STATUS", {
  cl <- "**Current status:** 2026-11-12: **1.2.0 released** (see above)"
  expect_identical(status_problems(cl, "# 1.2.0 prep", "1.2.0"), character())
  old <- "**Current status:** 2026-10-31: **1.1.0 released**"
  expect_match(status_problems(old, "# 1.2.0", "1.2.0")[1L], "CLAUDE.md")
  expect_match(status_problems(cl, "# 1.1.0 prep", "1.2.0"), ".STATUS")
})

test_that("the FIML caveat is on the home page and on the FIML page", {
  skip_if_not(have_tree(), "source tree not available")
  expect_identical(caveat_problems(read_lines("README.md"), read_lines("vignettes", "articles", "model-fiml.qmd")),
                   character())
})

test_that("planted defects: the caveat gate names the page that lost the sentence", {
  expect_match(caveat_problems("nothing", "not statistically admitted"), "README")
  expect_match(caveat_problems("not statistically admitted", "nothing"), "model-fiml")
})

test_that("model pages follow the template, the navbar is short and its colors are readable", {
  skip_if_not(have_tree() && file.exists(root_path("_pkgdown.yml")), "source tree not available")
  dir <- root_path("vignettes", "articles")
  fs <- list.files(dir, "^model-.*\\.qmd$", full.names = TRUE)
  pages <- stats::setNames(lapply(fs, readLines, warn = FALSE), sub("\\.qmd$", "", basename(fs)))
  expect_identical(page_problems(pages), character())
  yml <- paste(readLines(root_path("_pkgdown.yml"), warn = FALSE), collapse = "\n")
  expect_identical(navbar_problems(yml), character())
  cfg <- yaml::yaml.load(yml)$navbar
  left <- cfg$structure$left
  arts <- sub("\\.qmd$", "", list.files(dir, "\\.qmd$"))
  expect_identical(menu_problems(cfg$components, setdiff(left, "home"), arts), character())
  expect_identical(group_problems(cfg$components), character())
  n_recipes <- sum(grepl("^## [0-9]+\\. ", readLines(file.path(dir, "cookbook.qmd"), warn = FALSE)))
  cook <- vapply(cfg$components$cookbook$menu, function(i) i$text, character(1))
  expect_identical(recipe_menu_problems(cook, n_recipes), character())
  expect_identical(breadcrumb_problems(pages, cfg$components$models$menu), character())
  all_fs <- list.files(dir, "\\.qmd$", full.names = TRUE)
  all_pages <- stats::setNames(lapply(all_fs, readLines, warn = FALSE), sub("\\.qmd$", "", basename(all_fs)))
  expect_identical(description_problems(all_pages), character())
  expect_true(all(names(map_exempt) %in% names(all_pages)))
  expect_identical(page_map_problems(all_pages), character())
  sem_pages <- grep("^model-sem", names(all_pages), value = TRUE)
  expect_identical(sem_path_problems(all_pages[["sem-quickstart"]], sem_pages), character())
  skip_if_not(file.exists(root_path("pkgdown", "extra.scss")), "extra.scss not available")
  expect_identical(contrast_problems(readLines(root_path("pkgdown", "extra.scss"), warn = FALSE)), character())
  expect_identical(cls_problems(readLines(root_path("pkgdown", "extra.scss"), warn = FALSE)), character())
})

test_that("the Release / Dev switch links both sites and its colors and the banner's reach 4.5:1", {
  skip_if_not_installed("yaml")
  skip_if_not(have_tree() && file.exists(root_path("pkgdown", "extra.scss")), "pkgdown sources unavailable")
  expect_null(switch_problems(readLines(root_path("_pkgdown.yml"), warn = FALSE)))
  expect_identical(flavor_contrast_problems(readLines(root_path("pkgdown", "extra.scss"), warn = FALSE)), character())
})

test_that("planted defects: the switch gates catch a lost link, a pinned mode, a tracked banner and pale colors", {
  skip_if_not_installed("yaml")
  yml <- c("template:", "  includes:", "    before_navbar: |",
           '      <div class="medfit-switch"><a href="https://data-wise.github.io/medfit/">Release</a>',
           '      <a href="https://data-wise.github.io/medfit/dev/">Dev</a></div>',
           "development:", "  mode: auto")
  expect_null(switch_problems(yml))
  expect_match(switch_problems(yml[-5L]), "development site")
  expect_match(switch_problems(replace(yml, 4L, '      <div class="medfit-switch">')), "release site")
  expect_match(switch_problems(sub("auto", "devel", yml)), "mode is not auto")
  expect_match(switch_problems(append(yml, "    before_body: x", 5L)), "before_body")
  expect_true("no Release / Dev switch" %in% switch_problems(yml[6:7]))
  scss <- c("$ink: #1D1946;", "$gold: #c8902e;",
            ".medfit-switch a { color: #fff; background-color: $ink; }",
            ".medfit-switch a:hover, .medfit-switch a:focus { color: #fff; background-color: #0b5d5e; }",
            ".medfit-dev-banner { margin-top: 56px; color: $ink; background-color: $gold; }",
            ".medfit-dev-banner a { color: $ink; background-color: $gold; }")
  expect_identical(flavor_contrast_problems(scss), character())
  expect_identical(flavor_contrast_problems(sub("a { color: $ink", "a { color: #fff", scss, fixed = TRUE)),
                   ".medfit-dev-banner a is below 4.5:1")
  expect_identical(flavor_contrast_problems(sub("margin-top: 56px; ", "", scss, fixed = TRUE)),
                   "the navbar covers the banner")
  expect_identical(flavor_contrast_problems(scss[-4L]), ".medfit-switch a:hover has no rule")
  expect_match(flavor_contrast_problems(sub(" background-color: $ink;", "", scss, fixed = TRUE)), "both colors")
})

test_that("planted defects: layout gates catch a missing Next block, shown setup, a long navbar and a pale color", {
  good <- c("#| label: setup", "#| include: false", "library(medfit)", "::: {.next-action}")
  expect_identical(page_problems(list(`model-x` = good)), character())
  expect_match(page_problems(list(`model-x` = good[1:3])), "no Next block")
  expect_match(page_problems(list(`model-x` = good[c(1, 3, 4)])), "setup chunk")
  expect_match(page_problems(list(`model-sem` = "no template yet")), "no Next block")  # no pending list
  expect_match(navbar_problems("left:  [a, b, c, d, e, f, g, h, i]"), "9 items")
  expect_identical(navbar_problems("left:  [a, b, c, d, e, f, g, h]"), character())
  comp <- list(a = list(menu = list(list(href = "articles/x.html"), list(href = "articles/y.html#top"))),
               b = list(menu = list(list(href = "articles/y.html"), list(href = "https://example.org"))))
  expect_identical(menu_problems(comp, c("a", "b"), c("x", "y")), "y is in menus a and b")
  expect_identical(menu_problems(comp, c("a", "b"), c("x", "y"), shared = "y"), character())
  expect_match(menu_problems(comp, c("a", "b"), c("x", "y", "z"), shared = "y"), "in no menu: z")
  expect_match(menu_problems(comp, "a", "x"), "missing article: y")
  link <- list(text = "p", href = "articles/p.html")
  div <- list(text = "───")
  expect_identical(group_problems(list(a = list(menu = c(rep(list(link), 7L), list(div), list(link))))), character())
  expect_match(group_problems(list(a = list(menu = c(list(div), rep(list(link), 8L))))), "8 links, limit 7")
  expect_identical(recipe_menu_problems(c("All", "Basics (1-2)", "More (3, 5-6)", "Last (4)"), 6L), character())
  expect_match(recipe_menu_problems(c("Basics (1-2)", "More (3, 5)"), 5L), "no Cookbook menu entry: 4")
  expect_match(recipe_menu_problems(c("Basics (1-3)", "More (3-4)"), 4L), "two Cookbook menu entries: 3")
  menu <- list(list(text = "Group A"), list(text = "x", href = "articles/model-x.html"), list(text = "──"),
               list(text = "Group B"), list(text = "y", href = "articles/model-y.html"))
  bc <- function(g) sprintf('<p class="breadcrumb-line"><a href="models.html">Models</a> &rsaquo; %s &rsaquo; X</p>', g)
  expect_identical(breadcrumb_problems(list(`model-x` = bc("Group A"), `model-y` = bc("Group B")), menu), character())
  expect_match(breadcrumb_problems(list(`model-x` = "no crumb"), menu), "model-x has no breadcrumb")
  expect_match(breadcrumb_problems(list(`model-y` = bc("Group A")), menu), "group 'Group A', menu group 'Group B'")
  expect_match(breadcrumb_problems(list(`model-z` = bc("Group A")), menu), "not in the Models menu")
  ok <- c("---", "title: x", 'description: "Use this page when you need a clear forty-character sentence."', "---")
  expect_identical(description_problems(list(a = ok)), character())
  expect_match(description_problems(list(a = ok[-3])), "a has no description")
  expect_match(description_problems(list(a = c(ok[-3], "description: late"))), "a has no description")
  expect_match(description_problems(list(a = replace(ok, 3, 'description: "short"'))), "5 characters")
  body <- c(rep("text", 600), paste("##", c("A one", "B two", "C three", "D four", "E five")))
  mp <- function(ids) c("::: {.callout-tip .page-map title=\"On this page\"}", sprintf("1. [x](#%s)", ids), ":::")
  good_ids <- c("a-one", "b-two", "c-three", "d-four", "e-five")
  expect_identical(page_map_problems(list(p = c(mp(good_ids), body))), character())
  expect_match(page_map_problems(list(p = body)), "no 'On this page' map")
  expect_match(page_map_problems(list(p = c(rep("x", 90), mp(good_ids), body))), "no 'On this page' map")
  expect_match(page_map_problems(list(p = c(mp(good_ids[1:4]), body))), "4 links")
  expect_match(page_map_problems(list(p = c(mp(c(good_ids[1:4], "gone")), body))), "no section: gone")
  expect_identical(page_map_problems(list(p = body[1:50])), character())  # short pages need no map
  sp <- function(h) c("::: {.callout-tip .sem-path}", paste0("[x](", h, ".html)"), ":::")
  pages <- c("model-sem", "model-sem-latent")
  expect_identical(sem_path_problems(sp(c("sem-tutorial", pages)), pages), character())
  expect_match(sem_path_problems(sp(c("sem-tutorial", "model-sem")), pages), "omits model-sem-latent")
  expect_match(sem_path_problems(sp(c("model-sem", "sem-tutorial")), "model-sem"), "before the tutorial")
  expect_match(sem_path_problems("no path", "model-sem"), "no sem path callout")
  expect_match(contrast_problems(":root { --yz-muted: #909294; }"), "below 4.5:1")
  expect_match(contrast_problems("a { color: #909294; }"), "below 4.5:1")
  expect_identical(contrast_problems("a { color: #3f4244; }"), character())
  css <- c("img.logo { aspect-ratio: 1 / 1; height: auto; }", ".x main img[src*=\"badge\"] { height: 20px; }",
           ".x main p:has(> a > img[src*=\"badge\"]) { min-height: 3.2rem; }",
           "@media (max-width: 767.98px) { .page-header small.dont-index { display: block; min-height: 2.8rem; } }")
  face <- "@font-face { font-family: \"Fira Code Fallback\"; src: local(\"Menlo\"); size-adjust: 99.7%; }"
  stack <- ":root { --bs-font-monospace: \"Fira Code\", \"Fira Code Fallback\", monospace; }"
  css <- c(css, face, stack)
  expect_identical(cls_problems(css), character())
  expect_match(cls_problems(css[-1]), "for: logo$")
  expect_match(cls_problems(c(css[1], "/* img[src*=\"badge\"] { height: 20px; } */", css[3:6])), "for: badges$")
  expect_match(cls_problems(css[-3]), "for: badge_row$")
  expect_match(cls_problems(c(css[-3], ".x main p:has(> a > img[src*=\"badge\"]) { margin: 0; }")),
               "for: badge_row$")
  expect_match(cls_problems(css[-4]), "for: source_line$")
  expect_match(cls_problems(c(css[-4], ".page-header small.dont-index { min-height: 2.8rem; }")), "for: source_line$")
  expect_match(cls_problems(css[-5]), "for: mono_face$")
  expect_match(cls_problems(c(css[-5], "@font-face { font-family: \"Fira Code Fallback\"; src: local(\"Menlo\"); }")),
               "for: mono_face$")
  expect_match(cls_problems(css[-6]), "for: mono_stack$")
  expect_match(cls_problems(c(css[-6], ":root { --bs-font-monospace: \"Fira Code\"; }")), "for: mono_stack$")
})

test_that("non-model articles open with 'Use this when' and end with a Next block; Troubleshooting leads well", {
  skip_if_not(have_tree(), "source tree not available")
  fs <- list.files(root_path("vignettes", "articles"), "\\.qmd$", full.names = TRUE)
  fs <- fs[!startsWith(basename(fs), "model-")]
  pages <- stats::setNames(lapply(fs, readLines, warn = FALSE), sub("\\.qmd$", "", basename(fs)))
  expect_gt(length(pages), 20L)
  expect_true(all(names(opener_exempt) %in% names(pages)))  # an exemption for a page that is gone is stale
  expect_identical(article_problems(pages), character())
  expect_identical(trouble_problems(pages[["guide-troubleshooting"]]), character())
})

test_that("planted defects: the article gate catches a missing opener, a late one, a missing Next block, a bad time", {
  good <- c("---", "title: x", "---", "Intro.", "", "::: {.callout-note}", "**Use this when:** you need x.\\",
            "**Reading time:** 3 min", ":::", "", "## Section", "", "::: {.next-action}", "**Next:** y", ":::")
  expect_identical(article_problems(list(a = good)), character())
  no_open <- good[!grepl("Use this when", good, fixed = TRUE)]
  expect_match(article_problems(list(a = no_open)), "a has no 'Use this when' opener")
  late <- c(good[1:5], "## Section", "", good[6:9], good[13:15])
  expect_match(article_problems(list(a = late)), "after the first section")
  expect_match(article_problems(list(a = good[1:12])), "a has no Next block")
  expect_match(article_problems(list(a = sub("3 min", "0 min", good))), "malformed reading time")
  expect_match(article_problems(list(a = sub("3 min", "soon", good))), "malformed reading time")
  # the explicit exemption skips the opener only: a page without a Next block is still caught
  bare <- no_open[1:11]
  expect_identical(article_problems(list(a = bare), exempt = "a"), "a has no Next block")
  expect_identical(article_problems(list(a = c(bare, "::: {.next-action}")), exempt = "a"), character())
  # an opener inside a code chunk does not count
  fenced <- c(good[1:5], "```", "**Use this when:** x", "```", "## Section", "::: {.next-action}")
  expect_match(article_problems(list(a = fenced)), "has no 'Use this when' opener")
})

test_that("planted defects: the Troubleshooting gate catches dead and missing links and a lost section", {
  skip_if_not(have_tree(), "source tree not available")
  tr <- read_lines("vignettes", "articles", "guide-troubleshooting.qmd")
  expect_identical(trouble_problems(tr), character())
  dead_row <- trouble_problems(sub("(#two-level-mediation)", "\\1-x", tr))  # also breaks the jump link: two problems
  expect_true(any(grepl("dead link near the top: two-level-mediation-x", dead_row, fixed = TRUE)))
  # the callout title is not a section: a link to its auto id is dead unless the div carries the id
  no_id <- sub("{#first-check-your-version .callout-tip}", "{.callout-tip}", tr, fixed = TRUE)
  expect_match(trouble_problems(no_id), "dead link near the top: first-check-your-version")
  jump <- grep("^\\*\\*Jump to:", tr)
  no_jump <- sub("\\| \\[Cluster\\]\\(#cluster-engine\\) ", "", tr)
  expect_match(trouble_problems(no_jump), "'Jump to' lacks: cluster-engine")
  expect_length(jump, 1L)
  new_section <- append(tr, c("## A new section", "", "text", ""), after = length(tr))
  expect_match(trouble_problems(new_section), "'Jump to' lacks: a-new-section")
  renamed <- sub("## Most common errors", "## Common errors", tr, fixed = TRUE)
  expect_match(trouble_problems(renamed), "no 'Most common errors'")
  first_row <- grep("^\\| `object 'mediation_demo'", tr)
  expect_match(trouble_problems(tr[-first_row]), "at least 6")
})

# Engine naming in headings: the engine is "the sem engine" (`"native"` is the silent alias), so no article
# heading or title outside the release-history pages names it "native engine", "native fit", "native model" or
# "native SEM". The release-history pages describe what was true then. An exception needs a reason here; the
# list is empty because "native two-level" (the experimental route's official name) does not match the pattern.
native_heading_pattern <- "native (engine|fit|model|SEM)"
native_history_pages <- c("whats-new-0-11", "guide-changes")
native_heading_exempt <- character()  # named: heading text = reason

native_heading_problems <- function(pages, exempt = native_heading_exempt, history = native_history_pages) {
  bad <- character()
  for (n in setdiff(names(pages), history)) {
    x <- pages[[n]]
    fence <- grepl("^\\s*(```|~~~)", x)
    code <- cumsum(fence) %% 2L == 1L | fence
    head <- x[!code & grepl("^#{1,6}\\s+\\S", x)]
    head <- trimws(sub("\\s*\\{[^}]*\\}\\s*$", "", sub("^#{1,6}\\s+", "", head)))  # text, not the id attribute
    titles <- sub("^title:\\s*", "", x[grepl("^title:", x)][1L])
    head <- c(head, titles[!is.na(titles)])
    hit <- head[grepl(native_heading_pattern, head, ignore.case = TRUE) & !head %in% names(exempt)]
    if (length(hit)) bad <- c(bad, sprintf("%s heading names the engine 'native': %s", n, hit[1L]))
  }
  bad
}

test_that("no article heading or title calls the engine 'native'; the history pages keep the old name", {
  skip_if_not(have_tree(), "source tree not available")
  fs <- list.files(root_path("vignettes", "articles"), "\\.qmd$", full.names = TRUE)
  pages <- stats::setNames(lapply(fs, readLines, warn = FALSE), sub("\\.qmd$", "", basename(fs)))
  expect_gt(length(pages), 20L)
  expect_true(all(native_history_pages %in% names(pages)))  # an exemption for a page that is gone is stale
  expect_identical(native_heading_problems(pages), character())
  # the history pages really do say it: the exemption is not empty
  expect_true(any(grepl(native_heading_pattern, pages[["whats-new-0-11"]], ignore.case = TRUE)))
})

test_that("planted defects: the native-heading gate catches a heading, a title and an old-id attribute is not read", {
  ok <- list(a = c("---", "title: The sem engine", "---",
                   "## 11. A latent mediator, sem engine {#a-latent-mediator-native-engine}",
                   "## The native two-level route"))
  expect_identical(native_heading_problems(ok), character())  # the id attribute and 'native two-level' are fine
  expect_match(native_heading_problems(list(a = c("## 11. A latent mediator, native engine"))), "a heading names")
  expect_match(native_heading_problems(list(a = "### Check a native fit")), "native fit")
  expect_match(native_heading_problems(list(a = "## Native SEM: from a model")), "Native SEM")
  expect_match(native_heading_problems(list(a = c("---", "title: \"A native model\"", "---"))), "native model")
  # history pages and code comments are not headings
  expect_identical(native_heading_problems(list(`guide-changes` = "## native engine")), character())
  expect_identical(native_heading_problems(list(a = c("```{r}", "## native engine", "```"))), character())
  # an explicit exception passes only for its exact heading
  keep <- c(`A native fit` = "reason")
  expect_identical(native_heading_problems(list(a = "## A native fit"), exempt = keep), character())
  expect_match(native_heading_problems(list(a = "## Another native fit"), exempt = keep), "native fit")
})

test_that("every export has an Rd alias", {
  skip_if_not(have_tree() && dir.exists(root_path("man")), "man/ not available")
  rd <- list.files(root_path("man"), "\\.Rd$", full.names = TRUE)
  aliases <- unlist(lapply(rd, function(f) {
    l <- readLines(f, warn = FALSE)
    sub("^\\\\alias\\{(.*)\\}$", "\\1", grep("^\\\\alias\\{", l, value = TRUE))
  }))
  expect_identical(export_problems(readLines(root_path("NAMESPACE"), warn = FALSE), aliases), character())
})

test_that("planted defect: the export gate catches an undocumented export", {
  expect_identical(export_problems("export(a)", "a"), character())
  expect_match(export_problems(c("export(a)", "export(b)"), "a"), "without an Rd alias: b")
})

# ADR-engine-vocabulary V-8 step 2: the sem engine articles were renamed in 0.18.0. Every old article address needs a
# `redirects:` entry to an article that exists, and the local redirect template must carry the #fragment
# (pkgdown's default meta refresh drops it).
renamed_articles <- c(
  "model-native", "model-native-latent", "model-native-constraints", "model-native-multi", "model-native-factors",
  "native-guide", "native-quickstart", "native-tutorial", "native-defaults-0-15"
)
redirect_problems <- function(redirects, articles, template) {
  from <- vapply(redirects, function(r) as.character(r[[1L]]), "")
  to <- vapply(redirects, function(r) as.character(r[[2L]]), "")
  out <- character()
  for (old in renamed_articles) {
    i <- match(sprintf("articles/%s.html", old), from)
    if (is.na(i)) {
      out <- c(out, sprintf("no redirect for articles/%s.html", old))
      next
    }
    target <- sub("^articles/(.*)\\.html$", "\\1", to[i])
    if (!target %in% articles || target %in% renamed_articles) {
      out <- c(out, sprintf("articles/%s.html redirects to a missing article: %s", old, to[i]))
    }
    if (old %in% articles) out <- c(out, sprintf("old article %s.qmd still exists", old))
  }
  txt <- paste(template, collapse = "\n")
  if (!grepl("location.hash", txt, fixed = TRUE) || !grepl("{{{url}}}", txt, fixed = TRUE)) {
    out <- c(out, "layout-redirect.html does not append location.hash to {{{url}}}")
  }
  out
}

test_that("every renamed sem engine article redirects, with its #fragment, to an existing article", {
  skip_if_not(have_tree() && file.exists(root_path("_pkgdown.yml")), "source tree not available")
  skip_if_not_installed("yaml")
  tpl <- root_path("pkgdown", "templates", "layout-redirect.html")
  expect_true(file.exists(tpl))
  redirects <- yaml::read_yaml(root_path("_pkgdown.yml"))$redirects
  articles <- sub("\\.qmd$", "", list.files(root_path("vignettes", "articles"), "\\.qmd$"))
  expect_identical(redirect_problems(redirects, articles, readLines(tpl, warn = FALSE)), character())
})

test_that("planted defects: the redirect gate catches a missing redirect, a bad target and a hash-dropping template", {
  articles <- c("model-sem", "model-sem-latent", "model-sem-constraints", "model-sem-multi", "model-sem-factors",
                "sem-guide", "sem-quickstart", "sem-tutorial", "sem-defaults-0-15")
  good <- Map(function(o, n) c(sprintf("articles/%s.html", o), sprintf("articles/%s.html", n)),
              renamed_articles, articles)
  tpl <- 'window.location.replace("{{{url}}}" + window.location.hash);'
  expect_identical(redirect_problems(unname(good), articles, tpl), character())
  expect_match(redirect_problems(unname(good[-6L]), articles, tpl), "no redirect for articles/native-guide.html")
  bad <- good
  bad[[1L]][2L] <- "articles/model-nowhere.html"
  expect_match(redirect_problems(unname(bad), articles, tpl), "missing article")
  expect_match(redirect_problems(unname(good), c(articles, "native-guide"), tpl), "still exists")
  expect_match(redirect_problems(unname(good), articles, '<meta http-equiv="refresh" content="0;URL={{{url}}}" />'),
               "location.hash")
})

# The estimator docs (plan M5b): every value fit_sem() offers is named where the docs list the estimators, and the
# estimators the docs call "not offered" really stop with medfit_error_estimator.
estimator_doc_pages <- c("model-sem", "lavaan-comparison", "refcard", "guide-glossary", "sem-guide")
estimator_doc_files <- c("NEWS.md", file.path("vignettes", "articles", paste0(estimator_doc_pages, ".qmd")))
estimator_doc_problems <- function(texts, offered) {
  bad <- character()
  for (n in names(texts)) {
    for (e in setdiff(offered, "ML")) {
      if (!grepl(paste0("\\b", e, "\\b"), texts[[n]])) bad <- c(bad, sprintf("%s does not name the estimator %s", n, e))
    }
  }
  bad
}

test_that("the estimator docs name every offered estimator, and the ones they call refused are refused", {
  skip_if_not(have_tree(), "source tree not available")
  offered <- eval(formals(fit_sem)$estimator)
  expect_identical(offered, c("ML", "MLR", "MLF", "MLM", "MLMV", "MLMVS"))
  texts <- stats::setNames(lapply(estimator_doc_files, function(f) paste(read_lines(f), collapse = "\n")),
                           basename(estimator_doc_files))
  expect_identical(estimator_doc_problems(texts, offered), character())
  # planted defect: a page that forgets MLMV (the word, not MLMVS) is reported on every page
  forgot <- lapply(texts, function(t) gsub("\\bMLMV\\b", "MLXX", t))
  expect_true(all(sprintf("%s does not name the estimator MLMV", names(texts)) %in%
                    estimator_doc_problems(forgot, offered)))
  skip_on_cran()
  d <- medfit::mediation_demo
  for (e in c("GLS", "ULS", "WLS", "DWLS", "WLSMV")) {
    expect_error(fit_sem("mediator1 ~ treatment\noutcome ~ mediator1", d, estimator = e),
                 class = "medfit_error_estimator")
  }
})

test_that("the site keeps the README anchors, model routes and example before installation", {
  skip_if_not(have_tree() && file.exists(root_path("pkgdown", "extra.scss")), "pkgdown sources unavailable")
  idx <- read_lines("pkgdown", "index.md")
  h2 <- grep("^## ", idx, value = TRUE)
  expect_setequal(h2, grep("^## ", read_lines("README.md"), value = TRUE))
  expect_lt(match("## Start here in 60 seconds", h2), match("## Install", h2))
  targets <- c("(articles/start-here.html)", "(reference/index.html)", "(#install)", "not statistically admitted")
  for (target in targets) {
    expect_true(any(grepl(target, idx, fixed = TRUE)), info = target)
  }
  expect_identical(model_grid_problems(idx, by = 70L), character())
  arts <- sub("\\.qmd$", "", list.files(root_path("vignettes", "articles"), "\\.qmd$"))
  rel <- unlist(regmatches(idx, gregexpr("(?<=\\]\\(articles/)[a-z0-9-]+(?=\\.html)", idx, perl = TRUE)))
  expect_length(setdiff(rel, arts), 0L)
})

test_that("Yazd navigation, sidebar and code colors meet AA for normal text", {
  skip_if_not(file.exists(root_path("pkgdown", "extra.scss")), "extra.scss not available")
  scss <- read_lines("pkgdown", "extra.scss")
  palette <- grep("^[$]yz-[a-z]+: #[0-9a-fA-F]{6};$", scss, value = TRUE)
  colors <- stats::setNames(sub(";$", "", sub(".*: ", "", palette)), sub(":.*", "", sub("^[$]yz-", "", palette)))
  expect_gte(contrast("#ffffff", colors[["indigo"]]), 4.5)
  expect_gte(contrast(colors[["ivory"]], colors[["indigo"]]), 4.5)
  expect_gte(contrast("#ffffff", colors[["teal"]]), 4.5)
  expect_gte(contrast(colors[["teal"]], colors[["panel"]]), 4.5)
  expect_gte(contrast(colors[["indigo"]], colors[["panel"]]), 4.5)
  expect_gte(contrast("#0054AD", colors[["page"]]), 4.5)
  expect_identical(toupper(colors[["jade"]]), "#EDF5F2")
  expect_identical(toupper(colors[["midnight"]]), "#22283F")
  for (surface in c("jade", "midnight")) {
    start <- grep(paste0("--yz-code: #{$yz-", surface, "};"), scss, fixed = TRUE)
    expect_length(start, 1L)
    block <- paste(scss[start:length(scss)], collapse = " ")
    block <- sub("[}].*$", "", gsub("#[{][^}]*[}]", "", block))
    token <- "--yz-(code-ink|code-inline|co|st|fu|nu): *#[0-9a-fA-F]{6}"
    ink <- sub(".*#", "#", regmatches(block, gregexpr(token, block))[[1L]])
    expect_length(ink, 6L)
    expect_true(all(vapply(ink, contrast, numeric(1), b = colors[[surface]]) >= 4.5))
  }
})

# pkgdown's Bootstrap sets `.dropdown-menu{max-height:280px;overflow-y:auto}`, so a long menu became a scroll box that
# hid its lower groups (Models showed 36% of its rows at 1280x800). extra.scss must lift the cap to the viewport on
# desktop and drop it inside the collapsed (phone) navbar, which scrolls as a whole.
dropdown_cap_problems <- function(scss) {
  rule <- grep("^\\.navbar \\.dropdown-menu \\{[^}]*max-height:", scss)
  desk <- if (length(rule)) sub(".*max-height: *([^;]+);.*", "\\1", scss[rule[length(rule)]]) else ""
  media <- grep("@media (max-width: 991.98px)", scss, fixed = TRUE)
  phone <- FALSE
  if (length(media)) {
    close <- which(grepl("^}", scss) & seq_along(scss) > media[[1L]])
    end <- if (length(close)) close[[1L]] else length(scss)
    phone <- any(grepl("^ +\\.navbar \\.dropdown-menu \\{[^}]*max-height: *none", scss[media[[1L]]:end])) &&
      length(rule) > 0L && media[[1L]] > rule[length(rule)]
  }
  as.character(c(
    if (!grepl("^calc\\(100vh", desk)) "extra.scss does not lift the 280px dropdown cap to the viewport",
    if (!phone) "extra.scss keeps a dropdown cap inside the collapsed navbar"
  ))
}

test_that("navbar menus are not capped at 280px, with planted defects", {
  skip_if_not(file.exists(root_path("pkgdown", "extra.scss")), "extra.scss not available")
  scss <- read_lines("pkgdown", "extra.scss")
  expect_identical(dropdown_cap_problems(scss), character())
  desk <- ".navbar .dropdown-menu { max-height: calc(100vh - 4rem); overflow-y: auto; }"
  capped <- sub("calc\\(100vh - 4rem\\)", "280px", desk)
  mob <- c("@media (max-width: 991.98px) {", "  .navbar .dropdown-menu { max-height: none; overflow-y: visible; }", "}")
  expect_identical(dropdown_cap_problems(c(desk, mob)), character())
  expect_match(dropdown_cap_problems(mob), "does not lift", all = FALSE)
  expect_match(dropdown_cap_problems(c(capped, mob)), "does not lift", all = FALSE)
  expect_match(dropdown_cap_problems(desk), "collapsed navbar", all = FALSE)
  expect_match(dropdown_cap_problems(c(desk, mob[c(1, 3)])), "collapsed navbar", all = FALSE)
  expect_match(dropdown_cap_problems(c(mob, desk)), "collapsed navbar", all = FALSE)
  expect_match(dropdown_cap_problems(c(desk, capped, mob)), "does not lift", all = FALSE)
  # an unclosed media block reads to the end of the file instead of failing
  expect_identical(dropdown_cap_problems(c(desk, mob[1:2])), character())
})

test_that("the website exposes the pkgdown light, dark and auto switch", {
  skip_if_not(have_tree() && file.exists(root_path("_pkgdown.yml")), "pkgdown config unavailable")
  config <- yaml::read_yaml(root_path("_pkgdown.yml"))
  expect_true(config$template[["light-switch"]])
  expect_equal(sum(config$navbar$structure$right == "lightswitch"), 1L)
})

test_that("inst/CITATION loads without metadata and reads its fields by exact name", {
  skip_if_not(have_tree(), "source tree not available")
  cit <- root_path("inst", "CITATION")
  desc <- as.list(read.dcf(root_path("DESCRIPTION"))[1L, ])
  # no metadata (meta = NULL): a literal title and a static year instead of an error
  bare <- utils::readCitationFile(cit, meta = NULL)[1L]
  expect_identical(bare$title, "{medfit}: Infrastructure for Mediation Model Fitting and Extraction")
  expect_match(bare$year, "^[0-9]{4}$")
  # the title and the version come from DESCRIPTION
  full <- utils::readCitationFile(cit, meta = desc)[1L]
  expect_identical(full$title, paste0("{medfit}: ", desc$Title))
  expect_match(full$note, desc$Version, fixed = TRUE)
  # the year: `Date/Publication` wins over `Date`, `Date` is not matched by prefix, an empty field is skipped
  pub <- c(desc, `Date/Publication` = "2031-01-02 03:04:05 UTC")
  expect_identical(utils::readCitationFile(cit, meta = pub)[1L]$year, "2031")
  expect_identical(utils::readCitationFile(cit, meta = list(Date = "2029-06-01"))[1L]$year, "2029")
  expect_identical(utils::readCitationFile(cit, meta = list(`Date/Publication` = "2030-06-01"))[1L]$year, "2030")
  # an empty `Date` falls back to the static year; `Packaged` alone supplies one; no partial matching of `$`
  expect_identical(utils::readCitationFile(cit, meta = list(Date = ""))[1L]$year, "2026")
  expect_identical(utils::readCitationFile(cit, meta = list(Packaged = "2025-05-05 10:00:00 UTC; someone"))[1L]$year,
                   "2025")
  # an empty or missing Version does not break the note
  expect_identical(utils::readCitationFile(cit, meta = list(Version = ""))[1L]$note, "R package")
  expect_identical(utils::readCitationFile(cit, meta = list(Version = "3.4.5"))[1L]$note, "R package version 3.4.5")
  withr::local_options(warnPartialMatchDollar = TRUE)
  expect_no_warning(utils::readCitationFile(cit, meta = list(`Date/Publication` = "2030-06-01", `Version/x` = "9")))
  expect_no_warning(utils::readCitationFile(cit, meta = NULL))
})
