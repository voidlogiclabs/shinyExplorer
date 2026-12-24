# List Directory Contents Safely

List Directory Contents Safely

## Usage

``` r
provider_list(provider, root, rel_path = "", include_hidden = NULL)
```

## Arguments

- provider:

  An `xpl_provider` object.

- root:

  Root name.

- rel_path:

  Relative directory path inside `root`.

- include_hidden:

  Optional logical override for hidden files.

## Value

A data.frame of file and directory entries with columns `name`, `root`,
`rel_path`, `full_path`, `is_dir`, `ext`, `type`, `size_bytes`, `size`,
`modified_ts`, and `modified`.

## Examples

``` r
tmp <- tempfile("xpl_list_")
dir.create(file.path(tmp, "docs"), recursive = TRUE)
writeLines("a,b\n1,2", file.path(tmp, "data.csv"))
prov <- local_provider(c(Work = tmp))
provider_list(prov, "Work")[, c("name", "is_dir", "type")]
#>       name is_dir        type
#> 2     docs   TRUE File folder
#> 1 data.csv  FALSE    CSV File
unlink(tmp, recursive = TRUE)
```
