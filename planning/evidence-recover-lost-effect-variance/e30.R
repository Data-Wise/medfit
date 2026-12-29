# step 2 classes: a mediator nearly equal to the treatment, no product; total effect against Y ~ X + (M - X)
source("proto.R"); source("gate.R"); quiet <- suppressWarnings; set.seed(30); n <- 300
for (dl in 10^-(4:9)) { X <- rnorm(n); Z <- rnorm(n); M <- X + dl * Z; Y <- X + M + rnorm(n); d <- data.frame(X, M, Z, Y); a <- quiet(list(glm(M ~ X, data = d), glm(Y ~ X + M, data = d))); if (anyNA(coef(a[[2]]))) { cat(dl, "dropped\n"); next }
  x <- quiet(extract_mediation(a[[1]], model_y = a[[2]], treatment = "X", mediator = "M")); al <- coef(a[[1]])[["X"]]; g <- c(b = al, a = x@b_path, c_prime = 1); F <- facS(a[[1]], a[[2]]); i <- c("y_M", "m_X", "y_X"); f <- sqrt(sum(crossprod(F[i, ], g)^2))
  r <- glm(Y ~ X + Z, data = d); V <- vcov(r); gz <- c(1 + 0 * al, (al - 1) / dl); vy <- drop(gz %*% V[c("X", "Z"), c("X", "Z")] %*% gz); right <- sqrt(vy + x@b_path^2 * vcov(a[[1]])["X", "X"])
  se <- quiet(.effect_se(x, "te")); cat(dl, " today", se / right, " factor", f / right, " delta", sum(gate1(a[[2]])), "\n") }
