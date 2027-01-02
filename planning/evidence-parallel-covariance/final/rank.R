suppressMessages({library(lavaan); library(MASS)})
set.seed(1); n <- 300
X <- rnorm(n); Z <- rnorm(n); F1 <- .5*X + .5*Z + rnorm(n); F2 <- .4*X + .6*F1*0 + rnorm(n) + .5*(F1 - .5*X - .5*Z)
Yl <- .3*X + .4*F1 + .3*F2 + rnorm(n)
ind <- function(f, k) sapply(1:k, function(i) .8*f + rnorm(n, sd = .6))
d <- data.frame(X, Z, a = ind(F1, 3), b = ind(F2, 3), y = ind(Yl, 3), M1 = F1 + rnorm(n, sd = .3), M2 = F2 + rnorm(n, sd = .3), Y = Yl)
d$g <- rep(1:30, each = 10)
# squared smallest singular value of the unit-column Jacobian of implied moments at a random point, constraints projected
sv <- function(txt, ..., pts = 3, seed = 7) {
  f <- suppressWarnings(lavaan::sem(txt, d, do.fit = FALSE, ...)); m <- f@Model; np <- length(lav_model_get_parameters(m))
  set.seed(seed); out <- numeric(pts)
  for (i in seq_len(pts)) { x <- runif(np, .3, 1.5) * sample(c(-1, 1), np, TRUE)
    m2 <- lav_model_set_parameters(m, x = x); D <- do.call(rbind, lavaan:::lav_model_delta(lavmodel = m2))
    K <- m@eq.constraints.K; if (length(K) && nrow(K) == ncol(D)) D <- D %*% K
    if (length(m@ceq.nonlinear.idx) && is.function(m@ceq.function)) { J <- numDeriv::jacobian(m@ceq.function, x); D <- D %*% MASS::Null(t(J)) }
    D <- sweep(D, 2, pmax(sqrt(colSums(D^2)), 1e-300), "/"); out[i] <- if (ncol(D) > nrow(D)) 0 else min(svd(D)$d)^2 }
  out }
fitok <- function(txt, ...) { f <- tryCatch(suppressWarnings(lavaan::sem(txt, d, ...)), error = function(e) NULL)
  if (is.null(f)) return("err"); se <- tryCatch(suppressWarnings(parameterEstimates(f)$se), error = function(e) NA)
  paste0(if (lavInspect(f, "converged")) "conv" else "noconv", if (anyNA(se)) "/NAse" else "/se") }
M <- list(
 "I  latent mediator, 3 ind"            = list("F1=~a.1+a.2+a.3\nFY=~y.1+y.2+y.3\nF1~X\nFY~X+F1"),
 "I  two latent parallel, F1~~F2"       = list("F1=~a.1+a.2+a.3\nF2=~b.1+b.2+b.3\nF1~X\nF2~X\nY~X+F1+F2\nF1~~F2"),
 "I  2-indicator factors, correlated"   = list("F1=~a.1+a.2\nF2=~b.1+b.2\nF1~X\nF2~X\nY~X+F1+F2\nF1~~F2"),
 "I  std.lv"                            = list("F1=~a.1+a.2+a.3\nF2=~b.1+b.2+b.3\nF1~X\nF2~X\nY~X+F1+F2\nF1~~F2", std.lv = TRUE),
 "I  meanstructure, latent"             = list("F1=~a.1+a.2+a.3\nF1~X\nY~X+F1", meanstructure = TRUE),
 "I  single indicator, fixed error"     = list("F1=~1*M1\nM1~~0.09*M1\nF1~X\nY~X+F1"),
 "I  shared cause U, loadings 1"        = list("M1~X\nM2~X\nY~X+M1+M2\nU=~1*M1+1*M2\nU~~0*X"),
 "I  latent chain + instrument Z"       = list("F1=~a.1+a.2+a.3\nF2=~b.1+b.2+b.3\nF1~X+Z\nF2~X+F1\nY~X+F1+F2\nF1~~F2"),
 "I  effects coding (l1+l2+l3==3)"      = list("F1=~NA*a.1+l1*a.1+l2*a.2+l3*a.3\nF1~~F1\nl1+l2+l3==3\nF1~X\nY~X+F1"),
 "I  by equality b1==b2, M1~~Y"         = list("M1~X\nM2~X\nY~X+b*M1+b*M2\nM1~~M2\nM1~~Y"),
 "I  second-order factor"               = list("F1=~a.1+a.2+a.3\nF2=~b.1+b.2+b.3\nFY=~y.1+y.2+y.3\nG=~F1+F2+FY"),
 "I  two-level 1-1-1"                   = list("level: 1\nM1~X\nY~X+M1\nlevel: 2\nM1~X\nY~X+M1", cluster = "g"),
 "N  no scale (free loading+variance)"  = list("F1=~NA*a.1+a.2+a.3\nF1~X\nY~X+F1"),
 "N  single indicator, free error"      = list("F1=~1*M1\nM1~~M1\nF1~X\nY~X+F1"),
 "N  latent chain + F1~~F2, no instr"   = list("F1=~a.1+a.2+a.3\nF2=~b.1+b.2+b.3\nF1~X\nF2~X+F1\nY~X+F1+F2\nF1~~F2"),
 "N  shared cause U, free loading"      = list("M1~X\nM2~X\nY~X+M1+M2\nU=~1*M1+M2\nU~~0*X"),
 "N  shared cause U plus M1~~M2"        = list("M1~X\nM2~X\nY~X+M1+M2\nU=~1*M1+1*M2\nU~~0*X\nM1~~M2"),
 "N  2-ind factor, orthogonal"          = list("F1=~a.1+a.2\nF1~~0*X\nY~X"),
 "N  latent mediator-outcome cov"       = list("F1=~a.1+a.2+a.3\nF1~X\nY~X+F1\nF1~~Y"),
 "N  two-level, between M1~~Y + arrow"  = list("level: 1\nM1~X\nY~X+M1\nlevel: 2\nM1~X\nY~X+M1\nM1~~Y", cluster = "g"),
 "?  nonlinear: b1==b2^2, M1~~Y"        = list("M1~X\nM2~X\nY~X+b1*M1+b2*M2\nM1~~M2\nM1~~Y\nb1==b2*b2"))
for (nm in names(M)) { a <- M[[nm]]; r <- tryCatch(do.call(sv, a), error = function(e) conditionMessage(e))
  cat(sprintf("%-40s %-34s lavaan:%s\n", nm, if (is.numeric(r)) paste(formatC(r, digits = 1, format = "e"), collapse = " ") else substr(r, 1, 34), do.call(fitok, a))) }
