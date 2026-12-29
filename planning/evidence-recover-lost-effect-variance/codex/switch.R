pkgload::load_all("medfit",quiet=TRUE)
set.seed(42); n=400; x=rbinom(n,1,.5); z=sample(-7:7,n,TRUE); m=1+.5*x+.2*z+rnorm(n); y=x+.1*m+x*m+.1*z+rnorm(n)
a=glm(m~x+z)
root=function(f) backsolve(qr.R(f$qr),diag(length(coef(f))))*sqrt(summary(f)$dispersion)
getfit=function(K){
 u=z+K;b=glm(y~x*m+u+I(u^2)); B=root(b)
 list(b=b,L=min(svd(B/sqrt(rowSums(B^2)))$d)^2,B=B)
}
k=uniroot(function(K)getfit(K)$L-1e-13,c(100,10000),tol=1e-7)$root
for(K in c(0,k*(1-1e-6),k*(1+1e-6))){
 f=getfit(K); obj=extract_mediation(a,model_y=f$b,treatment="x",mediator="m")
 V=obj@vcov; mu=obj@estimates; nboot=4000
 set.seed(10); d=.draw_parameters(nboot,mu,V,.effects_lost_in_rounding(obj));after=.Random.seed
 set.seed(10); zz=matrix(rnorm(nboot*length(mu)),nboot); be=sweep(zz[,4:9]%*%t(f$B),2,coef(f$b),"+")
 cat("K",K,"lambda",f$L,"alias",max(abs(d[,"a"]-d[,"m_x"])),"rng",identical(after,.Random.seed),"\n")
 v=c(1,1,0,mean(z+K),mean((z+K)^2),0)
 old=d[,4:9]%*%v; new=be%*%v
 cat("old",sd(old),"new",sd(new),"maxmove",max(abs(old-new))/sd(new),"\n")
 if(K==0) {
   saveRDS(obj,"tmp/object.rds");print(identical(readRDS("tmp/object.rds")@vcov,V))
   names(dimnames(V))=c("r","c");cat("labels",identical(obj@vcov,V),"\n")
   u=obj; colnames(u@vcov)=NULL; print(try(bootstrap_mediation(function(p)p[1],mediation_data=u,n_boot=100)@estimate))
 }
}
F1=rbind(c(1,0),c(1,1e-9)); F2=rbind(c(1,0),c(1,3e-9))
print(identical(tcrossprod(F1),tcrossprod(F2)));print((1^2+3^2)/2)
cat("coverage fail per cell",pbinom(4699,5000,.95)+pbinom(4800,5000,.95,lower.tail=FALSE),"\n")
for(v in c(0,k*(1-1e-6),k*(1+1e-6),1e5)){
 f=getfit(v);L2=min(eigen(cov2cor(vcov(f$b)),symmetric=TRUE,only.values=TRUE)$values)
 cat(v,"factor",f$L,"vcov",L2,"same branch",(L2<1e-13)==(f$L<1e-13),"\n")
}
for(v in k*(1+(-10:10)*1e-5)){
 f=getfit(v);L2=min(eigen(cov2cor(vcov(f$b)),symmetric=TRUE,only.values=TRUE)$values)
 if((L2<1e-13)!=(f$L<1e-13)){cat("disagreement",sprintf("%.10f",v),"factor",f$L,"vcov",L2,"\n");break}
}
