# Size of the zero level-2 variance test: the Hopper run

**Status:** files drafted, nothing submitted. Spec: [section 6.1](../../specs/SPEC-level2-zero-variance-2026-12-24.md).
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
