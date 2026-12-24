# Default Icon Mapper Hook

Maps a directory or file entry to an icon key recognized by the frontend
SVG icon registry. Users may supply a custom `icon_fn(item)` returning
either a built-in key (`"folder"`, `"code"`, `"table"`, `"data"`,
`"doc"`, `"image"`, `"archive"`, `"file"`) or raw inline HTML/SVG
markup.

## Usage

``` r
default_icon_fn(item)
```

## Arguments

- item:

  A single-row list or data.frame representing an entry.

## Value

Character scalar icon key.

## Examples

``` r
default_icon_fn(list(is_dir = TRUE, ext = ""))
#> [1] "folder"
default_icon_fn(list(is_dir = FALSE, ext = "csv"))
#> [1] "table"
```
