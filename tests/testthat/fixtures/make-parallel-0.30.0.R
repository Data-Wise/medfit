# Writes parallel-0.30.0.rds: objects without the `residual_cov` property, saved by an installed medfit 0.30.0.
# Run from the package root, with that version in a scratch library:
#   git archive v0.30.0 | tar -x -C <src> && R CMD INSTALL -l <lib> <src>
#   Rscript tests/testthat/fixtures/make-parallel-0.30.0.R <lib>
library(medfit, lib.loc = commandArgs(TRUE)[1L])
stopifnot(utils::packageVersion("medfit", lib.loc = commandArgs(TRUE)[1L]) == "0.30.0")

set.seed(1)
u <- rnorm(30)
d <- data.frame(X = rep(0:1, 15))
d$M1 <- 0.5 * d$X + u + rnorm(30)
d$M2 <- 0.4 * d$X + u + rnorm(30)
d$Y <- 0.2 * d$X + 0.3 * d$M1 + 0.3 * d$M2 + rnorm(30)

extract <- function(fy) {
  extract_mediation(lm(M1 ~ X, d), model_y = lm(fy, d), treatment = "X", mediator = c("M1", "M2"),
                    mediator_models = list(lm(M2 ~ X, d)))
}
saveRDS(list(data = d, parallel = extract(Y ~ X + M1 + M2), joint = extract(Y ~ X * M1 + M2)),
        "tests/testthat/fixtures/parallel-0.30.0.rds", version = 3)
