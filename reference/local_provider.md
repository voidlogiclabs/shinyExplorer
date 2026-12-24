# Create a Root-Jailed Local Filesystem Provider

Builds a filesystem provider backed by fs that strictly confines all
navigation, listing, folder creation, and preview reads inside declared
`roots`.

## Usage

``` r
local_provider(roots, show_hidden = FALSE, allow_mkdir = FALSE)

provider_roots(provider)
```

## Arguments

- roots:

  A non-empty character vector of existing directory paths. If unnamed,
  directory basenames are used as labels.

- show_hidden:

  Logical; whether hidden files (starting with `.`) are shown by
  default.

- allow_mkdir:

  Logical; whether users may create folders inside roots.

- provider:

  An `xpl_provider` object.

## Value

For `local_provider()`, an object of class
`c("xpl_local_provider", "xpl_provider")`. For `provider_roots()`, a
named character vector of canonicalized root directory paths.

## Examples

``` r
tmp <- tempfile("xpl_root_")
dir.create(tmp)
prov <- local_provider(c(Work = tmp))
provider_roots(prov)
#>                                    Work 
#> "/tmp/RtmpqjBFqx/xpl_root_19173e4168bd" 
unlink(tmp, recursive = TRUE)
```
