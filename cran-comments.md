## Initial CRAN submission

This is the initial submission of **shinyExplorer** (`0.1.0`) to CRAN.

## Test environments

<!-- Replace placeholders with exact results observed before submitting -->

- Local Windows 11 x64 (R 4.5.2, RStudio-bundled Pandoc, `--as-cran --no-manual`): `0 errors | 0 warnings | 2 notes`
- GitHub Actions (`ubuntu-latest` R-devel, R-release with `--as-cran` + TinyTeX, R-oldrel-1; `windows-latest` R-release; `macos-latest` R-release): *pending execution*
- Win-builder (`devel`, `release`, `oldrel`): *pending execution*
- Mac-builder: *pending execution*

## R CMD check results

Local `rcmdcheck::rcmdcheck(args = c("--as-cran", "--no-manual"))` (with all 4 vignettes built via Pandoc):

0 errors | 0 warnings | 2 notes

* `New submission` — expected on initial CRAN submission.
* `unable to verify current time` — local offline clock-check environment note (re-verify on Win-builder / Mac-builder / GitHub Actions before submitting).

Additional local checks passed: `devtools::test(stop_on_failure = TRUE)` (336 passed, 0 failed, 0 skipped), `covr::package_coverage(type = "tests")` (96.92%), `urlchecker::url_check()` (all 9 URLs OK), `tools::checkRd()` / `undoc()` / `checkDocFiles()` / `checkDocStyle()` (all clean). Note: `pdflatex` is not installed locally, so PDF manual verification runs via the GitHub Actions `--as-cran` TinyTeX job, Win-builder, and Mac-builder.

## Reverse dependencies

There are no reverse dependencies (initial submission).

## Notes for CRAN reviewers

* **Filesystem access & root jail:** All server-side filesystem operations pass through the S3 `xpl_provider` abstraction (`local_provider()`), which strictly confines access to explicitly configured `roots` (blocking `..` traversal, absolute/drive prefixes, null bytes, reserved Windows filenames, dangling symlinks, hidden paths when `show_hidden = FALSE`, and escaping symlinks).
* **Examples, tests, and vignettes:** All non-interactive examples, tests, and vignettes write exclusively inside `tempdir()` and clean up temporary directories on exit. Shiny app launches (`run_demo()`, `shinyApp()`) are wrapped in `if (interactive())`.
* **Intentional developer hooks:** `explorer_theme(custom_css = ...)` and custom `icon_fn` callbacks returning inline `<svg>` markup are documented developer-side customization hooks; all user-facing filenames, paths, table cells, and error messages rendered by the frontend are HTML-escaped, and image preview `data:` URIs are strictly validated.
* **No unapproved network access:** The package bundles all CSS, JS, and SVG assets locally under `inst/www/` and makes no external network calls.
