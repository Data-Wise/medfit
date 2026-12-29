b <- parse(file.path(Sys.getenv("P2"),"b.R")); for (e in b[1:which(vapply(b,function(e) grepl("^grid <- subset|^grid <-",paste(deparse(e),collapse="")),TRUE))[1]-1]) eval(e)
# 1. realistic functions, tidy() of the NDE as well as the bootstrap verdict
F <- list(own_HC0_vcov=hh, vcovHC3=sandwich::vcovHC, sandwich=sandwich::sandwich, vcovHAC=function(m) sandwich::vcovHAC(m))
if (requireNamespace("car",quietly=TRUE)) F$car_hccm <- function(m){ l <- lm(formula(m),data=m$data); car::hccm(l,type="hc3") }
if (requireNamespace("clubSandwich",quietly=TRUE)) F$clubSandwich <- function(m){ l <- lm(formula(m),data=m$data); as.matrix(clubSandwich::vcovCR(l,cluster=seq_len(nobs(l)),type="CR0")) }
g <- subset(expand.grid(off=c(0,300,2018,2e4,1e5,3e5),sp=c(4,30),n=c(80,200),deg=1:3,prod=TRUE,seed=1:4), TRUE)
res <- do.call(rbind, parallel::mclapply(seq_len(nrow(g)), function(k){ q <- g[k,]; d <- gen(q); d0 <- d; d0$v <- d$v-q$off; do.call(rbind,lapply(names(F),function(f) tryCatch({ x <- ex(d,q,F[[f]]); x0 <- ex(d0,q,F[[f]]); w <- 0
  t1 <- withCallingHandlers(as.data.frame(generics::tidy(x,type="effects")),warning=function(e){w <<- w+1; invokeRestart("muffleWarning")}); t0 <- suppressWarnings(as.data.frame(generics::tidy(x0,type="effects")))
  a <- t1$std_error[t1$term=="nde"]/t0$std_error[t0$term=="nde"]
  xm <- ex(d,q,stats::vcov); w2 <- w; warned_model <- .coefficients_nearly_dependent(xm)||.effects_lost_in_rounding(xm)
  low <- { R <- .standardize_vcov(x@vcov); min(eigen((R+t(R))/2,TRUE,TRUE)$values) }
  bw <- .effects_lost_in_rounding(x)||.coefficients_nearly_dependent(x)||low < -1e-12
  st <- stats_of(d,q); s0 <- stats_of(d0,q); data.frame(q,fn=f,tidy=a,tidywarn=w>0,boot=sqrt(axes(x,st$meanM)[["v"]]/axes(x0,s0$meanM)[["v"]]),bootwarn=bw,model=warned_model) }, error=function(e) NULL))) }, mc.cores=9)); saveRDS(res,file.path(Sys.getenv("P2"),"c.rds"))
for (f in names(F)) { z <- res[res$fn==f,]; bt <- !is.na(z$tidy)&abs(z$tidy-1)>.1; bb <- !is.na(z$boot)&abs(z$boot-1)>.1; s <- bt&!z$tidywarn; sb <- bb&!z$bootwarn
 cat(sprintf("%-13s n=%d | tidy NDE wrong %d silent %d (up to %.3g x) | bootstrap mean wrong %d silent %d (up to %.3g x) | silent left if the model-based matrix is checked too: %d, %d | new alarms on right results %d\n",f,nrow(z),sum(bt),sum(s),max(c(1,z$tidy[s])),sum(bb),sum(sb),max(c(1,z$boot[sb])),sum(s&!z$model),sum(sb&!z$model),sum(!bb&!z$bootwarn&z$model))) }
# 2. awkward statistics under the axis check (own matrices, ordinary fits: any flag is a false alarm)
AW <- function(d,q){ s <- stats_of(d,q); list(pm=function(t) s$nie(t)/(s$nie(t)+s$nde(t)), abs=function(t) abs(s$nie(t)), sign=function(t) sign(s$nie(t)), max=function(t) max(s$nie(t),0), const=function(t) 1, random=function(t){ set.seed(5); s$nde(t)+rnorm(1,sd=1e-3) }, exp=function(t) exp(s$nde(t)), logor=function(t) log(plogis(s$nde(t))/plogis(-s$nde(t))), sim=function(t){ set.seed(3); mean(rnorm(200,t[["m_(Intercept)"]]+t[["m_v"]]*mean(d$v))) }) }
q <- g[g$off==0&g$deg==1,][1:12,]; o <- sapply(1:12,function(i){ d <- gen(q[i,]); x <- ex(d,q[i,],stats::vcov); vapply(AW(d,q[i,]),function(f) tryCatch(axes(x,f)[["ratio"]],error=function(e) -1),0) }); cat("\nawkward statistics, log10 ratio (NaN: gradient 0)\n"); print(round(log10(t(apply(o,1,range))),1))
q <- g[g$off==1e5&g$deg==2&g$sp==4,]; o <- sapply(seq_len(nrow(q)),function(i){ d <- gen(q[i,]); x <- ex(d,q[i,],stats::vcov); A <- AW(d,q[i,]); vapply(A[c("pm","exp","logor","random")],function(f) axes(x,f)[["ratio"]],0)}); cat("same, raw day with square: log10 ratio\n"); print(round(log10(t(apply(o,1,range))),1))
