suppressMessages(pkgload::load_all("../dev", quiet = TRUE)); set.seed(1); n <- 200; d <- data.frame(X = rbinom(n, 1, .5), C = rnorm(n)); d$C2 <- 2 * d$C; d$M <- d$X + d$C + rnorm(n); d$Y <- d$X + d$M + d$X * d$M + rnorm(n)
print(tryCatch(fit_mediation(Y ~ X * M + C, M ~ X + C + C2, data = d, treatment = "X", mediator = "M"), error = conditionMessage))
print(tryCatch(nie(fit_mediation(Y ~ X + M + C, M ~ X + C + C2, data = d, treatment = "X", mediator = "M")), error = conditionMessage))
