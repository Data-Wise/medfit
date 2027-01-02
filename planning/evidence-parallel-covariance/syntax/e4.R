suppressMessages(library(medfit))
set.seed(1); n <- 300
X <- rnorm(n); e <- MASS::mvrnorm(n, c(0,0), matrix(c(1,.7,.7,1),2))
M1 <- .4*X + e[,1]; M2 <- .45*X + e[,2]; Y <- .3*X + .35*M1 + .3*M2 + rnorm(n)
d <- data.frame(X,M1,M2,Y, g = rep(1:30, each = 10))
base <- "M1 ~ X\nM2 ~ X\nY ~ X + M1 + M2"
cat("== FIML with fixed_x = FALSE\n"); dm <- d[,1:4]; dm$M2[1:40] <- NA
for (t in c(base, paste0(base, "\nM1 ~~ M2"), paste0(base, "\nM1 ~~ 0*M2"), paste0(base, "\nM1 ~~ r*M2"))) { f <- tryCatch(suppressWarnings(suppressMessages(fit_sem(t, dm, missing="fiml", fixed_x = FALSE))), error=function(e) conditionMessage(e)); cat(sprintf("%-44s %s\n", gsub("\n","; ",t), if (is.character(f)) paste("ERROR:", substr(f,1,200)) else paste("ok df", f@df))) }
cat("== two-level: where does an appended line land\n")
tl <- "level: 1\nM1 ~ X\nM2 ~ X\nY ~ X + M1 + M2\nlevel: 2\nM1 ~ X\nM2 ~ X\nY ~ X + M1 + M2"
p <- .sem_parse(paste0(tl, "\nM1 ~~ M2"))$parameters; print(p[p$op=="~~", c("lhs","op","rhs","level")])
cat("== bootstrap: statistic emitting message / warning / classed condition\n")
stat <- function(kind) function(dat) { m1 <- lm(M1 ~ X, dat); m2 <- lm(M2 ~ X, dat); my <- lm(Y ~ X + M1 + M2, dat)
  if (kind == "message") message("The residual covariance of M1 and M2 was not stated, so it was estimated.")
  if (kind == "warning") warning("The model leaves out M1 ~~ M2")
  if (kind == "classed") warning(structure(class = c("medfit_residual_cov_omitted","warning","condition"), list(message = "The model leaves out M1 ~~ M2", call = NULL)))
  unname(coef(m1)[2]*coef(my)[3] + coef(m2)[2]*coef(my)[4]) }
for (k in c("none","message","warning","classed")) for (cl in list(NULL, "g")) {
  nmsg <- 0; nw <- 0
  b <- tryCatch(withCallingHandlers(bootstrap_mediation(statistic_fn = stat(k), method = "nonparametric", data = d, n_boot = 20, cluster = cl, seed = 1),
        message = function(m) { nmsg <<- nmsg + 1; invokeRestart("muffleMessage") }, warning = function(w) { nw <<- nw + 1; invokeRestart("muffleWarning") }), error = function(e) conditionMessage(e))
  cat(sprintf("%-8s cluster=%-4s -> %s | messages reaching user: %d, warnings: %d\n", k, if (is.null(cl)) "none" else cl,
    if (is.character(b)) paste("ERROR", substr(b,1,120)) else sprintf("valid draws %d/20, ci [%.3f, %.3f]", sum(is.finite(b@boot_estimates)), b@ci_lower, b@ci_upper), nmsg, nw)) }
cat("== options(warn = 2)\n")
old <- options(warn = 2)
r <- tryCatch({ message("note: not stated"); "message: survives" }, error = function(e) paste("message -> ERROR", conditionMessage(e))); cat(r, "\n")
r <- tryCatch({ warning("leaves out"); "warning: survives" }, error = function(e) paste("warning -> ERROR:", conditionMessage(e))); cat(r, "\n")
r <- tryCatch({ withCallingHandlers(warning(structure(class = c("medfit_residual_cov_omitted","warning","condition"), list(message = "x", call = NULL))), medfit_residual_cov_omitted = function(w) invokeRestart("muffleWarning")); "classed warning muffled by handler: survives" }, error = function(e) "ERROR"); cat(r, "\n")
r <- tryCatch({ suppressWarnings(warning("x"), classes = "medfit_residual_cov_omitted"); "survives" }, error = function(e) "unclassed warning under suppressWarnings(classes=) -> ERROR"); cat(r, "\n")
options(old)
cat("== existing medfit conditions: how are they classed / silenced today\n")
