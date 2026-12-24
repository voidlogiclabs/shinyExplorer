#' Define a Details-View Column for `shinyExplorer`
#'
#' @param id Unique column identifier.
#' @param label Column header label displayed in Details view.
#' @param width Optional CSS width (e.g. \code{"110px"} or \code{"1fr"}).
#' @param align Text alignment (\code{"left"}, \code{"right"}, or \code{"center"}).
#' @param fn Optional function \code{function(item)} returning a character value
#'   for custom computed columns.
#'
#' @return An \code{xpl_column} object.
#' @examples
#' col <- explorer_column(
#'   id = "ext_upper",
#'   label = "Ext",
#'   width = "70px",
#'   align = "center",
#'   fn = function(item) toupper(item$ext)
#' )
#' col$label
#' @export
explorer_column <- function(id, label, width = NULL, align = c("left", "right", "center"), fn = NULL) {
  align <- match.arg(align)
  if (!is.null(fn) && !is.function(fn)) {
    stop("`fn` must be a function taking a single-row item list/data.frame or NULL.", call. = FALSE)
  }
  structure(
    list(id = id, label = label, width = width, align = align, fn = fn),
    class = "xpl_column"
  )
}

#' Configure Details-View Columns
#'
#' Combines the built-in Windows Explorer columns (\code{Name},
#' \code{Date modified}, \code{Type}, \code{Size}) with optional custom columns.
#'
#' @param ... Additional \code{explorer_column()} objects.
#' @param include_defaults Logical; include the standard 4 Explorer columns.
#'
#' @return A list of \code{xpl_column} objects.
#' @examples
#' cols <- explorer_columns(
#'   explorer_column("ext_tag", "Ext", width = "70px", align = "center")
#' )
#' vapply(cols, function(x) x$id, character(1L))
#' @export
explorer_columns <- function(..., include_defaults = TRUE) {
  custom <- list(...)
  for (col in custom) {
    if (!inherits(col, "xpl_column")) {
      stop("All arguments to `explorer_columns()` must be `explorer_column()` objects.", call. = FALSE)
    }
  }

  defaults <- if (isTRUE(include_defaults)) {
    list(
      explorer_column("name", "Name", width = "minmax(200px, 2fr)", align = "left"),
      explorer_column("modified", "Date modified", width = "145px", align = "left"),
      explorer_column("type", "Type", width = "110px", align = "left"),
      explorer_column("size", "Size", width = "90px", align = "right")
    )
  } else {
    list()
  }

  c(defaults, custom)
}

#' Default Icon Mapper Hook
#'
#' Maps a directory or file entry to an icon key recognized by the frontend
#' SVG icon registry. Users may supply a custom \code{icon_fn(item)} returning
#' either a built-in key (\code{"folder"}, \code{"code"}, \code{"table"},
#' \code{"data"}, \code{"doc"}, \code{"image"}, \code{"archive"}, \code{"file"})
#' or raw inline HTML/SVG markup.
#'
#' @param item A single-row list or data.frame representing an entry.
#'
#' @return Character scalar icon key.
#' @examples
#' default_icon_fn(list(is_dir = TRUE, ext = ""))
#' default_icon_fn(list(is_dir = FALSE, ext = "csv"))
#' @export
default_icon_fn <- function(item) {
  if (isTRUE(item$is_dir)) {
    return("folder")
  }
  ext <- tolower(as.character(item$ext %||% ""))
  if (ext %in% c("r", "rmd", "qmd", "py", "js", "ts", "css", "html", "sql", "sh", "ps1")) {
    return("code")
  }
  if (ext %in% c("csv", "tsv", "xlsx", "xls", "parquet", "feather")) {
    return("table")
  }
  if (ext %in% c("json", "yaml", "yml", "xml", "rds", "rda", "rdata", "toml")) {
    return("data")
  }
  if (ext %in% c("png", "jpg", "jpeg", "gif", "webp", "svg", "bmp")) {
    return("image")
  }
  if (ext %in% c("md", "txt", "pdf", "docx", "doc", "rtf", "log")) {
    return("doc")
  }
  if (ext %in% c("zip", "tar", "gz", "7z", "rar")) {
    return("archive")
  }
  "file"
}

#' Default Filter Hook
#'
#' Filters directory listing rows by case-insensitive literal substring search
#' query and active file extension filter. Folders are always kept when
#' filtering by extension so users can continue navigating subdirectories. Apps
#' needing regex or fuzzy matching can pass a custom \code{filter_fn}.
#'
#' @param items Data.frame returned by \code{provider_list()}.
#' @param query Literal search query string (matched case-insensitively).
#' @param ext_filter Optional character vector of allowed extensions (without dot).
#'
#' @return Filtered data.frame.
#' @examples
#' items <- data.frame(
#'   name = c("docs", "sales.csv", "notes.txt"),
#'   is_dir = c(TRUE, FALSE, FALSE),
#'   ext = c("", "csv", "txt"),
#'   stringsAsFactors = FALSE
#' )
#' default_filter_fn(items, query = "sal", ext_filter = "csv")
#' @export
default_filter_fn <- function(items, query = "", ext_filter = NULL) {
  if (nrow(items) == 0L) {
    return(items)
  }

  keep <- rep(TRUE, nrow(items))

  if (!is.null(ext_filter) && length(ext_filter) > 0L) {
    exts <- tolower(sub("^\\.", "", as.character(ext_filter)))
    exts <- exts[nzchar(exts) & exts != "*"]
    if (length(exts) > 0L) {
      keep <- keep & (items$is_dir | tolower(items$ext) %in% exts)
    }
  }

  q <- if (is.null(query) || length(query) == 0L || is.list(query) || is.na(query[[1L]])) {
    ""
  } else {
    trimws(as.character(query[[1L]]))
  }
  if (nzchar(q)) {
    keep <- keep & grepl(tolower(q), tolower(items$name), fixed = TRUE)
  }

  items[keep, , drop = FALSE]
}

#' Default Selection Validation Hook
#'
#' Validates user selection before confirming the Explorer modal.
#'
#' @param selection Data.frame of currently selected items (0 or more rows).
#' @param mode Picker mode: \code{"file"}, \code{"files"}, \code{"dir"}, or \code{"save"}.
#' @param save_name Filename string entered in \code{"save"} mode.
#'
#' @return A list with \code{valid} (logical) and \code{message} (character).
#' @examples
#' sel <- data.frame(name = "sales.csv", is_dir = FALSE, stringsAsFactors = FALSE)
#' default_validate_fn(sel, mode = "file")
#' default_validate_fn(sel[0, , drop = FALSE], mode = "save", save_name = "out.csv")
#' @export
default_validate_fn <- function(selection,
                                mode = c("file", "files", "dir", "save"),
                                save_name = NULL) {
  mode <- match.arg(mode)

  if (mode == "dir") {
    if (nrow(selection) > 1L) {
      return(list(valid = FALSE, message = "Select at most one folder."))
    }
    if (nrow(selection) == 1L && !isTRUE(selection$is_dir[[1L]])) {
      return(list(valid = FALSE, message = "Please select a folder, not a file."))
    }
    return(list(valid = TRUE, message = ""))
  }

  if (mode == "save") {
    if (!is.null(save_name) && (!is.character(save_name) || length(save_name) != 1L)) {
      return(list(valid = FALSE, message = "Invalid file name."))
    }
    fname <- trimws(as.character(save_name %||% ""))
    if (is.na(fname) || !nzchar(fname)) {
      return(list(valid = FALSE, message = "Enter a file name to save."))
    }
    if (is_invalid_filename(fname)) {
      return(list(valid = FALSE, message = "File name contains invalid characters."))
    }
    return(list(valid = TRUE, message = ""))
  }

  if (nrow(selection) == 0L) {
    return(list(valid = FALSE, message = "Select a file to continue."))
  }

  if (any(selection$is_dir)) {
    return(list(valid = FALSE, message = "Folders cannot be selected in file mode."))
  }

  if (mode == "file" && nrow(selection) > 1L) {
    return(list(valid = FALSE, message = "Select only one file."))
  }

  list(valid = TRUE, message = "")
}

`%||%` <- function(x, y) {
  if (is.null(x) || length(x) == 0L) y else x
}
