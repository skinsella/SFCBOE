library(dplyr)
library(readr)
library(tidyr)

source("R/ons_extract.R")

ukea_path <- file.path("data/raw", "ukea_2025_q4.xlsx")
map_path <- file.path("data", "model_input_map.csv")

if (!file.exists(ukea_path)) {
  stop("Missing ", ukea_path, ". Run scripts/download_sources.R first.", call. = FALSE)
}

input_map <- read_csv(map_path, show_col_types = FALSE)

source_map <- input_map |>
  filter(role == "source") |>
  transmute(mnemonic, cdid, sheet)

source_data <- read_ukea_series(ukea_path, source_map) |>
  filter(grepl(" Q[1-4]$", period)) |>
  group_by(period, mnemonic, cdid) |>
  slice_max(abs(value), n = 1, with_ties = FALSE) |>
  ungroup() |>
  mutate(
    year = as.integer(substr(period, 1, 4)),
    quarter = as.integer(substr(period, nchar(period), nchar(period)))
  )

wide <- source_data |>
  select(period, year, quarter, mnemonic, value) |>
  pivot_wider(names_from = mnemonic, values_from = value)

model_inputs <- wide |>
  mutate(
    ccp = hh_fce + npish_fce,
    gonscp = gov_fce + gov_gfcf,
    import_share_gdp = 100 * mcp / gdpcp,
    export_share_gdp = 100 * xcp / gdpcp,
    consumption_share_gdp = 100 * ccp / gdpcp,
    government_share_gdp = 100 * gonscp / gdpcp,
    investment_share_gdp = 100 * ikcp / gdpcp,
    wage_share_gdp = 100 * wages / gdpcp,
    household_tax_rate_wages = 100 * taxhh / wages
  ) |>
  arrange(year, quarter)

dir.create("data/processed", recursive = TRUE, showWarnings = FALSE)
write_csv(source_data, file.path("data/processed", "model_inputs_long.csv"))
write_csv(model_inputs, file.path("data/processed", "model_inputs_wide.csv"))

latest <- model_inputs |>
  slice_tail(n = 1) |>
  select(
    period, gdpcp, ccp, gonscp, ikcp, ihcp, xcp, mcp, wages,
    consumption_share_gdp, government_share_gdp, investment_share_gdp,
    wage_share_gdp, household_tax_rate_wages
  )

print(latest)
message("Wrote model input starter data through ", latest$period)

