#' Define a Pluggable UI/Server Slot for `shinyExplorer`
#'
#' Wraps custom UI tags and an optional Shiny module server callback so developers
#' can plug custom sidebars, toolbar controls, preview renderers, or footer actions
#' into the Explorer modal.
#'
#' @param ui Either static \pkg{htmltools} UI tags or a function \code{function(id)}
#'   returning namespaced UI tags (e.g. using \code{shiny::NS(id)}).
#' @param server Optional Shiny module server function
#'   \code{function(id, state)} where \code{state} is a list of reactive values
#'   (\code{root}, \code{rel_path}, \code{full_path}, \code{selection},
#'   \code{active_item}, \code{mode}, \code{navigate}).
#'
#' @return An object of class \code{"xpl_slot"}.
#' @examples
#' sl <- explorer_slot(
#'   ui = function(id) htmltools::tags$div(id = id, "Custom slot")
#' )
#' inherits(sl, "xpl_slot")
#' @export
explorer_slot <- function(ui, server = NULL) {
  if (!is.function(ui) && !inherits(ui, c("shiny.tag", "shiny.tag.list", "html", "character"))) {
    stop("`ui` must be a tag/tagList or a function(id) returning UI.", call. = FALSE)
  }
  if (!is.null(server) && !is.function(server)) {
    stop("`server` must be NULL or a function(id, state).", call. = FALSE)
  }
  structure(
    list(ui = ui, server = server),
    class = "xpl_slot"
  )
}

#' Configure Pluggable Modal Slots for `shinyExplorer`
#'
#' @param toolbar Optional \code{explorer_slot()} or static UI injected into the
#'   command toolbar.
#' @param sidebar Optional \code{explorer_slot()} or static UI injected into the
#'   left navigation pane below Quick Access / Roots.
#' @param preview Optional \code{explorer_slot()} or static UI replacing or
#'   extending the right-hand preview pane.
#' @param footer Optional \code{explorer_slot()} or static UI injected into the
#'   modal footer bar.
#'
#' @return An object of class \code{"xpl_slots"}.
#' @examples
#' slots <- explorer_slots(
#'   footer = htmltools::tags$span("Read-only")
#' )
#' names(slots)
#' @export
explorer_slots <- function(toolbar = NULL, sidebar = NULL, preview = NULL, footer = NULL) {
  structure(
    list(
      toolbar = normalize_slot(toolbar),
      sidebar = normalize_slot(sidebar),
      preview = normalize_slot(preview),
      footer = normalize_slot(footer)
    ),
    class = "xpl_slots"
  )
}

normalize_slot <- function(x) {
  if (is.null(x)) {
    return(NULL)
  }
  if (inherits(x, "xpl_slot")) {
    return(x)
  }
  explorer_slot(ui = x, server = NULL)
}

render_slot_ui <- function(slot, id) {
  if (is.null(slot)) {
    return(NULL)
  }
  if (is.function(slot$ui)) {
    slot$ui(id)
  } else {
    slot$ui
  }
}
