suppressMessages({devtools::load_all(".",quiet=TRUE);library(lavaan);library(MASS)})
q<-function(e)tryCatch(withCallingHandlers(e,warning=function(w){cat("  W:",substr(conditionMessage(w),1,160),"\n");invokeRestart("muffleWarning")},message=function(m){cat("  M:",substr(conditionMessage(m),1,120),"\n");invokeRestart("muffleMessage")}),error=function(e){cat("  E:",substr(conditionMessage(e),1,200),"\n");NULL})
s<-function(o,l="")if(!is.null(o)){t<-as.data.frame(tidy(o));cat(" ",l,class(o)[1],"nie",round(t$estimate[t$term=="nie"],4),"se",round(t$std_error[t$term=="nie"],5),"te",round(t$estimate[t$term=="te"],4),"\n")}
set.seed(11);n<-300;C<-rnorm(n);X<-rnorm(n);e<-mvrnorm(n,c(0,0),matrix(c(1,.8,.8,1),2));M1<-.5*X+.3*C+e[,1];M2<-.4*X+.2*C+e[,2];Y<-.2*X+.3*M1+.3*M2+rnorm(n);d<-data.frame(X,C,M1,M2,Y,B=rbinom(n,1,.5),G=factor(sample(letters[1:3],n,TRUE)))
a<-lm(M1~X+C,d);b<-lm(M2~X+C,d);y<-lm(Y~X+M1+M2+C,d);ex<-function(...)extract_mediation(...,treatment="X",mediator=c("M1","M2"))
cat("base; typo; outcome in mediator model; cycle; chain forced; log LHS\n")
s(q(ex(a,model_y=y,mediator_models=list(b))),"base");s(q(ex(a,model_y=y,mediator_models=list(b),residaul_cov=M1~~0*M2)),"typo")
s(q(ex(lm(M1~X+C+Y,d),model_y=y,mediator_models=list(b))),"Y in M1");s(q(ex(lm(M1~X+C+M2,d),model_y=y,mediator_models=list(lm(M2~X+C+M1,d)))),"cycle")
s(q(ex(a,model_y=y,mediator_models=list(lm(M2~X+C+M1,d)),structure="parallel")),"chain forced")
s(q(ex(lm(log(M1+20)~X+C,d),model_y=y,mediator_models=list(b))),"log LHS")
cat("true te",round(coef(lm(Y~X+C,d))[2],4),"\n")
cat("shared latent, no M1~~M2 row\n");tx<-"M1~X\nM2~X\nY~X+M1+M2\n";for(z in c("","M1~~M2\n","U=~1*M1+1*M2\nU~~U\nU~~0*X\n")){s(q(ex(sem(paste0(tx,z),d),outcome="Y")),paste("lavaan",gsub("\n",";",z)));s(q(ex(fit_sem(paste0(tx,z),d),outcome="Y")),"fit_sem")}
cat("joint class\n");o<-q(ex(lm(M1~X+C,transform(d,X=B)),model_y=lm(Y~X*M1+M2+C,transform(d,X=B)),mediator_models=list(lm(M2~X+C,transform(d,X=B)))));if(!is.null(o)){cat(class(o)[1],"\n");V<-vcov(o);i<-grep("_X$|^a[12]$",rownames(V));print(round(V[i,i],5));print(vcov(lm(cbind(M1,M2)~B+C,d))["M1:B","M2:B"])}
cat("near .99\n");for(r in c(.98,.99,.999)){e<-mvrnorm(n,c(0,0),matrix(c(1,r,r,1),2));dd<-transform(d,M1=.5*X+e[,1],M2=.4*X+e[,2]);dd$Y<-with(dd,.2*X+.3*M1+.3*M2+rnorm(n));cat(r,"\n");f<-q(fit_sem(paste0(tx,"M1~~M2"),dd));cat(" fit_sem",!is.null(f)," lavaan",lavInspect(q(sem(paste0(tx,"M1~~M2"),dd)),"converged"),"\n")}
cat("factor in fit_sem vs lm\n");f<-q(fit_sem("M1~X+G\nY~X+M1+G",d));if(!is.null(f))print(coef(f)[1:3]);print(coef(lm(M1~X+G,d))[2:4])
cat("glm engine class\n");print(q(fit_mediation(Y~X+M1,M1~X,d,"X","M1"))@equations$m$model_class);cat("same term from gaussian glm:",all.equal(vcov(glm(M1~X+C,data=d)),vcov(a)),"\n")
