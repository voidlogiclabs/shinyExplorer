# List Immediate Subdirectories for Navigation Tree

List Immediate Subdirectories for Navigation Tree

## Usage

``` r
provider_tree(provider, root, rel_path = "")
```

## Arguments

- provider:

  An `xpl_provider` object.

- root:

  Root name.

- rel_path:

  Relative directory path.

## Value

A data.frame of child directories with columns `name`, `root`,
`rel_path`, and `full_path`.

## Examples

``` r
tmp <- tempfile("xpl_tree_")
dir.create(file.path(tmp, "alpha"), recursive = TRUE)
prov <- local_provider(c(Work = tmp))
provider_tree(prov, "Work")$name
#> [1] "alpha"
unlink(tmp, recursive = TRUE)
```
