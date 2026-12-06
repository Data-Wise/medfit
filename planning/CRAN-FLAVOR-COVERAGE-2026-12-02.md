# CRAN check flavors and where medfit can test each (2026-12-02)

Status: reference note, no code or release effect. Evidence labels: **read** (read from a page, file or log), **measured**
(ran it on this machine), **inference** (reasoned from the others). Answers the question raised after the 0.21.3 macOS
ERRORs: which CRAN platforms can be tested locally, on GitHub, or through a CRAN-side service, and which cannot.
Related: `specs/BRAINSTORM-cran-platform-guards-2026-11-30.md`, `PLAN-followups-0.22.2-2026-12-01.md`.

## 1. The 13 CRAN flavors and what medfit shows on them

Systems read from <https://cran.r-project.org/web/checks/check_flavors.html> (updated 2026-12-03 01:49 CET); medfit
results read from the check page of the same day (0.21.3 is the CRAN version; five rows showed a stale 0.3.2 ERROR that day and all five read 0.21.3 OK on the check page of
2026-12-06, so only the three macOS rows still ERROR; see `PLAN-followups-0.22.2-2026-12-01.md`, issue 3).

| Flavor | OS and hardware | Compiler | LC_CTYPE | medfit | Closest test platform we have |
|---|---|---|---|---|---|
| r-devel-linux-x86_64-debian-clang | Debian testing, Xeon E5-2690 | clang 23.1.5 | C.UTF-8 | 0.21.3 OK | hosted Ubuntu 24.04 R-devel; R-hub `clang*` images (inference) |
| r-devel-linux-x86_64-debian-gcc | Debian testing | GCC 16.2.0 | C.UTF-8 | 0.21.3 OK | hosted Ubuntu 24.04 R-devel; R-hub `gcc16` (inference) |
| r-devel-linux-x86_64-fedora-clang | Fedora 44, Xeon E5-2690 v4 | clang 23.1.0 | en_GB.UTF-8 | 0.21.3 OK | R-hub `nosuggests` (Fedora 44, read from its log, 2026-12-01) |
| r-devel-linux-x86_64-fedora-gcc | Fedora 44 | GCC 16.2.1 | en_GB.UTF-8 | 0.21.3 OK | R-hub `nosuggests` (as above) |
| r-devel-windows-x86_64 | Windows Server 2022, EPYC 7443 | GCC 14.3.0 | German_Germany.utf8 | 0.21.3 OK (was a stale 0.3.2 ERROR on 2026-12-03) | win-builder R-devel |
| r-patched-linux-x86_64 | Debian testing | GCC 15.3.0 | C.UTF-8 | 0.21.3 OK (was a stale 0.3.2 ERROR on 2026-12-03) | hosted Ubuntu 24.04 R release; R-hub `ubuntu-next` (inference) |
| r-release-linux-x86_64 | Debian testing | GCC 15.3.0 | C.UTF-8 | 0.21.3 OK (was a stale 0.3.2 ERROR on 2026-12-03) | hosted Ubuntu 24.04 R release; R-hub `ubuntu-release` |
| r-release-macos-arm64 | macOS 15.7.1, Apple M3 Ultra | Apple Clang 1700 | en_US.UTF-8 | 0.21.3 OK | local macOS arm64, hosted `macos-latest`, R-hub `macos-arm64` |
| **r-release-macos-x86_64** | **macOS 13.3.1 (Ventura), Mac mini i5 6-core** | Apple Clang 1403 | en_US.UTF-8 | **0.21.3 ERROR (tests)** | **none** |
| r-release-windows-x86_64 | Windows Server 2022, EPYC 7443 | GCC 14.3.0 | German_Germany.utf8 | 0.21.3 OK (was a stale 0.3.2 ERROR on 2026-12-03) | win-builder release; hosted `windows-latest`; R-hub `windows` |
| **r-oldrel-macos-arm64** | **macOS 13.4 (Ventura), Mac mini M1** | Apple Clang 1400 | en_US.UTF-8 | **0.21.3 ERROR (tests)** | **none** |
| **r-oldrel-macos-x86_64** | **macOS 13.3.1 (Ventura), Mac mini i5 6-core** | Apple Clang 1403 | en_US.UTF-8 | **0.21.3 ERROR (tests)** | **none** |
| r-oldrel-windows-x86_64 | Windows Server 2022, Xeon E5-2680 v4 | GCC 14.3.0 | German_Germany.utf8 | 0.21.3 OK (was a stale 0.3.2 ERROR on 2026-12-03) | win-builder oldrelease |

Check time (`Tcheck`, 0.21.3, read): 780 s and 803 s on the two x86_64 macOS flavors against 93 s and 105 s on the arm64 ones
(7.6 to 8.4 times slower); RMediation 1.11.3 shows the same pattern, 1,681 s and 1,596 s against 186 s and 270 s (5.9 to 9.0
times). **Inference:** these Intel Mac minis are slow builders, and nothing we run reproduces their speed.

## 2. What is available

**This machine** (measured 2026-12-02): Apple M5 Pro, arm64, macOS 27.2.1, one R install (Homebrew R 4.6.2, OpenBLAS 0.3.34,
`LC_COLLATE` en_US); `rig list` is empty, so no oldrel R is installed now. Rosetta is present but there is no x86_64 R.
The Docker CLI is installed and its daemon was not running. `en_US.UTF-8` and `de_DE.UTF-8` locales exist. Installed:
rhub 2.0.1, devtools 2.5.2, urlchecker, spelling, lintr, covr, rcmdcheck, goodpractice; revdepcheck is not.
`scripts/assess.sh` covers the CRAN-mode check, the Suggests-only check, a scan of tests that change the locale, and a locale
emulation that reproduces the 0.21.3 failure on this machine.

**GitHub Actions** (read from `.github/workflows/`): `R-CMD-check` on `main` only, with `macos-latest` release,
`windows-latest` release, Ubuntu 24.04 R-devel, release and oldrel-1, and a noSuggests job; lint, risk-tier and pkgdown on PRs;
the simulation gates on PRs to `main`; `qc-monthly` on the OpenBLAS runner. This is the r-lib `check-standard` matrix.

**CRAN-side and community services:**

| Service | Covers | Status for medfit |
|---|---|---|
| win-builder (`devtools::check_win_devel()`, `_release()`, `_oldrelease()`) | Windows R-devel, release, oldrelease | used for 0.22.2: each Status 1 NOTE |
| mac-builder (`devtools::check_mac_release()`, `_devel()`) | macOS arm64 only, newer than Ventura (Tahoe 26.6) | failed twice for 0.22.2: builder library empty, no package result |
| R-hub v2 (`rhub::rhub_check()`, or `gh workflow run rhub.yaml -f config=...`) | `linux`, `macos` (Intel, R-devel, macOS 26.6.1), `macos-arm64`, `windows`, and `atlas`, `mkl`, `intel`, `noremap`, `lto`, `nosuggests`, `donttest`, `clang16` to `clang23`, `gcc13` to `gcc16`, `ubuntu-*`, sanitizers, `valgrind`, `rchk` | 2026-12-03 `atlas` and `mkl` on `dev`: both OK (section 3). 2026-12-01 pre-upload run on `v0.22.2`: `macos` and `donttest` passed, `nosuggests` failed at dependency setup (a missing `libopenblasp.so.0` while building `lavaan`: an image fault, section 3); `macos` on `v0.21.3` gave FAIL 0 (run 46782964569), so R-hub does not reproduce the Ventura failure. The 2026-12-03 `nosuggests` rerun on `dev` (run 47020911478) failed the same way as the first |
| R-universe | linux, macOS, Windows, wasm builds | read for RMediation 1.11.3: all OK |

devtools 2.5.2 (read): `check_rhub()` and `release()` are deprecated; use `rhub::rhub_check()` and
`usethis::use_release_issue()`. The `check_win_*`, `check_mac_*`, `check()`, `spell_check()` and `submit_cran()` functions are current.
R Packages (2nd edition), chapter 22, lists GitHub Actions first, then R-hub, win-builder and mac-builder.

## 3. Gaps

1. **macOS Ventura (3 flavors).** No platform we can reach runs it: local is macOS 27, R-hub's macOS images are 26.6.1, mac-builder
   is 26.6. The 0.22.2 fix is therefore proven only by CRAN's own recheck; the local emulation shows the old test fails and the new one skips.
2. **Check time on the Intel macOS builders.** Not reproducible; the only control is running fewer tests under CRAN's settings
   (0.22.2 does, about 8 s locally).
3. **Fedora 44 flavors.** R-hub `nosuggests` runs on Fedora 44, but its 0.22.2 job never reached a check: `lavaan` failed to build because the installed `quadprog` binary needs `libopenblasp.so.0`, which the image lacks (read from the log; the image's BLAS is FlexiBLAS). That platform installs Suggests too (`dependencies: "all"`) and only sets `_R_CHECK_DEPENDS_ONLY_` for the check. A rerun on `dev` at `68de284e` (run 47020911478, read 2026-12-06) failed the same way, so Fedora stays unchecked on R-hub. Fedora has the en_GB locale.
4. **Locale variety.** CRAN uses en_US (macOS), en_GB (Fedora), C.UTF-8 (Debian) and German (Windows); no runner of ours uses
   German or en_GB.
5. **BLAS and numerics.** Local and the gates use OpenBLAS; the R-hub `atlas`, `mkl` and `intel` platforms offer other libraries and
   have no recorded use for medfit. A spot check on `atlas` and `mkl` ran on `dev` at `0962866f` (run 47012223991, measured 2026-12-03): both jobs gave R CMD check
   Status OK and tests `[ FAIL 0 | WARN 0 | SKIP 49 | PASS 1813 ]` on x86_64 Linux, R-devel r91013 with Intel MKL 2025.3 (LAPACK 3.12.1)
   and R-devel r91009 with ATLAS 3.10 (LAPACK 3.12.0). It ran the CRAN-mode smoke subset only, so it shows that subset agrees across BLAS
   libraries; the full suite and the simulation gates did not run.

## 4. Sources

- <https://cran.r-project.org/web/checks/check_flavors.html> and `check_results_medfit.html`, read 2026-12-03 01:49 CET
- <https://cran.r-project.org/web/packages/policies.html> (two major platforms; 48 hours before corrections; `--as-cran`)
- <https://r-pkgs.org/release.html> (R Packages, 2nd edition, "Releasing to CRAN")
- <https://github.com/r-lib/actions> (`examples/check-standard.yaml`), <https://r-hub.github.io/rhub/>, <https://devtools.r-lib.org/reference/check_win.html>
