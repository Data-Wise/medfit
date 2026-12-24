# Size of the zero level-2 variance test: the Hopper run

**Status:** run and passed, 2026-12-24 (results below). Spec: [section 6.1](../../specs/SPEC-level2-zero-variance-2026-12-24.md).
The same driver, `tests/sim/sem-twolevel-zero-variance-size.R`, runs the small local gate.

1. On Hopper, `bash setup.sh <full commit id>` installs that commit in its own library.
2. `sbatch run.sbatch` runs 160 tasks: 30, 80, 500 and 2,000 clusters, 20,000 data sets each.
3. Copy `rows/`, `environment.txt` and the job id back, then judge all shards together:

   `SUMMARIZE=<rows directory> CELLS="30 80 500 2000" REPS=20000 Rscript tests/sim/sem-twolevel-zero-variance-size.R`

   The summary refuses shards of more than one commit. `MUTANT` is always empty in this job: the planted defect (a halved
   free-fit p-value) runs on the maintainer's machine, `MUTANT=halved_free CELLS=80`, and must fail the size rule.

The run passes when every cell rejects a true zero at most 5.46% of the time (5% plus three simulation standard errors),
the 2,000-cluster cell rejects at least 3.5%, at most 1% of the data sets in a cell give no valid test, every p-value matches its
formula and no replication is missing or repeated.

## Results, 2026-12-24: RULE MET

True level-2 variance of Y equal to 0, 10 rows per cluster, 20,000 data sets per cell, nominal level 5%:

| Clusters | Rejected at 5% | Limits | No valid test | Statistic equal to 0 |
|---|---|---|---|---|
| 30 | 1.55% | at most 5.46% | 5 | 70% |
| 80 | 2.45% | at most 5.46% | 0 | 63% |
| 500 | 3.80% | at most 5.46% | 0 | 56% |
| 2,000 | 4.47% | 3.5% to 5.46% | 0 | 53% |

The simulation standard error at 5% is 0.15 percentage points. The test never rejects too often; it is conservative with few
clusters and approaches 5% as they grow. Of the 5 data sets with no valid test, one did not converge, one had a negative
level-2 variance of M, and three returned a p-value marked not valid. They count as not rejected.

This supports `p_valid = TRUE` as "the right large-sample reference". It covers one design (balanced clusters of 10, normal
data, no other level-2 variance near 0) and says nothing about power.

- **Run:** Hopper jobs 4381862 (one test task) and 4381865 (159 tasks), all completed; 9.3 core-hours, longest task 6 minutes.
- **Code:** medfit commit `2387225687f41bbdb4be35e61062cda70dc4cc44`.
- **Environment:** R 4.4.0, OpenBLAS 0.3.26 (one thread), nloptr 2.2.1, S7 0.2.2, rlang 1.3.0, checkmate 2.3.4.
- **Check across machines:** the first 12 data sets with 2,000 clusters gave the same statistics on macOS, within 4e-11.
- **Summary file:** `tests/sim/results/sem-twolevel-zero-variance-size-hopper-2026-12-24.csv`. The 160 row files are not in the
  repository; the seeds reproduce them. SHA-256 of the files joined in name order:
  `3828ae572aa43aaef234a6173e6a1aadfaa5fd1b1064ee5d3747e9757357600c`.
