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
