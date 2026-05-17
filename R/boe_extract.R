library(dplyr)
library(purrr)
library(readr)
library(rvest)
library(stringr)
library(tidyr)

boe_export_url <- function(codes, from = "01/Jan/1998", to = format(Sys.Date(), "%d/%b/%Y")) {
  paste0(
    "https://www.bankofengland.co.uk/boeapps/database/fromshowcolumns.asp?",
    "csv.x=yes",
    "&Datefrom=", utils::URLencode(from, reserved = TRUE),
    "&Dateto=", utils::URLencode(to, reserved = TRUE),
    "&SeriesCodes=", paste(codes, collapse = ","),
    "&CSVF=TN&UsingCodes=Y&VPD=Y&VFD=N"
  )
}

read_boe_export <- function(path, series_map) {
  raw_tables <- rvest::html_table(rvest::read_html(path), fill = TRUE)
  if (length(raw_tables) == 0) {
    stop("No Bank of England data table found in ", path, call. = FALSE)
  }

  code_lookup <- series_map |>
    select(mnemonic, code, description)

  raw_tables[[1]] |>
    rename(date_text = Date) |>
    pivot_longer(-date_text, names_to = "series_header", values_to = "value") |>
    mutate(
      code = str_extract(series_header, "[A-Z0-9]{6,8}$"),
      date = as.Date(date_text, format = "%d %b %y"),
      value = na_if(as.character(value), "n/a"),
      value = suppressWarnings(as.numeric(str_remove_all(value, ","))),
      year = as.integer(format(date, "%Y")),
      month = as.integer(format(date, "%m")),
      quarter = ((month - 1) %/% 3) + 1L,
      period = paste0(year, " Q", quarter)
    ) |>
    filter(!is.na(code), !is.na(date), !is.na(value)) |>
    left_join(code_lookup, by = "code") |>
    relocate(mnemonic, code, description, date, period, year, quarter, value) |>
    arrange(code, date)
}

boe_to_quarterly <- function(boe_long) {
  boe_long |>
    group_by(mnemonic, code, description, period, year, quarter) |>
    summarise(value = mean(value, na.rm = TRUE), observations = dplyr::n(), .groups = "drop") |>
    arrange(mnemonic, year, quarter)
}
