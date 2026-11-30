#' Distribution-sensitive welfare, poverty, and inequality indices
#'
#' Estimates the four indices of Kraay et al. (2023) for an income (or
#' consumption) variable and a reference income `z`, with standard errors
#' that follow the survey design:
#'
#' * **W**, the welfare index, the mean of \eqn{z/y_i} (Equation 1): the
#'   average factor by which incomes must be multiplied to reach `z`.
#' * **C**, the censored welfare index, the mean of \eqn{z/\min(y_i, z)}
#'   (Equation 2): W after top-coding incomes at `z`.
#' * **P**, the poverty index, \eqn{C - 1} (Equation 3): the average growth
#'   rate needed to reach `z`, zero for people at or above `z`.
#' * **I**, the inequality index, the mean of \eqn{\bar{y}/y_i} (Equation 6).
#'
#' The indices satisfy \eqn{W = (z/\bar{y}) I}. With `z = 25` and income in
#' 2017 PPP dollars per person per day, W is the World Bank's prosperity gap.
#'
#' @section Low incomes:
#' The indices are undefined for \eqn{y_i \le 0} and dominated by incomes
#' close to zero. By default, observations with `y <= 0` are excluded, so the
#' indices describe the population with positive income, and a warning reports
#' how many observations were excluded.
#'
#' **Recommended:** `bcn` sets every income below a fixed floor, including
#' zeros and negative values, to that floor. This is the approach of Kraay et
#' al. (2023, Section 3.1), who bottom-code all incomes at 0.50 dollars per
#' day (2017 PPP), a value obtained from the consumption-floor method of
#' Ravallion (2016). For income in 2017 PPP dollars per person per day, use
#' `bcn = 0.5`; for income in other units, convert that floor (or another
#' justified fixed value) into those units. Because the floor is a fixed
#' number, the standard errors are valid as they are.
#'
#' `bcp` uses a percentile of `y` in the estimation sample (weighted by the
#' sampling weights) as the floor, and stops if that percentile is not
#' positive. It is not part of the paper's method: use it to check how
#' sensitive the indices are to the floor, not as the main specification,
#' because the floor is estimated from the same sample but the standard
#' errors treat it as fixed (see Standard errors). Bottom coding happens
#' before any index, including \eqn{\bar{y}}, is computed.
#'
#' @section Standard errors:
#' W, C, and P are survey means of individual contributions, estimated with
#' [survey::svymean()]. The standard error of I accounts for the sampling
#' variability of \eqn{\bar{y}}: \eqn{I = \bar{y} \times} mean\eqn{(1/y_i)}, and
#' its variance comes from the delta method applied to the joint survey
#' variance of \eqn{\bar{y}} and mean\eqn{(1/y_i)}.
#' With `bcp`, the floor is a percentile estimated from the same sample, but
#' the standard errors treat it as fixed, so they are conditional on the
#' realized floor. Because W and C give the most weight to the lowest
#' incomes, the sampling variability of the floor can be large: in a
#' simulation with `bcp = 5`, re-estimating the floor in each bootstrap
#' replicate made the standard error of W about three times larger. Use
#' `bcn`, as the paper does, for inference.
#'
#' Observations with missing
#' `y`, or with `y <= 0` when not bottom-coded, are treated as outside the
#' estimation domain (as with `subset()` on a survey design) and still
#' contribute to the design. For a subpopulation, use the `subset`
#' argument, the equivalent of `if` in Stata: the estimate is a domain
#' estimate, and the degrees of freedom are the number of PSUs minus the
#' number of strata over the strata that contain the subpopulation, as in
#' Stata.
#' Passing `subset(design, condition)` gives the same estimates and standard
#' errors, but the survey package then drops the rows outside the
#' subpopulation, so the degrees of freedom count only the remaining PSUs.
#' Confidence intervals use the t distribution with the design degrees of
#' freedom.
#'
#' These rules match the Stata command `awf`: estimates, standard errors, and
#' degrees of freedom agree with Stata to numerical precision. A few cases are
#' handled by the survey engines themselves and can differ:
#' * a stratum with a single sampling unit: Stata reports missing standard
#'   errors; the survey package stops unless `options(survey.lonely.psu)` is
#'   set;
#' * replicate weights: a replicate that contains no observation of the
#'   subpopulation. Degrees of freedom follow Stata for the full sample: the
#'   number of replicates minus one for BRR, the survey package's value for
#'   jackknife designs, and the normal distribution for bootstrap and SDR
#'   weights, unless `degf` is given to [survey::svrepdesign()]. For a
#'   subpopulation with jackknife weights, Stata counts only the replicates
#'   that change the weight of a subpopulation observation, so its degrees
#'   of freedom (and confidence intervals) can be smaller than R's; give
#'   `degf` to [survey::svrepdesign()] to use Stata's value;
#' * a PSU in which every observation has zero weight: R cannot tell it from
#'   rows removed by `subset()` and leaves it out of the degrees of freedom;
#'   Stata counts it;
#' * Stata's `svyset ..., dofsubpop`, which changes Stata's degrees of
#'   freedom for subpopulations and has no counterpart in R;
#' * `bcp` when a cumulative weight share falls within about 1e-7 of the
#'   percentile without equaling it, and at percentiles below 0.0001 or
#'   above 99.9999: Stata's `_pctile` resolves such near-ties with its own
#'   floating-point rules, which R reproduces in 8,300 stress cases but not
#'   in every constructed one;
#' * poststratified designs with a subpopulation that misses whole sampling
#'   strata: the survey package includes those strata in the variance,
#'   because they affect the poststratification weights; Stata omits them;
#' * jackknife degrees of freedom: R uses [survey::degf()], which equals
#'   Stata's when `jkrweight()` is given `stratum()`; without it, Stata uses
#'   the number of replicates minus one.
#'
#' With calibrated designs, R uses the calibrated weights for `bcp`; the
#' Stata command does not allow `bcp()` with `svyset` calibration.
#'
#' Non-finite incomes (`Inf`, `NaN`) are treated as missing.
#'
#' @param design A survey design from [survey::svydesign()] or
#'   [survey::svrepdesign()], or a data frame (then `weights` gives the
#'   sampling weights, and the data are treated as a simple random sample).
#' @param y The income variable: a one-sided formula such as `~income`, or a
#'   string.
#' @param z Reference income level, a positive number.
#' @param bcn Optional fixed floor for bottom coding, a positive number; the
#'   paper's approach (`bcn = 0.5` for 2017 PPP dollars per day).
#' @param bcp Optional percentile for bottom coding, strictly between 0 and
#'   100, for sensitivity checks. Cannot be combined with `bcn`.
#' @param subset Optional logical condition, evaluated in the data, that
#'   defines a subpopulation (for example `subset = region == "North"`).
#' @param weights Sampling weights when `design` is a data frame: a one-sided
#'   formula, a string, or a numeric vector. Ignored for survey designs.
#' @param level Confidence level for the intervals.
#' @param quiet If `TRUE`, suppress the messages on bottom coding and the
#'   warning on excluded observations.
#'
#' @return An object of class `"awf"`, with methods for [print()],
#'   [coef()], [vcov()], [confint()], and [as.data.frame()]. Its elements
#'   include `estimates` (a data frame with columns `index`, `estimate`, `se`,
#'   `lower`, `upper`), `vcov`, `z`, `ybar` (mean income after bottom
#'   coding), `n` (observations in the estimation sample), `n_pop` (estimated
#'   population size), `df` (design degrees of freedom), `bc_value`, `n_bc`,
#'   `pct_bc` (weighted percentage bottom-coded), `n_nonpos`, `n_dropped`, and
#'   `pct_dropped` (weighted percentage excluded because `y <= 0`).
#'
#' @references Kraay, A., C. Lakner, B. Ozler, B. Decerf, D. Jolliffe,
#'   O. Sterck, and N. Yonzan (2023). A New Distribution Sensitive Index for
#'   Measuring Welfare, Poverty, and Inequality. World Bank Policy Research
#'   Working Paper 10470.
#'
#' @seealso [awf_contributions()] for each observation's contribution to the
#'   indices.
#'
#' @examples
#' library(survey)
#' set.seed(1)
#' d <- data.frame(
#'   income  = exp(rnorm(500, 2, 1)),
#'   weight  = sample(1:5, 500, replace = TRUE),
#'   cluster = rep(1:50, each = 10),
#'   stratum = rep(1:5, each = 100)
#' )
#' des <- svydesign(ids = ~cluster, strata = ~stratum, weights = ~weight,
#'                  data = d)
#'
#' # Prosperity gap with the paper's $0.50 floor
#' awf(des, ~income, z = 25, bcn = 0.5)
#'
#' # A subpopulation
#' awf(des, ~income, z = 25, bcn = 0.5, subset = stratum <= 2)
#'
#' # A data frame with weights, treated as a simple random sample
#' awf(d, ~income, z = 25, weights = ~weight)
#' @export
awf <- function(design, y, z, bcn = NULL, bcp = NULL, subset = NULL,
                weights = NULL, level = 0.95, quiet = FALSE) {
  if (!is.numeric(level) || length(level) != 1 || is.na(level) ||
      level <= 0 || level >= 1) {
    stop("`level` must be a single number between 0 and 1, such as 0.95.",
         call. = FALSE)
  }
  prep <- awf_prepare(design, y, z, bcn, bcp, weights,
                      substitute(subset), parent.frame())
  design <- prep$design
  v <- design$variables

  v$.awf_W    <- ifelse(prep$sample, z / prep$y, 0)
  v$.awf_C    <- ifelse(prep$sample, z / pmin(prep$y, z), 0)
  v$.awf_P    <- ifelse(prep$sample, z / pmin(prep$y, z) - 1, 0)
  v$.awf_y    <- ifelse(prep$sample, prep$y, 0)
  v$.awf_yinv <- ifelse(prep$sample, 1 / prep$y, 0)
  v$.awf_in   <- prep$sample
  design$variables <- v

  domain <- base::subset(design, .awf_in)
  est <- survey::svymean(~ .awf_W + .awf_C + .awf_P + .awf_y + .awf_yinv,
                         domain)
  b0 <- stats::coef(est)
  V0 <- stats::vcov(est)

  ybar <- unname(b0[4])
  minv <- unname(b0[5])
  G <- rbind(c(1, 0, 0, 0, 0),
             c(0, 1, 0, 0, 0),
             c(0, 0, 1, 0, 0),
             c(0, 0, 0, minv, ybar))
  b <- c(W = unname(b0[1]), C = unname(b0[2]), P = unname(b0[3]),
         I = ybar * minv)
  V <- G %*% unname(V0) %*% t(G)
  # The variance of I can come out marginally negative from rounding when it
  # is zero (for example, when y takes two values); it is never negative.
  V[4, 4] <- max(V[4, 4], 0)
  dimnames(V) <- list(names(b), names(b))

  df <- awf_df(design, prep$sample, prep$in_design)
  se <- sqrt(diag(V))
  crit <- awf_crit(level, df)

  out <- list(
    estimates = data.frame(
      index = names(b), estimate = unname(b), se = unname(se),
      lower = unname(b - crit * se), upper = unname(b + crit * se),
      stringsAsFactors = FALSE
    ),
    vcov        = V,
    variable    = prep$yname,
    z           = z,
    ybar        = ybar,
    # As Stata's e(N_sub): rows with zero full-sample weight can enter
    # replicate weights but are not counted
    n           = sum(prep$sample & prep$w != 0),
    n_pop       = sum(prep$w[prep$sample]),
    df          = df,
    level       = level,
    bc_value    = prep$bc_value,
    bcp         = if (is.null(bcp)) NA_real_ else bcp,
    n_bc        = prep$n_bc,
    pct_bc      = prep$pct_bc,
    n_nonpos    = prep$n_nonpos,
    n_dropped   = prep$n_dropped,
    pct_dropped = prep$pct_dropped,
    call        = match.call()
  )
  class(out) <- "awf"

  if (!quiet) awf_notify(out)
  out
}

#' Individual contributions to the indices
#'
#' Returns each observation's contribution to W, C, P, and I, after the same
#' sample selection and bottom coding as [awf()]. The weighted means of the
#' columns `W`, `C`, `P`, and `I` over the estimation sample are the indices.
#' This is the R equivalent of the `keepvars` option of the Stata command.
#'
#' @inheritParams awf
#' @return A data frame with one row per row of the design's data, in the
#'   same order, and columns `z`, `y` (income after bottom coding),
#'   `censored` (\eqn{\min(y, z)}), `W`, `C`, `P`, `I`, and `in_sample`.
#'   Contributions are `NA` outside the estimation sample.
#' @examples
#' d <- data.frame(income = c(5, 10, 20, 40, 0), weight = c(1, 2, 1, 1, 1))
#' awf_contributions(d, ~income, z = 25, bcn = 1, weights = ~weight)
#' @export
awf_contributions <- function(design, y, z, bcn = NULL, bcp = NULL,
                              subset = NULL, weights = NULL) {
  prep <- awf_prepare(design, y, z, bcn, bcp, weights,
                      substitute(subset), parent.frame())
  s <- prep$sample
  yy <- ifelse(s, prep$y, NA_real_)
  ybar <- sum(prep$w[s] * yy[s]) / sum(prep$w[s])
  data.frame(
    z         = ifelse(s, z, NA_real_),
    y         = yy,
    censored  = pmin(yy, z),
    W         = z / yy,
    C         = z / pmin(yy, z),
    P         = z / pmin(yy, z) - 1,
    I         = ybar / yy,
    in_sample = s
  )
}

# ------------------------------------------------------------------------------
# Internal helpers
# ------------------------------------------------------------------------------

# Validates the arguments, builds the design, applies the sample rules and
# bottom coding. Returns the design, the (bottom-coded) income vector, the
# estimation-sample indicator, and the sampling weights.
awf_prepare <- function(design, y, z, bcn, bcp, weights, subset_expr = NULL,
                        env = parent.frame()) {
  if (!is.numeric(z) || length(z) != 1 || !is.finite(z) || z <= 0) {
    stop("`z` must be a single positive number.", call. = FALSE)
  }
  if (!is.null(bcn) && !is.null(bcp)) {
    stop("`bcn` and `bcp` cannot be specified together.", call. = FALSE)
  }
  if (!is.null(bcn) &&
      (!is.numeric(bcn) || length(bcn) != 1 || !is.finite(bcn) || bcn <= 0)) {
    stop("`bcn` must be a single positive number.", call. = FALSE)
  }
  if (!is.null(bcp) &&
      (!is.numeric(bcp) || length(bcp) != 1 || is.na(bcp) ||
       bcp <= 0 || bcp >= 100)) {
    stop("`bcp` must be a single number strictly between 0 and 100.",
         call. = FALSE)
  }

  design <- awf_as_design(design, weights)
  yname <- awf_varname(y)
  if (!yname %in% names(design$variables)) {
    stop("Variable `", yname, "` not found in the data.", call. = FALSE)
  }
  y <- design$variables[[yname]]
  if (!is.numeric(y)) {
    stop("`", yname, "` must be numeric.", call. = FALSE)
  }
  # Non-finite incomes (for example, from dividing by a zero household size)
  # are treated as missing, as Stata does
  y <- as.numeric(y)
  y[!is.finite(y)] <- NA_real_

  w <- awf_weights(design)
  # Rows removed by subset() on a linearization design have zero weight.
  # Replicate-weight designs drop such rows, and a row with zero full-sample
  # weight can still carry replicate weight, so all rows are kept.
  in_design <- if (inherits(design, "svyrep.design")) rep(TRUE, length(y))
               else w != 0
  sample0 <- in_design & !is.na(y)
  if (!is.null(subset_expr)) {
    keep <- eval(subset_expr, design$variables, env)
    if (!is.logical(keep) || length(keep) != length(y)) {
      stop("`subset` must be a logical condition on the data.", call. = FALSE)
    }
    sample0 <- sample0 & !is.na(keep) & keep
  }
  if (!any(sample0)) stop("No observations.", call. = FALSE)

  n_nonpos <- sum(sample0 & y <= 0)
  bc_value <- NA_real_
  n_bc <- 0L
  pct_bc <- 0
  n_dropped <- 0L
  pct_dropped <- 0
  sample <- sample0

  if (!is.null(bcn)) bc_value <- bcn
  if (!is.null(bcp)) {
    nz <- sample0 & w != 0
    bc_value <- awf_pctile(y[nz], w[nz], bcp)
    if (bc_value <= 0) {
      stop("Percentile ", bcp, " of `", yname, "` is ", format(bc_value),
           ", so it cannot be used to bottom-code. Specify a higher ",
           "percentile in `bcp`, or an absolute floor in `bcn`.",
           call. = FALSE)
    }
  }

  if (!is.na(bc_value)) {
    flag <- sample0 & y < bc_value
    n_bc <- sum(flag)
    pct_bc <- 100 * sum(w[flag]) / sum(w[sample0])
    y[flag] <- bc_value
  } else if (n_nonpos > 0) {
    flag <- sample0 & y <= 0
    pct_dropped <- 100 * sum(w[flag]) / sum(w[sample0])
    sample <- sample0 & !flag
    n_dropped <- n_nonpos
  }
  if (!any(sample)) stop("No observations.", call. = FALSE)

  list(design = design, yname = yname, y = y, w = w, sample = sample,
       in_design = in_design,
       bc_value = bc_value, n_bc = n_bc, pct_bc = pct_bc,
       n_nonpos = n_nonpos, n_dropped = n_dropped, pct_dropped = pct_dropped)
}

awf_as_design <- function(design, weights) {
  if (inherits(design, c("survey.design", "svyrep.design"))) return(design)
  if (!is.data.frame(design)) {
    stop("`design` must be a survey design or a data frame.", call. = FALSE)
  }
  if (is.null(weights)) {
    w <- rep(1, nrow(design))
  } else if (is.numeric(weights)) {
    w <- weights
  } else {
    w <- design[[awf_varname(weights)]]
  }
  if (length(w) != nrow(design) || anyNA(w) || any(w < 0)) {
    stop("`weights` must be nonnegative and nonmissing, one per row.",
         call. = FALSE)
  }
  survey::svydesign(ids = ~1, weights = w, data = design)
}

awf_varname <- function(x) {
  if (inherits(x, "formula")) {
    if (length(x) != 2 || !is.name(x[[2]])) {
      stop("Use a one-sided formula naming one variable, such as `~income`; ",
           "create transformed variables in the data first.", call. = FALSE)
    }
    return(as.character(x[[2]]))
  }
  if (is.character(x) && length(x) == 1) return(x)
  stop("Give the variable as a one-sided formula such as `~income`, or as a ",
       "string.", call. = FALSE)
}

# Sampling weights; zero for observations removed by subset() on a
# linearization design.
awf_weights <- function(design) {
  if (inherits(design, "svyrep.design")) {
    w <- stats::weights(design, type = "sampling")
  } else {
    w <- stats::weights(design)
  }
  w[!is.finite(w)] <- 0
  as.numeric(w)
}

# Weighted percentile with the definition of Stata's _pctile (and centile)
# for weighted data: with x sorted and cumulative weight shares S(i), find the
# first i with S(i) > p/100; the percentile is (x(i-1) + x(i))/2 if
# S(i-1) = p/100, and x(i) otherwise. Unit weights give the unweighted rule.
# Stata treats shares within about 1e-7 of p/100 as equal; comparing shares
# with that tolerance reproduced Stata's _pctile in 4,400 near-tie test cases
# (weights such as 0.1 and 0.7 whose sums are not exact in binary), and at
# every percentile from 0.0001 to 99.9999 in 3,900 tail cases; beyond that
# range near-ties can resolve differently. Zero weights are ignored, as in
# Stata; negative (calibration) weights are kept, as in the estimates.
awf_pctile <- function(x, w, p) {
  tol <- 1e-7
  # Sum the weights at each distinct value, so that the result does not
  # depend on the order of tied values (which matters with signed
  # calibration weights; with positive weights the result is unchanged)
  u <- unique(x)
  w <- as.numeric(rowsum(w, match(x, u), reorder = TRUE))
  x <- u[sort(unique(match(x, u)))]
  n <- length(x)
  o <- order(x)
  x <- x[o]
  S <- cumsum(w[o]) / sum(w)
  P <- p / 100
  # The first share that reaches P (within the tolerance): if it equals P,
  # average with the next value
  i <- which(S >= P - tol)[1]
  if (is.na(i)) i <- n
  if (i < n && abs(S[i] - P) <= tol) (x[i] + x[i + 1]) / 2 else x[i]
}

# Design degrees of freedom, as in Stata's svy, subpop(): the number of PSUs
# minus the number of strata, over the strata that contain at least one
# observation of the estimation sample. Within those strata every PSU in the
# design counts, including PSUs without sample observations; rows removed by
# subset() on the design do not count. Replicate-weight designs use
# survey::degf(), except that, as in Stata, BRR uses the number of
# replicates minus one and bootstrap and successive-difference weights use the
# normal distribution, unless the degrees of freedom were given to
# svrepdesign().
awf_df <- function(design, sample, in_design) {
  if (inherits(design, "svyrep.design")) {
    df <- survey::degf(design)
    if (isTRUE(attr(df, "set-by-user"))) return(as.numeric(df))
    if (design$type %in% c("bootstrap", "subbootstrap", "mrbbootstrap",
                           "successive-difference", "ACS")) {
      return(NA_real_)
    }
    # Stata uses the number of replicates minus one for BRR; the survey
    # package uses the rank of the replicate weights, which is smaller when
    # the Hadamard matrix has more columns than there are strata
    if (design$type %in% c("BRR", "Fay")) {
      rw <- design$repweights
      nrep <- if (inherits(rw, "repweights_compressed")) ncol(rw$weights)
              else ncol(rw)
      return(nrep - 1)
    }
    return(as.numeric(df))
  }
  strata <- design$strata[[1]]
  keep <- in_design & strata %in% unique(strata[sample])
  pairs <- unique(data.frame(s = strata[keep], p = design$cluster[[1]][keep]))
  nrow(pairs) - length(unique(strata[keep]))
}

awf_crit <- function(level, df) {
  a <- (1 - level) / 2
  if (is.na(df) || !is.finite(df)) stats::qnorm(1 - a) else stats::qt(1 - a, df)
}

awf_notify <- function(x) {
  if (x$n_dropped > 0) {
    warning(sprintf(paste0(
      "%d observations (%.2f%% of the weighted sample) have %s <= 0 and were ",
      "excluded, so the indices describe the population with positive %s. ",
      "To keep them, bottom-code with `bcn` (an absolute floor; Kraay et al. ",
      "2023 use $0.50/day in 2017 PPP) or `bcp` (a percentile)."),
      x$n_dropped, x$pct_dropped, x$variable, x$variable), call. = FALSE)
  }
  if (x$n_bc > 0) {
    src <- if (is.na(x$bcp)) "" else
      sprintf(paste0(", percentile %s of the weighted distribution of %s. ",
                     "The floor is estimated from the sample but treated ",
                     "as fixed in the standard errors"),
              format(x$bcp), x$variable)
    message(sprintf(paste0(
      "%d observations (%.2f%% of the weighted sample) have %s < %s, ",
      "including %d with %s <= 0; all were bottom-coded to %s%s."),
      x$n_bc, x$pct_bc, x$variable, format(x$bc_value), x$n_nonpos,
      x$variable, format(x$bc_value), src))
  }
}
