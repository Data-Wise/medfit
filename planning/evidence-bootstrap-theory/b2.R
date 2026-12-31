r <- readRDS(file.path(Sys.getenv("P2"),"b.rds")); r <- r[!is.na(r$sd),]; r$q <- r$sd/r$right; r$bad <- abs(r$q-1)>.1
for (f in unique(r$fn)) { z <- r[r$fn==f,]; b <- z[z$bad,]; s <- b[b$warn=="silent",]; cat(sprintf("%-19s n=%d wrong=%d silent wrong=%d ratio range %s | by stat %s | min log10 model ratio wrong %.1f silent %.1f\n", f,nrow(z),nrow(b),nrow(s), paste(signif(suppressWarnings(range(s$q)),3),collapse=".."), paste(names(table(s$stat)),table(s$stat),collapse=" "), suppressWarnings(min(log10(b$mratio))), suppressWarnings(min(log10(s$mratio))))) }
z <- r[r$fn=="hand_chol"&r$bad&r$warn=="silent",]; print(aggregate(cbind(q,mratio)~off+deg+sp,z,function(v) signif(range(v),3)))
u <- r[!r$fn %in% c("model","medfitHC3"),]
cat("rule: warn for a user matrix when the model-based ratio exceeds L (added to today's)\n")
for (L in 9:13) cat(L,"silent wrong left",sum(u$bad&u$warn=="silent"&u$mratio<10^L),"; new false alarms",sum(!u$bad&u$warn=="silent"&u$mratio>=10^L),"of",sum(!u$bad&u$warn=="silent"),"\n")
cat("raw years only (off<=2018): model ratio range\n"); print(aggregate(log10(mratio)~off+deg+sp, r[r$fn=="model"&r$stat!="nie",], function(v) round(range(v),1)))
