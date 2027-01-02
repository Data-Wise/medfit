suppressMessages(library(medfit))
set.seed(1); n <- 300
X <- rnorm(n); e <- MASS::mvrnorm(n, c(0,0), matrix(c(1,.7,.7,1),2))
M1 <- .4*X + e[,1]; M2 <- .45*X + e[,2]; Y <- .3*X + .35*M1 + .3*M2 + rnorm(n)
d <- data.frame(X,M1,M2,Y); d$B2 <- rbinom(n, 1, plogis(.5*X + e[,2]))
ex <- function(tag, m1, m2, my, med = c("M1","M2"), ...) { cat("==", tag, "\n"); r <- tryCatch(withCallingHandlers(extract_mediation(m1, model_y = my, mediator_models = list(m2), treatment = "X", mediator = med, ...), warning = function(w) {cat("  W[", class(w)[1], "]:", substr(conditionMessage(w),1,200), "\n"); invokeRestart("muffleWarning")}, message = function(m) {cat("  MSG:", substr(conditionMessage(m),1,200)); invokeRestart("muffleMessage")}), error = function(e) conditionMessage(e))
  if (is.character(r)) { cat("  ERROR:", substr(r,1,250), "\n"); return(invisible()) }
  t <- tidy(r); v <- r@vcov; cat("  ", class(r)[1], " nie", round(t$estimate[t$term=="nie"],4), "se", round(t$std_error[t$term=="nie"],4), " Cov(a1,a2):", if (all(c("a1","a2") %in% rownames(v))) signif(v["a1","a2"],4) else "n/a", "\n"); invisible(r) }
m1 <- lm(M1 ~ X, d); m2 <- lm(M2 ~ X, d); my <- lm(Y ~ X + M1 + M2, d)
x <- ex("plain parallel", m1, m2, my)
ex("serial forced parallel", m1, lm(M2 ~ X + M1, d), my, structure = "parallel")
ex("serial not forced", m1, lm(M2 ~ X + M1, d), my)
ex("binomial mediator", m1, glm(B2 ~ X, binomial, d), lm(Y ~ X + M1 + B2, d), med = c("M1","B2"))
ex("product in Y", m1, m2, lm(Y ~ X*M1 + M2, d))
w <- runif(n, .5, 2); ex("weights", lm(M1 ~ X, d, weights = w), lm(M2 ~ X, d, weights = w), lm(Y ~ X+M1+M2, d, weights = w))
d2 <- d; d2$M2[1:30] <- NA; ex("different rows (M2 has 30 NA)", m1, lm(M2 ~ X, d2), lm(Y ~ X + M1 + M2, d2))
d3 <- d[sample(n), ]; ex("same rows, different order", m1, lm(M2 ~ X, d3), my)
cat("== saved object and properties\n"); print(S7::prop_names(x)); tf <- tempfile(); saveRDS(x, tf); cat("size", file.size(tf), "\n")
cat("== glance / print today\n"); print(names(glance(x))); print(x)
