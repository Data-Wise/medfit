# Run from the package root. All comparisons use the original outcome units.
pkgload::load_all(quiet = TRUE)
source("tests/sim/twolevel-few-clusters-lib.R")
source("tests/testthat/helper-twolevel-likelihood.R")
source("planning/studies/few-clusters/S4b-native-moments.R")

data <- tl_data_balanced()
st <- tl_stats(data)
s <- vapply(data[tl_vars], function(x) sqrt(mean((x - mean(x))^2)), numeric(1))
ref <- tl_o8_closed_form(data)
variances <- tail(tl_paths(ref$sb), 3)
stopifnot(all(variances / s^2 > 0.001 + 1e-8), min(eigen(ref$sw, symmetric = TRUE)$values) > 0)
print(variances / s^2)

measure <- function(z, scale) {
  sw <- z$sw / outer(scale, scale)
  sb <- z$sb / outer(scale, scale)
  mu <- z$mu / scale
  c(logLik = tl_loglik(st, sw, sb, mu), mu / s, sw / outer(s, s), sb / outer(s, s))
}

reference <- measure(ref, rep(1, 3))
covariance_labels <- as.vector(outer(tl_vars, tl_vars, paste, sep = ","))
moment_labels <- c(paste("mean", tl_vars), paste("within", covariance_labels), paste("between", covariance_labels))
results <- list()
for (k in c(1, 10)) {
  scale <- c(1, 1, k)
  dat <- transform(data, Y = k * Y)
  for (arm in c("current", "zero", "floor")) {
    model <- fc_model()
    lav_model <- model
    bounds <- if (arm == "floor") 0.001 * (s * scale)^2 else rep(0, 3)
    if (arm != "current") {
      limits <- sprintf("%s ~~ lower(%.17g)*%s", tl_vars, bounds, tl_vars)
      model <- paste(c(model, limits), collapse = "\n")
      labels <- paste0("v", tl_vars)
      lav_model <- paste(c(
        lav_model, sprintf("%s ~~ %s*%s", tl_vars, labels, tl_vars),
        sprintf("%s > %.17g", labels, bounds)
      ), collapse = "\n")
    }
    native <- fit_sem(model, dat, cluster = "cluster")
    lav <- lavaan::sem(lav_model, data = dat, cluster = "cluster", fixed.x = FALSE)
    stopifnot(lavaan::lavInspect(lav, "converged"))
    fits <- list(native = s4b_native_moments(coef(native)), lavaan = tl_lavaan_to_hand(lav))
    for (engine in names(fits)) {
      z <- fits[[engine]]
      gap <- measure(z, scale) - reference
      slack <- (tail(tl_paths(z$sb), 3) - bounds) / (s * scale)^2
      stopifnot(all(slack > 1e-8))
      cat(k, arm, engine, sprintf("ll gap %.3g; max moment gap %.3g (%s)\n", gap[1], max(abs(gap[-1])), moment_labels[which.max(abs(gap[-1]))]))
      key <- paste(k, engine)
      results[[key]][[arm]] <- gap
    }
  }
}
for (key in names(results)) {
  arms <- do.call(cbind, results[[key]])
  cat(key, "largest pairwise moment gap", max(apply(arms[-1, ], 1, function(x) diff(range(x)))), "\n")
}
