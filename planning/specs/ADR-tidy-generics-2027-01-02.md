---
decisions:
  - {id: TG-1, title: "A written conf_int = FALSE leaves the limits out, also for bootstrap results; with nothing written the output stays as it is", status: decided, date: 2026-12-29}
  - {id: TG-2, title: "The change ships with medfit's next release, not one of its own", status: decided, date: 2026-12-29}
  - {id: TG-3, title: "RMediation 1.13.1 or later goes to CRAN before any medfit that exports tidy()", status: decided, date: 2026-12-29}
  - {id: TG-4, title: "An unknown argument of tidy() gives a warning that names it; the result still comes back", status: decided, date: 2026-12-29}
  - {id: TG-5, title: "A written conf_level turns the limits on for every medfit result, unless conf_int = FALSE is also written", status: decided, date: 2026-12-29}
---

# Decision record: `tidy()` and `glance()`

medfit re-exports `tidy()` and `glance()` from the generics package, and `tidy()` uses its interval arguments.
The maintainer made these decisions on 2026-12-29. RMediation is changed separately, so that it uses the same
`tidy()` instead of defining its own.

## Decisions

- **TG-1, `conf_int = FALSE`.** Rejected: the same default for every type of result, which would break code that reads
  the limits of a bootstrap result; and exporting the function with the fault. Accepted cost: the default differs
  between bootstrap results and the other results, and the help says so.
- **TG-2, timing.** `tidy()` of a `BootstrapResult` ignored `conf_level`, so a request for 90% limits gave the stored
  ones without a message. The project normally releases a fix of a silently wrong result at once; the maintainer made
  an exception here. Accepted cost: the fault stays until the next release; `confint(level = )` is right.
- **TG-3, CRAN order.** Once medfit exports the shared `tidy()`, attaching it after an RMediation that defines its own
  makes `tidy()` of a `logLik()` fail. Accepted cost: RMediation's CRAN hold can delay a medfit CRAN release.
- **TG-4, unknown arguments,** such as the typo `conf_levl`. Rejected: an error, which stops scripts; and silence.
- **TG-5, a level without `conf_int = TRUE`.** The recommendation was to leave fits as broom treats them; the
  maintainer decided otherwise. Accepted cost: such calls gain two columns and differ from broom.

## Known limits

- With RMediation 1.13.0 or earlier attached before medfit, `tidy()` of a `logLik()` fails; `RMediation::tidy()` works.
  Attached after medfit, RMediation's `tidy()` masks, and medfit objects fail as they did before.
- A missing argument that a wrapper forwards counts as not written. With `conf_int = TRUE`, a fit then gets 95% limits
  and a bootstrap result its stored ones, without a message; before, a fit stopped with an error.
- `tidy()` of a bootstrap result now matches arguments by position and by shortened name: `tidy(b, 0.9)` binds `type`,
  which is ignored, and `tidy(b, conf = 1)` is an ambiguous-name error of R.
