# total indirect effect a1 b1 + a2 b2: SE from separate equations, from stacked scores, and the empirical SD
infl <- function(m, hc3=FALSE){ X <- model.matrix(m); if(inherits(m,"glm")){ w <- m$weights; z <- residuals(m,"working"); B <- summary(m)$cov.unscaled; S <- X*(w*z) } else { B <- summary(m)$cov.unscaled; S <- X*residuals(m) }
 if(hc3) S <- S/(1-hatvalues(m)); S%*%B }
one <- function(kind, rho, n=300){ X <- rbinom(n,1,.5); e1 <- rnorm(n); e2 <- rho*e1+sqrt(1-rho^2)*rnorm(n); s <- if(kind=="hc") 1+X else 1
 if(kind=="logit"){ M1 <- as.integer(-.3+.8*X+e1*1.2>0); M2 <- as.integer(-.3+.8*X+e2*1.2>0); m1 <- glm(M1~X,family=binomial); m2 <- glm(M2~X,family=binomial) } else { M1 <- .4*X+s*e1; M2 <- .4*X+s*e2; if(kind=="miss") { M1[sample(n,60)] <- NA; M2[sample(n,60)] <- NA }; m1 <- lm(M1~X); m2 <- lm(M2~X) }
 y <- lm(.4*M1+.4*M2+.2*X+rnorm(n)~X+M1+M2); a <- c(coef(m1)["X"],coef(m2)["X"]); b <- coef(y)[c("M1","M2")]
 vb <- vcov(y)[c("M1","M2"),c("M1","M2")]; rob <- kind=="hc"; i1 <- infl(m1,rob)[,"X"]; i2 <- infl(m2,rob)[,"X"]; k <- intersect(names(residuals(m1)),names(residuals(m2)))
 va <- diag(if(rob) c(sum(i1^2),sum(i2^2)) else c(vcov(m1)["X","X"],vcov(m2)["X","X"])); base <- drop(t(b)%*%va%*%b+t(a)%*%vb%*%a)
 names(i1) <- names(residuals(m1)); names(i2) <- names(residuals(m2)); va[1,2] <- va[2,1] <- sum(i1[k]*i2[k]); c(sum(a*b),sqrt(base),sqrt(drop(t(b)%*%va%*%b+t(a)%*%vb%*%a))) }
for(kind in c("lm","hc","logit","miss")) for(rho in c(0,.5,.8,-.5)) { r <- do.call(rbind,parallel::mclapply(1:3000,function(i){set.seed(i);one(kind,rho)},mc.cores=9)); cat(sprintf("%-6s rho %4.1f  empirical SD %.4f | separate %.4f (%+.0f%%) | with cross term %.4f (%+.0f%%)\n",kind,rho,sd(r[,1]),mean(r[,2]),100*(mean(r[,2])/sd(r[,1])-1),mean(r[,3]),100*(mean(r[,3])/sd(r[,1])-1))) }
