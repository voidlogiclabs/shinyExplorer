#' Launch the `shinyExplorer` Interactive Demo App
#'
#' Runs the bundled example application showcasing Windows Explorer modes,
#' built-in presets, custom CSS variables, and pluggable modal slots.
#'
#' @param ... Additional arguments passed to \code{shiny::runApp()}.
#'
#' @return Invisibly returns the result of \code{shiny::runApp()}.
#' @examples
#' if (interactive()) {
#'   run_demo()
#' }
#' @export
run_demo <- function(...) {
  app_dir <- system.file("examples", package = "shinyExplorer")
  if (!nzchar(app_dir) && dir.exists("inst/examples")) {
    app_dir <- "inst/examples"
  }
  if (!nzchar(app_dir) || !dir.exists(app_dir)) {
    stop("Could not locate `inst/examples` demo application.", call. = FALSE)
  }
  shiny::runApp(appDir = app_dir, ...)
}
