## Release notes

This is medfit 0.22.2, a test-only fix. It follows 0.21.3, which CRAN accepted on 2026-11-28; the gap is about 4 days.
The reason for the quick update: the CRAN check results for 0.21.3 show `tests` ERROR on r-release-macos-x86_64,
r-oldrel-macos-arm64 and r-oldrel-macos-x86_64. One planted-defect test (`test-sem-product-token.R`, line 162) assumed
that setting `LC_COLLATE` to `en_US.UTF-8` makes `sort()` locale-aware; on those macOS builders the locale is accepted
but `sort()` still returns C order (`"B:a"` instead of `"a:B"`). The package code was correct. The test now probes the
collation and skips where it is C order. `R/`, `man/` and `NAMESPACE` are identical to 0.21.3, so no function changes.

The previous CRAN release before 0.21.3 was 0.3.2; 0.21.3 carried all development since, so the version jump to it was
intentional.

## Test environments

* local macOS (aarch64), R 4.6.2: `R CMD check --as-cran --run-donttest` on the 0.22.2 tarball, with `NOT_CRAN` unset,
  `_R_CHECK_LIMIT_CORES_=TRUE` and the CRAN-incoming variables, run twice: with the Suggests packages available, and with
  `_R_CHECK_DEPENDS_ONLY_=true` and `_R_CHECK_SUGGESTS_ONLY_=true`. Each whole check took about 1 minute.
* win-builder (2026-12-01, the `v0.22.2` tarball): R 4.6.2 (release) and R-devel (r90926), each Status 1 NOTE (the one
  below); install 17 to 18 s, check 183 to 188 s.
* GitHub Actions: Ubuntu 24.04 (R release, devel, oldrel-1 and R release without the Suggests packages), macOS and
  Windows (R release). The heaviest tests and simulation gates run on the maintainer's machine rather than on hosted
  runners.

## R CMD check results

0 errors | 0 warnings | 1 note

* checking CRAN incoming feasibility ... NOTE: "Days since last update: 3". Expected: this release fixes a test that
  fails on CRAN's own macOS builders, as described above.

## Tests

Under CRAN's settings the suite gives 1,801 passing expectations with the Suggests packages available and 1,396 without
them, no failures and no warnings; the tests take about 8 seconds. This is fewer than the 0.21.3 count because since
then 49 heavy test files (the local-only tier) run only on the maintainer's machine and in `NOT_CRAN=true` runs.

## Dependencies

No change to the package's dependencies. Suggests packages are used conditionally (`requireNamespace()` in code and
`skip_if_not_installed()` in tests); the `_R_CHECK_DEPENDS_ONLY_` pass above confirms the package checks without them.

## Downstream dependencies

One CRAN reverse dependency, RMediation (Suggests; `tools::package_dependencies(reverse = TRUE)` on 2026-12-01).
None of the package code changed since 0.21.3, and the dependents were checked anyway: RMediation 1.11.3 (the version
CRAN published on 2026-12-01) was checked with `R CMD check --as-cran`, `NOT_CRAN` unset, against medfit 0.21.3 and against
0.22.2 in two private libraries. Both runs gave the same result: tests [ FAIL 0 | WARN 0 | SKIP 17 | PASS 2986 ] and the
same warnings, which come from the setup (tarball built without vignettes; re-checking an already published version).
Not run: `NOT_CRAN=true`, other platforms.
