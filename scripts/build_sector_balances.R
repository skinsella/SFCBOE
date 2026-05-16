library(dplyr)
library(readr)
library(ggplot2)

source("R/ons_extract.R")

ukea_path <- file.path("data/raw", "ukea_2025_q4.xlsx")
if (!file.exists(ukea_path)) {
  stop("Missing ", ukea_path, ". Run scripts/download_sources.R first.", call. = FALSE)
}

# Minimal public-data balance extract. This is deliberately small while the full
# 60-variable model registry is being mapped.
cdid_map <- tibble::tribble(
  ~mnemonic, ~cdid, ~sheet,
  "gdpcp", "YBHA", "1.1.1A",
  "current_account_balance", "HBOG", "B1"
)

sector_balances <- read_ukea_series(ukea_path, cdid_map) |>
  group_by(period, mnemonic, cdid) |>
  slice_max(abs(value), n = 1, with_ties = FALSE) |>
  ungroup()

current_account_pct <- sector_balances |>
  filter(mnemonic %in% c("gdpcp", "current_account_balance")) |>
  select(period, mnemonic, value) |>
  group_by(period, mnemonic) |>
  summarise(value = first(as.numeric(value)), .groups = "drop") |>
  tidyr::pivot_wider(names_from = mnemonic, values_from = value) |>
  filter(!is.na(gdpcp), !is.na(current_account_balance)) |>
  transmute(
    period,
    mnemonic = "current_account_pct_gdp",
    cdid = "HBOG/YBHA",
    value = 100 * current_account_balance / gdpcp,
    sheet = "derived",
    table_title = "Current account balance divided by nominal GDP"
  )

sector_balances <- bind_rows(sector_balances, current_account_pct)

dir.create("data/processed", recursive = TRUE, showWarnings = FALSE)
write_csv(sector_balances, file.path("data/processed", "sector_balance_starter.csv"))

latest <- sector_balances |>
  group_by(mnemonic) |>
  filter(period == max(period)) |>
  ungroup()

print(latest)

ggplot(
  filter(sector_balances, mnemonic == "current_account_pct_gdp"),
  aes(x = period, y = value, group = 1)
) +
  geom_line(linewidth = 0.7, colour = "#2f6f73") +
  labs(
    title = "UK Current Account Balance",
    subtitle = "Percentage of GDP, ONS UK Economic Accounts",
    x = NULL,
    y = "% of GDP"
  ) +
  theme_minimal(base_size = 11) +
  theme(axis.text.x = element_text(angle = 90, vjust = 0.5, size = 6))

ggsave(file.path("docs", "current_account_pct_gdp.png"), width = 8, height = 4.5, dpi = 160)

sector_cdid_map <- tibble::tribble(
  ~sector, ~account, ~mnemonic, ~cdid, ~sheet,
  "Households and NPISH", "Capital account", "nl_hh_npish", "NSSZ", "6.1.7",
  "Non-financial companies", "Capital account", "nl_nfc", "EABO", "3.1.7",
  "Government", "Capital account", "nl_gov", "NNBK", "5.1.7",
  "Banks", "Capital/non-financial account proxy", "nl_banks", "NHFK", "4.2.8",
  "ICPFs", "Capital/non-financial account proxy", "nl_icpf", "NHOQ", "4.4.8",
  "OFIs and residual", "Capital/non-financial account proxy", "nl_ofi", "NHLW", "4.3.8",
  "Current account", "Balance of payments", "current_account_balance", "HBOG", "B1"
)

sector_raw <- read_ukea_series(
  ukea_path,
  sector_cdid_map |>
    transmute(mnemonic, cdid, sheet)
) |>
  filter(grepl(" Q[1-4]$", period)) |>
  group_by(period, mnemonic, cdid) |>
  slice_max(abs(value), n = 1, with_ties = FALSE) |>
  ungroup()

gdp_quarterly <- sector_balances |>
  filter(mnemonic == "gdpcp", grepl(" Q[1-4]$", period)) |>
  group_by(period) |>
  summarise(gdp_gbp_mn = first(value), .groups = "drop")

historical_balances <- sector_raw |>
  filter(mnemonic != "current_account_balance") |>
  left_join(sector_cdid_map |> select(sector, account, mnemonic), by = "mnemonic") |>
  select(period, sector, account, mnemonic, cdid, balance_gbp_mn = value) |>
  bind_rows(
    sector_raw |>
      filter(mnemonic == "current_account_balance") |>
      transmute(
        period,
        sector = "Rest of world",
        account = "Inverse current account",
        mnemonic = "nl_row",
        cdid,
        balance_gbp_mn = -value
      )
  ) |>
  left_join(gdp_quarterly, by = "period") |>
  mutate(
    year = as.integer(substr(period, 1, 4)),
    quarter = as.integer(substr(period, nchar(period), nchar(period))),
    balance_pct_gdp = 100 * balance_gbp_mn / gdp_gbp_mn
  ) |>
  arrange(year, quarter, sector)

historical_identity <- historical_balances |>
  filter(sector %in% c(
    "Households and NPISH", "Non-financial companies", "Government",
    "Banks", "ICPFs", "OFIs and residual", "Rest of world"
  )) |>
  group_by(period, year, quarter) |>
  summarise(identity_residual_pct_gdp = sum(balance_pct_gdp, na.rm = TRUE), .groups = "drop")

write_csv(historical_balances, file.path("data/processed", "sector_balances_history.csv"))
write_csv(historical_identity, file.path("data/processed", "sector_balances_identity_check.csv"))

ggplot(
  filter(historical_balances, year >= 1998, sector != "OFIs and residual"),
  aes(x = period, y = balance_pct_gdp, colour = sector, group = sector)
) +
  geom_hline(yintercept = 0, linewidth = 0.3, colour = "#7c8582") +
  geom_line(linewidth = 0.65) +
  labs(
    title = "UK Sectoral Financial Balances",
    subtitle = "Quarterly balances as a percentage of quarterly GDP, ONS UKEA",
    x = NULL,
    y = "% of GDP",
    colour = NULL
  ) +
  theme_minimal(base_size = 11) +
  theme(
    legend.position = "bottom",
    axis.text.x = element_text(angle = 90, vjust = 0.5, size = 6)
  )

ggsave(file.path("docs", "sectoral_balances_history.png"), width = 9, height = 5, dpi = 160)

message("Wrote historical sector balances through ", max(historical_balances$period))
