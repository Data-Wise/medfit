# the same coverage cells through medfit itself: extract_mediation() and bootstrap_mediation()
suppressMessages(pkgload::load_all(Sys.getenv("SRC"),quiet=TRUE)); REP <- 2000; n <- 200
cov1 <- function(f) { r <- unlist(parallel::mclapply(1:REP,function(i){ set.seed(i); f(i) },mc.cores=9)); sprintf("%.3f (MC SE %.3f)",mean(r),sqrt(mean(r)*(1-mean(r))/REP)) }
par <- function(rho) function(i){ X <- rbinom(n,1,.5); e1 <- rnorm(n); d <- data.frame(X,M1=.4*X+e1,M2=.4*X+rho*e1+sqrt(1-rho^2)*rnorm(n)); d$Y <- .4*d$M1+.4*d$M2+rnorm(n)
 x <- extract_mediation(lm(M1~X,d),model_y=lm(Y~X+M1+M2,d),mediator_models=list(lm(M2~X,d)),treatment="X",mediator=c("M1","M2"),structure="parallel")
 b <- bootstrap_mediation(function(t) t[["a1"]]*t[["b1"]]+t[["a2"]]*t[["b2"]],method="parametric",mediation_data=x,n_boot=1000,seed=i); b@ci_lower<=.32&.32<=b@ci_upper }
nde <- function(g) function(i){ X <- rbinom(n,1,.5); C <- rnorm(n); d <- data.frame(X,C,M=1+.4*X+g*C+rnorm(n)); d$Y <- .1*X+.4*d$M+.5*X*d$M+.2*C+rnorm(n)
 x <- extract_mediation(lm(M~X+C,d),model_y=lm(Y~X*M+C,d),treatment="X",mediator="M"); r <- mediator_reference_mean(x)
 b <- bootstrap_mediation(function(t) t[["c_prime"]]+t[["theta3"]]*(sum(r$weights*t[names(r$weights)])+r$constant),method="parametric",mediation_data=x,n_boot=1000,seed=i); b@ci_lower<=.6&.6<=b@ci_upper }
for(r in c(0,.5,.8,-.5)) cat("parallel, total indirect effect, error correlation",r,cov1(par(r)),"\n"); for(g in c(1,3)) cat("population NDE, covariate effect",g,cov1(nde(g)),"\n")
