# shinyExplorer 0.0.0.9000

## New features

* Initial Windows File Explorer-style modal file/directory picker for Shiny (`explorer_button()`, `explorer_ui()`, `explorer_server()`, `open_explorer()`, `close_explorer()`).
* Root-jailed local filesystem provider (`local_provider()`) built on `fs` with path-traversal, dangling-symlink, hidden-path, reserved-filename, and symlink-escape protection, literal case-insensitive search filtering (`default_filter_fn()`), and directory-only navigation/confirmation guards.
* Three-tier theming (`explorer_theme()`) with `windows`, `windows_dark`, `minimal`, and `compact` presets, `--xpl-*` CSS variables, `bslib` inheritance, and custom CSS support.
* Pluggable UI/server slots (`explorer_slots()`, `explorer_slot()`) for `toolbar`, `sidebar`, `preview`, and `footer`, plus customizable `columns` and behavior hooks (`icon_fn`, `filter_fn`, `validate_fn`).
* Interactive demo app (`run_demo()`) and `testthat` / `shiny::testServer()` test suite.

## UI/UX & Previews

* Interactive pointer drag and keyboard pane resizing between sidebar, main view, and preview pane.
* Centered empty, filtered-empty (with clear-filters action), and directory read-error states.
* Enhanced previews with structured CSV/TSV table view, line counts, folder/file counts, and binary/oversized image notices.

## Documentation & Infrastructure

* Added `pkgdown` site configuration, package vignettes, GitHub Actions CI/CD (`R-CMD-check`, `test-coverage`, `pkgdown`, `release-version`), and community/governance files (`CONTRIBUTING.md`, `CODE_OF_CONDUCT.md`, `SECURITY.md`, `LICENSE.md`, and GitHub issue/PR templates).
