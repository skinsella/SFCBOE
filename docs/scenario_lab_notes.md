# Scenario Lab Notes

The Shiny app now exposes a five-year teaching scenario lab for 2026-2030.

The engine is deliberately compact while the full paper model is still being
replicated. It keeps the central stock-flow consistent insight visible:

```text
Households + Non-financial companies + Government + Banks + ICPFs
+ Rest of world + OFIs/residual = 0
```

## Presets

- Baseline
- Fiscal expansion
- Investment boom
- Housing upswing
- External sudden stop
- Bank capital tightening

## Student Controls

- Real GDP growth
- Inflation
- Fiscal impulse
- Investment impulse
- Household saving shift
- Bank credit tightening
- House price growth
- External balance shock

## Data and Estimates

The app now also exposes:

- Household deposits, mortgages, pension wealth and mortgage debt to income.
- NFC deposits and MFI loan stocks.
- General government debt securities.
- Bank Rate, sterling effective exchange-rate index, household deposit and
  mortgage rates, and NFC deposit and loan rates.
- UK average house prices and residential property transactions.
- First-pass estimated parameters from the currently mapped ONS variables.
- Calibrated constants for tax, pension contributions, debt-to-income, NFC
  loans-to-GDP and import shares.

The OFIs/residual line is currently the model-closing sector in the teaching app.
That mirrors the paper's treatment of OFIs as an accounting residual while we
complete the full estimated model blocks.
