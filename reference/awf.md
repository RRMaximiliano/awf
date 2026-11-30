# Distribution-sensitive welfare, poverty, and inequality indices

Estimates the four indices of Kraay et al. (2023) for an income or
consumption variable and a reference income `z`. Standard errors follow
the survey design. Each index is a survey-weighted mean over the
estimation sample:

## Usage

``` r
awf(
  design,
  y,
  z,
  bcn = NULL,
  bcp = NULL,
  subset = NULL,
  weights = NULL,
  level = 0.95,
  quiet = FALSE
)
```

## Arguments

- design:

  A survey design from
  [`survey::svydesign()`](https://rdrr.io/pkg/survey/man/svydesign.html)
  or
  [`survey::svrepdesign()`](https://rdrr.io/pkg/survey/man/svrepdesign.html),
  or a data frame. A data frame is treated as a simple random sample,
  with sampling weights from `weights`.

- y:

  The income variable, as a one-sided formula such as `~income` or as a
  string.

- z:

  Reference income, a positive number.

- bcn:

  Optional fixed floor, a positive number. This is the paper's method.
  Use `bcn = 0.5` for income in 2017 PPP dollars per day.

- bcp:

  Optional percentile for the floor, strictly between 0 and 100. Use it
  for sensitivity checks. You cannot combine it with `bcn`.

- subset:

  Optional logical condition, evaluated in the data, that defines a
  subpopulation, such as `subset = region == "North"`.

- weights:

  Sampling weights when `design` is a data frame, as a one-sided
  formula, a string, or a numeric vector. Ignored for survey designs.

- level:

  Confidence level for the intervals.

- quiet:

  If `TRUE`, `awf()` does not print the message about the floor or the
  warning about excluded observations.

## Value

An object of class `"awf"`, with methods for
[`print()`](https://rdrr.io/r/base/print.html),
[`coef()`](https://rdrr.io/r/stats/coef.html),
[`vcov()`](https://rdrr.io/r/stats/vcov.html),
[`confint()`](https://rdrr.io/r/stats/confint.html), and
[`as.data.frame()`](https://rdrr.io/r/base/as.data.frame.html). Its
elements include:

- `estimates`, a data frame with the columns `index`, `estimate`, `se`,
  `lower`, and `upper`

- `vcov`, the variance matrix of the estimates

- `z`, the reference income

- `ybar`, mean income after the floor

- `n`, the number of observations in the estimation sample

- `n_pop`, the estimated population size

- `df`, the design degrees of freedom

- `bc_value`, the floor

- `n_bc` and `pct_bc`, the number and weighted percentage of
  observations set to the floor

- `n_nonpos`, the number of observations with `y <= 0`

- `n_dropped` and `pct_dropped`, the number and weighted percentage of
  observations excluded because `y <= 0`

## Details

- W, the welfare index, is the mean of \\z/y_i\\ (Equation 1). It is the
  average factor by which incomes must be multiplied to reach `z`.

- C, the censored welfare index, is the mean of \\z/\min(y_i, z)\\
  (Equation 2). It is W after incomes above `z` are set to `z`.

- P, the poverty index, is \\C - 1\\ (Equation 3). It is the average
  growth rate needed to reach `z`. People at or above `z` contribute 0.

- I, the inequality index, is the mean of \\\bar{y}/y_i\\ (Equation 6).

The indices satisfy \\W = (z/\bar{y}) I\\. When `z = 25` and income is
in 2017 PPP dollars per person per day, W is the World Bank's prosperity
gap.

## Low incomes

The indices divide `z` by each income. They are undefined for incomes at
or below zero, and incomes close to zero dominate them. `awf()` handles
low incomes in one of three ways.

**A fixed floor, the recommended method.** `bcn` sets every income below
the floor to the floor, including zero and negative incomes. Kraay et
al. (2023, Section 3.1) set every income below 0.50 dollars per day to
0.50, in 2017 PPP dollars. They took the value from the
consumption-floor method of Ravallion (2016). For income in 2017 PPP
dollars per person per day, use `bcn = 0.5`. For income in other units,
convert that floor into those units. Because the floor is a fixed
number, the standard errors need no adjustment.

**A percentile floor, for sensitivity checks.** `bcp` sets the floor at
a percentile of `y` in the estimation sample, weighted by the sampling
weights. `awf()` stops with an error if that percentile is zero or
negative. The paper does not use this method. Use it to see how much the
indices change with the floor, not for your main estimates. The floor
comes from the same sample, but the standard errors treat it as fixed.

**No floor, the default.** `awf()` excludes observations with `y <= 0`.
The indices then describe only the population with positive income. A
warning reports how many observations were excluded.

`awf()` applies the floor before it computes any index, including
\\\bar{y}\\. It treats non-finite incomes, `Inf` and `NaN`, as missing.

## Subpopulations

Use the `subset` argument for a subpopulation. It is the equivalent of
`if` in Stata. Observations outside the subpopulation still contribute
to the design, so the estimate is a domain estimate. The same holds for
observations with missing `y`, and for observations with `y <= 0` when
there is no floor.

The degrees of freedom are the number of PSUs minus the number of
strata, counted over the strata that contain the subpopulation, as in
Stata. Passing `subset(design, condition)` instead gives the same
estimates and standard errors. In that case, the survey package drops
the rows outside the subpopulation, and the degrees of freedom count
only the PSUs that remain.

## Standard errors

W, C, and P are survey means of each observation's contribution, from
[`survey::svymean()`](https://rdrr.io/pkg/survey/man/surveysummary.html).
For I, `awf()` writes \\I = \bar{y} \times\\ mean\\(1/y_i)\\. It then
applies the delta method to the joint survey variance of \\\bar{y}\\ and
mean\\(1/y_i)\\, so the standard error of I accounts for the estimation
of \\\bar{y}\\. Confidence intervals use the t distribution with the
design degrees of freedom.

With `bcp`, the standard errors treat the estimated floor as fixed. They
are therefore conditional on the floor that the sample produced. W and C
give the most weight to the lowest incomes, so the floor's sampling
variability can be large. In a simulation with `bcp = 5`, re-estimating
the floor in each bootstrap replicate made the standard error of W about
three times larger. For inference, use a fixed floor with `bcn`, as the
paper does.

## Agreement with Stata

`awf()` follows the same rules as the Stata command `awf`. Estimates,
standard errors, and degrees of freedom agree with Stata to numerical
precision. In the following cases, the Stata and R survey engines handle
the design differently, and results can differ:

- A stratum with a single sampling unit. Stata reports missing standard
  errors. The survey package stops with an error unless
  `options(survey.lonely.psu)` is set.

- A replicate weight that gives zero weight to every observation of the
  subpopulation.

- Degrees of freedom with replicate weights. For the full sample, R
  follows Stata: the number of replicates minus one for BRR, and the
  normal distribution for bootstrap and successive-difference weights.
  For jackknife weights, R uses
  [`survey::degf()`](https://rdrr.io/pkg/survey/man/svychisq.html),
  which equals Stata's value when Stata's `jkrweight()` has the
  `stratum()` option. Without that option, Stata uses the number of
  replicates minus one. For a subpopulation with jackknife weights,
  Stata counts only the replicates that change the weight of a
  subpopulation observation, so its degrees of freedom can be smaller.
  To use a specific value in R, pass `degf` to
  [`survey::svrepdesign()`](https://rdrr.io/pkg/survey/man/svrepdesign.html).

- A PSU in which every observation has zero weight. R cannot tell it
  apart from rows that [`subset()`](https://rdrr.io/r/base/subset.html)
  removed, and leaves it out of the degrees of freedom. Stata counts it.

- Stata's `svyset, dofsubpop` setting, which changes Stata's degrees of
  freedom for subpopulations. R has no equivalent.

- A poststratified design with a subpopulation that misses whole
  sampling strata. The survey package includes those strata in the
  variance, because they affect the poststratification weights. Stata
  leaves them out.

- `bcp` when a cumulative weight share is within about 1e-7 of the
  percentile but not equal to it, or when the percentile is below 0.0001
  or above 99.9999. Stata's `_pctile` resolves these near-ties with its
  own floating-point arithmetic. R matches it in 8,300 test cases but
  not in every constructed case.

With calibrated designs, R uses the calibrated weights for `bcp`. The
Stata command does not allow `bcp()` with calibrated weights.

## References

Kraay, A., C. Lakner, B. Ozler, B. Decerf, D. Jolliffe, O. Sterck, and
N. Yonzan (2023). A New Distribution Sensitive Index for Measuring
Welfare, Poverty, and Inequality. World Bank Policy Research Working
Paper 10470.

## See also

[`awf_contributions()`](https://www.rrmaximiliano.com/awf/reference/awf_contributions.md)
returns each observation's contribution to the indices.

## Examples

``` r
library(survey)
#> Loading required package: grid
#> Loading required package: Matrix
#> Loading required package: survival
#> 
#> Attaching package: ‘survey’
#> The following object is masked from ‘package:graphics’:
#> 
#>     dotchart
set.seed(1)
d <- data.frame(
  income  = exp(rnorm(500, 2, 1)),
  weight  = sample(1:5, 500, replace = TRUE),
  cluster = rep(1:50, each = 10),
  stratum = rep(1:5, each = 100)
)
des <- svydesign(ids = ~cluster, strata = ~stratum, weights = ~weight,
                 data = d)

# The prosperity gap, with the paper's floor of 0.50 dollars per day
awf(des, ~income, z = 25, bcn = 0.5)
#> 2 observations (0.47% of the weighted sample) have income < 0.5, including 0 with income <= 0; all were bottom-coded to 0.5.
#> Distribution-sensitive indices of Kraay et al. (2023)
#> Income variable: income               Number of obs     = 500
#> Reference income z = 25              Population size   = 1,484
#> Mean income (ybar) = 13.0078         Design df         = 45
#> 
#>   Estimate Std. Error 95% lower 95% upper
#> W    5.421     0.3040     4.809     6.033
#> C    5.462     0.3024     4.853     6.071
#> P    4.462     0.3024     3.853     5.071
#> I    2.821     0.2834     2.250     3.391
#> 
#> W: welfare index, mean of z/y (Eq. 1); C: censored index, mean of z/min(y, z) (Eq. 2);
#> P = C - 1 (Eq. 3); I: inequality index, mean of ybar/y (Eq. 6). W = (z/ybar) x I.

# The first two strata only
awf(des, ~income, z = 25, bcn = 0.5, subset = stratum <= 2)
#> Distribution-sensitive indices of Kraay et al. (2023)
#> Income variable: income               Number of obs     = 200
#> Reference income z = 25              Population size   = 606
#> Mean income (ybar) = 11.34141        Design df         = 18
#> 
#>   Estimate Std. Error 95% lower 95% upper
#> W    4.926     0.3889     4.109     5.743
#> C    4.957     0.3887     4.141     5.774
#> P    3.957     0.3887     3.141     4.774
#> I    2.235     0.1962     1.822     2.647
#> 
#> W: welfare index, mean of z/y (Eq. 1); C: censored index, mean of z/min(y, z) (Eq. 2);
#> P = C - 1 (Eq. 3); I: inequality index, mean of ybar/y (Eq. 6). W = (z/ybar) x I.

# A data frame with weights, treated as a simple random sample
awf(d, ~income, z = 25, bcn = 0.5, weights = ~weight)
#> 2 observations (0.47% of the weighted sample) have income < 0.5, including 0 with income <= 0; all were bottom-coded to 0.5.
#> Distribution-sensitive indices of Kraay et al. (2023)
#> Income variable: income               Number of obs     = 500
#> Reference income z = 25              Population size   = 1,484
#> Mean income (ybar) = 13.0078         Design df         = 499
#> 
#>   Estimate Std. Error 95% lower 95% upper
#> W    5.421     0.3344     4.764     6.078
#> C    5.462     0.3330     4.807     6.116
#> P    4.462     0.3330     3.807     5.116
#> I    2.821     0.2788     2.273     3.368
#> 
#> W: welfare index, mean of z/y (Eq. 1); C: censored index, mean of z/min(y, z) (Eq. 2);
#> P = C - 1 (Eq. 3); I: inequality index, mean of ybar/y (Eq. 6). W = (z/ybar) x I.
```
