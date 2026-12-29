# coverage of the 95% parametric percentile interval, computed as medfit does: N(theta, V) draws, type-7 quantiles
REP <- 5000; B <- 1000
ols <- function(X,y,hc=FALSE){ q <- qr(X); b <- qr.coef(q,y); e <- y-X%*%b; Ri <- backsolve(qr.R(q),diag(ncol(X))); BX <- tcrossprod(Ri); if(!hc) V <- BX*sum(e^2)/(nrow(X)-ncol(X)) else { h <- rowSums(qr.Q(q)^2); Z <- (X%*%BX)*as.vector(e/(1-h)); V <- crossprod(Z) }; list(b=drop(b),V=V) }
dr <- function(f){ L <- t(chol(f$V)); f$b + L%*%matrix(rnorm(length(f$b)*B),length(f$b)) }
ci <- function(z) quantile(z,c(.025,.975),names=FALSE)
run <- function(n,a,b,hc=FALSE,t3=0,het=0,gam=0,tail=FALSE,rho=NULL) { r <- parallel::mclapply(1:REP,function(i){ set.seed(i); X <- rbinom(n,1,.5); C <- rnorm(n); er <- function() if(tail) (rexp(n)-1) else rnorm(n)
  if(!is.null(rho)){ e1 <- rnorm(n); e2 <- rho*e1+sqrt(1-rho^2)*rnorm(n); M1 <- a*X+e1; M2 <- a*X+e2; Y <- b*M1+b*M2+rnorm(n); f1 <- dr(ols(cbind(1,X),M1)); f2 <- dr(ols(cbind(1,X),M2)); g <- dr(ols(cbind(1,X,M1,M2),Y)); q <- ci(f1[2,]*g[3,]+f2[2,]*g[4,]); return(c(q[1]<=2*a*b&2*a*b<=q[2],q[1]>2*a*b,NA)) }
  M <- 1+a*X+gam*C+er()*(1+het*X); Y <- .1*X+b*M+t3*X*M+.2*C+er()*(1+het*X); f <- dr(ols(cbind(1,X,C),M,hc)); g <- dr(ols(cbind(1,X,M,X*M,C)[,c(TRUE,TRUE,TRUE,t3!=0,TRUE)],Y,hc))
  nie <- a*(b+t3); q <- ci(f[2,]*(g[3,]+if(t3!=0) g[4,] else 0)); nde <- .1+t3*1; k <- if(t3!=0) {z <- ci(g[2,]+g[4,]*(f[1,]+f[3,]*mean(C))); z[1]<=nde&nde<=z[2]} else NA
  c(q[1]<=nie&nie<=q[2], q[1]>nie, k) },mc.cores=9); r <- do.call(rbind,r); sprintf("NIE %.3f (interval above the truth %.3f)%s",mean(r[,1]),mean(r[,2]),if(is.na(r[1,3])) "" else sprintf("  NDE %.3f",mean(r[,3]))) }
RNGkind("L'Ecuyer-CMRG")
for(n in c(50,200,1000)) for(p in list(c(0,0),c(0,.4),c(.15,.15),c(.4,.4))) cat("simple n",n," a,b",p," ",run(n,p[1],p[2]),"\n")
for(n in c(50,200)) { cat("unequal spread, model-based n",n,run(n,.4,.4,FALSE,t3=.3,het=2),"\n"); cat("unequal spread, HC3 n",n,run(n,.4,.4,TRUE,t3=.3,het=2),"\n"); cat("skewed errors n",n,run(n,.4,.4,tail=TRUE),"\n") }
for(g in c(0,1,3)) cat("covariate mean estimated, theta3 .5, gamma",g,"n 200",run(200,.4,.4,t3=.5,gam=g),"\n")
for(r in c(0,.5,.8,-.5)) cat("parallel, error correlation",r,"n 200",run(200,.4,.4,rho=r),"\n")
