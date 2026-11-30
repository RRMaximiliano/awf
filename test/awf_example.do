* ------------------------------------------------------------------------------
* awf_example.do: reproduce the published results of Kraay et al. (2023) with
* awf, then show the main options.
*
* Run from the repository root:  do test/awf_example.do
*
* Part 1 downloads (about 144 MB, once) the 2017-PPP binned global distribution
* of Mahler, Yonzan and Lakner (2022), the dataset used in the paper. The World
* Bank's original link is no longer live; the file is taken from Our World in
* Data's archived copy and verified against its checksum. Set the global
* awf_bins to use a copy you already have.
* ------------------------------------------------------------------------------
clear all
set more off
set linesize 120
set seed 20231222

* Use the local copy of the ado file
adopath ++ "src"
discard

* Or install the released version from GitHub
// net install awf, from("https://raw.githubusercontent.com/rrmaximiliano/awf/main") replace

* ------------------------------------------------------------------------------
* Part 1. Reproduce Tables 3.1, 3.2 and 4.1 of Kraay et al. (2023)
* ------------------------------------------------------------------------------
if "${awf_bins}" == "" global awf_bins "`c(tmpdir)'/GlobalDist1000bins_1990-2019.dta"
capture confirm file "${awf_bins}"
if _rc {
  copy "https://snapshots.owid.io/4b/16b3f0756675e086062f289cce64a7" "${awf_bins}", replace
}
checksum "${awf_bins}"
assert r(checksum) == 2248026574 & r(filelen) == 143888715

* The published values are in reference/paper_values.csv, shared with the R
* package's tests. Each row gives the table, the population (world, a region,
* or a country), the year, z, the statistic, the value printed in the paper,
* and the number of decimals printed. A value matches when awf's estimate
* rounds to the printed value at that number of decimals.
import delimited "reference/paper_values.csv", clear varnames(1) ///
  stringcols(1 2 3 6) asdouble
local K = _N
forvalues k = 1/`K' {
  foreach v in source scope key year z stat paper decimals {
    local `v'`k' = `v'[`k']
  }
}

tempfile cmp
tempname post
postfile `post' str12 source str8 scope str4 key int year double z str6 stat ///
  double(paper awf se df) byte decimals using `cmp'

* The paper's settings: population weights and a $0.50 per day floor.
* Each population is kept on its own, which gives the same point estimates as
* -if- and is faster.
use "${awf_bins}", clear
forvalues k = 1/`K' {
  if "`scope`k''" == "world"   local cond "year == `year`k''"
  if "`scope`k''" == "region"  local cond `"region_code == "`key`k''" & year == `year`k''"'
  if "`scope`k''" == "country" local cond `"code == "`key`k''" & year == `year`k''"'
  preserve
    quietly keep if `cond'
    svyset [pw = pop]
    quietly awf welf, z(`z`k'') bcn(0.5) nonotes
    tempname value se
    scalar `se' = .
    if "`stat`k''" == "ybar"        scalar `value' = r(ybar)
    else if "`stat`k''" == "pct_bc" scalar `value' = r(pct_bc)
    else {
      scalar `value' = r(mean_`stat`k'')
      scalar `se'    = r(se_`stat`k'')
    }
    local df = r(df)
  restore
  post `post' ("`source`k''") ("`scope`k''") ("`key`k''") (`year`k'') (`z`k'') ///
    ("`stat`k''") (`paper`k'') (scalar(`value')) (scalar(`se')) (`df') (`decimals`k'')
}
postclose `post'

use `cmp', clear
gen double awf_rounded = round(awf, 10^(-decimals))
gen byte   match = abs(awf - paper) <= 0.5 * 10^(-decimals) + 1e-9
format paper awf_rounded %6.2f
format awf %10.5f
format z %5.2f
list source key year z stat paper awf awf_rounded match, clean noobs abbreviate(11)
count if !match
display as result _newline "Published values compared: " _N "; matching: " _N - r(N)
assert match
display as result "awf reproduces every published value checked."

* Save Stata's exact results; the R package's test-paper.R must reproduce
* them (estimates and standard errors to 1e-10), so that both languages give
* the same numbers on the paper's data, not only the same rounded values.
export delimited source scope key year z stat awf se df ///
  using "r/tests/testthat/fixtures/stata_paper.csv", replace

* ------------------------------------------------------------------------------
* Part 2. Options, on the 2019 distribution of Zambia (z = $2.15)
* ------------------------------------------------------------------------------
use if code == "ZMB" & year == 2019 using "${awf_bins}", clear
svyset [pw = pop]

* No floor, the paper's $0.50 floor, and a percentile floor
awf welf, z(2.15)
awf welf, z(2.15) bcn(0.5) nonotes
awf welf, z(2.15) bcp(1) nonotes

* Keep individual contributions, and plot them against income
awf welf, z(2.15) bcn(0.5) nonotes keepvars dotplot
summarize Z W censored C P I

* Results are posted as estimation results; e.g., the identity W = (z/ybar) I
display "W = " _b[W] ",  (z/ybar) x I = " e(z) / e(ybar) * _b[I]

* ------------------------------------------------------------------------------
* Part 3. Design-based standard errors with replicate weights
* ------------------------------------------------------------------------------
webuse stage5a_jkw, clear
svyset [pweight = pw], jkrweight(jkw_*) vce(jackknife)
gen income = runiformint(1, 10000)
replace income = 0 in 1/20

awf income, z(2000) nonotes                 // 20 zeros excluded (warning)
awf income, z(2000) bcn(100) nonotes        // zeros bottom-coded to 100
awf income if strata == 1, z(2000) bcn(100) nonotes   // subpopulation estimate
