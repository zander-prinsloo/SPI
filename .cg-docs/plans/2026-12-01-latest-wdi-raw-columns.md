---
date: 2026-12-01
title: "Expose latest WDI metadata in additive SPI raw columns"
status: active
scope: "Standard"
brainstorm: ".cg-docs/brainstorms/2026-12-01-latest-wdi-raw-columns.md"
language: "R"
estimated-effort: "medium"
deviation-policy: "ask"
artifact-schema-version: 1
artifact-html: false
phases: 2
execution-report: ".cg-docs/work-reports/2026-12-01-latest-wdi-raw-columns.md"
tags: [WDI, raw-columns, SPI-data, tests, comparability]
---

# Add latest WDI metadata as non-scoring SPI raw columns

## Objective

Add five additive RAW.*.WDI_LATEST columns to the SPI data export. The
columns will display the latest WDI metadata values on the latest SPI row only,
without changing scoring, existing raw fields, historical rows, or index
products.

This checkout uses the new targets pipeline. The implementation therefore uses
a pure helper in R/, an explicit targets dependency, and one final join after
the existing scoring and carry-forward logic.

## Phase 1: Implement the final-export-only data path

### 1. Add the latest-WDI helper

Create a pure helper that reads WDI_metadata_(end_date + 1).csv, normalizes
Code/Country.Code, keeps country rows, preserves all five source cells as
character values, and returns one row per (iso3c, date) with date =
end_date.

The affected fields are:

- D1.5: External.debt.Reporting.status
- D2.1: IMF.data.dissemination.standard
- D4.2.3: Vital.registration.complete
- D5.2.1: System.of.National.Accounts
- D5.2.2: National.accounts.base.year

### 2. Join only at final SPI-data assembly

Source the helper in 01-SPI_data_prep.Rmd and join its output to
spi_df_final after all existing scoring, historical filling, and OECD
adjustments. The join must preserve the existing key set and must not add the
latest table to any scoring input.

## Phase 2: Tests and release documentation

### 3. Add focused regression tests

Use in-memory fixtures to verify source selection, field mapping, exact
character values, date placement, aggregate exclusion, duplicate detection,
missing-source failure, historical NA values, row/key preservation, and
non-interference with existing RAW.* and SPI.* values.

### 4. Document the additive fields

Add a What's New note naming D1.5, D2.1, D4.2.3, D5.2.1, and D5.2.2 and
explaining that the fields are latest-WDI reference values, populated only on
the latest SPI row, and do not alter the scores or existing raw fields.

### 5. Verify the implementation

Run the focused tests, parse checks, output-schema/non-interference checks, and
git diff --check. The full pipeline run is conditional on the WDI 2026 input
being present; a missing source must be reported rather than silently replaced.

## Completion Contract

### Outcome

The SPI data export has five latest-WDI reference columns that are populated
only on the latest row. Existing scores, existing raw columns, historical rows,
and index products remain unchanged.

### Verification Surface

| ID | Phase | Evidence Required | Command/Artifact | Required |
|----|-------|-------------------|------------------|----------|
| V1 | 1 | Helper maps all five fields to stable column names and character values | focused test file | yes |
| V2 | 1 | Latest WDI source is keyed to end_date, not the source release year | focused test file | yes |
| V3 | 1 | Final Rmd join occurs after scoring/filling and does not enter scoring inputs | Rmd parse/static placement test | yes |
| V4 | 2 | Row/key set, existing RAW fields, and SPI fields are unchanged by the join | focused test file | yes |
| V5 | 2 | Historical rows are NA; latest row contains exact source cells | focused test file | yes |
| V6 | 2 | What's New names the five affected indicators and non-scoring boundary | focused test and document read | yes |
| V7 | final | Changed R files parse and working-tree diff has no whitespace errors | Rscript parse check and git diff --check | yes |
| V8 | final | Full applicable test suite is run, or an explicitly documented source/gate exception is accepted | test output and execution report | yes |

### Constraints

| ID | Phase | Constraint | Check |
|----|-------|------------|-------|
| C1 | 1 | Do not change SPI scores or existing RAW values | non-interference test |
| C2 | 1 | Populate only date == end_date | date-placement test |
| C3 | 1 | Preserve raw cells as character values | type/value test |
| C4 | 1 | Do not modify legacy Rmd scoring blocks or write latest values to scoring inputs | placement/static test |
| C5 | 2 | Keep latest fields out of index products | selector/static test |
| C6 | 2 | Do not invent or silently substitute a missing WDI release file | missing-source test and report |

### Boundaries

- In scope: the SPI data export, helper code, focused tests, and the 202611
  What's New note.
- Out of scope: reassigning WDI revisions to scored SPI years, changing
  indicator formulas, changing existing raw columns, changing index products,
  adding the absent WDI 2026 source file, or editing the former Rmd scoring
  blocks.

### Iteration Policy

1. Follow the approved final-export-only approach.
2. Under deviation-policy: ask, pause for any implementation deviation that
   changes scoring, source vintage, output scope, or protected files.
3. A missing external/input artifact may be accepted only with explicit user
   approval and must remain documented as an outstanding verification item.

### Blocked-Stop Conditions

- A required test cannot be run or fails after the allowed recovery attempts.
- The implementation would need to alter scoring or an existing raw field.
- The WDI source is missing and a production-output verification would require
  substituting another vintage.
- Required execution records cannot be written.
