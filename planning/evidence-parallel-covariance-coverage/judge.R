d <- do.call(rbind, lapply(list.files(commandArgs(TRUE)[1], full.names = TRUE), read.csv)); stopifnot(nrow(d) == 24 * 7, all(d$reps == 10000))
k <- c("design","n","rho"); g <- function(m, e) { x <- d[d$method == m & d$effect == e, ]; x[order(x$design, x$n, x$rho), ] }
dn <- g("default","nie"); fn <- g("fit_sem","nie"); dt <- g("default","te"); lt <- g("lm_total","te"); zn <- g("zero","nie"); zt <- g("zero","te"); ft <- g("fit_sem","te")
r <- data.frame(dn[k], te = dt$coverage, lm = lt$coverage, nie = dn$coverage, sem = fn$coverage, zero = zn$coverage, ratio = dn$se_ratio, zratio = zn$se_ratio, te_zero = zt$coverage, te_ratio = dt$se_ratio, failed = pmax(dn$failed, dt$failed, fn$failed, zn$failed), secs = dn$seconds)
b <- r$design == "base"
r$L1 <- ifelse(b, abs(r$te - r$lm) <= .01 & (r$n < 100 | (r$te >= .935 & r$te <= .965)), NA)
r$L2 <- abs(r$nie - r$sem) <= ifelse(r$n >= 100, .01, .02)
r$L3 <- ifelse(r$n >= 100, r$ratio >= .95 & r$ratio <= 1.05, r$ratio >= .9 & r$ratio <= 1.1)
r$L4 <- r$failed < 50
r$control <- ifelse(r$n >= 100 & r$rho >= .5, abs(r$zero - r$sem) > .01 | r$zratio < .95 | r$zratio > 1.05, NA)
options(width = 200); print(r, digits = 3, row.names = FALSE); cat("limits met:", all(r$L1, na.rm = TRUE), all(r$L2), all(r$L3), all(r$L4), " control shows the fault:", all(r$control, na.rm = TRUE), "\n")
write.csv(r, file.path(dirname(commandArgs(TRUE)[1]), "summary.csv"), row.names = FALSE)
