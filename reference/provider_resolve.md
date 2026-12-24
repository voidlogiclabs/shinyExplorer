# Resolve and Validate a Relative Path Within a Root

Resolve and Validate a Relative Path Within a Root

## Usage

``` r
provider_resolve(provider, root, rel_path = "", must_exist = TRUE)
```

## Arguments

- provider:

  An `xpl_provider` object.

- root:

  Character scalar naming one of `provider_roots(provider)`.

- rel_path:

  Relative path inside `root`.

- must_exist:

  Logical; if `TRUE`, requires the target to exist.

## Value

A list with `root`, `root_path`, `rel_path`, and `full_path`.

## Examples

``` r
tmp <- tempfile("xpl_res_")
dir.create(file.path(tmp, "sub"), recursive = TRUE)
prov <- local_provider(c(Work = tmp))
provider_resolve(prov, "Work", "sub")
#> $root
#> [1] "Work"
#> 
#> $root_path
#> [1] "/tmp/Rtmp0nGass/xpl_res_190c3621bf67"
#> 
#> $rel_path
#> [1] "sub"
#> 
#> $full_path
#> [1] "/tmp/Rtmp0nGass/xpl_res_190c3621bf67/sub"
#> 
unlink(tmp, recursive = TRUE)
```
