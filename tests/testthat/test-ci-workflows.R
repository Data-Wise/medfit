# Guards for two mistakes found in review of the 0.11.0 CI work (Codex R4, 2026-10-17): the weekly S7 watch ran its
# lifecycle gate with the failure mutant planted unconditionally (a trial commit's edit survived a silent
# `git revert`), and its seen-version file still held the trial placeholder. The workflow files live in the repository
# checkout, not in the installed package, so these run on a checkout (the CI jobs) and skip elsewhere.

wf_path <- function(...) testthat::test_path("..", "..", ".github", ...)

test_that("the S7 watch plants the gate mutant only on request", {
  f <- wf_path("workflows", "s7-watch.yaml")
  skip_if_not(file.exists(f), "no .github directory (installed package)")
  lines <- readLines(f)
  mut <- grep("^\\s*MUTANT:", lines, value = TRUE)
  expect_length(mut, 1L)
  expect_match(mut, "force_gate_failure", info = "MUTANT must be conditional on the force_gate_failure input")
  expect_false(any(grepl("^\\s*MUTANT:\\s*[A-Za-z]", lines)), info = "an unconditional MUTANT literal is planted")
  expect_false(any(grepl("^\\s*push:", lines)), info = "the trial push trigger was left in")
})

test_that("the S7 watch's seen version is a real CRAN version, not a trial placeholder", {
  f <- wf_path("s7-cran-seen.txt")
  skip_if_not(file.exists(f), "no .github directory (installed package)")
  v <- trimws(readLines(f, n = 1L))
  expect_match(v, "^[0-9]+\\.[0-9]+\\.[0-9]+$")
  expect_false(identical(v, "0.0.0"), info = "the trial value 0.0.0 would open an issue on the first scheduled run")
})

test_that("planted defect: the checks above reject the two mistakes they guard against", {
  bad <- c("        env:", "          MUTANT: nounion")
  good <- c("        env:",
            "          MUTANT: ${{ github.event.inputs.force_gate_failure == 'true' && 'nounion' || '' }}")
  literal <- function(x) any(grepl("^\\s*MUTANT:\\s*[A-Za-z]", x))
  expect_true(literal(bad))
  expect_false(literal(good))
})

test_that("monthly QC propagates PR gate failures after uploading artifacts", {
  f <- wf_path("workflows", "qc-monthly.yaml")
  skip_if_not(file.exists(f), "no .github directory (installed package)")
  skip_if_not_installed("yaml")
  steps <- yaml::read_yaml(f)$jobs$gates$steps
  names <- vapply(steps, function(x) if (is.null(x$name)) "" else x$name, "")
  gate <- which(names == "Run the gates of this shard (--sim)")
  upload <- which(vapply(steps, function(x) {
    if (is.null(x$uses)) FALSE else startsWith(x$uses, "actions/upload-artifact@")
  }, TRUE))
  final <- which(names == "Fail PR shard when its gate failed")
  expect_length(gate, 1L)
  expect_length(upload, 1L)
  expect_length(final, 1L)
  if (length(final) != 1L) return()
  expect_true(gate < upload && upload < final)
  expect_true(isTRUE(steps[[gate]][["continue-on-error"]]))
  expect_identical(steps[[final]]$`if`, "always() && github.event_name == 'pull_request'")
  script <- steps[[final]]$run
  expect_match(script, "steps.gate.outcome", fixed = TRUE)
  for (outcome in c("success", "failure")) {
    path <- withr::local_tempfile(fileext = ".sh")
    writeLines(gsub("${{ steps.gate.outcome }}", outcome, script, fixed = TRUE), path)
    result <- suppressWarnings(system2("sh", path, stdout = TRUE, stderr = TRUE))
    status <- attr(result, "status")
    if (outcome == "success") expect_null(status) else expect_identical(status, 1L)
  }
})

test_that("coverage is reserved for main PRs and pushes", {
  f <- wf_path("workflows", "test-coverage.yaml")
  skip_if_not(file.exists(f), "no .github directory (installed package)")
  skip_if_not_installed("yaml")
  workflow <- yaml::read_yaml(f)
  # YAML 1.1 readers can interpret the unquoted GitHub 'on' key as TRUE.
  triggers <- workflow[[if ("on" %in% names(workflow)) "on" else "TRUE"]]
  expect_identical(triggers$push$branches, "main")
  expect_identical(triggers$pull_request$branches, "main")
  expect_null(triggers$push$paths)
  expect_null(triggers$push$`paths-ignore`)
  expect_null(triggers$pull_request$paths)
  expect_null(triggers$pull_request$`paths-ignore`)
  scope <- workflow$jobs$`coverage-scope`
  expect_identical(scope$outputs$run_coverage, "${{ steps.scope.outputs.run_coverage }}")
  expect_identical(scope$steps[[1]]$with$`fetch-depth`, 0L)
  expect_identical(scope$steps[[2]]$run,
                   "python3 -m unittest discover -s .github/scripts -p test_coverage_scope.py")
  expect_identical(scope$steps[[3]]$id, "scope")
  expect_identical(scope$steps[[3]]$run, "python3 .github/scripts/coverage_scope.py")
  coverage <- workflow$jobs$`test-coverage`
  expect_identical(coverage$needs, "coverage-scope")
  expect_identical(coverage$`if`, paste0(
    "${{ !cancelled() && (needs.coverage-scope.result != 'success' || ",
    "needs.coverage-scope.outputs.run_coverage != 'false') }}"
  ))
})

test_that("coverage scope regression scenarios pass in a checkout", {
  scripts <- wf_path("scripts")
  skip_if_not(file.exists(file.path(scripts, "test_coverage_scope.py")), "no workflow scripts")
  python <- Sys.which("python3")
  skip_if_not(nzchar(python), "python3 unavailable")
  result <- suppressWarnings(system2(python, c(
    "-m", "unittest", "discover", "-s", shQuote(scripts), "-p", "test_coverage_scope.py"
  ), stdout = TRUE, stderr = TRUE))
  expect_null(attr(result, "status"), info = paste(result, collapse = "\n"))
})

test_that("only the macOS package check omits Quarto setup", {
  check <- wf_path("workflows", "R-CMD-check.yaml")
  site <- wf_path("workflows", "pkgdown.yaml")
  skip_if_not(file.exists(check) && file.exists(site), "no .github directory (installed package)")
  skip_if_not_installed("yaml")

  check_steps <- yaml::read_yaml(check)$jobs$`R-CMD-check`$steps
  site_jobs <- yaml::read_yaml(site)$jobs
  find_action <- function(steps, action) {
    Filter(function(step) startsWith(step$uses %||% "", paste0(action, "@")), steps)
  }
  quarto_action <- "quarto-dev/quarto-actions/setup"
  quarto_check <- find_action(check_steps, quarto_action)
  deps <- find_action(check_steps, "r-lib/actions/setup-r-dependencies")
  expect_length(quarto_check, 1L)
  expect_length(deps, 1L)
  expect_identical(quarto_check[[1L]]$`if`, "runner.os != 'macOS'")
  expect_identical(deps[[1L]]$with$`install-quarto`, "${{ runner.os == 'macOS' && 'false' || 'auto' }}")
  quarto_site <- find_action(unlist(lapply(site_jobs, function(job) job$steps), recursive = FALSE), quarto_action)
  expect_length(quarto_site, 1L)
  expect_null(quarto_site[[1L]]$`if`)
})

# Review 2026-11-26 (W3, W8): release PR #556's required check hung in setup-r for 5 hours (only the 300-minute job
# limit fired), and three workflows had no limit at all.
test_that("every job in the long-running workflows has a timeout and the install steps have their own", {
  skip_if_not_installed("yaml")
  files <- c("R-CMD-check.yaml", "test-coverage.yaml", "claude.yml", "revdep-check.yaml", "rhub.yaml")
  skip_if_not(file.exists(wf_path("workflows", files[1L])), "no .github directory (installed package)")
  for (f in files) {
    jobs <- yaml::read_yaml(wf_path("workflows", f))$jobs
    for (nm in names(jobs)) {
      expect_false(is.null(jobs[[nm]][["timeout-minutes"]]),
                   info = paste0(f, ": job `", nm, "` has no timeout-minutes"))
    }
  }
  for (f in c("R-CMD-check.yaml", "test-coverage.yaml")) {
    jobs <- yaml::read_yaml(wf_path("workflows", f))$jobs
    for (nm in names(jobs)) for (st in jobs[[nm]]$steps) {
      u <- st$uses %||% ""
      if (grepl("^r-lib/actions/setup-r@", u)) expect_lte(st[["timeout-minutes"]] %||% Inf, 15)
      if (grepl("^r-lib/actions/setup-r-dependencies@", u)) expect_lte(st[["timeout-minutes"]] %||% Inf, 60)
    }
  }
})

test_that("planted defect: a job or install step without a timeout is detected", {
  skip_if_not_installed("yaml")
  bare <- yaml::read_yaml(text = "jobs:\n  a:\n    runs-on: x\n    steps:\n      - uses: r-lib/actions/setup-r@v2\n")
  expect_null(bare$jobs$a[["timeout-minutes"]])
  expect_null(bare$jobs$a$steps[[1L]][["timeout-minutes"]])
})

test_that("the hosted smoke subset in tests/testthat.R matches enough test files", {
  f <- testthat::test_path("..", "testthat.R")
  skip_if_not(file.exists(f), "no tests/testthat.R (installed package)")
  src <- paste(readLines(f), collapse = "\n")
  smoke <- eval(parse(text = sub(".*\\nsmoke <- (paste0\\(.*?\\n\\)).*", "\\1", src)))
  files <- sub("^test-(.*)\\.R$", "\\1", list.files(testthat::test_path(), "^test-.*\\.R$"))
  n <- sum(grepl(smoke, files))
  expect_gte(n, 35L)
  expect_lt(n, 80L)
  expect_match(src, "hosted", fixed = TRUE)
})

# site redesign G1: the weekly crawl of the published site runs its fixture test first, crawls both trees, and
# opens an issue on failure; the fixture test itself must fail on each planted defect
site_links_problems <- function(lines) {
  bad <- character()
  lines <- lines[!grepl("^\\s*#", lines)] # a commented-out step does not run
  issue <- grep("name: Open or update the broken-links issue", lines)
  if (length(issue) && any(grepl("^\\s*if:.*\\bfalse\\b", lines[issue + 1L]))) {
    bad <- c(bad, "the issue step is disabled")
  }
  if (!any(grepl("^\\s*-\\s*cron:", lines))) bad <- c(bad, "no schedule")
  if (!any(grepl("sh scripts/test-check-site-links\\.sh", lines))) bad <- c(bad, "the crawler fixture test is not run")
  if (!any(grepl("check-site-links\\.py \"\\$SITE\" --exclude dev/", lines))) bad <- c(bad, "the root is not crawled")
  if (!any(grepl("check-site-links\\.py \"\\$\\{SITE\\}dev/\"", lines))) bad <- c(bad, "dev/ is not crawled")
  if (!any(grepl("gh issue create", lines))) bad <- c(bad, "no issue on failure")
  if (any(grepl("^\\s*push:", lines))) bad <- c(bad, "a push trigger was left in")
  bad
}

test_that("the site-links workflow crawls both trees and opens an issue", {
  f <- wf_path("workflows", "site-links.yaml")
  skip_if_not(file.exists(f), "no .github directory (installed package)")
  expect_identical(site_links_problems(readLines(f)), character())
})

test_that("planted defects: the site-links checks catch a dropped crawl and a dropped fixture test", {
  f <- wf_path("workflows", "site-links.yaml")
  skip_if_not(file.exists(f), "no .github directory (installed package)")
  lines <- readLines(f)
  expect_match(site_links_problems(grep("SITE\\}dev/", lines, invert = TRUE, value = TRUE)), "dev/ is not crawled")
  expect_match(site_links_problems(grep("test-check-site-links", lines, invert = TRUE, value = TRUE)), "fixture")
  expect_match(site_links_problems(c(lines, "  push:")), "push trigger")
  expect_match(site_links_problems(sub("^(\\s*)(.*gh issue create)", "\\1# \\2", lines)), "no issue")
  expect_match(site_links_problems(sub("^(\\s*)(run: sh scripts/test-check-site)", "\\1# \\2", lines)), "fixture")
  disabled <- sub("if: failure\\(\\).*$", "if: false", lines)
  expect_match(site_links_problems(disabled), "issue step is disabled")
})

# site redesign follow-up: article meta descriptions are added after the build and before any deploy step
article_meta_problems <- function(lines) {
  lines <- lines[!grepl("^\\s*#", lines)]
  build <- grep("name: Build site", lines)
  meta <- grep("run: Rscript scripts/add-article-meta\\.R docs", lines)
  test <- grep("run: Rscript scripts/test-add-article-meta\\.R", lines)
  deploy <- grep("uses: JamesIves/github-pages-deploy-action", lines)
  bad <- character()
  if (!length(test) || !length(build) || test[[1L]] > build[[1L]]) bad <- c(bad, "the fixture test does not run first")
  if (!length(meta)) return(c(bad, "the meta step is not run"))
  if (!length(build) || meta[[1L]] < build[[1L]]) bad <- c(bad, "the meta step runs before the build")
  if (length(deploy) && meta[[1L]] > min(deploy)) bad <- c(bad, "the meta step runs after a deploy")
  bad
}

test_that("the pkgdown workflow adds article meta descriptions between the build and the deploy", {
  f <- wf_path("workflows", "pkgdown.yaml")
  skip_if_not(file.exists(f), "no .github directory (installed package)")
  lines <- readLines(f)
  expect_identical(article_meta_problems(lines), character())
  # planted defects
  expect_match(article_meta_problems(grep("add-article-meta\\.R docs", lines, invert = TRUE, value = TRUE)), "not run")
  expect_match(article_meta_problems(grep("test-add-article-meta", lines, invert = TRUE, value = TRUE)), "fixture")
  step <- "        run: Rscript scripts/add-article-meta.R docs"
  moved <- c(grep("add-article-meta\\.R docs", lines, invert = TRUE, value = TRUE), step)
  expect_match(article_meta_problems(moved), "after a deploy")
})

test_that("the article meta script passes its fixture test", {
  root <- testthat::test_path("..", "..")
  skip_if_not(file.exists(file.path(root, "scripts", "test-add-article-meta.R")), "no scripts directory")
  skip_if_not_installed("yaml")
  old <- setwd(root)
  on.exit(setwd(old), add = TRUE)
  out <- system2(file.path(R.home("bin"), "Rscript"), "scripts/test-add-article-meta.R", stdout = TRUE, stderr = TRUE)
  expect_true(any(grepl("article meta: PASS", out)), info = paste(out, collapse = "\n"))
})

test_that("the site-links crawler fails on each planted defect in its fixture", {
  sh <- testthat::test_path("..", "..", "scripts", "test-check-site-links.sh")
  skip_if_not(file.exists(sh), "no scripts directory (installed package)")
  skip_if(!nzchar(Sys.which("python3")), "python3 not available")
  out <- system2("sh", sh, stdout = TRUE, stderr = TRUE)
  expect_null(attr(out, "status"))
  expect_true(any(grepl("site link crawler: PASS", out)), info = paste(out, collapse = "\n"))
})

wf_on <- function(file) {
  wf <- yaml::read_yaml(file)
  if ("on" %in% names(wf)) wf[["on"]] else wf[["TRUE"]]
}

test_that("lint and pkgdown run on PRs to main and master only", {
  skip_if_not_installed("yaml")
  for (w in c("lint.yaml", "pkgdown.yaml")) {
    f <- wf_path("workflows", w)
    skip_if_not(file.exists(f), "no .github directory (installed package)")
    if (w == "lint.yaml") expect_setequal(unlist(wf_on(f)$push$branches), c("main", "master"))
    br <- unlist(wf_on(f)$pull_request$branches)
    expect_setequal(br, c("main", "master"))
    expect_false("dev" %in% br, info = paste(w, "must not run on dev PRs"))
  }
})

test_that("hosted risk tier covers main and leaves dev to the local guard", {
  skip_if_not_installed("yaml")
  f <- wf_path("workflows", "risk-tier.yaml")
  skip_if_not(file.exists(f), "no .github directory (installed package)")
  expect_identical(unlist(wf_on(f)$pull_request$branches), "main")
})

test_that("check-dev.py runs the harness parity and fixture steps lint.yaml used to run", {
  f <- testthat::test_path("..", "..", "scripts", "check-dev.py")
  skip_if_not(dir.exists(wf_path("workflows")), "no .github directory (installed package)")
  src <- paste(readLines(f), collapse = "\n")
  for (s in c("scripts/harness_parity.py", "scripts/test-integration-guard.py",
              "scripts/test-harness-receipts.py", "scripts/test-risk-tier.sh", "scripts/test-check-dev.py",
              "scripts/test-check-planning-docs.py", "scripts/check-planning-docs.py")) {
    expect_true(grepl(s, src, fixed = TRUE), info = paste("check-dev.py does not run", s))
  }
  for (s in c("--package-only", "--kind", "--as-cran", "sys.executable", "R_LIBS")) {
    expect_true(grepl(s, src, fixed = TRUE), info = paste("check-dev.py lacks", s))
  }
})

# dev-site T4: dev pushes publish /dev/, and no writer can remove or overwrite the other site
site_workflow_problems <- function(workflow) {
  bad <- character()
  need <- function(ok, what) if (!isTRUE(ok)) bad <<- c(bad, what)
  step_of <- function(steps, pattern, field = "run") {
    which(vapply(steps, function(x) grepl(pattern, x[[field]] %||% "", fixed = TRUE), TRUE))
  }
  triggers <- workflow[[if ("on" %in% names(workflow)) "on" else "TRUE"]]
  need(setequal(unlist(triggers$push$branches), c("main", "dev")), "push does not cover main and dev")
  need(setequal(unlist(triggers$push$`paths-ignore`),
                c("planning/**", "tests/**", ".claude/**", "tasks/**", ".STATUS")), "push paths-ignore differs")
  need(is.null(triggers$release), "a release trigger was added")
  need("workflow_dispatch" %in% names(triggers), "no manual run")

  admit <- workflow$jobs$admit
  need(length(step_of(admit$steps, "site-publication.py current")) == 1L, "the source is not checked before the build")
  build <- workflow$jobs$pkgdown
  need(identical(build$needs, "admit"), "the build does not wait for the source check")
  need(identical(build$`if`, "needs.admit.outputs.destination != 'superseded'"), "a superseded push is built")
  need(identical(build$permissions$contents, "read"), "the build can write")
  test <- step_of(build$steps, "python3 -B scripts/test-site-flavor.py")
  flavor <- step_of(build$steps, "python3 scripts/site-flavor.py dev .")
  site <- step_of(build$steps, "pkgdown::build_site_github_pages")
  need(length(flavor) == 1L && identical(build$steps[[flavor[1L]]]$`if`, "needs.admit.outputs.destination == 'dev'"),
       "the dev flavor is not applied to dev only")
  need(length(flavor) && length(site) && flavor[1L] < site[1L], "the flavor does not come before the build")
  need(length(flavor) && length(test) && test[1L] < flavor[1L], "the flavor tests do not run on the unflavored tree")

  publish <- workflow$jobs$deploy
  need(identical(publish$needs, "pkgdown"), "the deploy does not wait for the build")
  need(identical(publish$`if`, "github.event_name != 'pull_request'"), "a pull request can deploy")
  need(identical(publish$concurrency$group, "medfit-gh-pages-writes") && identical(publish$concurrency$queue, "max"),
       "the writers do not share one queue")
  guard <- which(vapply(publish$steps, function(x) identical(x$id, "source"), TRUE))
  writes <- step_of(publish$steps, "JamesIves/github-pages-deploy-action@", "uses")
  need(length(guard) == 1L && length(writes) == 2L && all(guard < writes), "the writes are not guarded")
  if (length(guard) == 1L) {
    need(grepl("site-publication.py verify", publish$steps[[guard]]$run, fixed = TRUE), "the build is not verified")
    need(grepl("superseded", publish$steps[[guard]]$run, fixed = TRUE), "a superseded push fails the deploy")
  }
  if (length(writes) == 2L) {
    dev <- publish$steps[[writes[1L]]]
    root <- publish$steps[[writes[2L]]]
    need(identical(dev$`if`, "steps.source.outputs.destination == 'dev'") && identical(dev$with$`target-folder`, "dev"),
         "the dev write is not limited to dev/")
    need(identical(root$`if`, "steps.source.outputs.destination == 'root'"), "the root write is not limited to root")
    need(identical(root$with$`clean-exclude`, "/dev/"), "the root clean does not keep /dev/")
    after <- step_of(publish$steps, "test -s published/dev/index.html")
    need(length(after) == 1L && after > writes[2L] && identical(publish$steps[[after[1L]]]$`if`, root$`if`) &&
           grepl("test -s published/index.html", publish$steps[[after[1L]]]$run, fixed = TRUE),
         "the published branch is not checked after a root deploy")
  }
  bad
}

test_that("Pages has one publishing queue and separate root and dev destinations", {
  skip_if_not_installed("yaml")
  f <- wf_path("workflows", "pkgdown.yaml")
  skip_if_not(file.exists(f), "no .github directory (installed package)")
  expect_identical(site_workflow_problems(yaml::read_yaml(f)), character())
  script <- paste(readLines(testthat::test_path("..", "..", "scripts", "site-publication.py")), collapse = "\n")
  block <- regmatches(script, regexpr("(?s)IGNORED = \\(.*?\\)", script, perl = TRUE))
  ignored <- gsub('"', "", regmatches(block, gregexpr('"[^"]+"', block))[[1L]])
  triggers <- wf_on(f)
  expect_setequal(ignored, sub("**", "", unlist(triggers$push$`paths-ignore`), fixed = TRUE))
})

test_that("planted defects: the publishing checks catch each lost rule", {
  skip_if_not_installed("yaml")
  f <- wf_path("workflows", "pkgdown.yaml")
  skip_if_not(file.exists(f), "no .github directory (installed package)")
  text <- paste(readLines(f), collapse = "\n")
  plant <- function(from, to) {
    expect_true(grepl(from, text, fixed = TRUE), info = from)
    site_workflow_problems(yaml::yaml.load(sub(from, to, text, fixed = TRUE)))
  }
  expect_match(plant("branches: [main, dev]", "branches: [main]"), "cover main and dev")
  expect_match(plant("'tasks/**', ", ""), "paths-ignore")
  expect_match(plant("clean-exclude: /dev/", "clean-exclude: dev/"), "keep /dev/")
  expect_match(plant("          target-folder: dev\n", ""), "limited to dev/")
  expect_match(plant("test -s published/dev/index.html", "true"), "not checked after a root deploy")
  expect_match(plant("needs.admit.outputs.destination != 'superseded'", "true"), "superseded push is built")
  expect_match(plant("queue: max", "queue: 1"), "one queue")
  expect_match(plant("python3 scripts/site-flavor.py dev .", "true"), "not applied", all = FALSE)
  expect_match(plant("python3 -B scripts/test-site-flavor.py", "true"), "unflavored tree")
})
