# Launch the `shinyExplorer` Interactive Demo App

Runs the bundled example application showcasing Windows Explorer modes,
built-in presets, custom CSS variables, and pluggable modal slots.

## Usage

``` r
run_demo(...)
```

## Arguments

- ...:

  Additional arguments passed to
  [`shiny::runApp()`](https://rdrr.io/pkg/shiny/man/runApp.html).

## Value

Invisibly returns the result of
[`shiny::runApp()`](https://rdrr.io/pkg/shiny/man/runApp.html).

## Examples

``` r
if (interactive()) {
  run_demo()
}
```
