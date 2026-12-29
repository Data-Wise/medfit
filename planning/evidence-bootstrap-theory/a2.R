source(file.path(Sys.getenv("P2"),"exact.R"))
# corrected calibration: common (computed) scale, true smallest eigenvalue, real draws' factor, operational rules on held-out designs
g <- expand.grid(off=c(0,50,500,2000,1.5e4,8e4,2.5e5), sp=c(2,6,20), n=c(70,250), deg=1:3, seed=101:104); g <- subset(g, !(sp==2&deg==3))
one <- function(k){ q <- g[k,]; set.seed(q$seed); c0 <- sample(0:q$sp,q$n,TRUE)-q$sp/2; v <- q$off+c0; x <- rbinom(q$n,1,.5); d <- data.frame(x,v,y=.3*x+.2*c0+rnorm(q$n))
 m <- glm(c(y~x+v,y~x+v+I(v^2),y~x+v+I(v^2)+I(v^3))[[q$deg]],data=d); if(anyNA(coef(m))) return(NULL); X <- model.matrix(m); V <- vcov(m)/summary(m)$dispersion; p <- ncol(X); s <- sqrt(diag(V)); B0 <- exact(X)$B
 ms <- M(s); Rs <- B0/(ms%*%t(ms)); E <- dbl(M(V)/(ms%*%t(ms))-Rs); Ri <- dbl(minv(Rs)); lam <- 1/max(eigen((Ri+t(Ri))/2,TRUE,TRUE)$values); kap <- kappa(sweep(X,2,sqrt(colSums(X^2)),"/"),exact=TRUE)
 R <- .standardize_vcov(V); R <- (R+t(R))/2; ev <- eigen(R,TRUE); near <- min(ev$values) < 25*eps
 # exact covariance of the draws: D F F' D with F = Q sqrt(lambda+)
 Fx <- M(s*(ev$vectors%*%diag(sqrt(pmax(ev$values,0))))); DV <- Fx%*%t(Fx); Li <- mlinv(mchol(B0)); w <- function(A){ G <- dbl(Li%*%A%*%t(Li)); range(eigen((G+t(G))/2,TRUE,TRUE)$values) }
 rv <- w(M(V)); rd <- w(DV); sdf <- function(r) max(sqrt(max(r[2],0)), 1/sqrt(max(r[1],1e-300)))
 G <- rbind(mean=colMeans(X), row=X[1,]); ops <- t(apply(G,1,function(z){ b <- sum(abs(z)*s)^2; vh <- drop(t(z)%*%V%*%z); v0 <- asNumeric(sum(M(z)*(B0%*%M(z)))); c(b/vh, max(vh/v0,v0/max(vh,1e-300))^.5) }))
 data.frame(q,p,kap,lam,Emax=max(abs(E)),near,sdV=sdf(rv),sdD=sdf(rd),eV=max(abs(rv-1)),eD=max(abs(rd-1)),b1=ops[1,1],f1=ops[1,2],b2=ops[2,1],f2=ops[2,2]) }
r <- do.call(rbind,parallel::mclapply(seq_len(nrow(g)),function(k) tryCatch(one(k),error=function(e){message(conditionMessage(e));NULL}),mc.cores=9)); saveRDS(r,"a2.rds")
cat("designs",nrow(r)," max Emax/(eps kap)",max(r$Emax/(eps*r$kap)),"\nvariance error * lambda/eps: matrix max",max(r$eV*r$lam/eps)," median",median(r$eV*r$lam/eps)," | draws max",max(r$eD*r$lam/eps)," median",median(r$eD*r$lam/eps),"\n")
cat("rule 25 eps: not flagged",sum(!r$near),", worst SD factor over ALL contrasts: matrix",max(r$sdV[!r$near])," draws",max(r$sdD[!r$near]),"\n")
b <- c(r$b1,r$b2); f <- c(r$f1,r$f2); neg <- b <= 0; n <- sum(neg); cat("computed variance negative:",n,"\n")
for(L in list(c(0,1e14),c(1e14,1e15),c(1e15,Inf))) { k <- !neg & b>=L[1] & b<L[2]; n <- n+sum(k); cat("bound/variance in [",L[1],",",L[2],"): n",sum(k)," worst SD factor of that contrast",max(f[k]),"\n") }
stopifnot(n==length(b))
