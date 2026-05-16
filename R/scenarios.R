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

make_uk_scenario <- function(data, controls, horizon = 5) {
  gdp_latest <- data |>
    dplyr::filter(mnemonic == "gdpcp", grepl(" Q[1-4]$", period)) |>
    dplyr::slice_tail(n = 1) |>
    dplyr::pull(value)

  ca_latest <- data |>
    dplyr::filter(mnemonic == "current_account_pct_gdp", grepl(" Q[1-4]$", period)) |>
    dplyr::slice_tail(n = 1) |>
    dplyr::pull(value)

  start_year <- data |>
    dplyr::filter(mnemonic == "gdpcp", grepl(" Q[1-4]$", period)) |>
    dplyr::slice_tail(n = 1) |>
    dplyr::pull(period) |>
    substr(1, 4) |>
    as.integer()

  years <- seq.int(start_year + 1, start_year + horizon)
  nominal_growth <- (1 + controls$real_growth / 100) * (1 + controls$inflation / 100) - 1
  gdp <- gdp_latest * 4 * cumprod(rep(1 + nominal_growth, horizon))

  trend <- seq_len(horizon) / horizon
  current_account <- ca_latest +
    controls$external_impulse * trend -
    0.22 * controls$fiscal_impulse * trend -
    0.18 * controls$investment_impulse * trend +
    0.06 * (controls$real_growth - 1.2) * trend

  row_balance <- -current_account

  government <- -5.0 -
    controls$fiscal_impulse * trend +
    0.28 * (controls$real_growth - 1.2) * trend -
    0.08 * controls$bank_tightening * trend

  households <- 2.5 +
    controls$household_saving * trend -
    0.12 * controls$fiscal_impulse * trend -
    0.08 * controls$investment_impulse * trend -
    0.06 * pmax(controls$house_price_growth - 2, 0) * trend +
    0.12 * controls$bank_tightening * trend

  banks <- 0.1 -
    0.12 * controls$bank_tightening * trend +
    0.05 * controls$investment_impulse * trend +
    0.03 * pmax(controls$house_price_growth - 2, 0) * trend

  nfcs <- -(households + government + banks + row_balance)

  dplyr::bind_rows(
    tibble::tibble(years, sector = "Households", balance_pct_gdp = households),
    tibble::tibble(years, sector = "Non-financial companies", balance_pct_gdp = nfcs),
    tibble::tibble(years, sector = "Government", balance_pct_gdp = government),
    tibble::tibble(years, sector = "Banks", balance_pct_gdp = banks),
    tibble::tibble(years, sector = "Rest of world", balance_pct_gdp = row_balance)
  ) |>
    dplyr::mutate(
      scenario = controls$label %||% "Custom",
      nominal_gdp_mn = rep(gdp, times = 5),
      balance_gbp_mn = nominal_gdp_mn * balance_pct_gdp / 100
    ) |>
    dplyr::rename(year = years)
}

`%||%` <- function(x, y) {
  if (is.null(x) || length(x) == 0 || is.na(x)) y else x
}

