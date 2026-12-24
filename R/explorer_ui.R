#' HTML Dependency for `shinyExplorer`
#'
#' Returns the \code{htmltools::htmlDependency()} bundling the Explorer
#' stylesheet and JavaScript controller.
#'
#' @return An \code{htmlDependency} object.
#' @examples
#' dep <- explorer_dependency()
#' dep$name
#' @export
explorer_dependency <- function() {
  pkg_www <- system.file("www", package = "shinyExplorer")
  if (!nzchar(pkg_www) && dir.exists("inst/www")) {
    pkg_www <- normalizePath("inst/www", winslash = "/", mustWork = FALSE)
  }
  htmltools::htmlDependency(
    name = "shinyExplorer",
    version = as.character(utils::packageVersion("shinyExplorer")),
    src = c(file = pkg_www),
    stylesheet = "css/explorer.css",
    script = "js/explorer.js"
  )
}

#' Explorer Trigger Button
#'
#' Creates a button bound to an \code{explorer_server(id, ...)} instance so
#' clicking it opens the Explorer modal automatically.
#'
#' @param id Module ID matching \code{explorer_server(id, ...)}.
#' @param label Button label.
#' @param icon Optional \code{shiny::icon()} or HTML icon tag.
#' @param class Optional extra CSS class(es).
#' @param ... Additional attributes passed to \code{shiny::actionButton()}.
#'
#' @return A Shiny UI tag with the \code{shinyExplorer} dependency attached.
#' @examples
#' btn <- explorer_button("picker", label = "Open File...")
#' inherits(btn, "shiny.tag")
#' @export
explorer_button <- function(id, label = "Browse...", icon = NULL, class = NULL, ...) {
  ns <- shiny::NS(id)
  btn_class <- paste(c("xpl-trigger-btn", class), collapse = " ")
  btn <- shiny::actionButton(
    inputId = ns("trigger"),
    label = label,
    icon = icon,
    class = btn_class,
    ...
  )
  htmltools::attachDependencies(btn, explorer_dependency(), append = TRUE)
}

#' Explorer Asset Placeholder UI
#'
#' Attaches \code{shinyExplorer} frontend dependencies when launching the
#' modal programmatically via \code{open_explorer()} without an
#' \code{explorer_button()}.
#'
#' @param id Module ID matching \code{explorer_server(id, ...)}.
#'
#' @return An invisible span with the \code{shinyExplorer} dependency attached.
#' @examples
#' ui_mount <- explorer_ui("picker")
#' inherits(ui_mount, "shiny.tag")
#' @export
explorer_ui <- function(id) {
  ns <- shiny::NS(id)
  el <- htmltools::tags$span(
    id = ns("xpl_mount"),
    class = "xpl-mount",
    style = "display:none;"
  )
  htmltools::attachDependencies(el, explorer_dependency(), append = TRUE)
}

#' Programmatically Open or Close an Explorer Modal
#'
#' Triggers opening or closing an active Explorer modal from server logic
#' without requiring a click on \code{explorer_button()}.
#'
#' @param explorer The object returned by \code{explorer_server()}.
#'
#' @return Invisibly returns \code{explorer}.
#' @examples
#' if (interactive()) {
#'   ui <- shiny::fluidPage(
#'     explorer_ui("picker"),
#'     shiny::actionButton("launch", "Open"),
#'     shiny::actionButton("dismiss", "Close")
#'   )
#'   server <- function(input, output, session) {
#'     picked <- explorer_server("picker", roots = c(Data = tempdir()))
#'     shiny::observeEvent(input$launch, open_explorer(picked))
#'     shiny::observeEvent(input$dismiss, close_explorer(picked))
#'   }
#'   shiny::shinyApp(ui, server)
#' }
#' @export
open_explorer <- function(explorer) {
  fn <- attr(explorer, "open")
  if (!is.function(fn)) {
    stop("`explorer` must be the return value of `explorer_server()`.", call. = FALSE)
  }
  fn()
  invisible(explorer)
}

#' @rdname open_explorer
#' @export
close_explorer <- function(explorer) {
  fn <- attr(explorer, "close")
  if (!is.function(fn)) {
    stop("`explorer` must be the return value of `explorer_server()`.", call. = FALSE)
  }
  fn()
  invisible(explorer)
}

# Internal modal builder -------------------------------------------------------

build_explorer_modal <- function(ns,
                                 title,
                                 mode,
                                 theme,
                                 slots,
                                 columns,
                                 filetypes,
                                 allow_mkdir,
                                 initial_view = "details",
                                 show_preview = TRUE) {
  modal_id <- ns("modal_root")
  extra_classes <- paste(c("xpl-modal", theme$class), collapse = " ")
  inline_vars <- theme_inline_style(theme)

  filter_choices <- normalize_filetypes(filetypes)
  filter_options <- lapply(seq_along(filter_choices), function(i) {
    nm <- names(filter_choices)[[i]]
    htmltools::tags$option(value = nm, nm)
  })

  confirm_label <- switch(
    mode,
    dir = "Select Folder",
    save = "Save",
    "Open"
  )

  preview_body <- if (!is.null(slots$preview)) {
    htmltools::div(
      class = "xpl-preview-custom",
      render_slot_ui(slots$preview, ns("slot_preview"))
    )
  } else {
    htmltools::div(
      class = "xpl-preview-default",
      `data-xpl-role` = "preview-body",
      htmltools::div(
        class = "xpl-preview-empty",
        "Select a file or folder to preview details"
      )
    )
  }

  mkdir_btn <- if (isTRUE(allow_mkdir)) {
    htmltools::tags$button(
      type = "button",
      class = "xpl-icon-btn xpl-btn-text",
      `data-xpl-action` = "mkdir",
      title = "New folder",
      htmltools::HTML(xpl_svg("new_folder")),
      htmltools::tags$span("New folder")
    )
  } else {
    NULL
  }

  sidebar_custom <- if (!is.null(slots$sidebar)) {
    htmltools::div(
      class = "xpl-slot-sidebar",
      render_slot_ui(slots$sidebar, ns("slot_sidebar"))
    )
  } else {
    NULL
  }

  toolbar_custom <- if (!is.null(slots$toolbar)) {
    htmltools::div(
      class = "xpl-slot-toolbar",
      render_slot_ui(slots$toolbar, ns("slot_toolbar"))
    )
  } else {
    NULL
  }

  footer_custom <- if (!is.null(slots$footer)) {
    htmltools::div(
      class = "xpl-slot-footer",
      render_slot_ui(slots$footer, ns("slot_footer"))
    )
  } else {
    NULL
  }

  overlay <- htmltools::div(
    id = modal_id,
    class = "xpl-overlay",
    `data-xpl-ns` = ns(""),
    `data-xpl-mode` = mode,
    `data-xpl-view` = initial_view,
    `data-xpl-preview` = if (isTRUE(show_preview)) "open" else "closed",
    `data-xpl-allow-mkdir` = if (isTRUE(allow_mkdir)) "1" else "0",
    tabindex = "-1",
    role = "dialog",
    `aria-modal` = "true",
    `aria-label` = title,
    theme_custom_style_tag(theme, modal_id),
    htmltools::div(
      class = extra_classes,
      `data-xpl-preset` = theme$preset,
      style = inline_vars,

      # 1. Title Bar
      htmltools::div(
        class = "xpl-titlebar",
        htmltools::div(
          class = "xpl-title-left",
          htmltools::span(class = "xpl-app-icon", htmltools::HTML(xpl_svg("explorer"))),
          htmltools::span(class = "xpl-title-text", title)
        ),
        htmltools::div(
          class = "xpl-title-actions",
          htmltools::tags$button(
            type = "button",
            class = "xpl-win-btn",
            `data-xpl-action` = "toggle_maximize",
            title = "Maximize / Restore",
            `aria-label` = "Maximize or restore window",
            htmltools::HTML(xpl_svg("maximize"))
          ),
          htmltools::tags$button(
            type = "button",
            class = "xpl-win-btn xpl-win-close",
            `data-xpl-action` = "cancel",
            title = "Close (Esc)",
            `aria-label` = "Close",
            htmltools::HTML(xpl_svg("close"))
          )
        )
      ),

      # 2. Command Toolbar
      htmltools::div(
        class = "xpl-toolbar",
        htmltools::div(
          class = "xpl-toolbar-left",
          mkdir_btn,
          toolbar_custom
        ),
        htmltools::div(
          class = "xpl-toolbar-right",
          htmltools::div(
            class = "xpl-view-switch",
            role = "group",
            `aria-label` = "View layout",
            htmltools::tags$button(
              type = "button",
              class = paste("xpl-icon-btn", if (initial_view == "details") "is-active" else ""),
              `data-xpl-action` = "view_details",
              title = "Details view",
              `aria-label` = "Details view",
              htmltools::HTML(xpl_svg("view_details"))
            ),
            htmltools::tags$button(
              type = "button",
              class = paste("xpl-icon-btn", if (initial_view == "grid") "is-active" else ""),
              `data-xpl-action` = "view_grid",
              title = "Grid view",
              `aria-label` = "Grid view",
              htmltools::HTML(xpl_svg("view_grid"))
            )
          ),
          htmltools::tags$button(
            type = "button",
            class = paste("xpl-icon-btn xpl-btn-text", if (isTRUE(show_preview)) "is-active" else ""),
            `data-xpl-action` = "toggle_preview",
            title = "Toggle preview pane",
            `aria-label` = "Toggle preview pane",
            htmltools::HTML(xpl_svg("preview_pane")),
            htmltools::tags$span("Preview")
          )
        )
      ),

      # 3. Navigation & Address Bar + Search
      htmltools::div(
        class = "xpl-navstrip",
        htmltools::div(
          class = "xpl-nav-btns",
          htmltools::tags$button(
            type = "button",
            class = "xpl-icon-btn",
            `data-xpl-action` = "back",
            title = "Back (Alt+Left)",
            `aria-label` = "Back",
            disabled = NA,
            htmltools::HTML(xpl_svg("back"))
          ),
          htmltools::tags$button(
            type = "button",
            class = "xpl-icon-btn",
            `data-xpl-action` = "forward",
            title = "Forward (Alt+Right)",
            `aria-label` = "Forward",
            disabled = NA,
            htmltools::HTML(xpl_svg("forward"))
          ),
          htmltools::tags$button(
            type = "button",
            class = "xpl-icon-btn",
            `data-xpl-action` = "up",
            title = "Up (Alt+Up / Backspace)",
            `aria-label` = "Up",
            disabled = NA,
            htmltools::HTML(xpl_svg("up"))
          ),
          htmltools::tags$button(
            type = "button",
            class = "xpl-icon-btn",
            `data-xpl-action` = "refresh",
            title = "Refresh",
            `aria-label` = "Refresh",
            htmltools::HTML(xpl_svg("refresh"))
          )
        ),
        htmltools::div(
          class = "xpl-address-wrap",
          htmltools::div(class = "xpl-breadcrumbs", `data-xpl-role` = "breadcrumbs"),
          htmltools::tags$input(
            type = "text",
            class = "xpl-address-input",
            `data-xpl-role` = "address-input",
            placeholder = "Enter relative path...",
            `aria-label` = "Address path"
          )
        ),
        htmltools::div(
          class = "xpl-search-wrap",
          htmltools::span(class = "xpl-search-icon", htmltools::HTML(xpl_svg("search"))),
          htmltools::tags$input(
            type = "search",
            class = "xpl-search-input",
            `data-xpl-role` = "search-input",
            placeholder = "Search folder (Ctrl+F)",
            `aria-label` = "Search current folder"
          )
        )
      ),

      # 4. Three-Pane Explorer Body
      htmltools::div(
        class = "xpl-body",
        # Left Sidebar
        htmltools::div(
          class = "xpl-sidebar",
          htmltools::div(class = "xpl-sidebar-section-label", "Locations"),
          htmltools::div(class = "xpl-tree", `data-xpl-role` = "tree"),
          sidebar_custom
        ),
        htmltools::div(
          class = "xpl-resizer",
          `data-xpl-resizer` = "sidebar",
          role = "separator",
          `aria-orientation` = "vertical",
          `aria-label` = "Resize navigation sidebar",
          tabindex = "0"
        ),
        # Center File View
        htmltools::div(
          class = "xpl-main",
          `data-xpl-role` = "main-pane",
          htmltools::div(class = "xpl-details-header", `data-xpl-role` = "details-header"),
          htmltools::div(class = "xpl-items", `data-xpl-role` = "items", tabindex = "0"),
          htmltools::div(class = "xpl-empty-state", `data-xpl-role` = "empty-state", style = "display:none;", "This folder is empty.")
        ),
        htmltools::div(
          class = "xpl-resizer",
          `data-xpl-resizer` = "preview",
          role = "separator",
          `aria-orientation` = "vertical",
          `aria-label` = "Resize preview pane",
          tabindex = "0"
        ),
        # Right Preview Pane
        htmltools::div(
          class = "xpl-preview",
          `data-xpl-role` = "preview-pane",
          htmltools::div(class = "xpl-preview-header", "Preview"),
          preview_body
        )
      ),

      # 5. Explorer Footer Bar
      htmltools::div(
        class = "xpl-footer",
        htmltools::div(
          class = "xpl-footer-top",
          htmltools::div(
            class = "xpl-filename-group",
            htmltools::tags$label(
              class = "xpl-footer-label",
              `for` = ns("xpl_filename_input"),
              if (mode == "dir") "Folder:" else "File name:"
            ),
            htmltools::tags$input(
              id = ns("xpl_filename_input"),
              type = "text",
              class = "xpl-filename-input",
              `data-xpl-role` = "filename-input",
              readonly = if (mode == "save") NULL else NA,
              placeholder = if (mode == "save") "Enter file name..." else ""
            )
          ),
          htmltools::div(
            class = "xpl-filetype-group",
            htmltools::tags$select(
              class = "xpl-filetype-select",
              `data-xpl-role` = "filetype-select",
              `aria-label` = "File type filter",
              filter_options
            )
          )
        ),
        htmltools::div(
          class = "xpl-footer-bottom",
          htmltools::div(
            class = "xpl-status-area",
            htmltools::span(class = "xpl-status-text", `data-xpl-role` = "status-text", "0 items"),
            htmltools::span(class = "xpl-validation-msg", `data-xpl-role` = "validation-msg"),
            footer_custom
          ),
          htmltools::div(
            class = "xpl-action-btns",
            htmltools::tags$button(
              type = "button",
              class = "xpl-btn xpl-btn-primary",
              `data-xpl-action` = "confirm",
              confirm_label
            ),
            htmltools::tags$button(
              type = "button",
              class = "xpl-btn xpl-btn-secondary",
              `data-xpl-action` = "cancel",
              "Cancel"
            )
          )
        )
      )
    )
  )

  htmltools::attachDependencies(overlay, explorer_dependency(), append = TRUE)
}

normalize_filetypes <- function(filetypes) {
  if (is.null(filetypes) || length(filetypes) == 0L) {
    return(list("All files (*.*)" = "*"))
  }
  if (is.character(filetypes)) {
    clean <- tolower(sub("^\\.", "", filetypes))
    label <- paste0("Allowed (", paste0("*.", clean, collapse = ", "), ")")
    out <- list()
    out[[label]] <- clean
    out[["All files (*.*)"]] <- "*"
    return(out)
  }
  if (is.list(filetypes)) {
    nms <- names(filetypes)
    if (is.null(nms) || any(!nzchar(nms))) {
      stop("Named list required when passing `filetypes` as a list.", call. = FALSE)
    }
    return(filetypes)
  }
  stop("`filetypes` must be NULL, a character vector of extensions, or a named list.", call. = FALSE)
}

xpl_svg <- function(name) {
  svgs <- list(
    explorer = '<svg viewBox="0 0 20 20" fill="none" stroke="currentColor" stroke-width="1.6"><path d="M2.5 5.5A1.5 1.5 0 0 1 4 4h3.5l1.6 1.8H16A1.5 1.5 0 0 1 17.5 7.3v7.2A1.5 1.5 0 0 1 16 16H4a1.5 1.5 0 0 1-1.5-1.5V5.5Z"/></svg>',
    back = '<svg viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="M10.5 3.5 6 8l4.5 4.5"/><path d="M6.5 8H13"/></svg>',
    forward = '<svg viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="M5.5 3.5 10 8l-4.5 4.5"/><path d="M9.5 8H3"/></svg>',
    up = '<svg viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="M3.5 7.5 8 3l4.5 4.5"/><path d="M8 3.5V13"/></svg>',
    refresh = '<svg viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"><path d="M13.5 8a5.5 5.5 0 1 1-1.4-3.7"/><path d="M13.5 2.5v3h-3"/></svg>',
    search = '<svg viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round"><circle cx="7" cy="7" r="4.3"/><path d="m10.3 10.3 3.2 3.2"/></svg>',
    view_details = '<svg viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round"><path d="M2.5 4h11M2.5 8h11M2.5 12h11"/></svg>',
    view_grid = '<svg viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.4"><rect x="2.5" y="2.5" width="4.5" height="4.5" rx="1"/><rect x="9" y="2.5" width="4.5" height="4.5" rx="1"/><rect x="2.5" y="9" width="4.5" height="4.5" rx="1"/><rect x="9" y="9" width="4.5" height="4.5" rx="1"/></svg>',
    preview_pane = '<svg viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.4"><rect x="2" y="2.5" width="12" height="11" rx="1.5"/><path d="M9.5 2.5v11"/></svg>',
    new_folder = '<svg viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.4" stroke-linecap="round" stroke-linejoin="round"><path d="M2 4.5A1.2 1.2 0 0 1 3.2 3.3h3l1.3 1.3H12.8A1.2 1.2 0 0 1 14 5.8v5.9a1.2 1.2 0 0 1-1.2 1.2H3.2A1.2 1.2 0 0 1 2 11.7V4.5Z"/><path d="M8 7v3.5M6.25 8.75h3.5"/></svg>',
    maximize = '<svg viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.4"><rect x="3" y="3" width="10" height="10" rx="1.2"/></svg>',
    close = '<svg viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round"><path d="m4 4 8 8M12 4l-8 8"/></svg>'
  )
  svgs[[name]] %||% ""
}
