suppressMessages(pkgload::load_all(quiet=TRUE)); s <- parse("tests/testthat/test-vcov-fun-rounding.R"); for (e in s) if (is.call(e)&&identical(e[[1]],as.name("<-"))) eval(e)
x <- vfr_fit(1e5); cat("four-way rows:",rownames(x@vcov),"\n"); d <- vfr_data(1e5)
y <- vfr_fit(1e5,m=M~X+day+day2,y=Y~X+M); cat("simple rows:",rownames(y@vcov),"\n")
# 1 extra models
z <- vfr_fit(1e5,mediator_models=list(glm(M2~X,data=d))); cat("extra model mark",vfr_mark(z),"\n"); print(vfr_se(z))
# 2 large mediator
set.seed(1); X <- rep(0:1,75); u <- .4*X+rnorm(150); Y <- .4*u+.2*X+.3*X*u+rnorm(150); f <- function(o,v) { d <- data.frame(X,M=o+u,Y); x <- extract_mediation(glm(M~X,data=d),model_y=glm(Y~X*M,data=d),treatment="X",mediator="M",m_star=mean(d$M),vcov_fun=v); cat("mark",!is.null(attr(x@vcov,"medfit_own_vcov")),"\n"); print(vfr_se(x)) }
f(0,vfr_hc0); f(5e9,vfr_hc0); f(5e9,stats::vcov)
# 3 b0 excluded for the default route?
w <- vfr_fit(1e5,vcov_fun=stats::vcov,y=Y~X*M); cat("nearly dependent, default route:",.coefficients_nearly_dependent(w), .effects_lost_in_rounding(w),"\n")
