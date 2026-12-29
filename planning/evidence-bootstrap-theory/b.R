suppressMessages(pkgload::load_all(Sys.getenv("SRC"), quiet=TRUE)); eps <- .Machine$double.eps
hs <- function(m){ X <- model.matrix(m); u <- residuals(m,"response"); tcrossprod(solve(crossprod(X),tol=0)%*%t(X*u)) }
hsd <- function(m){ X <- model.matrix(m); tcrossprod(solve(crossprod(X))%*%t(X*residuals(m,'response'))) }
hh <- function(m){ X <- model.matrix(m); tcrossprod((vcov(m)/summary(m)$dispersion)%*%t(X*residuals(m,"response"))) }
sy <- function(m){ V <- sandwich::vcovHC(m,type="HC0"); (V+t(V))/2 }
cl6 <- function(m) sandwich::vcovCL(m, cluster=rep(1:12,length.out=nobs(m)), cadjust=FALSE)
fns <- list(model=stats::vcov, medfitHC3=.vcov_hc3, vcovHC3=sandwich::vcovHC, vcovHC0sym=sy, hand_chol=hh, hand_solve=hs, hand_solve_default=hsd, CL12=cl6)
# directional check of a statistic: derivatives along the principal axes of the scaled matrix, steps of 1 sd
clipsd <- function(x, w){ R <- .standardize_vcov(.match_vcov_rows(x@vcov,names(x@estimates))); R <- (R+t(R))/2; e <- eigen(R,TRUE); d <- drop(t(e$vectors)%*%w); sqrt(sum(pmax(e$values,0)*d^2)) }
axes <- function(x, f){ mu <- x@estimates; V <- .match_vcov_rows(x@vcov,names(mu)); s <- sqrt(pmax(diag(V),0)); R <- .standardize_vcov(V); R <- (R+t(R))/2; e <- eigen(R,TRUE); p <- sum(s>0)
  lam <- pmax(e$values, eps); d <- vapply(seq_along(lam), function(k){ h <- sqrt(lam[k])*s*e$vectors[,k]; (f(mu+h)-f(mu-h))/(2*sqrt(lam[k])) }, 0)
  v <- sum(pmax(e$values,0)*d^2); c(ratio=sum(d^2)/v, v=v) }
gen <- function(q){ set.seed(q$seed); n <- q$n; c0 <- sample(0:q$sp,n,TRUE)-q$sp/2; x <- rbinom(n,1,.5); u <- c0/q$sp; mm <- .4*x+.5*u+1+rnorm(n)*(1+.5*x); data.frame(X=x,M=mm,Y=.4*mm+.2*x+.3*x*mm+.3*u+rnorm(n)*(1+.5*x),v=c0+q$off) }
ex <- function(d, q, f){ rhs <- c("v","v+I(v^2)","v+I(v^2)+I(v^3)")[q$deg]; fm <- as.formula(paste("M~X+",rhs)); fy <- as.formula(paste("Y~X*M+",rhs)); if(!q$prod) fy <- as.formula(paste("Y~X+M+",rhs))
  a <- glm(fm,data=d); b <- glm(fy,data=d); if(anyNA(c(coef(a),coef(b)))) stop("dropped"); suppressWarnings(extract_mediation(a, model_y=b, treatment="X", mediator="M", vcov_fun=f)) }
stats_of <- function(d,q){ v <- d$v; P <- list(v,v^2,v^3)[seq_len(q$deg)]; nm <- c("v","I(v^2)","I(v^3)")[seq_len(q$deg)]; mb <- vapply(P,mean,0); at <- vapply(P,function(z) z[1],0)
  pm <- function(z) function(t) unname(t[["m_(Intercept)"]]+t[["m_X"]]+sum(t[paste0("m_",nm)]*z))
  o <- list(meanM=pm(mb), rowM=pm(at), nie=if(q$prod) function(t) t[["m_X"]]*(t[["y_M"]]+t[["y_X:M"]]) else function(t) t[["m_X"]]*t[["y_M"]])
  if(q$prod) o$nde <- function(t) unname(t[["y_X"]]+t[["y_X:M"]]*(t[["m_(Intercept)"]]+sum(t[paste0("m_",nm)]*mb))); o }
grid <- expand.grid(off=c(0,30,300,1000,2018,2e4,1e5,3e5), sp=c(2,4,30), n=c(80,300), deg=1:3, prod=c(TRUE,FALSE), seed=1:3); grid <- subset(grid, !(sp==2 & deg==3))
one <- function(k){ q <- grid[k,]; d <- gen(q); d0 <- d; d0$v <- d$v-q$off; do.call(rbind, lapply(names(fns), function(f) tryCatch({
  x <- ex(d,q,fns[[f]]); x0 <- ex(d0,q,fns[[f]]); if (any(diag(x@vcov)<0)) return(data.frame(q,fn=f,stat=NA,ratio=NA,sd=NA,right=NA,warn="stop",noise=NA,lam=NA,modlam=NA,mratio=NA))
  xm <- ex(d,q,stats::vcov); Vm <- .standardize_vcov(.match_vcov_rows(xm@vcov,names(xm@estimates))); sm <- grepl('^(m|y)_',rownames(Vm)); ml <- min(eigen(Vm[sm,sm],TRUE,TRUE)$values); V <- .match_vcov_rows(x@vcov,names(x@estimates)); R <- .standardize_vcov(V); as <- max(abs(R-t(R))); R <- (R+t(R))/2; low <- min(eigen(R,TRUE,TRUE)$values)
  w <- if (low < -.01) "stop" else if (.effects_lost_in_rounding(x)||.coefficients_nearly_dependent(x)||low < -1e-12||as>.01) "warn" else "silent"
  src <- grepl("^(m|y)_",rownames(V)); l <- min(eigen(R[src,src],TRUE,TRUE)$values)
  s1 <- stats_of(d,q); s0 <- stats_of(d0,q); do.call(rbind, lapply(names(s1), function(z){ a <- axes(x,s1[[z]]); a0 <- axes(x0,s0[[z]]); data.frame(q,fn=f,stat=z,ratio=a[["ratio"]],sd=sqrt(a[["v"]]),right=sqrt(a0[["v"]]),warn=w,noise=.vcov_noise(V),lam=l,modlam=ml,mratio=axes(xm,s1[[z]])[['ratio']]) })) }, error=function(e) data.frame(q,fn=f,stat=conditionMessage(e),ratio=NA,sd=NA,right=NA,warn="fail",noise=NA,lam=NA,modlam=NA,mratio=NA)))) }
r <- do.call(rbind, parallel::mclapply(seq_len(nrow(grid)), one, mc.cores=9)); saveRDS(r, file.path(Sys.getenv("P2"),"b.rds"))
print(table(r$fn, r$warn)); print(head(sort(table(r$stat[r$warn=="fail"]),TRUE)))
r <- r[!is.na(r$sd),]; r$bad <- abs(r$sd/r$right-1)>.1
cat("\nwrong SD (>10%) by today's verdict\n"); print(ftable(xtabs(~fn+warn+bad,r)))
cat("\nratio of wrong / right\n"); for (f in names(fns)) { z <- r[r$fn==f,]; cat(sprintf("%-11s wrong: min log10 ratio %5.1f (n=%d) | right: max log10 ratio %5.1f | silent wrong %d, worst %.2f\n", f, suppressWarnings(min(log10(z$ratio[z$bad]))), sum(z$bad), max(log10(z$ratio[!z$bad])), sum(z$bad&z$warn=="silent"), suppressWarnings(max(c(1,(z$sd/z$right)[z$bad&z$warn=="silent"]))))) }
m <- r[r$fn %in% c("model","medfitHC3","CL12"),]
for (L in c(13,13.5,14,14.5)) cat("statistic check at 1e",L,": wrong missed ",sum(m$bad&m$ratio<10^L)," of ",sum(m$bad),"; right flagged ",sum(!m$bad&m$ratio>=10^L)," of ",sum(!m$bad),"\n",sep="")
cat("today: wrong missed ",sum(m$bad&m$warn=="silent"),"; right flagged ",sum(!m$bad&m$warn!="silent"),"\n",sep="")

cat("\nuser functions: smallest log10 ratio of the MODEL-based matrix among the wrong, and right ones above it\n")
for (f in setdiff(names(fns),c("model","medfitHC3"))) { z <- r[r$fn==f,]; b <- z[z$bad,]; sb <- b[b$warn=="silent",]; cat(sprintf("%-19s n %d wrong %d silent %d | min log10 model ratio: wrong %.1f, silent wrong %.1f | silent right above 1e12: %d of %d\n", f, nrow(z), nrow(b), nrow(sb), suppressWarnings(min(log10(b$mratio))), suppressWarnings(min(log10(sb$mratio))), sum(!z$bad & z$warn=="silent" & z$mratio>1e12), sum(!z$bad&z$warn=="silent"))) 
 if(nrow(sb)) print(head(sb[order(-abs(log(sb$sd/sb$right))),c("off","sp","n","deg","prod","stat","sd","right","mratio","noise","lam")],4), digits=3) }
cat("\nright but warned today, own matrices, by spread and whether the statistic check at 1e14 would warn\n"); m <- r[r$fn %in% c("model","medfitHC3"),]; print(ftable(xtabs(~sp+stat+(ratio>=1e14), m[!m$bad&m$warn!="silent",])))
