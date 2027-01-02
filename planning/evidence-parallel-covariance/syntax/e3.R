suppressMessages(library(medfit))
set.seed(1); n <- 300
X <- rnorm(n); C1 <- rnorm(n); C2 <- rnorm(n)
e <- MASS::mvrnorm(n, c(0,0), matrix(c(1,.7,.7,1),2))
M1 <- .4*X + .3*C1 + e[,1]; M2 <- .45*X + .3*C2 + e[,2]
Y <- .3*X + .35*M1 + .3*M2 + rnorm(n)
d <- data.frame(X,M1,M2,Y,C1,C2)
q <- function(expr) { w <- character(); r <- tryCatch(withCallingHandlers(expr, warning=function(w_){w <<- c(w, conditionMessage(w_));invokeRestart("muffleWarning")}, message=function(m){invokeRestart("muffleMessage")}), error=function(e) structure(conditionMessage(e), class="err")); attr(r,"w") <- w; r }
show <- function(tag, txt) { f <- q(fit_sem(txt, d)); if (inherits(f,"err")) { cat(sprintf("%-34s ERROR: %s\n", tag, substr(f,1,150))); return(invisible()) }
  t <- f@table; r <- t[t$op=="~~" & t$lhs %in% c("M1","M2") & t$rhs %in% c("M1","M2") & t$lhs!=t$rhs,]
  cat(sprintf("%-34s df=%s rows=%d free=%s est=%s %s\n", tag, f@df, nrow(r), paste(r$free,collapse="/"), paste(round(r$est,3),collapse="/"), if(length(attr(f,"w"))) paste("W:",substr(attr(f,"w")[1],1,100)) else "")) }
base <- "M1 ~ X\nM2 ~ X\nY ~ X + M1 + M2"
add <- "\nM1 ~~ M2"
show("base", base); show("base+add", paste0(base, add))
show("trailing comment + \\n add", paste0(base, " # outcome", add))
show("trailing comment + '; add'", paste0(base, " # outcome", "; M1 ~~ M2"))
show("semicolon style + \\n add", paste0("M1 ~ X; M2 ~ X; Y ~ X + M1 + M2", add))
show("semicolon trailing ';' + add", paste0("M1 ~ X; M2 ~ X; Y ~ X + M1 + M2;", add))
show("continuation line + add", paste0("M1 ~ X\nM2 ~ X\nY ~ X + M1 +\n   M2", add))
show("dangling '+' at end + add", paste0("M1 ~ X\nM2 ~ X\nY ~ X + M1 + M2 +", add))
show("labels + add", paste0("M1 ~ a1*X\nM2 ~ a2*X\nY ~ cp*X + b1*M1 + b2*M2\nind := a1*b1 + a2*b2", add))
show("already M1 ~~ M2 + add (dup)", paste0(base, "\nM1 ~~ M2", add))
show("already M2 ~~ M1 + add (rev dup)", paste0(base, "\nM2 ~~ M1", add))
show("already M1 ~~ 0*M2 + add (conflict)", paste0(base, "\nM1 ~~ 0*M2", add))
show("add then M1 ~~ 0*M2 (conflict rev)", paste0(base, add, "\nM1 ~~ 0*M2"))
show("labeled r*M2, r==0 + add", paste0(base, "\nM1 ~~ r*M2\nr == 0", add))
show("comment mentions M1 ~~ M2", paste0(base, "\n# M1 ~~ M2 left out on purpose"))
show("arrow M2 ~ M1 (serial) + add", paste0("M1 ~ X\nM2 ~ X + M1\nY ~ X + M1 + M2", add))
show("arrow serial, no add", "M1 ~ X\nM2 ~ X + M1\nY ~ X + M1 + M2")
show("mediators only (no Y)", "M1 ~ X\nM2 ~ X")
show("different covs base", "M1 ~ X + C1\nM2 ~ X + C2\nY ~ X + M1 + M2")
show("different covs + add", paste0("M1 ~ X + C1\nM2 ~ X + C2\nY ~ X + M1 + M2", add))
show("product + add", paste0("M1 ~ X\nM2 ~ X\nY ~ X + M1 + M2 + X:M1", add))
show("latent mediators + add", paste0("M1 ~ X\nM2 ~ X\nY ~ X + M1 + M2\nF =~ M1 + M2", add))
cat("\n== parser view: user rows for the pair\n")
for (txt in c(base, paste0(base, "\nM2 ~~ M1"), paste0(base, "\nM1 ~~ 0*M2"), paste0(base,"\n# M1 ~~ M2"), "M1 ~ X\nM2 ~ X")) { p <- .sem_parse(txt)$parameters; r <- p[p$op=="~~" & p$lhs!=p$rhs,]; cat(sprintf("%-45s user ~~ rows: %d %s\n", gsub("\n","; ",txt), nrow(r), if(nrow(r)) paste(names(p), collapse=",") else "")) ; if (nrow(r)) print(r) }
cat("\n== existing single-mediator call on two-mediator text: does adding the line change it?\n")
tx <- "M1 ~ X + C1\nM2 ~ X + C2\nY ~ X + M1 + M2"
g0 <- fit_mediation(engine="sem", model=tx, data=d, treatment="X", mediator="M1")
g1 <- fit_mediation(engine="sem", model=paste0(tx, add), data=d, treatment="X", mediator="M1")
print(rbind(today = unlist(tidy(g0)[tidy(g0)$term %in% c("a","b","nie"), c("estimate")]), with_line = unlist(tidy(g1)[tidy(g1)$term %in% c("a","b","nie"),"estimate"])))
print(rbind(today = unlist(tidy(g0)[tidy(g0)$term %in% c("a","b","nie"), c("std_error")]), with_line = unlist(tidy(g1)[tidy(g1)$term %in% c("a","b","nie"),"std_error"])))
cat("\n== FIML: omitted / free / zero under missing = 'fiml'\n")
dm <- d[,c("X","M1","M2","Y")]; dm$M2[1:40] <- NA
for (t in c(base, paste0(base, add), paste0(base, "\nM1 ~~ 0*M2"), paste0(base, "\nM1 ~~ r*M2"))) { f <- q(fit_sem(t, dm, missing="fiml")); cat(sprintf("%-40s %s\n", gsub("\n","; ",t), if (inherits(f,"err")) paste("ERROR:", substr(f,1,220)) else paste("ok df", f@df))) }
