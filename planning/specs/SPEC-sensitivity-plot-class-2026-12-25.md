# SPEC: a plot-data class for sensitivity results

**Date:** 2026-12-25 | **Status:** proposed, after two adversarial reviews (section 8); no code
until the maintainer approves it.
**Read at:** probmed `ea2a3f1`, RMediation `f8e1c85` (1.11.3), medrobust `3497716` (0.4.4).
**Decided:** it lives in medfit; plot data only; `plot()` and `autoplot()` from the start, ggplot2 in Suggests; probmed
0.8.0 does not wait. **Not authorized:** a release, or a change in another package.

## 1. Objective

Three packages draw the same kinds of sensitivity plot with separate code. One medfit class holds what such a plot
shows, checks it, and draws it. The package that did the analysis computes every number. The class computes none and
has no field for a sensitivity parameter: a name such as `rho_m` appears only as axis text.

## 2. What the plots need

| Need | probmed trace | probmed range | probmed contour | RMediation heat, region | medrobust `sensitivity_plot()` | medrobust `plot()` |
|---|---|---|---|---|---|---|
| Curves | 1 or 2 | | level-set path | boundary path (region) | band edges | |
| Bands | | | | | NIE, NDE | |
| Intervals | | 2 or 3, open or closed ends | | | | bounds, and a CI for each end |
| Surface | | | yes | yes, with `NA` cells | | |
| Reference values | threshold, neutral | threshold, neutral, reference | threshold, neutral, thin labeled guide levels | 0 | null; naive NIE and NDE (coded, not drawn today) | null |
| Points | crossings, reference | | reference | | | naive |
| Text | title, subtitle, notes, footer | same | same | title | title | title, subtitle |

medrobust's heatmap and contour types are empty placeholders today; the surface type would cover them. Its naive lines are
missing because `sensitivity_plot()` reads `naive_estimates$NIE` while the stored name is `nie`; that is medrobust's bug.

## 3. Design

**`SensitivityPlotData`**, an exported S7 class marked experimental. One object is one panel.

| Property | Content |
|---|---|
| `type` | `"curve"`, `"interval"` or `"surface"` |
| `curves` | data frame `series`, `x`, `y`, `role`; rows are joined in order, and an `NA` breaks the line |
| `bands` | data frame `series`, `x`, `lower`, `upper` |
| `intervals` | data frame `label`, `series`, `lower`, `upper`, `lower_closed`, `upper_closed` |
| `surface` | `NULL`, or a list `x`, `y`, `z` (matrix, `NA` allowed), `midpoint` (a number or `NULL`) |
| `references` | data frame `axis` (`"x"`, `"y"`, `"z"`), `value`, `label`, `role`, `series` |
| `points` | data frame `x`, `y`, `label`, `role`, `series` |
| `title`, `subtitle`, `xlab`, `ylab`, `zlab`, `footer` | one string each; `notes` is a character vector |
| `xlim`, `ylim`, `zlim` | two numbers, or empty (rules below) |

- **Role and series.** The role sets the line type and marker; the series sets the color, shared by every table. Roles are a
  fixed set: `data` (curves only, the default), `threshold`, `neutral`, `null`, `estimate`, `crossing`, `boundary` and `guide`
  (thin, with its value printed). In `references` and `points`, `series` may be `NA`: the item belongs to the whole panel and
  takes the color of its role. A curve with a role other than `data` also takes the color of its role. Colors and line
  types are not stored, so a threshold looks the same in every package.
- **Intervals** are drawn along the x axis, one row per distinct `label`, in order of first appearance, the first at the
  bottom. A second `series` under the same label is drawn thinner: this holds medrobust's CI for each end. A point on an
  interval plot uses that row position as `y`, not the row number of the table. Both ends may be `NA` together: the label
  stays and no segment is drawn (medrobust's infeasible result).
- **Surface.** A `"z"` reference is drawn as a contour at that value. A path computed elsewhere goes in `curves`: probmed's
  exact level set with role `threshold`, RMediation's admissible boundary with role `boundary`. Cells reach halfway to their
  neighbors in both methods, so an uneven grid has no gaps. If every `z` is `NA`, both methods draw the frame and the notes.
- **Empty limits** cover the tables, the points and every reference on that axis, by one rule in both methods, so a
  null line is never cut off. An empty `zlim` is the range of `z`, made symmetric around `midpoint` when there is one.
- **Validator:** required columns and types; `lower <= upper`; interval ends finite, or both `NA`; finite references; `x` and `y` of a surface strictly
  increasing and matching `dim(z)`; each type has its main table filled; a `"z"` reference needs a surface. Errors name the property.
- **Methods:** `print()` gives the type, counts and notes. `plot()` uses base graphics, restores `par()` and returns the
  object invisibly. `autoplot()` returns a ggplot object that the user can change. Both show the notes and footer. `...` in
  `plot()` goes to the frame call and overrides stored text and limits, as in `plot(x, main = "")`.
- **Registration:** `autoplot()` through `S7::new_external_generic("ggplot2", "autoplot", "object")`. A throwaway package
  confirmed it works with ggplot2 loaded before or after. New Imports: `graphics`, `grDevices` (both ship with R).

## 4. How each package would use it

Each package keeps its own `plot()` and builds the object inside it; an accessor that returns the object is that
package's choice.

- **probmed:** `.pps_plot_spec()` returns the class and `.pps_draw()` goes away. It imports medfit, so it raises the
  minimum version. That keeps probmed off CRAN until CRAN has a medfit with the class. It is not on CRAN today, so nothing breaks,
  but this is the main cost of placing the class in medfit.
- **RMediation:** it is on CRAN with medfit in Suggests. CRAN has medfit 0.21.3, without the class. Moving would also make a
  plot that needs no other package depend on medfit. It should wait for a CRAN release of medfit.
- **medrobust:** it does not depend on medfit now, so moving means a new dependency. Its own decision.

Only probmed is a sure user. The two others shape the fields so that the class need not change when they arrive.

## 5. Out of scope

Several panels in one object (medrobust's falsification and power plots: use one object per panel); histograms and
densities, which show sampling and not sensitivity; interactive plots; log axes; computing crossings or level sets; keeping
each model's design or residuals in an extract, which probmed also asked for and which needs its own issue.

## 6. Tests

1. Rebuild the plot types of section 2 as objects from fixed numbers, and draw each with both methods. Include two naive
   lines in one panel, a null outside the bands, an uneven grid, an all-`NA` surface and an `NA` interval.
2. Compare what `autoplot()` draws with the tables: `ggplot2::layer_data()` for lines, bands and intervals, the
   layer's input data for a surface, and the plot labels for title, axes, notes and footer. For `plot()`, check the calls it makes, not pixels.
3. Planted defects the tests must catch: swapped `lower` and `upper`, a transposed surface (tested on
   a square, asymmetric `z`, which passes the dimension check), an open end drawn closed, a
   reference on the wrong axis, a dropped note.
4. Without ggplot2, the package loads, `plot()` works and the `autoplot()` tests skip.
5. Affected tests during review, then tier 2 once (a new class); no simulation gates, because no estimate changes.

## 7. Decisions for the maintainer

1. **Name:** `SensitivityPlotData` (recommended; it follows `MediationData`).
2. **Experimental:** yes (recommended), until probmed has shipped a release that uses it.
3. **Release:** the next medfit minor release, with no date promised to probmed (recommended).

Size: one new R file for the class and methods, one test file, a help page, a NEWS entry and the class lists in the docs. One PR.

## 8. Review

Two reviewers, 2026-12-25. One rebuilt the plots of section 2 with a throwaway class; the other checked S7, ggplot2, CRAN and
the tests. All findings were accepted. They added `role` to `curves`, `series` to `references` and `points`, `zlim`, the
`boundary` and `guide` roles, the rules for limits, uneven grids, empty surfaces and `NA` intervals, the text and surface
checks in section 6, and the CRAN cost for probmed.
