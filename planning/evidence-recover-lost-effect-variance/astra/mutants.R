source("setup.R")
lines14=readLines("exp/e14.R")
for(p in c("q0","u")){
 src=gsub(paste0("order(",p,"$pivot)"),paste0("seq_along(",p,"$pivot)"),lines14[2:11],fixed=TRUE)
 eval(parse(text=src))
 cat(p,wm,wg,"\n")
}

