library(shiny)
library(dplyr)
library(readr)
library(ggplot2)

data_path <- file.path("..", "data", "processed", "sector_balance_starter.csv")

ui <- fluidPage(
  tags$head(
    tags$style(HTML("
      body { font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', sans-serif; }
      .control-label { font-weight: 650; }
      .well { border-radius: 6px; }
    "))
  ),
  titlePanel("UK Financial Balances Model"),
  sidebarLayout(
    sidebarPanel(
      selectInput(
        "series",
        "Series",
        choices = c(
          "Current account (% GDP)" = "current_account_pct_gdp",
          "Current account balance" = "current_account_balance",
          "Nominal GDP" = "gdpcp"
        )
      ),
      sliderInput("shock", "Illustrative scenario shift", min = -5, max = 5, value = 0, step = 0.25),
      helpText("This first teaching shell shows the current data pipeline. Scenario controls will be wired to the full SFC simulator as the replication is completed.")
    ),
    mainPanel(
      plotOutput("series_plot", height = 420),
      tableOutput("latest")
    )
  )
)

server <- function(input, output, session) {
  balances <- reactive({
    req(file.exists(data_path))
    read_csv(data_path, show_col_types = FALSE)
  })

  selected <- reactive({
    balances() |>
      filter(mnemonic == input$series) |>
      mutate(value = value + input$shock)
  })

  output$series_plot <- renderPlot({
    ggplot(selected(), aes(period, value, group = 1)) +
      geom_line(linewidth = 0.8, colour = "#2f6f73") +
      labs(x = NULL, y = NULL) +
      theme_minimal(base_size = 13) +
      theme(axis.text.x = element_text(angle = 90, vjust = 0.5, size = 7))
  })

  output$latest <- renderTable({
    selected() |>
      slice_max(period, n = 8) |>
      arrange(desc(period)) |>
      select(period, value)
  })
}

shinyApp(ui, server)

