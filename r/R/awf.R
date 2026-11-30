#' Distribution-sensitive welfare, poverty, and inequality indices
#'
#' Estimates the four indices of Kraay et al. (2023) for an income or
#' consumption variable and a reference income `z`. Standard errors follow
#' the survey design. Each index is a survey-weighted mean over the
#' estimation sample:
#'
#' * W, the welfare index, is the mean of \eqn{z/y_i} (Equation 1). It is
#'   the average factor by which incomes must be multiplied to reach `z`.
#' * C, the censored welfare index, is the mean of \eqn{z/\min(y_i, z)}
#'   (Equation 2). It is W after incomes above `z` are set to `z`.
#' * P, the poverty index, is \eqn{C - 1} (Equation 3). It is the average
#'   growth rate needed to reach `z`. People at or above `z` contribute 0.
#' * I, the inequality index, is the mean of \eqn{\bar{y}/y_i} (Equation 6).
#'
#' The indices satisfy \eqn{W = (z/\bar{y}) I}. When `z = 25` and income is
#' in 2017 PPP dollars per person per day, W is the World Bank's prosperity
#' gap.
#'
#' @section Low incomes:
#' The indices divide `z` by each income. They are undefined for incomes at
#' or below zero, and incomes close to zero dominate them. `awf()` handles
#' low incomes in one of three ways.
#'
#' **A fixed floor, the recommended method.** `bcn` sets every income below
#' the floor to the floor, including zero and negative incomes. Kraay et al.
#' (2023, Section 3.1) set every income below 0.50 dollars per day to 0.50,
#' in 2017 PPP dollars. They took the value from the consumption-floor method
#' of Ravallion (2016). For income in 2017 PPP dollars per person per day,
#' use `bcn = 0.5`. For income in other units, convert that floor into those
#' units. Because the floor is a fixed number, the standard errors need no
#' adjustment.
#'
#' **A percentile floor, for sensitivity checks.** `bcp` sets the floor at a
#' percentile of `y` in the estimation sample, weighted by the sampling
#' weights. `awf()` stops with an error if that percentile is zero or
#' negative. The paper does not use this method. Use it to see how much the
#' indices change with the floor, not for your main estimates. The floor
#' comes from the same sample, but the standard errors treat it as fixed.
#'
#' **No floor, the default.** `awf()` excludes observations with `y <= 0`.
#' The indices then describe only the population with positive income. A
#' warning reports how many observations were excluded.
#'
#' `awf()` applies the floor before it computes any index, including
#' \eqn{\bar{y}}. It treats non-finite incomes, `Inf` and `NaN`, as missing.
#'
#' @section Subpopulations:
#' Use the `subset` argument for a subpopulation. It is the equivalent of
#' `if` in Stata. Observations outside the subpopulation still contribute to
#' the design, so the estimate is a domain estimate. The same holds for
#' observations with missing `y`, and for observations with `y <= 0` when
#' there is no floor.
#'
#' The degrees of freedom are the number of PSUs minus the number of strata,
#' counted over the strata that contain the subpopulation, as in Stata.
#' Passing `subset(design, condition)` instead gives the same estimates and
#' standard errors. In that case, the survey package drops the rows outside
#' the subpopulation, and the degrees of freedom count only the PSUs that
#' remain.
#'
#' @section Standard errors:
#' W, C, and P are survey means of each observation's contribution, from
#' [survey::svymean()]. For I, `awf()` writes
#' \eqn{I = \bar{y} \times} mean\eqn{(1/y_i)}. It then applies the delta
#' method to the joint survey variance of \eqn{\bar{y}} and
#' mean\eqn{(1/y_i)}, so the standard error of I accounts for the estimation
#' of \eqn{\bar{y}}. Confidence intervals use the t distribution with the
#' design degrees of freedom.
#'
#' With `bcp`, the standard errors treat the estimated floor as fixed. They
#' are therefore conditional on the floor that the sample produced. W and C
#' give the most weight to the lowest incomes, so the floor's sampling
#' variability can be large. In a simulation with `bcp = 5`, re-estimating
#' the floor in each bootstrap replicate made the standard error of W about
#' three times larger. For inference, use a fixed floor with `bcn`, as the
#' paper does.
#'
#' @section Agreement with Stata:
#' `awf()` follows the same rules as the Stata command `awf`. Estimates,
#' standard errors, and degrees of freedom agree with Stata to numerical
#' precision. In the following cases, the Stata and R survey engines handle
#' the design differently, and results can differ:
#'
#' * A stratum with a single sampling unit. Stata reports missing standard
#'   errors. The survey package stops with an error unless
#'   `options(survey.lonely.psu)` is set.
#' * A replicate weight that gives zero weight to every observation of the
#'   subpopulation.
#' * Degrees of freedom with replicate weights. For the full sample, R
#'   follows Stata: the number of replicates minus one for BRR, and the
#'   normal distribution for bootstrap and successive-difference weights.
#'   For jackknife weights, R uses [survey::degf()], which equals Stata's
#'   value when Stata's `jkrweight()` has the `stratum()` option. Without
#'   that option, Stata uses the number of replicates minus one. For a
#'   subpopulation with jackknife weights, Stata counts only the replicates
#'   that change the weight of a subpopulation observation, so its degrees
#'   of freedom can be smaller. To use a specific value in R, pass `degf` to
#'   [survey::svrepdesign()].
#' * A PSU in which every observation has zero weight. R cannot tell it
#'   apart from rows that `subset()` removed, and leaves it out of the
#'   degrees of freedom. Stata counts it.
#' * Stata's `svyset, dofsubpop` setting, which changes Stata's degrees of
#'   freedom for subpopulations. R has no equivalent.
#' * A poststratified design with a subpopulation that misses whole sampling
#'   strata. The survey package includes those strata in the variance,
#'   because they affect the poststratification weights. Stata leaves them
#'   out.
#' * `bcp` when a cumulative weight share is within about 1e-7 of the
#'   percentile but not equal to it, or when the percentile is below 0.0001
#'   or above 99.9999. Stata's `_pctile` resolves these near-ties with its
#'   own floating-point arithmetic. R matches it in 8,300 test cases but not
#'   in every constructed case.
#'
#' With calibrated designs, R uses the calibrated weights for `bcp`. The
#' Stata command does not allow `bcp()` with calibrated weights.
#'
#' @param design A survey design from [survey::svydesign()] or
#'   [survey::svrepdesign()], or a data frame. A data frame is treated as a
#'   simple random sample, with sampling weights from `weights`.
#' @param y The income variable, as a one-sided formula such as `~income` or
#'   as a string.
#' @param z Reference income, a positive number.
#' @param bcn Optional fixed floor, a positive number. This is the paper's
#'   method. Use `bcn = 0.5` for income in 2017 PPP dollars per day.
#' @param bcp Optional percentile for the floor, strictly between 0 and 100.
#'   Use it for sensitivity checks. You cannot combine it with `bcn`.
#' @param subset Optional logical condition, evaluated in the data, that
#'   defines a subpopulation, such as `subset = region == "North"`.
#' @param weights Sampling weights when `design` is a data frame, as a
#'   one-sided formula, a string, or a numeric vector. Ignored for survey
#'   designs.
#' @param level Confidence level for the intervals.
#' @param quiet If `TRUE`, `awf()` does not print the message about the floor
#'   or the warning about excluded observations.
#'
#' @return An object of class `"awf"`, with methods for [print()], [coef()],
#'   [vcov()], [confint()], and [as.data.frame()]. Its elements include:
#'
#'   * `estimates`, a data frame with the columns `index`, `estimate`, `se`,
#'     `lower`, and `upper`
#'   * `vcov`, the variance matrix of the estimates
#'   * `z`, the reference income
#'   * `ybar`, mean income after the floor
#'   * `n`, the number of observations in the estimation sample
#'   * `n_pop`, the estimated population size
#'   * `df`, the design degrees of freedom
#'   * `bc_value`, the floor
#'   * `n_bc` and `pct_bc`, the number and weighted percentage of
#'     observations set to the floor
#'   * `n_nonpos`, the number of observations with `y <= 0`
#'   * `n_dropped` and `pct_dropped`, the number and weighted percentage of
#'     observations excluded because `y <= 0`
#'
#' @references Kraay, A., C. Lakner, B. Ozler, B. Decerf, D. Jolliffe,
#'   O. Sterck, and N. Yonzan (2023). A New Distribution Sensitive Index for
#'   Measuring Welfare, Poverty, and Inequality. World Bank Policy Research
#'   Working Paper 10470.
#'
#' @seealso [awf_contributions()] returns each observation's contribution to
#'   the indices.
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
#' # The prosperity gap, with the paper's floor of 0.50 dollars per day
#' awf(des, ~income, z = 25, bcn = 0.5)
#'
#' # The first two strata only
#' awf(des, ~income, z = 25, bcn = 0.5, subset = stratum <= 2)
#'
#' # A data frame with weights, treated as a simple random sample
#' awf(d, ~income, z = 25, bcn = 0.5, weights = ~weight)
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
#' Returns each observation's contribution to W, C, P, and I. It applies the
#' same estimation sample and floor as [awf()]. The weighted means of the
#' columns `W`, `C`, `P`, and `I` over the estimation sample are the indices.
#' It is the R equivalent of the `keepvars` option of the Stata command.
#'
#' @inheritParams awf
#' @return A data frame with one row for each row of the design's data, in
#'   the same order. The columns are `z`, `y` (income after the floor),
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
