source("setup.R")
set.seed(45); n=200; X=rep(0:1,each=100); z=rnorm(n); M=3+X+z+rnorm(n); Y=X+M+rnorm(n)
Y=Y-coef(glm(Y~X*M))[4]*X*M
a=glm(M~X); b=glm(Y~X*M)
ex=function(s) extract_mediation(a,model_y=b,treatment="X",mediator="M",m_star=s)
x=ex(0); h=ex(1e18); F=facS(a,b)
for(i in list(x,h)) print(c(i@nde,i@total_effect,i@interaction, .Machine$double.eps*abs(i@interaction*i@m_star),se_fac(i,F,c("nde","te")), .effect_gradients(i)$nde["theta3"],ratio(i,"nde")))
copy=list(estimates=x@estimates,vcov=x@vcov,factor=F)
trust=function(y) identical(copy$estimates,y@estimates)&&identical(copy$vcov,y@vcov)
y=x;y@vcov[1,1]=y@vcov[1,1]*(1+2^-52);print(trust(y))
y=x;y@estimates[1]=y@estimates[1]*(1+2^-52);print(trust(y))
y=x;y@estimates=unname(y@estimates);print(trust(y))
A=F[sapply(names(x@estimates),alias_of,x=x,src=rownames(F)),];rownames(A)=names(x@estimates)
lam=function(B)min(svd(B/sqrt(rowSums(B^2)))$d)^2
print(c(lam(F),lam(A),ncol(A),nrow(A)))
copy$factor[]=0; print(trust(x))
for(j in c(52,53)){
 O=rep(2^j,n); M=O+2*(1:n%%4==0)+2*X
 a=glm(M~X+offset(O)); b=glm(I(M-O)~X)
 print(c(delta(a),a$converged,a$rank,coef(a)[2],sqrt(vcov(a)[2,2]),sqrt(vcov(b)[2,2]),sqrt(.vcov_hc3(a)[2,2]),sqrt(.vcov_hc3(b)[2,2])))
}
M=rbinom(n,1,plogis(-3+5*X+z)); v=z+10000
for(w0 in c(1,1e-12)){
 w=rep(w0,n);a=suppressWarnings(glm(M~X+v,weights=w,family=binomial()))
 b=glm(M~X+z,family=binomial())
 print(c(delta(a),a$converged,a$iter,coef(a)[2],coef(b)[2],sqrt(w0*vcov(a)[2,2]/vcov(b)[2,2])))
}
b=suppressWarnings(glm(M~X+z,weights=w,family=binomial(),control=glm.control(epsilon=1e-20)))
print(c(b$converged,b$iter,coef(b)[2],sqrt(vcov(a)[2,2]/vcov(b)[2,2])))
B=backsolve(qr.R(a$qr),diag(a$rank))
print(c(sqrt(sum(B[2,]^2)),sqrt(vcov(b)[2,2])))
print(c(sqrt(.checked_variances(h,.effect_gradients(h))[c("nde","te")]),sqrt(.checked_variances(x,.effect_gradients(x))[c("nde","te")])))
print(c(S7::prop_exists(x,"vcov_factor"),"covariance_factor"%in%getNamespaceExports("medfit")))
