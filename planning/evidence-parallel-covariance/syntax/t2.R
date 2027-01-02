suppressMessages(library(medfit))
cat("== threshold for 3 admissible roots\n")
three<-function(r){any(sapply(seq(.001,.999,by=.001),function(c){rt<-polyroot(c(-c^2,2*r*c-c^2,-1,1));sum(abs(Im(rt))<1e-7&Re(rt)>c)>=3}))}
lo<-.9;hi<-.9999;for(i in 1:25){m<-(lo+hi)/2;if(three(m))hi<-m else lo<-m};cat("min r:",round(hi,4)," 5*sqrt(3)/9 =",round(5*sqrt(3)/9,4),"\n")
set.seed(5); n<-400; X<-rbinom(n,1,.5);U<-rnorm(n);C<-rnorm(n);d<-data.frame(X,C)
d$M1<-.4*X+.9*U+rnorm(n)*.6;d$M2<-.4*X+.9*U+.3*C+rnorm(n)*.6;d$Y<-.2*X+.4*d$M1+.3*d$M2+.3*C+rnorm(n)
cat("== lavaan SEs, pair omitted vs free (same covariates X)\n")
p<-"M1~a1*X\nM2~a2*X\nY~cp*X+b1*M1+b2*M2\nind:=a1*b1+a2*b2\ntot:=cp+a1*b1+a2*b2\ncon:=a1*b1-a2*b2\ni1:=a1*b1"
g<-function(L){e<-lavaan::parameterEstimates(L);r<-setNames(e$se,ifelse(e$label=="",paste(e$lhs,e$op,e$rhs),e$label));round(r[c("a1","b1","i1","ind","tot","con")],4)}
S<-function(...)suppressWarnings(lavaan::sem(...))
print(rbind(free_exp=g(S(paste0(p,"\nM1~~M2"),d)),omit_expected=g(S(p,d)),omit_observed=g(S(p,d,information="observed")),omit_MLR=g(S(p,d,estimator="MLR")),omit_MLM=g(S(p,d,estimator="MLM")),omit_robust_sem_obs=g(S(p,d,se="robust.sem",information="observed"))))
my<-lm(Y~X+M1+M2,d);cat("lm b1 SE*sqrt((n-4)/n):",round(sqrt(diag(vcov(my)))["M1"]*sqrt((n-4)/n),4)," lm total SE*:",round(sqrt(diag(vcov(lm(Y~X,d))))["X"]*sqrt((n-2)/n),4),"\n")
cat("== identity variance (equal covariates)\n")
m<-lm(cbind(M1,M2)~X,d);E<-residuals(m);a<-coef(m)["X",];b<-coef(my)[c("M1","M2")];Vx<-solve(crossprod(model.matrix(m)))["X","X"]
Vy<-vcov(my);gy<-c(0,1,a);vY<-drop(t(gy)%*%Vy%*%gy);vM<-drop(t(b)%*%(crossprod(E)/(n-2))%*%b)*Vx;tot<-lm(Y~X,d)
cat("delta var:",signif(vY+vM,6)," lm(Y~X) var:",signif(vcov(tot)["X","X"],6)," ratio:",signif((vY+vM)/vcov(tot)["X","X"],6),"\n formula [RSSy/(n-q)+b'E'Eb/(n-p)]V:",signif((deviance(my)/(n-4)+drop(t(b)%*%crossprod(E)%*%b)/(n-2))*Vx,6)," with cross block 0:",signif(vY+sum(b^2*diag(crossprod(E))/(n-2))*Vx,6),"\n")
cat("== different covariates: identity\n")
m1<-lm(M1~X,d);m2<-lm(M2~X+C,d);my2<-lm(Y~X+M1+M2+C,d);cat("c'+sum ab:",round(coef(my2)["X"]+coef(m1)["X"]*coef(my2)["M1"]+coef(m2)["X"]*coef(my2)["M2"],5)," lm(Y~X+C):",round(coef(lm(Y~X+C,d))["X"],5)," lm(Y~X):",round(coef(lm(Y~X,d))["X"],5),"\n")
D1<-model.matrix(m1);D2<-model.matrix(m2);H1<-D1%*%solve(crossprod(D1),t(D1));H2<-D2%*%solve(crossprod(D2),t(D2));cat("tr(M1 M2) =",n-2-3+sum(H1*H2)," sqrt((n-p1)(n-p2)) =",round(sqrt((n-2)*(n-3)),3),"\n")
cat("== fit_sem: stated zero row; scaling\n")
f<-fit_sem("M1~X\nM2~X\nY~X+M1+M2\nM1~~0*M2",d);tb<-f@table;print(tb[tb$lhs=="M1"&tb$op=="~~",c("lhs","op","rhs","free","est")])
for(s in list(c(1,1),c(100,1),c(1e4,1),c(1,1e-3),c(1e4,1e-3))){d3<-d;d3$Y<-d$Y*s[1];d3$M1<-d$M1*s[2];w<-NULL;r<-withCallingHandlers(tryCatch({k<-fit_sem("M1~X\nM2~X\nY~X+M1+M2\nM1~~M2",d3);paste("vcov NA:",anyNA(k@vcov))},error=function(e)paste("ERR",substr(conditionMessage(e),1,100))),warning=function(z){w<<-conditionMessage(z);invokeRestart("muffleWarning")});cat("Y x",s[1],"M1 x",s[2],":",r,if(!is.null(w))paste("| WARN",substr(w,1,90)),"\n")}
k<-suppressWarnings(fit_sem("M1~X\nM2~X\nY~X+M1+M2\nM1~~M2",transform(d,Y=Y*1e4,M1=M1*1e-3)));r<-try(extract_mediation(k,treatment="X",mediator=c("M1","M2"),outcome="Y"),silent=TRUE);cat("extract on that fit:",if(inherits(r,"try-error"))substr(r,1,200)else paste(class(r)[1],"vcov NA:",anyNA(r@vcov)),"\n")
