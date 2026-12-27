#' medfit: Infrastructure for Mediation Model Fitting and Extraction
#'
#' @description
#' Provides S7-based infrastructure for fitting mediation models,
#' extracting path coefficients, and performing bootstrap inference.
#' Designed as a foundation package for probmed, RMediation, and missingmed.
#'
#' @details
#' Key functions:
#' \itemize{
#'   \item \code{\link{med}}, \code{\link{quick}}: Fit and extract in one step
#'   \item \code{\link{fit_mediation}}: Fit mediation models
#'   \item \code{\link{fit_sem}}, \code{\link{sem_control}}: Fit model syntax with
#'     the sem engine and set its optimizer
#'   \item \code{\link{extract_mediation}}: Extract from fitted models
#'   \item \code{\link{bootstrap_mediation}}: Bootstrap inference
#'   \item \code{\link{nie}}, \code{\link{nde}}, \code{\link{te}},
#'     \code{\link{pm}}, \code{\link{decompose}}: Effects
#'   \item \code{\link{joint_effects}}: Joint effects at a parameter vector
#'   \item \code{\link{mediator_reference_mean}}: Mean of the mediator at no
#'     treatment, as weights on the estimates
#'   \item \code{\link{paths}}: Path coefficients
#'   \item \code{\link{mbco_sem}}, \code{\link{compare_lr}}: The MBCO
#'     likelihood-ratio test of an indirect effect; the product-null LR compared
#'     with lavaan or OpenMx
#'   \item \code{\link{twolevel_statistic}}: Bootstrap callback for two-level
#'     fits (experimental)
#'   \item \code{\link{twolevel_equal_indirect}}: Likelihood-ratio test that
#'     the within and between indirect effects are equal, for a two-level
#'     fit from the sem engine (experimental)
#' }
#'
#' Key classes:
#' \itemize{
#'   \item \code{\link{MediationData}}: Simple mediation
#'   \item \code{\link{InteractionMediationData}}: Simple mediation with a
#'     treatment-by-mediator interaction (four-way decomposition)
#'   \item \code{\link{SerialMediationData}}: Serial chain of mediators
#'   \item \code{\link{ParallelMediationData}}: Parallel mediators
#'   \item \code{\link{JointMediationData}}: Joint natural effects of several
#'     mediators with treatment-by-mediator products
#'   \item \code{\link{ClusterMediationData}}: Treatment assigned to clusters
#'     (2-1-1)
#'   \item \code{\link{TwoLevelMediationData}},
#'     \code{\link{TwoLevelParallelMediationData}}: Two-level \code{lavaan}
#'     or sem engine fits (1-1-1), one or several parallel mediators
#'     (experimental)
#'   \item \code{\link{SEMFit}}: A sem engine fit
#'   \item \code{\link{BootstrapResult}}: Bootstrap results
#'   \item \code{\link{SensitivityPlotData}}: The data of a sensitivity plot (experimental)
#' }
#'
#' @keywords internal
"_PACKAGE"

## usethis namespace: start
#' @importFrom lifecycle deprecated
## usethis namespace: end
NULL
