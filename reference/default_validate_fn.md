# Default Selection Validation Hook

Validates user selection before confirming the Explorer modal.

## Usage

``` r
default_validate_fn(
  selection,
  mode = c("file", "files", "dir", "save"),
  save_name = NULL
)
```

## Arguments

- selection:

  Data.frame of currently selected items (0 or more rows).

- mode:

  Picker mode: `"file"`, `"files"`, `"dir"`, or `"save"`.

- save_name:

  Filename string entered in `"save"` mode.

## Value

A list with `valid` (logical) and `message` (character).

## Examples

``` r
sel <- data.frame(name = "sales.csv", is_dir = FALSE, stringsAsFactors = FALSE)
default_validate_fn(sel, mode = "file")
#> $valid
#> [1] TRUE
#> 
#> $message
#> [1] ""
#> 
default_validate_fn(sel[0, , drop = FALSE], mode = "save", save_name = "out.csv")
#> $valid
#> [1] TRUE
#> 
#> $message
#> [1] ""
#> 
```
