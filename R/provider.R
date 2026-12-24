#' Create a Root-Jailed Local Filesystem Provider
#'
#' Builds a filesystem provider backed by \pkg{fs} that strictly confines all
#' navigation, listing, folder creation, and preview reads inside declared
#' \code{roots}.
#'
#' @param roots A non-empty character vector of existing directory paths.
#'   If unnamed, directory basenames are used as labels.
#' @param show_hidden Logical; whether hidden files (starting with \code{.})
#'   are shown by default.
#' @param allow_mkdir Logical; whether users may create folders inside roots.
#'
#' @return For \code{local_provider()}, an object of class
#'   \code{c("xpl_local_provider", "xpl_provider")}. For
#'   \code{provider_roots()}, a named character vector of canonicalized root
#'   directory paths.
#' @examples
#' tmp <- tempfile("xpl_root_")
#' dir.create(tmp)
#' prov <- local_provider(c(Work = tmp))
#' provider_roots(prov)
#' unlink(tmp, recursive = TRUE)
#' @export
local_provider <- function(roots, show_hidden = FALSE, allow_mkdir = FALSE) {
  if (!is.character(roots) || length(roots) == 0L || anyNA(roots)) {
    stop("`roots` must be a non-empty character vector of directory paths.", call. = FALSE)
  }

  root_names <- names(roots)
  if (is.null(root_names)) {
    root_names <- basename(roots)
  }
  empty_names <- !nzchar(root_names)
  if (any(empty_names)) {
    root_names[empty_names] <- basename(roots[empty_names])
  }
  root_names <- make.unique(root_names, sep = "_")

  normalized_roots <- vapply(roots, function(path) {
    if (!fs::dir_exists(path)) {
      stop(sprintf("Root directory does not exist: '%s'", path), call. = FALSE)
    }
    as.character(fs::path_real(fs::path_abs(path)))
  }, character(1L))
  names(normalized_roots) <- root_names

  structure(
    list(
      roots = normalized_roots,
      show_hidden = isTRUE(show_hidden),
      allow_mkdir = isTRUE(allow_mkdir)
    ),
    class = c("xpl_local_provider", "xpl_provider")
  )
}

#' @rdname local_provider
#' @param provider An \code{xpl_provider} object.
#' @export
provider_roots <- function(provider) {
  UseMethod("provider_roots")
}

#' @export
provider_roots.xpl_local_provider <- function(provider) {
  provider$roots
}

#' Resolve and Validate a Relative Path Within a Root
#'
#' @param provider An \code{xpl_provider} object.
#' @param root Character scalar naming one of \code{provider_roots(provider)}.
#' @param rel_path Relative path inside \code{root}.
#' @param must_exist Logical; if \code{TRUE}, requires the target to exist.
#'
#' @return A list with \code{root}, \code{root_path}, \code{rel_path}, and \code{full_path}.
#' @examples
#' tmp <- tempfile("xpl_res_")
#' dir.create(file.path(tmp, "sub"), recursive = TRUE)
#' prov <- local_provider(c(Work = tmp))
#' provider_resolve(prov, "Work", "sub")
#' unlink(tmp, recursive = TRUE)
#' @export
provider_resolve <- function(provider, root, rel_path = "", must_exist = TRUE) {
  UseMethod("provider_resolve")
}

#' @export
provider_resolve.xpl_local_provider <- function(provider, root, rel_path = "", must_exist = TRUE) {
  resolve_local_path(
    provider = provider,
    root = root,
    rel_path = rel_path,
    must_exist = must_exist,
    allow_hidden = isTRUE(provider$show_hidden)
  )
}

#' List Directory Contents Safely
#'
#' @param provider An \code{xpl_provider} object.
#' @param root Root name.
#' @param rel_path Relative directory path inside \code{root}.
#' @param include_hidden Optional logical override for hidden files.
#'
#' @return A data.frame of file and directory entries with columns \code{name},
#'   \code{root}, \code{rel_path}, \code{full_path}, \code{is_dir}, \code{ext},
#'   \code{type}, \code{size_bytes}, \code{size}, \code{modified_ts}, and
#'   \code{modified}.
#' @examples
#' tmp <- tempfile("xpl_list_")
#' dir.create(file.path(tmp, "docs"), recursive = TRUE)
#' writeLines("a,b\n1,2", file.path(tmp, "data.csv"))
#' prov <- local_provider(c(Work = tmp))
#' provider_list(prov, "Work")[, c("name", "is_dir", "type")]
#' unlink(tmp, recursive = TRUE)
#' @export
provider_list <- function(provider, root, rel_path = "", include_hidden = NULL) {
  UseMethod("provider_list")
}

#' @export
provider_list.xpl_local_provider <- function(provider, root, rel_path = "", include_hidden = NULL) {
  show_dot <- if (is.null(include_hidden)) isTRUE(provider$show_hidden) else isTRUE(include_hidden)
  target <- resolve_local_path(
    provider = provider,
    root = root,
    rel_path = rel_path,
    must_exist = TRUE,
    allow_hidden = show_dot
  )
  if (!fs::dir_exists(target$full_path)) {
    stop(sprintf("Target is not a directory: '%s'", target$rel_path), call. = FALSE)
  }

  entries <- tryCatch(
    fs::dir_ls(target$full_path, all = show_dot, fail = FALSE),
    error = function(e) character(0L)
  )

  if (length(entries) == 0L) {
    return(empty_entries_df())
  }

  info <- tryCatch(
    fs::file_info(entries, fail = FALSE),
    error = function(e) NULL
  )
  if (is.null(info) || nrow(info) == 0L) {
    return(empty_entries_df())
  }

  # Keep only entries whose real paths remain inside the root jail (blocks escaping symlinks)
  real_paths <- vapply(info$path, function(p) {
    tryCatch(as.character(fs::path_real(p)), error = function(e) "")
  }, character(1L))
  inside <- nzchar(real_paths) & vapply(real_paths, function(rp) {
    identical(rp, target$root_path) || isTRUE(fs::path_has_parent(rp, target$root_path))
  }, logical(1L))

  info <- info[inside, , drop = FALSE]
  if (nrow(info) == 0L) {
    return(empty_entries_df())
  }

  names_vec <- as.character(fs::path_file(info$path))
  is_dir <- tolower(as.character(info$type)) == "directory"
  exts <- ifelse(is_dir, "", tolower(fs::path_ext(names_vec)))
  rel_paths <- vapply(info$path, function(p) {
    gsub("\\\\", "/", as.character(fs::path_rel(p, start = target$root_path)))
  }, character(1L))

  size_bytes <- ifelse(is_dir, NA_real_, as.numeric(info$size))
  size_label <- ifelse(is_dir, "", format_bytes(size_bytes))
  type_label <- ifelse(
    is_dir,
    "File folder",
    ifelse(nzchar(exts), paste0(toupper(exts), " File"), "File")
  )
  mod_time <- ifelse(
    is.na(info$modification_time),
    "",
    format(info$modification_time, "%Y-%m-%d %H:%M")
  )

  df <- data.frame(
    name = names_vec,
    root = rep(root, nrow(info)),
    rel_path = rel_paths,
    full_path = gsub("\\\\", "/", as.character(info$path)),
    is_dir = is_dir,
    ext = exts,
    type = type_label,
    size_bytes = size_bytes,
    size = size_label,
    modified_ts = as.numeric(info$modification_time),
    modified = mod_time,
    stringsAsFactors = FALSE
  )

  # Folders first, then case-insensitive alphabetical order
  ord <- order(!df$is_dir, tolower(df$name))
  df[ord, , drop = FALSE]
}

#' List Immediate Subdirectories for Navigation Tree
#'
#' @param provider An \code{xpl_provider} object.
#' @param root Root name.
#' @param rel_path Relative directory path.
#'
#' @return A data.frame of child directories with columns \code{name},
#'   \code{root}, \code{rel_path}, and \code{full_path}.
#' @examples
#' tmp <- tempfile("xpl_tree_")
#' dir.create(file.path(tmp, "alpha"), recursive = TRUE)
#' prov <- local_provider(c(Work = tmp))
#' provider_tree(prov, "Work")$name
#' unlink(tmp, recursive = TRUE)
#' @export
provider_tree <- function(provider, root, rel_path = "") {
  UseMethod("provider_tree")
}

#' @export
provider_tree.xpl_local_provider <- function(provider, root, rel_path = "") {
  df <- provider_list(provider, root = root, rel_path = rel_path)
  df[df$is_dir, c("name", "root", "rel_path", "full_path"), drop = FALSE]
}

#' Create a Subdirectory Safely Inside a Root
#'
#' @param provider An \code{xpl_provider} object.
#' @param root Root name.
#' @param rel_path Parent relative directory path.
#' @param name New folder name.
#'
#' @return Resolved path metadata list for the created directory.
#' @examples
#' tmp <- tempfile("xpl_mkdir_")
#' dir.create(tmp)
#' prov <- local_provider(c(Work = tmp), allow_mkdir = TRUE)
#' provider_mkdir(prov, "Work", "", "reports")$rel_path
#' unlink(tmp, recursive = TRUE)
#' @export
provider_mkdir <- function(provider, root, rel_path = "", name) {
  UseMethod("provider_mkdir")
}

#' @export
provider_mkdir.xpl_local_provider <- function(provider, root, rel_path = "", name) {
  if (!isTRUE(provider$allow_mkdir)) {
    stop("Folder creation is disabled by this provider.", call. = FALSE)
  }
  validate_entry_name(name)
  child_rel <- if (nzchar(rel_path)) paste0(rel_path, "/", name) else name
  target <- provider_resolve(provider, root = root, rel_path = child_rel, must_exist = FALSE)
  if (fs::dir_exists(target$full_path) || fs::file_exists(target$full_path)) {
    stop(sprintf("An entry named '%s' already exists.", name), call. = FALSE)
  }
  fs::dir_create(target$full_path, recurse = FALSE)
  provider_resolve(provider, root = root, rel_path = child_rel, must_exist = TRUE)
}

#' Read Safe Preview Metadata and Content for an Entry
#'
#' @param provider An \code{xpl_provider} object.
#' @param root Root name.
#' @param rel_path Relative path to file or directory.
#' @param max_bytes Maximum text preview bytes.
#'
#' @return A list describing preview metadata and content, including
#'   \code{kind} (\code{"dir"}, \code{"text"}, \code{"image"}, or
#'   \code{"binary"}) and kind-specific fields such as \code{item_count},
#'   \code{dir_count}, \code{file_count}, \code{text}, \code{table},
#'   \code{line_count}, \code{truncated}, \code{data_uri}, or
#'   \code{too_large}.
#' @examples
#' tmp <- tempfile("xpl_prev_")
#' dir.create(tmp)
#' writeLines(c("a,b", "1,2"), file.path(tmp, "data.csv"))
#' prov <- local_provider(c(Work = tmp))
#' prev <- provider_preview(prov, "Work", "data.csv")
#' prev$kind
#' prev$line_count
#' unlink(tmp, recursive = TRUE)
#' @export
provider_preview <- function(provider, root, rel_path = "", max_bytes = 24576L) {
  UseMethod("provider_preview")
}

#' @export
provider_preview.xpl_local_provider <- function(provider, root, rel_path = "", max_bytes = 24576L) {
  target <- provider_resolve(provider, root = root, rel_path = rel_path, must_exist = TRUE)
  info <- fs::file_info(target$full_path)
  is_dir <- fs::dir_exists(target$full_path)
  entry_type <- tolower(as.character(info$type %||% ""))
  fsize <- suppressWarnings(as.numeric(info$size))
  name <- if (nzchar(target$rel_path)) as.character(fs::path_file(target$full_path)) else root
  ext <- if (is_dir) "" else tolower(fs::path_ext(name))

  base <- list(
    name = name,
    root = root,
    rel_path = target$rel_path,
    full_path = target$full_path,
    is_dir = is_dir,
    ext = ext,
    size = if (is_dir || is.na(fsize)) "" else format_bytes(fsize),
    size_bytes = fsize,
    modified = if (is.na(info$modification_time)) "" else format(info$modification_time, "%Y-%m-%d %H:%M:%S")
  )

  if (is_dir) {
    children <- tryCatch(fs::dir_ls(target$full_path, all = isTRUE(provider$show_hidden), fail = FALSE), error = function(e) character(0L))
    child_is_dir <- if (length(children) > 0L) {
      tryCatch(fs::is_dir(children), error = function(e) rep(FALSE, length(children)))
    } else {
      logical(0L)
    }
    base$kind <- "dir"
    base$item_count <- length(children)
    base$dir_count <- sum(child_is_dir)
    base$file_count <- sum(!child_is_dir)
    return(base)
  }

  if (!identical(entry_type, "file") || is.na(fsize)) {
    base$kind <- "binary"
    base$too_large <- FALSE
    return(base)
  }

  text_exts <- c(
    "r", "rmd", "qmd", "rnw", "py", "js", "ts", "css", "scss", "html", "htm",
    "json", "yaml", "yml", "toml", "xml", "csv", "tsv", "txt", "md", "log",
    "sql", "sh", "ps1", "bat", "dcf", "gitignore", "rbuildignore"
  )
  image_exts <- c("png", "jpg", "jpeg", "gif", "webp", "svg")

  if (ext %in% image_exts && fsize <= 2 * 1024 * 1024) {
    mime <- switch(
      ext,
      svg = "image/svg+xml",
      jpg = "image/jpeg",
      jpeg = "image/jpeg",
      paste0("image/", ext)
    )
    raw_bytes <- if (fsize > 0) readBin(target$full_path, what = "raw", n = as.integer(fsize)) else raw(0L)
    base$kind <- "image"
    base$data_uri <- paste0("data:", mime, ";base64,", base64_encode_raw(raw_bytes))
    return(base)
  }

  if (ext %in% text_exts || (!nzchar(ext) && fsize <= max_bytes)) {
    n_read <- as.integer(min(fsize, max_bytes))
    raw_bytes <- if (n_read > 0L) readBin(target$full_path, what = "raw", n = n_read) else raw(0L)
    if (!any(raw_bytes == as.raw(0x00))) {
      txt <- rawToChar(raw_bytes)
      Encoding(txt) <- "UTF-8"
      txt <- iconv(txt, from = "UTF-8", to = "UTF-8", sub = "\uFFFD")
      base$kind <- "text"
      base$text <- txt
      base$truncated <- fsize > max_bytes
      base$line_count <- if (nzchar(txt)) length(strsplit(txt, "\r?\n", perl = TRUE)[[1L]]) else 0L
      if (ext %in% c("csv", "tsv") && nzchar(trimws(txt))) {
        base$table <- parse_delimited_preview(txt, sep = if (ext == "tsv") "\t" else ",")
      }
      return(base)
    }
  }

  base$kind <- "binary"
  base$too_large <- ext %in% image_exts && fsize > 2 * 1024 * 1024
  base
}

# Internal helpers -------------------------------------------------------------

resolve_local_path <- function(provider, root, rel_path = "", must_exist = TRUE, allow_hidden = TRUE) {
  roots <- provider$roots
  if (!is.character(root) || length(root) != 1L || is.na(root) || !(root %in% names(roots))) {
    stop(sprintf("Unknown root: '%s'", paste(as.character(root), collapse = ", ")), call. = FALSE)
  }

  root_real <- roots[[root]]
  clean_rel <- normalize_rel_path(rel_path, allow_hidden = allow_hidden)

  candidate <- if (nzchar(clean_rel)) {
    fs::path(root_real, clean_rel)
  } else {
    fs::path(root_real)
  }

  resolved_real <- if (isTRUE(fs::link_exists(candidate))) {
    real_target <- tryCatch(
      as.character(fs::path_real(candidate)),
      error = function(e) NULL
    )
    if (is.null(real_target)) {
      if (isTRUE(must_exist)) {
        stop(sprintf("Path does not exist: '%s'", clean_rel), call. = FALSE)
      }
      stop("Access denied: target is a dangling symbolic link.", call. = FALSE)
    }
    real_target
  } else if (fs::file_exists(candidate) || fs::dir_exists(candidate)) {
    as.character(fs::path_real(candidate))
  } else {
    if (isTRUE(must_exist)) {
      stop(sprintf("Path does not exist: '%s'", clean_rel), call. = FALSE)
    }
    if (nzchar(clean_rel)) {
      validate_entry_name(as.character(fs::path_file(candidate)))
    }
    parent_dir <- fs::path_dir(candidate)
    if (!fs::dir_exists(parent_dir)) {
      stop("Parent directory does not exist.", call. = FALSE)
    }
    parent_real <- as.character(fs::path_real(parent_dir))
    assert_inside_root(parent_real, root_real)
    as.character(fs::path(parent_real, fs::path_file(candidate)))
  }

  assert_inside_root(resolved_real, root_real)

  final_rel <- if (identical(resolved_real, root_real)) {
    ""
  } else {
    gsub("\\\\", "/", as.character(fs::path_rel(resolved_real, start = root_real)))
  }

  if (!isTRUE(allow_hidden) && nzchar(final_rel)) {
    final_parts <- strsplit(final_rel, "/", fixed = TRUE)[[1L]]
    if (any(startsWith(final_parts, "."))) {
      stop("Access denied: hidden paths are disabled by this provider.", call. = FALSE)
    }
  }

  list(
    root = root,
    root_path = root_real,
    rel_path = final_rel,
    full_path = gsub("\\\\", "/", resolved_real)
  )
}

normalize_rel_path <- function(rel_path, allow_hidden = TRUE) {
  if (is.null(rel_path) || length(rel_path) == 0L) {
    return("")
  }
  if (!is.character(rel_path) || length(rel_path) != 1L) {
    stop("Relative path must be a single character string.", call. = FALSE)
  }
  if (is.na(rel_path) || !nzchar(rel_path)) {
    return("")
  }
  p <- gsub("\\\\", "/", rel_path)
  if (any(charToRaw(p) == as.raw(0x00))) {
    stop("Invalid null byte in path.", call. = FALSE)
  }
  if (grepl("^(/|[A-Za-z]:)", p)) {
    stop("Relative path must not be absolute or include a drive prefix.", call. = FALSE)
  }
  parts <- strsplit(p, "/", fixed = TRUE)[[1L]]
  parts <- parts[nzchar(parts) & parts != "."]
  if (any(parts == "..")) {
    stop("Path traversal ('..') is not permitted.", call. = FALSE)
  }
  if (!isTRUE(allow_hidden) && any(startsWith(parts, "."))) {
    stop("Access denied: hidden paths are disabled by this provider.", call. = FALSE)
  }
  paste(parts, collapse = "/")
}

assert_inside_root <- function(resolved_real, root_real) {
  ok <- identical(resolved_real, root_real) || isTRUE(fs::path_has_parent(resolved_real, root_real))
  if (!ok) {
    stop("Access denied: path resolves outside the allowed root directory.", call. = FALSE)
  }
  invisible(TRUE)
}

validate_entry_name <- function(name) {
  if (!is.character(name) || length(name) != 1L || is.na(name) || !nzchar(trimws(name))) {
    stop("Name must be a non-empty string.", call. = FALSE)
  }
  if (is_invalid_filename(name)) {
    stop(sprintf("Invalid folder or file name: '%s'", name), call. = FALSE)
  }
  invisible(TRUE)
}

is_invalid_filename <- function(name) {
  if (!is.character(name) || length(name) != 1L || is.na(name) || !nzchar(trimws(name))) {
    return(TRUE)
  }
  raw_bytes <- charToRaw(name)
  has_ctrl <- any(raw_bytes < as.raw(0x20))
  has_edge_ws_or_dot <- grepl("^[[:space:]]|[[:space:].]$", name)
  stem <- toupper(sub("\\..*$", "", name))
  reserved_win <- c("CON", "PRN", "AUX", "NUL", paste0("COM", 1:9), paste0("LPT", 1:9))
  name %in% c(".", "..") ||
    has_ctrl ||
    has_edge_ws_or_dot ||
    stem %in% reserved_win ||
    grepl('[<>:"/\\\\|?*]', name)
}

empty_entries_df <- function() {
  data.frame(
    name = character(0L),
    root = character(0L),
    rel_path = character(0L),
    full_path = character(0L),
    is_dir = logical(0L),
    ext = character(0L),
    type = character(0L),
    size_bytes = numeric(0L),
    size = character(0L),
    modified_ts = numeric(0L),
    modified = character(0L),
    stringsAsFactors = FALSE
  )
}

format_bytes <- function(bytes) {
  vapply(bytes, function(b) {
    if (is.na(b)) return("")
    if (b < 1024) return(paste0(round(b), " B"))
    units <- c("KB", "MB", "GB", "TB")
    idx <- min(floor(log(b, 1024)), length(units))
    val <- b / (1024^idx)
    sprintf("%.1f %s", val, units[[idx]])
  }, character(1L))
}

base64_encode_raw <- function(x) {
  if (length(x) == 0L) return("")
  alphabet <- c(LETTERS, letters, as.character(0:9), "+", "/")
  bytes <- as.integer(x)
  n <- length(bytes)
  pad <- (3L - (n %% 3L)) %% 3L
  if (pad > 0L) bytes <- c(bytes, rep(0L, pad))
  mat <- matrix(bytes, nrow = 3L)
  triples <- bitwShiftL(mat[1L, ], 16L) + bitwShiftL(mat[2L, ], 8L) + mat[3L, ]
  idx <- c(
    bitwAnd(bitwShiftR(triples, 18L), 63L),
    bitwAnd(bitwShiftR(triples, 12L), 63L),
    bitwAnd(bitwShiftR(triples, 6L), 63L),
    bitwAnd(triples, 63L)
  )
  idx <- as.vector(matrix(idx, nrow = 4L, byrow = TRUE)) + 1L
  chars <- alphabet[idx]
  if (pad > 0L) {
    chars[(length(chars) - pad + 1L):length(chars)] <- "="
  }
  paste(chars, collapse = "")
}

parse_delimited_preview <- function(txt, sep = ",", max_rows = 15L, max_cols = 8L) {
  df <- tryCatch(
    suppressWarnings(utils::read.table(
      text = txt,
      sep = sep,
      header = TRUE,
      nrows = max_rows + 1L,
      check.names = FALSE,
      stringsAsFactors = FALSE,
      comment.char = "",
      fill = TRUE,
      quote = "\"",
      na.strings = character(0L)
    )),
    error = function(e) NULL
  )
  if (is.null(df) || ncol(df) == 0L) {
    return(NULL)
  }

  truncated_rows <- nrow(df) > max_rows
  if (truncated_rows) {
    df <- df[seq_len(max_rows), , drop = FALSE]
  }
  truncated_cols <- ncol(df) > max_cols
  if (truncated_cols) {
    df <- df[, seq_len(max_cols), drop = FALSE]
  }

  rows <- lapply(seq_len(nrow(df)), function(i) {
    vals <- vapply(seq_len(ncol(df)), function(j) {
      val <- df[[j]][[i]]
      if (length(val) == 0L || is.na(val)) "" else as.character(val)
    }, character(1L))
    unname(as.list(vals))
  })

  list(
    headers = unname(as.list(as.character(names(df)))),
    rows = rows,
    truncated_rows = truncated_rows,
    truncated_cols = truncated_cols
  )
}
