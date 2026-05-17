# Model Extraction Notes

Source: `a-dynamic-model-of-financial-balances-for-the-uk.pdf`, Bank of England
Staff Working Paper No. 614, September 2016.

## Sectors

- Households
- Non-financial companies
- Government
- Banks
- Insurance companies and pension funds
- Rest of the world

## Original Estimation Window

The paper estimates/calibrates against UK data from 1998 Q1 to 2014 Q4. The
underlying flow-of-funds data are described as covering 1987 to 2014.

## Current Extension Endpoint

The latest ONS UK Economic Accounts vintage found during setup is the October to
December 2025 edition, released 31 March 2026. The next scheduled release is
30 June 2026.

## Equations Implemented First

- Adaptive expectations.
- Household disposable income.
- Haig-Simons consumption function.
- Import growth equation.
- Stock-flow net-lending check.

## ONS Variables Mapped in the Current Pass

- Household deposits (`dephh`), mortgages (`mort`), pension entitlements
  (`penswlth`) and financial net worth.
- NFC deposits, MFI loan liabilities, total loan liabilities, debt securities,
  equity liabilities and financial net worth.
- Bank, ICPF and general government financial net worth.
- General government debt securities liabilities.
- Household net social contributions as a provisional pension-contribution
  proxy.
- NFC distributed income of corporations as a provisional dividend proxy.
- Bank of England Bank Rate, sterling effective exchange rate index, household
  deposit and mortgage rates, and PNFC deposit and loan rates.
- UK HPI average house prices and HMRC UK seasonally adjusted residential
  property transactions.

## Equations To Implement Next

- Mortgage repayment block and loan-to-value calibration.
- NFC capital accumulation, profits, retained earnings, equity issuance, and
  bank borrowing.
- Government bond/bill funding closure.
- ICPF balance sheet and portfolio allocation block.
- Bank balance sheet, dividend/equity, capital-ratio and loan-rate block.
- Rest-of-world portfolio and exchange-rate closure.
- Central bank balance sheet and nominal GDP rule.
