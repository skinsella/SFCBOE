library(dplyr)
library(purrr)
library(readr)
library(stringr)
library(tidyr)
library(xml2)

read_ods_sheet <- function(path, sheet_name) {
  content_path <- unz(path, "content.xml")
  doc <- read_xml(content_path)
  ns <- xml_ns(doc)

  sheet <- xml_find_first(
    doc,
    paste0(".//table:table[@table:name='", sheet_name, "']"),
    ns
  )
  if (inherits(sheet, "xml_missing")) {
    stop("Sheet not found in ODS: ", sheet_name, call. = FALSE)
  }

  rows <- xml_find_all(sheet, "./table:table-row", ns)

  parsed <- map(rows, function(row) {
    cells <- xml_find_all(row, "./table:table-cell|./table:covered-table-cell", ns)
    unlist(map(cells, function(cell) {
      repeat_n <- xml_attr(cell, "number-columns-repeated", ns = ns[["table"]])
      repeat_n <- ifelse(is.na(repeat_n), 1L, as.integer(repeat_n))
      text <- xml_find_all(cell, ".//text:p", ns) |>
        xml_text() |>
        paste(collapse = " ") |>
        str_squish()
      rep(text, repeat_n)
    }), use.names = FALSE)
  })

  max_cols <- max(lengths(parsed))
  out <- map(parsed, \(row) c(row, rep(NA_character_, max_cols - length(row))))
  as_tibble(do.call(rbind, out), .name_repair = \(x) paste0("V", seq_along(x)))
}

read_hpi_average_prices <- function(path) {
  read_csv(path, show_col_types = FALSE) |>
    filter(Region_Name == "United Kingdom") |>
    transmute(
      date = as.Date(Date),
      year = as.integer(format(date, "%Y")),
      month = as.integer(format(date, "%m")),
      quarter = ((month - 1) %/% 3) + 1L,
      period = paste0(year, " Q", quarter),
      house_price_gbp = Average_Price,
      phouse = Average_Price / 1000,
      house_price_index_sa = Average_Price_SA
    )
}

read_hmrc_residential_transactions <- function(path) {
  raw <- read_ods_sheet(path, "Residential_monthly")
  header_row <- which(raw$V1 %in% c("Month", "Month and year"))
  if (length(header_row) == 0) {
    stop("Could not find Month header in HMRC Residential_monthly sheet.", call. = FALSE)
  }

  data <- raw[(header_row[[1]] + 1):nrow(raw), ] |>
    select(month_text = V1, residential_nsa = V6, residential_sa = V7) |>
    filter(!is.na(month_text), str_detect(month_text, "^[A-Za-z]+ [0-9]{4}$")) |>
    mutate(
      date = as.Date(paste0("01 ", month_text), format = "%d %B %Y"),
      residential_sa = as.numeric(str_remove_all(residential_sa, ",")),
      residential_nsa = as.numeric(str_remove_all(residential_nsa, ",")),
      year = as.integer(format(date, "%Y")),
      month = as.integer(format(date, "%m")),
      quarter = ((month - 1) %/% 3) + 1L,
      period = paste0(year, " Q", quarter)
    ) |>
    select(date, period, year, quarter, residential_sa, residential_nsa)

  data
}

housing_to_quarterly <- function(hpi_monthly, transactions_monthly) {
  hpi_q <- hpi_monthly |>
    group_by(period, year, quarter) |>
    summarise(
      house_price_gbp = mean(house_price_gbp, na.rm = TRUE),
      phouse = mean(phouse, na.rm = TRUE),
      .groups = "drop"
    )

  transactions_q <- transactions_monthly |>
    group_by(period, year, quarter) |>
    summarise(
      housetrans = sum(residential_sa, na.rm = TRUE),
      housetrans_nsa = sum(residential_nsa, na.rm = TRUE),
      .groups = "drop"
    )

  full_join(hpi_q, transactions_q, by = c("period", "year", "quarter")) |>
    arrange(year, quarter) |>
    mutate(
      dlog_phouse = 100 * (log(phouse) - log(lag(phouse))),
      dlog_housetrans = 100 * (log(housetrans) - log(lag(housetrans)))
    )
}
