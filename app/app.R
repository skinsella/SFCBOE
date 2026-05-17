library(shiny)
library(dplyr)
library(readr)
library(ggplot2)
library(tidyr)

source(file.path("..", "R", "scenarios.R"))

data_path <- file.path("..", "data", "processed", "sector_balances_history.csv")
model_inputs_path <- file.path("..", "data", "processed", "model_inputs_wide.csv")
estimates_path <- file.path("..", "data", "processed", "estimated_parameters.csv")
constants_path <- file.path("..", "data", "processed", "calibrated_constants.csv")

scenario_choices <- setNames(names(scenario_presets), vapply(scenario_presets, `[[`, character(1), "label"))

ui <- fluidPage(
  tags$head(
    tags$style(HTML("
      body { font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', sans-serif; color: #18201f; }
      .container-fluid { max-width: 1320px; }
      .title-row { display: flex; justify-content: space-between; align-items: end; gap: 16px; margin: 18px 0 10px; }
      h1 { font-size: 26px; margin: 0; font-weight: 760; letter-spacing: 0; }
      h2 { font-size: 18px; margin-top: 24px; font-weight: 720; }
      .vintage { font-size: 13px; color: #53615f; }
      .well { border-radius: 6px; border-color: #d7ddda; background: #f7f9f8; box-shadow: none; }
      .control-label { font-weight: 650; font-size: 13px; }
      .form-group { margin-bottom: 14px; }
      .btn { border-radius: 6px; }
      .shiny-input-container { width: 100%; }
      table { font-size: 13px; }
      .identity-ok { color: #246b45; font-weight: 700; }
      .identity-bad { color: #a43c2f; font-weight: 700; }
    "))
  ),
  div(
    class = "title-row",
    div(
      h1("UK Financial Balances Scenario Lab"),
      div(class = "vintage", "ONS UKEA vintage: 2025 Q4. Forecast horizon: 2026-2030.")
    ),
    downloadButton("download", "Download CSV")
  ),
  sidebarLayout(
    sidebarPanel(
      selectInput("preset", "Scenario", choices = scenario_choices, selected = "baseline"),
      sliderInput("real_growth", "Real GDP growth", min = -2, max = 4, value = 1.2, step = 0.1, post = "%"),
      sliderInput("inflation", "Inflation", min = 0, max = 7, value = 2.2, step = 0.1, post = "%"),
      sliderInput("fiscal_impulse", "Fiscal impulse", min = -3, max = 3, value = 0, step = 0.1, post = " pp GDP"),
      sliderInput("investment_impulse", "Investment impulse", min = -3, max = 3, value = 0, step = 0.1, post = " pp GDP"),
      sliderInput("household_saving", "Household saving shift", min = -3, max = 3, value = 0, step = 0.1, post = " pp GDP"),
      sliderInput("bank_tightening", "Bank credit tightening", min = -2, max = 3, value = 0, step = 0.1, post = " index"),
      sliderInput("house_price_growth", "House price growth", min = -8, max = 10, value = 2, step = 0.25, post = "%"),
      sliderInput("external_impulse", "External balance shock", min = -4, max = 4, value = 0, step = 0.1, post = " pp GDP")
    ),
    mainPanel(
      tabsetPanel(
        tabPanel(
          "Balances",
          plotOutput("balances_plot", height = 430),
          h2("Accounting Check"),
          htmlOutput("identity_check")
        ),
        tabPanel(
          "History",
          plotOutput("history_plot", height = 430),
          h2("Latest Observed Anchors"),
          tableOutput("latest_observed")
        ),
        tabPanel(
          "GDP",
          plotOutput("gdp_plot", height = 380),
          tableOutput("gdp_table")
        ),
        tabPanel(
          "Stocks",
          plotOutput("stocks_plot", height = 420),
          h2("Latest Stock Anchors"),
          tableOutput("stock_table")
        ),
        tabPanel(
          "Rates",
          plotOutput("rates_plot", height = 420),
          h2("Latest Rate Anchors"),
          tableOutput("rates_table")
        ),
        tabPanel(
          "Housing",
          plotOutput("housing_plot", height = 420),
          h2("Latest Housing Anchors"),
          tableOutput("housing_table")
        ),
        tabPanel(
          "Estimates",
          h2("Behavioural Equation Proxies"),
          tableOutput("estimates_table"),
          h2("Calibrated Constants"),
          tableOutput("constants_table")
        ),
        tabPanel(
          "Table",
          tableOutput("scenario_table")
        )
      )
    )
  )
)

server <- function(input, output, session) {
  observeEvent(input$preset, {
    preset <- scenario_presets[[input$preset]]
    updateSliderInput(session, "real_growth", value = preset$real_growth)
    updateSliderInput(session, "inflation", value = preset$inflation)
    updateSliderInput(session, "fiscal_impulse", value = preset$fiscal_impulse)
    updateSliderInput(session, "investment_impulse", value = preset$investment_impulse)
    updateSliderInput(session, "household_saving", value = preset$household_saving)
    updateSliderInput(session, "bank_tightening", value = preset$bank_tightening)
    updateSliderInput(session, "house_price_growth", value = preset$house_price_growth)
    updateSliderInput(session, "external_impulse", value = preset$external_impulse)
  }, ignoreInit = TRUE)

  balances <- reactive({
    req(file.exists(data_path))
    read_csv(data_path, show_col_types = FALSE)
  })

  model_inputs <- reactive({
    req(file.exists(model_inputs_path))
    read_csv(model_inputs_path, show_col_types = FALSE)
  })

  estimates <- reactive({
    req(file.exists(estimates_path))
    read_csv(estimates_path, show_col_types = FALSE)
  })

  constants <- reactive({
    req(file.exists(constants_path))
    read_csv(constants_path, show_col_types = FALSE)
  })

  controls <- reactive({
    list(
      label = scenario_presets[[input$preset]]$label,
      real_growth = input$real_growth,
      inflation = input$inflation,
      fiscal_impulse = input$fiscal_impulse,
      investment_impulse = input$investment_impulse,
      household_saving = input$household_saving,
      bank_tightening = input$bank_tightening,
      house_price_growth = input$house_price_growth,
      external_impulse = input$external_impulse
    )
  })

  scenario <- reactive({
    make_uk_scenario(balances(), controls(), horizon = 5)
  })

  output$balances_plot <- renderPlot({
    ggplot(scenario(), aes(year, balance_pct_gdp, colour = sector)) +
      geom_hline(yintercept = 0, linewidth = 0.35, colour = "#7c8582") +
      geom_line(linewidth = 1) +
      geom_point(size = 2) +
      scale_x_continuous(breaks = unique(scenario()$year)) +
      scale_colour_manual(values = c(
        "Households and NPISH" = "#2f6f73",
        "Non-financial companies" = "#8f4f2b",
        "Government" = "#4869a6",
        "Banks" = "#6a5a8c",
        "ICPFs" = "#4f7f52",
        "OFIs and residual" = "#777777",
        "Rest of world" = "#b35f33"
      )) +
      labs(x = NULL, y = "Financial balance (% of GDP)", colour = NULL) +
      theme_minimal(base_size = 13) +
      theme(legend.position = "bottom")
  })

  output$history_plot <- renderPlot({
    history <- balances() |>
      filter(
        year >= 1998,
        sector %in% c(
          "Households and NPISH", "Non-financial companies", "Government",
          "Banks", "ICPFs", "OFIs and residual", "Rest of world"
        )
      )

    ggplot(history, aes(period, balance_pct_gdp, colour = sector, group = sector)) +
      geom_hline(yintercept = 0, linewidth = 0.35, colour = "#7c8582") +
      geom_line(linewidth = 0.75) +
      scale_colour_manual(values = c(
        "Households and NPISH" = "#2f6f73",
        "Non-financial companies" = "#8f4f2b",
        "Government" = "#4869a6",
        "Banks" = "#6a5a8c",
        "ICPFs" = "#4f7f52",
        "OFIs and residual" = "#777777",
        "Rest of world" = "#b35f33"
      )) +
      labs(x = NULL, y = "Observed balance (% of GDP)", colour = NULL) +
      theme_minimal(base_size = 13) +
      theme(
        legend.position = "bottom",
        axis.text.x = element_text(angle = 90, vjust = 0.5, size = 7)
      )
  })

  output$gdp_plot <- renderPlot({
    gdp <- scenario() |>
      distinct(year, nominal_gdp_mn)

    ggplot(gdp, aes(year, nominal_gdp_mn / 1000)) +
      geom_col(fill = "#2f6f73", width = 0.68) +
      scale_x_continuous(breaks = gdp$year) +
      labs(x = NULL, y = "Nominal GDP (£bn)") +
      theme_minimal(base_size = 13)
  })

  output$identity_check <- renderUI({
    check <- scenario() |>
      group_by(year) |>
      summarise(sum_balance = sum(balance_pct_gdp), .groups = "drop")
    max_error <- max(abs(check$sum_balance))
    class <- if (max_error < 1e-8) "identity-ok" else "identity-bad"
    HTML(sprintf(
      "<span class='%s'>Maximum annual sectoral-balance residual: %.6f percentage points of GDP.</span>",
      class,
      max_error
    ))
  })

  output$latest_observed <- renderTable({
    balances() |>
      filter(
        period == max(period),
        sector %in% c(
          "Households and NPISH", "Non-financial companies", "Government",
          "Banks", "ICPFs", "OFIs and residual", "Rest of world"
        )
      ) |>
      transmute(
        Sector = sector,
        `Latest balance (% GDP)` = round(balance_pct_gdp, 2),
        `Latest balance (£bn)` = round(balance_gbp_mn / 1000, 1)
      ) |>
      arrange(Sector)
  }, striped = TRUE, bordered = TRUE)

  output$gdp_table <- renderTable({
    scenario() |>
      distinct(year, nominal_gdp_mn) |>
      mutate(`Nominal GDP (£bn)` = round(nominal_gdp_mn / 1000, 1)) |>
      select(Year = year, `Nominal GDP (£bn)`)
  }, striped = TRUE, bordered = TRUE)

  output$stocks_plot <- renderPlot({
    stocks <- model_inputs() |>
      filter(year >= 1998) |>
      mutate(date = as.Date(sprintf("%s-%02d-15", year, (quarter - 1) * 3 + 2))) |>
      select(date, dephh, mort, penswlth, depnfc, loannfc, govt_debt_liab) |>
      pivot_longer(-date, names_to = "series", values_to = "value") |>
      mutate(
        series = recode(
          series,
          dephh = "Household deposits",
          mort = "Household mortgages",
          penswlth = "Household pension wealth",
          depnfc = "NFC deposits",
          loannfc = "NFC MFI loans",
          govt_debt_liab = "Government debt securities"
        )
      )

    ggplot(stocks, aes(date, value / 1000, colour = series)) +
      geom_line(linewidth = 0.8) +
      scale_colour_manual(values = c(
        "Household deposits" = "#2f6f73",
        "Household mortgages" = "#8f4f2b",
        "Household pension wealth" = "#4f7f52",
        "NFC deposits" = "#4869a6",
        "NFC MFI loans" = "#6a5a8c",
        "Government debt securities" = "#b35f33"
      )) +
      labs(x = NULL, y = "Stock (£bn)", colour = NULL) +
      theme_minimal(base_size = 13) +
      theme(legend.position = "bottom")
  })

  output$stock_table <- renderTable({
    model_inputs() |>
      slice_tail(n = 1) |>
      transmute(
        Period = period,
        `Household deposits (£bn)` = round(dephh / 1000, 1),
        `Household mortgages (£bn)` = round(mort / 1000, 1),
        `Pension wealth (£bn)` = round(penswlth / 1000, 1),
        `Mortgage debt / income (%)` = round(hh_debt_to_income, 1),
        `NFC deposits (£bn)` = round(depnfc / 1000, 1),
        `NFC MFI loans (£bn)` = round(loannfc / 1000, 1),
        `Government debt securities (£bn)` = round(govt_debt_liab / 1000, 1)
      )
  }, striped = TRUE, bordered = TRUE)

  output$rates_plot <- renderPlot({
    rates <- model_inputs() |>
      filter(year >= 1998) |>
      mutate(date = as.Date(sprintf("%s-%02d-15", year, (quarter - 1) * 3 + 2))) |>
      select(date, rga, i_dephh, i_mort, i_depnfc, i_loannfc) |>
      pivot_longer(-date, names_to = "series", values_to = "value") |>
      mutate(
        series = recode(
          series,
          rga = "Bank Rate",
          i_dephh = "Household deposits",
          i_mort = "Household mortgages",
          i_depnfc = "NFC deposits",
          i_loannfc = "NFC loans"
        )
      )

    ggplot(rates, aes(date, value, colour = series)) +
      geom_line(linewidth = 0.8, na.rm = TRUE) +
      scale_colour_manual(values = c(
        "Bank Rate" = "#4869a6",
        "Household deposits" = "#2f6f73",
        "Household mortgages" = "#8f4f2b",
        "NFC deposits" = "#4f7f52",
        "NFC loans" = "#6a5a8c"
      )) +
      labs(x = NULL, y = "Annual rate (%)", colour = NULL) +
      theme_minimal(base_size = 13) +
      theme(legend.position = "bottom")
  })

  output$rates_table <- renderTable({
    model_inputs() |>
      slice_tail(n = 1) |>
      transmute(
        Period = period,
        `Bank Rate (%)` = round(rga, 2),
        `Sterling ERI` = round(eer, 1),
        `Household deposit rate (%)` = round(i_dephh, 2),
        `Mortgage rate (%)` = round(i_mort, 2),
        `NFC deposit rate (%)` = round(i_depnfc, 2),
        `NFC loan rate (%)` = round(i_loannfc, 2)
      )
  }, striped = TRUE, bordered = TRUE, digits = 3)

  output$housing_plot <- renderPlot({
    housing <- model_inputs() |>
      filter(year >= 2005) |>
      mutate(date = as.Date(sprintf("%s-%02d-15", year, (quarter - 1) * 3 + 2))) |>
      select(date, phouse, housetrans) |>
      pivot_longer(-date, names_to = "series", values_to = "value") |>
      mutate(
        value = if_else(series == "housetrans", value / 1000, value),
        series = recode(
          series,
          phouse = "Average house price",
          housetrans = "Residential transactions"
        )
      )

    ggplot(housing, aes(date, value, colour = series)) +
      geom_line(linewidth = 0.8, na.rm = TRUE) +
      facet_wrap(~series, scales = "free_y", ncol = 1) +
      scale_colour_manual(values = c(
        "Average house price" = "#8f4f2b",
        "Residential transactions" = "#2f6f73"
      )) +
      labs(x = NULL, y = NULL, colour = NULL) +
      theme_minimal(base_size = 13) +
      theme(legend.position = "none")
  })

  output$housing_table <- renderTable({
    model_inputs() |>
      filter(!is.na(phouse)) |>
      slice_tail(n = 1) |>
      transmute(
        Period = period,
        `Average house price (£000)` = round(phouse, 1),
        `House price q/q growth (%)` = round(dlog_phouse, 2),
        `Residential transactions (000s)` = round(housetrans / 1000, 1),
        `Transactions q/q growth (%)` = round(dlog_housetrans, 2)
      )
  }, striped = TRUE, bordered = TRUE, digits = 3)

  output$estimates_table <- renderTable({
    estimates() |>
      transmute(
        Equation = equation,
        Term = term,
        Estimate = round(estimate, 4),
        `Std. error` = round(std_error, 4),
        `R-squared` = round(r_squared, 3),
        `Sample end` = sample_end
      )
  }, striped = TRUE, bordered = TRUE, digits = 4)

  output$constants_table <- renderTable({
    constants() |>
      transmute(
        Constant = constant,
        Value = round(value, 4),
        `Sample end` = sample_end
      )
  }, striped = TRUE, bordered = TRUE, digits = 4)

  output$scenario_table <- renderTable({
    scenario() |>
      transmute(
        Year = year,
        Sector = sector,
        `Balance (% GDP)` = round(balance_pct_gdp, 2),
        `Balance (£bn)` = round(balance_gbp_mn / 1000, 1)
      ) |>
      arrange(Year, Sector)
  }, striped = TRUE, bordered = TRUE)

  output$download <- downloadHandler(
    filename = function() paste0("uk-financial-balances-", input$preset, ".csv"),
    content = function(file) {
      write_csv(scenario(), file)
    }
  )
}

shinyApp(ui, server)
