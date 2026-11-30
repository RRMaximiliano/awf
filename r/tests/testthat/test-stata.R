# The R package must reproduce the Stata command. The fixtures are written by
# test/make_reference.do in the repository: synthetic survey data
# (fixtures/survey.csv) and Stata's awf results for 20 cases covering
# stratified cluster, cluster-only, unweighted, and jackknife designs, with
# subpopulations and each low-income option (fixtures/stata_awf.csv).

survey_data <- utils::read.csv(test_path("fixtures", "survey.csv"))
stata <- utils::read.csv(test_path("fixtures", "stata_awf.csv"),
                         stringsAsFactors = FALSE)

make_design <- function(spec, data) {
  switch(
    spec,
    "psu [pw=wt], strata(str)" =
      survey::svydesign(ids = ~psu, strata = ~str, weights = ~wt, data = data),
    "psu [pw=wfrac], strata(str)" =
      survey::svydesign(ids = ~psu, strata = ~str, weights = ~wfrac,
                        data = data),
    "psu [pw=wt], strata(str) poststrata(grp) postweight(pstot)" =
      survey::postStratify(
        survey::svydesign(ids = ~psu, strata = ~str, weights = ~wt,
                          data = data),
        ~grp, data.frame(grp = 0:2, Freq = c(3000, 2000, 4000))
      ),
    "psu [pw=wt]" =
      survey::svydesign(ids = ~psu, weights = ~wt, data = data),
    "_n" =
      survey::svydesign(ids = ~1, weights = rep(1, nrow(data)), data = data),
    "[pw=wt], jkrweight(jk*) vce(jackknife) mse" =
      survey::svrepdesign(data = data, weights = ~wt,
                          repweights = "^jk[0-9]+$", type = "JK1",
                          scale = 9 / 10, mse = TRUE),
    "[pw=wz], jkrweight(jk*) vce(jackknife) mse" =
      survey::svrepdesign(data = data, weights = ~wz,
                          repweights = "^jk[0-9]+$", type = "JK1",
                          scale = 9 / 10, mse = TRUE),
    stop("unknown design: ", spec)
  )
}

# Translate a Stata option string such as "if grp == 1, z(300) bcn(40)"
parse_options <- function(opt) {
  cond <- if (grepl("^if ", opt)) sub("^if (.*?),.*$", "\\1", opt) else NULL
  grab <- function(name) {
    m <- regmatches(opt, regexec(paste0(name, "\\(([0-9.]+)\\)"), opt))[[1]]
    if (length(m)) as.numeric(m[2]) else NULL
  }
  list(cond = cond, z = grab("z"), bcn = grab("bcn"), bcp = grab("bcp"))
}

for (case in unique(stata$case)) {
  ref <- stata[stata$case == case, ]
  test_that(paste("matches Stata:", case), {
    des <- make_design(ref$design[1], survey_data)
    o <- parse_options(ref$options[1])
    cond <- if (is.null(o$cond)) NULL else str2lang(o$cond)
    res <- suppressWarnings(suppressMessages(eval(bquote(
      awf(des, ~y, z = .(o$z), bcn = .(o$bcn), bcp = .(o$bcp),
          subset = .(cond))
    ))))
    est <- res$estimates
    expect_equal(est$index, ref$index)
    expect_equal(est$estimate, ref$estimate, tolerance = 1e-10)
    expect_equal(est$se, ref$se, tolerance = 1e-8)
    expect_equal(res$df, ref$df[1])
    expect_equal(res$n, ref$n[1])
    expect_equal(res$n_pop, ref$n_pop[1], tolerance = 1e-12)
    expect_equal(res$ybar, ref$ybar[1], tolerance = 1e-10)
    expect_equal(res$n_bc, ref$n_bc[1])
    expect_equal(res$pct_bc, ref$pct_bc[1], tolerance = 1e-10)
    expect_equal(res$n_dropped, ref$n_dropped[1])
    expect_equal(res$pct_dropped, ref$pct_dropped[1], tolerance = 1e-10)
    if (is.na(ref$bc_value[1])) {
      expect_true(is.na(res$bc_value))
    } else {
      expect_equal(res$bc_value, ref$bc_value[1], tolerance = 1e-12)
    }
  })
}
