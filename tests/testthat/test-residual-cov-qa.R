# With three mediators the record has one row per pair. Each row must hold what is in the block of that pair in
# `@vcov`: the other tests compare a record with `@vcov` for one pair only.

test_that("with three mediators each row of the record is that of its own block in `@vcov`", {
  d <- rcx_data(40)
  covariates <- list("C", c("C", "A"), "B")
  x <- suppressMessages(rcx(d, covariates))
  designs <- lapply(covariates, function(co) stats::model.matrix(stats::reformulate(c("X", co)), d))
  fits <- Map(function(co, j) stats::lm(stats::reformulate(c("X", co), paste0("M", j)), d), covariates, 1:3)
  at <- utils::combn(3L, 2L)
  pairs <- x@residual_cov$pairs
  expect_identical(pairs$m1, paste0("M", at[1L, ]))
  expect_identical(pairs$m2, paste0("M", at[2L, ]))
  for (i in seq_len(ncol(at))) {
    j <- at[1L, i]
    l <- at[2L, i]
    # the block is S (D_j'D_j)^-1 D_j'D_l (D_l'D_l)^-1, so S follows from its largest entry
    g <- solve(crossprod(designs[[j]]), crossprod(designs[[j]], designs[[l]])) %*% solve(crossprod(designs[[l]]))
    block <- x@vcov[paste0("m", j, "_", colnames(designs[[j]])), paste0("m", l, "_", colnames(designs[[l]]))]
    s <- block[which.max(abs(g))] / g[which.max(abs(g))]
    expect_equal(unname(block), unname(s * g))
    expect_equal(pairs$covariance[i], s)
    expect_equal(pairs$correlation[i], s / (stats::sigma(fits[[j]]) * stats::sigma(fits[[l]])))
    one <- stats::resid(fits[[j]])
    two <- stats::resid(fits[[l]])
    expect_equal(pairs$sample_correlation[i], sum(one * two) / sqrt(sum(one^2) * sum(two^2)))
  }
})
