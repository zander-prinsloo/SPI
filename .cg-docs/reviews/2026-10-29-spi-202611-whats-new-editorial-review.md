# SPI 202611 What's New: editorial and design review

Reviewed and revised on 29 October 2026 for SPI data users. The purpose is a
release note about new data and revisions, with a short results section.

## Published comparators

1. [2025 SPI What's New](https://documents1.worldbank.org/curated/en/099010211242513346/pdf/IDU-2d7d8351-fb03-4e10-ae72-ace1d416225b.pdf), especially pp. 1–5: opening overview, coverage, source updates, and revisions before wider analysis. The published note is distinct from the older local QMD.
2. [June 2025 PIP What's New, Technical Note 44](https://documents1.worldbank.org/curated/en/099510306052516849/pdf/IDU-eb272b02-ecd1-4633-9e37-9297e20a711c.pdf), especially introduction and Table 1 (printed pp. 2–3): states changes, explains their causes, and compares vintages at a fixed reference year. The original PDF pages were inspected visually.
3. [September 2024 PIP What's New, Technical Note 39](https://documents1.worldbank.org/curated/en/099913509172439457/pdf/IDU1332880781f0f4147051b5f81765fe1a1bd77.pdf), especially introduction and Tables 1–2 (printed pp. 2–4): distinguishes updated data, methods, coverage, and nowcasts, with explicit table notes.

These are structural and visual references, not authority for 202611 empirical
claims. PIP's poverty estimates, series branding, author names, clearance
statements, and institutional disclaimers are not transferred to SPI.

## Critique of the earlier draft

- **Audience and purpose:** the draft read as a pipeline handoff. Input paths,
  checks, placeholder instructions, and the next-steps checklist displaced the
  explanation a data user needs: what changed, why, how much, and how to use it.
- **Evidence selection:** it pointed at the wrong current/previous files.
  The actual release workspace has a retained 2025 preview and a published
  2024 baseline. The claim that 2025 data were absent was incorrect. The input
  JSON also contained two concatenated objects, and the source inventory had
  duplicate headers and unsupported status descriptions.
- **Interpretation:** an all-years revision count and a year-specific score
  comparison were insufficiently distinguished. Rank movements, source
  carry-forward, and pending historical revisions needed explanation.
- **Writing:** generic paragraphs described what a table would do instead of
  stating the result. Variable names and machine precision made the draft
  difficult to read. The published examples place substantive findings next
  to the evidence and reserve implementation detail for documentation.
- **Design:** default Word styling, wide diagnostic tables, repeated warnings,
  raw field names, and base-R plots did not form a consistent publication.
  A short note also did not need a table of contents. A successful ZIP check
  says nothing about page layout.

## Revision applied

The new document has five planned pages: overview; source updates; historical
revisions; a short results section; and interpretation/technical notes. It uses
the retained preview and its matching revision evidence, verified against the
versioned hash inventory. It retains explicit unpublished/preliminary status.

The opening states coverage, historical changes, and their impact on 2024
scores. Source updates explain unchanged and provisional values. The revision
table uses one reference year; the annual table uses two years from one
vintage and matched economies for each measure. A fixed-sample trend avoids
coverage changes driving the reported long-run mean. Country revisions are
selected mechanically by absolute magnitude, with ties broken by economy code.

The Word reference document sets A4 pages, a restrained blue/gray palette,
Arial typography, consistent captions and notes, a running header, and page
numbers. Tables have readable labels, integer counts, limited decimals, and
horizontal rules. Two ggplot figures answer specific questions, with explicit
sources and sample definitions. Repository paths and hashes remain in the
technical documentation instead of the reader-facing tables.

## Remaining publication dependency

User wording update, 29 October 2026: replaced "How historical revisions are
treated" with the supplied two-paragraph explanation. It names source
revisions and gap-filling as the reason for refreshing D1.5, D4.1, and D4.2,
and distinguishes that rationale from approval requirements for other
dimensions. The Word document and PDF proof were refreshed from the QMD.

Final checks: 28 assertions passed with no failures or warnings. The Word
file was converted to a five-page A4 PDF proof using LibreOffice 26.8.1.1.
All pages were visually inspected. Duplicate automatic captions, incorrect
heading-style IDs, a self-referencing Normal style, and a wrapped count-column
heading were corrected during the proof pass. The final tables fit, captions
remain with their content, and the figures are legible at publication size.
Microsoft Word automation timed out, so the proof is a LibreOffice rendering;
minor pagination differences may occur in other Word installations.

The retained preview is not release-approved. Outstanding source and
methodology reviews, official ODIN, and 41 frozen-history decisions must be
resolved by the release workflow. No report or aesthetic change grants those
approvals. The note must be rerendered from the approved final output set.
