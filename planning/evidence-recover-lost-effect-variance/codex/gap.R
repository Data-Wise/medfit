pkgload::load_all("medfit",quiet=TRUE)
set.seed(42); n=400; x=rbinom(n,1,.5); z=sample(-7:7,n,TRUE); m=1+.5*x+.2*z+rnorm(n); y=x+.1*m+x*m+.1*z+rnorm(n)
root=function(f) backsolve(qr.R(f$qr),diag(length(coef(f))))*sqrt(summary(f)$dispersion)
lambda=function(f) {A=root(f); min(svd(A/sqrt(rowSums(A^2)))$d)^2}
for(prod in c(TRUE,FALSE)) for(K in c(0,100000)) {
 d=data.frame(x,z,m,y,u=z+K)
 a=glm(m~x+z,d,family=gaussian()); b=glm(if(prod)y~x*m+u+I(u^2) else y~x+m+u+I(u^2),d,family=gaussian())
 t=extract_mediation(a,model_y=b,treatment="x",mediator="m",data=d)
 if(K==0)print(names(t@estimates))
 g=c("y_(Intercept)"=1,y_x=1,y_u=mean(d$u),"y_I(u^2)"=mean(d$u^2))
 stat=function(p)sum(g*p[names(g)])
 w=character()
 h=withCallingHandlers(bootstrap_mediation(stat,mediation_data=t,n_boot=4000,seed=12), warning=function(c){w<<-c(w,conditionMessage(c));invokeRestart("muffleWarning")})
 gf=setNames(rep(0,length(coef(b))),paste0("y_",names(coef(b))));gf[names(g)]=g
 correct=sqrt(sum((gf%*%root(b))^2))
 cat(prod,K,"rank",b$rank,"lost",.effects_lost_in_rounding(t),"warnings",length(w),"SD",sd(h@boot_estimates),"QR",correct,"ratio",sd(h@boot_estimates)/correct,"lambda",lambda(b),"\n")
 if(prod&&K==1e5){
 R=.standardize_vcov(t@vcov); ev=eigen(R,symmetric=T); S=ev$vectors%*%diag(sqrt(pmax(ev$values,0)))%*%t(ev$vectors); gs=rep(0,length(t@estimates));names(gs)=names(t@estimates);gs[names(g)]=g
 cat("symroot SD",sqrt(sum(((gs*sqrt(diag(t@vcov)))%*%S)^2)),"\n")
 }
}
