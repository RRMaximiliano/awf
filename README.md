# awf

`awf` estimates the distribution-sensitive welfare, poverty, and inequality
indices of Kraay et al. (2023) in Stata and in R. The paper is
[A New Distribution Sensitive Index for Measuring Welfare, Poverty, and Inequality](https://doi.org/10.1596/1813-9450-10470),
World Bank Policy Research Working Paper 10470. The R package has a website at
<https://www.rrmaximiliano.com/awf/>.

For income `y` and a reference income `z`, `awf` estimates four indices:

| Index | Definition | Paper |
|---|---|---|
| W, welfare index | mean of z/y | Equation 1 |
| C, censored welfare index | mean of z/min(y, z) | Equation 2 |
| P, poverty index | C − 1 | Equation 3 |
| I, inequality index | mean of ȳ/y | Equation 6 |

W is the average factor by which incomes must be multiplied to reach `z`.
With `z` set to $25 per day in 2017 PPP dollars, W is the World Bank's
prosperity gap.

Standard errors follow the survey design. In Stata, declare the design with
`svyset`. In R, pass a design from `svydesign()` or `svrepdesign()`. The two
versions give the same estimates, standard errors, and degrees of freedom.

## Install

Stata:

```stata
net install awf, from("https://raw.githubusercontent.com/rrmaximiliano/awf/main") replace
```

R:

```r
# install.packages("pak")
pak::pak("rrmaximiliano/awf/r")
```

## Estimate the prosperity gap

Stata:

```stata
svyset psu [pw = weight], strata(stratum)
awf income_pc_day, z(25) bcn(0.5)
awf income_pc_day if urban == 1, z(25) bcn(0.5)
```

R:

```r
library(survey)
library(awf)
des <- svydesign(ids = ~psu, strata = ~stratum, weights = ~weight, data = hh)
awf(des, ~income_pc_day, z = 25, bcn = 0.5)
awf(des, ~income_pc_day, z = 25, bcn = 0.5, subset = urban == 1)
```

The indices divide by income, so zero and very low incomes need a floor.
Kraay et al. (2023) set every income below $0.50 per day to $0.50. Use
`bcn(0.5)` for income in 2017 PPP dollars per person per day. For income in
other units, convert the $0.50 floor into those units. Without a floor, `awf`
excludes incomes at or below zero. The `bcp` option sets the floor at a
percentile of income instead. Use it only to check how sensitive the results
are to the floor, because its standard errors treat the estimated floor as
fixed. For details, see `help awf` in Stata or `?awf` in R.

## Repository layout

| Path | Contents |
|---|---|
| `awf.pkg`, `stata.toc`, `src/`, `help/` | Stata command |
| `test/` | Stata tests and scripts that reproduce the paper |
| `r/` | R package and its pkgdown website |
| `reference/paper_values.csv` | 71 values published in the paper, which both versions check |

## Reproduce the paper

The paper uses the 2017-PPP global income distribution of Mahler, Yonzan, and
Lakner (2022), in 1,000 bins per country and year. It weights each bin by its
population and sets the floor at $0.50 per day. With the same data and
settings, both versions reproduce the published results:

- `test/awf_example.do` in Stata and the article
  [Reproducing Kraay et al. (2023)](https://www.rrmaximiliano.com/awf/articles/reproduce-paper.html)
  in R recompute the 71 values in `reference/paper_values.csv`. The values
  come from Tables 3.1, 3.2, and 4.1 and Sections 3.1 and 4.3. Each estimate
  rounds to the published value. For example, the global prosperity gap is
  10.8 in 1990 and 5.0 in 2019.
- `test/replicate_paper.do` compares the Stata command with all 10,560 index
  values saved by the paper's
  [replication package](https://reproducibility.worldbank.org/catalog/7).
  The values cover every country and global year at z = $2.15, $3.65, $6.85,
  and $25. The largest relative difference is 1.2e-7, which is the precision
  of the float values that the package stores.

The scripts download their inputs, about 150 MB, the first time they run.

## Run the tests

Run the Stata scripts from the repository root:

```stata
do test/verify.do          // estimates, standard errors, and options on synthetic data
do test/awf_example.do     // the 71 published values
do test/replicate_paper.do // the paper's replication package
do test/make_reference.do  // rewrites the Stata results that the R tests use
```

Run the R tests:

```r
devtools::test("r")
```

To include `test-paper.R`, set the environment variable `AWF_BINS` to the
path of the paper's data file. The R tests require the R package to match the
Stata command in two ways:

- `test-stata.R` compares 20 cases on synthetic data. The cases cover
  stratified, clustered, poststratified, unweighted, and jackknife designs,
  subpopulations, and each low-income option. Estimates match to 1e-10 and
  standard errors to 1e-8. Degrees of freedom and sample counts match
  exactly.
- `test-paper.R` compares the 71 published values on the paper's data.
  Estimates and standard errors match to 1e-10.

GitHub Actions runs `R CMD check` on Linux, macOS, and Windows. It also runs
`test-paper.R` and builds the website.

## Changes

### R package 0.1.0 (November 2026)

- First release of the R package in `r/`, with `awf()` and
  `awf_contributions()`. They follow the same rules as the Stata command and
  give the same results.

### Stata 0.1.0 (November 2026)

Point estimates of W, C, P, and I are the same as in version 0.0.9 on the
same estimation sample. **Standard errors differ from version 0.0.9.**

Standard errors:

- Observations outside the sample are now treated as outside the
  subpopulation, as `svy, subpop()` does. Version 0.0.9 dropped them from the
  survey design. This applies to observations excluded by `if` or `in`, and
  to observations with missing or nonpositive income.
- The standard error of I now accounts for the sampling variability of mean
  income ȳ, by the delta method. Version 0.0.9 treated ȳ as known.
- With replicate weights, replicate estimates are kept in double precision.
  By default, Stata's `svy` keeps them in float precision, which changed
  standard errors in the seventh significant digit.
- A stratum with a single sampling unit gives missing standard errors, as
  `svy` does. Version 0.0.9 reported zero.

Bug fixes:

- `awf ... if` and `awf ... in` no longer delete observations from the data
  in memory.
- `awf` no longer overwrites existing variables named `W`, `C`, `P`, or `I`.
  `keepvars` refuses to overwrite variables that `awf` did not create.
- An `if` condition that uses `r()` results now selects the intended
  observations.
- Observations that `svy` cannot use no longer affect the `bcp()` floor, the
  counts, or `keepvars`. These include observations with missing design
  variables, and zero-weight observations under linearization.
- `bcp()` uses the weights that `svy` estimates with, including stage-level
  weights and poststratification. `bcp()` is not available with calibrated
  weights from `svyset`'s `rake()` or `regress()` options.
- The `bcp()` floor is kept at full precision. Rounding had moved
  observations at the percentile across the floor.
- `bcp()` stops with an error when the percentile is zero or negative.
  Version 0.0.9 dropped those observations but reported them as
  bottom-coded.
- The `bcn()` warning reports the floor that was used. Version 0.0.9 always
  printed "< 3".
- Returned results are no longer missing after `dotplot`. The plot now shows
  each contribution z/y against income, as in Figure 2.1 of the paper.
- Indices are computed in double precision instead of float.
- `awf` gives a clear error when the data are not `svyset`, when z is not
  positive, or when `bcn()` and `bcp()` are combined.

New features:

- Results are posted to `e(b)` and `e(V)`, so `lincom`, `nlcom`, and `test`
  work after `awf`.
- New stored results include confidence intervals (`r(lb_*)` and `r(ub_*)`),
  mean income `r(ybar)`, and sample counts (`r(N)`, `r(N_pop)`,
  `r(N_dropped)`, and `r(N_bc)`). They also include the floor `r(bc_value)`
  and the weighted shares excluded or bottom-coded (`r(pct_dropped)` and
  `r(pct_bc)`).
- Warnings report the weighted share of the sample that was excluded or
  bottom-coded.
- The repository has tests and scripts that reproduce the paper:
  `test/verify.do`, `test/awf_example.do`, and `test/replicate_paper.do`.

Unchanged behavior: by default, observations with income at or below zero are
still excluded. The help file explains that the indices then describe the
population with positive income. It recommends the paper's floor,
`bcn(0.5)`.

Repository changes:

- `data/` was removed because its redistribution rights are unclear. The
  examples use the paper's public data and `webuse` datasets.
- `help/welfarefactor.sthlp`, a stale copy of `help/awf.sthlp`, was removed.
- `awf.pkg` and `stata.toc` were fixed. `.gitattributes` keeps text files
  with LF line endings.
