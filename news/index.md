# Changelog

## shinyExplorer 0.1.0

### New features

- Initial Windows File Explorer-style modal file/directory picker for
  Shiny
  ([`explorer_button()`](https://voidlogiclabs.github.io/shinyExplorer/reference/explorer_button.md),
  [`explorer_ui()`](https://voidlogiclabs.github.io/shinyExplorer/reference/explorer_ui.md),
  [`explorer_server()`](https://voidlogiclabs.github.io/shinyExplorer/reference/explorer_server.md),
  [`open_explorer()`](https://voidlogiclabs.github.io/shinyExplorer/reference/open_explorer.md),
  [`close_explorer()`](https://voidlogiclabs.github.io/shinyExplorer/reference/open_explorer.md)).
- Root-jailed local filesystem provider
  ([`local_provider()`](https://voidlogiclabs.github.io/shinyExplorer/reference/local_provider.md))
  built on `fs` with path-traversal, dangling-symlink, hidden-path,
  reserved-filename, and symlink-escape protection, literal
  case-insensitive search filtering
  ([`default_filter_fn()`](https://voidlogiclabs.github.io/shinyExplorer/reference/default_filter_fn.md)),
  and directory-only navigation/confirmation guards.
- Three-tier theming
  ([`explorer_theme()`](https://voidlogiclabs.github.io/shinyExplorer/reference/explorer_theme.md))
  with `windows`, `windows_dark`, `minimal`, and `compact` presets,
  `--xpl-*` CSS variables, `bslib` inheritance, and custom CSS support.
- Pluggable UI/server slots
  ([`explorer_slots()`](https://voidlogiclabs.github.io/shinyExplorer/reference/explorer_slots.md),
  [`explorer_slot()`](https://voidlogiclabs.github.io/shinyExplorer/reference/explorer_slot.md))
  for `toolbar`, `sidebar`, `preview`, and `footer`, plus customizable
  `columns` and behavior hooks (`icon_fn`, `filter_fn`, `validate_fn`).
- Interactive demo app
  ([`run_demo()`](https://voidlogiclabs.github.io/shinyExplorer/reference/run_demo.md))
  and `testthat` /
  [`shiny::testServer()`](https://rdrr.io/pkg/shiny/man/testServer.html)
  test suite.

### UI/UX & Previews

- Interactive pointer drag and keyboard pane resizing between sidebar,
  main view, and preview pane.
- Centered empty, filtered-empty (with clear-filters action), and
  directory read-error states.
- Enhanced previews with structured CSV/TSV table view, line counts,
  folder/file counts, and binary/oversized image notices.

### Documentation & Infrastructure

- Added `pkgdown` site configuration, package vignettes, GitHub Actions
  CI/CD (`R-CMD-check`, `test-coverage`, `pkgdown`, `release-version`),
  and community/governance files (`CONTRIBUTING.md`,
  `CODE_OF_CONDUCT.md`, `SECURITY.md`, `LICENSE.md`, and GitHub issue/PR
  templates).
- Prepared for initial CRAN submission (`0.1.0`): updated `DESCRIPTION`
  metadata (`Title`, `Description`, `Authors@R`, `utils` declared in
  `Imports`), added runnable `@examples` across exported documentation,
  guarded optional `bslib` usage in
  [`run_demo()`](https://voidlogiclabs.github.io/shinyExplorer/reference/run_demo.md)
  with a temporary sample workspace, fixed relative links in
  `README.md`, and added `aria-label` attributes to icon-only
  toolbar/navigation buttons.
