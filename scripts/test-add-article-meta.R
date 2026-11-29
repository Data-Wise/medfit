source("scripts/add-article-meta.R")
tmp <- tempfile()
dir.create(file.path(tmp, "src"), recursive = TRUE)
dir.create(file.path(tmp, "site", "dev", "articles"), recursive = TRUE)
writeLines(c("---", 'title: "A"', 'description: "Use <this> & that \\"page\\" when X."', "---", "Body."),
           file.path(tmp, "src", "a.qmd"))
writeLines(c("---", 'title: "B"', "---", "No description."), file.path(tmp, "src", "b.qmd"))
page <- file.path(tmp, "site", "dev", "articles", "a.html")
writeLines(c("<html><head>", "<title>A • medfit</title>", "</head><body><p>first</p></body></html>"), page)
writeLines(c("<html><head>", "<title>B</title>", "</head></html>"), file.path(tmp, "site", "dev", "articles", "b.html"))

stopifnot(add_site_article_meta(file.path(tmp, "site"), file.path(tmp, "src")) == 1L)
x <- readLines(page)
want <- "Use &lt;this&gt; &amp; that &quot;page&quot; when X."
stopifnot(
  x[[3L]] == sprintf('<meta name="description" content="%s">', want),
  x[[4L]] == sprintf('<meta property="og:description" content="%s">', want),
  !any(grepl("description", readLines(file.path(tmp, "site", "dev", "articles", "b.html"))))
)
# idempotent: a second run adds nothing
stopifnot(add_site_article_meta(file.path(tmp, "site"), file.path(tmp, "src")) == 0L, length(readLines(page)) == 5L)
# planted defect: a page with no <title> is an error, not a silent skip
writeLines("<html><head></head></html>", page)
stopifnot(inherits(try(add_article_meta(page, "d"), silent = TRUE), "try-error"))
unlink(tmp, recursive = TRUE)
cat("article meta: PASS\n")
