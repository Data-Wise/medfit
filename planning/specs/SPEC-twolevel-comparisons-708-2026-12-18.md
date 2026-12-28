# Spec: two-level `anova()`, `AIC()` and `BIC()` behind same-data and level-aware nesting checks (#708)

**Date:** 2026-12-18 · **Status:** DECIDED 2026-12-18 (D1 to D12 approved by the maintainer; the six questions of section 11 are settled as recommended; code not started)
**Revised 2026-12-18 after an independent review (FIX FIRST):** the checks were revised; the decisions were not.
- Section 6 now adds restricted-only and tighter bounds and inequalities to the tested set (D-A).
- K3 compares data by the first fit's sorted names (D-B).
- New: the K-to-`check` map, full message texts, and the key-to-name rule for the tested set.
- Added tests T17, T17b and T18, metamorphic check M7, and docs-catalog entries.
- Corrections: F5 line reference, T3 count, risk 3a.

Every number added in this revision was re-run on a scratch export of `633bec57`.
**Issue:** #708 (Stage 2 of #670; Stage 1 refusals: #704, #705, #707)
**Tier:** local tier 2 for both PRs (S2a adds a condition class and an `R/sem-*.R` file; S2b changes `R/sem-anova.R`).
Neither PR touches `tests/sim/risk-files.txt`, so the risk-tier workflow does not require the admission checklist. Each
PR body carries it anyway, with real items ticked and the others marked `n/a: <reason>` (section 9).
**Base:** `origin/dev` at `633bec57`. Every file:line below was read at that commit. Probes ran on a `git archive` export of
that commit with `pkgload::load_all()` and lavaan 0.7.3 (section 12).

## 1. Problem

Stage 1 refuses `anova()` and multi-fit `AIC()`/`BIC()` whenever a native two-level `SEMFit` is involved (class
`medfit_error_twolevel_unsupported`). Three reasons, all confirmed in section 2:

- The same-data helpers read `ram$obs`, which a two-level RAM does not have, so they pass vacuously.
- The nesting keys carry no level.
- Nothing compares cluster assignments.

The statistic itself is correct on the same data. Stage 2 returns a result when every argument is a native two-level fit
and every check below passes, and refuses otherwise with a classed condition that names the failed check.

## 2. Verified facts (issue claims checked against the code)

| # | Claim or fact | Verdict | Evidence |
|---|---|---|---|
| F1 | `@internals$cluster_ids` exists and identifies the assignment | True | Set at `R/sem-fit.R:369` (`cluster_ids = x[[cluster]]`, rows after listwise deletion, same order as `@data`). Integer on the fixture. Can be `NULL` on a hand-edited object (`test-twolevel-native-anova.R:377-381`). |
| F2 | The ledger `sample_hash` cannot separate two assignments of the same rows | True | `ledger$context$sample` holds only the model columns (`M, Y, X` on the fixture). The probe gave identical `sample_hash` for `fit0` and the merged-cluster fit. The comment at `R/methods-sem.R:305-307` says the same. |
| F3 | `@table$level` exists and keys rows by level | True | Set at `R/sem-fit.R:312`. Probe: values 1 and 2 on all 15 rows. **But** `@internals$partable$level` is `NA` on every row (`.sem_to_partable()` drops it), and `.sem_anova_bounds_kept()` keys on the partable (`R/sem-anova.R:357-360`). Partable rows align 1:1 with `@table` rows (probe), so the level comes from `@table`. |
| F4 | The h1 ICC is available per variable | True | `.sem_twolevel_h1_icc(object)` (`R/sem-twolevel-h1.R:139-163`) runs an EM (tol 1e-9, up to 20,000 iterations) on the fit's own rows and ids. It can raise `medfit_warning_twolevel_icc_h1_unavailable` or `_unconverged`. |
| F5 | Cross-level ties appear in theta space | True | A label written at both levels is one theta entry. Unlabeled level-2 names get the `.l2` suffix (`R/sem-model.R:532-549`, line 543). `@internals$par_map` maps each table row to its theta index. Probe on the tied fit: `par_map` = `1 2 3 4 5 6 1 7 ...`, so both `M ~ X` rows map to index 1. Equality constraints go through `.sem_constraint_rows(cons, ram)`, which accepts the two-level RAM (`R/sem-fit.R:324`). |
| F6 | Two-level RAM has no `obs` | True | `names(ram)` = `twolevel, has_mean, q, par_names, ram1, ram2, k1, k2, within, between, levels`. `.sem_anova_same_data()` (`R/sem-anova.R:138`) and `.sem_check_same_observed()` (`R/methods-aic.R:78`) compare `NULL` with `NULL` and pass. |
| F7 | `.sem_check_comparable()` checks FIML, then `fixed_x` sets, then same data when something is fixed | True | `R/methods-aic.R:15-40`. For two-level fits every branch is vacuous: two-level fits are never FIML, and `fixed_x` is always empty (`R/fit-sem.R:728`). |
| F8 | Tests and a gate mutate `.sem_check_comparable` text | True, with a correction | `test-sem-fixed-x-compare.R:45` and `tests/sim/sem-fixed-x-gate.R:56` (mutant `aicwarnonly`). `sem_mutate()` (`helper-sem.R:127-137`) needs the fixed-string pattern to occur **exactly once** in the deparsed function. Byte identity is sufficient but stricter than needed; the real rule is pattern uniqueness. Other mutated functions are listed in section 8.3. |
| F9 | `anova()` Chisq column is n times the discrepancy | True, and wrong for two-level | `R/sem-anova.R:102,122` use `n * f`. For two-level, `f = -2 logL / N` (`R/methods-sem.R:285-289`), so `n * f` is `-2 logL` (2122.8 on the fixture with df 0), not a model chi-square. `glance()` reports `chisq = NA` for two-level for this reason (`R/methods-sem.R:649`, note at `:692-695`). `Chisq diff` = `-2 * delta logLik` is correct. |
| F10 | `anova()` handles weights, convergence, `fixed_x`, means | True | Weights and convergence: `R/sem-anova.R:83-92` (unclassed). Means: `.sem_anova_table()` writes implicit intercepts only when `has_mean` is FALSE (`:164-176`); two-level `has_mean` is always TRUE. `fixed_x`: through `.sem_check_comparable()`. |
| F11 | Two-level df is well defined | True | `df = p_w(p_w+1)/2 + p_b(p_b+1)/2 + p_b - (q - eq_rank)` (`R/sem-fit.R:333-334`), re-ranked at the solution for a nonlinear row. Matches lavaan's `Df` column on the fixture (0 and 1). |
| F12 | K1 (ML, no weights) can fail on a real fit | False: unreachable | The two-level guard refuses weights, FIML, `fixed_x`, expected information and nonlinear rows other than one shape (`R/fit-sem.R:713-738`). Every non-ML estimator guard refuses `cluster` (`R/sem-mlr.R:63-66` and siblings). K1 is defensive and is tested on hand-edited objects only. |
| F13 | K7 (admissibility) can fail on a real fit | False: unreachable | An inadmissible solution aborts the fit (`R/sem-fit.R:345-352`). The ledger keeps a per-level record (`ledger$admissibility$within/between$state`). `.sem_extract_twolevel()` already reads it (`R/extract-sem.R:252-262`). K7 is defensive. |
| F14 | The statistic is right on the same data | True | Probe: `n*(f_c - f_0)` = 1.576246. lavaan 0.7.3 `lavTestLRT` gives 1.5762, p .2093, Df 0 and 1. The shared-label form of the same restriction gives 1.5762 in both packages. |
| F15 | The merged-cluster pair returns 103.1225 without a refusal | True | Calling `.sem_anova()` directly returns Chisq diff 103.12. lavaan's `lavTestLRT` on the same pair **warns** "the observed sample statistics differ across models ... invalid". That warning is an independent oracle that the pair is not comparable. |
| F16 | The current nesting check false-accepts non-nested two-level pairs | True | `.sem_anova()` called directly returns a number for each pair in section 8.1, rows T5a to T5d (5.170473, 3.264676, 91.373510, 11.614595). |
| F17 | A level-2 variance fixed at 0 is flagged today | False | `Y ~~ 0*Y` at level 2 fits (df 1, LR 18.20265). `anova` gives `p_valid = TRUE` and no warning: two-level fits have no bounds on level-2 variances, so `.sem_boundary_active()` sees nothing. The level-free tested set also misses the row, because level-1 `Y ~~ Y` stays free. A level-2 `M ~~ 0*M` in this fixture does not converge (singular Hessian), so tests use `Y`. |
| F18 | `mbco_sem()` refuses two-level fits | False (CLAUDE.md is stale) | `mbco_sem()` supports two-level fits (IG3 T-A, `R/sem-mbco.R:213-216`). `compare_lr()` still refuses (`R/compare-lr.R:370`). |
| F19 | There is a precedent for near-boundary level-2 variances | True, not in the issue | `.mbco_level2_near_zero()` (`R/sem-mbco.R:423-434`): a level-2 variance below 1% of its implied between + within variance at the null refit, from IG3 D4. It raises an **unclassed** `warning()` (`:436-446`) that says the p-value "may not be valid". `twolevel_equal_indirect()` uses it too (mocked with that exact signature at `test-twolevel-equal-indirect.R:248`). It takes a list with `table`, `ram`, `theta` and `par_map`, not a `SEMFit`. |
| F20 | A between-only variable enters the two-level likelihood once per cluster | True | ADR TL-4 (`ADR-twolevel-oracle-tolerances-2026-11-18.md:52-60`): with Z, logLik matches lavaan only up to a parameter-free constant. |
| F21 | Condition classes must be documented | True | `test-condition-docs.R` fails for any `medfit_(error\|warning\|message)_*` in `R/` that is not named in the articles, Rd files, README or NEWS. The criteria CSV (`planning/specs/CRITERIA-native-experimental-exit-2026-10-17.csv`) lists **gates**, not conditions, so it changes only if a gate is added (none is, D11). |
| F22 | Equal-products fits reach `anova()` as chi-square | True | `a_w*b_w == a_b*b_b` is admitted by the guard (`R/fit-sem.R:722`). Calling `.sem_anova(f0, f_eq)` directly returns 0.079023 on 1 df. IG3 D2 decided that this null is tested by `twolevel_equal_indirect()` with a parametric bootstrap at small J. |
| F23 | AIC/BIC of two-level fits match lavaan | True (no Z) | Fixture: medfit AIC 2152.8305716 and 2152.4068175, BIC 2205.0401554 and 2201.1357624. lavaan gives the same values to 7 decimals. |
| F24 | A bound or inequality that only the restricted fit has is checked | False (found in review, confirmed) | `fit0` against R = model + `a_b > 0.6` + `cp_w == 0` gives LR 8.016127 (5.370708 without the bound). `a_b` is in R's `active_bounds` at 0.6, yet `.sem_boundary_active(R, "cp_w")` finds nothing: `p_valid` TRUE, no warning. Same with the two-label inequality `a_b > a_w` (both 0.5020275 at R; LR 6.946954). A one-label inequality is stored as a partable bound; a two-label one is a constraint row (`op ">"`). Single-level dev has the same hole: `anova(s0, sA)` with `a > 0.9; cp == 0` gives 52.547, `p_valid` TRUE, no warning. Variant: a bound both fits share (`a_b > 0.22`), inactive at F (0.2264506), active at R with `b_b == 0`: LR 7.406987, also unflagged. |
| F25 | `@data` and `ram$within` follow each fit's own line order | True (review D-B, confirmed) | The same model written `Y ~ ...` before `M ~ ...` has `within` and `@data` columns `Y M X` against `M Y X`. `f` and df are identical. In each fit's own column order `all.equal` fails; indexed by sorted names it passes. |

## 3. Issue claims found wrong or unverifiable

1. **"`.sem_check_comparable()` stays byte-identical because tests and a gate mutate its text."** The motive is right but
   overstated. The constraint is that the pattern
   `!all(vapply(sets[-1L], identical, logical(1), sets[[1L]]))` occurs once. This spec still leaves the function
   untouched (D3).
2. **"S2a ... no shared helper."** Disagree. K1 to K4 and K7 are needed by both S2a and S2b. Writing them inline in
   S2a means S2b either duplicates them or moves them. S2a should add them as one helper that S2b reuses (D3).
3. **"Tier 2 (`R/sem-*.R` paths)" for S2a.** `R/methods-aic.R` is not an `R/sem-*.R` file, and no file in either PR
   is in `risk-files.txt`. S2a is tier 2 because it adds a condition class and the new `R/sem-twolevel-compare.R`, not
   because of `methods-aic.R`.
4. **"The #704, #705 and #707 tests stay unchanged."** False. These tests must change:
   - `test-twolevel-native-anova.R:136-144`: the valid pair is refused today.
   - `:146-148`: lone fit.
   - `:173-189`: the hint test uses the valid pair `fit0, fitc`.
   - `:51-115`: refusal prefix "is not available ... yet".
   - `test-twolevel-docs.R:439-448`: `anova(fit, fit)` and `AIC(fit, fit)`.
   - `test-twolevel-native-docs.R:84-91`: the same two calls.

   The tests that do stay unchanged are listed in section 8.3.
5. **K8 "h1 ICC below .01".** The .01 cut is the within-only identification rule (GRILL-multilevel S1-Q1, extraction's
   `icc_error = 0.01` at `R/extract-lavaan-twolevel.R:14`). It was never calibrated for a likelihood-ratio test. The
   issue also misses the existing IG3 D4 rule (F19), which answers the same question for `mbco_sem()` on the same data.
6. **K8 "a level-2 variance fixed at 0 gives the boundary warning".** The test is feasible with `Y ~~ 0*Y` on the
   fixture, not with `M ~~ 0*M`, which does not converge (F17).
7. **K5 by "level-aware keys" alone is not enough.**
   - Ties and constraints must be checked in theta space through `par_map`.
   - The existing name-based helpers mis-handle unlabeled level-2 parameters. `.sem_anova_kept()` and
     `.sem_anova_ties_kept()` build names `lhs op rhs` without the `.l2` suffix, so a level-2 row resolves to the level-1
     theta entry of the same name.
   - Bounds must take their level from `@table`, not the partable (F3).
8. **Not in the issue:**
   - The absolute `Chisq` column is `-2 logL` for two-level fits (F9).
   - The equal-products row reaches `anova()` (F22).
   - A two-level `logLik()` beside two-level fits cannot be checked for K2 or K3 (its basis has the partition and
     `n_obs`, not the data or variables).
9. **Unverifiable here:** that the chi-square reference is adequate for the restrictions that are admitted (level-1 and
   level-2 paths, ties) at small numbers of clusters. No study in `planning/studies/few-clusters/` measured a
   likelihood-ratio test: T6 measured delta and Monte Carlo interval coverage with lavaan.

## 4. Decisions

**D1. Scope of acceptance.** A multi-fit comparison returns a result only when every argument is a native two-level
`SEMFit` (`isTRUE(m@internals$ram$twolevel)`). Mixed calls stay refused:
- a single-level fit beside a two-level one;
- a non-`SEMFit` (an `lm`);
- a `logLik()` with or without a basis.

*Why:* the two likelihoods are not of the same data. A two-level likelihood counts a between-only variable once per
cluster and depends on the assignment (F20). A logLik basis cannot carry the data needed for K2 and K3.

**D2. Checks, in order** (first failure wins). Prefix `<what>` is `anova()` or `AIC() or BIC() of several fits`.

| Id | Check | Applies to | Rule |
|---|---|---|---|
| K1 | Estimator and weights | both | `@diagnostics$estimator` is `NULL` or `"ML"`, and `@internals$weights` is `NULL`. Defensive (F12). |
| K7 | Admissibility record | both | `ledger$admissibility$within$state` and `$between$state` are both `"admissible"`. A missing record refuses ("refit with this version"). Defensive (F13). |
| K2 | Same observed variables per level | both | `sort(ram$within, method = "radix")` and `sort(ram$between, method = "radix")` are identical across fits. Radix per ADR N-10. On equal data the within/between split is forced by the varset guard (`R/sem-model.R:497-525`), so K2 mostly gives a clearer message than K3 would. |
| K3 | Same rows | both | Runs only after K2 passed. First equal `@n_obs`. Then let `v <- c(sort(within, method = "radix"), sort(between, method = "radix"))` of the **first** fit. Index every fit's `@data` by `v` (never by its own column order: F25), and compare `unname(as.matrix(m@data[, v, drop = FALSE]))` with the first fit's using the single-level rule `all.equal(..., tolerance = 1e-12)` (`R/sem-anova.R:150-153` uses `obs[[1L]]` the same way). |
| K4 | Same cluster assignment | both | `cluster_ids` is non-NULL with length `n_obs`, and `identical(match(ids, unique(ids)))` holds across fits. Not the ledger hash (F2). Same codes as `.sem_loglik_basis()` (`R/methods-sem.R:313`). |
| K9 | Nonlinear rows | `anova()` | Refuse if either fit has a nonlinear constraint (`.sem_has_nonlinear_constraint()`). Class `medfit_error_twolevel_unsupported`, pointing to `twolevel_equal_indirect()` (F22, IG3 D2). `AIC()`/`BIC()` accept such fits: no nesting is involved, and logLik df already counts the rank (NEWS 0.24.0). |
| K6 | Strict df order | `anova()` | Sort by df (lavaan order, as `R/sem-anova.R:96-98`). Adjacent equal df refuse. This includes `anova(fit, fit)` and equivalent reparameterizations (`a_w == a_b` against the shared label `a`, probe). |
| K5 | Nesting level by level | `anova()` | Theta-space inclusion (section 6) for each adjacent pair. |
| K8a | Null on the boundary | `anova()` | A tested level-2 variance forced to 0 by the restricted fit gives the classed warning `medfit_warning_twolevel_boundary` and `p_valid = FALSE`. The existing `.sem_anova_warn_boundary()` (bounds and inequalities) is also called, unchanged. |
| K8b | Near boundary | `anova()` | The IG3 D4 rule at the restricted fit gives the classed warning `medfit_warning_twolevel_near_boundary`; `p_valid` is unchanged (D7). |

Also kept from the single-level path, reused verbatim for two-level fits:
- convergence: the same unclassed message;
- the "smaller discrepancy" non-optimum error (`diff < -1e-6`), unclassed as today;
- the clamp `max(diff, 0)`.

**D3. Where the checks live.** A new file `R/sem-twolevel-compare.R` holds:
- `.sem_twolevel_same_data(models, what)` (K1, K7, K2, K3, K4) (S2a; the hint stays in `R/sem-mbco.R`, reworded);
- `.sem_anova_twolevel(models)`, `.sem_anova_twolevel_nested(full, restricted, label)` and
  `.sem_anova_twolevel_boundary()` (S2b).

`anova()` and `.sem_ic_table()` branch to them when every argument is two-level. Every function listed in section 8.3
as mutated stays byte-identical. *Why:* the single-level functions carry fixed-string mutation patterns, and the
level-free key logic must not be reached for two-level fits.

Extending `.sem_check_comparable()` is rejected. It would need two-level branches in a function whose every branch is
vacuous for two-level fits (F7), and would put the gate mutant's pattern at risk.

**D4. Condition class.** Add `medfit_error_twolevel_incomparable` as a **child** of
`medfit_error_twolevel_unsupported`:
- `rlang::abort(msg, class = c("medfit_error_twolevel_incomparable", "medfit_error_twolevel_unsupported"), check = <id>, call = NULL)`;
- `check` is one of `"estimator"`, `"weights"`, `"admissibility"`, `"observed"`, `"rows"`, `"data"`, `"partition"`,
  `"df"`, `"nesting"`. Map:

  | Check | Condition | `check` |
  |---|---|---|
  | K1 | estimator not `NULL`/`"ML"` | `"estimator"` |
  | K1 | `weights` not `NULL` | `"weights"` |
  | K7 | ledger or `admissibility` record missing, or a level not `"admissible"` | `"admissibility"` |
  | K2 | within or between set differs | `"observed"` |
  | K3 | `n_obs` differs | `"rows"` |
  | K3 | same `n_obs`, data differ | `"data"` |
  | K4 | `cluster_ids` `NULL` or of length other than `n_obs` | `"partition"` |
  | K4 | codes differ | `"partition"` |
  | K6 | equal df | `"df"` |
  | K5 | any rule of section 6 fails | `"nesting"` |

  K9 and mixed calls raise the plain `_unsupported` class and have no `check` field.
- precedent: `.product_condition()` adds a parent class (`R/utils.R`).

*Why a child:* a handler written against 0.24.x for `_unsupported` still catches it. The experimental-API exemption
allows the change without deprecation. The `check` field lets each planted-defect test assert which check fired without
parsing the message.

Mixed calls and the nonlinear case (K9) keep the plain `medfit_error_twolevel_unsupported`. Nothing about the inputs is
wrong there; the comparison is just not offered.

**D5. Messages.**
- **Mixed calls:**
  - Prefix unchanged: `"<what> is not available for a native two-level fit yet; "`.
  - Keep **one** hint object, `.sem_twolevel_compare_hint` (`R/sem-mbco.R:27-31`), and reword it in S2a. Its first
    clause ("the fits are not checked for the same rows and cluster assignment or, for anova(), for nesting level by
    level") becomes false once the checks exist.
  - New text: "compare native two-level fits with each other: a single-level fit, another model class or a logLik()
    cannot be checked for the same rows, observed variables and cluster assignment (a two-level likelihood counts a
    between-only variable once per cluster); for a test on one fit use mbco_sem() or twolevel_equal_indirect(), which
    refit on the fit's own data and clusters (AIC(), BIC() and logLik() of a single fit are available)".
  - It keeps the fragment `use mbco_sem() or twolevel_equal_indirect()`, which `:173-189` and B1 assert. A grep at
    `633bec57` finds no other quoter of the old clause in `tests/`, `vignettes/` or `man/`.
  - The existing tests at `test-twolevel-native-anova.R:117-134` check class and prefix only, so they stay unchanged.
- **Two-level `logLik()` beside a single-level fit:** `R/methods-aic.R:119-120` stays byte-identical. It still
  references the (reworded) hint, so B1 (`:224-233`) stays unchanged.
- **Incomparable**, one sentence per check. `<what>` is `anova()` or `AIC() or BIC() of several fits`; `'a'` and
  `'b'` are the argument names. The quoted fragment in brackets is the stable fragment for docs and tests.
  - estimator: `"<what>: 'a' was fitted with estimator = \"<est>\"; two-level fits are compared only with the ML
    likelihood, so it cannot be compared."` [`compared only with the ML likelihood`]
  - weights: `"<what>: 'a' carries sampling weights; the weighted discrepancy is not a likelihood, so it cannot be
    compared."` [`carries sampling weights`]
  - admissibility: `"<what>: 'a' has no admissible two-level solution on record (<level>: <state>); refit it with this
    version of medfit."` [`no admissible two-level solution on record`]
  - observed: `"<what>: 'a' and 'b' use different observed variables (within: <a list> against <b list>; between: ...):
    their likelihoods describe different data, so they cannot be compared."` [`use different observed variables`]
  - rows: `"<what>: 'a' and 'b' were fitted to different numbers of rows (<n_a> and <n_b>), so they cannot be
    compared."` [`different numbers of rows`]
  - data: `"<what>: 'a' and 'b' were fitted to different data (the model variables differ in at least one row), so they
    cannot be compared."` [`were fitted to different data`]
  - partition: `"<what>: 'a' and 'b' assign the rows to different clusters; a two-level likelihood depends on the
    cluster assignment, so the fits cannot be compared."` [`assign the rows to different clusters`]. A missing or
    wrong-length `cluster_ids` reads `"'a' has no cluster assignment on record"`.
  - nesting: `"anova(): 'r' is not nested in 'f' level by level: it does not keep <items>."` [`is not nested in`,
    `level by level`]. Items read `level 1: Y ~ X fixed at 0`, `the tie of level 1: M ~ X with level 2: M ~ X`,
    `the constraint 'a_w == a_b'`, `the bound on level 2: M ~ X`.
  - df: the single-level wording (`R/sem-anova.R:109-110`) with the new class. [`have the same degrees of freedom`]
- **Warnings** (`rlang::warn(..., class = ...)`):
  - `medfit_warning_twolevel_boundary`: `"anova(): '<r>' fixes the level-2 variance of <vars> at 0: the null lies on
    the boundary of the parameter space, so the statistic is a mixture of chi-squares, not chi-square(df), and its
    p-value is not valid."` [`fixes the level-2 variance of`]
  - `medfit_warning_twolevel_near_boundary`: `"anova(): a level-2 variance is near zero at '<r>' (<vars>: below 1% of
    its implied between + within variance): the chi-square reference may not hold there; this cut is borrowed from
    mbco_sem() and is not calibrated for anova(), so p_valid is not changed."` [`a level-2 variance is near zero at`]
  - The active bound or inequality case (section 6, D-A) uses the existing unclassed `.sem_anova_warn_boundary()` text,
    unchanged.
- **Hint test:** `test-twolevel-native-anova.R:173-189` is rewritten to use a mixed pair instead of the valid pair
  `fit0, fitc`. `compare_lr()` keeps the default hint.

**D6. `anova()` output for two-level fits.**
- `Df` is the model df (matches lavaan).
- `Chisq` is `NA_real_` on every row.
- `Chisq diff` is `n * (f_r - f_f)` = `-2 * delta logLik`.
- `Df diff` and `Pr(>Chisq)` are as today.
- The `p_valid` attribute is as today.
- Heading line 2: `"n = %d rows in %d clusters; Chisq diff is -2 times the log-likelihood difference (Chisq is NA: no saturated two-level model is fitted)"`.

Rejected alternative: `Chisq` against the h1 EM log-likelihood. It would match lavaan, but it needs its own oracle, an
EM run per fit, and a matching change to `glance()`. It is out of scope.

**D7. Boundary policy.**
- **K8a, exact.** A tested row is a level-2 `~~` row with `lhs == rhs`, and the restricted model forces its value to 0:
  either fixed at 0, or 0 implied by the restricted fit's linear equalities (the same implied-test as section 6).
  - This uses no numeric cutoff: it is structural. The null then lies on the boundary of the admissible space
    (inadmissible fits are refused).
  - Result: warn `medfit_warning_twolevel_boundary` and set `p_valid = FALSE`. This is the single-level rule for an
    active bound (`R/sem-anova.R:409-419`).
- **K8b, near.** Call `.mbco_level2_near_zero(list(table = r@table, ram = r@internals$ram, theta = r@theta,
  par_map = r@internals$par_map))` on the restricted fit. Its signature stays unchanged (mocked by
  `test-twolevel-equal-indirect.R:248`).
  - On any hit, warn `medfit_warning_twolevel_near_boundary` and **leave `p_valid` unchanged**.
  - *Why the IG3 D4 rule and not the h1 ICC:* it is the decided rule for the same question on the same data, so
    `anova()` and `mbco_sem()` agree. It needs no EM run, and it adds no h1 warnings of its own.
  - *Why not `p_valid = FALSE`:* `p_valid` records a structural fact (the null on the boundary). The 1% cut was never
    calibrated for any test (F19 and section 3 item 9), so flipping `p_valid` on it would claim invalidity without
    evidence. The warning text says so.
  - The cut applies to every level-2 variance, tested or not, as in `mbco_sem()`. A near-zero untested (nuisance)
    variance also affects the reference, and that effect is not measured either.
- **Few clusters.** `anova()` raises no new warning. The docs state that the chi-square reference is asymptotic in the
  number of clusters, and that its behavior with few clusters and near-zero ICC is not measured.
- **Evidence a study would need before any cutoff or `p_valid` change** (maintainer question Q3):
  - Null rejection rate of `anova()` at alpha .05 by cell: J in {10, 20, 30, 50, 100}; cluster size in {5, 20};
    balanced and unbalanced; ICC of the tested variables in {0, .005, .01, .02, .05, .2}; tested parameter a level-1
    path, a level-2 path, a cross-level tie, or a level-2 variance.
  - Compare chi-square(df) with the 50:50 chi-bar-square for one variance and with a parametric bootstrap.
  - Use at least 2,000 replicates per cell (Monte Carlo SE about .005 at .05).
  - Fix the acceptance band before the run (ADR N-7). A cut is justified only where the band is left.

**D8. AIC()/BIC() semantics.**
- Information criteria need **comparability** (K1, K7, K2, K3, K4), not nesting or df order. Non-nested two-level
  models on the same data are allowed: that is what the criteria are for.
- `BIC` uses `log(n_obs)` (level-1 rows), as now and as lavaan; it is consistent across two-level fits of the same data.
- Absolute values with a between-only Z differ from lavaan's by a constant that cancels in a comparison (TL-4).
- Mixed single-level and two-level criteria stay refused (D1). They would rank likelihoods of differently counted data.
  Allowing them for models without Z is possible in principle, but it is not offered (Q4).
- Single-fit `AIC()`/`BIC()` are unchanged.

**D9. `fixed_x`, FIML, weights, scaled statistics.** These cannot occur on a two-level fit (F12). K1 covers the
`weights` and estimator fields defensively. The `fixed_x` and FIML branches of `.sem_check_comparable()` are not
called on the two-level path. `.sem_warn_robust_difference()` is still called after `anova()` (a no-op for ML).

A different `se_type` (`"model"` against the CR0 `"sandwich"`) is allowed. The likelihood does not depend on it, and
the basis comment says so (`R/methods-sem.R:303-307`). The optimizer settings (`n_starts`, `control`) are not compared
either. A full fit at a worse local optimum can make the difference negative, which the existing error catches. A
restricted fit at a worse local optimum inflates the statistic and is not caught (risk 7).

**D10. Lone fit.** `anova(two_level_fit)` gives the single-level "needs at least two fits" error. The Stage 1 test at
`:146-148` is rewritten to expect that.

**D11. No new gate.** Oracles and planted defects live in testthat. A gate would change `gates.csv`, the C2 row of the
criteria CSV and `structures.csv`, and needs simulations, which the maintainer approves first.

**D12. Plain `logLik()` arithmetic and third-party functions.** Still unguarded (issue "Not in scope"). The docs keep
saying so.

## 5. API and behavior changes

| Call | Before (dev) | After S2a | After S2b |
|---|---|---|---|
| `AIC(tl_a, tl_b)`, `BIC(...)`, same rows, variables and assignment | refused `_unsupported` | table (`df`, `AIC`/`BIC`) | same |
| `AIC(tl_a, tl_b)`, merged or swapped clusters | refused `_unsupported` | refused `_incomparable`, `check = "partition"` | same |
| `AIC(tl_a, single)`, `AIC(tl_a, lm)`, `AIC(tl_a, logLik(tl_b))` | refused `_unsupported` (compare hint) | refused `_unsupported` (same prefix, reworded hint) | same |
| `AIC(single, logLik(tl))` | refused `_unsupported` | unchanged (byte-identical message) | same |
| `anova(tl_r, tl_f)`, valid | refused | refused (unchanged) | table: `Chisq` NA, `Chisq diff` = -2 delta logLik |
| `anova()`, non-nested by level, tie dropped, partition differs | refused `_unsupported` | unchanged | refused `_incomparable` (`nesting`, `partition`, ...) |
| `anova(tl, tl)` | refused `_unsupported` | unchanged | refused `_incomparable`, `check = "df"` |
| `anova(tl_a, tl_eq)` with `a_w*b_w == a_b*b_b` | refused | unchanged | refused `_unsupported`, points to `twolevel_equal_indirect()` |
| `anova(tl)` alone | refused `_unsupported` | unchanged | "needs at least two fits" (unclassed, as single-level) |
| `anova()` with a level-2 variance tested at 0 | refused | unchanged | table, warning `medfit_warning_twolevel_boundary`, `p_valid = FALSE` |
| `anova()` where a restricted-only or tighter bound or inequality is active at the restricted fit | refused | unchanged | table, the existing boundary warning, `p_valid = FALSE` (D-A, section 6) |
| `AIC()` of the same model with reordered lines | refused | table (K3 by sorted names) | same; `anova()` refuses `check = "df"` |
| single-level everything | | unchanged | unchanged |

## 6. Two-level nesting check (K5), as implemented in the probe prototype (rules 1 to 4; the tested-set addition was probed through `.sem_boundary_active()`)

For each fit, describe every `@table` row by:
- key `"<level>|<lhs> <op> <rhs>"`;
- theta index `par_map[row]` for a free row, otherwise its fixed value.

A row absent from a table is fixed at 0. A row's value under the restricted fit `R` is an affine function `a'theta_R +
b`. A condition `a'theta_R + b = 0` is **implied** when `a = 0` and `|b| < 1e-8`, or when `a` is in the row space of
R's linear equality rows with a consistent constant. This is the existing `qr.solve` test with residual below 1e-6
(`R/sem-anova.R:280-282`), where the rows are unit length.

`R` is nested in the full fit `F` when all of the following are implied:

1. every row of `R` absent from `F` is 0;
2. every fixed row of `F` (absent included) has its fixed value under `R`;
3. every pair of `F` rows sharing a theta index (a label tie, within or across levels) has equal values under `R`;
4. every linear equality row of `F` (`.sem_constraint_rows(F)$eq`), with each theta index replaced by a representative
   row's value under `R`, holds;
5. every bound of `F` (from `@internals$partable`, with the level taken from `@table` row by row; F3) is kept as in
   `.sem_anova_bounds_kept()`: either `R`'s value is inside it and fixed, or `R`'s own bound is at least as tight;
6. `F` has no inequality rows, or each appears verbatim in `R` **and** the row sits on the same level-aware keys with
   the same coefficient on each key and the same constant in both fits (the sorted (coefficient, key) pairs, not the
   union of keys: a pair that swaps two labels between rows keeps the same set of keys and reverses the inequality; the
   QA cell O4 found that accept, 3.2637, and `.sem_anova_ineq_signature()` closes it).

Nonlinear rows are refused before this check (K9).

**Tested set.** Two forms, both built from the same rows.

- **Keys** (for K8a): the level-aware keys free in `F` and not free in `R`.
- **Names** (for `.sem_boundary_active()` through `.sem_anova_warn_boundary()`), in R's `par_names`, as the union of:
  1. the ties that `R` adds by a shared label. These are keys free in **both** fits, so they are not in the key form
     above. A key qualifies when its `R` index (`R@internals$par_map[row]`) is shared with another free `R` row whose
     `F` index differs from its own: two `F` parameters that `R` merges into one. Map each to its name with
     `R@internals$ram$par_names[R@internals$par_map[row]]`, where `row` is the `R@table` row with that key. A tie
     written as an `==` row is already covered by item 2.

     The keys of the key form (free in `F`, fixed in `R`) have no `R` parameter, so they get no name. They stay in the
     key form only, for K8a.
  2. `.sem_anova_added(F, R)`, which already returns R `par_names` (`R/sem-anova.R:400`).
  3. **(D-A)** every R parameter named in an R **bound or inequality restriction** that `F` does not impose identically,
     or that `F` imposes identically but that is not active at `F`. Concretely:
     - bounds: each `R@table` row with a finite `R@internals$partable$lower` or `$upper` (rows align 1:1; F3), free in
       `R`. Add its name (the `par_map` rule above) unless `F` has the same key with the same bound values and that
       bound is in `F@diagnostics$active_bounds` (F's name for the key, by the same rule on `F`).
     - inequalities: each row of `.sem_constraint_rows(R@internals$constraints, R@internals$ram)$ineq`. Add every
       `par_names` entry with a nonzero coefficient unless all three of these hold:
       - the same text is an `F` inequality;
       - its labels sit on the same keys (rule 6);
       - it is active at `F`. To test that, call `.sem_boundary_active()` on `F`'s state (`active_bounds`,
         `constraints`, `ram`, `theta` of `F`) with the `F` names for that row: the `F@internals$ram$par_names` entries
         with a nonzero coefficient in the matching row of
         `.sem_constraint_rows(F@internals$constraints, F@internals$ram)$ineq`. The row is active at `F` when the
         result names the constraint `'<text>'`.

  The conversion is always key to row to `par_map` to `par_names`. It is never by building a name from `lhs op rhs`,
  which drops the `.l2` suffix (section 3, item 7). `active_bounds` uses `par_names` (`R/sem-optim.R:639`).

**Why add these (D-A) instead of refusing the pair:**
- A restricted-only bound or inequality keeps `R` inside `F`, so the pair is nested.
- While the restriction is inactive at `R` the null is interior and the LR keeps its chi-square(df) reference: df
  counts equalities only.
- When it is active, the null sits on the boundary. Single-level `anova()` already handles that case with the warning
  and `p_valid = FALSE`, so the same rule applies here.
- Refusing would also block the inactive case, which is valid.

A shared bound active only at `R` is the same situation and is treated the same way; a bound active at both fits is
not, matching the single-level comment at `R/sem-anova.R:404-406`.

Result:
- `.sem_anova_warn_boundary(R, names, label)` warns with its existing unclassed text and returns `FALSE` for
  `p_valid`.
- K8a separately warns `medfit_warning_twolevel_boundary` from the key form; when it fires, `p_valid` is `FALSE`.
- `p_valid` is the AND of the two verdicts.

The single-level hole (F24, 52.547) is out of scope here (single-level functions stay byte-identical, D3). Open a
separate issue for it.

The prototype (rules 1 to 4) accepted every valid pair and refused every non-nested pair in section 8.1, naming the
failed tie or fixed row. Equivalent reparameterizations pass K5 and are then refused by K6.

The check is sufficient for nesting, not necessary. Implied moments are a function of row values, and K2 fixes the
per-level variable sets, so `R`'s set of implied moments lies inside `F`'s. A model that is nested only through a
different but equivalent structure is refused, which is the safe direction.

## 7. Documentation and NEWS

- **NEWS `# medfit 0.24.2.9000`:**
  - S2a: New features entry for `AIC()`/`BIC()` of several two-level fits, the checks, and the new class.
  - S2b: the `anova()` entry, with `Chisq` NA, the boundary warnings and the nonlinear refusal.
  - Both state "Behavior change: calls that stopped in 0.24.x now return a table when the checks pass". The two-level
    API is experimental.
- **`R/methods-sem.R` roxygen** (`:40-62`, `:117-124`; rendered to `man/SEMFit-methods.Rd`):
  - Replace "refuse a native two-level fit ... checks do not exist yet" with the K-list.
  - State that mixed and `logLik()` arguments stay refused.
  - State `Chisq` NA and the boundary policy.
  - Keep the third-party caveat.
- **`vignettes/articles/model-twolevel.qmd`:**
  - `:762-775`: rewrite the paragraph.
  - Add a short example: `anova(fit0, fit_c)` on the page's data, shown with the lavaan value.
  - Condition table `:840`: narrow the `_unsupported` row to mixed calls and the nonlinear `anova()`. Add rows for
    `medfit_error_twolevel_incomparable`, `medfit_warning_twolevel_boundary` and
    `medfit_warning_twolevel_near_boundary`.
- **`vignettes/articles/guide-troubleshooting.qmd:154`:**
  - Narrow the row.
  - Add a row for `_incomparable` that quotes stable fragments ("assign the rows to different clusters", "is not nested
    in", "level by level").
  - `test-twolevel-docs.R:512` asserts the old row text and is updated with it.
- **Other docs:**
  - `refcard.qmd:68` and `lavaan-comparison.qmd:106`: "and so are `anova()` and `AIC()`/`BIC()` of several fits" becomes
    "compared like lavTestLRT() for fits of the same rows and clusters".
  - `guide-changes.qmd:52,115`: add a 0.25.0 (next) row.
  - `README.md:132`: update.
- **`methods-sem.qmd`:** one paragraph on the two-level `anova()`: the statistic is `-2 delta logLik`, plus the D7
  boundary note. No derivation.
- **`.STATUS` and roadmap:** run `test-docs-release.R` before merging (memory: status edits).
- **Docs-catalog entries** (the condition-to-trigger lists that the docs tests run):
  - S2a replaces the `AIC(fit, fit)` entries in `test-twolevel-docs.R:444-448` and `test-twolevel-native-docs.R:88-91`.
    That call now returns a table, so the entry becomes the merged-cluster `AIC()` call, expecting
    `medfit_error_twolevel_incomparable` and the fragment `assign the rows to different clusters`.
  - S2b replaces the `anova(fit, fit)` entries (`test-twolevel-docs.R:439-443`, `test-twolevel-native-docs.R:84-87`).
    The new entry expects `medfit_error_twolevel_incomparable` and `have the same degrees of freedom` (`check == "df"`).
  - S2b adds entries for the equal-products `anova()` (`_unsupported`, fragment `twolevel_equal_indirect()`) and for
    both warnings (T9 and T10 triggers).
- **Condition documentation:**
  - S2a documents `medfit_error_twolevel_incomparable` (`test-condition-docs.R`), in the condition table of
    `model-twolevel.qmd` and in `guide-troubleshooting.qmd`.
  - S2b documents `medfit_warning_twolevel_boundary` and `medfit_warning_twolevel_near_boundary` in the same two
    places, each with its fragment from D5.
  - S2b states in the `anova()` docs that an active restricted-only or tighter bound or inequality sets `p_valid` to
    `FALSE` for two-level fits (D-A).

## 8. Test plan (failing first)

New file `tests/testthat/test-twolevel-native-compare.R`. The fixture is `tl_data_balanced()` and `tl_lavaan_model`
(no Z, so lavaan absolute values apply).

The file fits about 15 two-level models plus lavaan. Time it with `CI=true NOT_CRAN=true`. Above about 3 s, list it in
`local-only-tests.txt` with `skip_unless_local()` (CLAUDE.md rule). If it is split, keep the docs-quote and class
assertions in a fast file.

### 8.1 Failing-first tests

| Id | Test | Fails on dev because | Oracle | Planted defect (must make the test fail) |
|---|---|---|---|---|
| T1 | `AIC(fit0, fitc)` and `BIC()` return the table | refused | lavaan `AIC(l0)`, `AIC(lc)` and BICs (2152.8305716, 2152.4068175, 2205.0401554, 2201.1357624; TL-4 1e-6 rel., skip without lavaan); single-fit `AIC()` | the dev refusal itself; also swap the two fits' `logLik()` inside the table (mutant): values != the lavaan pins |
| T2 | merged clusters: `AIC`, `BIC`, `anova` refuse `_incomparable`, `check == "partition"`, and are `_unsupported` too; **never** 103.1225 (probe: 103.122458) | stage 1 refuses with another class | lavaan warns "sample statistics differ" on the same pair (skip without lavaan) | `sem_mutate` the K4 comparison to `TRUE`: `anova()` returns Chisq diff 103.1225 (assert that number, so the defect is visible) |
| T3 | two swapped rows (`d$cluster[c(1, 7)]` exchanged) refuse, `check == "partition"` | as T2 | hand: the raw ids differ in 2 rows; `match(ids, unique(ids))` then differs in 10 places, because the first-appearance order shifts. Assert the refusal and `!identical(codes)`, not a count | K4 disabled: returns a number |
| T4 | same n, different retained rows (`Y[1]` vs `Y[2]` NA) refuse, `check == "data"` | as T2 | hand: `@data` rows differ | K3 disabled |
| T4b | `AIC(fit0, f_w)` in **this order** (`f_w` adds the between-only `W ~ X`, seed 670 as in `test-twolevel-native-anova.R:105-115`) refuses, `check == "observed"` | as T2 | `ram$between` is `W` against empty | K2 disabled: K3 indexes both fits by `fit0`'s names `M X Y`, which `f_w` also has with equal values, so a table is returned (deterministic, given this order). In the reverse order K3 would instead fail on a missing column, so the test fixes the order. |
| T5a | dropped cross-level tie (`f_tie` vs `f_sep`) refuses, `check == "nesting"`, message names `level 1: M ~ X` and `level 2: M ~ X` | `.sem_anova` returns 5.170473 | hand: tie not implied | rule 3 disabled: 5.170473 returned |
| T5b | swapped level-specific restrictions (`:68-75` models) refuse, both orders | returns 3.264676 | hand | rule 2 disabled |
| T5c | tie in full; restricted `level 1 M ~ 0*X`, level 2 free, `Y ~ 0*M` at level 1 | returns 91.373510 | hand | rule 3 disabled |
| T5d | unlabeled swap (level-2 `Y ~ 0*X` full; level-1 `Y ~ 0*X` and level-2 `Y ~ 0*M` restricted) | returns 11.614595 | hand | level-free keys (strip the `level|` prefix): accepted |
| T6 | valid pair `anova(fit0, fitc)`: `Chisq diff` 1.576246 (1e-6), `Df diff` 1, p .2093 (1e-4), `Chisq` all NA, `Df` = c(0, 1) | refused | (a) lavaan `lavTestLRT(l0, lc)` Chisq diff and Df; (b) hand O8 likelihood from `helper-twolevel-likelihood.R`: `tl_loglik(tl_stats(d), sw, sb, mu)` with `sw` and `sb` built by `tl_sigma()` from each fit's `coef()` (not `.sem_twolevel_implied()`, which is package code) and `mu` from `tl_mu_hat()`; `-2 * difference` to 1e-6 absolute (TL-4) | `sem_mutate` diff to `n_obs - 1`: off by 1/240 relative, fails at 1e-6 |
| T7 | shared label `a` gives the same 1.576246 as `a_w == a_b` | refused | lavaan 1.5762 for both | rule 3 replaced by name matching: wrong tested set or a refusal |
| T8 | `anova(fit0, fit0)` and `anova(fitc, f_tie)` refuse `check == "df"` | other class | hand df | none needed: equal df is deterministic |
| T9 | `Y ~~ 0*Y` at level 2: warning class `medfit_warning_twolevel_boundary`, `p_valid` FALSE for that row, Chisq diff 18.20265 | `p_valid` TRUE, no warning | hand: the row is level 2, `lhs == rhs`, fixed 0 | level-free tested set: no warning (today's behavior) |
| T10 | near-boundary: `local_mocked_bindings(.mbco_level2_near_zero = function(refit, threshold = 0.01) "Y")` gives `medfit_warning_twolevel_near_boundary`, `p_valid` stays TRUE | no such warning | the mock (precedent `test-twolevel-equal-indirect.R:248`) | branch removed: no warning |
| T11 | equal-products pair refuses `_unsupported` (not `_incomparable`), message names `twolevel_equal_indirect()` | returns 0.079023 | IG3 D2 | K9 disabled: 0.079023 returned |
| T12 | K1: a copy with `@internals$weights <- rep(1, n)` or `@diagnostics$estimator <- "MLR"` refuses `check` `weights` or `estimator` | refused with another class | hand | K1 disabled: a table |
| T13 | K7: ledger `admissibility$between$state <- "inadmissible"` refuses `check == "admissibility"` | as T12 | hand | K7 disabled |
| T14 | mixed calls keep `_unsupported`, prefix "is not available for a native two-level fit yet", the reworded hint, and are **not** `_incomparable` | hint differs | | |
| T15 | `AIC(tl, logLik(tl2))` refuses (mixed) | message differs | | |
| T16 | bound in the full fit (`a_b > 0.1` at level 2) not kept by the restricted fit refuses (rule 5); kept, it passes | returns | hand | partable level `NA` used: wrong row matched |
| T17 | (D-A) `anova(fit0, R)` with R = model + `a_b > 0.6` + `cp_w == 0`: accepted, `Chisq diff` 8.016127 (1e-6), the existing boundary warning naming "a bound on a_b", `p_valid` FALSE. Control: the same pair without the bound gives 5.370708, `p_valid` TRUE, no warning | `p_valid` TRUE, no warning (would return 8.016127 silently once refusal lifted) | hand: `a_b` at 0.6 and in `R@diagnostics$active_bounds` | drop addition (3) from the tested set: `p_valid` TRUE |
| T17b | (D-A, shared bound) `anova(F, R)` with F = model + `a_b > 0.22` (inactive, 0.2264506) and R = F + `b_b == 0` (`a_b` active at 0.22): `Chisq diff` 7.406987, warning, `p_valid` FALSE | as T17 | hand: `a_b` active at R only | exclude shared bounds from addition (3): `p_valid` TRUE |
| T18 | (D-A, inequality) R = model + `a_b > a_w` + `cp_w == 0`: `Chisq diff` 6.946954, warning naming "the constraint 'a_b > a_w'", `p_valid` FALSE | as T17 | hand: `a_w` = `a_b` = 0.5020275 at R | drop the inequality branch of addition (3): `p_valid` TRUE |

### 8.2 Metamorphic checks (each must give identical `Chisq diff` and acceptance)

- M1: relabel clusters (`paste0("k", 1000 - id)`), and integer to character to factor ids. Partition codes are equal; the
  probe gave 1.576246.
- M2: argument order, `anova(fitc, fit0)` equals `anova(fit0, fitc)`.
- M3: rename labels in both models (`a_w` to `alpha`). The probe accepted it.
- M4: restriction as `a_w == a_b` versus the shared label (T7).
- M5: permute rows of data and ids together. This is a **documented false refusal** (`check == "data"`); the test pins
  the limit.
- M6: `AIC(a, b)$AIC` equals `c(AIC(a), AIC(b))` exactly.
- M7 (D-B): the same model with its lines reordered (`Y ~ b_w*M + cp_w*X` before `M ~ a_w*X` at both levels). Its
  `within` and `@data` columns are `Y M X` against `M Y X`, and its `f` equals `fit0`'s. Two results:
  - `AIC(fit0, f_reord)` returns a table with two equal values;
  - `anova(fit0, f_reord)` refuses with `check == "df"` (both df 0), not `"data"`.

  Planted defect: K3 indexing each fit by its own column order refuses with `"data"`.

### 8.3 Existing tests

These must stay byte-for-byte unchanged and pass:
- `test-sem-anova*.R`. It mutates `.sem_anova` patterns `ddf <- df[[i]] - df[[i - 1L]]`, `n <- models[[1L]]@n_obs`,
  `tested <- .sem_anova_nested(full, restricted, label)` and `.sem_anova_warn_boundary(restricted, tested, label)`;
  `.sem_anova_nested` (`kept <- .sem_anova_kept(full, restricted)`); and `.sem_anova_kept` (bounds and ties calls).
- `test-sem-mean-fit.R:226` (`.sem_anova_table`).
- `test-guide-troubleshooting.R:420` (`.sem_anova_warn_boundary` text).
- `test-sem-fixed-x-compare.R`, and `tests/sim/sem-fixed-x-gate.R` mutant `aicwarnonly` (`.sem_check_comparable`).
- `test-twolevel-equal-indirect.R`, `test-sem-mbco-twolevel*.R` and `test-guide-native-limits.R`.
- `test-twolevel-native-anova.R`:
  - `:117-134` (mixed, if D5's prefix is kept);
  - `:150-171`;
  - `:191-214` (FIML order);
  - `:216-381` (B1 to B5, basis).

These are rewritten (section 3, item 4):
- `test-twolevel-native-anova.R`:
  - `:1-8` header;
  - `:51-115` (class becomes `_incomparable` with `check`; the stage-1 prefix assertion goes);
  - `:136-148`;
  - `:173-189`.
- `test-twolevel-docs.R:439-448,512`.
- `test-twolevel-native-docs.R:84-91`.

Rule for the implementer:
- After S2a, run `test-condition-docs.R`, `test-twolevel-*`, `test-sem-anova*`, `test-sem-fixed-x-compare.R` and
  `test-guide-*.R`.
- In S2b also run the `tests/sim/sem-fixed-x-gate.R` mutant `aicwarnonly` in its quick mode, if it has one. It is a
  mutation check, not a simulation, but ask first if it runs replicates (user rule).

## 9. PR split, tier, order, rollback

**S2a (`AIC()`/`BIC()`), first.**
- **Files:** new `R/sem-twolevel-compare.R` (`.sem_twolevel_same_data()`, the class); `R/sem-mbco.R` (reword
  `.sem_twolevel_compare_hint` text only, D5); `R/methods-aic.R`
  (`.sem_ic_table()` branch, replacing the loop at `:113`; the basis loop `:116-122` stays byte-identical); new test
  file (T1 to T4b, T12 to T15, M1, M6, the `AIC()` half of M7); the AIC rows of the rewritten Stage 1 tests; docs for AIC/BIC; NEWS.
- **Verification:** tier 2 (new condition class and new `R/sem-*.R` file) with `sh scripts/check-local.sh --full-tests`.

**S2b (`anova()`), after S2a merges.**
- **Files:** `R/sem-anova.R` (method body only: replace the refusal loop at `:20` with the branch; no other function in
  the file changes); `R/sem-twolevel-compare.R` (`.sem_anova_twolevel()`, nested, boundary); tests T5 to T11, T16 to T18,
  M2 to M5 and the `anova()` half of M7; docs; NEWS.
- **Dispatch order in the `anova()` method** (`:191-214` requires the two-level refusal before the FIML one):
  1. any argument two-level but not all of them two-level `SEMFit`s: the two-level refusal (`_unsupported`, prefix
     and hint as D5);
  2. all two-level: the "needs at least two fits" error if there is one (D10), otherwise `.sem_anova_twolevel()`;
  3. otherwise: `.sem_fiml_refuse()`, then the existing single-level path, unchanged.
- **Verification:** tier 2 (`R/sem-*.R`).

**Admission checklist in both PR bodies.** Not required by risk-tier, since no file is in `risk-files.txt`:

| Item | Status |
|---|---|
| 1. Independent oracle | lavaan `lavTestLRT`/`AIC`, plus the hand O8 likelihood |
| 2. Reliability cell | `n/a: no optimizer, objective or constraint change; fits are compared, never refit` |
| 3. Planted defect | section 8.1, one per check |
| 4. Metamorphic | section 8.2 |
| 5. Fault injection | T12 and T13 (hand-edited objects) |
| 6. Registration | `n/a: no new gate or structure (D11)` |
| 7. Platform run on OpenBLAS | `n/a: no numerical path changes; the statistic is the existing f difference` |

**Order:** S2a, then S2b. Each PR leaves the other operation's Stage 1 refusal intact, so no interim state compares
unchecked fits.

**Rollback:** each PR reverts cleanly by itself. Reverting S2b restores the `anova()` refusal at `R/sem-anova.R:20`.
Reverting S2a restores `:113` and the old hint text. The new class stays a child of `_unsupported`, so handlers keep working
across a partial revert.

## 10. Risks and what could make this wrong

1. **The chi-square reference itself.** Nested, comparable and admissible fits still give an LR whose reference is
   asymptotic in J. Near a zero level-2 variance it is a mixture. Neither effect is measured (section 3, item 9). The
   result is labeled, not refused. If the maintainer wants a default of "refuse below N clusters", that needs the D7
   study first.
2. **Sufficiency, not necessity, of the nesting check.** Section 6 refuses models that are nested only through an
   equivalent structure. That is a safe false refusal, but users may hit it, for example with an equality written on a
   defined parameter that `.sem_constraint_rows()` cannot linearize.
3. **False accepts that remain:**
   - (a) Data that differ by less than `all.equal`'s 1e-12 relative difference. `all.equal` averages only over the
     cells that differ (`countEQ = FALSE`), so a single value changed by 1e-9 is already refused (probe). The residual
     false-accept risk is negligible; it is the single-level convention.
   - (b) A user who edits `@data`, `@internals$cluster_ids` or `par_map` by hand on both fits consistently.
   - (c) Inequality rows whose labels moved. Rule 6 adds the same-keys requirement for two-level fits; the single-level
     path keeps that hole (out of scope, worth an issue).
4. **Ties through a label used inside a `:=` definition.** Handled by `.sem_constraint_rows()` substitution. Not probed
   on two-level fits; T7 covers only direct labels.
5. **K8a misses a level-2 covariance block made singular without a zero variance** (for example a correlation fixed at
   1). It is rare and not flagged. The near-boundary warning may catch it through the implied variance.
6. **Performance.** No EM and no refit. The cost is K3's matrix comparison and one `qr.solve` per condition.
7. **A restricted fit stopped at a local optimum** inflates the LR without any check firing. This is the same exposure as
   single-level `anova()`. The two-level likelihood has more local optima near a zero level-2 variance, so the docs
   should advise the default `n_starts` or more for both fits.
8. **Doc drift.** Eight pages quote the refusal (section 7). `test-twolevel-docs.R` and `test-condition-docs.R` catch
   missing classes and quoted fragments, not stale prose; grep for "refuse" plus "two-level" before merging.

## 11. Questions for the maintainer (recommendation first)

1. **New class as a child of `_unsupported`?** Recommend yes (`medfit_error_twolevel_incomparable`, field `check`): old
   handlers keep working and tests can name the check. The alternative, reusing `_unsupported` with new messages, loses
   the distinction between "not offered" and "your fits differ".
2. **Near-boundary (IG3 D4 1% rule): warn only, or also `p_valid = FALSE`?** Recommend warn only. `p_valid` stays a
   structural verdict, and the 1% cut is not calibrated for any test. `p_valid = FALSE` is the conservative
   alternative if you prefer that any warning disables the attribute.
3. **Commission the D7 size study (needs simulation approval)?** Recommend deferring until a user asks for small-J
   `anova()`. Ship with the documented caveat. The study design is in D7.
4. **Allow mixed single-level and two-level AIC for models without between-only variables?** Recommend no: the
   likelihoods count the data differently in general, and the gain is small.
5. **K3 tolerance: keep the single-level `all.equal(1e-12)` or require `identical()`?** Recommend keeping it, for
   consistency with single-level `anova()`, and noting risk 3a.
6. **Refuse every nonlinear row in two-level `anova()`, or allow one kept verbatim in both fits?** Recommend refusing
   every one for now: one rule, no label-placement edge cases. `twolevel_equal_indirect()` is the route for that null.

## 12. Probe record

The scripts were in a session scratchpad (not kept in the repository). They are not durable; the
numbers are copied here. Fixture: `tl_data_balanced()` (40 clusters of 6, seed 11) with `tl_lavaan_model`.

| Pair | Value |
|---|---|
| `fit0` vs `a_w == a_b` | LR 1.576246, df 0 and 1. lavaan 1.5762, p .2093. Shared label gives the same. |
| merged clusters (`.sem_anova` direct) | 103.122458 (issue: 103.1225, confirmed); lavaan warns "sample statistics differ" |
| tie vs separate-with-`cp == 0` | 5.170473 |
| swapped restrictions | 3.264676 |
| tie vs level-1 zero / level-2 free | 91.373510 |
| unlabeled swap | 11.614595 |
| `Y ~~ 0*Y` at level 2 | 18.20265, `p_valid` TRUE, no warning |
| equal-products row | 0.079023 on 1 df |
| `M ~~ 0*M` at level 2 | does not converge (singular Hessian) |
| `sample_hash` fit0 vs merged | identical |
| bounds | `a_b > 0.1` fits; partable `lower` set on the level-2 row, `level` NA |
| review D-A: `fit0` vs `+ a_b > 0.6 + cp_w == 0` | 8.016127 (without the bound 5.370708); `a_b` = 0.6, in `active_bounds`; `.sem_boundary_active(R, "cp_w")` empty, with `a_b` added it returns "a bound on a_b" |
| review D-A: `+ a_b > a_w + cp_w == 0` | 6.946954; both 0.5020275; constraint row `>`; with `a_w`, `a_b` added it returns "the constraint 'a_b > a_w'" |
| shared bound `a_b > 0.22`, R adds `b_b == 0` | 7.406987; inactive at F (0.2264506), active at R (0.22) |
| single-level `a > 0.9; cp == 0` | 52.547, `p_valid` TRUE, no warning (same hole on dev) |
| reordered lines | `within`/`@data` `Y M X` against `M Y X`; `f` equal; own-order `all.equal` FALSE, sorted-name TRUE |
| T3 swap | raw ids differ in 2 rows, codes in 10 |
| `all.equal` one cell +1e-9 | not equal (refused) |

## 13. Maintainer decisions (2026-12-18)

All six questions of section 11 are answered as recommended: (1) a new class `medfit_error_twolevel_incomparable`, a child of `_unsupported`, with a `check` field; (2) a near-zero level-2 variance warns only, `p_valid` stays structural; (3) the small-J size study is deferred until a user asks for small-J `anova()`; (4) mixed single-level and two-level AIC stays refused; (5) K3 keeps `all.equal` at 1e-12; (6) every nonlinear row in two-level `anova()` is refused and `twolevel_equal_indirect()` is the route. Implementation: S2a (`AIC()`/`BIC()`) first, then S2b (`anova()`), each its own PR after a fresh `dev` check.

## 14. Deviations recorded with S2b (2026-12-21)

The code and tests of S2b differ from the text above in three places; the code is the contract.

1. **D5 (messages).** The mixed-call prefix drops the word "yet": `"<what> is not available for a native two-level fit; "`
   (maintainer decision, 2026-12-21). `compare_lr()` keeps "yet" and the default hint. The shared hint
   `.sem_twolevel_compare_hint` is reworded in S2b to say that a native two-level fit is compared only with other native
   two-level fits of the same rows and clusters, and that `mbco_sem()` or `twolevel_equal_indirect()` test one fit. Every
   pin of the old text is updated (tests, the table in `?"medfit-syntax"`, the guide).
2. **K4 (cluster codes).** The same-assignment check builds first-appearance codes from `factor()`, as
   `.sem_cluster_codes()` does and as the likelihood (`.sem_sample_ml2()`) groups rows, not from raw-id `match()`. Numeric
   ids equal under `as.character()` but not under `==` are one cluster to the likelihood and so are one cluster to K4.
3. **T5d and K8a.** The planted defect for T5d is "rule 2 off" (a key that only the restricted fit fixes is not checked),
   returning 11.614595; the level-free-keys variant did not reproduce the old accept because the implementation refuses
   that pair for another reason. K8a is the rule "the restricted fit forces the level-2 variance to 0 and the full fit
   does not". A level-2 variance fixed at 0 through an equality constraint (`v == 0`) gives an inadmissible fit, so that
   route has no end-to-end test; the `0*Y` form does (T9).
   The level-free-keys variant is a planted defect after all, on T5a and T5c (not T5d): with the `level|` prefix removed
   from the keys (`.sem_twolevel_rows()` mocked), T5a returns 5.170473 and T5c 91.373510, the two accepts the level-aware
   keys prevent (test "T5a and T5c planted defect" in `test-twolevel-native-anova-lr.R`).

4. **K8c (found by the Codex review of S2b, folded into T3, 2026-12-21).** A restricted fit that fixes a parameter (a
   fixed value, or an equality that pins it) at a value equal to a bound of the full fit, where the full fit frees it,
   puts the null on the boundary of the full fit's parameter space whether or not that bound is active there: the
   reference is a chi-bar-square mixture. `anova()` now sets `p_valid = FALSE` and raises the same classed warning
   (`medfit_warning_twolevel_boundary`) once, in the two-level path as in the single-level one
   (`.sem_anova_fixed_at_bound()`, level-aware keys). Example: full `a_b > 0.22` (`a_b` = 0.2264506, inactive),
   restricted fixes `a_b` at 0.22 (`0.22*X`), LR 0.000799; a value strictly inside the bound (0.3) stays `p_valid = TRUE`.
   Tests: "Codex T2" in `test-twolevel-native-anova-lr.R` (planted defect: the helper mocked to return nothing).

5. **Fix round 1 of T3 (Codex and Opus reviews of `aa937d31`, 2026-12-21).**
   - (A) A nonlinear inequality, or one reached through a `:=` definition, is compared on its expanded form: the
     definitions substituted, the full fit's labels mapped to the restricted fit's parameters by row key
     (`.sem_anova_ineq_meaning()`, `.sem_anova_tree_in_r()`). Full `d := b - a; d > 0` against restricted
     `d := a*b; d > 0; cp == 0` (Codex) and full `a < b*b` against swapped labels with `cp == 0` (Opus) are refused as
     not nested. A pair that is linear in one fit and nonlinear in the other is a different constraint.
   - (B) An omitted path is fixed at 0: `.sem_anova_bounds_kept()` refuses a full-model bound that excludes 0 (full
     `cp > cp_hat/2`, restricted without `cp*treatment`); 0 equal to the bound is the fixed-at-bound flag (K8c). The
     two-level rule 5 already treated an absent row as 0; a test pins it.
   - (C) The full fit's inequality row is written in the restricted fit's parameter space before it is compared
     (`.sem_anova_ineq_in_r()`), so a label tie in the restricted fit (full `b > a`, restricted `cp` tied to `a`) no
     longer reads as a moved row; swapped labels are still refused. Both paths (single-level and rule 6 of the two-level
     nesting check).
   - (D) One pair raises one `medfit_warning_twolevel_boundary` that names every cause: the level-2 variance fixed at 0
     (K8a), the active bounds and inequalities, and the values fixed at a bound of the full fit. A level-2 variance in
     both K8a and the fixed-at-bound set (an explicit `vy > 0` in the full fit, `Y ~~ 0*Y` in the restricted fit) is one
     cause. The warning text for a single cause is unchanged except the fixed-at-bound clause: "'R' fixes a at 0.22,
     a bound of 'F'".
   - (E) A bound or inequality active at both fits stays unflagged and is documented as an approximation. Codex (F4) notes
     the exact reference with a nuisance bound on the boundary at both fits may be a chi-bar-square mixture; Opus's
     Gaussian simulation (one nuisance bound, one tested parameter, 4e5 draws) gave P(LR > 3.841) = 0.050 to 0.054 for
     correlations -0.2 to 0.95. The control test is named "an approximation" in `test-sem-anova-restricted-only.R`.
   - (F) Known over-refusal, no code change: an equality that pins a bounded parameter (`d := a; d == 0.4` against full
     `a > 0.4`) is refused as not nested before the fixed-at-bound check, because `a` stays a free table row without a
     box bound in the restricted fit. Safe on both paths; the numeric-modifier form (`0.4*X`) is the supported route to
     the boundary null.

6. **Fix round 2 of T3 (Codex review of the round 1 head and QA, 2026-12-21).**
   - (A) A slope fixed or omitted against a full bound of 0 (full `cp_b > 0` with `cp_b` dropped, full `a_b > 0` with
     `0*X`) is flagged again: the fixed-at-bound set is de-duplicated only against the rows K8a warns on (level 2,
     `~~`, lhs equal to rhs), not against every row in `zero`.
   - (B) `.sem_anova_tree_in_r()` is replaced by `.sem_anova_tree_same()`, which round 3 changes from a numeric probe
     to a proof (see item 7). Linear pairs use `.sem_anova_ineq_row_same()`, which requires the mapped coefficients and
     constant to agree to 1e-12 (`+ 10` against `+ 10.000000001` is refused, single-level and rule 6).
   - (C) A partable that does not line up with the table is refused as not nested on the box-bound route too
     (`.sem_anova_bounds_kept()` reads `.sem_anova_rows()`).
   - (D) The fixed-at-bound entries carry the full fit's row key; one is dropped from the warning only when the
     restricted fit holds that row free under an active tested bound at the same value, not by label (a reused label
     no longer hides a distinct cause).
   - (E) The shared-active rule is an approximation, not exact even for a Gaussian model. Codex's counterexample:
     independent standard normal X and Y, full model half-plane `y >= 0`, restricted model the ray `x = y >= 0`; both
     bind when `Y < 0` and `X + Y <= 0`, and the LR is `X^2` there, not the mixture the tested direction gives. The
     0.050 to 0.054 simulated size holds for the settings checked (one nuisance bound, one tested parameter,
     correlations -0.2 to 0.95), not in general.
   - (F) Known over-refusals, no code change: a restricted-fit row is looked up by the constraint's text, so the same
     constraint written with the sides reversed (`0.01 < d` against `d > 0.01`) has another text and is refused as not
     nested (pinned by a test); an equality that pins a bounded parameter (item 5F); and every equivalent rewrite that
     is not the same tree under the exact changes of item 8 (item 7's polynomial rule is superseded).

7. **Fix round 3 of T3 (Codex round 2 and the QA re-pass, 2026-12-21).**
   - (A) Point probes cannot prove equivalence. With `min`, `max`, `abs`, `sqrt` and `log` in the allowlist, `min(1,
     10 - a)` and `min(1, 11 - a)` agree at every point near the estimate yet define other feasible sets (Codex), and a
     restricted function defined on a larger domain (`sqrt(a*a)*b` for `sqrt(a)*sqrt(a)*b`, `log(a*a)` for
     `2*log(a)`) passed the finite-point filter (QA). `.sem_anova_tree_same()` now proves or refuses, with no
     numeric evaluation. After the `:=` substitution, the full fit's labels are mapped to the restricted fit's free
     parameters with fixed values folded as constants (one pass, the same mapping for both sides).
     1. Polynomials (`+`, `-`, unary minus, `*`, `(`, `^` with a nonnegative integer power up to 8, `/` by a nonzero
        constant, literals, parameters; at most 2,000 terms per product) are expanded to a monomial map. They are the
        same inequality when the monomials match and one `k > 0` takes every restricted coefficient to the full one to
        1e-12 of that coefficient; two identically zero polynomials are the same.
     2. Any other pair is the same only when the canonical trees are identical: parentheses dropped, nested `+` and `*`
        flattened with sorted operands (also the operands of `min` and `max`), numeric operands of `+` and `*`
        combined, constant subtrees evaluated.
   - (B) Over-refusals this creates, accepted as the safe side: an equivalent non-polynomial rewrite that is not the
     same tree (`exp(a*b) > 1` against `a*b > 0`, `2*exp(a) - 2` against `exp(a) - 1`, `1/(a*b)` against
     `1/a/b`), a non-polynomial restricted function on a smaller domain than the full one (`sqrt(a*a)*b` in the
     full fit and `sqrt(a)*sqrt(a)*b` in the restricted fit is nested but refused), and the reversed-sides form of
     item 6F.
   - (C) An identical constraint is never refused for a tiny coefficient (`d := a + 5e-13*b` in both fits, identical
     `sqrt(1 - a^2)` trees): the polynomial or tree is compared as it stands, and `.sem_anova_ineq_in_r()` no longer
     zeroes a coefficient below 1e-12. The linear helper requires the same support and every entry equal to 1e-12 of its
     own size, and treats rows that are constant after the mapping as the same when the constants have one sign.
   - (D) A label that ties several rows no longer collapses to one fixed-at-bound entry: `.sem_anova_fixed_at_bound()`
     returns one value per row and bound (names may repeat), with the row key of each, and the warning names each
     distinct cause once. The K8a dedupe on the two-level path is by key.
   - (E) A fixed value or an omitted path (0) is inside a bound only to 1e-12 of the bound's size, and is on a bound
     (fixed-at-bound) only to the same size (`.sem_anova_inside()`, `tol` of `.sem_twolevel_zero_implied()`); a free
     estimate keeps the optimizer's 1e-8. Full `cp > 5e-9` with the path omitted is refused as not nested (single-level
     and two-level rule 5); full `cp > -5e-9` with `0*X` is valid with no warning.

8. **Fix round 4 of T3 (Codex round 3, 2026-12-21): floating-point exactness replaces the tolerances and the expansion.**
   Codex round 3 showed that round 3's proof was algebraic while the fitter evaluates in floating point: `a*b + 1` and
   `a*b + 1.0000000000005` passed the 1e-12 coefficient tolerance, `(1e16*a + a - 1e16*a)*b + 1` and `a*b - a*b + 1`
   expand to the same polynomial and round differently, and `(exp(a)*exp(b))*exp(-b)` against
   `exp(a)*(exp(b)*exp(-b))` overflow at different points. Two inequalities are now the same only when their mapped trees
   are identical under transformations that are exact in IEEE arithmetic; the polynomial expansion, the 1e-12
   coefficient tolerance and the flatten-and-sort canonical form (`.sem_poly*()`, `.sem_canon()`) are removed.
   - (A) Nonlinear and mixed pairs (`.sem_anova_tree_same()`): after the labels are mapped (a label fixed in the
     restricted fit becomes its value, an omitted one 0), both trees go through `.sem_anova_fold()` (parentheses
     dropped; a constant subtree evaluated bottom-up by the fitter's own `.sem_expr_value()`, so the same double, before
     any comparison, hence `sqrt(a)*b` with `a` fixed at 4 becomes `2*b`; and `x + 0`, `0 + x`, `x - 0`, `x * 1`,
     `1 * x` are `x`, exact for a finite `x`; `0 * x` is not folded, it is NaN where `x` is not finite), then
     `.sem_anova_strip_factor()` (a positive constant factor of the whole function, `k * g`, `g * k`, `g / k`, `k` in
     [2^-50, 2^50], is dropped: the comparison is with 0 and the sign of `k * g` is the sign of `g`; the range bounds the
     one edge, underflow of `k * g` to 0), then `.sem_anova_exact_same()` (the same tree, constants bit for bit, with
     the two operands of one binary `+` or `*` allowed to swap at any node: a commutation is exact; nothing is
     flattened or reassociated, because `(x*y)*z` and `x*(y*z)` round differently and can overflow differently).
   - (B) Linear pairs (`.sem_anova_ineq_row_same()`, both paths): the rows are the unnormalized coefficients of
     `.sem_anova_ineq_raw()` (the row `.sem_constraint_rows()` builds before it divides by the length; a division by a
     length is not exact, a coefficient is), the full row written on the restricted parameters (a tie sums), and the rows
     are the same when every coefficient and the constant are equal, or equal after one exact positive power-of-two
     scale (halving or doubling changes no bit). No tolerance. A label tie still works where the summed coefficient is
     exact (the `b > a` tie case, LR 7.182402, `p_valid` TRUE).
   - (C) A fixed value or an omitted path is compared to a bound exactly (`.sem_anova_inside()` slack 0 for a fixed
     value; a free estimate keeps 1e-8), and "at the bound" for a fixed value means equal to it (the constant case of
     `.sem_twolevel_zero_implied()` with `tol = 0`, and the covered-by-active-bound test of
     `.sem_anova_drop_reported()` by equality). Full `cp > 5e-13` with the path omitted is refused (single-level and
     two-level rule 5); a path fixed at 1e-13 against `cp > 0` is an interior null. A value pinned by an equality
     constraint keeps the 1e-6 row-space test of `.sem_twolevel_zero_implied()` (a solver output, not an exact value).
   - (D) Activity at the restricted fit (`.sem_boundary_active(scale_free = TRUE)`, `.sem_nli_active()`, and the
     naming of the restricted parameters in `.sem_anova_restricted_only()`) is the distance to the boundary in parameter
     units: a nonlinear inequality row is active when `-c <= 1e-6 * ||grad c||`, a row with a zero or non-finite gradient
     when `c > -1e-6`; a tested parameter moves it when its gradient entry is nonzero (round 5 adds that a row
     with no usable gradient is flagged whichever parameter is tested, item 9). The cutoff 1e-6 is the linear
     rows' (unit-length rows, `value > -1e-6`), so the two kinds now agree. `d := 1e-11*(exp(cp) - 1)` with `cp == 0`
     is on the boundary (flagged, the absolute gradient cutoff of 1e-10 missed it) and `d := 1e-9*(exp(a) - 1)` at `a`
     far from 0 is not (the absolute value cutoff flagged it). `mbco_sem()` keeps its absolute cutoffs
     (`.sem_boundary_active()` default): moving it would change which `mbco_sem()` runs warn, which is not part of T3
     (#748 territory).
   - (E) Over-refusals this creates, accepted as the safe side (pinned by tests): any algebraic rewrite (`a*a` for
     `a^2`, `(a + b)^2` for its expansion, `a*b + b - b` for `a*b`, `-(a*b)` for `-1*b*a`, `a/4 - b` for
     `0.25*a - b`), a regrouping (`(2*a)*b` for `2*(a*b)`), a factor of a part of the function (`2*(a*b) - 0.02` for
     `a*b - 0.01`), `min` and `max` operands swapped, two different positive constants, a linear row scaled by a factor
     that is not a power of two (`3*a + 3*b + 3` for `a + b + 1`), a label tie that sums to a coefficient that is not
     an exact multiple, and the reversed-sides text of item 6F.
   - (F) Known numerical limits: the fold relies on the fitter's evaluator being deterministic for the same operations
     in the same order, which holds within one platform and BLAS-free arithmetic; a pair fitted on two platforms is not
     in scope. `fit_sem()` with `d := min(1, 10 - a)` and `d > 0` errors at fit time (a NaN gradient) on `dev` too:
     out of scope.
   - (G) Two-level fixture (QA, no skip): the K8a row filter is tested with a level-2 variance bounded at 0 and a slope
     bounded at 0, both fixed at 0 by the restricted fit (`Y ~~ 0*Y`, `a_b` at 0), asserting that only the variance
     entry is deduplicated and the slope is its own cause.

9. **Fix round 5 of T3 (Codex round 4, 2026-12-21): three real-use edge cases; the rest recorded as limits.**
   - (A) An active nonlinear inequality row with a zero, non-finite or overflowing gradient sets `p_valid = FALSE` with the
     existing boundary warning, on the `anova()` path only (`.sem_boundary_active(scale_free = TRUE)`, `.sem_nli_flat()`):
     it used to be dropped by the "a tested parameter moves it" filter, so `d := (a-b)^2`, `d < 0`, `cp == 0` counted one
     equality where the null has codimension two. The gradient length is computed without overflow
     (`.sem_nli_size()`: scaled by the largest entry first), so `value = -1`, `grad = 1e200` is active (distance 1e-200).
     `mbco_sem()` is unchanged. No converged fit has an exactly flat active row (the fitter fails on the example), so
     the tests supply the row through a mocked constraint-row builder.
   - (B) `0 < d` matches as `d > 0` does: the stripper looks through a leading `0 - ` (`.sem_anova_strip_factor()`). Any
     other constant on the left (`1 < d`) still blocks the factor, and so does a negative factor.
   - (C) Decimal coefficients through a label tie: `.sem_anova_ineq_raw()` collects the literal terms of each coefficient
     (`.sem_anova_lin_terms()`) and `.sem_anova_ineq_in_r()` sums them in one canonical order (ascending,
     `.sem_anova_sum_terms()`) on both sides, so `0.1*a + 0.2*b + 0.3` with `b` tied to `a` equals
     `0.1*a + 0.2*a + 0.3`. The comparison stays exact: `0.1*a + 0.21*a + 0.3` is refused.
   - (D) Known limits, not fixed (contrived constructions):
     - Stripping a whole power-of-two factor can enlarge the evaluator's finite domain at extreme scale: `2^50*exp(700*a)`
       against `exp(700*a)` is accepted, and at `a = 1` the first overflows where the second does not (Codex item 2).
     - Signed zero (Codex item 3 and the QA finding): `+0` and `-0` compare as identical (`identical()`), so
       `1/(0*b)` against `1/((-0)*b)` is accepted, and the fold `x + 0` is `x` although that is not exact for `x = -0`
       under a division (`min(1/(cp/b), 5)` against `min(1/(cp/b + 0), 5)`).
     - Canonical summation (QA round 5): "exact" holds up to the order of the literals. `0.1*a + 0.2*a + 0.3*a`
       matches `0.3*a + 0.2*a + 0.1*a` although the fitter's own rows differ by one ulp, and at a 2^53 magnitude spread
       the sorted sum can cancel: `1e16*a - 1e16*a + a + b` against `1e16*a + a - 1e16*a + b` is accepted (both `a`
       coefficients sum to 0, while the fitter reads 1 against 0). Round 4 refused this pair.
     - A relabeled path through a shared label (Codex final item 2): the full fit `M ~ a*X; Y ~ a*M + cp*X;
       a + cp > -1`; the restricted fit relabels the path as `u` with `u == a; cp == 0` and keeps the inequality text.
       Dev accepted this pair and T3 refuses it, because the shared label maps through its first row. A safe
       over-refusal: refusing to compare is conservative.
     - An interval narrower than the activity tolerance (Codex final re-review): with `cp > 0.25; cp < 0.250001` both
       ends pass the fitter's 1e-6 activity check, and `.sem_anova_bound_side()` picks one end per fit, so two fits
       at 0.2500004 and 0.2500006 can read as opposite ends and be flagged. A safe-side false flag (`p_valid = FALSE`).
     - The shared-bound approximation (Codex item 6) is item 6(E); unchanged.
