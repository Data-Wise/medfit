source("setup.R")
set.seed(24); n=200; X=rep(0:1,each=100); z=sample(-2:2,n,TRUE); e=rnorm(n); f=rnorm(n); Y=X+e+f+rnorm(n)
for(j in c(32,36,39)){
 L=2^j; M1=L+X+z+e; M2=M1; M2[1]=M2[1]+2^(j-51)
 a=glm(M1~X+z); b=glm(M2~X+z); d=glm(I(M2-M1)~X+z)
 F=facJ2(list(a,b),c('a','b'))
 print(c(max(delta(a),delta(b)),sqrt(sum((F[2,]-F[5,])^2)),sqrt(vcov(d)[2,2]),(coef(b)[2]-coef(a)[2]-coef(d)[2])/sqrt(vcov(d)[2,2])))
}
for(j in c(6,8,9,10,11,12)){
 w=rep(1,n); w[1]=10^j; M=1000+X+e; a=glm(M~X,weights=w); b=glm(I(M-M[1])~X,weights=w)
 print(c(j,delta(a),1-max(hatvalues(a)),sqrt(sum(fac1(a,T)[1,]^2)),sqrt(.vcov_hc3(b)[1,1]),abs(sum(fac1(a,T)[1,]^2)/.vcov_hc3(a)[1,1]-1)))
}
for(j in c(39,41)){
 L=2^j; M=L+X+e; a=glm(M~X); b=glm(I(M-L)~X)
 print(c(delta(a),abs(coef(a)[2]-coef(b)[2])/sqrt(vcov(b)[2,2]),sqrt(vcov(a)[2,2]/vcov(b)[2,2])-1))
}
for(j in c(8,12,15)){
 L=10^j; M1=X+z+e; M2=L*M1+f; Y=X+M1+X*M1+rnorm(n)
 ms=list(glm(M1~X+z),glm(M2~X+M1+z),glm(Y~X*M1+M2))
 print(sapply(ms,delta))
}
