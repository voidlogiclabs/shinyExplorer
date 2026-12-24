# Shiny Server Module for `shinyExplorer`

Powers a Windows File Explorer-style modal dialog for browsing
server-side files and directories, supporting custom themes, pluggable
UI/server slots, custom columns, and behavior hooks.

## Usage

``` r
explorer_server(
  id,
  roots = c(Home = fs::path_home()),
  mode = c("file", "files", "dir", "save"),
  title = NULL,
  filetypes = NULL,
  default_root = NULL,
  default_path = "",
  default_filename = "",
  view = c("details", "grid"),
  show_preview = TRUE,
  show_hidden = FALSE,
  allow_mkdir = FALSE,
  theme = explorer_theme(),
  slots = explorer_slots(),
  provider = NULL,
  columns = explorer_columns(),
  icon_fn = default_icon_fn,
  filter_fn = default_filter_fn,
  validate_fn = default_validate_fn
)
```

## Arguments

- id:

  Module ID matching `explorer_button(id, ...)` or `explorer_ui(id)`.

- roots:

  Named character vector of allowed root directories (ignored if
  `provider` is supplied).

- mode:

  Selection mode: `"file"`, `"files"`, `"dir"`, or `"save"`.

- title:

  Modal window title.

- filetypes:

  Optional extension filter: `NULL` (all), character vector (e.g.
  `c("csv", "tsv")`), or a named list of extension vectors.

- default_root:

  Optional root name to open initially (defaults to first root).

- default_path:

  Optional relative path inside `default_root`.

- default_filename:

  Optional initial filename for `"save"` mode.

- view:

  Initial layout: `"details"` or `"grid"`.

- show_preview:

  Logical; whether the right-hand preview pane is open initially.

- show_hidden:

  Logical; show dotfiles when using the default local provider.

- allow_mkdir:

  Logical; enable the "New folder" button.

- theme:

  An
  [`explorer_theme()`](https://voidlogiclabs.github.io/shinyExplorer/reference/explorer_theme.md)
  object.

- slots:

  An
  [`explorer_slots()`](https://voidlogiclabs.github.io/shinyExplorer/reference/explorer_slots.md)
  object for pluggable toolbar, sidebar, preview, or footer components.

- provider:

  Optional custom `xpl_provider` object (defaults to
  `local_provider(roots, show_hidden, allow_mkdir)`).

- columns:

  List of
  [`explorer_column()`](https://voidlogiclabs.github.io/shinyExplorer/reference/explorer_column.md)
  objects for Details view.

- icon_fn:

  Function `function(item)` returning an icon key or HTML/SVG.

- filter_fn:

  Function `function(items, query, ext_filter)` filtering rows.

- validate_fn:

  Function `function(selection, mode, save_name)` validating
  confirmation.

## Value

A [`shiny::reactive()`](https://rdrr.io/pkg/shiny/man/reactive.html)
expression returning `NULL` until the user confirms, then a list with
`paths`, `rel_paths`, `root`, `names`, `mode`, `is_dir`, and (in
`"save"` mode) `exists`. Has `open` and `close` attributes for
programmatic control via
[`open_explorer()`](https://voidlogiclabs.github.io/shinyExplorer/reference/open_explorer.md)
and
[`close_explorer()`](https://voidlogiclabs.github.io/shinyExplorer/reference/open_explorer.md).

## Examples

``` r
if (interactive()) {
  ui <- shiny::fluidPage(
    explorer_button("picker", "Open File..."),
    shiny::verbatimTextOutput("picked")
  )
  server <- function(input, output, session) {
    res <- explorer_server("picker", roots = c(Data = tempdir()))
    output$picked <- shiny::renderPrint(res())
  }
  shiny::shinyApp(ui, server)
}
```
