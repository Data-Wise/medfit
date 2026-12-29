source("proto.R"); source("gate2.R"); quiet <- suppressWarnings; set.seed(25)
ev <- function(a, b, g, gb) { sa <- sqrt(sum(crossprod(fac1(a), g)^2)); sb <- sqrt(sum(crossprod(fac1(b), gb)^2)); c(se = abs(sa / sb - 1), est = abs(sum(g * coef(a)) - sum(gb * coef(b))) / sb) }
one <- function(eng, n, h) { X <- rbinom(n, 1, .5); z <- sample(-2:2, n, TRUE); q <- sample(-2:2, n, TRUE); u <- 1 + h * z; v <- z + h * q; M <- rnorm(n); a <- quiet(eng(M ~ X + u + v)); b <- eng(M ~ X + z + q); if (anyNA(coef(a))) return(NULL)
  # b_q in raw terms: v = z + h q, u = 1 + h z  => q coefficient = h * b_v ; intercept = b0 + b_u ; z = h b_u + b_v
  e1 <- ev(a, b, c(0, 0, 0, h), c(0, 0, 0, 1)); e2 <- ev(a, b, c(1, 0, 1, 0), c(1, 0, 0, 0)); e3 <- ev(a, b, c(0, 0, h, 1), c(0, 0, 1, 0)); G <- gate2(a); old <- gate1(a); c(max(e1[1], e2[1], e3[1]), max(e1[2], e2[2], e3[2]), sum(old), sum(old) + old[["cond"]] * (sqrt(n) - 1), sum(G), G[["design"]], G[["score"]]) }
r <- NULL; for (n in c(300, 1e4, 1e5, 1e6)) for (j in c(14, 18, 20, 21, 22, 24)) for (e in c("lm", "glm")) if (n < 1e6 || j >= 18) { o <- one(get(e), n, 2^-j); if (!is.null(o)) r <- rbind(r, data.frame(e, n, j, t(o))) }
names(r)[4:10] <- c("SE_err", "est_err", "rev4", "sqrt_df", "measured", "design", "score"); print(r, digits = 2, row.names = FALSE)
n <- 1e6; for (e in c("lm", "glm")) { c0 <- sample(0:4, n, TRUE); v <- 3e5 + c0; X <- rbinom(n, 1, .5); M <- 1 + X + .5 * (c0 - 2) + rnorm(n); a <- quiet(glm(M ~ X + v + I(v^2))); if (e == "lm") a <- lm(M ~ X + v + I(v^2), tol = 1e-13); cat("Fable's sound fit", e, signif(gate2(a), 2), "\n") }
