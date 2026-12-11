# BRAINSTORM: print() and summary() for SEMFit, settings next to lavaan and one discrepancy note

**Date:** 2026-12-11 | **Depth:** default (2 expert questions) | **Focus:** ui
**Builds on:** `planning/specs/GRILL-open-items-after-623-2026-12-08.md` D5 and D6 (locked 2026-12-08). This note refines them; it does not reopen them.

## Intent

A reader of `print(fit)` or `summary(fit)` cannot tell which estimator, test statistic, `fixed_x` set, mean structure or
missing-data method produced the numbers, nor where medfit's default differs from lavaan's. Show both sides, and name the
one difference that matters most.

## What exists today (read, `R/methods-sem.R` on `origin/dev`)

- `print()`: observations, free parameters and df, information, std. errors label, converged, optional notes (search,
  model-test, `fixed_x` logLik basis), active bounds, improper, defined parameters, a pointer to `summary()`.
- `summary()`: the same header lines, a parameter table, defined parameters, a Diagnostics block.
- Not shown anywhere: estimator, test statistic, `fixed_x` set (only the logLik note), mean structure, missing-data method,
  any lavaan difference.
- Output text is byte-pinned in tests (`tests/testthat/test-sem-methods.R` and the ML, MLR and MLF print pins).

## Decisions made in this brainstorm

| # | Question | Answer |
|---|---|---|
| B1 | What does "print both" mean? | **Both:** `summary()` shows medfit's resolved value next to lavaan's default for the same model (the D6 Settings table); the discrepancy note appears in **both** `print()` and `summary()`. |
| B2 | What is the "highest discrepancy"? | **The most consequential differing setting**, chosen by a fixed severity order, with its effect in one sentence. No second fit, no lavaan dependency at print time. |

Already locked (D5, D6): one internal settings registry feeds both methods; a test probes lavaan's own options for the same
model and fails when the registry's lavaan column disagrees (skipped when lavaan is absent); the byte-pinned print and
summary text moves on purpose.

## Proposed layout

`summary()` gains a block after the header, before `Parameters:`:

```
Settings:
  setting            used                      lavaan default            note
  estimator          MLR                       ML                        lavaan estimator = "MLR"
  test statistic     Yuan-Bentler scaled       standard                  matches lavaan MLR
  std. errors        sandwich (HC0)            observed information      matches lavaan MLR
  fixed_x            x1, x2                    x1, x2                    -
  mean structure     yes                       no                        differs: intercepts estimated
  missing data       listwise                  listwise                  -
  logLik basis       conditional on x1, x2     conditional on x1, x2     -

Largest difference from lavaan: mean structure (yes vs no). Intercepts are estimated; the
slopes are unchanged, but logLik and df differ from a lavaan fit without `meanstructure = TRUE`.
```

`print()` keeps its short form and adds one line only when something differs, same text as the summary note, one sentence:

```
  Differs from lavaan: mean structure (yes vs no); see summary() for all settings.
```

No difference: no line in `print()`, and `summary()` prints "Matches lavaan defaults for this model." under the table.

## Severity order for "most consequential" (proposal, to confirm)

estimator > test statistic > std. errors (type and information) > `fixed_x` set > mean structure > missing-data method >
logLik basis. Rationale: the first three change reported inference; the last four change likelihood-based quantities
(logLik, df, AIC) or the sample. Ties: the first row in this order wins; the rest are listed in the table, not the note.
This ranking is a design choice, not a measurement; it needs your confirmation.

## Option to print both (B3, confirmed by the maintainer 2026-12-11)

One argument on both methods, `settings = c("auto", "all", "none")`, plus `options(medfit.show_settings = )` for the default:

| value | `print()` | `summary()` |
|---|---|---|
| `"auto"` (default) | one "Differs from lavaan" line, only when something differs | Settings table with both columns, plus the note |
| `"all"` | the full Settings table (both columns) and the note, same as `summary()` | same as `"auto"` |
| `"none"` | exactly today's text, no settings, no note | exactly today's text, no settings, no note |

Why: `"none"` reproduces the current byte-pinned output (existing scripts, snapshots and the dependents' printed output
keep working), `"all"` gives the side-by-side view without calling `summary()`. The `...` of both methods is ignored
today, so a named `settings` argument is a trailing addition (the API-freeze test allows a trailing selector; confirm by
running `tests/testthat/test-api-freeze.R`). Open: whether `"all"` should also list rows that match, or only rows that differ.

## Constraints and risks

- **Unverified:** which settings actually differ from lavaan today for a typical medfit default fit. The registry plus the
  lavaan probe must measure that; the example above is illustrative, not a finding.
- **Moves byte-pinned output.** Every print and summary snapshot changes once, on purpose; one PR, pins updated in the same commit.
- **D3 interaction.** D3 (HC3-type default) is gated (ledger, 2026-12-11). If it ever lands, the std. errors row becomes the
  top difference; the registry already handles it with no layout change.
- **No lavaan needed at print time.** The lavaan column comes from the registry (static, tied to a lavaan version),
  verified in tests against the installed lavaan. If a lavaan release changes a default, the test fails, not the user's print.
- **Width.** The table must fit 80 columns; long notes wrap or move to the `?SEMFit` help page.
- Two-level, FIML and weighted fits show the same rows; rows that do not apply print `n/a`, not blank.

## Test plan (red-first, tiers by change shape: output text, new registry, lavaan probe)

| Tier | Stub | Contract |
|---|---|---|
| unit | `test-sem-settings-registry.R`: registry row per setting, severity order, ties | one row per setting; top difference is the first by order |
| unit | `test-sem-methods.R` snapshots | `print()` shows the note line only when a difference exists; `summary()` always shows the table |
| integration | lavaan probe | for several models, registry lavaan column equals `lavaan::lavInspect(fit, "options")`; skipped without lavaan |
| e2e/dogfood | planted defect | flip one registry default; the probe test must fail |
| count-cascade | n/a | no new command, skill or agent |

Each stub carries `# TODO(author): delete if not contract-bearing` until you confirm the contract.

## Documentation (doc-scorer threshold 3)

- NEWS: behavior note that print and summary text changed (output only, no numbers).
- `?SEMFit`/`summary` help page: the Settings block and the severity order.
- `model-sem` page and cookbook recipes that quote printed output: refresh quoted output.
- Not touched: version and count lines.

## Open questions for you

1. Confirm the severity order above, or reorder it (the one real design call here).
2. Should `print()` show the note for a difference that is documented and deliberate (for example `fixed_x`), or only
   for differences that change inference? Proposal: all differences, since the note is one line.
3. Slice: ship the registry and tables first, the lavaan-probe test with it (D6 requires it), or note-only first?

## Grill decisions (2026-12-11, maintainer)

- **B4:** No HC0/HC3 side-by-side SE column in D5/D6. Revisit as an opt-in after D4 defines HC3 (computing it is cheap: no refit, leverage 0.4 ms per equation at n = 2000, one extra meat sum; the cost is the definition, not the arithmetic).
- **B5:** `print()` default is `"auto"` with a measured fallback: the probe measures how often a default fit differs from lavaan; if most do, `print()` defaults to quiet and the note stays in `summary()` and `settings = "all"`. Report the measured rate in the PR.

## Defaults assumed for the open questions (2026-12-11, the maintainer confirmed B3 only; revisit in the PR)

1. Severity order as proposed. 2. The note covers all differences. 3. `"all"` lists every row, matching or not. 4. One slice: registry, tables, `settings` argument and the lavaan probe together (D6 requires the probe).

## Next

Send to the harness as plan task "D5/D6" (ledger order D11: after D1) through `medfit-orchestrator`, from `origin/dev`.
