# awf

<!-- badges: start -->
[![R-CMD-check](https://github.com/RRMaximiliano/awf/actions/workflows/R-CMD-check.yaml/badge.svg)](https://github.com/RRMaximiliano/awf/actions/workflows/R-CMD-check.yaml)
<!-- badges: end -->

awf estimates the distribution-sensitive welfare, poverty, and inequality
indices of [Kraay et al. (2023)](https://doi.org/10.1596/1813-9450-10470),
in R and in Stata, with standard errors that follow the survey design.

For income \(y\) and a reference income \(z\):

| Index | Definition | Interpretation |
|---|---|---|
| **W**, welfare index | mean of z/y | average factor by which incomes must be multiplied to reach z |
| **C**, censored welfare index | mean of z/min(y, z) | W with incomes top-coded at z |
| **P**, poverty index | C − 1 | average growth rate needed to reach z |
| **I**, inequality index | mean of ȳ/y | average factor by which incomes must be multiplied to reach the mean |

With z = $25 per day (2017 PPP), W is the World Bank's **prosperity gap**.
As in the paper, bottom-code incomes at a fixed floor (`bcn = 0.5` for 2017
PPP dollars per day); a percentile floor (`bcp`) is available for
sensitivity checks.

## Installation

R:

```r
# install.packages("pak")
pak::pak("rrmaximiliano/awf/r")
```

Stata:

```stata
net install awf, from("https://raw.githubusercontent.com/rrmaximiliano/awf/main") replace
```

## Example

```r
library(survey)
library(awf)

des <- svydesign(ids = ~psu, strata = ~stratum, weights = ~weight, data = hh)

# Prosperity gap, with the paper's floor of $0.50 per day
awf(des, ~income, z = 25, bcn = 0.5)

# For a subpopulation
awf(des, ~income, z = 25, bcn = 0.5, subset = urban == 1)
```

The same estimation in Stata:

```stata
svyset psu [pw = weight], strata(stratum)
awf income, z(25) bcn(0.5)
awf income if urban == 1, z(25) bcn(0.5)
```

## One method, two languages, checked against the paper

- **R and Stata agree.** The R tests reproduce the Stata command's
  estimates (to 1e-10), standard errors (to 1e-8), degrees of freedom, and
  sample counts on 20 cases: stratified, clustered, unweighted, jackknife,
  and poststratified designs, subpopulations, and each low-income option.
- **Both reproduce the paper.** With the paper's data and settings, both
  recompute 71 published values from Tables 3.1, 3.2, and 4.1 of Kraay et
  al. (2023), and R reproduces the Stata command's exact estimates and
  standard errors on them; see
  [Reproducing Kraay et al. (2023)](https://www.rrmaximiliano.com/awf/articles/reproduce-paper.html).
  The Stata command also matches all 10,560 index values in the paper's
  replication package.

## Learn more

- `vignette("awf")` covers the indices, low incomes, subpopulations, and
  standard errors.
- [Reproducing Kraay et al. (2023)](https://www.rrmaximiliano.com/awf/articles/reproduce-paper.html)
- [Using awf in Stata](https://www.rrmaximiliano.com/awf/articles/stata.html)
