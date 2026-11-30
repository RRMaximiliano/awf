# awf

`awf` is a Stata command for the distribution-sensitive indices of
[Kraay et al. (2023)](https://documents.worldbank.org/en/publication/documents-reports/documentdetail/099934305302318791/idu0325015fc0a4d6046420afe405cb6b6a87b0b),
"A New Distribution Sensitive Index for Measuring Welfare, Poverty, and
Inequality" (World Bank Policy Research Working Paper 10470).

For income `y` and reference income `z`, it estimates:

| Index | Definition | Paper |
|---|---|---|
| W, welfare index | mean of z/y | Eq. (1) |
| C, censored welfare index | mean of z/min(y, z) | Eq. (2) |
| P, poverty index | C − 1 | Eq. (3) |
| I, inequality index | mean of ȳ/y | Eq. (6) |

With `z` = $25 per day (2017 PPP), W is the World Bank's prosperity gap.
Estimates and standard errors use the survey design declared with `svyset`.

## Installation

```stata
net install awf, from("https://raw.githubusercontent.com/rrmaximiliano/awf/main") replace
```

## Example

```stata
svyset psu [pw = weight], strata(stratum)
awf income_pc_day, z(25) bcn(0.5)      // paper's $0.50/day floor
```

Incomes at or below zero are excluded unless they are bottom-coded with
`bcn()` (an absolute floor) or `bcp()` (a percentile). See `help awf`.

## Reproducing the paper

With the paper's data (the 2017-PPP 1000-bin global distribution of Mahler,
Yonzan and Lakner 2022) and settings (population weights, `bcn(0.5)`), `awf`
reproduces the published results:

- `test/awf_example.do` recomputes 71 values printed in Tables 3.1, 3.2 and
  4.1 and Sections 3.1 and 4.3, and checks that each rounds to the published
  value. For example, the global prosperity gap is 10.8 in 1990 and 5.0 in 2019.
- `test/replicate_paper.do` compares `awf` with all 10,560 index values saved
  by the paper's [replication package](https://reproducibility.worldbank.org/catalog/7)
  (every country and global year, at z = $2.15, $3.65, $6.85 and $25). The
  largest relative difference is 1.2e-7, the precision of the package's
  float storage.

Both scripts download their inputs on first use (about 150 MB).

## Tests

`test/verify.do` checks the estimates against the paper's formulas, the
standard errors against Stata's `svy` estimators, and the results against the
formulas in the paper's replication code, using synthetic data. Run the
scripts from the repository root:

```stata
do test/verify.do
do test/awf_example.do
do test/replicate_paper.do
```
