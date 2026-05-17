library(dplyr)
library(readr)
library(tidyr)

inputs_path <- file.path("data", "processed", "model_inputs_wide.csv")
if (!file.exists(inputs_path)) {
  stop("Missing ", inputs_path, ". Run scripts/build_model_inputs.R first.", call. = FALSE)
}

inputs <- read_csv(inputs_path, show_col_types = FALSE) |>
  arrange(year, quarter) |>
  mutate(
    lag_hh_liquid_pension_net_wealth = lag(hh_liquid_pension_net_wealth),
    lag_import_share_gdp = lag(import_share_gdp),
    lag_hh_debt_to_income = lag(hh_debt_to_income),
    delta_hh_debt_to_income = hh_debt_to_income - lag(hh_debt_to_income),
    lag_nfc_loan_to_gdp = lag(nfc_loan_to_gdp),
    lag_nfc_total_loans_to_gdp = lag(nfc_total_loans_to_gdp)
  ) |>
  filter(year >= 1998)

fit_specs <- list(
  list(
    equation = "household_consumption_haig_simons_proxy",
    formula = ccp ~ 0 + ydh + lag_hh_liquid_pension_net_wealth,
    notes = "Proxy for paper equation (4): actual disposable income replaces adaptive expected income; wealth includes deposits plus pension entitlements less mortgages, but excludes housing wealth."
  ),
  list(
    equation = "import_growth_proxy",
    formula = dlog_imports ~ dlog_gdp + dlog_eer + lag_import_share_gdp,
    notes = "Proxy for paper equation (22): import growth responds to output growth, sterling effective exchange-rate growth and the lagged import share."
  ),
  list(
    equation = "business_investment_growth_proxy",
    formula = dlog_business_investment ~ dlog_gdp + lag_nfc_loan_to_gdp,
    notes = "Starter investment equation using output growth and lagged NFC borrowing from UK monetary financial institutions."
  ),
  list(
    equation = "mortgage_growth_proxy",
    formula = dlog_mortgages ~ dlog_gdp + dlog_phouse + i_mort + lag_hh_debt_to_income + delta_hh_debt_to_income,
    notes = "Starter housing-credit equation using output growth, house-price growth, the mortgage rate and the household mortgage-debt-to-income state variable."
  ),
  list(
    equation = "housing_transactions_proxy",
    formula = dlog_housetrans ~ dlog_phouse + dlog_gdp + i_mort,
    notes = "Starter housing-transaction equation using HMRC seasonally adjusted UK residential property transactions from 2005 onward."
  ),
  list(
    equation = "nfc_mfi_loan_growth_proxy",
    formula = dlog_nfc_loans ~ dlog_business_investment + dlog_gdp + lag_nfc_loan_to_gdp,
    notes = "Starter NFC credit equation linking MFI lending growth to business investment growth, output growth and lagged loan intensity."
  )
)

complete_model_data <- function(data, formula) {
  vars <- all.vars(formula)
  data |>
    select(period, all_of(vars)) |>
    filter(if_all(all_of(vars), \(x) !is.na(x) & is.finite(x)))
}

tidy_lm <- function(spec, data) {
  model_data <- complete_model_data(data, spec$formula)
  fit <- lm(spec$formula, data = model_data)
  fit_summary <- summary(fit)
  coefs <- as.data.frame(coef(fit_summary))
  names(coefs) <- c("estimate", "std_error", "statistic", "p_value")

  tibble(
    equation = spec$equation,
    term = rownames(coefs),
    estimate = coefs$estimate,
    std_error = coefs$std_error,
    statistic = coefs$statistic,
    p_value = coefs$p_value,
    r_squared = fit_summary$r.squared,
    adj_r_squared = fit_summary$adj.r.squared,
    sigma = fit_summary$sigma,
    nobs = nobs(fit),
    sample_start = first(model_data$period),
    sample_end = last(model_data$period),
    notes = spec$notes
  )
}

parameter_estimates <- bind_rows(lapply(fit_specs, tidy_lm, data = inputs))

calibration_constants <- inputs |>
  summarise(
    theta_h_tax_wages = mean(taxhh / wages, na.rm = TRUE),
    rho_pension_contrib_ydh = mean(penscont / ydh, na.rm = TRUE),
    avg_household_debt_to_income = mean(hh_debt_to_income, na.rm = TRUE) / 100,
    latest_household_debt_to_income = last(na.omit(hh_debt_to_income)) / 100,
    avg_nfc_mfi_loans_to_gdp = mean(nfc_loan_to_gdp, na.rm = TRUE) / 100,
    latest_nfc_mfi_loans_to_gdp = last(na.omit(nfc_loan_to_gdp)) / 100,
    avg_import_share = mean(import_share_gdp, na.rm = TRUE) / 100,
    latest_import_share = last(na.omit(import_share_gdp)) / 100,
    avg_nfc_distributed_income_to_gdp = mean(nfc_distributed_income_to_gdp, na.rm = TRUE) / 100
  ) |>
  pivot_longer(everything(), names_to = "constant", values_to = "value") |>
  mutate(
    sample_start = first(inputs$period),
    sample_end = last(inputs$period),
    notes = "Calculated from updated ONS UKEA model inputs, 1998 Q1 onward."
  )

dir.create(file.path("data", "processed"), recursive = TRUE, showWarnings = FALSE)
dir.create("docs", recursive = TRUE, showWarnings = FALSE)

write_csv(parameter_estimates, file.path("data", "processed", "estimated_parameters.csv"))
write_csv(calibration_constants, file.path("data", "processed", "calibrated_constants.csv"))

md_number <- function(x) {
  ifelse(is.na(x), "", format(round(x, 4), nsmall = 4, trim = TRUE))
}

md_table <- function(data) {
  header <- paste(names(data), collapse = " | ")
  sep <- paste(rep("---", ncol(data)), collapse = " | ")
  rows <- apply(data, 1, function(row) paste(row, collapse = " | "))
  paste(c(header, sep, rows), collapse = "\n")
}

summary_table <- parameter_estimates |>
  select(equation, term, estimate, std_error, r_squared, nobs, sample_start, sample_end) |>
  mutate(
    estimate = md_number(estimate),
    std_error = md_number(std_error),
    r_squared = md_number(r_squared)
  )

constant_table <- calibration_constants |>
  mutate(value = md_number(value)) |>
  select(constant, value, sample_start, sample_end)

diagnostic_lines <- c(
  "# Estimation Diagnostics",
  "",
  "Generated by `scripts/estimate_model_equations.R` from `data/processed/model_inputs_wide.csv`.",
  "",
  "These are deliberately labelled as proxy equations. The script estimates the portions of the 2016 SFC model currently supported by the rebuilt ONS dataset, while leaving market-price, interest-rate, housing-transaction and portfolio-allocation equations for the next data pass.",
  "",
  "## Behavioural Equation Proxies",
  "",
  md_table(summary_table),
  "",
  "## Calibrated Constants",
  "",
  md_table(constant_table),
  "",
  "## Interpretation Notes",
  "",
  "- The consumption equation is closest to the paper's Haig-Simons specification, but the wealth term currently excludes housing wealth.",
  "- The imports equation now includes the Bank of England sterling effective exchange-rate index.",
  "- The mortgage and housing-transaction equations now use the UK HPI average-price series and HMRC seasonally adjusted residential transactions.",
  "- The credit equations are diagnostic starter fits; they are useful for teaching scenario sensitivities, not yet a complete replication of the financial block."
)

writeLines(diagnostic_lines, file.path("docs", "estimation_diagnostics.md"))

message("Wrote estimated parameters and calibration diagnostics.")
