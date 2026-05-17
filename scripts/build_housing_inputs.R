library(dplyr)
library(readr)

source("R/housing_extract.R")

hpi_path <- file.path("data/raw", "uk_hpi_average_prices_2026_02.csv")
hmrc_path <- file.path("data/raw", "hmrc_property_transactions_2026_04.ods")

if (!file.exists(hpi_path)) {
  stop("Missing ", hpi_path, ". Run scripts/download_sources.R first.", call. = FALSE)
}
if (!file.exists(hmrc_path)) {
  stop("Missing ", hmrc_path, ". Run scripts/download_sources.R first.", call. = FALSE)
}

hpi_monthly <- read_hpi_average_prices(hpi_path)
transactions_monthly <- read_hmrc_residential_transactions(hmrc_path)
housing_quarterly <- housing_to_quarterly(hpi_monthly, transactions_monthly)

dir.create(file.path("data", "processed"), recursive = TRUE, showWarnings = FALSE)
write_csv(hpi_monthly, file.path("data", "processed", "housing_hpi_monthly.csv"))
write_csv(transactions_monthly, file.path("data", "processed", "housing_transactions_monthly.csv"))
write_csv(housing_quarterly, file.path("data", "processed", "housing_quarterly.csv"))

latest <- housing_quarterly |>
  filter(if_any(c(phouse, housetrans), \(x) !is.na(x))) |>
  slice_tail(n = 1)

print(latest)
message("Wrote housing inputs through ", latest$period)
