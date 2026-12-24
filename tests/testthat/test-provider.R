test_that("local_provider validates roots and blocks path traversal", {
  tmp <- tempfile("xpl_prov_")
  dir.create(file.path(tmp, "sub"), recursive = TRUE)
  writeLines("hello world", file.path(tmp, "sub", "note.txt"))
  on.exit(unlink(tmp, recursive = TRUE), add = TRUE)

  expect_error(local_provider(character(0)))
  expect_error(local_provider(file.path(tmp, "missing_dir")))

  prov <- local_provider(c(Root = tmp), allow_mkdir = TRUE)
  expect_named(provider_roots(prov), "Root")

  res <- provider_resolve(prov, "Root", "sub/note.txt")
  expect_equal(res$rel_path, "sub/note.txt")

  expect_error(provider_resolve(prov, "Root", "../outside"), "Path traversal")
  expect_error(provider_resolve(prov, "Root", "/etc/passwd"), "Relative path")
  expect_error(provider_resolve(prov, "Other", ""), "Unknown root")
})

test_that("provider_list, provider_tree, provider_mkdir, and provider_preview work", {
  tmp <- tempfile("xpl_list_")
  dir.create(file.path(tmp, "alpha"), recursive = TRUE)
  writeLines(c("a,b", "1,2"), file.path(tmp, "data.csv"))
  writeLines("secret", file.path(tmp, ".hidden"))
  on.exit(unlink(tmp, recursive = TRUE), add = TRUE)

  prov <- local_provider(c(Work = tmp), show_hidden = FALSE, allow_mkdir = TRUE)
  listed <- provider_list(prov, "Work")
  expect_equal(listed$name, c("alpha", "data.csv"))
  expect_true(listed$is_dir[[1L]])
  expect_false(listed$is_dir[[2L]])

  listed_all <- provider_list(prov, "Work", include_hidden = TRUE)
  expect_true(".hidden" %in% listed_all$name)

  tree <- provider_tree(prov, "Work")
  expect_equal(tree$name, "alpha")

  created <- provider_mkdir(prov, "Work", "", "beta")
  expect_equal(created$rel_path, "beta")
  expect_true(dir.exists(created$full_path))
  expect_error(provider_mkdir(prov, "Work", "", "bad/name"), "Invalid")

  prev_txt <- provider_preview(prov, "Work", "data.csv")
  expect_equal(prev_txt$kind, "text")
  expect_match(prev_txt$text, "a,b")
  expect_equal(prev_txt$line_count, 2L)
  expect_equal(prev_txt$table$headers, list("a", "b"))
  expect_equal(prev_txt$table$rows, list(list("1", "2")))
  expect_false(prev_txt$table$truncated_rows)
  expect_false(prev_txt$table$truncated_cols)

  prev_dir <- provider_preview(prov, "Work", "alpha")
  expect_equal(prev_dir$kind, "dir")
  expect_equal(prev_dir$item_count, 0L)
  expect_equal(prev_dir$dir_count, 0L)
  expect_equal(prev_dir$file_count, 0L)

  writeBin(as.raw(c(0x00, 0x01, 0x02)), file.path(tmp, "blob.bin"))
  prev_bin <- provider_preview(prov, "Work", "blob.bin")
  expect_equal(prev_bin$kind, "binary")
  expect_false(prev_bin$too_large)
})

test_that("local_provider enforces hidden-path, filename, symlink, and preview bounds", {
  tmp <- tempfile("xpl_sec_")
  outside <- tempfile("xpl_outside_")
  dir.create(file.path(tmp, ".secret"), recursive = TRUE)
  dir.create(outside, recursive = TRUE)
  writeLines("top secret", file.path(tmp, ".secret", "key.txt"))
  writeLines("outside secret", file.path(outside, "ext.txt"))
  on.exit({
    unlink(tmp, recursive = TRUE, force = TRUE)
    unlink(outside, recursive = TRUE, force = TRUE)
  }, add = TRUE)

  prov_no_hide <- local_provider(c(Work = tmp), show_hidden = FALSE, allow_mkdir = TRUE)
  expect_error(provider_resolve(prov_no_hide, "Work", ".secret"), "hidden paths")
  expect_error(provider_resolve(prov_no_hide, "Work", ".secret/key.txt"), "hidden paths")
  expect_error(provider_preview(prov_no_hide, "Work", ".secret/key.txt"), "hidden paths")

  prov_hide <- local_provider(c(Work = tmp), show_hidden = TRUE, allow_mkdir = TRUE)
  expect_equal(provider_resolve(prov_hide, "Work", ".secret/key.txt")$rel_path, ".secret/key.txt")

  # Reject non-scalar paths, Windows reserved names, drive prefixes, and trailing dots
  expect_error(provider_resolve(prov_no_hide, "Work", c("a", "b")), "single character string")
  expect_error(provider_resolve(prov_no_hide, "Work", "C:/Windows"), "Relative path")
  expect_error(provider_resolve(prov_no_hide, "Work", "CON.csv", must_exist = FALSE), "Invalid")
  expect_error(provider_resolve(prov_no_hide, "Work", "trailing.", must_exist = FALSE), "Invalid")
  expect_error(provider_mkdir(prov_no_hide, "Work", "", "AUX"), "Invalid")

  # Oversized image preview reports too_large = TRUE without reading payload
  big_png <- file.path(tmp, "huge.png")
  writeBin(raw(2 * 1024 * 1024 + 16L), big_png)
  prev_big <- provider_preview(prov_no_hide, "Work", "huge.png")
  expect_equal(prev_big$kind, "binary")
  expect_true(prev_big$too_large)

  # Small SVG image preview generates base64 data URI
  writeLines('<svg xmlns="http://www.w3.org/2000/svg"></svg>', file.path(tmp, "icon.svg"))
  prev_svg <- provider_preview(prov_no_hide, "Work", "icon.svg")
  expect_equal(prev_svg$kind, "image")
  expect_match(prev_svg$data_uri, "^data:image/svg\\+xml;base64,")

  # Symlink containment and dangling symlink blocking (when OS allows symlinks)
  dangling <- file.path(tmp, "dangling_out.txt")
  escaping <- file.path(tmp, "escape_dir")
  link_ok <- tryCatch({
    fs::link_create(file.path(outside, "nonexistent.txt"), dangling)
    fs::link_create(outside, escaping)
    TRUE
  }, error = function(e) FALSE)

  if (link_ok) {
    expect_error(provider_resolve(prov_no_hide, "Work", "dangling_out.txt", must_exist = TRUE), "Path does not exist")
    expect_error(provider_resolve(prov_no_hide, "Work", "dangling_out.txt", must_exist = FALSE), "dangling symbolic link")
    expect_error(provider_resolve(prov_no_hide, "Work", "escape_dir"), "outside the allowed root")
    expect_false("escape_dir" %in% provider_list(prov_no_hide, "Work")$name)
  }
})

test_that("local_provider handles unnamed roots, empty dirs, mkdir errors, and rich previews", {
  tmp <- tempfile("xpl_cov_")
  dir.create(file.path(tmp, "empty_sub"), recursive = TRUE)
  dir.create(file.path(tmp, "dup_a", "same"), recursive = TRUE)
  dir.create(file.path(tmp, "dup_b", "same"), recursive = TRUE)
  on.exit(unlink(tmp, recursive = TRUE, force = TRUE), add = TRUE)

  # Unnamed / partially named duplicate roots get unique names
  prov_unnamed <- local_provider(c(file.path(tmp, "dup_a", "same"), file.path(tmp, "dup_b", "same")))
  expect_named(provider_roots(prov_unnamed), c("same", "same_1"))
  expect_error(local_provider(c(NA_character_)), "non-empty character")

  prov_ro <- local_provider(c(Work = tmp), allow_mkdir = FALSE)
  expect_error(provider_mkdir(prov_ro, "Work", "", "blocked"), "disabled")
  expect_equal(nrow(provider_list(prov_ro, "Work", "empty_sub")), 0L)

  prov_rw <- local_provider(c(Work = tmp), allow_mkdir = TRUE)
  expect_error(provider_mkdir(prov_rw, "Work", "", "   "), "non-empty string")
  expect_error(provider_mkdir(prov_rw, "Work", "", "empty_sub"), "already exists")
  expect_error(provider_resolve(prov_rw, "Work", "no_such_parent/file.txt", must_exist = FALSE), "Parent directory")
  sub_created <- provider_mkdir(prov_rw, "Work", "empty_sub", "child")
  expect_equal(sub_created$rel_path, "empty_sub/child")

  # Directory listing on a file fails cleanly
  writeLines("hello", file.path(tmp, "plain.txt"))
  expect_error(provider_list(prov_rw, "Work", "plain.txt"), "not a directory")

  # Root directory preview + non-empty directory preview
  root_prev <- provider_preview(prov_rw, "Work", "")
  expect_equal(root_prev$kind, "dir")
  expect_equal(root_prev$name, "Work")
  expect_true(root_prev$dir_count >= 1L)
  expect_true(root_prev$file_count >= 1L)

  # Image MIME types (.jpg, .png) and truncated text / wide & long TSV preview
  writeBin(as.raw(c(0xff, 0xd8, 0xff, 0xe0)), file.path(tmp, "pic.jpg"))
  writeBin(as.raw(c(0x89, 0x50, 0x4e, 0x47)), file.path(tmp, "pic.png"))
  expect_match(provider_preview(prov_rw, "Work", "pic.jpg")$data_uri, "^data:image/jpeg;base64,")
  expect_match(provider_preview(prov_rw, "Work", "pic.png")$data_uri, "^data:image/png;base64,")

  big_txt <- paste(rep(paste(rep("x", 80), collapse = ""), 40), collapse = "\n")
  writeLines(big_txt, file.path(tmp, "long.txt"))
  long_prev <- provider_preview(prov_rw, "Work", "long.txt", max_bytes = 128L)
  expect_true(long_prev$truncated)
  expect_match(long_prev$size, "KB")

  cols_10 <- paste0("c", 1:10, collapse = "\t")
  rows_20 <- vapply(1:20, function(i) paste(rep(i, 10), collapse = "\t"), character(1L))
  writeLines(c(cols_10, rows_20), file.path(tmp, "wide.tsv"))
  tsv_prev <- provider_preview(prov_rw, "Work", "wide.tsv")
  expect_true(tsv_prev$table$truncated_rows)
  expect_true(tsv_prev$table$truncated_cols)
  expect_length(tsv_prev$table$headers, 8L)
  expect_length(tsv_prev$table$rows, 15L)
})

test_that("local_provider handles empty files, encoding, MIME variants, dot-roots, and null rel_path", {
  tmp <- tempfile(".xpl_dotroot_")
  dir.create(tmp, recursive = TRUE)
  dir.create(file.path(tmp, ".secret"), recursive = TRUE)
  on.exit(unlink(tmp, recursive = TRUE, force = TRUE), add = TRUE)

  prov <- local_provider(c(DotRoot = tmp), show_hidden = FALSE)

  # A root whose own path starts with '.' still allows normal children while blocking hidden children
  expect_equal(provider_resolve(prov, "DotRoot", NULL)$rel_path, "")
  expect_equal(provider_resolve(prov, "DotRoot", NA_character_)$rel_path, "")
  expect_equal(provider_resolve(prov, "DotRoot", "")$rel_path, "")
  expect_error(provider_resolve(prov, "DotRoot", ".secret"), "hidden paths")

  # 0-byte text and image files
  file.create(file.path(tmp, "empty.txt"))
  file.create(file.path(tmp, "empty.png"))
  prev_empty_txt <- provider_preview(prov, "DotRoot", "empty.txt")
  expect_equal(prev_empty_txt$kind, "text")
  expect_equal(prev_empty_txt$text, "")
  expect_equal(prev_empty_txt$line_count, 0L)
  prev_empty_img <- provider_preview(prov, "DotRoot", "empty.png")
  expect_equal(prev_empty_img$kind, "image")
  expect_equal(prev_empty_img$data_uri, "data:image/png;base64,")

  # Truncated/malformed CSV emits no warning
  writeBin(charToRaw('a,b\n"unterminated'), file.path(tmp, "trunc.csv"))
  expect_no_warning(provider_preview(prov, "DotRoot", "trunc.csv"))

  # Invalid UTF-8 bytes are replaced cleanly without throwing
  writeBin(as.raw(c(0x61, 0xff, 0x62)), file.path(tmp, "badutf8.txt"))
  prev_utf8 <- provider_preview(prov, "DotRoot", "badutf8.txt")
  expect_equal(prev_utf8$kind, "text")
  expect_true(nzchar(prev_utf8$text))

  # Binary file disguised with .txt extension is detected via null byte
  writeBin(as.raw(c(0x41, 0x00, 0x42)), file.path(tmp, "fake.txt"))
  expect_equal(provider_preview(prov, "DotRoot", "fake.txt")$kind, "binary")

  # Additional image MIME types (.gif, .webp)
  writeBin(as.raw(c(0x47, 0x49, 0x46, 0x38)), file.path(tmp, "anim.gif"))
  writeBin(as.raw(c(0x52, 0x49, 0x46, 0x46)), file.path(tmp, "pic.webp"))
  expect_match(provider_preview(prov, "DotRoot", "anim.gif")$data_uri, "^data:image/gif;base64,")
  expect_match(provider_preview(prov, "DotRoot", "pic.webp")$data_uri, "^data:image/webp;base64,")
})
