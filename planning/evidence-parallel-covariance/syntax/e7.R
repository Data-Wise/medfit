suppressMessages(library(medfit)); suppressMessages(library(lavaan))
set.seed(1); n <- 300
X <- rnorm(n); e <- MASS::mvrnorm(n, c(0,0), matrix(c(1,.7,.7,1),2))
M1 <- .4*X + e[,1]; M2 <- .45*X + e[,2]; Y <- .3*X + .35*M1 + .3*M2 + rnorm(n)
d <- data.frame(X,M1,M2,Y, g = rep(c("a","b"), n/2))
base <- "M1 ~ X\nM2 ~ X\nY ~ X + M1 + M2"
pr <- function(tag, f) { p <- parTable(f); r <- p[p$op=="~~" & p$lhs %in% c("M1","M2") & p$rhs %in% c("M1","M2") & p$lhs != p$rhs, c("lhs","rhs","group","user","free","ustart","est")]; cat("--", tag, if (!nrow(r)) ": NO ROW" else "", "\n"); if (nrow(r)) print(r, row.names = FALSE) }
pr("omitted", sem(base, d)); pr("free", sem(paste0(base,"\nM2 ~~ M1"), d)); pr("zero", sem(paste0(base,"\nM1 ~~ 0*M2"), d))
pr("r==0", sem(paste0(base,"\nM1 ~~ r*M2\nr == 0"), d)); pr("mediators only", sem("M1 ~ X\nM2 ~ X", d))
pr("multigroup c(0,NA)", sem(paste0(base,"\nM1 ~~ c(0,NA)*M2"), d, group = "g"))
pr("lavaan() no auto", lavaan("M1 ~ X\nM2 ~ X\nM1 ~~ M1\nM2 ~~ M2", d))
cat("\n== residual correlation for an omitted-zero lavaan fit: from where?\n")
f <- sem(base, d); r <- lavInspect(f, "sampstat")$cov - lavInspect(f, "implied")$cov
cat("S - Sigma[M1,M2]:", r["M1","M2"], " residual cov from lm:", cov(resid(lm(M1~X,d)), resid(lm(M2~X,d)))*(n-1)/n, " lavResiduals cor:", lavResiduals(f, type = "cor")$cov["M1","M2"], " resid cor lm:", cor(resid(lm(M1~X,d)), resid(lm(M2~X,d))), "\n")
cat("\n== V7: NA in @vcov and the default parametric bootstrap\n")
x <- extract_mediation(lm(M1~X,d), model_y = lm(Y~X+M1+M2,d), mediator_models = list(lm(M2~X,d)), treatment = "X", mediator = c("M1","M2"))
v <- x@vcov; cat("vcov names:", head(rownames(v), 12), "\n")
xna <- tryCatch({ y <- x; v2 <- v; v2["a1","a2"] <- v2["a2","a1"] <- NA; y@vcov <- v2; y }, error = function(e) { cat("  setting NA in vcov: ERROR", substr(conditionMessage(e),1,200), "\n"); NULL })
if (!is.null(xna)) { t <- tryCatch(tidy(xna), error = function(e) conditionMessage(e)); if (is.character(t)) cat("  tidy ERROR:", substr(t,1,200), "\n") else print(t[, 1:3])
  b <- tryCatch(bootstrap_mediation(function(theta) theta["a1"]*theta["b1"] + theta["a2"]*theta["b2"], method = "parametric", mediation_data = xna, n_boot = 50, seed = 1), error = function(e) conditionMessage(e)); cat("  parametric bootstrap with NA in vcov:", if (is.character(b)) paste("ERROR:", substr(b,1,200)) else "ran", "\n")
  cf <- tryCatch(confint(xna), error = function(e) conditionMessage(e)); cat("  confint:", if (is.character(cf)) substr(cf,1,150) else "ran", "\n") }
cat("\n== knitr\n")
if (requireNamespace("knitr", quietly = TRUE)) { src <- c("```{r}", "f <- function() { message('The residual covariance of M1 and M2 was not stated, so it was estimated.'); 1 }", "x <- f()", "g <- function() { warning('The model leaves out M1 ~~ M2'); 1 }", "y <- g()", "```", "```{r, message=FALSE, warning=FALSE}", "x <- f(); y <- g()", "```")
  out <- knitr::knit(text = src, quiet = TRUE); cat(out, "\n") }
