# Configure Pluggable Modal Slots for `shinyExplorer`

Configure Pluggable Modal Slots for `shinyExplorer`

## Usage

``` r
explorer_slots(toolbar = NULL, sidebar = NULL, preview = NULL, footer = NULL)
```

## Arguments

- toolbar:

  Optional
  [`explorer_slot()`](https://voidlogiclabs.github.io/shinyExplorer/reference/explorer_slot.md)
  or static UI injected into the command toolbar.

- sidebar:

  Optional
  [`explorer_slot()`](https://voidlogiclabs.github.io/shinyExplorer/reference/explorer_slot.md)
  or static UI injected into the left navigation pane below Quick Access
  / Roots.

- preview:

  Optional
  [`explorer_slot()`](https://voidlogiclabs.github.io/shinyExplorer/reference/explorer_slot.md)
  or static UI replacing or extending the right-hand preview pane.

- footer:

  Optional
  [`explorer_slot()`](https://voidlogiclabs.github.io/shinyExplorer/reference/explorer_slot.md)
  or static UI injected into the modal footer bar.

## Value

An object of class `"xpl_slots"`.

## Examples

``` r
slots <- explorer_slots(
  footer = htmltools::tags$span("Read-only")
)
names(slots)
#> [1] "toolbar" "sidebar" "preview" "footer" 
```
