*! version 0.1.0 29nov2026 Average Welfare Factor
*! Kraay, Lakner, Ozler, Decerf, Jolliffe, Sterck and Yonzan (2023),
*! "A New Distribution Sensitive Index for Measuring Welfare, Poverty, and
*! Inequality", World Bank Policy Research Working Paper 10470.

capture program drop awf
program define awf, rclass
  version 12
  syntax varname(numeric) [if] [in],      ///
    z(real)                               ///
    [                                     ///
    NONOTES                               ///
    KEEPvars                              ///
    DOTplot                               ///
    BCN(numlist max=1 >0)                 ///
    BCP(numlist max=1 >0 <100)            ///
    ]

  * Mark the sample first: if/in may refer to r() results of the caller,
  * which the svyset query below overwrites.
  marksample touse0

  * ---------------------------------------------------------------------------
  * Checks
  * ---------------------------------------------------------------------------
  if `z' <= 0 {
    display as error "z() must be a positive number."
    exit 198
  }

  if "`bcn'" != "" & "`bcp'" != "" {
    display as error "bcn() and bcp() cannot be specified together."
    exit 198
  }

  quietly svyset
  if `"`r(settings)'"' == ", clear" {
    display as error "data not set up for svy; declare the survey design with {help svyset}."
    display as error "For unweighted data from a simple random sample, type {cmd:svyset _n}."
    exit 119
  }
  local wvar "`r(wvar)'"
  local vce  "`r(vce)'"
  local singleunit "`r(singleunit)'"
  local postvar "`r(poststrata)'"
  local postwt  "`r(postweight)'"
  local calib   "`r(rake)'`r(regress)'"
  local stagewts ""
  if "`r(stages_wt)'" != "" {
    forvalues k = 1/`r(stages_wt)' {
      if "`r(weight`k')'" != "" local stagewts "`stagewts' `r(weight`k')'"
    }
  }
  if "`wvar'`stagewts'`postvar'" != "" local weight_label "weighted"
  else                                 local weight_label "unweighted"

  * keepvars must not overwrite variables that awf did not create
  local newvars "Z W censored C P I"
  if "`keepvars'" != "" {
    foreach v of local newvars {
      capture confirm variable `v', exact
      if !_rc {
        local owner : char `v'[awf]
        if "`owner'" != "1" {
          display as error "variable {bf:`v'} already exists and was not created by awf;"
          display as error "rename or drop it before specifying keepvars."
          exit 110
        }
      }
    }
  }

  * ---------------------------------------------------------------------------
  * Sample and bottom coding
  * ---------------------------------------------------------------------------
  * touse0: observations selected by if/in with nonmissing income
  * touse : observations used in estimation (the subpopulation)
  if "`bcp'" != "" & "`calib'" != "" {
    display as error "bcp() cannot be combined with calibrated weights (svyset rake() or regress());"
    display as error "use an absolute floor in bcn()."
    exit 198
  }

  * Exclude observations that svy cannot use (missing weights, strata or
  * PSUs) before anything, including the bcp() percentile, is computed.
  svymarkout `touse0'

  * The sampling weight svy estimates with: the pweight times any stage-level
  * weights. With linearization, svy leaves zero-weight observations out of
  * the subpopulation; with replicate weights they can still enter the
  * replicates, so they are kept.
  tempvar wfin
  quietly gen double `wfin' = 1
  foreach v in `wvar' `stagewts' {
    quietly replace `wfin' = `wfin' * `v'
  }
  if inlist("`vce'", "", "linearized") {
    quietly replace `touse0' = 0 if `wfin' == 0
  }

  * Weights for the bcp() percentile and the reported shares: the weights svy
  * estimates with. With poststratification, svy rescales the sampling
  * weights within each poststratum to the postweight() total over all
  * observations in the design. With calibration (rake() or regress()) the
  * calibrated weights are not available, so shares are not reported.
  local wexp ""
  if "`postvar'" != "" {
    tempvar indesign wtot wps
    quietly {
      gen byte `indesign' = 1
      svymarkout `indesign'
      replace `wfin' = `wfin' * `indesign'
      egen double `wtot' = total(`wfin'), by(`postvar')
      gen double `wps' = `wfin' * `postwt' / `wtot'
    }
    local wexp "[aw = `wps']"
  }
  else if "`wvar'`stagewts'" != "" local wexp "[aw = `wfin']"
  tempvar touse y flag
  quietly gen byte `touse' = `touse0'

  quietly count if `touse0'
  local N_in = r(N)
  if `N_in' == 0 error 2000

  quietly gen double `y' = `varlist' if `touse0'

  quietly count if `touse0' & `y' <= 0
  local N_nonpos = r(N)

  * The floor is kept in a scalar: a local macro would round it to about 16
  * digits and could move observations at the percentile across it.
  tempname bcv
  scalar `bcv' = .
  local N_bc      = 0
  local N_dropped = 0
  local share     = 0

  if "`bcn'" != "" scalar `bcv' = `bcn'

  if "`bcp'" != "" {
    quietly _pctile `y' `wexp' if `touse0', p(`bcp')
    scalar `bcv' = r(r1)
    if scalar(`bcv') <= 0 {
      display as error "Percentile `bcp' of {it:`varlist'} is `=scalar(`bcv')', so it cannot be used to bottom-code."
      display as error "Specify a higher percentile in bcp(), or an absolute floor in bcn()."
      exit 498
    }
  }

  if scalar(`bcv') < . {
    quietly gen byte `flag' = `y' < scalar(`bcv') if `touse0'
    quietly count if `touse0' & `flag'
    local N_bc = r(N)
    quietly summarize `flag' `wexp' if `touse0', meanonly
    local share = 100 * r(mean)
    quietly replace `y' = scalar(`bcv') if `touse0' & `flag'
  }
  else if `N_nonpos' > 0 {
    quietly gen byte `flag' = `y' <= 0 if `touse0'
    quietly summarize `flag' `wexp' if `touse0', meanonly
    local share = 100 * r(mean)
    quietly replace `touse' = 0 if `flag'
    local N_dropped = `N_nonpos'
  }

  if "`calib'" != "" local share = .
  if missing(`share') local sharetxt ""
  else local sharetxt " (`: display %4.2f `share''% of the `weight_label' sample)"

  quietly count if `touse'
  if r(N) == 0 error 2000

  * ---------------------------------------------------------------------------
  * Individual contributions
  * ---------------------------------------------------------------------------
  * Observations outside the estimation sample are set to zero and excluded
  * through svy, subpop() so that the full survey design enters the variance.
  tempvar W C P yinv esample
  quietly {
    gen double `W'    = `z' / `y'                  if `touse'
    gen double `C'    = `z' / min(`y', `z')        if `touse'
    gen double `P'    = `C' - 1                    if `touse'
    gen double `yinv' = 1 / `y'                    if `touse'
    foreach v in `W' `C' `P' `yinv' `y' {
      replace `v' = 0 if !`touse'
    }
  }

  * W, C, P are means of individual contributions. I = ybar * mean(1/y);
  * its variance is obtained by the delta method from the joint survey
  * variance of ybar and mean(1/y).
  * Replicate-weight designs: svy keeps replicate estimates in float precision
  * unless they are saved as double, which moves standard errors in the 7th
  * significant digit.
  local svyopts "subpop(`touse')"
  if !inlist("`vce'", "", "linearized") {
    tempfile reps
    local svyopts "`svyopts' saving(`reps', double)"
  }
  quietly svy, `svyopts': mean `W' `C' `P' `y' `yinv'

  tempname b0 V0 G b V ybar
  matrix `b0' = e(b)
  matrix `V0' = e(V)
  scalar `ybar' = `b0'[1,4]
  local df    = e(df_r)
  local N_sub = e(N_sub)
  local N_pop = e(N_subpop)
  local N_des = e(N)
  quietly gen byte `esample' = e(sample) & `touse'
  * With singleunit(missing), svy cannot estimate the variance when a stratum
  * has a single sampling unit; it leaves e(V) at zero and sets e(singleton).
  local novar = e(singleton) == 1 & inlist("`singleunit'", "", "missing")

  matrix `G' = (1,0,0,0,0 \ 0,1,0,0,0 \ 0,0,1,0,0 \ 0,0,0,0,0)
  matrix `G'[4,4] = `b0'[1,5]
  matrix `G'[4,5] = `b0'[1,4]
  matrix `b' = (`b0'[1,1], `b0'[1,2], `b0'[1,3], `b0'[1,4] * `b0'[1,5])
  matrix `V' = `G' * `V0' * `G''
  * The variance of I can come out marginally negative from rounding when it
  * is zero (for example, when y takes two values); it is never negative.
  if `V'[4,4] < 0 matrix `V'[4,4] = 0
  matrix colnames `b' = W C P I
  matrix colnames `V' = W C P I
  matrix rownames `V' = W C P I

  tempname bpost Vpost
  matrix `bpost' = `b'
  matrix `Vpost' = `V'
  if `novar' {
    matrix `V' = J(4, 4, .)
    matrix colnames `V' = W C P I
    matrix rownames `V' = W C P I
    local Vpost "."
  }
  awf_post `bpost' `Vpost' `esample' `N_sub' `df' `varlist' `z' `ybar' `N_pop' `N_des'

  * ---------------------------------------------------------------------------
  * Display
  * ---------------------------------------------------------------------------
  display _newline as text "Distribution-sensitive indices of Kraay et al. (2023)"
  display as text "Income variable: " as result "`varlist'" ///
    _col(49) as text "Number of obs" _col(67) "= " as result %10.0fc `N_sub'
  display as text "Reference income z = " as result `z' ///
    _col(49) as text "Population size" _col(67) "= " as result %10.0fc `N_pop'
  display as text "Mean income (ybar) = " as result %-12.0g scalar(`ybar') ///
    _col(49) as text "Design df" _col(67) "= " as result %10.0fc `df'
  display ""
  ereturn display
  if `novar' {
    display as error "Note: standard errors cannot be estimated because a stratum has a single sampling unit;"
    display as error "see the singleunit() option of {help svyset}."
  }

  if "`nonotes'" == "" {
    local url "https://documents.worldbank.org/en/publication/documents-reports/documentdetail/099934305302318791/idu0325015fc0a4d6046420afe405cb6b6a87b0b"
    display as text "W: welfare index, mean of z/y (Equation 1)"
    display as text "C: censored welfare index, mean of z/min(y,z) (Equation 2)"
    display as text "P: poverty index, C - 1 (Equation 3)"
    display as text "I: inequality index, mean of ybar/y (Equation 6); W = (z/ybar) x I"
    display as text `"See Section 2 of {browse "`url'":Kraay et al. (2023)} for their properties and interpretation."'
    display as text "Standard errors follow the survey design; the one for I also accounts for"
    display as text "the estimation of ybar."
  }

  if `N_dropped' > 0 {
    display as error _newline "Warning: `N_dropped' observations`sharetxt' have {it:`varlist'} <= 0" ///
      _newline "and were excluded from the analysis, so the indices describe the population with positive {it:`varlist'}." ///
      _newline "To keep them, bottom-code {it:`varlist'} with bcn() (an absolute floor; Kraay et al. 2023 use \$0.50/day in 2017 PPP)" ///
      _newline "or bcp() (a percentile)."
  }

  if "`bcn'" != "" & `N_bc' > 0 {
    display as error _newline "Warning: `N_bc' observations`sharetxt' have {it:`varlist'} < `=scalar(`bcv')'," ///
      _newline "including `N_nonpos' with {it:`varlist'} <= 0; all of them were bottom-coded to `=scalar(`bcv')'."
  }

  if "`bcp'" != "" & `N_bc' > 0 {
    display as error _newline "Warning: `N_bc' observations`sharetxt' have {it:`varlist'} < `=scalar(`bcv')'," ///
      _newline "including `N_nonpos' with {it:`varlist'} <= 0; all of them were bottom-coded to `=scalar(`bcv')'," ///
      _newline "which is percentile `bcp' of the `weight_label' distribution of {it:`varlist'}." ///
      _newline "The floor is estimated from the sample but treated as fixed in the standard errors."
  }

  * ---------------------------------------------------------------------------
  * Optional outputs (before returning r(), which later r-class calls would clear)
  * ---------------------------------------------------------------------------
  if "`dotplot'" != "" {
    local lbl : variable label `varlist'
    if `"`lbl'"' == "" local lbl "`varlist'"
    twoway scatter `W' `y' if `touse', msize(small)            ///
      ytitle("Individual contribution z/y") xtitle(`"`lbl'"')    ///
      title("Individual contribution (ratio)" `"as a function of `lbl'"', size(medsmall))
  }

  if "`keepvars'" != "" {
    foreach v of local newvars {
      capture drop `v'
    }
    quietly {
      gen double Z        = `z'                  if `touse'
      gen double W        = `W'                  if `touse'
      gen double censored = min(`y', `z')        if `touse'
      gen double C        = `C'                  if `touse'
      gen double P        = `P'                  if `touse'
      gen double I        = scalar(`ybar') / `y' if `touse'
    }
    label var Z         "Reference income z"
    label var W         "Welfare index contribution z/y"
    label var censored  "Income censored at z (after bottom coding)"
    label var C         "Censored welfare index contribution z/min(y,z)"
    label var P         "Poverty index contribution (C - 1)"
    label var I         "Inequality index contribution ybar/y"
    foreach v of local newvars {
      char `v'[awf] 1
    }
  }

  * ---------------------------------------------------------------------------
  * Returned results
  * ---------------------------------------------------------------------------
  if missing(`df') local crit = invnormal(0.975)
  else             local crit = invttail(`df', 0.025)

  tempname m se
  local i = 1
  foreach index in W C P I {
    scalar `m'  = `b'[1,`i']
    scalar `se' = sqrt(`V'[`i',`i'])
    return scalar mean_`index' = scalar(`m')
    return scalar se_`index'   = scalar(`se')
    return scalar lb_`index'   = scalar(`m') - `crit' * scalar(`se')
    return scalar ub_`index'   = scalar(`m') + `crit' * scalar(`se')
    if missing(`df') return scalar pval_`index' = 2 * normal(-abs(scalar(`m') / scalar(`se')))
    else             return scalar pval_`index' = 2 * ttail(`df', abs(scalar(`m') / scalar(`se')))
    local ++i
  }
  return scalar z         = `z'
  return scalar ybar      = scalar(`ybar')
  return scalar N         = `N_sub'
  return scalar N_pop     = `N_pop'
  return scalar df        = `df'
  return scalar N_nonpos  = `N_nonpos'
  return scalar N_dropped = `N_dropped'
  return scalar N_bc      = `N_bc'
  if `N_dropped' > 0 return scalar pct_dropped = `share'
  else               return scalar pct_dropped = 0
  if `N_bc' > 0      return scalar pct_bc      = `share'
  else               return scalar pct_bc      = 0
  return scalar bc_value  = scalar(`bcv')
  return matrix b         = `b', copy
  return matrix V         = `V', copy
end

* Posts the indices as estimation results.
capture program drop awf_post
program define awf_post, eclass
  version 12
  args b V esample N df depvar z ybar N_pop N_design
  if missing(`df') local dofopt ""
  else              local dofopt "dof(`df')"
  if "`V'" == "." local V ""
  ereturn post `b' `V', esample(`esample') obs(`N') `dofopt' depname(`depvar')
  ereturn scalar z        = `z'
  ereturn scalar ybar     = scalar(`ybar')
  ereturn scalar N_pop    = `N_pop'
  ereturn scalar N_design = `N_design'
  ereturn local cmd     "awf"
  ereturn local depvar  "`depvar'"
  ereturn local title   "Distribution-sensitive indices (Kraay et al. 2023)"
end
