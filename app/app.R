library(shiny)
library(dplyr)
library(readr)
library(ggplot2)
library(tidyr)

source(file.path("..", "R", "scenarios.R"))

data_path <- file.path("..", "data", "processed", "sector_balances_history.csv")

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
