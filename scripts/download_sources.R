dir.create("data/raw", recursive = TRUE, showWarnings = FALSE)

source("R/boe_extract.R")

ukea_url <- paste0(
  "https://www.ons.gov.uk/file?uri=%2Feconomy%2Fnationalaccounts",
  "%2Fuksectoraccounts%2Fdatasets%2Fukeconomicaccounts",
  "%2Foctobertodecember2025%2Fukea2025q4.xlsx"
)

ukea_path <- file.path("data/raw", "ukea_2025_q4.xlsx")

if (!file.exists(ukea_path)) {
  download.file(ukea_url, ukea_path, mode = "wb", quiet = FALSE)
}

message("UKEA workbook: ", normalizePath(ukea_path))

boe_map <- readr::read_csv(file.path("data", "boe_series_map.csv"), show_col_types = FALSE)
boe_path <- file.path("data/raw", "boe_rates_1998_latest.html")
boe_url <- boe_export_url(boe_map$code)

download.file(boe_url, boe_path, mode = "wb", quiet = FALSE)
message("Bank of England rates: ", normalizePath(boe_path))

hpi_url <- paste0(
  "https://publicdata.landregistry.gov.uk/market-trend-data",
  "/house-price-index-data/Average-prices-2026-02.csv"
)
hpi_path <- file.path("data/raw", "uk_hpi_average_prices_2026_02.csv")

download.file(hpi_url, hpi_path, mode = "wb", quiet = FALSE)
message("UK HPI average prices: ", normalizePath(hpi_path))

hmrc_url <- paste0(
  "https://assets.publishing.service.gov.uk/media/",
  "69ef69f320a498c16734aff7/MPT_Tab_Apr_26.ods"
)
hmrc_path <- file.path("data/raw", "hmrc_property_transactions_2026_04.ods")

download.file(hmrc_url, hmrc_path, mode = "wb", quiet = FALSE)
message("HMRC property transactions: ", normalizePath(hmrc_path))
