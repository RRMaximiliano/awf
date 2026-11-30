# Methods for awf results

Methods for awf results

## Usage

``` r
# S3 method for class 'awf'
print(x, digits = 4, ...)

# S3 method for class 'awf'
coef(object, ...)

# S3 method for class 'awf'
vcov(object, ...)

# S3 method for class 'awf'
confint(object, parm, level = 0.95, ...)

# S3 method for class 'awf'
as.data.frame(x, row.names = NULL, optional = FALSE, ...)
```

## Arguments

- x, object:

  An object returned by
  [`awf()`](https://www.rrmaximiliano.com/awf/reference/awf.md).

- digits:

  Number of significant digits to print.

- ...:

  Ignored.

- parm:

  The indices for which to return intervals, as names or positions.

- level:

  Confidence level.

- row.names, optional:

  Ignored.

## Value

[`coef()`](https://rdrr.io/r/stats/coef.html) returns a named vector of
the four indices. [`vcov()`](https://rdrr.io/r/stats/vcov.html) returns
their variance matrix.
[`confint()`](https://rdrr.io/r/stats/confint.html) returns a matrix of
confidence intervals.
[`as.data.frame()`](https://rdrr.io/r/base/as.data.frame.html) returns
the table of estimates.
