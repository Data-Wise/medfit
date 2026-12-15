# medfit local source suite benchmark

December 14, 2026 MST · [PR #649](https://github.com/Data-Wise/medfit/pull/649) · `a76cb8d5afc18aefb8a7e0c30aec6426e55c5511`

All five pairs favored two workers. The median paired reduction was 48.5%.
Median serial and parallel times were 1522.72 and 786.58 seconds.
Median paired saving was 737.86 seconds.

| Pair | Serial s | Parallel s | Reduction | Serial peak GB | Worker peaks summed GB |
|---|---:|---:|---:|---:|---:|
| 1 | 1599.31 | 780.36 | 51.2% | 1.10 | 1.82 |
| 2 | 1522.72 | 786.58 | 48.3% | 1.09 | 1.84 |
| 3 | 1534.95 | 789.02 | 48.6% | 1.14 | 1.89 |
| 4 | 1522.60 | 784.74 | 48.5% | 1.10 | 1.78 |
| 5 | 1520.89 | 929.51 | 38.9% | 1.08 | 1.82 |

Each run covered 276 unique files, 3,149 blocks, 30,197 passes and five skips.
All block names, assertion counts, outcomes and skip messages matched across runs.
No failures, warnings, tracked changes or new snapshot files appeared.

Serial ran first in pairs 1, 3 and 5. Parallel ran first in pairs 2 and 4. Each process used a fresh local
shared clone and temporary directory, R 4.6.2 on Apple arm64, the same R library paths,
OpenBLAS 0.3.34 with one thread per worker, `NOT_CRAN=true` and fixed per-file seeds.
The post-merge full suite log supplied user plus system CPU weights for two fixed
groups of 138 files. Each group ran serially inside `devtools::test()`. Timing includes
process startup, result collection, coverage of the file list and clean-tree checks.
Checkout setup, teardown, Rforge and GitHub operations are excluded.

Peak figures use macOS `time -l` for individual processes. Summed peaks need not
coincide. System memory pressure and other machine activity were not controlled.
Pair five was slower on both workers. The cause was not isolated.
The custom silent reporter and file seeds differ from the standard gate.

The trial clears the [proposed thresholds](REPORT-workflow-audit-2026-12-14.md#proposed-measurement-and-rollback-rules) of 20% median improvement and four wins.
Recommend opt-in use with a serial fallback for discrepancies or resource pressure.
Keep existing gates until the runner is reviewed. No default changed.
