# R-devel setup and cache benchmark

The existing dependency cache kept the Ubuntu R-devel job under seven
minutes in both 0.23.1 runs. Successful cold jobs in 0.23.0 took 25–28
minutes. Preserve the existing cache and measure macOS next. The 0.23.1
release PR waited 16m24s for the macOS matrix job.

## Hosted observations

Five consecutive R-CMD-check runs from 0.23.0 and 0.23.1 ran on Ubuntu
24.04 x86_64, image `20261129.29.1`, with R-devel 4.7.0. The six preceding
0.22.x runs give an earlier warm-cache reference. This is a retrospective
benchmark of hosted logs and job metadata from worktree base `555ef5c7`.
No new hosted trial was dispatched. The runs do not hold source, R revision
and cache state fixed, so the timing difference is observational.

Times are seconds. R download is the `Downloading R` log group.
Package fetch is elapsed from pak's download announcement to the last
source receipt and may overlap other work. Build span is the wall interval
between the first pak build start and last build completion and includes
gaps. OpenMx is pak's reported duration and is already inside that span.
R setup includes the R download, and dependency setup includes the package
fetch, builds and restore. The parenthesized times under R and Dependencies
are their respective download measurements. The parenthesized time under
Build is OpenMx.

| Run | Revision | Restore | R | Dependencies | Build | Check | Job |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| [0.23.0 PR, failed](https://github.com/Data-Wise/medfit/actions/runs/49235797375) | r91071 | Miss | 26 (0.31) | 1,562 (4.25) | 1,525 (691) | 190 | 1,801 |
| [0.23.0 PR](https://github.com/Data-Wise/medfit/actions/runs/49314021598) | r91071 | Miss | 28 (0.38) | 1,413 (3.95) | 1,383 (625) | 184 | 1,668 |
| [0.23.0 main](https://github.com/Data-Wise/medfit/actions/runs/49340729585) | r91071 | Miss | 25 (0.25) | 1,302 (3.35) | 1,277 (577) | 160 | 1,524 |
| [0.23.1 PR](https://github.com/Data-Wise/medfit/actions/runs/49645683459) | r91092 | Fallback | 30 (1.17) | 79 (1.25) | 34 (reused) | 258 | 391 |
| [0.23.1 main](https://github.com/Data-Wise/medfit/actions/runs/49651746221) | r91092 | Fallback | 38 (0.29) | 70 (0.94) | 31 (reused) | 220 | 355 |

The cold runs built 96 packages from source. The warm 0.23.1 jobs restored
the same 255 MiB archive in about 3–4 seconds, then built three packages.
The six earlier warm jobs at r91005 spent 27–50 seconds on dependencies.
In all eleven jobs, R setup took 24–39 seconds and its binary download
took at most 1.2 seconds. OpenMx accounted for about 45% of the
cold build span. Target dependency reuse before optimizing R downloads.

## Cache visibility

The 0.23.0 PR saved its archive under `refs/pull/643/merge`. The main push
could not see the PR archive. It also requested a different exact key, and
its fallback missed. The successful main push saved a cache that both
0.23.1 runs restored. This directly demonstrates fallback reuse from
r91071 to r91092 with the same runner image and R compatibility prefix.
The exact key also includes the dependency lock hash. The prefix contains
the OS, architecture, R compatibility identifiers and cache version. It
does not encode the full runner image or compiler version. The action
resolves dependencies before the restore and installs from the resulting
lock afterward. See [GitHub cache scope] and the [action at the observed SHA].

At measurement, the cache API reported 79 entries totaling 10.70 GB
(9.97 GiB), with two matching R-devel entries on main and two on PR merge
refs. The repository API reported a 10 GB limit and seven-day maximum
retention. The gap between the last November release sample and the first
December 14 miss exceeded seven days. Expiry or capacity eviction of the
older main cache is plausible. The live inventory cannot establish which
occurred or which limits applied then.
See [GitHub cache retention].

## Recommendation

1. Keep the existing pak cache and all release gates. At release prep,
   inspect the current main cache inventory read-only. A compatible prefix
   on main is useful evidence. The actual restore log decides whether it
   was used. Expect a cold build when no usable main entry survives.
2. Profile macOS setup and package check before adding any cache. In the
   [0.23.1 release PR][0.23.1 PR], macOS dependency setup was 68 seconds,
   Quarto setup 126 seconds, R setup 214 seconds, and package check 531
   seconds, including 264 seconds in `testthat.R`. On the main push,
   macOS was still the last R-CMD-check job at 7m33s from workflow creation.
   [Pages publication](https://github.com/Data-Wise/medfit/actions/runs/49651746201)
   finished at 9m32s from its workflow creation. Compare repeated warm macOS
   runs before deciding which phase to change.
3. If the next release has another cold R-devel miss, consider one
   separately authorized, dependency-only warm-up from trusted main during
   release preparation. Reuse the existing restore key and unchanged
   release dependency inputs. Record the runner image, compiler, R revision,
   compatibility prefix and dependency versions. Compare against a cold
   control on the same inputs. Include the warm-up in total compute and in
   elapsed time if it cannot overlap release prep. Require a shorter release
   critical path, successful OpenMx loading and identical check outcomes
   before adopting it. An incompatible or missing cache must fall back to
   a fresh build. Keep the current release-only cadence meanwhile.

[0.23.1 PR]: https://github.com/Data-Wise/medfit/actions/runs/49645683459
[GitHub cache scope]: https://docs.github.com/en/actions/reference/workflows-and-actions/dependency-caching#restrictions-for-accessing-a-cache
[GitHub cache retention]: https://docs.github.com/en/actions/reference/workflows-and-actions/dependency-caching#usage-limits-and-eviction-policy
[action at the observed SHA]: https://github.com/r-lib/actions/blob/1e03434f9fdf4224c0fdecbfa86c12cc9505979a/setup-r-dependencies/action.yaml
