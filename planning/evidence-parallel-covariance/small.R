# Cost of the extra term when it is truly zero, and zero-model vs free-model estimates. Homoskedastic lm.
go <- function(n,rho,R=20000){ X <- rep(0:1,length.out=n); r <- do.call(rbind,parallel::mclapply(seq_len(R),function(i){ set.seed(i+1e5*n)
 e1 <- rnorm(n); e2 <- rho*e1+sqrt(1-rho^2)*rnorm(n); M1 <- .4*X+e1; M2 <- .4*X+e2; Y <- .4*M1+.4*M2+rnorm(n)
 D <- cbind(1,X); f1 <- lm.fit(D,M1); f2 <- lm.fit(D,M2); Dy <- cbind(1,X,M1,M2); fy <- lm.fit(Dy,Y); a <- c(f1$coefficients[2],f2$coefficients[2]); b <- fy$coefficients[3:4]
 xx <- solve(crossprod(D))[2,2]; S <- crossprod(cbind(f1$residuals,f2$residuals))/(n-2); Vb <- solve(crossprod(Dy))[3:4,3:4]*sum(fy$residuals^2)/(n-4)
 est <- sum(a*b); base <- drop(t(a)%*%Vb%*%a); v0 <- base+sum(b^2*diag(S))*xx; v1 <- base+drop(t(b)%*%S%*%b)*xx
 p <- cor.test(f1$residuals,f2$residuals)$p.value; vp <- if(p<.05) v1 else v0; q <- qnorm(.975)
 c(est,v0,v1,abs(est-.32)<q*sqrt(v0),abs(est-.32)<q*sqrt(v1),abs(est-.32)<q*sqrt(vp)) },mc.cores=6))
 cat(sprintf("n %3d rho %4.1f  SD %.4f  rms SE zero %.4f free %.4f | coverage zero %.3f free %.3f pretest %.3f\n",n,rho,sd(r[,1]),sqrt(mean(r[,2])),sqrt(mean(r[,3])),mean(r[,4]),mean(r[,5]),mean(r[,6]))) }
for(n in c(20,50,100)) for(rho in c(0,.3,.8,-.5)) go(n,rho)
