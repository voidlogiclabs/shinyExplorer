#' Shiny Server Module for `shinyExplorer`
#'
#' Powers a Windows File Explorer-style modal dialog for browsing server-side
#' files and directories, supporting custom themes, pluggable UI/server slots,
#' custom columns, and behavior hooks.
#'
#' @param id Module ID matching \code{explorer_button(id, ...)} or
#'   \code{explorer_ui(id)}.
#' @param roots Named character vector of allowed root directories (ignored if
#'   \code{provider} is supplied).
#' @param mode Selection mode: \code{"file"}, \code{"files"}, \code{"dir"}, or
#'   \code{"save"}.
#' @param title Modal window title.
#' @param filetypes Optional extension filter: \code{NULL} (all), character vector
#'   (e.g. \code{c("csv", "tsv")}), or a named list of extension vectors.
#' @param default_root Optional root name to open initially (defaults to first root).
#' @param default_path Optional relative path inside \code{default_root}.
#' @param default_filename Optional initial filename for \code{"save"} mode.
#' @param view Initial layout: \code{"details"} or \code{"grid"}.
#' @param show_preview Logical; whether the right-hand preview pane is open initially.
#' @param show_hidden Logical; show dotfiles when using the default local provider.
#' @param allow_mkdir Logical; enable the "New folder" button.
#' @param theme An \code{explorer_theme()} object.
#' @param slots An \code{explorer_slots()} object for pluggable toolbar, sidebar,
#'   preview, or footer components.
#' @param provider Optional custom \code{xpl_provider} object (defaults to
#'   \code{local_provider(roots, show_hidden, allow_mkdir)}).
#' @param columns List of \code{explorer_column()} objects for Details view.
#' @param icon_fn Function \code{function(item)} returning an icon key or HTML/SVG.
#' @param filter_fn Function \code{function(items, query, ext_filter)} filtering rows.
#' @param validate_fn Function \code{function(selection, mode, save_name)}
#'   validating confirmation.
#'
#' @return A \code{shiny::reactive()} expression returning \code{NULL} until the
#'   user confirms, then a list with \code{paths}, \code{rel_paths}, \code{root},
#'   \code{names}, \code{mode}, \code{is_dir}, and (in \code{"save"} mode)
#'   \code{exists}. Has \code{open} and \code{close} attributes for
#'   programmatic control via \code{open_explorer()} and \code{close_explorer()}.
#' @examples
#' if (interactive()) {
#'   ui <- shiny::fluidPage(
#'     explorer_button("picker", "Open File..."),
#'     shiny::verbatimTextOutput("picked")
#'   )
#'   server <- function(input, output, session) {
#'     res <- explorer_server("picker", roots = c(Data = tempdir()))
#'     output$picked <- shiny::renderPrint(res())
#'   }
#'   shiny::shinyApp(ui, server)
#' }
#' @export
explorer_server <- function(id,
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
                            validate_fn = default_validate_fn) {
  mode <- match.arg(mode)
  view <- match.arg(view)

  if (!inherits(theme, "xpl_theme")) {
    stop("`theme` must be created with `explorer_theme()`.", call. = FALSE)
  }
  if (!inherits(slots, "xpl_slots")) {
    stop("`slots` must be created with `explorer_slots()`.", call. = FALSE)
  }

  if (is.null(provider)) {
    provider <- local_provider(roots = roots, show_hidden = show_hidden, allow_mkdir = allow_mkdir)
  }
  if (is.null(title)) {
    title <- switch(
      mode,
      file = "Open File",
      files = "Open Files",
      dir = "Select Folder",
      save = "Save As"
    )
  }

  avail_roots <- provider_roots(provider)
  init_root <- if (!is.null(default_root) && default_root %in% names(avail_roots)) {
    default_root
  } else {
    names(avail_roots)[[1L]]
  }
  init_loc <- provider_resolve(provider, root = init_root, rel_path = default_path, must_exist = TRUE)
  if (inherits(provider, "xpl_local_provider") && !fs::dir_exists(init_loc$full_path)) {
    stop(sprintf("`default_path` must be a directory: '%s'", init_loc$rel_path), call. = FALSE)
  }
  filter_map <- normalize_filetypes(filetypes)

  controls <- new.env(parent = emptyenv())
  controls$open <- function() NULL
  controls$close <- function() NULL

  result_rx <- shiny::moduleServer(id, function(input, output, session) {
    ns <- session$ns
    modal_mounted <- shiny::reactiveVal(FALSE)

    state <- shiny::reactiveValues(
      is_open = FALSE,
      root = init_loc$root,
      rel_path = init_loc$rel_path,
      full_path = init_loc$full_path,
      search = "",
      ext_filter_name = names(filter_map)[[1L]],
      sort_col = "name",
      sort_dir = "asc",
      view_mode = view,
      preview_open = isTRUE(show_preview),
      selected_rels = character(0L),
      save_name = as.character(default_filename %||% ""),
      back_stack = list(),
      forward_stack = list(),
      expanded_trees = list(),
      refresh_nonce = 0L,
      list_error = "",
      validation_msg = "",
      confirmed = NULL
    )

    # Navigation helper shared by core UI and pluggable slots
    navigate_to <- function(root, rel_path = "", record_history = TRUE) {
      resolved <- tryCatch(
        provider_resolve(provider, root = root, rel_path = rel_path, must_exist = TRUE),
        error = function(e) {
          state$validation_msg <- conditionMessage(e)
          NULL
        }
      )
      if (is.null(resolved)) return(invisible(FALSE))
      if (inherits(provider, "xpl_local_provider") && !fs::dir_exists(resolved$full_path)) {
        state$validation_msg <- sprintf("Target is not a directory: '%s'", resolved$rel_path)
        return(invisible(FALSE))
      }

      if (isTRUE(record_history) &&
          (!identical(state$root, resolved$root) || !identical(state$rel_path, resolved$rel_path))) {
        hist_entry <- list(root = state$root, rel_path = state$rel_path)
        state$back_stack <- c(state$back_stack, list(hist_entry))
        state$forward_stack <- list()
      }

      state$root <- resolved$root
      state$rel_path <- resolved$rel_path
      state$full_path <- resolved$full_path
      state$selected_rels <- character(0L)
      state$list_error <- ""
      state$validation_msg <- ""
      invisible(TRUE)
    }

    ensure_modal_ui <- function() {
      if (!isTRUE(modal_mounted())) {
        modal_ui <- build_explorer_modal(
          ns = ns,
          title = title,
          mode = mode,
          theme = theme,
          slots = slots,
          columns = columns,
          filetypes = filetypes,
          allow_mkdir = isTRUE(provider$allow_mkdir),
          initial_view = state$view_mode,
          show_preview = state$preview_open
        )
        shiny::insertUI(selector = "body", where = "beforeEnd", ui = modal_ui, immediate = TRUE)
        modal_mounted(TRUE)
      }
    }

    open_modal <- function() {
      ensure_modal_ui()
      state$validation_msg <- ""
      state$is_open <- TRUE
      state$refresh_nonce <- state$refresh_nonce + 1L
      session$sendCustomMessage("xpl-open", list(id = ns("modal_root")))
    }

    close_modal <- function() {
      state$is_open <- FALSE
      session$sendCustomMessage("xpl-close", list(id = ns("modal_root")))
    }

    controls$open <- open_modal
    controls$close <- close_modal

    # Raw directory listing
    raw_items <- shiny::reactive({
      state$refresh_nonce
      tryCatch(
        {
          df <- provider_list(provider, root = state$root, rel_path = state$rel_path)
          state$list_error <- ""
          df
        },
        error = function(e) {
          msg <- conditionMessage(e)
          state$list_error <- msg
          state$validation_msg <- msg
          empty_entries_df()
        }
      )
    })

    # Filtered and sorted listing
    visible_items <- shiny::reactive({
      df <- raw_items()
      ext_vec <- filter_map[[state$ext_filter_name]] %||% "*"
      df <- filter_fn(df, query = state$search, ext_filter = ext_vec)
      sort_entries_df(df, col = state$sort_col, dir = state$sort_dir, columns = columns)
    })

    # Active selection rows
    selected_items <- shiny::reactive({
      df <- visible_items()
      rels <- state$selected_rels
      if (length(rels) == 0L || nrow(df) == 0L) {
        return(empty_entries_df())
      }
      df[df$rel_path %in% rels, , drop = FALSE]
    })

    # Pluggable slot server initialization
    slot_state <- list(
      root = shiny::reactive(state$root),
      rel_path = shiny::reactive(state$rel_path),
      full_path = shiny::reactive(state$full_path),
      selection = selected_items,
      active_item = shiny::reactive({
        sel <- selected_items()
        if (nrow(sel) >= 1L) sel[1L, , drop = FALSE] else NULL
      }),
      mode = mode,
      navigate = navigate_to,
      refresh = function() {
        state$refresh_nonce <- state$refresh_nonce + 1L
      }
    )

    for (slot_name in names(slots)) {
      sl <- slots[[slot_name]]
      if (!is.null(sl) && is.function(sl$server)) {
        sl$server(paste0("slot_", slot_name), slot_state)
      }
    }

    # Trigger button opens modal
    shiny::observeEvent(input$trigger, {
      open_modal()
    })

    # Navigation events
    shiny::observeEvent(input$xpl_nav, {
      req_nav <- input$xpl_nav
      if (!is.list(req_nav) || is.null(req_nav$root)) return()
      navigate_to(root = req_nav$root, rel_path = req_nav$rel_path %||% "", record_history = TRUE)
    })

    shiny::observeEvent(input$xpl_history, {
      req_hist <- input$xpl_history
      if (!is.list(req_hist)) return()
      act <- as_scalar_chr(req_hist$action, "")
      if (act == "back" && length(state$back_stack) > 0L) {
        n <- length(state$back_stack)
        target <- state$back_stack[[n]]
        state$back_stack <- state$back_stack[-n]
        state$forward_stack <- c(state$forward_stack, list(list(root = state$root, rel_path = state$rel_path)))
        navigate_to(target$root, target$rel_path, record_history = FALSE)
      } else if (act == "forward" && length(state$forward_stack) > 0L) {
        n <- length(state$forward_stack)
        target <- state$forward_stack[[n]]
        state$forward_stack <- state$forward_stack[-n]
        state$back_stack <- c(state$back_stack, list(list(root = state$root, rel_path = state$rel_path)))
        navigate_to(target$root, target$rel_path, record_history = FALSE)
      } else if (act == "up" && nzchar(state$rel_path)) {
        parent_rel <- dirname(state$rel_path)
        if (identical(parent_rel, ".")) parent_rel <- ""
        navigate_to(state$root, parent_rel, record_history = TRUE)
      } else if (act == "refresh") {
        state$refresh_nonce <- state$refresh_nonce + 1L
        state$validation_msg <- ""
      }
    })

    # Selection, search, filter, sort, view
    shiny::observeEvent(input$xpl_select, {
      rels <- as.character(unlist(input$xpl_select %||% character(0L)))
      rels <- rels[!is.na(rels)]
      if (mode %in% c("file", "dir", "save") && length(rels) > 1L) {
        rels <- rels[[1L]]
      }
      changed <- !identical(state$selected_rels, rels)
      state$selected_rels <- rels
      if (changed) {
        state$validation_msg <- ""
      }
      if (mode == "save" && length(rels) == 1L) {
        df <- visible_items()
        hit <- df[df$rel_path == rels[[1L]], , drop = FALSE]
        if (nrow(hit) == 1L && !isTRUE(hit$is_dir[[1L]])) {
          state$save_name <- hit$name[[1L]]
        }
      }
    }, ignoreNULL = FALSE)

    shiny::observeEvent(input$xpl_search, {
      state$search <- as_scalar_chr(input$xpl_search, "")
    })

    shiny::observeEvent(input$xpl_ext_filter, {
      nm <- as_scalar_chr(input$xpl_ext_filter, "")
      if (nm %in% names(filter_map)) {
        state$ext_filter_name <- nm
      }
    })

    shiny::observeEvent(input$xpl_clear_filters, {
      state$search <- ""
      state$ext_filter_name <- names(filter_map)[[1L]]
      state$validation_msg <- ""
    })

    shiny::observeEvent(input$xpl_sort, {
      req_sort <- input$xpl_sort
      if (!is.list(req_sort) || is.null(req_sort$col)) return()
      col <- as_scalar_chr(req_sort$col, "")
      if (!nzchar(col)) return()
      if (identical(state$sort_col, col)) {
        state$sort_dir <- if (identical(state$sort_dir, "asc")) "desc" else "asc"
      } else {
        state$sort_col <- col
        state$sort_dir <- "asc"
      }
    })

    shiny::observeEvent(input$xpl_view_mode, {
      vm <- as_scalar_chr(input$xpl_view_mode, "details")
      if (vm %in% c("details", "grid")) {
        state$view_mode <- vm
      }
    })

    shiny::observeEvent(input$xpl_preview_toggle, {
      state$preview_open <- !isTRUE(state$preview_open)
    })

    shiny::observeEvent(input$xpl_save_name, {
      state$save_name <- as_scalar_chr(input$xpl_save_name, "")
      state$validation_msg <- ""
    })

    shiny::observeEvent(input$xpl_tree_toggle, {
      req_tree <- input$xpl_tree_toggle
      if (!is.list(req_tree) || !is.character(req_tree$root) || length(req_tree$root) != 1L || is.na(req_tree$root)) return()
      tree_rel <- if (is.null(req_tree$rel_path)) "" else req_tree$rel_path
      if (!is.character(tree_rel) || length(tree_rel) != 1L || is.na(tree_rel)) return()
      key <- paste0(req_tree$root, "::", tree_rel)
      if (!is.null(state$expanded_trees[[key]])) {
        state$expanded_trees[[key]] <- NULL
      } else {
        children <- tryCatch(
          provider_tree(provider, root = req_tree$root, rel_path = tree_rel),
          error = function(e) empty_entries_df()
        )
        state$expanded_trees[[key]] <- children
      }
    })

    shiny::observeEvent(input$xpl_mkdir, {
      req_mk <- input$xpl_mkdir
      if (!is.list(req_mk)) return()
      folder_name <- as_scalar_chr(req_mk$name, "")
      res <- tryCatch(
        provider_mkdir(provider, root = state$root, rel_path = state$rel_path, name = folder_name),
        error = function(e) {
          state$validation_msg <- conditionMessage(e)
          NULL
        }
      )
      if (!is.null(res)) {
        state$validation_msg <- ""
        state$refresh_nonce <- state$refresh_nonce + 1L
        state$selected_rels <- res$rel_path
      }
    })

    shiny::observeEvent(input$xpl_cancel, {
      close_modal()
    })

    shiny::observeEvent(input$xpl_confirm, {
      sel <- selected_items()
      if (mode == "dir" && nrow(sel) == 0L && nzchar(state$list_error)) {
        state$validation_msg <- state$list_error
        return()
      }
      clean_save_name <- trimws(as_scalar_chr(state$save_name, ""))
      check <- validate_fn(sel, mode = mode, save_name = clean_save_name)
      if (!isTRUE(check$valid)) {
        state$validation_msg <- check$message %||% "Invalid selection."
        return()
      }

      confirmed_val <- tryCatch(
        build_confirmed_result(
          provider = provider,
          mode = mode,
          root = state$root,
          rel_path = state$rel_path,
          full_path = state$full_path,
          selection = sel,
          save_name = clean_save_name
        ),
        error = function(e) {
          state$validation_msg <- conditionMessage(e)
          NULL
        }
      )
      if (is.null(confirmed_val)) return()
      state$validation_msg <- ""
      state$confirmed <- confirmed_val
      close_modal()
    })

    # Push serialized state snapshot to JS whenever open state changes
    shiny::observe({
      if (!isTRUE(state$is_open)) return()

      df <- visible_items()
      items_payload <- serialize_items(df, columns = columns, icon_fn = icon_fn)
      preview_payload <- if (isTRUE(state$preview_open) && is.null(slots$preview)) {
        build_preview_payload(provider, state$root, state$selected_rels, state$rel_path)
      } else {
        NULL
      }

      payload <- list(
        id = ns("modal_root"),
        mode = mode,
        root = state$root,
        rel_path = state$rel_path,
        breadcrumbs = build_breadcrumbs(state$root, state$rel_path),
        can_back = length(state$back_stack) > 0L,
        can_forward = length(state$forward_stack) > 0L,
        can_up = nzchar(state$rel_path),
        view_mode = state$view_mode,
        preview_open = isTRUE(state$preview_open),
        sort_col = state$sort_col,
        sort_dir = state$sort_dir,
        columns = lapply(columns, function(c) list(id = c$id, label = c$label, width = c$width %||% "120px", align = c$align)),
        items = items_payload,
        selected_rels = as.list(state$selected_rels),
        save_name = state$save_name,
        filename_display = compute_filename_display(mode, selected_items(), state$rel_path, state$root, state$save_name),
        search = state$search,
        ext_filter_name = state$ext_filter_name,
        has_active_filter = nzchar(trimws(state$search %||% "")) || !identical(state$ext_filter_name, names(filter_map)[[1L]]),
        list_error = state$list_error,
        validation_msg = state$validation_msg,
        tree = build_tree_payload(avail_roots, state$expanded_trees),
        preview = preview_payload
      )
      session$sendCustomMessage("xpl-state", payload)
    })

    shiny::reactive({
      state$confirmed
    })
  })

  attr(result_rx, "open") <- function() controls$open()
  attr(result_rx, "close") <- function() controls$close()
  result_rx
}

# Internal server helpers ------------------------------------------------------

as_scalar_chr <- function(x, default = "") {
  if (is.null(x) || length(x) == 0L || is.list(x)) {
    return(default)
  }
  val <- as.character(x[[1L]])
  if (is.na(val)) default else val
}

sort_entries_df <- function(df, col = "name", dir = "asc", columns = explorer_columns()) {
  if (nrow(df) <= 1L) return(df)
  decreasing <- identical(dir, "desc")

  key <- switch(
    col,
    name = tolower(df$name),
    modified = ifelse(is.na(df$modified_ts), 0, df$modified_ts),
    type = tolower(df$type),
    size = ifelse(is.na(df$size_bytes), -1, df$size_bytes),
    {
      matched <- Filter(function(c) identical(c$id, col) && is.function(c$fn), columns)
      if (length(matched) > 0L) {
        fn <- matched[[1L]]$fn
        vapply(seq_len(nrow(df)), function(i) as.character(fn(df[i, , drop = FALSE])), character(1L))
      } else {
        tolower(df$name)
      }
    }
  )

  # Keep folders grouped ahead of files just like Windows File Explorer
  ord <- order(!df$is_dir, key, decreasing = c(FALSE, decreasing), method = "radix")
  df[ord, , drop = FALSE]
}

serialize_items <- function(df, columns, icon_fn) {
  if (nrow(df) == 0L) return(list())

  custom_cols <- Filter(function(c) !(c$id %in% c("name", "modified", "type", "size")), columns)

  lapply(seq_len(nrow(df)), function(i) {
    row_df <- df[i, , drop = FALSE]
    row_list <- as.list(row_df)
    cells <- list(
      name = row_df$name[[1L]],
      modified = row_df$modified[[1L]],
      type = row_df$type[[1L]],
      size = row_df$size[[1L]]
    )
    for (cc in custom_cols) {
      val <- if (is.function(cc$fn)) cc$fn(row_list) else ""
      cells[[cc$id]] <- as.character(val %||% "")
    }
    list(
      name = row_df$name[[1L]],
      root = row_df$root[[1L]],
      rel_path = row_df$rel_path[[1L]],
      is_dir = isTRUE(row_df$is_dir[[1L]]),
      ext = row_df$ext[[1L]],
      type = row_df$type[[1L]],
      size = row_df$size[[1L]],
      modified = row_df$modified[[1L]],
      icon = as.character(icon_fn(row_list) %||% "file"),
      cells = cells
    )
  })
}

build_breadcrumbs <- function(root, rel_path) {
  crumbs <- list(list(label = root, root = root, rel_path = ""))
  if (nzchar(rel_path)) {
    parts <- strsplit(rel_path, "/", fixed = TRUE)[[1L]]
    acc <- ""
    for (p in parts) {
      acc <- if (nzchar(acc)) paste0(acc, "/", p) else p
      crumbs <- c(crumbs, list(list(label = p, root = root, rel_path = acc)))
    }
  }
  crumbs
}

build_tree_payload <- function(avail_roots, expanded_trees) {
  lapply(names(avail_roots), function(rname) {
    build_tree_node(
      label = rname,
      root = rname,
      rel_path = "",
      expanded_trees = expanded_trees
    )
  })
}

build_tree_node <- function(label, root, rel_path, expanded_trees) {
  key <- paste0(root, "::", rel_path)
  children_df <- expanded_trees[[key]]
  is_expanded <- !is.null(children_df)
  children <- if (is_expanded && nrow(children_df) > 0L) {
    lapply(seq_len(nrow(children_df)), function(i) {
      build_tree_node(
        label = children_df$name[[i]],
        root = root,
        rel_path = children_df$rel_path[[i]],
        expanded_trees = expanded_trees
      )
    })
  } else {
    list()
  }

  list(
    label = label,
    root = root,
    rel_path = rel_path,
    expanded = is_expanded,
    children = children
  )
}

build_preview_payload <- function(provider, root, selected_rels, current_rel) {
  target_rel <- if (length(selected_rels) >= 1L) selected_rels[[1L]] else current_rel
  tryCatch(
    provider_preview(provider, root = root, rel_path = target_rel),
    error = function(e) NULL
  )
}

compute_filename_display <- function(mode, sel, current_rel, root, save_name) {
  if (mode == "save") {
    return(save_name)
  }
  if (nrow(sel) == 0L) {
    if (mode == "dir") {
      return(if (nzchar(current_rel)) basename(current_rel) else root)
    }
    return("")
  }
  if (nrow(sel) == 1L) {
    return(sel$name[[1L]])
  }
  paste(sprintf('"%s"', sel$name), collapse = " ")
}

build_confirmed_result <- function(provider, mode, root, rel_path, full_path, selection, save_name) {
  if (mode == "save") {
    target_rel <- if (nzchar(rel_path)) paste0(rel_path, "/", save_name) else save_name
    resolved <- provider_resolve(provider, root = root, rel_path = target_rel, must_exist = FALSE)
    return(list(
      paths = resolved$full_path,
      rel_paths = resolved$rel_path,
      root = root,
      names = save_name,
      mode = mode,
      is_dir = FALSE,
      exists = isTRUE(unname(fs::file_exists(resolved$full_path)))
    ))
  }

  if (mode == "dir" && nrow(selection) == 0L) {
    return(list(
      paths = full_path,
      rel_paths = rel_path,
      root = root,
      names = if (nzchar(rel_path)) basename(rel_path) else root,
      mode = mode,
      is_dir = TRUE
    ))
  }

  list(
    paths = selection$full_path,
    rel_paths = selection$rel_path,
    root = root,
    names = selection$name,
    mode = mode,
    is_dir = all(selection$is_dir)
  )
}
