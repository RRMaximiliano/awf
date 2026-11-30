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
The data must be declared as survey data with {help svyset}. Weights, strata,
clusters, and replicate weights are taken from the survey design. For
unweighted data from a simple random sample, type {cmd:svyset _n}.

{synoptset 16}{...}
{synopthdr:options}
{synoptline}
{syntab:Required}
{synopt :{cmd:z(}{it:#}{cmd:)}}reference income level; must be positive{p_end}

{syntab:Low incomes}
{synopt :{cmd:bcn(}{it:#}{cmd:)}}bottom-code {it:varname} at the absolute floor {it:#} > 0; the paper's approach{p_end}
{synopt :{cmd:bcp(}{it:#}{cmd:)}}bottom-code {it:varname} at its {it:#}th percentile, 0 < {it:#} < 100; for sensitivity checks{p_end}

{syntab:Output}
{synopt :{cmdab:keep:vars}}keep the individual contributions as variables{p_end}
{synopt :{cmdab:dot:plot}}plot individual contributions z/y against income{p_end}
{synopt :{cmd:nonotes}}suppress the notes on the indices{p_end}
{synoptline}

{title:Description}

{pstd}
{cmd:awf} estimates the four indices defined in
{browse "https://documents.worldbank.org/en/publication/documents-reports/documentdetail/099934305302318791/idu0325015fc0a4d6046420afe405cb6b6a87b0b":Kraay et al. (2023)}
for the income (or consumption) variable {it:varname} and reference income {it:z}.
With survey weights w_i and the weighted mean taken over the estimation sample:

{p2colset 8 14 16 2}{...}
{p2col :{bf:W}}= mean of z/y_i. The welfare index (Equation 1): the average factor by which incomes must be multiplied to reach z.{p_end}
{p2col :{bf:C}}= mean of z/min(y_i, z). The censored welfare index (Equation 2): W after top-coding incomes at z, so people at or above z contribute 1.{p_end}
{p2col :{bf:P}}= C - 1. The poverty index (Equation 3): the average growth rate needed to reach z, with zero for people at or above z.{p_end}
{p2col :{bf:I}}= mean of ybar/y_i, where ybar is mean income. The inequality index (Equation 6). It equals 1 when all incomes are equal.{p_end}
{p2colreset}{...}

{pstd}
The indices satisfy W = (z/ybar) x I. With z set to $25 per day (2017 PPP),
W is the World Bank's "prosperity gap" (Section 4 of the paper).

{title:Low incomes}

{pstd}
Because the indices average z/y_i, they are undefined for y_i <= 0 and
dominated by incomes close to zero. By default, {cmd:awf} excludes
observations with {it:varname} <= 0, so the indices then describe the
population with positive income; a warning reports how many observations, and
what share of the weighted sample, were excluded.

{pstd}
{bf:Recommended:} {cmd:bcn(}{it:#}{cmd:)} sets every income below a fixed
floor {it:#}, including zeros and negative values, to {it:#}. This is the
approach of Kraay et al. (2023, Section 3.1), who bottom-code all incomes at
$0.50 per day (2017 PPP), a value obtained from the consumption-floor method
of Ravallion (2016); their replication code applies the same floor to every
distribution. For income in 2017 PPP dollars per person per day, use
{cmd:bcn(0.5)}. For income in other units (local currency, per year, 2021
PPP), convert the $0.50 floor, or another justified fixed value, into those
units. Because the floor is a fixed number, the standard errors are valid as
they are.

{pstd}
{cmd:bcp(}{it:#}{cmd:)} uses the (weighted) {it:#}th percentile of {it:varname}
in the estimation sample as the floor; {cmd:awf} stops with an error if that
percentile is not positive. It is not part of the paper's method. Use it to
check how sensitive the indices are to the floor, not as the main
specification: the floor is estimated from the same sample, but the standard
errors treat it as fixed (see {bf:Standard errors}).

{pstd}
Bottom coding is applied before any index, including ybar, is computed.
{cmd:bcn()} and {cmd:bcp()} cannot be combined.

{title:Standard errors}

{pstd}
Standard errors follow the survey design declared with {help svyset}. W, C,
and P are survey means of individual contributions. The standard error of I
accounts for the sampling variability of ybar: I = ybar x mean(1/y_i), and its
variance is obtained by the delta method from the joint survey variance of
ybar and mean(1/y_i).

{pstd}
Observations excluded by {cmd:if}, {cmd:in}, missing {it:varname}, or
nonpositive {it:varname} (when not bottom-coded) are treated as outside the
subpopulation, as with {cmd:svy, subpop()}; they still contribute to the
design. Observations that {cmd:svy} cannot use (for example, with missing
weights or PSUs) are excluded before anything, including the {cmd:bcp()}
percentile, is computed; with linearization this includes observations with
a zero sampling weight. The {cmd:bcp()} percentile and the reported shares
use the weights {cmd:svy} estimates with, including stage-level weights and
poststratification; {cmd:bcp()} is not available with calibration
({cmd:rake()} or {cmd:regress()} in {cmd:svyset}), and shares are then not
reported. Degrees of freedom are those of {cmd:svy, subpop()}, including
the {cmd:dofsubpop} setting of {cmd:svyset}. The R package {cmd:awf} gives
the same results; its help page lists the few cases where the two survey
engines differ. As with {cmd:svy, subpop()}, strata that contain no
observation of the estimation sample are left out of the design degrees of
freedom. If a stratum has a single sampling unit and {cmd:svyset} uses
{cmd:singleunit(missing)} (the default), standard errors are reported as
missing. With replicate weights, replicate estimates are kept in double
precision. The data in memory are never changed, except for the variables
created by {cmd:keepvars}.

{pstd}
With {cmd:bcp()}, the floor is a percentile estimated from the same sample,
but the standard errors treat it as fixed, so they are conditional on the
realized floor. Because W and C give the most weight to the lowest incomes,
the sampling variability of the floor can be large: in a simulation with
{cmd:bcp(5)}, re-estimating the floor in each bootstrap replicate made the
standard error of W about three times larger. Use {cmd:bcn()}, as the paper
does, for inference; with a fixed floor this issue does not arise.

{pstd}
The reported t statistics and p-values test the hypothesis that an index
equals 0. They are shown because {cmd:awf} posts standard estimation results;
the confidence intervals are the informative part of the output.

{title:Options}

{phang}{cmd:keepvars} creates the variables {bf:Z}, {bf:W}, {bf:censored},
{bf:C}, {bf:P}, and {bf:I}, holding z, each observation's contribution to each
index, and income censored at z after bottom coding. The variables are filled
for the estimation sample only. {cmd:awf} refuses to overwrite variables with
these names unless they were created by an earlier call to {cmd:awf}.

{phang}{cmd:dotplot} draws each observation's contribution z/y_i against its
(bottom-coded) income, as in Figure 2.1 of the paper.

{phang}{cmd:nonotes} suppresses the notes that define the indices.

{title:Examples}

{phang2}{cmd:. webuse nhanes2, clear}{p_end}
{phang2}{cmd:. svyset psu [pw = finalwgt], strata(strata)}{p_end}
{phang2}{cmd:. awf weight, z(80)}{p_end}
{phang2}{cmd:. awf weight if sex == 1, z(80) nonotes}{p_end}

{pstd}Prosperity gap with the paper's $0.50 floor, for income per person per day in 2017 PPP:{p_end}
{phang2}{cmd:. awf income_pc_day, z(25) bcn(0.5)}{p_end}

{pstd}Unweighted data:{p_end}
{phang2}{cmd:. svyset _n}{p_end}
{phang2}{cmd:. awf income, z(1000) bcn(10) keepvars}{p_end}

{pstd}Sensitivity of the prosperity gap to the floor:{p_end}
{phang2}{cmd:. awf income_pc_day, z(25) bcn(0.25) nonotes}{p_end}
{phang2}{cmd:. awf income_pc_day, z(25) bcn(1) nonotes}{p_end}
{phang2}{cmd:. awf income_pc_day, z(25) bcp(1) nonotes}{p_end}

{title:Stored results}

{pstd}{cmd:awf} stores the following in {cmd:r()}:{p_end}

{synoptset 16 tabbed}{...}
{p2col 5 16 20 2: Scalars}{p_end}
{synopt:{cmd:r(mean_}{it:X}{cmd:)}}estimate of index {it:X} = W, C, P, I{p_end}
{synopt:{cmd:r(se_}{it:X}{cmd:)}}standard error of {it:X}{p_end}
{synopt:{cmd:r(lb_}{it:X}{cmd:)}, {cmd:r(ub_}{it:X}{cmd:)}}95% confidence interval for {it:X}{p_end}
{synopt:{cmd:r(pval_}{it:X}{cmd:)}}p-value for H0: {it:X} = 0{p_end}
{synopt:{cmd:r(z)}}reference income{p_end}
{synopt:{cmd:r(ybar)}}mean income in the estimation sample, after bottom coding{p_end}
{synopt:{cmd:r(N)}}number of observations in the estimation sample{p_end}
{synopt:{cmd:r(N_pop)}}estimated population size of the estimation sample{p_end}
{synopt:{cmd:r(df)}}design degrees of freedom{p_end}
{synopt:{cmd:r(N_nonpos)}}observations with {it:varname} <= 0{p_end}
{synopt:{cmd:r(N_dropped)}}observations excluded because {it:varname} <= 0{p_end}
{synopt:{cmd:r(N_bc)}}observations bottom-coded{p_end}
{synopt:{cmd:r(pct_dropped)}}percentage of the (weighted) sample excluded because {it:varname} <= 0{p_end}
{synopt:{cmd:r(pct_bc)}}percentage of the (weighted) sample bottom-coded{p_end}
{synopt:{cmd:r(bc_value)}}bottom-coding floor (missing if none){p_end}

{p2col 5 16 20 2: Matrices}{p_end}
{synopt:{cmd:r(b)}}estimates of W, C, P, I{p_end}
{synopt:{cmd:r(V)}}variance matrix of the estimates{p_end}

{pstd}
{cmd:awf} also posts {cmd:e(b)}, {cmd:e(V)}, {cmd:e(sample)}, {cmd:e(N)},
{cmd:e(df_r)}, {cmd:e(z)}, {cmd:e(ybar)}, and {cmd:e(N_pop)}, so that
{help test}, {help lincom}, and {help nlcom} can be used after it.

{title:Reference}

{phang}
Kraay, A., C. Lakner, B. Ozler, B. Decerf, D. Jolliffe, O. Sterck, and N. Yonzan.
2023. A New Distribution Sensitive Index for Measuring Welfare, Poverty, and
Inequality. World Bank Policy Research Working Paper 10470.

{title:Authors}

{phang} Rony Rodriguez Ramirez, Development Research Group, The World Bank - Harvard University

{phang} Dean Mitchell Jolliffe, Development Data Group, The World Bank

{phang} Berk Ozler, Development Research Group, The World Bank
