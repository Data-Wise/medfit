pkgload::load_all("medfit",quiet=TRUE)
set.seed(42); n=400; x=rbinom(n,1,.5); z=sample(-7:7,n,TRUE); m=1+.5*x+.2*z+rnorm(n); y=x+.1*m+x*m+.1*z+rnorm(n)
root=function(f) backsolve(qr.R(f$qr),diag(length(coef(f))))*if(inherits(f,"glm"))sqrt(summary(f)$dispersion) else sigma(f)
lambda=function(f) {A=root(f); min(svd(A/sqrt(rowSums(A^2)))$d)^2}
a=lm(m~x+z)
for(v in c(0,1e16)){
 Y=y+v;b=lm(Y~x+m+z)
 o=extract_mediation(a,model_y=b,treatment="x",mediator="m")
 set.seed(1); samp=sweep(matrix(rnorm(16000),4000)%*%t(root(b)),2,coef(b),"+")
 cat("lambda",min(lambda(a),lambda(b)),"SD",sqrt(vcov(b)[1,1]),"actual",sd(samp[,1]),"unique",length(unique(samp[,1])),"\n")
}
b=glm(I(y>1)~m+x+z,family=binomial(),control=glm.control(maxit=1))
o=extract_mediation(a,model_y=b,treatment="x",mediator="m");print(o@converged);print(lambda(b))
u=as.numeric(seq_along(x)==1)
f=glm(m~x+z+u)
Q=qr.Q(f$qr);rest=1-rowSums(Q^2); print(min(rest));print(all(is.finite(Q*(f$residuals/rest))));print(.vcov_hc3(f)[1,1])
d=data.frame(m,x,z,y,z2=z)
try(print(extract_mediation(glm(m~x+z+z2,data=d),model_y=glm(y~m*x,data=d),treatment="x",mediator="m",vcov_fun=.vcov_hc3)@nde))
o=extract_mediation(a,model_y=lm(y~x*m+z),treatment="x",mediator="m")
orig=o@vcov
S=S7::new_class("Sub",parent=InteractionMediationData)
q=do.call(S,S7::props(o));q@estimates["a"]=8
print(c(inherits=S7::S7_inherits(q,InteractionMediationData),identical=identical(orig,q@vcov)))
V=diag(c(0,1));print(.draw_parameters(3,c(6,1),V))
for(kind in c("model","sandwich")){
 for(side in c("m","y")){
 f=try(.fit_mediation_glm(if(side=="y") y~x*m+z+z2 else y~x*m+z,if(side=="m")m~x+z+z2 else m~x+z,d,"x","m",gaussian(),gaussian(),se_type=kind),silent=TRUE)
 cat(kind,side,if(inherits(f,"try-error")) as.character(f) else paste("nde",f@nde,"na in vcov",anyNA(f@vcov)),"\n")
 }
}
set.seed(10)
dr=.draw_parameters(4000,o@estimates,o@vcov)
cat("unequal aliases",sum(dr[,"a"]!=dr[,"m_x"]),"\n")
