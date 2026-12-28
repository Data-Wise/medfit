# Drawing a SensitivityPlotData. .spd_prepare() works out everything that is drawn (limits, cells, contours, looks,
# key); plot() and autoplot() only render its result, so the two cannot disagree.

.spd_series_colors <- function(n) {
  if (n > 7L) return(grDevices::hcl.colors(n, "Dark 3"))
  c("#0072B2", "#E69F00", "#009E73", "#CC79A7", "#56B4E9", "#7F3C8D", "#8C564B")[seq_len(n)]
}

# 256 colors over `zlim`. With a midpoint, the neutral color sits at the midpoint wherever `zlim` puts it.
.spd_palette <- function(zlim, midpoint) {
  if (is.null(midpoint)) return(grDevices::hcl.colors(256, "Blues 3", rev = TRUE))
  half <- max(abs(zlim - midpoint))
  at <- (seq(zlim[1L], zlim[2L], length.out = 256) - midpoint) / (2 * half) + 0.5
  grDevices::hcl.colors(255, "Blue-Red 3")[1 + round(254 * at)]
}

# A cell without a value. White is the neutral color.
.spd_no_value <- "gray80"

# Two limits around the finite values of `v`, padded by `pad` of the width, never of zero width.
.spd_range <- function(v, pad = 0.05) {
  v <- v[is.finite(v)]
  if (!length(v)) return(c(0, 1))
  r <- range(v)
  w <- diff(r)
  if (w <= 1e-8 * max(abs(r))) return(r + c(-0.05, 0.05) * if (any(r != 0)) max(abs(r)) else 1)
  r + c(-pad, pad) * w
}

# Axis ticks inside `lim`, always with the values in `keep` (no effect, the midpoint); a tick too close to one gives
# way.
.spd_ticks <- function(lim, keep = numeric()) {
  inside <- function(v) v[v >= lim[1L] & v <= lim[2L]]
  keep <- unique(inside(keep))
  even <- pretty(lim, 5)
  at <- inside(even)
  for (k in keep) at <- at[abs(at - k) > 0.6 * diff(even)[1L]]
  sort(c(at, keep))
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
      i <- i[order(d$x[i])]                                            # as geom_ribbon() does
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

# The first series of a label is a thick bar with a marker at each end. The others are thin whiskers behind it: a tick
# marks a closed end, a small open circle an open one.
.spd_interval_layers <- function(iv, rows, colors) {
  bars <- list()
  whiskers <- list()
  marks <- list()
  for (i in which(!is.na(iv$lower))) {
    y <- match(iv$label[i], rows)
    first <- match(iv$series[i], unique(iv$series[iv$label == iv$label[i]])) == 1L
    col <- if (is.na(iv$series[i])) "black" else colors[[iv$series[i]]]
    end <- c(iv$lower[i], iv$upper[i])
    closed <- c(iv$lower_closed[i], iv$upper_closed[i])
    if (first) {
      bars <- c(bars, list(data.frame(x0 = end[1L], y0 = y, x1 = end[2L], y1 = y, col = col, lwd = 4)))
      marks <- c(marks, list(data.frame(x = end, y = y, col = col, pch = ifelse(closed, 19, 21), cex = 1.4,
                                        kind = "end")))
    } else {
      ticks <- end[closed]
      whiskers <- c(whiskers, list(data.frame(x0 = c(end[1L], ticks), y0 = c(y, rep(y - 0.06, length(ticks))),
                                              x1 = c(end[2L], ticks), y1 = c(y, rep(y + 0.06, length(ticks))),
                                              col = col, lwd = 1.8)))
      if (!all(closed)) {
        marks <- c(marks, list(data.frame(x = end[!closed], y = y, col = col, pch = 21, cex = 0.9, kind = "end")))
      }
    }
  }
  list(segments = c(whiskers, bars), marks = marks)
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

# Where each guide prints its value: at the end of a line; on a contour, in the middle of the longest piece, or as far
# as possible from the values already placed. A value that would cover a marker (`taken`) moves along its line or
# contour to a free place, or to the one with the most room. A value that would still overlap another is left out.
.spd_guide_texts <- function(refs, looks, contours, xlim, ylim, which_refs, taken) {
  out <- data.frame(x = numeric(), y = numeric(), label = character(), col = character(), ref = integer())
  gap <- function(x, y) {                                              # distance to the nearest value, in panel units
    if (!nrow(out)) return(rep(Inf, length(x)))
    vapply(seq_along(x), function(k) {
      min(sqrt(((x[k] - out$x) / diff(xlim))^2 + ((y[k] - out$y) / diff(ylim))^2))
    }, 0)
  }
  # 1 where a value is clear of every marker, less where it is not. A value is wider than tall.
  room <- function(x, y) {
    vapply(seq_along(x), function(k) {
      min(1, pmax(abs(x[k] - taken$x) / (0.16 * diff(xlim)), abs(y[k] - taken$y) / (0.08 * diff(ylim))))
    }, 0)
  }
  along <- function(i, back) {                                         # places on a line, from its end
    if (refs$axis[i] == "x") return(data.frame(x = refs$value[i], y = ylim[2L] - back * diff(ylim)))
    data.frame(x = xlim[2L] - back * diff(xlim), y = refs$value[i])
  }
  moves <- vapply(which_refs, function(i) refs$axis[i] != "z" && do.call(room, along(i, 0.04)) < 1, NA)
  for (i in c(which_refs[!moves], which_refs[moves])) {                # a value that moves gives way to the others
    if (refs$axis[i] == "z") {
      mine <- Filter(function(p) p$ref == i, contours)
      mine <- mine[order(-vapply(mine, function(p) length(p$x), 1L))]
      first <- mine[[1L]]
      m <- (length(first$x) + 1L) %/% 2L
      if (room(first$x[m], first$y[m]) < 1) m <- order(abs(seq_along(first$x) - m))
      all <- do.call(rbind, lapply(mine, function(p) as.data.frame(p[c("x", "y")])))
      at <- rbind(data.frame(x = first$x[m], y = first$y[m]), all)
      at <- at[at$x >= xlim[1L] & at$x <= xlim[2L] & at$y >= ylim[1L] & at$y <= ylim[2L], ]
    } else {
      at <- along(i, if (i %in% which_refs[moves]) seq(0.04, 0.96, by = 0.01) else 0.04)
      at <- at[gap(at$x, at$y) >= 0.1, ]
    }
    if (!nrow(at)) next
    free <- room(at$x, at$y)
    at <- at[free == max(free), ]
    d <- gap(at$x, at$y)
    k <- if (refs$axis[i] == "z") which.max(d) else 1L
    if (d[k] < 0.1) next
    out <- rbind(out, data.frame(x = at$x[k], y = at$y[k], label = format(refs$value[i], digits = 4),
                                 col = looks$col[i], ref = i))
  }
  out
}

# The key: one entry per series, then one per distinct label of the references and points that are drawn.
.spd_key <- function(x, colors, refs, ref_looks, points, point_looks) {
  one <- function(label, col, lty = NA, lwd = NA, pch = NA, band = FALSE) {
    data.frame(label = label, col = col, lty = lty, lwd = lwd, pch = pch, band = band)
  }
  rows <- list()
  cv <- x@curves
  for (s in names(colors)) {
    if (s %in% x@intervals$series) {
      mine <- x@intervals[x@intervals$series %in% s, ]
      first <- match(s, unique(x@intervals$series[x@intervals$label == mine$label[1L]])) == 1L
      rows <- c(rows, list(one(s, colors[[s]], 1, if (first) 4 else 1.8, if (first) 19 else NA)))
    } else if (s %in% cv$series) {
      role <- c(intersect("data", cv$role[cv$series == s]), cv$role[cv$series == s])[1L]
      look <- .spd_look(role, s, colors, series_wins = FALSE)
      rows <- c(rows, list(one(s, look$col, look$lty, look$lwd, band = s %in% x@bands$series)))
    } else if (s %in% x@bands$series) {
      rows <- c(rows, list(one(s, colors[[s]], band = TRUE)))
    } else if (s %in% c(refs$series, points$series)) {
      rows <- c(rows, list(one(s, colors[[s]], pch = 15)))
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
  z <- x@surface$z
  if (anyNA(z) && !all(is.na(z))) seen[["no value"]] <- one("no value", .spd_no_value, pch = 15)
  out <- .spd_bind(c(rows, unname(seen)), one(character(), character(), numeric(), numeric(), numeric(), logical()))
  rownames(out) <- NULL
  out
}

.spd_prepare <- function(x) {
  all_series <- unique(c(x@curves$series[x@curves$role == "data"], x@curves$series, x@bands$series, x@intervals$series,
                         x@references$series, x@points$series))
  all_series <- all_series[!is.na(all_series)]
  colors <- stats::setNames(.spd_series_colors(length(all_series)), all_series)
  rows <- unique(x@intervals$label)
  s <- x@surface
  refs <- x@references
  looks <- .spd_look(refs$role, refs$series, colors)
  pts <- x@points
  pt_looks <- .spd_look(pts$role, pts$series, colors)

  a <- .spd_curve_layers(x, colors)
  b <- .spd_interval_layers(x@intervals, rows, colors)
  edges <- if (!is.null(s)) list(x = .spd_edges(s$x), y = .spd_edges(s$y))
  given <- function(v) v + c(-0.04, 0.04) * diff(v)
  if (length(x@xlim)) {
    xlim <- given(x@xlim)
  } else {
    xlim <- .spd_range(c(x@curves$x, x@bands$x, x@intervals$lower, x@intervals$upper, edges$x, pts$x,
                         refs$value[refs$axis == "x"]))
  }
  if (length(x@ylim)) {
    ylim <- given(x@ylim)
  } else {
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
  seen <- pts$x >= xlim[1L] & pts$x <= xlim[2L] & pts$y >= ylim[1L] & pts$y <= ylim[2L]
  marks <- c(a$marks, b$marks, if (nrow(pts)) {
    list(data.frame(x = pts$x, y = pts$y, col = pt_looks$col, pch = pt_looks$pch, cex = 1.3, kind = "point"))
  })
  no_segments <- data.frame(x0 = numeric(), y0 = numeric(), x1 = numeric(), y1 = numeric(), col = character(),
                            lwd = numeric())
  no_marks <- data.frame(x = numeric(), y = numeric(), col = character(), pch = numeric(), cex = numeric(),
                         kind = character())
  marks <- .spd_bind(marks, no_marks)
  segments <- .spd_bind(c(a$segments, b$segments), no_segments)
  tick <- segments[segments$x0 == segments$x1, ]                       # the closed end of a whisker
  taken <- data.frame(x = c(marks$x, tick$x0), y = c(marks$y, (tick$y0 + tick$y1) / 2))
  texts <- .spd_guide_texts(refs, looks, contours, xlim, ylim, which(shown & refs$role == "guide"), taken)
  # a guide says nothing without its value
  keep <- refs$role != "guide" | seq_len(nrow(refs)) %in% texts$ref
  contours <- Filter(function(p) keep[p$ref], contours)
  lines <- cbind(refs[c("axis", "value")], looks[c("col", "lty", "lwd")])[inside & keep, ]
  list(
    type = x@type, xlim = xlim, ylim = ylim, zlim = zlim, edges = edges, z = s$z, rows = rows,
    palette = if (!is.null(s)) .spd_palette(zlim, s$midpoint),
    ticks = list(
      x = .spd_ticks(xlim, refs$value[refs$axis == "x" & refs$role == "null"]),
      y = if (!length(rows)) .spd_ticks(ylim, refs$value[refs$axis == "y" & refs$role == "null"]),
      z = if (!is.null(s)) .spd_ticks(zlim, c(s$midpoint, refs$value[refs$axis == "z" & refs$role == "null"]))
    ),
    fills = a$fills, lines = lines, paths = c(contours, a$paths),
    segments = segments,
    marks = marks,
    texts = texts,
    key = .spd_key(x, colors, refs[shown, ], looks[shown, ], pts[seen, ], pt_looks[seen, ])
  )
}

.spd_clamp <- function(z, lim) pmin(pmax(z, lim[1L]), lim[2L])

# Replace stored text and limits by the arguments of plot(); return the object and the arguments left for the frame.
.spd_plot_args <- function(x, args) {
  own <- intersect(names(args), c("x", "y", "type", "log"))
  if (length(own)) stop("`", own[1L], "` cannot be set in `plot()` for a SensitivityPlotData object.", call. = FALSE)
  props <- list()
  for (n in intersect(c("main", "xlab", "ylab", "xlim", "ylim", "zlim"), names(args))) {
    empty <- if (n %in% c("xlim", "ylim", "zlim")) numeric() else ""    # NULL clears, as in base plots
    props[[if (n == "main") "title" else n]] <- if (is.null(args[[n]])) empty else args[[n]]
  }
  if (length(props)) x <- do.call(S7::set_props, c(list(x), props))
  list(x = x, frame = args[setdiff(names(args), c("main", "xlab", "ylab", "xlim", "ylim", "zlim"))])
}

.spd_wrap <- function(text, width) {
  unlist(lapply(text[nzchar(text)], strwrap, width = width), use.names = FALSE)
}

# Wrap `text` to `width` inches at size `cex`; make it smaller, down to half, when a single word is still too wide.
.spd_fit <- function(text, width, cex) {
  if (!length(text)) return(list(text = character(), cex = cex, width = 0))
  wide <- function(s, cex) max(graphics::strwidth(s, units = "inches", cex = cex))
  chars <- max(4, floor(width / graphics::strwidth("n", units = "inches", cex = cex)) + 1)
  text <- vapply(text, function(s) paste(strwrap(s, chars), collapse = "\n"), "", USE.NAMES = FALSE)
  cex <- cex * max(0.5, min(1, width / max(wide(text, cex), 1e-6)))
  list(text = text, cex = cex, width = wide(text, cex))
}

# Sizes of the margins, in lines. The panel keeps at least 40% of the width and a quarter of the height of the figure.
.spd_layout <- function(p, obj) {
  line <- graphics::par("csi")
  fin <- graphics::par("fin")
  rows <- .spd_fit(p$rows, 0.25 * fin[1L], 1)
  beside_y <- if (length(p$rows)) rows$width else max(graphics::strwidth(format(p$ticks$y), units = "inches"))
  left <- max(2, beside_y / line + 1.2) + (if (nzchar(obj@ylab)) 1.4 else 0)
  symbols <- min(2.8 * line, 0.12 * fin[1L])
  chars <- floor((fin[1L] - 0.4) / graphics::strwidth("n", units = "inches", cex = 0.75))
  foot <- .spd_wrap(c(obj@notes, obj@footer), max(20, chars))
  room <- 0.75 * fin[2L] / line - 3.6 - 4.2
  step <- if (length(foot)) min(0.9, room / length(foot)) else 0.9
  if (step < 0.45) {
    stop("The notes need more height than the figure has. Use a taller device or fewer notes.", call. = FALSE)
  }
  bottom <- 4.2 + step * length(foot)
  # the key and the color scale: as large as the width and the height beside the panel allow
  width <- max(0.6 * fin[1L] - left * line - symbols - 0.4 * line, 0.1 * fin[1L])
  has_bar <- !is.null(p$z) && !all(is.na(p$z))
  room <- fin[2L] - (3.6 + bottom - 1) * line
  for (cex in seq(0.8, 0.4, by = -0.05)) {
    key <- .spd_fit(p$key$label, width, cex)
    zlab <- .spd_fit(if (has_bar && nzchar(obj@zlab)) obj@zlab, width + symbols, cex)
    # with a gap above the title of the color scale and one below it
    fixed <- sum(.spd_key_heights(c(key$text, zlab$text), cex)) + (if (has_bar) 0.8 * line * cex else 0)
    if (fixed + (if (has_bar) 5 * line * cex else 0) <= room) break
  }
  bar <- NULL
  if (has_bar) {
    bar <- list(height = max(min(room - fixed - 0.5 * line * cex, 1.4), 3 * line * cex), ticks = p$ticks$z,
                labels = format(p$ticks$z), cex = cex)
    bar$width <- 0.9 * line * cex + 0.5 * line * cex + max(graphics::strwidth(bar$labels, units = "inches", cex = cex))
  }
  beside <- max(if (length(key$text)) key$width + symbols, zlab$width, bar$width, 0)
  right <- if (beside > 0) beside / line + 0.9 else 1.2
  list(mar = c(bottom, left, 3.6, right), rows = rows, key = key, zlab = zlab, bar = bar, foot = foot, step = step,
       symbols = symbols, beside = beside, tall = fixed + (if (has_bar) bar$height else 0))
}

# Text above the panel: centered on it, moved or shrunk just enough to stay inside the figure.
.spd_head <- function(text, line, cex, font) {
  if (!nzchar(text)) return(invisible())
  fin <- graphics::par("fin")[1L]
  mai <- graphics::par("mai")
  width <- function(cex) graphics::strwidth(text, units = "inches", cex = cex, font = font)
  cex <- cex * min(1, 0.96 * fin / width(cex))
  half <- width(cex) / 2
  center <- min(max(mai[2L] + graphics::par("pin")[1L] / 2, half + 0.02 * fin), 0.98 * fin - half)
  at <- graphics::grconvertX(center / fin, "nfc", "user")
  graphics::mtext(text, side = 3, line = line, at = at, cex = cex * graphics::par("cex"), font = font)
}

# Height of each key entry in inches: its lines of text and a small gap.
.spd_key_heights <- function(text, cex) {
  (lengths(strsplit(text, "\n", fixed = TRUE)) + 0.45) * graphics::par("csi") * cex
}

# Base key and color scale, drawn in the right margin. legend() gives every entry the height of the tallest one, so it
# is not used.
.spd_draw_key <- function(p, lay) {
  key <- p$key
  line <- graphics::par("csi")
  pin <- graphics::par("pin")
  usr <- graphics::par("usr")
  at_x <- function(inches) usr[2L] + (0.3 * line + inches) * diff(usr[1:2]) / pin[1L]
  at_y <- function(inches) usr[4L] - inches * diff(usr[3:4]) / pin[2L]
  graphics::par(xpd = NA)
  cex <- lay$key$cex
  used <- 0
  if (nrow(key)) {
    tall <- .spd_key_heights(lay$key$text, cex)
    used <- sum(tall)
    down <- cumsum(tall) - tall / 2
    y <- at_y(down)
    k <- key$band
    if (any(k)) {
      half <- 0.4 * line * cex
      graphics::rect(at_x(0), at_y(down[k] + half), at_x(0.8 * lay$symbols), at_y(down[k] - half), border = NA,
                     col = grDevices::adjustcolor(key$col[k], 0.25))
    }
    k <- !is.na(key$lty)
    if (any(k)) {
      graphics::segments(at_x(0), y[k], at_x(0.8 * lay$symbols), y[k], col = key$col[k], lty = key$lty[k],
                         lwd = key$lwd[k], lend = 1)
    }
    k <- !is.na(key$pch)
    if (any(k)) {
      graphics::points(rep(at_x(0.4 * lay$symbols), sum(k)), y[k], pch = key$pch[k], col = key$col[k], bg = "white")
    }
    graphics::text(rep(at_x(lay$symbols), length(y)), y, lay$key$text, adj = c(0, 0.5), cex = cex)
  }
  bar <- lay$bar
  if (is.null(bar)) return(invisible())
  gap <- 0.4 * line * bar$cex
  used <- used + gap
  if (length(lay$zlab$text)) {
    tall <- .spd_key_heights(lay$zlab$text, lay$zlab$cex)
    graphics::text(at_x(0), at_y(used + tall / 2), lay$zlab$text, adj = c(0, 0.5), cex = lay$zlab$cex)
    used <- used + tall
  }
  low <- used + gap + bar$height
  step <- seq(0, 1, length.out = length(p$palette) + 1L)
  wide <- 0.9 * line * bar$cex
  graphics::rect(at_x(0), at_y(low - bar$height * step[-length(step)]), at_x(wide), at_y(low - bar$height * step[-1L]),
                 col = p$palette, border = NA)
  y <- at_y(low - bar$height * (bar$ticks - p$zlim[1L]) / diff(p$zlim))
  graphics::segments(at_x(wide), y, at_x(wide + 0.2 * line * bar$cex), y)
  graphics::text(rep(at_x(wide + 0.4 * line * bar$cex), length(y)), y, bar$labels, adj = c(0, 0.5), cex = bar$cex)
}

#' @noRd
S7::method(plot, SensitivityPlotData) <- function(x, y, ...) {
  if (!missing(y)) stop("`y` cannot be set in `plot()` for a SensitivityPlotData object.", call. = FALSE)
  a <- .spd_plot_args(x, list(...))
  obj <- a$x
  p <- .spd_prepare(obj)

  graphics::plot.new()
  old <- graphics::par(c("mar", "xpd", "new"))
  on.exit(graphics::par(old), add = TRUE)
  lay <- .spd_layout(p, obj)
  graphics::par(mar = lay$mar, new = TRUE, xpd = FALSE)
  frame <- list(x = NA, type = "n", xlim = p$xlim, ylim = p$ylim, xlab = obj@xlab, ylab = "",
                xaxs = "i", yaxs = "i")
  # an axis title longer than the figure is made smaller
  mai <- graphics::par("mai")
  room <- c(2 * min(mai[2L], mai[4L]) + graphics::par("pin")[1L],
            2 * min(mai[1L], 0.4 * mai[3L]) + graphics::par("pin")[2L])
  long <- graphics::strwidth(c(obj@xlab, obj@ylab), units = "inches")
  frame$cex.lab <- max(0.5, min(1, room / pmax(long, 1e-6)))
  frame[names(a$frame)] <- a$frame
  axis_on <- function(name) !isFALSE(frame$axes) && !identical(frame[[name]], "n")
  show_axis <- c(x = axis_on("xaxt"), y = axis_on("yaxt"))
  frame[c("xaxt", "yaxt")] <- "n"
  do.call(graphics::plot.default, frame)
  if (is.null(p$z)) {
    graphics::abline(v = p$ticks$x, h = if (length(p$rows)) seq_along(p$rows) else p$ticks$y, col = "gray92", lwd = 0.8)
  }

  if (!is.null(p$edges) && !all(is.na(p$z))) {
    graphics::image(p$edges$x, p$edges$y, matrix(.spd_clamp(p$z, p$zlim), nrow(p$z)), zlim = p$zlim,
                    col = p$palette, add = TRUE)
    if (anyNA(p$z)) {
      graphics::image(p$edges$x, p$edges$y, matrix(ifelse(is.na(p$z), 1, NA), nrow(p$z)), col = .spd_no_value,
                      add = TRUE)
    }
  }
  for (f in p$fills) {
    graphics::polygon(c(f$x, rev(f$x)), c(f$lower, rev(f$upper)), border = NA,
                      col = grDevices::adjustcolor(f$col, 0.25))
  }
  graphics::box()
  for (i in seq_len(nrow(p$lines))) {
    l <- p$lines[i, ]
    if (l$axis == "x") {
      graphics::abline(v = l$value, col = l$col, lty = l$lty, lwd = l$lwd)
    } else {
      graphics::abline(h = l$value, col = l$col, lty = l$lty, lwd = l$lwd)
    }
  }
  for (q in p$paths) {
    # a white line underneath keeps every color readable on a surface
    if (!is.null(p$z)) graphics::lines(q$x, q$y, col = grDevices::adjustcolor("white", 0.6), lwd = q$lwd + 2)
    graphics::lines(q$x, q$y, col = q$col, lty = q$lty, lwd = q$lwd)
  }
  for (i in seq_len(nrow(p$segments))) {
    g <- p$segments[i, ]
    graphics::segments(g$x0, g$y0, g$x1, g$y1, col = g$col, lwd = g$lwd, lend = 1)
  }
  m <- p$marks
  if (nrow(m)) graphics::points(m$x, m$y, pch = m$pch, col = m$col, bg = "white", cex = m$cex)
  g <- p$texts
  if (nrow(g)) {
    w <- graphics::strwidth(g$label, cex = 0.7) * 0.6
    h <- graphics::strheight(g$label, cex = 0.7) * 0.8
    graphics::rect(g$x - w, g$y - h, g$x + w, g$y + h, col = grDevices::adjustcolor("white", 0.7), border = NA)
    graphics::text(g$x, g$y, g$label, col = g$col, cex = 0.7)
  }

  cex_axis <- if (is.null(a$frame$cex.axis)) graphics::par("cex.axis") else a$frame$cex.axis
  if (show_axis[["x"]]) graphics::axis(1, at = p$ticks$x, labels = format(p$ticks$x), cex.axis = cex_axis)
  if (show_axis[["y"]] && length(p$rows)) {
    graphics::axis(2, at = seq_along(p$rows), labels = lay$rows$text, las = 1, cex.axis = lay$rows$cex)
  } else if (show_axis[["y"]]) {
    graphics::axis(2, at = p$ticks$y, labels = format(p$ticks$y), las = 1, cex.axis = cex_axis)
  }
  if (nzchar(obj@ylab)) {
    graphics::mtext(obj@ylab, side = 2, line = lay$mar[2L] - 1.2, cex = frame$cex.lab * graphics::par("cex"))
  }
  cex_main <- if (is.null(a$frame$cex.main)) graphics::par("cex.main") else a$frame$cex.main
  .spd_head(obj@title, 1.6, cex_main, graphics::par("font.main"))
  .spd_head(obj@subtitle, 0.4, 0.8, 1)
  foot_cex <- 0.75 * min(1, lay$step / 0.75) * graphics::par("cex")
  foot_at <- graphics::grconvertX(0.2 / graphics::par("fin")[1L], "nfc", "user")
  for (i in seq_along(lay$foot)) {
    graphics::mtext(lay$foot[i], side = 1, line = 3.2 + lay$step * i, cex = foot_cex, at = foot_at, adj = 0)
  }
  .spd_draw_key(p, lay)
  invisible(x)
}

# S7 finds an external generic by its name in the namespace, so this object must be called `autoplot`.
autoplot <- S7::new_external_generic("ggplot2", "autoplot", "object")

# One layer per piece: a piece has one look, and the data of every layer stays in the units of the object.
.spd_gg_layers <- function(p) {
  out <- list()
  aes <- ggplot2::aes
  if (!is.null(p$edges) && !all(is.na(p$z))) {
    nx <- nrow(p$z)
    ny <- ncol(p$z)
    cells <- data.frame(xmin = rep(p$edges$x[-(nx + 1L)], ny), xmax = rep(p$edges$x[-1L], ny),
                        ymin = rep(p$edges$y[-(ny + 1L)], each = nx), ymax = rep(p$edges$y[-1L], each = nx),
                        z = as.vector(p$z))
    out <- c(out, ggplot2::geom_rect(aes(xmin = .data$xmin, xmax = .data$xmax, ymin = .data$ymin, ymax = .data$ymax,
                                         fill = .data$z),
                                     data = cells[!is.na(cells$z), ]))
    if (anyNA(cells$z)) {
      out <- c(out, ggplot2::geom_rect(aes(xmin = .data$xmin, xmax = .data$xmax, ymin = .data$ymin, ymax = .data$ymax),
                                       data = cells[is.na(cells$z), ], fill = .spd_no_value))
    }
  }
  for (f in p$fills) {
    out <- c(out, ggplot2::geom_ribbon(aes(x = .data$x, ymin = .data$lower, ymax = .data$upper),
                                       data = as.data.frame(f[c("x", "lower", "upper")]), fill = f$col, alpha = 0.25))
  }
  for (i in seq_len(nrow(p$lines))) {
    l <- p$lines[i, ]
    out <- c(out, if (l$axis == "x") {
      ggplot2::geom_vline(xintercept = l$value, colour = l$col, linetype = l$lty, linewidth = l$lwd / 2.6)
    } else {
      ggplot2::geom_hline(yintercept = l$value, colour = l$col, linetype = l$lty, linewidth = l$lwd / 2.6)
    })
  }
  for (q in p$paths) {
    if (!is.null(p$z)) {
      out <- c(out, ggplot2::geom_path(aes(x = .data$x, y = .data$y), data = as.data.frame(q[c("x", "y")]),
                                       colour = "white", alpha = 0.6, linewidth = (q$lwd + 2) / 2.6))
    }
    out <- c(out, ggplot2::geom_path(aes(x = .data$x, y = .data$y), data = as.data.frame(q[c("x", "y")]),
                                     colour = q$col, linetype = q$lty, linewidth = q$lwd / 2.6))
  }
  if (nrow(p$segments)) {
    out <- c(out, ggplot2::geom_segment(aes(x = .data$x0, y = .data$y0, xend = .data$x1, yend = .data$y1),
                                        data = p$segments, colour = p$segments$col, linewidth = p$segments$lwd / 2.6))
  }
  if (nrow(p$marks)) {
    out <- c(out, ggplot2::geom_point(aes(x = .data$x, y = .data$y), data = p$marks, colour = p$marks$col,
                                      shape = p$marks$pch, size = 2 * p$marks$cex, fill = "white"))
  }
  if (nrow(p$texts)) {
    out <- c(out, ggplot2::geom_point(aes(x = .data$x, y = .data$y), data = p$texts, colour = "white", shape = 15,
                                      size = 5.5, alpha = 0.7))
    out <- c(out, ggplot2::geom_text(aes(x = .data$x, y = .data$y, label = .data$label), data = p$texts,
                                     colour = p$texts$col, size = 2.8))
  }
  out
}

# A color at 25% on white, the look of a band, without transparency.
.spd_tint <- function(col) {
  m <- 255 - 0.25 * (255 - grDevices::col2rgb(col))
  grDevices::rgb(m[1L, ], m[2L, ], m[3L, ], maxColorValue = 255)
}

# The key: three invisible layers carry the entries, and the guide overrides their look.
.spd_gg_key <- function(p) {
  k <- p$key
  if (!nrow(k)) return(list())
  k$id <- factor(seq_len(nrow(k)))
  k$x <- mean(p$xlim)
  k$y <- mean(p$ylim)
  has <- function(v) ifelse(is.na(v), 0, v)
  look <- list(alpha = 1, linetype = has(k$lty), linewidth = has(k$lwd) / 2.6, shape = k$pch, size = 2.4,
               fill = ifelse(k$band, .spd_tint(k$col), "white"))
  list(
    ggplot2::geom_rect(ggplot2::aes(xmin = .data$x, xmax = .data$x, ymin = .data$y, ymax = .data$y, colour = .data$id),
                       data = k, alpha = 0, linetype = 0, show.legend = TRUE, key_glyph = "rect"),
    ggplot2::geom_segment(ggplot2::aes(x = .data$x, y = .data$y, xend = .data$x, yend = .data$y, colour = .data$id),
                          data = k, alpha = 0, show.legend = TRUE),
    ggplot2::geom_point(ggplot2::aes(x = .data$x, y = .data$y, colour = .data$id), data = k, alpha = 0,
                        show.legend = TRUE),
    ggplot2::scale_colour_manual(
      name = NULL, values = k$col, labels = k$label,
      guide = ggplot2::guide_legend(override.aes = look, order = 1L)
    )
  )
}

#' @noRd
S7::method(autoplot, SensitivityPlotData) <- function(object, ...) {
  p <- .spd_prepare(object)
  blank <- function(s) if (nzchar(s)) s
  foot <- .spd_wrap(c(object@notes, object@footer), 60L)
  # ggplot2 cuts off a long line; at the default sizes ordinary text of these widths fits in a figure 4.5 inches wide
  wrap <- function(s, width) {
    if (nzchar(s)) paste(.spd_wrap(strsplit(s, "\n", fixed = TRUE)[[1L]], width), collapse = "\n")
  }
  g <- ggplot2::ggplot() + .spd_gg_layers(p) + .spd_gg_key(p) +
    ggplot2::coord_cartesian(xlim = p$xlim, ylim = p$ylim, expand = FALSE) +
    ggplot2::labs(title = wrap(object@title, 48L), subtitle = wrap(object@subtitle, 60L), x = blank(object@xlab),
                  y = blank(object@ylab), caption = if (length(foot)) paste(foot, collapse = "\n")) +
    ggplot2::theme_bw() +
    ggplot2::theme(panel.grid.minor = ggplot2::element_blank(), plot.caption = ggplot2::element_text(hjust = 0),
                   plot.caption.position = "plot", plot.title.position = "plot",
                   legend.key.width = ggplot2::unit(2, "lines"))
  if (!is.null(p$edges)) {
    g <- g + ggplot2::scale_fill_gradientn(name = blank(object@zlab), colours = p$palette, limits = p$zlim,
                                           breaks = p$ticks$z,
                                           guide = ggplot2::guide_colourbar(order = 2L),   # below the key, as in plot()
                                           oob = function(x, range) .spd_clamp(x, range))
  }
  g <- g + ggplot2::scale_x_continuous(breaks = p$ticks$x, labels = format(p$ticks$x))
  g + if (length(p$rows)) {
    ggplot2::scale_y_continuous(breaks = seq_along(p$rows), labels = p$rows)
  } else {
    ggplot2::scale_y_continuous(breaks = p$ticks$y, labels = format(p$ticks$y))
  }
}
