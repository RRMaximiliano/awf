# Changelog

## awf 0.1.0

- First release of the R package. It ports the Stata command `awf`
  0.1.0.
- [`awf()`](https://www.rrmaximiliano.com/awf/reference/awf.md)
  estimates the indices W, C, P, and I of Kraay et al. (2023), with
  standard errors from the survey design.
- [`awf_contributions()`](https://www.rrmaximiliano.com/awf/reference/awf_contributions.md)
  returns each observation’s contribution to the indices.
- On 20 synthetic test cases, estimates, standard errors, and degrees of
  freedom match the Stata command. On the paper’s data, both versions
  reproduce 71 published values.
