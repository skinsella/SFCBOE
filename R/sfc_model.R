sfc_parameters_2016 <- list(
  kappa = 0.1,
  theta_h = 0.185,
  rho = 0.09,
  delta = 0.013,
  zeta_dti_growth = 0.03,
  housing_wealth_to_mortgage_debt = 2.9,
  gamma_capital_share = 0.35,
  s_f = 0.74,
  theta_f = 0.62,
  psi_equity_finance = 0.10,
  xi_npl = 0.002,
  mu = c(mu1 = 0.004, mu2 = 1, mu3 = 0.005),
  nu0 = 0.10,
  nu_min = 0.08,
  nu1_mortgages = 0.35,
  nu2_loans = 1,
  s_icpf = 0.9991,
  monetary_policy = c(pi1 = -0.01, pi2 = 0.9, pi3 = 136.5),
  consumption = c(alpha1 = 0.793, alpha2 = 0.008),
  housing_transactions = c(phi1 = 283, phi2 = 8.6),
  mortgage_repayments = c(epsilon1 = 0.011, epsilon2 = 0.51),
  housing_investment = c(vartheta1 = 4200, vartheta2 = 0.11, vartheta3 = 37.2),
  capital_growth = c(gamma_y = -0.07, gamma_u = 0.08, gamma_r = -0.3),
  govt_bond_yield = c(iota1 = 0.055, iota2 = -0.027),
  annuity_payments = c(zeta1 = 23064, zeta2 = 0.003),
  bank_bond_yield = c(omicron1 = 0.023, omicron2 = -0.02),
  row_bond_yield = c(varsilon1 = -0.079, varsilon2 = 0.077, varsilon3 = -0.064)
)

adaptive_expectation <- function(expected_lag, actual_lag, kappa = 0.1) {
  expected_lag + kappa * (actual_lag - expected_lag)
}

household_disposable_income <- function(wages, tax_h, mortgage_rate_lag, mortgages_lag,
                                        pension_contrib, deposit_rate_lag, deposits_lag,
                                        transfers_h, annuities) {
  wages - tax_h - mortgage_rate_lag * mortgages_lag - pension_contrib +
    deposit_rate_lag * deposits_lag + transfers_h + annuities
}

household_consumption <- function(expected_disposable_income, net_wealth,
                                  alpha1 = 0.793, alpha2 = 0.008) {
  alpha1 * expected_disposable_income + alpha2 * net_wealth
}

firm_imports <- function(imports_lag, output_lag, output_lag2, exchange_rate_lag,
                         exchange_rate_lag2, mu1 = 0.004, mu2 = 1, mu3 = 0.005) {
  imports_lag * exp(mu1 + mu2 * log(output_lag / output_lag2) +
                      mu3 * (exchange_rate_lag - exchange_rate_lag2))
}

stock_flow_check <- function(net_lending) {
  sum(net_lending, na.rm = TRUE)
}

