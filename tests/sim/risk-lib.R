# Risk tier of a pull request (plan Q-2 and review R-1): a PR is high-risk when it changes a file the optimizer sees
# (tests/sim/risk-files.txt). A high-risk PR must carry the seven-check admission checklist in its body, each item
# ticked or marked "n/a: <reason>"; the `risk-tier` workflow runs this, because a test cannot see a diff.

risk_items <- c("independent oracle", "reliability cell", "planted defect", "metamorphic invariance", "fault injection",
                "registration", "platform run")

risk_or <- function(a, b) if (is.null(a) || is.na(a)) b else a

risk_changed <- function(changed, risk_files) intersect(changed, risk_files)

# the checklist lines of a PR body -> the admission numbers that are ticked or n/a with a reason
risk_checked <- function(body) {
  lines <- trimws(unlist(strsplit(risk_or(body, ""), "\r?\n")))
  ok <- integer()
  for (n in seq_along(risk_items)) {
    ticked <- grepl(sprintf("^[-*] \\[[xX]\\] *%d[.)]", n), lines)
    na <- grepl(sprintf("^[-*] \\[ ?\\] *%d[.)] *n/a: *\\S", n), lines)
    if (any(ticked) || any(na)) ok <- c(ok, n)
  }
  ok
}

# list(high = logical, files = changed risk files, missing = admission items without a tick or an n/a reason)
risk_check <- function(changed, risk_files, body, head_ref = "", base_ref = "", head_id = "", base_id = "") {
  files <- risk_changed(changed, risk_files)
  release <- identical(head_ref, "dev") && identical(base_ref, "main") &&
    grepl("^[1-9][0-9]*$", head_id) && identical(head_id, base_id)
  if (release || !length(files)) return(list(high = FALSE, files = character(), missing = integer()))
  list(high = TRUE, files = files, missing = setdiff(seq_along(risk_items), risk_checked(body)))
}

risk_paths <- function(path) {
  bytes <- readBin(path, "raw", n = file.size(path))
  if (!length(bytes)) return(character())
  ends <- which(bytes == as.raw(0))
  if (!length(ends) || ends[length(ends)] != length(bytes)) stop("truncated path list")
  starts <- c(1L, utils::head(ends, -1L) + 1L)
  if (any(ends <= starts)) stop("empty path")
  paths <- vapply(seq_along(ends), function(i) rawToChar(bytes[starts[i]:(ends[i] - 1L)]), "")
  if (any(!validUTF8(paths))) stop("invalid path encoding")
  Encoding(paths) <- "UTF-8"
  paths
}

risk_manifest <- function(path) {
  files <- withCallingHandlers(readLines(path, encoding = "UTF-8"),
                               warning = function(w) stop("invalid risk manifest"))
  if (!length(files) || anyDuplicated(files) || any(!validUTF8(files)) ||
        any(!grepl("^[A-Za-z0-9_.-]+(/[A-Za-z0-9_.-]+)*$", files)) ||
        any(grepl("(^|/)[.]{1,2}(/|$)", files))) stop("invalid risk manifest")
  files
}
