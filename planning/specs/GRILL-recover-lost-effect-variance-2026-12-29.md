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

## Open questions

- D2, the place of the factor and its check: technical, recommended answer in the spec.
- probmed answered on the proposed interface on 2026-12-29: it fits, with conditions (spec, section 4.5).
- When the code may start.
