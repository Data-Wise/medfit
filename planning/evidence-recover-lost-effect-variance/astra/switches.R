source("setup.R")
set.seed(24);n=200;X=rep(0:1,each=100);z=sample(-2:2,n,TRUE);e=rnorm(n);f=rnorm(n);Y=X+e+f+rnorm(n)
M=1e7+X+e;w=rep(1,n);w[1]=1e10
a=glm(M~X,weights=w);b=glm(Y~X*M,weights=w)
obj=extract_mediation(a,model_y=b,treatment="X",mediator="M",vcov_fun=.vcov_hc3)
F=facS(a,b,TRUE)
print(c(delta(a),delta(b),all(is.finite(obj@vcov)),min(svd(F/sqrt(rowSums(F^2)))$d)^2))
print(c(sqrt(sum(F[1,]^2)),sqrt(.vcov_hc3(glm(I(M-M[1])~X,weights=w))[1,1])))
print(c(length(obj@estimates),dim(F)))
print(c(se_fac(obj,F,T3)))
print(sqrt(.checked_variances(obj,.effect_gradients(obj))))
# check column pivot sensitivity of residual root for two similar residual columns
for(s in c(1,1.01)){
 M1=X+z+e; M2=X+s*e+1e-9*f
 ms=list(glm(M1~X+z),glm(M2~X+z))
 print(qr(sapply(ms,function(m)m$residuals/sqrt(m$df.residual)),LAPACK=TRUE)$pivot)
 root=facJ2(ms,c("a","b"))
 print(c(sqrt(sum((s*root[2,]-root[5,])^2)),sqrt(vcov(glm(I(M2-s*M1)~X+z))[2,2])))
}
