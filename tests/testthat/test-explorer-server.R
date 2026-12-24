test_that("explorer_server navigates, filters, creates folders, and confirms selection", {
  tmp <- tempfile("xpl_srv_")
  dir.create(file.path(tmp, "sub"), recursive = TRUE)
  writeLines("x <- 1", file.path(tmp, "alpha.R"))
  writeLines("a,b\n1,2", file.path(tmp, "sub", "nested.csv"))
  on.exit(unlink(tmp, recursive = TRUE), add = TRUE)

  shiny::testServer(
    explorer_server,
    args = list(
      roots = c(Work = tmp),
      mode = "file",
      allow_mkdir = TRUE
    ),
    {
      expect_null(session$returned())

      # Navigate into sub/
      session$setInputs(xpl_nav = list(root = "Work", rel_path = "sub"))
      expect_equal(state$rel_path, "sub")
      expect_equal(visible_items()$name, "nested.csv")

      # History back & forward
      session$setInputs(xpl_history = list(action = "back", t = 1))
      expect_equal(state$rel_path, "")
      session$setInputs(xpl_history = list(action = "forward", t = 2))
      expect_equal(state$rel_path, "sub")

      # Confirm file selection inside sub/
      session$setInputs(xpl_select = "nested.csv") # note: rel_path is "sub/nested.csv"
      session$setInputs(xpl_confirm = 1)
      expect_match(state$validation_msg, "Select a file")

      session$setInputs(xpl_select = "sub/nested.csv")
      session$setInputs(xpl_confirm = 2)
      res <- session$returned()
      expect_type(res, "list")
      expect_equal(res$names, "nested.csv")
      expect_equal(res$rel_paths, "sub/nested.csv")
      expect_equal(res$mode, "file")

      # Create folder inside root
      session$setInputs(xpl_history = list(action = "up", t = 3))
      expect_equal(state$rel_path, "")
      session$setInputs(xpl_mkdir = list(name = "created_dir", t = 4))
      expect_true(dir.exists(file.path(tmp, "created_dir")))
    }
  )
})

test_that("explorer_server save mode resolves new filename safely", {
  tmp <- tempfile("xpl_save_")
  dir.create(tmp, recursive = TRUE)
  on.exit(unlink(tmp, recursive = TRUE), add = TRUE)

  shiny::testServer(
    explorer_server,
    args = list(
      roots = c(Work = tmp),
      mode = "save",
      default_filename = "output.csv"
    ),
    {
      session$setInputs(xpl_save_name = "bad:file.csv")
      session$setInputs(xpl_confirm = 1)
      expect_match(state$validation_msg, "invalid characters")
      expect_null(session$returned())

      session$setInputs(xpl_save_name = "clean_report.csv")
      session$setInputs(xpl_confirm = 2)
      res <- session$returned()
      expect_equal(res$names, "clean_report.csv")
      expect_equal(res$mode, "save")
      expect_false(res$exists)
      expect_null(names(res$exists))
      expect_length(res$exists, 1L)

      # Existing target reports exists = TRUE as an unnamed logical scalar
      writeLines("a,b\n1,2", file.path(tmp, "existing.csv"))
      session$setInputs(xpl_save_name = "existing.csv")
      session$setInputs(xpl_confirm = 3)
      res_exist <- session$returned()
      expect_true(res_exist$exists)
      expect_null(names(res_exist$exists))
      expect_length(res_exist$exists, 1L)
    }
  )
})

test_that("explorer_server clears filters and captures directory listing errors", {
  tmp <- tempfile("xpl_err_")
  dir.create(tmp, recursive = TRUE)
  writeLines("x <- 1", file.path(tmp, "keep.R"))
  on.exit(unlink(tmp, recursive = TRUE), add = TRUE)

  shiny::testServer(
    explorer_server,
    args = list(
      roots = c(Work = tmp),
      filetypes = list("All" = "*", "CSV" = "csv")
    ),
    {
      expect_equal(state$list_error, "")
      session$setInputs(xpl_search = "nomatch", xpl_ext_filter = "CSV")
      expect_equal(nrow(visible_items()), 0L)

      session$setInputs(xpl_clear_filters = 1)
      expect_equal(state$search, "")
      expect_equal(state$ext_filter_name, "All")
      expect_equal(visible_items()$name, "keep.R")

      session$setInputs(xpl_nav = list(root = "Work", rel_path = "missing_dir"))
      expect_match(state$validation_msg, "does not exist|not found|Path")
    }
  )
})

test_that("explorer_server safely handles malformed inputs, hidden paths, and save edge cases", {
  tmp <- tempfile("xpl_srv_sec_")
  dir.create(file.path(tmp, ".hidden_dir"), recursive = TRUE)
  writeLines("secret", file.path(tmp, ".hidden_dir", "note.txt"))
  writeLines("ok", file.path(tmp, "ok.csv"))
  on.exit(unlink(tmp, recursive = TRUE, force = TRUE), add = TRUE)

  # 1. Malformed WebSocket inputs and hidden navigation with show_hidden = FALSE
  shiny::testServer(
    explorer_server,
    args = list(
      roots = c(Work = tmp),
      mode = "file",
      show_hidden = FALSE,
      allow_mkdir = FALSE
    ),
    {
      session$setInputs(
        xpl_history = "invalid_scalar",
        xpl_mkdir = "invalid_scalar",
        xpl_sort = list(col = c("name", "size")),
        xpl_view_mode = c("grid", "details"),
        xpl_ext_filter = c("All", "CSV"),
        xpl_tree_toggle = list(root = c("Work", "Other"), rel_path = ""),
        xpl_search = c("a", "b")
      )
      expect_equal(state$rel_path, "")

      # Cannot navigate into hidden directory when show_hidden = FALSE
      session$setInputs(xpl_nav = list(root = "Work", rel_path = ".hidden_dir"))
      expect_equal(state$rel_path, "")
      expect_match(state$validation_msg, "hidden paths")

      # Multi-element rel_path triggers clean validation message instead of crash
      session$setInputs(xpl_nav = list(root = "Work", rel_path = c("a", "b")))
      expect_match(state$validation_msg, "single character string")

      # Forged mkdir when allow_mkdir = FALSE fails cleanly
      session$setInputs(xpl_mkdir = list(name = "newdir", t = 1))
      expect_match(state$validation_msg, "disabled")
      expect_false(dir.exists(file.path(tmp, "newdir")))
    }
  )

  # 2. Save mode trims whitespace, rejects reserved names, and guards custom validate_fn
  shiny::testServer(
    explorer_server,
    args = list(
      roots = c(Work = tmp),
      mode = "save",
      validate_fn = function(selection, mode, save_name = NULL) {
        # Intentionally permissive custom validator to test server-side provider guard
        list(valid = TRUE, message = "")
      }
    ),
    {
      session$setInputs(xpl_save_name = "../escape.csv")
      session$setInputs(xpl_confirm = 1)
      expect_null(session$returned())
      expect_match(state$validation_msg, "Path traversal")

      session$setInputs(xpl_save_name = "CON.csv")
      session$setInputs(xpl_confirm = 2)
      expect_null(session$returned())
      expect_match(state$validation_msg, "Invalid")

      session$setInputs(xpl_save_name = "  trimmed_out.csv  ")
      session$setInputs(xpl_confirm = 3)
      res <- session$returned()
      expect_equal(res$names, "trimmed_out.csv")
      expect_equal(res$rel_paths, "trimmed_out.csv")
    }
  )
})

test_that("explorer_server exercises open modal state sync, tree, sort, view, slots, files, and dir modes", {
  tmp1 <- tempfile("xpl_root1_")
  tmp2 <- tempfile("xpl_root2_")
  dir.create(tmp1, recursive = TRUE)
  dir.create(file.path(tmp2, "sub", "leaf"), recursive = TRUE)
  writeLines("x <- 1", file.path(tmp2, "alpha.R"))
  writeLines("a,b\n1,2", file.path(tmp2, "zeta.csv"))
  writeLines("nested", file.path(tmp2, "sub", "nested.txt"))
  on.exit({
    unlink(tmp1, recursive = TRUE, force = TRUE)
    unlink(tmp2, recursive = TRUE, force = TRUE)
  }, add = TRUE)

  expect_error(explorer_server("bad1", roots = c(A = tmp1), theme = list()), "explorer_theme")
  expect_error(explorer_server("bad2", roots = c(A = tmp1), slots = list()), "explorer_slots")

  captured_slot_state <- NULL
  test_slots <- explorer_slots(
    sidebar = explorer_slot(
      ui = function(id) shiny::tags$div(id = id, "Side"),
      server = function(id, st) {
        captured_slot_state <<- st
      }
    )
  )
  cols <- explorer_columns(
    explorer_column("ext_up", "Ext", fn = function(item) toupper(item$ext)),
    explorer_column("no_fn", "NoFn", fn = NULL)
  )

  # 1. Open modal, exercise snapshot observe(), tree expand/collapse, sorting, views, preview, and slot state in "files" mode
  shiny::testServer(
    explorer_server,
    args = list(
      roots = c(First = tmp1, Second = tmp2),
      default_root = "Second",
      mode = "files",
      columns = cols,
      slots = test_slots
    ),
    {
      expect_equal(state$root, "Second")
      session$setInputs(trigger = 1)
      expect_true(state$is_open)
      expect_true(modal_mounted())
      expect_false(is.null(captured_slot_state))
      expect_null(captured_slot_state$active_item())

      # Expand and collapse root tree node, plus navigate into sub/leaf for multi-segment breadcrumbs
      session$setInputs(xpl_tree_toggle = list(root = "Second", rel_path = ""))
      expect_true("Second::" %in% names(state$expanded_trees))
      session$flushReact()

      session$setInputs(xpl_tree_toggle = list(root = "Second", rel_path = ""))
      expect_false("Second::" %in% names(state$expanded_trees))

      # Sort across built-in, custom, and fallback columns + toggle desc
      for (col_id in c("modified", "type", "size", "ext_up", "no_fn", "unknown_col")) {
        session$setInputs(xpl_sort = list(col = col_id))
        expect_equal(state$sort_col, col_id)
        session$setInputs(xpl_sort = list(col = col_id))
        expect_equal(state$sort_dir, "desc")
      }

      # View mode, preview toggle, refresh, and multi-selection
      session$setInputs(xpl_view_mode = "grid")
      expect_equal(state$view_mode, "grid")
      session$setInputs(xpl_preview_toggle = 1)
      expect_false(state$preview_open)
      session$setInputs(xpl_preview_toggle = 2)
      expect_true(state$preview_open)
      session$setInputs(xpl_history = list(action = "refresh", t = 10))
      captured_slot_state$refresh()

      session$setInputs(xpl_select = c("alpha.R", "zeta.csv"))
      expect_equal(captured_slot_state$active_item()$name[[1L]], "zeta.csv")
      session$flushReact()

      session$setInputs(xpl_confirm = 1)
      res <- session$returned()
      expect_equal(res$mode, "files")
      expect_equal(res$names, c("zeta.csv", "alpha.R"))
      expect_false(state$is_open)

      # Re-open, navigate into nested subdir, then cancel
      session$setInputs(trigger = 2)
      session$setInputs(xpl_nav = list(root = "Second", rel_path = "sub/leaf"))
      session$flushReact()
      session$setInputs(xpl_cancel = 1)
      expect_false(state$is_open)
    }
  )

  # 2. Directory mode confirming current folder with empty selection
  shiny::testServer(
    explorer_server,
    args = list(
      roots = c(Second = tmp2),
      default_path = "sub",
      mode = "dir"
    ),
    {
      session$setInputs(trigger = 1)
      session$flushReact()
      session$setInputs(xpl_confirm = 1)
      res <- session$returned()
      expect_equal(res$mode, "dir")
      expect_equal(res$names, "sub")
      expect_true(res$is_dir)
    }
  )

  # 3. Failing provider_list() and provider_preview() are caught gracefully
  err_prov <- structure(list(allow_mkdir = FALSE), class = c("xpl_err_test_provider", "xpl_provider"))
  registerS3method("provider_roots", "xpl_err_test_provider", function(provider) c(Err = "/err"), envir = asNamespace("shinyExplorer"))
  registerS3method("provider_resolve", "xpl_err_test_provider", function(provider, root, rel_path = "", must_exist = TRUE) {
    list(root = root, root_path = "/err", rel_path = rel_path, full_path = "/err")
  }, envir = asNamespace("shinyExplorer"))
  registerS3method("provider_list", "xpl_err_test_provider", function(provider, root, rel_path = "", include_hidden = NULL) {
    stop("Simulated listing failure", call. = FALSE)
  }, envir = asNamespace("shinyExplorer"))
  registerS3method("provider_tree", "xpl_err_test_provider", function(provider, root, rel_path = "") {
    stop("Simulated tree failure", call. = FALSE)
  }, envir = asNamespace("shinyExplorer"))
  registerS3method("provider_preview", "xpl_err_test_provider", function(provider, root, rel_path = "", max_bytes = 24576L) {
    stop("Simulated preview failure", call. = FALSE)
  }, envir = asNamespace("shinyExplorer"))

  shiny::testServer(
    explorer_server,
    args = list(provider = err_prov, mode = "file"),
    {
      session$setInputs(trigger = 1)
      session$setInputs(xpl_tree_toggle = list(root = "Err", rel_path = ""))
      session$flushReact()
      expect_match(state$list_error, "Simulated listing failure")
      expect_equal(nrow(visible_items()), 0L)
    }
  )

  # 4. File paths cannot be navigated to as folders or confirmed in "dir" mode
  expect_error(
    explorer_server("bad_default", roots = c(Second = tmp2), default_path = "alpha.R"),
    "must be a directory"
  )

  shiny::testServer(
    explorer_server,
    args = list(roots = c(Second = tmp2), mode = "dir"),
    {
      session$setInputs(xpl_nav = list(root = "Second", rel_path = "alpha.R"))
      expect_equal(state$rel_path, "")
      expect_length(state$back_stack, 0L)
      expect_match(state$validation_msg, "not a directory")
    }
  )

  shiny::testServer(
    explorer_server,
    args = list(provider = err_prov, mode = "dir"),
    {
      session$setInputs(trigger = 1)
      session$flushReact()
      expect_match(state$list_error, "Simulated listing failure")
      session$setInputs(xpl_confirm = 1)
      expect_null(session$returned())
      expect_match(state$validation_msg, "Simulated listing failure")
    }
  )
})

test_that("multiple explorer_server instances stay isolated and support open/close helpers", {
  root_a <- tempfile("xpl_iso_a_")
  root_b <- tempfile("xpl_iso_b_")
  dir.create(root_a, recursive = TRUE)
  dir.create(file.path(root_b, "sub_b"), recursive = TRUE)
  writeLines("alpha", file.path(root_a, "one.txt"))
  on.exit({
    unlink(root_a, recursive = TRUE, force = TRUE)
    unlink(root_b, recursive = TRUE, force = TRUE)
  }, add = TRUE)

  parent_mod <- function(id) {
    shiny::moduleServer(id, function(input, output, session) {
      exp_a <- explorer_server("a", roots = c(A = root_a), mode = "file")
      exp_b <- explorer_server("b", roots = c(B = root_b), mode = "dir")
      list(a = exp_a, b = exp_b)
    })
  }

  shiny::testServer(parent_mod, {
    exps <- session$returned
    expect_identical(open_explorer(exps$a), exps$a)
    expect_identical(close_explorer(exps$a), exps$a)
    expect_null(exps$a())
    expect_null(exps$b())

    session$setInputs("a-xpl_select" = "one.txt", "a-xpl_confirm" = 1)
    expect_equal(exps$a()$names, "one.txt")
    expect_null(exps$b())

    session$setInputs("b-xpl_select" = "sub_b", "b-xpl_confirm" = 1)
    expect_equal(exps$b()$names, "sub_b")
    expect_true(exps$b()$is_dir)
    expect_equal(exps$a()$names, "one.txt")
  })
})
