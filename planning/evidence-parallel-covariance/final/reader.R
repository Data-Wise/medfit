# Prototype: reads residual_cov from the parse tree; evaluates nothing.
rc_num <- function(e) { # literal number, with sign and parentheses, else NULL
  if (is.numeric(e) && length(e) == 1L && is.finite(e)) return(as.numeric(e))
  if (is.call(e) && length(e) == 2L && is.symbol(e[[1]])) {
    v <- rc_num(e[[2]]); if (is.null(v)) return(NULL)
    return(switch(as.character(e[[1]]), "(" = v, "-" = -v, "+" = v, NULL))
  }
  NULL
}
rc_is <- function(e, op, n) is.call(e) && identical(e[[1]], as.name(op)) && length(e) == n
rc_txt <- function(f) gsub("~ ~", "~~ ", paste(deparse(f, 500L), collapse = " "), fixed = TRUE)
rc_stop <- function(f, why) stop("residual_cov: ", why, " in `", rc_txt(f), "`", call. = FALSE)
rc_terms <- function(e) { while (rc_is(e, "(", 2) ) e <- e[[2]]
  if (rc_is(e, "+", 3)) c(rc_terms(e[[2]]), rc_terms(e[[3]])) else list(e) }
rc_one <- function(f, med, others) {
  if (!rc_is(f, "~", 3)) rc_stop(f, "needs a mediator on each side of ~~")
  if (!rc_is(f[[3]], "~", 2)) rc_stop(f, "one tilde is a regression; write ~~")
  if (rc_is(f[[2]], "~", 3) || rc_is(f[[2]], "~", 2)) rc_stop(f, "one ~~ per statement; use list(M1 ~~ M2, M2 ~~ M3)")
  l <- f[[2]]; if (!is.symbol(l)) rc_stop(f, "the left side must be one mediator")
  r <- f[[3]][[2]]; if (rc_is(r, "~", 2)) rc_stop(f, "three tildes")
  out <- lapply(rc_terms(r), function(t) {
    val <- NA_real_
    if (rc_is(t, "*", 3)) {
      v <- rc_num(t[[2]])
      if (is.null(v)) {
        if (!is.null(rc_num(t[[3]]))) rc_stop(f, "write the number before the mediator, 0*M2")
        if (is.symbol(t[[2]])) rc_stop(f, paste0("'", t[[2]], "' is a label in SEM text, not a number; write the number, or fit labels with fit_sem()"))
        rc_stop(f, "only a number can stand before *")
      }
      val <- v; t <- t[[3]]
    }
    if (!is.symbol(t)) rc_stop(f, "unsupported term")
    p <- c(as.character(l), as.character(t))
    if (p[1] == p[2]) rc_stop(f, "a variance, not a covariance")
    bad <- setdiff(p, med)
    if (length(bad)) rc_stop(f, paste0("'", bad[1], "' is ", if (bad[1] %in% others) "not a mediator" else "not in the model"))
    p <- p[order(match(p, med))]
    data.frame(a = p[1], b = p[2], value = val)
  })
  do.call(rbind, out)
}
read_rc <- function(x, med, others = c("X", "Y", "C")) {
  if (identical(x, "auto")) return(data.frame(a = character(), b = character(), value = numeric()))
  if (length(med) < 2L) stop("residual_cov: needs two or more mediators", call. = FALSE)
  if (is.character(x)) {                      # SEM text: the parser of fit_sem(), then the same checks
    z <- .sem_parse(paste(x, collapse = "\n")); p <- z$parameters
    if (!is.data.frame(p) || !nrow(p) || any(p$op != "~~") || NROW(z$constraints) || NROW(z$defined)) stop("residual_cov: text may hold only ~~ lines", call. = FALSE)
    if (any(nzchar(p$label) | !is.na(p$start) | is.finite(p$lower) | is.finite(p$upper))) stop("residual_cov: only a number can stand before * in the text", call. = FALSE)
    x <- Map(function(l, r, v) eval(if (is.na(v)) bquote(.(as.name(l)) ~ ~.(as.name(r))) else bquote(.(as.name(l)) ~ ~.(v) * .(as.name(r)))), p$lhs, p$rhs, p$fixed)
  }
  if (inherits(x, "formula")) x <- list(x)
  if (!is.list(x) || !length(x) || !all(vapply(x, inherits, TRUE, "formula"))) stop("residual_cov: must be \"auto\", a formula, a list of formulas or ~~ text", call. = FALSE)
  r <- do.call(rbind, lapply(x, rc_one, med = med, others = others)); rownames(r) <- NULL
  k <- paste(r$a, r$b); if (anyDuplicated(k)) stop("residual_cov: the pair ", k[anyDuplicated(k)], " is stated twice", call. = FALSE)
  r
}
