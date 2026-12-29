suppressPackageStartupMessages(library(Rmpfr))
set.seed(9); n=400; x=rbinom(n,1,.5); z=sample(-7:7,n,TRUE); e=rnorm(n); ey=rnorm(n)
u=z+1e5; m=2+.5*x+1e5*(z^2-mean(z^2))+e;y=x+.1*m+x*m+ey
ols=function(X,y) {
 A=mpfr(X,320); p=ncol(X); H=cbind(t(A)%*%A,t(A)%*%mpfr(y,320))
 for(i in seq_len(p)){
 H[i,]=H[i,]/H[i,i]
 for(j in setdiff(seq_len(p),i))H[j,]=H[j,]-H[i,]*H[j,i]
 }
 H[,p+1]
}
M=ols(cbind(1,x,u,u^2),m);Y=ols(cbind(1,x,m,x*m),y)
ref=sum(mpfr(m,320))/n-mean(x)*M[2]
print(asNumeric(c(ref,Y[2]+Y[4]*ref)))
