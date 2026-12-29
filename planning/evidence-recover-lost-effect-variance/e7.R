source("proto.R"); set.seed(7); n <- 200
run <- function(e) tryCatch(e, error = function(e) cat("  ERROR:", conditionMessage(e), "\n"))
d <- data.frame(X = rbinom(n, 1, .5), C = rnorm(n)); d$C2 <- 2 * d$C; d$M <- d$X + d$C + rnorm(n); d$Y <- d$X + d$M + d$X * d$M + rnorm(n)
cat("ordinary duplicate covariate, lm / glm / no product:\n")
run(extract_mediation(lm(M ~ X + C + C2, d), model_y = lm(Y ~ X * M + C, d), treatment = "X", mediator = "M"))
run(fit_mediation(Y ~ X * M + C, M ~ X + C + C2, data = d, treatment = "X", mediator = "M"))
z <- run(fit_mediation(Y ~ X * M + C + C2, M ~ X + C, data = d, treatment = "X", mediator = "M")); if (!is.null(z)) {cat("Y dup ok", any(is.na(z@vcov)), "\n"); print(run(.effect_se(z, T3)))}
# object sizes
x <- fit_mediation(Y ~ X * M + C, M ~ X + C, data = d, treatment = "X", mediator = "M"); sz <- function(o) length(serialize(o, NULL))
cat("object", sz(x), "vcov", sz(x@vcov), "data", sz(x@data), "equations", sz(x@equations), "\n")
# tamper detection: pooled and edited matrices against F F'
v <- 20000 + sample(0:4, n, TRUE); d$v <- v; d$M <- d$X + (v - 20002) + rnorm(n); d$Y <- d$X + d$M + d$X * d$M + rnorm(n)
a <- list(glm(M ~ X + v + I(v^2), data = d), glm(Y ~ X * M + v + I(v^2), data = d)); F <- facS(a[[1]], a[[2]]); V <- F %*% t(F); s <- sqrt(diag(V))
x <- extract_mediation(a[[1]], model_y = a[[2]], treatment = "X", mediator = "M"); src <- rownames(F)
gap <- function(W) max(abs(W[src, src] - V) / outer(s, s)); cat("own", gap(x@vcov), " x1.0000001", gap(x@vcov * (1 + 1e-7)), " hc3", gap(suppressWarnings(extract_mediation(a[[1]], model_y = a[[2]], treatment = "X", mediator = "M", vcov_fun = .vcov_hc3))@vcov), "\n")
# how small an edit changes the answer: add b*b' with b along the NDE direction
g <- .effect_gradients(x)$nde; gs <- setNames(rep(0, nrow(F)), src); for (i in names(g)) gs[alias_of(x, i, src)] <- g[[i]]
true <- sum(crossprod(F, gs)^2); D <- true / sum(gs^2)^2 * tcrossprod(gs); cat("edit that doubles Var(NDE): gap", gap(V + D), "\n")
# a between-imputation term: refit on data with new mediator noise in 5% rows
bs <- sapply(1:5, function(i) { e <- d; j <- sample(n, 10); e$M[j] <- e$M[j] + rnorm(10); c(coef(glm(M ~ X + v + I(v^2), data = e)), coef(glm(Y ~ X * M + v + I(v^2), data = e))) }); cat("pooled gap", gap(V + 1.2 * cov(t(bs))[seq_along(src), seq_along(src)] |> (\(z) {dimnames(z) <- list(src, src); z})()), "\n")
