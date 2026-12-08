# M0 of planning/PLAN-partial-rows-in-scope-parity-2026-12-07.md (section 3): the lavaan oracle probe for the ML-family
# estimators MLM, MLMV and MLF, with MLR as the control.
#
# Data and models: the five oracle cells of tests/sim/sem-mlr-gate.R (over, chain, cov, equal = a labeled equality,
# latent), the same seed and generator (skewed, heavy-tailed, so every scaling factor is far from 1), each with
# fixed.x TRUE and FALSE and meanstructure = TRUE (the gate's pin). Estimators: ML (reference), MLM, MLMV, MLF, MLR.
#
# Writes, next to this script (dated 2026-12-07, the date of the lavaan 0.7-3 probe):
#   oracle-mlfamily-2026-12-07.csv  the lavaan values: cell, fixed_x, estimator, kind, name, value
#                                   kinds: est, se (per parameter, equality duplicates dropped), chisq, df,
#                                   chisq_scaled, df_scaled, scaling_factor, shift (MLMV), trace_ug (SB and MLMV),
#                                   pvalue_scaled
#   options-mlfamily-2026-12-07.csv the lavaan options each estimator implies, read from lavInspect(fit, "options")
#   checks-mlfamily-2026-12-07.csv  gaps (cell, fixed_x, estimator, check, value, limit, pass): lavaan against its own
#                                   ML estimates, medfit ML against lavaan, the MLR control against the committed MLR
#                                   gate rows, and the HAND computations (written below) against lavaan
#   sessionInfo-mlfamily-2026-12-07.txt
#
# The hand computations do not call lavaan's scaling code. They read only the point estimates (parameter table) and the
# data, rebuild the model-implied moments and their exact Jacobian from the parameter table (RAM form), the
# normal-theory weight from an explicit duplication matrix, the fourth-moment matrix from the raw data, and then form
#   SB factor   tr(U Gamma)/df, U = W - W D (D' W D)^-1 D' W      (W normal-theory weight, D Jacobian, Gamma sample)
#   MLMV        a = sqrt(df / tr((U Gamma)^2)), shift b = df - a tr(U Gamma), statistic a T + b
#   MLM SEs     (D' W D)^-1 D' W Gamma W D (D' W D)^-1 / n
#   MLF SEs     inverse of the cross product of the casewise model scores (first-order information)
# Run from the package root:  Rscript planning/studies/ml-family-probe/probe-lavaan-mlfamily.R
# Stop rule (plan, section 3): any hand-versus-lavaan gap above 1e-8 on the scaling quantities fails the script.
suppressMessages(pkgload::load_all(quiet = TRUE))
suppressMessages(library(lavaan))
stamp <- "2026-12-07"
outdir <- "planning/studies/ml-family-probe"
# MUTANT=gamma_nofx (Gamma without the fixed-regressor treatment), sb_df1 (factor divided by df + 1) or w_nodrop (the
# normal-theory weight not restricted to the kept moments) damage the hand computation only: the script must then fail,
# and writes its tables to a temporary directory.
mutant <- Sys.getenv("MUTANT", "")
if (nzchar(mutant)) {
  stopifnot(mutant %in% c("gamma_nofx", "sb_df1", "w_nodrop"))
  outdir <- tempfile("mlfamily-mutant-")
  dir.create(outdir)
}

# every medfit fit states fixed_x and meanstructure (the 0.15 defaults)
fit_pinned <- function(model, data, fixed_x = TRUE, ...) {
  fit_sem(model, data, fixed_x = fixed_x, meanstructure = TRUE, ...)
}

# ---- data: verbatim from tests/sim/sem-mlr-gate.R (same seed, same draw order) ----
set.seed(20261125)
n <- 400
x <- stats::rexp(n) - 1
m1 <- 0.5 * x + stats::rexp(n) - 1
m2 <- 0.3 * x + 0.2 * m1 + (stats::rchisq(n, 2) - 2) / 2
y <- 0.4 * m1 + 0.3 * m2 + 0.1 * x + (stats::rexp(n) - 1) * (1 + 0.5 * abs(x))
d <- data.frame(x = x, m1 = m1, m2 = m2, y = y, z = stats::rnorm(n))
f <- stats::rexp(n) - 1
dl <- data.frame(y1 = f + stats::rexp(n) - 1, y2 = 0.8 * f + stats::rexp(n) - 1, y3 = 1.1 * f + stats::rexp(n) - 1,
                 x = stats::rnorm(n))
dl$y1 <- dl$y1 + 0.3 * dl$x
cells <- list(
  over = list(m = "m1 ~ x\nm2 ~ x\ny ~ m1 + m2", d = d),
  chain = list(m = "m1 ~ x\nm2 ~ m1 + x\ny ~ m2", d = d),
  cov = list(m = "m1 ~ x + z\nm2 ~ x\ny ~ m1 + m2 + z", d = d),
  equal = list(m = "m1 ~ a*x\nm2 ~ a*x\ny ~ m1 + m2", d = d),
  latent = list(m = "f =~ y1 + y2 + y3\nf ~ x", d = dl)
)
estimators <- c("ML", "MLM", "MLMV", "MLF", "MLR")

# ---- the hand computation (no lavaan scaling code) ----
# Observed and latent variables are taken from the parameter table's names; everything else is built here.
hand_setup <- function(pt, data) {
  pt <- pt[pt$op %in% c("~", "=~", "~~", "~1"), , drop = FALSE]
  ov <- intersect(names(data), unique(c(pt$lhs, pt$rhs)))
  lv <- setdiff(unique(pt$lhs[pt$op == "=~"]), ov)
  vars <- c(ov, lv)
  pt$key <- ifelse(pt$free > 0L, ifelse(nzchar(pt$label), pt$label, paste0(".p", pt$free)), NA_character_)
  keys <- unique(stats::na.omit(pt$key))
  theta <- vapply(keys, function(k) pt$est[which(pt$key == k)[1L]], 0)
  fixed_x <- unique(pt$lhs[pt$exo == 1L & pt$op == "~~" & pt$lhs %in% ov])
  list(pt = pt, ov = ov, vars = vars, keys = keys, theta = theta, fixed_x = fixed_x, data = as.matrix(data[, ov]))
}
# the RAM matrices at `theta`, or at the unit pattern of one key (derivative of the matrices)
hand_ram <- function(h, theta, only = NULL) {
  q <- length(h$vars)
  nm <- list(h$vars, h$vars)
  B <- matrix(0, q, q, dimnames = nm)
  P <- matrix(0, q, q, dimnames = nm)
  nu <- stats::setNames(numeric(q), h$vars)
  for (r in seq_len(nrow(h$pt))) {
    row <- h$pt[r, ]
    if (is.null(only)) {
      val <- if (is.na(row$key)) row$est else theta[[row$key]]
    } else {
      val <- if (!is.na(row$key) && row$key == only) 1 else 0
    }
    if (row$op == "~") B[row$lhs, row$rhs] <- val
    if (row$op == "=~") B[row$rhs, row$lhs] <- val
    if (row$op == "~~") P[row$lhs, row$rhs] <- P[row$rhs, row$lhs] <- val
    if (row$op == "~1") nu[row$lhs] <- val
  }
  list(B = B, P = P, nu = nu)
}
hand_moments <- function(h, theta) {
  r <- hand_ram(h, theta)
  A <- solve(diag(length(h$vars)) - r$B)
  list(mu = drop(A %*% r$nu)[h$ov], sigma = (A %*% r$P %*% t(A))[h$ov, h$ov], A = A, r = r)
}
# exact Jacobian of (mu, vech Sigma) with respect to each key (rows: moments, columns: keys)
vech_idx <- function(p) which(lower.tri(diag(p), diag = TRUE), arr.ind = TRUE)
hand_jacobian <- function(h, theta) {
  mm <- hand_moments(h, theta)
  A <- mm$A
  idx <- vech_idx(length(h$ov))
  cols <- lapply(h$keys, function(k) {
    u <- hand_ram(h, theta, only = k)
    dA <- A %*% u$B %*% A
    dmu <- (dA %*% mm$r$nu + A %*% u$nu)[h$ov, ]
    ds <- (dA %*% mm$r$P %*% t(A) + A %*% u$P %*% t(A) + A %*% mm$r$P %*% t(dA))[h$ov, h$ov]
    list(dmu = dmu, ds = ds)
  })
  list(jac = vapply(cols, function(cc) c(cc$dmu, cc$ds[idx]), numeric(length(h$ov) + nrow(idx))),
       dsigma = lapply(cols, `[[`, "ds"), dmu = lapply(cols, `[[`, "dmu"))
}
# the duplication matrix D (vec S = D vech S) and the normal-theory weight blockdiag(S^-1, 1/2 D'(S^-1 x S^-1)D)
dup_matrix <- function(p) {
  idx <- vech_idx(p)
  D <- matrix(0, p * p, nrow(idx))
  for (k in seq_len(nrow(idx))) {
    r <- idx[k, 1L]
    cc <- idx[k, 2L]
    D[(cc - 1L) * p + r, k] <- 1
    D[(r - 1L) * p + cc, k] <- 1
  }
  D
}
hand_weight <- function(sigma) {
  p <- nrow(sigma)
  si <- solve(sigma)
  D <- dup_matrix(p)
  wc <- 0.5 * t(D) %*% kronecker(si, si) %*% D
  out <- matrix(0, p + ncol(wc), p + ncol(wc))
  out[seq_len(p), seq_len(p)] <- si
  out[-seq_len(p), -seq_len(p)] <- wc
  out
}
# The sample fourth-moment matrix of g_i = (y_i, vech((y_i - ybar)(y_i - ybar)')), divisor n. With fixed exogenous
# variables `fx` (column indices) the moments are those of fixed regressors (the Mplus/lavaan fixed.x convention, read
# from lavaan's lav_samp_gamma_zc): the casewise vector is g(y_i) - g(yhat_i), yhat_i the OLS fit of the other variables
# on (1, x), so the variation that comes from x itself is removed; that is a convention, not a derivation, and the
# report says so.
hand_gamma <- function(y, fx = integer()) {
  idx <- vech_idx(ncol(y))
  g_of <- function(v) {
    dd <- sweep(v, 2L, colMeans(v))
    cbind(v, dd[, idx[, 1L], drop = FALSE] * dd[, idx[, 2L], drop = FALSE])
  }
  g <- g_of(y)
  if (length(fx)) {
    yhat <- y
    yhat[, -fx] <- stats::lm.fit(cbind(1, y[, fx, drop = FALSE]), y[, -fx, drop = FALSE])$fitted.values
    g <- g - g_of(yhat)
  }
  crossprod(sweep(g, 2L, colMeans(g))) / nrow(y)
}
# one cell: every hand quantity
hand_all <- function(pt, data) {
  h <- hand_setup(pt, data)
  y <- h$data
  n <- nrow(y)
  p <- ncol(y)
  mm <- hand_moments(h, h$theta)
  jj <- hand_jacobian(h, h$theta)
  idx <- vech_idx(p)
  fx <- match(h$fixed_x, h$ov)
  # moments kept: the means and the covariances that are not both fixed-x (the fixed block is not a saturated parameter)
  keep <- c(!(seq_len(p) %in% fx), !(idx[, 1L] %in% fx & idx[, 2L] %in% fx))
  w_full <- hand_weight(mm$sigma)
  w <- if (mutant == "w_nodrop") solve(solve(w_full)[keep, keep, drop = FALSE]) else w_full[keep, keep, drop = FALSE]
  gam <- hand_gamma(y, if (mutant == "gamma_nofx") integer() else fx)[keep, keep, drop = FALSE]
  dk <- jj$jac[keep, , drop = FALSE]
  npar <- length(h$keys)
  df <- sum(keep) - npar
  # chi-square: n [ ln|Sigma| + tr(S Sigma^-1) - ln|S| - p + (ybar - mu)' Sigma^-1 (ybar - mu) ]
  s <- crossprod(sweep(y, 2L, colMeans(y))) / n
  r0 <- colMeans(y) - mm$mu
  chisq <- n * (as.numeric(determinant(mm$sigma)$modulus) + sum(diag(s %*% solve(mm$sigma))) -
                  as.numeric(determinant(s)$modulus) - p + drop(t(r0) %*% solve(mm$sigma) %*% r0))
  e <- t(dk) %*% w %*% dk
  u <- w - w %*% dk %*% solve(e) %*% t(dk) %*% w
  ug <- u %*% gam
  tr1 <- sum(diag(ug))
  tr2 <- sum(ug * t(ug))
  eig <- Re(eigen(ug, only.values = TRUE)$values)
  a <- sqrt(df / tr2)
  b <- df - a * tr1
  einv <- solve(e)
  v_sb <- einv %*% t(dk) %*% w %*% gam %*% w %*% dk %*% einv / n
  # a normal-theory Gamma (the inverse weight) must give a factor of exactly one: the check that SB's Gamma is not that
  gam_nt <- solve(w)
  # casewise scores of the model log-likelihood at theta-hat
  sinv <- solve(mm$sigma)
  z <- sweep(y, 2L, mm$mu) %*% sinv
  sc <- vapply(seq_len(npar), function(k) {
    ds <- jj$dsigma[[k]]
    -0.5 * sum(sinv * ds) + 0.5 * rowSums((z %*% ds) * z) + drop(z %*% jj$dmu[[k]])
  }, numeric(n))
  v_mlf <- solve(crossprod(sc))
  list(keys = h$keys, theta = h$theta, df = df, chisq = chisq, trace_ug = tr1, trace_ug2 = tr2, eig_sum = sum(eig),
       eig_sum2 = sum(eig^2), sb_factor = tr1 / (df + (mutant == "sb_df1")), mlmv_a = a, mlmv_shift = b,
       mlmv_stat = a * chisq + b, nt_factor = sum(diag((u %*% gam_nt))) / df, se_sb = sqrt(diag(v_sb)),
       se_mlf = sqrt(diag(v_mlf)), keep_n = sum(keep))
}

# ---- run lavaan on every cell and estimator ----
oracle <- list()
chk <- list()
opts <- list()
put <- function(cell, fx, est, kind, name, value) {
  oracle[[length(oracle) + 1L]] <<- data.frame(cell = cell, fixed_x = fx, estimator = est, kind = kind, name = name,
                                               value = value, stringsAsFactors = FALSE)
}
gap <- function(cell, fx, est, check, value, limit) {
  chk[[length(chk) + 1L]] <<- data.frame(cell = cell, fixed_x = fx, estimator = est, check = check, value = value,
                                         limit = limit, pass = is.finite(value) && value <= limit,
                                         stringsAsFactors = FALSE)
}
named <- function(fit) {
  keep <- !duplicated(names(lavaan::coef(fit)))
  list(est = lavaan::coef(fit)[keep], se = sqrt(diag(lavaan::vcov(fit)))[keep])
}
for (nm in names(cells)) {
  for (fx in c(TRUE, FALSE)) {
    cell <- nm
    fits <- lapply(estimators, function(e) {
      suppressWarnings(lavaan::sem(cells[[nm]]$m, cells[[nm]]$d, estimator = e, fixed.x = fx, meanstructure = TRUE))
    })
    names(fits) <- estimators
    ml <- named(fits$ML)
    for (e in estimators) {
      fit <- fits[[e]]
      o <- lavaan::lavInspect(fit, "options")
      opts[[length(opts) + 1L]] <- data.frame(
        cell = cell, fixed_x = fx, estimator = e, se = o$se, test = paste(o$test, collapse = "+"),
        information = paste(unique(o$information), collapse = "+"),
        h1_information = paste(unique(o$h1.information), collapse = "+"),
        information_meat = o$information.meat, stringsAsFactors = FALSE)
      nv <- named(fit)
      for (k in names(nv$est)) put(cell, fx, e, "est", k, unname(nv$est[k]))
      for (k in names(nv$se)) put(cell, fx, e, "se", k, unname(nv$se[k]))
      fm <- lavaan::fitMeasures(fit)
      put(cell, fx, e, "chisq", "", fm[["chisq"]])
      put(cell, fx, e, "df", "", fm[["df"]])
      if (e %in% c("MLM", "MLMV", "MLR")) {
        put(cell, fx, e, "chisq_scaled", "", fm[["chisq.scaled"]])
        put(cell, fx, e, "df_scaled", "", fm[["df.scaled"]])
        put(cell, fx, e, "scaling_factor", "", fm[["chisq.scaling.factor"]])
        put(cell, fx, e, "pvalue_scaled", "", fm[["pvalue.scaled"]])
      }
      tst <- lavaan::lavInspect(fit, "test")
      sc <- tst[[2L]]
      if (!is.null(sc$trace.UGamma)) put(cell, fx, e, "trace_ug", "", sc$trace.UGamma)
      if (!is.null(sc$shift.parameter)) put(cell, fx, e, "shift", "", sc$shift.parameter)
      # (1) the estimates are the ML estimates, in lavaan itself (an optimizer tolerance of about 1e-6 allows 1e-5)
      if (e != "ML") gap(cell, fx, e, "lavaan_est_vs_ML", max(abs(nv$est - ml$est[names(nv$est)])), 1e-5)
    }
    # (2) medfit ML against lavaan ML (estimates and model-based SEs), and the MLR control against the committed gate
    # lavaan's ML standard errors use expected information, so medfit is asked for the same
    mf <- tryCatch(suppressWarnings(fit_pinned(cells[[nm]]$m, cells[[nm]]$d, fixed_x = fx, information = "expected")),
                   error = function(e) NULL)
    mr <- tryCatch(suppressWarnings(fit_pinned(cells[[nm]]$m, cells[[nm]]$d, fixed_x = fx, estimator = "MLR")),
                   error = function(e) NULL)
    gate_gap <- function(fit, ref, scaled) {
      nv <- named(ref)
      cn <- names(coef(fit))
      ok <- setequal(cn, names(nv$est)) && length(cn) == length(nv$est)
      out <- c(est = if (ok) max(abs(unname(coef(fit)) - unname(nv$est[cn]))) else NA_real_,
               se = if (ok) max(abs(unname(sqrt(diag(vcov(fit)))) - unname(nv$se[cn]))) else NA_real_)
      if (scaled) {
        g <- generics::glance(fit)
        fm <- lavaan::fitMeasures(ref, c("chisq.scaled", "chisq.scaling.factor"))
        out <- c(out, factor = abs(g$scaling_factor - fm[["chisq.scaling.factor"]]),
                 scaled = abs(g$chisq_scaled - fm[["chisq.scaled"]]) / max(1, fm[["chisq.scaled"]]))
      }
      out
    }
    if (!is.null(mf)) {
      g <- gate_gap(mf, fits$ML, FALSE)
      gap(cell, fx, "ML", "medfit_est_vs_lavaan", g[["est"]], 1e-5)
      gap(cell, fx, "ML", "medfit_se_vs_lavaan", g[["se"]], 1e-5)
    }
    if (!is.null(mr)) {
      g <- gate_gap(mr, fits$MLR, TRUE)
      for (ch in names(g)) gap(cell, fx, "MLR", paste0("control_", ch), g[[ch]], 1e-5)
    }
    # (3) the hand computation, against lavaan at the same estimates
    h <- hand_all(lavaan::parTable(fits$MLM), cells[[nm]]$d)
    lav_sb <- lavaan::lavInspect(fits$MLM, "test")$satorra.bentler
    lav_mv <- lavaan::lavInspect(fits$MLMV, "test")$scaled.shifted
    fmv <- lavaan::fitMeasures(fits$MLMV)
    gap(cell, fx, "ML", "hand_df", abs(h$df - fits$ML@test[[1L]]$df), 0)
    gap(cell, fx, "ML", "hand_chisq", abs(h$chisq - fits$ML@test[[1L]]$stat) / max(1, h$chisq), 1e-5)
    gap(cell, fx, "MLM", "hand_trace_ug", abs(h$trace_ug - lav_sb$trace.UGamma), 1e-8)
    gap(cell, fx, "MLM", "hand_sb_factor", abs(h$sb_factor - lav_sb$scaling.factor), 1e-8)
    gap(cell, fx, "MLM", "hand_eig_trace", abs(h$eig_sum - h$trace_ug), 1e-10)
    gap(cell, fx, "MLM", "hand_nt_gamma_factor_is_one", abs(h$nt_factor - 1), 1e-10)
    nvm <- named(fits$MLM)
    se_h <- stats::setNames(h$se_sb, h$keys)
    # compare SEs parameter by parameter through the parameter table's keys
    pt <- lavaan::parTable(fits$MLM)
    pt <- pt[pt$free > 0L, ]
    key_of <- ifelse(nzchar(pt$label), pt$label, paste0(".p", pt$free))
    se_lav <- pt$se
    gap(cell, fx, "MLM", "hand_se_sb", max(abs(se_h[key_of] - se_lav)), 1e-8)
    gap(cell, fx, "MLMV", "hand_mlmv_scale_a", abs(h$mlmv_a - 1 / lav_mv$scaling.factor), 1e-8)
    gap(cell, fx, "MLMV", "hand_mlmv_shift", abs(h$mlmv_shift - lav_mv$shift.parameter), 1e-8)
    gap(cell, fx, "MLMV", "hand_mlmv_stat", abs(h$mlmv_stat - lav_mv$stat) / max(1, h$mlmv_stat), 1e-8)
    gap(cell, fx, "MLMV", "hand_eig_trace2", abs(h$eig_sum2 - h$trace_ug2) / h$trace_ug2, 1e-10)
    ptf <- lavaan::parTable(fits$MLF)
    ptf <- ptf[ptf$free > 0L, ]
    kf <- ifelse(nzchar(ptf$label), ptf$label, paste0(".p", ptf$free))
    gap(cell, fx, "MLF", "hand_se_mlf", max(abs(stats::setNames(h$se_mlf, h$keys)[kf] - ptf$se)), 1e-8)
    put(cell, fx, "MLMV", "df_scaled_reported", "", fmv[["df.scaled"]])
  }
}
oracle <- do.call(rbind, oracle)
chk <- do.call(rbind, chk)
opts <- do.call(rbind, opts)

# the MLR control against the committed gate rows: the gaps must reproduce (same seed and generator)
gate <- utils::read.csv("tests/sim/results/sem-mlr-gate-2026-11-25.csv", stringsAsFactors = FALSE)
gate <- gate[grepl(":(fx|free)$", gate$cell) & gate$check %in% c("est", "se", "factor", "scaled"), ]
ctrl <- chk[chk$estimator == "MLR" & grepl("^control_", chk$check), ]
ctrl$gate_cell <- paste0(ctrl$cell, ifelse(ctrl$fixed_x, ":fx", ":free"))
ctrl$gate_check <- sub("^control_", "", ctrl$check)
mrg <- merge(ctrl, gate, by.x = c("gate_cell", "gate_check"), by.y = c("cell", "check"), suffixes = c("", ".gate"))
repro <- max(abs(mrg$value - mrg$value.gate))
chk <- rbind(chk, data.frame(cell = "all", fixed_x = NA, estimator = "MLR", check = "control_reproduces_gate_csv",
                             value = repro, limit = 1e-8, pass = nrow(mrg) == 40L && repro <= 1e-8,
                             stringsAsFactors = FALSE))

utils::write.csv(oracle, file.path(outdir, paste0("oracle-mlfamily-", stamp, ".csv")), row.names = FALSE)
utils::write.csv(opts, file.path(outdir, paste0("options-mlfamily-", stamp, ".csv")), row.names = FALSE)
utils::write.csv(chk, file.path(outdir, paste0("checks-mlfamily-", stamp, ".csv")), row.names = FALSE)
writeLines(c(paste("lavaan", as.character(utils::packageVersion("lavaan"))),
             utils::capture.output(utils::sessionInfo())),
           file.path(outdir, paste0("sessionInfo-mlfamily-", stamp, ".txt")))
print(chk[!chk$pass, ])
cat(sprintf("checks %d, failed %d; control rows matched %d, max reproduction gap %.2e\n", nrow(chk), sum(!chk$pass),
            nrow(mrg), repro))
hand_gaps <- chk[grepl("^hand_", chk$check), ]
cat(sprintf("hand-versus-lavaan: %d checks, max relative-to-limit ratio %.3g\n", nrow(hand_gaps),
            max(hand_gaps$value / hand_gaps$limit, na.rm = TRUE)))
if (!all(chk$pass)) stop("M0 probe: at least one check failed (see the table above)")
