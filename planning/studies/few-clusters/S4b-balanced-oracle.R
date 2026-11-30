# Run from the package root with Rscript. Output uses original measurement units for logLik.
pkgload::load_all(quiet = TRUE)
source("tests/sim/twolevel-few-clusters-lib.R")
source("tests/testthat/helper-twolevel-likelihood.R")
d <- fc_planted_negative()
st <- tl_stats(d, "id")
s <- vapply(d[tl_vars], function(x) sqrt(mean((x - mean(x))^2)), numeric(1))
for (k in c(1, 10)) {
  dat <- transform(d, Y = k * Y)
  cf <- tl_o8_closed_form(dat, "id")
  L <- t(chol(cf$sw))
  scatter <- cf$sw + cf$n * cf$sb
  eig <- eigen(solve(L) %*% scatter %*% t(solve(L)), symmetric = TRUE)
  basis <- L %*% eig$vectors
  # In the whitened basis, pool directions that violate V >= W.
  w <- pmin(1, (cf$n - 1 + eig$values) / cf$n)
  v <- pmax(w, eig$values)
  sw <- basis %*% diag(w) %*% t(basis)
  sb <- basis %*% diag((v - w) / cf$n) %*% t(basis)
  oracle <- list(sw = sw, sb = sb, mu = cf$mu)
  f <- fc_fit(dat, "p1", 0)
  print(f$lavaan_warnings)
  stopifnot(lavaan::lavInspect(f$fit, "converged"))
  lav <- tl_lavaan_to_hand(f$fit)
  m <- paste(fc_model(), "X ~~ lower(0)*X\nM ~~ lower(0)*M\nY ~~ lower(0)*Y")
  fit <- tryCatch(fit_sem(m, dat, cluster = "id"), medfit_error_twolevel_inadmissible = identity)
  theta <- if (inherits(fit, "error")) fit$fit$theta else coef(fit)
  mat <- function(keys) do.call(tl_sigma, as.list(unname(theta[keys])))
  u <- unname(theta[c("X~1.l2", "M~1.l2", "Y~1.l2")])
  u[2] <- u[2] + theta["a_b"] * u[1]
  u[3] <- u[3] + theta["cp_b"] * u[1] + theta["b_b"] * u[2]
  native <- list(sw = mat(c("a_w", "b_w", "cp_w", "X~~X", "M~~M", "Y~~Y")), sb = mat(c("a_b", "b_b", "cp_b", "X~~X.l2", "M~~M.l2", "Y~~Y.l2")), mu = u)
  metrics <- function(z) {
    sc <- c(1, 1, k)
    w <- z$sw / outer(sc, sc)
    b <- z$sb / outer(sc, sc)
    mu <- z$mu / sc
    c(tl_loglik(st, w, b, mu), mu / s, w / outer(s, s), b / outer(s, s))
  }
  ref <- metrics(oracle)
  covariance_labels <- as.vector(outer(tl_vars, tl_vars, paste, sep = ","))
  labels <- c(paste("mean", tl_vars), paste("within", covariance_labels), paste("between", covariance_labels))
  candidates <- list(native = native, lavaan = lav)
  pt <- lavaan::parTable(lavaan::sem(fc_model(), data = dat, cluster = "id", fixed.x = FALSE, do.fit = FALSE))
  pt$lower <- rep(-Inf, nrow(pt))
  vrows <- pt$level == 2 & pt$op == "~~" & pt$lhs == pt$rhs
  stopifnot(sum(vrows) == 3)
  pt$lower[vrows] <- 0
  boxfit <- lavaan::sem(pt, data = dat, cluster = "id", fixed.x = FALSE, control = list(rel.tol = 1e-12))
  cat(k, "box-constrained fit converged:", lavaan::lavInspect(boxfit, "converged"), "\n")
  if (lavaan::lavInspect(boxfit, "converged")) candidates$box <- tl_lavaan_to_hand(boxfit)
  for (tol in c(1e-10, 1e-12, 1e-14)) {
    refined <- lavaan::sem(fc_model(TRUE, 0), data = dat, cluster = "id", fixed.x = FALSE, control = list(rel.tol = tol))
    cat("rel.tol", tol, lavaan::lavInspect(refined, "converged"), "\n")
    if (lavaan::lavInspect(refined, "converged")) candidates[[as.character(tol)]] <- tl_lavaan_to_hand(refined)
  }
  for (name in names(candidates)) {
    z <- candidates[[name]]
    variances <- tail(tl_paths(z$sb), 3) / (s * c(1, 1, k))^2
    print(variances)
    gap <- metrics(z) - ref
    idx <- which.max(abs(gap[-1]))
    cat(labels[idx], gap[-1][idx], "\n")
    cat(k, name, sprintf("ll %.12f gap %.3g moments %.3g", ref[1], gap[1], max(abs(gap[-1]))), "\n")
  }
  print(tl_paths(structure(sb, dimnames = list(tl_vars, tl_vars))))
}
