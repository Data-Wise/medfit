# medfit 0.27.0

A GitHub release (2026-12-25) that corrects wrong estimates. CRAN stays on hold at 0.21.3 and PR #635 stays shelved. The two-level API stays
experimental. Some calls that ran before now stop or warn; they are listed below.

## Refit or recompute if you used

| Model | What was wrong | Since 0.27.0 |
|---|---|---|
| `engine = "regmedint"` with a transformed response (`log(Y)`), an `offset()`, no intercept, a link other than the default, or `X:M` without both main effects (#793) | another model was fitted, without a message, since 0.4.0 | stops and says what to do |
| a treatment-by-mediator product, and an offset in a mediator model (#794) | the NDE, the TE, PM and INTref left out the offset | right, with their standard errors; an offset that depends on the treatment or a mediator stops |
| a treatment-by-mediator product, and `M ~ X * C` for one mediator (#797) | the NDE and INTref counted the `X:C` term at the observed treatment | averages over the data (if the outcome model also has `X:C`, center `C` for the NDE); `I(X * C)` stops: write `X:C` |

The last two apply to `lm()`/`glm()` fits and the `glm` engine. The paths, `cde()` and `nie()` of those fits did not change; with
a covariate product they hold where the covariate is 0.

## Other changes

- **New warning** (#797), class `medfit_moderated_path`: with one mediator and a product such as `M ~ X * C` or `Y ~ X + M * C`, the paths
  hold where the covariate is 0. Center the covariate to get them at its mean, without the warning. For the same reason, center it
  before you read the TE of the last model in the table.
- **`equations`** (#750): objects extracted from `lm()` and `glm()` fits record the weights, offset, rows and terms of each regression.
  `NULL` means not recorded. Code that replaces the estimates of such an object, such as pooling, should set it to `NULL`.
- **Named `mediator_models`** (#791): with a treatment-by-mediator product and several mediators, a named list no longer loses paths
  and standard errors.

## Known limitations

- An offset that contains the treatment or the mediator, in the outcome model or in models without the product, is still left out of
  the effects (#798).
- A transform of the mediator alone in the outcome model, such as `I(M^2)`, gives a wrong NIE without a warning.
- `engine = "glm"` with a binary mediator gives an NIE that is not the average effect: it multiplies a log-odds coefficient by `b`.
- With `X:C` in the mediator model and `M:C` in the outcome model, the indirect effect at the covariate's mean differs from the average one.

## Dependents

- probmed's affected test files pass with #799. `test-product-column.R` has 2 failures with medfit `dev` that predate #793 to #799.
- missingmed's development version sets `equations` to `NULL` on pooled objects.

## Maintainer-side changes (no user effect)

The hosted planted-defect step covers the local-only gates, and `?twolevel_equal_indirect` is corrected (#789).

## Evidence

- #799: full suite 33,339 passed, 0 failed, 8 skipped; `check-dev.py --site` passed. NDE checked against `predict()` averages.
- #795 and #796: hosted-mode suite, 0 failed; `check-dev.py --site` passed.

## Release record

Tag `v0.27.0` at `527f73a6` (release PR #801, merge commit; same tree as `86f54c00`). **Reduced release check, decided by the maintainer on
2026-12-25; there is no GREEN receipt for this release.**

- The full suite was not repeated: it passed on `25768611`, and later commits change no package code, tests or help pages.
- Of the 12 local-only simulation gates only `four-way-kat` ran, on `df141a63`: PASS, 6 of 6 checks, 84 rows, largest bias 2.68 Monte Carlo SEs
  (limit 4), largest SE error 7.6% (limit 12%). The other 11 test the sem engine, which has had no code change since they passed for 0.26.0
  (`planning/local-full-runs/RECEIPT-2026-12-24-12d71e36af.md`).
- `R CMD check` with Suggests hidden, on `df141a63`: OK, 4,130 passed, 0 failed, 142 skipped.
- Hosted: every PR check green except the optional `codecov/patch` (65% of changed lines in the smoke subset; 97% with their own tests), which the
  maintainer accepted.
- An adversarial review of the release text found three misleading statements; #802 corrects them.

After the merge the four `main` workflows were green. The tagged source installs as 0.27.0; the script in #797 gives an NDE of 0.545, equal to the
`predict()` average (0.632 in 0.26.0), and each error message quoted in the upgrade guide appears.
