# leverage 1 + HC3: is F "not finite" (spec 4.1) or a finite garbage number?
source("proto.R"); set.seed(91); fin<-0; N<-0; ex1<-NULL
for(i in 1:200){n<-60;cc<-sample(0:4,n,TRUE)+if(i%%2)0 else 2000;X<-rbinom(n,1,.5);g<-factor(c("solo",rep(c("b","c"),length.out=n-1)));M<-X+cc+rnorm(n);Y<-X+M+.3*X*M+rnorm(n);d<-data.frame(X,M,Y,cc,g)
 m<-glm(M~X+cc+g,data=d);my<-glm(Y~X*M+cc+g,data=d);x<-suppressWarnings(extract_mediation(m,model_y=my,treatment="X",mediator="M",vcov_fun=.vcov_hc3));F<-facS(m,my,TRUE);N<-N+1;ok<-all(is.finite(F));fin<-fin+ok
 if(ok&&is.null(ex1)){s<-tryCatch(suppressWarnings(.effect_se(x,T3)),error=function(e)conditionMessage(e));ex1<-list(today=s,vcovNaN=any(is.nan(x@vcov)),factor=se_fac(x,F,T3),model=suppressWarnings(.effect_se(extract_mediation(m,model_y=my,treatment="X",mediator="M"),T3)),draw=tryCatch(.draw_parameters(3,x@estimates,x@vcov),error=conditionMessage))}}
cat("leverage-1 HC3 fits",N,"F finite in",fin,"\n");print(ex1)
