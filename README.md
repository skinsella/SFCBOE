# A Dynamic Model of Financial Balances for the UK

This repository reproduces and extends Burgess, Burrows, Godin, Kinsella and
Millard (2016), "A dynamic model of financial balances for the United Kingdom",
Bank of England Staff Working Paper No. 614.

The working target is a reproducible R implementation that:

- rebuilds the UK stock-flow consistent data set from public sources;
- re-estimates and calibrates the model against the original 1998 Q1 to 2014 Q4
  sample;
- extends the dataset to the latest available UK quarterly sector accounts;
- produces updated charts, tables, and paper text;
- exposes a web-based teaching version for scenario analysis.

## Current Data Vintage

The latest ONS UK Economic Accounts workbook identified for this project is the
October to December 2025 edition, released 31 March 2026. The next scheduled ONS
release is 30 June 2026, so the current quarterly extension endpoint is 2025 Q4.

Primary public sources:

- ONS UK Economic Accounts:
  <https://www.ons.gov.uk/economy/nationalaccounts/uksectoraccounts/datasets/ukeconomicaccounts>
- ONS Quarterly sector accounts, UK, October to December 2025:
  <https://www.ons.gov.uk/economy/nationalaccounts/uksectoraccounts/bulletins/quarterlysectoraccounts/octobertodecember2025>
- Bank of England statistics and database:
  <https://www.bankofengland.co.uk/statistics>

## Reproduce

```r
source("scripts/download_sources.R")
source("scripts/build_ons_index.R")
source("scripts/build_sector_balances.R")
source("scripts/build_boe_inputs.R")
source("scripts/build_housing_inputs.R")
source("scripts/build_model_inputs.R")
source("scripts/estimate_model_equations.R")
source("scripts/build_static_web.R")
```

The full 60-variable data map is being rebuilt from Annex Table E of the paper.
`data/source_registry.csv` records each model mnemonic, description, source, and
current retrieval status. The current reproducible layer writes:

- `data/processed/sector_balances_history.csv`
- `data/processed/sector_balances_identity_check.csv`
- `docs/sectoral_balances_history.png`
- `data/processed/boe_rates_quarterly_wide.csv`
- `data/processed/housing_quarterly.csv`
- `data/processed/model_inputs_long.csv`
- `data/processed/model_inputs_wide.csv`
- `data/processed/estimated_parameters.csv`
- `data/processed/calibrated_constants.csv`
- `docs/estimation_diagnostics.md`

The model-input build now includes headline household and NFC balance-sheet
stocks from the ONS UK Economic Accounts, including household deposits,
household mortgages, household pension entitlements, NFC deposits, NFC loans,
and sector financial net worth.

## Project Layout

- `R/`: model equations, calibration, simulation, and utility functions.
- `scripts/`: reproducible data download/build scripts.
- `data/raw/`: downloaded source data, not hand edited.
- `data/processed/`: derived model-ready data.
- `paper/`: Quarto paper draft and references.
- `app/`: Shiny teaching interface.
- `web/`: static browser-based scenario lab for embedding or GitHub Pages.
- `docs/`: notes extracted from the 2016 paper and implementation plan.

## Teaching Apps

The Shiny version can be run locally with:

```r
shiny::runApp("app", host = "127.0.0.1", port = 3842)
```

The static version is in `web/index.html` and uses the generated data bundle
`web/scenario-data.js`. It can be hosted as a normal static site, embedded in an
existing page on `www.stephenkinsella.net`, or published through GitHub Pages.
The included GitHub Actions workflow publishes the `web/` directory when Pages
is configured for this repository.
