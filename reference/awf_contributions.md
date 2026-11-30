# Individual contributions to the indices

Returns each observation's contribution to W, C, P, and I. It applies
the same estimation sample and floor as
[`awf()`](https://www.rrmaximiliano.com/awf/reference/awf.md). The
weighted means of the columns `W`, `C`, `P`, and `I` over the estimation
sample are the indices. It is the R equivalent of the `keepvars` option
of the Stata command.

## Usage

``` r
awf_contributions(
  design,
  y,
  z,
  bcn = NULL,
  bcp = NULL,
  subset = NULL,
  weights = NULL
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

## Value

A data frame with one row for each row of the design's data, in the same
order. The columns are `z`, `y` (income after the floor), `censored`
(\\\min(y, z)\\), `W`, `C`, `P`, `I`, and `in_sample`. Contributions are
`NA` outside the estimation sample.

## Examples

``` r
d <- data.frame(income = c(5, 10, 20, 40, 0), weight = c(1, 2, 1, 1, 1))
awf_contributions(d, ~income, z = 25, bcn = 1, weights = ~weight)
#>    z  y censored      W     C     P          I in_sample
#> 1 25  5        5  5.000  5.00  4.00  2.8666667      TRUE
#> 2 25 10       10  2.500  2.50  1.50  1.4333333      TRUE
#> 3 25 20       20  1.250  1.25  0.25  0.7166667      TRUE
#> 4 25 40       25  0.625  1.00  0.00  0.3583333      TRUE
#> 5 25  1        1 25.000 25.00 24.00 14.3333333      TRUE
```
