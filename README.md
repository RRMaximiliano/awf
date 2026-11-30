# awf

`awf` estimates the distribution-sensitive indices of
[Kraay et al. (2023)](https://doi.org/10.1596/1813-9450-10470),
"A New Distribution Sensitive Index for Measuring Welfare, Poverty, and
Inequality" (World Bank Policy Research Working Paper 10470), in **Stata**
and in **R**. Website: <https://www.rrmaximiliano.com/awf/>.

For income `y` and reference income `z`, it estimates:

| Index | Definition | Paper |
|---|---|---|
| W, welfare index | mean of z/y | Eq. (1) |
| C, censored welfare index | mean of z/min(y, z) | Eq. (2) |
| P, poverty index | C − 1 | Eq. (3) |
| I, inequality index | mean of ȳ/y | Eq. (6) |

With `z` = $25 per day (2017 PPP), W is the World Bank's prosperity gap.
Estimates and standard errors follow the survey design (`svyset` in Stata,
`svydesign()` or `svrepdesign()` in R). The Stata and R versions give the
same estimates, standard errors, and degrees of freedom.

## Installation

Stata:

```stata
net install awf, from("https://raw.githubusercontent.com/rrmaximiliano/awf/main") replace
```

R:

```r
# install.packages("pak")
pak::pak("rrmaximiliano/awf/r")
```

## Example

```stata
svyset psu [pw = weight], strata(stratum)
awf income_pc_day, z(25) bcn(0.5)      // paper's $0.50/day floor
awf income_pc_day if urban == 1, z(25) bcn(0.5)
```

```r
library(survey)
library(awf)
des <- svydesign(ids = ~psu, strata = ~stratum, weights = ~weight, data = hh)
awf(des, ~income_pc_day, z = 25, bcn = 0.5)
awf(des, ~income_pc_day, z = 25, bcn = 0.5, subset = urban == 1)
```

Incomes at or below zero are excluded unless they are bottom-coded. Use
`bcn`, a fixed floor, as the paper does: `bcn(0.5)` for income in 2017 PPP
dollars per person per day, or that floor converted into your units. `bcp`, a
percentile floor, is for sensitivity checks; its floor is estimated from the
sample, but the standard errors treat it as fixed. See `help awf` in Stata or
`?awf` in R.

## Repository layout

| Path | Contents |
|---|---|
| `awf.pkg`, `stata.toc`, `src/`, `help/` | Stata command |
| `test/` | Stata tests and reproduction scripts |
| `r/` | R package and its pkgdown website |
| `reference/paper_values.csv` | 71 published values of the paper, checked by both languages |

## Reproducing the paper

With the paper's data (the 2017-PPP 1000-bin global distribution of Mahler,
Yonzan and Lakner 2022) and settings (population weights, `bcn(0.5)`), both
versions reproduce the published results:

- `test/awf_example.do` (Stata) and the article
  [Reproducing Kraay et al. (2023)](https://www.rrmaximiliano.com/awf/articles/reproduce-paper.html)
  (R) recompute the 71 values in `reference/paper_values.csv`, from Tables
  3.1, 3.2 and 4.1 and Sections 3.1 and 4.3, and check that each rounds to
  the published value. For example, the global prosperity gap is 10.8 in 1990
  and 5.0 in 2019.
- `test/replicate_paper.do` compares the Stata command with all 10,560 index
  values saved by the paper's
  [replication package](https://reproducibility.worldbank.org/catalog/7)
  (every country and global year, at z = $2.15, $3.65, $6.85 and $25). The
  largest relative difference is 1.2e-7, the precision of the package's
  float storage.

The scripts download their inputs on first use (about 150 MB).

## Tests

Stata (run from the repository root):

```stata
do test/verify.do          // estimates, SEs, options, synthetic data
do test/awf_example.do     // published values of the paper
do test/replicate_paper.do // the paper's replication package
do test/make_reference.do  // rewrites the Stata results the R tests use
```

R:

```r
devtools::test("r")   # set AWF_BINS to the paper's data to include test-paper.R
```

The R tests include `test-stata.R`, which requires the R package to reproduce
the Stata command's estimates (to 1e-10), standard errors (to 1e-8), degrees
of freedom, and sample counts on 20 cases: stratified, clustered, poststratified,
unweighted, and jackknife designs, with subpopulations and each low-income
option. GitHub Actions runs `R CMD check` on Linux, macOS, and Windows, the
paper test, and the website build.

## Changes

### R package 0.1.0 (November 2026)

- First release of the R package in `r/`: `awf()` and
  `awf_contributions()`, with the same rules and results as the Stata
  command, and a pkgdown website.

### Stata 0.1.0 (November 2026)

Point estimates of W, C, P and I are the same as in 0.0.9 on the same
estimation sample. **Standard errors differ from 0.0.9** (see below).

Standard errors:

- Observations excluded by `if`/`in`, missing income, or income ≤ 0 are now
  treated as outside the subpopulation, as with `svy, subpop()`, instead of
  being dropped from the survey design.
- The standard error of I now accounts for the sampling variability of mean
  income ȳ (delta method from the joint survey variance of ȳ and mean 1/y).
  Version 0.0.9 treated ȳ as known.

Bug fixes:

- `awf ... if`/`in` no longer deletes the observations outside the sample
  from the data in memory.
- Existing variables named `W`, `C`, `P` or `I` are no longer overwritten,
  and no longer make `awf` stop with an error. `keepvars` refuses to
  overwrite variables it did not create.
- `bcp()` stops with an error when the chosen percentile is ≤ 0; 0.0.9
  silently dropped the observations it reported as bottom-coded.
- The `bcn()` warning reports the floor actually used (0.0.9 always printed
  "< 3").
- Returned results are no longer missing after `dotplot`, and the plot now
  shows contributions z/y against income, as in Figure 2.1 of the paper.
- Indices are computed in double instead of float precision.
- With replicate-weight designs (jackknife, BRR, bootstrap, SDR), replicate
  estimates are kept in double precision. Stata's `svy` keeps them in float
  unless they are saved as double, which moved standard errors in the 7th
  significant digit.
- Clear error messages when the data are not `svyset`, when z ≤ 0, or when
  `bcn()` and `bcp()` are combined.

New:

- Results are posted to `e(b)` and `e(V)`, so `lincom`, `nlcom` and `test`
  work after `awf`.
- New stored results: confidence intervals (`r(lb_*)`, `r(ub_*)`), mean
  income `r(ybar)`, sample counts (`r(N)`, `r(N_pop)`, `r(N_dropped)`,
  `r(N_bc)`), the floor `r(bc_value)`, and the weighted shares excluded or
  bottom-coded (`r(pct_dropped)`, `r(pct_bc)`).
- Warnings report the weighted share of the sample excluded or bottom-coded.
- Tests and reproduction scripts: `test/verify.do`, `test/awf_example.do`,
  `test/replicate_paper.do`.

Unchanged: observations with income ≤ 0 are still excluded by default. The
help file explains that the indices then describe the population with
positive income, and that the paper bottom-codes at $0.50 per day
(`bcn(0.5)`).

Repository:

- `data/` was removed because its redistribution rights are unclear; the
  examples use the paper's public binned data and `webuse` datasets.
- `help/welfarefactor.sthlp`, a stale copy of `help/awf.sthlp`, was removed.
- `awf.pkg` and `stata.toc` were fixed, and `.gitattributes` keeps text
  files with LF line endings.
