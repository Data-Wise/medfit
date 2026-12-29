# is the 1e26 limit a sound guide to the estimate? glm eps 1e-14; ratio uses F. Signal/noise and shifts vary.
source("proto.R"); set.seed(101); out<-list(); t0<-Sys.time()
while(difftime(Sys.time(),t0,units="secs")<150){case<-sample(c("base","Yshift1e8","Yshift1e10","noise1e-6","C_signal1e6"),1);off<-10^runif(1,3,6.5);n<-150;sp<-sample(c(4,30),1);c0<-sample(0:sp,n,TRUE);v<-off+c0;cc<-c0-sp/2;pw<-sample(2:3,1);X<-rbinom(n,1,.5);ns<-if(case=="noise1e-6")1e-6 else 1;k<-if(case=="C_signal1e6")1e6 else 1
 M<-.5*X+cc/sp+rnorm(n);Y<-X+M+.3*X*M+k*cc/sp+ns*rnorm(n)+c(Yshift1e8=1e8,Yshift1e10=1e10,base=0,"noise1e-6"=0,C_signal1e6=0)[[case]];d<-data.frame(X,M,Y,v,cc)
 tr<-function(z)paste(sprintf("I(%s^%d)",z,1:pw),collapse="+");eps<-sample(c(1e-8,1e-14),1);f<-function(z)suppressWarnings(list(glm(as.formula(paste("M~X+",tr(z))),data=d,control=glm.control(epsilon=eps)),glm(as.formula(paste("Y~X*M+",tr(z))),data=d,control=glm.control(epsilon=eps))))
 a<-f("v");b<-f("cc");if(anyNA(unlist(lapply(a,coef))))next;ex<-function(m)tryCatch(suppressWarnings(extract_mediation(m[[1]],model_y=m[[2]],treatment="X",mediator="M")),error=function(e)NULL);xa<-ex(a);xb<-ex(b);if(is.null(xa)||is.null(xb))next
 F<-facS(a[[1]],a[[2]]);r<-se_v(xb,T3);sf<-se_fac(xa,F,T3);bd<-sapply(.effect_gradients(xa)[T3],.variance_bound,vc=xa@vcov);j<-2
 out[[length(out)+1]]<-data.frame(case,eps,lr=log10(bd[[j]]/sf[[j]]^2),eSE=abs(sf[[j]]/r[[j]]-1),eEst=abs(xa@nde-xb@nde)/r[[j]])}
o<-do.call(rbind,out);o$b<-cut(o$lr,c(-1,15,18,20,22,24,25,26,27,28,40));z<-aggregate(cbind(eSE,eEst,n=1)~b+case,o,function(z)if(all(z==1))length(z) else max(z));print(z,digits=2);cat("default eps: max log10 ratio",max(o$lr[o$eps==1e-8]),"max est err",max(o$eEst[o$eps==1e-8]),"\n")
