# ADR RC-28. Ratio = mean SE / SD of the estimates. X and C have correlation rho; C acts on M1 (g) and Y (gam) and is in the model of M1 only (full: in the Y model too).
# The formulas are those of medfit (rule R8 of the specification), written out, so medfit is not needed.
n<-200; R<-3000
ff<-function(D,y){XtXi<-chol2inv(chol(crossprod(D)));b<-drop(XtXi%*%crossprod(D,y));e<-y-drop(D%*%b);list(b=b,e=e,V=XtXi)}
one<-function(rho,g,gam,full){X<-rnorm(n);C<-rho*X+sqrt(1-rho^2)*rnorm(n);U<-rnorm(n)
 M1<-.5*X+g*C+.5*U+rnorm(n);M2<-.5*X+.5*U+rnorm(n);Y<-.2*X+.4*M1+.4*M2+gam*C+rnorm(n)
 D1<-cbind(1,X,C);D2<-cbind(1,X);Dy<-if(full)cbind(1,X,M1,M2,C) else cbind(1,X,M1,M2)
 f1<-ff(D1,M1);f2<-ff(D2,M2);fy<-ff(Dy,Y);H<-f1$V%*%crossprod(D1,D2)%*%f2$V
 # tr(P1 P2) = n - 3 - 2 + tr(H1 H2)
 tr<-n-5+sum(diag(crossprod(D2,D1)%*%f1$V%*%crossprod(D1,D2)%*%f2$V))
 s12<-sum(f1$e*f2$e)/tr;A<-matrix(c(sum(f1$e^2)/(n-3)*f1$V[2,2],s12*H[2,2],s12*H[2,2],sum(f2$e^2)/(n-2)*f2$V[2,2]),2)
 B<-sum(fy$e^2)/(n-ncol(Dy))*fy$V[2:4,2:4];a<-c(f1$b[2],f2$b[2]);b<-fy$b[3:4];cp<-fy$b[2]
 vi<-drop(b%*%A%*%b+c(0,a)%*%B%*%c(0,a));vt<-drop(b%*%A%*%b+c(1,a)%*%B%*%c(1,a))
 c(sum(a*b),sqrt(vi),cp+sum(a*b),sqrt(vt),b[1])}
G<-rbind(expand.grid(rho=c(0,.5),g=c(0,.3,.7),gam=c(0,.3,.7),full=c(FALSE,TRUE)),data.frame(rho=c(-.5,-.5,-.5,0),g=c(0,.3,-.7,-.7),gam=.7,full=FALSE));G<-G[!(G$full&G$gam<.7),]
r<-parallel::mclapply(seq_len(nrow(G)),function(i){set.seed(i);p<-G[i,];z<-t(replicate(R,one(p$rho,p$g,p$gam,p$full)))
 data.frame(p,ind=mean(z[,1]),ind_ratio=mean(z[,2])/sd(z[,1]),tot=mean(z[,3]),tot_true=.6,tot_ratio=mean(z[,4])/sd(z[,3]),b1=mean(z[,5]))},mc.cores=3)
print(format(do.call(rbind,r),digits=3),row.names=FALSE)
