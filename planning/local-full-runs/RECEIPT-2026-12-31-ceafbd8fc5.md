# Local full-run receipt: ceafbd8fc590

- Commit: `ceafbd8fc590fa9235d7771a3d50f7a74cd79218`
- Tree: `35b44a9685bc1e84ab4edc5853ea7b4367160b80`
- Started: 2026-12-31 10:45:59, finished: 2026-12-31 11:11:49, total 1550 s
- Machine: Davoods-MacBook-Pro.local, 18 cores, R 4.6.2
- **Result: GREEN**

## Ordinary suite (check-local.sh --full-tests --exclude-local-only)

ok: `test_totals files=250 blocks=2717 passed=19357 failed=0 errors=0 warnings=13 skipped=2`

## Local-only testthat files (tests/testthat/local-only-tests.txt)

| file | tests | expectations | failed | errors | skipped | seconds | ok |
|---|---|---|---|---|---|---|---|
| test-fiml-g3-serial-two-cov.R | 29 |  987 | 0 | 0 | 0 | 161 | ok |
| test-twolevel-equal-indirect.R | 47 |  255 | 0 | 0 | 0 | 150 | ok |
| test-sem-fiml-oracles.R | 10 |  132 | 0 | 0 | 0 | 133 | ok |
| test-twolevel-icc-h1-qa.R |  5 |   33 | 0 | 0 | 0 | 119 | ok |
| test-twolevel-few-clusters-harness.R | 43 |  274 | 0 | 0 | 0 | 139 | ok |
| test-fiml-g3-serial-two-cov-defects.R |  8 |   58 | 0 | 0 | 0 |  96 | ok |
| test-fiml-g3-parallel-covariates.R | 19 |  649 | 0 | 0 | 0 |  92 | ok |
| test-fiml-g3-serial-covariate.R | 28 |  883 | 0 | 0 | 0 |  70 | ok |
| test-twolevel-bootstrap.R | 20 |  108 | 0 | 0 | 0 |  64 | ok |
| test-fiml-g3-serial-covariate-defects.R |  8 |   56 | 0 | 0 | 0 |  42 | ok |
| test-fiml-g3-serial-chain.R | 39 |  605 | 0 | 0 | 0 |  36 | ok |
| test-fiml-g3-serial-router.R | 31 | 1442 | 0 | 0 | 0 |  33 | ok |
| test-fiml-g1-two-covariates.R | 13 |  313 | 0 | 0 | 0 |  36 | ok |
| test-extract-joint.R | 34 |  247 | 0 | 0 | 0 |  69 | ok |
| test-sem-nonlinear.R | 10 |   29 | 0 | 0 | 0 |  37 | ok |
| test-fiml-g2-parallel.R | 14 |  378 | 0 | 0 | 0 |  33 | ok |
| test-fiml-g3-serial-saturated.R | 28 |  343 | 0 | 0 | 0 |  33 | ok |
| test-twolevel-icc-h1.R | 13 |   75 | 0 | 0 | 0 |  30 | ok |
| test-four-way-oracle-kat.R |  6 |   44 | 0 | 0 | 0 |  34 | ok |
| test-fiml-g2-residual-covariance.R | 15 |  230 | 0 | 0 | 0 |  28 | ok |
| test-fiml-g3-serial-chain-defects.R |  9 |   79 | 0 | 0 | 0 |  25 | ok |
| test-fiml-g1-covariate.R | 13 |  210 | 0 | 0 | 0 |  19 | ok |
| test-twolevel-native-sandwich-qa.R |  5 |   22 | 0 | 0 | 0 |  16 | ok |
| test-cluster-boot.R | 13 |   59 | 0 | 0 | 0 |  18 | ok |
| test-sem-outcomes.R | 25 |  314 | 0 | 0 | 0 |  17 | ok |
| test-fiml-g3-serial-defects.R |  7 |   60 | 0 | 0 | 0 |  13 | ok |
| test-twolevel-native-sandwich.R | 10 |   68 | 0 | 0 | 0 |  14 | ok |
| test-sem-nl-ineq.R |  8 |   18 | 0 | 0 | 0 |  13 | ok |
| test-sem-mean-parity.R |  1 |   58 | 0 | 0 | 0 |  10 | ok |
| test-fiml-g3-baseline.R |  8 | 1263 | 0 | 0 | 0 |  14 | ok |
| test-twolevel-native-fit.R | 11 |   99 | 0 | 0 | 0 |  14 | ok |
| test-cluster-211.R | 81 |  342 | 0 | 0 | 0 |  14 | ok |
| test-example-gpa.R |  2 |    5 | 0 | 0 | 0 |  18 | ok |
| test-semopy-oracle.R | 14 |   73 | 0 | 0 | 0 |  12 | ok |
| test-sem-mbco-twolevel.R | 15 |  113 | 0 | 0 | 0 |  12 | ok |
| test-sem-mbco-twolevel-qa.R |  3 |   48 | 0 | 0 | 0 |  12 | ok |
| test-twolevel-extract.R | 38 |  114 | 0 | 0 | 0 |  14 | ok |
| test-compare-lr-fixed-set.R | 13 |   46 | 0 | 0 | 0 |  10 | ok |
| test-twolevel-parallel-statistic.R | 12 |   80 | 0 | 0 | 0 |  14 | ok |
| test-compare-lr-openmx-fixed-set.R | 11 |   76 | 0 | 0 | 0 |   9 | ok |
| test-twolevel-native-anova-lr.R | 46 |  276 | 0 | 0 | 0 |  14 | ok |
| test-twolevel-native-anova-lr-qa.R | 15 |   88 | 0 | 0 | 0 |   9 | ok |
| test-sem-mbco-restricted-only.R |  8 |   44 | 0 | 0 | 0 |  21 | ok |
| test-twolevel-zero-variance.R | 18 |  150 | 0 | 0 | 0 |  13 | ok |
| test-twolevel-native-gradient.R | 10 |  395 | 0 | 0 | 0 |   7 | ok |
| test-sem-d4-covariance.R |  5 |  170 | 0 | 0 | 0 |   9 | ok |
| test-sem-mlm-qa.R | 10 |  166 | 0 | 0 | 0 |  16 | ok |
| test-sem-mlmv-qa.R |  9 |  217 | 0 | 0 | 0 |  10 | ok |
| test-sem-mlmvs-qa.R |  7 |  141 | 0 | 0 | 0 |   5 | ok |
| test-sem-mlm.R | 30 |  246 | 0 | 0 | 0 |   9 | ok |
| test-sem-mlmv.R | 22 |  155 | 0 | 0 | 0 |   7 | ok |
| test-sem-mlmvs.R | 27 |  221 | 0 | 0 | 0 |   8 | ok |
| test-sem-mlf.R | 16 |   95 | 0 | 0 | 0 |   5 | ok |
| test-sem-mlf-qa.R |  8 |   62 | 0 | 0 | 0 |   5 | ok |
| test-sem-robust-difference.R | 14 |  126 | 0 | 0 | 0 |   6 | ok |
| test-sem-robust-difference-qa.R | 11 |  176 | 0 | 0 | 0 |   7 | ok |
| test-sem-partial-fixed-x-oracle.R | 15 | 3002 | 0 | 0 | 0 |  79 | ok |
| test-sem-partial-fixed-x-qa.R |  7 |   66 | 0 | 0 | 0 |   8 | ok |
| test-sem-settings-lavaan-probe.R | 11 |  130 | 0 | 0 | 0 |  10 | ok |
| test-sem-settings-qa.R |  7 |   50 | 0 | 0 | 0 |   8 | ok |
| test-sem-settings-open-defects-qa.R |  4 |   28 | 0 | 0 | 0 |   5 | ok |
| test-sem-settings-information.R |  5 |   25 | 0 | 0 | 0 |   3 | ok |
| test-lavaan-drift.R | 20 |  158 | 0 | 0 | 0 |   2 | ok |
| test-lavaan-drift-live.R |  5 |   24 | 0 | 0 | 0 |  13 | ok |
| test-bootstrap-ncores-invariance.R |  7 |   46 | 0 | 0 | 0 |   8 | ok |
| test-twolevel-equal-indirect-allfail.R |  3 |   12 | 0 | 0 | 0 |  10 | ok |
| test-sem-optim-floor-warning.R | 19 |   99 | 0 | 0 | 0 |   8 | ok |

## Local-only gates (tests/sim/gates-local-only.txt)

| gate | verdict | seconds | ok |
|---|---|---|---|
| twolevel-equal-size | OVERALL: PASS (7 of 7 checks pass) | 344 | ok |
| twolevel-mbco-size | OVERALL: PASS (7 of 7 checks pass) |  99 | ok |
| twolevel-zero-variance-size | OVERALL: PASS (7 of 7 checks pass) |  99 | ok |
| four-way-kat | OVERALL: PASS (6 of 6 checks pass) | 274 | ok |
| product-fixed-var-colon | OVERALL: PASS (6 of 6 checks pass) |  13 | ok |
| factor | OVERALL: PASS (5 of 5 checks pass) |  59 | ok |
| product-fixed-var | OVERALL: PASS (6 of 6 checks pass) |  15 | ok |
| nonlinear-parity | OVERALL: PASS (12 of 12 checks pass) |  30 | ok |
| product-null-colon | OVERALL: PASS (5 of 5 checks pass) |  13 | ok |
| nonlinear-profile | OVERALL: PASS (12 of 12 checks pass) |  40 | ok |
| restoration | OVERALL: PASS (10 of 10 checks pass) |  41 | ok |
| mlr-partial | OVERALL: PASS (9 of 9 checks pass) |  73 | ok |

