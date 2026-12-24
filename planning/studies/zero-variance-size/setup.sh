#!/bin/bash -l
# One-time setup on Hopper, run on a login node (about a minute; no compilation):
#   bash setup.sh <full commit id>
# Checks out that medfit commit, installs it into this study's own library and records the environment. The packages
# medfit imports are read from the library of the earlier stage-0 study, which is never written to.
set -euo pipefail
SHA=${1:?give the full medfit commit id}
[ ${#SHA} -eq 40 ] || { echo "give the full 40-character commit id" >&2; exit 1; }
ROOT=/carc/scratch/users/$USER/medfit-zero-variance
DEPS=/carc/scratch/users/$USER/medfit-stage0/Rlib
[ ! -e "$ROOT" ] || { echo "$ROOT exists; move it aside first" >&2; exit 1; }
module purge
module load r/4.4.0-fyqw gcc/8.5.0-lpgx
mkdir -p "$ROOT/lib" "$ROOT/logs" "$ROOT/rows"
git clone --quiet https://github.com/Data-Wise/medfit.git "$ROOT/src"
git -C "$ROOT/src" checkout --quiet --detach "$SHA"
export R_LIBS="$ROOT/lib:$DEPS"
R CMD INSTALL --no-docs -l "$ROOT/lib" "$ROOT/src" > "$ROOT/logs/install.log" 2>&1
Rscript -e 'library(medfit); cat("medfit_commit", commandArgs(TRUE), "\n"); print(sessionInfo());
  ip <- installed.packages(); print(ip[, c("Package", "Version")], quote = FALSE)' "$SHA" > "$ROOT/environment.txt"
echo "$SHA" > "$ROOT/commit.txt"
echo "ready: $ROOT at $SHA"
