#!/bin/bash -l
# Size of the zero level-2 variance test: 4 cells x 40 shards of 500 data sets = 80,000 data sets, one core per task.
# Submission needs the maintainer's approval of this exact file. Expected cost: about 2 core-hours in all (timed on the
# maintainer's machine at 0.3 s per data set with 2,000 clusters, less elsewhere); the longest task is a few minutes.
#SBATCH --job-name=medfit-zero-var
#SBATCH --account=2016507
#SBATCH --partition=general
#SBATCH --cpus-per-task=1
#SBATCH --mem=2G
#SBATCH --time=00:40:00
#SBATCH --array=0-159%40
#SBATCH --output=/carc/scratch/users/%u/medfit-zero-variance/logs/%A_%a.out
set -euo pipefail
ROOT=/carc/scratch/users/$USER/medfit-zero-variance
module purge
module load r/4.4.0-fyqw gcc/8.5.0-lpgx
export R_LIBS="$ROOT/lib:$ROOT/deps"
export OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1 INSTALLED="$ROOT/lib" CORES=1 REPS=500 MUTANT="" SUMMARIZE=""
RUN_ID=$(cat "$ROOT/commit.txt")
export RUN_ID
cd "$ROOT/src"
test "$(git rev-parse HEAD)" = "$RUN_ID"
test -z "$(git status --porcelain)"
SIZES=(30 80 500 2000)
export CELLS=${SIZES[$((SLURM_ARRAY_TASK_ID / 40))]}
export REP_START=$(( (SLURM_ARRAY_TASK_ID % 40) * 500 + 1 ))
export OUT="$ROOT/rows/J$(printf %04d "$CELLS")-$(printf %05d "$REP_START").csv"
[ -s "$OUT" ] || Rscript --vanilla tests/sim/sem-twolevel-zero-variance-size.R
