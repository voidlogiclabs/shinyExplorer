test_that("explorer_dependency returns valid htmlDependency for shinyExplorer assets", {
  dep <- explorer_dependency()
  expect_s3_class(dep, "html_dependency")
  expect_equal(dep$name, "shinyExplorer")
  expect_equal(dep$version, as.character(utils::packageVersion("shinyExplorer")))
  expect_true(nzchar(dep$src$file))
  expect_true(dir.exists(dep$src$file))
  expect_equal(dep$stylesheet, "css/explorer.css")
  expect_equal(dep$script, "js/explorer.js")
  expect_true(file.exists(file.path(dep$src$file, "css", "explorer.css")))
  expect_true(file.exists(file.path(dep$src$file, "js", "explorer.js")))
})

test_that("explorer_button builds namespaced actionButton with shinyExplorer dependency", {
  btn_default <- explorer_button("picker")
  expect_s3_class(btn_default, "shiny.tag")

  rendered_default <- htmltools::renderTags(btn_default)
  expect_match(rendered_default$html, 'id="picker-trigger"', fixed = TRUE)
  expect_match(rendered_default$html, "xpl-trigger-btn", fixed = TRUE)
  expect_match(rendered_default$html, "Browse...", fixed = TRUE)

  deps <- htmltools::htmlDependencies(btn_default)
  expect_true(any(vapply(deps, function(d) identical(d$name, "shinyExplorer"), logical(1L))))

  btn_custom <- explorer_button(
    id = "pick_csv",
    label = "Select CSV",
    icon = shiny::icon("folder-open"),
    class = "btn-primary extra-cls",
    `data-qa` = "csv-btn"
  )
  rendered_custom <- htmltools::renderTags(btn_custom)
  expect_match(rendered_custom$html, 'id="pick_csv-trigger"', fixed = TRUE)
  expect_match(rendered_custom$html, "Select CSV", fixed = TRUE)
  expect_match(rendered_custom$html, "xpl-trigger-btn btn-primary extra-cls", fixed = TRUE)
  expect_match(rendered_custom$html, 'data-qa="csv-btn"', fixed = TRUE)
})

test_that("explorer_ui mounts hidden placeholder span with shinyExplorer dependency", {
  ui <- explorer_ui("modal_a")
  expect_s3_class(ui, "shiny.tag")

  rendered <- htmltools::renderTags(ui)
  expect_match(rendered$html, "<span", fixed = TRUE)
  expect_match(rendered$html, 'id="modal_a-xpl_mount"', fixed = TRUE)
  expect_match(rendered$html, 'class="xpl-mount"', fixed = TRUE)
  expect_match(rendered$html, "display:none;", fixed = TRUE)

  deps <- htmltools::htmlDependencies(ui)
  expect_true(any(vapply(deps, function(d) identical(d$name, "shinyExplorer"), logical(1L))))
})

test_that("open_explorer and close_explorer validate inputs and invoke callbacks", {
  expect_error(open_explorer(NULL), "must be the return value of `explorer_server\\(\\)`")
  expect_error(open_explorer(list()), "must be the return value of `explorer_server\\(\\)`")
  expect_error(close_explorer(NULL), "must be the return value of `explorer_server\\(\\)`")
  expect_error(close_explorer("not_an_explorer"), "must be the return value of `explorer_server\\(\\)`")

  calls <- character(0L)
  mock_explorer <- structure(
    list(),
    open = function() calls <<- c(calls, "open"),
    close = function() calls <<- c(calls, "close")
  )

  ret_open <- withVisible(open_explorer(mock_explorer))
  expect_false(ret_open$visible)
  expect_identical(ret_open$value, mock_explorer)

  ret_close <- withVisible(close_explorer(mock_explorer))
  expect_false(ret_close$visible)
  expect_identical(ret_close$value, mock_explorer)

  expect_equal(calls, c("open", "close"))
})

test_that("normalize_filetypes handles NULL, character vectors, named lists, and invalid inputs", {
  expect_equal(
    shinyExplorer:::normalize_filetypes(NULL),
    list("All files (*.*)" = "*")
  )
  expect_equal(
    shinyExplorer:::normalize_filetypes(character(0L)),
    list("All files (*.*)" = "*")
  )

  from_vec <- shinyExplorer:::normalize_filetypes(c(".CSV", "txt"))
  expect_equal(
    from_vec,
    list(
      "Allowed (*.csv, *.txt)" = c("csv", "txt"),
      "All files (*.*)" = "*"
    )
  )

  named_list <- list("Data Files" = c("csv", "tsv"), "All" = "*")
  expect_identical(shinyExplorer:::normalize_filetypes(named_list), named_list)

  expect_error(
    shinyExplorer:::normalize_filetypes(list("csv")),
    "Named list required"
  )
  expect_error(
    shinyExplorer:::normalize_filetypes(list(Data = "csv", "tsv")),
    "Named list required"
  )
  expect_error(
    shinyExplorer:::normalize_filetypes(42),
    "`filetypes` must be NULL, a character vector of extensions, or a named list"
  )
})

test_that("xpl_svg returns SVG markup for known icons and empty string for unknown", {
  known <- c(
    "explorer", "back", "forward", "up", "refresh", "search",
    "view_details", "view_grid", "preview_pane", "new_folder",
    "maximize", "close"
  )
  for (nm in known) {
    svg <- shinyExplorer:::xpl_svg(nm)
    expect_type(svg, "character")
    expect_match(svg, "^<svg ")
  }
  expect_equal(shinyExplorer:::xpl_svg("unknown_icon_name"), "")
})

test_that("build_explorer_modal renders modes, toggles, themes, and custom slots", {
  ns <- shiny::NS("exp1")

  modal_file <- shinyExplorer:::build_explorer_modal(
    ns = ns,
    title = "Choose File",
    mode = "file",
    theme = explorer_theme("windows"),
    slots = explorer_slots(),
    columns = explorer_columns(),
    filetypes = c("R", "md"),
    allow_mkdir = TRUE,
    initial_view = "details",
    show_preview = TRUE
  )

  deps <- htmltools::htmlDependencies(modal_file)
  expect_true(any(vapply(deps, function(d) identical(d$name, "shinyExplorer"), logical(1L))))

  html_file <- htmltools::renderTags(modal_file)$html
  expect_match(html_file, 'id="exp1-modal_root"', fixed = TRUE)
  expect_match(html_file, 'data-xpl-mode="file"', fixed = TRUE)
  expect_match(html_file, 'data-xpl-view="details"', fixed = TRUE)
  expect_match(html_file, 'data-xpl-preview="open"', fixed = TRUE)
  expect_match(html_file, 'role="dialog"', fixed = TRUE)
  expect_match(html_file, 'aria-modal="true"', fixed = TRUE)
  expect_match(html_file, 'aria-label="Choose File"', fixed = TRUE)
  expect_match(html_file, "File name:", fixed = TRUE)
  expect_match(html_file, ">Open</button>", fixed = TRUE)
  expect_match(html_file, 'data-xpl-action="mkdir"', fixed = TRUE)
  expect_match(html_file, 'data-xpl-allow-mkdir="1"', fixed = TRUE)
  expect_match(html_file, 'data-xpl-resizer="sidebar"', fixed = TRUE)
  expect_match(html_file, 'data-xpl-resizer="preview"', fixed = TRUE)
  expect_match(html_file, 'role="separator"', fixed = TRUE)
  expect_match(html_file, "Select a file or folder to preview details", fixed = TRUE)
  expect_match(html_file, "Allowed (*.r, *.md)", fixed = TRUE)
  expect_match(html_file, 'id="exp1-xpl_filename_input"[^>]*readonly', perl = TRUE)

  modal_dir <- shinyExplorer:::build_explorer_modal(
    ns = ns,
    title = "Pick Folder",
    mode = "dir",
    theme = explorer_theme("minimal"),
    slots = explorer_slots(),
    columns = explorer_columns(),
    filetypes = NULL,
    allow_mkdir = FALSE,
    initial_view = "grid",
    show_preview = FALSE
  )
  html_dir <- htmltools::renderTags(modal_dir)$html
  expect_match(html_dir, 'data-xpl-mode="dir"', fixed = TRUE)
  expect_match(html_dir, 'data-xpl-view="grid"', fixed = TRUE)
  expect_match(html_dir, 'data-xpl-preview="closed"', fixed = TRUE)
  expect_match(html_dir, "Folder:", fixed = TRUE)
  expect_match(html_dir, ">Select Folder</button>", fixed = TRUE)
  expect_match(html_dir, 'data-xpl-allow-mkdir="0"', fixed = TRUE)
  expect_false(grepl('data-xpl-action="mkdir"', html_dir, fixed = TRUE))

  custom_slots <- explorer_slots(
    toolbar = shiny::tags$span("Custom Toolbar"),
    sidebar = shiny::tags$div("Custom Sidebar"),
    preview = explorer_slot(
      ui = function(id) shiny::tags$div(id = id, "Slot Preview"),
      server = NULL
    ),
    footer = shiny::tags$span("Custom Footer")
  )
  modal_save <- shinyExplorer:::build_explorer_modal(
    ns = ns,
    title = "Save Report",
    mode = "save",
    theme = explorer_theme("windows_dark", custom_css = ".xpl-modal { opacity: 0.99; }"),
    slots = custom_slots,
    columns = explorer_columns(),
    filetypes = list("CSV" = "csv"),
    allow_mkdir = TRUE,
    initial_view = "details",
    show_preview = TRUE
  )
  html_save <- htmltools::renderTags(modal_save)$html
  expect_match(html_save, 'data-xpl-mode="save"', fixed = TRUE)
  expect_match(html_save, 'data-xpl-preset="windows_dark"', fixed = TRUE)
  expect_match(html_save, ">Save</button>", fixed = TRUE)
  expect_match(html_save, 'placeholder="Enter file name..."', fixed = TRUE)
  expect_false(grepl('id="exp1-xpl_filename_input"[^>]*readonly', html_save, perl = TRUE))
  expect_match(html_save, "xpl-slot-toolbar", fixed = TRUE)
  expect_match(html_save, "Custom Toolbar", fixed = TRUE)
  expect_match(html_save, "xpl-slot-sidebar", fixed = TRUE)
  expect_match(html_save, "Custom Sidebar", fixed = TRUE)
  expect_match(html_save, "xpl-preview-custom", fixed = TRUE)
  expect_match(html_save, 'id="exp1-slot_preview"', fixed = TRUE)
  expect_match(html_save, "xpl-slot-footer", fixed = TRUE)
  expect_match(html_save, "Custom Footer", fixed = TRUE)
  expect_match(html_save, "opacity: 0.99;", fixed = TRUE)
})

test_that("explorer.js includes XSS and data URI escaping guards", {
  js_path <- system.file("www", "js", "explorer.js", package = "shinyExplorer")
  if (!nzchar(js_path) && file.exists("inst/www/js/explorer.js")) {
    js_path <- "inst/www/js/explorer.js"
  }
  js_txt <- paste(readLines(js_path, warn = FALSE), collapse = "\n")
  expect_match(js_txt, "&#39;", fixed = TRUE)
  expect_match(js_txt, "escapeHtml(gridTemplate)", fixed = TRUE)
  expect_match(js_txt, "^data:image\\/(png|jpeg|gif|webp|svg\\+xml);base64,", fixed = TRUE)
})

test_that("icon-only modal controls carry aria-label and demo app guards optional bslib", {
  modal_html <- htmltools::renderTags(
    shinyExplorer:::build_explorer_modal(
      ns = shiny::NS("a11y"),
      title = "A11y Check",
      mode = "file",
      theme = explorer_theme("windows"),
      slots = explorer_slots(),
      columns = explorer_columns(),
      filetypes = NULL,
      allow_mkdir = FALSE
    )
  )$html

  for (lbl in c("Details view", "Grid view", "Toggle preview pane", "Back", "Forward", "Up", "Refresh")) {
    expect_match(modal_html, paste0('aria-label="', lbl, '"'), fixed = TRUE)
  }

  demo_path <- system.file("examples", "app.R", package = "shinyExplorer")
  if (!nzchar(demo_path) && file.exists("inst/examples/app.R")) {
    demo_path <- "inst/examples/app.R"
  }
  expect_true(file.exists(demo_path))
  demo_src <- paste(readLines(demo_path, warn = FALSE), collapse = "\n")
  expect_no_error(parse(text = demo_src))
  expect_false(grepl("library\\(bslib\\)", demo_src))
  expect_match(demo_src, 'requireNamespace("bslib", quietly = TRUE)', fixed = TRUE)
})
