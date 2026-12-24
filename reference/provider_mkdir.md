# Create a Subdirectory Safely Inside a Root

Create a Subdirectory Safely Inside a Root

## Usage

``` r
provider_mkdir(provider, root, rel_path = "", name)
```

## Arguments

- provider:

  An `xpl_provider` object.

- root:

  Root name.

- rel_path:

  Parent relative directory path.

- name:

  New folder name.

## Value

Resolved path metadata list for the created directory.

## Examples

``` r
tmp <- tempfile("xpl_mkdir_")
dir.create(tmp)
prov <- local_provider(c(Work = tmp), allow_mkdir = TRUE)
provider_mkdir(prov, "Work", "", "reports")$rel_path
#> [1] "reports"
unlink(tmp, recursive = TRUE)
```
