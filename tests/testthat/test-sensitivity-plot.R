# SensitivityPlotData: the class, its validator, and what plot() and autoplot() draw.
# plot() is checked through the calls it leaves on the graphics device, not through pixels.

roles <- c("threshold", "null", "estimate", "reference", "crossing", "boundary", "guide")

# Whole arguments are replaced: utils::modifyList() would merge two data frames column by column.
spd_new <- function(args, ...) {
  new <- list(...)
  args[names(new)] <- new
  do.call(SensitivityPlotData, args)
}

spd_curve <- function(...) {
  args <- list(
    type = "curve",
    curves = data.frame(series = rep(c("one", "two"), each = 5), x = rep(-2:2 / 2, 2),
                        y = c(0.40, 0.50, 0.60, 0.65, 0.66, 0.70, 0.66, 0.60, 0.52, 0.45)),
    references = data.frame(axis = "y", value = c(0.55, 0.5), role = c("threshold", "null"),
                            label = c("level 0.550", "no effect 0.5")),
    points = data.frame(x = c(-0.25, 0), y = c(0.55, 0.6), role = c("crossing", "reference"),
                        label = c("crossing", "independence")),
    title = "Trace", subtitle = "Held: A5", xlab = "correlation", ylab = "P",
    footer = "No sampling uncertainty.", notes = c("First note.", "Second note.")
  )
  spd_new(args, ...)
}

spd_interval <- function(...) {
  args <- list(
    type = "interval",
    intervals = data.frame(label = c("attainable", "evaluated", "class A"), series = NA,
                           lower = c(0.2, 0.3, 0.1), upper = c(0.8, 0.7, 0.9),
                           lower_closed = c(FALSE, TRUE, FALSE), upper_closed = c(TRUE, TRUE, FALSE)),
    references = data.frame(axis = "x", value = c(0.55, 0.6), role = c("threshold", "reference"),
                            label = c("level", "independence")),
    xlab = "P"
  )
  spd_new(args, ...)
}

# An uneven, square, asymmetric grid: a transposed z passes the dimension check.
spd_z <- matrix(c(0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, NA), 3, 3)
spd_surface <- function(z = spd_z, midpoint = 0.5, ...) {
  args <- list(
    type = "surface",
    surface = list(x = c(0, 0.1, 1), y = c(-1, 0, 3), z = z, midpoint = midpoint),
    references = data.frame(axis = "z", value = c(0.5, 0.35), role = c("null", "guide"), label = c("no effect", NA)),
    xlab = "r1", ylab = "r2", zlab = "effect"
  )
  spd_new(args, ...)
}

# The calls plot() makes: a list of list(name, args), in order.
drawn <- function(x, ...) {
  grDevices::pdf(NULL)
  on.exit(grDevices::dev.off())
  grDevices::dev.control("enable")
  plot(x, ...)
  lapply(grDevices::recordPlot()[[1L]], function(el) {
    a <- as.list(el[[2L]])
    list(name = sub("^C_", "", a[[1L]]$name), args = a[-1L])
  })
}
calls_to <- function(d, name) lapply(Filter(function(e) identical(e$name, name), d), `[[`, "args")
drawn_text <- function(d) unlist(lapply(d, function(e) Filter(is.character, e$args)))

built <- function(p) {
  g <- ggplot2::ggplot_build(p)
  geoms <- vapply(p$layers, function(l) class(l$geom)[1L], "")
  list(geoms = geoms, data = g$data)
}
layer_of <- function(b, geom) {
  keep <- c("x", "y", "xend", "yend", "xmin", "xmax", "ymin", "ymax", "xintercept", "yintercept", "colour", "fill",
            "shape", "linetype", "alpha", "label")
  do.call(rbind, lapply(b$data[b$geoms == geom], function(d) d[intersect(names(d), keep)]))
}

test_that("the constructor fills optional columns and empty tables", {
  x <- SensitivityPlotData("curve", curves = data.frame(series = factor("a"), x = 1:2, y = 3:4))
  expect_identical(x@curves, data.frame(series = c("a", "a"), x = c(1, 2), y = c(3, 4), role = "data"))
  expect_identical(names(x@references), c("axis", "value", "label", "role", "series"))
  expect_identical(vapply(list(x@bands, x@intervals, x@references, x@points), nrow, 1L), rep(0L, 4))
  expect_null(x@surface)
  i <- SensitivityPlotData("interval", intervals = data.frame(label = "a", lower = 0, upper = 1))
  expect_identical(i@intervals$lower_closed, TRUE)
  expect_identical(i@intervals$series, NA_character_)
})

test_that("the validator names the table and the problem", {
  cv <- data.frame(series = "a", x = 1:2, y = 1:2)
  expect_error(SensitivityPlotData("trace", curves = cv), "@type")
  expect_error(SensitivityPlotData("curve"), "@curves.*@bands")
  expect_error(SensitivityPlotData("interval"), "@intervals")
  expect_error(SensitivityPlotData("surface"), "@surface")
  expect_error(SensitivityPlotData("curve", curves = cv[-1]), "@curves.*`series`")
  expect_error(SensitivityPlotData("curve", curves = cbind(cv, rol = "data")), "@curves.*`rol`")
  expect_error(SensitivityPlotData("curve", curves = transform(cv, y = c("a", "b"))), "@curves.*`y`")
  expect_error(SensitivityPlotData("curve", curves = transform(cv, y = c(1, Inf))), "@curves.*infinite")
  expect_error(SensitivityPlotData("curve", curves = cbind(cv, role = "level")), "@curves.*role")
  expect_error(spd_curve(points = data.frame(x = 0, y = 0, role = "data")), "@points.*role")
  expect_error(spd_curve(references = data.frame(axis = "z", value = 0, role = "null")), "@references.*surface")
  expect_error(spd_curve(references = data.frame(axis = "y", value = NA_real_, role = "null")), "@references.*finite")
  expect_error(spd_interval(references = data.frame(axis = "y", value = 1, role = "null")), "@references.*axis")
  expect_error(spd_curve(intervals = data.frame(label = "a", lower = 0, upper = 1)), "@intervals")
  expect_error(spd_surface(bands = data.frame(series = "a", x = 1, lower = 0, upper = 1)), "@bands")
  expect_error(spd_curve(curves = transform(cv, series = "")), "@curves.*empty")
  expect_error(spd_curve(title = c("a", "b")), "@title")
  expect_error(spd_curve(xlim = 1), "@xlim")
  expect_error(spd_curve(ylim = c(1, 0)), "@ylim")
})

test_that("interval and band ends are ordered, and both or neither is missing", {
  iv <- function(lo, up) spd_interval(intervals = data.frame(label = "a", lower = lo, upper = up))
  expect_error(iv(1, 0), "@intervals.*lower")
  expect_error(iv(NA, 0), "@intervals.*both")
  expect_no_error(iv(NA_real_, NA_real_))
  bd <- function(lo, up) SensitivityPlotData("curve", bands = data.frame(series = "a", x = 1:2, lower = lo, upper = up))
  expect_error(bd(c(0, 2), c(1, 1)), "@bands.*lower")
  expect_error(bd(c(0, NA), c(1, 1)), "@bands.*both")
  expect_no_error(bd(c(0, NA), c(1, NA)))
})

test_that("the surface grid is checked", {
  s <- function(x, y, z, ...) SensitivityPlotData("surface", surface = list(x = x, y = y, z = z, ...))
  expect_error(s(1:2, 1:3, matrix(0, 3, 2)), "@surface.*2 x 3")
  expect_error(s(c(2, 1), 1:2, matrix(0, 2, 2)), "@surface.*increasing")
  expect_error(s(1, 1:2, matrix(0, 1, 2)), "@surface.*two values")
  expect_error(s(1:2, 1:2, matrix("a", 2, 2)), "@surface.*matrix")
  expect_error(s(1:2, 1:2, matrix(0, 2, 2), midpoint = 1:2), "@surface.*midpoint")
  expect_error(s(1:2, 1:2, matrix(0, 2, 2), mid = 1), "@surface.*`mid`")
  expect_no_error(s(1:2, 1:2, matrix(NA_real_, 2, 2)))
})

test_that("changing a property runs the validator", {
  x <- spd_curve()
  x@title <- "New"
  expect_identical(x@title, "New")
  expect_error(x@curves <- data.frame(a = 1), "@curves")
})

test_that("empty limits cover references, points and full cells, with 5% on each side", {
  b <- SensitivityPlotData("curve", bands = data.frame(series = "a", x = 0:1, lower = 1.1, upper = 1.8),
                           references = data.frame(axis = "y", value = c(1, 1.9), role = "null"))
  p <- .spd_prepare(b)
  expect_equal(p$ylim, c(1 - 0.045, 1.9 + 0.045))
  expect_equal(p$xlim, c(-0.05, 1.05))
  s <- .spd_prepare(spd_surface())
  expect_equal(s$edges$x, c(-0.05, 0.05, 0.55, 1.45))
  expect_equal(s$edges$y, c(-1.5, -0.5, 1.5, 4.5))
  expect_equal(s$xlim, c(-0.05 - 0.075, 1.45 + 0.075))
  expect_equal(s$zlim, c(0.1, 0.9))                                    # symmetric around 0.5
  expect_equal(.spd_prepare(spd_surface(midpoint = NULL))$zlim, c(0.1, 0.8))
  # a z reference does not widen the color scale
  far <- spd_surface(references = data.frame(axis = "z", value = 9, role = "null"))
  expect_equal(.spd_prepare(far)$zlim, c(0.1, 0.9))
  flat <- .spd_prepare(spd_surface(z = matrix(0.5, 3, 3)))
  expect_gt(diff(flat$zlim), 0)
  one <- SensitivityPlotData("curve", curves = data.frame(series = "a", x = 1, y = 0))
  expect_true(all(c(diff(.spd_prepare(one)$xlim), diff(.spd_prepare(one)$ylim)) > 0))
})

test_that("plot() draws the curve tables", {
  d <- drawn(spd_curve())
  paths <- Filter(function(a) identical(a[[2L]], "l"), calls_to(d, "plotXY"))
  expect_equal(paths[[1L]][[1L]]$x, -2:2 / 2)
  expect_equal(paths[[1L]][[1L]]$y, c(0.40, 0.50, 0.60, 0.65, 0.66))
  expect_equal(paths[[2L]][[1L]]$y, c(0.70, 0.66, 0.60, 0.52, 0.45))
  ab <- calls_to(d, "abline")
  expect_length(ab, 3L)                                                # the grid, then the two references
  expect_setequal(vapply(ab[-1L], function(a) a[[3L]], 0), c(0.55, 0.5))   # h, not v
  txt <- drawn_text(d)
  expect_true(all(c("Trace", "Held: A5", "correlation", "P", "No sampling uncertainty.", "First note.",
                    "Second note.") %in% txt))
  # the key pairs each label with its look
  key <- .spd_prepare(spd_curve())$key
  expect_identical(key$label, c("one", "two", "level 0.550", "no effect 0.5", "crossing", "independence"))
  labels <- calls_to(d, "text")[[1L]]
  expect_identical(unname(labels[[2L]]), key$label)
  key_lines <- calls_to(d, "segments")[[1L]]
  has_line <- !is.na(key$lty)
  expect_identical(key_lines[[5L]], key$col[has_line])
  expect_equal(key_lines[[2L]], labels[[1L]]$y[has_line])               # each line stands beside its label
  key_marks <- utils::tail(calls_to(d, "plotXY"), 1L)[[1L]]
  expect_equal(key_marks[[3L]], key$pch[!is.na(key$pch)])
})

test_that("autoplot() draws the curve tables", {
  skip_if_not_installed("ggplot2")
  p <- ggplot2::autoplot(spd_curve())
  expect_s3_class(p, "ggplot")
  b <- built(p)
  path <- layer_of(b, "GeomPath")
  expect_equal(path$x, rep(-2:2 / 2, 2))
  expect_equal(path$y, spd_curve()@curves$y)
  expect_setequal(layer_of(b, "GeomHline")$yintercept, c(0.55, 0.5))
  labs <- p$labels
  expect_identical(labs$title, "Trace")
  expect_identical(labs$caption, "First note.\nSecond note.\nNo sampling uncertainty.")
  expect_identical(unname(p$scales$get_scales("colour")$labels),
                   c("one", "two", "level 0.550", "no effect 0.5", "crossing", "independence"))
})

test_that("both methods draw open and closed ends, one row per label", {
  d <- drawn(spd_interval())
  seg <- calls_to(d, "segments")[1:3]                                  # the key draws its own lines later
  expect_equal(vapply(seg, function(a) c(a[[1L]], a[[2L]], a[[3L]]), numeric(3)),
               rbind(c(0.2, 0.3, 0.1), 1:3, c(0.8, 0.7, 0.9)))
  p <- .spd_prepare(spd_interval())
  ends <- p$marks[p$marks$kind == "end", ]
  expect_equal(ends$pch, c(21, 19, 19, 19, 21, 21))
  expect_equal(ends$x, c(0.2, 0.8, 0.3, 0.7, 0.1, 0.9))
  expect_true(all(c("attainable", "evaluated", "class A") %in% drawn_text(d)))
  pts <- Filter(function(a) identical(a[[2L]], "p"), calls_to(d, "plotXY"))
  expect_equal(unlist(lapply(pts, function(a) a[[3L]]))[seq_len(6)], ends$pch)
  skip_if_not_installed("ggplot2")
  b <- built(ggplot2::autoplot(spd_interval()))
  s <- layer_of(b, "GeomSegment")
  s <- s[s$x != s$xend, ]
  expect_equal(s$x, c(0.2, 0.3, 0.1))
  expect_equal(s$xend, c(0.8, 0.7, 0.9))
  g <- layer_of(b, "GeomPoint")
  expect_equal(g$shape[seq_len(6)], ends$pch)
  expect_setequal(layer_of(b, "GeomVline")$xintercept, c(0.55, 0.6))
})

test_that("a second series under one label is thinner, and a point uses the row position", {
  x <- SensitivityPlotData(
    "interval",
    intervals = data.frame(label = rep(c("NIE", "NDE"), each = 3), series = rep(c("bounds", "CI", "CI"), 2),
                           lower = c(1.1, 1.0, 1.4, 1.2, 1.1, 1.7), upper = c(1.5, 1.2, 1.6, 1.8, 1.3, 1.9)),
    references = data.frame(axis = "x", value = 1, role = "null", label = "null"),
    points = data.frame(x = c(1.3, 1.6), y = 1:2, role = "estimate", label = "naive")
  )
  p <- .spd_prepare(x)
  flat <- p$segments[p$segments$y0 == p$segments$y1, ]
  expect_equal(flat$y0, c(1, 1, 2, 2, 1, 2))
  expect_equal(flat$x0, c(1.0, 1.4, 1.1, 1.7, 1.1, 1.2))               # whiskers first, so the bars lie over them
  expect_true(max(flat$lwd[1:4]) < min(flat$lwd[5:6]))
  # a whisker ends in a tick, not in a marker
  up <- p$segments[p$segments$x0 == p$segments$x1, ]
  expect_setequal(up$x0, c(1.0, 1.2, 1.4, 1.6, 1.1, 1.3, 1.7, 1.9))
  expect_equal(p$marks$x[p$marks$kind == "end"], c(1.1, 1.5, 1.2, 1.8))
  expect_equal(p$rows, c("NIE", "NDE"))
  expect_equal(p$ylim, c(0.4, 2.6))
  expect_equal(p$key$label, c("bounds", "CI", "null", "naive"))
})

test_that("an infeasible interval keeps its label and draws no segment", {
  x <- SensitivityPlotData(
    "interval", intervals = data.frame(label = c("NIE", "NDE"), lower = NA_real_, upper = NA_real_),
    references = data.frame(axis = "x", value = 1, role = "null")
  )
  d <- drawn(x)
  expect_length(calls_to(d, "segments"), 0L)
  expect_true(all(c("NIE", "NDE") %in% drawn_text(d)))
  skip_if_not_installed("ggplot2")
  expect_no_warning(built(ggplot2::autoplot(x)))
})

test_that("a gap splits a curve and a band in both methods", {
  x <- SensitivityPlotData(
    "curve",
    curves = data.frame(series = "a", x = 1:7, y = c(1, 1, 1, NA, 1, 1, 1)),
    bands = data.frame(series = "a", x = 1:7, lower = c(1, 1, 1, NA, 1, 1, 1), upper = c(2, 3, 2, NA, 2, 3, 2))
  )
  d <- drawn(x)
  pol <- calls_to(d, "polygon")
  expect_length(pol, 2L)
  expect_equal(pol[[1L]][[1L]], c(1, 2, 3, 3, 2, 1))
  expect_equal(pol[[2L]][[2L]], c(1, 1, 1, 2, 3, 2))
  expect_length(Filter(function(a) identical(a[[2L]], "l"), calls_to(d, "plotXY")), 2L)
  skip_if_not_installed("ggplot2")
  b <- built(ggplot2::autoplot(x))
  expect_equal(sum(b$geoms == "GeomRibbon"), 2L)
  expect_equal(sum(b$geoms == "GeomPath"), 2L)
})

test_that("a lone value between gaps is still visible", {
  x <- SensitivityPlotData("curve", curves = data.frame(series = "a", x = 1:3, y = c(1, NA, 2)),
                           bands = data.frame(series = "b", x = 2, lower = 0, upper = 1))
  p <- .spd_prepare(x)
  expect_equal(p$marks$x, c(1, 3))
  expect_equal(p$segments[c("x0", "x1", "y0", "y1")], data.frame(x0 = 2, x1 = 2, y0 = 0, y1 = 1))
})

test_that("both methods draw each cell of an uneven surface where it belongs", {
  d <- drawn(spd_surface())
  im <- calls_to(d, "image")[[1L]]
  expect_equal(im[[1L]], c(-0.05, 0.05, 0.55, 1.45))
  expect_equal(im[[2L]], c(-1.5, -0.5, 1.5, 4.5))
  # color indices follow z cell by cell (column-major, as z)
  expect_identical(order(im[[3L]][1:8]), 1:8)
  expect_true(is.na(im[[3L]][9L]))
  skip_if_not_installed("ggplot2")
  p <- ggplot2::autoplot(spd_surface())
  gg <- built(p)
  r <- gg$data[[1L]]
  expect_equal(nrow(r), 8L)
  expect_equal(unlist(gg$data[[2L]][c("xmin", "ymax", "fill")], use.names = FALSE), c("0.55", "4.5", .spd_no_value))
  pal <- grDevices::colorRampPalette(.spd_prepare(spd_surface())$palette)(1001)
  want <- pal[1 + round(1000 * (spd_z[1:8] - 0.1) / 0.8)]
  # the drawn position of each fill: x varies fastest in z
  expect_equal(r$xmin, rep(c(-0.05, 0.05, 0.55), 3)[1:8])
  expect_equal(r$ymin, rep(c(-1.5, -0.5, 1.5), each = 3)[1:8])
  expect_lt(max(abs(grDevices::col2rgb(r$fill) - grDevices::col2rgb(want))), 6)
})

test_that("contours are the same in both methods, and a guide prints its value", {
  p <- .spd_prepare(spd_surface())
  lines <- grDevices::contourLines(c(0, 0.1, 1), c(-1, 0, 3), spd_z, levels = 0.5)
  null <- Filter(function(q) identical(q$role, "null"), p$paths)
  expect_equal(lapply(null, `[[`, "x"), lapply(lines, `[[`, "x"))
  expect_equal(p$texts$label, "0.35")
  expect_equal(p$key$label, c("no effect", "no value"))
  d <- drawn(spd_surface())
  expect_true(all(c("0.35", "effect") %in% drawn_text(d)))
  # a level outside the surface draws nothing and gets no key entry
  none <- .spd_prepare(spd_surface(references = data.frame(axis = "z", value = 5, role = "threshold", label = "t")))
  expect_length(none$paths, 0L)
  expect_equal(none$key$label, "no value")
})

test_that("a surface has a color scale in both methods", {
  x <- spd_surface(references = NULL)
  d <- drawn(x)
  bar <- calls_to(d, "rect")[[1L]]
  p <- .spd_prepare(x)
  expect_identical(bar[[5L]], p$palette)
  expect_true(all(diff(bar[[2L]]) > 0))                                # the lowest color is at the bottom
  expect_true(all(c("effect", "0.2", "0.5", "0.8") %in% trimws(drawn_text(d))))
  # each printed value stands at its own height on the scale
  ticks <- utils::tail(calls_to(d, "text"), 1L)[[1L]]
  ends <- range(bar[[2L]], bar[[4L]])
  at <- p$zlim[1L] + diff(p$zlim) * (ticks[[1L]]$y - ends[1L]) / diff(ends)
  expect_equal(at, as.numeric(ticks[[2L]]))
  skip_if_not_installed("ggplot2")
  sc <- ggplot2::autoplot(x)$scales$get_scales("fill")
  expect_equal(sc$limits, p$zlim)
  expect_identical(sc$name, "effect")
})

test_that("the key shows a band as a filled area", {
  x <- SensitivityPlotData(
    "curve", bands = data.frame(series = rep(c("a", "b"), each = 2), x = 0:1, lower = 0, upper = 1),
    curves = data.frame(series = "a", x = 0:1, y = 0)
  )
  k <- .spd_prepare(x)$key
  expect_identical(k$band, c(TRUE, TRUE))
  expect_identical(is.na(k$lty), c(FALSE, TRUE))
  expect_length(calls_to(drawn(x), "rect")[[1L]][[5L]], 2L)
  skip_if_not_installed("ggplot2")
  sc <- ggplot2::autoplot(x)$scales$get_scales("colour")
  expect_identical(sc$guide$params$override.aes$fill, .spd_tint(k$col))
})

test_that("empty and constant surfaces draw the frame and the notes", {
  for (z in list(matrix(NA_real_, 3, 3), matrix(0.5, 3, 3))) {
    x <- spd_surface(z = z, notes = "No admissible grid points")
    expect_no_warning(d <- drawn(x))
    expect_true("No admissible grid points" %in% drawn_text(d))
    skip_if_not_installed("ggplot2")
    expect_no_warning(b <- built(ggplot2::autoplot(x)))
  }
})

test_that("the series sets the color, and a role sets the line type", {
  x <- SensitivityPlotData(
    "curve",
    curves = data.frame(series = c("NIE", "NIE", "set", "set"), x = c(0, 1, 0, 1), y = c(1, 2, 0, 0),
                        role = c("data", "data", "threshold", "threshold")),
    bands = data.frame(series = rep(c("NIE", "NDE"), each = 2), x = c(0, 1), lower = 1, upper = 2),
    references = data.frame(axis = "y", value = c(1.4, 1.8, 1), role = c("estimate", "estimate", "null"),
                            series = c("NIE", "NDE", NA), label = c("naive NIE", "naive NDE", "null"))
  )
  p <- .spd_prepare(x)
  col <- function(s) p$key$col[p$key$label == s]
  expect_identical(p$lines$col[1:2], c(col("NIE"), col("NDE")))
  expect_false(col("NIE") == col("NDE"))
  expect_identical(p$lines$lty[1], p$lines$lty[2])
  # a curve that is not data takes the color of its role
  thr <- .spd_prepare(spd_curve())$lines
  expect_identical(Filter(function(q) q$role == "threshold", p$paths)[[1L]]$col, thr$col[1L])
})

test_that("arguments of plot() replace the stored text and limits", {
  d <- drawn(spd_curve(), main = "Mine", xlim = c(-3, 3))
  expect_true("Mine" %in% drawn_text(d))
  expect_false("Trace" %in% drawn_text(d))
  expect_equal(calls_to(d, "plot_window")[[1L]][[1L]], c(-3.24, 3.24))        # 4% on each side
  expect_no_warning(z <- drawn(spd_surface(), zlim = c(0, 5)))
  expect_false(identical(calls_to(z, "image")[[1L]][[3L]], calls_to(drawn(spd_surface()), "image")[[1L]][[3L]]))
  grDevices::pdf(NULL)
  on.exit(grDevices::dev.off())
  expect_error(plot(spd_curve(), type = "l"), "type")
  expect_error(plot(spd_curve(), log = "x"), "log")
  expect_error(plot(spd_curve(), xlim = 1), "xlim")
  expect_identical(.spd_plot_args(spd_curve(), list(main = NULL))$x@title, "")
})

test_that("an open end of a whisker keeps an open circle", {
  x <- SensitivityPlotData("interval", intervals = data.frame(
    label = "a", series = c("bar", "whisker"), lower = c(0.2, 0), upper = c(0.8, 1), lower_closed = c(TRUE, FALSE)
  ))
  p <- .spd_prepare(x)
  expect_equal(p$segments$x0[p$segments$x0 == p$segments$x1], 1)
  expect_equal(p$marks$pch[p$marks$x == 0], 21)
})

test_that("the no-effect value always has a tick, in both methods", {
  x <- SensitivityPlotData("curve", curves = data.frame(series = "a", x = 0:1, y = c(0.83, 2.1)),
                           references = data.frame(axis = c("y", "x"), value = c(1.03, 0.37), role = "null"))
  p <- .spd_prepare(x)
  expect_true(1.03 %in% p$ticks$y)
  expect_true(0.37 %in% p$ticks$x)
  expect_equal(.spd_ticks(c(0, 1), 0.5), c(0, 0.2, 0.5, 0.8, 1))        # 0.4 and 0.6 give way
  axes <- function(...) Filter(Negate(is.null), lapply(calls_to(drawn(x, ...), "axis"), `[[`, 2L))
  at <- axes()
  expect_equal(at, list(p$ticks$x, p$ticks$y))
  s <- .spd_prepare(spd_surface(midpoint = 0.47, references = NULL))
  expect_true(0.47 %in% s$ticks$z)
  # the user can still turn an axis off
  expect_length(axes(xaxt = "n"), 1L)
  expect_length(axes(axes = FALSE), 0L)
  skip_if_not_installed("ggplot2")
  g <- ggplot2::autoplot(x)
  expect_equal(g$scales$get_scales("y")$breaks, p$ticks$y)
  expect_equal(g$scales$get_scales("x")$breaks, p$ticks$x)
})

test_that("no effect is the strongest contour, and the boundary is thinner", {
  expect_gt(.spd_roles$null$lwd, .spd_roles$threshold$lwd)
  expect_gt(.spd_roles$null$lwd, 1.5 * .spd_roles$boundary$lwd)
})

test_that("a band is drawn in the order of x, piece by piece", {
  x <- c(0, 2, 1, 3)
  b <- SensitivityPlotData("curve", bands = data.frame(series = "s", x = x, lower = x^2, upper = x^2 + 1))
  f <- .spd_prepare(b)$fills[[1L]]
  expect_equal(f$x, 0:3)
  expect_equal(f$lower, c(0, 1, 4, 9))
})

test_that("the neutral color sits at the midpoint whatever zlim is", {
  neutral <- function(pal, zlim) {
    m <- grDevices::col2rgb(pal)
    seq(zlim[1L], zlim[2L], length.out = length(pal))[which.min(apply(m, 2, function(v) diff(range(v))))]
  }
  for (zl in list(c(0, 1), c(-1, 0.3), numeric())) {
    p <- .spd_prepare(spd_surface(midpoint = 0.2, zlim = zl))
    expect_lt(abs(neutral(p$palette, p$zlim) - 0.2), diff(p$zlim) / 32)
  }
  # a midpoint below the whole scale leaves one side only
  one_side <- grDevices::col2rgb(.spd_palette(c(1, 2), 0))
  expect_true(all(one_side["red", ] >= one_side["blue", ]))
})

test_that("the key lists what is drawn, and every series", {
  x <- spd_curve(points = data.frame(x = c(0, 5), y = c(0.6, 5), role = "reference", label = c("in", "out")),
                 xlim = c(-1, 1), ylim = c(0, 1))
  expect_true("in" %in% .spd_prepare(x)$key$label)
  expect_false("out" %in% .spd_prepare(x)$key$label)
  y <- spd_curve(references = data.frame(axis = "y", value = c(0.5, 0.6), role = "estimate", series = c("NDE", "NIE")))
  k <- .spd_prepare(y)$key
  expect_true(all(c("NDE", "NIE") %in% k$label))
  expect_identical(k$col[match(c("NDE", "NIE"), k$label)], .spd_prepare(y)$lines$col)
  many <- SensitivityPlotData("curve", curves = data.frame(series = rep(letters[1:12], each = 2), x = 0:1, y = 1:24))
  expect_identical(anyDuplicated(.spd_prepare(many)$key$col), 0L)
})

test_that("guide values keep apart, and one that does not fit is left out", {
  g <- seq(-1, 1, length.out = 21)
  z <- outer(g, g, function(a, b) 0.55 + 0.4 * pmax(a + b - 1.4, 0) / 0.6)
  x <- SensitivityPlotData("surface", surface = list(x = g, y = g, z = z),
                           references = data.frame(axis = "z", value = seq(0.6, 0.9, 0.05), role = "guide"))
  t <- .spd_prepare(x)$texts
  expect_lt(nrow(t), 7L)
  # a guide line whose value is left out is not drawn either
  drawn_levels <- unique(vapply(.spd_prepare(x)$paths, `[[`, 1L, "ref"))
  expect_setequal(drawn_levels, t$ref)
  expect_gt(min(stats::dist(cbind(t$x / diff(.spd_prepare(x)$xlim), t$y / diff(.spd_prepare(x)$ylim)))), 0.0999)
})

# The panel, the key and the head of a plot on a small or crowded device.
geometry <- function(x, width, height, mfrow = c(1, 1)) {
  grDevices::pdf(NULL, width = width, height = height)
  on.exit(grDevices::dev.off())
  graphics::par(mfrow = mfrow)
  graphics::plot.new()
  graphics::par(new = TRUE)
  p <- .spd_prepare(x)
  lay <- .spd_layout(p, x)
  line <- graphics::par("csi")
  fin <- graphics::par("fin")
  list(panel = c(fin[1L] - sum(lay$mar[c(2, 4)]) * line, fin[2L] - sum(lay$mar[c(1, 3)]) * line) / fin,
       key = lay$beside, right = lay$mar[4L] * line, tall = lay$tall, room = fin[2L] - 3.6 * line)
}

test_that("the panel keeps its share of a small or crowded figure", {
  rows <- data.frame(label = c(strrep("long label ", 8), "Natural direct effect"), series = "the bounds", lower = 0,
                     upper = 1)
  long <- spd_interval(intervals = rows, notes = c("One.", "Two."))
  for (x in list(long, spd_curve(), spd_surface(zlab = "a rather long description of the effect"))) {
    for (s in list(c(7, 7), c(4, 4), c(7, 5))) {
      g <- geometry(x, s[1L], s[2L])
      expect_gt(g$panel[1L], 0.35)
      expect_gt(g$panel[2L], 0.2)
      expect_lte(g$key, g$right)
      expect_lte(g$tall, g$room)
    }
    expect_gt(geometry(x, 7, 7, c(1, 2))$panel[1L], 0.3)
    expect_no_error(drawn(x))
  }
  many <- SensitivityPlotData(
    "curve", curves = data.frame(series = rep(paste("series number", 1:14), each = 2), x = 0:1, y = 1:28)
  )
  for (x in list(spd_curve(), many)) {
    small <- geometry(x, 7, 4, c(1, 2))
    expect_lte(small$tall, small$room)
  }
  expect_error(drawn(spd_curve(notes = rep("A note.", 60))), "taller device")
})

test_that("plot() returns the object invisibly and restores par()", {
  grDevices::pdf(NULL)
  on.exit(grDevices::dev.off())
  old <- graphics::par(no.readonly = TRUE)
  x <- spd_curve()
  out <- withVisible(plot(x))
  expect_false(out$visible)
  expect_identical(out$value, x)
  expect_identical(graphics::par("mar", "xpd", "new"), old[c("mar", "xpd", "new")])
})

test_that("every role has a look, and data is for curves only", {
  expect_setequal(names(.spd_roles), c("data", roles))
  x <- spd_curve(points = data.frame(x = seq_along(roles) / 10, y = 0.5, role = roles, label = roles))
  expect_equal(nrow(.spd_prepare(x)$marks), length(roles))
})

test_that("print() reports the type, the counts and the notes", {
  out <- capture.output(res <- withVisible(print(spd_curve())))
  expect_false(res$visible)
  expect_true(any(grepl("curve", out)))
  expect_true(any(grepl("curves: 2", out)))
  expect_true(any(grepl("First note.", out, fixed = TRUE)))
  expect_output(show(spd_surface()), "3 x 3")
})

test_that("an interval of one point needs both ends closed", {
  one_point <- function(lower_closed, upper_closed) {
    SensitivityPlotData(type = "interval", xlab = "effect", ylab = "",
                        intervals = data.frame(label = "a", lower = 1, upper = 1, lower_closed = lower_closed,
                                               upper_closed = upper_closed))
  }
  expect_no_error(one_point(TRUE, TRUE))
  for (ends in list(c(FALSE, TRUE), c(TRUE, FALSE), c(FALSE, FALSE))) {
    expect_error(one_point(ends[1L], ends[2L]), "`lower` equals `upper`")
  }
})

# The three plots of probmed's pmed_probability_sensitivity() (probmed 0.10.0), rebuilt from their formula
# with rounded numbers: P_med = pnorm(a b / sd), where the standard deviation depends on two correlations.
probmed_plots <- function() {
  p_med <- function(rho_m, rho_y) stats::pnorm(0.291 / sqrt(0.65 * (1 - rho_m) + 1.37 * (1 - rho_y)))
  rho <- seq(-0.6, 0.6, by = 0.01)
  trace <- stats::pnorm((0.291 - 0.577 * rho) / 1.42)
  grid <- seq(-1, 1, by = 0.1)
  footer <- "Sensitivity range of a scenario analysis; no sampling uncertainty is shown."
  level <- function(axis, value, role, label) data.frame(axis = axis, value = value, role = role, label = label)
  list(
    trace = SensitivityPlotData(
      "curve",
      curves = data.frame(series = "P_med", x = rho, y = trace),
      references = level("y", 0.5, "threshold", "threshold 0.500 (no effect)"),
      points = data.frame(x = c(0, 0.291 / 0.577), y = c(stats::pnorm(0.291 / 1.42), 0.5),
                          role = c("reference", "crossing"), label = c("no confounding (rho = 0)", "crossing")),
      title = "P_med under unmeasured mediator-outcome confounding",
      subtitle = "Varies the error correlation. Keeps assumption A5 (independent draws).",
      xlab = "residual correlation rho", ylab = "P_med (higher outcome favorable)", footer = footer,
      xlim = c(-0.6, 0.6), ylim = range(trace)
    ),
    range = SensitivityPlotData(
      "interval",
      intervals = data.frame(label = c("Gaussian", "evaluated", "class A"),
                             lower = c(p_med(-1, -1), p_med(-1, -1), 0.115), upper = 1,
                             lower_closed = c(TRUE, TRUE, FALSE), upper_closed = TRUE),
      references = level("x", c(0.5, p_med(0, 0)), c("threshold", "reference"),
                         c("threshold 0.500 (no effect)", "independence")),
      title = "Range of P_med if the two draws are dependent",
      subtitle = "Gaussian: correlated. Class A: any, with joint A2. Both relax A5.",
      xlab = "P_med", footer = footer, xlim = c(0, 1),
      notes = "Open endpoints are unattained. The evaluated grid uses Gaussian dependence."
    ),
    contour = SensitivityPlotData(
      "surface",
      surface = list(x = grid, y = grid, z = outer(grid, grid, p_med), midpoint = 0.5),
      points = data.frame(x = 0, y = 0, role = "reference", label = "independence"),
      title = "P_med if the two draws are correlated",
      subtitle = "Varies both correlations. Relaxes assumption A5.",
      xlab = "rho_m (potential mediators)", ylab = "rho_y (outcome errors)", zlab = "P_med", footer = footer,
      notes = "P_med = 0.500 is not reached at any correlation.",
      xlim = c(-1, 1), ylim = c(-1, 1), zlim = c(0.5, 0.768)
    )
  )
}

# Width in inches of the widest title or subtitle line of a ggplot.
head_width <- function(g) {
  grDevices::pdf(NULL)
  on.exit(grDevices::dev.off())
  gt <- ggplot2::ggplotGrob(g)
  max(vapply(gt$grobs[gt$layout$name %in% c("title", "subtitle")], function(b) {
    grid::convertWidth(grid::grobWidth(b), "inches", valueOnly = TRUE)
  }, 0))
}

test_that("probmed's three plots are drawn by both methods, with their head inside a narrow figure", {
  skip_if_not_installed("ggplot2")
  for (x in probmed_plots()) {
    text <- drawn_text(drawn(x))
    expect_true(all(c(x@title, x@subtitle, x@xlab) %in% text))
    g <- ggplot2::autoplot(x)
    expect_identical(gsub("\n", " ", g$labels$title), x@title)
    expect_identical(gsub("\n", " ", g$labels$subtitle), x@subtitle)
    expect_lt(head_width(g), 4.5)
    expect_no_error(built(g))
  }
})

test_that("probmed's three plots draw the numbers they are given", {
  skip_if_not_installed("ggplot2")
  x <- probmed_plots()
  p <- lapply(x, .spd_prepare)
  expect_equal(p$trace$marks$x, x$trace@points$x)
  expect_equal(p$trace$key$label,
               c("P_med", "threshold 0.500 (no effect)", "no confounding (rho = 0)", "crossing"))
  expect_equal(p$range$marks$pch, c(19, 19, 19, 19, 21, 19))
  expect_equal(p$range$rows, c("Gaussian", "evaluated", "class A"))
  fills <- layer_of(built(ggplot2::autoplot(x$contour)), "GeomRect")
  # P_med is 1 where both correlations are 1; beyond the limit it has the last color
  expect_identical(fills$fill[441L], p$contour$palette[256L])
  expect_identical(nrow(p$contour$texts), 0L)
})

test_that("the key comes before the color scale, whatever the title is", {
  skip_if_not_installed("ggplot2")
  x <- probmed_plots()$contour
  for (title in c("a", "b", "c", "d")) {
    sc <- ggplot2::ggplot_build(ggplot2::autoplot(S7::set_props(x, title = title)))$plot$scales
    order <- vapply(c("colour", "fill"), function(a) as.numeric(sc$get_scales(a)$guide$params$order), 0)
    expect_identical(unname(order), c(1, 2))
  }
})

test_that("autoplot() keeps the line breaks of a subtitle, and an absent one stays absent", {
  skip_if_not_installed("ggplot2")
  expect_identical(ggplot2::autoplot(spd_curve(subtitle = "Held: A5\nVaried: rho"))$labels$subtitle,
                   "Held: A5\nVaried: rho")
  expect_null(ggplot2::autoplot(spd_curve(subtitle = ""))$labels$subtitle)
})

guide_ref <- function(axis, value) data.frame(axis = axis, value = value, role = "guide", label = NA_character_)
guide_plot <- function(refs, x, y) {
  SensitivityPlotData("curve", curves = data.frame(series = "effect", x = c(0, 1), y = c(0, 1)), references = refs,
                      points = data.frame(x = x, y = y, role = "reference", label = "marker"),
                      xlim = c(0, 1), ylim = c(0, 1))
}
# Is every value of a guide clear of every point (x, y)? In shares of the panel, 0.16 wide or 0.08 high.
guides_clear <- function(p, x = p$marks$x, y = p$marks$y) {
  t <- p$texts
  all(abs(outer(t$x, x, "-")) >= 0.16 * diff(p$xlim) - 1e-9 | abs(outer(t$y, y, "-")) >= 0.08 * diff(p$ylim) - 1e-9)
}

test_that("the value of a guide line keeps clear of the markers", {
  p <- .spd_prepare(guide_plot(guide_ref(c("x", "y"), c(0.5, 0.8)), x = c(0.5, 0.97), y = c(0.97, 0.8)))
  expect_setequal(p$texts$label, c("0.5", "0.8"))
  expect_true(guides_clear(p))
  # still on its own line, as near to the end as the marker allows
  on <- function(v) p$texts[p$texts$label == v, ]
  expect_equal(on("0.5")$x, 0.5)
  expect_equal(on("0.8")$y, 0.8)
  expect_gt(on("0.5")$y, 0.86)
  expect_gt(on("0.8")$x, 0.78)
  # a marker elsewhere, also beside the value, moves nothing
  for (x in c(0.2, 0.7)) {
    expect_equal(.spd_prepare(guide_plot(guide_ref("x", 0.5), x = x, y = 0.99))$texts$y, 1.04 - 0.04 * 1.08)
  }
  # no free place: the value goes where there is most room, and the line stays
  full <- .spd_prepare(guide_plot(guide_ref("x", 0.5), x = rep(0.5, 11), y = seq(0, 1, 0.1)))
  expect_identical(nrow(full$lines), 1L)
  expect_gt(min(abs(full$texts$y - seq(0, 1, 0.1))), 0.04)
})

test_that("a value that moves gives way to the other guides", {
  p <- .spd_prepare(guide_plot(guide_ref(c("x", "y"), c(0.9, 0.8)), x = 0.9, y = 0.97))
  expect_setequal(p$texts$label, c("0.9", "0.8"))
  expect_true(guides_clear(p))
  expect_equal(p$texts$x[p$texts$label == "0.8"], 1.04 - 0.04 * 1.08)
})

test_that("the ends of intervals are markers too, and a guide through many of them stays", {
  rows <- function(n, series = NA) {
    SensitivityPlotData("interval", references = guide_ref("x", 0.8),
                        intervals = data.frame(label = rep(paste("case", 1:n), each = length(series)), series = series,
                                               lower = 0.2, upper = rep(c(0.9, 0.8), length.out = n * length(series))))
  }
  ends <- function(n) {
    SensitivityPlotData("interval", references = guide_ref("x", 0.8),
                        intervals = data.frame(label = paste("case", 1:n), lower = 0.2, upper = 0.8))
  }
  for (n in c(1, 5, 12)) expect_identical(.spd_prepare(ends(n))$texts$label, "0.8")
  expect_true(guides_clear(.spd_prepare(ends(5))))
  # a closed end of a second series is a tick, not a marker
  p <- .spd_prepare(rows(5, c("one", "two")))
  expect_true(guides_clear(p, x = rep(0.8, 5), y = 1:5))
})

test_that("the value on a contour moves along it, away from a marker", {
  g <- seq(-1, 1, 0.1)
  s <- function(points = NULL) {
    SensitivityPlotData("surface", surface = list(x = g, y = g, z = outer(g, g, "+")), references = guide_ref("z", 0),
                        points = points)
  }
  free <- .spd_prepare(s())$texts
  p <- .spd_prepare(s(data.frame(x = free$x, y = free$y, role = "reference", label = "marker")))
  expect_true(guides_clear(p))
  expect_equal(p$texts$x + p$texts$y, 0)
  expect_lt(abs(p$texts$x - free$x), 0.3)
})
