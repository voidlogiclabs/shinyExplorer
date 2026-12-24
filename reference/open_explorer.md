# Programmatically Open or Close an Explorer Modal

Triggers opening or closing an active Explorer modal from server logic
without requiring a click on
[`explorer_button()`](https://voidlogiclabs.github.io/shinyExplorer/reference/explorer_button.md).

## Usage

``` r
open_explorer(explorer)

close_explorer(explorer)
```

## Arguments

- explorer:

  The object returned by
  [`explorer_server()`](https://voidlogiclabs.github.io/shinyExplorer/reference/explorer_server.md).

## Value

Invisibly returns `explorer`.

## Examples

``` r
if (interactive()) {
  ui <- shiny::fluidPage(
    explorer_ui("picker"),
    shiny::actionButton("launch", "Open"),
    shiny::actionButton("dismiss", "Close")
  )
  server <- function(input, output, session) {
    picked <- explorer_server("picker", roots = c(Data = tempdir()))
    shiny::observeEvent(input$launch, open_explorer(picked))
    shiny::observeEvent(input$dismiss, close_explorer(picked))
  }
  shiny::shinyApp(ui, server)
}
```
