# (1) today's SE wrong by >5% yet NOT flagged? (2) draws: worst direction at lambda>=1e-13. Many raw columns, p up to ~60
source("proto.R"); set.seed(41); out<-list(); flagged<-function(x){a<-character();v<-withCallingHandlers(.effect_se(x,T3),warning=function(w){a<<-c(a,conditionMessage(w));invokeRestart("muffleWarning")});list(v=v,w=length(a)>0)}
t0<-Sys.time()
while(difftime(Sys.time(),t0,units="secs")<200){ nd<-sample(1:6,1); kf<-sample(c(0,20),1); hc<-sample(0:1,1); n<-sample(c(120,300),1); off<-10^runif(1,2.5,5); sp<-sample(c(4,30),1)
 V<-sapply(1:nd,function(i)sample(0:sp,n,TRUE)); colnames(V)<-paste0("v",1:nd); Cn<-V-sp/2; X<-rbinom(n,1,.5); s0<-rowSums(Cn)/sp; M<-.5*X+s0+rnorm(n); Y<-X+M+.3*X*M+s0+rnorm(n)
 mk<-function(V){d<-data.frame(X,M,Y,V); if(kf)d$g<-factor(rep_len(1:kf,n)); d}
 tr<-paste(c(paste(colnames(V),collapse="+"),sprintf("I(%s^2)",colnames(V)),if(kf)"g"),collapse="+")
 f<-function(d)suppressWarnings(list(glm(as.formula(paste("M~X+",tr)),data=d),glm(as.formula(paste("Y~X*M+",tr)),data=d)))
 a<-f(mk(V+off));b<-f(mk(Cn)); if(anyNA(unlist(lapply(c(a,b),coef))))next
 ex<-function(m)suppressWarnings(extract_mediation(m[[1]],model_y=m[[2]],treatment="X",mediator="M",vcov_fun=if(hc).vcov_hc3 else stats::vcov))
 xa<-tryCatch(ex(a),error=function(e)NULL);if(is.null(xa))next; xb<-ex(b); F<-facS(a[[1]],a[[2]],hc); r<-se_v(xb,T3); u<-flagged(xa)
 s<-sqrt(rowSums(F^2)); sv<-svd(F/s); lam<-min(sv$d)^2; S<-xa@vcov[rownames(F),rownames(F)];R<-.standardize_vcov(S);R<-(R+t(R))/2;ei<-eigen(R,symmetric=TRUE);L<-sqrt(diag(S))*ei$vectors%*%diag(sqrt(pmax(ei$values,0)));q<-sv$u[,which.min(sv$d)]/s
 out[[length(out)+1]]<-data.frame(nd,kf,hc,n,off,p=nrow(F),lam,worst=abs(sqrt(sum(crossprod(L,q)^2)/sum(crossprod(F,q)^2))-1),errV=max(c(0,abs(u$v/r-1)),na.rm=TRUE),warn=u$w,errF=max(abs(se_fac(xa,F,T3)/r-1)))}
o<-do.call(rbind,out); cat("fits",nrow(o),"\nunflagged: max SE error",max(o$errV[!o$warn])," n>2%:",sum(o$errV[!o$warn]>.02)," n>5%:",sum(o$errV[!o$warn]>.05),"\nlam>=1e-13: worst direction",max(o$worst[o$lam>=1e-13]),"\nfactor worst",max(o$errF),"\n"); print(head(o[!o$warn,][order(-o$errV[!o$warn]),],6)); print(head(o[order(-o$errF),],3)); print(head(o[o$lam>=1e-13,][order(-o$worst[o$lam>=1e-13]),],3))
