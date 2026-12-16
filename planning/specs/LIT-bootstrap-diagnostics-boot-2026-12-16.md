# Bootstrap diagnostics: what `boot` and similar packages offer medfit

Date: 2026-12-16. Question: would the diagnostics in `boot` (A. Canty and B. Ripley) or similar R packages
improve medfit's bootstrap warnings and checks? Scope: a review, no code changed.

## What medfit does today

- Intervals are type-7 percentile quantiles of the valid replicates (`R/bootstrap.R`, three call sites); no BCa.
- The only diagnostics are a warning with the count of failed replicates (unclassed) and a hard stop below 10 valid
  replicates (`R/bootstrap.R`, `.bootstrap_nonparametric()` and `.bootstrap_nonparametric_cluster()`).
- No check of how many replicates the requested `ci_level` needs, none of the Monte Carlo error of the endpoints, none
  of bias or skewness. Verified: `bootstrap_mediation(ab, "nonparametric", n_boot = 300, ci_level = 0.999)` on
  `mediation_demo` returns an interval with no warning, although the endpoints are the sample extremes.

## `boot` 1.3.32 (read from the installed source)

| Diagnostic | Where | Fit for medfit |
|---|---|---|
| Warning `extreme order statistics used as endpoints` when `(R + 1) * alpha` is not strictly between 1 and `R` | `norm.inter()` | **Adopt**: three lines, no dependency |
| Warning `bootstrap variances needed for studentized intervals` | `boot.ci()` | n/a (no studentized interval) |
| BCa bias constant `w = qnorm(mean(t < t0))`; stops when infinite | `bca.ci()` | **Adopt as a descriptive number** (off-center warning) |
| BCa acceleration from empirical influence values (`empinf`, jackknife or regression on resample counts) | `bca.ci()`, `empinf()` | Skip: a row bootstrap would need stored indices, a cluster bootstrap J extra refits |
| `jack.after.boot()` (influence of each case on the bootstrap SE) | needs `boot.array()` indices | Skip for the same reason |
| `envelope`, `tilt.boot`, `imp.*`, `saddle`, `abc.ci`, `control` | importance resampling and approximations | Out of scope |

`boot::boot.ci(type = "perc")` interpolates on the normal-quantile scale (`norm.inter()`); medfit uses type-7. The two
differ slightly in finite samples, so a test against `boot` must compare with a tolerance, not exactly.

`boot` is a Recommended package that ships with R, so it can sit in `Suggests` as an independent oracle in tests (the
planted-defect pattern) without becoming an `Imports` dependency.

## Similar packages

Checked against the CRAN database (descriptions only; not installed, source not read):

- `bcaboot` 0.2-3 (Efron and Narasimhan 2020): BCa intervals with an **internal standard error** for each endpoint,
  that is, the Monte Carlo error from using a finite `B`. The idea carries over to a percentile interval without BCa
  (below). I did not read its code.
- `bootstrap` (Efron and Tibshirani's book), `simpleboot`, `resample`, `bootES`, `confintr`, `boot.pval`: interval or
  resampling helpers, no replicate diagnostics beyond what `boot` has, judging by their descriptions.
- `rsample`: resampling infrastructure, no interval diagnostics.
- Canty appears in the `Author` field of `boot`, `MarginalMediation` and a few data or geography packages (a shared
  field or bundled code); I did not inspect `MarginalMediation`.

## Evidence: the numbers a diagnostic would report

`mediation_demo`, `a * b` with mediator1, row bootstrap, seed 1 (script not kept; reproduce from the call above):

| `n_boot` | Monte Carlo SE of lower / upper endpoint | as share of interval width | bias / SD | z0 | skewness |
|---|---|---|---|---|---|
| 100 | 0.024 / 0.031 | 8.5% / 10.9% | 0.080 | -0.20 | -0.03 |
| 500 | 0.0051 / 0.0086 | 1.6% / 2.8% | -0.035 | 0.010 | -0.02 |
| 2000 | 0.0039 / 0.0054 | 1.2% / 1.7% | 0.009 | 0.021 | 0.14 |

The endpoint Monte Carlo SE is the SD of the percentile endpoints over 500 resamples of the replicate vector. At 100
replicates the endpoints move by about a tenth of the interval width from run to run; nothing tells the user.

## Recommendation (for a decision; nothing implemented)

1. **Extreme-endpoint warning** (`medfit_warning_bootstrap_extreme_endpoints`): the `boot` rule on the number of valid
   replicates. Cheap, unambiguous, `boot::norm.inter()` is the oracle for the condition. Needs a docs entry
   (`test-condition-docs.R`).
2. **Endpoint Monte Carlo SE** in `summary()` and `tidy()` (descriptive, from resampling the replicates), with a warning
   only above a threshold the maintainer sets (a share of the interval width). No threshold is justified by the
   literature I could check here, so ship it report-only first.
3. **Failed-replicate fraction**: classify the existing warning (`medfit_warning_bootstrap_failed`) and report the
   fraction, not only the count; today 91 of 100 failed stops the run (fewer than 10 valid), while 90 of 100 failed passes with a count.
4. **z0 and bias/SD** as descriptive fields. Do not warn until a threshold is chosen; the "bias under a quarter of the
   standard error" rule of thumb is from memory of Efron and Tibshirani (1993) and needs checking against the book.
5. **Not adopting** BCa, `jack.after.boot` or any of the importance-resampling tools.

Decision needed: items 1 and 3 are small and safe; item 2 adds a printed number to `BootstrapResult` output
(snapshot tests, docs); items 2 and 4 need threshold choices.
