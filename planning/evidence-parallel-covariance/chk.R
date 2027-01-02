set.seed(3); n <- 1e6; X <- rbinom(n,1,.5); N <- function() rnorm(n)
bb <- function(Y,...) round(coef(lm.fit(cbind(1,X,...),Y))[-(1:2)],3)
rs <- function(M) M - fitted(lm(M ~ X))
cat("F1 M2 -> M1, W confounds M2 and Y; S12 != 0, true b = (.5,.3):\n")
W<-N(); M2<-.4*X+W+N(); M1<-.4*X+.6*M2+N(); Y<-.5*M1+.3*M2+.8*W+N()
cat("  S12 =", round(cov(rs(M1),rs(M2)),3), " b =", bb(Y,M1,M2), " a1 =", round(coef(lm(M1~X))[2],3), "\n")
cat("F2 shared cause U and M2 -> M1 cancel, S12 = 0, W confounds M2 and Y; true b = (.5,.3):\n")
U<-N(); W<-N(); M2<-.4*X+U+W+N(); d<- -1/3; M1<-.4*X+d*M2+U+N()  # S12 = d*3 + 1 = 0
Y<-.5*M1+.3*M2+.8*W+N(); cat("  S12 =", round(cov(rs(M1),rs(M2)),3), " b =", bb(Y,M1,M2), "\n")
cat("F3 total-effect oracle (n=300, rho=.8):\n")
set.seed(9); n<-300; X<-rbinom(n,1,.5); C<-rnorm(n); e1<-rnorm(n); e2<-.8*e1+.6*rnorm(n)
M1<-.4*X+.3*C+e1; M2<-.4*X-.2*C+e2; Y<-.2*X+.4*M1+.4*M2+.5*C+rnorm(n)
f1<-lm(M1~X+C); f2<-lm(M2~X+C); fy<-lm(Y~X+M1+M2+C); ft<-lm(Y~X+C)
a<-c(coef(f1)[2],coef(f2)[2]); b<-coef(fy)[3:4]; g<-vcov(f1)[2,2]/sigma(f1)^2
S<-crossprod(cbind(resid(f1),resid(f2)))/(n-3); Vy<-vcov(fy)[c("X","M1","M2"),c("X","M1","M2")]
gr<-c(1,a); vY<-drop(gr%*%Vy%*%gr)
cat("  identity c'+sum ab - c_total =", signif(coef(fy)[2]+sum(a*b)-coef(ft)[2],2), "\n")
cat("  SE(TE): lm total", round(sqrt(vcov(ft)[2,2]),5), " delta with Cov(a1,a2)", round(sqrt(vY+drop(b%*%S%*%b)*g),5),
    " delta with 0", round(sqrt(vY+sum(b^2*diag(S))*g),5), " exact relation", round(sqrt(g*(drop(b%*%S%*%b)+sigma(fy)^2*(n-5)/(n-3))),5), "\n")
cat("F4 arm-dependent correlation, variances 1 in both arms (n=300, 20000 reps):\n")
r<-t(replicate(20000,{X<-rbinom(300,1,2/3); rho<-ifelse(X==1,.45,-.9); e1<-rnorm(300); e2<-rho*e1+sqrt(1-rho^2)*rnorm(300)
 f1<-lm.fit(cbind(1,X),.4*X+e1); f2<-lm.fit(cbind(1,X),.4*X+e2); g<-solve(crossprod(cbind(1,X)))[2,2]
 c(f1$coefficients[2],f2$coefficients[2],sum(f1$residuals^2)/298*g,sum(f1$residuals*f2$residuals)/298*g)}))
cat("  var(a1) true", signif(var(r[,1]),3), " mean classical", signif(mean(r[,3]),3), " | cov(a1,a2) true", signif(cov(r[,1],r[,2]),3), " mean classical cross", signif(mean(r[,4]),3), "\n")
cat("F5 agy 7A, Y = M1^3 + eps, n=400, 20000 reps: n*Cov(a1,b1) (claimed 6): ")
r<-t(replicate(20000,{X<-rbinom(400,1,.5); M<-X+rnorm(400); Y<-M^3+rnorm(400); c(lm.fit(cbind(1,X),M)$coefficients[2],lm.fit(cbind(1,X,M),Y)$coefficients[3])}))
cat(round(400*cov(r[,1],r[,2]),2), "\n")
if (requireNamespace("lavaan",quietly=TRUE)) { cat("F6 lavaan default for parallel mediators (n=300, rho=.8):\n")
 d<-data.frame(X,C,M1,M2,Y); m<-"M1~a1*X+C\nM2~a2*X+C\nY~X+b1*M1+b2*M2+C\nind:=a1*b1+a2*b2"
 for (mm in list(m, paste0(m,"\nM1~~M2"))) { f<-lavaan::sem(mm,d); p<-lavaan::parameterEstimates(f); cat("  df", lavaan::fitMeasures(f,"df"), " SE(ind)", round(p$se[p$label=="ind"],5), "\n") }
 cat("  lm delta SE(ind) with 0 / with Cov:", round(sqrt(drop(a%*%vcov(fy)[3:4,3:4]%*%a)+c(sum(b^2*diag(S)),drop(b%*%S%*%b))*g),5), "\n") }
