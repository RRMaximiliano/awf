set.seed(20261129)
n <- 600
d <- data.frame(
  y   = exp(rnorm(n, 4, 1)),
  wt  = sample(1:5, n, replace = TRUE),
  psu = rep(1:60, each = 10),
  str = rep(1:6, each = 100)
)
des <- survey::svydesign(ids = ~psu, strata = ~str, weights = ~wt, data = d)
wmean <- function(x, w) sum(w * x) / sum(w)

test_that("estimates equal Equations (1), (2), (3) and (6)", {
  z <- 80
  res <- awf(des, ~y, z = z)
  ybar <- wmean(d$y, d$wt)
  expect_equal(unname(coef(res)["W"]), wmean(z / d$y, d$wt))
  expect_equal(unname(coef(res)["C"]), wmean(z / pmin(d$y, z), d$wt))
  expect_equal(unname(coef(res)["P"]), wmean(z / pmin(d$y, z), d$wt) - 1)
  expect_equal(unname(coef(res)["I"]), wmean(ybar / d$y, d$wt))
  expect_equal(res$ybar, ybar)
  expect_equal(unname(coef(res)["W"]), z / res$ybar * unname(coef(res)["I"]))
})

test_that("standard errors match svymean and the delta method", {
  res <- awf(des, ~y, z = 80)
  d2 <- transform(d, w_i = 80 / y, c_i = 80 / pmin(y, 80), inv = 1 / y)
  des2 <- survey::svydesign(ids = ~psu, strata = ~str, weights = ~wt,
                            data = d2)
  m <- survey::svymean(~ w_i + c_i, des2)
  expect_equal(res$estimates$se[1:3], as.numeric(survey::SE(m))[c(1, 2, 2)])
  m2 <- survey::svymean(~ y + inv, des2)
  dm <- survey::svycontrast(m2, quote(y * inv))
  expect_equal(res$estimates$se[4], as.numeric(survey::SE(dm)))
})

test_that("a formula, a string, and a data frame give the same estimates", {
  a <- awf(des, ~y, z = 80)
  b <- awf(des, "y", z = 80)
  expect_equal(coef(a), coef(b))
  srs <- survey::svydesign(ids = ~1, weights = ~wt, data = d)
  expect_equal(coef(awf(d, ~y, z = 80, weights = ~wt)),
               coef(awf(srs, ~y, z = 80)))
  expect_equal(coef(awf(d, ~y, z = 80, weights = d$wt)),
               coef(awf(srs, ~y, z = 80)))
  expect_equal(unname(coef(awf(d, ~y, z = 80))["W"]), mean(80 / d$y))
})

test_that("nonpositive incomes are excluded with a warning", {
  d0 <- d
  d0$y[1:10] <- 0
  d0$y[11:12] <- -3
  d0$y[13:15] <- NA
  des0 <- survey::svydesign(ids = ~psu, strata = ~str, weights = ~wt,
                            data = d0)
  expect_warning(res <- awf(des0, ~y, z = 80), "12 observations")
  keep <- d0$y > 0 & !is.na(d0$y)
  expect_equal(unname(coef(res)["W"]), wmean(80 / d0$y[keep], d0$wt[keep]))
  expect_equal(res$n, sum(keep))
  expect_equal(res$n_dropped, 12)
  expect_silent(awf(des0, ~y, z = 80, quiet = TRUE))
})

test_that("bcn() bottom-codes at the floor", {
  d0 <- d
  d0$y[1:10] <- 0
  des0 <- survey::svydesign(ids = ~psu, strata = ~str, weights = ~wt,
                            data = d0)
  expect_message(res <- awf(des0, ~y, z = 80, bcn = 10), "bottom-coded")
  ybc <- pmax(d0$y, 10)
  expect_equal(unname(coef(res)["W"]), wmean(80 / ybc, d0$wt))
  expect_equal(res$n, n)
  expect_equal(res$n_bc, sum(d0$y < 10))
  expect_equal(res$pct_bc, 100 * wmean(d0$y < 10, d0$wt))
})

test_that("bcp() follows Stata's weighted percentile rule", {
  # Unweighted: n p / 100 an integer averages the two order statistics
  expect_equal(awf_pctile(c(4, 1, 3, 2), rep(1, 4), 50), 2.5)
  expect_equal(awf_pctile(c(4, 1, 3, 2, 5), rep(1, 5), 50), 3)
  # Weighted: P = 3 falls exactly on W(2) = 3, so average x(2) and x(3)
  expect_equal(awf_pctile(c(1, 2, 3), c(1, 2, 3), 50), 2.5)
  expect_equal(awf_pctile(c(1, 2, 3), c(1, 1, 4), 50), 3)
  expect_equal(awf_pctile(c(10, 20), c(1, 1), 10), 10)
  # P falls on a cumulative weight only within rounding, as in Stata:
  # Stata's _pctile [aw=w], p(50) gives 6 here
  expect_equal(awf_pctile(c(1, 2, 10), c(0.1, 0.7, 0.8), 50), 6)
  # Several shares within 1e-7 of P: Stata averages at the first one
  expect_equal(awf_pctile(1:5, c(1e9, 1, 1, 1, 1e9 - 3), 50), 1.5)
  expect_equal(awf_pctile(1:3, c(5e6, 1, 5e6 - 1), 50), 1.5)

  d0 <- d
  d0$y[1:200] <- 0
  des0 <- survey::svydesign(ids = ~psu, strata = ~str, weights = ~wt,
                            data = d0)
  expect_error(awf(des0, ~y, z = 80, bcp = 5), "cannot be used")
})

test_that("arguments are checked", {
  expect_error(awf(des, ~y, z = 0), "positive")
  expect_error(awf(des, ~y, z = 80, bcn = 1, bcp = 1), "together")
  expect_error(awf(des, ~y, z = 80, bcp = 100), "between 0 and 100")
  expect_error(awf(des, ~y, z = 80, bcn = -1), "positive")
  expect_error(awf(des, ~nope, z = 80), "not found")
  expect_error(awf(des, ~ y + wt, z = 80), "one variable")
  expect_error(awf(des, ~ I(y * 2), z = 80), "one variable")
  expect_error(awf(d, ~y, z = 80, weights = ~ I(wt * 2)), "one variable")
  expect_error(awf(list(), ~y, z = 80), "survey design or a data frame")
  expect_error(awf(des, ~y, z = 80, level = 95), "between 0 and 1")
  expect_error(confint(awf(des, ~y, z = 80), level = 95), "between 0 and 1")
})

test_that("subsets are domain estimates and leave the design alone", {
  res <- awf(des, ~y, z = 80, subset = str <= 3)
  d2 <- transform(d, w_i = 80 / y)
  des2 <- survey::svydesign(ids = ~psu, strata = ~str, weights = ~wt,
                            data = d2)
  m <- survey::svymean(~w_i, subset(des2, str <= 3))
  expect_equal(unname(coef(res)["W"]), unname(coef(m)))
  expect_equal(res$estimates$se[1], as.numeric(survey::SE(m)))
  # Degrees of freedom count the strata that contain the subpopulation
  # (3 strata x 10 PSUs), as Stata's svy, subpop() does
  expect_equal(res$df, 27)
  expect_equal(awf(des, ~y, z = 80, subset = psu %% 2 == 0)$df,
               survey::degf(des))
  # A subsetted design gives the same estimates and standard errors
  res2 <- awf(subset(des, str <= 3), ~y, z = 80)
  expect_equal(coef(res2), coef(res))
  expect_equal(res2$estimates$se, res$estimates$se)
  expect_equal(res2$df, res$df)
  # The subset is evaluated in the data, with variables from the caller
  cut <- 3
  expect_equal(coef(awf(des, ~y, z = 80, subset = str <= cut)), coef(res))
  expect_error(awf(des, ~y, z = 80, subset = "a"), "logical")
  expect_false(".awf_W" %in% names(des$variables))
})

test_that("methods and contributions are consistent", {
  res <- awf(des, ~y, z = 80, bcn = 5, quiet = TRUE)
  expect_named(coef(res), c("W", "C", "P", "I"))
  expect_equal(dim(vcov(res)), c(4L, 4L))
  ci <- confint(res)
  expect_equal(unname(ci[, 1]), res$estimates$lower)
  expect_equal(unname(confint(res, "W", level = 0.9)[1, 2]),
               unname(coef(res)["W"] + qt(0.95, res$df) * res$estimates$se[1]))
  expect_s3_class(as.data.frame(res), "data.frame")
  expect_output(print(res), "Kraay et al")

  k <- awf_contributions(des, ~y, z = 80, bcn = 5)
  expect_equal(nrow(k), n)
  for (x in c("W", "C", "P", "I")) {
    expect_equal(wmean(k[[x]], d$wt), unname(coef(res)[x]))
  }
})

test_that("a zero variance of I gives a zero standard error", {
  res <- awf(data.frame(y = c(2, 2, 10, 10)), ~y, z = 8)
  expect_equal(unname(coef(res)["I"]), 1.8)
  expect_equal(res$estimates$se[4], 0)
})

test_that("replicate designs keep rows with zero full-sample weight", {
  dd <- data.frame(y = c(1, 2, 4, 8), w = c(1, 1, 0, 1))
  rw <- cbind(c(0, 1, 1, 1), c(1, 0, 1, 1), c(1, 1, 0, 1), c(1, 1, 1, 0))
  rdes <- survey::svrepdesign(data = dd, weights = ~w, repweights = rw,
                              type = "JK1", scale = 3 / 4,
                              combined.weights = TRUE)
  res <- awf(rdes, ~y, z = 8, quiet = TRUE)
  rdes2 <- update(rdes, w_i = 8 / y)
  m <- survey::svymean(~w_i, rdes2)
  expect_equal(unname(coef(res)["W"]), unname(coef(m)))
  expect_equal(res$estimates$se[1], as.numeric(survey::SE(m)))
})

test_that("replicate degrees of freedom follow Stata and honor degf", {
  set.seed(5)
  bdes <- survey::as.svrepdesign(des, type = "bootstrap", replicates = 6)
  res_b <- awf(bdes, ~y, z = 80)
  expect_true(is.na(res_b$df))
  expect_equal(res_b$estimates$upper[1],
               unname(coef(res_b)["W"]) + qnorm(0.975) * res_b$estimates$se[1])
  # BRR: Stata uses the number of replicates minus one (here 8 Hadamard
  # replicates for 6 strata, where the rank-based value would be 6)
  brr_data <- data.frame(y = exp(rnorm(12)), psu = rep(1:2, 6),
                         str = rep(1:6, each = 2))
  brr <- survey::as.svrepdesign(
    survey::svydesign(ids = ~psu, strata = ~str, data = brr_data,
                      weights = rep(1, 12), nest = TRUE),
    type = "BRR")
  expect_equal(awf(brr, ~y, z = 2)$df, ncol(brr$repweights$weights) - 1)
  jdes <- survey::as.svrepdesign(des, type = "JKn")
  expect_equal(awf(jdes, ~y, z = 80)$df, as.numeric(survey::degf(jdes)))
  rw <- matrix(c(2, 0, 1, 1, 0, 2, 1, 1, 1, 1, 2, 0, 1, 1, 0, 2), 4)
  sdes <- survey::svrepdesign(data = data.frame(y = c(1, 2, 4, 8), w = 1),
                              weights = ~w, repweights = rw,
                              type = "successive-difference", degf = 3)
  res <- awf(sdes, ~y, z = 8)
  expect_equal(res$df, 3)
  expect_equal(res$estimates$upper[1],
               unname(coef(res)["W"]) + qt(0.975, 3) * res$estimates$se[1])
})

test_that("degrees of freedom count PSUs exactly", {
  big <- data.frame(y = c(1, 2, 4, 8), psu = 1e15 + 0:3, g = c(1, 1, 2, 2))
  bdes <- survey::svydesign(ids = ~psu, data = big, weights = rep(1, 4))
  expect_equal(awf(bdes, ~y, z = 8)$df, 3)
  # Rows removed by subset() on a calibrated design (kept with zero weight)
  # do not count, as in survey::degf()
  pdes <- survey::postStratify(bdes, ~g, data.frame(g = 1:2, Freq = c(10, 10)))
  sub <- subset(pdes, psu != 1e15 + 3)
  expect_equal(awf(sub, ~y, z = 8)$df, survey::degf(sub))
})

test_that("the percentile ignores zero weights and handles the tails", {
  expect_equal(awf_pctile(c(2, 10, 20), c(1, 1, 1), 99.999999), 20)
  d0 <- data.frame(y = c(1, 2, 100, 200, 300), w = c(1, 0, 0, 1, 1))
  # Stata: _pctile y [aw=w], p(33.33333333) ignores the zero-weight rows
  expect_equal(awf(d0, ~y, z = 8, bcp = 100 / 3, weights = ~w,
                   quiet = TRUE)$bc_value, 100.5)
})

test_that("infinite z and floors are rejected", {
  d0 <- data.frame(y = c(2, 10, 20))
  expect_error(awf(d0, ~y, z = Inf), "positive")
  expect_error(awf(d0, ~y, z = 8, bcn = Inf), "positive")
})

test_that("non-finite incomes are treated as missing", {
  res <- awf(data.frame(y = c(1, 3, 5, Inf, NaN)), ~y, z = 8)
  expect_equal(res$n, 3)
  expect_equal(unname(coef(res)["W"]), mean(8 / c(1, 3, 5)))
})

test_that("bcp keeps negative calibration weights, as the estimates do", {
  d0 <- data.frame(y = c(1, 3, 5, 10), x = c(0, 1, 2, 4))
  cal <- survey::calibrate(
    survey::svydesign(ids = ~1, weights = rep(1, 4), data = d0),
    ~x, c(`(Intercept)` = 4, x = 15))
  expect_true(any(weights(cal) < 0))
  res <- awf(cal, ~y, z = 8, bcp = 25, quiet = TRUE)
  expect_gte(res$pct_bc, 0)
  w <- weights(cal)
  expect_equal(res$bc_value, awf_pctile(d0$y, w, 25))
})

test_that("the percentile does not depend on the order of tied values", {
  set.seed(9)
  y <- sample(c(1, 1, 3, 5, 8), 100, TRUE)
  w <- runif(100)
  w[3] <- -0.5
  o <- sample(100)
  expect_equal(awf_pctile(y, w, 5), awf_pctile(y[o], w[o], 5))
})
