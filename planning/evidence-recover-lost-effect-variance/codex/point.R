pkgload::load_all("medfit",quiet=TRUE)
root=function(f) backsolve(qr.R(f$qr),diag(length(coef(f))))*sqrt(summary(f)$dispersion)
set.seed(9); n=400; x=rbinom(n,1,.5); z=sample(-7:7,n,TRUE); e=rnorm(n); ey=rnorm(n)
for(A in c(0,1e3,1e5,1e6))for(K in c(0,1e5)){
 u=z+K; m=2+.5*x+A*(z^2-mean(z^2))+e; y=x+.1*m+x*m+ey; d=data.frame(x,m,y,u)
 a=glm(m~x+u+I(u^2),data=d); b=glm(y~x*m,data=d)
 cat("A",A,"K",K,"converged",a$converged,b$converged,"kappa",kappa(scale(model.matrix(a),center=FALSE),exact=T),"\n")
 for(star in if(A==0)c(0,1e18) else 0){
 o=extract_mediation(a,model_y=b,treatment="x",mediator="m",data=d,m_star=star)
 g=.effect_gradients(o)$nde
 fm=c(g['b0'],0,g['m_u'],g['m_I(u^2)'])%*%root(a)
 fy=c(0,1,0,g['theta3'])%*%root(b)
 se=sqrt(sum(fm^2)+sum(fy^2))
 cat("star",star,"g_theta",g['theta3'],"stable",mean(m)-mean(x)*coef(a)[2],"nde",o@nde,"SE",se,"ratio",sqrt(.variance_bound(g,o@vcov))/se,"old",suppressWarnings(.effect_se(o,"nde")),"\n")
 if(K==1e5&&A==0&&star==0){
   obj=o; snap=obj@vcov; obj@data=NULL;print(.effect_gradients(obj)$nde);print(mediator_reference_mean(obj))
   obj=o;obj@estimates["theta3"]=99;cat("edited",obj@estimates['theta3'],obj@interaction,identical(snap,obj@vcov),"\n")
   obj=o;obj@equations=NULL;print(identical(snap,obj@vcov))
   obj=o;obj@estimates=as.numeric(o@estimates);print(identical(snap,obj@vcov))
   obj=o;colnames(obj@vcov)=NULL;print(try(.effects_lost_in_rounding(obj)))
 }
 }
}
