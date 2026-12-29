pkgload::load_all("medfit",quiet=TRUE)
set.seed(123)
n=160; z=rnorm(n);x=rbinom(n,1,.4);w=sample(0:4,n,TRUE); o=rnorm(n);z[5]=NA
m=x+o+rnorm(n); y=rbinom(n,1,.5)
for(f in list(glm(m~x+z+offset(o),weights=w,na.action=na.exclude),glm(y~x+z+offset(o),weights=w,na.action=na.exclude,family=binomial("probit")))){
 Q=qr.Q(f$qr);R=qr.R(f$qr);i=match(rownames(f$qr$qr),rownames(model.matrix(f)))
 D=(sqrt(f$weights)*f$residuals)[i]/(1-rowSums(Q^2))
 U=qr.R(qr(Q*D))
 F=backsolve(R,t(U))
 cat("rows",nrow(Q),length(f$residuals),"HC",max(abs(tcrossprod(F)-.vcov_hc3(f))),"wrong orientation",max(abs(tcrossprod(backsolve(R,U))-.vcov_hc3(f))),"model",max(abs(tcrossprod(backsolve(R,diag(3)))*summary(f)$dispersion-vcov(f))),"\n")
 if(f$family$family=="gaussian"){
 W=f$prior.weights;X=model.matrix(f);g=drop(W%*%X/sum(W));xb=g[2];g[2]=0
 correct=solve(t(R),g);shortcut=drop(crossprod(Q,rep(1/nrow(Q),nrow(Q))))-xb*solve(t(R),c(0,1,0))
 fixed=drop(crossprod(Q,sqrt(W[i])/sum(W)))-xb*solve(t(R),c(0,1,0))
 print(c(error=max(abs(shortcut-correct)),fixed=max(abs(fixed-correct)),truth=sum(correct^2)*summary(f)$dispersion,closed=summary(f)$dispersion/sum(W)+xb^2*vcov(f)[2,2]))
 }
}
m=sample(-5:5,n,T); o=sample(-2:2,n,T);y=rnorm(n); noise=rnorm(n)
for(delta in c(0,1e-9)){
 m2=m+o+delta*noise
 a=lm(m~x);b=lm(m2~x+offset(o));cfit=lm(y~x*(m+m2))
 j=extract_mediation(a,mediator_models=list(b),model_y=cfit,treatment="x",mediator=c("m","m2"))
 L=cbind(a$residuals,b$residuals)/sqrt(a$df.residual)
 G=crossprod(L); print(eigen(G)$values)
 H=t(qr.R(qr(L)))
 cat("delta",delta,"contrast SD true",sqrt(sum((L[,1]-L[,2])^2)),"gram",sqrt(max(0,G[1,1]+G[2,2]-2*G[1,2])),"qr",sqrt(sum((H[1,]-H[2,])^2)),"\n")
 models=list(a,b,cfit);L=do.call(cbind,lapply(models,function(f)f$residuals/sqrt(f$df.residual)))
 u0=qr(L);print(u0$pivot);T0=t(qr.R(u0))[order(u0$pivot),];Q=lapply(models,function(f)qr.Q(f$qr))
 B=do.call(rbind,lapply(1:3,function(l)do.call(cbind,lapply(1:3,function(e)T0[e,l]*Q[[e]]))))
 U=qr(B);S=t(qr.R(U))[order(U$pivot),]
 F=do.call(rbind,Map(function(f,i)backsolve(qr.R(f$qr),S[i,,drop=FALSE]),models,list(1:2,3:4,5:10)))
 print(U$pivot);print(max(abs(tcrossprod(F)-j@vcov[1:10,1:10])))
}
