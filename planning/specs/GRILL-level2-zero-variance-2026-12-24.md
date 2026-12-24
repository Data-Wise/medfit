# Grill: testing whether a level-2 variance is zero

**Date:** 2026-12-24 · **Spec:** [SPEC-level2-zero-variance](SPEC-level2-zero-variance-2026-12-24.md)

| # | Question | Decision | Recommended? | Consequence |
|---|---|---|---|---|
| 1 | A negative level-2 estimate with no user bound | Keep the error, suggest `lower(0)` | yes | No default changes; the S4b decision stands |
| 2 | Which p-value for one variance = 0 | Mixture, in the same PR as the tolerance fix | no (two PRs were recommended) | The fix waits for the statistical review |
| 3 | How the mixture p-value is shown | Replaces the ordinary one, marked valid, reference printed | yes | Half the former value; NEWS must say so |
| 4 | Simulation evidence | One size gate; full run on Hopper (added by the maintainer after the grill) | yes, venue changed | Job files need approval before submission; a small version stays local |
| 5 | Version | 0.26.0, with other work | yes | Released users wait for the next planned release |

**Assumed without asking:** the admissibility rule (R1 to R6), and naming an undefined slope in the existing
no-convergence error. The maintainer can veto either.

**After the grill:** a Codex review (FIX FIRST) replaced the tolerance with an exact rule and limited the mixture to a level-2
outcome that predicts nothing (Y in the 1-1-1 model). No decision above changed; see section 8 of the spec.

**Next:** implement on `feature/level2-zero-variance` after a go from the maintainer.
