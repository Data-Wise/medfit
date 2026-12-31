# option medfit.covariate_mean_variance with a raw date: added term raw vs centered
source("proto.R"); set.seed(51); options(medfit.covariate_mean_variance=TRUE)
for(off in c(2000,20000,1e5,3e5)) for(rep in 1:3){n<-200;c0<-sample(0:4,n,TRUE);v<-off+c0;X<-rbinom(n,1,.5);M<-.5*X+c0/4+rnorm(n);Y<-X+M+.3*X*M+rnorm(n);d<-data.frame(X,M,Y,v,cc=c0-2)
 g<-function(z)suppressWarnings(extract_mediation(glm(as.formula(sprintf("M~X+%s+I(%s^2)",z,z)),data=d),model_y=glm(as.formula(sprintf("Y~X*M+%s+I(%s^2)",z,z)),data=d),treatment="X",mediator="M"))
 a<-g("v");b<-g("cc");cat(off,.cov_mean_variance(a)/.cov_mean_variance(b)-1,"  share",.cov_mean_variance(b)/se_v(b,"nde")^2,"\n")}
