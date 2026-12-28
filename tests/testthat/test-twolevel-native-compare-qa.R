# Issue 708, stage S2a, independent QA of the same-data checks (K1 to K4, K7) on fixtures the implementer's file does
# not use: unbalanced cluster sizes (3, 5, 8, 12), a stacked multivariate-normal hand likelihood written without the O8
# helpers, a split cluster, a permuted row order, three fits with the bad one last, and the order of the checks.
# lavaan AIC()/BIC() is the second oracle. anova() is untouched here (S2b).

qa_cls <- "medfit_error_twolevel_incomparable"

# nolint start: object_usage_linter (helpers and expect_*() come from the test environment)
qa_fit <- function(model, data) suppressMessages(suppressWarnings(fit_sem(model, data, cluster = "cluster")))
qa_tie <- paste0(tl_lavaan_model, "\n  a_w == a_b\n")
qa_check <- function(expr) {
  err <- tryCatch({
    expr
    NULL
  }, error = function(e) e)
  if (is.null(err)) "table" else if (inherits(err, qa_cls)) err$check else paste0("other:", class(err)[1L])
}

# -2 logL of the stacked cluster vectors y_j ~ N(1 (x) mu, I (x) S_w + J (x) S_b), mu profiled by GLS: the covariance
# matrices are rebuilt from the fit's table (paths and variances of each level) and nothing else of the package
qa_hand_loglik <- function(fit, data) {
  tab <- fit@table
  get <- function(l, o, r, lev) {
    v <- tab$est[tab$lhs == l & tab$op == o & tab$rhs == r & tab$level == lev]
    if (length(v)) v[1L] else 0
  }
  sig <- function(lev) {
    nm <- c("X", "M", "Y")
    b <- matrix(0, 3L, 3L, dimnames = list(nm, nm))
    b["M", "X"] <- get("M", "~", "X", lev)
    b["Y", "M"] <- get("Y", "~", "M", lev)
    b["Y", "X"] <- get("Y", "~", "X", lev)
    psi <- diag(c(get("X", "~~", "X", lev), get("M", "~~", "M", lev), get("Y", "~~", "Y", lev)))
    ib <- solve(diag(3L) - b)
    ib %*% psi %*% t(ib)
  }
  sw <- sig(1L)
  sb <- sig(2L)
  parts <- lapply(split(seq_len(nrow(data)), data$cluster), function(i) {
    n <- length(i)
    e <- kronecker(rep(1, n), diag(3L))
    v <- kronecker(diag(n), sw) + kronecker(matrix(1, n, n), sb)
    list(e = e, v = v, vi = solve(v), y = as.vector(t(as.matrix(data[i, c("X", "M", "Y")]))))
  })
  a <- Reduce(`+`, lapply(parts, function(p) t(p$e) %*% p$vi %*% p$e))
  b <- Reduce(`+`, lapply(parts, function(p) t(p$e) %*% p$vi %*% p$y))
  mu <- as.vector(solve(a, b))
  sum(vapply(parts, function(p) {
    r <- p$y - p$e %*% mu
    -0.5 * (length(r) * log(2 * pi) + as.numeric(determinant(p$v)$modulus) + drop(t(r) %*% p$vi %*% r))
  }, 0))
}

# The same stacked likelihood with one between-only variable W (level 2: W ~ X, residual variance of W): each cluster
# vector is (y_j1, ..., y_jn, W_j), so W enters once per cluster with its own Gaussian normalizing term. Built from the
# fit's table only, like qa_hand_loglik().
qa_hand_loglik_w <- function(fit, data) {
  tab <- fit@table
  get <- function(l, o, r, lev) {
    v <- tab$est[tab$lhs == l & tab$op == o & tab$rhs == r & tab$level == lev]
    if (length(v)) v[1L] else 0
  }
  nm <- c("X", "M", "Y", "W")
  sig <- function(lev) {
    b <- matrix(0, 4L, 4L, dimnames = list(nm, nm))
    b["M", "X"] <- get("M", "~", "X", lev)
    b["Y", "M"] <- get("Y", "~", "M", lev)
    b["Y", "X"] <- get("Y", "~", "X", lev)
    b["W", "X"] <- get("W", "~", "X", lev)
    psi <- diag(vapply(nm, function(v) get(v, "~~", v, lev), 0))
    # the auto-added residual covariance of the two outcomes Y and W (level 2)
    psi[3L, 4L] <- psi[4L, 3L] <- get("Y", "~~", "W", lev)
    ib <- solve(diag(4L) - b)
    out <- ib %*% psi %*% t(ib)
    dimnames(out) <- list(nm, nm)
    out
  }
  sw <- sig(1L)[1:3, 1:3]
  sb <- sig(2L)
  parts <- lapply(split(seq_len(nrow(data)), data$cluster), function(i) {
    n <- length(i)
    e <- rbind(cbind(kronecker(rep(1, n), diag(3L)), 0), c(0, 0, 0, 1))
    v <- matrix(0, 3L * n + 1L, 3L * n + 1L)
    k <- seq_len(3L * n)
    v[k, k] <- kronecker(diag(n), sw) + kronecker(matrix(1, n, n), sb[1:3, 1:3])
    v[k, 3L * n + 1L] <- kronecker(rep(1, n), sb[1:3, 4L])
    v[3L * n + 1L, k] <- v[k, 3L * n + 1L]
    v[3L * n + 1L, 3L * n + 1L] <- sb[4L, 4L]
    y <- c(as.vector(t(as.matrix(data[i, c("X", "M", "Y")]))), data$W[i[1L]])
    list(e = e, v = v, vi = solve(v), y = y)
  })
  a <- Reduce(`+`, lapply(parts, function(p) t(p$e) %*% p$vi %*% p$e))
  b <- Reduce(`+`, lapply(parts, function(p) t(p$e) %*% p$vi %*% p$y))
  mu <- as.vector(solve(a, b))
  sum(vapply(parts, function(p) {
    r <- p$y - p$e %*% mu
    -0.5 * (length(r) * log(2 * pi) + as.numeric(determinant(p$v)$modulus) + drop(t(r) %*% p$vi %*% r))
  }, 0))
}
# nolint end

test_that("QA1: unbalanced clusters: AIC() and BIC() of three fits match lavaan and a stacked hand likelihood", {
  skip_if_not_installed("lavaan")
  d <- tl_data_unbalanced()
  nocp <- "
level: 1
  M ~ a_w*X
  Y ~ b_w*M
level: 2
  M ~ a_b*X
  Y ~ b_b*M + cp_b*X
"
  models <- list(full = tl_lavaan_model, nocp = nocp, tie = qa_tie)
  fits <- lapply(models, qa_fit, data = d)
  ai <- AIC(fits$full, fits$nocp, fits$tie)
  bi <- BIC(fits$full, fits$nocp, fits$tie)
  lav <- lapply(models, function(m) suppressWarnings(lavaan::sem(m, d, cluster = "cluster", fixed.x = FALSE)))
  expect_equal(ai$AIC, vapply(lav, stats::AIC, 0, USE.NAMES = FALSE), tolerance = 1e-6)
  expect_equal(bi$BIC, vapply(lav, stats::BIC, 0, USE.NAMES = FALSE), tolerance = 1e-6)
  df <- ai$df
  expect_equal(df, vapply(lav, function(l) lavaan::fitMeasures(l, "npar")[[1L]], 0, USE.NAMES = FALSE))
  hand <- vapply(fits, qa_hand_loglik, 0, data = d, USE.NAMES = FALSE)
  expect_equal(ai$AIC, -2 * hand + 2 * df, tolerance = 1e-6)
  expect_equal(bi$BIC, -2 * hand + log(nrow(d)) * df, tolerance = 1e-6)
})

test_that("QA2: refusals on fixtures the implementer's file does not use", {
  d <- tl_data_unbalanced()
  f0 <- qa_fit(tl_lavaan_model, d)
  ft <- function(data, model = qa_tie) qa_fit(model, data)
  # a split cluster: same rows, same values, one more cluster
  ds <- d
  ds$cluster[which(ds$cluster == ds$cluster[1L])[1:2]] <- 9999L
  expect_identical(qa_check(AIC(f0, ft(ds))), "partition")
  # the reverse: a merged pair of clusters of different sizes
  dm <- d
  dm$cluster[dm$cluster == sort(unique(d$cluster))[2L]] <- sort(unique(d$cluster))[1L]
  expect_identical(qa_check(BIC(f0, ft(dm))), "partition")
  # a permuted row order is the same likelihood but not the same rows in this comparison (K3 compares row by row, as
  # the single-level anova() does): refused as data, never ranked on a different row order
  dp <- d[rev(seq_len(nrow(d))), ]
  expect_identical(qa_check(AIC(f0, ft(dp))), "data")
  # a change below the 1e-12 tolerance of the single-level rule is the same data
  dv <- d
  dv$Y[7L] <- dv$Y[7L] + 1e-15
  expect_identical(qa_check(AIC(f0, ft(dv))), "table")
  # the bad fit last of three
  dr <- d[-nrow(d), ]
  expect_identical(qa_check(AIC(f0, ft(d), ft(dr))), "rows")
  # the first failure wins: observed variables before rows, rows before data, data before partition
  d3 <- d
  d3$W <- stats::ave(sin(seq_len(nrow(d))), d$cluster)
  mw <- "
level: 1
  M ~ a_w*X
  Y ~ b_w*M + cp_w*X
level: 2
  M ~ a_b*X + W
  Y ~ b_b*M + cp_b*X
"
  expect_identical(qa_check(AIC(f0, qa_fit(mw, d3[-1L, ]))), "observed")
  expect_identical(qa_check(AIC(f0, ft(dm[-1L, ]))), "rows")
  dd <- dm
  dd$Y[3L] <- dd$Y[3L] + 1
  expect_identical(qa_check(AIC(f0, ft(dd))), "data")
  # the same fit twice, and the same data relabeled, are comparable
  expect_identical(qa_check(AIC(f0, f0)), "table")
  d2 <- d
  d2$cluster <- paste0("id", 5000L - d$cluster)
  expect_identical(qa_check(AIC(f0, ft(d2))), "table")
})

test_that("QA3: the refusal is a child of the Stage 1 class and carries the check field", {
  d <- tl_data_unbalanced()
  dm <- d
  dm$cluster <- (as.integer(factor(d$cluster)) + 1L) %/% 2L
  err <- tryCatch(AIC(qa_fit(tl_lavaan_model, d), qa_fit(qa_tie, dm)), error = identity)
  expect_s3_class(err, "medfit_error_twolevel_incomparable")
  expect_s3_class(err, "medfit_error_twolevel_unsupported")
  expect_identical(class(err)[1:2], c("medfit_error_twolevel_incomparable", "medfit_error_twolevel_unsupported"))
  expect_identical(err$check, "partition")
  # a mixed call is the plain parent class, with no check field
  sl <- suppressWarnings(fit_sem("M ~ X\nY ~ M + X", d))
  mixed <- tryCatch(AIC(qa_fit(tl_lavaan_model, d), sl), error = identity)
  expect_s3_class(mixed, "medfit_error_twolevel_unsupported")
  expect_false(inherits(mixed, qa_cls))
  expect_null(mixed$check)
})

# The first fit's variables index the rest.
test_that("QA4: a between-only variable that differs in one cluster is refused as data", {
  d <- tl_data_unbalanced()
  d$W <- stats::ave(sin(seq_len(nrow(d))), d$cluster)
  mw <- "
level: 1
  M ~ a_w*X
  Y ~ b_w*M + cp_w*X
level: 2
  M ~ a_b*X + W
  Y ~ b_b*M + cp_b*X
"
  fw <- qa_fit(mw, d)
  expect_identical(qa_check(AIC(fw, qa_fit(mw, d))), "table")
  d2 <- d
  d2$W[d2$cluster == d$cluster[1L]] <- d2$W[d2$cluster == d$cluster[1L]] + 0.7
  expect_identical(qa_check(AIC(fw, qa_fit(mw, d2))), "data")
})

test_that("QA planted defects: each one is seen by this file", {
  d <- tl_data_unbalanced()
  f0 <- qa_fit(tl_lavaan_model, d)
  f1 <- qa_fit(qa_tie, d)
  dr <- d[-nrow(d), ]
  fr <- qa_fit(qa_tie, dr)
  ds <- d
  ds$cluster[which(ds$cluster == ds$cluster[1L])[1:2]] <- 9999L
  fs <- qa_fit(qa_tie, ds)
  d2 <- d
  d2$cluster <- paste0("id", 5000L - d$cluster)
  f2 <- qa_fit(qa_tie, d2)
  run <- function(pattern, replacement) {
    mutant <- sem_mutate(.sem_twolevel_same_data, pattern, replacement)
    testthat::local_mocked_bindings(.sem_twolevel_same_data = mutant, .package = "medfit")
    c(rows = qa_check(AIC(f0, fr)), split = qa_check(AIC(f0, fs)), relabeled = qa_check(AIC(f0, f2)),
      same = qa_check(AIC(f0, f1)))
  }
  base <- c(rows = "rows", split = "partition", relabeled = "table", same = "table")
  # D1: the row-count check is dropped, so the data check fires with a different check id
  expect_false(identical(run("if (!same_rows)", "if (FALSE)"), base))
  # D2: the cluster codes follow the sorted labels instead of the first appearance: a relabeled copy is refused
  expect_false(identical(run(".sem_cluster_codes(i)", "match(i, sort(unique(i)))"), base))
  # D3: the partition check is inverted
  expect_false(identical(run("if (!same_part)", "if (same_part)"), base))
  # D4: the data check tolerance is loosened to 1: a changed row is accepted (rows-equal fixture below)
  dv <- d
  dv$Y[5L] <- dv$Y[5L] + 0.5
  fv <- qa_fit(qa_tie, dv)
  expect_identical(qa_check(AIC(f0, fv)), "data")
  mutant <- sem_mutate(.sem_twolevel_same_data, "tolerance = 1e-12", "tolerance = 1")
  testthat::local_mocked_bindings(.sem_twolevel_same_data = mutant, .package = "medfit")
  expect_identical(qa_check(AIC(f0, fv)), "table")
  # D5: the check ids are the contract: a mutated id changes `check`
  mutant2 <- sem_mutate(.sem_twolevel_same_data, "\"rows\")", "\"data\")")
  testthat::local_mocked_bindings(.sem_twolevel_same_data = mutant2, .package = "medfit")
  expect_false(identical(qa_check(AIC(f0, fr)), "rows"))
})

test_that("QA7: a between-only variable keeps its normalizing term: logLik(), AIC(), BIC() against lavaan and hand", {
  skip_if_not_installed("lavaan")
  d <- tl_data_unbalanced()
  d$W <- stats::ave(sin(seq_len(nrow(d))), d$cluster)
  mw <- paste0(tl_lavaan_model, "  W ~ X\n")
  fw <- qa_fit(mw, d)
  fb <- qa_fit(tl_lavaan_model, d)
  lw <- suppressWarnings(lavaan::sem(mw, d, cluster = "cluster", fixed.x = FALSE))
  hand <- qa_hand_loglik_w(fw, d)
  expect_equal(as.numeric(logLik(fw)), lavaan::fitMeasures(lw, "logl")[[1L]], tolerance = 1e-6)
  expect_equal(as.numeric(logLik(fw)), hand, tolerance = 1e-6)
  expect_equal(AIC(fw), stats::AIC(lw), tolerance = 1e-6)
  expect_equal(BIC(fw), stats::BIC(lw), tolerance = 1e-6)
  # the table of two fits is refused (the observed variables differ), so the single-fit values carry the oracle
  refused <- tryCatch(AIC(fb, fw), error = function(e) e$check)
  expect_identical(refused, "observed")
  # a second between-only model on the same data: AIC() of the pair matches lavaan
  fw2 <- qa_fit(paste0(tl_lavaan_model, "  W ~ 0*X\n"), d)
  lw2 <- suppressWarnings(lavaan::sem(paste0(tl_lavaan_model, "  W ~ 0*X\n"), d, cluster = "cluster",
                                      fixed.x = FALSE))
  ai <- AIC(fw, fw2)
  expect_equal(ai$AIC, c(stats::AIC(lw), stats::AIC(lw2)), tolerance = 1e-6)
  expect_equal(ai$AIC[2L], -2 * qa_hand_loglik_w(fw2, d) + 2 * ai$df[2L], tolerance = 1e-6)
})

test_that("QA7 planted defect: dropping the between-only normalizing term from the likelihood is caught", {
  skip_if_not_installed("lavaan")
  d <- tl_data_unbalanced()
  d$W <- stats::ave(sin(seq_len(nrow(d))), d$cluster)
  mw <- paste0(tl_lavaan_model, "  W ~ X\n")
  lw <- suppressWarnings(lavaan::sem(mw, d, cluster = "cluster", fixed.x = FALSE))
  mutant <- sem_mutate(.sem_loglik_ml2, "(s$n * smp$p_w + smp$p_z) * log(2 * pi)", "(s$n * smp$p_w) * log(2 * pi)")
  testthat::local_mocked_bindings(.sem_loglik_ml2 = mutant, .package = "medfit")
  fm <- qa_fit(mw, d)
  expect_failure(expect_equal(AIC(fm), stats::AIC(lw), tolerance = 1e-6))
  expect_failure(expect_equal(as.numeric(logLik(fm)), qa_hand_loglik_w(fm, d), tolerance = 1e-6))
})
