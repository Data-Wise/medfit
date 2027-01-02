# W is an unmeasured cause of M2 and Y only (M1-Y is unconfounded). Is a1 b1 still right?
set.seed(2); n <- 2e6; X <- rbinom(n,1,.5); f <- function(D,y) coef(lm.fit(D,y))
for (k in c("independent","shared cause","M1 -> M2")) { U <- rnorm(n); W <- rnorm(n); e1 <- rnorm(n); e2 <- rnorm(n)
 u <- if (k=="shared cause") U else 0; M1 <- .4*X+u+e1; M2 <- if (k=="M1 -> M2") .32*X+.7*M1+W+e2 else .6*X+u+W+e2
 Y <- .2*X+.5*M1+.3*M2+.8*W+rnorm(n); a1 <- f(cbind(1,X),M1)[2]; a2 <- f(cbind(1,X),M2)[2]; b <- f(cbind(1,X,M1,M2),Y)
 S <- cov(cbind(residuals(lm(M1~X)),residuals(lm(M2~X)))); bias <- solve(S,c(0,.8))
 cat(sprintf("%-13s a1b1 %.3f (truth .200)  a2b2 %.3f (.180)  sum %.3f (.380) | b bias %.3f %.3f, formula %.3f %.3f\n",k,a1*b[3],a2*b[4],a1*b[3]+a2*b[4],b[3]-.5,b[4]-.3,bias[1],bias[2])) }
