# #673: a factor-valued cluster column keeps unused levels; a cluster removed by listwise deletion must not be
# counted by glance() (n_clusters, cluster_size_min), extraction or the cluster-robust label.

test_that("glance() counts only observed clusters when a factor cluster is deleted whole (#673)", {
  d <- tl_data_balanced()
  d$cluster <- factor(d$cluster)
  d$X[d$cluster == levels(d$cluster)[1]] <- NA  # one whole cluster (6 rows) removed by listwise deletion
  fit <- suppressMessages(fit_sem(tl_lavaan_model, d, cluster = "cluster"))

  # Oracle: the same data with a character cluster column has no unused levels to count.
  dc <- d
  dc$cluster <- as.character(dc$cluster)
  ref <- suppressMessages(fit_sem(tl_lavaan_model, dc, cluster = "cluster"))
  g <- glance(fit)
  gr <- glance(ref)

  expect_equal(g$n_clusters, 39L)
  expect_equal(g$cluster_size_min, 6L)
  expect_equal(g$cluster_size_max, 6L)
  expect_equal(g$n_clusters, gr$n_clusters)
  expect_equal(g$cluster_size_min, gr$cluster_size_min)
  expect_equal(.sem_n_clusters(fit), 39L)
  expect_equal(unname(coef(fit)), unname(coef(ref)), tolerance = 1e-8)
})
