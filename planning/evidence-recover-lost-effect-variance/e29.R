source("proto.R"); source("gate.R"); set.seed(29); n <- 2000
for (p in c(5, 10, 20)) { d <- as.data.frame(matrix(rnorm(n * p), n)); names(d) <- paste0("z", 1:p); d$X <- rbinom(n, 1, .5); d$M <- d$X + rnorm(n); d$Y <- d$X + d$M + d$X * d$M + rnorm(n); z <- paste(paste0("z", 1:p), collapse = "+"); k <- 60
  tm <- function(e) { e <- substitute(e); f <- parent.frame(); 1000 * median(replicate(k, system.time(eval(e, f))[3])) }
  a <- glm(as.formula(paste("M ~ X +", z)), data = d); b <- glm(as.formula(paste("Y ~ X * M +", z)), data = d); t <- function(f) 1000 * system.time(for (i in 1:k) f())[3] / k
  cat("p", p, " two fits", t(function() { glm(formula(a), data = d); glm(formula(b), data = d) }), "ms, extraction", t(function() extract_mediation(a, model_y = b, treatment = "X", mediator = "M")), "ms, both checks", t(function() { gate1(a); gate1(b) }), "ms\n") }
