source("proto.R"); suppressMessages(library(Rmpfr)); set.seed(20)
cat("colMeans() against mean(), error in the joint NDE through .extract_joint_mediation_lm, in SE\n")
for (n in c(300, 3000, 30000, 100000)) { v <- 1e5 + 4 * runif(n); cc <- v - 100002; X <- rbinom(n, 1, .5); u <- rnorm(n); M1 <- X + cc + u + rnorm(n); M2 <- X + u + rnorm(n); Y <- X + M1 + M2 + .5 * X * M1 + .5 * X * M2 + rnorm(n); d <- data.frame(X, M1, M2, Y, v, cc)
  f <- function(z) { t <- sprintf("%s + I(%s^2)", z, z); m <- lapply(c(paste("M1 ~ X +", t), paste("M2 ~ X +", t), paste("Y ~ X*M1 + X*M2 +", t)), function(q) glm(as.formula(q), data = d)); suppressWarnings(extract_mediation(m[[1]], mediator_models = m[2], model_y = m[[3]], treatment = "X", mediator = c("M1", "M2"), structure = "parallel")) }
  a <- tryCatch(f("v"), error = function(e) NULL); b <- f("cc"); e <- asNumeric((mpfr(colMeans(cbind(v^2)), 200) - sum(mpfr(v, 200)^2) / n)); e2 <- asNumeric(mpfr(mean(v^2), 200) - sum(mpfr(v, 200)^2) / n)
  se <- .effect_se(b, "nde"); cat(n, "error of colMeans(v^2)", e, " mean(v^2)", e2, " NDE error in SE", if (is.null(a)) NA else (a@nde - b@nde) / se, "\n") }
