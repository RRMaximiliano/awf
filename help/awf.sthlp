{smcl}
{* *! version 0.1.0 29nov2026}{...}
{hline}
help for {hi:awf}
{hline}

{title:Title}

{phang}{cmd:awf} {hline 2} Distribution-sensitive welfare, poverty, and inequality indices of Kraay et al. (2023)

{title:Syntax}

{p 8 15 2}
{cmd:awf} {it:varname} [{help if:if}] [{help in:in}]{cmd:,} {cmd:z(}{it:#}{cmd:)}
[{cmd:bcn(}{it:#}{cmd:)} {cmd:bcp(}{it:#}{cmd:)} {cmdab:keep:vars} {cmdab:dot:plot} {cmd:nonotes}]

{pstd}
Declare the survey design with {help svyset} before you run {cmd:awf}.
{cmd:awf} takes the weights, strata, clusters, and replicate weights from the
design. For unweighted data from a simple random sample, type
{cmd:svyset _n}.

{synoptset 16}{...}
{synopthdr:options}
{synoptline}
{syntab:Required}
{synopt :{cmd:z(}{it:#}{cmd:)}}reference income, a positive number{p_end}

{syntab:Low incomes}
{synopt :{cmd:bcn(}{it:#}{cmd:)}}set incomes below the fixed floor {it:#} to {it:#}. This is the paper's method.{p_end}
{synopt :{cmd:bcp(}{it:#}{cmd:)}}set incomes below the {it:#}th percentile to that percentile, with 0 < {it:#} < 100. Use for sensitivity checks.{p_end}

{syntab:Output}
{synopt :{cmdab:keep:vars}}keep each observation's contributions as variables{p_end}
{synopt :{cmdab:dot:plot}}plot each observation's contribution z/y against income{p_end}
{synopt :{cmd:nonotes}}omit the notes that define the indices{p_end}
{synoptline}

{title:Description}

{pstd}
{cmd:awf} estimates the four indices of
{browse "https://documents.worldbank.org/en/publication/documents-reports/documentdetail/099934305302318791/idu0325015fc0a4d6046420afe405cb6b6a87b0b":Kraay et al. (2023)}
for an income or consumption variable {it:varname} and a reference income
{it:z}. Each index is a survey-weighted mean over the estimation sample:

{p2colset 8 14 16 2}{...}
{p2col :{bf:W}}is the mean of z/y_i, the welfare index of Equation 1. It is the average factor by which incomes must be multiplied to reach z.{p_end}
{p2col :{bf:C}}is the mean of z/min(y_i, z), the censored welfare index of Equation 2. It is W after incomes above z are set to z, so people at or above z contribute 1.{p_end}
{p2col :{bf:P}}is C - 1, the poverty index of Equation 3. It is the average growth rate needed to reach z. People at or above z contribute 0.{p_end}
{p2col :{bf:I}}is the mean of ybar/y_i, the inequality index of Equation 6, where ybar is mean income. It equals 1 when all incomes are equal.{p_end}
{p2colreset}{...}

{pstd}
The indices satisfy W = (z/ybar) x I. When z is $25 per day in 2017 PPP
dollars, W is the World Bank's prosperity gap, which Section 4 of the paper
describes.

{title:Low incomes}

{pstd}
The indices divide z by each income. They are undefined for incomes at or
below zero, and incomes close to zero dominate them. {cmd:awf} handles low
incomes in one of three ways.

{pstd}
{bf:A fixed floor, the recommended method.} {cmd:bcn(}{it:#}{cmd:)} sets
every income below {it:#} to {it:#}, including zero and negative incomes.
Kraay et al. (2023, Section 3.1) set every income below $0.50 per day to
$0.50 in 2017 PPP dollars. They took the value from the consumption-floor
method of Ravallion (2016). Their replication code applies the same floor to
every country and year. For income in 2017 PPP dollars per person per day,
type {cmd:bcn(0.5)}. For income in other units, such as local currency per
year or 2021 PPP dollars, convert the $0.50 floor into those units. Because
the floor is a fixed number, the standard errors need no adjustment.

{pstd}
{bf:A percentile floor, for sensitivity checks.} {cmd:bcp(}{it:#}{cmd:)} sets
the floor at the weighted {it:#}th percentile of {it:varname} in the
estimation sample. {cmd:awf} stops with an error if that percentile is zero
or negative. The paper does not use this method. Use it to see how much the
indices change with the floor, not for your main estimates. The floor comes
from the same sample, but the standard errors treat it as fixed. See
{bf:Standard errors} below.

{pstd}
{bf:No floor, the default.} {cmd:awf} excludes observations with
{it:varname} at or below zero. The indices then describe only the population
with positive income. A warning reports how many observations were excluded
and their share of the weighted sample.

{pstd}
{cmd:awf} applies the floor before it computes any index, including ybar.
You cannot combine {cmd:bcn()} and {cmd:bcp()}.

{title:Estimation sample}

{pstd}
Observations are outside the estimation sample when {cmd:if} or {cmd:in}
excludes them, when {it:varname} is missing, or when {it:varname} is at or
below zero without a floor. {cmd:awf} treats these observations as outside
the subpopulation, as {cmd:svy, subpop()} does, so they still contribute to
the survey design.

{pstd}
{cmd:awf} first drops the observations that {cmd:svy} cannot use, such as
observations with missing weights, strata, or PSUs. Under linearization, this
step also drops observations with a zero sampling weight. With replicate
weights, those observations stay, because they can carry replicate weight.

{pstd}
The {cmd:bcp()} percentile and the reported shares use the weights that
{cmd:svy} estimates with. These include stage-level weights and
poststratification. {cmd:bcp()} is not available with calibrated weights,
which {cmd:svyset} creates with {cmd:rake()} or {cmd:regress()}. With
calibrated weights, {cmd:awf} does not report shares.

{pstd}
{cmd:awf} does not change the data in memory, except for the variables that
{cmd:keepvars} creates.

{title:Standard errors}

{pstd}
Standard errors follow the survey design declared with {help svyset}. W, C,
and P are survey means of each observation's contribution. For I,
{cmd:awf} writes I = ybar x mean(1/y_i). It then applies the delta method to
the joint survey variance of ybar and mean(1/y_i), so the standard error of I
accounts for the estimation of ybar.

{pstd}
Degrees of freedom are those of {cmd:svy, subpop()}, including the
{cmd:dofsubpop} setting of {cmd:svyset}. Strata that contain no observation
of the estimation sample do not count. If a stratum has a single sampling
unit and {cmd:svyset} uses the default {cmd:singleunit(missing)}, the
standard errors are missing. With replicate weights, {cmd:awf} keeps the
replicate estimates in double precision.

{pstd}
With {cmd:bcp()}, the standard errors treat the estimated floor as fixed.
They are therefore conditional on the floor that the sample produced. W and C
give the most weight to the lowest incomes, so the floor's sampling
variability can be large. In a simulation with {cmd:bcp(5)}, re-estimating
the floor in each bootstrap replicate made the standard error of W about
three times larger. For inference, use a fixed floor with {cmd:bcn()}, as the
paper does.

{pstd}
The t statistics and p-values in the output test whether an index equals 0.
{cmd:awf} shows them because it posts standard estimation results. Read the
confidence intervals instead.

{pstd}
The R package {cmd:awf} gives the same estimates, standard errors, and
degrees of freedom. Its help page lists the few cases in which the Stata and
R survey engines differ.

{title:Options}

{phang}{cmd:keepvars} creates the variables {bf:Z}, {bf:W}, {bf:censored},
{bf:C}, {bf:P}, and {bf:I}. {bf:Z} holds z. {bf:censored} holds income after
the floor, with incomes above z set to z. {bf:W}, {bf:C}, {bf:P}, and {bf:I}
hold each observation's contribution to each index. The variables are filled
for the estimation sample only. {cmd:awf} does not overwrite variables with
these names unless an earlier run of {cmd:awf} created them.

{phang}{cmd:dotplot} plots each observation's contribution z/y_i against its
income after the floor, as in Figure 2.1 of the paper.

{phang}{cmd:nonotes} omits the notes that define the indices.

{title:Examples}

{phang2}{cmd:. webuse nhanes2, clear}{p_end}
{phang2}{cmd:. svyset psu [pw = finalwgt], strata(strata)}{p_end}
{phang2}{cmd:. awf weight, z(80)}{p_end}
{phang2}{cmd:. awf weight if sex == 1, z(80) nonotes}{p_end}

{pstd}Estimate the prosperity gap with the paper's floor, for income in 2017 PPP dollars per person per day:{p_end}
{phang2}{cmd:. awf income_pc_day, z(25) bcn(0.5)}{p_end}

{pstd}Estimate the indices for unweighted data:{p_end}
{phang2}{cmd:. svyset _n}{p_end}
{phang2}{cmd:. awf income, z(1000) bcn(10) keepvars}{p_end}

{pstd}Check how the prosperity gap changes with the floor:{p_end}
{phang2}{cmd:. awf income_pc_day, z(25) bcn(0.25) nonotes}{p_end}
{phang2}{cmd:. awf income_pc_day, z(25) bcn(1) nonotes}{p_end}
{phang2}{cmd:. awf income_pc_day, z(25) bcp(1) nonotes}{p_end}

{title:Stored results}

{pstd}{cmd:awf} stores the following in {cmd:r()}:{p_end}

{synoptset 16 tabbed}{...}
{p2col 5 16 20 2: Scalars}{p_end}
{synopt:{cmd:r(mean_}{it:X}{cmd:)}}estimate of index {it:X}, for {it:X} = W, C, P, I{p_end}
{synopt:{cmd:r(se_}{it:X}{cmd:)}}standard error of {it:X}{p_end}
{synopt:{cmd:r(lb_}{it:X}{cmd:)}, {cmd:r(ub_}{it:X}{cmd:)}}95% confidence interval for {it:X}{p_end}
{synopt:{cmd:r(pval_}{it:X}{cmd:)}}p-value for H0: {it:X} = 0{p_end}
{synopt:{cmd:r(z)}}reference income{p_end}
{synopt:{cmd:r(ybar)}}mean income in the estimation sample, after the floor{p_end}
{synopt:{cmd:r(N)}}number of observations in the estimation sample{p_end}
{synopt:{cmd:r(N_pop)}}estimated population size of the estimation sample{p_end}
{synopt:{cmd:r(df)}}design degrees of freedom{p_end}
{synopt:{cmd:r(N_nonpos)}}number of observations with {it:varname} <= 0{p_end}
{synopt:{cmd:r(N_dropped)}}number of observations excluded because {it:varname} <= 0{p_end}
{synopt:{cmd:r(N_bc)}}number of observations set to the floor{p_end}
{synopt:{cmd:r(pct_dropped)}}weighted percentage of the sample excluded because {it:varname} <= 0{p_end}
{synopt:{cmd:r(pct_bc)}}weighted percentage of the sample set to the floor{p_end}
{synopt:{cmd:r(bc_value)}}floor, or missing if there is none{p_end}

{p2col 5 16 20 2: Matrices}{p_end}
{synopt:{cmd:r(b)}}estimates of W, C, P, and I{p_end}
{synopt:{cmd:r(V)}}variance matrix of the estimates{p_end}

{pstd}
{cmd:awf} also posts {cmd:e(b)}, {cmd:e(V)}, {cmd:e(sample)}, {cmd:e(N)},
{cmd:e(df_r)}, {cmd:e(z)}, {cmd:e(ybar)}, and {cmd:e(N_pop)}. You can run
{help test}, {help lincom}, and {help nlcom} after {cmd:awf}.

{title:Reference}

{phang}
Kraay, A., C. Lakner, B. Ozler, B. Decerf, D. Jolliffe, O. Sterck, and N. Yonzan.
2023. A New Distribution Sensitive Index for Measuring Welfare, Poverty, and
Inequality. World Bank Policy Research Working Paper 10470.

{title:Authors}

{phang} Rony Rodriguez Ramirez, Development Research Group, The World Bank, and Harvard University

{phang} Dean Mitchell Jolliffe, Development Data Group, The World Bank

{phang} Berk Ozler, Development Research Group, The World Bank
