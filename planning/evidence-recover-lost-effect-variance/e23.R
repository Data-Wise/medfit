# strong signal in a binary model; and the unpivoted joint form
source("proto.R"); source("gate.R"); quiet <- suppressWarnings; set.seed(23); o <- NULL
for (i in 1:500) { n <- sample(c(200, 2000), 1); off <- 10^runif(1, 2, 6); cc <- sample(-7:7, n, TRUE); v <- round(off) + cc; A <- 10^runif(1, -2, 6); X <- rbinom(n, 1, .5); M <- rbinom(n, 1, plogis(pmax(pmin(X + A * (cc^2 / 49 - .4) , 30), -30) * .2 + 0)); Y <- rbinom(n, 1, plogis(X - .5 + M)); W <- cc / 7 + A * (cc / 7)^2 + rnorm(n) # strong continuous mediator in a binary outcome
  a <- quiet(glm(Y ~ X + W + v + I(v^2), family = binomial())); b <- quiet(glm(Y ~ X + W + cc + I(cc^2), family = binomial())); if (anyNA(coef(a)) || !b$converged || !a$converged) next
  o <- rbind(o, data.frame(d = sum(gate1(a)), est = max(abs(coef(a)[2:3] - coef(b)[2:3]) / sqrt(diag(vcov(b)))[2:3]))) }
o$b <- cut(log10(o$d), c(-20, -6, -4, -3, -2, -1, 20)); print(aggregate(est ~ b, o, function(z) c(n = length(z), max = max(z))), digits = 2)
