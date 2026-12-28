# PLAN: S7 1.0 readiness (2026-10-17)

## Released S7 1.0.1 · December 13, 2026

**S5 decision (#622).** Retain the current medfit line. The checks found
no S7 regression requiring a compatibility release. The 0.3.3 fallback
predates the release of 0.21.3. Keep the CRAN submission hold and existing
dependency floor. The watch already records 1.0.1. The three-day target
from December 8 was missed.

**S1.** Installed medfit 0.22.2.9000 from `d57fefb9` in scratch libraries
on macOS arm64, R 4.6.2. Package code and tests matched dev `53d699ac`.
Used the released CRAN S7 1.0.1 source and `NOT_CRAN=true` with
`testthat::test_dir(load_package = "installed", package = "medfit")`.

Across 275 files, 29,987 expectations passed with zero failures or errors,
one warning and five skips. This combines runs by taking the latest result
per file. The initial shell set `CI=true`. Reran the 61 affected files
with CI unset. Two files recreated snapshots in the disposable tree and
the semopy check failed three assertions. Reran those three files with
fresh committed snapshots and normal uv access. All 642 checks passed
and the snapshots matched the originals. This compatibility check leaves
release verification outstanding.

Three skips require RMediation 1.11.1 (installed 1.6.1), one requires
lavaan to be absent and one came from the installed help lookup in
`test-restore-docs.R`. Its warning and skip reproduced on S7 0.2.2.
Both installed help databases contained the expected `mbco_sem` and
`compare_lr` text when rendered from `tools::Rd_db()` with whitespace
normalized.

**S3b.** Compared S7 0.2.2 and 1.0.1 in separate R processes, each
before and after unloading and reloading medfit. The October probe now
covers ten classes including both two-level classes. All 190 class and
generic pairs agreed across all four tables. Each had 60 S3, 10 S4 and
46 S7 matches, with 74 negative lookups. Positive and negative controls
passed for all three systems. The class-specific lookups exclude shared
dispatch. Separately verified that `tidy` and `glance` on `S7_object`
resolved to medfit's handlers in all four states.

## October 17 baseline

**Historical status:** DRAFT for the author. Follows D1 of `PLAN-0.11.0-scope-2026-10-16.md` (closed 2026-10-17: S7 1.0.0 forces no
CRAN action today). This plan is the watch-and-verify work so that stays true. Nothing here blocks the 0.11.0 release.

## What is known (verified 2026-10-17)

- CRAN has S7 0.2.2 (2026-04-22). `NEWS.md` on S7 `main` has an unreleased "S7 1.0.0" section with no date.
- medfit already handles the one 1.0 mechanism that touched it (#219, #220): `.onLoad()` calls `S7_on_load()` when S7
  exports it (else `methods_register()`), `.onUnload()` calls `S7_on_unload()`, `R/zzz.R` calls `S7_on_build()` at
  top level, all guarded by `%in% getNamespaceExports("S7")` so S7 0.2.2 still works. The `s7-lifecycle` gate (12 rows,
  two mutants) installs, loads, uses, unloads and reloads against S7 0.2.2 and `S7@main`; it passed at Checkpoint 2.

## Audit against the 1.0.0 breaking-change list (grep of `R/`, 2026-10-17)

| 1.0.0 change | medfit exposure | Evidence |
|---|---|---|
| `convert()` upcast and sibling rules | none | no `convert(` in `R/` |
| `S7_on_build()` for external generics | handled | `R/zzz.R` top level, guarded |
| subclass constructors, parent constructors | none | no `parent =` in any `new_class()`; 8 flat classes |
| reserved `_` property names | none | no property or argument starts with `_` |
| `new_object()` / `set_props()` argument names | none | neither is called |
| `new_property()` complex-default warning (future error) | low | only default is `NULL` (`kr_df`, `R/classes.R:1920`) |
| `method<-()` on S7 unions expands per class | not audited | medfit registers its own unions as S4 (`R/classes.R:33`) and `method<-` on external generics (`print`, `show`, `coef`, `vcov`, `nobs`, `confint`, `summary`, `AIC`, `BIC`, `logLik`, `anova`) |

## Not known

1. Whether medfit's **full test suite** passes on `S7@main`. The lifecycle gate runs construct, show, fit, tidy, unload and
   reload only; #214's contributor did not run the suite either. This is the largest gap.
2. The S7 1.0.0 release date, and what CRAN's revdep process does to a package whose S4 unions break (CRAN 0.3.2 is
   OK on all 13 flavors today).
3. Whether probmed and RMediation (Suggests/Imports of medfit's classes) have their own S7 1.0 exposure.

## S1 result (2026-10-17, DONE)

Full suite on `S7@main` (version 0.2.2.9000, `S7_on_build` exported), medfit installed from `dev` (`047a90f` plus docs) into a
scratch library, `testthat::test_dir(package = "medfit", load_package = "installed")`, `NOT_CRAN=true`: **6397 passed,
0 failed, 0 errors, 1 skipped (the lavaan-absence test, by design), 0 warnings**, identical to the S7 0.2.2 count at
Checkpoint 2. The unknown "does the suite pass on S7 1.0 development" is answered for today's `main`. A first attempt was
killed mid-run when launched as a bare `&` job (no result line); the rerun under a tracked background task completed. Not
covered: S7 changes after today (S5), and the `method<-` probe (S3).

## S3 and S3b results (2026-10-17; S3 smoke test, then S3b the registry probe: DONE)

Fresh R process, medfit installed from `dev`, objects of five classes (MediationData, SEMFit, BootstrapResult,
ParallelMediationData, SerialMediationData; fit from `mediation_demo`), 15 generics each (75 calls: print, show, summary,
coef, vcov, nobs, confint, nie, nde, te, pm, paths, tidy, glance, logLik, AIC, BIC), then `unloadNamespace("medfit")`,
`library(medfit)` and the same 75 calls again. Result on **S7 0.2.2.9000 (main) and on CRAN S7 0.2.2 is identical:
65 of 75 calls succeed before and after the reload; the same 10 calls report "no method" in all four runs** (`nie`,
`nde`, `te`, `pm`, `paths` on SEMFit; `nobs`, `nde`, `te`, `pm`, `paths` on BootstrapResult). Those 10 are the existing
design (effect generics exist for the extracted data classes; a SEMFit goes through `extract_mediation()`), not an S7
1.0 difference. Not probed: InteractionMediationData, JointMediationData, ClusterMediationData (their method tables come
from the same registration code and the green full suite on S7 `main` exercises them; a probe needs their fixtures).
Script: not committed (scratch); the shape is in this paragraph.

**Correction after the Codex review (Checkpoint 3, finding accepted).** This was first marked DONE. It should not have
been: S3's criterion is "every `method<-` generic on 8 classes, 0 errors", and what ran is a different, weaker thing. It
called ordinary generics on instances of 5 classes, which shows dispatch works after a reload; it does not show that the
registrations themselves resolve the same way under S7 1.0, which is the audit's open row (S7 1.0 expands `method<-` on
unions into one registration per class). The 10 "no method" cases are real absences, now stated rather than waved off as
design: the effect generics have no method for SEMFit or BootstrapResult (whether that is intended is a separate question
for the author, not an S7 matter). **What remains (S3b):** an instance-free registry probe. For every (generic, class)
pair in the 8 classes x the generics medfit registers, `tryCatch(S7::method(generic, class))` and record resolved or not;
run it in a fresh process on S7 0.2.2 and on S7 `main`, with medfit loaded fresh and after unload and reload (four
tables), then diff the tables. Done when the 8 x N tables are identical across S7 versions and across reload, or every
difference is a recorded finding. Needs no fixtures, so Interaction, Joint and Cluster are covered. Size S, 1 h.

**S3b result (2026-10-17, DONE).** 8 classes x 19 generics = 152 pairs, four tables (S7 0.2.2 and S7 0.2.2.9000, each
fresh and after unload and reload): **identical in all four; 90 pairs resolved, 62 absent; 0 differences between S7
versions; 0 between fresh and reload.** Checks by generic kind: medfit's own S7 generics (`nie`, `nde`, `te`, `pm`,
`paths`, `decompose`) with `S7::method()`; external S3 generics (`print`, `summary`, `coef`, `vcov`, `nobs`, `confint`,
`logLik`, `AIC`, `BIC`, `anova`, `tidy`, `glance`) with `utils::getS3method(<generic>, "medfit::<Class>")`; the S4
generic `show` with `methods::existsMethod()`. The absent pairs show the real shape (for example `AIC`, `BIC` and `anova`
exist only for SEMFit; the effect generics have no SEMFit or BootstrapResult method; `show` is registered for the five
classes whose print goes through `.onLoad`). Limits: the probe has no planted defect of its own (the mixed X and dot
table shows it can report both states, and it flagged the same 10 absences the smoke test did); a pair absent on both
versions is not examined here (whether SEMFit should have `nie` is a design question).

**Lesson from the first S3b draft.** It called `S7::method()` on base and S4 generics, which errors for anything that is
not an `S7_generic`, so 102 of 136 pairs read "absent" and the diff was 0: a probe that cannot see the thing it
probes agrees with itself. Caught by looking at why `print` on MediationData read absent, and fixed by using the check
that fits each generic kind. Same family as the vacuous Heywood test (T6a): check the count of what was matched, not just
the difference.

## Tasks

| # | Task | Done when | Size |
|---|---|---|---|
| S1 (DONE 2026-10-17, 6397/0) | Run the full suite on `S7@main` in a scratch library (installed medfit, not `load_all()`), triage every failure against the S7 0.2.2 baseline | pass/fail counts quoted; each new failure is a medfit bug, an S7 bug (issue filed upstream) or a test that assumed 0.2.2 | S, 1 h |
| S2 | If S1 is green, add the full-suite run as an optional `--sim` step of the lifecycle gate (skips never count: a missing S7@main is a failed row, as now); if S1 finds failures, fix and add a red test per failure | gate row exists, planted defect exits 1 | S-M |
| S3, S3b (DONE 2026-10-17: smoke test, then the registry probe, identical on both S7 versions) | Probe the not-audited row: unload medfit, reload, and call every `method<-` generic on one object per class under `S7@main` | one transcript, 8 classes, 0 errors | S, 1 h |
| S4 | Check probmed and RMediation against `S7@main` (their suites, medfit installed from `dev`) | counts quoted, or an issue in each repo | S, 1 h each; cross-repo writes need the author's go |
| S5 | Watch trigger: when CRAN's S7 page shows 1.0.0 (or a CRAN mail names medfit), rerun S1 and S3 on the released version within 3 days and decide 0.3.3 versus submitting the current medfit | decision recorded in `.STATUS` | at trigger |
| S6 | Decide the DESCRIPTION floor: `S7 (>= 0.1.0)` is untested below 0.2.2; either test the floor or raise it | floor tested or raised, NEWS note if raised | S |

## Decisions for the author

| # | Decision | Recommended |
|---|---|---|
| E1 | When to run S1 | Before the 0.11.0 release PR: it is an hour, and a red result changes what 0.11.0 says about S7 |
| E2 | How to detect the S7 release | A scheduled weekly check of CRAN's S7 page (a cheap `Monitor`-style poll, not a model loop) |
| E3 | S4 across repos | Run S4 read-only first; open issues rather than editing probmed or RMediation |

## Risks

- A green S7@main run today does not cover S7 changes between now and the release; S5 is the guard, not S1.
- The audit is a grep, not a read of the S7 1.0 source; S1 and S3 are the executable checks.
- If S1 shows a medfit failure that CRAN 0.3.2 shares, D1 reopens (the installed 0.3.2 would break on 1.0.0).
