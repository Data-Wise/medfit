# estimate error in SE vs the 1e26 rule when signal/noise is high or outcome/mediator is far from 0
source("proto.R"); set.seed(31); out<-list()
for (case in c("base","Yshift1e6","Yscale1e-8","Msignal1e4","Ysignal1e4","noise1e-4","Mshift1e5")) for (off in c(2000,20000,1e5)) for(sp in c(4,30)) for (hc in 0:1) for (rep in 1:4) {
 n<-200;c0<-sample(0:sp,n,TRUE);v<-off+c0;X<-rbinom(n,1,.5);e<-rnorm(n);u<-rnorm(n); ns<-if(case=="noise1e-4")1e-4 else 1
 M<-.5*X+c0/sp*(if(case=="Msignal1e4")1e4 else 1)+e*ns+(case=="Mshift1e5")*1e5; Y<-X+M+.3*X*M+c0/sp*(if(case=="Ysignal1e4")1e4 else 1)+u*ns+(case=="Yshift1e6")*1e6; if(case=="Yscale1e-8")Y<-Y*1e-8
 d<-data.frame(X,M,Y,v,cc=v-off-sp/2); f<-function(z)suppressWarnings(list(glm(as.formula(sprintf("M~X+%s+I(%s^2)",z,z)),data=d),glm(as.formula(sprintf("Y~X*M+%s+I(%s^2)",z,z)),data=d)))
 a<-f("v");b<-f("cc"); if(anyNA(unlist(lapply(a,coef))))next
 ex<-function(m)tryCatch(suppressWarnings(extract_mediation(m[[1]],model_y=m[[2]],treatment="X",mediator="M",vcov_fun=if(hc).vcov_hc3 else stats::vcov)),error=function(e)NULL)
 xa<-ex(a);xb<-ex(b); if(is.null(xa)){cat("ERR",case,off,"\n");next}; F<-facS(a[[1]],a[[2]],hc); r<-se_v(xb,T3); sf<-se_fac(xa,F,T3); bd<-sapply(.effect_gradients(xa)[T3],.variance_bound,vc=xa@vcov)
 out[[length(out)+1]]<-data.frame(case,off,hc,ratF=max(bd/sf^2),errSE=max(abs(sf/r-1)),errEst=max(abs(c(xa@int_ref-xb@int_ref,xa@nde-xb@nde,xa@total_effect-xb@total_effect))/r),conv=a[[1]]$converged&&a[[2]]$converged)}
o<-do.call(rbind,out); print(aggregate(cbind(ratF,errSE,errEst)~case+off,o,max),digits=2)
