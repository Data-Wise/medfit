# SensitivityPlotData: the data of one sensitivity plot, its validator and print method. Drawing: sensitivity-plot.R.
# Spec: planning/specs/SPEC-sensitivity-plot-class-2026-12-25.md.

# The look of each role. `data` takes the color of its series.
.spd_roles <- list(
  data      = list(col = NA_character_, lty = 1, lwd = 2, pch = 19),
  threshold = list(col = "firebrick", lty = 2, lwd = 2, pch = 17),
  null      = list(col = "black", lty = 3, lwd = 2.5, pch = 4),
  estimate  = list(col = "black", lty = 4, lwd = 1.2, pch = 18),
  reference = list(col = "black", lty = 1, lwd = 1, pch = 23),
  crossing  = list(col = "firebrick", lty = 1, lwd = 1, pch = 19),
  boundary  = list(col = "gray25", lty = 6, lwd = 1.2, pch = 15),
  guide     = list(col = "gray35", lty = 1, lwd = 0.6, pch = 20)
)

# Columns of each table, in order: the type, and the default of an optional column (absent = required).
.spd_columns <- list(
  curves = list(series = "", x = 0, y = 0, role = ""),
  bands = list(series = "", x = 0, lower = 0, upper = 0),
  intervals = list(label = "", series = "", lower = 0, upper = 0, lower_closed = NA, upper_closed = NA),
  references = list(axis = "", value = 0, label = "", role = "", series = ""),
  points = list(x = 0, y = 0, label = "", role = "", series = "")
)
.spd_defaults <- list(
  curves = list(role = "data"),
  bands = list(),
  intervals = list(series = NA_character_, lower_closed = TRUE, upper_closed = TRUE),
  references = list(label = NA_character_, series = NA_character_),
  points = list(label = NA_character_, series = NA_character_)
)

# Fill a table the caller gave: empty when NULL, optional columns added, factors and all-NA columns converted, columns
# in order. A wrong table is returned as it is, for the validator to name the problem.
.spd_fill <- function(table, name) {
  cols <- .spd_columns[[name]]
  if (is.null(table)) return(as.data.frame(lapply(cols, `[`, 0L)))
  if (!is.data.frame(table)) return(table)
  table <- as.data.frame(table)
  def <- .spd_defaults[[name]]
  for (n in setdiff(names(def), names(table))) table[[n]] <- rep(def[[n]], nrow(table))
  for (n in intersect(names(cols), names(table))) {
    v <- table[[n]]
    if (is.factor(v)) v <- as.character(v)
    all_missing <- is.logical(v) && !is.logical(cols[[n]]) && all(is.na(v))
    if (is.integer(v) || all_missing) storage.mode(v) <- typeof(cols[[n]])
    table[[n]] <- v
  }
  if (setequal(names(table), names(cols))) table <- table[names(cols)]
  rownames(table) <- NULL
  table
}

# The first problem with a table, or NULL.
.spd_table_problem <- function(d, name) {
  cols <- .spd_columns[[name]]
  say <- function(...) paste0("@", name, " ", ...)
  miss <- setdiff(names(cols), names(d))
  if (length(miss)) return(say("needs the column `", miss[1L], "`"))
  extra <- setdiff(names(d), names(cols))
  if (length(extra)) return(say("has an unknown column `", extra[1L], "`"))
  for (n in names(cols)) {
    if (typeof(d[[n]]) != typeof(cols[[n]]) || is.object(d[[n]])) {
      return(say("column `", n, "` must be ", typeof(cols[[n]])))
    }
    if (is.double(d[[n]]) && any(is.infinite(d[[n]]))) return(say("column `", n, "` has infinite values"))
  }
  if ("series" %in% names(cols) && any(d$series == "", na.rm = TRUE)) {
    return(say("column `series` must not hold an empty string"))
  }
  if (name %in% c("curves", "references", "points")) {
    ok <- if (name == "curves") names(.spd_roles) else setdiff(names(.spd_roles), "data")
    if (!all(d$role %in% ok)) return(say("column `role` must be one of: ", toString(ok)))
  }
  if (name %in% c("bands", "intervals")) {
    if (any(is.na(d$lower) != is.na(d$upper))) {
      return(say("needs both `lower` and `upper`, or both missing, in every row"))
    }
    if (any(d$lower > d$upper, na.rm = TRUE)) return(say("needs `lower <= upper` in every row"))
  }
  if (name == "intervals" && any(d$lower == d$upper & !(d$lower_closed & d$upper_closed), na.rm = TRUE)) {
    return(say("has a row where `lower` equals `upper` with an open end; ",
               "an interval of one point needs both ends closed"))
  }
  need <- list(bands = c("series", "x"), curves = "series", intervals = c("label", "lower_closed", "upper_closed"),
               points = c("x", "y"), references = "value")[[name]]
  for (n in need) if (anyNA(d[[n]])) return(say("column `", n, "` must be finite, with no missing value"))
  NULL
}

.spd_surface_problem <- function(s) {
  extra <- setdiff(names(s), c("x", "y", "z", "midpoint"))
  if (length(extra)) return(paste0("@surface has an unknown element `", extra[1L], "`"))
  for (n in c("x", "y")) {
    v <- s[[n]]
    if (!is.numeric(v) || length(v) < 2L || !all(is.finite(v))) {
      return(paste0("@surface needs at least two values in `", n, "`, all finite"))
    }
    if (any(diff(v) <= 0)) return(paste0("@surface needs strictly increasing `", n, "`"))
  }
  if (!is.matrix(s$z) || !is.numeric(s$z)) return("@surface needs a numeric matrix `z`")
  if (!identical(dim(s$z), c(length(s$x), length(s$y)))) {
    return(sprintf("@surface needs a %d x %d matrix `z`: one row per `x`, one column per `y`",
                   length(s$x), length(s$y)))
  }
  if (any(is.infinite(s$z))) return("@surface has infinite values in `z`")
  if (!is.null(s$midpoint) && !(is.numeric(s$midpoint) && length(s$midpoint) == 1L && is.finite(s$midpoint))) {
    return("@surface needs one finite number or NULL as `midpoint`")
  }
  NULL
}

.spd_limits_problem <- function(v, name) {
  ok <- is.numeric(v) && (length(v) == 0L || (length(v) == 2L && all(is.finite(v)) && v[1L] < v[2L]))
  if (ok) NULL else paste0("@", name, " must be empty or two increasing finite numbers")
}

# Which tables and reference axes belong to which type.
.spd_type_problem <- function(self) {
  if (self@type == "curve" && !nrow(self@curves) && !nrow(self@bands)) {
    return("type \"curve\" needs rows in @curves or @bands")
  }
  if (self@type == "interval" && !nrow(self@intervals)) return("type \"interval\" needs rows in @intervals")
  if (self@type == "surface" && is.null(self@surface)) return("type \"surface\" needs a @surface")
  if (self@type != "interval" && nrow(self@intervals)) return("@intervals belong to type \"interval\" only")
  if (self@type != "curve" && nrow(self@bands)) return("@bands belong to type \"curve\" only")
  if (self@type == "interval" && nrow(self@curves)) return("@curves belong to types \"curve\" and \"surface\"")
  if (self@type != "surface" && !is.null(self@surface)) return("@surface belongs to type \"surface\" only")
  axes <- list(curve = c("x", "y"), interval = "x", surface = c("x", "y", "z"))[[self@type]]
  if ("z" %in% setdiff(self@references$axis, axes)) return("@references on axis \"z\" need a surface")
  if (!all(self@references$axis %in% axes)) {
    ok <- paste0("\"", axes, "\"", collapse = " or ")
    return(paste0("@references need axis ", ok, " for type \"", self@type, "\""))
  }
  NULL
}

#' Data of a Sensitivity Plot
#'
#' @description
#' `r lifecycle::badge("experimental")`
#'
#' `SensitivityPlotData` holds what one panel of a sensitivity plot shows: curves and bands, intervals, or a surface,
#' with reference values, points and text. Draw it with `plot()` (base graphics) or [ggplot2::autoplot()]. It computes
#' no result: the package that did the analysis supplies every number. The class may change without a deprecation
#' period.
#'
#' @param type Character scalar: `"curve"`, `"interval"` or `"surface"`.
#' @param curves Data frame: `series`, `x`, `y`, and optionally `role` (default `"data"`). Rows are joined in order
#'   within a series and role. An `NA` breaks the line. For types `"curve"` and `"surface"`.
#' @param bands Data frame: `series`, `x`, `lower`, `upper`. For type `"curve"`. A row with both ends `NA` splits the
#'   band; each piece is drawn in the order of `x`.
#' @param intervals Data frame: `label`, `lower`, `upper`, and optionally `series`, `lower_closed` and `upper_closed`
#'   (default `TRUE`; both are needed where `lower` equals `upper`). For type `"interval"`.
#' @param surface `NULL`, or a list with `x` and `y` (increasing, at least two values each), `z` (a matrix with one
#'   row per `x` and one column per `y`; an `NA` cell is gray) and optionally `midpoint`, the center of the color
#'   scale.
#' @param references Data frame: `axis` (`"x"`, `"y"`, or `"z"` for a surface), `value`, `role`, and optionally
#'   `label` and `series`. A `"z"` reference is drawn as a contour.
#' @param points Data frame: `x`, `y`, `role`, and optionally `label` and `series`. On an interval plot, `y` is the
#'   position of the row: 1 for the first distinct `label`, at the bottom.
#' @param title,subtitle,xlab,ylab,zlab,footer Character scalars, empty by default.
#' @param notes Character vector: one line each, under the plot.
#' @param xlim,ylim,zlim Two increasing numbers, or empty. Empty `xlim` and `ylim` cover everything drawn, references
#'   included, plus 5% on each side; given ones get the usual 4% of base R plots, so a marker on a limit stays whole. An
#'   empty `zlim` is the range of `z`, symmetric around `midpoint` when there is one.
#'
#' @return A SensitivityPlotData S7 object
#'
#' @section Roles:
#' The role sets the line type and marker, so a threshold looks the same in every package.
#'
#' \tabular{ll}{
#'   `data` \tab a result curve (curves only) \cr
#'   `threshold` \tab the value the user asked about \cr
#'   `null` \tab the no-effect value: 0, 1, or 0.5 for a probability \cr
#'   `estimate` \tab an effect estimated without the sensitivity analysis \cr
#'   `reference` \tab the result, or the position, under the original assumption \cr
#'   `crossing` \tab where a curve meets the threshold \cr
#'   `boundary` \tab the edge of the admissible region \cr
#'   `guide` \tab a thin helper level with its value printed on the line
#' }
#'
#' The color comes from the series when `series` is set, and from the role otherwise. A curve whose role is not `data`
#' always takes the color of its role.
#'
#' @section Kinds of plot:
#' These names are for text and captions. They are not arguments: the data decide the drawing.
#'
#' \tabular{lll}{
#'   Trace plot \tab `"curve"` \tab a result as one sensitivity parameter changes \cr
#'   Band plot \tab `"curve"`, `bands` \tab lower and upper bounds as one parameter changes \cr
#'   Range plot \tab `"interval"` \tab the values a result can take, one row per case \cr
#'   Bounds plot \tab `"interval"`, two `series` \tab bounds of each effect, with an interval for each end \cr
#'   Contour plot \tab `"surface"` \tab a result over two parameters
#' }
#'
#' @section Drawing:
#' `plot(x, ...)` returns `x` invisibly and restores [graphics::par()]. The arguments `main`, `xlab`, `ylab`, `xlim`,
#' `ylim` and `zlim` replace the stored values; the rest goes to [graphics::plot.default()]. `autoplot(x)` returns a
#' ggplot object that you can change; it needs the ggplot2 package.
#'
#' Both show a key and, for a surface, a color scale with `zlab`. The key has one entry per `series`, and one per
#' distinct `label` of the references and points that are drawn. A missing `label` gives no entry, and neither does a
#' guide. A second series under the same interval `label` is a thin whisker behind the bar. A `null` reference always
#' has a tick on its axis. Add guides to a surface that may be printed in gray: the two ends of the color scale then
#' look alike.
#'
#' A guide contour whose value would overlap another one is left out. `plot()` wraps the notes to the figure;
#' `autoplot()` wraps them at 60 characters, because the size of the figure is not known yet.
#'
#' On a coarse grid, a contour drawn from `z` is only approximate. When you supply an exact path in `curves`, do not
#' add the `"z"` reference at the same level as well.
#'
#' @examples
#' rho <- seq(-0.8, 0.8, by = 0.1)
#' x <- SensitivityPlotData(
#'   type = "curve",
#'   curves = data.frame(series = "indirect effect", x = rho, y = 0.3 - 0.5 * rho),
#'   references = data.frame(axis = "y", value = 0, role = "null", label = "no effect"),
#'   points = data.frame(x = c(0, 0.6), y = c(0.3, 0), role = c("reference", "crossing"),
#'                       label = c("no residual correlation", "effect is zero")),
#'   xlab = "residual correlation", ylab = "indirect effect",
#'   footer = "Sensitivity analysis; no sampling uncertainty is shown."
#' )
#' x
#' plot(x)
#'
#' @export
SensitivityPlotData <- S7::new_class(
  "SensitivityPlotData",
  package = "medfit",
  properties = list(
    type = S7::class_character,
    curves = S7::class_data.frame,
    bands = S7::class_data.frame,
    intervals = S7::class_data.frame,
    surface = NULL | S7::class_list,
    references = S7::class_data.frame,
    points = S7::class_data.frame,
    title = S7::class_character,
    subtitle = S7::class_character,
    xlab = S7::class_character,
    ylab = S7::class_character,
    zlab = S7::class_character,
    footer = S7::class_character,
    notes = S7::class_character,
    xlim = S7::class_numeric,
    ylim = S7::class_numeric,
    zlim = S7::class_numeric
  ),
  constructor = function(type, curves = NULL, bands = NULL, intervals = NULL, surface = NULL, references = NULL,
                         points = NULL, title = "", subtitle = "", xlab = "", ylab = "", zlab = "", footer = "",
                         notes = character(), xlim = numeric(), ylim = numeric(), zlim = numeric()) {
    S7::new_object(
      S7::S7_object(), type = type, curves = .spd_fill(curves, "curves"), bands = .spd_fill(bands, "bands"),
      intervals = .spd_fill(intervals, "intervals"), surface = surface,
      references = .spd_fill(references, "references"),
      points = .spd_fill(points, "points"), title = title, subtitle = subtitle, xlab = xlab, ylab = ylab, zlab = zlab,
      footer = footer, notes = notes, xlim = xlim, ylim = ylim, zlim = zlim
    )
  },
  validator = function(self) {
    if (length(self@type) != 1L || !self@type %in% c("curve", "interval", "surface")) {
      return("@type must be \"curve\", \"interval\" or \"surface\"")
    }
    for (n in names(.spd_columns)) {
      bad <- .spd_table_problem(S7::prop(self, n), n)
      if (!is.null(bad)) return(bad)
    }
    if (!is.null(self@surface)) {
      bad <- .spd_surface_problem(self@surface)
      if (!is.null(bad)) return(bad)
    }
    for (n in c("title", "subtitle", "xlab", "ylab", "zlab", "footer")) {
      v <- S7::prop(self, n)
      if (length(v) != 1L || is.na(v)) return(paste0("@", n, " must be one string"))
    }
    if (anyNA(self@notes)) return("@notes must not be missing")
    for (n in c("xlim", "ylim", "zlim")) {
      bad <- .spd_limits_problem(S7::prop(self, n), n)
      if (!is.null(bad)) return(bad)
    }
    .spd_type_problem(self)
  }
)

#' @noRd
S7::method(print, SensitivityPlotData) <- function(x, ...) {
  cat("SensitivityPlotData: ", x@type, if (nzchar(x@title)) paste0(" (", x@title, ")"), "\n", sep = "")
  n <- c(curves = nrow(unique(x@curves[c("series", "role")])), bands = length(unique(x@bands$series)),
         intervals = nrow(x@intervals), references = nrow(x@references), points = nrow(x@points))
  if (!is.null(x@surface)) cat("  surface: ", nrow(x@surface$z), " x ", ncol(x@surface$z), "\n", sep = "")
  for (k in names(n)[n > 0L]) cat("  ", k, ": ", n[[k]], "\n", sep = "")
  for (v in x@notes) cat("  Note: ", v, "\n", sep = "")
  invisible(x)
}
