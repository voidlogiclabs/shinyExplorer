# HTML Dependency for `shinyExplorer`

Returns the
[`htmltools::htmlDependency()`](https://rstudio.github.io/htmltools/reference/htmlDependency.html)
bundling the Explorer stylesheet and JavaScript controller.

## Usage

``` r
explorer_dependency()
```

## Value

An `htmlDependency` object.

## Examples

``` r
dep <- explorer_dependency()
dep$name
#> [1] "shinyExplorer"
```
