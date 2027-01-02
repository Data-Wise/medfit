sim<-function(n,p,miss,r=.8,R=3000){set.seed(5); z<-replicate(R,{A<-matrix(rnorm(n*p),n);B<-matrix(rnorm(n*p),n);X<-rnorm(n);e<-matrix(rnorm(2*n),n)%*%chol(matrix(c(1,r,r,1),2))
 e[,2]<-e[,2]+A%*%rep(miss,p)
 D1<-qr(cbind(1,X,A));D2<-qr(cbind(1,X,B));e1<-qr.resid(D1,e[,1]);e2<-qr.resid(D2,e[,2]);d<-n-p-2;q1<-qr.Q(D1);q2<-qr.Q(D2); tr<-n-2*(p+2)+sum(crossprod(q1,q2)^2)
 J<-qr(cbind(1,X,A,B)); c1<-qr.resid(J,e[,1]);c2<-qr.resid(J,e[,2]); s<-sqrt(sum(e1^2)*sum(e2^2))/d
 h1<-(backsolve(qr.R(D1),t(q1)))[2,];h2<-(backsolve(qr.R(D2),t(q2)))[2,];k<-sum(h1*h2)
 c(sum(e1*e2)/d*k,sum(e1*e2)/tr*k,if(n>2*p+2) sum(c1*c2)/sqrt(sum(c1^2)*sum(c2^2))*s*k else NA,sum(h1*e[,1]),sum(h2*e[,2]))}); r<-rowMeans(z); tc<-cov(z[4,],z[5,]); round(c(n=n,p=p,miss=miss,ratio_own=r[1]/tc,ratio_trace=r[2]/tc,ratio_common=r[3]/tc),3)}
print(rbind(sim(40,10,0),sim(100,10,0),sim(100,2,1),sim(1000,2,1),sim(1000,2,0),sim(20,8,0)))
