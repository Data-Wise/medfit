pkgload::load_all("medfit",quiet=TRUE)
set.seed(314)
n=256; x=rbinom(n,1,.5); z=sample(-2:2,n,TRUE); w=sample(-2:2,n,TRUE); m=1+x+z+w+rnorm(n);y=x+m+x*m+rnorm(n)
b=glm(y~x*m)
for(i in c(0,21:27)){
 h=2^-i;u=1+h*z;v=z+h*w
 a=glm(m~x+u+v)
 X=model.matrix(a)
 cat("i",i,"rank",a$rank,"conv",a$converged,"kappa",kappa(scale(X,center=FALSE),exact=T))
 if(a$rank<4){cat("\n");next}
 o=extract_mediation(a,model_y=b,treatment="x",mediator="m")
 g=.effect_gradients(o)$nde
 F=backsolve(qr.R(a$qr),diag(4))*sqrt(summary(a)$dispersion)
 se=sqrt(sum((c(g['b0'],0,g['m_u'],g['m_v'])%*%F)^2)+sum((c(0,1,0,g['theta3'])%*%backsolve(qr.R(b$qr),diag(4)))^2)*summary(b)$dispersion)
 cat(" a",o@a_path,"nde",o@nde,"cancel",sqrt(.variance_bound(g,o@vcov))/se,"factor_se",se,"lambda",min(svd(F/sqrt(rowSums(F^2)))$d)^2,"\n")
}
set.seed(10); Z=matrix(rnorm(4000*8),4000)
for(j in c(0,22,23,25,27)){
 u=1+2^-j*z; v=z+2^-j*w; a=glm(m~x+u+v)
 draw=function(k,idx)sweep(Z[,idx]%*%t(backsolve(qr.R(k$qr),diag(4))*sqrt(summary(k)$dispersion)),2,coef(k),"+")
 am=draw(a,1:4); by=draw(b,5:8)
 NDE=by[,2]+by[,4]*(am[,1]+mean(u)*am[,3]+mean(v)*am[,4])
 print(c(j=j,sd=sd(NDE),quantile(NDE,c(.025,.975))))
}
