suppressMessages({library(Rmpfr)}); suppressMessages(pkgload::load_all(Sys.getenv("SRC"), quiet=TRUE))
BITS <- 400; eps <- .Machine$double.eps
M <- function(x) mpfr(x, BITS)
mchol <- function(A){ p <- nrow(A); L <- mpfrArray(0, BITS, c(p,p)); for(j in 1:p){ s <- A[j,j]; if(j>1) s <- s-sum(L[j,1:(j-1)]^2); L[j,j] <- sqrt(s)
  if(j<p) for(i in (j+1):p){ t <- A[i,j]; if(j>1) t <- t-sum(L[i,1:(j-1)]*L[j,1:(j-1)]); L[i,j] <- t/L[j,j] } }; L }
mlinv <- function(L){ p <- nrow(L); V <- mpfrArray(0,BITS,c(p,p)); for(j in 1:p){ V[j,j] <- 1/L[j,j]; if(j<p) for(i in (j+1):p) V[i,j] <- -sum(L[i,j:(i-1)]*V[j:(i-1),j])/L[i,i] }; V }
minv <- function(A){ V <- mlinv(mchol(A)); t(V)%*%V }
dg <- function(A) do.call(c, lapply(seq_len(nrow(A)), function(i) A[i,i]))
# exact (X'X)^-1 (unit sigma) and exact HC matrices from the stored design
exact <- function(X, y=NULL){ Xm <- M(X); XtX <- t(Xm)%*%Xm; B <- minv(XtX); out <- list(B=B)
 if(!is.null(y)){ b <- B%*%(t(Xm)%*%M(y)); e <- M(y)-as(Xm%*%b,"mpfr"); XB <- Xm%*%B; h <- do.call(c,lapply(seq_len(nrow(X)),function(i) sum(XB[i,]*Xm[i,])))
  hc <- function(u){ Z <- XB*as(u,"mpfr"); t(Z)%*%Z }; out$HC3 <- hc(e/(1-h)); out$HC0 <- hc(e); out$b <- b }; out }
std <- function(V){ s <- sqrt(dg(V)); list(s=s, R=V/ (s%*%t(s))) }
dbl <- function(x) matrix(asNumeric(x), nrow(x))
# largest relative error of any contrast's variance: generalized eigenvalues of (V-V0, V0)
worst <- function(V, V0){ E <- M(V)-V0; Li <- mlinv(mchol(V0)); G <- dbl(Li%*%E%*%t(Li)); range(eigen((G+t(G))/2, TRUE, TRUE)$values) }
clip <- function(V){ s <- sqrt(diag(V)); R <- V/outer(s,s); R <- (R+t(R))/2; ev <- eigen(R,TRUE); R <- ev$vectors%*%(pmax(ev$values,0)*t(ev$vectors)); R*outer(s,s) }
