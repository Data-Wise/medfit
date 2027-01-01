# The identification test of a fitted SEM (R/identification.R) on tables, without a fit: the arithmetic, 200 random
# models with answers from other software, and the cases that the reviews of the plan found.

# A model for .id_test() from rows such as "Y ~ M t3" or "W ~ X 0.5"; "-" stands for the empty right side of `~1`
id_model <- function(rows, constraints = character(), limits = character(), data = character()) {
  part <- do.call(rbind, strsplit(trimws(unlist(strsplit(rows, ";", fixed = TRUE))), " +"))
  free <- suppressWarnings(as.integer(sub("^t", "", ifelse(startsWith(part[, 4L], "t"), part[, 4L], "t0"))))
  tab <- data.frame(lhs = part[, 1L], op = part[, 2L], rhs = sub("^-$", "", part[, 3L]), free = free,
                    est = suppressWarnings(as.numeric(ifelse(free > 0L, NA, part[, 4L]))), level = 1L, levels = 1L,
                    label = "", plabel = "")
  load <- tab$op == "=~"
  tab$to <- paste(ifelse(load, tab$rhs, tab$lhs), 1)
  tab$from <- paste(ifelse(load, tab$lhs, ifelse(tab$op == "~1", "1", tab$rhs)), 1)
  tab$data <- paste(tab$lhs, tab$op, tab$rhs) %in% data
  q <- max(free)
  names <- paste0(rep(c("t", "free "), each = q), seq_len(q))
  list(tab = tab, q = q, index = stats::setNames(rep(seq_len(q), 2L), names),
       rows = lapply(constraints, .sem_expr_parse), limits = lapply(limits, .sem_expr_parse))
}

id_bits <- function(model) {
  test <- .id_test(model)
  paste(ifelse(is.na(test$ok), "?", as.integer(test$ok)), collapse = "")
}

id_bow <- "M ~ X t1; Y ~ X t2; Y ~ M t3; X ~~ X 1; M ~~ M t4; Y ~~ Y t5; M ~~ Y t6"

test_that("200 random models have the answers of exact fractions in other software", {
  lines <- grep("^#", readLines(test_path("fixtures", "identification-models.txt")), value = TRUE, invert = TRUE)
  part <- strsplit(lines, " # ", fixed = TRUE)
  expect_length(part, 200L)
  tests <- lapply(part, function(x) .id_test(id_model(x[1L], unlist(strsplit(x[2L], "; ", fixed = TRUE)))))
  decided <- !vapply(tests, function(x) anyNA(x$ok), TRUE)
  truth <- vapply(part, `[[`, "", 3L)
  expect_identical(sum(decided), 150L)
  expect_identical(vapply(tests[decided], function(x) paste(as.integer(x$ok), collapse = ""), ""), truth[decided])
  expect_gt(sum(grepl("0", truth[decided])), 90L)
  # where the branches of a constraint differ, the answer is "cannot tell", and only for the reason given
  expect_false(any(grepl("|", truth[decided], fixed = TRUE)))
  expect_identical(unique(vapply(tests[!decided], `[[`, "", "reason")),
                   "the constraints cannot be solved for single parameters")
})

test_that("numbers are read as small fractions or decimals of 15 digits", {
  p <- .id_primes[1L]
  expect_identical((.id_number(1e-10, p) * .id_number(1e10, p)) %% p, 1)
  expect_identical(.id_number(-0.25, p), p - .id_inverse(4, p))
  expect_identical(.id_number(0.1 + 0.2, p), .id_number(0.3, p))
  expect_identical(.id_number(1e300, p), .id_power(10, 300, p))
  expect_identical(.id_number(1 / 3, p), .id_inverse(3, p))
  expect_identical(.id_number(-200 / 999, p), (-200 * .id_inverse(999, p)) %% p)
  expect_identical((.id_number(-2 / 3e9, p) * .id_number(3e9, p)) %% p, p - 2)
  # the decimal that someone writes is not the fraction
  expect_identical((.id_number(0.333333333333333, p) * .id_number(1e15, p)) %% p, 333333333333333 %% p)
  for (p in .id_primes) expect_identical(sum(p %% seq_len(1023) == 0), 1L) # prime: no divisor below its root but 1
})

test_that("the derivatives are those of the implied moments", {
  # Whole numbers at a whole point of a recursive model give whole moments. They are polynomials of degree 4 or less in
  # each parameter (t3 is on two paths), for which central differences with steps 1 and 2 are exact
  model <- id_model(paste(
    "M ~ X t1; Y ~ X t2; Y ~ M t3; F =~ M 2; F =~ Z t4; F ~~ F t5; X ~~ X t6; M ~~ M t7; Y ~~ Y t8; M ~~ Y t9;",
    "Z ~~ Z 3; X ~1 - t10; Y ~1 - 2; W ~ Y t3; W ~~ W t8"
  ))
  tab <- model$tab
  nodes <- c("X", "F", "M", "Z", "Y", "W", "1")
  moments <- function(x) {
    value <- ifelse(tab$free > 0, x[pmax(tab$free, 1)], tab$est)
    B <- S <- matrix(0, 7, 7, dimnames = list(nodes, nodes))
    for (i in seq_len(nrow(tab))) {
      to <- sub(" 1$", "", tab$to[i])
      from <- sub(" 1$", "", tab$from[i])
      if (tab$op[i] == "~~") S[to, from] <- S[from, to] <- value[i] else B[to, from] <- value[i]
    }
    S["1", "1"] <- 1
    total <- Reduce(function(a, b) diag(7) + B %*% a, 1:7, diag(7))
    total %*% S %*% t(total)
  }
  x <- c(2, -3, 4, 5, 7, 3, 6, 11, -2, 9)
  p <- .id_primes[2L]
  J <- .id_jacobian(tab, x %% p, p, 1)
  order <- setdiff(sub(" 1$", "", unique(c(tab$to, tab$from))), "F") # as in the matrix
  pair <- expand.grid(u = seq_along(order), w = seq_along(order))
  pair <- pair[pair$u >= pair$w, ]
  exact <- vapply(seq_along(x), function(k) {
    step <- as.numeric(seq_along(x) == k)
    change <- (8 * (moments(x + step) - moments(x - step)) - (moments(x + 2 * step) - moments(x - 2 * step))) / 12
    change[cbind(order[pair$u], order[pair$w])]
  }, numeric(nrow(pair)))
  expect_identical(dim(J), dim(exact))
  expect_identical(unname(J), unname(exact %% p))
  expect_gt(sum(exact != 0), 50L)
})

test_that("a point that misses the constraints is an error, never an answer", {
  rows <- list(quote(r^5 - a))
  index <- c(r = 1L, a = 2L)
  p <- 101 # so small that the gradient of r^5 is the same at two draws by chance
  seen <- vapply(seq_len(400), function(seed) {
    point <- tryCatch(.id_point(rows, index, 2L, p, 1e3 * seed), error = function(e) NULL)
    if (is.null(point)) NA else .id_expr(rows[[1L]], index, point$x, p)[1L]
  }, 0)
  expect_gt(sum(is.na(seen)), 0L)
  expect_gt(sum(!is.na(seen)), 300L)
  expect_true(all(seen == 0, na.rm = TRUE))
})

test_that("the bow is not identified, and each restriction that identifies it is seen", {
  expect_identical(id_bits(id_model(id_bow)), "100100")
  expect_identical(id_bits(id_model(id_bow, "t6 - 0.2")), "111111")
  expect_identical(id_bits(id_model(id_bow, "t6 - t1*t3")), "111111")
  expect_identical(id_bits(id_model(id_bow, "t6 + t3*t4 - 0.1")), "100100") # a moment of the data: no restriction
  expect_identical(id_bits(id_model(id_bow, "t3 - t3")), "100100")
  expect_identical(id_bits(id_model(id_bow, c("t3 - t1", "t1 - t2", "t3 - t2"))), "111111") # one is redundant
  iv <- paste0(id_bow, "; W ~~ W 1; M ~ W ")
  expect_identical(id_bits(id_model(paste0(iv, "t7"))), "1111111")
  expect_identical(id_bits(id_model(paste0(iv, "t7"), "t7")), "1001001")
  expect_identical(id_bits(id_model(paste0(iv, "0"))), "100100")
  expect_identical(id_bits(id_model(paste0(iv, "1e-10"))), "111111")
})

test_that("a path is decided only when the three primes agree", {
  # w == 0 written as a multiple of a prime, and a fixed path that is 0 modulo one
  iv <- paste0(id_bow, "; W ~~ W 1; M ~ W t7")
  test <- .id_test(id_model(iv, "1048573 * t7"))
  expect_identical(test$reason, "the primes disagree")
  expect_identical(test$ok, c(TRUE, NA, NA, TRUE, NA, NA, TRUE))
  expect_identical(id_bits(id_model("M ~ X t1; W ~ X 1048573; Y ~ X t2; Y ~ M t3; Y ~ W t4; W ~~ Y t5; X ~~ X 1;
                                     M ~~ M t6; W ~~ W t7; Y ~~ Y t8")), "1?100110")
  # a part that is not identified at any prime does not hide one that is not identified at a single prime
  two <- paste0(id_bow, "; M ~ W t7; W ~~ W 1; N ~ X t8; Z ~ X t9; Z ~ N t10; N ~~ Z t11; N ~~ N t12; Z ~~ Z t13")
  two <- .id_test(id_model(two, c("1048573 * t7", "t11 - 1048573/1e6*t10 + t12*t10")))
  expect_true(all(is.na(two$ok[c(3, 10)])))
  # a prime without a solution leaves no answer
  expect_match(.id_test(id_model(id_bow, "1048573*t6 - 1"))$reason, "cannot be solved")
  expect_identical(id_bits(id_model(id_bow, "7*t6 - 1")), "111111")
})

test_that("an inequality or a bound on a parameter that is not identified leaves no answer", {
  reason <- "an inequality or a bound may identify a parameter"
  for (limit in c("t6", "t6 * t6", "t3 - 0.3", "t2 + t3", "exp(t6) - 1", "t6^t1")) {
    test <- .id_test(id_model(id_bow, limits = limit))
    expect_identical(test, list(ok = c(TRUE, NA, NA, TRUE, NA, NA), reason = reason), info = limit)
  }
  # limits on identified parameters are constant on the set of equal fits
  expect_identical(id_bits(id_model(id_bow, limits = c("t1 - 0.5", "t4 * t1 - 2"))), "100100")
  # one that cannot be read does not matter when all is identified
  expect_identical(id_bits(id_model(id_bow, "t6", limits = "exp(t3)")), "111111")
})

test_that("constants are read as the fitter reads them, and nothing else is run", {
  iv <- paste0(id_bow, "; W ~~ W 1; M ~ W t7")
  identified <- c("t7 - (1.000000000000001 - 1)*1e15", "t7 - 1048573*1048571*1048559/1e18", "t7 - exp(1)")
  for (row in identified) expect_identical(id_bits(id_model(iv, row)), "1111111", info = row)
  expect_identical(id_bits(id_model(iv, "t7 - (2^2 - sqrt(16))")), "1001001")
  expect_identical(id_bits(id_model(id_bow, c("t1 - 1/3", paste("t1 -", format(1 / 3, digits = 17))))), "100100")
  for (row in c("t6^t1 - 1", "exp(t6) - 1", "t6^0.5 - 1", "t6 - 0*sample(1)")) {
    expect_identical(id_bits(id_model(id_bow, row)), "??????", info = row)
  }
})

test_that("the spellings of one fraction have one answer", {
  # Cov(M, Y | X) is b*v + r = 0 in each, so b can have any value
  for (v in c("t4 - 1/3", "3*t4 - 1", "t4 - 2/6")) {
    for (r in c("t6 + t3/3", "t6 + (1/3)*t3", "t6 + 2*t3/6", "3*t6 + t3", "t6 + 0.5*t3/1.5")) {
      expect_identical(id_bits(id_model(id_bow, c(v, r))), "100100", info = paste(v, r))
    }
  }
  # the instrument has the path 1 - 3*(1/3) = 0
  iv <- paste0(id_bow, "; W ~~ W 1; M ~ W t7")
  expect_identical(id_bits(id_model(iv, c("t1 - 1/3", "t7 - (1 - 3*t1)"))), "1001001")
  for (row in c("t7 - 1/3", "t7 - 2^0.5")) expect_identical(id_bits(id_model(iv, row)), "1111111", info = row)
})

test_that("fixed exogenous moments are data: their values do not change the answer", {
  # variances that are 0 modulo a prime
  iv <- "M ~ X t1; M ~ W t7; Y ~ X t2; Y ~ M t3; X ~~ X 1.099509530625; W ~~ W 0; M ~~ M t4; Y ~~ Y t5; M ~~ Y t6"
  expect_identical(id_bits(id_model(iv, data = c("X ~~ X", "W ~~ W"))), "1111111")
  expect_identical(id_bits(id_model(iv)), "1001000") # a variance that the model fixes at 0
})

test_that("the estimate of a free parameter is not used", {
  model <- id_model(id_bow)
  for (est in c(0, 1, NA, Inf)) {
    model$tab$est[model$tab$free > 0L] <- est
    expect_identical(id_bits(model), "100100")
  }
})

test_that("sums stay exact with 33,411 pairs of variables, more than a double can add up at once", {
  u <- paste0("u", seq_len(255))
  rows <- paste(c(id_bow, paste(u, "~ Y", seq_along(u)), paste(u, "~~", u, "1")), collapse = "; ")
  expect_identical(id_bits(id_model(rows)), "100100")
})

test_that("the random number stream does not move, and the answer is the same at every call", {
  withr::local_seed(5)
  seed <- get(".Random.seed", globalenv())
  first <- .id_test(id_model(id_bow, "t6 - 0*t1"))
  expect_identical(get(".Random.seed", globalenv()), seed)
  expect_identical(.id_test(id_model(id_bow, "t6 - 0*t1")), first)
  rm(".Random.seed", envir = globalenv())
  .id_test(id_model(id_bow))
  expect_false(exists(".Random.seed", globalenv(), inherits = FALSE))
})

# A mediation model with k covariates whose moments are parameters, as with fixed.x = FALSE
id_covariates <- function(k, rows = "") {
  x <- c("X", paste0("A", seq_len(k)))
  pair <- expand.grid(i = seq_along(x), j = seq_along(x))
  pair <- pair[pair$i <= pair$j, ]
  first <- k + 5L
  part <- c(paste("M ~", x, paste0("t", seq_along(x))), paste0("Y ~ X t", k + 2L), paste0("Y ~ M t", k + 3L),
            paste0("M ~~ M t", k + 4L), paste0("Y ~~ Y t", first),
            paste(x[pair$i], "~~", x[pair$j], paste0("t", first + seq_len(nrow(pair)))))
  paste0(paste(part, collapse = "; "), rows)
}

test_that("the moments of exogenous variables do not enter the elimination, so covariates cost little", {
  columns <- 0
  reduce <- .id_reduce
  local_mocked_bindings(.id_reduce = function(m, ...) {
    columns <<- max(columns, ncol(m))
    reduce(m, ...)
  })
  model <- id_model(id_covariates(15))
  expect_identical(model$q, 156L)
  expect_true(all(.id_test(model)$ok))
  expect_lt(columns, 60) # the 20 other parameters, or twice the 18 variables
  # the same with the 16 means
  model <- id_model(id_covariates(15, paste0("; ", c("X", paste0("A", 1:15)), " ~1 - t", 156 + 1:16, collapse = "")))
  expect_true(all(.id_test(model)$ok))
  expect_lt(columns, 60)
  # a bow beside them is still found
  test <- .id_test(id_model(id_covariates(2, "; M ~~ Y t14; M ~ A1 0; M ~ A2 0")))
  expect_identical(which(!test$ok), c(4L, 5L, 7L, 14L))
})

test_that("leaving out the moments of exogenous variables does not change an answer", {
  # a row that names a parameter and restricts nothing keeps it in the elimination
  all_named <- function(model) {
    model$rows <- c(model$rows, lapply(sprintf("t%d - t%d", seq_len(model$q), seq_len(model$q)), .sem_expr_parse))
    model
  }
  lines <- grep("^#", readLines(test_path("fixtures", "identification-models.txt")), value = TRUE, invert = TRUE)
  for (x in strsplit(lines, " # ", fixed = TRUE)) {
    model <- id_model(x[1L], unlist(strsplit(x[2L], "; ", fixed = TRUE)))
    expect_identical(.id_test(model)$ok, .id_test(all_named(model))$ok, info = x[1L])
  }
  # not exogenous: a variable with an arrow, a factor; exogenous with a free mean
  for (x in c(
    "X ~ W t1; W ~ X t2; X ~~ X t3; W ~~ W t4; Y ~ X t5; Y ~~ Y t6",
    "F =~ X t1; F =~ W t2; F =~ Y t3; F ~~ F t4; X ~~ X t5; W ~~ W t6; Y ~~ Y t7",
    "X ~~ X t1; X ~1 - t2; W ~~ W t3; W ~~ X t4; W ~1 - t2; M ~ X t5; M ~1 - t6; M ~~ M t7; M ~~ W t8"
  )) {
    expect_identical(.id_test(id_model(x)), .id_test(all_named(id_model(x))), info = x)
  }
  expect_identical(id_bits(id_model("X ~ W t1; W ~ X t2; X ~~ X t3; W ~~ W t4")), "0000")
})

test_that("one prime is enough when it identifies the paths, and a stop needs all three", {
  calls <- 0
  at_prime <- .id_at_prime
  local_mocked_bindings(.id_at_prime = function(...) {
    calls <<- calls + 1
    at_prime(...)
  })
  need <- c("M~X", "Y~X", "Y~M")
  iv <- paste0(id_bow, "; W ~~ W 1; M ~ W t7; Z ~ X t8; Z ~ W t9; Z ~~ Z t10; Z ~~ X t11")
  found <- .id_answer(id_model(iv), need)
  expect_identical(found$answer, "identified")
  expect_identical(calls, 1)
  expect_identical(found$ok[c(3, 8, 11)], c(TRUE, NA, NA)) # no claim about the others
  calls <- 0
  expect_identical(.id_answer(id_model(id_bow), need)$answer, "stop")
  expect_identical(calls, 3)
  # w == 0 written as a multiple of the first prime never stops
  expect_false(.id_answer(id_model(iv, "1048573 * t7"), need)$answer == "stop")
})
