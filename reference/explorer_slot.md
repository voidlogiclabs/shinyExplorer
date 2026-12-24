# Define a Pluggable UI/Server Slot for `shinyExplorer`

Wraps custom UI tags and an optional Shiny module server callback so
developers can plug custom sidebars, toolbar controls, preview
renderers, or footer actions into the Explorer modal.

## Usage

``` r
explorer_slot(ui, server = NULL)
```

## Arguments

- ui:

  Either static htmltools UI tags or a function `function(id)` returning
  namespaced UI tags (e.g. using `shiny::NS(id)`).

- server:

  Optional Shiny module server function `function(id, state)` where
  `state` is a list of reactive values (`root`, `rel_path`, `full_path`,
  `selection`, `active_item`, `mode`, `navigate`).

## Value

An object of class `"xpl_slot"`.

## Examples

``` r
sl <- explorer_slot(
  ui = function(id) htmltools::tags$div(id = id, "Custom slot")
)
inherits(sl, "xpl_slot")
#> [1] TRUE
```
