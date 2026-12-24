# Read Safe Preview Metadata and Content for an Entry

Read Safe Preview Metadata and Content for an Entry

## Usage

``` r
provider_preview(provider, root, rel_path = "", max_bytes = 24576L)
```

## Arguments

- provider:

  An `xpl_provider` object.

- root:

  Root name.

- rel_path:

  Relative path to file or directory.

- max_bytes:

  Maximum text preview bytes.

## Value

A list describing preview metadata and content, including `kind`
(`"dir"`, `"text"`, `"image"`, or `"binary"`) and kind-specific fields
such as `item_count`, `dir_count`, `file_count`, `text`, `table`,
`line_count`, `truncated`, `data_uri`, or `too_large`.

## Examples

``` r
tmp <- tempfile("xpl_prev_")
dir.create(tmp)
writeLines(c("a,b", "1,2"), file.path(tmp, "data.csv"))
prov <- local_provider(c(Work = tmp))
prev <- provider_preview(prov, "Work", "data.csv")
prev$kind
#> [1] "text"
prev$line_count
#> [1] 2
unlink(tmp, recursive = TRUE)
```
