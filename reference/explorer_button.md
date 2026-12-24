# Explorer Trigger Button

Creates a button bound to an `explorer_server(id, ...)` instance so
clicking it opens the Explorer modal automatically.

## Usage

``` r
explorer_button(id, label = "Browse...", icon = NULL, class = NULL, ...)
```

## Arguments

- id:

  Module ID matching `explorer_server(id, ...)`.

- label:

  Button label.

- icon:

  Optional [`shiny::icon()`](https://rdrr.io/pkg/shiny/man/icon.html) or
  HTML icon tag.

- class:

  Optional extra CSS class(es).

- ...:

  Additional attributes passed to
  [`shiny::actionButton()`](https://rdrr.io/pkg/shiny/man/actionButton.html).

## Value

A Shiny UI tag with the `shinyExplorer` dependency attached.

## Examples

``` r
btn <- explorer_button("picker", label = "Open File...")
inherits(btn, "shiny.tag")
#> [1] TRUE
```
