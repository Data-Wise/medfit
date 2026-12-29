# is lambda from @vcov ever classified differently at 1e-13 than lambda from F?
source("proto.R"); set.seed(21); out<-list()
for (off in c(0,300,1000,2000,3500,5000,8000,20000,5e4,1e5,3e5)) for (sp in c(4,10,30)) for (hc in 0:1) for (extra in c(0,30)) for (rep in 1:4) {
 n<-200; cc<-sample(0:sp,n,TRUE); v<-off+cc; X<-rbinom(n,1,.5); M<-X+cc/sp+rnorm(n); Y<-X+M+X*M+rnorm(n); Z<-matrix(rnorm(n*30),n); colnames(Z)<-paste0("z",1:30)
 d<-data.frame(X,M,Y,v,cc,Z); ex<-if(extra)paste("+",paste(colnames(Z),collapse="+")) else ""
 m<-glm(as.formula(paste("M~X+cc",ex)),data=d); my<-suppressWarnings(glm(as.formula(paste("Y~X*M+v+I(v^2)",ex)),data=d)); if(anyNA(coef(my)))next
 F<-facS(m,my,hc); x<-suppressWarnings(extract_mediation(m,model_y=my,treatment="X",mediator="M",vcov_fun=if(hc).vcov_hc3 else stats::vcov))
 s<-sqrt(rowSums(F^2)); sv<-svd(F/s); lF<-min(sv$d)^2; S<-x@vcov[rownames(F),rownames(F)]; R<-.standardize_vcov(S); R<-(R+t(R))/2; ei<-eigen(R,symmetric=TRUE); lV<-min(ei$values)
 L<-sqrt(diag(S))*ei$vectors%*%diag(sqrt(pmax(ei$values,0))); u<-sv$u[,which.min(sv$d)]/s; worst<-abs(sqrt(sum(crossprod(L,u)^2)/sum(crossprod(F,u)^2))-1)
 out[[length(out)+1]]<-data.frame(off,sp,hc,extra,lF,lV,worst)}
o<-do.call(rbind,out); cat("fits",nrow(o)," lF<1e-13:",sum(o$lF<1e-13)," disagree at 1e-13:",sum((o$lF<1e-13)!=(o$lV<1e-13)),"\n"); print(o[(o$lF<1e-13)!=(o$lV<1e-13),]); cat("max lV when lF<1e-14:",max(o$lV[o$lF<1e-14]),"\n")
print(aggregate(worst~hc+extra,subset(o,lF>=1e-13),max))
