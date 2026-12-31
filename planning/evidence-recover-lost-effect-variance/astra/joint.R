source("setup.R")
set.seed(24); n=200; X=rep(0:1,each=100); z=sample(-2:2,n,TRUE); e=rnorm(n); f=rnorm(n); Y=X+e+f+rnorm(n)
for(j in c(12,18,22,25)){
 L=2^j; M1=L+X+z+e; M2=M1+2*z; M2=M2+1e-4*f
 a=glm(M1~X+z); b=glm(M2~X+z); d=glm(I(M2-M1-2*z)~X+z); y=glm(Y~X*M1+M2+z)
 ms=list(a,b,y); obj=extract_mediation(a,mediator_models=list(b),model_y=y,treatment="X",mediator=c("M1","M2"),structure="parallel")
 F=facJ2(ms,c("m1_","m2_","y_"))
 print(c(all(is.finite(obj@vcov)),max(sapply(ms,delta)),sqrt(sum((F[2,]-F[5,])^2)),sqrt(vcov(d)[2,2]),(coef(b)[2]-coef(a)[2]-coef(d)[2])/sqrt(vcov(d)[2,2])))
}
for(j in c(8,9,10)){
 w=rep(1,n); w[1]=10^j; M=1e7+X+e; a=glm(M~X,weights=w); b=glm(I(M-M[1])~X,weights=w)
 print(c(j,delta(a),1-max(hatvalues(a)),sqrt(sum(fac1(a,T)[1,]^2)),sqrt(.vcov_hc3(b)[1,1]),sqrt(.vcov_hc3(a)[1,1])))
}
for(j in c(3,4,5)){
 v=10^j+z; M1=X+z+e; M2=2*X+M1+f; Y=X+M1+X*M1+M2+X*M2+rnorm(n)
 fit=function(u){
 a=glm(M1~X+u+I(u^2)); b=glm(M2~X+M1+u+I(u^2)); y=glm(Y~X*M1+X*M2+u+I(u^2))
 ms=list(a,b,y); obj=extract_mediation(a,mediator_models=list(b),model_y=y,treatment="X",mediator=c("M1","M2"),structure="serial")
 F=facJ2(ms,c("m1_","m2_","y_")); terms=c("nie","nde","te")
 list(delta=max(sapply(ms,delta)),se=se_fac(obj,F,terms),ref=se_v(obj,terms))}
 raw=fit(v); print(c(raw$delta,raw$se/fit(z)$ref-1))
}
