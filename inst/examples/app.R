library(shiny)
library(shinyExplorer)

has_bslib <- requireNamespace("bslib", quietly = TRUE)

create_demo_workspace <- function() {
  root <- tempfile("shinyExplorer_demo_")
  dir.create(file.path(root, "data"), recursive = TRUE)
  dir.create(file.path(root, "scripts"), recursive = TRUE)
  dir.create(file.path(root, "notes"), recursive = TRUE)
  dir.create(file.path(root, "empty"), recursive = TRUE)

  writeLines(
    c(
      "region,quarter,revenue",
      "North,Q1,12500",
      "South,Q1,9800",
      "East,Q2,14300",
      "West,Q2,11200"
    ),
    file.path(root, "data", "sales.csv")
  )
  writeLines(
    c(
      "region\tunits",
      "North\t42",
      "South\t35"
    ),
    file.path(root, "data", "units.tsv")
  )
  writeLines(
    c(
      "# Sample analysis script",
      "sales <- read.csv('data/sales.csv')",
      "aggregate(revenue ~ region, data = sales, sum)"
    ),
    file.path(root, "scripts", "analysis.R")
  )
  writeLines(
    c(
      "# shinyExplorer Demo Workspace",
      "",
      "This temporary workspace is created fresh for each demo session",
      "so you can safely test browsing, previews, and folder creation."
    ),
    file.path(root, "notes", "README.md")
  )
  root
}

demo_card <- function(header_text, ...) {
  if (isTRUE(has_bslib)) {
    bslib::card(
      bslib::card_header(header_text),
      bslib::card_body(...)
    )
  } else {
    tags$div(
      style = paste(
        "border: 1px solid #d0d7de; border-radius: 8px;",
        "padding: 12px; background: #ffffff; height: 100%;"
      ),
      tags$h4(style = "margin-top: 0;", header_text),
      ...
    )
  }
}

demo_page <- function(...) {
  if (isTRUE(has_bslib)) {
    bslib::page_fluid(
      theme = bslib::bs_theme(version = 5, bootswatch = "flatly"),
      ...
    )
  } else {
    fluidPage(...)
  }
}

ui <- demo_page(
  tags$div(
    class = "container py-4",
    tags$h2("shinyExplorer Interactive Demo"),
    tags$p(
      class = "text-muted",
      paste(
        "Desktop file explorer-style modal with custom themes, CSS variables,",
        "and pluggable UI/server slots. Browsing runs inside an isolated",
        "temporary workspace."
      )
    ),
    tags$div(
      class = "row g-3 mt-2",
      tags$div(
        class = "col-md-4",
        demo_card(
          "1. Standard File Picker (Windows Light + Custom Column)",
          explorer_button("pick_file", "Open File...", icon = icon("folder-open"), class = "btn-primary"),
          tags$hr(),
          verbatimTextOutput("out_file")
        )
      ),
      tags$div(
        class = "col-md-4",
        demo_card(
          "2. Dark Theme + Pluggable Preview & Sidebar",
          explorer_button("pick_dark", "Browse (Dark + Plugins)", icon = icon("moon"), class = "btn-dark"),
          tags$hr(),
          verbatimTextOutput("out_dark")
        )
      ),
      tags$div(
        class = "col-md-4",
        demo_card(
          "3. Save As + Custom CSS Accent",
          explorer_button("pick_save", "Save As...", icon = icon("save"), class = "btn-outline-primary"),
          tags$hr(),
          verbatimTextOutput("out_save")
        )
      )
    )
  )
)

server <- function(input, output, session) {
  workspace_dir <- create_demo_workspace()
  session$onSessionEnded(function() {
    unlink(workspace_dir, recursive = TRUE, force = TRUE)
  })
  demo_roots <- c(Workspace = workspace_dir)

  # 1. File picker with extra computed "Extension" column
  res_file <- explorer_server(
    id = "pick_file",
    roots = demo_roots,
    mode = "file",
    allow_mkdir = TRUE,
    columns = explorer_columns(
      explorer_column("ext_col", "Ext", width = "70px", align = "center", fn = function(item) {
        if (isTRUE(item$is_dir)) "-" else toupper(item$ext)
      })
    )
  )

  # 2. Dark theme with pluggable sidebar jump button + reactive preview slot
  custom_slots <- explorer_slots(
    sidebar = explorer_slot(
      ui = function(id) {
        ns <- NS(id)
        tagList(
          tags$div(class = "xpl-sidebar-section-label", "Pinned Plugin"),
          actionButton(ns("jump_scripts"), "Jump to scripts/", class = "btn btn-sm btn-outline-info w-100")
        )
      },
      server = function(id, state) {
        moduleServer(id, function(input, output, session) {
          observeEvent(input$jump_scripts, {
            state$navigate("Workspace", "scripts")
          })
        })
      }
    ),
    preview = explorer_slot(
      ui = function(id) {
        ns <- NS(id)
        uiOutput(ns("custom_preview"))
      },
      server = function(id, state) {
        moduleServer(id, function(input, output, session) {
          output$custom_preview <- renderUI({
            item <- state$active_item()
            if (is.null(item)) {
              return(tags$div(class = "xpl-preview-empty", "Custom Plugin: select an item"))
            }
            tagList(
              tags$h6(item$name[[1L]]),
              tags$p(class = "text-muted mb-1", paste("Root:", state$root())),
              tags$p(class = "text-muted mb-1", paste("Path:", item$rel_path[[1L]])),
              tags$span(class = "badge bg-info text-dark", if (item$is_dir[[1L]]) "Folder" else item$type[[1L]])
            )
          })
        })
      }
    )
  )

  res_dark <- explorer_server(
    id = "pick_dark",
    roots = demo_roots,
    mode = "files",
    view = "grid",
    theme = explorer_theme(preset = "windows_dark"),
    slots = custom_slots
  )

  # 3. Save As mode with custom CSS token overrides
  res_save <- explorer_server(
    id = "pick_save",
    roots = demo_roots,
    mode = "save",
    default_filename = "report.csv",
    filetypes = list("CSV files" = "csv", "R scripts" = "r", "All files" = "*"),
    theme = explorer_theme(
      preset = "minimal",
      accent = "#7c3aed",
      tokens = list(radius = "14px"),
      custom_css = ".xpl-titlebar { border-bottom-width: 2px; }"
    )
  )

  output$out_file <- renderPrint(res_file())
  output$out_dark <- renderPrint(res_dark())
  output$out_save <- renderPrint(res_save())
}

shinyApp(ui, server)
