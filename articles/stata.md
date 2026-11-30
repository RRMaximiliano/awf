# Using awf in Stata

The Stata command `awf` estimates the same indices as the R function,
with the same rules. The two give the same results to numerical
precision.

## Install the command

``` stata
net install awf, from("https://raw.githubusercontent.com/rrmaximiliano/awf/main") replace
help awf
```

## Syntax

``` stata
awf varname [if] [in], z(#) [bcn(#) bcp(#) keepvars dotplot nonotes]
```

Declare the survey design with `svyset` before you run `awf`. The
command takes the weights, strata, clusters, and replicate weights from
the design. For unweighted data from a simple random sample, type
`svyset _n`.

Each Stata option has an R equivalent:

| Stata | R | Meaning |
|----|----|----|
| `z(#)` | `z =` | reference income |
| `bcn(#)` | `bcn =` | fixed floor for low incomes, the paper’s method |
| `bcp(#)` | `bcp =` | percentile floor, for sensitivity checks |
| `if`, `in` | `subset =` | subpopulation, estimated as a domain |
| `keepvars` | [`awf_contributions()`](https://www.rrmaximiliano.com/awf/reference/awf_contributions.md) | each observation’s contributions |
| `dotplot` | [`plot()`](https://rdrr.io/r/graphics/plot.default.html) of [`awf_contributions()`](https://www.rrmaximiliano.com/awf/reference/awf_contributions.md) | contributions against income |
| `svyset` | [`svydesign()`](https://rdrr.io/pkg/survey/man/svydesign.html), [`svrepdesign()`](https://rdrr.io/pkg/survey/man/svrepdesign.html) | survey design |

## Estimate the prosperity gap

``` stata
svyset psu [pw = weight], strata(stratum)

* All households, with the paper's floor of $0.50 per day
awf income, z(25) bcn(0.5)

* Urban households only
awf income if urban == 1, z(25) bcn(0.5)

* Use the stored and posted results
display r(mean_W) "  " r(se_W) "  [" r(lb_W) ", " r(ub_W) "]"
nlcom ln(_b[W])
```

## Stored results

`awf` stores these results in `r()`:

- `r(mean_X)`, `r(se_X)`, `r(lb_X)`, `r(ub_X)`, and `r(pval_X)`, for
  each index X = W, C, P, I
- `r(ybar)`, `r(z)`, `r(N)`, `r(N_pop)`, and `r(df)`
- `r(N_nonpos)`, `r(N_dropped)`, `r(pct_dropped)`, `r(N_bc)`,
  `r(pct_bc)`, and `r(bc_value)`
- the matrices `r(b)` and `r(V)`

It also posts `e(b)`, `e(V)`, `e(sample)`, and `e(df_r)`.

## Reproduce the paper in Stata

In the repository, `test/awf_example.do` recomputes the 71 published
values in `reference/paper_values.csv`. `test/replicate_paper.do`
compares the command with every value saved by the paper’s replication
package. Both scripts download their inputs the first time they run.
