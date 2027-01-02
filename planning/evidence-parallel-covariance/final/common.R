suppressMessages(devtools::load_all(".",quiet=TRUE))
# independent R8 prototype, normal equations via qr; blocks = vector of block ids or NULL(all est), "zero"
xt <- function(meds, y, blocks=rep(1,length(meds))){
  ms <- c(meds,list(y)); bl <- c(blocks,0)
  inf <- lapply(ms,function(m){k<-!is.na(coef(m)); D<-model.matrix(m)[,k,drop=FALSE]; list(D=D,e=unname(m$residuals),df=m$df.residual,A=qr.coef(qr(D,tol=1e-14),diag(nrow(D))))})
  B <- lapply(seq_along(ms),function(j)lapply(seq_along(ms),function(l){
    s <- if(j==l||(bl[j]==bl[l]&&bl[j]>0)) sum(inf[[j]]$e*inf[[l]]$e)/sqrt(inf[[j]]$df*inf[[l]]$df) else 0
    s*tcrossprod(inf[[j]]$A,inf[[l]]$A)}))
  V <- do.call(rbind,lapply(B,function(r)do.call(cbind,r)))
  nm <- unlist(Map(function(m,p)paste0(p,names(coef(m))[!is.na(coef(m))]),ms,c(paste0("m",seq_along(meds),"_"),"y_")))
  dimnames(V)<-list(nm,nm); V}
mineig<-function(V){d<-sqrt(diag(V)); min(eigen(V/outer(d,d),TRUE,TRUE)$values)}
mk<-function(n,k,rho=.5,bin=TRUE){X<-if(bin)rep(0:1,length.out=n) else rnorm(n);C<-rnorm(n);C2<-rnorm(n)+.5*X
 U<-rnorm(n);d<-data.frame(X,C,C2);for(j in 1:k)d[[paste0("M",j)]]<-.4*X+.3*C+sqrt(abs(rho))*U*(if(j%%2==0&&rho<0)-1 else 1)+sqrt(1-abs(rho))*rnorm(n)
 d$Y<-.2*X+.2*C+rowSums(.3*d[paste0("M",1:k)])+rnorm(n);d}
fits<-function(d,k,rhs="X+C",yr="X+C",...){m<-lapply(1:k,function(j)lm(as.formula(paste0("M",j,"~",rep(rhs,length.out=k)[j])),d,...))
 list(m=m,y=lm(as.formula(paste("Y~",yr,"+",paste0("M",1:k,collapse="+"))),d,...))}
