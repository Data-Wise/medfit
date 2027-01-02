source("common.R"); suppressMessages(library(lavaan))
me<-function(I){if(!all(is.finite(I))||any(diag(I)<=0))return(NA);d<-1/sqrt(diag(I));min(eigen(I*outer(d,d),TRUE,TRUE)$values)}
proj<-function(I,f){J<-tryCatch(rbind(f@Model@ceq.JAC),error=function(e)NULL);if(is.null(J)||!nrow(J))return(I);Z<-qr.Q(qr(t(J)),complete=TRUE)[,-seq_len(qr(J)$rank),drop=FALSE];d<-1/sqrt(diag(I));I<-I*outer(d,d);Z<-qr.Q(qr(Z/d));t(Z)%*%I%*%Z}
E0<-new.env(); trace<-NULL
nat<-function(t,d,...){H<-new.env();H$o<-H$e<-NA
 f0<-.sem_info_observed; ns<-asNamespace("medfit"); g<-function(theta,ram,smp,ctr=NULL){I<-f0(theta,ram,smp,ctr);H$o<-me(I);H$e<-tryCatch(me(.sem_info_expected(theta,ram,smp,ctr)),error=function(e)NA);I}
 unlockBinding(".sem_info_observed",ns);assign(".sem_info_observed",g,ns);on.exit(assign(".sem_info_observed",f0,ns))
 r<-suppressWarnings(suppressMessages(tryCatch({f<-fit_sem(t,d,...);if(anyNA(vcov(f)))"NA-vcov" else "ok"},error=function(e)substr(conditionMessage(e),1,45))));c(o=H$o,e=H$e,r=r)}
lv<-function(t,d,...){f<-suppressWarnings(tryCatch(sem(t,d,...),error=function(e)NULL));if(is.null(f))return(c(NA,NA,"err"));o<-tryCatch(suppressWarnings(lavInspect(f,"information.observed")),error=function(e)NULL);e<-tryCatch(suppressWarnings(lavInspect(f,"information.expected")),error=function(e)NULL);c(if(is.null(o))NA else me(o),if(is.null(e))NA else me(e),if(!lavInspect(f,"converged"))"noconv" else if(is.null(tryCatch(suppressWarnings(vcov(f)),error=function(e)NULL))||anyNA(suppressWarnings(vcov(f))))"NA-vcov" else "ok")}
g3<-function(x)format(suppressWarnings(as.numeric(x)),digits=2,width=9)
row<-function(lab,t,d,truth,...){a<-nat(t,d);b<-lv(t,d,...);cat(sprintf("%-46s %-7s sem obs %s exp %s %-10s | lav obs %s exp %s %s\n",lab,truth,g3(a[1]),g3(a[2]),a[3],g3(b[1]),g3(b[2]),b[3]))}
gen<-function(n,rho=.5,pi=.5,b=c(.4,.3)){X<-rep(0:1,length.out=n);Z<-rnorm(n);C<-rnorm(n);U<-rnorm(n);M1<-.4*X+pi*Z+sqrt(rho)*U+sqrt(1-rho)*rnorm(n);M2<-.4*X+sqrt(rho)*U+sqrt(1-rho)*rnorm(n);data.frame(X,Z,C,M1,M2,Y=.2*X+b[1]*M1+b[2]*M2+rnorm(n))}
P<-"M1~X\nM2~X\nY~X+M1+M2\nM1~~M2"
set.seed(1);d<-gen(300)
row("parallel pair est",P,d,"id"); row("pair zero",sub("~~M2","~~0*M2",P),d,"id"); row("pair fixed .3",sub("~~M2","~~.3*M2",P),d,"id")
row("arrow M1->M2 beside pair","M1~X\nM2~X+M1\nY~X+M1+M2\nM1~~M2",d,"UNID"); row("M1~~Y beside pair","M1~X\nM2~X\nY~X+M1+M2\nM1~~M2\nM1~~Y",d,"UNID")
row("M1~~Y, pair zero","M1~X\nM2~X\nY~X+M1+M2\nM1~~0*M2\nM1~~Y",d,"?")
row("arrow+pair, instrument Z","M1~X+Z\nM2~X+M1\nY~X+M1+M2\nM1~~M2",d,"id")
for(s in c(1e4,1e-3,1e6)){e<-d;e$Y<-e$Y*s;row(paste("pair est, Y x",s),P,e,"id")}
for(s in c(1e4,1e-3)){e<-d;e$X<-e$X*s;row(paste("pair est, X x",s),P,e,"id")}
for(m in c(1e2,1e4,1e6)){e<-d;e$M1<-e$M1+m;row(paste("means, M1 mean",m),paste0(P,"\nM1~1\nM2~1\nY~1"),e,"id",meanstructure=TRUE)}
for(r in c(.9,.999,.99999,1-1e-7)){e<-gen(300,rho=r);row(paste("pair est, residual r",r),P,e,"id")}
for(r in c(1e-2,1e-3,1e-4)){e<-d;e$C<-e$X+r*rnorm(300);row(paste("covariate C ~ X +",r),"M1~X+C\nM2~X+C\nY~X+C+M1+M2\nM1~~M2",e,"id")}
for(p in c(.1,.01,.001,1e-4)){set.seed(7);e<-gen(300,pi=0);z<-resid(lm(Z~X,e));e$M1<-lm(M1~X+z,e)$coef%*%rbind(1,e$X,0)|>c()+resid(lm(M1~X+z,e))+p*z;e$Z<-z;row(paste("weak instrument pi-hat",p),"M1~X+Z\nM2~X+M1\nY~X+M1+M2\nM1~~M2",e,"weak")}
row("identified only by a constraint b1==b2","M1~X\nM2~X\nY~X+b*M1+b*M2\nM1~~M2\nM1~~Y",d,"id?")
f<-sem("M1~X\nM2~X\nY~X+b*M1+b*M2\nM1~~M2\nM1~~Y",d);cat("   lav raw eig",me(lavInspect(f,"information.observed")),"projected",min(eigen(proj(lavInspect(f,"information.observed"),f))$values),"\n")
f<-sem("M1~X\nM2~X\nY~X+M1+b2*M2\nM1~~M2\nM1~~Y\nb2==0.3",d);cat("   b2==.3 : lav raw",me(lavInspect(f,"information.observed")),"projected",min(eigen(proj(lavInspect(f,"information.observed"),f))$values),"se",sum(is.na(parTable(f)$se)),"\n");
