source("setup.R")
set.seed(40)
n=200; X=rep(0:1,each=100); z=sample(-3:3,n,TRUE); e=rnorm(n); f=rnorm(n)
for(j in c(30,36,40,44,48,52)){
 O=rep(2^j,n); M=O+round(X+z+e); a=glm(M~X+z+offset(O)); b=glm(I(M-O)~X+z)
 cat("offset",j,a$converged,delta(a),coef(a)[2],coef(b)[2],fac1(a)[2,2]/fac1(b)[2,2],sqrt(vcov(a)[2,2]/vcov(b)[2,2]),"\n")
}
for(j in c(0,25,32,37,40)){
 M1=2^j+X+z+e; M2=M1+1e-6*f
 a=glm(M1~X+z); b=glm(M2~X+z); d=glm(I(M2-M1)~X+z)
 F=facJ2(list(a,b),c('a','b'))
 cat("joint",j,delta(a),delta(b),sqrt(sum((F[2,]-F[5,])^2)),sqrt(vcov(d)[2,2]),"\n")
}
for(j in c(20,30,35,38)){
 M=2^j+X+e*ifelse(X==1,1e-3,1); w=10^seq(-6,6,length.out=n); w=sample(w)
 a=glm(M~X,weights=w); b=glm(I(M-2^j)~X,weights=w)
 cat("HC",j,delta(a),sqrt(sum(colSums(fac1(a,T))^2)),sqrt(sum(.vcov_hc3(b))),max(hatvalues(a)),"\n")
}
