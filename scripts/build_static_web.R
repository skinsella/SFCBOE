library(dplyr)
library(readr)
library(jsonlite)

source(file.path("R", "scenarios.R"))

dir.create("web", showWarnings = FALSE, recursive = TRUE)

balances <- read_csv("data/processed/sector_balances_history.csv", show_col_types = FALSE)
model_inputs <- read_csv("data/processed/model_inputs_wide.csv", show_col_types = FALSE)
estimates <- read_csv("data/processed/estimated_parameters.csv", show_col_types = FALSE)
constants <- read_csv("data/processed/calibrated_constants.csv", show_col_types = FALSE)

sectors <- c(
  "Households and NPISH",
  "Non-financial companies",
  "Government",
  "Banks",
  "ICPFs",
  "OFIs and residual",
  "Rest of world"
)

history <- balances |>
  filter(year >= 1998, sector %in% sectors) |>
  transmute(
    period,
    year,
    quarter,
    sector,
    balance_pct_gdp = round(balance_pct_gdp, 6),
    balance_gbp_bn = round(balance_gbp_mn / 1000, 3)
  )

latest_observed <- balances |>
  filter(period == max(period), sector %in% sectors) |>
  transmute(
    sector,
    balance_pct_gdp = round(balance_pct_gdp, 6),
    balance_gbp_bn = round(balance_gbp_mn / 1000, 3)
  ) |>
  arrange(sector)

latest_model <- model_inputs |>
  slice_tail(n = 1) |>
  transmute(
    period,
    rga,
    eer,
    i_dephh,
    i_mort,
    i_depnfc,
    i_loannfc,
    phouse,
    housetrans,
    dlog_phouse,
    dlog_housetrans,
    dephh,
    mort,
    penswlth,
    depnfc,
    loannfc,
    govt_debt_liab,
    hh_debt_to_income
  )

macro_series <- model_inputs |>
  filter(year >= 1998) |>
  transmute(
    period,
    year,
    quarter,
    dephh = round(dephh / 1000, 3),
    mort = round(mort / 1000, 3),
    penswlth = round(penswlth / 1000, 3),
    depnfc = round(depnfc / 1000, 3),
    loannfc = round(loannfc / 1000, 3),
    govt_debt_liab = round(govt_debt_liab / 1000, 3),
    rga = round(rga, 3),
    i_dephh = round(i_dephh, 3),
    i_mort = round(i_mort, 3),
    i_depnfc = round(i_depnfc, 3),
    i_loannfc = round(i_loannfc, 3),
    eer = round(eer, 3),
    phouse = round(phouse, 3),
    housetrans = round(housetrans / 1000, 3)
  )

payload <- list(
  vintage = list(
    source = "ONS UK Economic Accounts",
    endpoint = max(balances$period),
    forecast_start = latest_data_year(balances) + 1L,
    forecast_end = latest_data_year(balances) + 5L
  ),
  sectors = sectors,
  presets = scenario_presets,
  history = history,
  latest_observed = latest_observed,
  latest_model = latest_model,
  macro_series = macro_series,
  estimates = estimates,
  constants = constants
)

json <- toJSON(payload, dataframe = "rows", auto_unbox = TRUE, na = "null", digits = 8)
writeLines(sprintf("window.SFC_DATA = %s;", json), "web/scenario-data.js")

cat("Wrote web/scenario-data.js\n")
