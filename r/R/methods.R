#' Methods for awf results
#'
#' @param x,object An object returned by [awf()].
#' @param parm The indices for which to return intervals, as names or
#'   positions.
#' @param level Confidence level.
#' @param digits Number of significant digits to print.
#' @param row.names,optional Ignored.
#' @param ... Ignored.
#' @name awf-methods
#' @return `coef()` returns a named vector of the four indices. `vcov()`
#'   returns their variance matrix. `confint()` returns a matrix of
#'   confidence intervals. `as.data.frame()` returns the table of estimates.
NULL

#' @rdname awf-methods
#' @export
print.awf <- function(x, digits = 4, ...) {
  cat("Distribution-sensitive indices of Kraay et al. (2023)\n")
  cat(sprintf("Income variable: %-20s Number of obs     = %s\n",
              x$variable, format(x$n, big.mark = ",")))
  cat(sprintf("Reference income z = %-15s Population size   = %s\n",
              format(x$z), format(round(x$n_pop), big.mark = ",")))
  cat(sprintf("Mean income (ybar) = %-15s Design df         = %s\n\n",
              format(signif(x$ybar, 7)), format(x$df)))
  tab <- x$estimates
  rownames(tab) <- tab$index
  tab$index <- NULL
  names(tab) <- c("Estimate", "Std. Error",
                  sprintf("%g%% lower", 100 * x$level),
                  sprintf("%g%% upper", 100 * x$level))
  print(signif(as.matrix(tab), digits))
  cat("\nW: welfare index, mean of z/y (Eq. 1); C: censored index, mean of",
      "z/min(y, z) (Eq. 2);\nP = C - 1 (Eq. 3); I: inequality index, mean of",
      "ybar/y (Eq. 6). W = (z/ybar) x I.\n")
  invisible(x)
}

#' @rdname awf-methods
#' @export
coef.awf <- function(object, ...) {
  stats::setNames(object$estimates$estimate, object$estimates$index)
}

#' @rdname awf-methods
#' @export
vcov.awf <- function(object, ...) object$vcov

#' @rdname awf-methods
#' @export
confint.awf <- function(object, parm, level = 0.95, ...) {
  if (!is.numeric(level) || length(level) != 1 || is.na(level) ||
      level <= 0 || level >= 1) {
    stop("`level` must be a single number between 0 and 1.", call. = FALSE)
  }
  b <- stats::coef(object)
  se <- sqrt(diag(object$vcov))
  if (missing(parm)) parm <- names(b)
  crit <- awf_crit(level, object$df)
  a <- (1 - level) / 2
  ci <- cbind(b - crit * se, b + crit * se)
  dimnames(ci) <- list(names(b),
                       paste(format(100 * c(a, 1 - a), trim = TRUE), "%"))
  ci[parm, , drop = FALSE]
}

#' @rdname awf-methods
#' @export
as.data.frame.awf <- function(x, row.names = NULL, optional = FALSE, ...) {
  x$estimates
}
