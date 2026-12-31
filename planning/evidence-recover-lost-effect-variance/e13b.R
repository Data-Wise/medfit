source("proto.R"); source("gate.R"); fit_error <- function(m) { g <- gate1(m, HC); c(sum(g), 0, 1) }; set.seed(13); out <- list()
run <- function(d, f, fc, fy, fyc, hc, tag, ctl = 1e-8) { HC <<- hc; gl <- function(x) suppressWarnings(glm(as.formula(x), data = d, control = glm.control(epsilon = ctl)))
  a <- list(gl(f), gl(fy)); b <- list(gl(fc), gl(fyc)); if (anyNA(unlist(lapply(c(a, b), coef)))) return()
  ex <- function(m) suppressWarnings(extract_mediation(m[[1]], model_y = m[[2]], treatment = "X", mediator = "M", vcov_fun = if (hc) .vcov_hc3 else stats::vcov))
  xa <- tryCatch(ex(a), error = function(e) NULL); if (is.null(xa)) return(); xb <- ex(b); r <- se_v(xb, T3); F <- facS(a[[1]], a[[2]], hc); sf <- se_fac(xa, F, T3); E <- cbind(fit_error(a[[1]]), fit_error(a[[2]]))
  out[[length(out) + 1]] <<- data.frame(tag, signal = max(E[1, ]), cond = max(E[2, ]), bound = max(E[1, ] + E[2, ]), k = max(E[3, ]), err = max(abs(sf / r - 1)), est = max(abs(c(xa@int_ref - xb@int_ref, xa@nde - xb@nde, xa@total_effect - xb@total_effect)) / r), flagged = any(ratio(xa, T3) > 1e14 | ratio(xa, T3) < 0)) }
for (i in 1:900) { mode <- sample(c("grid", "tight", "signal", "chain"), 1); n <- sample(c(80, 300), 1); X <- rbinom(n, 1, .5); hc <- rbinom(1, 1, .5)
  if (mode == "chain") { z <- sample(-2:2, n, TRUE); q <- sample(-2:2, n, TRUE); h <- 2^-sample(5:27, 1); u <- 1 + h * z; v <- z + h * q; M <- 1 + X + z + q + rnorm(n); Y <- X + M + X * M + rnorm(n); d <- data.frame(X, M, Y, u, v, z, q)
    run(d, "M ~ X + u + v", "M ~ X + z + q", "Y ~ X*M", "Y ~ X*M", hc, mode); next }
  off <- 10^runif(1, 2, if (mode == "tight") 8 else 6); sp <- sample(c(4, 30), 1); pw <- sample(1:3, 1); v <- off + sample(0:sp, n, TRUE); cc <- v - round(off + sp / 2) ; s <- sd(cc); A <- if (mode == "signal") 10^runif(1, 0, 7) else 1
  M <- .5 * X + A * (cc / s + (cc / s)^2) + rnorm(n); Y <- X + M * .1 + X * M + cc / s + rnorm(n); d <- data.frame(X, M, Y, v, cc); tr <- function(z) paste(sprintf("I(%s^%d)", z, seq_len(pw)), collapse = "+")
  if (abs(cor(M, cc)) > 1) next
  run(d, paste("M ~ X +", tr("v")), paste("M ~ X +", tr("cc")), paste("Y ~ X*M +", tr("v")), paste("Y ~ X*M +", tr("cc")), hc, mode, if (mode == "tight") 1e-14 else 1e-8) }
o <- do.call(rbind, out); saveRDS(o, "e13b.rds"); cat(nrow(o), "fits; worst est/bound:", max(o$est / o$bound), " worst err/bound:", max(o$err / o$bound), "\n")
o$b <- cut(log10(o$bound), c(-20, -8, -6, -4, -3, -2, -1.5, -1, 0, 20)); print(do.call(rbind, by(o, o$b, function(z) data.frame(b = z$b[1], n = nrow(z), flagged = sum(z$flagged), err = max(z$err), est = max(z$est), kmax = max(z$k)))), digits = 2); print(aggregate(cbind(err, est, bound, k) ~ tag, o[o$bound < .03, ], max), digits = 2)
cat("default control, flagged today, bound above 0.03:", sum(o$tag == "grid" & o$flagged & o$bound > .03), "of", sum(o$tag == "grid" & o$flagged), "\n")
