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

* Each comparison posts awf's estimate next to the value printed in the paper.
* A comparison matches when awf's estimate rounds to the paper's value at the
* number of decimals the paper reports.
tempfile cmp
tempname post
postfile `post' str10 table str24 row str10 stat double(paper awf) byte decimals ///
  using `cmp'

capture program drop paper_row
program define paper_row
  args post table row stat paper awf decimals
  post `post' ("`table'") ("`row'") ("`stat'") (`paper') (`awf') (`decimals')
end

* The paper's settings: population weights and a $0.50 per day floor
use "${awf_bins}", clear
svyset [pw = pop]

* Table 3.1: global distribution, 1990 and 2019
foreach yr in 1990 2019 {
  if `yr' == 1990 local paper "2.95 11.6 5.02 3.15 2.15 1.31 0.31"
  if `yr' == 2019 local paper "1.36 18.0 3.58 1.66 0.66 1.05 0.05"
  tokenize `paper'
  quietly awf welf if year == `yr', z(6.85) bcn(0.5) nonotes
  paper_row `post' "Table 3.1" "World `yr'" "W, z=6.85" `1' r(mean_W) 2
  paper_row `post' "Table 3.1" "World `yr'" "Mean"      `2' r(ybar)   1
  paper_row `post' "Table 3.1" "World `yr'" "I"         `3' r(mean_I) 2
  paper_row `post' "Table 3.1" "World `yr'" "C, z=6.85" `4' r(mean_C) 2
  paper_row `post' "Table 3.1" "World `yr'" "P, z=6.85" `5' r(mean_P) 2
  quietly awf welf if year == `yr', z(2.15) bcn(0.5) nonotes
  paper_row `post' "Table 3.1" "World `yr'" "C, z=2.15" `6' r(mean_C) 2
  paper_row `post' "Table 3.1" "World `yr'" "P, z=2.15" `7' r(mean_P) 2
}

* Section 3.1: the floor bottom-codes 0.3% of the population in 2019
quietly awf welf if year == 2019, z(25) bcn(0.5) nonotes
paper_row `post' "Sec. 3.1" "World 2019" "% floored" 0.3 r(pct_bc) 1

* Section 4.3: prosperity gap (W at z = $25), 1990
quietly awf welf if year == 1990, z(25) bcn(0.5) nonotes
paper_row `post' "Sec. 4.3" "World 1990" "W, z=25" 10.8 r(mean_W) 1

* Table 3.2: country comparisons (W, Mean, I, C, P)
local t32 `" "BFA 2018 2.15 0.82 4.85 1.85 1.15 0.15" "MLI 2018 2.15 0.66 4.77 1.47 1.05 0.05" "COL 2019 6.85 1.14 15.6 2.59 1.47 0.47" "PER 2019 6.85 0.92 13.9 1.86 1.26 0.26" "FRA 2019 25 0.58 58.9 1.36 1.04 0.04" "USA 2019 25 0.93 83.6 3.09 1.46 0.46" "'
foreach r of local t32 {
  tokenize `r'
  quietly awf welf if code == "`1'" & year == `2', z(`3') bcn(0.5) nonotes
  paper_row `post' "Table 3.2" "`1' `2'" "W, z=`3'" `4' r(mean_W) 2
  paper_row `post' "Table 3.2" "`1' `2'" "Mean"     `5' r(ybar)   2
  paper_row `post' "Table 3.2" "`1' `2'" "I"        `6' r(mean_I) 2
  paper_row `post' "Table 3.2" "`1' `2'" "C, z=`3'" `7' r(mean_C) 2
  paper_row `post' "Table 3.2" "`1' `2'" "P, z=`3'" `8' r(mean_P) 2
}
* Table 3.2 reports the means of Colombia, Peru, France and the US to 1 decimal
* (15.6, 13.9, 58.9, 83.6); a 2-decimal check would be stricter than the paper.

* Table 4.1: prosperity gap in 2019, regions, selected countries, world
keep if year == 2019
local t41 `" "EAP 3.2" "ECA 2.5" "LAC 3.5" "MNA 5.0" "SAS 6.7" "SSA 11.4" "OHI 0.8" "'
foreach r of local t41 {
  tokenize `r'
  quietly awf welf if region_code == "`1'", z(25) bcn(0.5) nonotes
  paper_row `post' "Table 4.1" "Region `1'" "W, z=25" `2' r(mean_W) 1
}
local t41 `" "BFA 9.3" "BGD 6.5" "BOL 2.5" "BRA 3.6" "CHN 2.8" "COL 4.2" "DEU 0.5" "ETH 8.2" "FRA 0.6" "IDN 5.2" "IND 6.9" "JPN 0.8" "MLI 7.3" "NGA 10.1" "PER 3.4" "USA 0.9" "ZAF 7.8" "'
foreach r of local t41 {
  tokenize `r'
  quietly awf welf if code == "`1'", z(25) bcn(0.5) nonotes
  paper_row `post' "Table 4.1" "`1'" "W, z=25" `2' r(mean_W) 1
}
quietly awf welf, z(25) bcn(0.5) nonotes
paper_row `post' "Table 4.1" "World" "W, z=25" 5.0 r(mean_W) 1
postclose `post'

preserve
  use `cmp', clear
  * Means printed with 1 decimal in Table 3.2
  replace decimals = 1 if table == "Table 3.2" & stat == "Mean" & paper >= 10
  gen double awf_rounded = round(awf, 10^(-decimals))
  gen byte   match = abs(awf - paper) <= 0.5 * 10^(-decimals) + 1e-9
  format paper awf_rounded %6.2f
  format awf %10.5f
  list table row stat paper awf awf_rounded match, clean noobs abbreviate(11)
  count if !match
  display as result _newline "Published values compared: " _N "; matching: " _N - r(N)
  assert match
restore
display as result "awf reproduces every published value checked."

* ------------------------------------------------------------------------------
* Part 2. Options, on the 2019 distribution of Zambia (z = $2.15)
* ------------------------------------------------------------------------------
keep if code == "ZMB"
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
