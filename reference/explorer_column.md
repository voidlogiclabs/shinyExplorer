# Define a Details-View Column for `shinyExplorer`

Define a Details-View Column for `shinyExplorer`

## Usage

``` r
explorer_column(
  id,
  label,
  width = NULL,
  align = c("left", "right", "center"),
  fn = NULL
)
```

## Arguments

- id:

  Unique column identifier.

- label:

  Column header label displayed in Details view.

- width:

  Optional CSS width (e.g. `"110px"` or `"1fr"`).

- align:

  Text alignment (`"left"`, `"right"`, or `"center"`).

- fn:

  Optional function `function(item)` returning a character value for
  custom computed columns.

## Value

An `xpl_column` object.

## Examples

``` r
col <- explorer_column(
  id = "ext_upper",
  label = "Ext",
  width = "70px",
  align = "center",
  fn = function(item) toupper(item$ext)
)
col$label
#> [1] "Ext"
```
