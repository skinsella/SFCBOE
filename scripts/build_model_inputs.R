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
boe_quarterly_path <- file.path("data", "processed", "boe_rates_quarterly_wide.csv")
housing_quarterly_path <- file.path("data", "processed", "housing_quarterly.csv")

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

if (file.exists(boe_quarterly_path)) {
  boe_quarterly <- read_csv(boe_quarterly_path, show_col_types = FALSE)
  wide <- wide |>
    left_join(boe_quarterly, by = c("period", "year", "quarter"))
}

if (file.exists(housing_quarterly_path)) {
  housing_quarterly <- read_csv(housing_quarterly_path, show_col_types = FALSE)
  wide <- wide |>
    left_join(housing_quarterly, by = c("period", "year", "quarter"))
}

model_inputs <- wide |>
  mutate(
    ccp = hh_fce + npish_fce,
    gonscp = gov_fce + gov_gfcf,
    annualised_gdp = 4 * gdpcp,
    ydh_4q = ydh + lag(ydh, 1) + lag(ydh, 2) + lag(ydh, 3),
    hh_liquid_pension_net_wealth = dephh + penswlth - mort,
    import_share_gdp = 100 * mcp / gdpcp,
    export_share_gdp = 100 * xcp / gdpcp,
    consumption_share_gdp = 100 * ccp / gdpcp,
    government_share_gdp = 100 * gonscp / gdpcp,
    investment_share_gdp = 100 * ikcp / gdpcp,
    wage_share_gdp = 100 * wages / gdpcp,
    household_tax_rate_wages = 100 * taxhh / wages,
    pension_contribution_rate_ydh = 100 * penscont / ydh,
    nfc_distributed_income_to_gdp = 100 * divnfc / gdpcp,
    hh_debt_to_income = 100 * mort / ydh_4q,
    hh_deposits_to_gdp = 100 * dephh / annualised_gdp,
    hh_pension_wealth_to_gdp = 100 * penswlth / annualised_gdp,
    hh_mortgages_to_gdp = 100 * mort / annualised_gdp,
    nfc_loan_to_gdp = 100 * loannfc / annualised_gdp,
    nfc_total_loans_to_gdp = 100 * nfc_loans_total / annualised_gdp,
    nfc_deposits_to_gdp = 100 * depnfc / annualised_gdp,
    dlog_gdp = 100 * (log(gdpcp) - log(lag(gdpcp))),
    dlog_consumption = 100 * (log(ccp) - log(lag(ccp))),
    dlog_imports = 100 * (log(mcp) - log(lag(mcp))),
    dlog_exports = 100 * (log(xcp) - log(lag(xcp))),
    dlog_business_investment = 100 * (log(ikcp) - log(lag(ikcp))),
    dlog_mortgages = 100 * (log(mort) - log(lag(mort))),
    dlog_nfc_loans = 100 * (log(loannfc) - log(lag(loannfc)))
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
    wage_share_gdp, household_tax_rate_wages, dephh, mort, penswlth,
    hh_debt_to_income, nfc_loan_to_gdp
  )

print(latest)
message("Wrote model input starter data through ", latest$period)
