# Drawing a SensitivityPlotData. .spd_prepare() works out everything that is drawn (limits, cells, contours, looks,
# key); plot() and autoplot() only render its result, so the two cannot disagree.

.spd_series_colors <- c("#0072B2", "#E69F00", "#009E73", "#CC79A7", "#56B4E9", "#7F3C8D", "#8C564B")

# Two limits around the finite values of `v`, padded by `pad` of the width, never of zero width.
.spd_range <- function(v, pad = 0.05) {
  v <- v[is.finite(v)]
  if (!length(v)) return(c(0, 1))
  r <- range(v)
  w <- diff(r)
  if (w <= 1e-8 * max(abs(r))) return(r + c(-0.05, 0.05) * if (any(r != 0)) max(abs(r)) else 1)
  r + c(-pad, pad) * w
}

# Cell edges of a grid axis: halfway to the neighbors, and the same distance beyond the two ends.
.spd_edges <- function(v) {
  mid <- (v[-1L] + v[-length(v)]) / 2
  c(2 * v[1L] - mid[1L], mid, 2 * v[length(v)] - mid[length(mid)])
}

# Row numbers of `ok`, split into runs of consecutive TRUE.
.spd_runs <- function(ok) {
  id <- cumsum(!ok)[ok]
  unname(split(which(ok), id))
}

.spd_look <- function(role, series, colors, series_wins = TRUE) {
  get <- function(n, type) unname(vapply(.spd_roles[role], `[[`, type, n))
  look <- data.frame(col = get("col", ""), lty = get("lty", 0), lwd = get("lwd", 0), pch = get("pch", 0))
  own <- !is.na(series) & (series_wins | role == "data")
  look$col[own] <- unname(colors[series[own]])
  look
}

.spd_bind <- function(rows, empty) if (length(rows)) do.call(rbind, rows) else empty

# Curves and bands: line pieces, filled pieces, and marks for a value that stands alone.
.spd_curve_layers <- function(x, colors) {
  paths <- list()
  fills <- list()
  marks <- list()
  segs <- list()
  cv <- x@curves
  for (k in unique(paste(cv$series, cv$role, sep = "\r"))) {
    d <- cv[paste(cv$series, cv$role, sep = "\r") == k, ]
    look <- .spd_look(d$role[1L], d$series[1L], colors, series_wins = FALSE)
    for (i in .spd_runs(!is.na(d$x) & !is.na(d$y))) {
      if (length(i) == 1L) {
        marks <- c(marks, list(data.frame(x = d$x[i], y = d$y[i], col = look$col, pch = 19, cex = 0.8, kind = "curve")))
      } else {
        paths <- c(paths, list(list(x = d$x[i], y = d$y[i], col = look$col, lty = look$lty, lwd = look$lwd,
                                    role = d$role[1L])))
      }
    }
  }
  for (s in unique(x@bands$series)) {
    d <- x@bands[x@bands$series == s, ]
    for (i in .spd_runs(!is.na(d$lower))) {
      if (length(i) == 1L) {
        segs <- c(segs, list(data.frame(x0 = d$x[i], y0 = d$lower[i], x1 = d$x[i], y1 = d$upper[i],
                                        col = colors[[s]], lwd = 3)))
      } else {
        fills <- c(fills, list(list(x = d$x[i], lower = d$lower[i], upper = d$upper[i], col = colors[[s]])))
      }
    }
  }
  list(paths = paths, fills = fills, marks = marks, segments = segs)
}

.spd_interval_layers <- function(iv, rows, colors) {
  segs <- list()
  marks <- list()
  for (i in which(!is.na(iv$lower))) {
    y <- match(iv$label[i], rows)
    first <- match(iv$series[i], unique(iv$series[iv$label == iv$label[i]])) == 1L
    col <- if (is.na(iv$series[i])) "black" else colors[[iv$series[i]]]
    segs <- c(segs, list(data.frame(x0 = iv$lower[i], y0 = y, x1 = iv$upper[i], y1 = y, col = col,
                                    lwd = if (first) 4 else 2)))
    marks <- c(marks, list(data.frame(x = c(iv$lower[i], iv$upper[i]), y = y, col = col,
                                      pch = ifelse(c(iv$lower_closed[i], iv$upper_closed[i]), 19, 21),
                                      cex = if (first) 1.4 else 1, kind = "end")))
  }
  list(segments = segs, marks = marks)
}

# Contours of the "z" references that the surface reaches.
.spd_contours <- function(s, refs, looks) {
  out <- list()
  r <- if (all(is.na(s$z))) c(Inf, -Inf) else range(s$z, na.rm = TRUE)
  for (i in which(refs$axis == "z" & refs$value > r[1L] & refs$value < r[2L])) {
    for (l in grDevices::contourLines(s$x, s$y, s$z, levels = refs$value[i])) {
      out <- c(out, list(list(x = l$x, y = l$y, col = looks$col[i], lty = looks$lty[i], lwd = looks$lwd[i],
                              role = refs$role[i], ref = i)))
    }
  }
  out
}

# The printed values of guide references: at the end of a line, in the middle of the longest piece of a contour.
.spd_guide_texts <- function(refs, looks, contours, xlim, ylim) {
  out <- list()
  for (i in which(refs$role == "guide")) {
    at <- switch(refs$axis[i], x = c(refs$value[i], ylim[2L] - 0.04 * diff(ylim)),
                 y = c(xlim[2L] - 0.04 * diff(xlim), refs$value[i]), z = {
                   mine <- Filter(function(p) p$ref == i, contours)
                   if (length(mine)) {
                     p <- mine[[which.max(vapply(mine, function(p) length(p$x), 1L))]]
                     m <- (length(p$x) + 1L) %/% 2L
                     c(p$x[m], p$y[m])
                   }
                 })
    if (length(at)) {
      out <- c(out, list(data.frame(x = at[1L], y = at[2L], label = format(refs$value[i], digits = 4),
                                    col = looks$col[i])))
    }
  }
  .spd_bind(out, data.frame(x = numeric(), y = numeric(), label = character(), col = character()))
}

# The key: one entry per series, then one per distinct label of the references and points that are drawn.
.spd_key <- function(x, colors, refs, ref_looks, points, point_looks) {
  one <- function(label, col, lty = NA, lwd = NA, pch = NA) {
    data.frame(label = label, col = col, lty = lty, lwd = lwd, pch = pch)
  }
  rows <- list()
  cv <- x@curves
  for (s in names(colors)) {
    if (s %in% x@intervals$series) {
      mine <- x@intervals[x@intervals$series %in% s, ]
      first <- match(s, unique(x@intervals$series[x@intervals$label == mine$label[1L]])) == 1L
      rows <- c(rows, list(one(s, colors[[s]], 1, if (first) 4 else 2, 19)))
    } else if (s %in% cv$series) {
      role <- c(intersect("data", cv$role[cv$series == s]), cv$role[cv$series == s])[1L]
      look <- .spd_look(role, s, colors, series_wins = FALSE)
      rows <- c(rows, list(one(s, look$col, look$lty, look$lwd)))
    } else if (s %in% x@bands$series) {
      rows <- c(rows, list(one(s, colors[[s]], 1, 6)))
    }
  }
  seen <- list()
  add <- function(label, new) {
    if (is.null(seen[[label]])) return(new)
    old <- seen[[label]]
    for (n in c("lty", "lwd", "pch")) if (is.na(old[[n]])) old[[n]] <- new[[n]]
    old
  }
  for (i in which(!is.na(refs$label) & refs$role != "guide")) {
    l <- ref_looks[i, ]
    seen[[refs$label[i]]] <- add(refs$label[i], one(refs$label[i], l$col, l$lty, l$lwd))
  }
  for (i in which(!is.na(points$label) & points$role != "guide")) {
    l <- point_looks[i, ]
    seen[[points$label[i]]] <- add(points$label[i], one(points$label[i], l$col, pch = l$pch))
  }
  out <- .spd_bind(c(rows, unname(seen)), one(character(), character(), numeric(), numeric(), numeric()))
  rownames(out) <- NULL
  out
}

.spd_prepare <- function(x) {
  all_series <- unique(c(x@curves$series[x@curves$role == "data"], x@curves$series, x@bands$series, x@intervals$series,
                         x@references$series, x@points$series))
  all_series <- all_series[!is.na(all_series)]
  colors <- stats::setNames(rep_len(.spd_series_colors, length(all_series)), all_series)
  rows <- unique(x@intervals$label)
  s <- x@surface
  refs <- x@references
  looks <- .spd_look(refs$role, refs$series, colors)
  pts <- x@points
  pt_looks <- .spd_look(pts$role, pts$series, colors)

  a <- .spd_curve_layers(x, colors)
  b <- .spd_interval_layers(x@intervals, rows, colors)
  edges <- if (!is.null(s)) list(x = .spd_edges(s$x), y = .spd_edges(s$y))
  xlim <- x@xlim
  if (!length(xlim)) {
    xlim <- .spd_range(c(x@curves$x, x@bands$x, x@intervals$lower, x@intervals$upper, edges$x, pts$x,
                         refs$value[refs$axis == "x"]))
  }
  ylim <- x@ylim
  if (!length(ylim)) {
    ylim <- if (length(rows)) {
      c(0.4, length(rows) + 0.6)
    } else {
      .spd_range(c(x@curves$y, x@bands$lower, x@bands$upper, edges$y, pts$y, refs$value[refs$axis == "y"]))
    }
  }
  zlim <- x@zlim
  if (!is.null(s) && !length(zlim)) {
    zlim <- .spd_range(c(s$z, if (!is.null(s$midpoint)) 2 * s$midpoint - s$z), pad = 0)
  }

  contours <- if (!is.null(s)) .spd_contours(s, refs, looks) else list()
  inside <- (refs$axis == "x" & refs$value >= xlim[1L] & refs$value <= xlim[2L]) |
    (refs$axis == "y" & refs$value >= ylim[1L] & refs$value <= ylim[2L])
  shown <- inside | seq_len(nrow(refs)) %in% vapply(contours, `[[`, 1L, "ref")
  lines <- cbind(refs[c("axis", "value")], looks[c("col", "lty", "lwd")])[inside, ]
  marks <- c(a$marks, b$marks, if (nrow(pts)) {
    list(data.frame(x = pts$x, y = pts$y, col = pt_looks$col, pch = pt_looks$pch, cex = 1.3, kind = "point"))
  })
  no_segments <- data.frame(x0 = numeric(), y0 = numeric(), x1 = numeric(), y1 = numeric(), col = character(),
                            lwd = numeric())
  no_marks <- data.frame(x = numeric(), y = numeric(), col = character(), pch = numeric(), cex = numeric(),
                         kind = character())
  list(
    type = x@type, xlim = xlim, ylim = ylim, zlim = zlim, edges = edges, z = s$z, rows = rows,
    palette = if (is.null(s$midpoint)) {
      grDevices::hcl.colors(64, "Blues 3", rev = TRUE)
    } else {
      grDevices::hcl.colors(64, "Blue-Red 3")
    },
    fills = a$fills, lines = lines, paths = c(contours, a$paths),
    segments = .spd_bind(c(a$segments, b$segments), no_segments),
    marks = .spd_bind(marks, no_marks),
    texts = .spd_guide_texts(refs[shown, ], looks[shown, ], .spd_renumber(contours, shown), xlim, ylim),
    key = .spd_key(x, colors, refs[shown, ], looks[shown, ], pts, pt_looks)
  )
}

# Contours point at rows of the references; keep that true after rows are dropped.
.spd_renumber <- function(contours, shown) {
  lapply(contours, function(p) {
    p$ref <- sum(shown[seq_len(p$ref)])
    p
  })
}

.spd_clamp <- function(z, lim) pmin(pmax(z, lim[1L]), lim[2L])

# Replace stored text and limits by the arguments of plot(); return the object and the arguments left for the frame.
.spd_plot_args <- function(x, args) {
  own <- intersect(names(args), c("x", "y", "type", "log"))
  if (length(own)) stop("`", own[1L], "` cannot be set in `plot()` for a SensitivityPlotData object.", call. = FALSE)
  props <- list()
  for (n in intersect(c("main", "xlab", "ylab", "xlim", "ylim", "zlim"), names(args))) {
    props[[if (n == "main") "title" else n]] <- args[[n]]
  }
  if (length(props)) x <- do.call(S7::set_props, c(list(x), props))
  list(x = x, frame = args[setdiff(names(args), c("main", "xlab", "ylab", "xlim", "ylim", "zlim"))])
}

.spd_wrap <- function(text, width) {
  unlist(lapply(text[nzchar(text)], strwrap, width = width), use.names = FALSE)
}

# Base key, drawn in the right margin.
.spd_draw_key <- function(key, zlab) {
  usr <- graphics::par("usr")
  x0 <- usr[2L] + 0.02 * diff(usr[1:2])
  y0 <- usr[4L]
  lab <- vapply(key$label, function(l) paste(strwrap(l, 26), collapse = "\n"), "")
  graphics::par(xpd = NA)
  if (length(zlab)) {
    graphics::text(x0, y0, paste(zlab, collapse = "\n"), adj = c(0, 1), cex = 0.8)
    y0 <- y0 - graphics::strheight(paste(c(zlab, "M"), collapse = "\n"), cex = 0.8)
  }
  if (nrow(key)) {
    graphics::legend(x0, y0, legend = lab, col = key$col, lty = key$lty, lwd = key$lwd, pch = key$pch, pt.bg = "white",
                     bty = "n", cex = 0.8, xjust = 0, yjust = 1, y.intersp = 1.3)
  }
}

#' @noRd
S7::method(plot, SensitivityPlotData) <- function(x, y, ...) {
  if (!missing(y)) stop("`y` cannot be set in `plot()` for a SensitivityPlotData object.", call. = FALSE)
  a <- .spd_plot_args(x, list(...))
  obj <- a$x
  p <- .spd_prepare(obj)
  zlab <- if (p$type == "surface") .spd_wrap(obj@zlab, 26)

  graphics::plot.new()
  old <- graphics::par(c("mar", "xpd", "new"))
  on.exit(graphics::par(old), add = TRUE)
  line <- graphics::par("csi")
  inches <- function(s, cex) if (length(s)) max(graphics::strwidth(s, units = "inches", cex = cex)) else 0
  fin <- graphics::par("fin")
  left <- if (length(p$rows)) max(2, inches(p$rows, 1) / line + 1.2) + (if (nzchar(obj@ylab)) 1.2 else 0) else 4.2
  key_text <- c(zlab, unlist(lapply(p$key$label, strwrap, width = 26)))
  right <- if (length(key_text)) inches(key_text, 0.8) / line + 3.2 else 1.2
  right <- min(right, 0.45 * fin[1L] / line)
  chars <- floor((fin[1L] - 0.4) / (0.75 * graphics::strwidth("n", units = "inches")))
  foot <- .spd_wrap(c(obj@notes, obj@footer), max(20, chars))
  graphics::par(mar = c(4.2 + 0.9 * length(foot), left, 3.6, right), new = TRUE, xpd = FALSE)
  frame <- list(x = NA, type = "n", xlim = p$xlim, ylim = p$ylim, xlab = obj@xlab, ylab = obj@ylab, main = obj@title,
                xaxs = "i", yaxs = "i")
  if (length(p$rows)) frame$yaxt <- "n"
  if (length(p$rows) && nzchar(obj@ylab)) frame$ylab <- ""
  frame[names(a$frame)] <- a$frame
  do.call(graphics::plot.default, frame)

  if (!is.null(p$edges) && !all(is.na(p$z))) {
    graphics::image(p$edges$x, p$edges$y, matrix(.spd_clamp(p$z, p$zlim), nrow(p$z)), zlim = p$zlim,
                    col = p$palette, add = TRUE)
  }
  for (f in p$fills) {
    graphics::polygon(c(f$x, rev(f$x)), c(f$lower, rev(f$upper)), border = NA,
                      col = grDevices::adjustcolor(f$col, 0.25))
  }
  for (i in seq_len(nrow(p$lines))) {
    l <- p$lines[i, ]
    if (l$axis == "x") {
      graphics::abline(v = l$value, col = l$col, lty = l$lty, lwd = l$lwd)
    } else {
      graphics::abline(h = l$value, col = l$col, lty = l$lty, lwd = l$lwd)
    }
  }
  for (q in p$paths) graphics::lines(q$x, q$y, col = q$col, lty = q$lty, lwd = q$lwd)
  for (i in seq_len(nrow(p$segments))) {
    g <- p$segments[i, ]
    graphics::segments(g$x0, g$y0, g$x1, g$y1, col = g$col, lwd = g$lwd, lend = 1)
  }
  m <- p$marks
  if (nrow(m)) graphics::points(m$x, m$y, pch = m$pch, col = m$col, bg = "white", cex = m$cex)
  if (nrow(p$texts)) graphics::text(p$texts$x, p$texts$y, p$texts$label, col = p$texts$col, cex = 0.7)
  graphics::box()

  if (length(p$rows)) {
    graphics::axis(2, at = seq_along(p$rows), labels = p$rows, las = 1)
    if (nzchar(obj@ylab)) graphics::mtext(obj@ylab, side = 2, line = left - 1.2)
  }
  if (nzchar(obj@subtitle)) graphics::mtext(obj@subtitle, side = 3, line = 0.4, cex = 0.8 * graphics::par("cex"))
  for (i in seq_along(foot)) {
    graphics::mtext(foot[i], side = 1, line = 3.2 + 0.9 * i, cex = 0.75 * graphics::par("cex"), adj = 0)
  }
  .spd_draw_key(p$key, zlab)
  invisible(x)
}

# S7 finds an external generic by its name in the namespace, so this object must be called `autoplot`.
autoplot <- S7::new_external_generic("ggplot2", "autoplot", "object")

# One layer per piece: a piece has one look, and the data of every layer stays in the units of the object.
.spd_gg_layers <- function(p) {
  out <- list()
  add <- function(layer) out[[length(out) + 1L]] <<- layer
  aes <- ggplot2::aes
  if (!is.null(p$edges) && !all(is.na(p$z))) {
    nx <- nrow(p$z)
    ny <- ncol(p$z)
    cells <- data.frame(xmin = rep(p$edges$x[-(nx + 1L)], ny), xmax = rep(p$edges$x[-1L], ny),
                        ymin = rep(p$edges$y[-(ny + 1L)], each = nx), ymax = rep(p$edges$y[-1L], each = nx),
                        z = as.vector(p$z))
    add(ggplot2::geom_rect(aes(xmin = .data$xmin, xmax = .data$xmax, ymin = .data$ymin, ymax = .data$ymax,
                               fill = .data$z),
                           data = cells[!is.na(cells$z), ]))
  }
  for (f in p$fills) {
    add(ggplot2::geom_ribbon(aes(x = .data$x, ymin = .data$lower, ymax = .data$upper),
                             data = as.data.frame(f[c("x", "lower", "upper")]), fill = f$col, alpha = 0.25))
  }
  for (i in seq_len(nrow(p$lines))) {
    l <- p$lines[i, ]
    add(if (l$axis == "x") {
      ggplot2::geom_vline(xintercept = l$value, colour = l$col, linetype = l$lty, linewidth = l$lwd / 2.6)
    } else {
      ggplot2::geom_hline(yintercept = l$value, colour = l$col, linetype = l$lty, linewidth = l$lwd / 2.6)
    })
  }
  for (q in p$paths) {
    add(ggplot2::geom_path(aes(x = .data$x, y = .data$y), data = as.data.frame(q[c("x", "y")]), colour = q$col,
                           linetype = q$lty, linewidth = q$lwd / 2.6))
  }
  if (nrow(p$segments)) {
    add(ggplot2::geom_segment(aes(x = .data$x0, y = .data$y0, xend = .data$x1, yend = .data$y1), data = p$segments,
                              colour = p$segments$col, linewidth = p$segments$lwd / 2.6))
  }
  if (nrow(p$marks)) {
    add(ggplot2::geom_point(aes(x = .data$x, y = .data$y), data = p$marks, colour = p$marks$col, shape = p$marks$pch,
                            size = 2 * p$marks$cex, fill = "white"))
  }
  if (nrow(p$texts)) {
    add(ggplot2::geom_text(aes(x = .data$x, y = .data$y, label = .data$label), data = p$texts,
                           colour = p$texts$col, size = 2.8))
  }
  out
}

# The key: two invisible layers carry the entries, and the guide overrides their look.
.spd_gg_key <- function(p) {
  k <- p$key
  if (!nrow(k)) return(list())
  k$id <- factor(seq_len(nrow(k)))
  k$x <- mean(p$xlim)
  k$y <- mean(p$ylim)
  has <- function(v) ifelse(is.na(v), 0, v)
  list(
    ggplot2::geom_segment(ggplot2::aes(x = .data$x, y = .data$y, xend = .data$x, yend = .data$y, colour = .data$id),
                          data = k, alpha = 0, show.legend = TRUE),
    ggplot2::geom_point(ggplot2::aes(x = .data$x, y = .data$y, colour = .data$id), data = k, alpha = 0,
                        show.legend = TRUE),
    ggplot2::scale_colour_manual(
      name = NULL, values = k$col, labels = k$label,
      guide = ggplot2::guide_legend(override.aes = list(alpha = 1, linetype = has(k$lty), linewidth = has(k$lwd) / 2.6,
                                                        shape = k$pch, fill = "white", size = 2.4))
    )
  )
}

#' @noRd
S7::method(autoplot, SensitivityPlotData) <- function(object, ...) {
  p <- .spd_prepare(object)
  blank <- function(s) if (nzchar(s)) s
  foot <- .spd_wrap(c(object@notes, object@footer), 95L)
  g <- ggplot2::ggplot() + .spd_gg_layers(p) + .spd_gg_key(p) +
    ggplot2::coord_cartesian(xlim = p$xlim, ylim = p$ylim, expand = FALSE) +
    ggplot2::labs(title = blank(object@title), subtitle = blank(object@subtitle), x = blank(object@xlab),
                  y = blank(object@ylab), caption = if (length(foot)) paste(foot, collapse = "\n")) +
    ggplot2::theme_bw() +
    ggplot2::theme(panel.grid.minor = ggplot2::element_blank(), plot.caption = ggplot2::element_text(hjust = 0),
                   plot.caption.position = "plot", legend.key.width = ggplot2::unit(2, "lines"))
  if (!is.null(p$edges)) {
    g <- g + ggplot2::scale_fill_gradientn(name = blank(object@zlab), colours = p$palette, limits = p$zlim,
                                           oob = function(x, range) .spd_clamp(x, range))
  }
  if (length(p$rows)) g <- g + ggplot2::scale_y_continuous(breaks = seq_along(p$rows), labels = p$rows)
  g
}
