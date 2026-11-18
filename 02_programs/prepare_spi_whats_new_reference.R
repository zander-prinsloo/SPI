# Build the editable Word style reference used by the SPI release note.
# Run from the repository root with Rscript --vanilla.
library(officer)

output <- "02_programs/templates/spi-whats-new-reference.docx"
dir.create(dirname(output), recursive = TRUE, showWarnings = FALSE)
base_path <- tempfile(fileext = ".docx")
system2("quarto", c("pandoc", "--print-default-data-file", "reference.docx"),
        stdout = base_path)
doc <- read_docx(base_path)

set_style <- function(doc, id, name, size, color = "263746", bold = FALSE,
                      before = 0, after = 7, keep = FALSE) {
  docx_set_paragraph_style(
    doc, style_id = id, style_name = name,
    base_on = "Normal",
    fp_p = fp_par(line_spacing = 1.12, padding.top = before,
                  padding.bottom = after, keep_with_next = keep),
    fp_t = fp_text(font.family = "Arial", font.size = size,
                   color = paste0("#", color),
                   bold = bold)
  )
}

doc <- set_style(doc, "Normal", "Normal", 10.5)
doc <- set_style(doc, "Title", "Title", 25, "003A5D", TRUE, 8, 8, TRUE)
doc <- set_style(doc, "Subtitle", "Subtitle", 13, "526371", FALSE, 0, 9, TRUE)
doc <- set_style(doc, "Author", "Author", 9, "526371", FALSE, 0, 3, TRUE)
doc <- set_style(doc, "Date", "Date", 9, "526371", FALSE, 0, 12, TRUE)
doc <- set_style(doc, "Heading1", "Heading 1", 15, "003A5D", TRUE, 12, 8, TRUE)
doc <- set_style(doc, "Heading2", "Heading 2", 15, "003A5D", TRUE, 10, 8, TRUE)
doc <- set_style(doc, "Heading3", "Heading 3", 11.5, "003A5D", TRUE, 8, 5, TRUE)
doc <- set_style(doc, "BodyText", "Body Text", 10.5)
doc <- set_style(doc, "FirstParagraph", "First Paragraph", 10.5)
doc <- set_style(doc, "Compact", "Compact", 10.5, after = 5)
doc <- set_style(doc, "Caption", "Caption", 9.5, "003A5D", TRUE, 7, 5, TRUE)
doc <- set_style(doc, "TableCaption", "Table Caption", 9.5, "003A5D", TRUE,
                  7, 5, TRUE)
doc <- set_style(doc, "ImageCaption", "Image Caption", 9.5, "003A5D", TRUE,
                  7, 5, TRUE)
doc <- set_style(doc, "Notes", "Notes", 8.5, "526371", FALSE, 3, 7)
doc <- set_style(doc, "Status", "Status", 9, "7D4C20", TRUE, 0, 10)

header <- block_list(fpar(
  ftext("STATISTICAL PERFORMANCE INDICATORS  |  202611",
        fp_text(font.family = "Arial", font.size = 8, color = "#617D94")),
  fp_p = fp_par(border.bottom = fp_border(color = "#D9E3EB", width = 0.5),
                padding.bottom = 5)
))
footer <- block_list(fpar(
  ftext("PRELIMINARY  \u2022  24 October 2026 data snapshot     |     ",
        fp_text(font.family = "Arial", font.size = 8, color = "#617D94")),
  run_word_field("PAGE", fp_text(font.family = "Arial", font.size = 8,
                                 color = "#617D94")),
  fp_p = fp_par(text.align = "right")
))
section <- prop_section(
  page_size = page_size(width = 8.27, height = 11.69),
  page_margins = page_mar(top = 0.72, bottom = 0.68, left = 0.8, right = 0.8,
                          header = 0.3, footer = 0.3),
  header_default = header, footer_default = footer
)
doc <- body_set_default_section(doc, section)
# officer's style setter requires a base style even for Normal. Remove that
# self-reference in the generated template before Pandoc reads the styles.
styles_path <- file.path(doc$package_dir, "word", "styles.xml")
styles_xml <- xml2::read_xml(styles_path)
xml2::xml_remove(xml2::xml_find_all(
  styles_xml, ".//w:style[@w:styleId='Normal']/w:basedOn"
))
xml2::write_xml(styles_xml, styles_path)
print(doc, target = output)
