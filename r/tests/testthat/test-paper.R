# Published values of Kraay et al. (2023), Tables 3.1, 3.2 and 4.1 and
# Sections 3.1 and 4.3, listed in inst/extdata/paper_values.csv. Needs the
# paper's binned data (about 144 MB), so it runs only when the environment
# variable AWF_BINS points to GlobalDist1000bins_1990-2019.dta.

test_that("awf reproduces the published values of Kraay et al. (2023)", {
  skip_on_cran()
  bins_path <- Sys.getenv("AWF_BINS")
  skip_if(bins_path == "" || !file.exists(bins_path),
          "set AWF_BINS to the path of GlobalDist1000bins_1990-2019.dta")
  skip_if_not_installed("haven")

  ref <- utils::read.csv(system.file("extdata", "paper_values.csv",
                                     package = "awf"),
                         stringsAsFactors = FALSE)
  bins <- as.data.frame(haven::read_dta(bins_path))
  bins <- bins[bins$year %in% unique(ref$year), ]

  for (k in seq_len(nrow(ref))) {
    r <- ref[k, ]
    rows <- bins$year == r$year &
      switch(r$scope,
             world   = TRUE,
             region  = bins$region_code == r$key,
             country = bins$code == r$key)
    res <- awf(bins[rows, ], ~welf, z = r$z, bcn = 0.5, weights = ~pop,
               quiet = TRUE)
    value <- switch(r$stat,
                    ybar   = res$ybar,
                    pct_bc = res$pct_bc,
                    unname(coef(res)[r$stat]))
    tol <- 0.5 * 10^(-r$decimals) + 1e-9
    expect_true(abs(value - r$paper) <= tol,
                label = sprintf("%s %s %d z=%g %s: awf %.5f, paper %s",
                                r$source, r$key, r$year, r$z, r$stat, value,
                                format(r$paper)))
  }
})

test_that("the package's copy of the published values matches the repository's", {
  root_copy <- test_path("..", "..", "..", "reference", "paper_values.csv")
  skip_if_not(file.exists(root_copy), "not run from a repository checkout")
  expect_identical(
    readLines(root_copy),
    readLines(system.file("extdata", "paper_values.csv", package = "awf"))
  )
})
