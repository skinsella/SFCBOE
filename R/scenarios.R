scenario_presets <- list(
  baseline = list(
    label = "Baseline",
    real_growth = 1.2,
    inflation = 2.2,
    fiscal_impulse = 0,
    investment_impulse = 0,
    household_saving = 0,
    bank_tightening = 0,
    house_price_growth = 2,
    external_impulse = 0
  ),
  fiscal_expansion = list(
    label = "Fiscal expansion",
    real_growth = 1.7,
    inflation = 2.4,
    fiscal_impulse = 1.5,
    investment_impulse = 0.3,
    household_saving = -0.2,
    bank_tightening = 0,
    house_price_growth = 2.5,
    external_impulse = -0.4
  ),
  investment_boom = list(
    label = "Investment boom",
    real_growth = 1.9,
    inflation = 2.3,
    fiscal_impulse = 0,
    investment_impulse = 1.6,
    household_saving = -0.1,
    bank_tightening = -0.2,
    house_price_growth = 3,
    external_impulse = -0.2
  ),
  housing_upswing = list(
    label = "Housing upswing",
    real_growth = 1.5,
    inflation = 2.4,
    fiscal_impulse = 0,
    investment_impulse = 0.4,
    household_saving = -0.6,
    bank_tightening = -0.3,
    house_price_growth = 6,
    external_impulse = -0.1
  ),
  sudden_stop = list(
    label = "External sudden stop",
    real_growth = 0.6,
    inflation = 3,
    fiscal_impulse = -0.3,
    investment_impulse = -0.8,
    household_saving = 0.8,
    bank_tightening = 0.8,
    house_price_growth = -2,
    external_impulse = 2.6
  ),
  bank_capital = list(
    label = "Bank capital tightening",
    real_growth = 0.9,
    inflation = 2.1,
    fiscal_impulse = -0.1,
    investment_impulse = -0.7,
    household_saving = 0.4,
    bank_tightening = 1.2,
    house_price_growth = 0,
    external_impulse = 0.2
  )
)

latest_quarter <- function(data) {
  data |>
    dplyr::filter(grepl(" Q[1-4]$", period)) |>
    dplyr::mutate(year = as.integer(substr(period, 1, 4))) |>
    dplyr::slice_max(year, n = 1, with_ties = FALSE)
}

latest_scenario_anchors <- function(data) {
  fallback <- c(
    "Households and NPISH" = 2.5,
    "Non-financial companies" = 0.7,
    "Government" = -5.0,
    "Banks" = 0.1,
    "ICPFs" = 0,
    "OFIs and residual" = 1,
    "Rest of world" = 1.6
  )

  if (!all(c("sector", "balance_pct_gdp", "period") %in% names(data))) {
    return(fallback)
  }

  latest_period <- data |>
    dplyr::filter(grepl(" Q[1-4]$", period), sector %in% names(fallback)) |>
    dplyr::summarise(period = max(period), .groups = "drop") |>
    dplyr::pull(period)

  observed <- data |>
    dplyr::filter(period == latest_period, sector %in% names(fallback)) |>
    dplyr::select(sector, balance_pct_gdp) |>
    tibble::deframe()

  fallback[names(observed)] <- observed
  fallback
}

latest_quarterly_gdp <- function(data) {
  if ("gdp_gbp_mn" %in% names(data)) {
    value <- data |>
      dplyr::filter(grepl(" Q[1-4]$", period), !is.na(gdp_gbp_mn)) |>
      dplyr::slice_tail(n = 1) |>
      dplyr::pull(gdp_gbp_mn)
    if (length(value) > 0) {
      return(value[[1]])
    }
  }

  value <- data |>
    dplyr::filter(mnemonic == "gdpcp", grepl(" Q[1-4]$", period)) |>
    dplyr::slice_tail(n = 1) |>
    dplyr::pull(value)
  value[[1]]
}

latest_data_year <- function(data) {
  if ("year" %in% names(data)) {
    year <- data |>
      dplyr::filter(grepl(" Q[1-4]$", period), !is.na(year)) |>
      dplyr::slice_tail(n = 1) |>
      dplyr::pull(year)
    if (length(year) > 0) {
      return(as.integer(year[[1]]))
    }
  }

  data |>
    dplyr::filter(grepl(" Q[1-4]$", period)) |>
    dplyr::slice_tail(n = 1) |>
    dplyr::pull(period) |>
    substr(1, 4) |>
    as.integer()
}

make_uk_scenario <- function(data, controls, horizon = 5) {
  gdp_latest <- latest_quarterly_gdp(data)
  anchors <- latest_scenario_anchors(data)
  start_year <- latest_data_year(data)

  years <- seq.int(start_year + 1, start_year + horizon)
  nominal_growth <- (1 + controls$real_growth / 100) * (1 + controls$inflation / 100) - 1
  gdp <- gdp_latest * 4 * cumprod(rep(1 + nominal_growth, horizon))

  trend <- seq_len(horizon) / horizon
  row_balance <- anchors[["Rest of world"]] -
    controls$external_impulse * trend +
    0.22 * controls$fiscal_impulse * trend +
    0.18 * controls$investment_impulse * trend -
    0.06 * (controls$real_growth - 1.2) * trend

  government <- anchors[["Government"]] -
    controls$fiscal_impulse * trend +
    0.28 * (controls$real_growth - 1.2) * trend -
    0.08 * controls$bank_tightening * trend

  households <- anchors[["Households and NPISH"]] +
    controls$household_saving * trend -
    0.12 * controls$fiscal_impulse * trend -
    0.08 * controls$investment_impulse * trend -
    0.06 * pmax(controls$house_price_growth - 2, 0) * trend +
    0.12 * controls$bank_tightening * trend

  banks <- anchors[["Banks"]] -
    0.12 * controls$bank_tightening * trend +
    0.05 * controls$investment_impulse * trend +
    0.03 * pmax(controls$house_price_growth - 2, 0) * trend

  icpfs <- anchors[["ICPFs"]] +
    0.03 * controls$bank_tightening * trend -
    0.03 * controls$household_saving * trend

  nfcs <- anchors[["Non-financial companies"]] -
    0.75 * controls$investment_impulse * trend +
    0.18 * controls$fiscal_impulse * trend +
    0.15 * controls$bank_tightening * trend +
    0.06 * (controls$real_growth - 1.2) * trend

  ofi_residual <- -(households + nfcs + government + banks + icpfs + row_balance)

  dplyr::bind_rows(
    tibble::tibble(years, sector = "Households and NPISH", balance_pct_gdp = households),
    tibble::tibble(years, sector = "Non-financial companies", balance_pct_gdp = nfcs),
    tibble::tibble(years, sector = "Government", balance_pct_gdp = government),
    tibble::tibble(years, sector = "Banks", balance_pct_gdp = banks),
    tibble::tibble(years, sector = "ICPFs", balance_pct_gdp = icpfs),
    tibble::tibble(years, sector = "OFIs and residual", balance_pct_gdp = ofi_residual),
    tibble::tibble(years, sector = "Rest of world", balance_pct_gdp = row_balance)
  ) |>
    dplyr::mutate(
      scenario = controls$label %||% "Custom",
      nominal_gdp_mn = gdp[match(years, unique(years))],
      balance_gbp_mn = nominal_gdp_mn * balance_pct_gdp / 100
    ) |>
    dplyr::rename(year = years)
}

`%||%` <- function(x, y) {
  if (is.null(x) || length(x) == 0 || is.na(x)) y else x
}
