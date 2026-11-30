* ------------------------------------------------------------------------------
* verify.do: correctness tests for awf
*
* Checks awf against hand computations of Equations (1), (2), (3) and (6) of
* Kraay et al. (2023), against Stata's own svy estimators for the standard
* errors, and against the formulas in the paper's replication code
* (01-do/01b-Country-Data-Main.do). Uses synthetic data only.
*
* Run from the repository root:  do test/verify.do
* Every check is an -assert-; the do-file stops at the first failure.
* ------------------------------------------------------------------------------
clear all
set more off
set seed 20261129
adopath ++ "src"
discard

local tol 1e-10

* ------------------------------------------------------------------------------
* Synthetic survey: log-normal income, 100 PSUs in 10 strata, integer weights
* ------------------------------------------------------------------------------
program define make_survey
  clear
  set obs 2000
  gen long   id  = _n
  gen double y   = exp(rnormal(5, 1))
  gen double wt  = runiformint(1, 5)
  gen long   psu = ceil(_n / 20)
  gen byte   str = mod(psu, 10)
  sort id
  svyset psu [pw = wt], strata(str)
end

* ------------------------------------------------------------------------------
* 1. Point estimates equal Equations (1), (2), (3), (6); identity W = (z/ybar) I
* ------------------------------------------------------------------------------
make_survey
local z = 300
gen double w_i = `z' / y
gen double c_i = `z' / min(y, `z')
summarize y [aw = wt], meanonly
local ybar = r(mean)
gen double i_i = `ybar' / y
foreach v in w c i {
  summarize `v'_i [aw = wt], meanonly
  local h_`v' = r(mean)
}

awf y, z(`z') nonotes
assert reldif(r(mean_W), `h_w')     < `tol'
assert reldif(r(mean_C), `h_c')     < `tol'
assert reldif(r(mean_P), `h_c' - 1) < `tol'
assert reldif(r(mean_I), `h_i')     < `tol'
assert reldif(r(ybar),   `ybar')    < `tol'
assert reldif(r(mean_W), `z' / r(ybar) * r(mean_I)) < `tol'
assert r(N) == 2000 & r(N_dropped) == 0 & r(N_bc) == 0
display as result "PASS 1: point estimates match Equations (1), (2), (3), (6)"

* ------------------------------------------------------------------------------
* 2. Standard errors: W, C, P from svy: mean; I by delta method (nlcom)
* ------------------------------------------------------------------------------
local se_W = r(se_W)
local se_C = r(se_C)
local se_P = r(se_P)
local se_I = r(se_I)
quietly svy: mean w_i c_i
assert reldif(`se_W', _se[w_i]) < `tol'
assert reldif(`se_C', _se[c_i]) < `tol'
assert reldif(`se_P', _se[c_i]) < `tol'
gen double inv = 1 / y
quietly svy: mean y inv
quietly nlcom (I: _b[y] * _b[inv])
matrix nV = r(V)
assert reldif(`se_I', sqrt(nV[1,1])) < 1e-8
display as result "PASS 2: standard errors match svy: mean and the delta method"

* ------------------------------------------------------------------------------
* 3. if/in keeps the data intact and uses svy, subpop()
* ------------------------------------------------------------------------------
make_survey
datasignature
local sig0 = r(datasignature)
gen byte sub = id <= 1000
gen double w_i = 300 / y
quietly svy, subpop(sub): mean w_i
local b_sub  = _b[w_i]
local se_sub = _se[w_i]
drop sub w_i
awf y if id <= 1000, z(300) nonotes
assert reldif(r(mean_W), `b_sub')  < `tol'
assert reldif(r(se_W),   `se_sub') < `tol'
assert r(N) == 1000
datasignature
assert "`r(datasignature)'" == "`sig0'"
awf y in 1/1000, z(300) nonotes
assert reldif(r(mean_W), `b_sub') < `tol'
datasignature
assert "`r(datasignature)'" == "`sig0'"
display as result "PASS 3: if/in leave the data unchanged and match svy, subpop()"

* ------------------------------------------------------------------------------
* 4. User variables named W, C, P, I are never touched
* ------------------------------------------------------------------------------
make_survey
gen W = 999
gen C = 999
gen P = 999
gen I = 999
awf y, z(300) nonotes
assert W == 999 & C == 999 & P == 999 & I == 999
capture awf y, z(300) nonotes keepvars
assert _rc == 110
assert W == 999
drop W C P I
awf y, z(300) nonotes keepvars
local mW = r(mean_W)
summarize W [aw = wt], meanonly
assert reldif(r(mean), `mW') < `tol'
awf y, z(300) nonotes keepvars        // re-running replaces awf's own variables
confirm variable Z W censored C P I
display as result "PASS 4: user variables protected; keepvars can be re-run"

* ------------------------------------------------------------------------------
* 5. Default: y <= 0 excluded from the estimation sample (as a subpopulation)
* ------------------------------------------------------------------------------
make_survey
replace y = 0    in 1/15
replace y = -5   in 16/20
replace y = .    in 21/30
gen byte pos = y > 0 & !missing(y)
gen double w_i = 300 / y
gen double c_i = 300 / min(y, 300) if pos
quietly svy, subpop(pos): mean w_i c_i
local bW  = _b[w_i]
local seW = _se[w_i]
awf y, z(300) nonotes
assert reldif(r(mean_W), `bW')  < `tol'
assert reldif(r(se_W),   `seW') < `tol'
assert r(N) == 1970 & r(N_dropped) == 20 & r(N_nonpos) == 20
display as result "PASS 5: nonpositive incomes excluded as documented"

* ------------------------------------------------------------------------------
* 6. bcn(): absolute floor, as in the paper (Section 3.1)
* ------------------------------------------------------------------------------
gen double ybc = max(y, 40) if !missing(y)
gen double w_bc = 300 / ybc
gen double c_bc = 300 / min(ybc, 300) if !missing(ybc)
summarize ybc [aw = wt], meanonly
local ybar = r(mean)
gen double i_bc = `ybar' / ybc
foreach v in w c i {
  summarize `v'_bc [aw = wt], meanonly
  local h_`v' = r(mean)
}
count if y < 40
local nbc = r(N)
gen byte below = y < 40 if !missing(y)
summarize below [aw = wt], meanonly
local pct = 100 * r(mean)
awf y, z(300) nonotes bcn(40)
assert reldif(r(pct_bc), `pct') < `tol'
assert reldif(r(mean_W), `h_w') < `tol'
assert reldif(r(mean_C), `h_c') < `tol'
assert reldif(r(mean_I), `h_i') < `tol'
assert r(N) == 1990 & r(N_bc) == `nbc' & r(bc_value) == 40 & r(N_dropped) == 0
display as result "PASS 6: bcn() bottom-codes at the floor and keeps all observations"

* ------------------------------------------------------------------------------
* 7. bcp(): weighted percentile floor; error if the percentile is <= 0
* ------------------------------------------------------------------------------
_pctile y [aw = wt] if !missing(y), p(5)
local p5 = r(r1)
drop ybc w_bc
gen double ybc  = max(y, `p5') if !missing(y)
gen double w_bc = 300 / ybc
summarize w_bc [aw = wt], meanonly
local h_w = r(mean)
awf y, z(300) nonotes bcp(5)
assert reldif(r(mean_W), `h_w') < `tol'
assert reldif(r(bc_value), `p5') < `tol'
replace y = 0 in 1/300
capture awf y, z(300) nonotes bcp(10)
assert _rc == 498
display as result "PASS 7: bcp() uses the weighted percentile; stops if it is <= 0"

* ------------------------------------------------------------------------------
* 8. Option errors and returned results after dotplot
* ------------------------------------------------------------------------------
make_survey
capture awf y, z(0) nonotes
assert _rc == 198
capture awf y, z(300) bcn(10) bcp(5) nonotes
assert _rc == 198
capture awf y, z(300) bcp(100) nonotes
assert _rc == 125
awf y, z(300) nonotes dotplot
assert !missing(r(mean_W), r(se_W), r(mean_I), r(se_I))
graph drop _all
svyset, clear
capture awf y, z(300) nonotes
assert _rc == 119
display as result "PASS 8: option checks and returned results"

* ------------------------------------------------------------------------------
* 9. Replicate-weight designs (jackknife)
* ------------------------------------------------------------------------------
make_survey
forvalues r = 1/10 {
  gen double jk`r' = wt * (str != `r' - 1) * 10 / 9
}
svyset [pw = wt], jkrweight(jk*) vce(jackknife) mse
gen double w_i = 300 / y
tempfile reps
quietly svy, saving(`reps', double): mean w_i
local bW  = _b[w_i]
local seW = _se[w_i]
* Jackknife SE by hand: 0.9 x sum of squared deviations from the full-sample
* estimate (mse), with the replicate estimates in double precision
summarize w_i [aw = wt], meanonly
local th = r(mean)
local ss = 0
forvalues r = 1/10 {
  summarize w_i [aw = jk`r'], meanonly
  local ss = `ss' + (r(mean) - `th')^2
}
assert reldif(`seW', sqrt(0.9 * `ss')) < `tol'
awf y, z(300) nonotes
assert reldif(r(mean_W), `bW')  < `tol'
assert reldif(r(se_W),   `seW') < `tol'
display as result "PASS 9: replicate-weight designs (double-precision replicates)"

* ------------------------------------------------------------------------------
* 10. Same numbers as the replication code of Kraay et al. (2023)
*     Formulas transcribed from 01-do/01b-Country-Data-Main.do: floor at
*     $0.50, censor at z, contributions z/y, z/y^z, ybar/y, collapse [aw=pop].
*     The original stores welf_adj as float; double is used here so that the
*     comparison tests the algorithm rather than storage precision (float
*     storage alone moves the results in the 7th significant digit).
* ------------------------------------------------------------------------------
clear
set obs 4000
gen byte   country = ceil(_n / 1000)
bysort country: gen int obs = _n
gen double welf = exp(rnormal(1 + country / 2, 1.1)) * (runiform() > 0.002)
gen double pop  = runiform(0.001, 0.01)
sort country obs

preserve
  gen double welf_adj = welf
  replace welf_adj = 0.5 if welf < 0.5
  gen double welf_c25 = welf_adj
  replace    welf_c25 = 25 if welf_adj >= 25
  gen double popy = pop * welf_adj
  bysort country: egen double sumpopy = total(popy)
  bysort country: egen double sumpop  = total(pop)
  gen double ybar = sumpopy / sumpop
  gen double w25 = 25 / welf_adj
  gen double c25 = 25 / welf_c25
  gen double i   = ybar / welf_adj
  collapse w25 c25 i [aw = pop], by(country)
  gen double p25 = c25 - 1
  mkmat w25 c25 p25 i, matrix(KRAAY)
restore

svyset [pw = pop]
forvalues k = 1/4 {
  awf welf if country == `k', z(25) bcn(0.5) nonotes
  assert reldif(r(mean_W), KRAAY[`k', 1]) < `tol'
  assert reldif(r(mean_C), KRAAY[`k', 2]) < `tol'
  assert reldif(r(mean_P), KRAAY[`k', 3]) < `tol'
  assert reldif(r(mean_I), KRAAY[`k', 4]) < `tol'
}
display as result "PASS 10: matches the formulas in the paper's replication code"

* ------------------------------------------------------------------------------
* 11. Edge cases found by the council review
* ------------------------------------------------------------------------------
* Observations svy cannot use (missing PSU) do not set the bcp() floor and get
* no contributions with keepvars
clear
input y w psu
1 1 1
4 1 2
9 1 3
1000 100 .
end
svyset psu [pw = w]
awf y, z(10) bcp(50) nonotes keepvars
assert r(bc_value) == 4 & r(N) == 3
assert reldif(r(mean_W), (10/4 + 10/4 + 10/9) / 3) < `tol'
assert missing(W[4])

* A stratum with a single PSU under singleunit(missing): standard errors are
* missing, as in svy, not zero
clear
input y str psu
1 1 1
2 1 2
3 2 3
4 3 4
end
svyset psu, strata(str)
awf y, z(5) nonotes
assert !missing(r(mean_W)) & missing(r(se_W)) & missing(r(lb_W))

* A zero variance of I (two income values) gives a zero standard error
clear
input y
2
2
10
10
end
svyset _n
awf y, z(8) nonotes
assert reldif(r(mean_I), 1.8) < `tol' & r(se_I) == 0

* A subpopulation that misses whole strata: df omits those strata, as in svy
make_survey
gen byte sub = str <= 2
gen double w_i = 300 / y
quietly svy, subpop(sub): mean w_i
local df = e(df_r)
drop w_i sub
awf y if str <= 2, z(300) nonotes
assert r(df) == `df' & r(df) == 27
* Zero weights: such observations are outside the svy sample and are not
* counted; with poststratification, bcp() uses the poststratified weights
make_survey
replace y  = -1 in 1/3
replace wt = 0  in 1/5
gen byte   grp   = mod(_n, 3)
gen double pstot = cond(grp == 0, 3000, cond(grp == 1, 2000, 4000))
awf y, z(300) nonotes
assert r(N_nonpos) == 0 & r(N_dropped) == 0 & r(N) == 1995
svyset psu [pw = wt], strata(str) poststrata(grp) postweight(pstot)
egen double sw = total(wt), by(grp)
gen double wps = wt * pstot / sw
_pctile y [aw = wps] if wt > 0, p(5)
local p5 = r(r1)
gen double w_bc = 300 / max(y, `p5')
gen byte inside = wt > 0
quietly svy, subpop(inside): mean w_bc
local bW = _b[w_bc]
awf y, z(300) bcp(5) nonotes
assert reldif(r(bc_value), `p5') < `tol'
assert reldif(r(mean_W), `bW') < `tol'
display as result "PASS 11: edge cases (svy sample, zero weights, poststrata, single-PSU strata, zero variance, df)"

* ------------------------------------------------------------------------------
* 12. More survey designs (council round 2)
* ------------------------------------------------------------------------------
* BRR: a row with zero full-sample weight but positive replicate weights
* stays in the replicates, as in svy
clear
input y w r1 r2 r3 r4
1 1 0 1 1 1
2 1 1 0 1 1
4 0 1 1 0 1
8 1 1 1 1 0
end
svyset [pw = w], brrweight(r1-r4) vce(brr) mse
gen double w_i = 8 / y
gen byte one = 1
tempfile reps
quietly svy, subpop(one) saving(`reps', double): mean w_i
local seW = _se[w_i]
awf y, z(8) nonotes
assert reldif(r(se_W), `seW') < `tol'

* Stage-level weights: bcp() uses their product, and rows with a zero stage
* weight are outside the sample
clear
input y w1 w2 psu ssu
1 50 1 1 1
2 50 1 1 2
9 1 1 2 3
20 2 1 2 4
5 1 0 3 5
3 1 1 3 6
end
svyset psu, weight(w1) || ssu, weight(w2)
gen double wf = w1 * w2
_pctile y [aw = wf] if wf > 0, p(60)
local p60 = r(r1)
awf y, z(10) bcp(60) nonotes keepvars
assert reldif(r(bc_value), `p60') < `tol' & r(N) == 5 & missing(W[5])

* Calibrated weights: bcp() is refused; bcn() runs and reports no share
clear
set obs 40
gen y = _n
gen grp = mod(_n, 2)
gen double w = 1 + mod(_n, 3)
svyset _n [pw = w], rake(i.grp, totals(_cons=100 0.grp=40 1.grp=60))
capture awf y, z(10) bcp(5) nonotes
assert _rc == 198
awf y, z(10) bcn(3) nonotes
assert r(N_bc) == 2 & missing(r(pct_bc))
* The bcp() floor is used at full precision: observations at the percentile
* are not bottom-coded
clear
set seed 7
set obs 400
gen double y = exp(rnormal(1, 1))
gen double w = runiformint(1, 50)
gen psu = ceil(_n / 10)
gen str = mod(psu, 5)
svyset psu [pw = w], strata(str)
forvalues p = 1/60 {
  quietly _pctile y [aw = w], p(`p')
  scalar floor = r(r1)
  quietly count if y < scalar(floor)
  local n = r(N)
  quietly awf y, z(10) bcp(`p') nonotes
  assert r(N_bc) == `n' & r(bc_value) == scalar(floor)
}
* if may use the caller's r() results, which awf must not overwrite first
clear
input y
1
2
5
10
end
svyset _n
summarize y, detail
awf y if y < r(p50), z(8) nonotes
assert r(N) == 2 & reldif(r(mean_W), (8 + 4) / 2) < `tol'
display as result "PASS 12: replicate zero weights, stage weights, calibration, exact floor, r() in if"

display as result _newline "All awf checks passed."
