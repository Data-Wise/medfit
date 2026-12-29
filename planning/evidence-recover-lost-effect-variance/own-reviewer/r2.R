set.seed(1); bad<-0;piv<-0;N<-0
for(i in 1:4000){n<-50;off<-10^runif(1,0,7);v<-off+rnorm(n);d<-data.frame(y=rnorm(n),v,z=v+rnorm(n)*10^runif(1,-8,0),x=rbinom(n,1,.5));m<-if(i%%2)glm(y~v+I(v^2)+z+x,data=d) else lm(y~v+I(v^2)+z+x,d)
np<-!identical(as.integer(m$qr$pivot),1:5);piv<-piv+np;bad<-bad+(np&&m$rank==5);N<-N+(m$rank==5)}
cat("full rank",N,"pivoted",piv,"pivoted AND full rank",bad,"\n")
