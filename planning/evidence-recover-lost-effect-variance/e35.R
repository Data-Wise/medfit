# how strong must the relation be before an estimate is wrong (delta above 0.1)? raw day and its square, default settings
source("proto.R"); quiet <- suppressWarnings; set.seed(35)
for (e in c("lm", "glm")) for (off in c(2000, 20000, 1e5, 3e5)) for (sp in c(4, 30, 365)) { n <- 300; v <- off + sample(0:sp, n, TRUE); cc <- v - off - round(sp / 2); hit <- NA
  for (A in 10^seq(0, 14, .5)) { s <- (cc / sd(cc)) + (cc / sd(cc))^2; M <- A * s + rnorm(n); d <- data.frame(M, v, cc); a <- quiet(get(e)(M ~ v + I(v^2), data = d)); if (anyNA(coef(a))) { hit <- "column dropped"; break }; if (!(sum(.fit_accuracy(a)) <= .1)) { b <- lm(M ~ cc + I(cc^2), data = d); hit <- sprintf("1 - R2 = %.0e", summary(b)$sigma^2 / var(M)); break } }
  cat(sprintf("%-4s offset %6g spread %3g: %s\n", e, off, sp, hit)) }
