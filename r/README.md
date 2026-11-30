# awf

<!-- badges: start -->
[![R-CMD-check](https://github.com/RRMaximiliano/awf/actions/workflows/R-CMD-check.yaml/badge.svg)](https://github.com/RRMaximiliano/awf/actions/workflows/R-CMD-check.yaml)
<!-- badges: end -->

awf estimates the distribution-sensitive welfare, poverty, and inequality
indices of [Kraay et al. (2023)](https://doi.org/10.1596/1813-9450-10470) in
R and in Stata. Standard errors follow the survey design.

For income y and a reference income z, awf estimates four indices:

| Index | Definition | Meaning |
|---|---|---|
| W, welfare index | mean of z/y | average factor by which incomes must be multiplied to reach z |
| C, censored welfare index | mean of z/min(y, z) | W after incomes above z are set to z |
| P, poverty index | C − 1 | average growth rate needed to reach z |
| I, inequality index | mean of ȳ/y | average factor by which incomes must be multiplied to reach mean income |

With z set to $25 per day in 2017 PPP dollars, W is the World Bank's
prosperity gap.

## Install

R:

```r
# install.packages("pak")
pak::pak("rrmaximiliano/awf/r")
```

Stata:

```stata
net install awf, from("https://raw.githubusercontent.com/rrmaximiliano/awf/main") replace
```

## Estimate the prosperity gap

```r
library(survey)
library(awf)

des <- svydesign(ids = ~psu, strata = ~stratum, weights = ~weight, data = hh)

# All households, with the paper's floor of $0.50 per day
awf(des, ~income, z = 25, bcn = 0.5)

# Urban households only
awf(des, ~income, z = 25, bcn = 0.5, subset = urban == 1)
```

The same estimates in Stata:

```stata
svyset psu [pw = weight], strata(stratum)
awf income, z(25) bcn(0.5)
awf income if urban == 1, z(25) bcn(0.5)
```

The paper sets every income below $0.50 per day to $0.50, which is what
`bcn = 0.5` does. For income in other units, convert that floor into those
units. The `bcp` argument sets the floor at a percentile of income instead.
Use it only to check how sensitive the results are to the floor.

## How the results are checked

The tests compare the R package with the Stata command and with the paper:

- On synthetic data, the R tests reproduce the Stata command in 20 cases.
  The cases cover stratified, clustered, unweighted, jackknife, and
  poststratified designs, subpopulations, and each low-income option.
  Estimates match to 1e-10 and standard errors to 1e-8. Degrees of freedom
  and sample counts match exactly.
- On the paper's data, both versions recompute 71 values published in Tables
  3.1, 3.2, and 4.1 of Kraay et al. (2023). R also reproduces the Stata
  command's exact estimates and standard errors for these values. See
  [Reproducing Kraay et al. (2023)](https://www.rrmaximiliano.com/awf/articles/reproduce-paper.html).
- The Stata command matches all 10,560 index values in the paper's
  replication package.

## Learn more

- [Get started](https://www.rrmaximiliano.com/awf/articles/awf.html) covers
  the indices, low incomes, subpopulations, and standard errors.
- [Reproducing Kraay et al. (2023)](https://www.rrmaximiliano.com/awf/articles/reproduce-paper.html)
  recomputes the paper's tables.
- [Using awf in Stata](https://www.rrmaximiliano.com/awf/articles/stata.html)
  maps each Stata option to its R argument.
