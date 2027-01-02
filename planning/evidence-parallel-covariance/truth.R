# Known truth: which effect does each fitted number equal? n = 2e6, X randomized, linear, no products.
# TE = total effect of X, DE = effect not through (M1, M2); joint = TE - DE from the structural equations.
set.seed(1); n <- 2e6; X <- rbinom(n,1,.5)
fit <- function(M1,M2,Y){ a1 <- coef(lm.fit(cbind(1,X),M1))[2]; a2 <- coef(lm.fit(cbind(1,X),M2))[2]; b <- coef(lm.fit(cbind(1,X,M1,M2),Y)); e <- cbind(lm.fit(cbind(1,X),M1)$residuals, lm.fit(cbind(1,X),M2)$residuals)
 c(rho=cor(e)[1,2], a1b1=unname(a1*b[3]), a2b2=unname(a2*b[4]), sum=unname(a1*b[3]+a2*b[4]), single1=unname(a1*coef(lm.fit(cbind(1,X,M1),Y))[3]), single2=unname(a2*coef(lm.fit(cbind(1,X,M2),Y))[3])) }
B1 <- .5; B2 <- .3; cp <- .2; out <- list(); tr <- list()
e1 <- rnorm(n); e2 <- rnorm(n); eY <- rnorm(n); U <- rnorm(n)
# 0 independent
M1 <- .4*X+e1; M2 <- .6*X+e2; out$indep <- fit(M1,M2,cp*X+B1*M1+B2*M2+eY); tr$indep <- c(joint=.4*B1+.6*B2, viaM1_all=.4*B1, viaM2_all=.6*B2, viaM1_only=.4*B1, viaM2_only=.6*B2)
# i M1 -> M2 (d = .7); direct X->M2 .32 so the total effect on M2 is again .6
d <- .7; M1 <- .4*X+e1; M2 <- .32*X+d*M1+e2; out$M1_to_M2 <- fit(M1,M2,cp*X+B1*M1+B2*M2+eY); tr$M1_to_M2 <- c(.4*B1+.6*B2, .4*(B1+d*B2), .6*B2, .4*B1, .32*B2)
# ii shared cause, not of Y
M1 <- .4*X+U+e1; M2 <- .6*X+U+e2; out$U_shared <- fit(M1,M2,cp*X+B1*M1+B2*M2+eY); tr$U_shared <- c(.4*B1+.6*B2,.4*B1,.6*B2,.4*B1,.6*B2)
# iii shared cause that also affects Y
out$U_and_Y <- fit(M1,M2,cp*X+B1*M1+B2*M2+.8*U+eY); tr$U_and_Y <- tr$U_shared
# iv X -> L -> M1, M2 (L not a cause of Y)
L <- .5*X+U; M1 <- .1*X+.6*L+e1; M2 <- .2*X+.8*L+e2; out$X_to_L <- fit(M1,M2,cp*X+B1*M1+B2*M2+eY); tr$X_to_L <- c(.4*B1+.6*B2,.4*B1,.6*B2,.4*B1,.6*B2)
# iv' X -> L -> M1, M2 and L -> Y
out$X_to_L_Y <- fit(M1,M2,cp*X+B1*M1+B2*M2+.8*L+eY); tr$X_to_L_Y <- tr$X_to_L
cat("fitted\n"); print(round(do.call(rbind,out),3)); cat("truth\n"); print(round(do.call(rbind,tr),3))
# Products and logistic outcome: does the mediators' covariance enter the joint effect?
cat("\njoint NIE with outcome .2X + .5M1 + .3M2 + g M1M2, cov s(x)\n"); mu <- function(x) c(.4,.6)*x
for (g in c(0,.4)) for (s in list(c(0,0),c(.6,.6),c(.2,.7))) { z1 <- rnorm(n); z2 <- rnorm(n)
 M <- function(x) cbind(mu(x)[1]+z1, mu(x)[2]+s[x+1]*z1+sqrt(1-s[x+1]^2)*z2); y <- function(m) .5*m[,1]+.3*m[,2]+g*m[,1]*m[,2]; lg <- function(m) plogis(-.5+.2+1.5*m[,1]+1.5*m[,2])
 cat(sprintf("g %.1f cov %.1f/%.1f  NIE %.3f  sum a b %.3f | logistic outcome NIE %.4f\n", g, s[1], s[2], mean(y(M(1))-y(M(0))), .38, mean(lg(M(1))-lg(M(0))))) }
