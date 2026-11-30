# Reproducing Kraay et al. (2023)

This article recomputes the published results of Kraay et al. (2023)
with awf. It uses the same data and settings as the paper.

## Get the paper’s data

The paper uses the global income distribution of Mahler, Yonzan, and
Lakner (2022). It has 1,000 bins per country and year, from 1990 to
2019, in 2017 PPP dollars per person per day. The World Bank link in the
paper’s replication package no longer works. The code below downloads
the copy that Our World in Data archived, and checks its MD5 checksum,
`4b16b3f0756675e086062f289cce64a7`, against the original file’s.

``` r

library(awf)

bins_file <- Sys.getenv("AWF_BINS")
if (bins_file == "") {
  bins_file <- file.path(tempdir(), "GlobalDist1000bins_1990-2019.dta")
  if (!file.exists(bins_file)) {
    options(timeout = 900)
    utils::download.file(
      "https://snapshots.owid.io/4b/16b3f0756675e086062f289cce64a7",
      bins_file, mode = "wb", quiet = TRUE
    )
  }
}
stopifnot(unname(tools::md5sum(bins_file)) ==
            "4b16b3f0756675e086062f289cce64a7")

bins <- as.data.frame(haven::read_dta(bins_file))
bins <- bins[bins$year %in% c(1990, 2018, 2019), ]
```

## Use the paper’s settings

The paper weights each bin by its population. It sets every income below
\$0.50 per day to \$0.50 (Section 3.1). In awf, these settings are
`weights = ~pop` and `bcn = 0.5`:

``` r

paper_awf <- function(rows, z) {
  awf(bins[rows, ], ~welf, z = z, bcn = 0.5, weights = ~pop, quiet = TRUE)
}
```

## Table 3.1: the world in 1990 and 2019

``` r

t31 <- do.call(rbind, lapply(c(1990, 2019), function(yr) {
  a <- paper_awf(bins$year == yr, z = 6.85)
  b <- paper_awf(bins$year == yr, z = 2.15)
  data.frame(
    year = yr,
    W = coef(a)["W"], mean = a$ybar, I = coef(a)["I"],
    C_685 = coef(a)["C"], P_685 = coef(a)["P"],
    C_215 = coef(b)["C"], P_215 = coef(b)["P"]
  )
}))
rownames(t31) <- NULL
knitr::kable(t31, digits = 2)
```

| year |    W |  mean |    I | C_685 | P_685 | C_215 | P_215 |
|-----:|-----:|------:|-----:|------:|------:|------:|------:|
| 1990 | 2.95 | 11.64 | 5.02 |  3.15 |  2.15 |  1.31 |  0.31 |
| 2019 | 1.36 | 18.02 | 3.58 |  1.66 |  0.66 |  1.05 |  0.05 |

The paper reports these values for 1990 and 2019:

- W is 2.95 and 1.36, mean income is 11.6 and 18.0, and I is 5.02 and
  3.58.
- At z = \$6.85, C is 3.15 and 1.66, and P is 2.15 and 0.66.
- At z = \$2.15, C is 1.31 and 1.05, and P is 0.31 and 0.05.

## Table 3.2: country comparisons

``` r

t32 <- data.frame(
  code = c("BFA", "MLI", "COL", "PER", "FRA", "USA"),
  year = c(2018, 2018, 2019, 2019, 2019, 2019),
  z    = c(2.15, 2.15, 6.85, 6.85, 25, 25)
)
t32_res <- do.call(rbind, lapply(seq_len(nrow(t32)), function(i) {
  r <- t32[i, ]
  a <- paper_awf(bins$code == r$code & bins$year == r$year, z = r$z)
  data.frame(r, W = coef(a)["W"], mean = a$ybar, I = coef(a)["I"],
             C = coef(a)["C"], P = coef(a)["P"])
}))
rownames(t32_res) <- NULL
knitr::kable(t32_res, digits = 2)
```

| code | year |     z |    W |  mean |    I |    C |    P |
|:-----|-----:|------:|-----:|------:|-----:|-----:|-----:|
| BFA  | 2018 |  2.15 | 0.82 |  4.85 | 1.85 | 1.15 | 0.15 |
| MLI  | 2018 |  2.15 | 0.66 |  4.77 | 1.47 | 1.05 | 0.05 |
| COL  | 2019 |  6.85 | 1.14 | 15.57 | 2.59 | 1.47 | 0.47 |
| PER  | 2019 |  6.85 | 0.92 | 13.87 | 1.86 | 1.26 | 0.26 |
| FRA  | 2019 | 25.00 | 0.58 | 58.91 | 1.36 | 1.04 | 0.04 |
| USA  | 2019 | 25.00 | 0.93 | 83.60 | 3.09 | 1.46 | 0.46 |

## Table 4.1: the prosperity gap in 2019

``` r

y19 <- bins$year == 2019
regions <- c("EAP", "ECA", "LAC", "MNA", "SAS", "SSA", "OHI")
countries <- c("BFA", "BGD", "BOL", "BRA", "CHN", "COL", "DEU", "ETH", "FRA",
               "IDN", "IND", "JPN", "MLI", "NGA", "PER", "USA", "ZAF")
pg <- rbind(
  data.frame(group = regions, prosperity_gap = sapply(regions, function(g)
    coef(paper_awf(y19 & bins$region_code == g, z = 25))["W"])),
  data.frame(group = countries, prosperity_gap = sapply(countries, function(g)
    coef(paper_awf(y19 & bins$code == g, z = 25))["W"])),
  data.frame(group = "World",
             prosperity_gap = coef(paper_awf(y19, z = 25))["W"])
)
rownames(pg) <- NULL
knitr::kable(pg, digits = 1)
```

| group | prosperity_gap |
|:------|---------------:|
| EAP   |            3.2 |
| ECA   |            2.5 |
| LAC   |            3.5 |
| MNA   |            5.0 |
| SAS   |            6.7 |
| SSA   |           11.4 |
| OHI   |            0.8 |
| BFA   |            9.3 |
| BGD   |            6.5 |
| BOL   |            2.5 |
| BRA   |            3.6 |
| CHN   |            2.8 |
| COL   |            4.2 |
| DEU   |            0.5 |
| ETH   |            8.2 |
| FRA   |            0.6 |
| IDN   |            5.2 |
| IND   |            6.9 |
| JPN   |            0.8 |
| MLI   |            7.3 |
| NGA   |           10.1 |
| PER   |            3.4 |
| USA   |            0.9 |
| ZAF   |            7.8 |
| World |            5.0 |

The region `OHI` is the paper’s “Rest of the world”.

## Check every published value

The package includes 71 values printed in the paper, with the number of
decimals that the paper shows. The Stata example `test/awf_example.do`
uses the same file. The code below checks that each awf estimate rounds
to the published value:

``` r

ref <- utils::read.csv(system.file("extdata", "paper_values.csv",
                                   package = "awf"))

ref$awf <- vapply(seq_len(nrow(ref)), function(k) {
  r <- ref[k, ]
  rows <- bins$year == r$year & switch(r$scope,
    world = TRUE, region = bins$region_code == r$key,
    country = bins$code == r$key)
  a <- paper_awf(rows, z = r$z)
  switch(r$stat, ybar = a$ybar, pct_bc = a$pct_bc, unname(coef(a)[r$stat]))
}, numeric(1))
ref$match <- abs(ref$awf - ref$paper) <= 0.5 * 10^(-ref$decimals) + 1e-9

c(values = nrow(ref), matching = sum(ref$match))
#>   values matching 
#>       71       71
knitr::kable(ref[, c("source", "key", "year", "z", "stat", "paper", "awf",
                     "match")], digits = 3)
```

| source      | key | year |     z | stat   | paper |    awf | match |
|:------------|:----|-----:|------:|:-------|------:|-------:|:------|
| Table 3.1   | WLD | 1990 |  6.85 | W      |  2.95 |  2.954 | TRUE  |
| Table 3.1   | WLD | 1990 |  6.85 | ybar   | 11.60 | 11.636 | TRUE  |
| Table 3.1   | WLD | 1990 |  6.85 | I      |  5.02 |  5.018 | TRUE  |
| Table 3.1   | WLD | 1990 |  6.85 | C      |  3.15 |  3.145 | TRUE  |
| Table 3.1   | WLD | 1990 |  6.85 | P      |  2.15 |  2.145 | TRUE  |
| Table 3.1   | WLD | 1990 |  2.15 | C      |  1.31 |  1.308 | TRUE  |
| Table 3.1   | WLD | 1990 |  2.15 | P      |  0.31 |  0.308 | TRUE  |
| Table 3.1   | WLD | 2019 |  6.85 | W      |  1.36 |  1.362 | TRUE  |
| Table 3.1   | WLD | 2019 |  6.85 | ybar   | 18.00 | 18.023 | TRUE  |
| Table 3.1   | WLD | 2019 |  6.85 | I      |  3.58 |  3.583 | TRUE  |
| Table 3.1   | WLD | 2019 |  6.85 | C      |  1.66 |  1.662 | TRUE  |
| Table 3.1   | WLD | 2019 |  6.85 | P      |  0.66 |  0.662 | TRUE  |
| Table 3.1   | WLD | 2019 |  2.15 | C      |  1.05 |  1.055 | TRUE  |
| Table 3.1   | WLD | 2019 |  2.15 | P      |  0.05 |  0.055 | TRUE  |
| Section 3.1 | WLD | 2019 | 25.00 | pct_bc |  0.30 |  0.274 | TRUE  |
| Section 4.3 | WLD | 1990 | 25.00 | W      | 10.80 | 10.782 | TRUE  |
| Table 3.2   | BFA | 2018 |  2.15 | W      |  0.82 |  0.823 | TRUE  |
| Table 3.2   | BFA | 2018 |  2.15 | ybar   |  4.85 |  4.846 | TRUE  |
| Table 3.2   | BFA | 2018 |  2.15 | I      |  1.85 |  1.854 | TRUE  |
| Table 3.2   | BFA | 2018 |  2.15 | C      |  1.15 |  1.149 | TRUE  |
| Table 3.2   | BFA | 2018 |  2.15 | P      |  0.15 |  0.149 | TRUE  |
| Table 3.2   | MLI | 2018 |  2.15 | W      |  0.66 |  0.661 | TRUE  |
| Table 3.2   | MLI | 2018 |  2.15 | ybar   |  4.77 |  4.766 | TRUE  |
| Table 3.2   | MLI | 2018 |  2.15 | I      |  1.47 |  1.466 | TRUE  |
| Table 3.2   | MLI | 2018 |  2.15 | C      |  1.05 |  1.052 | TRUE  |
| Table 3.2   | MLI | 2018 |  2.15 | P      |  0.05 |  0.052 | TRUE  |
| Table 3.2   | COL | 2019 |  6.85 | W      |  1.14 |  1.140 | TRUE  |
| Table 3.2   | COL | 2019 |  6.85 | ybar   | 15.60 | 15.568 | TRUE  |
| Table 3.2   | COL | 2019 |  6.85 | I      |  2.59 |  2.591 | TRUE  |
| Table 3.2   | COL | 2019 |  6.85 | C      |  1.47 |  1.466 | TRUE  |
| Table 3.2   | COL | 2019 |  6.85 | P      |  0.47 |  0.466 | TRUE  |
| Table 3.2   | PER | 2019 |  6.85 | W      |  0.92 |  0.920 | TRUE  |
| Table 3.2   | PER | 2019 |  6.85 | ybar   | 13.90 | 13.866 | TRUE  |
| Table 3.2   | PER | 2019 |  6.85 | I      |  1.86 |  1.861 | TRUE  |
| Table 3.2   | PER | 2019 |  6.85 | C      |  1.26 |  1.260 | TRUE  |
| Table 3.2   | PER | 2019 |  6.85 | P      |  0.26 |  0.260 | TRUE  |
| Table 3.2   | FRA | 2019 | 25.00 | W      |  0.58 |  0.578 | TRUE  |
| Table 3.2   | FRA | 2019 | 25.00 | ybar   | 58.90 | 58.911 | TRUE  |
| Table 3.2   | FRA | 2019 | 25.00 | I      |  1.36 |  1.363 | TRUE  |
| Table 3.2   | FRA | 2019 | 25.00 | C      |  1.04 |  1.038 | TRUE  |
| Table 3.2   | FRA | 2019 | 25.00 | P      |  0.04 |  0.038 | TRUE  |
| Table 3.2   | USA | 2019 | 25.00 | W      |  0.93 |  0.925 | TRUE  |
| Table 3.2   | USA | 2019 | 25.00 | ybar   | 83.60 | 83.605 | TRUE  |
| Table 3.2   | USA | 2019 | 25.00 | I      |  3.09 |  3.095 | TRUE  |
| Table 3.2   | USA | 2019 | 25.00 | C      |  1.46 |  1.462 | TRUE  |
| Table 3.2   | USA | 2019 | 25.00 | P      |  0.46 |  0.462 | TRUE  |
| Table 4.1   | EAP | 2019 | 25.00 | W      |  3.20 |  3.243 | TRUE  |
| Table 4.1   | ECA | 2019 | 25.00 | W      |  2.50 |  2.508 | TRUE  |
| Table 4.1   | LAC | 2019 | 25.00 | W      |  3.50 |  3.492 | TRUE  |
| Table 4.1   | MNA | 2019 | 25.00 | W      |  5.00 |  4.968 | TRUE  |
| Table 4.1   | SAS | 2019 | 25.00 | W      |  6.70 |  6.725 | TRUE  |
| Table 4.1   | SSA | 2019 | 25.00 | W      | 11.40 | 11.446 | TRUE  |
| Table 4.1   | OHI | 2019 | 25.00 | W      |  0.80 |  0.823 | TRUE  |
| Table 4.1   | BFA | 2019 | 25.00 | W      |  9.30 |  9.311 | TRUE  |
| Table 4.1   | BGD | 2019 | 25.00 | W      |  6.50 |  6.450 | TRUE  |
| Table 4.1   | BOL | 2019 | 25.00 | W      |  2.50 |  2.505 | TRUE  |
| Table 4.1   | BRA | 2019 | 25.00 | W      |  3.60 |  3.582 | TRUE  |
| Table 4.1   | CHN | 2019 | 25.00 | W      |  2.80 |  2.753 | TRUE  |
| Table 4.1   | COL | 2019 | 25.00 | W      |  4.20 |  4.161 | TRUE  |
| Table 4.1   | DEU | 2019 | 25.00 | W      |  0.50 |  0.545 | TRUE  |
| Table 4.1   | ETH | 2019 | 25.00 | W      |  8.20 |  8.238 | TRUE  |
| Table 4.1   | FRA | 2019 | 25.00 | W      |  0.60 |  0.578 | TRUE  |
| Table 4.1   | IDN | 2019 | 25.00 | W      |  5.20 |  5.166 | TRUE  |
| Table 4.1   | IND | 2019 | 25.00 | W      |  6.90 |  6.872 | TRUE  |
| Table 4.1   | JPN | 2019 | 25.00 | W      |  0.80 |  0.825 | TRUE  |
| Table 4.1   | MLI | 2019 | 25.00 | W      |  7.30 |  7.337 | TRUE  |
| Table 4.1   | NGA | 2019 | 25.00 | W      | 10.10 | 10.147 | TRUE  |
| Table 4.1   | PER | 2019 | 25.00 | W      |  3.40 |  3.356 | TRUE  |
| Table 4.1   | USA | 2019 | 25.00 | W      |  0.90 |  0.925 | TRUE  |
| Table 4.1   | ZAF | 2019 | 25.00 | W      |  7.80 |  7.763 | TRUE  |
| Table 4.1   | WLD | 2019 | 25.00 | W      |  5.00 |  4.971 | TRUE  |
