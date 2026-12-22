test_that("explorer_theme normalizes presets, accent, tokens, and custom CSS", {
  th <- explorer_theme(
    preset = "windows_dark",
    accent = "#ff5500",
    tokens = list(radius = "12px", `--xpl-bg` = "#101010"),
    custom_css = ".xpl-modal { border-width: 2px; }",
    class = "my-custom-modal"
  )
  expect_s3_class(th, "xpl_theme")
  expect_equal(th$preset, "windows_dark")
  expect_equal(th$tokens[["--xpl-accent"]], "#ff5500")
  expect_equal(th$tokens[["--xpl-radius"]], "12px")
  expect_equal(th$tokens[["--xpl-bg"]], "#101010")
  expect_match(shinyExplorer:::theme_inline_style(th), "--xpl-accent: #ff5500;")

  expect_error(explorer_theme(tokens = "bad"), "named list")
  th_empty <- explorer_theme(tokens = list(bg = "", radius = NULL))
  expect_null(shinyExplorer:::theme_inline_style(th_empty))
})

test_that("explorer_slots wraps static UI and module slot specs", {
  sl <- explorer_slots(
    sidebar = shiny::tags$div("Pinned"),
    preview = explorer_slot(
      ui = function(id) shiny::tags$div(id = id),
      server = function(id, state) NULL
    )
  )
  expect_s3_class(sl, "xpl_slots")
  expect_s3_class(sl$sidebar, "xpl_slot")
  expect_null(sl$toolbar)
  expect_true(is.function(sl$preview$server))
  expect_null(shinyExplorer:::render_slot_ui(NULL, "id"))
  expect_error(explorer_slot(ui = 123), "tag/tagList")
  expect_error(explorer_slot(ui = shiny::tags$div(), server = "bad"), "NULL or a function")
})

test_that("default hooks handle icons, filtering, columns, and validation", {
  cols <- explorer_columns(explorer_column("tag", "Tag", fn = function(x) "v1"))
  expect_length(cols, 5L)
  cols_no_def <- explorer_columns(explorer_column("only", "Only"), include_defaults = FALSE)
  expect_length(cols_no_def, 1L)
  expect_error(explorer_column("x", "X", fn = "bad"), "must be a function")
  expect_error(explorer_columns("not_a_column"), "explorer_column")

  expect_equal(default_icon_fn(list(is_dir = TRUE, ext = "")), "folder")
  expect_equal(default_icon_fn(list(is_dir = FALSE, ext = "csv")), "table")
  expect_equal(default_icon_fn(list(is_dir = FALSE, ext = "R")), "code")
  expect_equal(default_icon_fn(list(is_dir = FALSE, ext = "json")), "data")
  expect_equal(default_icon_fn(list(is_dir = FALSE, ext = "png")), "image")
  expect_equal(default_icon_fn(list(is_dir = FALSE, ext = "md")), "doc")
  expect_equal(default_icon_fn(list(is_dir = FALSE, ext = "zip")), "archive")
  expect_equal(default_icon_fn(list(is_dir = FALSE, ext = "xyz")), "file")

  df <- data.frame(
    name = c("docs", "report.csv", "script.R"),
    is_dir = c(TRUE, FALSE, FALSE),
    ext = c("", "csv", "r"),
    stringsAsFactors = FALSE
  )
  expect_equal(nrow(default_filter_fn(df[0, ])), 0L)
  filtered <- default_filter_fn(df, query = "REP", ext_filter = "csv")
  expect_equal(filtered$name, "report.csv")

  # Literal matching prevents regex crashes/injection on metacharacters and non-scalar input
  df_meta <- data.frame(
    name = c("report(1).csv", "data[a+b].csv", "plain.csv"),
    is_dir = c(FALSE, FALSE, FALSE),
    ext = c("csv", "csv", "csv"),
    stringsAsFactors = FALSE
  )
  expect_equal(default_filter_fn(df_meta, query = "(1)")$name, "report(1).csv")
  expect_equal(default_filter_fn(df_meta, query = "[a+b]")$name, "data[a+b].csv")
  expect_equal(nrow(default_filter_fn(df_meta, query = "[")), 1L)
  expect_equal(default_filter_fn(df_meta, query = c("plain", "report"))$name, "plain.csv")
  expect_equal(nrow(default_filter_fn(df_meta, query = NULL)), 3L)

  expect_false(default_validate_fn(df[0, ], mode = "file")$valid)
  expect_false(default_validate_fn(df[1, ], mode = "file")$valid)
  expect_false(default_validate_fn(df[2:3, ], mode = "file")$valid)
  expect_true(default_validate_fn(df[2, ], mode = "file")$valid)
  expect_true(default_validate_fn(df[1, ], mode = "dir")$valid)
  expect_false(default_validate_fn(df[2, ], mode = "dir")$valid)
  expect_false(default_validate_fn(df[c(1, 2), ], mode = "dir")$valid)
  expect_false(default_validate_fn(df[0, ], mode = "save", save_name = "   ")$valid)
  expect_true(default_validate_fn(df[0, ], mode = "save", save_name = "out.csv")$valid)
  expect_false(default_validate_fn(df[0, ], mode = "save", save_name = "bad|name")$valid)
  expect_false(default_validate_fn(df[0, ], mode = "save", save_name = "CON.csv")$valid)
  expect_false(default_validate_fn(df[0, ], mode = "save", save_name = "out.")$valid)
  expect_false(default_validate_fn(df[0, ], mode = "save", save_name = c("a.csv", "b.csv"))$valid)
})
