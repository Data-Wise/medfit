## Release notes

This is medfit 0.22.2, a test-only fix. It follows 0.21.3, which CRAN accepted on 2026-11-28; the gap was 4 days at the
time of the checks below.
The reason for the quick update: the CRAN check results for 0.21.3 show `tests` ERROR on r-release-macos-x86_64,
r-oldrel-macos-arm64 and r-oldrel-macos-x86_64. One planted-defect test (`test-sem-product-token.R`, line 162) assumed
that setting `LC_COLLATE` to `en_US.UTF-8` makes `sort()` locale-aware; on those macOS builders the locale is accepted
but `sort()` still returns C order (`"B:a"` instead of `"a:B"`). The package code was correct. The test now probes the
collation and skips where it is C order. `R/`, `man/` and `NAMESPACE` are identical to 0.21.3, so no function changes.

The previous CRAN release before 0.21.3 was 0.3.2; 0.21.3 carried all development since, so the version jump to it was
intentional.

Five Windows and Linux rows on CRAN's check page still showed 0.3.2 on 2026-12-03. They failed at install with "Class union
has not been registered with S4; please call S4_register(new_union(class_integer, class_double, NULL))", the
incompatibility between 0.3.2 and S7 1.0.0. 0.21.3 registers the unions with S4 (`R/classes.R`). On the check page of
2026-12-06 all five read 0.21.3 OK, so the rows have cleared. Installing the `v0.3.2` tag against S7 1.0.0 locally still
reproduces the error, while 0.22.2 installs and checks cleanly.

## Test environments

* local macOS (aarch64), R 4.6.2: `R CMD check --as-cran --run-donttest` on the 0.22.2 tarball, with `NOT_CRAN` unset,
  `_R_CHECK_LIMIT_CORES_=TRUE` and the CRAN-incoming variables, run twice: with the Suggests packages available, and with
  `_R_CHECK_DEPENDS_ONLY_=true` and `_R_CHECK_SUGGESTS_ONLY_=true`. Each whole check took about 1 minute.
* local macOS (aarch64), R 4.5.3 (the oldrel version, installed with rig): `R CMD check --as-cran --run-donttest` on the
  0.22.2 tarball built from the `v0.22.2` tag, with `NOT_CRAN` unset, run twice as above: with the Suggests packages
  available (Status OK, tests `[ FAIL 0 | WARN 0 | SKIP 48 | PASS 1801 ]`) and with `_R_CHECK_DEPENDS_ONLY_=true` and
  `_R_CHECK_SUGGESTS_ONLY_=true` (Status OK, tests `[ FAIL 0 | WARN 0 | SKIP 79 | PASS 1396 ]`). The incoming
  feasibility check ran without the remote part, so the "Days since last update" NOTE did not appear in these runs.
* local macOS (aarch64), R 4.6.2 with S7 1.0.0 (the CRAN version) in a scratch library: the same CRAN-mode check on the
  tarball, Status OK, tests `[ FAIL 0 | WARN 0 | SKIP 48 | PASS 1801 ]`.
* win-builder (2026-12-01 and 2026-12-02, the `v0.22.2` tarball): R 4.6.2 (release), R 4.5.3 (oldrelease) and R-devel
  (r90926), each Status 1 NOTE (the one below); install 17 to 22 s, check 183 to 219 s. On R 4.5.3 the tests gave
  `[ FAIL 0 | WARN 0 | SKIP 55 | PASS 1790 ]`.
* GitHub Actions: Ubuntu 24.04 (R release, devel, oldrel-1 and R release without the Suggests packages), macOS and
  Windows (R release). The heaviest tests and simulation gates run on the maintainer's machine rather than on hosted
  runners.

Not run: macOS Ventura 13.x and Intel macOS (CRAN's three failing macOS flavors run Ventura). The failing test is not
part of the CRAN-mode test subset in 0.22.2 (`tests/testthat.R`), and that subset was measured as above. macbuilder
(release builder, macOS Tahoe 26.6) was tried twice and failed both times at `checking package dependencies`, because
the builder's package library was empty ("Packages required but not available: 'S7', 'checkmate', ..."). That is a
builder fault and not a result for medfit, so no macbuilder result is claimed.

## R CMD check results

0 errors | 0 warnings | 1 note

* checking CRAN incoming feasibility ... NOTE: "Days since last update" (4 at the time of the checks above; about 10 for an upload on 2026-12-08, since 0.21.3 was published on 2026-11-28). Expected:
  this release fixes a test that fails on CRAN's own macOS builders, as described above.

## Tests

Under CRAN's settings the suite gives 1,801 passing expectations with the Suggests packages available and 1,396 without
them, no failures and no warnings; the tests take about 8 seconds. This is fewer than the 0.21.3 count because since
then 49 heavy test files (the local-only tier) run only on the maintainer's machine and in `NOT_CRAN=true` runs.

The full local suite (`NOT_CRAN=true`, all 249 test files, the installed package, S7 1.0.0, R 4.6.2) gave 2,779 tests and
23,395 expectations with 0 failures, 0 errors, 5 skipped and 1 warning (measured on 2026-12-01). The warning is a file-open
warning in `test-restore-docs.R` ("the help pages describe the unresolved result"): that test reads the installed help
pages, and the scratch library used for this run could not supply them. The file is outside the CRAN-mode test subset, so
it does not run under CRAN's settings.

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
