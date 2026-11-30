* ------------------------------------------------------------------------------
* make_reference.do: write Stata reference results for the R package tests
*
* Creates synthetic survey data and runs awf on a set of cases covering the
* survey designs and options. Writes, at full precision:
*   r/tests/testthat/fixtures/survey.csv     the synthetic data
*   r/tests/testthat/fixtures/stata_awf.csv  awf's results for every case
* The R tests (test-stata.R) must reproduce these results.
*
* Run from the repository root:  do test/make_reference.do
* ------------------------------------------------------------------------------
clear all
set more off
set seed 20261129
adopath ++ "src"
discard

local out "r/tests/testthat/fixtures"
capture mkdir "`out'"

* ------------------------------------------------------------------------------
* Synthetic data
*   y      log-normal income with zeros, negatives, missing values and ties
*   wt     integer survey weights (ties make weighted percentiles land exactly
*          on cumulative weights, which tests Stata's averaging rule)
*   psu    100 PSUs in 10 strata; jk1-jk10 delete-one-stratum jackknife weights
* ------------------------------------------------------------------------------
set obs 2000
gen long   id  = _n
gen double y   = round(exp(rnormal(5, 1)), 0.01)
replace    y   = 0          in 1/15
replace    y   = -5         in 16/20
replace    y   = .          in 21/30
replace    y   = 150        in 31/60
gen double wt  = runiformint(1, 5)
gen long   psu = ceil(_n / 20)
gen byte   str = mod(psu, 10)
gen byte   grp = mod(_n, 3)
gen double wfrac = wt * 0.1 + 0.05 * (mod(_n, 7) == 0)
gen double pstot = cond(grp == 0, 3000, cond(grp == 1, 2000, 4000))
gen double wz    = cond(mod(_n, 97) == 0, 0, wt)
forvalues r = 1/10 {
  gen double jk`r' = wt * (str != `r' - 1) * 10 / 9
}
sort id
export delimited id y wt wfrac pstot wz psu str grp jk* using "`out'/survey.csv", replace

* Run every case on the data as read back from the CSV, so that Stata and R
* use exactly the same values.
import delimited "`out'/survey.csv", clear asdouble
sort id

* ------------------------------------------------------------------------------
* Cases
* ------------------------------------------------------------------------------
tempname post
tempfile res
postfile `post' str24 case str60 design str80 options str1 index ///
  double(estimate se) double(df n n_pop ybar bc_value n_bc pct_bc n_dropped pct_dropped) ///
  using `res'

capture program drop run_case
program define run_case
  args post case design options
  quietly awf y `options' nonotes
  local i = 1
  foreach x in W C P I {
    post `post' ("`case'") ("`design'") (`"`options'"') ("`x'") ///
      (r(mean_`x')) (r(se_`x')) (r(df)) (r(N)) (r(N_pop)) (r(ybar)) ///
      (r(bc_value)) (r(N_bc)) (r(pct_bc)) (r(N_dropped)) (r(pct_dropped))
  }
end

* Stratified cluster design with weights
svyset psu [pw = wt], strata(str)
run_case `post' "strat_default"   "psu [pw=wt], strata(str)" ", z(300)"
run_case `post' "strat_if"        "psu [pw=wt], strata(str)" "if grp == 1, z(300)"
run_case `post' "strat_bcn"       "psu [pw=wt], strata(str)" ", z(300) bcn(40)"
run_case `post' "strat_bcp5"      "psu [pw=wt], strata(str)" ", z(300) bcp(5)"
run_case `post' "strat_bcp50"     "psu [pw=wt], strata(str)" ", z(300) bcp(50)"
run_case `post' "strat_if_bcp10"  "psu [pw=wt], strata(str)" "if grp != 2, z(120) bcp(10)"
run_case `post' "strat_z_low"     "psu [pw=wt], strata(str)" ", z(20) bcn(1)"
* A subpopulation inside 3 of the 10 strata: Stata omits the other strata
* from the degrees of freedom
run_case `post' "strat_if_strata" "psu [pw=wt], strata(str)" "if str <= 2 | (str == 5 & grp == 1), z(300)"

* Fractional weights, for the weighted percentile rule
svyset psu [pw = wfrac], strata(str)
run_case `post' "frac_bcp25"      "psu [pw=wfrac], strata(str)" ", z(300) bcp(25)"
run_case `post' "frac_bcp50"      "psu [pw=wfrac], strata(str)" ", z(300) bcp(50)"

* Poststratification: the bcp() floor and shares use the poststratified
* weights, as svy's estimates do
svyset psu [pw = wt], strata(str) poststrata(grp) postweight(pstot)
run_case `post' "ps_bcp5"         "psu [pw=wt], strata(str) poststrata(grp) postweight(pstot)" ", z(300) bcp(5)"
run_case `post' "ps_bcn_if"       "psu [pw=wt], strata(str) poststrata(grp) postweight(pstot)" "if grp != 1, z(300) bcn(40)"

* Clusters, no strata
svyset psu [pw = wt]
run_case `post' "clus_default"    "psu [pw=wt]" ", z(300)"
run_case `post' "clus_bcn_if"     "psu [pw=wt]" "if grp == 0, z(300) bcn(10)"

* Unweighted simple random sample
svyset _n
run_case `post' "srs_default"     "_n" ", z(300)"
run_case `post' "srs_bcp10"       "_n" ", z(300) bcp(10)"
run_case `post' "srs_bcp50"       "_n" ", z(300) bcp(50)"

* Jackknife replicate weights
svyset [pw = wt], jkrweight(jk*) vce(jackknife) mse
run_case `post' "jk_default"      "[pw=wt], jkrweight(jk*) vce(jackknife) mse" ", z(300)"
run_case `post' "jk_bcn_if"       "[pw=wt], jkrweight(jk*) vce(jackknife) mse" "if grp == 1, z(300) bcn(40)"

* Jackknife with zero full-sample weights on some rows that keep positive
* replicate weights: they enter the replicates but are not counted in N
svyset [pw = wz], jkrweight(jk*) vce(jackknife) mse
run_case `post' "jk_zero_bcp5"    "[pw=wz], jkrweight(jk*) vce(jackknife) mse" ", z(300) bcp(5)"

postclose `post'

use `res', clear
export delimited using "`out'/stata_awf.csv", replace

preserve
  import delimited "`out'/stata_awf.csv", clear asdouble stringcols(1 2 3 4)
  rename (estimate se) (est_csv se_csv)
  keep case index est_csv se_csv
  tempfile chk
  save `chk'
restore
merge 1:1 case index using `chk', assert(match) nogenerate
assert reldif(estimate, est_csv) < 1e-14 & reldif(se, se_csv) < 1e-14
display as result "Wrote " _N " reference results to `out'/stata_awf.csv"
