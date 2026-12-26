# Data of a Sensitivity Plot

**\[experimental\]**

`SensitivityPlotData` holds what one panel of a sensitivity plot shows:
curves and bands, intervals, or a surface, with reference values, points
and text. Draw it with
[`plot()`](https://rdrr.io/r/graphics/plot.default.html) (base graphics)
or
[`ggplot2::autoplot()`](https://ggplot2.tidyverse.org/reference/autoplot.html).
It computes no result: the package that did the analysis supplies every
number. The class may change without a deprecation period.

## Usage

``` r
SensitivityPlotData(
  type,
  curves = NULL,
  bands = NULL,
  intervals = NULL,
  surface = NULL,
  references = NULL,
  points = NULL,
  title = "",
  subtitle = "",
  xlab = "",
  ylab = "",
  zlab = "",
  footer = "",
  notes = character(),
  xlim = numeric(),
  ylim = numeric(),
  zlim = numeric()
)
```

## Arguments

- type:

  Character scalar: `"curve"`, `"interval"` or `"surface"`.

- curves:

  Data frame: `series`, `x`, `y`, and optionally `role` (default
  `"data"`). Rows are joined in order within a series and role. An `NA`
  breaks the line. For types `"curve"` and `"surface"`.

- bands:

  Data frame: `series`, `x`, `lower`, `upper`. For type `"curve"`. A row
  with both ends `NA` splits the band; each piece is drawn in the order
  of `x`.

- intervals:

  Data frame: `label`, `lower`, `upper`, and optionally `series`,
  `lower_closed` and `upper_closed` (default `TRUE`; both are needed
  where `lower` equals `upper`). For type `"interval"`.

- surface:

  `NULL`, or a list with `x` and `y` (increasing, at least two values
  each), `z` (a matrix with one row per `x` and one column per `y`; an
  `NA` cell is gray) and optionally `midpoint`, the center of the color
  scale.

- references:

  Data frame: `axis` (`"x"`, `"y"`, or `"z"` for a surface), `value`,
  `role`, and optionally `label` and `series`. A `"z"` reference is
  drawn as a contour.

- points:

  Data frame: `x`, `y`, `role`, and optionally `label` and `series`. On
  an interval plot, `y` is the position of the row: 1 for the first
  distinct `label`, at the bottom.

- title, subtitle, xlab, ylab, zlab, footer:

  Character scalars, empty by default.

- notes:

  Character vector: one line each, under the plot.

- xlim, ylim, zlim:

  Two increasing numbers, or empty. Empty `xlim` and `ylim` cover
  everything drawn, references included, plus 5% on each side; given
  ones get the usual 4% of base R plots, so a marker on a limit stays
  whole. An empty `zlim` is the range of `z`, symmetric around
  `midpoint` when there is one.

## Value

A SensitivityPlotData S7 object

## Roles

The role sets the line type and marker, so a threshold looks the same in
every package.

|             |                                                            |
|-------------|------------------------------------------------------------|
| `data`      | a result curve (curves only)                               |
| `threshold` | the value the user asked about                             |
| `null`      | the no-effect value: 0, 1, or 0.5 for a probability        |
| `estimate`  | an effect estimated without the sensitivity analysis       |
| `reference` | the result, or the position, under the original assumption |
| `crossing`  | where a curve meets the threshold                          |
| `boundary`  | the edge of the admissible region                          |
| `guide`     | a thin helper level with its value printed on the line     |

The color comes from the series when `series` is set, and from the role
otherwise. A curve whose role is not `data` always takes the color of
its role.

## Kinds of plot

These names are for text and captions. They are not arguments: the data
decide the drawing.

|  |  |  |
|----|----|----|
| Trace plot | `"curve"` | a result as one sensitivity parameter changes |
| Band plot | `"curve"`, `bands` | lower and upper bounds as one parameter changes |
| Range plot | `"interval"` | the values a result can take, one row per case |
| Bounds plot | `"interval"`, two `series` | bounds of each effect, with an interval for each end |
| Contour plot | `"surface"` | a result over two parameters |

## Drawing

`plot(x, ...)` returns `x` invisibly and restores
[`graphics::par()`](https://rdrr.io/r/graphics/par.html). The arguments
`main`, `xlab`, `ylab`, `xlim`, `ylim` and `zlim` replace the stored
values; the rest goes to
[`graphics::plot.default()`](https://rdrr.io/r/graphics/plot.default.html).
`autoplot(x)` returns a ggplot object that you can change; it needs the
ggplot2 package.

Both show a key and, for a surface, a color scale with `zlab`. The key
has one entry per `series`, and one per distinct `label` of the
references and points that are drawn. A missing `label` gives no entry,
and neither does a guide. A second series under the same interval
`label` is a thin whisker behind the bar. A `null` reference always has
a tick on its axis. Add guides to a surface that may be printed in gray:
the two ends of the color scale then look alike.

A guide contour whose value would overlap another one is left out.
[`plot()`](https://rdrr.io/r/graphics/plot.default.html) wraps the notes
to the figure; `autoplot()` wraps them at 60 characters, because the
size of the figure is not known yet.

On a coarse grid, a contour drawn from `z` is only approximate. When you
supply an exact path in `curves`, do not add the `"z"` reference at the
same level as well.

## Examples

``` r
rho <- seq(-0.8, 0.8, by = 0.1)
x <- SensitivityPlotData(
  type = "curve",
  curves = data.frame(series = "indirect effect", x = rho, y = 0.3 - 0.5 * rho),
  references = data.frame(axis = "y", value = 0, role = "null", label = "no effect"),
  points = data.frame(x = c(0, 0.6), y = c(0.3, 0), role = c("reference", "crossing"),
                      label = c("no residual correlation", "effect is zero")),
  xlab = "residual correlation", ylab = "indirect effect",
  footer = "Sensitivity analysis; no sampling uncertainty is shown."
)
x
#> SensitivityPlotData: curve
#>   curves: 1
#>   references: 1
#>   points: 2
plot(x)

```
