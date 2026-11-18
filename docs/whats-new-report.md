# SPI 202611 What's New report

The publication source is `02_programs/SPI_what_is_new_202611_release.qmd`.
It renders to an editable Word document, using the style reference in
`02_programs/templates/spi-whats-new-reference.docx`.

The report uses the retained 24 October 2026 preview for 2025 and the archived
202511 release for 2024. These are the actual input files in this release
workspace. Earlier draft wording that 2025 was missing was incorrect.
The preview is not approved for publication; ODIN and outstanding source and
methodology reviews remain visible in the document.

## Build and render

Run from the repository root:

```sh
Rscript --vanilla 02_programs/prepare_spi_whats_new_reference.R
R_PROFILE_USER=/dev/null R_ENVIRON_USER=/dev/null \
  quarto render 02_programs/SPI_what_is_new_202611_release.qmd \
  --to docx --output-dir ../replication/spi-rep/whats-new-202611 --no-cache
```

The output directory is resolved relative to the QMD directory by Quarto.
The tested command writes the Word document and figures under
`replication/spi-rep/whats-new-202611/` at the repository root. The environment
variables select the available user R library; the retained renv library
does not provide all report-layout packages. This does not change the pipeline
or its dependency lock.

Required report packages are knitr, rmarkdown, here, jsonlite, digest, rlang,
officer, flextable, and ggplot2. The optional wbplot theme is used if installed;
otherwise a static print theme keeps rendering deterministic and offline.
The style-reference builder uses officer and can be rerun after a design edit.

## Input identity and comparison definitions

`docs/revisions/202611/whats-new-inputs.json` lists the release identities,
status, paths, and SHA-256 checksums. Every render validates the selected files
against this manifest. Different data cannot be rendered under the preview
inventory. The report also checks unique economy-year keys and release-year
coverage.

- Historical revisions compare the same year across the 202511 published
  baseline and the 202611 preview. The headline score comparison is 2024.
- Annual changes compare revised 2024 and preliminary 2025 within the preview,
  matching nonmissing economies separately for each measure.
- The 2016–2025 trend uses economies with an overall score in every year.
- Source-cell totals include historical additions to missing values and keep
  pending frozen-history changes distinct from refreshed dimensions.
- Country revisions are selected by absolute magnitude, with ISO3 as the
  tie-breaker. Numeric equality follows the pipeline's relative 1e-9 tolerance.

The source inventory contains exact local locators. It is for reviewers;
reader-facing tables describe source updates and their implications in prose.

Historical-refresh rationale: D1.5, D4.1, and D4.2 are refreshed because
their underlying international databases and census/survey catalogues can
revise past observations or fill earlier gaps. Other dimensions retain their
published history unless a specific change is approved, including gap-filling
additions. This restriction concerns historical years, not the addition of
2025 values. The report uses the user's revised explanation under
"How historical revisions are treated"; outstanding source reviews and
methodology decisions remain explicit.

## Evidence and design review

The [editorial review](../.cg-docs/reviews/2026-10-29-spi-202611-whats-new-editorial-review.md)
records the critique against the published SPI note and June 2025/September
2024 PIP examples. The design follows their data-user focus, explicit vintage
comparisons, descriptive captions, and restrained presentation. It does not
copy PIP series branding, author names, clearance statements, or conclusions.

The new reference document controls typography, margins, heading spacing,
captions, notes, running header, and page numbers. The main note has no table
of contents. Detailed repository paths and hashes remain outside the main
publication. Intermediate page renders and final verification are retained
with the report output.

## Validate and refresh

```sh
Rscript --vanilla -e 'testthat::test_file("tests/testthat/test-whats-new.R")'
```

The tests cover the pinned input identity, policy totals, scores versus ranks,
dimension mapping, and matched and balanced-sample calculations. Visual checks
cover page breaks, table fit, figure legibility, source notes, and running
headers/footers. A successful render does not grant release approval.

For the final version, regenerate the input manifest and matching revision
evidence from the approved release output set. Refresh status wording and
editorially recheck all tables and prose. The current QMD explicitly rejects
a non-preliminary inventory until that editorial refresh is performed.
