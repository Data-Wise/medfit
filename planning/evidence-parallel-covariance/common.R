# true r = .8 with different covariates: own residuals / sqrt(df df), trace divisor, common regression
sim<-function(n,p,miss=0,R=2000){set.seed(5); z<-replicate(R,{A<-matrix(rnorm(n*p),n);B<-matrix(rnorm(n*p),n);X<-rnorm(n);e<-matrix(rnorm(2*n),n)%*%chol(matrix(c(1,.8,.8,1),2))
 if(miss) e[,2]<-e[,2]+A%*%rep(miss,p)
 D1<-qr(cbind(1,X,A));D2<-qr(cbind(1,X,B));e1<-qr.resid(D1,e[,1]);e2<-qr.resid(D2,e[,2]);d<-n-p-2
 q1<-qr.Q(D1);q2<-qr.Q(D2); tr<-n-2*(p+2)+sum(crossprod(q1,q2)^2)
 s<-sqrt(sum(e1^2)*sum(e2^2))/d; J<-qr(cbind(1,X,A,B)); c1<-qr.resid(J,e[,1]);c2<-qr.resid(J,e[,2])
 h1<-(backsolve(qr.R(D1),t(q1)))[2,];h2<-(backsolve(qr.R(D2),t(q2)))[2,]
 k<-sum(h1*h2)
 c(own=sum(e1*e2)/d,trace=sum(e1*e2)/tr,common=if(n>2*p+2) sum(c1*c2)/sqrt(sum(c1^2)*sum(c2^2))*s else NA, a1=sum(h1*e[,1]),a2=sum(h2*e[,2]),k=k)}); r<-rowMeans(z); c(n=n,p=p,miss=miss,round(c(r[1:3],k=r[[6]],truecov=cov(z[4,],z[5,]),own=mean(z[1,]*z[6,]),common=mean(z[3,]*z[6,])),4))}
print(rbind(sim(40,10),sim(40,3),sim(200,10),sim(100,2),sim(100,2,.4)))
