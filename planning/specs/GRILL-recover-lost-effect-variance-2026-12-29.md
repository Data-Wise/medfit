# GRILL: recover lost effect variances (2026-12-29)

Target: [SPEC-recover-lost-effect-variance-2026-12-29.md](SPEC-recover-lost-effect-variance-2026-12-29.md). Answers are the maintainer's.
They approve design choices, not the start of the code.

| # | Question | Decision | Recommended was |
|---|---|---|---|
| 1 | Is it worth building, and how much? | Step 1 and step 2: standard errors and draws with a product, then draws of the other `lm`/`glm` classes, binary models included (settles D1, D5) | step 1 only |
| 2 | Tell the user when a value was recovered? | No message; a record on the object | the same |
| 3 | Fits whose NDE estimate itself is wrong, without a message | A classed warning, as a small task before step 1 | the same |
| 4 | Which seeded intervals may change? | Fits flagged today and those with a smallest eigenvalue below 1e-13 | the same |
| 5 | Who owns the method? | medfit, exported after step 2; RMediation first, probmed 0.11.0 does not wait | the same |
| 6 | Build order, now that `poly(day, 2)` is known to avoid the problem | The warning and the `poly()` advice first, in their own release; then step 1, then step 2 | the same |
| 7 | Where is the factor stored? | A new public property | a property marked internal |
| 8 | How firm is the promise? | Experimental until RMediation has used it; the help page points to the check | the same |
| 9 | The function that makes the check comes after step 2, the public property in step 1: which moves? | Neither; the help page of step 1 tells readers how to check for edits themselves | export the function with step 1 |
| 10 | Where are the scripts kept? | All in `planning/` | a selection |
| 11 | Where can the plan end? | After the check is built, and before release B | the same |
| 12 | Decision 1: what does release A contain, now that the warning would almost never fire? | The `poly()` advice only; the warning is dropped, the check stays for release B | the same |

## Open questions

- probmed answered on the proposed interface on 2026-12-29: it fits, with conditions (spec, section 4.5).
- Decision 2: whether RMediation or a user still wants the recovered values. Release B starts only on a yes.
- Row 12 is done: the `poly()` advice is on `dev` (#856).
