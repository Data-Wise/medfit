suppressMessages({library(generics);library(medfit)})
one<-function(g,n){X<-rnorm(n);C<-rnorm(n);U<-rnorm(n);M1<-.5*X+.7*C+.5*U+rnorm(n);M2<-.5*X+.5*U+rnorm(n);Y<-.2*X+.4*M1+.4*M2+g*C+rnorm(n);y<-lm(Y~X+M1+M2)
x<-suppressMessages(extract_mediation(lm(M1~X+C),model_y=y,treatment="X",mediator=c("M1","M2"),mediator_models=list(lm(M2~X)),structure="parallel")); t<-as.data.frame(tidy(x,conf.int=FALSE)); i<-which(t$term=="nie"); c(t$estimate[i],t$std_error[i],coef(y)["M1"])}

r<-parallel::mclapply(c(0,.3,.7),function(g){set.seed(3);z<-t(replicate(2000,one(g,200)));sprintf("C on Y %.1f: indirect %.3f (true .400), SD %.4f, mean SE %.4f, ratio %.3f, b1 %.3f (true .400)",g,mean(z[,1]),sd(z[,1]),mean(z[,2]),mean(z[,2])/sd(z[,1]),mean(z[,3]))},mc.cores=3);print(unlist(r))
