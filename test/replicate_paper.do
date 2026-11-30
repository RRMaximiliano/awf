* ------------------------------------------------------------------------------
* replicate_paper.do: compare awf with every value saved by the replication
* package of Kraay et al. (2023)
*
* For every country-year and every global year saved by the paper's code
* (01-do/01a- and 01b-...-Data-Main.do), awf is run with the paper's settings
* (population weights, $0.50 floor) at z = 2.15, 3.65, 6.85 and 25, and its
* W, C, P, I are compared with the values in 03-intermediatedata.
*
* Inputs, downloaded to c(tmpdir) on first use unless the globals are set:
*   ${awf_bins} GlobalDist1000bins_1990-2019.dta, the 2017-PPP binned data of
*               Mahler, Yonzan and Lakner (2022) read by the paper's code. The
*               World Bank link in the replication package is no longer live;
*               the file comes from Our World in Data's archived copy and is
*               verified by checksum (md5 4b16b3f0756675e086062f289cce64a7).
*   ${kraay}    the 03-intermediatedata folder of the replication package,
*               https://reproducibility.worldbank.org/catalog/7
*
* Run from the repository root:  do test/replicate_paper.do   (about 3 minutes)
* ------------------------------------------------------------------------------
clear all
set more off
adopath ++ "src"
discard

if "${awf_bins}" == "" global awf_bins "`c(tmpdir)'/GlobalDist1000bins_1990-2019.dta"
capture confirm file "${awf_bins}"
if _rc {
  copy "https://snapshots.owid.io/4b/16b3f0756675e086062f289cce64a7" "${awf_bins}", replace
}
checksum "${awf_bins}"
assert r(checksum) == 2248026574 & r(filelen) == 143888715

if "${kraay}" == "" {
  local dest "`c(tmpdir)'/awf_kraay2023"
  capture confirm file "`dest'/ReplicationPackage/03-intermediatedata/GlobalData_Main.dta"
  if _rc {
    capture mkdir "`dest'"
    local here : pwd
    quietly cd "`dest'"
    copy "https://reproducibility.worldbank.org/catalog/7/download/83/RR_WLD_2023_PRWD-10470_prg_v01.zip" ///
      "kraay2023.zip", replace
    unzipfile "kraay2023.zip", replace
    quietly cd "`here'"
  }
  global kraay "`dest'/ReplicationPackage/03-intermediatedata"
}

local lines "215 365 685 25"
local zval_215 2.15
local zval_365 3.65
local zval_685 6.85
local zval_25  25

tempfile results
tempname post
postfile `post' str8 level str3 code int year str4 line ///
  double(w_awf w_kraay c_awf c_kraay p_awf p_kraay i_awf i_kraay) using `results'

* ------------------------------------------------------------------------------
* Global distribution, every year 1990-2019 (GlobalData_Main.dta)
* ------------------------------------------------------------------------------
use "${kraay}/GlobalData_Main.dta", clear
keep year w* c* p* i
tempfile kglobal
save `kglobal'

forvalues yr = 1990/2019 {
  use if year == `yr' using "${awf_bins}", clear
  svyset [pw = pop]
  preserve
    use `kglobal' if year == `yr', clear
    foreach l of local lines {
      local kw_`l' = w`l'[1]
      local kc_`l' = c`l'[1]
      local kp_`l' = p`l'[1]
    }
    local ki = i[1]
  restore
  foreach l of local lines {
    quietly awf welf, z(`zval_`l'') bcn(0.5) nonotes
    post `post' ("global") ("WLD") (`yr') ("`l'") ///
      (r(mean_W)) (`kw_`l'') (r(mean_C)) (`kc_`l'') (r(mean_P)) (`kp_`l'') ///
      (r(mean_I)) (`ki')
  }
}

* ------------------------------------------------------------------------------
* Countries, years saved by the replication code (CountryData_Main<year>.dta)
* ------------------------------------------------------------------------------
foreach yr in 1990 2000 2010 2011 2012 2013 2014 2015 2016 2017 2018 2019 {
  use "${kraay}/CountryData_Main`yr'.dta", clear
  keep code w* c* p* i
  tempfile kc
  save `kc'

  use if year == `yr' using "${awf_bins}", clear
  svyset [pw = pop]
  levelsof code, local(codes) clean
  foreach cty of local codes {
    preserve
      use `kc' if code == "`cty'", clear
      foreach l of local lines {
        local kw_`l' = w`l'[1]
        local kc_`l' = c`l'[1]
        local kp_`l' = p`l'[1]
      }
      local ki = i[1]
    restore
    * Point estimates are the same with -if code == ...- on the full year;
    * keeping one country at a time only makes the 8,000 runs faster.
    preserve
      quietly keep if code == "`cty'"
      foreach l of local lines {
        quietly awf welf, z(`zval_`l'') bcn(0.5) nonotes
        post `post' ("country") ("`cty'") (`yr') ("`l'") ///
          (r(mean_W)) (`kw_`l'') (r(mean_C)) (`kc_`l'') (r(mean_P)) (`kp_`l'') ///
          (r(mean_I)) (`ki')
      }
    restore
  }
}
postclose `post'

* ------------------------------------------------------------------------------
* Compare
* ------------------------------------------------------------------------------
use `results', clear
foreach x in w c p i {
  gen double rd_`x' = reldif(`x'_awf, `x'_kraay)
}
egen double rd_max = rowmax(rd_w rd_c rd_p rd_i)
count if missing(w_kraay, c_kraay, p_kraay, i_kraay)
display as text "comparisons with a missing replication value: " as result r(N)

display as text _newline "Maximum relative difference, awf vs replication package:"
tabstat rd_w rd_c rd_p rd_i rd_max, by(level) statistics(n max) format(%9.2e)

display as text _newline "Table 3.1 and Section 4 headline numbers, 2019:"
list level code year line w_awf w_kraay i_awf i_kraay ///
  if level == "global" & year == 2019 & inlist(line, "685", "25"), noobs abbreviate(10)

* The replication package stores its results as float (about 7 significant
* digits), so agreement to about 1e-6 is exact agreement.
assert rd_max < 1e-5 if !missing(rd_max)
display as result _newline "awf reproduces every replication-package value."
