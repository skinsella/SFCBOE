library(dplyr)
library(readr)
library(tidyr)

source("R/boe_extract.R")

boe_path <- file.path("data/raw", "boe_rates_1998_latest.html")
boe_map_path <- file.path("data", "boe_series_map.csv")

if (!file.exists(boe_path)) {
  stop("Missing ", boe_path, ". Run scripts/download_sources.R first.", call. = FALSE)
}

boe_map <- read_csv(boe_map_path, show_col_types = FALSE)

boe_long <- read_boe_export(boe_path, boe_map)
boe_quarterly <- boe_to_quarterly(boe_long)

boe_wide <- boe_quarterly |>
  select(period, year, quarter, mnemonic, value) |>
  pivot_wider(names_from = mnemonic, values_from = value) |>
  mutate(
    i_dephh = coalesce(i_dephh_modern, i_dephh_legacy)
  ) |>
  mutate(
    rga_qtr = rga / 400,
    i_dephh_qtr = i_dephh / 400,
    i_mort_qtr = i_mort / 400,
    i_depnfc_qtr = i_depnfc / 400,
    i_loannfc_qtr = i_loannfc / 400,
    dlog_eer = 100 * (log(eer) - log(lag(eer)))
  ) |>
  arrange(year, quarter)

dir.create(file.path("data", "processed"), recursive = TRUE, showWarnings = FALSE)
write_csv(boe_long, file.path("data", "processed", "boe_rates_long.csv"))
write_csv(boe_quarterly, file.path("data", "processed", "boe_rates_quarterly_long.csv"))
write_csv(boe_wide, file.path("data", "processed", "boe_rates_quarterly_wide.csv"))

latest <- boe_wide |>
  filter(if_any(c(rga, eer, i_dephh, i_mort, i_depnfc, i_loannfc), \(x) !is.na(x))) |>
  slice_tail(n = 1)

print(latest)
message("Wrote Bank of England quarterly inputs through ", latest$period)
