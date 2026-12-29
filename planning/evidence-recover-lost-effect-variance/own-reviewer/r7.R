# extreme weights: F against exact arithmetic (Rmpfr), normal equations 500 bits
source("proto.R"); suppressMessages(library(Rmpfr)); set.seed(71)
ev<-function(X,w,g,y){P<-500;X<-mpfr(X,P);W<-mpfr(w,P);A<-t(X*W)%*%X;p<-ncol(X);b<-cbind(mpfr(g,P),t(X*W)%*%mpfr(y,P));for(j in 1:p){pv<-A[j,j];for(i in seq_len(p))if(i!=j){f<-A[i,j]/pv;A[i,]<-A[i,]-f*A[j,];b[i,]<-b[i,]-f*b[j,]}};D<-diag(A);be<-b[,2]/D;rs<-mpfr(y,P)-as.vector(X%*%be);list(v=sum(mpfr(g,P)*b[,1]/D)*sum(W*rs^2),est=sum(mpfr(g,P)*be))}
for(lw in c(0,3,6,10)) for(off in c(0,2000,20000)) for(r in 1:2){n<-60;c0<-sample(0:4,n,TRUE);v<-off+c0;X<-rbinom(n,1,.5);w<-10^runif(n,-lw,lw);y<-X+c0+rnorm(n);d<-data.frame(X,v,y,w);m<-suppressWarnings(glm(y~X+v+I(v^2),data=d,weights=w));if(anyNA(coef(m))){cat("drop",lw,off,"\n");next}
 D<-model.matrix(m);g<-c(1,0,colSums(w*D[,3:4])/sum(w));F<-fac1(m);z<-ev(D,w,g,y);se<-sqrt(asNumeric(z$v)/m$df.residual);f<-sqrt(sum(crossprod(F,g)^2));bd<-sum(abs(g)*sqrt(rowSums(F^2)))^2
 cat(sprintf("logw %2d off %6g  SE err %.1e  est err(SE) %.1e  bound/F2 %.1e conv %s\n",lw,off,f/se-1,asNumeric(sum(mpfr(g,500)*mpfr(coef(m),500))-z$est)/se,bd/f^2,m$converged))}
