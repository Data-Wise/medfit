# SPEC: a plot-data class for sensitivity results

**Date:** 2026-12-25 | **Status:** approved by the maintainer and implemented 2026-12-25, after two rounds
of adversarial review (section 8) and one of the code (section 9).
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
| Reference values (roles) | threshold, null | threshold, null, reference | null, guide levels; the threshold is the exact curve | null | null; estimates of NIE and NDE (coded, not drawn today) | null |
| Points (roles) | crossing, reference | | reference | | | estimate |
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

- **Roles** are a fixed set. The role sets the line type and marker.

  | Role | Meaning |
  |---|---|
  | `data` | a result curve; the default for curves, and not allowed elsewhere |
  | `threshold` | the value the user asked about |
  | `null` | the no-effect value: 0, 1, or 0.5 for a probability |
  | `estimate` | an effect estimated without the sensitivity analysis, such as a naive estimate |
  | `reference` | the result, or the position, under the original assumption, such as independence |
  | `crossing` | where a curve meets the threshold |
  | `boundary` | the edge of the admissible region |
  | `guide` | a thin helper level with its value printed on the line |

- **Color** comes from the series, shared by every table, when `series` is set. It comes from the role when `series` is `NA` (allowed
  in `references` and `points`) and for every curve whose role is not `data`. Colors and line types are not stored, so a
  threshold looks the same in every package.
- **Key.** Both methods show a key outside the data region: one entry per distinct `series`, and one per distinct `label` of
  the references and points that are drawn. `label` is the key text; `NA` means no entry, and a guide never has one. A band is shown as a
  filled area. For a surface, both methods also show the color scale, with `zlab` as its title.
- **Intervals** are drawn along the x axis, one row per distinct `label`, in order of first appearance, the first at the
  bottom. A second `series` under the same label is a thin whisker behind the bar: this holds medrobust's CI for each end. Ranges that can end close
  together need separate labels, because markers on one row hide each other. A point on an interval plot uses the
  row position as `y`, not the row number of the table.
- **Missing values.** Both ends of an interval may be `NA` together: the label stays and no segment is drawn (medrobust's
  infeasible result). Both ends of a band row may be `NA` together: the band is split into separate pieces there. One `NA`
  end is an error in both tables.
- **Surface.** A `"z"` reference is drawn as a contour at that value. A path computed elsewhere goes in `curves`: probmed's
  exact level set with role `threshold`, RMediation's admissible boundary with role `boundary`. A package that gives an exact
  path does not also give the `"z"` reference at that level: on a coarse grid the two lines differ. Cells reach halfway to
  their neighbors in both methods, so an uneven grid has no gaps. A cell without
  a value is gray, with the key entry "no value", because white is the neutral color. If every `z` is `NA`, both methods draw the frame and the notes.
- **Empty limits.** `xlim` and `ylim` cover the tables, the points, the references on that axis and the full cells of a surface,
  plus 5% on each side, and never have zero width. Given limits get 4%, as in base R, so a marker on a limit stays whole. `zlim` is the range of `z` and ignores references; with a `midpoint` it is
  symmetric around it. If all `z` are equal it gets a small fixed width. A package that needs another floor sets `zlim`, as
  probmed must. One helper computes the limits for both methods.
- **Validator:** required columns and types; `lower <= upper`; interval and band ends finite, or both `NA`; finite references; `x` and `y` of a surface strictly
  increasing, at least two values each, and matching `dim(z)`; each type has its main table filled; a `"z"` reference needs a surface;
  bands need type `"curve"`. An empty table has zero rows, and its columns are filled in by the constructor. Errors name the property.
- **Methods:** `print()` gives the type, counts and notes. `plot()` uses base graphics, restores `par()` and returns the
  object invisibly. `autoplot()` returns a ggplot object that the user can change. Both show the footer and the notes, one
  line per note, wrapped to the figure in `plot()` and at 60 characters in `autoplot()`, which does not know its size. In `plot()`, `main`, `xlab`, `ylab`, `xlim`, `ylim` and `zlim` given in `...` replace the stored
  values before anything is drawn; the rest goes to the frame call.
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
  It also accepts a grid with one value on an axis, which the class refuses; for that case it keeps its own drawing.
- **medrobust:** it does not depend on medfit now, so moving means a new dependency. Its own decision.

Only probmed is a sure user. The two others shape the fields so that the class need not change when they arrive.

## 5. Out of scope

Several panels in one object (medrobust's falsification and power plots: use one object per panel); histograms and
densities, which show sampling and not sensitivity; interactive plots; log axes; computing crossings or level sets; keeping
each model's design or residuals in an extract, which probmed also asked for and which needs its own issue.

## 6. Tests

1. Rebuild the plot types of section 2 as objects from fixed numbers, and draw each with both methods. Include two naive
   lines in one panel, a null outside the bands, an uneven grid, an all-`NA` surface, a constant
   surface, an `NA` interval, a band with a gap, and `zlim` in `...`.
2. Compare what `autoplot()` draws with the tables: `ggplot2::layer_data()` for lines, bands and intervals, the
   drawn positions matched with the fill order for a surface, and the plot labels and key entries for all text. For `plot()`, check the calls it makes, not pixels.
3. Planted defects the tests must catch: swapped `lower` and `upper`, a transposed surface (on a square, asymmetric `z`,
   planted once in the table and once in the mapping), an open end drawn closed, a
   reference on the wrong axis, a dropped note, a swapped key entry.
4. Without ggplot2, the package loads, `plot()` works and the `autoplot()` tests skip.
5. Affected tests during review, then tier 2 once (a new class); no simulation gates, because no estimate changes.

## 7. Decisions, approved 2026-12-25

1. **Name:** `SensitivityPlotData` (recommended; it follows `MediationData`).
2. **Experimental:** yes (recommended), until probmed has shipped a release that uses it.
3. **Release:** the next medfit minor release, with no date promised to probmed (recommended).

Size: one new R file for the class and methods, one test file, a help page, a NEWS entry and the class lists in the docs. One PR.

## 8. Review

Two rounds with two reviewers each, 2026-12-25; every finding was accepted.

1. One reviewer rebuilt the plots of section 2 with a throwaway class; the other checked S7, ggplot2, CRAN and the tests. This
   added `role` to `curves`, `series` to `references` and `points`, `zlim`, two roles, the rules for uneven grids and empty
   surfaces, and the CRAN cost for probmed.
2. One reviewer built the revised text word for word and looked at the plots; the other attacked the rules. This added the
   key, the `reference` role and the role definitions, `NA` in bands, the full-cell limits, the `zlim` rules and the ban on
   drawing one threshold twice. `neutral` was merged into `null`. No finding needed another property.

## 9. Review of the code

Two reviewers, 2026-12-25: one redrew real probmed and RMediation plots and medrobust-style ones, the other tried odd input. All
findings were fixed. They changed four rules: given limits get a 4% margin; an empty string is not a `series`; the neutral color
stays at `midpoint` for any `zlim`; and guide values that would overlap are left out. `plot()` also keeps at least about 40% of the width for the
panel, wraps and shrinks the key, labels and titles to fit, and stops with a clear message when the notes need more height.

## 10. Review of the plots

Two reviewers, 2026-12-25 (Claude, and Gemini through agy), judged 24 pictures without seeing each other's findings. Both asked for a
color scale in `plot()`, which the first version left out, and for lines that stay readable on a surface. Added: the color scale, gray for
cells without a value, a white edge under lines on a surface, a solid `reference` line, a black `boundary`, filled bands in the key. A guide
whose value does not fit is not drawn. Not changed: the tick labels that R leaves out on very small devices, and long titles in `autoplot()` on small figures.

**Names.** Both said yes, in the documentation only. The help page names the trace, band, range, bounds and contour plot. There is no
argument for them, because the data decide the drawing, and the title of a picture stays with the package that draws it.

## 11. Review of the usefulness

The same two reviewers judged whether a reader gets the answer in ten seconds. Trace does; bounds did not. Changed in the class, on
the maintainer's word: whiskers without dots behind the bar of a bounds plot; `null` is the strongest reference line and `boundary` a thin one; the no-effect value and
the midpoint always have a tick; base plots have horizontal numbers and light grid lines; the color scale has 256 steps.

Both reviewers advised keeping `plot()` and `autoplot()`: no weakness came from the engine. Left to the package that supplies the data: the
printed tipping point, plain labels, the starting point of a surface, benchmark points, and a narrower `zlim` when one corner stretches the scale.
