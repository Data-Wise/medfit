suppressMessages(library(medfit))
set.seed(1); n <- 300
X <- rnorm(n); C1 <- rnorm(n); C2 <- rnorm(n)
e <- MASS::mvrnorm(n, c(0,0), matrix(c(1,.7,.7,1),2))
M1 <- .4*X + .3*C1 + e[,1]; M2 <- .45*X + .3*C2 + e[,2]
Y <- .3*X + .35*M1 + .3*M2 + rnorm(n)
d <- data.frame(X,M1,M2,Y,C1,C2)
tr <- function(expr) tryCatch(withCallingHandlers(expr, warning=function(w){cat("  WARN[",class(w)[1],"]:",conditionMessage(w),"\n");invokeRestart("muffleWarning")}, message=function(m){cat("  MSG:",conditionMessage(m));invokeRestart("muffleMessage")}), error=function(e){cat("  ERROR[",class(e)[1],"]:",conditionMessage(e),"\n");NULL})
txt0 <- "M1 ~ X\nM2 ~ X\nY ~ X + M1 + M2"
cat("== V2: fit_mediation(engine='sem') with 2 mediators, mediator=c()\n")
r <- tr(fit_mediation(engine="sem", model=txt0, data=d, treatment="X", mediator=c("M1","M2")))
cat("== mediator='M1', model has M2 too\n")
r <- tr(fit_mediation(engine="sem", model=txt0, data=d, treatment="X", mediator="M1")); if(!is.null(r)) {cat(class(r)[1],"\n"); print(tryCatch(nie(r),error=function(e)conditionMessage(e)))}
cat("== mediator='M1', engine_args structure='parallel'\n")
r <- tr(fit_mediation(engine="sem", model=txt0, data=d, treatment="X", mediator="M1", engine_args=list(structure="parallel"))); if(!is.null(r)) {cat(class(r)[1],"\n"); print(tryCatch(nie(r),error=function(e)conditionMessage(e)))}
cat("== glm engine with list formula_m\n")
r <- tr(fit_mediation(Y ~ X+M1+M2, list(M1~X, M2~X), data=d, treatment="X", mediator=c("M1","M2")))
cat("== fit_sem then extract\n")
f0 <- tr(fit_sem(txt0, d)); f1 <- tr(fit_sem(paste0(txt0,"\nM1 ~~ M2"), d)); fz <- tr(fit_sem(paste0(txt0,"\nM1 ~~ 0*M2"), d))
for (f in list(f0,f1,fz)) { x <- tr(extract_mediation(f, treatment="X", mediator=c("M1","M2"), outcome="Y")); cat(class(x)[1], " df=", f@df, "\n"); if(!is.null(x)) print(tryCatch(tidy(x)[,1:3],error=function(e)conditionMessage(e))) }
cat("== SEMFit table columns / rows for M1~~M2\n")
print(names(f0@table)); for (f in list(f0,f1,fz)) print(f@table[f@table$op=="~~" & ((f@table$lhs=="M1"&f@table$rhs=="M2")|(f@table$lhs=="M2"&f@table$rhs=="M1")),])
cat("model slot:", class(f0@model), "\n"); print(f0@model)
cat("== labeled r==0\n"); fl <- tr(fit_sem(paste0(txt0,"\nM1 ~~ r*M2\nr == 0"), d)); if(!is.null(fl)) print(fl@table[fl@table$op=="~~" & fl@table$lhs=="M1"&fl@table$rhs=="M2",])
cat("== tiny fixed value 1e-12 / start\n"); fs <- tr(fit_sem(paste0(txt0,"\nM1 ~~ 0.3*M2"), d)); if(!is.null(fs)) print(fs@table[fs@table$op=="~~" & fs@table$lhs=="M1"&fs@table$rhs=="M2",])
