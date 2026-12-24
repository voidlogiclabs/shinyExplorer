# Create a Theme Configuration for `shinyExplorer`

Configures the visual appearance of the Explorer modal using built-in
Windows Explorer-inspired presets, CSS custom property overrides,
`bslib` inheritance, and optional raw custom CSS.

## Usage

``` r
explorer_theme(
  preset = c("windows", "windows_dark", "minimal", "compact"),
  accent = NULL,
  tokens = list(),
  custom_css = NULL,
  class = NULL
)
```

## Arguments

- preset:

  One of `"windows"`, `"windows_dark"`, `"minimal"`, or `"compact"`.

- accent:

  Optional primary accent hex/CSS color (e.g. `"#0067C0"`).

- tokens:

  Named list of CSS custom property overrides without the leading
  `--xpl-` prefix (e.g. `list(radius = "12px", bg = "#fafafa")`) or with
  the full `--xpl-*` name.

- custom_css:

  Optional character vector of custom CSS rules injected into the modal
  scope.

- class:

  Optional extra CSS class(es) applied to the modal container.

## Value

An object of class `"xpl_theme"`.

## Examples

``` r
th <- explorer_theme(
  preset = "windows_dark",
  accent = "#4cc2ff",
  tokens = list(radius = "12px")
)
th$preset
#> [1] "windows_dark"
```
