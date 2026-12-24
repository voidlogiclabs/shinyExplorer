# shinyExplorer <img src="man/figures/logo.png" align="right" height="139" alt="shinyExplorer logo" />

<!-- badges: start -->
[![R-CMD-check](https://github.com/voidlogiclabs/shinyExplorer/actions/workflows/R-CMD-check.yaml/badge.svg)](https://github.com/voidlogiclabs/shinyExplorer/actions/workflows/R-CMD-check.yaml)
[![test-coverage](https://github.com/voidlogiclabs/shinyExplorer/actions/workflows/test-coverage.yaml/badge.svg)](https://github.com/voidlogiclabs/shinyExplorer/actions/workflows/test-coverage.yaml)
<!-- badges: end -->

A modern, Windows File Explorer-inspired file and directory chooser modal for **R Shiny**, built with custom CSS variable theming, `bslib` integration, and pluggable UI/server slots.

![Modal anatomy, pluggable slots, and behavior hooks](man/figures/explorer-anatomy.svg)

## Features

- **Windows Explorer-style UX**: Three-pane modal with interactive drag/keyboard pane resizing, a collapsible folder tree (`Locations`), clickable breadcrumbs & editable address bar, Back / Forward / Up / Refresh navigation, live folder search, **Details** (sortable columns) and **Grid** views, collapsible Preview pane (with structured CSV/TSV table previews, directory counts, and clear empty/error states), and keyboard shortcuts (`ArrowUp`/`ArrowDown`, `Enter`, `Backspace`, `Alt+Left`/`Right`/`Up`, `Ctrl+F`, `Escape`).
- **Four Picker Modes**: Single file (`"file"`), multi-file (`"files"`), directory (`"dir"`), and Save As (`"save"`), plus optional inline folder creation (`allow_mkdir = TRUE`).
- **Three-Tier Theming**:
  - Built-in presets (`"windows"`, `"windows_dark"`, `"minimal"`, `"compact"`).
  - Automatic Bootstrap 5 / `bslib` CSS variable inheritance (`--bs-body-bg`, `--bs-primary`, `--bs-border-color`, etc.).
  - Scoped `--xpl-*` CSS tokens (`accent`, `tokens = list(...)`) and `custom_css` overrides via `explorer_theme()`.
- **Pluggable Architecture**:
  - **UI/Server Slots** (`explorer_slots()` + `explorer_slot()`): Plug custom HTML tags or full Shiny modules into `toolbar`, `sidebar`, `preview`, or `footer`.
  - **Behavior Hooks**: Customize `columns` (`explorer_columns()` / `explorer_column()`), `icon_fn`, `filter_fn`, and `validate_fn`.
- **Root-Jailed Security**: `local_provider()` normalizes paths with `fs`, blocking `..` traversal, drive-prefix escapes, and escaping symlinks outside configured `roots`.

## Installation

Install locally from the repository directory:

```r
# install.packages("devtools")
devtools::install()
```

Or from GitHub once pushed:

```r
devtools::install_github("voidlogiclabs/shinyExplorer")
```

## Quick Start

```r
library(shiny)
library(shinyExplorer)

ui <- fluidPage(
  titlePanel("shinyExplorer Quick Start"),
  explorer_button("picker", "Open File...", icon = icon("folder-open")),
  verbatimTextOutput("selected")
)

server <- function(input, output, session) {
  picked <- explorer_server(
    id = "picker",
    roots = c(Home = fs::path_home()),
    mode = "file",
    allow_mkdir = TRUE
  )

  output$selected <- renderPrint(picked())
}

shinyApp(ui, server)
```

## Custom Themes & Pluggable Slots

```r
theme <- explorer_theme(
  preset = "windows_dark",
  accent = "#4cc2ff",
  tokens = list(radius = "12px"),
  custom_css = ".xpl-titlebar { border-bottom-width: 2px; }"
)

slots <- explorer_slots(
  sidebar = explorer_slot(
    ui = function(id) {
      ns <- NS(id)
      actionButton(ns("jump_home"), "Jump to Home", class = "btn btn-sm btn-outline-info w-100")
    },
    server = function(id, state) {
      moduleServer(id, function(input, output, session) {
        observeEvent(input$jump_home, state$navigate("Home", ""))
      })
    }
  )
)
```

## Interactive Demo

Launch the bundled multi-example Shiny app (standard file picker with custom column, dark theme with pluggable sidebar/preview slots, and Save As mode):

```r
shinyExplorer::run_demo()
```

## Documentation & Community

- Full documentation & articles: <https://voidlogiclabs.github.io/shinyExplorer/>
- Contributing guide: [CONTRIBUTING.md](https://github.com/voidlogiclabs/shinyExplorer/blob/main/CONTRIBUTING.md)
- Code of Conduct: [CODE_OF_CONDUCT.md](https://github.com/voidlogiclabs/shinyExplorer/blob/main/CODE_OF_CONDUCT.md)
- Security policy: [SECURITY.md](https://github.com/voidlogiclabs/shinyExplorer/blob/main/SECURITY.md)

## License

MIT — see [LICENSE](LICENSE) and [LICENSE.md](https://github.com/voidlogiclabs/shinyExplorer/blob/main/LICENSE.md).
