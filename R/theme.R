#' Create a Theme Configuration for `shinyExplorer`
#'
#' Configures the visual appearance of the Explorer modal using built-in Windows
#' Explorer-inspired presets, CSS custom property overrides, \code{bslib}
#' inheritance, and optional raw custom CSS.
#'
#' @param preset One of \code{"windows"}, \code{"windows_dark"}, \code{"minimal"},
#'   or \code{"compact"}.
#' @param accent Optional primary accent hex/CSS color (e.g. \code{"#0067C0"}).
#' @param tokens Named list of CSS custom property overrides without the leading
#'   \code{--xpl-} prefix (e.g. \code{list(radius = "12px", bg = "#fafafa")}) or
#'   with the full \code{--xpl-*} name.
#' @param custom_css Optional character vector of custom CSS rules injected into
#'   the modal scope.
#' @param class Optional extra CSS class(es) applied to the modal container.
#'
#' @return An object of class \code{"xpl_theme"}.
#' @examples
#' th <- explorer_theme(
#'   preset = "windows_dark",
#'   accent = "#4cc2ff",
#'   tokens = list(radius = "12px")
#' )
#' th$preset
#' @export
explorer_theme <- function(preset = c("windows", "windows_dark", "minimal", "compact"),
                           accent = NULL,
                           tokens = list(),
                           custom_css = NULL,
                           class = NULL) {
  preset <- match.arg(preset)

  if (!is.list(tokens)) {
    stop("`tokens` must be a named list of CSS variables.", call. = FALSE)
  }

  if (!is.null(accent)) {
    tokens[["accent"]] <- accent
  }

  normalized_tokens <- list()
  for (nm in names(tokens)) {
    val <- tokens[[nm]]
    if (is.null(val) || !nzchar(as.character(val))) next
    key <- if (startsWith(nm, "--")) nm else paste0("--xpl-", nm)
    normalized_tokens[[key]] <- as.character(val[[1L]])
  }

  structure(
    list(
      preset = preset,
      tokens = normalized_tokens,
      custom_css = if (is.null(custom_css)) NULL else paste(custom_css, collapse = "\n"),
      class = if (is.null(class)) NULL else paste(as.character(class), collapse = " ")
    ),
    class = "xpl_theme"
  )
}

theme_inline_style <- function(theme) {
  if (length(theme$tokens) == 0L) {
    return(NULL)
  }
  pairs <- vapply(names(theme$tokens), function(k) {
    paste0(k, ": ", theme$tokens[[k]], ";")
  }, character(1L))
  paste(pairs, collapse = " ")
}

theme_custom_style_tag <- function(theme, modal_dom_id) {
  if (is.null(theme$custom_css) || !nzchar(trimws(theme$custom_css))) {
    return(NULL)
  }
  htmltools::tags$style(htmltools::HTML(theme$custom_css))
}
