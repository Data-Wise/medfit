# collation_is_c(): does the session's LC_COLLATE sort in C (byte) order, upper case before lower case?
# CRAN's macOS x86_64 and oldrel arm64 builders accept `Sys.setlocale("LC_COLLATE", "en_US.UTF-8")` but still sort in
# C order, so a test that needs a locale-aware sort to differ from the radix sort must skip there (0.21.3, #594, #595).
# `sorter` is an argument so a test can pass a stand-in and exercise both outcomes on any platform.
collation_is_c <- function(sorter = sort) {
  identical(sorter(c("a", "B"), method = "shell"), c("B", "a"))
}
