f <- function(residual_cov = NULL, ...) { mc <- match.call(); list(val = residual_cov, mc = mc) }
r <- f(residual_cov = M1 ~~ M2)
cat("class:", class(r$val), " length:", length(r$val), "\n"); print(r$val); str(as.list(r$val))
cat("deparse:", deparse(r$val), "| format:", format(r$val), "\n")
cat("match.call:", deparse(r$mc), "\n")
cat("re-eval of match.call: "); print(eval(r$mc)$val)
z <- f(residual_cov = M1 ~~ 0*M2); cat("zero form: "); print(z$val); print(z$val[[3]]); print(class(z$val[[3]][[2]]))
cat("lhs:", deparse(z$val[[2]]), " rhs inner:", deparse(z$val[[3]][[2]]), "\n")
# do.call
a <- do.call(f, list(residual_cov = M1 ~~ M2)); cat("do.call ok:", deparse(a$val), "\n"); cat("do.call match.call:", deparse(a$mc), "\n")
a2 <- do.call(f, list(residual_cov = quote(M1 ~~ M2))); cat("do.call quoted -> class:", class(a2$val), "\n")
args <- list(residual_cov = "M1 ~~ M2"); cat("string via do.call:", do.call(f, args)$val, "\n")
# list
l <- f(residual_cov = list(M1 ~~ M2, M1 ~~ M3, M2 ~~ 0*M3)); cat("list classes:", sapply(l$val, class), "\n")
# c() of formulas
cc <- c(M1 ~~ M2, M1 ~~ M3); cat("c():", class(cc), length(cc), "\n")
# variants
for (s in c("M1 ~~ 0*M2","M1 ~~ 0 * M2","M1~~0*M2","M1 ~~ M2*0","M1 ~~ 0L*M2","M1 ~~ -0*M2","M1 ~~ (0)*M2","M2 ~~ M1","M1 ~~ NA*M2","M1 ~~ r*M2","M1 ~~ 0.3*M2","M1 ~~ M2 + M3","M1 + M2 ~~ M3","`a b` ~~ M2","M1 ~~~ M2","~~M2","M1 ~ M2", "M1 ~~ start(0)*M2")) { p <- tryCatch(eval(parse(text=s)), error=function(e) paste("PARSE/EVAL ERROR:", conditionMessage(e))); cat(sprintf("%-20s -> %s\n", s, if (is.character(p)) p else paste(deparse(p), "| len", length(p), "| rhs", deparse(p[[length(p)]])))) }
# environment capture / saving
big <- function() { x <- rnorm(5e6); g <- function(residual_cov) residual_cov; g(M1 ~~ M2) }
fm <- big(); cat("env of formula has big x:", exists("x", envir = environment(fm), inherits = FALSE), "\n")
tf <- tempfile(); saveRDS(fm, tf); cat("saved size bytes:", file.size(tf), "\n"); back <- readRDS(tf); cat("readRDS identical deparse:", identical(deparse(back), deparse(fm)), "\n")
tf2 <- tempfile(); saveRDS("M1 ~~ M2", tf2); cat("string saved size:", file.size(tf2), "\n")
# formula vs string equality, identical() across envs
cat("identical formulas from different envs:", identical(fm, M1 ~~ M2), " all.equal:", isTRUE(all.equal(fm, M1 ~~ M2)), "\n")
# terms/update/all.vars
cat("all.vars:", all.vars(M1 ~~ 0*M2), "\n"); cat("terms:", tryCatch({terms(M1 ~~ M2); "ok"}, error=function(e) conditionMessage(e)), "\n")
# formula_m slot: is M1 ~~ M2 a formula to checkmate?
cat("checkmate formula:", checkmate::test_formula(M1 ~~ M2), "\n")
# lm accepts it silently?
d <- data.frame(M1=rnorm(20), M2=rnorm(20)); cat("lm(M1 ~~ M2):", tryCatch({m <- lm(M1 ~~ M2, d); paste(names(coef(m)), collapse=",")}, error=function(e) conditionMessage(e)), "\n")
# long deparse wrap
lf <- as.formula(paste("M1 ~", paste0("covariate_number_", 1:8, collapse=" + "))); cat("deparse pieces of long formula:", length(deparse(lf)), "\n")
# S7 property storage
suppressMessages(library(S7)); K <- new_class("K", properties = list(rc = class_any, call = class_any)); k <- K(rc = M1 ~~ M2); cat("S7 stores formula:", class(k@rc), "\n")
# pipe / lapply over specs (programmatic)
specs <- list(free = M1 ~~ M2, zero = M1 ~~ 0*M2); out <- lapply(specs, function(s) f(residual_cov = s)$mc); print(out[[1]])
# programmatic construction with names in variables
m <- c("M1","M2"); cat("built:", deparse(as.formula(sprintf("%s ~~ %s", m[1], m[2]))), " reformulate:", tryCatch(deparse(reformulate(paste0("~", m[2]), m[1])), error=function(e) conditionMessage(e)), "\n")
