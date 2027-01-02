suppressMessages({devtools::load_all(".",quiet=TRUE);library(lavaan);library(MASS)})
q<-function(e)tryCatch(withCallingHandlers(e,warning=function(w){cat("  W:",substr(conditionMessage(w),1,150),"\n");invokeRestart("muffleWarning")},message=function(m){cat("  M:",substr(conditionMessage(m),1,150),"\n");invokeRestart("muffleMessage")}),error=function(e){cat("  E:",substr(conditionMessage(e),1,170),"\n");NULL})
set.seed(4);n<-400;C1<-rnorm(n);X<-rnorm(n);e<-mvrnorm(n,c(0,0),matrix(c(1,.6,.6,1),2));M1<-.5*X+.4*C1+e[,1];M2<-.3*X+e[,2];Y<-.2*X+.4*M1+.3*M2+rnorm(n);d<-data.frame(X,C1,M1,M2,Y)*rep(c(1,1,3,2,5),each=n)
cat("1 standardized lavaan extraction\n");for(k in 1:2){txt<-c("M1~X\nY~X+M1","M1~X\nM2~X\nY~X+M1+M2\nM1~~M2")[k];f<-sem(txt,d);md<-list("M1",c("M1","M2"))[[k]]
 for(s in c(FALSE,TRUE)){o<-q(extract_mediation(f,treatment="X",mediator=md,outcome="Y",standardized=s));if(!is.null(o)){cat(" std",s,class(o)[1],"\n");print(as.data.frame(tidy(o))[,1:3],digits=4)}}
 z<-standardizedSolution(f);print(z[z$op=="~",c(1,3,4,5)],digits=4);
 cat("does it say so?\n");print(grep("tandardiz",readLines("man/extract_mediation.Rd"),value=TRUE))}
cat("2 class of fits made by glm engine\n");body<-readLines("R/fit-glm.R");print(grep("stats::glm\\(|stats::lm\\(",body,value=TRUE))
cat("3 n_obs with subset\n");s1<-lm(M1~X,d[1:200,]);s2<-lm(M2~X,d[1:200,]);sy<-lm(Y~X+M1+M2,d[1:200,])
o<-q(extract_mediation(s1,model_y=sy,treatment="X",mediator=c("M1","M2"),mediator_models=list(s2),data=d));if(!is.null(o))cat(" n_obs",o@n_obs,"nobs lm",nobs(s1),"\n")
o<-q(extract_mediation(lm(M1~X,d[1:200,]),model_y=lm(Y~X+M1,d[1:200,]),treatment="X",mediator="M1",data=d));if(!is.null(o))cat(" simple n_obs",o@n_obs,"\n")
cat("4 dot\n");o<-q(fit_mediation(Y~X+M1,M1~X+.,d,"X","M1"));if(!is.null(o))print(c(o@a_path,o@b_path))
cat("4b no-intercept, log(M1) in Y\n");for(fy in list(Y~X+log(M1+30),Y~X+I(M1^2)+M1)){o<-q(fit_mediation(fy,M1~X,d,"X","M1"));if(!is.null(o))print(c(o@a_path,o@b_path))}
cat("5 M1:M2 in Y\n");o<-q(extract_mediation(lm(M1~X,d),model_y=lm(Y~X+M1*M2,d),treatment="X",mediator=c("M1","M2"),mediator_models=list(lm(M2~X,d))));if(!is.null(o))print(class(o)[1])
cat("6 rows reversed\n");o<-q(extract_mediation(lm(M1~X,d),model_y=lm(Y~X+M1+M2,d),treatment="X",mediator=c("M1","M2"),mediator_models=list(lm(M2~X,d[n:1,]))));if(!is.null(o))print(class(o)[1])
cat("7 mediator covariate absent from Y: cov(a,b) by simulation, M1 has C1, Y model correct\n")
R<-replicate(4000,{n<-60;C1<-rnorm(n);X<-rnorm(n);e<-mvrnorm(n,c(0,0),matrix(c(1,.6,.6,1),2));M1<-.5*X+.8*C1+e[,1];M2<-.3*X+e[,2];Y<-.2*X+.4*M1+.3*M2+rnorm(n);f1<-lm.fit(cbind(1,X,C1),M1);f2<-lm.fit(cbind(1,X),M2);fy<-lm.fit(cbind(1,X,M1,M2),Y);c(f1$coef[2],f2$coef[2],fy$coef[3:4])});print(round(cor(t(R)),3))
