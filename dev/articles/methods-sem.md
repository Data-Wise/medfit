# Methods and Formulas: the sem engine

This article holds the formulas of medfit’s own maximum-likelihood SEM
engine
([`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md),
`fit_mediation(engine = "sem")`). The notation, the effect formulas of
each model class, the delta method and the bootstrap are in [Methods and
Formulas](https://data-wise.github.io/medfit/dev/articles/methods.md);
this page covers what the sem engine adds.

> **At a glance**
>
> **Use this when:** you need the likelihood, the standard errors, the
> constraints or the tests behind a fit from the sem engine.  
> **You get:** the discrepancy function, bounded FIML, the mean
> structure, products, standard errors, the ML-family estimators (MLR,
> MLF, MLM, MLMV, MLMVS), constraints, starts, MBCO,
> [`anova()`](https://rdrr.io/r/stats/anova.html) and the two-level
> model.  
> **Reading time:** 30 min

> **On this page**
>
> 1.  [Bounded FIML](#bounded-fiml)
> 2.  [Discrepancy](#discrepancy)
> 3.  [Standard errors](#standard-errors)
> 4.  [Constraints](#constraints)
> 5.  [Testing the indirect effect:
>     MBCO](#testing-the-indirect-effect-mbco)
> 6.  [Comparing nested fits](#comparing-nested-fits-anova)
> 7.  [Two-level model](#twolevel-sem)

[`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
and `fit_mediation(engine = "sem")` fit a model written in medfit model
syntax
([`?"medfit-syntax"`](https://data-wise.github.io/medfit/dev/reference/medfit-syntax.md))
by maximum likelihood to raw data. By default, rows with missing values
in the model variables are dropped once (listwise deletion) and counted.
The separate bounded FIML opt-in uses the observed components instead;
the complete-data formulas below describe the listwise path unless
stated otherwise.

## Bounded FIML

The separate `missing = "fiml"` route supports only Gaussian random-X
simple mediation with three continuous numeric observed variables (or
the variants with one or two covariates and a free joint exogenous
covariance, or with two parallel mediators, alone or with one or two
such covariates, or with two serial mediators in the saturated graph or
the pure chain, with up to two covariates), independent disturbances
(the parallel form also allows a free mediator residual covariance),
free intercepts and a free or exactly zero direct path. It assumes
ignorable missingness under that model; choosing FIML does not validate
MAR or protect against nonignorable missingness. See the [sem engine
guide](https://data-wise.github.io/medfit/dev/articles/sem-guide.html#bounded-fiml)
for settings and API limits.

For retained row \\i\\, let \\O_i\\ select its observed components, with
implied mean \\\mu\_{O_i}(\theta)\\ and covariance \\\Sigma\_{O_i
O_i}(\theta)\\. The minimized total negative log likelihood includes the
full Gaussian constants:

\\ -\ell(\theta) = \frac{1}{2}\sum\_{i:\|O_i\|\>0}
\left\[\|O_i\|\log(2\pi) + \log\|\Sigma\_{O_i O_i}(\theta)\| +
(y\_{i,O_i}-\mu\_{O_i})^\top\Sigma\_{O_i
O_i}^{-1}(y\_{i,O_i}-\mu\_{O_i})\right\]. \\

Rows are grouped by observation pattern; Cholesky solves use the implied
principal covariance, not an inverse of each pattern’s sample
covariance. Singleton patterns therefore need no invertible sample
covariance. Only rows with no observed model variable are dropped. No
complete-case initialization is required, although missingness patterns
can still leave a model unidentified.
[`nobs()`](https://rdrr.io/r/stats/nobs.html) is the retained row count,
including singleton and incomplete rows.

The full observed Hessian of this total objective gives the model
covariance. Standardized internal coordinates are transported back with
the full affine Jacobian, including mean/intercept terms. Both SLSQP and
nlminb must supply accepted stationary candidates with agreeing
likelihoods; local rank and positive, adequately conditioned information
are also required. These checks are local numerical evidence, not global
optimization or sampling-coverage proofs.

[`logLik()`](https://rdrr.io/r/stats/logLik.html) returns the raw total
likelihood. Its `df` attribute is the free parameter count (for three
variables nine, or eight with the direct path fixed at zero; more with
covariates or two mediators); AIC and BIC use that count and retained N.
The complete-data discrepancy and model-test df are unavailable. No
missing-data saturated reference fit, chi-square or fit indices are
synthesized. At the NIE origin, a zero first derivative does not supply
regular normal inference; NIE inferential fields are unavailable.

### Saturated serial mediators

For \\X \to M_1 \to M_2 \to Y\\ with both shortcuts, the equations are
\\M_1 = i_1 + aX + e_1\\, \\M_2 = i_2 + d_1 M_1 + a_2 X + e_2\\ and \\Y
= i_3 + b M_2 + b_1 M_1 + c' X + e_3\\, with independent disturbances
and a free joint distribution of \\X\\. With \\c'\\ free this has 14
parameters, as many as the unrestricted multivariate normal has moments,
so the maximum likelihood estimate is a one-to-one reparameterization of
the unrestricted estimate (df 0); fixing \\c'\\ at zero is one
restriction. The chain effect is \\a d_1 b\\, the total indirect effect
is \\a d_1 b + a_2 b + a b_1\\ and the total effect adds \\c'\\. With
\\\hat\Sigma\\ the fitted covariance of \\(a, a_2, d_1, b_1, b, c')\\
taken from the full observed information, the delta gradients are \\(d_1
b, 0, ab, 0, a d_1, 0)\\ for the chain effect and \\(d_1 b + b_1,\\ b,\\
a b,\\ a,\\ a d_1 + a_2,\\ 0)\\ for the total indirect effect (the total
effect adds 1 for \\c'\\). With complete data \\\hat\Sigma\\ is block
diagonal across the three equations; with incomplete data the
cross-equation blocks are not zero, so the standard error of the chain
effect then involves \\\mathrm{Cov}(a, d_1)\\, \\\mathrm{Cov}(a, b)\\
and \\\mathrm{Cov}(d_1, b)\\. The chain gradient is zero exactly when at
least two of \\a\\, \\d_1\\, \\b\\ are zero, and the total-indirect
gradient is zero exactly when \\a = a_2 = b = b_1 = 0\\ (\\d_1\\ free);
only then is the corresponding standard error withheld.

### Pure-chain serial mediators

The pure chain drops both shortcuts: \\M_1 = i_1 + aX + e_1\\, \\M_2 =
i_2 + d_1 M_1 + e_2\\ and \\Y = i_3 + b M_2 + c' X + e_3\\, with
independent disturbances and a free joint distribution of \\X\\. With
\\c'\\ free it has 12 parameters against 14 moments (2 degrees of
freedom; 11 parameters and 3 degrees of freedom with \\c'\\ fixed at
zero), so unlike the saturated graph its likelihood is a restriction
that the data can reject: the likelihood-ratio statistic
\\2(\ell\_{\mathrm{sat}} - \ell\_{\mathrm{chain}})\\ against the
saturated serial fit has 2 (3) degrees of freedom. The only indirect
effect is \\a d_1 b\\, so the total indirect effect equals the chain
effect, and the total effect adds \\c'\\. The covariance block is that
of \\(a, d_1, b, c')\\; its gradients are \\(d_1 b,\\ a b,\\ a d_1,\\
0)\\ for both indirect effects and \\(d_1 b,\\ a b,\\ a d_1,\\ 1)\\ for
the total effect. With complete data the three factors of \\a d_1 b\\
sit in three different equations and are uncorrelated, while \\b\\ and
\\c'\\ share the outcome equation; with incomplete data the
cross-equation blocks are not zero. Both indirect rows have a zero
gradient exactly when at least two of \\a\\, \\d_1\\, \\b\\ are zero,
and only then are their standard errors withheld together.

### Development source-fit intervals

This route is implemented but withheld:
`bootstrap_mediation(source_fit = ...)` raises
`medfit_error_fiml_inference_unavailable` until statistical admission.
The definition below is the design that admission would test.

The explicit
`bootstrap_mediation(source_fit = ..., effect = ..., method = ...)`
route uses only an accepted bounded FIML source fit. It evaluates
scalar, unstandardized NIE, NDE or total effect with the direct path
free or fixed at zero. The point estimate is the original fitted effect.
Both methods use type-7 empirical quantiles at the requested equal-tail
probabilities.

For `method = "nonparametric"`, draw N entire retained records with
replacement, preserving each record’s observed mask and multiplicity.
Every replicate rebuilds its means, scales and patterns and refits the
identical model with the source’s accepted numerical protocol. It never
substitutes complete cases or replacement successes for unresolved
replicates.

For `method = "parametric"`, let \\\hat\theta\\ contain each canonical
free parameter once in original coordinates and let \\V\\ be its full
matched observed/model covariance. Draw \\\theta^\* = \hat\theta + A
z\\, with \\z \sim N(0,I)\\ and \\AA^\top=V\\, then evaluate the effect
without refitting. Fixed zeros are excluded from the draw and remain
exact; extracted aliases are not additional parameters. This is a
**Gaussian parameter-draw percentile interval**, not a synthetic-data
bootstrap. Negative nuisance-variance coordinates are not screened or
truncated before the polynomial effect is evaluated.

The factor is the symmetric correlation-root convention: with marginal
scale matrix \\D\\, set \\C=D^{-1}VD^{-1}\\ and \\A=DC^{1/2}\\. Names
must match the canonical parameter set exactly, all entries must be
finite and marginal variances positive. Let \\q\\ be the number of free
parameters and \\\epsilon\\ machine precision. Symmetry error must be at
most \\100\epsilon q\max(1,\max\_{j,k}\|C\_{j,k}\|)\\ before
symmetrization. Eigenvalues below \\-100\epsilon
q\max(1,\max_j\|\lambda_j\|)\\ are refused; remaining negative
eigenvalues are clipped to zero. Thus only roundoff errors are repaired,
while material asymmetry or indefiniteness is refused. The diagnostics
retain scales, eigenvalues, tolerance and any repair.

Both methods target the distribution **conditional on retained nonempty
records**. Their intended assumptions include IID jointly Gaussian
records, ignorable MAR, distinct missingness and model parameters,
positivity and identified information. The retention normalization must
be independent of model parameters; independently empty MCAR records
suffice. Dropping arbitrary value-dependent all-empty records or using
these intervals under MNAR is outside this contract. A successful fit or
these numerical examples do not verify those assumptions.

Any required invalid, failed or nonfinite replicate withholds the whole
interval. Interruption returns incomplete metadata, retains completed
work and marks the current unavailable and later unattempted IDs. The
length-`n_boot` distribution retains `NA` for unresolved IDs; no print,
summary, tidy or changed-level
[`confint()`](https://rdrr.io/r/stats/confint.html) accessor produces a
survivor interval or survivor SD. An all-success distribution SD is
descriptive, not a robust SE. Versioned `@inference` metadata records
every requested ID, its rows or draw ID, reasons, source/RNG provenance
and collected, retained and unresolved counts. These methods were added
in 0.17.0 and are withheld. Statistical admission and interval-coverage
calibration remain deferred.

## Model form

The model is written in RAM form. With \\A\\ the matrix of directed
paths, \\S\_{\text{ram}}\\ the matrix of variances and covariances, and
\\F\\ the selection matrix that picks the observed variables, the
implied covariance of the observed variables is

\\ \Sigma(\theta) = F (I - A)^{-1} S\_{\text{ram}} (I - A)^{-\top}
F^\top . \\

## Discrepancy

With \\S\\ the sample covariance with divisor \\n\\ and \\p\\ the number
of observed variables, the engine minimizes

\\ F\_{ML}(\theta) = \log \|\Sigma(\theta)\| + \operatorname{tr}\left(S
\Sigma(\theta)^{-1}\right) - \log \|S\| - p , \\

which is twice lavaan’s `fmin`. With the means free, \\-2 \log L = n
\left(F\_{ML} + \log \|S\| + p + p \log 2\pi\right)\\, and
[`logLik()`](https://rdrr.io/r/stats/logLik.html) reports this value.
The gradient is analytic. A parameter vector whose implied covariance is
not positive definite gets a large finite value and a zero gradient, so
the optimizer can step back from it.

## Mean structure

The mean structure (on by default since 0.15.0) adds the vector \\m\\ of
intercepts to the RAM form, and the implied means are

\\ \mu(\theta) = F (I - A)^{-1} m , \\

with a latent variable’s entry of \\m\\ fixed at 0. With \\\bar x\\ the
sample mean (weighted when weights are used) and \\\Sigma\\ as above,
the discrepancy gains the term

\\ F\_{ML}(\theta) = \log \|\Sigma\| + \operatorname{tr}\left(S
\Sigma^{-1}\right) - \log \|S\| - p + (\bar x - \mu)^\top \Sigma^{-1}
(\bar x - \mu) . \\

Under normality the information has no cross term between the mean and
covariance parts: it is the sum \\I\_{kl} = n\\ \partial_k \mu^\top
\Sigma^{-1} \partial_l \mu + (n/2)\operatorname{tr}\left(\Sigma^{-1}
\partial_k \Sigma\\ \Sigma^{-1} \partial_l \Sigma\right)\\, and the
casewise scores of the sandwich gain the mean part \\w_i\\ \partial_k
\mu^\top \Sigma^{-1} (x_i - \mu)\\, with \\d_i = x_i - \mu(\theta)\\ in
the covariance part. The degrees of freedom count \\p(p+1)/2 + p\\
moments, so a fixed intercept (`y ~ 0*1`) is a restriction that costs
one.

A fit without any intercept statement is the same model with every
observed intercept free: its discrepancy, estimates and standard errors
are those of the covariance-only fit, and
[`anova()`](https://rdrr.io/r/stats/anova.html) treats it that way.

**Conditioning.** The path entries of a variable with a free intercept
change that intercept by the mean times the path, so in the raw
parameters the information is nearly singular when the mean is large
relative to the standard deviation. The gate, the information and its
inverse are computed in centered coordinates \\\tilde m_v = m_v - (\bar
x_v - \sum_c A\_{v,c} \bar x_c)\\ (an affine map \\\theta = T(\phi +
c_0)\\, with the Hessian taken directly in \\\phi\\), and the covariance
is mapped back as \\V = T V\_\phi T^\top\\.

When no constraint, bound or starting value touches an intercept, the
whole fit runs on mean-centered data and the solution is mapped back.

## Fixed exogenous moments

With `fixed_x`, the selected exogenous variables \\x_f\\ keep their mean
\\\bar x_f\\, variance and covariances at the sample values (divisor
\\n\\, weighted when weights are used), so those entries of \\\Sigma\\
and \\\mu\\ are constants, not parameters. They leave the parameter
count and the moment count together, so the degrees of freedom and the
chi-square do not change, and the estimates and standard errors of the
remaining parameters equal the free fit’s: the expected information has
no cross block between the fixed moments and the rest at the solution.
The log likelihood is conditional on \\x_f\\, the joint value minus the
marginal normal term of the fixed block,

\\ \log L\_{\mid x_f} = \log L - \left\[ -\frac{n}{2} \left( \log
\|S\_{ff}\| + k + k \log 2\pi \right) \right\] , \\

with \\S\_{ff}\\ the sample covariance (divisor \\n\\) of the \\k\\
fixed variables; this is lavaan’s `fixed.x = TRUE` value. Without a mean
structure, the likelihood counts one saturated mean for each of the
\\p - k\\ variables that are not fixed. Because \\\log L\_{\mid x_f}\\
conditions on different variables for different fixed sets, fits compare
only when their fixed sets and data agree.

Since 0.15.0 an unset `fixed_x` fixes the exogenous observed variables
and an unset `meanstructure` fits the mean structure, so the default
likelihood is \\\log L\_{\mid x_f}\\ with the unfixed observed means
free; `fixed_x = FALSE` restores the joint likelihood. The AIC and BIC
count those free means, as lavaan does with `meanstructure = TRUE`.

## Products and observed information

A product term `x:m` is a data-level transformation, not a quantity
inside the likelihood. The engine builds \\p_i = x_i m_i\\ for every row
kept after listwise deletion, names it \\m{:}x\\ (the two names sorted
in the C locale, so `x:m` and `m:x` are one term), and treats it as one
more observed exogenous variable: a free variance, free covariances with
the other exogenous variables, and a free mean. The RAM, the discrepancy
and the mean structure are unchanged, which is how lavaan reads `x:m`.

In a recursive model with no residual covariance between outcomes, with
every coefficient free and used once, the maximum-likelihood estimate of
each equation’s coefficients is the least-squares estimate of that
equation, so the four-way parts ([in Methods and
Formulas](https://data-wise.github.io/medfit/dev/articles/methods.html#treatmentmediator-interaction-the-four-way-decomposition))
computed from a sem engine fit equal the `lm`/`glm` route; outside that
class the equality can fail (a residual covariance gives a generalized
least squares estimator, a shared or fixed coefficient changes it),
which is why a product model outside the class is refused.

The product is a function of \\m\\ but the model treats it as exogenous,
so a model with \\m \sim x\\ and \\y \sim x + m + x{:}m\\ implies
\\\operatorname{Cov}(e_m, p) = 0\\. In the data
\\\operatorname{Cov}(e_m, p) = E\[x e_m^2\]\\, about
\\E\[x\]\sigma_m^2\\ when \\e_m\\ is independent of \\x\\, so the
restriction is wrong unless \\x\\ is centered.

The coefficients stay equal to their equation-wise least-squares
estimates, but the global chi-square is not a chi-square: in a checked
example (\\n = 20000\\, \\x\\ normal with mean 2) it was 22113.7 on 1
degree of freedom, and 4.89 with \\x\\ centered. That is why
[`glance()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
reports chi-square, df and p-value as `NA` for a product with an
endogenous factor, and why
[`anova()`](https://rdrr.io/r/stats/anova.html) and
[`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
refuse.

Expected information is \\(n/2)\operatorname{tr}\left(\Sigma^{-1}
\partial_k \Sigma\\ \Sigma^{-1} \partial_l \Sigma\right)\\ at the
model-implied \\\Sigma\\, which carries the false restriction above, so
the standard errors built from it are wrong, and the sandwich built on
it is wrong too. Observed information is the numerical Jacobian of the
gradient of \\F\_{ML}\\ at the estimate, and with the sandwich
covariance the standard errors do not rest on the implied moments of the
product; `information = "expected"` is therefore refused for a product
with an endogenous factor. A product of two exogenous variables implies
no such restriction.

With the exogenous block free, the ordinary test is calibrated: 1000
replications at \\n = 500\\ rejected 0.055 and 0.056 at the nominal 0.05
for normal and centered-exponential factors. If the exogenous block is
restricted (a variance or covariance fixed, labeled, bounded, or left
out), the test is unavailable for the same reason, because a skewed or
product-valued variable breaks the normal-theory variance of its own
moments.

## Standard errors

The covariance of \\\hat\theta\\ is the inverse of the information for
the log likelihood. The default, observed information, is \\(n/2)\\
times the central-difference Jacobian of the analytic gradient of
\\F\_{ML}\\ (step \\\epsilon^{1/3} \max(\|x\|, 1)\\). Expected
information is \\(n/2)\\ \operatorname{tr}\left(\Sigma^{-1} \partial_k
\Sigma\\ \Sigma^{-1} \partial_l \Sigma\right)\\. A singular information
matrix gives an `NA` covariance and one warning. Finite, invertible
information that is not positive definite, or a covariance with a
negative variance, raises an explicit covariance diagnostic rather than
supplying standard errors. Only these diagnostics retain an accepted
likelihood as described in the [outcome-ledger
guide](https://data-wise.github.io/medfit/dev/articles/guide-troubleshooting.html#errors-that-carry-evidence);
other covariance errors propagate unchanged. Defined parameters (`:=`)
get delta-method standard errors, \\\sqrt{g^\top V g}\\, with the
gradient \\g\\ taken by central differences over the labels.

## Sampling weights and the sandwich

With case weights \\w_i\\ rescaled to sum to \\n\\, the fit minimizes
\\F\_{ML}\\ on the weighted mean and the weighted covariance (divisor
\\n\\). The robust covariance of \\\hat\theta\\ is \\A^{-1} B A^{-1}\\,
with \\A\\ the information above and \\B = \sum_i s_i s_i^\top\\ the
cross product of the casewise scores

\\ s\_{i,k} = w_i \\ \frac{1}{2} \operatorname{tr}\left(\Sigma^{-1} (d_i
d_i^\top - \Sigma) \Sigma^{-1} \partial_k \Sigma\right), \qquad d_i =
x_i - \bar{x}\_w . \\

The means are free and do not involve \\\theta\\, so \\A\\ is block
diagonal and only the \\\theta\\ block of \\B\\ enters. Under
constraints, \\A\\ is the observed Lagrangian information or expected
Fisher information described below, and the same projection applies, \\Z
(Z^\top A Z)^{-1} Z^\top B Z (Z^\top A Z)^{-1} Z^\top\\. The estimator
is invariant to the scale of the weights and has no leverage correction
(HC0): it equals `sandwich::vcovHC(type = "HC0")` for each regression
equation and lavaan’s robust standard errors with `sampling.weights`,
and is narrower than the HC3 default of
`fit_mediation(engine = "glm", se_type = "sandwich")` by a factor that
shrinks like \\1/n\\. The weighted likelihood is a pseudo likelihood, so
[`logLik()`](https://rdrr.io/r/stats/logLik.html) is not defined for a
weighted fit.

## The MLR scaled chi-square

`estimator = "MLR"` keeps \\\hat\theta\\ and the sandwich covariance
above, and rescales the ML chi-square \\T = n \hat F\_{ML}\\ as lavaan
does with `test = "yuan.bentler.mplus"`:

\\ T\_{scaled} = T / \hat c, \qquad \hat c =
\frac{\operatorname{tr}(A_1^{-1} B_1) - \operatorname{tr}(E^{-1}
B_0)}{df}. \\

Here \\A_1\\ and \\B_1\\ are the expected information and the cross
product of the casewise scores of the saturated mean and covariance
model (per case, at the sample moments), \\E\\ is the model information
(observed or expected, as `information` asks) and \\B_0\\ the cross
product of the model’s casewise scores, so \\\operatorname{tr}(E^{-1}
B_0)\\ is the sum of the elementwise product of the model-based
covariance of \\\hat\theta\\ and \\B_0\\, projected on the active
constraints as every standard error is. Moments of fixed exogenous
variables are not saturated parameters; their rows and columns leave
\\A_1\\ and \\B_1\\. The Satorra-Bentler factor (`"MLM"`) uses the
sample fourth moments and is a different number; it is described in the
next section.
[`glance()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
reports \\\hat c\\ as `scaling_factor`, \\T\_{scaled}\\ as
`chisq_scaled` and its chi-square(\\df\\) p-value as `p_value_scaled`.

## MLF, MLM, MLMV and MLMVS

All four keep \\\hat\theta\\ and \\T = n \hat F\_{ML}\\ and change the
covariance of \\\hat\theta\\ (all four) and the reported statistic
(`"MLM"`, `"MLMV"`, `"MLMVS"`). Let \\g_i\\ be the moment vector of case
\\i\\, the means and the lower triangle of the centered cross products,

\\ g_i = \big(y_i,\\ \mathrm{vech}\\\[(y_i - \bar y)(y_i - \bar
y)^\top\]\big), \\

and \\\Delta\\ the Jacobian of the model’s means and covariances in the
free parameters. \\W\\ is the normal-theory weight at the estimates,
with \\D\\ the duplication matrix,

\\ W = \mathrm{diag}\big(\Sigma^{-1},\\ \tfrac12 D^\top (\Sigma^{-1}
\otimes \Sigma^{-1}) D\big), \\

so the expected information is \\n \Delta^\top W \Delta\\. \\\Gamma\\ is
the **sample** covariance of \\g_i\\ (divisor \\n\\); a normal-theory
\\\Gamma\\ would give a scaling factor of exactly 1, so the sample one
carries everything the data say about departures from normality. The
moments of a fixed exogenous variable are not parameters: their means
and mutual covariances leave \\W\\, \\\Delta\\ and \\\Gamma\\, and with
`fixed_x = TRUE` \\\Gamma\\ itself takes lavaan’s fixed-regressor form
(the casewise vector is \\g(y_i) - g(\hat y_i)\\, with \\\hat y_i\\ the
least-squares fit of the other variables on the fixed ones), not the
plain matrix with rows dropped.

**MLF.** The covariance is the inverse of the cross product of the
casewise model scores, \\\hat V = (\sum_i s_i s_i^\top)^{-1}\\ (the
first-order information, projected on the active constraints like every
other covariance). There is no scaled statistic.

**MLM.** The covariance is lavaan’s `robust.sem` one,

\\ \hat V = (\Delta^\top W \Delta)^{-1} \Delta^\top W \Gamma W \Delta
(\Delta^\top W \Delta)^{-1} / n, \\

with the expected information as the bread (under linear equality
constraints the bread is projected on the active constraints, as every
covariance is). With \\U = W - W \Delta (\Delta^\top W \Delta)^{-1}
\Delta^\top W\\ the Satorra-Bentler statistic is

\\ T\_{scaled} = T / \hat c, \qquad \hat c = \operatorname{tr}(U \Gamma)
/ df, \\

and
[`glance()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
reports \\\hat c\\ as `scaling_factor`, \\T\_{scaled}\\ as
`chisq_scaled` and its chi-square(\\df\\) p-value as `p_value_scaled`.

**MLMV.** The covariance is the one of MLM. The statistic is scaled and
shifted so that its first two moments match a chi-square(\\df\\)
variable:

\\ T\_{scaled} = a T + b, \qquad a =
\sqrt{\frac{df}{\operatorname{tr}\big((U\Gamma)^2\big)}}, \qquad b =
df - a \operatorname{tr}(U \Gamma), \\

referred to a chi-square(\\df\\) distribution.
[`glance()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
reports \\1/a\\ as `scaling_factor`, \\T\_{scaled}\\ as `chisq_scaled`
and \\b\\ as `shift_parameter`. With \\df = 1\\,
\\\operatorname{tr}((U\Gamma)^2) = \operatorname{tr}(U\Gamma)^2\\, so
\\b = 0\\ and the statistic equals that of MLM. The trace of
\\(U\Gamma)^2\\ is not the square of the trace in general; the
eigenvalues of \\U\Gamma\\ give both.

**MLMVS.** The covariance is the one of MLM. The statistic is the
mean-and-variance adjusted (Satterthwaite) one: with \\t_1 =
\operatorname{tr}(U\Gamma)\\ and \\t_2 =
\operatorname{tr}\big((U\Gamma)^2\big)\\, the sums of the eigenvalues
\\\lambda_k\\ of \\U\Gamma\\ and of their squares,

\\ df^\* = \frac{t_1^2}{t_2}, \qquad \hat c = \frac{t_1}{df^\*} =
\frac{t_2}{t_1}, \qquad T\_{scaled} = T / \hat c, \\

referred to a chi-square distribution with \\df^\*\\ degrees of freedom,
which is fractional in general, so \\p = \Pr(\chi^2\_{df^\*} \>
T\_{scaled})\\.
[`glance()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
reports \\\hat c\\ as `scaling_factor`, \\T\_{scaled}\\ as
`chisq_scaled`, \\df^\*\\ as `df_scaled` and \\p\\ as `p_value_scaled`;
there is no shift. The statistic has the first two moments of a
chi-square(\\df^\*\\) variable. With \\df = 1\\ there is one eigenvalue,
so \\df^\* = 1\\, \\\hat c = t_1\\ and the statistic equals that of MLM
and MLMV. With \\df = 0\\ there is nothing to scale: `df_scaled` is 0
and `scaling_factor` and `p_value_scaled` are `NA`, as in lavaan, and
`chisq_scaled` equals the plain chi-square, which is zero up to rounding
(1e-29 to 2.7e-13 in review runs) where lavaan reports exactly 0.

**A degenerate scaling.** The factor of MLM, MLMV and MLMVS is built
from \\t_1 = \operatorname{tr}(U\Gamma)\\ (and \\t_2\\). When \\\Gamma\\
has no variance in the directions \\U\\ keeps (for example the only
restriction is on the variance of a balanced binary predictor, whose
squared deviations are constant), \\t_1\\ is zero in exact arithmetic
and its computed value is roundoff of either sign. medfit then reports
`chisq_scaled`, `scaling_factor`, `p_value_scaled` (and
`shift_parameter`, `df_scaled`) as `NA`, with one
`medfit_warning_mlfamily_degenerate` warning that names the check that
fired: a trace that is not finite, \\t_1 \le
10^{-10}\operatorname{tr}(W\Gamma)\\, a \\t_2\\ that is not positive, or
an effective df \\t_1^2/t_2\\ outside its possible range. \\U\Gamma\\
has at most \\df\\ nonzero eigenvalues, all nonnegative, so \\t_1^2 \le
df\\t_2\\ (Cauchy-Schwarz) and \\t_2 \le t_1^2\\, i.e. \\1 \le t_1^2/t_2
\le df\\; the checks fire at \\t_1^2/t_2 \> df\\(1 + 10^{-8})\\ and at
\\t_1^2/t_2 \< 1 - 10^{-8}\\. The plain test, estimates and standard
errors are unchanged. Above the cutoff the roundoff in \\t_1\\ (about
\\10^{-16}\operatorname{tr}(W\Gamma)\\) still shows: the relative error
of the scaling factor and of the scaled statistic is about \\10^{-16}\\
divided by the ratio \\t_1/\operatorname{tr}(W\Gamma)\\ (\\10^{-6}\\ at
a ratio of \\10^{-10}\\, \\10^{-8}\\ at \\10^{-8}\\), and MLMV and MLMVS
are suppressed by the two df checks from \\10^{-10}\\ up to a ratio of
about \\10^{-8}\\ (every fit up to \\3\times10^{-9}\\ in the cases
measured, some to \\1.3\times10^{-8}\\, none from \\10^{-7}\\); MLM has
no \\t_2\\ and is reported with that error. Because the fourth moments
are formed from the raw data, the three scaled statistics also lose
accuracy when a variable’s mean is more than about \\10^{5}\\ times its
standard deviation (MLMV and MLMVS are suppressed from about
\\10^{4}\\); center such variables first.

### A partial fixed set

Let \\F\\ be the fixed exogenous variables and \\E\\ the free ones. The
engine fixes the means and variances of \\F\\ and the covariances among
\\F\\ at their sample values, as above, and also the covariance
\\\sigma\_{ef}\\ of each pair \\e \in E\\, \\f \in F\\ at its sample
value \\s\_{ef}\\, which is its maximum likelihood estimate. Those pairs
are estimated, not known, so the scaled statistic treats each as a
nuisance parameter \\\nu\_{ef}\\ appended to \\\theta\\. The Jacobian
gains one column \\\Delta\_\nu = \partial (\mu, \mathrm{vech}\\\Sigma) /
\partial \nu\_{ef}\\ (not a unit vector: the covariance passes through
every descendant of \\e\\), computed on a copy of the model in which the
entry is a free parameter. The model-based covariance is that of the
augmented parameter vector \\(\theta, \nu)\\, so for the MLM family \\U
= W - W \Delta^\* (\Delta^{\*\top} W \Delta^\*)^{-1} \Delta^{\*\top} W\\
uses \\\Delta^\* = \[\Delta, \Delta\_\nu\]\\, and for MLR the trace
\\\operatorname{tr}(E^{-1} B_0)\\ is the sum of the elementwise product
of the augmented model-based covariance and the augmented \\B_0\\.
\\W\\, \\\Gamma\\, the kept moments, \\df\\ and the saturated trace
\\\operatorname{tr}(A_1^{-1} B_1)\\ do not change. This equals lavaan’s
recast model (each \\e\\ regressed on \\F\\, with `fixed.x = TRUE`). It
holds for observed variables with a recursive structure, and only if the
nuisance values are stationary for the augmented likelihood (gradient at
most `1e-6`, a check run on every fit; no real model tripped it). A
fixed or tied mean of \\e\\ is outside the shape shown (the engine
restricts the marginal mean of \\e\\, a restriction checked against the
recast model on a few cases only), as are a latent variable and a
nonrecursive path; there the MLM family refuses and MLR reports `NA`. A
covariance of \\e\\ and \\f\\ that the model fixes at 0 (a statement on
\\e\\ with `~~`) is a restriction, a kept moment counted in \\df\\ and
in the traces, as in lavaan.

## Constraints

Equality and inequality constraints that are linear in the labels become
rows \\a^\top\theta + b\\, normalized to unit length, with constant
Jacobians for the optimizer (SLSQP through nloptr). A nonlinear equality
(`cp == a*b`) is a row whose value is \\\text{lhs} - \text{rhs}\\ and
whose Jacobian is a central difference, both recomputed at every point;
a nonlinear inequality is the same row with the sign chosen so that it
reads \\c(\theta) \le 0\\.

### Nonzero-product branches

For one equality \\c a b = q\\, with finite nonzero constants and finite
nonzero \\q/c\\, two distinct free scalar labels after definition
expansion, and no other constraint row involving either factor, the
engine searches \\a\>0\\ and \\a\<0\\ independently. On either branch
\\b=q/(ca)\\, so its sign is fixed too. Bounds may exclude a branch, but
numerical failure cannot prove it empty. At least one branch must be
accepted and every required branch accepted or validly excluded before a
fit is returned. Multiple product equalities, repeated factors and
coupled constraints retain local search. Sign coverage is not a proof of
a global optimum within a branch.

For this supported row, the solver uses the equivalent residual
\\ab-q/c\\ and its corresponding Jacobian and Hessian. The original raw
residual retained for diagnosis is \\r=c\hat a\hat b-q\\. If a matching
reference fit without the tested restriction already supplies estimates
\\\theta_0\\ and covariance \\V_0\\, its optional diagnostic scale is

\\ g_0 = \left.\nabla\_\theta(cab-q)\right\|\_{\theta_0},\qquad
\operatorname{SE}\_{\mathrm{ref}}=\sqrt{g_0^\top V_0g_0},\qquad
z\_{\mathrm{res}}=r/\operatorname{SE}\_{\mathrm{ref}}. \\

In the factor coordinates, \\g_0=(c b_0,c a_0)^\top\\, with zeros for
other parameters. Both gradient and covariance come from that reference,
on the same rows, weights, coordinates and likelihood settings; the
projected constrained covariance is not used. No automatic refit or
covariance calculation is made. The ordinary optimizer reference has no
covariance, so these scaled diagnostics are `NA` with reason
`reference_covariance_unavailable`. They do not affect acceptance,
selection or inference. The separately versioned internal coverage
record and unchanged status/count meanings are described in [Computation
and
algorithms](https://data-wise.github.io/medfit/dev/articles/computation-algorithms.html#a-nonzero-product-has-two-sign-branches).

### Curvature and acceptance

A nonlinear row can bend away from its tangent plane, so the acceptance
test uses the Hessian of the Lagrangian, \\H + \sum_i \lambda_i \nabla^2
c_i\\ over the active nonlinear rows (the multipliers from \\\nabla F +
\sum_i \lambda_i \nabla c_i = 0\\), in the reduced Hessian; the
objective’s Hessian alone can call a saddle of the restricted problem a
minimum.

A model with a nonlinear constraint can have several local optima, so
all `n_starts` starts are tried and the best accepted one is kept. SLSQP
stops along a flat constraint tangent, up to about \\3\times10^{-5}\\
from the optimum, so an accepted fit with an active nonlinear row takes
full Newton steps on the KKT system of the active set (using the same
Lagrangian Hessian); the polished point replaces the solution only when
the acceptance test accepts it again and the discrepancy does not rise.

A roundoff-limited stop (NLopt status \\-4\\) can leave the point short
of a nonlinear row along a flat direction. The same Newton steps then
restore it onto the row with a wider reach (up to one natural unit), and
the acceptance test decides on the restored point. The objective may
rise on the way, by about the multiplier times the violation, so the
rise is capped. With \\M\\ the Jacobian of the active rows on the free
coordinates and \\c\\ their values at the stalled point \\x_s\\ (solver
natural units), the minimum-norm step back onto the linearized rows is
\\\delta = -M^{+}c\\ (\\M^{+}\\ the pseudo-inverse, singular values
below \\10^{-8}\\ of the largest dropped), and the first-order cost of
restoring feasibility in the quadratic model is

\\ A = \left\|g^\top \delta\right\| + \tfrac12\left\|\delta^\top
H_L\\\delta\right\|, \qquad F(x\_{\text{restored}}) - F(x_s) \\\le\\
k\\A + 10^{-8}, \quad k = 4, \\

with \\g\\ the gradient and \\H_L\\ the Lagrangian Hessian at \\x_s\\.
With least-squares multipliers \\\lambda = -(M^{+})^\top g\\ one has
\\\lambda^\top c = g^\top\delta\\, so \\A\\ is the multipliers times the
violation without computing them (none exist at a rejected stall). The
Newton step solves the quadratic problem \\\min_d\\ g^\top d + \tfrac12
d^\top H_L d\\ subject to \\Md = -c\\, and \\\delta\\ is feasible for
it, so a legitimate restoration cannot cost more than \\A\\ to second
order; the factor \\k\\ pays for the cubic terms, the curvature of the
rows and the later iterations. \\A\\ does not change when a row is
rescaled or duplicated, and a coordinate held at a bound is not in
\\M\\. When there is nothing to restore onto (no active row), \\M\\ has
rank zero or an input is not finite, \\A\\ is undefined and the
restoration is refused. On the fixtures that restore, the ratio of the
observed rise to \\A\\ lies between \\0.995\\ and \\0.9998\\. The cap
does not catch a stall that already sits in an inferior basin: restoring
from there costs only a small, explained rise, and that case belongs to
the best-of-starts and dominance checks of the Starts section.

A product of labels set to zero (\\ab = 0\\, \\b_1 b_2 b_3 = 0\\) is not
solved this way, because its Jacobian vanishes at the solution: it holds
exactly when one factor is zero, so the model is refitted once per
factor from the default start and the smallest discrepancy is kept. At
the solution the active constraints and active bounds, including the
optimizer’s effective variance floors, define a null-space basis \\Z\\
of the feasible directions. For observed information, set

\\ A_L = \frac{n}{2}\left(\nabla^2 F\_{ML} + \sum\_{i\\ \mathrm{active}}
\lambda_i\nabla^2 c_i\right), \qquad \nabla F\_{ML} + \sum\_{i\\
\mathrm{active}}\lambda_i\nabla c_i = 0. \\

The covariance is

\\ V = Z \left(Z^\top A_L Z\right)^{-1} Z^\top . \\

This includes nonlinear constraint curvature, as the Hessian of a
likelihood parameterized directly on the constraint surface does.
Expected-information covariance uses the expected Fisher information in
place of \\A_L\\, without the observed constraint-curvature term.
Sandwich covariance uses the corresponding bread and the casewise-score
meat above. The calculation and projection respect the
centered-coordinate map when a mean structure is fitted.

A parameter pinned by a constraint or active bound has exactly zero
variance, and `a == b` returns the standard error of the model with `a`
and `b` collapsed to one label. An inactive inequality imposes no
covariance restriction. Pinned coordinates have exact zero rows and
columns. If all coordinates are pinned, the full named covariance matrix
is zero. If the information within a nonempty tangent space is singular,
the engine emits one warning and returns a full named `NA` covariance
matrix; this differs from a zero-dimensional tangent space and from the
typed post-fit diagnostics described in [Computation
algorithms](https://data-wise.github.io/medfit/dev/articles/computation-algorithms.html#constraints-acceptance-and-starts).

At an active inequality or bound, this covariance is a local tangent
approximation. It is not the full boundary sampling distribution, which
can have a point mass, and does not establish ordinary Wald or
likelihood-ratio calibration there.

Redundant rows are handled in two layers. Equality rows that are
linearly dependent (a duplicate, `a == b` with `b == a`) are reduced to
an independent subset before the solve, because a rank-deficient
Jacobian stops SLSQP although the constraints are consistent; the
dropped rows are still checked by the acceptance gate, so contradictory
equalities (`a == 1` with `a == 2`) are reported. This is the standard
remedy: the linear independence constraint qualification (LICQ) fails
when an active constraint is redundant, and solver presolve routines
remove duplicate and dependent rows for that reason.

An inequality whose row lies in the span of the equality rows has a
constant value on the equality set. When that value satisfies it
(`a == b` with `a - b < 0`, or `a + b == 0.8` with `a + b > 0.8`) the
inequality is active at every feasible point and would reproduce the
same degeneracy, so it is dropped from the solver’s rows too, and the
acceptance gate still checks it.

Such a row is detected when its gradient is within \\10^{-12}\\ of the
span of the independent equality rows (rows have unit length), a
distance that only rows dependent to rounding error meet; a row that is
merely close to the span, such as `a - b + 1e-9*cp > 1e-7` with
`a == b`, stays with the solver, because near-dependence does not show
that the set is infeasible.

An implied inequality that the equality rows violate (`a + b == 0.8`
with `a + b < 0.5`) is kept, and the acceptance gate reports the
violated row. The multiplier sign check skips a fit whose active
constraints are linearly dependent, which includes a dropped row, since
that row has no meaningful multiplier. The estimates equal those of the
model with the redundant inequality deleted. An inequality that is
inactive on the equality set (`a + b == 0.8` with `a + b < 0.9`), and
parallel inequalities with no equality (`a + b < 0.2` with
`2*a + 2*b < 0.4`), are not affected.

## Acceptance

A solution is accepted only if the optimizer status is a success code,
every constraint holds to \\10^{-6}\\ in the solver’s natural units, and
the Newton decrement \\\sqrt{g_r^\top H_r^{-1} g_r}\\ on the reduced
gradient and Hessian of the active-constraint null space is at most
\\10^{-3}\\, with a positive definite reduced Hessian. The decrement is
scale free, so rescaling the data does not change the verdict.

The sign of each active inequality’s or bound’s multiplier is checked: a
wrong sign means the point may not be a local minimum.

A wrong-signed active bound rejects the solution, the same verdict the
fit without constraints gives (the gradient at an active bound points
into the interior), whether or not the model also has constraint lines:
each bound is judged by its own statistic \\\|g_k\| / \sqrt{H\_{kk}}\\
against \\10^{-3}\\, which needs only the Hessian diagonal, so an
indefinite Hessian cannot hide it. A wrong-signed active inequality
constraint only warns. The check asks whether non-negative multipliers
on the active inequalities and bounds (free-sign ones on the equalities)
reproduce the gradient, using non-negative least squares, so linearly
dependent active rows (an equality with a parallel inequality) get a
verdict like any others.

## Starts

The first start is moment based. If it is not accepted, up to
`n_starts - 1` retries use perturbed starts drawn under a fixed seed
derived from the model, restoring the caller’s random number state
afterward, so a fit is reproducible and never changes a simulation
around it. With 3 or more starts the last attempt is the model’s own
moment-based start instead of a perturbation, so a supplied start in a
bad basin, which makes every perturbation bad too, does not end the fit.
When no start is accepted the error names the best attempt’s status and
stationarity, and for an infeasible constraint set, the violated
constraint.

``` r
fit <- fit_sem(
  "mediator1 ~ a*treatment + covariate1
   outcome ~ b*mediator1 + treatment + covariate1
   ab := a*b",
  data = mediation_demo
)
fit@defined
```

      name expr       est         se
    1   ab  a*b 0.3331241 0.06436069

## Testing the indirect effect: MBCO

`mbco_sem(object, a, b)` tests \\H_0\colon ab = 0\\ as the minimum of
two likelihood-ratio tests (MBCO). It refits the model with \\a = 0\\
and with \\b = 0\\; each is a linear equality constraint, so each refit
is one solve. With \\F\\ the minimized maximum-likelihood discrepancy
and \\n\\ the number of rows used,

\\ D_a = n\\(F\_{a=0} - F), \qquad D_b = n\\(F\_{b=0} - F), \qquad T =
\min(D_a, D_b), \\

and \\T\\ is referred to \\\chi^2_1\\. A product of \\k\\ paths (a
serial indirect effect \\a\\d\\b = 0\\,
`mbco_sem(fit, paths = c("a", "d", "b"))`) is the same test with \\k\\
refits, one per path, \\T = \min_j D_j\\: the product is zero exactly
when one factor is, so the null is a union of \\k\\ hypotheses, each
tested by a \\\chi^2_1\\ likelihood-ratio statistic, and the minimum is
conservative (at most the nominal size when one factor is zero, smaller
when several are).

The nonlinear constraint \\ab = 0\\ is not solved: a nonlinear solver
can stop at the branch with the larger statistic (OpenMx’s does on
RMediation’s `memory_exp`, reporting 221.05 where the minimum is 0.083).
A fit with sampling weights or one that did not converge is refused,
since the weighted discrepancy is not a likelihood.

If a bound or an inequality on the tested path is active at its refit
(`a > 0` with the null at \\a = 0\\), the null lies on the boundary of
the parameter space, the statistic is a mixture of chi-squares, and the
function warns that the p-value is not valid. It warns too when a bound
or an inequality on an untested parameter is active at a refit but not
at the fit.

A refit that the optimizer cannot bring to an accepted solution does not
stop the function: its row in `$tests` has `converged = FALSE`, `NA`
discrepancies and the failure text in `note`, a warning repeats the
text, and the statistic and p-value are `NA`. They are never the minimum
over the refits that worked, which would hide the failure. A
zero-product branch that cannot be fitted stops
[`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
itself, because the best of the other branches need not be the
constrained optimum. A model or data error in a refit still stops.

``` r
mbco_sem(fit, "a", "b")
```


        Minimum-of-two likelihood-ratio tests (MBCO) for an indirect effect

    data:  a * b = 0
    MBCO = 33.353, df = 1, p-value = 7.685e-09

## Comparing nested fits: `anova()`

`anova(fit_full, fit_restricted)` is the general likelihood-ratio test
for two fits that were already made; it never refits, so each restricted
fit starts from the engine’s own start values (starting a restricted fit
from the full fit’s estimates is how OpenMx lands on an infeasible point
with a statistic of 0). The statistic and its degrees of freedom are

\\ D = n\\(F\_{r} - F\_{f}), \qquad \text{df} = \text{df}\_r -
\text{df}\_f, \\

with \\F\\ the minimized discrepancy and \\\text{df}\\ the model degrees
of freedom of each fit, which already count the equality constraints.
\\D\\ is referred to \\\chi^2\_{\text{df}}\\.
[`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
differences the same quantity for each of its two refits, so
[`anova()`](https://rdrr.io/r/stats/anova.html) reproduces its per-refit
statistics (221.05 and 0.083 on `memory_exp`). Several fits give one row
each, ordered by degrees of freedom, each tested against the row above
it.

Two fits are accepted only if they use the same observed variables and
the same rows, neither has sampling weights, both converged, nonzero
fixed parameters agree, and the restricted fit frees no parameter the
other leaves out and has more degrees of freedom. That parameter-table
inclusion is necessary for nesting and not sufficient: two models with
different latent structures but the same row labels pass, and whether
they are nested in substance is the analyst’s responsibility.

A restricted fit with a smaller discrepancy than the model it restricts
means one of the fits is not at its global optimum, and is an error. As
in
[`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md),
a bound or an inequality on a tested parameter that is active at the
restricted fit puts the null on the boundary of the parameter space, so
the statistic is a mixture of chi-squares and the function warns that
the p-value is not valid. A bound or inequality that only the restricted
fit has, and that is active there, counts too, and so does a restricted
fit that fixes a parameter at a bound of the larger fit. When the
restricted fit does not hold an inequality of the larger fit in the same
form, the pair is refused as not nested (`?SEMFit-methods` gives the
exact rules). The returned `anova` object keeps the row-wise verdict in
`attr(result, "p_valid")`: `NA` for the first row and `FALSE` for a
boundary test. Subsetting or binding rows drops this attribute.

For native two-level fits (experimental),
[`anova()`](https://rdrr.io/r/stats/anova.html) computes the same
statistic, \\D = n\\(F_r - F_f) = -2\\(\ell_r - \ell_f)\\ with \\\ell\\
the two-level log likelihood. It first checks that the fits have the
same observed variables, rows and cluster assignment, and that the
restricted fit keeps every constraint of the full one level by level.
The `Chisq` column is `NA` because medfit fits no saturated two-level
model.

One boundary test has its own reference. When the full fit declares
\\\psi_B \ge 0\\ for the level-2 residual variance of an outcome and the
restricted fit fixes \\\psi_B = 0\\, the statistic converges to a 50:50
mixture of \\\chi^2_0\\ and \\\chi^2_1\\ (Self and Liang, 1987; Stram
and Lee, 1994), so \\p = \tfrac12 \Pr(\chi^2_1 \> D)\\ for \\D \> 0\\
and \\p = 1\\ at \\D = 0\\. The result needs a single tested parameter
on the boundary with regular nuisance parameters. medfit therefore
applies it only when nothing else differs, the outcome predicts nothing
at level 2 and has no free residual covariance there (a zero variance
would force that covariance to 0 too), and no other variance or bound is
at or near its limit. Maximum likelihood underestimates \\\psi_B\\ with
few clusters, which makes the test conservative.

Any other level-2 variance that the restricted fit fixes at 0 is on the
boundary of the parameter space, so the p-value is not valid: `p_valid`
is `FALSE`, with the warning `medfit_warning_twolevel_boundary`. A
level-2 variance below 1% of its implied between plus within variance
raises `medfit_warning_twolevel_near_boundary` and leaves `p_valid`
alone.

``` r
fit0 <- fit_sem(paste0(fit@model, "\nb == 0"), data = mediation_demo)
anova(fit, fit0)
```

    Likelihood-ratio (chi-square difference) test for SEMFit models

    n = 400; Chisq is n times the minimized discrepancy

         Df Chisq Chisq diff Df diff Pr(>Chisq)
    fit   0   0.0
    fit0  1 102.3      102.3       1  < 2.2e-16 ***
    ---
    Signif. codes:  0 '***' 0.001 '**' 0.01 '*' 0.05 '.' 0.1 ' ' 1

## Two-level model in the sem engine

`fit_sem(model, data, cluster = )` with `level:` blocks fits a two-level
model with observed variables, fixed slopes and latent cluster means
(experimental). The model page [The sem engine
route](https://data-wise.github.io/medfit/dev/articles/model-twolevel.html#the-sem-engine-route)
shows it in use; this section holds the formulas. Let \\W\\ be the
\\p_w\\ variables measured on level-1 units and \\Z\\ the \\p_z\\
variables that exist only at level 2, and let cluster \\j\\ have \\n_j\\
rows \\y\_{j,i}\\ over \\W\\ and one value \\z_j\\ over \\Z\\. With
\\y\_{j,i} = \mu_W + u\_{W,j} + e\_{j,i}\\, \\z_j = \mu_Z + u\_{Z,j}\\,
\\(u\_{W,j}, u\_{Z,j}) \sim N(0, \Sigma_B)\\ and \\e\_{j,i} \sim N(0,
\Sigma_W)\\, the within contrasts of a cluster are independent of its
mean vector \\c_j = (\bar y_j, z_j) \sim N(\mu_B, V\_{n_j})\\, with
\\V_n = \Sigma_B + \operatorname{diag}(\Sigma_W / n,\\ 0)\\.
\\\Sigma_W\\ comes from the level-1 RAM and \\\Sigma_B\\, \\\mu_B\\ from
the level-2 RAM, each as in the model form above.

### Likelihood

With \\\text{SSW}\_j\\ the within cross-products of cluster \\j\\ about
\\\bar y_j\\,

\\ \log L_j = -\tfrac12 \Big\[ (n_j p_w + p_z) \log 2\pi + (n_j - 1)
\log\|\Sigma_W\| + p_w \log n_j + \operatorname{tr}\left(\Sigma_W^{-1}
\text{SSW}\_j\right) + \log\|V\_{n_j}\| + (c_j - \mu_B)^\top
V\_{n_j}^{-1} (c_j - \mu_B) \Big\]. \\

The likelihood depends on the data only through \\\text{SSW}\_j\\ and
\\c_j\\, so clusters of one size \\n\\ share \\V_n\\ and are summarized
by their count, the pooled \\\text{SSW}\\ and the matrix of vectors
\\c_j\\. The engine minimizes \\-2 \log L / N\\ with \\N = \sum_j n_j\\
level-1 rows, with an analytic gradient, and
[`logLik()`](https://rdrr.io/r/stats/logLik.html) reports \\\log L =
\sum_j \log L_j\\. The model degrees of freedom are \\p_w(p_w+1)/2 +
p_b(p_b+1)/2 + p_b\\ less the number of free parameters (after equality
constraints), with \\p_b = p_w + p_z\\; the engine fits no saturated
two-level model, so
[`glance()`](https://data-wise.github.io/medfit/dev/reference/tidy_s7_object.md)
reports `chisq` and `p_value` as `NA`.

### Level-2 variances and admissibility

Level-2 variances are fitted without a floor. After the solve each level
gets a record: a level is **inadmissible** when one of its variance
parameters is negative or its implied covariance is not a covariance
matrix. Within, \\\Sigma_W\\ must be positive definite. Between,
\\\Sigma_B = (I - A)^{-1} S (I - A)^{-\top}\\ must be positive
semidefinite, which holds exactly when the residual matrix \\S\\ is. The
engine checks \\S\\, where a variance fixed at 0 is an exact 0: no
negative variance, only zero covariances for a variable with variance 0,
and the rest positive definite.
[`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
then stops with class `medfit_error_twolevel_inadmissible`, which keeps
the fit and the per-level record (`within`, `between`, each with a state
and its reasons) in the outcome ledger as evidence, not as a result. A
refit inside
[`mbco_sem()`](https://data-wise.github.io/medfit/dev/reference/mbco_sem.md)
or
[`twolevel_equal_indirect()`](https://data-wise.github.io/medfit/dev/reference/twolevel_equal_indirect.md)
that ends inadmissible gives the unresolved result (statistic `NA`)
below.

### The h1 ICC and the within-only rule

The between level is treated as not identified (a within-only result)
when the treatment’s or any mediator’s intraclass correlation is below
0.01 (or the joint covariance of the paths is not finite or not positive
definite, or the fit did not converge), and extraction warns that the
between level is weak below 0.05; both cutoffs are judgments and
options. The ICC of a variable \\v\\ is \\\Sigma_B\[v,v\] /
(\Sigma_B\[v,v\] + \Sigma_W\[v,v\])\\ at the unrestricted (h1) moments,
which put no structure on \\\Sigma_W\\, \\\Sigma_B\\ and \\\mu_B\\ and
share the likelihood above; a variable that exists only at level 2 has
ICC 1. The engine finds those moments by EM with the cluster effect
\\b_j = (u\_{W,j}, u\_{Z,j}) + \mu_B\\ as the latent variable. With
\\G_n = \Sigma_B V_n^{-1}\\ and \\C_n = \Sigma_B - G_n \Sigma_B\\,

\\ m_j = \mu_B + G\_{n_j} (c_j - \mu_B), \qquad \mu_B \gets \tfrac1J
\sum_j m_j, \qquad \Sigma_B \gets \tfrac1J \sum_j \left\[ (m_j -
\mu_B)(m_j - \mu_B)^\top + C\_{n_j} \right\], \\

\\ \Sigma_W \gets \tfrac1N \sum_j \Big\[ \text{SSW}\_j + n_j \big( (\bar
y_j - m\_{W,j})(\bar y_j - m\_{W,j})^\top + C\_{n_j}\[W, W\] \big)
\Big\]. \\

Every step keeps \\\Sigma_W\\ and \\\Sigma_B\\ positive definite and
does not lower the log likelihood; the engine accelerates the map with
SQUAREM, and stops when the largest change of a plain step is below
`1e-9` relative to the largest variance (a non-converged run warns with
class `medfit_warning_twolevel_icc_h1_unconverged`; when no positive
definite estimate exists the model-implied ICC is used with class
`medfit_warning_twolevel_icc_h1_unavailable`). The closed form for
balanced clusters is not used, because it gives a negative ICC exactly
where the unrestricted maximum sits on the boundary.

### Cluster-robust standard errors

With `se_type = "sandwich"` the covariance is \\A^{-1} B A^{-1}\\, with
\\A\\ the observed information and \\B = \sum_j s_j s_j^\top\\, where
\\s_j = \partial \log L_j / \partial \theta\\ is the score of cluster
\\j\\ (the gradient of the likelihood of a one-cluster sample), with no
small-sample factor (CR0). Pooling by cluster size gives the sum of the
scores but not their outer products, so \\B\\ is built cluster by
cluster. Under active linear constraints the sandwich is projected as in
a single-level fit, \\Z (Z^\top A Z)^{-1} Z^\top B Z (Z^\top A Z)^{-1}
Z^\top\\. Weights, products, nonlinear constraints and
`information = "expected"` are refused.

### Tests of the indirect effect

`mbco_sem(fit, "a_w", "b_w")` (or `"a_b"`, `"b_b"` for the between
level) is the MBCO test of the previous section at one level: each refit
sets one path to 0 and re-estimates both levels on the same clusters,
with \\D_a = n\\(F\_{a=0} - F)\\, \\D_b = n\\(F\_{b=0} - F)\\, \\T =
\min(D_a, D_b)\\ and \\n\\ the level-1 rows used, referred to
\\\chi^2_1\\. It is conservative when both paths are 0 and is not a test
of the between-minus-within contrast. A refit that ends inadmissible or
does not converge makes the result unresolved, never the minimum over
the other refit, and a warning says when a level-2 variance at a refit
is below 1% of its implied between plus within variance, where
\\\chi^2_1\\ may not hold.

`twolevel_equal_indirect(fit)` tests \\H_0\colon a_w b_w = a_b b_b\\ by
refitting with that one nonlinear equality row, which the nonlinear
solver of the constraints section handles, and refers \\\text{LR} =
n\\(F_0 - F)\\ to \\\chi^2_1\\. The null surface is singular where all
four paths are 0, so the function warns when all four estimates are
within two standard errors of 0. The row is unchanged by flipping the
signs of \\(a_w, b_w)\\, of \\(a_b, b_b)\\ or of both, at a worse
likelihood, so the refit has sign twins as separate local optima. After
the refit the **twin certificate** fits once from the kept estimates
with each such flip (up to three single-start solves, skipping a pair
that has a zero) and keeps the lowest discrepancy; it is a local search,
not a proof of a global optimum. A refit that is inadmissible, does not
converge or beats the free fit gives an unresolved result (`NA`, with
the reason). `n_boot > 0` adds a parametric bootstrap p-value \\(1 +
\\\\\text{LR}^\* \ge \text{LR}\\) / (n\_{\text{valid}} + 1)\\ over the
replications that resolve.

## Identification test of a lavaan model

[`extract_mediation()`](https://data-wise.github.io/medfit/dev/reference/extract_mediation.md)
runs this test on lavaan fits, for the paths that it reads (in a
two-level fit, those of the within level).
[`fit_sem()`](https://data-wise.github.io/medfit/dev/reference/fit_sem.md)
does not use it: it checks the count of parameters and the curvature at
the solution.

Let \\\theta\\ hold the \\q\\ free parameters, \\s(\theta)\\ the second
moments of the observed variables that the model implies, with the
constant 1 as one of the variables when there is a mean structure, and
\\h(\theta) = 0\\ the equality constraints, two equal bounds included.
With \\A\\ the matrix of arrows, \\S\\ that of the variances and
covariances and \\G = (I - A)^{-1}\\, the moments are \\V = G S
G^\top\\, and their derivatives are

\\ \frac{\partial V}{\partial A\_{ij}} = G E\_{ij} V + V E\_{ij}^\top
G^\top, \qquad \frac{\partial V}{\partial S\_{ij}} = G (E\_{ij} +
E\_{ij}^\top) G^\top, \qquad \frac{\partial V}{\partial S\_{ii}} = G
E\_{ii} G^\top, \\

where \\E\_{ij}\\ has a 1 in row \\i\\, column \\j\\ and 0 elsewhere,
and the second form is for a covariance of two different variables. At a
point \\\theta_0\\ with \\h(\theta_0) = 0\\, parameter \\k\\ is
identified when its unit vector \\e_k\\ is in the row space of

\\ D = \begin{pmatrix} \partial h / \partial \theta^\top \\ \partial s /
\partial \theta^\top \end{pmatrix}\_{\theta_0}. \\

Otherwise some direction changes \\\theta_k\\ and leaves, to first
order, every moment and constraint as it is.

**Why there is no tolerance.** With rounded numbers, “in the row space”
needs a limit, and the right limit depends on the units of the
variables. So the calculation uses whole numbers modulo a prime near
\\2^{20}\\. Numbers written in the model become fractions, free
parameters get arbitrary values on \\h = 0\\, and fixed moments of
exogenous variables are arbitrary too, because they are data. The
estimates are not used: an estimate such as a covariance near 0 is a
special point.

**Three answers.** A nonzero number can be 0 modulo one prime by chance.
The test passes when the first prime identifies the paths that it needs,
and it stops only when three primes agree that one is not identified. It
cannot tell, and is silent, when they disagree; when an inequality, or a
bound without an equal one on the other side, touches a parameter that
is not identified; when the equality constraints cannot be solved for
parameters that enter with a constant coefficient, as in `a*b == 0`;
with a function of a parameter in a constraint, such as `sqrt(v)`; and
for ordered variables, composites,
[`efa()`](https://rdrr.io/pkg/lavaan/man/efa.html) blocks and
standardized paths of a latent variable.

**What it does not show.** The test is about the model at a typical
point, not about the data. A weak instrument passes, so does a path that
is not identified only where another path is 0, and so does a model with
two separate solutions.

**Next:** See how the numbers are computed: [Computation
algorithms](https://data-wise.github.io/medfit/dev/articles/computation-algorithms.md)
