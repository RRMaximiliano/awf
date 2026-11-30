# awf 0.1.0

* First release of the R package, a port of the Stata command `awf` 0.1.0.
* `awf()` estimates the indices W, C, P, and I of Kraay et al. (2023) with
  standard errors from the survey design; `awf_contributions()` returns each
  observation's contribution.
* Estimates, standard errors, and degrees of freedom match the Stata command
  on 19 test cases, and both reproduce 71 published values of the paper.
