# Storage Providers and Root-Jail Security

All filesystem access in `shinyExplorer` flows through an S3
`xpl_provider` interface rather than calling `fs` or base R file
functions directly inside
[`explorer_server()`](https://voidlogiclabs.github.io/shinyExplorer/reference/explorer_server.md).
This design enforces strict path containment for local disks while
allowing custom remote or virtual storage backends.

![Root-jailed security pipeline and S3 xpl_provider
generics](../reference/figures/security-pipeline.svg)

Root-jailed security pipeline and S3 xpl_provider generics

## Root-Jailed Security in `local_provider()`

Because browser clients can modify JavaScript state or send crafted
inputs over Shiny’s WebSocket,
[`local_provider()`](https://voidlogiclabs.github.io/shinyExplorer/reference/local_provider.md)
treats every incoming `root` and `rel_path` as untrusted and validates
requests in four layers:

1.  **Named Root Allow-List**: `root` must match one of the configured
    names in `provider_roots(provider)`. Each root path is canonicalized
    via `fs::path_real(fs::path_abs(...))` at initialization.
2.  **Relative Path Sanitization**: Null bytes (`0x00`), leading
    slashes, Windows drive prefixes (`C:`), and `..` traversal segments
    are rejected before any disk read occurs.
3.  **Real-Path Containment**: Existing targets are resolved with
    [`fs::path_real()`](https://fs.r-lib.org/reference/path_math.html)
    (following symlinks and junctions) and verified with
    [`fs::path_has_parent()`](https://fs.r-lib.org/reference/path_math.html)
    to remain inside the root jail. When resolving non-existent targets
    (such as
    [`provider_mkdir()`](https://voidlogiclabs.github.io/shinyExplorer/reference/provider_mkdir.md)
    or `"save"` mode), the parent directory is resolved and verified
    instead.
4.  **Directory Listing Guard**:
    [`provider_list()`](https://voidlogiclabs.github.io/shinyExplorer/reference/provider_list.md)
    checks the real path of every child entry and drops any symlink
    pointing outside the root.

## Working Directly with `local_provider()`

You can test and reuse
[`local_provider()`](https://voidlogiclabs.github.io/shinyExplorer/reference/local_provider.md)
directly from R:

``` r

library(shinyExplorer)

sandbox <- tempfile("xpl_vignette_")
dir.create(file.path(sandbox, "docs"), recursive = TRUE)
writeLines(c("id,value", "1,42"), file.path(sandbox, "sample.csv"))

prov <- local_provider(
  roots = c(Workspace = sandbox),
  show_hidden = FALSE,
  allow_mkdir = TRUE
)

# Inspect configured root labels
provider_roots(prov)
#>                                   Workspace 
#> "/tmp/RtmpwvNeZ8/xpl_vignette_1b624f815160"

# List root contents
listing <- provider_list(prov, root = "Workspace")
listing[, c("name", "is_dir", "type", "size")]
#>         name is_dir        type size
#> 1       docs   TRUE File folder     
#> 2 sample.csv  FALSE    CSV File 14 B

# List immediate child folders for the navigation tree
provider_tree(prov, root = "Workspace")
#>   name      root rel_path                                      full_path
#> 1 docs Workspace     docs /tmp/RtmpwvNeZ8/xpl_vignette_1b624f815160/docs

# Create a subfolder safely
created <- provider_mkdir(prov, root = "Workspace", rel_path = "docs", name = "exports")
created$rel_path
#> [1] "docs/exports"

# Preview a text/CSV file (capped at max_bytes; CSV/TSV also populates `table`)
prev <- provider_preview(prov, root = "Workspace", rel_path = "sample.csv")
prev$kind
#> [1] "text"
prev$text
#> [1] "id,value\n1,42\n"
str(prev$table)
#> List of 4
#>  $ headers       :List of 2
#>   ..$ : chr "id"
#>   ..$ : chr "value"
#>  $ rows          :List of 1
#>   ..$ :List of 2
#>   .. ..$ : chr "1"
#>   .. ..$ : chr "42"
#>  $ truncated_rows: logi FALSE
#>  $ truncated_cols: logi FALSE

# Preview a directory (reports item, subfolder, and file counts)
dir_prev <- provider_preview(prov, root = "Workspace", rel_path = "docs")
dir_prev[c("kind", "item_count", "dir_count", "file_count")]
#> $kind
#> [1] "dir"
#> 
#> $item_count
#> [1] 1
#> 
#> $dir_count
#> [1] 1
#> 
#> $file_count
#> [1] 0
```

Path traversal attempts outside the configured root fail with an error:

``` r

try(provider_resolve(prov, root = "Workspace", rel_path = "../../etc/passwd"))
#> Error : Path traversal ('..') is not permitted.
```

## Preview Safety Limits

[`provider_preview()`](https://voidlogiclabs.github.io/shinyExplorer/reference/provider_preview.md)
guards Shiny sessions against oversized or binary payloads:

- **Images** (`.png`, `.jpg`, `.jpeg`, `.gif`, `.webp`, `.svg` up to 2
  MB) are base64-encoded into `data:` URIs with `kind = "image"`.
- **Text and code files** are read up to `max_bytes` (default `24576L`
  bytes), checked for `0x00` bytes so disguised binaries are not
  rendered as text, and normalized to UTF-8 (`kind = "text"`, with
  `truncated = TRUE/FALSE`).
- **Directories** report `kind = "dir"` and `item_count`.
- **Other files** fall back to metadata only (`kind = "binary"`).

## Implementing a Custom Storage Provider

To browse an S3 bucket, database catalog, or virtual dataset registry
instead of local directories, create an S3 object inheriting from
`"xpl_provider"` and implement methods for the six provider generics:

- `provider_roots(provider)` — return a named character vector of root
  labels.
- `provider_resolve(provider, root, rel_path = "", must_exist = TRUE)` —
  return `list(root, root_path, rel_path, full_path)`.
- `provider_list(provider, root, rel_path = "", include_hidden = NULL)`
  — return a data.frame with columns `name`, `root`, `rel_path`,
  `full_path`, `is_dir`, `ext`, `type`, `size_bytes`, `size`,
  `modified_ts`, `modified`.
- `provider_tree(provider, root, rel_path = "")` — return child
  directories (`name`, `root`, `rel_path`, `full_path`).
- `provider_mkdir(provider, root, rel_path = "", name)` — optional if
  `isTRUE(provider$allow_mkdir)`.
- `provider_preview(provider, root, rel_path = "", max_bytes = 24576L)`
  — return preview metadata (`name`, `root`, `rel_path`, `full_path`,
  `is_dir`, `ext`, `size`, `modified`, `kind`, and `text` / `data_uri` /
  `item_count`).

### Minimal Runnable Custom Provider Example

The example below implements a read-only in-memory dataset catalog
provider (`"xpl_memory_provider"`) that works directly with
[`explorer_server()`](https://voidlogiclabs.github.io/shinyExplorer/reference/explorer_server.md):

``` r

memory_provider <- function(entries, root_name = "Catalog") {
  structure(
    list(root_name = root_name, entries = entries, allow_mkdir = FALSE),
    class = c("xpl_memory_provider", "xpl_provider")
  )
}

provider_roots.xpl_memory_provider <- function(provider) {
  stats::setNames(paste0("mem://", provider$root_name), provider$root_name)
}

provider_resolve.xpl_memory_provider <- function(provider, root, rel_path = "", must_exist = TRUE) {
  if (!identical(root, provider$root_name)) {
    stop("Unknown root: ", root, call. = FALSE)
  }
  clean_rel <- if (is.null(rel_path)) "" else trimws(as.character(rel_path))
  if (nzchar(clean_rel) && isTRUE(must_exist) && !(clean_rel %in% names(provider$entries))) {
    stop("Entry not found: ", clean_rel, call. = FALSE)
  }
  list(
    root = root,
    root_path = paste0("mem://", root),
    rel_path = clean_rel,
    full_path = if (nzchar(clean_rel)) paste0("mem://", root, "/", clean_rel) else paste0("mem://", root)
  )
}

provider_list.xpl_memory_provider <- function(provider, root, rel_path = "", include_hidden = NULL) {
  if (!identical(root, provider$root_name) || nzchar(rel_path)) {
    return(data.frame(
      name = character(0L), root = character(0L), rel_path = character(0L),
      full_path = character(0L), is_dir = logical(0L), ext = character(0L),
      type = character(0L), size_bytes = numeric(0L), size = character(0L),
      modified_ts = numeric(0L), modified = character(0L),
      stringsAsFactors = FALSE
    ))
  }
  nms <- names(provider$entries)
  exts <- tolower(tools::file_ext(nms))
  sizes <- vapply(provider$entries, function(txt) as.numeric(nchar(txt, type = "bytes")), numeric(1L))
  data.frame(
    name = nms,
    root = rep(root, length(nms)),
    rel_path = nms,
    full_path = paste0("mem://", root, "/", nms),
    is_dir = rep(FALSE, length(nms)),
    ext = exts,
    type = paste0(toupper(exts), " File"),
    size_bytes = sizes,
    size = paste0(sizes, " B"),
    modified_ts = rep(0, length(nms)),
    modified = rep("2026-01-01 00:00", length(nms)),
    stringsAsFactors = FALSE
  )
}

provider_tree.xpl_memory_provider <- function(provider, root, rel_path = "") {
  data.frame(
    name = character(0L), root = character(0L),
    rel_path = character(0L), full_path = character(0L),
    stringsAsFactors = FALSE
  )
}

provider_preview.xpl_memory_provider <- function(provider, root, rel_path = "", max_bytes = 24576L) {
  if (!nzchar(rel_path)) {
    return(list(
      name = root, root = root, rel_path = "", full_path = paste0("mem://", root),
      is_dir = TRUE, ext = "", size = "", size_bytes = 0, modified = "",
      kind = "dir", item_count = length(provider$entries),
      dir_count = 0L, file_count = length(provider$entries)
    ))
  }
  txt <- substr(provider$entries[[rel_path]], 1L, max_bytes)
  list(
    name = rel_path, root = root, rel_path = rel_path,
    full_path = paste0("mem://", root, "/", rel_path),
    is_dir = FALSE, ext = tolower(tools::file_ext(rel_path)),
    size = paste0(nchar(txt, type = "bytes"), " B"),
    size_bytes = nchar(txt, type = "bytes"),
    modified = "2026-01-01 00:00:00",
    kind = "text", text = txt, truncated = FALSE,
    line_count = length(strsplit(txt, "\n", fixed = TRUE)[[1L]])
  )
}

# Register S3 methods so shinyExplorer generics dispatch across namespaces
for (fn_name in c("provider_roots", "provider_resolve", "provider_list", "provider_tree", "provider_preview")) {
  registerS3method(fn_name, "xpl_memory_provider", get(paste0(fn_name, ".xpl_memory_provider")), envir = asNamespace("shinyExplorer"))
}

mem_prov <- memory_provider(list(
  "iris_sample.csv" = "Sepal.Length,Species\n5.1,setosa\n4.9,setosa",
  "notes.md" = "# Virtual Catalog\nServed from memory."
))

provider_list(mem_prov, root = "Catalog")[, c("name", "type", "size")]
#>                            name     type size
#> iris_sample.csv iris_sample.csv CSV File 42 B
#> notes.md               notes.md  MD File 37 B
provider_preview(mem_prov, root = "Catalog", rel_path = "notes.md")$text
#> [1] "# Virtual Catalog\nServed from memory."
```

Pass your custom provider instance via
`explorer_server(..., provider = mem_prov)`:

``` r

picked <- explorer_server(
  id = "catalog",
  mode = "file",
  provider = mem_prov
)
```
