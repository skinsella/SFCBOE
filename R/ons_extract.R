library(readxl)
library(dplyr)
library(tidyr)
library(purrr)
library(readr)
library(stringr)

read_ukea_cdid <- function(path, sheet, cdid) {
  raw <- suppressWarnings(read_excel(path, sheet = sheet, col_names = FALSE, .name_repair = "minimal"))
  values <- as.data.frame(raw, stringsAsFactors = FALSE)
  code_rows <- which(apply(values, 1, function(row) {
    any(str_detect(row, "^Dataset( identifier)?"), na.rm = TRUE)
  }))

  map_dfr(code_rows, function(code_row) {
    codes <- str_remove(str_trim(as.character(unlist(values[code_row, ]))), "^-")
    matching_cols <- which(codes == cdid)
    if (length(matching_cols) == 0) {
      return(tibble(period = character(), cdid = character(), value = numeric(),
                    sheet = character(), table_title = character()))
    }

    desc_candidates <- which(seq_len(code_row - 1) < code_row &
                               str_detect(as.character(values[seq_len(code_row - 1), 1]), "^Time"))
    desc_row <- if (length(desc_candidates) > 0) max(desc_candidates) else max(1, code_row - 3)
    table_title <- as.character(values[desc_row, 1])
    period_col <- 1
    data_start <- code_row + 1
    periods <- as.character(values[data_start:nrow(values), period_col])

    map_dfr(matching_cols, function(col) {
      tibble(
        period = periods,
        cdid = cdid,
        value = suppressWarnings(as.numeric(values[data_start:nrow(values), col])),
        sheet = sheet,
        table_title = table_title
      )
    })
  }) |>
    filter(!is.na(period), !is.na(value), str_detect(period, "^[0-9]{4}"))
}

read_ukea_series <- function(path, cdid_map) {
  pmap_dfr(cdid_map, function(mnemonic, cdid, sheet, ...) {
    read_ukea_cdid(path, sheet, cdid) |>
      mutate(mnemonic = mnemonic, .before = cdid)
  })
}
