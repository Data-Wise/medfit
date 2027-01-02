suppressMessages(library(medfit)); suppressMessages(library(lavaan))
set.seed(1); n <- 300
X <- rnorm(n); C1 <- rnorm(n); e <- MASS::mvrnorm(n, c(0,0), matrix(c(1,.7,.7,1),2))
M1 <- .4*X + e[,1]; M2 <- .45*X + e[,2]; Y <- .3*X + .35*M1 + .3*M2 + rnorm(n)
d <- data.frame(X,M1,M2,Y,C1)
lab <- "M1 ~ a1*X\nM2 ~ a2*X\nY ~ cp*X + b1*M1 + b2*M2\ntot := a1*b1 + a2*b2\ns1 := a1*b1\ncon := a1*b1 - a2*b2"
g <- function(f) { pe <- parameterEstimates(f); v <- vcov(f); c(se_b1 = pe$se[pe$label=="b1"], se_s1 = pe$se[pe$label=="s1"], se_tot = pe$se[pe$label=="tot"], se_con = pe$se[pe$label=="con"], cov_a1a2 = v["a1","a2"]) }
res <- rbind(
 zero_default_expected = g(sem(lab, d)),
 zero_observed = g(sem(lab, d, information = "observed")),
 free_default = g(sem(paste0(lab, "\nM1 ~~ M2"), d)),
 free_observed = g(sem(paste0(lab, "\nM1 ~~ M2"), d, information = "observed")),
 zero_MLR = g(sem(lab, d, estimator = "MLR")),
 zero_robust_sem = g(sem(lab, d, se = "robust.sem")))
print(round(res, 5))
my <- lm(Y ~ X + M1 + M2, d); cat("OLS se(b1):", round(summary(my)$coef["M1",2],5), "\n")
cat("\n== medfit sem engine, omitted zero: model vs sandwich Cov(a1,a2)\n")
f0 <- fit_sem(lab, d); fs <- suppressWarnings(fit_sem(lab, d, se_type = "sandwich")); ff <- fit_sem(paste0(lab,"\nM1 ~~ M2"), d)
vn <- function(f) { v <- f@vcov; i <- grep("a1|M1~X", rownames(v))[1]; j <- grep("a2|M2~X", rownames(v))[1]; v[i,j] }
cat("model:", vn(f0), " sandwich:", vn(fs), " free:", vn(ff), "\n")
cat("\n== lm extraction today\n")
m1 <- lm(M1 ~ X, d); m2 <- lm(M2 ~ X, d)
x <- extract_mediation(m1, model_y = my, mediator_models = list(m2), treatment = "X", mediator = "M1"); cat(class(x)[1], "\n"); print(round(x@vcov[grep("^a", rownames(x@vcov)), grep("^a", colnames(x@vcov))], 6)); print(tidy(x)[tidy(x)$term == "nie", 1:3])
cat("Codex 5: serial model forced to parallel\n")
m2s <- lm(M2 ~ X + M1, d); r <- tryCatch(withCallingHandlers(extract_mediation(m1, model_y = my, mediator_models = list(m2s), treatment = "X", mediator = "M1", structure = "parallel"), warning = function(w) {cat("  W:", conditionMessage(w), "\n"); invokeRestart("muffleWarning")}), error = function(e) conditionMessage(e)); if (is.character(r)) cat("  ERROR:", r, "\n") else cat("  returned", class(r)[1], "nie", format(tidy(r)$estimate[tidy(r)$term=="nie"]), "\n")
cat("Codex 7: binomial mediator\n")
d$B2 <- rbinom(n, 1, plogis(.5*X + e[,2])); mb <- glm(B2 ~ X, binomial, d); myb <- lm(Y ~ X + M1 + B2, d)
r <- tryCatch(withCallingHandlers(extract_mediation(m1, model_y = myb, mediator_models = list(mb), treatment = "X", mediator = "M1"), warning = function(w) {cat("  W:", substr(conditionMessage(w),1,160), "\n"); invokeRestart("muffleWarning")}), error = function(e) conditionMessage(e)); if (is.character(r)) cat("  ERROR:", substr(r,1,200), "\n") else cat("  returned", class(r)[1], "\n")
cat("Codex 6: product\n")
myp <- lm(Y ~ X*M1 + M2, d); r <- tryCatch(suppressWarnings(extract_mediation(m1, model_y = myp, mediator_models = list(m2), treatment = "X", mediator = "M1")), error = function(e) conditionMessage(e)); if (is.character(r)) cat("  ERROR:", substr(r,1,200), "\n") else { cat("  ", class(r)[1], "\n"); v <- r@vcov; i <- grep("^m1_X$|^a1$", rownames(v))[1]; j <- grep("^m2_X$|^a2$", rownames(v))[1]; cat("  rows:", rownames(v)[c(i,j)], " cov:", v[i,j], "\n") }
cat("\n== agy 8: Var(b1) X1' diag(r1 r2) X2 Var(b2) against the stacked-OLS truth for Gaussian lm\n")
X1 <- model.matrix(m1); X2 <- model.matrix(m2); r1 <- resid(m1); r2 <- resid(m2)
agy <- vcov(m1) %*% (t(X1) %*% (X2 * (r1*r2))) %*% vcov(m2)
right_sand <- solve(crossprod(X1)) %*% (t(X1) %*% (X2 * (r1*r2))) %*% solve(crossprod(X2))
model_based <- sum(r1*r2)/(n-2) * solve(crossprod(X1)) %*% crossprod(X1, X2) %*% solve(crossprod(X2))
cat("agy formula:", agy[2,2], " correct sandwich:", right_sand[2,2], " model-based:", model_based[2,2], " sem free:", vn(ff), "\n")
cat("\n== weights: lm with weights today\n")
w <- runif(n, .5, 2); r <- tryCatch(withCallingHandlers(extract_mediation(lm(M1 ~ X, d, weights = w), model_y = lm(Y ~ X+M1+M2, d, weights = w), mediator_models = list(lm(M2 ~ X, d, weights = w)), treatment = "X", mediator = "M1"), warning = function(w) {cat("  W:", substr(conditionMessage(w),1,160), "\n"); invokeRestart("muffleWarning")}), error = function(e) conditionMessage(e)); cat("  ", if (is.character(r)) r else class(r)[1], "\n")
