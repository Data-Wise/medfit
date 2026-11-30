# pkgdown 2.2.1 passes no description to head.html for Quarto articles, so article pages carry no
# <meta name="description"> and search engines show the first paragraph. Run after the site build: copy each
# article's front-matter `description:` into the page head (name and og:description). Idempotent.
article_description <- function(qmd) {
  x <- readLines(qmd, warn = FALSE, encoding = "UTF-8")
  fences <- which(x == "---")
  if (length(fences) < 2L || fences[[1L]] != 1L) return(NA_character_)
  front <- yaml::yaml.load(paste(x[2:(fences[[2L]] - 1L)], collapse = "\n"))
  d <- front$description
  if (is.character(d) && length(d) == 1L && nzchar(d)) d else NA_character_
}

escape_attr <- function(x) {
  x <- gsub("&", "&amp;", x, fixed = TRUE)
  x <- gsub("<", "&lt;", x, fixed = TRUE)
  x <- gsub(">", "&gt;", x, fixed = TRUE)
  gsub('"', "&quot;", x, fixed = TRUE)
}

add_article_meta <- function(html_path, description) {
  if (is.na(description)) return(invisible(FALSE))
  x <- readLines(html_path, warn = FALSE, encoding = "UTF-8")
  if (any(grepl('<meta name="description"', x, fixed = TRUE))) return(invisible(FALSE))
  at <- grep("</title>", x, fixed = TRUE)[1L]
  if (is.na(at)) stop(html_path, " has no <title>", call. = FALSE)
  d <- escape_attr(description)
  meta <- c(sprintf('<meta name="description" content="%s">', d),
            sprintf('<meta property="og:description" content="%s">', d))
  writeLines(append(x, meta, after = at), html_path, useBytes = TRUE)
  invisible(TRUE)
}

# docs/articles and, for a development build, docs/dev/articles
add_site_article_meta <- function(site = "docs", src = "vignettes/articles") {
  n <- 0L
  for (dir in file.path(site, c("articles", "dev/articles"))) {
    for (qmd in list.files(src, pattern = "[.]qmd$", full.names = TRUE)) {
      page <- file.path(dir, sub("[.]qmd$", ".html", basename(qmd)))
      if (file.exists(page)) n <- n + add_article_meta(page, article_description(qmd))
    }
  }
  n
}

if (sys.nframe() == 0L) {
  args <- commandArgs(trailingOnly = TRUE)
  n <- add_site_article_meta(if (length(args)) args[[1L]] else "docs")
  cat("article meta descriptions added:", n, "\n")
}
