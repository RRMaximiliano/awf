# Get started with awf

In this tutorial, you estimate the prosperity gap and the other indices
of Kraay et al. (2023) from a household survey. You then choose a floor
for low incomes, estimate the indices for a subpopulation, and look at
each household’s contribution.

Each index is an average of ratios. W, for example, reads as “on
average, incomes must be multiplied by W to reach z”.

``` r

library(awf)
library(survey)
#> Loading required package: grid
#> Loading required package: Matrix
#> Loading required package: survival
#> 
#> Attaching package: 'survey'
#> The following object is masked from 'package:graphics':
#> 
#>     dotchart
```

## Create a survey design

Simulate a household survey with 60 clusters in 6 strata and unequal
sampling weights. Income is in dollars per person per day, and six
households report zero income.

``` r

set.seed(2023)
hh <- data.frame(
  income  = round(exp(rnorm(600, log(8), 1)), 2),
  weight  = sample(50:150, 600, replace = TRUE),
  psu     = rep(1:60, each = 10),
  stratum = rep(1:6, each = 100),
  urban   = rbinom(600, 1, 0.4)
)
hh$income[1:6] <- 0
des <- svydesign(ids = ~psu, strata = ~stratum, weights = ~weight, data = hh)
```

## Estimate the four indices

Estimate the indices with a reference income of \$25 per day and the
paper’s floor of \$0.50:

``` r

res <- awf(des, ~income, z = 25, bcn = 0.5)
#> 8 observations (1.17% of the weighted sample) have income < 0.5, including 6 with income <= 0; all were bottom-coded to 0.5.
res
#> Distribution-sensitive indices of Kraay et al. (2023)
#> Income variable: income               Number of obs     = 600
#> Reference income z = 25              Population size   = 61,615
#> Mean income (ybar) = 13.26852        Design df         = 54
#> 
#>   Estimate Std. Error 95% lower 95% upper
#> W    5.299     0.4817     4.333     6.264
#> C    5.337     0.4806     4.374     6.301
#> P    4.337     0.4806     3.374     5.301
#> I    2.812     0.2609     2.289     3.335
#> 
#> W: welfare index, mean of z/y (Eq. 1); C: censored index, mean of z/min(y, z) (Eq. 2);
#> P = C - 1 (Eq. 3); I: inequality index, mean of ybar/y (Eq. 6). W = (z/ybar) x I.
```

The message reports how many incomes were set to the floor. The table
shows each index with its standard error and 95% confidence interval:

- W, from Equation 1, is the mean of z/y. On average, incomes must be
  multiplied by 5.3 to reach \$25 a day. With z set to \$25 per day in
  2017 PPP dollars, W is the World Bank’s prosperity gap.
- C, from Equation 2, is W after incomes above z are set to z. People at
  or above z count as 1, so C is a poverty measure.
- P, from Equation 3, is C − 1. It is the average growth rate needed to
  reach z. People at or above z count as 0.
- I, from Equation 6, is the mean of ȳ/y. It equals 1 when all incomes
  are equal.

The indices satisfy W = (z/ȳ) × I. Check it with the results:

``` r

b <- coef(res)
c(W = unname(b["W"]), `(z/ybar) x I` = 25 / res$ybar * unname(b["I"]))
#>            W (z/ybar) x I 
#>      5.29853      5.29853
```

The two numbers are equal.

## Choose a floor for low incomes

The indices divide z by each income, so they are undefined at zero
income, and incomes close to zero dominate them. Kraay et al. (2023,
Section 3.1) set every income below \$0.50 per day to \$0.50, in 2017
PPP dollars. Use `bcn = 0.5` for income in those units. For income in
other units, convert the floor into those units.

Compare the paper’s floor with the default, which excludes incomes at or
below zero:

``` r

# With the paper's floor: the number of incomes set to $0.50
awf(des, ~income, z = 25, bcn = 0.5)$n_bc
#> 8 observations (1.17% of the weighted sample) have income < 0.5, including 6 with income <= 0; all were bottom-coded to 0.5.
#> [1] 8

# Without a floor: the number of households excluded
awf(des, ~income, z = 25)$n_dropped
#> Warning: 6 observations (0.94% of the weighted sample) have income <= 0 and
#> were excluded, so the indices describe the population with positive income. To
#> keep them, bottom-code with `bcn` (an absolute floor; Kraay et al. 2023 use
#> $0.50/day in 2017 PPP) or `bcp` (a percentile).
#> [1] 6
```

Without a floor,
[`awf()`](https://www.rrmaximiliano.com/awf/reference/awf.md) also
prints a warning. The indices then describe only households with
positive income.

W and C give the most weight to the lowest incomes, so the floor
matters. Report it with your results, and check how much the indices
change with it:

``` r

sens <- rbind(
  `bcn = 0.25` = coef(awf(des, ~income, z = 25, bcn = 0.25, quiet = TRUE)),
  `bcn = 0.50` = coef(awf(des, ~income, z = 25, bcn = 0.5,  quiet = TRUE)),
  `bcn = 1.00` = coef(awf(des, ~income, z = 25, bcn = 1,    quiet = TRUE)),
  `bcp = 2`    = coef(awf(des, ~income, z = 25, bcp = 2,    quiet = TRUE))
)
round(sens, 3)
#>                W     C     P     I
#> bcn = 0.25 5.809 5.847 4.847 3.082
#> bcn = 0.50 5.299 5.337 4.337 2.812
#> bcn = 1.00 4.957 4.995 3.995 2.632
#> bcp = 2    4.952 4.991 3.991 2.630
```

The last row sets the floor at the 2nd percentile of income. Use `bcp`
only for checks like this one. Its floor comes from the same sample, but
its standard errors treat the floor as fixed.

## Estimate the indices for a subpopulation

Use `subset` for a subpopulation. It is the equivalent of `if` in Stata.
Households outside the subpopulation still contribute to the design, so
the estimate is a domain estimate:

``` r

awf(des, ~income, z = 25, bcn = 0.5, subset = urban == 1, quiet = TRUE)
#> Distribution-sensitive indices of Kraay et al. (2023)
#> Income variable: income               Number of obs     = 248
#> Reference income z = 25              Population size   = 26,044
#> Mean income (ybar) = 11.37368        Design df         = 54
#> 
#>   Estimate Std. Error 95% lower 95% upper
#> W    5.471     0.4433     4.582     6.359
#> C    5.498     0.4424     4.611     6.385
#> P    4.498     0.4424     3.611     5.385
#> I    2.489     0.2011     2.086     2.892
#> 
#> W: welfare index, mean of z/y (Eq. 1); C: censored index, mean of z/min(y, z) (Eq. 2);
#> P = C - 1 (Eq. 3); I: inequality index, mean of ybar/y (Eq. 6). W = (z/ybar) x I.
```

The number of observations is now the number of urban households. As in
Stata, the degrees of freedom count the PSUs in the strata that contain
the subpopulation.

## Use the standard errors

W, C, and P are survey means, from
[`survey::svymean()`](https://rdrr.io/pkg/survey/man/surveysummary.html).
The standard error of I also accounts for the estimation of ȳ, by the
delta method. Designs with replicate weights, from
[`svrepdesign()`](https://rdrr.io/pkg/survey/man/svrepdesign.html), work
the same way.

Get confidence intervals at another level, and the variance matrix:

``` r

confint(res, level = 0.90)
#>        5 %     95 %
#> W 4.492437 6.104622
#> C 4.532874 6.141485
#> P 3.532874 5.141485
#> I 2.375452 3.248842
vcov(res)
#>            W          C          P          I
#> W 0.23199807 0.23147255 0.23147255 0.09232779
#> C 0.23147255 0.23097075 0.23097075 0.09266425
#> P 0.23147255 0.23097075 0.23097075 0.09266425
#> I 0.09232779 0.09266425 0.09266425 0.06808816
```

Build a confidence interval for the log of the prosperity gap:

``` r

est <- svycontrast(
  structure(coef(res), var = vcov(res), class = "svystat"),
  quote(log(W))
)
est
#>           nlcon     SE
#> contrast 1.6674 0.0909
```

## Look at each household’s contribution

[`awf_contributions()`](https://www.rrmaximiliano.com/awf/reference/awf_contributions.md)
returns each household’s contribution to each index. It uses the same
estimation sample and floor as
[`awf()`](https://www.rrmaximiliano.com/awf/reference/awf.md):

``` r

k <- awf_contributions(des, ~income, z = 25, bcn = 0.5)
head(k)
#>    z   y censored  W  C  P        I in_sample
#> 1 25 0.5      0.5 50 50 49 26.53705      TRUE
#> 2 25 0.5      0.5 50 50 49 26.53705      TRUE
#> 3 25 0.5      0.5 50 50 49 26.53705      TRUE
#> 4 25 0.5      0.5 50 50 49 26.53705      TRUE
#> 5 25 0.5      0.5 50 50 49 26.53705      TRUE
#> 6 25 0.5      0.5 50 50 49 26.53705      TRUE
plot(k$y, k$W, log = "xy", pch = 20, cex = 0.6,
     xlab = "Income after the floor (dollars per day)",
     ylab = "Contribution to W, z/y")
abline(h = 1, v = 25, lty = 2)
```

![](awf_files/figure-html/unnamed-chunk-10-1.png)

Each point is a household. Households below \$25 a day, left of the
dashed vertical line, contribute more than 1 to W. Their contributions
rise as their incomes fall.

## Reference

Kraay, A., C. Lakner, B. Özler, B. Decerf, D. Jolliffe, O. Sterck, and
N. Yonzan (2023). A New Distribution Sensitive Index for Measuring
Welfare, Poverty, and Inequality. World Bank Policy Research Working
Paper 10470.
