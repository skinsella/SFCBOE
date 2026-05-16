dir.create("data/raw", recursive = TRUE, showWarnings = FALSE)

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

