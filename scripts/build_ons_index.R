library(readxl)
library(dplyr)
library(tidyr)
library(purrr)
library(readr)
library(stringr)

source_path <- file.path("data/raw", "ukea_2025_q4.xlsx")
if (!file.exists(source_path)) {
  stop("Missing ", source_path, ". Run scripts/download_sources.R first.", call. = FALSE)
}

extract_sheet_index <- function(sheet) {
  raw <- suppressWarnings(read_excel(source_path, sheet = sheet, col_names = FALSE, .name_repair = "minimal"))
  if (nrow(raw) < 8 || ncol(raw) < 2) {
    return(tibble())
  }

  values <- as.data.frame(raw, stringsAsFactors = FALSE)
  code_rows <- which(apply(values, 1, function(row) any(str_detect(row, "^Dataset identifier$"), na.rm = TRUE)))
  if (length(code_rows) == 0) {
    return(tibble())
  }

  map_dfr(code_rows, function(code_row) {
    desc_row <- code_row - 3
    esa_row <- code_row - 2
    asset_row <- code_row - 1
    if (desc_row < 1) {
      return(tibble())
    }

    codes <- as.character(unlist(values[code_row, ]))
    desc <- as.character(unlist(values[desc_row, ]))
    esa <- as.character(unlist(values[esa_row, ]))
    asset_liability <- as.character(unlist(values[asset_row, ]))

    tibble(
      sheet = sheet,
      column = seq_along(codes),
      cdid = str_trim(codes),
      description = str_squish(desc),
      esa_code = str_squish(esa),
      asset_liability = str_squish(asset_liability)
    ) |>
      filter(!is.na(cdid), str_detect(cdid, "^[A-Za-z0-9-]{3,}$")) |>
      mutate(
        cdid = str_remove(cdid, "^-"),
        source_workbook = basename(source_path)
      )
  })
}

ons_index <- excel_sheets(source_path) |>
  set_names() |>
  map_dfr(extract_sheet_index) |>
  distinct(sheet, cdid, description, esa_code, asset_liability, .keep_all = TRUE)

dir.create("data/processed", recursive = TRUE, showWarnings = FALSE)
write_csv(ons_index, file.path("data/processed", "ons_ukea_series_index.csv"))

message("Indexed ", nrow(ons_index), " UKEA CDID entries.")
