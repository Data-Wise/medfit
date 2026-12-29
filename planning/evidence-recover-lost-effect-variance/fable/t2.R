source("proto.R"); source("gate.R"); quiet <- suppressWarnings
cat("== D. S7 union default and old object\n")
A <- S7::new_class("A", properties = list(a = S7::class_numeric)); obj <- A(a = 1)
A <- S7::new_class("A", properties = list(a = S7::class_numeric, f = NULL | S7::class_list))
cat("default NULL:", is.null(A(a=1)@f), " prop_exists on old:", S7::prop_exists(obj, "f"), "\n")
print(tryCatch({obj@a <- 2; "set ok on old object"}, error=function(e) conditionMessage(e)))
print(tryCatch({S7::validate(obj); "validate ok"}, error=function(e) conditionMessage(e)))
print(tryCatch({is.null(obj@f)}, error=function(e) conditionMessage(e)))
cat("== E. class hierarchy\n")
for (cl in list(MediationData, InteractionMediationData, JointMediationData, SerialMediationData, ParallelMediationData)) cat(cl@name, "<-", cl@parent@name, " last props:", paste(tail(names(cl@properties), 2), collapse=","), "\n")
cat("== F. cost of factor + gate relative to extraction (n = 2000, model-based and HC3)\n")
set.seed(2); n <- 2000; X <- rbinom(n,1,.5); v <- 2e4 + sample(0:4,n,TRUE); C <- matrix(rnorm(n*8), n); M <- 2 + X + .3*(v-2e4) + rnorm(n); Y <- X + M + .2*X*M + rnorm(n)
d <- data.frame(X, M, Y, v, C); fm <- M ~ X + v + I(v^2) + X1+X2+X3+X4+X5+X6+X7+X8; fy <- Y ~ X*M + v + I(v^2) + X1+X2+X3+X4+X5+X6+X7+X8
mm <- glm(fm, data = d); my <- glm(fy, data = d)
tm <- function(e, k = 20) { t0 <- proc.time()[3]; for (i in 1:k) force(e()); (proc.time()[3] - t0) / k }
for (hc in c(FALSE, TRUE)) { vf <- if (hc) .vcov_hc3 else stats::vcov
  a <- tm(function() quiet(extract_mediation(mm, model_y = my, treatment = "X", mediator = "M", vcov_fun = vf)))
  b <- tm(function() { facS(mm, my, hc); gate1(mm, hc); gate1(my, hc) })
  f <- tm(function() { glm(fm, data = d); glm(fy, data = d) })
  cat("hc3", hc, " extract", signif(a, 3), " factor+gate", signif(b, 3), " two glm fits", signif(f, 3), "\n") }
x <- quiet(extract_mediation(mm, model_y = my, treatment = "X", mediator = "M")); F <- facS(mm, my)
cat("object size", object.size(x), " factor", object.size(F), " vcov copy", object.size(x@vcov), " data", object.size(x@data), "\n")
cat("== G. which gate term decides? (glm, raw date, squares, strong coefficients)\n")
set.seed(3); res <- NULL
for (i in 1:600) { n <- sample(c(100, 600), 1); off <- 10^runif(1, 0, 7); c0 <- sample(0:4, n, TRUE) * sample(c(1, 7), 1); v <- off + c0; X <- rbinom(n, 1, .5); A <- 10^runif(1, -2, 6) * sample(0:1, 1)
  M <- 2 + X + .3 * c0 + A * (c0^2 - mean(c0^2)) + rnorm(n); m <- quiet(glm(M ~ X + v + I(v^2), control = glm.control(epsilon = sample(c(1e-8, 1e-13), 1)))); if (anyNA(coef(m))) next
  res <- rbind(res, c(gate1(m, FALSE)[1:3])) }
tot <- rowSums(res); cat("fits", nrow(res), " score alone above 0.01 while signal + cond below:", sum(res[, 3] > .01 & res[, 1] + res[, 2] <= .01), "\n")
cat(" gate decision changed by dropping score:", sum((tot > .01) != (res[, 1] + res[, 2] > .01)), " by dropping signal:", sum((tot > .01) != (res[, 2] + res[, 3] > .01)), " by dropping cond:", sum((tot > .01) != (res[, 1] + res[, 3] > .01)), "\n")
cat(" max score / signal:", max(res[, 3] / res[, 1]), "\n")
