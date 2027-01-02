# Is a path of a fitted SEM identified?
#
# Internal. The second moments that the model implies, with its constraints, leave an identified path one value. Any
# other path has an estimate that depends on the starting values, and a constraint or bootstrap errors hide that.
# The rank of a matrix in doubles needs a tolerance, whose size depends on the units of the variables. So the matrix of
# derivatives is computed without rounding, in whole numbers modulo a prime, at a point where the constraints hold.
# Chance can make a number 0 modulo one prime, so a stop needs the agreement of three.
# There are three answers, and the third is silent: a wrong stop is worse than silence.
# The test is about the model, not the data, and it is local: a weak instrument and a second solution pass.

.id_primes <- c(1048573, 1048571, 1048559) # below 2^20: a sum of 8192 products is exact in a double

.id_power <- function(x, n, p) {
  out <- 1
  while (n > 0) {
    if (n %% 2 == 1) out <- (out * x) %% p
    x <- (x * x) %% p
    n <- n %/% 2
  }
  out
}

.id_inverse <- function(x, p) if (x %% p == 0) stop("division by zero") else .id_power(x %% p, p - 2, p)

# A number modulo p, read as a fraction with a small denominator, so that 1/3 and a division by 3 agree, or else as a
# decimal of 15 digits
.id_number <- function(x, p) {
  for (k in c(0, if (x != 0) 3 * (1:4))) { # in other units too: 1/3000 and a division by 3000
    y <- x * 10^k
    top <- round(y * 1:1000)
    d <- which(abs(y * 1:1000 - top) <= 4 * .Machine$double.eps * abs(top) & abs(top) < 1e6)[1L]
    if (!is.na(d)) return((((top[d] %% p) * .id_inverse(d, p)) %% p * .id_power(.id_inverse(10, p), k, p)) %% p)
  }
  part <- as.numeric(strsplit(sprintf("%.14e", x), "e")[[1L]])
  ten <- if (part[2L] < 14) .id_inverse(10, p) else 10
  ((round(part[1L] * 1e14) %% p) * .id_power(ten, abs(part[2L] - 14), p)) %% p
}

# Numbers without a pattern, the same at every call; the user's random number stream does not move
.id_draw <- function(n, from, p) floor(((sin(from + seq_len(n)) * 1e7) %% 1) * p)

# Reduced row echelon form
.id_reduce <- function(m, p, columns = ncol(m)) {
  pivot <- integer()
  for (j in seq_len(columns)) {
    r <- length(pivot) + 1L
    i <- which(m[seq_len(nrow(m)) >= r, j] != 0)[1L] + r - 1L
    if (is.na(i)) next
    m[c(r, i), ] <- m[c(i, r), ]
    m[r, ] <- (m[r, ] * .id_inverse(m[r, j], p)) %% p
    k <- setdiff(which(m[, j] != 0), r)
    m[k, ] <- (m[k, , drop = FALSE] - m[k, j] %o% m[r, ]) %% p
    pivot <- c(pivot, j)
  }
  list(m = m, pivot = pivot)
}

# c(value, gradient) of an expression at x. A part without labels is a number, computed in doubles as the fitter does.
.id_expr <- function(e, index, x, p) {
  if (!length(all.vars(e))) return(c(.id_number(.sem_expr_value(e, list()), p), numeric(length(x))))
  if (is.name(e)) {
    k <- index[[as.character(e)]]
    return(c(x[k], as.numeric(seq_along(x) == k)))
  }
  times <- function(a, b) c(a[1L] * b[1L], a[1L] * b[-1L] + b[1L] * a[-1L]) %% p
  invert <- function(a) {
    i <- .id_inverse(a[1L], p)
    c(i, (-((i * i) %% p) * a[-1L]) %% p)
  }
  f <- as.character(e[[1L]])
  a <- .id_expr(e[[2L]], index, x, p)
  if (f == "^") {
    n <- .sem_expr_value(e[[3L]], list()) # an exponent with a label is an error
    if (n != round(n) || abs(n) > 100) stop("a power that is not a whole number")
    return(Reduce(times, rep(list(if (n < 0) invert(a) else a), abs(n)), c(1, numeric(length(x)))))
  }
  if (length(e) == 2L) return(switch(f, `(` = , `+` = a, `-` = (-a) %% p, stop("a function of a parameter")))
  b <- .id_expr(e[[3L]], index, x, p)
  switch(f, `+` = (a + b) %% p, `-` = (a - b) %% p, `*` = times(a, b), `/` = times(a, invert(b)),
         stop("a function of a parameter"))
}

# A point where the constraints `rows` hold, and their gradients there. They are solved for the parameters that enter
# with a constant coefficient (r in r == a*b), so that the others are free. a*b == 0 has no such parameter: its two
# branches can give different answers.
.id_point <- function(rows, index, q, p, seed) {
  x <- .id_draw(q, seed, p)
  if (!length(rows)) return(list(x = x, gradient = matrix(0, 0L, q)))
  at <- function(x) do.call(rbind, lapply(rows, .id_expr, index, x, p))
  here <- at(x)
  there <- at(.id_draw(q, seed + 5e5, p))
  own <- which(colSums(here[, -1L, drop = FALSE] != there[, -1L, drop = FALSE]) == 0)
  linear <- here[, own + 1L, drop = FALSE]
  s <- .id_reduce(cbind(linear, (here[, 1L] - (linear %*% x[own]) %% p) %% p), p, length(own))
  r <- seq_along(s$pivot)
  free <- setdiff(seq_along(own), s$pivot)
  last <- (s$m[r, length(own) + 1L] + (s$m[r, free, drop = FALSE] %*% x[own[free]]) %% p) %% p
  x[own[s$pivot]] <- (-last) %% p
  here <- at(x)
  if (any(here[, 1L] != 0)) stop("the constraints cannot be solved for single parameters")
  list(x = x, gradient = here[, -1L, drop = FALSE])
}

# Free variances and covariances of observed variables without an arrow into them. Each equals a moment of the data, so
# it is identified, and its column can leave the matrix: with many covariates they are most of the parameters. One that
# a constraint or a limit names stays.
.id_exogenous <- function(model) {
  tab <- model$tab
  inside <- c(tab$to[tab$op %in% c("~", "=~")], tab$from[tab$op == "=~"])
  named <- model$index[unlist(lapply(c(model$rows, model$limits), all.vars))]
  setdiff(tab$free[tab$op == "~~" & !tab$to %in% inside & !tab$from %in% inside], c(0L, named))
}

# Derivatives of the moments of the observed variables for the parameters `keep`, a row for each pair of variables. A
# mean is the moment with the constant "1".
.id_jacobian <- function(tab, x, p, seed, keep = seq_along(x)) {
  number <- numeric(nrow(tab))
  free <- tab$free > 0L
  number[free] <- x[tab$free]
  # the moments of fixed exogenous variables are data, not numbers of the model
  number[tab$data] <- .id_draw(sum(tab$data), seed + 7e5, p)
  fixed <- !free & !tab$data
  number[fixed] <- vapply(tab$est[fixed], .id_number, 0, p)
  nodes <- unique(c(tab$to, tab$from))
  at <- cbind(match(tab$to, nodes), match(tab$from, nodes))
  path <- tab$op != "~~"
  n <- length(nodes)
  A <- S <- matrix(0, n, n)
  A[at[path, , drop = FALSE]] <- number[path]
  S[at[!path, , drop = FALSE]] <- S[at[!path, 2:1, drop = FALSE]] <- number[!path]
  one <- which(startsWith(nodes, "1 "))
  S[cbind(one, one)] <- 1
  solved <- .id_reduce(cbind((diag(n) - A) %% p, diag(n)), p, n)
  if (length(solved$pivot) < n) stop("a loop without a solution")
  G <- solved$m[, n + seq_len(n)]
  V <- (((G %*% S) %% p) %*% t(G)) %% p

  observed <- which(!nodes %in% tab$from[tab$op == "=~"])
  level <- sub(".* ", "", nodes)
  pair <- expand.grid(u = observed, w = observed)
  pair <- pair[pair$u >= pair$w & level[pair$u] == level[pair$w], ]
  free <- tab$free %in% keep
  i <- at[free, 1L]
  j <- at[free, 2L]
  path <- path[free]
  # dV[u, w] is G[u, i] V[j, w] for a path and G[u, i] G[w, j] for a covariance, plus the same with u and w exchanged;
  # a variance has one of the two
  from <- function(w) {
    out <- G[w, j, drop = FALSE]
    out[, path] <- V[w, j[path], drop = FALSE]
    out
  }
  both <- rep(path | i != j, each = nrow(pair))
  J <- (G[pair$u, i, drop = FALSE] * from(pair$w) + both * G[pair$w, i, drop = FALSE] * from(pair$u)) %% p
  # rows of the table with one free index are one parameter
  (J %*% outer(tab$free[free], keep, `==`)) %% p
}

# At one prime: which parameters have their unit vector in the row space, and does an inequality or a bound touch one
# that has not? Such a limit can leave a single solution in a corner; one on identified parameters only cannot.
.id_at_prime <- function(model, p, seed) {
  point <- .id_point(model$rows, model$index, model$q, p, seed)
  keep <- setdiff(seq_len(model$q), .id_exogenous(model))
  J <- rbind(point$gradient[, keep, drop = FALSE], .id_jacobian(model$tab, point$x, p, seed, keep))
  size <- length(keep) + 8L
  if (nrow(J) > size) { # random combinations of the rows have the same row space; in blocks, so that sums stay exact
    mix <- matrix(0, size, length(keep))
    for (b in split(seq_len(nrow(J)), ceiling(seq_len(nrow(J)) / 4096))) {
      mix <- (mix + matrix(.id_draw(size * length(b), 10 * seed + b[1L] * size, p), size) %*%
                J[b, , drop = FALSE]) %% p
    }
    J <- mix
  }
  s <- .id_reduce(J, p)
  ok <- replace(rep(TRUE, model$q), keep, FALSE)
  ok[keep[s$pivot]] <- rowSums(s$m[seq_along(s$pivot), , drop = FALSE] != 0) == 1
  touched <- !all(ok) && any(vapply(model$limits, function(e) {
    tryCatch(any(.id_expr(e, model$index, point$x, p)[-1L][!ok] != 0), error = function(e) TRUE)
  }, TRUE))
  list(ok = ok, touched = touched)
}

# For each free parameter TRUE (identified), FALSE (not) or NA (cannot tell, with the `reason`). When the first prime
# identifies the parameters `need`, nothing can stop, and the test says nothing about the others.
.id_test <- function(model, need = integer()) {
  found <- list()
  for (s in if (is.null(model$reason)) 1:3) {
    found[[s]] <- tryCatch(.id_at_prime(model, .id_primes[s], 1e6 * s), error = conditionMessage)
    if (s == 1L && length(need) && is.list(found[[1L]]) && all(found[[1L]]$ok[need])) {
      return(list(ok = ifelse(found[[1L]]$ok, TRUE, NA), reason = NULL))
    }
  }
  reason <- c(model$reason, unlist(Filter(is.character, found)))
  if (length(reason)) return(list(ok = rep(NA, model$q), reason = reason[1L]))
  votes <- found[[1L]]$ok + found[[2L]]$ok + found[[3L]]$ok
  touched <- any(vapply(found, `[[`, TRUE, "touched"))
  ok <- ifelse(votes == 3, TRUE, ifelse(votes == 0 & !touched, FALSE, NA))
  list(ok = ok, reason = if (touched) {
    "an inequality or a bound may identify a parameter"
  } else if (anyNA(ok)) {
    "the primes disagree"
  })
}

# What the test needs of a lavaan fit, or a `reason` why it cannot tell
.id_read_lavaan <- function(fit) {
  pt <- .lavaan_table(fit)
  constraint <- pt$op %in% c(":=", "==", "<", ">")
  tab <- pt[!constraint, ]
  q <- max(0L, tab$free)
  tab$to <- paste(ifelse(tab$op == "=~", tab$rhs, tab$lhs), tab$level)
  tab$from <- paste(ifelse(tab$op == "=~", tab$lhs, ifelse(tab$op == "~1", "1", tab$rhs)), tab$level)
  tab$levels <- max(tab$level)
  # a within-level mean is 0 by definition, not by the data
  # `conditional.x = TRUE` marks slopes too, and a fixed slope is a number of the model
  tab$data <- tab$exo == 1L & tab$free == 0L & (tab$op == "~~" | tab$op == "~1" & tab$level == tab$levels)
  reason <- if (length(unique(tab$group)) > 1L) {
    "several groups"
  } else if (!all(tab$op %in% c("=~", "~", "~~", "~1"))) {
    "thresholds, composites or scaling factors"
  } else if (any(nzchar(tab$efa))) {
    "an efa() block" # the rotation, which the table does not show, identifies it
  }
  model <- list(tab = tab, q = q, reason = reason)
  if (!is.null(reason)) return(model)

  labels <- .lavaan_labels(pt)
  model$index <- c(labels$index, stats::setNames(seq_len(q), sprintf("free %d", seq_len(q)))) # no label has a space
  bounded <- tab$free > 0L & (is.finite(tab$lower) | is.finite(tab$upper))
  exact <- bounded & (tab$lower == tab$upper) %in% TRUE
  tryCatch({
    # what the names stand for; a label can be the name of a function, such as `exp`
    known <- if (any(pt$op %in% c("==", "<", ">"))) {
      c(labels$given, lapply(labels$index, function(k) as.name(paste("free", k))),
        .sem_defs(stats::setNames(pt$rhs, pt$lhs)[pt$op == ":="]))
    }
    read <- function(op) {
      lapply(which(pt$op %in% op), function(i) {
        e <- .sem_expr_parse(sprintf("(%s) - (%s)", pt$lhs[i], pt$rhs[i]))
        .sem_expr_check(.sem_expr_subst(e, known), names(model$index))
      })
    }
    model$rows <- c(read("=="), Map(.id_hold, tab$free[exact], tab$lower[exact]))
    model$limits <- c(read(c("<", ">")), lapply(sprintf("free %d", tab$free[bounded & !exact]), as.name))
  }, error = function(e) model$reason <<- paste("a constraint cannot be read:", conditionMessage(e)))
  model
}

# The constraint that holds free parameter `k` at `value`
.id_hold <- function(k, value) call("-", as.name(paste("free", k)), as.numeric(value))

# Single parameters that identify the parameters `need` when they are held at a value: covariances, then arrows outside
# the effects, loadings and error variances of indicators. Each is tested at the value in its `line` and at another
# one. It is no advice when the constraints alone then set one of the paths, without the moments (`alone`). At most 12
# are tried, until three work.
.id_advice <- function(model, ok, need) {
  tab <- model$tab[model$tab$free > 0L, ]
  tab$own <- tab$op == "~~" & tab$lhs == tab$rhs
  once <- !duplicated(ifelse(nzchar(tab$label), tab$label, tab$free))
  tab <- tab[ok[tab$free] %in% FALSE & !tab$free %in% need & once & tab$op != "~1" &
               (!tab$own | tab$to %in% model$tab$to[model$tab$op == "=~"]), ]
  tab <- tab[order(tab$op != "~~" | tab$own), ]
  cut <- nrow(tab) > 12L
  tab <- utils::head(tab, 12L)
  one <- as.numeric(tab$op == "=~" | tab$own)
  # a label can stand for several rows, which a line for one of them would not hold
  tab$line <- ifelse(nzchar(tab$label), paste(tab$label, "==", one),
                     paste0(tab$lhs, " ", tab$op, " ", one, "*", tab$rhs))
  alone <- model
  alone$tab <- model$tab[0L, ]
  lost <- need[ok[need] %in% FALSE]
  works <- function(free, value) {
    model$rows <- alone$rows <- c(model$rows, .id_hold(free, value))
    all(.id_test(model, need)$ok[need] %in% TRUE) && !any(.id_test(alone)$ok[lost] %in% TRUE)
  }
  found <- integer()
  for (i in seq_len(nrow(tab))) {
    if (length(found) < 3L && works(tab$free[i], one[i]) && works(tab$free[i], 0.618)) found <- c(found, i)
  }
  structure(tab[found, ], cut = cut)
}

# Parameters as in the model text, with the level in a two-level fit
.id_names <- function(tab) {
  if (!nrow(tab)) return(character())
  text <- paste0("`", tab$lhs, " ", ifelse(tab$op == "~1", "~ 1", paste(tab$op, tab$rhs)), "`")
  paste0(text, if (tab$levels[1L] == 2L) c(" (within)", " (between)")[tab$level])
}
.id_list <- function(x) paste(c(utils::head(x, 6L), if (length(x) > 6L) "and others"), collapse = ", ")

# "identified", "stop" or "cannot tell" for the paths `need` ("M~X"; at the within level of a two-level fit)
.id_answer <- function(model, need, standardized = FALSE) {
  tab <- model$tab
  read <- tab$level == 1L & paste0(tab$lhs, tab$op, tab$rhs) %in% need
  need <- unique(tab$free[read & tab$free > 0L])
  if (standardized && any(c(tab$lhs[read], tab$rhs[read]) %in% tab$lhs[tab$op == "=~"])) {
    # such a path can be identified when the raw one is not, because the latent variable has no scale
    model$reason <- "standardized paths of a latent variable"
  }
  test <- if (length(need)) .id_test(model, need)
  ok <- test$ok[need]
  answer <- if (any(ok %in% FALSE)) "stop" else if (anyNA(ok)) "cannot tell" else "identified"
  c(list(answer = answer, need = need), test)
}

# Stop when a path that the effects read is not identified. `read` gives the model (NULL: an engine without this test).
.stop_on_unidentified <- function(read, need, standardized = FALSE) {
  if (is.null(read)) return(invisible(NULL))
  model <- read()
  found <- .id_answer(model, need, standardized)
  if (found$answer != "stop") return(invisible(NULL))

  open <- model$tab[model$tab$free > 0L, ]
  open <- open[found$ok[open$free] %in% FALSE, ]
  paths <- .id_names(open[open$free %in% found$need, ])
  others <- .id_names(open[!open$free %in% found$need, ])
  advice <- .id_advice(model, found$ok, found$need)
  rlang::abort(paste0(
    "The model does not identify ", paste(paths, collapse = ", "), ": other values fit the data equally well, so the ",
    "estimates depend on the starting values. No effects are returned. ",
    if (length(others)) paste0("Also not identified: ", .id_list(others), ". "),
    if (nrow(advice)) {
      paste0("To identify the paths, hold one of these at a value that you can justify: ", paste0(
        .id_names(advice), ifelse(advice$own, "", paste0(" (for example with `", advice$line, "`)")), collapse = ", "
      ), ".")
    } else {
      paste0("medfit found no single covariance, loading or arrow outside the effects that identifies them when it is ",
             "held at a value", if (attr(advice, "cut")) " (it tried the first 12 only)", ".")
    }
  ), class = "medfit_error_not_identified", call = NULL, paths = paths, others = others,
  advice = advice[c("lhs", "op", "rhs", "level", "line")])
}

# The covariance matrix of a lavaan fit, or an error that says why there is none, as far as that is known. lavaan
# returns NULL when it cannot compute the matrix, and stops with `se = "none"`. `model` is what the test reads.
.lavaan_vcov <- function(fit, model) {
  v <- tryCatch(lavaan::vcov(fit), error = conditionMessage)
  if (is.matrix(v)) return(v)
  none <- identical(lavaan::lavInspect(fit, "options")$se, "none")
  others <- character()
  if (!none) {
    open <- model$tab[model$tab$free > 0L, ]
    others <- .id_names(open[.id_test(model)$ok[open$free] %in% FALSE, ])
  }
  rlang::abort(paste0(
    "The lavaan fit has no covariance matrix of the estimates, which the standard errors of the effects need. ",
    if (none) {
      "It was made with `se = \"none\"`: fit the model again with standard errors, such as `se = \"standard\"`."
    } else if (length(others)) {
      paste0("The model does not identify ", .id_list(others), ": change it, for example by holding a parameter at a ",
             "value, and fit it again.")
    } else {
      paste0(if (is.character(v)) paste0("lavaan says: ", v, ". "), "The warnings of the fit can say why. Often ",
             "a parameter is not identified, a parameter is at a bound, or a variance is estimated near 0.")
    }
  ), class = "medfit_error_no_covariance", call = NULL, others = others)
}
