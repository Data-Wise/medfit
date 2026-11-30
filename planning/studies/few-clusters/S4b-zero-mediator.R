# Run from the package root. Construct exact balanced ML sufficient statistics.
pkgload::load_all(quiet = TRUE)
source("tests/sim/twolevel-few-clusters-lib.R")
source("tests/testthat/helper-twolevel-likelihood.R")

clusters <- 40
size <- 6
within <- tl_sigma(0.5, 0.4, 0.2, 1, 0.8, 0.9)
between <- tl_sigma(0.5, 0.4, 0.2, 1, 0, 1)
alternative <- tl_sigma(0.5, 0.8, 0, 1, 0, 1)
contrasts3 <- function(n) qr.Q(qr(contr.helmert(n)[, 1:3]))
means <- sqrt(clusters) * contrasts3(clusters) %*% chol(between + within / size)
residuals <- sqrt(size - 1) * contrasts3(size) %*% chol(within)
id <- rep(seq_len(clusters), each = size)
z <- means[id, ] + residuals[rep(seq_len(size), clusters), ]
data <- data.frame(id = id, z)
names(data)[-1] <- tl_vars
reference <- tl_o8_closed_form(data, "id")
st <- tl_stats(data, "id")
ll <- tl_loglik(st, within, between, rep(0, 3))
stopifnot(
  max(abs(reference$sw - within), abs(reference$sb - between)) < 1e-12,
  max(abs(between - alternative)) < 1e-12,
  abs(ll - tl_loglik(st, within, alternative, rep(0, 3))) < 1e-10
)
sd_ratio <- sd(data$X) / sd(data$Y)
for (k in c(1, 10)) {
  dat <- transform(data, Y = k * Y)
  for (arm in c("zero", "fixed")) {
    native_model <- if (arm == "zero") {
      paste(fc_model(), "X ~~ lower(0)*X\nM ~~ lower(0)*M\nY ~~ lower(0)*Y")
    } else {
      paste(fc_model(), "M ~~ 0*M")
    }
    lav_model <- if (arm == "zero") fc_model(TRUE, 0) else native_model
    fit <- tryCatch(fit_sem(native_model, dat, cluster = "id"), error = identity)
    cat(k, arm, "native", if (inherits(fit, "error")) conditionMessage(fit) else "returned", "\n")
    if (!inherits(fit, "error")) print(coef(fit))
    lav_model <- paste(lav_model, "ind := a_b*b_b\ntotal := cp_b + a_b*b_b", sep = "\n")
    fit <- tryCatch(lavaan::sem(lav_model, data = dat, cluster = "id", fixed.x = FALSE), error = identity)
    if (inherits(fit, "error")) {
      cat(conditionMessage(fit), "\n")
      next
    }
    cat(k, arm, "lavaan converged:", lavaan::lavInspect(fit, "converged"), "\n")
    moments <- tl_lavaan_to_hand(fit)
    units <- c(1, 1, k)
    sw <- moments$sw / outer(units, units)
    sb <- moments$sb / outer(units, units)
    mu <- moments$mu / units
    scales <- sqrt(colMeans(as.matrix(data[tl_vars])^2))
    cat(
      "O8 likelihood gap", tl_loglik(st, sw, sb, mu) - ll,
      "max standardized moment gap", max(
        abs(mu / scales), abs((sw - within) / outer(scales, scales)),
        abs((sb - between) / outer(scales, scales))
      ), "\n"
    )
    pe <- lavaan::parameterEstimates(fit)
    print(as.data.frame(pe[pe$label %in% c("cp_b", "ind", "total"), c("label", "est", "se", "ci.lower", "ci.upper")]), digits = 9)
    cat("standardized total gap", (pe$est[pe$label == "total"] / k - 0.4) * sd_ratio, "\n")
  }
}
