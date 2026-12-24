# Default Filter Hook

Filters directory listing rows by case-insensitive literal substring
search query and active file extension filter. Folders are always kept
when filtering by extension so users can continue navigating
subdirectories. Apps needing regex or fuzzy matching can pass a custom
`filter_fn`.

## Usage

``` r
default_filter_fn(items, query = "", ext_filter = NULL)
```

## Arguments

- items:

  Data.frame returned by
  [`provider_list()`](https://voidlogiclabs.github.io/shinyExplorer/reference/provider_list.md).

- query:

  Literal search query string (matched case-insensitively).

- ext_filter:

  Optional character vector of allowed extensions (without dot).

## Value

Filtered data.frame.

## Examples

``` r
items <- data.frame(
  name = c("docs", "sales.csv", "notes.txt"),
  is_dir = c(TRUE, FALSE, FALSE),
  ext = c("", "csv", "txt"),
  stringsAsFactors = FALSE
)
default_filter_fn(items, query = "sal", ext_filter = "csv")
#>        name is_dir ext
#> 2 sales.csv  FALSE csv
```
